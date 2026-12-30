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
	{ key = "SHOUT", name = "Battle Shout", who = "WARRIOR", physical = true, party = true,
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
	local paladins = others(byClass.PALADIN)
	local blessings = {}
	local order = physical and CB.BLESSING_ORDER.physical or CB.BLESSING_ORDER.caster
	for i = 1, math.min(#paladins, 3) do
		blessings[order[i]] = true
	end
	for _, buff in ipairs(CB.LIST) do
		local from = buff.party and others(partyWarriors) or others(byClass[buff.who])
		local wanted = #from > 0
			and not (buff.mana and not mana)
			and not (buff.physical and not physical)
			and not (buff.blessing and not blessings[buff.key])
		if wanted then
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
