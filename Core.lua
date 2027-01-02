-- ConsumePrep: saved data, spec detection, item counts, quantity planning, Auctionator export,
-- text import/export. Forever runs the retail engine: only namespaced APIs are used here.
local ADDON, ns = ...

ns.CALLER_ID = ADDON
local issecretvalue = issecretvalue or function()
	return false
end
local CHAT_PREFIX = "|cff33ff99ConsumePrep|r: "

function ns.Print(...)
	local msg = CHAT_PREFIX .. string.format(...)
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage(msg)
	else
		print(msg)
	end
end

-------------------------------------------------------------------------------------------
-- Saved variables
-------------------------------------------------------------------------------------------
local DEFAULT_SETTINGS = {
	showCamp = true,
	hours = 3,
	buffer = 0,
	subtractOwned = true,
	countBank = true,
	countAlts = true,
	listName = "ConsumePrep",
	readyAlert = true,
	readyCheckSelf = true, -- on a ready check, tell me what I'm missing
	readyCheckReport = "group", -- when I start one: "group" (post who's missing buffs), "me" (print it), "off"
	expiryWarn = true,
	expiryWarnMin = 3,
	usageLog = true,
	hideDisabled = false,
	uiScale = 1,
	learnTooltips = true,
	hideProfItems = true,
	hideHighLevel = true,
	levelNotify = true,
	whatsNewPopup = true,
	updateNotice = true,
	bosses = 8,
	showTracker = true,
	trackerShow = "always", -- "always" | "instance" (in instances or a group) | "missing"
	trackerHideCombat = false,
	trackerLocked = false,
	showMinimap = true,
	checkRaid = "HS",
}

local function copyDefaults(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then
			if type(v) == "table" then
				dst[k] = {}
				copyDefaults(dst[k], v)
			else
				dst[k] = v
			end
		end
	end
end

-- Keys that belong to a profile; everything else in ConsumePrepDB is shared (inventory data,
-- learned item info, window positions).
local PROFILE_KEYS = {
	settings = true, categories = true, custom = true, nextCustom = true, nextCategory = true,
	overrides = true, specs = true, collapsed = true, raidExpanded = true,
}
-- Display settings that stay the same when you switch profile.
local DISPLAY_SETTINGS = { "showTracker", "trackerShow", "trackerHideCombat", "trackerLocked", "showMinimap", "checkRaid", "uiScale" }

local function initProfile(p)
	p.settings = p.settings or {}
	-- the old "Text size" becomes the window size (text and layout now grow together)
	if p.settings.fontScale and p.settings.uiScale == nil then
		p.settings.uiScale = p.settings.fontScale
	end
	p.settings.fontScale = nil
	copyDefaults(p.settings, DEFAULT_SETTINGS)
	p.settings.raidFilter = p.settings.raidFilter or {}
	p.settings.raidHours = p.settings.raidHours or {}
	p.settings.raidDeaths = p.settings.raidDeaths or {}
	for _, raid in ipairs(ns.CONTEXTS) do
		-- deaths replace the old attempts count: attempts above the boss count were wipes
		if p.settings.raidDeaths[raid.key] == nil then
			local old = p.settings.raidBosses and p.settings.raidBosses[raid.key]
			p.settings.raidDeaths[raid.key] = old and math.max(0, old - (raid.bosses or 0)) or 0
		end
		if p.settings.raidFilter[raid.key] == nil and not raid.activity then
			p.settings.raidFilter[raid.key] = true
		end
		p.settings.raidHours[raid.key] = p.settings.raidHours[raid.key] or raid.hours
	end
	if not p.categories then
		p.categories = {}
		for _, c in ipairs(ns.DEFAULT_CATEGORIES) do
			p.categories[#p.categories + 1] = { key = c.key, name = c.name }
		end
	end
	if not p.campCategory then
		p.campCategory = true
		local has, at = false, #p.categories + 1
		for i, c in ipairs(p.categories) do
			has = has or c.key == "CAMP"
			if c.key == "OTHER" then
				at = i
			end
		end
		if not has then
			table.insert(p.categories, at, { key = "CAMP", name = "Camp" })
		end
	end
	if not p.reagentCategory then
		p.reagentCategory = true
		local has, at = false, #p.categories + 1
		for i, c in ipairs(p.categories) do
			has = has or c.key == "REAGENT"
			if c.key == "AMMO" or (c.key == "CAMP" and at > i) or (c.key == "OTHER" and at > i) then
				at = math.min(at, i)
			end
		end
		if not has then
			table.insert(p.categories, at, { key = "REAGENT", name = "Class Reagents" })
		end
	end
	local hasOther = false
	for _, c in ipairs(p.categories) do
		hasOther = hasOther or c.key == "OTHER"
	end
	if not hasOther then
		p.categories[#p.categories + 1] = { key = "OTHER", name = "Other" }
	end
	p.custom = p.custom or {}
	p.nextCustom = p.nextCustom or 1
	p.nextCategory = p.nextCategory or 1
	p.overrides = p.overrides or {}
	p.specs = p.specs or {}
	p.collapsed = p.collapsed or {}
	-- Raid Ready sections start collapsed; only expanded ones are stored
	p.raidExpanded = p.raidExpanded or {}
end

-- ns.db reads profile keys from the active profile and the rest from the shared root.
local dbProxy = setmetatable({}, {
	__index = function(_, k)
		if PROFILE_KEYS[k] then
			return ns.profile[k]
		end
		return ns.root[k]
	end,
	__newindex = function(_, k, v)
		if PROFILE_KEYS[k] then
			ns.profile[k] = v
		else
			ns.root[k] = v
		end
	end,
})

local function deepCopyProfile(v)
	if type(v) ~= "table" then
		return v
	end
	local t = {}
	for k, x in pairs(v) do
		t[k] = deepCopyProfile(x)
	end
	return t
end

local function activateProfile(name)
	ns.profile = ns.root.profiles[name]
	initProfile(ns.profile)
	ns.cdb.profile = name
end

function ns.InitDB()
	ConsumePrepDB = ConsumePrepDB or {}
	local db = ConsumePrepDB
	db.version = db.version or 1
	db.profiles = db.profiles or {}
	-- data saved before profiles existed becomes the "Default" profile
	if not db.profiles.Default then
		local p = {}
		for k in pairs(PROFILE_KEYS) do
			p[k] = db[k]
		end
		db.profiles.Default = p
	end
	for k in pairs(PROFILE_KEYS) do
		db[k] = nil
	end
	db.learned = db.learned or {}
	db.learned.dur = db.learned.dur or {}
	db.learned.charges = db.learned.charges or {}
	db.learned.ids = db.learned.ids or {}
	db.learned.aura = db.learned.aura or {}
	db.learned.auraDur = db.learned.auraDur or {}
	if ns.CleanLearnedAuras then
		ns.CleanLearnedAuras(db.learned)
	end
	db.learned.prof = db.learned.prof or {}
	db.learned.bop = db.learned.bop or {}
	db.learned.items = db.learned.items or {}
	db.learned.recipes = db.learned.recipes or {}
	db.chars = db.chars or {}

	ConsumePrepCharDB = ConsumePrepCharDB or {}
	local cdb = ConsumePrepCharDB
	if cdb.auto == nil then
		cdb.auto = true
	end
	ns.root, ns.cdb = db, cdb
	ns.MigrateLists(db)
	-- a profile renamed on another character: follow the rename
	local name, hops = cdb.profile, 0
	while name and not db.profiles[name] and db.profileRenames and db.profileRenames[name] and hops < 20 do
		name, hops = db.profileRenames[name], hops + 1
	end
	name = db.profiles[name or ""] and name or "Default"
	-- each character gets its own profile, starting as a copy of Default, so a choice made on
	-- one character (Leveling, a list change) doesn't change the others. Picking Default (or any profile) later sticks.
	if not cdb.ownProfile then
		local me, surname = nil, nil
		if UnitName then
			me, surname = UnitName("player")
		end
		if me and me ~= "" and me ~= _G.UNKNOWNOBJECT then
			-- named like the character: "Rage Problem" (Forever has surnames)
			local own = (type(surname) == "string" and surname ~= "") and (me .. " " .. surname) or me
			if #own > 40 then
				own = me
			end
			if not db.profiles[own] then
				db.profiles[own] = deepCopyProfile(db.profiles.Default)
			end
			if db.profileRenames then
				db.profileRenames[own] = nil
			end
			if cdb.profile == nil or name == "Default" then
				name = own
			end
			cdb.ownProfile = true
		end
	end
	activateProfile(name)
	ns.db = dbProxy
end

-- One-time changes to saved lists when a default changes. Each runs once per account.
-- Adds a new default item, unticked, to saved lists of specs whose defaults now include it.
local function addNewDefault(key)
	return function(state, specKey)
		if state.items[key] or not specKey then
			return
		end
		for _, e in ipairs(ns.BuildDefaultProfile(specKey)) do
			if e.key == key then
				state.nextPos = state.nextPos or 1
				state.items[key] = { on = false, pos = state.nextPos }
				state.nextPos = state.nextPos + 1
				return
			end
		end
	end
end

-- Saved per-hour amounts of items that are now planned per boss: rate r per hour becomes about
-- r/2 per boss (rounded to halves), unless you had chosen the mode yourself.
local function rateToPerBoss(entry, key)
	local item = ns.ITEMS[key]
	if not entry or not item or item.mode ~= "perBoss" or entry.mode or entry.rate == nil then
		return
	end
	entry.perBoss = math.max(0.5, math.floor(entry.rate + 0.5) / 2)
	entry.rate = nil
end

local MIGRATIONS = {
	-- Fury's stone had a fixed x2; dual wielding is counted per hand now
	furyAutoHands = function(state, specKey)
		local e = state.items["18262"]
		if specKey == "WARRIOR_FURY" and e and e.mult == 2 then
			e.mult = nil
		end
	end,
	levelingRows = function(state, specKey)
		if not specKey then
			return
		end
		for _, e in ipairs(ns.BuildDefaultProfile(specKey)) do
			if ns.ITEMS[e.key] and ns.ITEMS[e.key].ladder and not state.items[e.key] then
				state.nextPos = state.nextPos or 1
				state.items[e.key] = { on = e.on, pos = state.nextPos }
				state.nextPos = state.nextPos + 1
			end
		end
	end,
	campItems = function(state, specKey)
		for _, key in ipairs(ns.CAMP_KEYS) do
			addNewDefault(key)(state, specKey)
		end
	end,
	greaterStrengthTanks = addNewDefault("9206"),
	-- WoWSims' picks that weren't on the lists yet: added unticked, your ticks stay
	wowsimsItems = function(state, specKey)
		for _, id in ipairs(ns.WOWSIMS[specKey] or {}) do
			addNewDefault(tostring(id))(state, specKey)
		end
	end,
	newIntScrollsStones = function(state, specKey)
		for _, key in ipairs({ "9179", "10308", "10306", "10307", "9421", "23123" }) do
			addNewDefault(key)(state, specKey)
		end
	end,
	-- Brilliant oils aren't in WoW Forever yet: lists that ticked one get the oil you can buy
	foreverOils = function(state, specKey)
		if not specKey then
			return
		end
		for brilliant, now in pairs({ ["20749"] = "20750", ["20748"] = "20747" }) do
			local b = state.items[brilliant]
			local inDefaults = false
			for _, e in ipairs(ns.BuildDefaultProfile(specKey)) do
				inDefaults = inDefaults or e.key == now
			end
			if inDefaults and not state.items[now] then
				state.nextPos = state.nextPos or 1
				state.items[now] = { on = b ~= nil and b.on ~= false, pos = b and b.pos and (b.pos - 0.5) or state.nextPos }
				state.nextPos = state.nextPos + 1
				if b and b.on ~= false then
					b.on = false
				end
			end
		end
	end,
	-- class reagents arrive on existing lists the way a new list gets them
	classReagents = function(state, specKey)
		local spec = specKey and ns.SPECS[specKey]
		for _, e in ipairs(spec and ns.CLASS_REAGENT_DEFAULTS[spec.class] or {}) do
			if ns.ITEMS[e.key] and not state.items[e.key] then
				state.nextPos = state.nextPos or 1
				state.items[e.key] = { on = e.on, pos = state.nextPos }
				state.nextPos = state.nextPos + 1
			end
		end
	end,
	perBoss = function(state)
		for key, entry in pairs(state.items) do
			rateToPerBoss(entry, key)
		end
		for _, overrides in pairs(state.raidOverrides or {}) do
			for key, entry in pairs(overrides) do
				rateToPerBoss(entry, key)
			end
		end
	end,
	-- Flasks of the Titans, Distilled Wisdom, Supreme Power and Chromatic Resistance work in every
	-- raid: the old lists limited them to Onyxia. A raid's own flask still wins in that raid.
	generalFlasks = function(state)
		for _, key in ipairs({ "13510", "13511", "13512", "13513" }) do
			local e = state.items[key]
			if e and type(e.raids) == "table" then
				local n, ony = 0, false
				for k, v in pairs(e.raids) do
					if v then
						n = n + 1
						ony = ony or k == "ONY"
					end
				end
				if n == 1 and ony then
					e.raids = nil
				end
			end
		end
	end,
	-- Juju Ember and the fire / nature protection potions lost their raid limits (they work
	-- anywhere). Where they were ticked, they stay ticked for the raids they were planned for.
	resistNoLimit = function(state)
		local was = { ["12455"] = { "ONY" }, ["13457"] = { "ONY" }, ["13458"] = { "BD", "HS" } }
		for key, raids in pairs(was) do
			local e = state.items[key]
			if e and e.on ~= false and not (type(e.raids) == "table" and next(e.raids)) then
				e.on = false
				state.raidOverrides = state.raidOverrides or {}
				for _, r in ipairs(raids) do
					state.raidOverrides[r] = state.raidOverrides[r] or {}
					local o = state.raidOverrides[r][key] or {}
					if o.on == nil then
						o.on = true
					end
					state.raidOverrides[r][key] = o
				end
			end
		end
	end,
	-- Troll's Blood Elixir (3826) replaces Major Troll's Blood Elixir (20004) as the default:
	-- it takes over Major's tick, place and raid changes; Major stays listed, unticked.
	trollsBlood = function(state)
		local major = state.items["20004"]
		if not major or state.items["3826"] then
			return
		end
		local entry = {}
		for k, v in pairs(major) do
			entry[k] = v
		end
		state.items["3826"] = entry
		major.on = false
		major.pos = (major.pos or 0) + 0.5
		for _, overrides in pairs(state.raidOverrides or {}) do
			if overrides["20004"] then
				overrides["3826"] = overrides["20004"]
				overrides["20004"] = nil
			end
		end
	end,
}

function ns.MigrateLists(db)
	db.migrations = db.migrations or {}
	for name, fn in pairs(MIGRATIONS) do
		if not db.migrations[name] then
			for _, profile in pairs(db.profiles) do
				for specKey, state in pairs(profile.specs or {}) do
					fn(state, specKey)
				end
			end
			db.migrations[name] = true
		end
	end
	-- the ready check report was "me" before 0.7.0 shipped: post to the group instead
	if not db.migrations.readyCheckGroup then
		for _, profile in pairs(db.profiles) do
			if profile.settings and profile.settings.readyCheckReport == "me" then
				profile.settings.readyCheckReport = "group"
			end
		end
		db.migrations.readyCheckGroup = true
	end
end

-------------------------------------------------------------------------------------------
-- Profiles: named setups (lists, raid changes, categories, custom items, planning settings).
-- Each character remembers its profile.
-------------------------------------------------------------------------------------------
local function deepCopy(v)
	if type(v) ~= "table" then
		return v
	end
	local t = {}
	for k, x in pairs(v) do
		t[k] = deepCopy(x)
	end
	return t
end

function ns.CurrentProfile()
	return ns.cdb.profile
end

function ns.ProfileNames()
	local names = {}
	for name in pairs(ns.root.profiles) do
		names[#names + 1] = name
	end
	table.sort(names, function(a, b)
		if a == "Default" or b == "Default" then
			return a == "Default"
		end
		return strlower(a) < strlower(b)
	end)
	return names
end

local function cleanName(name)
	name = strtrim(tostring(name or ""))
	if name == "" or #name > 40 then
		return nil, "Enter a name (up to 40 characters)."
	end
	return name
end

local function afterProfileChange(oldSettings)
	if oldSettings then
		for _, k in ipairs(DISPLAY_SETTINGS) do
			ns.profile.settings[k] = oldSettings[k]
		end
	end
	ns.InvalidateSpec()
	if ns.ResetConsumableIndex then
		ns.ResetConsumableIndex()
	end
	ns.UpdateWidgets()
end

-- Switches to a profile, creating it with defaults if it doesn't exist.
function ns.SetProfile(name)
	local clean, err = cleanName(name)
	if not clean then
		return false, err
	end
	local old = ns.profile.settings
	if not ns.root.profiles[clean] and ns.root.profileRenames then
		ns.root.profileRenames[clean] = nil -- a new profile takes the old name
	end
	ns.root.profiles[clean] = ns.root.profiles[clean] or {}
	activateProfile(clean)
	afterProfileChange(old)
	return true
end

function ns.CopyProfile(newName, fromName)
	local clean, err = cleanName(newName)
	if not clean then
		return false, err
	end
	if ns.root.profiles[clean] then
		return false, "A profile with that name already exists."
	end
	ns.root.profiles[clean] = deepCopy(ns.root.profiles[fromName or ns.cdb.profile])
	if ns.root.profileRenames then
		ns.root.profileRenames[clean] = nil -- the name is taken again
	end
	return ns.SetProfile(clean)
end

function ns.RenameProfile(oldName, newName)
	local clean, err = cleanName(newName)
	if not clean then
		return false, err
	end
	if oldName == "Default" then
		return false, "The Default profile can't be renamed."
	end
	if ns.root.profiles[clean] then
		return false, "A profile with that name already exists."
	end
	ns.root.profiles[clean] = ns.root.profiles[oldName]
	ns.root.profiles[oldName] = nil
	-- other characters on the old name follow it when they log in
	ns.root.profileRenames = ns.root.profileRenames or {}
	ns.root.profileRenames[oldName] = clean
	ns.root.profileRenames[clean] = nil
	if ns.cdb.profile == oldName then
		ns.cdb.profile = clean
	end
	return true
end

-- Other characters still using a deleted profile fall back to Default when they log in.
function ns.DeleteProfile(name)
	if name == "Default" then
		return false, "The Default profile can't be deleted."
	end
	if name == ns.cdb.profile then
		return false, "Switch to another profile first."
	end
	ns.root.profiles[name] = nil
	return true
end

-- Resets the active profile to defaults (other profiles are untouched).
-- Window, tracker and minimap layout plus remembered picks (tabs, raid, list view).
local LAYOUT_KEYS = { "frameSize", "framePos", "trackerPos", "minimapAngle", "lastTab", "lastSettingsTab",
	"readyRaid", "readyLastRaid", "prepView" }
function ns.ResetLayout()
	for _, k in ipairs(LAYOUT_KEYS) do
		ns.root[k] = nil
	end
end

-- Everything in the profile goes back to defaults, including display settings (tracker,
-- minimap, text size) and the window / tracker sizes and positions.
function ns.ResetProfile()
	local name = ns.cdb.profile
	ns.root.profiles[name] = {}
	ns.ResetLayout()
	activateProfile(name)
	afterProfileChange(nil)
end

-- Factory reset: lists, categories, custom items, settings and the chosen spec go back to
-- defaults. Inventory data (bank snapshots, alt records, learned item IDs) is kept because it
-- isn't configuration and the bank can only be re-read at a banker.
function ns.ResetAll()
	local keep = ConsumePrepDB and {
		chars = ConsumePrepDB.chars,
		ids = ConsumePrepDB.learned and ConsumePrepDB.learned.ids,
	} or {}
	ConsumePrepDB = { chars = keep.chars, learned = { ids = keep.ids } }
	ConsumePrepCharDB = nil
	ns.InitDB()
	ns.InvalidateSpec()
	if ns.ResetConsumableIndex then
		ns.ResetConsumableIndex()
	end
end

-- Removes one raid's changes for a spec, or for every spec when specKey is nil.
function ns.ResetRaidChanges(raidKey, specKey)
	for key, state in pairs(ns.db.specs) do
		if (not specKey or key == specKey) and state.raidOverrides then
			state.raidOverrides[raidKey] = nil
		end
	end
end

-- Puts one category of a spec's list back to the defaults (items, ticks, amounts, raid changes).
local function presetRaidTicks(state, e)
	for _, r in ipairs(e.raidOn or {}) do
		state.raidOverrides = state.raidOverrides or {}
		state.raidOverrides[r] = state.raidOverrides[r] or {}
		state.raidOverrides[r][e.key] = { on = true }
	end
end

function ns.ResetSpecCategory(specKey, catKey)
	local state = ns.GetSpecState(specKey)
	local function clearItem(key)
		state.items[key] = nil
		for _, overrides in pairs(state.raidOverrides or {}) do
			overrides[key] = nil
		end
	end
	for key in pairs(state.items) do
		local def = ns.GetDef(key)
		if def and def.cat == catKey then
			clearItem(key)
		end
	end
	for _, e in ipairs(ns.BuildDefaultProfile(specKey)) do
		local def = ns.GetDef(e.key)
		if def and def.cat == catKey then
			clearItem(e.key)
			local entry = {}
			for k, v in pairs(e) do
				if k ~= "key" and k ~= "raidOn" then
					entry[k] = v
				end
			end
			presetRaidTicks(state, e)
			entry.pos = state.nextPos
			state.nextPos = state.nextPos + 1
			state.items[e.key] = entry
		end
	end
end

function ns.UpdateWidgets()
	if ns.Tracker then
		ns.Tracker.Update()
	end
	if ns.MinimapButton then
		ns.MinimapButton.Update()
	end
end

-- The ConsumePrep raid you're inside, by instance ID (any client language). Raids without a
-- built-in ID are learned once: from the English zone name, or from the raid you pick while inside.
function ns.InstanceRaidKey()
	local name, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
	if instanceType ~= "raid" then
		return nil
	end
	if type(instanceID) == "number" and not issecretvalue(instanceID) then
		for _, raid in ipairs(ns.RAIDS) do
			for _, id in ipairs(raid.instanceIDs or {}) do
				if id == instanceID then
					return raid.key
				end
			end
		end
		local learned = ns.root and ns.root.instances and ns.root.instances[instanceID]
		if learned and ns.RaidByKey(learned) then
			return learned
		end
	end
	if name and not issecretvalue(name) then
		local lname = strlower(name)
		for _, raid in ipairs(ns.RAIDS) do
			if lname:find(raid.match, 1, true) then
				ns.LearnInstance(raid.key)
				return raid.key
			end
		end
	end
	return nil, instanceID
end

-- Remembers the raid instance you're in as this raid (account wide).
function ns.LearnInstance(raidKey)
	local _, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
	if instanceType ~= "raid" or type(instanceID) ~= "number" or issecretvalue(instanceID) or not ns.root then
		return
	end
	for _, raid in ipairs(ns.RAIDS) do
		if raid.key == raidKey then
			ns.root.instances = ns.root.instances or {}
			ns.root.instances[instanceID] = raidKey
		end
	end
end

-- Picking a raid while inside a raid ConsumePrep doesn't recognise teaches it that instance.
function ns.PickedRaidInside(raidKey)
	if not ns.InstanceRaidKey() then
		ns.LearnInstance(raidKey)
	end
end

-- What to check buffs against: the raid you're in (or Dungeons in a dungeon, PvP in a
-- battleground or arena), else the one picked on the Check tab.
function ns.CheckRaidKey()
	local _, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
	-- a raid you picked while inside this instance wins over the automatic choice
	local pick = ns.insidePick
	if pick and instanceID and pick.instance == instanceID and instanceType ~= "none" and ns.ContextEnabled(pick.key) then
		return pick.key, false
	end
	if instanceType == "raid" and ns.GroupEnabled("RAID") then
		local key = ns.InstanceRaidKey()
		if key then
			return key, true
		end
	elseif instanceType == "party" and ns.GroupEnabled("DUNGEON") then
		return "DUNGEON", true
	elseif (instanceType == "pvp" or instanceType == "arena") and ns.GroupEnabled("PVP") then
		return "PVP", true
	end
	local key = ns.db.settings.checkRaid or "HS"
	if not ns.ContextEnabled(key) then
		local first = ns.ActiveContexts()[1]
		key = first and first.key or key
	end
	return key, false
end

-------------------------------------------------------------------------------------------
-- Categories
-------------------------------------------------------------------------------------------
function ns.EnsureOtherCategory()
	local cats = ns.db.categories
	for _, c in ipairs(cats) do
		if c.key == "OTHER" then
			return
		end
	end
	cats[#cats + 1] = { key = "OTHER", name = "Other" }
end

function ns.GetCategory(key)
	for i, c in ipairs(ns.db.categories) do
		if c.key == key then
			return c, i
		end
	end
end

function ns.FindCategoryByName(name)
	local lname = strlower(strtrim(name or ""))
	for _, c in ipairs(ns.db.categories) do
		if strlower(c.name) == lname then
			return c
		end
	end
end

function ns.AddCategory(name)
	name = strtrim(name or "")
	if name == "" then
		return
	end
	local existing = ns.FindCategoryByName(name)
	if existing then
		return existing
	end
	local key = "CUSTOM" .. ns.db.nextCategory
	ns.db.nextCategory = ns.db.nextCategory + 1
	local cat = { key = key, name = name }
	-- keep "Other" last
	local cats = ns.db.categories
	local _, otherIndex = ns.GetCategory("OTHER")
	table.insert(cats, otherIndex or (#cats + 1), cat)
	return cat
end

function ns.RenameCategory(key, name)
	local cat = ns.GetCategory(key)
	name = strtrim(name or "")
	if cat and name ~= "" then
		cat.name = name
	end
end

function ns.MoveCategory(key, delta)
	local cats = ns.db.categories
	local _, i = ns.GetCategory(key)
	local j = i and (i + delta)
	if i and j >= 1 and j <= #cats then
		cats[i], cats[j] = cats[j], cats[i]
	end
end

-- Deleting a category moves its items to "Other" (items are never lost).
function ns.DeleteCategory(key)
	if key == "OTHER" then
		return
	end
	local _, i = ns.GetCategory(key)
	if not i then
		return
	end
	table.remove(ns.db.categories, i)
	for _, def in pairs(ns.db.custom) do
		if def.cat == key then
			def.cat = "OTHER"
		end
	end
	for itemKey, ov in pairs(ns.db.overrides) do
		if ov.cat == key then
			ov.cat = "OTHER"
		end
	end
	for itemKey, def in pairs(ns.ITEMS) do
		if def.cat == key then
			ns.db.overrides[itemKey] = ns.db.overrides[itemKey] or {}
			ns.db.overrides[itemKey].cat = "OTHER"
		end
	end
end

function ns.ResetCategories()
	ns.db.categories = {}
	for _, c in ipairs(ns.DEFAULT_CATEGORIES) do
		ns.db.categories[#ns.db.categories + 1] = { key = c.key, name = c.name }
	end
	for _, ov in pairs(ns.db.overrides) do
		ov.cat = nil
	end
	for _, def in pairs(ns.db.custom) do
		if not ns.GetCategory(def.cat) then
			def.cat = "OTHER"
		end
	end
end

-------------------------------------------------------------------------------------------
-- Item definitions (shared across specs): built-in + custom, with global overrides for
-- name / id / category. Planning numbers live per spec (see spec entries).
-------------------------------------------------------------------------------------------
local DEF_FIELDS = { "name", "id", "cat", "note" }
local PLAN_FIELDS = { "mode", "dur", "charges", "mult", "rate", "fixed", "perBoss", "trash", "persist", "raids", "stack", "pick", "hand" }
ns.PLAN_FIELDS = PLAN_FIELDS

function ns.GetDef(key)
	local base = ns.ITEMS[key] or ns.db.custom[key]
	if not base then
		return nil
	end
	local def = {}
	for k, v in pairs(base) do
		def[k] = v
	end
	local ov = ns.db.overrides[key]
	if ov then
		for _, f in ipairs(DEF_FIELDS) do
			if ov[f] ~= nil then
				def[f] = ov[f]
			end
		end
	end
	def.key = key
	def.builtin = ns.ITEMS[key] ~= nil
	if base.ladder then
		local rung = ns.LadderRung(base.ladder)
		def.ladderName = base.name
		if rung then
			def.id, def.name = rung[1], rung[3]
			def.minLevel = base.ladder.spellLevels and rung[2] or ns.ItemMinLevel(rung[1], rung[2])
			local same = ns.ITEMS[tostring(rung[1])]
			if same and same.stack then
				def.stack, def.alsoStack = same.stack, same.alsoStack
			end
		else
			local first = base.ladder.rungs[1]
			def.minLevel = base.ladder.spellLevels and first[2] or ns.ItemMinLevel(first[1], first[2])
		end
	end
	if not def.id then
		def.id = ns.LookupItemID(def.name)
	end
	if not ns.GetCategory(def.cat) then
		def.cat = "OTHER"
	end
	if not def.cd and def.name and strlower(def.name):find("potion", 1, true) then
		def.cd = "potion"
	end
	return def
end

function ns.IsBuiltin(key)
	return ns.ITEMS[key] ~= nil
end

function ns.SetDefFields(key, fields)
	if ns.ITEMS[key] then
		local ov = ns.db.overrides[key] or {}
		for _, f in ipairs(DEF_FIELDS) do
			if fields[f] ~= nil then
				ov[f] = fields[f]
				if ov[f] == ns.ITEMS[key][f] then
					ov[f] = nil
				end
			end
		end
		ns.db.overrides[key] = next(ov) and ov or nil
	elseif ns.db.custom[key] then
		for _, f in ipairs(DEF_FIELDS) do
			if fields[f] ~= nil then
				ns.db.custom[key][f] = fields[f]
			end
		end
	end
end

function ns.CreateCustomItem(fields)
	local key = "c" .. ns.db.nextCustom
	ns.db.nextCustom = ns.db.nextCustom + 1
	local def = {
		name = fields.name or "Unnamed item",
		id = fields.id,
		cat = fields.cat or "OTHER",
		note = fields.note,
		mode = fields.mode or "fixed",
		dur = fields.dur or 60,
		fixed = fields.fixed or 1,
		rate = fields.rate or 1,
		perBoss = fields.perBoss or 1,
		trash = fields.trash or 0,
		stack = fields.stack, -- its Coverage slot (stacking group)
		persist = fields.persist,
	}
	ns.db.custom[key] = def
	return key
end

-- Find a known item (built-in or custom) by ID or by name.
function ns.FindItemKey(id, name)
	if id then
		local key = tostring(id)
		if ns.ITEMS[key] then
			return key
		end
		for k, def in pairs(ns.db.custom) do
			if def.id == id then
				return k
			end
		end
	end
	if name then
		local lname = strlower(strtrim(name))
		for k, def in pairs(ns.ITEMS) do
			if strlower(def.name) == lname then
				return k
			end
			local live = ns.db.overrides[k] and ns.db.overrides[k].name
			if live and strlower(live) == lname then
				return k
			end
		end
		for k, def in pairs(ns.db.custom) do
			if def.name and strlower(def.name) == lname then
				return k
			end
		end
	end
end

-- Resolve a name to an item ID using everything the client and other addons know.
function ns.LookupItemID(name)
	if not name or name == "" then
		return nil
	end
	local lname = strlower(name)
	local learned = ns.db and ns.db.learned.ids[lname]
	if learned then
		return learned
	end
	local ok, id = pcall(function()
		return C_Item.GetItemInfoInstant(name)
	end)
	if ok and type(id) == "number" then
		return id
	end
	local fromDB = ns.Database and ns.Database.FindByName(name)
	if fromDB then
		return fromDB
	end
	-- SharedForeverUI2 ships a full Forever item-name catalog; use it if present.
	local catalog = _G.SharedForeverUI2_ItemCatalogNames
	if type(catalog) == "table" then
		ns.catalogIndex = ns.catalogIndex or nil
		if not ns.catalogIndex then
			ns.catalogIndex = {}
			for cid, cname in pairs(catalog) do
				local l = strlower(cname)
				-- prefer the lowest ID (the original item, not later copies)
				if not ns.catalogIndex[l] or cid < ns.catalogIndex[l] then
					ns.catalogIndex[l] = cid
				end
			end
		end
		return ns.catalogIndex[lname]
	end
end

-------------------------------------------------------------------------------------------
-- Spec state: which items are on a spec's list, on/off, and per-spec planning overrides.
-------------------------------------------------------------------------------------------
-- A preset entry's raidOn = { "ONY" }: unticked in General, ticked in those raids' lists.
function ns.GetSpecState(specKey)
	local state = ns.db.specs[specKey]
	if not state then
		state = { items = {}, nextPos = 1 }
		for _, e in ipairs(ns.BuildDefaultProfile(specKey)) do
			local entry = {}
			for k, v in pairs(e) do
				if k ~= "key" and k ~= "raidOn" then
					entry[k] = v
				end
			end
			presetRaidTicks(state, e)
			entry.pos = state.nextPos
			state.nextPos = state.nextPos + 1
			state.items[e.key] = entry
		end
		ns.db.specs[specKey] = state
	end
	return state
end

function ns.ResetSpec(specKey)
	ns.db.specs[specKey] = nil
	return ns.GetSpecState(specKey)
end

function ns.AddItemToSpec(specKey, key, on)
	local state = ns.GetSpecState(specKey)
	if not state.items[key] then
		state.items[key] = { on = on ~= false, pos = state.nextPos }
		state.nextPos = state.nextPos + 1
	end
	return state.items[key]
end

-- Drag and drop: moves an item into a category, optionally just before another item.
-- The category is shared by every spec; the order is this spec's.
function ns.MoveItemTo(specKey, key, catKey, beforeKey)
	local def = ns.GetDef(key)
	if not def then
		return false
	end
	if catKey and catKey ~= def.cat and ns.GetCategory(catKey) then
		ns.SetDefFields(key, { cat = catKey })
	end
	local state = ns.GetSpecState(specKey)
	local entry = ns.AddItemToSpec(specKey, key)
	local before = beforeKey and beforeKey ~= key and state.items[beforeKey]
	if before then
		entry.pos = (before.pos or 0) - 0.5
	else
		entry.pos = state.nextPos
		state.nextPos = state.nextPos + 1
	end
	-- renumber so positions stay whole numbers
	local keys = {}
	for k in pairs(state.items) do
		keys[#keys + 1] = k
	end
	table.sort(keys, function(a, b)
		local pa, pb = state.items[a].pos or 0, state.items[b].pos or 0
		if pa ~= pb then
			return pa < pb
		end
		return a < b
	end)
	for i, k in ipairs(keys) do
		state.items[k].pos = i
	end
	state.nextPos = #keys + 1
	return true
end

function ns.RemoveItemFromSpec(specKey, key)
	local state = ns.GetSpecState(specKey)
	state.items[key] = nil
	for _, overrides in pairs(state.raidOverrides or {}) do
		overrides[key] = nil
	end
	-- drop orphaned custom items
	if ns.db.custom[key] then
		for _, other in pairs(ns.db.specs) do
			if other.items[key] then
				return
			end
		end
		ns.db.custom[key] = nil
	end
end

-------------------------------------------------------------------------------------------
-- Per-raid overrides. The spec's list is the General list; each raid can change an item's
-- tick and planning values: state.raidOverrides[raidKey][itemKey] = { on =, dur =, ... }.
-- In a raid, an item limited to other raids (def.raids) starts unticked unless overridden.
-------------------------------------------------------------------------------------------
function ns.GetRaidOverrides(specKey, raidKey)
	local state = ns.GetSpecState(specKey)
	state.raidOverrides = state.raidOverrides or {}
	state.raidOverrides[raidKey] = state.raidOverrides[raidKey] or {}
	return state.raidOverrides[raidKey]
end

local RAID_FIELDS = { "on", "mode", "dur", "charges", "mult", "rate", "fixed", "perBoss", "trash", "persist", "pick", "hand" }

-- Sets raid-specific values; values equal to the General list are dropped.
function ns.SetRaidFields(specKey, raidKey, key, fields)
	local overrides = ns.GetRaidOverrides(specKey, raidKey)
	local o = overrides[key] or {}
	local general = ns.GetEffective(specKey, key, raidKey, true)
	for k, v in pairs(fields) do
		if v == "__nil" then
			o[k] = nil
		else
			o[k] = v
		end
	end
	if general then
		for _, f in ipairs(RAID_FIELDS) do
			-- a flask's tick is kept: it decides which flask wins in this raid (BuildPlan)
			if o[f] ~= nil and o[f] == general[f] and not (f == "on" and general.stack == "flask") then
				o[f] = nil
			end
		end
	end
	overrides[key] = next(o) and o or nil
end

function ns.ClearRaidOverride(specKey, raidKey, key)
	ns.GetRaidOverrides(specKey, raidKey)[key] = nil
end

function ns.ClearRaidOverrides(specKey, raidKey)
	local state = ns.GetSpecState(specKey)
	if state.raidOverrides then
		state.raidOverrides[raidKey] = nil
	end
end

function ns.CountRaidOverrides(specKey, raidKey)
	local n = 0
	for _ in pairs(ns.GetRaidOverrides(specKey, raidKey)) do
		n = n + 1
	end
	return n
end

-- Merged view: definition + per-spec planning values + learned tooltip data, plus the
-- raid's overrides when raidKey is given (generalOnly: General values as seen in that raid).
function ns.GetEffective(specKey, key, raidKey, generalOnly)
	local def = ns.GetDef(key)
	if not def then
		return nil
	end
	local entry = ns.GetSpecState(specKey).items[key] or {}
	local id = def.id
	if def.mode == "duration" and id then
		local measured = ns.db.learned.auraDur and ns.db.learned.auraDur[id]
		if measured then
			def.dur = measured
			def.durLearned = "buff"
		elseif ns.db.learned.dur[id] then
			def.dur = ns.db.learned.dur[id]
			def.durLearned = "tooltip"
		end
		if ns.db.learned.charges[id] then
			def.charges = ns.db.learned.charges[id]
		end
	end
	for _, f in ipairs(PLAN_FIELDS) do
		if entry[f] ~= nil then
			def[f] = entry[f]
			if f == "dur" then
				def.durLearned = false
			end
		end
	end
	-- stones and poisons go on both hands when the spec dual wields (unless you set a multiplier)
	if def.mult == nil and (def.stack == "weapon" or def.stack == "poison") and (tonumber(def.charges) or 1) <= 1
		and ns.SpecDualWields(specKey) then
		def.mult, def.multAuto = 2, true
	end
	def.on = entry.on ~= false
	def.pos = entry.pos or 9999
	if raidKey then
		def.on = def.on and ns.AppliesToRaids(def, { [raidKey] = true })
		def.generalOn = def.on
		local o = not generalOnly and ns.GetRaidOverrides(specKey, raidKey)[key]
		if o then
			for _, f in ipairs(RAID_FIELDS) do
				if o[f] ~= nil then
					def[f] = o[f]
					if f == "dur" then
						def.durLearned = false
					end
				end
			end
			def.overridden = o
		end
		def.raidView = raidKey
	end
	def.mode = def.mode or "fixed"
	def.mult = def.mult or 1
	def.charges = def.charges or 1
	ns.ApplyPick(def)
	return def
end

-- Alternatives: a row can use a weaker version of its item (entry.pick = that item's ID).
-- Everything else about the row stays the same: amounts, category, raid changes.
function ns.ApplyPick(def)
	local alts = ns.Alternatives and ns.Alternatives(def.id)
	def.alts = alts
	if not (alts and def.pick and def.pick ~= def.id) then
		def.pick = nil
		return
	end
	for _, id in ipairs(alts) do
		if id == def.pick then
			def.topID, def.topName = def.id, def.name
			def.id = id
			def.name = (ns.Database and ns.Database.Name(id)) or def.name
			def.picked = true
			def.minLevel = ns.ItemMinLevel(id, def.minLevel)
			return
		end
	end
	def.pick = nil
end

function ns.SetSpecFields(specKey, key, fields)
	local entry = ns.AddItemToSpec(specKey, key)
	for k, v in pairs(fields) do
		if v == "__nil" then
			entry[k] = nil
		else
			entry[k] = v
		end
	end
end

-------------------------------------------------------------------------------------------
-- WoWSims builds and exports
-------------------------------------------------------------------------------------------
-- Applies WoWSims picks to the spec's General list in place (amounts and raid changes kept).
local function applyPicksToSpec(specKey, ids)
	local state = ns.GetSpecState(specKey)
	local wrappers = {}
	for key, entry in pairs(state.items) do
		if ns.ITEMS[key] then
			wrappers[#wrappers + 1] = { key = key, on = entry.on ~= false, raids = entry.raids, ref = entry }
		end
	end
	table.sort(wrappers, function(a, b) return (a.ref.pos or 0) < (b.ref.pos or 0) end)
	local on, off = ns.ApplyWowSimsPicks(ns.SPECS[specKey], ids, wrappers, function(id, raids)
		local entry = ns.AddItemToSpec(specKey, tostring(id), true)
		entry.on = true
		if raids then
			entry.raids = raids
		end
	end)
	for _, w in ipairs(wrappers) do
		w.ref.on = w.on
	end
	return on, off
end

function ns.SetWowSimsBuild(specKey, buildKey)
	local st = ns.db.settings
	st.wowsimsBuild = st.wowsimsBuild or {}
	st.wowsimsBuild[specKey] = buildKey
	if st.wowsimsImport then
		st.wowsimsImport[specKey] = nil
	end
	return applyPicksToSpec(specKey, ns.WowSimsIDs(specKey))
end

local WS_FIELDS = { "flaskId", "foodId", "mhImbueId", "ohImbueId", "swapMhImbueId", "swapOhImbueId", "explosiveId",
	"conjuredId", "resourcePotId", "offensivePotId", "defensivePotId", "potId", "prepotId", "extraIds", "elixirIds",
	"battleElixirId", "guardianElixirId", "scrollIds", "miscIds" }

local function squash(name)
	return (strlower(name or ""):gsub("[^%w]", ""))
end

-- WoWSims names ("flask_of_natural_aggression", "r_o_i_d_s") to built-in items.
local nameIndex
local function idByWowSimsName(name)
	if not nameIndex then
		nameIndex = {}
		for key, def in pairs(ns.ITEMS) do
			if def.id and def.name then
				nameIndex[squash(def.name)] = def.id
			end
		end
	end
	return nameIndex[squash(name)]
end

-- The consumables in a WoWSims export: its JSON (Export > JSON) or its .siml text.
-- Returns the built-in item IDs found and how many entries weren't recognised.
function ns.ParseWowSims(text)
	text = text or ""
	local ids, seen, unknown = {}, {}, 0
	local function take(id)
		id = tonumber(id)
		if not id or id == 0 then
			return
		end
		if ns.ITEMS[tostring(id)] then
			if not seen[id] then
				seen[id] = true
				ids[#ids + 1] = id
			end
		else
			unknown = unknown + 1
		end
	end
	-- JSON: look only inside a "consumables" object when there is one
	local body = text
	local start = text:find('"consumables"%s*:%s*{')
	if start then
		local open = text:find("{", start, true)
		local depth, i = 0, open
		while i <= #text do
			local c = text:sub(i, i)
			if c == "{" then
				depth = depth + 1
			elseif c == "}" then
				depth = depth - 1
				if depth == 0 then
					break
				end
			end
			i = i + 1
		end
		body = text:sub(open, i)
	end
	local json = false
	for _, field in ipairs(WS_FIELDS) do
		for value in body:gmatch('"' .. field .. '"%s*:%s*([%d%[%], ]+)') do
			json = true
			for n in value:gmatch("%d+") do
				take(n)
			end
		end
	end
	if json then
		return ids, unknown
	end
	-- .siml: the indented lines under "consumables:"
	local inBlock = false
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		if line:match("^consumables:%s*$") then
			inBlock = true
		elseif inBlock then
			if line:match("^%S") then
				inBlock = false
			else
				local rest = line:gsub("^%s+", "")
				local first, values = rest:match("^([%w_]+)%s+(.*)$")
				-- "slot value, value" (the slot name comes first), or a continued "extra" line
				local slot = first and (first == "extra" or first == "elixir" or first:find("imbue$") or first:find("pot$")
					or first == "flask" or first == "food" or first == "conjured" or first == "explosive")
				if not slot then
					values = rest
				end
				for name in (values or ""):gmatch("([%w_]+)") do
					local id = idByWowSimsName(name)
					if id then
						take(id)
					else
						unknown = unknown + 1
					end
				end
			end
		end
	end
	return ids, unknown
end

function ns.LooksLikeWowSims(text)
	text = text or ""
	if text:find("^%s*siml %d") or text:find("\nconsumables:") then
		return true
	end
	if text:find("^%s*{") then
		for _, field in ipairs(WS_FIELDS) do
			if text:find('"' .. field .. '"', 1, true) then
				return true
			end
		end
	end
	return false
end

-- Pasted WoWSims export: becomes this spec's WoWSims picks, applied to its list.
function ns.ImportWowSims(specKey, text)
	local ids, unknown = ns.ParseWowSims(text)
	if #ids == 0 then
		return nil, unknown
	end
	local st = ns.db.settings
	st.wowsimsImport = st.wowsimsImport or {}
	st.wowsimsImport[specKey] = ids
	local on, off = applyPicksToSpec(specKey, ids)
	return { found = #ids, unknown = unknown, on = on, off = off }
end

function ns.ClearWowSimsImport(specKey)
	local st = ns.db.settings
	if st.wowsimsImport then
		st.wowsimsImport[specKey] = nil
	end
	return applyPicksToSpec(specKey, ns.WowSimsIDs(specKey))
end

-------------------------------------------------------------------------------------------
-- Class / spec detection
-------------------------------------------------------------------------------------------
local function specsForClass(classFile)
	for _, class in ipairs(ns.CLASSES) do
		if class.file == classFile then
			return class.specs
		end
	end
	return {}
end

-- Forever talents are the retail Traits system with three classic trees shown as groups;
-- Blizzard's own talent frame reads the points per tree via GetGroupCurrencyInfo.
local function readTreeSpending()
	local configID = C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_ClassTalents.GetActiveConfigID()
	if not configID and C_SpecializationInfo and C_SpecializationInfo.GetCombatConfigIDForSpecGroup then
		configID = C_SpecializationInfo.GetCombatConfigIDForSpecGroup(C_SpecializationInfo.GetActiveSpecGroup() or 1)
	end
	if not configID then
		return nil
	end
	local config = C_Traits.GetConfigInfo(configID)
	if not config or not config.treeIDs then
		return nil
	end
	local trees = {}
	for _, treeID in ipairs(config.treeIDs) do
		local displays = C_Traits.GetGroupDisplayInfoByTreeID(treeID) or {}
		if #displays > 0 then
			local groupIDs = {}
			for _, d in ipairs(displays) do
				groupIDs[#groupIDs + 1] = d.groupID
			end
			local spent = {}
			for _, gi in ipairs(C_Traits.GetGroupCurrencyInfo(configID, groupIDs) or {}) do
				local c = gi.currencyInfos and gi.currencyInfos[1]
				spent[gi.traitNodeGroupID] = c and c.spent or 0
			end
			for i, d in ipairs(displays) do
				trees[#trees + 1] = { index = i, name = d.displayName, spent = spent[d.groupID] or 0 }
			end
			break
		end
	end
	return trees
end

function ns.DetectSpec()
	local _, classFile = UnitClass("player")
	local specs = specsForClass(classFile)
	if #specs == 0 then
		return nil
	end
	local ok, trees = pcall(readTreeSpending)
	local best
	if ok and trees then
		for _, t in ipairs(trees) do
			if t.spent > 0 and (not best or t.spent > best.spent) then
				best = t
			end
		end
	end
	if best then
		local lname = strlower(best.name or "")
		local byName, byIndex
		for _, spec in ipairs(specs) do
			if not byName and lname ~= "" and strlower(spec.tree) == lname then
				byName = spec
			end
			if not byIndex and spec.index == best.index then
				byIndex = spec
			end
		end
		local found = byName or byIndex
		-- Druids: keep a manually chosen feral variant (bear vs cat) when the tree is feral.
		if found and ns.cdb.lastFeral and found.tree == "Feral Combat" then
			return ns.cdb.lastFeral
		end
		return found and found.key
	end
	return specs[1].key
end

local detectedAt = -100
function ns.InvalidateSpec()
	detectedAt = -100
end

function ns.GetCurrentSpec()
	if ns.cdb.auto or not ns.cdb.spec or not ns.SPECS[ns.cdb.spec] then
		local now = GetTime()
		if now - detectedAt > 5 or not ns.cdb.detected then
			detectedAt = now
			ns.cdb.detected = ns.DetectSpec() or ns.cdb.detected
		end
		return ns.cdb.detected or "WARRIOR_FURY"
	end
	return ns.cdb.spec
end

function ns.SetSpec(specKey)
	ns.InvalidateSpec()
	if specKey == nil then
		ns.cdb.auto = true
		ns.cdb.spec = nil
	else
		ns.cdb.auto = false
		ns.cdb.spec = specKey
		local spec = ns.SPECS[specKey]
		local _, classFile = UnitClass("player")
		if spec and spec.tree == "Feral Combat" and spec.class == classFile then
			ns.cdb.lastFeral = specKey
		end
	end
end

function ns.SpecLabel(specKey)
	local spec = ns.SPECS[specKey]
	if not spec then
		return "?"
	end
	return spec.className .. " - " .. spec.name
end

-------------------------------------------------------------------------------------------
-- Item names, icons and tooltip-learned durations
-------------------------------------------------------------------------------------------
local requested = {}

function ns.RequestItem(id)
	if id and not requested[id] then
		requested[id] = true
		if C_Item.RequestLoadItemDataByID then
			C_Item.RequestLoadItemDataByID(id)
		end
	end
end

function ns.ItemName(def)
	if def.id then
		local live = C_Item.GetItemNameByID and C_Item.GetItemNameByID(def.id)
		if live and live ~= "" then
			return live
		end
		ns.RequestItem(def.id)
	end
	return def.name
end

function ns.ItemIcon(def)
	if def.id and C_Item.GetItemIconByID then
		local icon = C_Item.GetItemIconByID(def.id)
		if icon then
			return icon
		end
	end
	return 134400 -- question mark
end

function ns.ItemQualityColor(def)
	if def.id and C_Item.GetItemQualityByID then
		local q = C_Item.GetItemQualityByID(def.id)
		if q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] then
			return ITEM_QUALITY_COLORS[q].hex
		end
	end
	return "|cffffffff"
end

local UNIT_MINUTES = {
	sec = 1 / 60, secs = 1 / 60, second = 1 / 60, seconds = 1 / 60,
	min = 1, mins = 1, minute = 1, minutes = 1,
	hr = 60, hrs = 60, hour = 60, hours = 60,
}

-- "Use:" in the client's language
local USE_PREFIX = strlower(type(ITEM_SPELL_TRIGGER_ONUSE) == "string" and ITEM_SPELL_TRIGGER_ONUSE or "Use:")

-- Parse "Use:" text for the buff duration in minutes and a "N Charges" line. The units are
-- English; on other clients durations come from the data and from the buffs you get instead.
-- Returns dur, charges, sure: sure = the duration came from a "... for 1 hour" phrase, which
-- names the buff's own duration. Other durations on the line ("lasts ...", notes) are only a guess.
function ns.ParseTooltipLines(lines)
	local forDur, anyDur, charges
	for _, text in ipairs(lines) do
		local lower = strlower(text)
		local n = lower:match("^(%d+) charges?$")
		if n then
			charges = tonumber(n)
		end
		if lower:find(USE_PREFIX, 1, true) == 1 then
			if not forDur then
				for num, unit in lower:gmatch("for (%d+%.?%d*)%s*(%a+)") do
					local m = UNIT_MINUTES[unit]
					if m and m >= 1 then -- ignore seconds-long effects ("stuns for 3 sec")
						forDur = tonumber(num) * m
						break
					end
				end
			end
			for num, unit in lower:gmatch("(%d+%.?%d*)%s*(%a+)") do
				local m = UNIT_MINUTES[unit]
				if m and m >= 1 and not anyDur then
					anyDur = tonumber(num) * m
				end
			end
		end
	end
	return forDur or anyDur, charges, forDur ~= nil
end

local learnedThisSession = {}
function ns.LearnFromTooltip(id)
	if not id or learnedThisSession[id] or not ns.db.settings.learnTooltips then
		return
	end
	if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then
		return
	end
	if C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(id) then
		ns.RequestItem(id)
		return
	end
	learnedThisSession[id] = true
	local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
	if not ok or not data or not data.lines then
		return
	end
	local lines = {}
	for _, line in ipairs(data.lines) do
		if line.leftText and not issecretvalue(line.leftText) then
			lines[#lines + 1] = line.leftText
		end
	end
	local dur, charges, sure = ns.ParseTooltipLines(lines)
	-- A built-in item already knows its duration; only a clear "for N" tooltip may change it.
	local builtin = ns.ITEMS[tostring(id)]
	if dur and (sure or not (builtin and builtin.dur)) then
		ns.db.learned.dur[id] = dur
	else
		ns.db.learned.dur[id] = nil
	end
	if charges then
		ns.db.learned.charges[id] = charges
	end
	local prof, rank = ns.ParseProfessionRequirement(lines)
	ns.db.learned.prof[id] = prof and { prof, rank } or nil
	ns.db.learned.bop[id] = ns.ParseSoulbound(lines) or nil
	return true
end

-------------------------------------------------------------------------------------------
-- Soulbound (Bind on Pickup) items can't be bought: they stay in plans and checks but are
-- never sent to Auctionator. Quest rewards can be sent as the quest's materials instead.
-------------------------------------------------------------------------------------------
local BOP_TEXT = { "binds when picked up", "soulbound", "quest item" }
function ns.ParseSoulbound(lines)
	local want = {}
	for _, g in ipairs({ "ITEM_BIND_ON_PICKUP", "ITEM_SOULBOUND", "ITEM_BIND_QUEST" }) do
		if type(_G[g]) == "string" then
			want[#want + 1] = strlower(_G[g])
		end
	end
	if #want == 0 then
		want = BOP_TEXT
	end
	for _, line in ipairs(lines) do
		local l = strlower(line or "")
		for _, w in ipairs(want) do
			if l == w then
				return true
			end
		end
	end
	return false
end

function ns.IsSoulbound(id)
	if not id then
		return false
	end
	local custom = ns.db.overrides[tostring(id)]
	if custom and custom.bop ~= nil then
		return custom.bop
	end
	-- conjured or reward items marked in the data (healthstones)
	local item = ns.ITEMS[tostring(id)]
	if item and item.bop ~= nil then
		return item.bop
	end
	if C_Item and C_Item.GetItemInfo then
		local ok, _, _, _, _, _, _, _, _, _, _, _, _, _, bindType = pcall(C_Item.GetItemInfo, id)
		if ok and type(bindType) == "number" and not issecretvalue(bindType) then
			return bindType == 1 or bindType == 4
		end
	end
	local known = ns.Database and ns.Database.Soulbound(id)
	if known ~= nil then
		return known
	end
	return ns.db.learned.bop[id] == true
end

-- What an item is made from: learned from your profession window, else built-in.
function ns.GetRecipe(id)
	return id and (ns.db.learned.recipes[id] or ns.RECIPES[id]) or nil
end

-- Reads the open profession window's recipes for items ConsumePrep tracks.
function ns.LearnRecipes()
	local T = C_TradeSkillUI
	if not (T and T.GetAllRecipeIDs and T.GetRecipeSchematic) then
		return 0
	end
	local ok, ids = pcall(T.GetAllRecipeIDs)
	if not ok or type(ids) ~= "table" then
		return 0
	end
	local tracked = {}
	for _, def in pairs(ns.ITEMS) do
		if def.id then
			tracked[def.id] = true
		end
	end
	for _, def in pairs(ns.db.custom) do
		if def.id then
			tracked[def.id] = true
		end
	end
	local n = 0
	for _, rid in ipairs(ids) do
		local okS, sc = pcall(T.GetRecipeSchematic, rid, false)
		local out = okS and sc and sc.outputItemID
		if out and tracked[out] and type(sc.reagentSlotSchematics) == "table" then
			local mats = {}
			for _, slot in ipairs(sc.reagentSlotSchematics) do
				local r = slot.reagents and slot.reagents[1]
				if r and r.itemID and (slot.quantityRequired or 0) > 0 and (slot.reagentType == nil or slot.reagentType == 1) then
					local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(r.itemID)
					mats[#mats + 1] = { r.itemID, slot.quantityRequired, name or ("item:" .. r.itemID) }
				end
			end
			if #mats > 0 then
				ns.db.learned.recipes[out] = { mats = mats, makes = math.max(1, sc.quantityMin or 1), learned = true }
				n = n + 1
			end
		end
	end
	return n
end

-------------------------------------------------------------------------------------------
-- Professions: some consumables can only be used with a profession (explosives need
-- Engineering, bandages First Aid). Built-in items say so in Data.lua; any other item's
-- requirement is read from its tooltip ("Requires Engineering (260)").
-------------------------------------------------------------------------------------------
local PROFESSIONS = {
	{ name = "Alchemy", line = 171, spells = { 2259, 3101, 3464, 11611 } },
	{ name = "Blacksmithing", line = 164, spells = { 2018, 3100, 3538, 9785 } },
	{ name = "Cooking", line = 185, spells = { 2550, 3102, 3413, 18260 } },
	{ name = "Enchanting", line = 333, spells = { 7411, 7412, 7413, 13920 } },
	{ name = "Engineering", line = 202, spells = { 4036, 4037, 4038, 12656 } },
	{ name = "First Aid", line = 129, spells = { 3273, 3274, 7924, 10846 } },
	{ name = "Fishing", line = 356, spells = { 7620, 7731, 7732, 18248 } },
	{ name = "Herbalism", line = 182, spells = { 2366, 2368, 3570, 11993 } },
	{ name = "Leatherworking", line = 165, spells = { 2108, 3104, 3811, 10662 } },
	{ name = "Mining", line = 186, spells = { 2575, 2576, 3564, 10248 } },
	{ name = "Skinning", line = 393, spells = { 8613, 8617, 8618, 10768 } },
	{ name = "Tailoring", line = 197, spells = { 3908, 3909, 3910, 12180 } },
}
local PROF_BY_LOWER = {}
for _, p in ipairs(PROFESSIONS) do
	PROF_BY_LOWER[strlower(p.name)] = p
end

-- "Requires %s (%d)" in the client's language, as a pattern
local function requiresPattern()
	local f = type(ITEM_MIN_SKILL) == "string" and ITEM_MIN_SKILL or "Requires %s (%d)"
	f = f:gsub("%%%d%$", "%%"):gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
	f = f:gsub("%%s", "(.-)"):gsub("%%d", "(%%d+)")
	return "^" .. f .. "$"
end
local localizedProfs
local function profByName(name)
	name = strlower(name)
	if PROF_BY_LOWER[name] then
		return PROF_BY_LOWER[name]
	end
	if not localizedProfs then
		localizedProfs = {}
		local getName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
		for _, p in ipairs(PROFESSIONS) do
			local ok, n = pcall(getName, p.spells[1])
			if ok and type(n) == "string" and not issecretvalue(n) then
				localizedProfs[strlower(n)] = p
			end
		end
	end
	return localizedProfs[name]
end

function ns.ParseProfessionRequirement(lines)
	local pattern = requiresPattern()
	for _, text in ipairs(lines) do
		local name, rank = text:match(pattern)
		local p = name and profByName(name)
		if p then
			return p.name, tonumber(rank)
		end
	end
end

-- The character's professions: { ["Engineering"] = rank or true }. Cached; reset on skill changes.
local profCache
function ns.PlayerProfessions()
	if profCache then
		return profCache
	end
	local have = {}
	-- 1) profession API: by skill line, independent of the client language
	if GetProfessions and GetProfessionInfo then
		local ok, p1, p2, arch, fish, cook, aid = pcall(GetProfessions)
		if ok then
			for _, index in pairs({ p1, p2, arch, fish, cook, aid }) do
				if index and not issecretvalue(index) then
					local ok2, name, _, rank, _, _, _, skillLine = pcall(GetProfessionInfo, index)
					if ok2 then
						for _, p in ipairs(PROFESSIONS) do
							if (skillLine and not issecretvalue(skillLine) and skillLine == p.line)
								or (name and not issecretvalue(name) and strlower(name) == strlower(p.name)) then
								have[p.name] = (rank and not issecretvalue(rank)) and rank or true
							end
						end
					end
				end
			end
		end
	end
	-- 2) skill window (classic-style API)
	if GetNumSkillLines and GetSkillLineInfo then
		for i = 1, math.min(GetNumSkillLines() or 0, 200) do
			local ok, name, isHeader, _, rank = pcall(GetSkillLineInfo, i)
			if ok and name and not isHeader and not issecretvalue(name) and PROF_BY_LOWER[strlower(name)] then
				have[PROF_BY_LOWER[strlower(name)].name] = rank or true
			end
		end
	end
	-- 3) known profession spells (any rank)
	local known = IsPlayerSpell or IsSpellKnown
	if known then
		for _, p in ipairs(PROFESSIONS) do
			if not have[p.name] then
				for _, spell in ipairs(p.spells) do
					local ok, yes = pcall(known, spell)
					if ok and yes then
						have[p.name] = true
						break
					end
				end
			end
		end
	end
	profCache = have
	return have
end

function ns.InvalidateProfessions()
	profCache = nil
end

-- Profession an item needs, and the skill rank (if known).
function ns.ItemProfession(def)
	local learned = def.id and ns.db.learned.prof and ns.db.learned.prof[def.id]
	if learned then
		return learned[1], learned[2]
	end
	return def.prof, nil
end

-- Hidden from lists when you don't have the profession (setting, on by default).
function ns.ProfessionHidden(def)
	local prof = ns.ItemProfession(def)
	return prof ~= nil and ns.db.settings.hideProfItems and not ns.PlayerProfessions()[prof]
end

-------------------------------------------------------------------------------------------
-- Character level: items above your level are hidden; leveling rows pick the best version.
-------------------------------------------------------------------------------------------
function ns.PlayerLevel()
	local lvl = UnitLevel and UnitLevel("player")
	if not lvl or issecretvalue(lvl) or lvl < 1 then
		return ns.MAX_LEVEL
	end
	return lvl
end

-- The item's required level: the game's value when it's loaded, else the built-in one.
function ns.ItemMinLevel(id, fallback)
	if id and C_Item and C_Item.GetItemInfo then
		local ok, _, _, _, _, minLevel = pcall(C_Item.GetItemInfo, id)
		if ok and type(minLevel) == "number" and not issecretvalue(minLevel) and minLevel > 0 then
			return minLevel
		end
	end
	return (ns.Database and ns.Database.MinLevel(id)) or fallback
end

-- Best rung of a leveling row for a level (nil below the first rung).
function ns.LadderRung(ladder, level)
	level = level or ns.PlayerLevel()
	local best
	for _, r in ipairs(ladder.rungs) do
		local need = ladder.spellLevels and r[2] or ns.ItemMinLevel(r[1], r[2])
		if (need or 1) <= level then
			best = r
		end
	end
	return best
end

function ns.LevelHidden(def, level)
	if not ns.db.settings.hideHighLevel then
		return false
	end
	level = level or ns.PlayerLevel()
	if def.ladder then
		-- leveling rows: gone at max level, and until the first version is usable
		return (level >= ns.MAX_LEVEL and not def.ladder.keepAtMax) or ns.LadderRung(def.ladder, level) == nil
	end
	local min = def.minLevel or (def.id and ns.ItemMinLevel(def.id, nil))
	return min ~= nil and min > level
end

-- Camp (WoW Forever camping) is on unless you switch it off (Settings > General, or the setup).
function ns.CampShown()
	return ns.db and ns.db.settings.showCamp ~= false
end

function ns.ItemHidden(def)
	return (def.cat == "CAMP" and not ns.CampShown()) or ns.ProfessionHidden(def) or ns.LevelHidden(def)
end

-- What becomes usable going from one level to another, for a spec's ticked items:
-- new versions of leveling rows, and items whose required level you just reached.
function ns.NewAtLevel(specKey, from, to)
	local news, seen = {}, {}
	local state = ns.GetSpecState(specKey)
	for key, entry in pairs(state.items) do
		local base = ns.ITEMS[key] or ns.db.custom[key]
		if base and entry.on ~= false then
			if base.ladder then
				local a, b = ns.LadderRung(base.ladder, from), ns.LadderRung(base.ladder, to)
				if b and b ~= a and not seen[b[1]] and (to < ns.MAX_LEVEL or base.ladder.keepAtMax) then
					seen[b[1]] = true
					news[#news + 1] = { id = b[1], name = b[3], replaces = a and a[3] }
				end
			elseif base.id and not seen[base.id] then
				local min = ns.ItemMinLevel(base.id, base.minLevel)
				if min and min > from and min <= to then
					seen[base.id] = true
					news[#news + 1] = { id = base.id, name = base.name }
				end
			end
		end
	end
	table.sort(news, function(x, y) return x.name < y.name end)
	return news
end

-- On level up: remember what's new for this character until you dismiss it.
function ns.OnLevelUp(newLevel)
	local cdb = ns.cdb
	local from = cdb.level or (newLevel - 1)
	cdb.level = newLevel
	if not ns.db.settings.levelNotify or newLevel <= from then
		return
	end
	local news = ns.NewAtLevel(ns.GetCurrentSpec(), from, newLevel)
	if #news == 0 then
		return
	end
	cdb.levelNews = cdb.levelNews or { level = newLevel, items = {} }
	cdb.levelNews.level = newLevel
	local have = {}
	for _, n in ipairs(cdb.levelNews.items) do
		have[n.id] = true
	end
	for _, n in ipairs(news) do
		if not have[n.id] then
			table.insert(cdb.levelNews.items, n)
		end
	end
	local names = {}
	for _, n in ipairs(news) do
		names[#names + 1] = n.name
	end
	ns.Print("Level %d: new consumables for you: %s. Open /cprep to see them.", newLevel, table.concat(names, ", "))
	ns.UpdateWidgets()
	ns.RequestRefresh()
end

function ns.LevelNews()
	local n = ns.cdb and ns.cdb.levelNews
	return n and #n.items > 0 and n or nil
end

function ns.DismissLevelNews()
	if ns.cdb then
		ns.cdb.levelNews = nil
	end
	ns.UpdateWidgets()
	ns.RequestRefresh()
end

-------------------------------------------------------------------------------------------
-- Inventory: own bag/bank scan (works without any bag addon) + Syndicator for alts.
-------------------------------------------------------------------------------------------
local CARRIED = { 0, 1, 2, 3, 4, 5 }
-- Forever uses the retail bank-tab layout (6..), -1 is the keyring there.
local BANK = { -2, -3, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23 }

ns.bagCounts, ns.bagNameCounts = {}, {}

local function scanContainers(bags, counts, names)
	local any = false
	for _, bag in ipairs(bags) do
		pcall(function()
			local slots = C_Container.GetContainerNumSlots(bag) or 0
			if slots > 0 then
				any = true
			end
			for slot = 1, slots do
				local info = C_Container.GetContainerItemInfo(bag, slot)
				if info and info.itemID then
					local n = info.stackCount or 1
					counts[info.itemID] = (counts[info.itemID] or 0) + n
					local name = info.hyperlink and info.hyperlink:match("%[(.-)%]")
					if name and names then
						local lname = strlower(name)
						names[lname] = (names[lname] or 0) + n
						ns.db.learned.ids[lname] = ns.db.learned.ids[lname] or info.itemID
					end
				end
			end
		end)
	end
	return any
end

local function charRecord()
	local guid = UnitGUID("player")
	if not guid or issecretvalue(guid) then
		return nil
	end
	local rec = ns.db.chars[guid]
	if not rec then
		rec = {}
		ns.db.chars[guid] = rec
	end
	local name = UnitName("player")
	if name and not issecretvalue(name) then
		rec.name = name
	end
	local _, classFile = UnitClass("player")
	rec.class = classFile
	if GetRealmName then
		rec.realm = GetRealmName()
	end
	if UnitFactionGroup then
		rec.faction = UnitFactionGroup("player")
	end
	return rec
end
ns.CharRecord = charRecord

-- The mailbox: what's attached to the mail waiting for you (read when the mailbox is open).
local ATTACH_MAX = 12
function ns.ScanMail()
	if not (GetInboxNumItems and GetInboxItem) then
		return
	end
	local counts = {}
	local n = GetInboxNumItems() or 0
	for i = 1, n do
		for j = 1, (ATTACHMENTS_MAX_RECEIVE or ATTACH_MAX) do
			local ok, _, itemID, _, count = pcall(GetInboxItem, i, j)
			if ok and itemID then
				counts[itemID] = (counts[itemID] or 0) + (count or 1)
			end
		end
	end
	local rec = charRecord()
	if rec then
		rec.mail, rec.mailTime = counts, time()
	end
end

-- Mail you send to one of your own characters counts in its mailbox until it opens it.
local pendingMail
function ns.OnSendMail(recipient)
	pendingMail = nil
	if type(recipient) ~= "string" or recipient == "" or not GetSendMailItem then
		return
	end
	local items = {}
	for i = 1, (ATTACHMENTS_MAX_SEND or ATTACH_MAX) do
		local ok, _, itemID, _, count = pcall(GetSendMailItem, i)
		if ok and itemID then
			items[itemID] = (items[itemID] or 0) + (count or 1)
		end
	end
	if next(items) then
		pendingMail = { to = strlower((recipient:gsub("%-.*$", ""))), items = items }
	end
end

function ns.OnMailSent()
	local p = pendingMail
	pendingMail = nil
	if not p then
		return
	end
	local me = charRecord()
	for _, rec in pairs(ns.db.chars) do
		if rec ~= me and rec.name and strlower(rec.name) == p.to and (not me or not rec.realm or rec.realm == me.realm) then
			rec.mail = rec.mail or {}
			for id, n in pairs(p.items) do
				rec.mail[id] = (rec.mail[id] or 0) + n
			end
			return
		end
	end
end

-- Your other characters, from what ConsumePrep saw when you played them (bags, bank, mail).
local function ownAlts(id)
	local me = charRecord()
	local total, who = 0, {}
	for _, rec in pairs(ns.db.chars) do
		if rec ~= me then
			local n = (rec.bags and rec.bags[id] or 0) + (rec.bank and rec.bank[id] or 0) + (rec.mail and rec.mail[id] or 0)
			if n > 0 then
				total = total + n
				who[#who + 1] = { name = rec.name or "?", count = n }
			end
		end
	end
	table.sort(who, function(a, b) return a.count > b.count end)
	return total, who
end
ns.OwnAlts = ownAlts

ns.TOOL_NAMES = { [12384] = "Cache of Mau'ari" }

-- An item that must be in your bags to use this one (Jujus: the Cache of Mau'ari).
-- Returns its name when it's missing, nil when you have it or nothing is needed.
function ns.MissingTool(def)
	local need = def and def.needs
	if not need then
		return nil
	end
	if (ns.bagCounts[need] or 0) > 0 then
		return nil
	end
	return ns.TOOL_NAMES[need] or (ns.Database and ns.Database.Name(need)) or ("item " .. need)
end

-- Both sources together: a character either one knows is counted once (the higher count wins,
-- since one of them may have seen it more recently).
function ns.MergeAlts(ownList, synList)
	local byName, order = {}, {}
	local function add(list)
		for _, a in ipairs(list or {}) do
			local key = strlower((a.name or "?"):gsub("%-.*$", ""))
			if byName[key] then
				byName[key].count = math.max(byName[key].count, a.count)
			else
				byName[key] = { name = a.name, count = a.count }
				order[#order + 1] = byName[key]
			end
		end
	end
	add(ownList)
	add(synList)
	local total = 0
	for _, a in ipairs(order) do
		total = total + a.count
	end
	table.sort(order, function(a, b) return a.count > b.count end)
	return total, order
end

-- Bag space a purchase needs: entries { id=, qty= }. Returns slots needed, free slots in your
-- ordinary bags (not herb, soul or ammo bags).
function ns.BagSpace(entries)
	local need = 0
	for _, e in ipairs(entries or {}) do
		if e.id and (e.qty or 0) > 0 then
			local r = ns.Database and ns.Database.Record(e.id)
			local stack = r and tonumber(r[10]) or nil
			if not stack or stack < 1 then
				local ok, _, _, _, _, _, _, _, maxStack = pcall(C_Item.GetItemInfo, e.id)
				stack = ok and tonumber(maxStack) or 20
			end
			stack = math.max(1, stack)
			local now = ns.bagCounts[e.id] or 0
			need = need + math.ceil((now + e.qty) / stack) - math.ceil(now / stack)
		end
	end
	local free = 0
	for _, bag in ipairs(CARRIED) do
		local ok, n, family = pcall(C_Container.GetContainerNumFreeSlots, bag)
		if ok and n and (family == nil or family == 0) then
			free = free + n
		end
	end
	return need, free
end

function ns.ScanBags()
	local counts, names = {}, {}
	scanContainers(CARRIED, counts, names)
	ns.bagCounts, ns.bagNameCounts = counts, names
	local rec = charRecord()
	if rec then
		rec.bags = counts
	end
	if ns.Database then
		for id in pairs(counts) do
			ns.Database.Learn(id)
		end
	end
end

function ns.ScanBank()
	local counts, names = {}, {}
	if scanContainers(BANK, counts, names) then
		local rec = charRecord()
		if rec then
			rec.bank = counts
			rec.bankNames = names
			rec.bankTime = time()
		end
		if ns.Database then
			for id in pairs(counts) do
				ns.Database.Learn(id)
			end
		end
	end
end

local function syndicatorReady()
	return Syndicator and Syndicator.API and Syndicator.API.GetInventoryInfoByItemID
		and (not Syndicator.API.IsReady or Syndicator.API.IsReady())
end

local function syndicatorAlts(id)
	local ok, info = pcall(Syndicator.API.GetInventoryInfoByItemID, id, false, false)
	if not ok or type(info) ~= "table" or not info.characters then
		return 0, {}
	end
	local me = UnitName("player")
	local currentKey = Syndicator.API.GetCurrentCharacter and Syndicator.API.GetCurrentCharacter()
	local current = currentKey and Syndicator.API.GetByCharacterFullName(currentKey)
	local currentName = current and current.details and current.details.character or me
	local total, who = 0, {}
	for _, c in ipairs(info.characters) do
		if c.character ~= currentName then
			local n = (c.bags or 0) + (c.bank or 0) + (c.mail or 0)
			if n > 0 then
				total = total + n
				who[#who + 1] = { name = c.character, count = n }
			end
		end
	end
	return total, who
end

-- Returns total, {bags=, bank=, alts=, altList=}
function ns.GetHave(def)
	local s = ns.db.settings
	local detail = { bags = 0, bank = 0, mail = 0, alts = 0 }
	local rec = charRecord()
	if def.id then
		detail.bags = ns.bagCounts[def.id] or 0
		if s.countBank then
			local cached = rec and rec.bank and rec.bank[def.id] or 0
			local live = 0
			if C_Item.GetItemCount then
				local ok, n = pcall(C_Item.GetItemCount, def.id, true)
				if ok and n and not issecretvalue(n) then
					live = math.max(0, n - detail.bags)
				end
			end
			detail.bank = math.max(cached, live)
		end
		if s.countBank and rec and rec.mail then
			detail.mail = rec.mail[def.id] or 0
		end
		if s.countAlts then
			local _, own = ownAlts(def.id)
			local syn
			if syndicatorReady() then
				_, syn = syndicatorAlts(def.id)
			end
			detail.alts, detail.altList = ns.MergeAlts(own, syn)
		end
	else
		local lname = strlower(def.name or "")
		detail.bags = ns.bagNameCounts[lname] or 0
		if s.countBank and rec and rec.bankNames then
			detail.bank = rec.bankNames[lname] or 0
		end
	end
	return detail.bags + detail.bank + detail.mail + detail.alts, detail
end

-------------------------------------------------------------------------------------------
-- Planning
-------------------------------------------------------------------------------------------
-- "Onyxia" / "Barrow Deeps / Hyjal Summit" for an item limited to some raids, or nil.
function ns.RaidLimitText(def, short)
	if not def.raids or not next(def.raids) then
		return nil
	end
	local names = {}
	for _, r in ipairs(ns.RAIDS) do
		if def.raids[r.key] then
			names[#names + 1] = short and r.short or r.name
		end
	end
	return #names > 0 and table.concat(names, short and "/" or " / ") or nil
end

function ns.AppliesToRaids(def, raidSet)
	if not def.raids or not next(def.raids) then
		return true
	end
	local anySelected = false
	for key, on in pairs(raidSet) do
		if on then
			anySelected = true
			if def.raids[key] then
				return true
			end
		end
	end
	return not anySelected
end

-- Pure function: how many units a raid night of `hours` needs.
-- Uses of a per-boss item in a raid: per boss x bosses, plus trash use per hour.
function ns.PerBossUses(def, hours, bosses)
	return (tonumber(def.perBoss) or 0) * (bosses or 1) + (tonumber(def.trash) or 0) * hours
end

-- wipes: deaths you re-buff after (buffs that don't persist through death get one more each).
function ns.ComputeNeed(def, hours, wipes, bufferPct, bosses)
	local need
	if def.mode == "duration" then
		local dur = math.max(1, tonumber(def.dur) or 60)
		local apps = math.ceil(hours * 60 / dur - 1e-9)
		if not def.persist then
			apps = apps + math.max(0, math.floor(wipes or 0))
		end
		need = math.ceil(apps * (tonumber(def.mult) or 1) / math.max(1, tonumber(def.charges) or 1) - 1e-9)
	elseif def.mode == "perHour" then
		need = math.ceil(hours * (tonumber(def.rate) or 0) - 1e-9)
	elseif def.mode == "perBoss" then
		need = math.ceil(ns.PerBossUses(def, hours, bosses) - 1e-9)
	else
		need = tonumber(def.fixed) or 0
	end
	if bufferPct and bufferPct > 0 and need > 0 then
		need = math.ceil(need * (1 + bufferPct / 100) - 1e-9)
	end
	return math.max(0, need)
end

function ns.ModeSummary(def)
	if def.mode == "duration" then
		local s = string.format("%d min", def.dur or 0)
		if (def.charges or 1) > 1 then
			s = s .. string.format(", %d ch", def.charges)
		end
		if (def.mult or 1) > 1 then
			s = s .. string.format(" x%d", def.mult)
		end
		return s
	elseif def.mode == "perHour" then
		return string.format("%s / h", tostring(def.rate or 0))
	elseif def.mode == "perBoss" then
		local s = string.format("%s / attempt", tostring(def.perBoss or 0))
		if (tonumber(def.trash) or 0) > 0 then
			s = s .. string.format(" +%s/h", tostring(def.trash))
		end
		return s
	end
	return string.format("%d / raid", def.fixed or 0)
end

-- Deaths you expect (wipes): each one is a re-buff for buffs lost on death, and one more
-- boss attempt for per-attempt items.
function ns.RaidDeaths(raidKey)
	local d = raidKey and ns.db.settings.raidDeaths[raidKey]
	return math.max(0, math.floor(d or 0))
end

-- Boss attempts = the boss count + one per death (open world: just the deaths).
function ns.RaidAttempts(raidKey)
	local raid = raidKey and ns.RaidByKey(raidKey)
	return ((raid and raid.bosses) or 0) + ns.RaidDeaths(raidKey)
end

-- Builds the plan rows for a spec. opts: hours, raidSet (General list), or raid (one raid's list)
function ns.BuildPlan(specKey, opts)
	local s = ns.db.settings
	local state = ns.GetSpecState(specKey)
	local raid = opts and opts.raid
	local hours = opts and opts.hours or (raid and s.raidHours[raid]) or s.hours
	local bosses = opts and opts.bosses or (raid and ns.RaidAttempts(raid)) or s.bosses
	local raidSet = raid and { [raid] = true } or (opts and opts.raidSet) or s.raidFilter
	local wipes = opts and opts.deaths or (raid and ns.RaidDeaths(raid)) or 0
	local rows = {}
	-- opts.all: every built-in consumable you can use, listed or not ("All consumables" view)
	local keys = {}
	for key in pairs(state.items) do
		keys[key] = true
	end
	if opts and opts.all then
		for key in pairs(ns.ITEMS) do
			keys[key] = true
		end
	end
	for key in pairs(keys) do
		local def = ns.GetEffective(specKey, key, raid)
		-- the tooltip is read once per session; only then does the item need building again
		if def and def.id and ns.LearnFromTooltip(def.id) then
			def = ns.GetEffective(specKey, key, raid)
		end
		if def and not state.items[key] then
			def.on, def.notListed, def.pos = false, true, 100000
			-- another class's reagents aren't offered
			local class = ns.SPECS[specKey] and ns.SPECS[specKey].class
			if def.classes and class and not def.classes[class] then
				def = nil
			end
		end
		if def and ns.ItemHidden(def) then
			def = nil
		end
		if def then
			def.needProf, def.needProfRank = ns.ItemProfession(def)
			def.applies = raid and true or ns.AppliesToRaids(def, raidSet)
			def.need = (def.on and def.applies) and ns.ComputeNeed(def, hours, wipes, s.buffer, bosses) or 0
			-- the buff check (tracker) doesn't need owned counts across bank and alts
			if opts and opts.light then
				def.have = ns.bagCounts[def.id or 0] or 0
			else
				def.have, def.haveDetail = ns.GetHave(def)
			end
			def.buy = s.subtractOwned and math.max(0, def.need - def.have) or def.need
			-- a group buff you count on replaces it (Coverage window)
			def.coveredBy = def.on and ns.ClassBuffs and ns.ClassBuffs.CoveredBy(def, specKey) or nil
			if def.coveredBy then
				def.need, def.buy = 0, 0
			end
			def.displayName = ns.ItemName(def)
			rows[#rows + 1] = def
		end
	end
	-- One flask at a time: in a raid, a ticked flask set for that raid (the Natural flasks in
	-- Barrow Deeps and Hyjal) wins over one from the General list, unless you ticked that one for
	-- this raid too.
	if raid then
		local raidFlask
		for _, d in ipairs(rows) do
			if d.stack == "flask" and d.on and d.raids and d.raids[raid] then
				raidFlask = raidFlask or d
			end
		end
		if raidFlask then
			for _, d in ipairs(rows) do
				if d.stack == "flask" and d.on and not (d.raids and next(d.raids))
					and not (d.overridden and d.overridden.on ~= nil) then
					d.on, d.need, d.buy = false, 0, 0
					d.yieldTo = raidFlask.displayName
				end
			end
		end
	end
	-- Dual wield: two hands. Stones and oils share them (one per weapon; oils only on the main
	-- hand), poisons share them separately (a poison stacks with a stone). One ticked item covers
	-- both hands (x2); with two, or an oil on the main hand, it's one hand each (x1).
	-- A multiplier you set wins.
	-- A hand you picked (d.hand: "main", "off" or "both", from the Coverage tab) sets it.
	for _, kind in ipairs({ "weapon", "poison" }) do
		local autos, mainHandTaken = {}, false
		for _, d in ipairs(rows) do
			if d.stack == kind and d.on and d.applies then
				if d.multAuto and d.hand then
					d.mult = d.hand == "both" and 2 or 1
					d.handShared = true
					d.need = ns.ComputeNeed(d, hours, wipes, s.buffer, bosses)
					d.buy = s.subtractOwned and math.max(0, d.need - d.have) or d.need
					mainHandTaken = true
				elseif d.multAuto then
					autos[#autos + 1] = d
				elseif d.mainHand then
					mainHandTaken = true
				end
			end
		end
		if #autos >= 2 or (mainHandTaken and #autos >= 1) then
			for _, d in ipairs(autos) do
				d.mult = 1
				d.handShared = true
				d.need = ns.ComputeNeed(d, hours, wipes, s.buffer, bosses)
				d.buy = s.subtractOwned and math.max(0, d.need - d.have) or d.need
			end
		end
	end
	ns.MarkConflicts(rows, raidSet, raid ~= nil)
	ns.MarkSharedCooldowns(rows, hours, raidSet, raid ~= nil, bosses)
	rows.hours, rows.bosses = hours, bosses
	local catIndex = {}
	for i, c in ipairs(ns.db.categories) do
		catIndex[c.key] = i
	end
	table.sort(rows, function(a, b)
		local ca, cb = catIndex[a.cat] or 999, catIndex[b.cat] or 999
		if ca ~= cb then
			return ca < cb
		end
		return a.pos < b.pos
	end)
	return rows
end

local function stacksOf(def)
	local list = {}
	if def.stack then
		list[#list + 1] = def.stack
	end
	for _, extra in ipairs(def.alsoStack or {}) do
		list[#list + 1] = extra
	end
	return list
end
ns.StacksOf = stacksOf

-- Two items only clash if they can be used in the same raid (among the selected raids).
local function sameRaid(a, b, raidSet)
	local anySelected = false
	for key, on in pairs(raidSet or {}) do
		if on then
			anySelected = true
			local inA = not a.raids or not next(a.raids) or a.raids[key]
			local inB = not b.raids or not next(b.raids) or b.raids[key]
			if inA and inB then
				return true
			end
		end
	end
	if anySelected then
		return false
	end
	if not a.raids or not next(a.raids) or not b.raids or not next(b.raids) then
		return true
	end
	for key in pairs(a.raids) do
		if b.raids[key] then
			return true
		end
	end
	return false
end

-- Sets def.conflicts = { {key=, name=, reason=}, ... } and def.conflict on used items that
-- don't stack with another used item.
function ns.MarkConflicts(rows, raidSet, oneRaid)
	local active = {}
	for _, def in ipairs(rows) do
		def.conflicts, def.conflict, def.overlap = nil, nil, nil
		if def.on and def.applies then
			active[#active + 1] = def
		end
	end
	for i = 1, #active do
		local a = active[i]
		for j = i + 1, #active do
			local b = active[j]
			local shared
			for _, sa in ipairs(stacksOf(a)) do
				for _, sb in ipairs(stacksOf(b)) do
					if sa == sb then
						shared = sa
					end
				end
			end
			-- two weapon buffs of one kind on a dual wielder: one per hand, not a clash
			if (shared == "weapon" or shared == "poison") and a.handShared and b.handShared then
				shared = nil
			end
			-- a raid's own flask and a General one: the raid's wins there (BuildPlan), not a clash
			if shared == "flask" and not oneRaid and a.stack == "flask" and b.stack == "flask"
				and ((a.raids and next(a.raids)) and 1 or 0) + ((b.raids and next(b.raids)) and 1 or 0) == 1 then
				shared = nil
			end
			if shared and (oneRaid or sameRaid(a, b, raidSet)) then
				-- same main group: only one works. Shared secondary stat: only that part is lost.
				local partial = not (a.stack == shared and b.stack == shared)
				local reason = ns.STACK_REASONS[shared] or "These buffs don't stack."
				if partial then
					reason = reason .. " Their other effects still work."
				end
				a.conflicts = a.conflicts or {}
				b.conflicts = b.conflicts or {}
				table.insert(a.conflicts, { key = b.key, name = b.displayName, reason = reason, partial = partial })
				table.insert(b.conflicts, { key = a.key, name = a.displayName, reason = reason, partial = partial })
				if partial then
					a.overlap, b.overlap = true, true
				else
					a.conflict, b.conflict = true, true
				end
			end
		end
	end
end

-- Items on a shared cooldown: def.sharedCd = { group, partners = {names}, perHour, maxPerHour }.
-- perHour is the combined planned use of the group; maxPerHour is what the cooldown allows
-- if you used one every time it came off cooldown for the whole raid.
function ns.MarkSharedCooldowns(rows, hours, raidSet, oneRaid, bosses)
	local groups = {}
	for _, def in ipairs(rows) do
		def.sharedCd = nil
		if def.cd and def.on and def.applies and ns.COOLDOWNS[def.cd] then
			groups[def.cd] = groups[def.cd] or {}
			table.insert(groups[def.cd], def)
		end
	end
	local summary = {}
	for group, list in pairs(groups) do
		local info = ns.COOLDOWNS[group]
		local maxPerHour = 60 / info.minutes
		local total = 0
		for _, def in ipairs(list) do
			if def.mode == "perHour" then
				total = total + (tonumber(def.rate) or 0)
			elseif def.mode == "perBoss" then
				total = total + ns.PerBossUses(def, hours, bosses or 1) / math.max(hours, 0.5)
			elseif def.mode == "fixed" then
				total = total + (tonumber(def.fixed) or 0) / math.max(hours, 0.5)
			end
		end
		for _, def in ipairs(list) do
			local partners = {}
			for _, other in ipairs(list) do
				if other ~= def and (oneRaid or ns.AppliesToRaids(other, raidSet)) then
					partners[#partners + 1] = other.displayName
				end
			end
			if #partners > 0 then
				def.sharedCd = { group = group, label = info.label, minutes = info.minutes, partners = partners,
					perHour = total, maxPerHour = maxPerHour, over = total > maxPerHour }
			end
		end
		summary[group] = { label = info.label, perHour = total, maxPerHour = maxPerHour, over = total > maxPerHour, count = #list }
	end
	rows.cooldowns = summary
end

function ns.CountConflicts(rows)
	local n = 0
	for _, def in ipairs(rows) do
		if def.conflict then
			n = n + 1
		end
	end
	return n
end

-------------------------------------------------------------------------------------------
-- Raid readiness
-------------------------------------------------------------------------------------------
-- Activities you prepare for can be switched off in Settings: "WORLD", "DUNGEON", "RAID", "PVP".
ns.ACTIVITY_GROUPS = {
	{ key = "WORLD", label = "Open world" },
	{ key = "DUNGEON", label = "Dungeons" },
	{ key = "RAID", label = "Raids" },
	{ key = "PVP", label = "PvP" },
}

function ns.ActivityGroup(key)
	local r = ns.RaidByKey(key)
	return r and (r.activity and r.key or "RAID") or nil
end

function ns.GroupEnabled(group)
	local off = ns.db and ns.db.settings.activityOff
	return not (off and off[group])
end

function ns.ContextEnabled(key)
	local group = ns.ActivityGroup(key)
	return group ~= nil and ns.GroupEnabled(group)
end

-- At least one stays on. Returns false when the change was refused.
function ns.SetGroupEnabled(group, on)
	local s = ns.db.settings
	s.activityOff = s.activityOff or {}
	if not on then
		local others = 0
		for _, g in ipairs(ns.ACTIVITY_GROUPS) do
			if g.key ~= group and ns.GroupEnabled(g.key) then
				others = others + 1
			end
		end
		if others == 0 then
			return false
		end
	end
	s.activityOff[group] = (not on) or nil
	return true
end

-- One-click setups for what you play; anything else is "CUSTOM".
ns.ACTIVITY_PRESETS = {
	{ key = "RAID", label = "Raiding", desc = "Raids only", groups = { RAID = true } },
	{ key = "LEVEL", label = "Leveling", desc = "Open world and dungeons", groups = { WORLD = true, DUNGEON = true } },
	{ key = "PVP", label = "PvP", desc = "Open world and PvP", groups = { WORLD = true, PVP = true } },
}

function ns.ApplyPreset(key)
	for _, p in ipairs(ns.ACTIVITY_PRESETS) do
		if p.key == key then
			local off = {}
			for _, g in ipairs(ns.ACTIVITY_GROUPS) do
				off[g.key] = (not p.groups[g.key]) or nil
			end
			ns.db.settings.activityOff = off
			return true
		end
	end
	return false
end

function ns.CurrentPreset()
	for _, p in ipairs(ns.ACTIVITY_PRESETS) do
		local same = true
		for _, g in ipairs(ns.ACTIVITY_GROUPS) do
			same = same and (ns.GroupEnabled(g.key) == (p.groups[g.key] == true))
		end
		if same then
			return p.key
		end
	end
	return "CUSTOM"
end

function ns.ActiveContexts()
	local list = {}
	for _, raid in ipairs(ns.CONTEXTS) do
		if ns.ContextEnabled(raid.key) then
			list[#list + 1] = raid
		end
	end
	return list
end

function ns.RaidByKey(key)
	for _, raid in ipairs(ns.CONTEXTS) do
		if raid.key == key then
			return raid
		end
	end
end

function ns.RaidReadiness(specKey, raidKey)
	local hours = ns.db.settings.raidHours[raidKey] or 2
	local rows = ns.BuildPlan(specKey, { hours = hours, raid = raidKey })
	local items, missing, total, partial = {}, 0, 0, 0
	local needUnits, haveUnits = 0, 0
	for _, def in ipairs(rows) do
		if def.on and def.applies and def.need > 0 then
			total = total + 1
			def.short = math.max(0, def.need - def.have)
			needUnits = needUnits + def.need
			haveUnits = haveUnits + math.min(def.have, def.need)
			if def.short > 0 then
				missing = missing + 1
				if def.have > 0 then
					partial = partial + 1
				end
			end
			-- "full" | "partial" (some, not enough) | "none"
			def.readyState = def.short == 0 and "full" or (def.have > 0 and "partial" or "none")
			items[#items + 1] = def
		end
	end
	-- share of all needed units you already have (each item capped at its need)
	local percent = needUnits > 0 and math.floor(haveUnits / needUnits * 100) or 100
	local state
	if total == 0 then
		state = "empty"
	elseif missing == 0 then
		state = "ready"
	elseif haveUnits > 0 then
		state = "partial"
	else
		state = "none"
	end
	local useCost, usePriced, useUnpriced = ns.CostOf(items, function(d) return d.need end)
	local buyCost = ns.CostOf(items, function(d) return d.short end)
	return { items = items, missing = missing, partial = partial, total = total, hours = hours,
		useCost = useCost, buyCost = buyCost, usePriced = usePriced, useUnpriced = useUnpriced,
		bosses = ns.RaidAttempts(raidKey), deaths = ns.RaidDeaths(raidKey),
		percent = percent, state = state, needUnits = needUnits, haveUnits = haveUnits }
end

-------------------------------------------------------------------------------------------
-- Buff check: what is applied right now (player and group)
--
-- Forever makes auras secret in combat, so everything here runs out of combat only.
-------------------------------------------------------------------------------------------
function ns.AurasReadable()
	if InCombatLockdown() then
		return false, "combat"
	end
	if C_Secrets and C_Secrets.ShouldAurasBeSecret then
		local ok, secret = pcall(C_Secrets.ShouldAurasBeSecret)
		if ok and secret == true then
			return false, "restricted"
		end
	end
	return true
end

-- Reads a unit's helpful auras: { bySpell = {[spellID]=aura}, byName = {[lowername]=aura}, ids = {} }
function ns.ReadAuras(unit)
	local result = { bySpell = {}, byName = {}, byIcon = {}, ids = {} }
	if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
		return result
	end
	for i = 1, 100 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
		if not ok or not aura then
			break
		end
		local id, name = aura.spellId, aura.name
		if id and not issecretvalue(id) then
			result.bySpell[id] = aura
			result.ids[#result.ids + 1] = id
		end
		if name and not issecretvalue(name) then
			result.byName[strlower(name)] = aura
		end
		local icon = aura.icon
		if icon and not issecretvalue(icon) then
			result.byIcon[icon] = result.byIcon[icon] or aura
		end
	end
	return result
end

-- "Well Fed" in the client's language (spell 19705 is one of the Well Fed buffs)
local WELL_FED = "well fed"
do
	local getName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
	local ok, n = pcall(getName or function() end, 19705)
	if ok and type(n) == "string" and n ~= "" and not issecretvalue(n) then
		WELL_FED = strlower(n)
	end
end

-- Buffs that never come from using a consumable (camp, sleeping bag); they must not be learned
-- as an item's buff just because they appeared right after you drank something.
ns.NON_ITEM_AURAS = { [1229741] = true, [429959] = true }

-- Removes item -> aura links (and measured durations) that point at those buffs.
function ns.CleanLearnedAuras(learned)
	for itemID, auraID in pairs(learned.aura or {}) do
		local def = ns.ITEMS[tostring(itemID)]
		if ns.NON_ITEM_AURAS[auraID] and not (def and def.aura == auraID) then
			learned.aura[itemID] = nil
			if learned.auraDur then
				learned.auraDur[itemID] = nil
			end
		end
	end
end

-- Remembers how long an item's buff really lasts (the aura's full duration), which beats the
-- tooltip text: some Forever tooltips mention longer durations than the buff you actually get.
function ns.LearnAuraDuration(itemID, aura)
	if not (itemID and aura) then
		return
	end
	local d = aura.duration
	if type(d) ~= "number" or issecretvalue(d) or d < 60 then
		return
	end
	local minutes = math.floor(d / 60 + 0.5)
	local store = ns.db.learned.auraDur
	if store[itemID] ~= minutes then
		store[itemID] = minutes
		return true
	end
end

-- Finds the aura an item gives, if active. Returns aura or nil.
function ns.FindItemAura(def, auras)
	local id = def.id
	if def.aura then
		return auras.bySpell[def.aura], auras.bySpell[def.aura] and true or nil
	end
	if id then
		local learned = ns.db.learned.aura and ns.db.learned.aura[id]
		if learned and ns.NON_ITEM_AURAS[learned] then
			learned = nil
		end
		if learned and auras.bySpell[learned] then
			return auras.bySpell[learned], true
		end
		if C_Item.GetItemSpell then
			local spellName, spellID = C_Item.GetItemSpell(id)
			if spellID and auras.bySpell[spellID] then
				return auras.bySpell[spellID], true
			end
			if spellName and auras.byName[strlower(spellName)] then
				return auras.byName[strlower(spellName)], true
			end
		end
	end
	local name = def.displayName or def.name
	if name and auras.byName[strlower(name)] then
		return auras.byName[strlower(name)], true
	end
	if def.stack == "food" and auras.byName[WELL_FED] then
		return auras.byName[WELL_FED]
	end
	-- Buff named after the item without "Flask of" / "Elixir of the" (e.g. "Natural Precision")
	if name then
		local short = strlower(name):gsub("^flask of the ", ""):gsub("^flask of ", ""):gsub("^elixir of the ", ""):gsub("^elixir of ", "")
		if #short >= 5 then
			-- the whole buff name only: "wisdom" must not match "Blessing of Wisdom"
			if auras.byName[short] then
				return auras.byName[short]
			end
		end
	end
	-- Flasks show the item's own icon as the buff icon (only one flask at a time, so this is safe)
	if id and def.stack == "flask" and C_Item.GetItemIconByID then
		local icon = C_Item.GetItemIconByID(id)
		if icon and auras.byIcon[icon] then
			return auras.byIcon[icon]
		end
	end
	if id then
		ns.RequestItem(id)
	end
end

-- Prints an item's tooltip lines and the durations ConsumePrep uses: /cprep tooltip <id or link>
function ns.DebugTooltip(id)
	id = tonumber(id)
	if not id then
		ns.Print("Usage: /cprep tooltip <item ID or shift-click an item>")
		return
	end
	local data = C_TooltipInfo and C_TooltipInfo.GetItemByID and C_TooltipInfo.GetItemByID(id)
	ns.Print("Tooltip of item %d:", id)
	local lines = {}
	for _, line in ipairs(data and data.lines or {}) do
		if line.leftText and not issecretvalue(line.leftText) then
			lines[#lines + 1] = line.leftText
			ns.Print("  %s", line.leftText)
		end
	end
	local dur, charges, sure = ns.ParseTooltipLines(lines)
	local measured = ns.db.learned.auraDur[id]
	local builtin = ns.ITEMS[tostring(id)]
	ns.Print("Tooltip: %s min (%s), %s charges. Built-in: %s min. Measured from your buff: %s.", tostring(dur),
		sure and "from \"for ...\"" or "guess", tostring(charges), tostring(builtin and builtin.dur),
		measured and (measured .. " min") or "not yet")
end

-- Prints what the buff check sees (for bug reports): /cprep debug
function ns.DebugCheck()
	local specKey = ns.GetCurrentSpec()
	local raidKey, here = ns.CheckRaidKey()
	ns.Print("Debug: spec %s, raid %s%s, auras readable: %s", specKey, raidKey, here and " (inside)" or "", tostring(ns.AurasReadable()))
	local w = ns.ReadWeaponEnchants()
	for _, slot in ipairs({ 16, 17 }) do
		if w[slot] then
			local item = ns.WeaponEnchantItem(w.enchant[slot])
			ns.Print("  %s hand: enchant %s = %s, %d min left", slot == 16 and "Main" or "Off", tostring(w.enchant[slot]),
				item and (ns.ItemName({ id = item }) or tostring(item)) or "unknown", math.floor(w[slot] / 60))
		end
	end
	local ok, entries = pcall(ns.BuildSelfCheck, specKey, raidKey)
	if not ok then
		ns.Print("BuildSelfCheck error: %s", tostring(entries))
		return
	end
	for _, e in ipairs(entries) do
		local names = {}
		for _, d in ipairs(e.used) do
			local sid
			if C_Item.GetItemSpell then
				sid = select(2, C_Item.GetItemSpell(d.id or 0))
			end
			names[#names + 1] = string.format("%s[%s spell %s]", d.displayName, tostring(d.id), tostring(sid))
		end
		ns.Print("  %s (%s): %s - %s", e.group, e.used[1].cat, e.status, table.concat(names, ", "))
	end
	local auras = ns.ReadAuras("player")
	local list = {}
	for id, a in pairs(auras.bySpell) do
		list[#list + 1] = string.format("%s=%d", tostring(a.name), id)
	end
	table.sort(list)
	ns.Print("  your buffs: %s", table.concat(list, ", "))
end

function ns.AuraRemaining(aura)
	local exp = aura and aura.expirationTime
	if not exp or issecretvalue(exp) or exp == 0 then
		return nil
	end
	return math.max(0, exp - GetTime())
end

-- Temporary weapon enchants on the player: { [16] = remaining seconds or nil, [17] = ...,
-- enchant = { [16] = enchant ID, [17] = ... } }
function ns.ReadWeaponEnchants()
	local res = { enchant = {} }
	if not GetWeaponEnchantInfo then
		return res
	end
	local ok, hasMH, mhMs, _, mhID, hasOH, ohMs, _, ohID = pcall(GetWeaponEnchantInfo)
	if ok then
		if hasMH then
			res[16] = (mhMs or 0) / 1000
			res.enchant[16] = type(mhID) == "number" and not issecretvalue(mhID) and mhID or nil
		end
		if hasOH then
			res[17] = (ohMs or 0) / 1000
			res.enchant[17] = type(ohID) == "number" and not issecretvalue(ohID) and ohID or nil
		end
	end
	return res
end

-- True when the off-hand slot holds a weapon (not a shield or a held-in-off-hand item).
function ns.OffhandIsWeapon()
	if not GetInventoryItemID then
		return false
	end
	local ok, id = pcall(GetInventoryItemID, "player", 17)
	if not ok or type(id) ~= "number" then
		return false
	end
	local classID = select(6, C_Item.GetItemInfoInstant(id))
	return classID == 2
end

-- Specs that usually hold two weapons. For your own spec what you have equipped decides.
ns.DUAL_WIELD_SPECS = { WARRIOR_FURY = true, ROGUE_ASSA = true, ROGUE_COMBAT = true, ROGUE_SUB = true }

function ns.SpecDualWields(specKey)
	if ns.cdb and specKey == ns.GetCurrentSpec() and GetInventoryItemID then
		local ok, mh = pcall(GetInventoryItemID, "player", 16)
		if ok and type(mh) == "number" then
			return ns.OffhandIsWeapon()
		end
	end
	return ns.DUAL_WIELD_SPECS[specKey] == true
end

-- Which item made a temporary weapon enchant: known enchant IDs, plus ones learned when you
-- use a weapon item (the enchant that appears right after).
ns.WEAPON_ENCHANTS = {
	[2506] = 18262, -- Elemental Sharpening Stone
	[1643] = 12404, -- Dense Sharpening Stone
	[1703] = 12643, -- Dense Weightstone
	[2684] = 23122, -- Consecrated Sharpening Stone
	[2628] = 20749, -- Brilliant Wizard Oil
	[2629] = 20748, -- Brilliant Mana Oil
}

function ns.WeaponEnchantItem(enchantID)
	if not enchantID then
		return nil
	end
	local learned = ns.db.learned.enchant
	return (learned and learned[enchantID]) or ns.WEAPON_ENCHANTS[enchantID]
end

-- The list item matching a hand's enchant; a generic entry when it's not one we know.
local function weaponDef(all, enchantID)
	local itemID = ns.WeaponEnchantItem(enchantID)
	if itemID then
		for _, d in ipairs(all) do
			if d.id == itemID then
				return d
			end
		end
		local def = ns.GetDef(tostring(itemID))
		if def then
			def.displayName = ns.ItemName(def)
			return def
		end
	end
	return { key = "weapon_enchant", name = "Weapon enchant", displayName = "Weapon enchant (other)", unknown = true }
end

local EXPIRING = 5 * 60

-- One row per buff "slot" for the player. Items on the list that share a stack group are
-- alternatives for the same slot. status: "active" | "expiring" | "missing" | "none"
function ns.BuildSelfCheck(specKey, raidKey)
	local rows = ns.BuildPlan(specKey, { hours = 1, raid = raidKey, light = true })
	local auras = ns.ReadAuras("player")
	local weapons = ns.ReadWeaponEnchants()
	local groups, order = {}, {}
	for _, def in ipairs(rows) do
		if def.mode == "duration" and def.applies then
			local g = def.stack or ("item:" .. def.key)
			if not groups[g] then
				groups[g] = { key = g, used = {}, alts = {} }
				order[#order + 1] = g
			end
			table.insert(def.on and groups[g].used or groups[g].alts, def)
		end
	end
	local result = {}
	for _, g in ipairs(order) do
		local group = groups[g]
		if #group.used > 0 then
			local entry = { group = g, label = group.used[1].displayName, used = group.used }
			local all = {}
			for _, d in ipairs(group.used) do
				all[#all + 1] = d
			end
			for _, d in ipairs(group.alts) do
				all[#all + 1] = d
			end
			-- what to use from the bags: an item you ticked, else a weaker version of one you carry
			-- (unticked items are never suggested: unticked means you don't want it)
			local function pickUse(e)
				for _, d in ipairs(group.used) do
					-- oils can't go on the off hand
					if d.id and (ns.bagCounts[d.id] or 0) > 0 and not (e.slot == 17 and d.mainHand) then
						e.use, e.useCount, e.useIsAlt = d, ns.bagCounts[d.id], false
						return
					end
				end
				local unticked = {}
				for _, d in ipairs(group.alts) do
					if d.id then
						unticked[d.id] = true
					end
				end
				for _, d in ipairs(group.used) do
					for _, alt in ipairs(ns.Alternatives(d.id) or {}) do
						if alt ~= d.id and not unticked[alt] and (ns.bagCounts[alt] or 0) > 0 then
							local name = (ns.Database and ns.Database.Name(alt)) or ns.ALT_NAMES[alt] or ("item:" .. alt)
							e.use = { id = alt, key = tostring(alt), name = name, displayName = ns.ItemName({ id = alt, name = name }) }
							e.useCount, e.useIsAlt = ns.bagCounts[alt], true
							return
						end
					end
				end
			end
			local function finish(e)
				pickUse(e)
				if e.active then
					local rem = e.active.remaining
					e.status = (rem and rem < EXPIRING) and "expiring" or "active"
				else
					e.status = e.use and "missing" or "none"
				end
				result[#result + 1] = e
			end
			-- weapon buffs are checked per hand: one row each when you hold two weapons
			if g == "weapon" or g == "poison" then
				local twoHands
				if GetInventoryItemID then
					twoHands = ns.OffhandIsWeapon()
				else
					twoHands = (group.used[1].mult or 1) >= 2
				end
				-- oils only go on the main hand: the off hand needs a stone (or poison) ticked
				local offhandItem
				for _, d in ipairs(group.used) do
					if not d.mainHand then
						offhandItem = offhandItem or d
					end
				end
				if not offhandItem then
					twoHands = false
				end
				local hands = twoHands and { 16, 17 } or { 16 }
				for _, h in ipairs(hands) do
					local e = entry
					if h == 17 then
						e = { group = g, label = offhandItem.displayName, used = group.used, hand = 17 }
					end
					e.slot, e.hands = h, #hands
					local base = (h == 17 and offhandItem or group.used[1]).displayName or "Weapon"
					local r = weapons[h]
					if r then
						local def = weaponDef(all, weapons.enchant[h])
						e.active = { def = def, remaining = r }
						e.label = def.unknown and base or def.displayName
					else
						e.label = base
					end
					if twoHands then
						e.label = e.label .. (h == 17 and " (off hand)" or " (main hand)")
					end
					finish(e)
				end
			else
				for _, d in ipairs(all) do
					local aura, exact = ns.FindItemAura(d, auras)
					if aura then
						entry.active = { def = d, remaining = ns.AuraRemaining(aura) }
						if exact then
							ns.LearnAuraDuration(d.id, aura)
						end
						break
					end
				end
				finish(entry)
			end
		end
	end
	return result
end

-- Consumable spell lookup for checking other players: spellID / name -> item def.
local consumableIndex
function ns.ConsumableIndex()
	if consumableIndex then
		return consumableIndex
	end
	local index = { bySpell = {}, byName = {} }
	local complete = true
	local function addDef(key)
		local def = ns.GetDef(key)
		if not def or def.mode ~= "duration" then
			return
		end
		if def.id and C_Item.GetItemSpell then
			local spellName, spellID = C_Item.GetItemSpell(def.id)
			if spellID then
				index.bySpell[spellID] = def
			else
				complete = false
				ns.RequestItem(def.id)
			end
			if spellName then
				index.byName[strlower(spellName)] = def
			end
			local learned = ns.db.learned.aura and ns.db.learned.aura[def.id]
			if learned then
				index.bySpell[learned] = def
			end
		end
		index.byName[strlower(def.name)] = def
	end
	for key in pairs(ns.ITEMS) do
		addDef(key)
	end
	for key in pairs(ns.db.custom) do
		addDef(key)
	end
	if complete then
		consumableIndex = index
	end
	return index
end

function ns.ResetConsumableIndex()
	consumableIndex = nil
end

local CHECK_CATS = { FLASK = "flask", ELIXIR = "elixir", FOOD = "food", BUFF = "other", WEAPON = "other" }

-- Group members (or just you when solo) with their consumable buffs.
function ns.GroupUnits()
	local units = {}
	if IsInRaid() then
		for i = 1, GetNumGroupMembers() do
			units[#units + 1] = "raid" .. i
		end
	else
		units[1] = "player"
		for i = 1, GetNumSubgroupMembers() do
			units[#units + 1] = "party" .. i
		end
	end
	return units
end

-- Group check results per player (by GUID). Only players whose buffs changed (UNIT_AURA),
-- who came into range or reconnected are read again, so a 40-player raid stays cheap.
local groupCache, groupDirty = {}, {}

-- Marked by GUID too: in a raid your own changes come as "player" but your row is "raidN".
function ns.MarkGroupUnitDirty(unit)
	if unit then
		groupDirty[unit] = true
		local guid = UnitGUID and UnitGUID(unit)
		if guid and not issecretvalue(guid) then
			groupDirty[guid] = true
		end
	end
end

-- Seconds left on a buff read earlier (the cached row keeps its expiry, not a frozen count).
function ns.TimeLeft(b)
	if b and b.expires then
		return math.max(0, b.expires - GetTime())
	end
	return b and b.remaining
end

function ns.IsGroupUnit(unit)
	return type(unit) == "string" and (unit == "player" or unit:match("^raid%d+$") or unit:match("^party%d+$")) and true or false
end

function ns.ResetGroupCheckCache()
	wipe(groupCache)
	wipe(groupDirty)
end

function ns.BuildGroupCheck()
	local index = ns.ConsumableIndex()
	local list = {}
	local seenGUID = {}
	for _, unit in ipairs(ns.GroupUnits()) do
		if UnitExists(unit) then
			local guid = UnitGUID and UnitGUID(unit)
			if guid and issecretvalue(guid) then
				guid = nil
			end
			local state = not UnitIsConnected(unit) and "offline" or (not UnitIsVisible(unit) and "far" or "here")
			local cached = guid and groupCache[guid]
			local entry
			-- (time left is shown, so nothing older than 30 s is reused)
			if cached and cached.state == state and cached.unit == unit and not groupDirty[unit]
				and not (guid and groupDirty[guid]) and GetTime() - (cached.readAt or 0) < 30 then
				entry = cached
			else
				entry = ns.ReadGroupMember(unit, state, index)
				entry.state, entry.readAt = state, GetTime()
				if guid then
					groupCache[guid] = entry
				end
			end
			groupDirty[unit] = nil
			if guid then
				groupDirty[guid] = nil
				seenGUID[guid] = true
			end
			list[#list + 1] = entry
		end
	end
	for guid in pairs(groupCache) do
		if not seenGUID[guid] then
			groupCache[guid] = nil
		end
	end
	table.sort(list, function(a, b)
		return a.name < b.name
	end)
	return list
end

function ns.ReadGroupMember(unit, state, index)
	local name = UnitName(unit)
	local _, classFile = UnitClass(unit)
	local entry = { unit = unit, name = (name and not issecretvalue(name)) and name or unit, class = classFile,
		flask = {}, elixir = {}, food = {}, other = {} }
	if state == "offline" then
		entry.offline = true
	elseif state == "far" then
		entry.far = true
	else
		local auras = ns.ReadAuras(unit)
		local seen = {}
		for spellID, aura in pairs(auras.bySpell) do
			local def = index.bySpell[spellID] or (aura.name and not issecretvalue(aura.name) and index.byName[strlower(aura.name)])
			if def and not seen[def.key] then
				seen[def.key] = true
				local bucket = CHECK_CATS[def.cat] or "other"
				if def.stack == "food" then
					bucket = "food"
				end
				local rem = ns.AuraRemaining(aura)
				table.insert(entry[bucket], { name = ns.ItemName(def), remaining = rem, expires = rem and GetTime() + rem })
			end
		end
		if #entry.food == 0 and auras.byName[WELL_FED] then
			local rem = ns.AuraRemaining(auras.byName[WELL_FED])
			table.insert(entry.food, { name = "Well Fed", remaining = rem, expires = rem and GetTime() + rem })
		end
	end
	return entry
end

-- Group report: one short line per missing buff type, so each chat line makes sense on its
-- own ("No flask (4): Ann, Bob, ..."). Long name lists wrap onto "(cont.)" lines.
local REPORT_TYPES = { { "flask", "No flask" }, { "elixir", "No elixir" }, { "food", "No food buff" } }

function ns.GroupReportLines(list, max)
	max = max or 250
	local checked, away = 0, 0
	local missing = {}
	for _, t in ipairs(REPORT_TYPES) do
		missing[t[1]] = {}
	end
	for _, e in ipairs(list) do
		if e.offline or e.far then
			away = away + 1
		else
			checked = checked + 1
			for _, t in ipairs(REPORT_TYPES) do
				if #e[t[1]] == 0 then
					table.insert(missing[t[1]], e.name)
				end
			end
		end
	end
	local awayText = away > 0 and string.format(" (%d out of range or offline, not checked)", away) or ""
	local any = false
	for _, t in ipairs(REPORT_TYPES) do
		any = any or #missing[t[1]] > 0
	end
	if not any then
		return { string.format("ConsumePrep: all %d players in range have flask, elixir and food.%s", checked, awayText) }
	end
	local lines = { string.format("ConsumePrep buff check, %d players%s:", checked, awayText) }
	for _, t in ipairs(REPORT_TYPES) do
		local names = missing[t[1]]
		if #names > 0 then
			local prefix = string.format("%s (%d): ", t[2], #names)
			local line = prefix
			for i, name in ipairs(names) do
				local piece = name .. (i < #names and ", " or "")
				if #line + #piece > max and line ~= prefix then
					lines[#lines + 1] = strtrim(line):gsub(",$", "")
					prefix = t[2] .. " (cont.): "
					line = prefix
				end
				line = line .. piece
			end
			lines[#lines + 1] = line
		end
	end
	return lines
end

function ns.GroupReportText(list)
	return table.concat(ns.GroupReportLines(list), "\n")
end

-- Splits text into chat-sized lines (the game rejects messages over 255 characters),
-- breaking after ", " or " | " where possible.
function ns.SplitChat(text, max)
	max = max or 250
	local lines = {}
	if text:find("\n") then
		for part in text:gmatch("[^\n]+") do
			for _, l in ipairs(ns.SplitChat(part, max)) do
				lines[#lines + 1] = l
			end
		end
		return lines
	end
	while #text > max do
		local window = text:sub(1, max)
		local cut = window:match(".*()[,|] ")
		if not cut or cut < 40 then
			cut = max
		end
		lines[#lines + 1] = strtrim(text:sub(1, cut))
		text = strtrim(text:sub(cut + 1))
	end
	if #text > 0 then
		lines[#lines + 1] = text
	end
	return lines
end

local function openChatWith(text)
	if ChatFrameUtil and ChatFrameUtil.OpenChat then
		return pcall(ChatFrameUtil.OpenChat, text)
	elseif ChatFrame_OpenChat then
		return pcall(ChatFrame_OpenChat, text)
	end
	return false
end

local function shortError(err)
	err = tostring(err or "")
	return (err:gsub("^.*:%d+: ", ""))
end

-- When the game won't let the addon post (e.g. inside a raid instance), the line goes into
-- your chat box instead: pressing Enter yourself is always allowed.
local pendingReport
local function reportFallback(lines, from, channel, why)
	local slash = channel == "RAID" and "/ra " or (channel == "INSTANCE_CHAT" and "/i " or "/p ")
	ns.Print("The game didn't let ConsumePrep post to %s chat%s. The report is in your chat box: press Enter to send it.",
		strlower(channel == "INSTANCE_CHAT" and "instance" or channel), why and why ~= "" and (" (" .. why .. ")") or "")
	if not openChatWith(slash .. lines[from]) then
		ns.Print("%s", lines[from])
	end
	for i = from + 1, #lines do
		ns.Print("%s", lines[i])
	end
end

function ns.SendGroupReport(text)
	local channel
	if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not IsInGroup(LE_PARTY_CATEGORY_HOME) then
		channel = "INSTANCE_CHAT"
	else
		channel = IsInRaid() and "RAID" or (IsInGroup() and "PARTY")
	end
	if not channel then
		ns.Print("%s", text)
		return
	end
	local lines = ns.SplitChat(text)
	-- known lockdown (newer clients): don't even try
	if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
		local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
		if ok and locked then
			reportFallback(lines, 1, channel, "chat is locked for addons here")
			return
		end
	end
	local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or _G.SendChatMessage
	if not send then
		reportFallback(lines, 1, channel)
		return
	end
	pendingReport = { lines = lines, channel = channel, at = GetTime() }
	for i, line in ipairs(lines) do
		local ok, err = pcall(send, line, channel)
		if not ok then
			pendingReport = nil
			reportFallback(lines, i, channel, shortError(err))
			return
		end
	end
end

-- A blocked call doesn't always raise an error; the game fires ADDON_ACTION_BLOCKED instead.
function ns.OnActionBlocked(addon)
	if addon == ADDON and pendingReport and GetTime() - pendingReport.at < 3 then
		local r = pendingReport
		pendingReport = nil
		reportFallback(r.lines, 1, r.channel, "blocked by the game")
	end
end

-- Learn which aura an item gives: after you use a consumable, the new aura that appeared.
local lastAuraIds = {}
local itemSpellMap
local function itemForSpell(spellID)
	if not itemSpellMap then
		itemSpellMap = {}
		for key in pairs(ns.ITEMS) do
			local def = ns.GetDef(key)
			if def and def.id and C_Item.GetItemSpell then
				local _, sid = C_Item.GetItemSpell(def.id)
				if sid then
					itemSpellMap[sid] = def.id
				end
			end
		end
	end
	return itemSpellMap[spellID]
end

function ns.SnapshotPlayerAuras()
	if ns.AurasReadable() then
		local set = {}
		for _, id in ipairs(ns.ReadAuras("player").ids) do
			set[id] = true
		end
		lastAuraIds = set
	end
end

-- A buff you just gave yourself: cast by you (not a priest's Fortitude landing at the same time)
-- and started in the last few seconds.
local function freshOwnAura(aura)
	if not aura then
		return false
	end
	local src = aura.sourceUnit
	if src ~= nil and not issecretvalue(src) and src ~= "player" then
		return false
	end
	local d, exp = aura.duration, aura.expirationTime
	if type(d) == "number" and type(exp) == "number" and not issecretvalue(d) and not issecretvalue(exp) and d > 0 and exp > 0 then
		local elapsed = d - (exp - GetTime())
		if elapsed > 5 then
			return false
		end
	end
	return true
end

function ns.OnPlayerSpellcast(spellID)
	if not spellID or issecretvalue(spellID) then
		return
	end
	local itemID = itemForSpell(spellID)
	if not itemID then
		return
	end
	local before = lastAuraIds
	local def = ns.ITEMS[tostring(itemID)]
	local wasEnchant = ns.ReadWeaponEnchants().enchant
	if def and (def.stack == "weapon" or def.stack == "poison") then
		C_Timer.After(0.8, function()
			local now = ns.ReadWeaponEnchants().enchant
			for _, slot in ipairs({ 16, 17 }) do
				local id = now[slot]
				if id and id ~= wasEnchant[slot] then
					ns.db.learned.enchant = ns.db.learned.enchant or {}
					ns.db.learned.enchant[id] = itemID
				end
			end
			ns.RequestRefresh()
		end)
	end
	C_Timer.After(0.6, function()
		if not ns.AurasReadable() then
			return
		end
		local auras = ns.ReadAuras("player")
		local newest, best
		for _, id in ipairs(auras.ids) do
			if not before[id] and not ns.NON_ITEM_AURAS[id] and freshOwnAura(auras.bySpell[id]) then
				local rem = ns.AuraRemaining(auras.bySpell[id]) or 0
				if not best or rem > best then
					newest, best = id, rem
				end
			end
		end
		if newest and newest ~= spellID then
			ns.db.learned.aura = ns.db.learned.aura or {}
			ns.db.learned.aura[itemID] = newest
			ns.ResetConsumableIndex()
		end
		-- the buff you just got tells how long it really lasts
		local learnedId = ns.db.learned.aura and ns.db.learned.aura[itemID]
		local aura = (newest and auras.bySpell[newest]) or (learnedId and auras.bySpell[learnedId]) or auras.bySpell[spellID]
		if ns.LearnAuraDuration(itemID, aura) then
			ns.RequestRefresh()
		end
		ns.SnapshotPlayerAuras()
	end)
end

-------------------------------------------------------------------------------------------
-- Auctionator
-------------------------------------------------------------------------------------------
-------------------------------------------------------------------------------------------
-- Prices from Auctionator's scans (its database; nothing is scanned by ConsumePrep).
-------------------------------------------------------------------------------------------
function ns.PricesAvailable()
	return Auctionator and Auctionator.API and Auctionator.API.v1
		and type(Auctionator.API.v1.GetAuctionPriceByItemID) == "function" or false
end

-- Copper per item, or nil when Auctionator has never seen it.
function ns.ItemPrice(id)
	if not id or not ns.PricesAvailable() then
		return nil
	end
	local ok, price = pcall(Auctionator.API.v1.GetAuctionPriceByItemID, "ConsumePrep", id)
	if ok and type(price) == "number" and price > 0 then
		return price
	end
	return nil
end

-- The cheapest version you can buy of an item with weaker versions (Mighty / Great / Rage
-- Potion): its ID and price per item, or nil when there's nothing cheaper with a known price.
function ns.CheapestVersion(def)
	local alts = def and (def.alts or (ns.Alternatives and ns.Alternatives(def.id)))
	if not alts or not ns.PricesAvailable() then
		return nil
	end
	local current = ns.ItemPrice(def.id)
	local bestID, bestPrice
	for _, id in ipairs(alts) do
		local p = not ns.IsSoulbound(id) and ns.ItemPrice(id)
		if p and (not bestPrice or p < bestPrice) then
			bestID, bestPrice = id, p
		end
	end
	if bestID and bestID ~= def.id and (not current or bestPrice < current) then
		return bestID, bestPrice, current
	end
	return nil
end

-- Days since Auctionator last saw the item (nil if unknown).
function ns.ItemPriceAge(id)
	local fn = ns.PricesAvailable() and Auctionator.API.v1.GetAuctionAgeByItemID
	if not id or type(fn) ~= "function" then
		return nil
	end
	local ok, age = pcall(fn, "ConsumePrep", id)
	return ok and type(age) == "number" and age or nil
end

-- 1234567 copper -> "123g 45s"; big amounts drop the silver, small ones show copper.
function ns.FormatMoney(copper)
	copper = math.floor((copper or 0) + 0.5)
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local G, S, C = "|cffffd100g|r", "|cffc7c7cfs|r", "|cffeda55fc|r"
	if g >= 100 then
		return g .. G
	elseif g > 0 then
		return s > 0 and (g .. G .. " " .. s .. S) or (g .. G)
	elseif s > 0 then
		return s .. S
	end
	return c .. C
end

-- Sums count(def) * price over defs. Returns copper, number of items priced, number unpriced.
function ns.CostOf(defs, count)
	local total, priced, unpriced = 0, 0, 0
	for _, def in ipairs(defs) do
		local n = count(def) or 0
		if n > 0 then
			local p = ns.ItemPrice(def.id)
			if p then
				total = total + p * n
				priced = priced + 1
			else
				unpriced = unpriced + 1
			end
		end
	end
	return total, priced, unpriced
end

function ns.AuctionatorAvailable()
	return Auctionator and Auctionator.API and Auctionator.API.v1
		and type(Auctionator.API.v1.CreateShoppingList) == "function"
		and type(Auctionator.API.v1.ConvertToSearchString) == "function"
end

function ns.ShoppingListName(specKey)
	local name = ns.db.settings.listName
	if not name or strtrim(name) == "" then
		name = "ConsumePrep"
	end
	if name:find("%%s") then
		name = name:gsub("%%s", ns.SpecLabel(specKey))
	end
	return name
end

-- Auctionator list name for a scope: the whole plan (raidKey nil) or one raid.
function ns.ListNameFor(specKey, raidKey)
	local name = ns.ShoppingListName(specKey)
	local raid = raidKey and ns.RaidByKey(raidKey)
	if raid then
		name = name .. " - " .. raid.name
	end
	return name
end

-- Remembered tick choices in the send dialog, per spec. nil = default (ticked when short).
local function sendChoices(specKey)
	local state = ns.GetSpecState(specKey)
	state.sendChoice = state.sendChoice or {}
	return state.sendChoice
end

function ns.SetSendChoice(specKey, key, checked)
	sendChoices(specKey)[key] = checked and true or false
end

function ns.ClearSendChoices(specKey)
	local state = ns.GetSpecState(specKey)
	state.sendChoice = nil
end

-- "As materials": send what the item is made from instead of the item.
function ns.SetSendAsMats(specKey, key, on)
	local state = ns.GetSpecState(specKey)
	state.sendMats = state.sendMats or {}
	state.sendMats[key] = on and true or false
end

-- Items offered in the send dialog: everything the plan (or one raid) needs.
-- checked: remembered choice, else ticked when you are short.
-- qty: what's missing, or a full raid's worth when you already have enough.
function ns.SendCandidates(specKey, raidKey)
	local source
	if raidKey then
		source = ns.RaidReadiness(specKey, raidKey).items
	else
		source = {}
		for _, def in ipairs(ns.BuildPlan(specKey)) do
			if def.on and def.applies and def.need > 0 then
				source[#source + 1] = def
			end
		end
	end
	local choices = sendChoices(specKey)
	local matsChoice = ns.GetSpecState(specKey).sendMats or {}
	local list = {}
	-- "Subtract what I have" off: send the full amount, the same as the plan's Buy column
	local subtract = ns.db.settings.subtractOwned ~= false
	for _, def in ipairs(source) do
		local short = subtract and math.max(0, def.need - def.have) or def.need
		local choice = choices[def.key]
		local soulbound = ns.IsSoulbound(def.id)
		local recipe = ns.GetRecipe(def.id)
		local asMats = matsChoice[def.key]
		if asMats == nil then
			-- soulbound quest rewards: the hand-in items are what you can buy
			asMats = soulbound and recipe ~= nil
		end
		asMats = asMats and recipe ~= nil
		local checked
		if choice == nil then
			checked = short > 0
		else
			checked = choice
		end
		-- a soulbound item can only be sent as its materials
		local sendable = not soulbound or asMats
		local cheapID, cheapPrice, curPrice = ns.CheapestVersion(def)
		list[#list + 1] = {
			key = def.key,
			def = def,
			name = def.displayName,
			cheapID = cheapID,
			cheapPrice = cheapPrice,
			curPrice = curPrice,
			have = def.have,
			need = def.need,
			short = short,
			checked = checked and sendable,
			qty = short > 0 and short or def.need,
			soulbound = soulbound,
			recipe = recipe,
			asMats = asMats,
			sendable = sendable,
		}
	end
	return list
end

-- Turns ticked candidates into shopping entries: items, or their materials (added up across
-- items, minus materials you already own when "subtract what I have" is on).
function ns.ExpandEntries(cands)
	local entries, byName, mats, matOrder = {}, {}, {}, {}
	local function add(name, id, qty)
		if qty <= 0 then
			return
		end
		local e = byName[name]
		if e then
			e.qty = e.qty + qty
		else
			e = { name = name, id = id, qty = qty }
			byName[name] = e
			entries[#entries + 1] = e
		end
	end
	for _, c in ipairs(cands) do
		if c.checked and (c.qty or 0) > 0 and c.sendable ~= false then
			if c.asMats and c.recipe then
				local crafts = math.ceil(c.qty / math.max(1, c.recipe.makes or 1))
				for _, m in ipairs(c.recipe.mats) do
					if not mats[m[1]] then
						mats[m[1]] = { id = m[1], name = ns.ItemName({ id = m[1], name = m[3] }), qty = 0 }
						matOrder[#matOrder + 1] = m[1]
					end
					mats[m[1]].qty = mats[m[1]].qty + crafts * m[2]
				end
			elseif c.cheapID and ns.db.settings.sendCheapest then
				-- "Buy the cheapest version": the same amount of the cheapest weaker version
				add(ns.ItemName({ id = c.cheapID, name = ns.Database and ns.Database.Name(c.cheapID) }), c.cheapID, c.qty)
			else
				add(c.name, c.def and c.def.id, c.qty)
			end
		end
	end
	for _, id in ipairs(matOrder) do
		local m = mats[id]
		local qty = m.qty
		if ns.db.settings.subtractOwned then
			qty = qty - (ns.GetHave({ id = id, name = m.name }) or 0)
		end
		add(m.name, id, qty)
	end
	return entries
end

-- entries: { {name=, qty=}, ... }
function ns.SendEntries(listName, entries)
	if not ns.AuctionatorAvailable() then
		ns.Print("Auctionator is not loaded. Use the Import / Export tab to copy the list instead.")
		return false
	end
	local strings = {}
	for _, e in ipairs(entries) do
		if e.qty and e.qty > 0 then
			local ok, str = pcall(Auctionator.API.v1.ConvertToSearchString, ns.CALLER_ID, {
				searchString = e.name,
				isExact = true,
				categoryKey = "",
				quantity = e.qty,
			})
			if ok and str then
				strings[#strings + 1] = str
			end
		end
	end
	if #strings == 0 then
		ns.Print("Nothing selected to send.")
		return false
	end
	local ok, err = pcall(Auctionator.API.v1.CreateShoppingList, ns.CALLER_ID, listName, strings)
	if not ok then
		ns.Print("Auctionator refused the list: %s", tostring(err))
		return false
	end
	ns.Print("Sent %d items to Auctionator shopping list \"%s\".", #strings, listName)
	return true
end

-- Sends the ticked candidates with their default quantities (no dialog).
function ns.SendToAuctionator(specKey, raidKey)
	local entries = ns.ExpandEntries(ns.SendCandidates(specKey, raidKey))
	if #entries == 0 then
		ns.Print("Nothing to buy - you are fully stocked.")
		return true
	end
	return ns.SendEntries(ns.ListNameFor(specKey, raidKey), entries)
end

-------------------------------------------------------------------------------------------
-- Text export / import
-------------------------------------------------------------------------------------------
function ns.ExportText(specKey, shoppingOnly)
	local lines = { "# ConsumePrep - " .. ns.SpecLabel(specKey) }
	if shoppingOnly then
		-- what you'd send to Auctionator: no soulbound items, materials where you chose them
		for _, e in ipairs(ns.ExpandEntries(ns.SendCandidates(specKey))) do
			lines[#lines + 1] = string.format("%dx %s", e.qty, e.name)
		end
		return table.concat(lines, "\n")
	end
	local currentCat
	for _, def in ipairs(ns.BuildPlan(specKey)) do
		if (not shoppingOnly and def.on) or (shoppingOnly and def.on and def.applies and def.buy > 0) then
			if def.cat ~= currentCat then
				currentCat = def.cat
				local cat = ns.GetCategory(def.cat)
				lines[#lines + 1] = "[" .. (cat and cat.name or def.cat) .. "]"
			end
			local qty = shoppingOnly and def.buy or def.need
			lines[#lines + 1] = string.format("%dx %s", qty, def.displayName)
		end
	end
	return table.concat(lines, "\n")
end

-------------------------------------------------------------------------------------------
-- Setup CSV: a spec's whole setup as comma-separated text people can paste to each other.
-- One row per item. "General" rows are the main list (in order); rows for a raid or activity
-- hold only what that one changes (empty cells = same as General).
-------------------------------------------------------------------------------------------
local CSV_MAGIC = "ConsumePrep setup"
local CSV_FIELDS = { "mode", "dur", "fixed", "perBoss", "trash", "rate", "mult", "charges", "persist", "pick", "raids" }
local CSV_HEADER = { "list", "category", "item_id", "item", "use" }
for _, f in ipairs(CSV_FIELDS) do
	CSV_HEADER[#CSV_HEADER + 1] = f
end

local function csvCell(v)
	if v == nil then
		return ""
	end
	-- raids: "BD;ONY" (an empty set means every raid)
	if type(v) == "table" then
		local keys = {}
		for k, on in pairs(v) do
			if on then
				keys[#keys + 1] = k
			end
		end
		table.sort(keys)
		return table.concat(keys, ";")
	end
	if type(v) == "boolean" then
		return v and "1" or "0"
	end
	v = tostring(v)
	if v:find('[,"\n]') then
		v = '"' .. v:gsub('"', '""') .. '"'
	end
	return v
end

function ns.ParseCSVLine(line)
	local cells, i, n = {}, 1, #line
	while i <= n + 1 do
		local c = line:sub(i, i)
		if c == '"' then
			local buf, j = {}, i + 1
			while j <= n do
				local ch = line:sub(j, j)
				if ch == '"' then
					if line:sub(j + 1, j + 1) == '"' then
						buf[#buf + 1] = '"'
						j = j + 2
					else
						j = j + 1
						break
					end
				else
					buf[#buf + 1] = ch
					j = j + 1
				end
			end
			cells[#cells + 1] = table.concat(buf)
			local comma = line:find(",", j, true)
			i = comma and comma + 1 or n + 2
		else
			local comma = line:find(",", i, true)
			cells[#cells + 1] = strtrim(line:sub(i, (comma or n + 1) - 1))
			i = comma and comma + 1 or n + 2
		end
	end
	return cells
end

local function itemRef(key, def)
	-- leveling ladders and built-ins without a fixed ID travel by their key
	if not tonumber(key) and ns.ITEMS[key] then
		return key
	end
	return def.id or ""
end

function ns.ExportCSV(specKey)
	local state = ns.GetSpecState(specKey)
	local lines = {
		CSV_MAGIC .. "," .. csvCell(ns.SpecLabel(specKey)),
		"# Paste into ConsumePrep > Settings > Import / Export. Empty cells use the default.",
		table.concat(CSV_HEADER, ","),
	}
	local keys = {}
	for key in pairs(state.items) do
		if ns.GetDef(key) then
			keys[#keys + 1] = key
		end
	end
	local catIndex = {}
	for i, c in ipairs(ns.db.categories) do
		catIndex[c.key] = i
	end
	table.sort(keys, function(a, b)
		local ca, cb = catIndex[ns.GetDef(a).cat] or 999, catIndex[ns.GetDef(b).cat] or 999
		if ca ~= cb then
			return ca < cb
		end
		return (state.items[a].pos or 0) < (state.items[b].pos or 0)
	end)
	local function row(listName, key, values)
		local def = ns.GetDef(key)
		local cat = ns.GetCategory(def.cat)
		local cells = { csvCell(listName), csvCell(cat and cat.name or def.cat), csvCell(itemRef(key, def)),
			csvCell(ns.ItemName(def) or def.name), csvCell(values.on) }
		for _, f in ipairs(CSV_FIELDS) do
			cells[#cells + 1] = csvCell(values[f])
		end
		lines[#lines + 1] = table.concat(cells, ",")
	end
	for _, key in ipairs(keys) do
		local e = state.items[key]
		local values = { on = e.on ~= false }
		-- your own items carry their whole definition, so they arrive the same on another PC
		local custom = not ns.ITEMS[key] and ns.GetDef(key)
		for _, f in ipairs(CSV_FIELDS) do
			values[f] = e[f]
			if values[f] == nil and custom then
				values[f] = custom[f]
			end
		end
		row("General", key, values)
	end
	for _, ctx in ipairs(ns.CONTEXTS) do
		local ov = state.raidOverrides and state.raidOverrides[ctx.key]
		if ov then
			for _, key in ipairs(keys) do
				if ov[key] and next(ov[key]) then
					row(ctx.name, key, ov[key])
				end
			end
		end
	end
	return table.concat(lines, "\n")
end

function ns.IsSetupCSV(text)
	local first = strtrim(((text or ""):match("^%s*([^\n]*)")) or "")
	return first:find("^" .. CSV_MAGIC) ~= nil or first:lower():find("^list,category,item_id") ~= nil
end

local function contextByName(name)
	local lname = strlower(strtrim(name or ""))
	if lname == "" or lname == "general" then
		return nil
	end
	for _, ctx in ipairs(ns.CONTEXTS) do
		if strlower(ctx.name) == lname or strlower(ctx.key) == lname or (ctx.short and strlower(ctx.short) == lname) then
			return ctx.key
		end
	end
	return false
end

local function csvValue(f, v)
	if v == "" or v == nil then
		return nil
	end
	if f == "mode" then
		return (v == "duration" or v == "fixed" or v == "perBoss" or v == "perHour") and v or nil
	elseif f == "raids" then
		local set
		for k in v:gmatch("[^;%s]+") do
			if ns.RaidByKey(strupper(k)) then
				set = set or {}
				set[strupper(k)] = true
			end
		end
		return set
	elseif f == "persist" or f == "on" then
		return v == "1" or strlower(v) == "true" or strlower(v) == "yes"
	end
	return tonumber(v)
end

-- Returns stats {added=, updated=, overrides=, categories=, unresolved=, skipped=}
function ns.ImportCSV(specKey, text, replace)
	local stats = { added = 0, updated = 0, overrides = 0, categories = 0, unresolved = 0, skipped = 0, lines = 0 }
	local state = ns.GetSpecState(specKey)
	if replace then
		wipe(state.items)
		state.raidOverrides = nil
	end
	local cols
	for raw in (text or ""):gmatch("[^\n]+") do
		local line = strtrim((raw:gsub("\r", "")))
		if line ~= "" and not line:find("^#") and not line:find("^" .. CSV_MAGIC) then
			local cells = ns.ParseCSVLine(line)
			if not cols and strlower(cells[1] or "") == "list" then
				cols = {}
				for i, name in ipairs(cells) do
					cols[strlower(name)] = i
				end
			elseif cols then
				local function get(name)
					local i = cols[strlower(name)]
					return i and cells[i] or ""
				end
				stats.lines = stats.lines + 1
				local ref, name = get("item_id"), get("item")
				local key
				if ref ~= "" and ns.ITEMS[ref] then
					key = ref
				else
					local id = tonumber(ref) or (name ~= "" and ns.LookupItemID(name)) or nil
					key = ns.FindItemKey(id, name ~= "" and name or nil)
					if not key and (id or name ~= "") then
						key = ns.CreateCustomItem({ name = name ~= "" and name or ("item:" .. id), id = id })
						if not id then
							stats.unresolved = stats.unresolved + 1
						end
					end
				end
				local ctx = contextByName(get("list"))
				if not key or ctx == false then
					stats.skipped = stats.skipped + 1
				else
					local fields = { on = csvValue("on", get("use")) }
					for _, f in ipairs(CSV_FIELDS) do
						fields[f] = csvValue(f, get(f))
					end
					if ctx then
						ns.AddItemToSpec(specKey, key, false)
						ns.SetRaidFields(specKey, ctx, key, fields)
						stats.overrides = stats.overrides + 1
					else
						local catName = get("category")
						local cat
						if catName ~= "" then
							cat = ns.FindCategoryByName(catName)
							if not cat then
								cat = ns.AddCategory(catName)
								stats.categories = stats.categories + 1
							end
						end
						local existed = state.items[key] ~= nil
						ns.MoveItemTo(specKey, key, cat and cat.key)
						local entry = state.items[key]
						entry.on = fields.on ~= false
						for _, f in ipairs(CSV_FIELDS) do
							entry[f] = fields[f]
						end
						if existed then
							stats.updated = stats.updated + 1
						else
							stats.added = stats.added + 1
						end
					end
				end
			end
		end
	end
	return stats
end

-- Parses one import line. Returns nil for blank/comment lines, or
-- { header = "Category" } or { name=, id=, qty= }.
function ns.ParseImportLine(line)
	line = strtrim(((line or ""):gsub("\r", "")))
	if line == "" or line:find("^//") or line:find("^%-%-") then
		return nil
	end
	local header = line:match("^%[(.+)%]$") or line:match("^#+%s*(.+)$")
	if header then
		header = strtrim(header)
		if header:lower():find("^consumeprep") then
			return nil
		end
		return { header = header }
	end
	local cat = line:match("^[Cc]ategory%s*:%s*(.+)$")
	if cat then
		return { header = strtrim(cat) }
	end

	local qty
	local rest = line
	-- leading "12x Name", "12 x Name", "x12 Name"
	local n, r = rest:match("^(%d+)%s*[xX%*]%s+(.+)$")
	if not n then
		n, r = rest:match("^(%d+)[xX%*](.+)$")
	end
	if not n then
		n, r = rest:match("^[xX](%d+)%s+(.+)$")
	end
	if n then
		qty, rest = tonumber(n), r
	else
		-- trailing "Name x12", "Name, 12", "Name: 12", "Name = 12", "Name *12", "Name (12)", "Name - 12", "Name\t12"
		local r2, n2 = rest:match("^(.-)%s*[xX%*]%s*(%d+)$")
		if not r2 then
			r2, n2 = rest:match("^(.-)%s*[,;:=%-]%s*(%d+)$")
		end
		if not r2 then
			r2, n2 = rest:match("^(.-)%s*%((%d+)%)$")
		end
		if not r2 then
			r2, n2 = rest:match("^(.-)\t+(%d+)$")
		end
		-- "item:12345 5" / "[link] 5" / "12345 5": a bare trailing count is safe after an item reference
		if not r2 then
			local ref, n3 = rest:match("^(.-%S)%s+(%d+)$")
			if ref and (ref:find("|Hitem:") or ref:find("^item[:=]%d+$") or ref:find("^%d+$") or ref:find("^%[.+%]$")) then
				r2, n2 = ref, n3
			end
		end
		if r2 and r2 ~= "" then
			qty, rest = tonumber(n2), r2
		end
	end
	rest = strtrim(rest)

	local id = tonumber(rest:match("|Hitem:(%d+)") or rest:match("item[:=](%d+)") or rest:match("^(%d+)$"))
	local name = rest:match("|h%[(.-)%]|h") or rest:match("^%[(.-)%]$")
	if not id and not name then
		name = rest
	end
	if name then
		name = strtrim(name)
		if name == "" then
			name = nil
		end
	end
	if not id and not name then
		return nil
	end
	return { id = id, name = name, qty = qty }
end

-- Imports text into a spec. Returns stats {added=, updated=, unresolved=, categories=}
function ns.ImportText(specKey, text, replace)
	if ns.IsSetupCSV(text) then
		return ns.ImportCSV(specKey, text, replace)
	end
	local stats = { added = 0, updated = 0, unresolved = 0, categories = 0, lines = 0 }
	if replace then
		local state = ns.GetSpecState(specKey)
		for key in pairs(state.items) do
			state.items[key] = nil
		end
	end
	local currentCat
	for line in (text or ""):gmatch("[^\n]+") do
		local p = ns.ParseImportLine(line)
		if p and p.header then
			local cat = ns.FindCategoryByName(p.header)
			if not cat then
				cat = ns.AddCategory(p.header)
				stats.categories = stats.categories + 1
			end
			currentCat = cat and cat.key
		elseif p then
			stats.lines = stats.lines + 1
			local id = p.id or ns.LookupItemID(p.name)
			local key = ns.FindItemKey(id, p.name)
			local isNew = false
			if not key then
				local name = p.name
				if not name and id then
					name = (C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or ("item:" .. id)
					ns.RequestItem(id)
				end
				key = ns.CreateCustomItem({ name = name, id = id, cat = currentCat or "OTHER", mode = "fixed", fixed = p.qty or 1 })
				isNew = true
				if not id then
					stats.unresolved = stats.unresolved + 1
				end
			end
			local state = ns.GetSpecState(specKey)
			local existed = state.items[key] ~= nil
			local entry = ns.AddItemToSpec(specKey, key, true)
			entry.on = true
			if p.qty then
				entry.mode = "fixed"
				entry.fixed = p.qty
			end
			if currentCat and not isNew then
				ns.SetDefFields(key, { cat = currentCat })
			end
			if existed then
				stats.updated = stats.updated + 1
			else
				stats.added = stats.added + 1
			end
		end
	end
	return stats
end

-------------------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------------------
local frame = CreateFrame("Frame")
ns.eventFrame = frame

local function safeRegister(event)
	pcall(frame.RegisterEvent, frame, event)
end

local refreshPending = false
function ns.RequestRefresh()
	if refreshPending then
		return
	end
	refreshPending = true
	C_Timer.After(0.3, function()
		refreshPending = false
		-- UI.Refresh asks the tracker to update too (once, throttled)
		if ns.UI and ns.UI.Refresh then
			ns.UI.Refresh()
		elseif ns.Tracker then
			ns.Tracker.Request()
		end
	end)
end

local bankOpen = false

local function inRaidAlert()
	if not ns.db.settings.readyAlert then
		return
	end
	local key = ns.InstanceRaidKey()
	for _, raid in ipairs(ns.RAIDS) do
		if raid.key == key then
			local specKey = ns.GetCurrentSpec()
			local r = ns.RaidReadiness(specKey, raid.key)
			if r.missing == 0 then
				ns.Print("|cff00ff00Raid ready|r for %s (%s).", raid.name, ns.SpecLabel(specKey))
			else
				local parts = {}
				for _, def in ipairs(r.items) do
					if def.short > 0 then
						parts[#parts + 1] = string.format("%s %d/%d", def.displayName, def.have, def.need)
					end
				end
				ns.Print("%s%d%% ready|r for %s, %d short: %s", r.haveUnits > 0 and "|cffffcc44" or "|cffff5555", r.percent, raid.name, r.missing, table.concat(parts, ", "))
			end
			return
		end
	end
end

frame:SetScript("OnEvent", function(_, event, arg1, ...)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		ns.InitDB()
		if ns.UI and ns.UI.OnLoad then
			ns.UI.OnLoad()
		end
		ns.UpdateWidgets()
		if C_Timer and ns.UI and ns.UI.CheckWhatsNew then
			C_Timer.After(5, function()
				pcall(ns.UI.CheckWhatsNew)
			end)
		end
	elseif event == "PLAYER_LEVEL_UP" then
		ns.OnLevelUp(tonumber(arg1) or ns.PlayerLevel())
	elseif event == "PLAYER_ENTERING_WORLD" then
		if ns.cdb and not ns.cdb.level then
			ns.cdb.level = ns.PlayerLevel()
		end
		ns.ScanBags()
		ns.RequestRefresh()
		C_Timer.After(3, inRaidAlert)
	elseif event == "BAG_UPDATE_DELAYED" then
		ns.ScanBags()
		if bankOpen then
			ns.ScanBank()
		end
		ns.RequestRefresh()
	elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
		if Enum.PlayerInteractionType and arg1 == Enum.PlayerInteractionType.Banker then
			bankOpen = true
			C_Timer.After(0.5, function()
				ns.ScanBank()
				ns.RequestRefresh()
			end)
		end
	elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
		if Enum.PlayerInteractionType and arg1 == Enum.PlayerInteractionType.Banker then
			ns.ScanBank()
			bankOpen = false
		end
	elseif event == "BANKFRAME_OPENED" then
		bankOpen = true
		C_Timer.After(0.5, function()
			ns.ScanBank()
			ns.RequestRefresh()
		end)
	elseif event == "BANKFRAME_CLOSED" then
		bankOpen = false
	elseif event == "MAIL_SHOW" or event == "MAIL_INBOX_UPDATE" then
		ns.ScanMail()
		ns.RequestRefresh()
	elseif event == "MAIL_SEND_SUCCESS" then
		ns.OnMailSent()
	elseif event == "ITEM_DATA_LOAD_RESULT" or event == "GET_ITEM_INFO_RECEIVED" then
		ns.RequestRefresh()
	elseif event == "UNIT_AURA" or event == "UNIT_INVENTORY_CHANGED" or event == "GROUP_ROSTER_UPDATE" then
		if event == "UNIT_AURA" then
			if not ns.IsGroupUnit(arg1) then
				return -- target, focus, nameplates: not ours to check
			end
			ns.MarkGroupUnitDirty(arg1)
		elseif event == "GROUP_ROSTER_UPDATE" then
			ns.ResetGroupCheckCache() -- unit tokens move around when the roster changes
		end
		if ns.UI.OnBuffsChanged then
			ns.UI.OnBuffsChanged(arg1)
		end
		-- the tracker checks only you: roster changes matter only when you join or leave a group
		local grouped = IsInGroup and IsInGroup() or false
		if ns.Tracker and (arg1 == "player" or (event == "GROUP_ROSTER_UPDATE" and grouped ~= ns.wasGrouped)) then
			ns.Tracker.Request()
		end
		ns.wasGrouped = grouped
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if arg1 == "player" then
			ns.OnPlayerSpellcast(select(2, ...))
		end
	elseif event == "SKILL_LINES_CHANGED" or event == "LEARNED_SPELL_IN_TAB" or event == "TRADE_SKILL_LIST_UPDATE" then
		if event == "TRADE_SKILL_LIST_UPDATE" then
			pcall(ns.LearnRecipes)
		end
		ns.InvalidateProfessions()
		ns.RequestRefresh()
	elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
		ns.OnActionBlocked(arg1)
	elseif event == "PLAYER_REGEN_DISABLED" then
		-- InCombatLockdown() is still false here: remember it so nothing re-shows secure buttons
		ns.inCombat = true
		if ns.UI.OnCombatStart then
			ns.UI.OnCombatStart()
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		ns.inCombat = false
		ns.SnapshotPlayerAuras()
		if ns.UI.OnCombatEnd then
			ns.UI.OnCombatEnd()
		end
	elseif event == "PLAYER_TALENT_UPDATE" or event == "TRAIT_CONFIG_UPDATED"
		or event == "ACTIVE_PLAYER_SPECIALIZATION_CHANGED" or event == "CHARACTER_POINTS_CHANGED" then
		ns.InvalidateSpec()
		ns.RequestRefresh()
	end
end)

frame:RegisterEvent("ADDON_LOADED")
if hooksecurefunc and _G.SendMail then
	hooksecurefunc("SendMail", function(recipient)
		ns.OnSendMail(recipient)
	end)
end
for _, e in ipairs({
	"PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
	"PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
	"MAIL_SHOW", "MAIL_INBOX_UPDATE", "MAIL_SEND_SUCCESS",
	"ITEM_DATA_LOAD_RESULT", "GET_ITEM_INFO_RECEIVED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED",
	"ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "CHARACTER_POINTS_CHANGED",
	"UNIT_AURA", "UNIT_INVENTORY_CHANGED", "GROUP_ROSTER_UPDATE", "UNIT_SPELLCAST_SUCCEEDED",
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_LEVEL_UP",
	"SKILL_LINES_CHANGED", "LEARNED_SPELL_IN_TAB", "TRADE_SKILL_LIST_UPDATE",
	"ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN",
}) do
	safeRegister(e)
end

-------------------------------------------------------------------------------------------
-- Slash commands
-------------------------------------------------------------------------------------------
SLASH_CONSUMEPREP1 = "/consumeprep"
SLASH_CONSUMEPREP2 = "/cprep"
SlashCmdList.CONSUMEPREP = function(msg)
	msg = strlower(strtrim(msg or ""))
	if msg == "send" then
		ns.UI.OpenSendDialog(nil)
	elseif msg == "ready" then
		local specKey = ns.GetCurrentSpec()
		for _, raid in ipairs(ns.ActiveContexts()) do
			local r = ns.RaidReadiness(specKey, raid.key)
			local status
			if r.state == "ready" then
				status = "|cff00ff00ready|r"
			elseif r.state == "empty" then
				status = "|cffaaaaaanothing planned|r"
			else
				status = string.format("%s%d%% ready|r, %d short", r.state == "partial" and "|cffffcc44" or "|cffff5555", r.percent, r.missing)
			end
			ns.Print("%s: %s", raid.name, status)
		end
	elseif msg == "reset" then
		ns.ResetSpec(ns.GetCurrentSpec())
		ns.RequestRefresh()
		ns.Print("Reset %s to defaults.", ns.SpecLabel(ns.GetCurrentSpec()))
	elseif msg == "check" then
		if not ConsumePrepFrame or not ConsumePrepFrame:IsShown() then
			ns.UI.Toggle()
		end
		ns.UI.SelectTab(3)
	elseif msg == "debug" then
		ns.DebugCheck()
	elseif msg:match("^builddb") then
		local sub = msg:match("^builddb%s+(%S+)")
		if sub == "stop" then
			ns.DBBuilder.Stop()
		elseif sub == "clear" then
			ns.DBBuilder.Clear()
		elseif sub == "status" then
			ns.Print("Item database scan: %s.", ns.DBBuilder.Status())
		else
			ns.DBBuilder.Start(sub == "fresh")
		end
	elseif msg:match("^tooltip") then
		ns.DebugTooltip(msg:match("item:(%d+)") or msg:match("(%d+)"))
	elseif msg == "setup" then
		ns.UI.OpenSetup()
	elseif msg == "tutorial" then
		ns.UI.StartTutorial()
	elseif msg == "report" then
		ns.Raid.Report(true)
	elseif msg == "share" then
		ns.Share.ToChat(ns.UI and ns.UI.GetViewSpec and ns.UI.GetViewSpec() or ns.GetCurrentSpec())
	elseif msg == "readycheck" or msg == "rc" then
		ns.Raid.StartReadyCheck()
	elseif msg == "usage" then
		local lines = ns.Raid.SessionLines(5)
		if #lines == 0 then
			ns.Print("No usage logged yet. What you use inside raids and dungeons is counted from your bags.")
		end
		for _, l in ipairs(lines) do
			ns.Print("%s", l)
		end
	elseif msg == "where" then
		local name, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
		local key = ns.InstanceRaidKey()
		ns.Print("%s (%s), instance ID %s%s", tostring(name), tostring(instanceType), tostring(instanceID),
			key and (" = " .. ns.RaidByKey(key).name) or "")
	elseif msg == "news" or msg == "whatsnew" then
		ns.UI.ShowWhatsNew()
	elseif msg == "bug" then
		ns.UI.OpenFeedback("bug")
	elseif msg == "idea" or msg == "feature" then
		ns.UI.OpenFeedback("idea")
	elseif msg == "tracker" then
		ns.db.settings.showTracker = not ns.db.settings.showTracker
		ns.UpdateWidgets()
		ns.Print("Buff tracker %s.", ns.db.settings.showTracker and "shown" or "hidden")
	elseif msg == "minimap" then
		ns.db.settings.showMinimap = not ns.db.settings.showMinimap
		ns.UpdateWidgets()
		ns.Print("Minimap button %s.", ns.db.settings.showMinimap and "shown" or "hidden")
	elseif msg == "" then
		ns.UI.Toggle()
	else
		if msg ~= "help" then
			ns.Print("Unknown command \"%s\".", msg)
		end
		ns.PrintHelp()
	end
end

ns.SLASH_HELP = {
	{ "", "open / close the window" },
	{ "send", "send the shopping list to Auctionator" },
	{ "ready", "readiness summary in chat" },
	{ "check", "open the buff check" },
	{ "tracker", "show / hide the buff tracker" },
	{ "minimap", "show / hide the minimap button" },
	{ "setup", "choose what you play (Leveling, PvP, Raiding, Custom)" },
	{ "tutorial", "start the guided tutorial" },
	{ "news", "what's new in this version" },
	{ "where", "the raid instance you're in (and its ID)" },
	{ "report", "post who's missing flask, elixir or food to raid/party chat" },
	{ "readycheck", "start a ready check (leader or assist); the buff report follows" },
	{ "share", "put a link to your setup in chat; others with ConsumePrep click it to import" },
	{ "usage", "what you used on your last raid nights" },
	{ "bug", "report a bug (link to a GitHub form)" },
	{ "idea", "suggest a feature" },
	{ "reset", "reset the current spec's list" },
	{ "tooltip <item>", "show how an item's tooltip is read (ID or shift-click)" },
	{ "debug", "print buff and weapon-enchant detection details" },
	{ "help", "this list" },
}

function ns.PrintHelp()
	ns.Print("Commands:")
	for _, c in ipairs(ns.SLASH_HELP) do
		local cmd = c[1] == "" and "/cprep" or ("/cprep " .. c[1])
		local line = string.format("  |cff66bbff%s|r  |cffaaaaaa-|r %s", cmd, c[2])
		if DEFAULT_CHAT_FRAME then
			DEFAULT_CHAT_FRAME:AddMessage(line)
		else
			print(line)
		end
	end
end

function ConsumePrep_OnAddonCompartmentClick()
	ns.UI.Toggle()
end
