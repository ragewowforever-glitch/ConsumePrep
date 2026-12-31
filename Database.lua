local _, ns = ...

-------------------------------------------------------------------------------------------
-- Item database: the shipped ItemDB.lua (from /cprep builddb), plus consumables this
-- player has seen since (bags, bank, Auction House). Non-consumables are filtered out
-- (ns.NotAConsumable in Junk.lua). Used by the item browser, name lookups, level and soulbound.
-------------------------------------------------------------------------------------------
local DB = {}
ns.Database = DB
local AH = { open = false } -- Auction House scan (below)
local searchCache -- lowercase names for the browser search, rebuilt when the database changes

-- record fields (same layout in ItemDB.lua and learned records)
local NAME, SUB, MINLVL, QUALITY, BIND, ICON, SPELL, DUR = 1, 2, 3, 4, 5, 6, 7, 8

ns.ITEM_SUBCLASSES = {
	[0] = "Explosives & devices",
	[1] = "Potion",
	[2] = "Elixir",
	[3] = "Flask",
	[4] = "Scroll",
	[5] = "Food & drink",
	[6] = "Item enhancement",
	[7] = "Bandage",
	[8] = "Other",
}
function ns.SubclassName(sub)
	return ns.ITEM_SUBCLASSES[sub or 8] or "Other"
end

