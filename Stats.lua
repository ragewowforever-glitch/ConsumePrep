local _, ns = ...

-------------------------------------------------------------------------------------------
-- Stats: what your character has without buffs, and with what you plan (your ticked
-- consumables plus the group buffs you count on). An estimate: the game's numbers for you now,
-- minus the buffs ConsumePrep knows you have up, plus the planned ones. Values from the WoW
-- Forever tooltips on Wowhead (Dec 2026).
-------------------------------------------------------------------------------------------
local ST = {}
ns.Stats = ST

-- str agi sta int spi: attributes. ap: attack power. hp / mana: maximum. crit / scrit: melee /
-- spell crit %. sp: spell damage. heal: healing. armor. mp5 / hp5: per 5 sec.
-- crit2: the elixir +2% crit (one counts). natural: Natural flask bonus (only in its raids).
ST.ITEMS = {
	-- leveling ranks
	[247754] = { sp = 5 }, [250342] = { sp = 15 }, [9155] = { sp = 20 }, [2458] = { hp = 27 }, [3825] = { hp = 120 },
	[250334] = { hp = 200 }, [250339] = { mp5 = 3 }, [250340] = { mp5 = 6 }, [250330] = { heal = 10 },
	[250331] = { heal = 20 }, [250332] = { heal = 30 }, [250344] = { spi = 3 }, [250345] = { spi = 6 },
	[250346] = { spi = 10 }, [250347] = { spi = 18 }, [250353] = { int = 6 }, [250354] = { int = 10 },
	[250349] = { str = 10 }, [3382] = { hp5 = 2 }, [3388] = { hp5 = 6 }, [250336] = { hp5 = 9, mp5 = 10 },
	[274274] = { sta = 30, crit = 2, natural = true }, [274273] = { sta = 30 }, [274276] = { sta = 30 },
	[274275] = { sta = 30 }, [13510] = { hp = 1200 }, [13512] = { sp = 150 }, [13511] = { mana = 2000 },
	[13452] = { agi = 25, crit = 2 }, [250351] = { str = 25, crit = 2 }, [9187] = { agi = 25 },
	[9206] = { str = 25 }, [250350] = { str = 18, agi = 18 }, [250328] = { agi = 25, int = 25 },
	[13453] = { str = 18, sta = 18 }, [250329] = { hp = 400, armor = 500 }, [13445] = { armor = 450 },
	[250335] = { hp = 400 }, [3826] = { hp5 = 12 }, [20004] = { hp5 = 20 }, [13454] = { sp = 35 },
	[9264] = { sp = 40, school = "shadow" }, [6373] = { sp = 10, school = "fire" }, [17708] = { sp = 15, school = "frost" },
	[250343] = { sp = 40, school = "nature" }, [21546] = { sp = 40, school = "holy" },
	[250337] = { int = 25, scrit = 2 }, [9179] = { int = 25 }, [250333] = { heal = 40 },
	[250341] = { mp5 = 20 }, [20007] = { mp5 = 12 }, [13447] = { int = 18, spi = 18 },
	[250338] = { spi = 25, crit = 2 }, [250348] = { spi = 25, crit = 2 },
	[20452] = { str = 20 }, [250072] = { agi = 20 }, [13928] = { crit = 1 }, [250068] = { sta = 20 },
	[21023] = { sta = 25 }, [13935] = { sp = 28 }, [250066] = { int = 20 }, [250067] = { int = 20 },
	[18269] = { sta = 10 }, [13933] = { sp = 28 }, [13931] = { sp = 22 }, [249870] = { heal = 44 },
	[18254] = { int = 15 }, [21151] = { sta = 15 },
	[18262] = { crit = 2 }, [20750] = { sp = 24 }, [20747] = { mp5 = 10, heal = 20 }, [277502] = { crit = 1 },
	[246948] = { ap = 35 }, [12820] = { ap = 35 }, [12460] = { ap = 40 }, [12451] = { str = 30 },
	[8412] = { agi = 25 }, [8410] = { str = 25 }, [8423] = { int = 25 }, [8424] = { spi = 25 }, [8411] = { sta = 25 },
	[10310] = { str = 17 }, [10309] = { agi = 17 }, [10308] = { int = 16 }, [10306] = { spi = 15 },
	[10307] = { sta = 16 }, [10305] = { armor = 240 },
}

-- Group buffs (highest rank). kings: +10% to every attribute.
ST.BUFFS = {
	FORT = { sta = 70 }, MOTW = { str = 16, agi = 16, sta = 16, int = 16, spi = 16, armor = 385 },
	AI = { int = 31 }, SPIRIT = { spi = 40 }, SHOUT = { ap = 140 }, KINGS = { kings = true },
	MIGHT = { ap = 133 }, WISDOM = { mp5 = 40 },
}

