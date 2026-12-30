local _, ns = ...

-------------------------------------------------------------------------------------------
-- Item database builder: /cprep builddb
-- Walks every item ID the game client knows, keeps the consumables, and asks the game for
-- each one's details. The result is saved (ConsumePrepDB.itemScan) and turned into ItemDB.lua
-- by tools/build_itemdb.lua, so the addon ships its own database.
-- It resumes after a /reload or logout, and can be cancelled with /cprep builddb stop.
-------------------------------------------------------------------------------------------
local B = {}
ns.DBBuilder = B
local issecretvalue = issecretvalue or function()
	return false
end

local MAX_ID = 300000
local IDS_PER_STEP = 3000
local LOAD_BATCH = 30
local LOAD_TIMEOUT = 4
local CONSUMABLE = 0

local function scanState()
	return ns.root and ns.root.itemScan
end

local function progress(fmt, ...)
	ns.Print("|cff66bbffItem database:|r " .. fmt, ...)
end

function B.IsRunning()
	return B.running == true
end

-- every run gets a token; timers from a stopped run see a different token and quit
local runToken = 0
local function live(token)
	return B.running and token == runToken
end

function B.Stop()
	if B.running then
		B.running = false
		runToken = runToken + 1
		progress("paused. Type /cprep builddb to continue where it stopped.")
	end
end

-- Starts a new scan, or continues an unfinished one.
function B.Start(fresh)
	if B.running then
		progress("already running (%s).", B.Status())
		return
	end
	if not (C_Item and C_Item.GetItemInfoInstant) then
		progress("this client can't look up items, so the scan can't run.")
		return
	end
	local s = scanState()
	if fresh or not s or s.done then
		s = {
			started = date and date("%Y-%m-%d %H:%M") or "?",
			client = GetBuildInfo and select(1, GetBuildInfo()) or "?",
			version = ns.AddonVersion and ns.AddonVersion() or "?",
			phase = "ids",
			nextID = 1,
			maxID = MAX_ID,
			ids = {},
			index = 1,
			items = {},
			missing = 0,
		}
		ns.root.itemScan = s
		progress("step 1 of 2: finding every consumable the game knows. This takes about a minute; you can keep playing. Type |cff66bbff/cprep builddb stop|r to pause.")
	else
		progress("continuing (%s).", B.Status())
	end
	B.running = true
	runToken = runToken + 1
	local token = runToken
	C_Timer.After(0, function()
		if s.phase == "ids" then
			B.StepIDs(token)
		else
			B.StepLoad(token)
		end
	end)
end