-- Weaker versions of an item, strongest first. In Prepare they sit folded under the
-- strongest one and can be picked instead (cheaper, or what you happen to have).
ns.ALT_GROUPS = {
	{ 13442, 5633, 5631 }, -- Mighty / Great / Rage Potion
	{ 13446, 3928, 1710 }, -- Major / Superior / Greater Healing Potion
	{ 13444, 13443, 6149 }, -- Major / Superior / Greater Mana Potion
	{ 13452, 9187, 8949 }, -- Mongoose / Greater Agility / Agility
	{ 9206, 3391 }, -- Greater Strength / Ogre Strength
	{ 13445, 8951 }, -- Greater Defense / Defense
	{ 13454, 9155 }, -- Greater Arcane / Arcane Elixir
	{ 13457, 6049 }, -- Fire Protection
	{ 13458, 6052 }, -- Nature Protection
	{ 13456, 6050 }, -- Frost Protection
	{ 13459, 6048 }, -- Shadow Protection
	{ 18262, 12404, 7964 }, -- Elemental / Dense / Solid Sharpening Stone
	{ 12643, 7965 }, -- Dense / Solid Weightstone
	{ 20749, 20750, 20746 }, -- Brilliant / Wizard / Lesser Wizard Oil
	{ 20748, 20747 }, -- Brilliant / Lesser Mana Oil
	{ 20750, 20746, 20744 }, -- Wizard / Lesser Wizard / Minor Wizard Oil (Brilliant isn't out yet)
	{ 20747, 20745 }, -- Lesser / Minor Mana Oil
	{ 14530, 14529, 8545 }, -- Heavy Runecloth / Runecloth / Heavy Mageweave Bandage
}
ns.ALT_NAMES = {
	[5633] = "Great Rage Potion", [5631] = "Rage Potion", [3928] = "Superior Healing Potion",
	[1710] = "Greater Healing Potion", [13443] = "Superior Mana Potion", [6149] = "Greater Mana Potion",
	[9187] = "Elixir of Greater Agility", [8949] = "Elixir of Agility", [3391] = "Elixir of Ogre Strength",
	[8951] = "Elixir of Defense", [9155] = "Arcane Elixir", [6049] = "Fire Protection Potion",
	[6052] = "Nature Protection Potion", [6050] = "Frost Protection Potion", [6048] = "Shadow Protection Potion",
	[12404] = "Dense Sharpening Stone", [7964] = "Solid Sharpening Stone", [7965] = "Solid Weightstone",
	[20750] = "Wizard Oil", [20746] = "Lesser Wizard Oil", [20747] = "Lesser Mana Oil",
	[20744] = "Minor Wizard Oil", [20745] = "Minor Mana Oil",
	[14529] = "Runecloth Bandage", [8545] = "Heavy Mageweave Bandage",
}
local altsByTop = {}
for _, g in ipairs(ns.ALT_GROUPS) do
	altsByTop[g[1]] = g
end
-- The weaker versions listed under an item (nil if it has none).
function ns.Alternatives(id)
	return id and altsByTop[id] or nil
end

-- Not really consumables: no use effect (marks of honor, writs, rune-word scrolls), or a name
-- on ns.NOT_CONSUMABLE (Junk.lua). Built-in list items are never filtered.
local function learned()
	local items = ns.root.learned.items or {}
	ns.root.learned.items = items
	-- drop what earlier versions learned that isn't a consumable (once per session)
	if not DB.purged then
		DB.purged = true
		for id, r in pairs(items) do
			if type(r) == "table" and ns.NotAConsumable(r[NAME], r[SPELL], id, r[SUB], r[DUR]) then
				items[id] = nil
			end
		end
	end
	return items
end

function DB.Record(id)
	if not id then
		return nil
	end
	return ns.ITEMDB[id] or (ns.root and ns.root.learned and learned()[id])
end

function DB.Count()
	local shipped = ns.ITEMDB_INFO and ns.ITEMDB_INFO.count or 0
	local extra = 0
	for id in pairs(ns.root and learned() or {}) do
		if not ns.ITEMDB[id] then
			extra = extra + 1
		end
	end
	return shipped, extra
end

function DB.Name(id)
	local r = DB.Record(id)
	if r then
		return r[NAME]
	end
	local catalog = _G.SharedForeverUI2_ItemCatalogNames
	return catalog and catalog[id] or ns.ALT_NAMES[id]
end

function DB.MinLevel(id)
	local r = DB.Record(id)
	return r and r[MINLVL] and r[MINLVL] > 0 and r[MINLVL] or nil
end

-- true / false when known, nil when the database doesn't have the item
function DB.Soulbound(id)
	local r = DB.Record(id)
	if r then
		return r[BIND] == 1 or r[BIND] == 4
	end
end

function DB.Duration(id)
	local r = DB.Record(id)
	return r and r[DUR] and r[DUR] > 0 and r[DUR] or nil
end

-- name -> id over the database (lowest ID wins, like the catalog)
local nameIndex
function DB.FindByName(name)
	if not nameIndex then
		nameIndex = {}
		local function put(id, n)
			local l = strlower(n)
			if not nameIndex[l] or id < nameIndex[l] then
				nameIndex[l] = id
			end
		end
		for id, r in pairs(ns.ITEMDB) do
			put(id, r[NAME])
		end
		for id, r in pairs(ns.root and ns.root.learned.items or {}) do
			put(id, r[NAME])
		end
	end
	return nameIndex[strlower(name or "")]
end

-------------------------------------------------------------------------------------------
-- Learning: any consumable seen in bags, bank or on the Auction House is remembered.
-------------------------------------------------------------------------------------------
local pending, pendingCount, flushQueued = {}, 0, false

local function isConsumable(id)
	local ok, itemID, _, _, _, _, classID = pcall(C_Item.GetItemInfoInstant, id)
	return ok and itemID and classID == 0
end

local function flush()
	flushQueued = false
	local added = 0
	for id, tries in pairs(pending) do
		local _, _, _, _, icon, _, sub = C_Item.GetItemInfoInstant(id)
		local rec = ns.DBBuilder.Record(id, sub, icon) -- false = not a WoW Forever item
		if rec ~= nil or tries >= 5 then
			pending[id], pendingCount = nil, pendingCount - 1
		else
			pending[id] = tries + 1
		end
		if rec then
			learned()[id] = rec
			added = added + 1
			if nameIndex then
				nameIndex[strlower(rec[NAME])] = nameIndex[strlower(rec[NAME])] or id
			end
		end
	end
	DB.lastLearned = (DB.lastLearned or 0) + added
	if added > 0 then
		searchCache = nil
		if AH.onChange then
			AH.onChange()
		end
	end
	if pendingCount > 0 then
		flushQueued = true
		C_Timer.After(2, flush)
	end
end

-- Returns true if the item is new to the database.
function DB.Learn(id)
	id = tonumber(id)
	if not id or ns.ITEMDB[id] or (ns.root.learned.items and ns.root.learned.items[id]) or pending[id] then
		return false
	end
	if not isConsumable(id) then
		return false
	end
	pending[id], pendingCount = 1, pendingCount + 1
	if C_Item.RequestLoadItemDataByID then
		pcall(C_Item.RequestLoadItemDataByID, id)
	end
	if not flushQueued then
		flushQueued = true
		C_Timer.After(1, flush)
	end
	return true
end

-------------------------------------------------------------------------------------------
-- Search (item browser)
-------------------------------------------------------------------------------------------
-------------------------------------------------------------------------------------------
-- Slots (like Coverage's): what an item gives, for the browser's Slot filter. From the
-- item's preset (its stacking group), the built-in stat table, and else the words of its
-- tooltip (English client; other languages fall back to the first two).
-------------------------------------------------------------------------------------------
DB.SLOT_FILTERS = {
	{ "str", "Strength" }, { "agi", "Agility" }, { "stam", "Stamina" }, { "int", "Intellect" },
	{ "spirit", "Spirit" }, { "ap", "Attack power" }, { "crit", "Critical strike" },
	{ "sp", "Spell damage" }, { "heal", "Healing" }, { "hp", "Max health" }, { "armor", "Armor" },
	{ "regen", "Health regeneration" }, { "mageblood", "Mana regeneration" },
	{ "resist", "Resistance" }, { "weapon", "Weapon (oil, stone, poison)" },
}
local STAT_SLOT = { str = "str", agi = "agi", sta = "stam", int = "int", spi = "spirit", ap = "ap", crit = "crit",
	scrit = "crit", sp = "sp", heal = "heal", hp = "hp", armor = "armor", hp5 = "regen", mp5 = "mageblood" }
DB.STAT_SLOT = STAT_SLOT
local STACK_SLOT = { stam = "stam", alcohol = "stam", str = "str", agi = "agi", int = "int", spirit = "spirit",
	ap = "ap", crit = "crit", sp = "sp", heal = "heal", hp = "hp", armor = "armor", regen = "regen",
	mageblood = "mageblood", juju_res = "resist", weapon = "weapon", poison = "weapon",
	shadow = "sp", fire = "sp", frost = "sp", nature = "sp", holy = "sp" }
-- tooltip stat words (lower case) -> Stats key; the number is the one after "by (up to)" or
-- the one just before the word ("gain 12 Agility and Spirit")
local STAT_WORDS = {
	{ "all stats", "all" }, { "all attributes", "all" }, { "strength", "str" }, { "agility", "agi" },
	{ "stamina", "sta" }, { "intellect", "int" }, { "spirit", "spi" }, { "attack power", "ap" },
	{ "critical", "crit" }, { "spell damage", "sp" }, { "damage done by magical spells", "sp" },
	{ "spell power", "sp" }, { "healing power", "heal" }, { "healing done", "heal" }, { "healing spells", "heal" }, { "healing effects", "heal" },
	{ "maximum health", "hp" }, { "max health", "hp" }, { "armor", "armor" },
	{ "health every 5", "hp5" }, { "health per 5", "hp5" }, { "mana every 5", "mp5" }, { "mana per 5", "mp5" },
	{ "shadow damage", "sp", "shadow" }, { "fire damage", "sp", "fire" }, { "frost damage", "sp", "frost" },
	{ "nature damage", "sp", "nature" }, { "holy damage", "sp", "holy" },
	{ "shadow spell", "sp", "shadow" }, { "fire spell", "sp", "fire" }, { "frost spell", "sp", "frost" },
	{ "nature spell", "sp", "nature" }, { "holy spell", "sp", "holy" },
}
-- other things the browser's Slot filter knows (no number needed)
local OTHER_WORDS = {
	{ "resistance", "resist" }, { "sharpen", "weapon" }, { "a melee weapon", "weapon" },
	{ "your weapon", "weapon" }, { "a weapon", "weapon" }, { "coats", "weapon" },
}
local ALL_STATS = { "str", "agi", "sta", "int", "spi" }
local statCache, slotCache = {}, {}
-- forget what tooltips said (tests; a new client language)
function DB.ResetItemStats()
	statCache, slotCache = {}, {}
	if ns.ClassBuffs and ns.ClassBuffs.ResetCandidates then
		ns.ClassBuffs.ResetCandidates()
	end
end

-- The tooltip's effect lines, lower case; nil while the item isn't loaded.
local function useText(id)
	if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then
		return ""
	end
	if C_Item and C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(id) then
		if ns.RequestItem then
			ns.RequestItem(id)
		end
		return nil
	end
	local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
	if not ok or not data or not data.lines then
		return ""
	end
	local parts = {}
	for _, line in ipairs(data.lines) do
		local t = line.leftText
		if t and not issecretvalue(t) then
			local l = strlower(t)
			if l:find("^use:") or l:find("well fed", 1, true) or l:find("^increases")
				or l:find("if you eat for", 1, true) then
				parts[#parts + 1] = l
			end
		end
	end
	return table.concat(parts, " ")
end
DB.UseText = useText

-- Food by what it does (WoW Forever files some of its food, and feasts, under "Other").
function DB.IsBuffFood(id)
	local t = useText(id)
	return t and (t:find("well fed", 1, true) or t:find("if you eat for", 1, true)) and true or false
end

local function numberNear(text, s, e)
	local after = text:sub(e + 1, e + 50)
	local n = after:match("^[^.]-by up to (%d+)") or after:match("^[^.]-by (%d+)")
	if n then
		return tonumber(n)
	end
	local before = text:sub(math.max(1, s - 32), s - 1)
	n = before:match("(%d+)[^%d.]*$")
	return n and tonumber(n)
end

-- What an item gives, as Stats keys ({ sta = 25, school = "fire" }): the built-in stat table,
-- else the tooltip (English). Second value: true while the tooltip isn't loaded.
function DB.ItemStats(id)
	id = tonumber(id)
	if not id then
		return {}
	end
	local known = ns.Stats and ns.Stats.ITEMS and ns.Stats.ITEMS[id]
	if known then
		return known
	end
	if statCache[id] then
		return statCache[id]
	end
	local text = useText(id)
	if text == nil then
		return {}, true
	end
	local out = {}
	-- a protection potion absorbs fire damage and a bomb deals it: no spell damage from those
	local hurts = text:find("absorb", 1, true) or text:find("inflict", 1, true) or text:find("deals ", 1, true)
		or text:find("damage to ", 1, true)
	for _, w in ipairs(STAT_WORDS) do
		local s, e = text:find(w[1], 1, true)
		if s and hurts and w[2] == "sp" then
			s = nil
		end
		if s then
			local n = numberNear(text, s, e)
			if n and n > 0 then
				if w[2] == "all" then
					for _, k in ipairs(ALL_STATS) do
						out[k] = math.max(out[k] or 0, n)
					end
				else
					out[w[2]] = math.max(out[w[2]] or 0, n)
					if w[3] then
						out.school = w[3]
					end
				end
			end
		end
	end
	statCache[id] = out
	return out
end

-- A set of slot keys for an item ID (empty when unknown); second value: still loading.
function DB.ItemSlots(id)
	id = tonumber(id)
	if not id then
		return {}
	end
	if slotCache[id] then
		return slotCache[id]
	end
	local set = {}
	local def = ns.ITEMS and ns.ITEMS[tostring(id)]
	if def then
		for _, st in ipairs({ def.stack, unpack(def.alsoStack or {}) }) do
			if STACK_SLOT[st] then
				set[STACK_SLOT[st]] = true
			end
		end
	end
	local stats, loading = DB.ItemStats(id)
	for k in pairs(stats) do
		if STAT_SLOT[k] then
			set[STAT_SLOT[k]] = true
		end
	end
	local text = ""
	if not (ns.Stats and ns.Stats.ITEMS and ns.Stats.ITEMS[id]) then
		text = useText(id)
		if text == nil or loading then
			return set, true
		end
	end
	for _, w in ipairs(OTHER_WORDS) do
		if text:find(w[1], 1, true) then
			set[w[2]] = true
		end
	end
	slotCache[id] = set
	return set
end

-- Calls fn(id, name, sub, minLevel, spell, dur, bind) for every consumable in the database (shipped
-- and learned), junk left out.
function DB.ForEach(fn)
	local seen = {}
	for _, src in ipairs({ ns.ITEMDB, learned() }) do
		for id, r in pairs(src) do
			if not seen[id] and r[NAME] and r[NAME] ~= "" and not ns.NotAConsumable(r[NAME], r[SPELL] or 0, id, r[SUB], r[DUR]) then
				seen[id] = true
				fn(id, r[NAME], r[SUB], r[MINLVL] or 0, r[SPELL], r[DUR], r[BIND])
			end
		end
	end
end

-- opts: { text=, sub= (subclass or nil), usable= (bool), buyable= (bool), slot= (slot key or nil) }
-- Returns a sorted list of { id=, name=, sub=, minLevel=, quality=, soulbound=, icon=, source= }
function DB.Search(opts)
	opts = opts or {}
	local text = strlower(strtrim(opts.text or ""))
	local level = ns.PlayerLevel and ns.PlayerLevel() or 60
	local results, seen = {}, {}
	searchCache = searchCache or {}
	local lowerOf = searchCache
	local function consider(id, name, sub, minLevel, quality, bind, icon, source, spell, dur)
		if seen[id] or not name or name == "" then
			return
		end
		if source ~= "builtin" and ns.NotAConsumable(name, spell, id, sub, dur) then
			seen[id] = true
			return
		end
		seen[id] = true
		local lname = lowerOf[name]
		if not lname then
			lname = strlower(name)
			lowerOf[name] = lname
		end
		local at = text ~= "" and lname:find(text, 1, true)
		if text ~= "" and not at and tostring(id) ~= text then
			return
		end
		if opts.sub and sub ~= opts.sub then
			return
		end
		if opts.usable and (minLevel or 0) > level then
			return
		end
		local soulbound = bind == 1 or bind == 4
		if opts.buyable and soulbound then
			return
		end
		if opts.slot then
			local set, loading = DB.ItemSlots(id)
			if loading then
				results.pending = true
			end
			if not set[opts.slot] then
				return
			end
		end
		results[#results + 1] = { id = id, name = name, sub = sub, minLevel = minLevel or 0, quality = quality or 1,
			soulbound = soulbound, bindKnown = bind ~= nil, icon = icon, source = source, starts = at == 1 }
	end
	for id, r in pairs(ns.ITEMDB) do
		consider(id, r[NAME], r[SUB], r[MINLVL], r[QUALITY], r[BIND], r[ICON], "db", r[SPELL] or 0, r[DUR])
	end
	for id, r in pairs(learned()) do
		consider(id, r[NAME], r[SUB], r[MINLVL], r[QUALITY], r[BIND], r[ICON], "learned", r[SPELL] or 0, r[DUR])
	end
	-- built-in list items (some aren't consumables in the game's eyes, e.g. camp objects)
	local myClass
	if UnitClass then
		myClass = select(2, UnitClass("player"))
	end
	for _, def in pairs(ns.ITEMS) do
		if def.id and not (opts.usable and def.classes and myClass and not def.classes[myClass]) then
			consider(def.id, def.name, nil, nil, nil, nil, nil, "builtin")
		end
	end
	table.sort(results, function(a, b)
		-- name matches at the start first, then by name
		if a.starts ~= b.starts then
			return a.starts
		end
		if a.name ~= b.name then
			return a.name < b.name
		end
		return a.id < b.id
	end)
	return results
end

-------------------------------------------------------------------------------------------
-- Auction House: remember consumables from every browse result (yours or Auctionator's),
-- and "Scan consumables" asks the AH for every consumable listed right now.
-------------------------------------------------------------------------------------------
ns.AHScan = AH

function AH.IsOpen()
	return AH.open == true
end

local function browseItemIDs()
	local out = {}
	if not (C_AuctionHouse and C_AuctionHouse.GetBrowseResults) then
		return out
	end
	local ok, results = pcall(C_AuctionHouse.GetBrowseResults)
	if ok and type(results) == "table" then
		for _, r in ipairs(results) do
			local id = r.itemKey and r.itemKey.itemID
			if id then
				out[#out + 1] = id
			end
		end
	end
	return out
end

-- the AH accepts a new query (it drops them quietly while throttled)
local function ahReady()
	if C_AuctionHouse.IsThrottledMessageSystemReady then
		local ok, ready = pcall(C_AuctionHouse.IsThrottledMessageSystemReady)
		return not ok or ready ~= false
	end
	return true
end

local WATCHDOG, MAX_SCAN = 15, 120

-- Asks for the next page of results once the AH is ready; gives up after a while.
local function requestMore(token)
	if not (AH.scanning and AH.token == token) then
		return
	end
	if not ahReady() then
		if GetTime() - AH.lastEvent > WATCHDOG then
			AH.Finish("the Auction House stopped answering")
		else
			C_Timer.After(0.5, function()
				requestMore(token)
			end)
		end
		return
	end
	if C_AuctionHouse.RequestMoreBrowseResults then
		pcall(C_AuctionHouse.RequestMoreBrowseResults)
	end
end

-- Ends a scan that hears nothing back (a dropped request sends no event).
local function watchdog(token)
	if not (AH.scanning and AH.token == token) then
		return
	end
	if GetTime() - AH.lastEvent > WATCHDOG then
		AH.Finish("the Auction House stopped answering")
	elseif GetTime() - AH.startedAt > MAX_SCAN then
		AH.Finish()
	else
		C_Timer.After(3, function()
			watchdog(token)
		end)
	end
end

function AH.OnBrowseResults()
	local new = 0
	for _, id in ipairs(browseItemIDs()) do
		if DB.Learn(id) then
			new = new + 1
		end
		if AH.scanning then
			AH.seen[id] = true
		end
	end
	if AH.scanning then
		AH.lastEvent = GetTime()
		AH.newCount = AH.newCount + new
		local full = C_AuctionHouse.HasFullBrowseResults and C_AuctionHouse.HasFullBrowseResults()
		if full or GetTime() - AH.startedAt > MAX_SCAN then
			AH.Finish()
		else
			local token = AH.token
			C_Timer.After(0.3, function()
				requestMore(token)
			end)
		end
	end
end

-- Another search (yours or another addon's) replaces ours: stop instead of paging through it.
if C_AuctionHouse and C_AuctionHouse.SendBrowseQuery and hooksecurefunc then
	hooksecurefunc(C_AuctionHouse, "SendBrowseQuery", function()
		if AH.scanning and not AH.sending then
			AH.Finish("another search started")
		end
	end)
end

-- Returns false and a reason when it can't start.
function AH.Start()
	if not AH.IsOpen() then
		return false, "Open the Auction House first: the scan asks it for every consumable listed right now."
	end
	if AH.scanning then
		return false, "A scan is already running."
	end
	if not (C_AuctionHouse and C_AuctionHouse.SendBrowseQuery) then
		return false, "This client's Auction House can't be scanned by addons."
	end
	if not ahReady() then
		return false, "The Auction House is busy; try again in a moment."
	end
	AH.token = (AH.token or 0) + 1
	AH.scanning, AH.seen, AH.newCount, AH.startedAt, AH.lastEvent = true, {}, 0, GetTime(), GetTime()
	AH.sending = true
	local ok, err = pcall(C_AuctionHouse.SendBrowseQuery, {
		searchString = "",
		sorts = {},
		filters = {},
		itemClassFilters = { { classID = 0 } },
	})
	AH.sending = false
	if not ok then
		AH.scanning = false
		return false, "The Auction House didn't accept the search: " .. tostring(err)
	end
	ns.Print("Scanning the Auction House for consumables...")
	local token = AH.token
	C_Timer.After(3, function()
		watchdog(token)
	end)
	if AH.onChange then
		AH.onChange()
	end
	return true
end

-- reason: why it stopped early (nil = finished)
function AH.Finish(reason)
	if not AH.scanning then
		return
	end
	AH.scanning = false
	local n = 0
	for _ in pairs(AH.seen) do
		n = n + 1
	end
	AH.last = { seen = n, new = AH.newCount, at = date and date("%H:%M") or "", stopped = reason }
	if reason then
		ns.Print("Auction House scan stopped (%s): %d consumables seen, %d new to ConsumePrep.", reason, n, AH.newCount)
	else
		ns.Print("Auction House scan done: %d consumables listed, %d new to ConsumePrep.", n, AH.newCount)
	end
	if AH.onChange then
		AH.onChange()
	end
end

-- a small button on the Auction House window itself
local f = CreateFrame("Frame")
for _, e in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED",
	"AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "AUCTION_HOUSE_BROWSE_FAILURE" }) do
	pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, event)
	if event == "AUCTION_HOUSE_SHOW" then
		AH.open = true
		if ns.UI and ns.UI.AHTabShow then
			ns.UI.AHTabShow()
		end
	elseif event == "AUCTION_HOUSE_CLOSED" then
		AH.open = false
		if AH.scanning then
			AH.Finish("the Auction House was closed")
		end
	elseif event == "AUCTION_HOUSE_BROWSE_FAILURE" then
		if AH.scanning then
			AH.scanning = false
			ns.Print("The Auction House is busy; try the scan again in a moment.")
		end
	else
		AH.OnBrowseResults()
	end
	if AH.onChange then
		AH.onChange()
	end
	if ns.UI and ns.UI.RefreshAHTab then
		ns.UI.RefreshAHTab()
	end
end)
