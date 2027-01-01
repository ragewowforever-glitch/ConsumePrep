local _, ns = ...

-------------------------------------------------------------------------------------------
-- Class buffs: what the classes in your group can give you, and whether you have it.
-- Matched by spell ID (every rank, single and group versions), with the spell's name as a
-- fallback (in the client's language), so a Forever-only rank ID is still found.
-- Read out of combat only (the game hides auras from addons in combat).
-------------------------------------------------------------------------------------------
local CB = {}
ns.ClassBuffs = CB

-- who: the class that gives it. mana: only for characters that use mana. physical: only
-- for melee, hunters and tanks. party: only from your own party (raid subgroup).
CB.LIST = {
	{ key = "FORT", name = "Power Word: Fortitude", who = "PRIEST",
		spells = { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564 } },
	{ key = "MOTW", name = "Mark of the Wild", who = "DRUID",
		spells = { 1126, 5232, 6756, 5234, 8907, 9884, 9885, 21849, 21850 } },
	{ key = "AI", name = "Arcane Intellect", who = "MAGE", mana = true,
		spells = { 1459, 1460, 1461, 10156, 10157, 23028 } },
	{ key = "SPIRIT", name = "Divine Spirit", who = "PRIEST", mana = true, talent = true,
		spells = { 14752, 14818, 14819, 27841, 27681 } },
	-- in WoW Forever Battle Shout reaches the whole raid within 20 yards
	{ key = "SHOUT", name = "Battle Shout", who = "WARRIOR", physical = true,
		spells = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 } },
	-- WoW Forever's paladins have three raid blessings: one per paladin
	{ key = "KINGS", name = "Blessing of Kings", who = "PALADIN", blessing = true,
		spells = { 20217, 25898 } },
	{ key = "MIGHT", name = "Blessing of Might", who = "PALADIN", blessing = true, physical = true,
		spells = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916 } },
	{ key = "WISDOM", name = "Blessing of Wisdom", who = "PALADIN", blessing = true, mana = true,
		spells = { 19742, 19850, 19852, 19853, 19854, 25290, 25894, 25918 } },
}
-- the order blessings are expected in, as many as there are paladins
CB.BLESSING_ORDER = {
	physical = { "KINGS", "MIGHT", "WISDOM" },
	caster = { "KINGS", "WISDOM", "MIGHT" },
}
CB.HEALTHSTONES = { 5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009, 5510, 19010, 19011, 9421, 19012, 19013 }

local PHYSICAL_ROLES = { MSTR = true, MAGI = true, TANK = true, HUNTER = true }

local spellName = function(id)
	local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
	if not get then
		return nil
	end
	local ok, n = pcall(get, id)
	if ok and type(n) == "string" and n ~= "" and not issecretvalue(n) then
		return n
	end
end