-- Per point, at level 60. ap: from Strength / Agility; crit: Agility per 1% crit.
local CLASS = {
	WARRIOR = { apStr = 2, apAgi = 0, critAgi = 20 },
	PALADIN = { apStr = 2, apAgi = 0, critAgi = 20, scritInt = 54 },
	SHAMAN = { apStr = 2, apAgi = 0, critAgi = 20, scritInt = 59.5 },
	DRUID = { apStr = 2, apAgi = 0, critAgi = 20, scritInt = 60 },
	ROGUE = { apStr = 1, apAgi = 1, critAgi = 29 },
	HUNTER = { apStr = 1, apAgi = 1, rapAgi = 2, critAgi = 53, scritInt = 60 },
	MAGE = { apStr = 1, apAgi = 0, critAgi = 20, scritInt = 59.5 },
	PRIEST = { apStr = 1, apAgi = 0, critAgi = 20, scritInt = 59.2 },
	WARLOCK = { apStr = 1, apAgi = 0, critAgi = 20, scritInt = 60.6 },
}
ST.CLASS = CLASS

local PRIMARY = { "str", "agi", "sta", "int", "spi" }
local STAT_INDEX = { str = 1, agi = 2, sta = 3, int = 4, spi = 5 }

-- Sum of a set of sources ({ {stats}, ... }); kings is true if any has it.
local function sum(sources)
	local t = { kings = false }
	for _, src in ipairs(sources) do
		for k, v in pairs(src) do
			if k == "kings" then
				t.kings = t.kings or v
			elseif type(v) == "number" then
				t[k] = (t[k] or 0) + v
			end
		end
	end
	return t
end
ST.Sum = sum

local function safe(fn, ...)
	if not fn then
		return nil
	end
	local ok, a, b, c, d = pcall(fn, ...)
	if ok and a ~= nil and not issecretvalue(a) then
		return a, b, c, d
	end
end

-- The game's numbers for you now.
function ST.Current()
	local now = {}
	for k, i in pairs(STAT_INDEX) do
		local _, eff = safe(UnitStat, "player", i)
		now[k] = eff or 0
	end
	local _, class = UnitClass("player")
	local base, pos, neg = safe(class == "HUNTER" and UnitRangedAttackPower or UnitAttackPower, "player")
	now.ap = (base or 0) + (pos or 0) + (neg or 0)
	now.hp = safe(UnitHealthMax, "player") or 0
	now.mana = safe(UnitPowerMax, "player", 0) or 0
	now.crit = safe(GetCritChance) or 0
	now.scrit = safe(GetSpellCritChance, 2) or 0
	local sp = 0
	for school = 2, 7 do
		sp = math.max(sp, safe(GetSpellBonusDamage, school) or 0)
	end
	now.sp = sp
	now.heal = safe(GetSpellBonusHealing) or 0
	local _, armor = safe(UnitArmor, "player")
	now.armor = armor or 0
	return now
end

