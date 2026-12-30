local _, ns = ...

-- In-raid helpers: the ready-check hook, warnings before a buff runs out, and a log of what
-- you used per raid night (counted from your bags inside instances).
local Raid = {}
ns.Raid = Raid

local function st()
	return ns.db.settings
end

local function inInstanceOrGroup()
	local inInstance, kind = false, "none"
	if IsInInstance then
		inInstance, kind = IsInInstance()
	end
	return (inInstance and kind ~= "none") or (IsInGroup and IsInGroup()) or false
end

-- Planned buffs you don't have up (missing) or that run out soon (expiring).
function Raid.SelfMissing()
	local ok, entries = pcall(ns.BuildSelfCheck, ns.GetCurrentSpec(), ns.CheckRaidKey())
	local missing, expiring = {}, {}
	if ok and entries then
		for _, e in ipairs(entries) do
			if e.status == "missing" or e.status == "none" then
				missing[#missing + 1] = e.label or e.group
			elseif e.status == "expiring" then
				expiring[#expiring + 1] = e.label or e.group
			end
		end
	end
	return missing, expiring
end

-------------------------------------------------------------------------------------------
-- Ready check
-------------------------------------------------------------------------------------------
local function startedByMe(initiator)
	if not initiator or issecretvalue(initiator) then
		return false
	end
	if UnitIsUnit then
		local ok, same = pcall(UnitIsUnit, initiator, "player")
		if ok and same then
			return true
		end
	end
	local me = UnitName and UnitName("player")
	return me ~= nil and (initiator == me or initiator:match("^" .. me .. "%-") ~= nil)
end

function Raid.OnReadyCheck(initiator)
	if not ns.db then
		return
	end
	-- you: what you're missing (a chat line; the tracker stays as it is)
	if st().readyCheckSelf ~= false and ns.AurasReadable() then
		local missing, expiring = Raid.SelfMissing()
		if #missing > 0 or #expiring > 0 then
			local parts = {}
			if #missing > 0 then
				parts[#parts + 1] = "missing |cffff7766" .. table.concat(missing, ", ") .. "|r"
			end
			if #expiring > 0 then
				parts[#parts + 1] = "running out |cffffcc44" .. table.concat(expiring, ", ") .. "|r"
			end
			ns.Print("Ready check: %s. Click the tracker to use them.", table.concat(parts, "; "))
		end
		local classMissing = ns.ClassBuffs and ns.ClassBuffs.MissingText()
		if classMissing and classMissing ~= "" then
			ns.Print("Class buffs missing: |cffffcc44%s|r.", classMissing)
		end
	end
	-- you started it: who in the group has no flask, elixir or food
	local mode = st().readyCheckReport or "group"
	if mode ~= "off" and startedByMe(initiator) then
		C_Timer.After(1, function()
			Raid.Report(mode == "group")
		end)
	end
end

-- Leader or assist (or in a party, where anyone can): may start a ready check.
function Raid.CanReadyCheck()
	if not (IsInGroup and IsInGroup()) then
		return false
	end
	if IsInRaid and IsInRaid() then
		return (UnitIsGroupLeader and UnitIsGroupLeader("player")) or (UnitIsGroupAssistant and UnitIsGroupAssistant("player")) or false
	end
	return true
end

function Raid.StartReadyCheck()
	if not Raid.CanReadyCheck() then
		ns.Print("Only the raid leader or an assist can start a ready check.")
		return false
	end
	if DoReadyCheck then
		DoReadyCheck()
	end
	return true
end

-- The group buff report: posted to raid/party chat, or printed for you only.
function Raid.Report(toGroup)
	local lines = ns.GroupReportLines(ns.BuildGroupCheck())
	if toGroup then
		ns.SendGroupReport(table.concat(lines, "\n"))
	else
		for _, l in ipairs(lines) do
			ns.Print("%s", l)
		end
	end
end

-------------------------------------------------------------------------------------------
-- Expiry warnings: once per buff, when it drops below the warning time
-------------------------------------------------------------------------------------------
local warned = {} -- entry id -> the remaining time when we warned

local function entryID(e)
	return (e.group or "?") .. ":" .. tostring(e.slot or "") .. ":" .. tostring(e.active and e.active.def and e.active.def.key or "")
end

function Raid.CheckExpiry()
	if not ns.db or st().expiryWarn == false or ns.inCombat or not ns.AurasReadable() then
		return
	end
	if not inInstanceOrGroup() then
		return
	end
	local ok, entries = pcall(ns.BuildSelfCheck, ns.GetCurrentSpec(), ns.CheckRaidKey())
	if not ok or not entries then
		return
	end
	local limit = (tonumber(st().expiryWarnMin) or 3) * 60
	local due = {}
	for _, e in ipairs(entries) do
		local rem = e.active and e.active.remaining
		local id = entryID(e)
		if rem and rem > 0 and rem <= limit then
			if not warned[id] then
				warned[id] = rem
				due[#due + 1] = string.format("%s (%d min)", e.label or e.group, math.max(1, math.floor(rem / 60 + 0.5)))
			end
		elseif rem and rem > limit then
			warned[id] = nil -- refreshed: warn again next time
		end
	end
	if #due > 0 then
		local text = "Running out: " .. table.concat(due, ", ")
		ns.Print("%s", text)
		if UIErrorsFrame and UIErrorsFrame.AddMessage then
			UIErrorsFrame:AddMessage("ConsumePrep: " .. text, 1, 0.75, 0.2)
		end
		if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
			pcall(PlaySound, SOUNDKIT.RAID_WARNING)
		end
	end
end

-------------------------------------------------------------------------------------------
-- Usage log: what left your bags inside an instance, per raid night
-------------------------------------------------------------------------------------------
local MAX_SESSIONS = 30
local SESSION_GAP = 3 * 3600 -- a new night after 3 hours away
local busy = 0 -- trade, vendor, mail, bank... open: items leaving bags aren't used

local function usage()
	ns.cdb.usage = ns.cdb.usage or { sessions = {} }
	return ns.cdb.usage
end

local function isConsumable(id)
	if ns.ITEMS[tostring(id)] then
		return true
	end
	return ns.Database and ns.Database.Record(id) and true or false
end

local function currentSession()
	local _, kind, _, _, _, _, _, instanceID = GetInstanceInfo()
	local u = usage()
	local s = u.sessions[#u.sessions]
	local now = time()
	local raidKey = ns.InstanceRaidKey and ns.InstanceRaidKey()
	if not s or s.instance ~= instanceID or now - (s.last or 0) > SESSION_GAP then
		local name = GetInstanceInfo()
		s = { instance = instanceID, raid = raidKey, name = name, kind = kind, start = now, last = now, items = {} }
		u.sessions[#u.sessions + 1] = s
		while #u.sessions > MAX_SESSIONS do
			table.remove(u.sessions, 1)
		end
	end
	return s
end

function Raid.LogBagChange(before, after)
	if not (before and after and ns.cdb) or busy > 0 or st().usageLog == false then
		return
	end
	local inInstance, kind = false, "none"
	if IsInInstance then
		inInstance, kind = IsInInstance()
	end
	if not inInstance or kind == "none" then
		return
	end
	local session
	for id, n in pairs(before) do
		local left = after[id] or 0
		if left < n and isConsumable(id) then
			session = session or currentSession()
			session.items[id] = (session.items[id] or 0) + (n - left)
			session.last = time()
		end
	end
end

function Raid.SetBusy(on)
	busy = math.max(0, busy + (on and 1 or -1))
end

function Raid.Sessions()
	return usage().sessions
end

-- Average use of an item over your last nights in a raid (nil if never logged there).
function Raid.AverageUse(raidKey, itemID, nights)
	nights = nights or 5
	local total, count = 0, 0
	local list = usage().sessions
	for i = #list, 1, -1 do
		local s = list[i]
		if s.raid == raidKey then
			total, count = total + (s.items[itemID] or 0), count + 1
			if count >= nights then
				break
			end
		end
	end
	if count == 0 then
		return nil
	end
	return total / count, count
end

function Raid.SessionLines(limit)
	local lines = {}
	local list = usage().sessions
	for i = #list, math.max(1, #list - (limit or 5) + 1), -1 do
		local s = list[i]
		local parts = {}
		for id, n in pairs(s.items) do
			parts[#parts + 1] = { name = (ns.Database and ns.Database.Name(id)) or ("item " .. id), n = n }
		end
		table.sort(parts, function(a, b)
			return a.n > b.n or (a.n == b.n and a.name < b.name)
		end)
		local items = {}
		for _, p in ipairs(parts) do
			items[#items + 1] = p.n .. "x " .. p.name
		end
		local raid = s.raid and ns.RaidByKey(s.raid)
		lines[#lines + 1] = string.format("%s, %s: %s", date and date("%d %b %H:%M", s.start) or "?",
			raid and raid.name or tostring(s.name or "instance"), #items > 0 and table.concat(items, ", ") or "nothing used")
	end
	return lines
end

function Raid.ClearLog()
	usage().sessions = {}
end

-------------------------------------------------------------------------------------------
-- Wiring
-------------------------------------------------------------------------------------------
do -- bag changes: wrap the bag scan so every scan is compared with the last one
	local scan = ns.ScanBags
	ns.ScanBags = function(...)
		local before = ns.bagCounts
		scan(...)
		if before and next(before) then
			Raid.LogBagChange(before, ns.bagCounts)
		end
	end
end

local BUSY_TYPES = {}
if Enum and Enum.PlayerInteractionType then
	for _, k in ipairs({ "Merchant", "Banker", "MailInfo", "TradePartner", "Auctioneer", "GuildBanker", "ItemUpgrade" }) do
		if Enum.PlayerInteractionType[k] then
			BUSY_TYPES[Enum.PlayerInteractionType[k]] = true
		end
	end
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "READY_CHECK", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
	"TRADE_SHOW", "TRADE_CLOSED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD" }) do
	pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, event, arg1)
	if event == "READY_CHECK" then
		Raid.OnReadyCheck(arg1)
	elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
		if BUSY_TYPES[arg1] then
			Raid.SetBusy(true)
		end
	elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
		if BUSY_TYPES[arg1] then
			Raid.SetBusy(false)
		end
	elseif event == "TRADE_SHOW" then
		Raid.SetBusy(true)
	elseif event == "TRADE_CLOSED" then
		Raid.SetBusy(false)
	elseif event == "PLAYER_ENTERING_WORLD" then
		busy = 0 -- loading screens close every window
	elseif event == "PLAYER_LOGIN" then
		if C_Timer.NewTicker then
			C_Timer.NewTicker(20, Raid.CheckExpiry)
		end
	end
end)