function CB.Icon(buff)
	local get = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
	if get then
		local ok, tex = pcall(get, buff.spells[#buff.spells])
		if ok and tex then
			return tex
		end
	end
	return 136243
end

-- Group members by class: { PRIEST = { "Name", ... } }, and the warriors in your own party.
function CB.Classes()
	local byClass, partyWarriors = {}, {}
	local function add(unit, sameParty)
		if not UnitExists or not UnitExists(unit) then
			return
		end
		local _, class = UnitClass(unit)
		local name = UnitName(unit)
		if class and name and not issecretvalue(name) then
			byClass[class] = byClass[class] or {}
			table.insert(byClass[class], name)
			if class == "WARRIOR" and sameParty then
				partyWarriors[#partyWarriors + 1] = name
			end
		end
	end
	if IsInRaid and IsInRaid() then
		local mySub
		for i = 1, 40 do
			local name, _, sub = GetRaidRosterInfo(i)
			if name and UnitIsUnit and UnitIsUnit("raid" .. i, "player") then
				mySub = sub
			end
		end
		for i = 1, 40 do
			local _, _, sub = GetRaidRosterInfo(i)
			if sub then
				add("raid" .. i, sub == mySub)
			end
		end
	else
		add("player", true)
		for i = 1, 4 do
			add("party" .. i, true)
		end
	end
	return byClass, partyWarriors
end

local function usesMana()
	if UnitPowerType then
		local ok, t = pcall(UnitPowerType, "player")
		if ok and t ~= nil then
			return t == 0
		end
	end
	return true
end

-- The class buffs a group can give you: { { buff=, from = {names} } }. One blessing per paladin
-- (three paladins: Kings, Might and Wisdom together), in the order that helps you most.
function CB.Wanted(byClass, partyWarriors, physical, mana, others)
	others = others or function(t) return t or {} end
	local paladins = others(byClass.PALADIN)
	local blessings = {}
	local order = physical and CB.BLESSING_ORDER.physical or CB.BLESSING_ORDER.caster
	for i = 1, math.min(#paladins, 3) do
		blessings[order[i]] = true
	end
	local out = {}
	for _, buff in ipairs(CB.LIST) do
		local from = buff.party and others(partyWarriors) or others(byClass[buff.who])
		if #from > 0 and not (buff.mana and not mana) and not (buff.physical and not physical)
			and not (buff.blessing and not blessings[buff.key]) then
			out[#out + 1] = { buff = buff, from = from }
		end
	end
	return out
end

-- What you should have from your group: { { buff=, from = {names}, status = "active" |
-- "missing" | "unknown", remaining = sec } }, plus a healthstone line when a warlock is there.
function CB.Expected(specKey)
	local out = {}
	if not (IsInGroup and IsInGroup()) then
		return out
	end
	local byClass, partyWarriors = CB.Classes()
	local spec = ns.SPECS[specKey or ns.GetCurrentSpec()]
	local physical = spec and PHYSICAL_ROLES[spec.role] or false
	local mana = usesMana()
	local readable = ns.AurasReadable()
	local auras = readable and ns.ReadAuras("player") or nil
	local myName = UnitName("player")
	local function others(list)
		local t = {}
		for _, n in ipairs(list or {}) do
			if n ~= myName then
				t[#t + 1] = n
			end
		end
		return t
	end
	local picks = CB.Wanted(byClass, partyWarriors, physical, mana, others)
	for _, pick in ipairs(picks) do
		local buff, from = pick.buff, pick.from
		do
			local e = { buff = buff, from = from, status = "unknown" }
			if auras then
				local aura
				for _, id in ipairs(buff.spells) do
					aura = aura or auras.bySpell[id]
				end
				if not aura then
					local n = spellName(buff.spells[1])
					aura = (n and auras.byName[strlower(n)]) or auras.byName[strlower(buff.name)]
				end
				if aura then
					e.status = "active"
					local exp = aura.expirationTime
					if exp and not issecretvalue(exp) and exp > 0 then
						e.remaining = exp - GetTime()
					end
				else
					e.status = "missing"
				end
			end
			out[#out + 1] = e
		end
	end
	local warlocks = others(byClass.WARLOCK)
	if #warlocks > 0 then
		local have = 0
		for _, id in ipairs(CB.HEALTHSTONES) do
			have = have + (ns.bagCounts[id] or 0)
		end
		out[#out + 1] = { healthstone = true, from = warlocks, status = have > 0 and "active" or "missing", count = have }
	end
	return out
end

function CB.Label(e)
	if e.healthstone then
		return "Healthstone"
	end
	return spellName(e.buff.spells[#e.buff.spells]) or e.buff.name
end

-- "Arcane Intellect (ask Jaina)" for what's missing, for chat lines.
function CB.MissingText(specKey)
	local parts = {}
	for _, e in ipairs(CB.Expected(specKey)) do
		if e.status == "missing" then
			parts[#parts + 1] = string.format("%s (ask %s)", CB.Label(e), e.from[1] or "?")
		end
	end
	return table.concat(parts, ", ")
end

-------------------------------------------------------------------------------------------
-- Coverage: what your ticked list gives, one slot per stacking group, and which consumables
-- a group buff makes pointless (in WoW Forever, Arcane Intellect, Divine Spirit and Fortitude
-- replace Intellect, Spirit and Stamina from consumables). Group buffs you count on are set
-- in the Coverage window; items they replace aren't bought.
-------------------------------------------------------------------------------------------
CB.COVERS = { AI = { int = true }, SPIRIT = { spirit = true }, FORT = { stam = true } }

CB.SLOT_LABELS = {
	flask = "Flask", food = "Well Fed food", agi = "Agility", str = "Strength", int = "Intellect",
	spirit = "Spirit", stam = "Stamina", crit = "Elixir crit (+2%)", armor = "Armor", hp = "Max health",
	regen = "Health regeneration", sp = "Spell damage", ap = "Attack power", weapon = "Weapon oil or stone",
	poison = "Poison", mageblood = "Mana regeneration", alcohol = "Alcohol", physdmg = "+1 physical damage",
	imbue = "Scroll imbue", heal = "Healing", juju_res = "Resistance (Juju)", blasted = "Blasted Lands buff",
	shadow = "Shadow damage", fire = "Fire damage", frost = "Frost damage", nature = "Nature damage",
	holy = "Holy damage", chili = "Dragonbreath Chili", arthas = "Gift of Arthas",
}
-- The sidebar's order, by how much each slot matters: the big buffs first, the niche ones last.
local SLOT_ORDER = { "flask", "food", "str", "agi", "ap", "int", "sp", "heal", "stam", "crit", "spirit", "mageblood",
	"weapon", "poison", "imbue", "armor", "hp", "regen", "blasted", "juju_res", "school", "extras" }
-- slots that share one place in the sidebar (a section each on the right); the items keep
-- their own group, so what stacks still stacks
CB.SCHOOL_SLOTS = { "shadow", "fire", "frost", "nature", "holy" }
CB.MERGED = {
	{ key = "school", label = "Spell school damage", short = "Schools", parts = CB.SCHOOL_SLOTS },
	{ key = "extras", label = "Extras", short = "Extras", parts = { "physdmg", "chili", "arthas" } },
	-- alcohol gives Stamina (and stacks with a Stamina elixir): a section of the Stamina slot
	{ key = "stam", label = "Stamina", short = "Stamina", parts = { "stam", "alcohol" } },
}


-- The buffs a spec gets from your current group (you included: a priest buffs herself).
local NO_MANA = { WARRIOR = true, ROGUE = true }
local groupCache = { at = -10 }
function CB.GroupBuffKeys(specKey)
	local now = GetTime and GetTime() or 0
	if groupCache.spec == specKey and now - groupCache.at < 2 then
		return groupCache.keys
	end
	local keys = {}
	if IsInGroup and IsInGroup() then
		local spec = ns.SPECS[specKey]
		local physical = spec and PHYSICAL_ROLES[spec.role] or false
		local mana = spec and not NO_MANA[spec.class] and specKey ~= "DRUID_CAT" and specKey ~= "DRUID_BEAR"
		local byClass, partyWarriors = CB.Classes()
		for _, pick in ipairs(CB.Wanted(byClass, partyWarriors, physical, mana)) do
			keys[pick.buff.key] = true
		end
	end
	groupCache.spec, groupCache.at, groupCache.keys = specKey, now, keys
	return keys
end

function CB.FollowGroup()
	local st = ns.db and ns.db.settings
	return st and st.assumeFromGroup == true
end

-- The group buffs you count on: ticked by hand, or read from your group ("Follow my group").
function CB.Assumed(specKey)
	local st = ns.db and ns.db.settings
	if CB.FollowGroup() and IsInGroup and IsInGroup() then
		return CB.GroupBuffKeys(specKey or (ns.UI and ns.UI.GetViewSpec and ns.UI.GetViewSpec()) or ns.GetCurrentSpec())
	end
	return st and st.assumeBuffs or {}
end

function CB.SetAssumed(key, on)
	local st = ns.db.settings
	st.assumeBuffs = st.assumeBuffs or {}
	st.assumeBuffs[key] = on or nil
end

function CB.ByKey(key)
	for _, b in ipairs(CB.LIST) do
		if b.key == key then
			return b
		end
	end
end

-- The group buff that makes this item pointless, if you count on one. Only items that give
-- nothing but that stat (a Scroll of Intellect, not the Elixir of Sages).
function CB.CoveredBy(def, specKey)
	if not def or not def.stack or (def.alsoStack and #def.alsoStack > 0) then
		return nil
	end
	local assumed = CB.Assumed(specKey)
	for key, stacks in pairs(CB.COVERS) do
		if assumed[key] and stacks[def.stack] then
			local b = CB.ByKey(key)
			return b and (spellName(b.spells[#b.spells]) or b.name)
		end
	end
end

-- Count on the buffs your current group can give you.
function CB.AssumeFromGroup(specKey)
	local st = ns.db.settings
	st.assumeBuffs, st.assumeFromGroup = {}, nil
	groupCache.at = -10
	local n = 0
	for key in pairs(CB.GroupBuffKeys(specKey or (ns.UI and ns.UI.GetViewSpec and ns.UI.GetViewSpec()) or ns.GetCurrentSpec())) do
		st.assumeBuffs[key] = true
		n = n + 1
	end
	return n
end

-- What each group buff gives, by slot. replaces: in WoW Forever it overwrites consumables for
-- that stat (they aren't bought); otherwise it stacks with them.
CB.GIVES = {
	FORT = { slot = "stam", replaces = true },
	AI = { slot = "int", replaces = true },
	SPIRIT = { slot = "spirit", replaces = true },
	MOTW = { slot = "allstats" },
	KINGS = { slot = "allstats" },
	MIGHT = { slot = "ap" },
	SHOUT = { slot = "ap" },
	WISDOM = { slot = "mageblood" },
}
CB.SLOT_LABELS.allstats = "All stats"
-- short names for the Coverage tiles
CB.SLOT_SHORT = {
	flask = "Flask", food = "Food", agi = "Agility", str = "Strength", int = "Intellect", spirit = "Spirit",
	stam = "Stamina", crit = "Crit", armor = "Armor", hp = "Health", regen = "Regen", sp = "Spell dmg",
	ap = "Attack pwr", weapon = "Weapon", poison = "Poison", mageblood = "Mana regen", alcohol = "Alcohol",
	physdmg = "+1 dmg", imbue = "Imbue", heal = "Healing", juju_res = "Resist", blasted = "Blasted L.",
	shadow = "Shadow", fire = "Fire", frost = "Frost", nature = "Nature", holy = "Holy", chili = "Chili",
	arthas = "Arthas", allstats = "All stats",
}
table.insert(SLOT_ORDER, 3, "allstats")
for _, m in ipairs(CB.MERGED) do
	CB.SLOT_LABELS[m.key], CB.SLOT_SHORT[m.key] = m.label, m.short
end

local function buffName(key)
	local b = CB.ByKey(key)
	return b and (spellName(b.spells[#b.spells]) or b.name) or key
end
CB.BuffName = buffName

-- Two ticked items in a slot that really clash (for the same raid), as the Prepare tab warns.
local function clashes(items)
	local inSlot = {}
	for _, d in ipairs(items) do
		inSlot[d.key] = true
	end
	for _, d in ipairs(items) do
		for _, c in ipairs(d.conflicts or {}) do
			if inSlot[c.key] then
				return true
			end
		end
	end
	return false
end

-- One row per buff slot: { slot=, label=, items = {ticked defs that count}, skip = {ticked defs
-- a group buff makes pointless}, partial = {ticked defs that lose only this part},
-- options = {unticked defs on your list}, group = { {key=, name=, replaces=} },
-- state = "ok" | "group" | "clash" | "open" }.
-- The slots that do nothing for a class or spec (the sidebar's "Others" tab). Only what's
-- certain is listed; everything else counts as yours.
local MANA_SLOTS = { "int", "spirit", "mageblood" }
local NO_SPELL = { "sp", "heal", "school" }
local NO_MELEE = { "str", "agi", "ap" }
local IRRELEVANT_BY_CLASS = {
	WARRIOR = { MANA_SLOTS, NO_SPELL, { "imbue", "poison" } },
	ROGUE = { MANA_SLOTS, NO_SPELL, { "imbue" } },
	HUNTER = { NO_SPELL, { "poison" } },
	PALADIN = { { "poison", "imbue" } },
	SHAMAN = { { "poison" } },
	MAGE = { NO_MELEE, { "poison", "heal" } },
	WARLOCK = { NO_MELEE, { "poison", "heal" } },
	PRIEST = { NO_MELEE, { "poison" } },
	DRUID = { { "poison" } },
}
local IRRELEVANT_BY_SPEC = {
	PALADIN_HOLY = { NO_MELEE, { "sp", "school" } },
	SHAMAN_ELE = { NO_MELEE },
	SHAMAN_RESTO = { NO_MELEE, { "sp", "school" } },
	PRIEST_HOLY = { { "sp", "school" } },
	PRIEST_DISC = { { "sp", "school" } },
	DRUID_BALANCE = { NO_MELEE },
	DRUID_RESTO = { NO_MELEE, { "sp", "school" } },
	DRUID_CAT = { NO_SPELL },
	DRUID_BEAR = { NO_SPELL },
}

function CB.Irrelevant(specKey)
	local spec = ns.SPECS[specKey]
	local set = {}
	local function add(lists)
		for _, list in ipairs(lists or {}) do
			for _, k in ipairs(list) do
				set[k] = true
			end
		end
	end
	if spec then
		add(IRRELEVANT_BY_CLASS[spec.class])
		add(IRRELEVANT_BY_SPEC[specKey])
	end
	-- a merged slot's parts go with it
	for _, m in ipairs(CB.MERGED) do
		if set[m.key] then
			for _, k in ipairs(m.parts) do
				set[k] = true
			end
		end
	end
	return set
end

local function roleSlots(specKey)
	local off = CB.Irrelevant(specKey)
	local set = {}
	for key in pairs(CB.SLOT_LABELS) do
		if not off[key] then
			set[key] = true
		end
	end
	return set
end

-------------------------------------------------------------------------------------------
-- Suggestions from the whole item database (not just the presets): every consumable usable at
-- your level that gives a slot's stat, and only the few strongest ones that beat what the slot
-- already has. Clicking one adds it to your list (UI.CoverageSetTicked).
-------------------------------------------------------------------------------------------
local DB_PER_SLOT, DB_PER_FOOD_STAT = 3, 2
local CAT_OF_SUB = { [1] = "POTION", [2] = "ELIXIR", [4] = "BUFF", [5] = "FOOD", [6] = "WEAPON", [8] = "BUFF" }

-- what the item does, short ("+12 Agility, +12 Spirit")
local function effectNote(stats)
	local ST, parts = ns.Stats, {}
	for _, k in ipairs({ "str", "agi", "sta", "int", "spi", "ap", "crit", "sp", "heal", "hp", "armor", "hp5", "mp5" }) do
		local v = stats[k]
		if type(v) == "number" then
			local label = (k == "hp5" and "health per 5 sec") or (k == "mp5" and "mana per 5 sec")
				or (k == "sp" and stats.school and (stats.school:gsub("^%l", string.upper) .. " damage"))
				or (k == "crit" and "% crit") or (ST.LABELS[k] or k)
			parts[#parts + 1] = k == "crit" and ("+" .. v .. label) or ("+" .. v .. " " .. label)
		end
	end
	return table.concat(parts, ", ")
end

-- the stats, or else the tooltip's Use line ("coats a weapon with poison...")
local function noteFor(b)
	local n = effectNote(b.stats)
	if n ~= "" then
		return n
	end
	local t = ns.Database.UseText(b.id) or ""
	t = t:gsub("^use:%s*", ""):gsub("^%l", string.upper)
	return #t > 70 and (t:sub(1, 67) .. "...") or t
end

-- the weapon items by name: stones for physical specs, spell oils for casters, poisons for rogues
local function weaponSlot(lname, physical, class)
	if lname:find("poison", 1, true) and not lname:find("potion", 1, true) and not lname:find("anti-venom", 1, true)
		and not lname:find("cleansing", 1, true) and not lname:find("mushroom", 1, true) then
		return class == "ROGUE" and "poison" or false
	elseif lname:find("^scroll of imbue") then
		return "imbue"
	elseif lname:find("sharpening stone", 1, true) or lname:find("weightstone", 1, true)
		or lname:find("shadow oil", 1, true) or lname:find("frost oil", 1, true) then
		return physical and "weapon" or false
	elseif lname:find("wizard oil", 1, true) or lname:find("mana oil", 1, true) then
		return (not physical) and "weapon" or false
	end
end

-- Fixes by item ID for the database suggestions below, when a rule guesses wrong.
-- SUGGEST_NEVER: never suggested. SUGGEST_ALWAYS: skips the type, name and bind rules
-- (it still needs your level and a stat the tooltip names).
CB.SUGGEST_NEVER = {
}
CB.SUGGEST_ALWAYS = {
}

local candCache = {}
local function dbCandidates(specKey)
	local level = ns.PlayerLevel and ns.PlayerLevel() or 60
	local spec = ns.SPECS[specKey]
	local class = spec and spec.class
	local physical = spec and PHYSICAL_ROLES[spec.role] or false
	local cacheKey = specKey .. ":" .. level
	if candCache[cacheKey] then
		return candCache[cacheKey]
	end
	local DB, list, pending = ns.Database, {}, false
	if not (DB and DB.ForEach and ns.ITEMDB) then
		return list
	end
	-- names we already have (the database can hold another copy of a preset item)
	local presetNames = {}
	for _, d in pairs(ns.ITEMS) do
		if d.name then
			presetNames[strlower(d.name)] = true
		end
	end
	local seenName = {}
	local never, always = CB.SUGGEST_NEVER, CB.SUGGEST_ALWAYS
	DB.ForEach(function(id, name, sub, minLevel, _, _, bind)
		if never[id] or (minLevel or 0) > level then
			return
		end
		local forced = always[id]
		-- bound on pickup or quest items can't be bought; flasks are all presets; potions are
		-- combat potions (their own cooldown), not a slot; bandages and explosives aren't buffs
		if ns.ITEMS[tostring(id)] or (ns.LADDER_BY_ITEM and ns.LADDER_BY_ITEM[id])
			or (not forced and (sub == 0 or sub == 1 or sub == 3 or sub == 7)) then
			return
		end
		local lname = strlower(name)
		-- only against demons, beasts, ...
		if seenName[lname] or (not forced and (presetNames[lname] or lname:find("slaying", 1, true))) then
			return
		end
		local wslot = weaponSlot(lname, physical, class)
		if sub == 8 and not wslot and DB.IsBuffFood(id) then
			sub = 5 -- food the game files under "Other" (feasts, some Forever food)
		end
		if not forced and (wslot == false or (sub == 8 and not wslot)) then
			return
		end
		-- rogues make their poisons (bound on pickup); other bound items can't be bought
		if not forced and (bind == 1 or bind == 4) and wslot ~= "poison" then
			return
		end
		seenName[lname] = true
		local stats, loading = DB.ItemStats(id)
		if loading then
			pending = true
			return
		end
		local base = { id = id, name = name, sub = sub, minLevel = minLevel, stats = stats }
		if wslot then
			local power = 0
			for _, v in pairs(stats) do
				if type(v) == "number" then
					power = power + v
				end
			end
			-- one per kind (Instant Poison), its best rank: the name without the rank numeral
			local family = lname:gsub("%s+[ivx]+$", "")
			list[#list + 1] = { def = base, slot = wslot, power = power + (minLevel or 0) / 100, family = family }
		elseif sub == 5 then
			-- food: Well Fed, grouped by its biggest stat
			local best, v = nil, 0
			for k, x in pairs(stats) do
				if type(x) == "number" and x > v then
					best, v = k, x
				end
			end
			if best then
				list[#list + 1] = { def = base, slot = "food", power = v, foodStat = best }
			end
		else
			for k, v in pairs(stats) do
				local slot = DB.STAT_SLOT[k]
				if slot == "sp" and stats.school then
					slot = stats.school
				end
				if slot and type(v) == "number" then
					list[#list + 1] = { def = base, slot = slot, power = v, stat = k }
				end
			end
		end
	end)
	-- only remembered once every tooltip was read
	if not pending then
		candCache[cacheKey] = list
	end
	return list
end
CB.DatabaseCandidates = dbCandidates
function CB.ResetCandidates()
	candCache = {}
end

function CB.AddDatabaseSuggestions(specKey, slots, slotFor, relevant, showAll)
	local cands = dbCandidates(specKey)
	if #cands == 0 then
		return
	end
	local DB = ns.Database
	-- the strongest a slot already has (your list and the presets), per stat
	local function bestIn(sl, stat)
		local best = 0
		for _, list in ipairs({ "items", "options", "extra", "skip", "partial" }) do
			for _, d in ipairs(sl[list]) do
				local st = d.id and DB.ItemStats(d.id)
				local v = st and st[stat]
				if type(v) == "number" and v > best then
					best = v
				end
			end
		end
		return best
	end
	local bySlot = {}
	for _, c in ipairs(cands) do
		if CB.SLOT_LABELS[c.slot] and (relevant[c.slot] or showAll) then
			bySlot[c.slot] = bySlot[c.slot] or {}
			table.insert(bySlot[c.slot], c)
		end
	end
	for slotKey, list in pairs(bySlot) do
		table.sort(list, function(a, b)
			if a.power ~= b.power then
				return a.power > b.power
			end
			return a.def.id > b.def.id
		end)
		local sl = slots[slotKey] or slotFor(slotKey)
		local kept, perStat, families = 0, {}, {}
		for _, c in ipairs(list) do
			local dupFamily = c.family and families[c.family]
			if c.family then
				families[c.family] = true
			end
			local limitOk
			if slotKey == "food" then
				-- only food for a stat that matters to you
				local statSlot = DB.STAT_SLOT[c.foodStat]
				perStat[c.foodStat] = (perStat[c.foodStat] or 0) + 1
				limitOk = perStat[c.foodStat] <= DB_PER_FOOD_STAT and (showAll and not statSlot or relevant[statSlot] or false)
			else
				limitOk = kept < (slotKey == "poison" and 5 or DB_PER_SLOT) and not dupFamily
			end
			-- worth showing: stronger than what the slot has (weapon items: always, they're per type)
			local better = c.stat == nil or c.power > bestIn(sl, c.stat)
			if limitOk and better then
				kept = kept + 1
				local b = c.def
				local stack = slotKey == "food" and "food" or slotKey
				sl.extra[#sl.extra + 1] = {
					key = "db:" .. b.id, id = b.id, name = b.name, displayName = b.name, note = noteFor(b),
					cat = CAT_OF_SUB[b.sub] or "OTHER", sub = b.sub, stack = stack, minLevel = b.minLevel,
					notListed = true, fromDB = true, on = false, applies = true, pos = 100000, power = c.power,
				}
			end
		end
	end
end

function CB.Coverage(specKey, raidKey, showAll)
	local rows = ns.BuildPlan(specKey, { raid = raidKey, light = true, all = true })
	local assumed = CB.Assumed(specKey)
	local relevant = roleSlots(specKey)
	local slots = {}
	local function slotFor(key)
		local sl = slots[key]
		if not sl then
			sl = { slot = key, label = CB.SLOT_LABELS[key] or key, items = {}, skip = {}, partial = {}, options = {}, extra = {}, group = {} }
			slots[key] = sl
		end
		return sl
	end
	local replaced = {}
	for key, g in pairs(CB.GIVES) do
		if assumed[key] then
			local sl = slotFor(g.slot)
			sl.group[#sl.group + 1] = { key = key, name = buffName(key), replaces = g.replaces }
			if g.replaces then
				replaced[g.slot] = buffName(key)
			end
		end
	end
	for _, def in ipairs(rows) do
		if def.notListed then
			-- not on your list: a suggestion for an empty slot (built-in, usable at your level)
			for _, stack in ipairs(ns.StacksOf(def)) do
				if CB.SLOT_LABELS[stack] and (relevant[stack] or showAll)
					and (def.stack == stack or not CB.SLOT_LABELS[def.stack]) then
					local sl = slotFor(stack)
					sl.extra[#sl.extra + 1] = def
				end
			end
		else
			for _, stack in ipairs(ns.StacksOf(def)) do
				if CB.SLOT_LABELS[stack] then
					local sl = slotFor(stack)
					if def.on and def.applies then
						if def.coveredBy then
							sl.skip[#sl.skip + 1] = def
						elseif replaced[stack] then
							sl.partial[#sl.partial + 1] = def -- only this part is replaced
						else
							sl.items[#sl.items + 1] = def
						end
					elseif def.applies ~= false then
						sl.options[#sl.options + 1] = def
					end
				end
			end
		end
	end
	-- your items in your list's order (the first one is the one that counts); the strongest
	-- suggestions first (built-in order: newer/higher items are listed later)
	local function byPos(a, b)
		if (a.pos or 9999) ~= (b.pos or 9999) then
			return (a.pos or 9999) < (b.pos or 9999)
		end
		return a.key < b.key
	end
	CB.AddDatabaseSuggestions(specKey, slots, slotFor, relevant, showAll)
	-- suggestions: one row per item (a "(for your level)" row and the item it picks are the
	-- same thing), and no ranks you've outgrown (Minor Arcane once Lesser is usable)
	local level = ns.PlayerLevel and ns.PlayerLevel() or 60
	local specInfo = ns.SPECS[specKey]
	local physicalSpec = specInfo and PHYSICAL_ROLES[specInfo.role] or false
	local specClass = specInfo and specInfo.class
	local function outgrown(def)
		local lkey = def.id and ns.LADDER_BY_ITEM and ns.LADDER_BY_ITEM[tonumber(def.id)]
		local ladder = lkey and ns.ITEMS[lkey] and ns.ITEMS[lkey].ladder
		if not ladder then
			return false
		end
		local mine, best = nil, nil
		for _, r in ipairs(ladder.rungs) do
			if r[1] == tonumber(def.id) then
				mine = r[2]
			end
			if r[2] <= level and (not best or r[2] > best) then
				best = r[2]
			end
		end
		return mine and best and mine < best
	end
	for _, sl in pairs(slots) do
		local seen = {}
		for _, list in ipairs({ "items", "skip", "partial", "options" }) do
			for _, d in ipairs(sl[list]) do
				if d.id then
					seen[tonumber(d.id)] = true
				end
			end
		end
		local kept = {}
		for _, d in ipairs(sl.extra) do
			local id = tonumber(d.id)
			-- suggestions only: no stones for a mage, no spell oils for a warrior
			local wrongWeapon = (sl.slot == "weapon" or sl.slot == "poison")
				and weaponSlot(strlower(d.displayName or d.name or ""), physicalSpec, specClass) == false
			if not (id and seen[id]) and not outgrown(d) and not wrongWeapon then
				kept[#kept + 1] = d
				if id then
					seen[id] = true
				end
			end
		end
		sl.extra = kept
	end
	for _, sl in pairs(slots) do
		table.sort(sl.items, byPos)
		table.sort(sl.skip, byPos)
		table.sort(sl.partial, byPos)
		table.sort(sl.options, byPos)
		table.sort(sl.extra, function(a, b) return (tonumber(a.id) or 0) > (tonumber(b.id) or 0) end)
	end
	-- merged slots (spell schools, extras): one slot, the items keep their group (sections)
	for _, m in ipairs(CB.MERGED) do
		local merged
		for _, k in ipairs(m.parts) do
			local sl = slots[k]
			if sl then
				merged = merged or { slot = m.key, label = m.label, items = {}, skip = {}, partial = {},
					options = {}, extra = {}, group = {}, sections = true, parts = m.parts }
				for _, list in ipairs({ "items", "skip", "partial", "options", "extra", "group" }) do
					for _, d in ipairs(sl[list]) do
						table.insert(merged[list], d)
					end
				end
				slots[k] = nil
			end
			if relevant[k] then
				relevant[m.key] = true
			end
		end
		slots[m.key] = merged
	end
	-- Two weapons: the weapon slot says what's on each hand (sl.hands.main / .off). One stone
	-- covers both hands; two ticked items go one per hand; oils only on the main hand.
	local wsl = slots.weapon
	if wsl and ns.SpecDualWields(specKey) then
		local main, off, autos = {}, {}, {}
		-- the hands you picked first, then the rest the old way
		for _, d in ipairs(wsl.items) do
			if d.hand == "main" or d.hand == "both" then
				main[#main + 1] = d
			end
			if (d.hand == "off" or d.hand == "both") and not d.mainHand then
				off[#off + 1] = d
			end
			if not d.hand then
				autos[#autos + 1] = d
			end
		end
		local mainPick
		if #main == 0 then
			for _, d in ipairs(autos) do
				if d.mainHand then
					mainPick = mainPick or d
				end
			end
			mainPick = mainPick or autos[1]
			if mainPick then
				main[1] = mainPick
			end
		end
		for _, d in ipairs(autos) do
			if d ~= mainPick then
				if d.mainHand or #off > 0 then
					main[#main + 1] = d -- a second oil, or a third item: only one counts
				else
					off[1] = d
				end
			end
		end
		if #off == 0 and mainPick and not mainPick.mainHand and #wsl.items == 1 then
			off[1] = mainPick -- one stone, both hands
		end
		wsl.hands = { main = main, off = off }
	end
	local out = {}
	local order = {}
	for _, key in ipairs(SLOT_ORDER) do
		if relevant[key] then
			order[#order + 1] = key
		end
	end
	for _, key in ipairs(SLOT_ORDER) do
		if not relevant[key] then
			order[#order + 1] = key
		end
	end
	for _, key in ipairs(order) do
		local sl = slots[key]
		-- shown: what your list or group fills, and the slots your role uses
		if sl and (showAll or relevant[key] or #sl.items > 0 or #sl.skip > 0 or #sl.partial > 0 or #sl.group > 0) then
			table.sort(sl.group, function(a, b) return a.name < b.name end)
			sl.relevant = relevant[key] == true
			if #sl.items > 1 and clashes(sl.items) then
				sl.state = "clash"
			elseif #sl.items > 0 then
				sl.state = "ok"
			elseif #sl.group > 0 then
				sl.state = "group"
			else
				sl.state = "open"
			end
			out[#out + 1] = sl
		end
	end
	return out
end

-- The ticked items the assumed group buffs make pointless.
function CB.Skippable(specKey, raidKey)
	local list, seen = {}, {}
	for _, sl in ipairs(CB.Coverage(specKey, raidKey)) do
		for _, d in ipairs(sl.skip) do
			if not seen[d.key] then
				seen[d.key] = true
				list[#list + 1] = d
			end
		end
	end
	return list
end