-- The buffs ConsumePrep sees on you now: { {stats}, ... } (consumables and group buffs).
function ST.ActiveSources()
	local out = {}
	if not ns.AurasReadable() then
		return out, false
	end
	local auras = ns.ReadAuras("player")
	for id, stats in pairs(ST.ITEMS) do
		local def = ns.ITEMS[tostring(id)]
		if def and ns.FindItemAura(def, auras) then
			out[#out + 1] = stats
		end
	end
	for _, b in ipairs(ns.ClassBuffs.LIST) do
		local found = false
		for _, sid in ipairs(b.spells) do
			found = found or auras.bySpell[sid] ~= nil
		end
		if found and ST.BUFFS[b.key] then
			out[#out + 1] = ST.BUFFS[b.key]
		end
	end
	return out, true
end

-- Applies attribute changes to the derived stats for a class.
local function derive(class, d, primary)
	local c = CLASS[class] or CLASS.WARRIOR
	local out = {}
	out.ap = (d.ap or 0) + (primary.str or 0) * c.apStr + (primary.agi or 0) * (c.rapAgi or c.apAgi)
	out.hp = (d.hp or 0) + (primary.sta or 0) * 10
	-- warriors and rogues have no mana, so Intellect gives them none
	out.mana = (class == "WARRIOR" or class == "ROGUE") and 0 or (d.mana or 0) + (primary.int or 0) * 15
	out.crit = (d.crit or 0) + (primary.agi or 0) / c.critAgi
	out.scrit = (d.scrit or 0) + (c.scritInt and (primary.int or 0) / c.scritInt or 0)
	out.sp = d.sp or 0
	out.heal = d.heal or 0
	out.armor = (d.armor or 0) + (primary.agi or 0) * 2
	out.mp5 = d.mp5 or 0
	return out
end

-- { unbuffed = {stat=value}, planned = {...}, now = {...}, readable = bool }
-- planned: what you'd have with every ticked consumable (one per slot: the first ticked) and
-- the group buffs you count on. Elixir crit counts once.
function ST.Compare(specKey, raidKey)
	local _, class = UnitClass("player")
	local spec = ns.SPECS[specKey]
	class = spec and spec.class or class
	local now = ST.Current()
	local activeSrc, readable = ST.ActiveSources()
	local active = sum(activeSrc)
	-- unbuffed attributes: undo Kings, then the flat bonuses
	local unbuffed, deltaNow = {}, {}
	for _, k in ipairs(PRIMARY) do
		local v = now[k] / (active.kings and 1.1 or 1) - (active[k] or 0)
		unbuffed[k] = math.max(0, v)
		deltaNow[k] = now[k] - unbuffed[k]
	end
	local dNow = derive(class, active, deltaNow)
	for k, v in pairs(dNow) do
		unbuffed[k] = math.max(0, (now[k] or 0) - v)
	end
	-- planned: one source per slot
	local planned = {}
	local srcs, seenSlot, critTaken = {}, {}, false
	for _, sl in ipairs(ns.ClassBuffs.Coverage(specKey, raidKey)) do
		-- the first ticked item fills the slot (the spell-school slot: one per school)
		local picks, seenStack = {}, {}
		for _, d in ipairs(sl.items) do
			if not sl.sections and #picks == 0 then
				picks[1] = d
			elseif sl.sections and not seenStack[d.stack or d.key] then
				seenStack[d.stack or d.key] = true
				picks[#picks + 1] = d
			end
		end
		for _, d in ipairs(picks) do
			-- the built-in table, else what the tooltip says (items added from the database)
			local stats = d.id and (ST.ITEMS[d.id] or (ns.Database and ns.Database.ItemStats(d.id)))
			if stats and not seenSlot[d.key] then
				seenSlot[d.key] = true
				local copy = {}
				for k, v in pairs(stats) do
					copy[k] = v
				end
				-- the elixir crit: one counts
				if copy.crit and d.cat == "ELIXIR" then
					if critTaken then
						copy.crit = nil
					end
					critTaken = true
				end
				-- Natural flask bonus only in Hyjal and the Barrow Deeps
				if copy.natural and raidKey and raidKey ~= "BD" and raidKey ~= "HS" then
					copy.crit = nil
				end
				srcs[#srcs + 1] = copy
			end
		end
	end
	local assumed = ns.ClassBuffs.Assumed(specKey)
	for key in pairs(assumed) do
		if ST.BUFFS[key] then
			srcs[#srcs + 1] = ST.BUFFS[key]
		end
	end
	local plan = sum(srcs)
	-- a group buff that replaces a stat: consumables for it add nothing (the buff's value counts)
	local prim = {}
	for _, k in ipairs(PRIMARY) do
		local v = (unbuffed[k] + (plan[k] or 0)) * (plan.kings and 1.1 or 1)
		planned[k] = v
		prim[k] = v - unbuffed[k]
	end
	local dPlan = derive(class, plan, prim)
	for k, v in pairs(dPlan) do
		planned[k] = (unbuffed[k] or 0) + v
	end
	return { unbuffed = unbuffed, planned = planned, now = now, readable = readable, class = class }
end

-- What to show for a role.
local PHYS = { "str", "agi", "sta", "ap", "crit", "hp", "armor" }
local CAST = { "int", "spi", "sta", "sp", "scrit", "mana", "hp", "mp5" }
local HEAL = { "int", "spi", "sta", "heal", "mana", "mp5", "hp", "scrit" }
ST.ROLE_STATS = { MSTR = PHYS, MAGI = PHYS, HUNTER = { "agi", "str", "sta", "ap", "crit", "hp", "mana" },
	TANK = { "sta", "hp", "armor", "str", "agi", "ap", "crit" }, CASTER = CAST, HEALER = HEAL }
ST.LABELS = { str = "Strength", agi = "Agility", sta = "Stamina", int = "Intellect", spi = "Spirit",
	ap = "Attack power", hp = "Health", mana = "Mana", crit = "Crit", scrit = "Spell crit", sp = "Spell damage",
	heal = "Healing", armor = "Armor", mp5 = "Mana / 5 sec" }
ST.PERCENT = { crit = true, scrit = true }