function B.Status()
	local s = scanState()
	if not s then
		return "not started"
	end
	if s.done then
		return string.format("done: %d consumables, built %s", s.count or 0, s.finished or "?")
	end
	if s.phase == "ids" then
		return string.format("step 1, %d%% of item IDs checked, %d consumables found", math.floor((s.nextID - 1) / s.maxID * 100), #s.ids)
	end
	return string.format("step 2, details for %d of %d consumables", s.index - 1, #s.ids)
end

-- Step 1: GetItemInfoInstant reads the client's own item table, so it answers for every item
-- right away (no server request) and gives the item class.
function B.StepIDs(token)
	local s = scanState()
	if not live(token) or not s then
		return
	end
	local last = math.min(s.maxID, s.nextID + IDS_PER_STEP - 1)
	for id = s.nextID, last do
		local ok, itemID, _, _, _, icon, classID, subClassID = pcall(C_Item.GetItemInfoInstant, id)
		if ok and itemID and classID == CONSUMABLE then
			s.ids[#s.ids + 1] = { id, subClassID or 0, icon }
		end
	end
	local before = s.nextID
	s.nextID = last + 1
	if math.floor(before / 50000) ~= math.floor(s.nextID / 50000) then
		progress("%s.", B.Status())
	end
	if s.nextID > s.maxID then
		s.phase = "load"
		s.index = 1
		progress("found %d consumables. Step 2 of 2: reading their details (a few minutes).", #s.ids)
		C_Timer.After(0, function()
			B.StepLoad(token)
		end)
	else
		C_Timer.After(0, function()
			B.StepIDs(token)
		end)
	end
end

local function tooltipLines(id)
	if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then
		return {}
	end
	local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
	local lines = {}
	if ok and data and data.lines then
		for _, line in ipairs(data.lines) do
			if line.leftText and not issecretvalue(line.leftText) then
				lines[#lines + 1] = line.leftText
			end
		end
	end
	return lines
end

-- One compact record per item: { name, subclass, minLevel, quality, bind, icon, spellID,
-- duration in minutes, profession, stack size }. nil = details not loaded yet;
-- false = skipped: not a WoW Forever item (a later expansion's, or above level 60), or not
-- really a consumable (ns.NotAConsumable, containers).
function B.Record(id, subClassID, icon)
	local name, _, quality, _, minLevel, _, _, stack, _, tex, _, _, _, bind, expansion = C_Item.GetItemInfo(id)
	if not name or issecretvalue(name) then
		return nil
	end
	if (type(expansion) == "number" and not issecretvalue(expansion) and expansion > 0)
		or (type(minLevel) == "number" and minLevel > 60) then
		return false
	end
	local spellID
	if C_Item.GetItemSpell then
		local ok, _, sid = pcall(C_Item.GetItemSpell, id)
		spellID = ok and sid or nil
	end
	local lines = tooltipLines(id)
	for _, l in ipairs(lines) do
		if ITEM_OPENABLE and l == ITEM_OPENABLE then -- "<Right Click to Open>": a container
			return false
		end
	end
	local dur = ns.ParseTooltipLines and ns.ParseTooltipLines(lines) or nil
	if ns.NotAConsumable and ns.NotAConsumable(name, spellID, id, subClassID, dur) then
		return false
	end
	local prof = ns.ParseProfessionRequirement and ns.ParseProfessionRequirement(lines) or nil
	return { name, subClassID, minLevel or 0, quality or 1, bind or 0, tex or icon, spellID or 0, dur or 0, prof or "", stack or 1 }
end

-- Step 2: item details come from the server, so ask for a batch and wait until it arrives.
function B.StepLoad(token)
	local s = scanState()
	if not live(token) or not s then
		return
	end
	if s.index > #s.ids then
		B.Finish()
		return
	end
	local batch = {}
	for i = s.index, math.min(#s.ids, s.index + LOAD_BATCH - 1) do
		batch[#batch + 1] = s.ids[i]
		if C_Item.RequestLoadItemDataByID then
			pcall(C_Item.RequestLoadItemDataByID, s.ids[i][1])
		end
	end
	local waited = 0
	local function collect()
		if not live(token) then
			return
		end
		local pending = 0
		for _, e in ipairs(batch) do
			if not s.items[e[1]] and not e.skip then
				local rec = B.Record(e[1], e[2], e[3])
				if rec then
					s.items[e[1]] = rec
				elseif rec == false then
					e.skip = true
					s.skipped = (s.skipped or 0) + 1
				else
					pending = pending + 1
				end
			end
		end
		if pending > 0 and waited < LOAD_TIMEOUT then
			waited = waited + 0.25
			C_Timer.After(0.25, collect)
			return
		end
		for _, e in ipairs(batch) do
			if not s.items[e[1]] and not e.skip then
				s.missing = s.missing + 1
			end
		end
		local before = s.index
		s.index = s.index + #batch
		if math.floor((before - 1) / 300) ~= math.floor((s.index - 1) / 300) then
			progress("%s.", B.Status())
		end
		C_Timer.After(0.05, function()
			B.StepLoad(token)
		end)
	end
	C_Timer.After(0.1, collect)
end

function B.Finish()
	local s = scanState()
	B.running = false
	local n = 0
	for _ in pairs(s.items) do
		n = n + 1
	end
	s.count = n
	s.done = true
	s.finished = date and date("%Y-%m-%d %H:%M") or "?"
	s.ids = nil
	progress("done: %d WoW Forever consumables saved (%d without details, %d from later expansions skipped). Log out or /reload so the game writes the file.", n, s.missing, s.skipped or 0)
end

-- Drops a finished scan from the saved file (it can be large).
function B.Clear()
	B.Stop()
	if ns.root then
		ns.root.itemScan = nil
	end
	progress("scan data cleared.")
end
