-- ConsumePrep: static data (classes/specs, categories, item database, spec profiles, raids).
--
-- Item IDs are WoW Forever IDs (checked against the SharedForeverUI2 item catalog, 1.60.1).
-- Durations are defaults only: at runtime the addon reads the real duration and charges from
-- the item tooltip ("for 1 hour", "5 Charges") and prefers those. Users can override everything.
local _, ns = ...

ns.RAIDS = {
	{ key = "BD", name = "Barrow Deeps", short = "BD", size = 10, hours = 2, bosses = 8, match = "barrow" },
	{ key = "HS", name = "Hyjal Summit", short = "Hyjal", size = 20, hours = 3, bosses = 13, match = "hyjal summit" },
	{ key = "ONY", name = "Onyxia's Lair", short = "Ony", size = 40, hours = 1, bosses = 1, match = "onyxia", instanceIDs = { 249 } },
}
for _, raid in ipairs(ns.RAIDS) do
	raid.unit, raid.units = "attempt", "attempts"
end

-- Other activities you can prepare for. They work like a raid (own list changes, time and
-- fights) but raid-only items (e.g. Natural flasks) don't apply to them.
ns.ACTIVITIES = {
	{ key = "WORLD", name = "Open world", short = "World", hours = 2, bosses = 0, unit = "fight", units = "fights", activity = true },
	{ key = "DUNGEON", name = "Dungeons", short = "Dgn", hours = 1, bosses = 5, unit = "boss fight", units = "boss fights", activity = true },
	{ key = "PVP", name = "PvP", short = "PvP", hours = 1, bosses = 10, unit = "fight", units = "fights", activity = true },
}

-- Everything with its own readiness, in menu order: World, Dungeons, the raids, PvP.
ns.CONTEXTS = { ns.ACTIVITIES[1], ns.ACTIVITIES[2] }
for _, raid in ipairs(ns.RAIDS) do
	ns.CONTEXTS[#ns.CONTEXTS + 1] = raid
end
ns.CONTEXTS[#ns.CONTEXTS + 1] = ns.ACTIVITIES[3]

ns.DEFAULT_CATEGORIES = {
	{ key = "FLASK", name = "Flasks" },
	{ key = "ELIXIR", name = "Elixirs" },
	{ key = "FOOD", name = "Food & Drink" },
	{ key = "WEAPON", name = "Weapon Enhancements" },
	{ key = "BUFF", name = "Juju, Firewater & Zone Buffs" },
	{ key = "POTION", name = "Combat Potions" },
	{ key = "RECOVERY", name = "Mana & Health Recovery" },
	{ key = "PROT", name = "Protection Potions" },
	{ key = "UTIL", name = "Explosives & Utility" },
	{ key = "REAGENT", name = "Class Reagents" },
	{ key = "AMMO", name = "Ammo" },
	{ key = "CAMP", name = "Camp" },
	{ key = "OTHER", name = "Other" },
}

-- Roles drive the default profiles.
ns.ROLES = {
	TANK = "Tank",
	MSTR = "Strength melee",
	MAGI = "Agility melee",
	HUNTER = "Ranged physical",
	CASTER = "Caster DPS",
	HEALER = "Healer",
}

-- Spec order follows the in-game talent tree order (used as a detection fallback).
ns.CLASSES = {
	{ file = "WARRIOR", name = "Warrior", specs = {
		{ key = "WARRIOR_ARMS", name = "Arms", tree = "Arms", index = 1, role = "MSTR" },
		{ key = "WARRIOR_FURY", name = "Fury", tree = "Fury", index = 2, role = "MSTR" },
		{ key = "WARRIOR_PROT", name = "Protection", tree = "Protection", index = 3, role = "TANK" },
	} },
	{ file = "PALADIN", name = "Paladin", specs = {
		{ key = "PALADIN_HOLY", name = "Holy", tree = "Holy", index = 1, role = "HEALER" },
		{ key = "PALADIN_PROT", name = "Protection", tree = "Protection", index = 2, role = "TANK" },
		{ key = "PALADIN_RET", name = "Retribution", tree = "Retribution", index = 3, role = "MSTR" },
	} },
	{ file = "HUNTER", name = "Hunter", specs = {
		{ key = "HUNTER_BM", name = "Beast Mastery", tree = "Beast Mastery", index = 1, role = "HUNTER" },
		{ key = "HUNTER_MM", name = "Marksmanship", tree = "Marksmanship", index = 2, role = "HUNTER" },
		{ key = "HUNTER_SV", name = "Survival", tree = "Survival", index = 3, role = "HUNTER" },
	} },
	{ file = "ROGUE", name = "Rogue", specs = {
		{ key = "ROGUE_ASSA", name = "Assassination", tree = "Assassination", index = 1, role = "MAGI" },
		{ key = "ROGUE_COMBAT", name = "Combat", tree = "Combat", index = 2, role = "MAGI" },
		{ key = "ROGUE_SUB", name = "Subtlety", tree = "Subtlety", index = 3, role = "MAGI" },
	} },
	{ file = "PRIEST", name = "Priest", specs = {
		{ key = "PRIEST_DISC", name = "Discipline", tree = "Discipline", index = 1, role = "HEALER" },
		{ key = "PRIEST_HOLY", name = "Holy", tree = "Holy", index = 2, role = "HEALER" },
		{ key = "PRIEST_SHADOW", name = "Shadow", tree = "Shadow", index = 3, role = "CASTER", school = "shadow" },
	} },
	{ file = "SHAMAN", name = "Shaman", specs = {
		{ key = "SHAMAN_ELE", name = "Elemental", tree = "Elemental", index = 1, role = "CASTER", school = "nature" },
		{ key = "SHAMAN_ENH", name = "Enhancement", tree = "Enhancement", index = 2, role = "MSTR" },
		{ key = "SHAMAN_RESTO", name = "Restoration", tree = "Restoration", index = 3, role = "HEALER" },
	} },
	{ file = "MAGE", name = "Mage", specs = {
		{ key = "MAGE_ARCANE", name = "Arcane", tree = "Arcane", index = 1, role = "CASTER", school = "arcane" },
		{ key = "MAGE_FIRE", name = "Fire", tree = "Fire", index = 2, role = "CASTER", school = "fire" },
		{ key = "MAGE_FROST", name = "Frost", tree = "Frost", index = 3, role = "CASTER", school = "frost" },
	} },
	{ file = "WARLOCK", name = "Warlock", specs = {
		{ key = "WARLOCK_AFF", name = "Affliction", tree = "Affliction", index = 1, role = "CASTER", school = "shadow" },
		{ key = "WARLOCK_DEMO", name = "Demonology", tree = "Demonology", index = 2, role = "CASTER", school = "shadow" },
		{ key = "WARLOCK_DESTRO", name = "Destruction", tree = "Destruction", index = 3, role = "CASTER", school = "shadow" },
	} },
	{ file = "DRUID", name = "Druid", specs = {
		{ key = "DRUID_BALANCE", name = "Balance", tree = "Balance", index = 1, role = "CASTER", school = "nature" },
		{ key = "DRUID_CAT", name = "Feral (Cat)", tree = "Feral Combat", index = 2, role = "MAGI" },
		{ key = "DRUID_BEAR", name = "Feral (Bear)", tree = "Feral Combat", index = 2, role = "TANK" },
		{ key = "DRUID_RESTO", name = "Restoration", tree = "Restoration", index = 3, role = "HEALER" },
	} },
}

ns.SPECS = {}
for _, class in ipairs(ns.CLASSES) do
	for _, spec in ipairs(class.specs) do
		spec.class = class.file
		spec.className = class.name
		ns.SPECS[spec.key] = spec
	end
end

-------------------------------------------------------------------------------------------
-- Item database
--
-- mode:    "duration" = buff upkeep: ceil(raid minutes / duration) (+ re-buffs after deaths
--                       unless persist), times mult (weapons/hands), divided by charges
--          "perHour"  = combat consumable used ~rate times per raid hour
--          "fixed"    = fixed count per raid night, independent of raid length
-- stack:   items sharing a stack group do not stack in Forever (one wins); the UI warns
--          when two enabled items share a group.
-- raids:   only relevant in these raids (nil = everywhere)
-------------------------------------------------------------------------------------------
ns.ITEMS = {}
local function add(id, name, cat, mode, opts)
	local item = opts or {}
	item.key = tostring(id)
	item.id = id
	item.name = name
	item.cat = cat
	item.mode = mode
	if mode == "duration" then
		item.dur = item.dur or 60
	end
	ns.ITEMS[item.key] = item
	return item
end

local NATURAL = { BD = true, HS = true }
local NAT_NOTE = "Bonus only works in Mount Hyjal, Hyjal Summit and Barrow Deeps (not Onyxia)."

-- Flasks (persist through death, 2 h)
add(274274, "Flask of Natural Aggression", "FLASK", "duration", { dur = 120, persist = true, stack = "flask", raids = NATURAL, raidsHard = true, note = "+Stamina, +2% crit. " .. NAT_NOTE })
add(274273, "Flask of Natural Accuracy", "FLASK", "duration", { dur = 120, persist = true, stack = "flask", raids = NATURAL, raidsHard = true, note = "+Stamina, +2% hit. " .. NAT_NOTE })
add(274276, "Flask of Natural Swiftness", "FLASK", "duration", { dur = 120, persist = true, stack = "flask", raids = NATURAL, raidsHard = true, note = "+Stamina, +haste. " .. NAT_NOTE })
add(274275, "Flask of Natural Precision", "FLASK", "duration", { dur = 120, persist = true, stack = "flask", raids = NATURAL, raidsHard = true, note = "+Stamina, reduced chance to be dodged/parried. " .. NAT_NOTE })
add(13510, "Flask of the Titans", "FLASK", "duration", { dur = 120, persist = true, stack = "flask", note = "+1200 max health." })
add(13512, "Flask of Supreme Power", "FLASK", "duration", { dur = 120, persist = true, stack = "flask", note = "+150 spell damage." })
add(13511, "Flask of Distilled Wisdom", "FLASK", "duration", { dur = 120, persist = true, stack = "flask", note = "+2000 max mana." })
add(13513, "Flask of Chromatic Resistance", "FLASK", "duration", { dur = 120, persist = true, stack = "flask", note = "+25 all resistances." })

-- Elixirs (Forever: two consumables raising the same stat do not stack)
add(13452, "Elixir of the Mongoose", "ELIXIR", "duration", { dur = 60, stack = "crit", alsoStack = { "agi" }, note = "+25 Agility, +2% crit. Only one elixir's +2% crit counts (Mongoose, Grizzly, Owl, Sages, Whale)." })
add(250351, "Elixir of the Grizzly", "ELIXIR", "duration", { dur = 60, stack = "crit", alsoStack = { "str" }, note = "+25 Strength, +2% crit. Only one elixir's +2% crit counts (Mongoose, Grizzly, Owl, Sages, Whale)." })
add(9187, "Elixir of Greater Agility", "ELIXIR", "duration", { dur = 60, stack = "agi", note = "+25 Agility." })
add(9206, "Elixir of Greater Strength", "ELIXIR", "duration", { dur = 60, stack = "str", note = "+25 Strength (Elixir of Giants in Classic)." })
add(250350, "Elixir of Ferocity", "ELIXIR", "duration", { dur = 60, stack = "str", alsoStack = { "agi" }, note = "+18 Strength, +18 Agility." })
add(250328, "Elixir of Cunning", "ELIXIR", "duration", { dur = 60, stack = "agi", alsoStack = { "int" }, note = "+25 Agility, +25 Intellect." })
add(13453, "Elixir of Brute Force", "ELIXIR", "duration", { dur = 60, stack = "brute", alsoStack = { "str", "stam" }, note = "+18 Strength, +18 Stamina. Stacks with Phalanx. Its Strength is lost next to Grizzly or Greater Strength, its Stamina next to a priest's Fortitude." })
add(250329, "Elixir of the Phalanx", "ELIXIR", "duration", { dur = 60, stack = "armor", alsoStack = { "hp" }, note = "+400 max health, +500 armor. Replaces Greater Defense and Greater Fortitude." })
add(13445, "Elixir of Greater Defense", "ELIXIR", "duration", { dur = 60, stack = "armor", note = "+450 armor." })
add(250335, "Elixir of Greater Fortitude", "ELIXIR", "duration", { dur = 60, stack = "hp", note = "+400 max health." })
add(3826, "Troll's Blood Elixir", "ELIXIR", "duration", { dur = 60, stack = "regen", note = "Health regeneration." })
add(20004, "Major Troll's Blood Elixir", "ELIXIR", "duration", { dur = 60, stack = "regen", note = "Stronger health regeneration. Doesn't stack with Troll's Blood Elixir." })
add(13454, "Greater Arcane Elixir", "ELIXIR", "duration", { dur = 60, stack = "sp", note = "+35 spell damage." })
-- Leveling ranks (WoW Forever), lowest first. The "(for your level)" rows below pick from them.
add(247754, "Minor Arcane Elixir", "ELIXIR", "duration", { dur = 60, stack = "sp", note = "+5 spell damage." })
add(250342, "Lesser Arcane Elixir", "ELIXIR", "duration", { dur = 60, stack = "sp", note = "+15 spell damage." })
add(9155, "Arcane Elixir", "ELIXIR", "duration", { dur = 60, stack = "sp", note = "+20 spell damage." })
add(2458, "Elixir of Minor Fortitude", "ELIXIR", "duration", { dur = 60, stack = "hp", note = "+27 max health." })
add(3825, "Elixir of Lesser Fortitude", "ELIXIR", "duration", { dur = 60, stack = "hp", note = "+120 max health." })
add(250334, "Elixir of Fortitude", "ELIXIR", "duration", { dur = 60, stack = "hp", note = "+200 max health." })
add(250339, "Minor Mageblood Elixir", "ELIXIR", "duration", { dur = 60, stack = "mageblood", note = "+3 mana per 5 sec." })
add(250340, "Lesser Mageblood Elixir", "ELIXIR", "duration", { dur = 60, stack = "mageblood", note = "+6 mana per 5 sec." })
add(250330, "Minor Cleric's Elixir", "ELIXIR", "duration", { dur = 60, stack = "heal", note = "+10 healing." })
add(250331, "Lesser Cleric's Elixir", "ELIXIR", "duration", { dur = 60, stack = "heal", note = "+20 healing." })
add(250332, "Cleric's Elixir", "ELIXIR", "duration", { dur = 60, stack = "heal", note = "+30 healing." })
add(250344, "Elixir of Minor Spirit", "ELIXIR", "duration", { dur = 60, stack = "spirit", note = "+3 Spirit." })
add(250345, "Elixir of Lesser Spirit", "ELIXIR", "duration", { dur = 60, stack = "spirit", note = "+6 Spirit." })
add(250346, "Elixir of Spirit", "ELIXIR", "duration", { dur = 60, stack = "spirit", note = "+10 Spirit." })
add(250347, "Elixir of Greater Spirit", "ELIXIR", "duration", { dur = 60, stack = "spirit", note = "+18 Spirit." })
add(250353, "Elixir of Lesser Intellect", "ELIXIR", "duration", { dur = 60, stack = "int", note = "+6 Intellect." })
add(250354, "Elixir of Intellect", "ELIXIR", "duration", { dur = 60, stack = "int", note = "+10 Intellect." })
add(250349, "Elixir of Strength", "ELIXIR", "duration", { dur = 60, stack = "str", note = "+10 Strength." })
add(3382, "Minor Troll's Blood Elixir", "ELIXIR", "duration", { dur = 60, stack = "regen", note = "+2 health per 5 sec." })
add(3388, "Lesser Troll's Blood Elixir", "ELIXIR", "duration", { dur = 60, stack = "regen", note = "+6 health per 5 sec." })
add(250336, "Elixir of Wicked Regeneration", "ELIXIR", "duration", { dur = 60, stack = "regen", alsoStack = { "mageblood" }, note = "+9 health and +10 mana per 5 sec." })
add(9264, "Elixir of Shadow Power", "ELIXIR", "duration", { dur = 60, stack = "shadow", note = "+40 Shadow damage." })
add(6373, "Elixir of Fire Power", "ELIXIR", "duration", { dur = 60, stack = "fire", note = "+10 Fire spell damage (low level)." })
add(17708, "Elixir of Frost Power", "ELIXIR", "duration", { dur = 60, stack = "frost", note = "+15 Frost spell damage." })
add(250343, "Elixir of Nature Power", "ELIXIR", "duration", { dur = 60, stack = "nature", note = "+40 Nature spell damage." })
add(21546, "Elixir of Holy Power", "ELIXIR", "duration", { dur = 60, stack = "holy", note = "+40 Holy damage (Greater Firepower renamed in Forever)." })
add(250337, "Elixir of the Owl", "ELIXIR", "duration", { dur = 60, stack = "crit", alsoStack = { "int" }, note = "+25 Intellect, +2% spell crit. Only one elixir's +2% crit counts." })
add(9179, "Elixir of Greater Intellect", "ELIXIR", "duration", { dur = 60, stack = "int", note = "+25 Intellect. Adds nothing while you have Arcane Intellect." })
add(250333, "Greater Cleric's Elixir", "ELIXIR", "duration", { dur = 60, stack = "heal", note = "+Healing power." })
add(250341, "Greater Mageblood Elixir", "ELIXIR", "duration", { dur = 60, stack = "mageblood", note = "Mana per 5 sec." })
add(20007, "Mageblood Elixir", "ELIXIR", "duration", { dur = 60, stack = "mageblood", note = "Mana per 5 sec (cheaper rank)." })
add(13447, "Elixir of the Sages", "ELIXIR", "duration", { dur = 60, stack = "crit", alsoStack = { "int", "spirit" }, note = "+18 Intellect, +18 Spirit. In the crit group in WoW Forever: only one elixir's +2% crit counts." })
add(250338, "Elixir of Sages", "ELIXIR", "duration", { dur = 60, stack = "crit", alsoStack = { "spirit" }, note = "+25 Spirit, +2% crit (WoW Forever). Only one elixir's +2% crit counts." })
add(250348, "Elixir of the Whale", "ELIXIR", "duration", { dur = 60, stack = "crit", alsoStack = { "spirit" }, note = "+25 Spirit, +2% crit. Only one elixir's +2% crit counts." })
add(247755, "Elixir of Minor Force", "ELIXIR", "duration", { dur = 60, stack = "physdmg", note = "+1 physical damage per hit (WoW Forever). Same slot as Bogling Root." })
add(9088, "Gift of Arthas", "ELIXIR", "duration", { dur = 60, stack = "arthas", note = "+Shadow resistance, attackers take extra damage." })

-- Food & drink (one Well Fed buff; alcohol stacks with food)
add(20452, "Smoked Desert Dumplings", "FOOD", "duration", { dur = 15, stack = "food", note = "+20 Strength." })
add(250072, "Swiftstrike Steak", "FOOD", "duration", { dur = 15, stack = "food", note = "+20 Agility." })
add(13928, "Grilled Squid", "FOOD", "duration", { dur = 15, stack = "food", note = "+1% crit (cheaper)." })
add(250068, "Savory Turtle Stew", "FOOD", "duration", { dur = 15, stack = "food", note = "+20 Stamina." })
add(21023, "Dirge's Kickin' Chimaerok Chops", "FOOD", "duration", { dur = 15, stack = "food", note = "+Stamina." })
add(13935, "Baked Salmon", "FOOD", "duration", { dur = 15, stack = "food", note = "+28 spell damage." })
add(250066, "Soaring Pamplona", "FOOD", "duration", { dur = 15, stack = "food", note = "+20 Intellect (Well Fed)." })
add(250067, "Bat Hachee", "FOOD", "duration", { dur = 15, stack = "food", note = "Well Fed. WoWSims' pick for Enhancement." })
add(12217, "Dragonbreath Chili", "FOOD", "duration", { dur = 10, stack = "chili", note = "Fire breath on melee hits. Its own buff: stacks with Well Fed food. Scales with spell power in WoW Forever." })
add(18269, "Gordok Green Grog", "FOOD", "duration", { dur = 15, stack = "alcohol", note = "+10 Stamina. Alcohol: one at a time, stacks with food." })
add(13933, "Lobster Stew", "FOOD", "duration", { dur = 15, stack = "food", note = "+28 spell damage." })
add(13931, "Nightfin Soup", "FOOD", "duration", { dur = 15, stack = "food", note = "+22 spell damage (cheaper)." })
add(249870, "Sage's Tea", "FOOD", "duration", { dur = 15, stack = "food", note = "+44 healing." })
add(18254, "Runn Tum Tuber Surprise", "FOOD", "duration", { dur = 15, stack = "food", note = "+15 Intellect." })
add(21151, "Rumsey Rum Black Label", "FOOD", "duration", { dur = 15, stack = "alcohol", note = "+15 Stamina. Alcohol stacks with food." })

-- Weapon enhancements (temporary enchants persist through death)
add(18262, "Elemental Sharpening Stone", "WEAPON", "duration", { dur = 30, persist = true, stack = "weapon", note = "+2% crit. Counted for both hands when you dual wield; stacks with poisons and Windfury." })
add(12404, "Dense Sharpening Stone", "WEAPON", "duration", { dur = 30, persist = true, stack = "weapon", note = "Cheaper sharp weapon stone." })
add(12643, "Dense Weightstone", "WEAPON", "duration", { dur = 30, persist = true, stack = "weapon", note = "Blunt weapons." })
add(23122, "Consecrated Sharpening Stone", "WEAPON", "duration", { dur = 60, persist = true, stack = "weapon", note = "+100 attack power against undead. Soulbound (Argent Dawn)." })
add(20749, "Brilliant Wizard Oil", "WEAPON", "duration", { dur = 30, persist = true, charges = 5, stack = "weapon", note = "+36 spell damage, +1% spell crit. Not out in WoW Forever yet (use Wizard Oil)." })
add(20748, "Brilliant Mana Oil", "WEAPON", "duration", { dur = 30, persist = true, charges = 5, stack = "weapon", note = "Mana per 5, +healing. Not out in WoW Forever yet (use Lesser Mana Oil)." })
add(20750, "Wizard Oil", "WEAPON", "duration", { dur = 30, persist = true, charges = 5, stack = "weapon", note = "Up to 24 spell damage and healing. The best spell oil in WoW Forever for now (Enchanting 275)." })
add(23123, "Blessed Wizard Oil", "WEAPON", "duration", { dur = 60, persist = true, stack = "weapon", note = "+60 spell damage against undead. Soulbound (Argent Dawn)." })
add(20747, "Lesser Mana Oil", "WEAPON", "duration", { dur = 30, persist = true, charges = 5, stack = "weapon", note = "10 mana every 5 sec and up to 20 healing. The best healer oil in WoW Forever for now (Enchanting 250)." })
add(8928, "Instant Poison VI", "WEAPON", "duration", { dur = 30, persist = true, stack = "poison", note = "Rogue poison (vendor)." })
add(8985, "Deadly Poison IV", "WEAPON", "duration", { dur = 30, persist = true, stack = "poison", note = "Rogue poison (vendor). WoWSims' off-hand pick." })
add(277502, "Scroll of Imbue Precision", "WEAPON", "duration", { dur = 60, persist = true, stack = "imbue", note = "+1% crit on a staff. A scroll imbue: stacks with an oil." })
add(20844, "Deadly Poison V", "WEAPON", "duration", { dur = 30, persist = true, stack = "poison", note = "Rogue poison (vendor)." })

-- Juju, firewater, Blasted Lands, scrolls. Jujus are used from the Cache of Mau'ari (needs = an
-- item that must be in your bags to use it).
add(246948, "Distilled Firewater", "BUFF", "duration", { dur = 30, stack = "ap", note = "+35 melee attack power (Forever alchemy). Alternative to Juju Might / Winterfall Firewater." })
add(12820, "Winterfall Firewater", "BUFF", "duration", { dur = 30, stack = "ap", note = "+35 melee attack power." })
add(5206, "Bogling Root", "BUFF", "duration", { dur = 10, stack = "physdmg", note = "+1 physical damage per hit. Same slot as Elixir of Minor Force." })
add(12460, "Juju Might", "BUFF", "duration", { needs = 12384, dur = 10, stack = "ap", note = "+40 attack power." })
add(12451, "Juju Power", "BUFF", "duration", { needs = 12384, dur = 30, stack = "str", note = "+30 Strength." })
add(12455, "Juju Ember", "BUFF", "duration", { needs = 12384, dur = 10, stack = "juju_res", note = "+15 fire resistance." })
-- Blasted Lands: one at a time, stacks with everything else, elixirs of the same stat included
-- (Wowhead's WoW Forever consumable stacking guide). You can carry only one of each.
add(8412, "Ground Scorpok Assay", "BUFF", "duration", { dur = 60, stack = "blasted", note = "+25 Agility (Blasted Lands). One Blasted Lands buff at a time; stacks with elixirs." })
add(8410, "R.O.I.D.S.", "BUFF", "duration", { dur = 60, stack = "blasted", note = "+25 Strength (Blasted Lands). One Blasted Lands buff at a time; stacks with elixirs." })
add(8423, "Cerebral Cortex Compound", "BUFF", "duration", { dur = 60, stack = "blasted", note = "+25 Intellect (Blasted Lands). One Blasted Lands buff at a time; stacks with elixirs." })
add(8424, "Gizzard Gum", "BUFF", "duration", { dur = 60, stack = "blasted", note = "+25 Spirit (Blasted Lands). One Blasted Lands buff at a time; stacks with elixirs." })
add(8411, "Lung Juice Cocktail", "BUFF", "duration", { dur = 60, stack = "blasted", note = "+25 Stamina (Blasted Lands). One Blasted Lands buff at a time; stacks with elixirs." })
add(10310, "Scroll of Strength IV", "BUFF", "duration", { dur = 30, stack = "str", note = "Does not stack with Strength elixirs in Forever." })
add(10309, "Scroll of Agility IV", "BUFF", "duration", { dur = 30, stack = "agi", note = "Does not stack with Agility elixirs in Forever." })
add(10308, "Scroll of Intellect IV", "BUFF", "duration", { dur = 30, stack = "int", note = "Does not stack with Intellect elixirs or Arcane Intellect." })
add(10306, "Scroll of Spirit IV", "BUFF", "duration", { dur = 30, stack = "spirit", note = "Does not stack with Spirit elixirs or Divine Spirit." })
add(10307, "Scroll of Stamina IV", "BUFF", "duration", { dur = 30, stack = "stam", note = "Does not stack with a priest's Fortitude." })
add(10305, "Scroll of Protection IV", "BUFF", "duration", { dur = 30, stack = "armor", note = "Does not stack with armor elixirs in Forever." })

-- Combat potions (shared potion cooldown)
add(250943, "Major Frenzy Potion", "POTION", "perBoss", { perBoss = 1, note = "+80 attack power for 30 sec." })
add(250937, "Major Spellblasting Potion", "POTION", "perBoss", { perBoss = 1, note = "+spell damage for 30 sec." })
add(250949, "Major Mender's Potion", "POTION", "perBoss", { perBoss = 1, note = "+healing for 30 sec." })
add(13442, "Mighty Rage Potion", "POTION", "perBoss", { perBoss = 1, note = "Rage + Strength." })
add(13455, "Greater Stoneshield Potion", "POTION", "perBoss", { perBoss = 1, note = "+2000 armor." })
add(7676, "Thistle Tea", "POTION", "perBoss", { perBoss = 1, trash = 1, note = "Restores energy (rogue)." })
add(5634, "Free Action Potion", "POTION", "fixed", { fixed = 2, note = "Immune to stun/movement impairing effects." })
add(20008, "Living Action Potion", "POTION", "fixed", { fixed = 1 })
add(3387, "Limited Invulnerability Potion", "POTION", "fixed", { fixed = 2, note = "Physical immunity, threat dump." })
add(9030, "Restorative Potion", "POTION", "fixed", { fixed = 2, note = "Removes curse/disease/poison/magic." })
add(2459, "Swiftness Potion", "POTION", "fixed", { fixed = 1 })

-- Recovery
add(13444, "Major Mana Potion", "RECOVERY", "perBoss", { perBoss = 2, trash = 1 })
add(13443, "Superior Mana Potion", "RECOVERY", "perBoss", { perBoss = 2, trash = 1, note = "Cheaper mana potion." })
add(20520, "Dark Rune", "RECOVERY", "perBoss", { perBoss = 1, note = "Separate cooldown from potions." })
add(12662, "Demonic Rune", "RECOVERY", "perBoss", { perBoss = 1, note = "Shares cooldown with Dark Rune." })
add(9421, "Major Healthstone", "RECOVERY", "perBoss", { perBoss = 1, bop = true, note = "From a warlock: ask for one each fight. Shares a cooldown with runes and mana gems, not with potions." })
add(13446, "Major Healing Potion", "RECOVERY", "perBoss", { perBoss = 1 })
add(18253, "Major Rejuvenation Potion", "RECOVERY", "perBoss", { perBoss = 0.5 })
add(14530, "Heavy Runecloth Bandage", "RECOVERY", "fixed", { fixed = 10, prof = "First Aid" })

-- Protection potions
add(13457, "Greater Fire Protection Potion", "PROT", "fixed", { fixed = 5, note = "Essential for Onyxia (Deep Breath / fire). Shorter duration in Forever - time it." })
add(13458, "Greater Nature Protection Potion", "PROT", "fixed", { fixed = 3, note = "Provisional: Hyjal/Barrow boss damage schools are still being mapped." })
add(13459, "Greater Shadow Protection Potion", "PROT", "fixed", { fixed = 2 })
add(13456, "Greater Frost Protection Potion", "PROT", "fixed", { fixed = 2 })
add(13461, "Greater Arcane Protection Potion", "PROT", "fixed", { fixed = 2 })
add(9036, "Magic Resistance Potion", "PROT", "fixed", { fixed = 2 })

-- Explosives & utility (engineering)
add(15993, "Thorium Grenade", "UTIL", "perBoss", { perBoss = 3, prof = "Engineering" })
add(18641, "Dense Dynamite", "UTIL", "perBoss", { perBoss = 4, prof = "Engineering" })
add(10646, "Goblin Sapper Charge", "UTIL", "perBoss", { perBoss = 1, prof = "Engineering" })
-- explosives anyone can use (WoW Forever: EZ-Thro and SAF-T need no Engineering)
add(260814, "SAF-T Clever Dynamite", "UTIL", "perBoss", { perBoss = 2, note = "Fire damage. No stun, so bosses don't resist it." })
add(18588, "Ez-Thro Dynamite II", "UTIL", "perBoss", { perBoss = 2, note = "Fire damage, no Engineering needed." })
add(260817, "EZ-Thro Dark Bomb", "UTIL", "perBoss", { perBoss = 2, note = "Fire damage and a short stun." })
add(284868, "Holy Hand Grenade of Alterac", "UTIL", "perBoss", { perBoss = 2, note = "Holy damage." })
add(277499, "Scroll of Greater Cryoblast", "UTIL", "perBoss", { perBoss = 2, note = "Frost damage; stand still to throw it." })

-- Ammo
add(18042, "Thorium Headed Arrow", "AMMO", "perHour", { rate = 600 })
add(15997, "Thorium Shells", "AMMO", "perHour", { rate = 600 })
add(11285, "Jagged Arrow", "AMMO", "perHour", { rate = 600, note = "Cheaper arrows." })

-- Camp (WoW Forever camping). A campfire gives "Camp Benefits" (1 hour) to everyone resting
-- at it for a minute; it holds the buffs of the camp objects placed around it. Objects need
-- their profession and share a 1-hour placing cooldown; higher tiers include the tier 1 buff.
ns.CAMP_BENEFITS_AURA = 1229741
for _, k in ipairs({
	{ 279981, "Basic Campfire Kit", 1 }, { 279961, "Journeyman Campfire Kit", 90 }, { 279974, "Expert Campfire Kit", 220 },
}) do
	add(k[1], k[2], "CAMP", "duration", { dur = 60, persist = true, stack = "camp", aura = ns.CAMP_BENEFITS_AURA,
		prof = "Cooking", note = "Campfire: rest at it for a minute to get Camp Benefits (1 hour) with the buffs of the camp objects around it." })
end
ns.CAMP_OBJECTS = {
	{ "Alchemy", "Mana regeneration (not with Blessing of Wisdom)", { 279956, "Mana Well" }, { 279970, "Fermenter" }, { 279990, "Alchemy Laboratory" } },
	{ "Blacksmithing", "Strength (not with Strength of Earth Totem)", { 279944, "Sharpening Wheel" }, { 279988, "Anvil" }, { 279955, "Master Forge" } },
	{ "Cooking", "Stamina food for everyone at camp", { 279957, "Cookie's Feast" } },
	{ "Enchanting", "Armor, all stats and resistances (not with Mark of the Wild)", { 279976, "Enchanted Lute" }, { 279985, "Arcane Salvager" }, { 279987, "Arcane Forge" } },
	{ "Engineering", "Reagent vendor (no buff)", { 279950, "Reagent Bot" }, { 279949, "Repair Bot" }, { 279989, "Anarchist's Workbench" } },
	{ "First Aid", "Stamina (not with Power Word: Fortitude)", { 279968, "First Aid Kit" }, { 279940, "Toxin Study" }, { 279951, "Plague Doctor's Laboratory" } },
	{ "Fishing", "All stats (not with Blessing of Kings)", { 279967, "Fish Bowl" }, { 279965, "Fishing Rack" }, { 279966, "Fishing Hut" } },
	{ "Herbalism", "Intellect (not with Arcane Intellect)", { 279962, "Incense Candle" }, { 279964, "Greenhouse" }, { 279947, "Seed Hybridizer" } },
	{ "Leatherworking", "Rested XP, once an hour", { 279978, "Camp Tent" }, { 279941, "Tanning Rack" }, { 279945, "Sewing Machine" } },
	{ "Mining", "Melee attack power (not with Blessing of Might)", { 279960, "Lodestone" }, { 279948, "Rock Garden" }, { 279952, "Molten Foundry" } },
	{ "Skinning", "+2% critical strike (not with Moonkin Aura)", { 279979, "Camp Chair" }, { 279969, "Field Guide" }, { 279938, "Trapper's Workbench" } },
	{ "Tailoring", "Spirit (not with Divine Spirit)", { 279972, "Faction Banner" }, { 279943, "Spinning Wheel" }, { 279959, "Loom" } },
}
ns.CAMP_KEYS = { "279981", "279961", "279974" }
for _, group in ipairs(ns.CAMP_OBJECTS) do
	local prof, buff = group[1], group[2]
	for tier = 3, #group do
		local o = group[tier]
		add(o[1], o[2], "CAMP", "fixed", { fixed = 1, prof = prof, stack = "camp_" .. strlower(prof:gsub(" ", "")),
			note = string.format("Camp object (%s, tier %d). Buff at camp: %s.%s", prof, tier - 2, buff,
				tier > 3 and " Includes the tier 1 buff." or "") })
		ns.CAMP_KEYS[#ns.CAMP_KEYS + 1] = tostring(o[1])
	end
end

-- Leveling: one row per need that always shows the best version for your level
-- (e.g. Healing Potion becomes Greater Healing Potion at 21). Levels are the item's
-- required level; the game's own value is used once the item is loaded.
-- These rows hide at max level, where the raid items take over.
ns.MAX_LEVEL = 60
ns.LADDERS = {
	{ key = "L_HEAL", name = "Healing Potion (for your level)", cat = "RECOVERY", mode = "perBoss", opts = { perBoss = 1, trash = 1, cd = "potion" },
		rungs = { { 118, 1, "Minor Healing Potion" }, { 858, 3, "Lesser Healing Potion" }, { 929, 12, "Healing Potion" },
			{ 1710, 21, "Greater Healing Potion" }, { 3928, 35, "Superior Healing Potion" }, { 13446, 45, "Major Healing Potion" } } },
	{ key = "L_MANA", name = "Mana Potion (for your level)", cat = "RECOVERY", mode = "perBoss", opts = { perBoss = 1, trash = 1, cd = "potion" },
		rungs = { { 2455, 5, "Minor Mana Potion" }, { 3385, 14, "Lesser Mana Potion" }, { 3827, 22, "Mana Potion" },
			{ 6149, 31, "Greater Mana Potion" }, { 13443, 41, "Superior Mana Potion" }, { 13444, 49, "Major Mana Potion" } } },
	{ key = "L_STR", name = "Strength elixir (for your level)", cat = "ELIXIR", mode = "duration", opts = { dur = 60, stack = "str" },
		rungs = { { 2454, 1, "Elixir of Minor Strength" }, { 3391, 20, "Elixir of Ogre Strength" }, { 9206, 48, "Elixir of Greater Strength" } } },
	{ key = "L_AGI", name = "Agility elixir (for your level)", cat = "ELIXIR", mode = "duration", opts = { dur = 60, stack = "agi" },
		rungs = { { 2457, 2, "Elixir of Minor Agility" }, { 3390, 18, "Elixir of Lesser Agility" }, { 8949, 27, "Elixir of Agility" },
			{ 9187, 38, "Elixir of Greater Agility" }, { 13452, 46, "Elixir of the Mongoose" } } },
	{ key = "L_DEF", name = "Armor elixir (for your level)", cat = "ELIXIR", mode = "duration", opts = { dur = 60, stack = "armor" },
		rungs = { { 5997, 1, "Elixir of Minor Defense" }, { 3389, 16, "Elixir of Lesser Defense" }, { 8951, 29, "Elixir of Defense" },
			{ 13445, 43, "Elixir of Greater Defense" } } },
	{ key = "L_INT", name = "Intellect elixir (for your level)", cat = "ELIXIR", mode = "duration", opts = { dur = 60, stack = "int" },
		rungs = { { 3383, 10, "Elixir of Wisdom" }, { 9179, 37, "Elixir of Greater Intellect" } } },
	{ key = "L_SP", name = "Spell damage elixir (for your level)", cat = "ELIXIR", mode = "duration", opts = { dur = 60, stack = "sp" },
		rungs = { { 247754, 1, "Minor Arcane Elixir" }, { 250342, 25, "Lesser Arcane Elixir" }, { 9155, 37, "Arcane Elixir" },
			{ 13454, 47, "Greater Arcane Elixir" } } },
	{ key = "L_FORT", name = "Fortitude elixir (for your level)", cat = "ELIXIR", mode = "duration", opts = { dur = 60, stack = "hp" },
		rungs = { { 2458, 2, "Elixir of Minor Fortitude" }, { 3825, 25, "Elixir of Lesser Fortitude" }, { 250334, 45, "Elixir of Fortitude" },
			{ 250335, 55, "Elixir of Greater Fortitude" } } },
	{ key = "L_MAGEBLOOD", name = "Mageblood elixir (for your level)", cat = "ELIXIR", mode = "duration", opts = { dur = 60, stack = "mageblood" },
		rungs = { { 250339, 5, "Minor Mageblood Elixir" }, { 250340, 25, "Lesser Mageblood Elixir" }, { 20007, 40, "Mageblood Elixir" },
			{ 250341, 55, "Greater Mageblood Elixir" } } },
	{ key = "L_CLERIC", name = "Healing elixir (for your level)", cat = "ELIXIR", mode = "duration", opts = { dur = 60, stack = "heal" },
		rungs = { { 250330, 5, "Minor Cleric's Elixir" }, { 250331, 25, "Lesser Cleric's Elixir" }, { 250332, 45, "Cleric's Elixir" },
			{ 250333, 55, "Greater Cleric's Elixir" } } },
	{ key = "L_SPIRIT", name = "Spirit elixir (for your level)", cat = "ELIXIR", mode = "duration", opts = { dur = 60, stack = "spirit" },
		rungs = { { 250344, 5, "Elixir of Minor Spirit" }, { 250345, 25, "Elixir of Lesser Spirit" }, { 250346, 45, "Elixir of Spirit" },
			{ 250347, 55, "Elixir of Greater Spirit" } } },
	{ key = "L_TROLL", name = "Troll's Blood elixir (for your level)", cat = "ELIXIR", mode = "duration", opts = { dur = 60, stack = "regen" },
		rungs = { { 3382, 1, "Minor Troll's Blood Elixir" }, { 3388, 15, "Lesser Troll's Blood Elixir" }, { 3826, 26, "Troll's Blood Elixir" },
			{ 20004, 53, "Major Troll's Blood Elixir" } } },
	{ key = "L_SHARP", name = "Sharpening stone (for your level)", cat = "WEAPON", mode = "duration", opts = { dur = 30, persist = true, stack = "weapon" },
		rungs = { { 2862, 1, "Rough Sharpening Stone" }, { 2863, 5, "Coarse Sharpening Stone" }, { 2871, 15, "Heavy Sharpening Stone" },
			{ 7964, 25, "Solid Sharpening Stone" }, { 12404, 35, "Dense Sharpening Stone" } } },
	{ key = "L_WEIGHT", name = "Weightstone (for your level)", cat = "WEAPON", mode = "duration", opts = { dur = 30, persist = true, stack = "weapon" },
		rungs = { { 3239, 1, "Rough Weightstone" }, { 3240, 5, "Coarse Weightstone" }, { 3241, 15, "Heavy Weightstone" },
			{ 7965, 25, "Solid Weightstone" }, { 12643, 35, "Dense Weightstone" } } },
}
-- Class reagents (spell components). Levels are the level you learn the spell that uses them.
-- The lower ranks of a spell use cheaper reagents, so those are rows that follow your level and
-- stay at max level (spellLevels: the rung level is the spell's, not the item's).
local function reagentLadder(key, name, class, mode, opts, rungs, note)
	ns.LADDERS[#ns.LADDERS + 1] = { key = key, name = name, cat = "REAGENT", mode = mode, opts = opts, rungs = rungs,
		spellLevels = true, keepAtMax = true, classes = { [class] = true }, reagentNote = note }
end
reagentLadder("R_REBIRTH", "Rebirth seed (for your level)", "DRUID", "fixed", { fixed = 3 },
	{ { 17034, 20, "Maple Seed" }, { 17035, 30, "Stranglethorn Seed" }, { 17036, 40, "Ashwood Seed" },
		{ 17037, 50, "Hornbeam Seed" }, { 17038, 60, "Ironwood Seed" } },
	"Rebirth: one seed per battle resurrection.")
reagentLadder("R_GOTW", "Gift of the Wild reagent (for your level)", "DRUID", "perHour", { rate = 3 },
	{ { 17021, 50, "Wild Berries" }, { 17026, 60, "Wild Thornroot" } },
	"Gift of the Wild: one per cast, the buff lasts an hour.")
reagentLadder("R_PRAYER", "Prayer candle (for your level)", "PRIEST", "perHour", { rate = 4 },
	{ { 17028, 48, "Holy Candle" }, { 17029, 56, "Sacred Candle" } },
	"Prayer of Fortitude, Shadow Protection and Spirit: one per cast, an hour each.")

ns.LADDER_BY_ITEM = {}
for _, l in ipairs(ns.LADDERS) do
	local item = add(l.key, l.name, l.cat, l.mode, l.opts)
	item.id = nil
	item.ladder = l
	item.note = "Always the best version for your level; it moves up as you level and hides at level " .. 60 .. "."
	if l.keepAtMax then
		item.classes = l.classes
		item.note = l.reagentNote .. " Always the right rank for your level."
	end
	for _, r in ipairs(l.rungs) do
		ns.LADDER_BY_ITEM[r[1]] = l.key
	end
end
-- Leveling rows each role starts with (ticked).
ns.LADDER_ROLES = {
	TANK = { "L_HEAL", "L_STR", "L_DEF", "L_SHARP", "L_FORT" },
	MSTR = { "L_HEAL", "L_STR", "L_SHARP" },
	MAGI = { "L_HEAL", "L_AGI", "L_SHARP" },
	HUNTER = { "L_HEAL", "L_AGI" },
	CASTER = { "L_HEAL", "L_MANA", "L_INT", "L_SP" },
	HEALER = { "L_MANA", "L_INT", "L_HEAL", "L_CLERIC", "L_MAGEBLOOD" },
}

-- Why items in the same stack group conflict (shown in the conflict warning).
ns.STACK_REASONS = {
	flask = "Only one flask can be active at a time.",
	agi = "Agility from two non-class consumables doesn't stack in Forever; only the higher one counts.",
	str = "Strength from two non-class consumables doesn't stack in Forever; only the higher one counts.",
	armor = "Armor buffs don't stack; the Phalanx elixir replaces Greater Defense.",
	hp = "Max-health elixirs don't stack; Phalanx already gives +400 health.",
	regen = "Health-regeneration elixirs don't stack.",
	sp = "Spell-damage elixirs don't stack.",
	crit = "Only one elixir's +2% crit counts (Mongoose, Grizzly, Owl, Sages, Whale); each one's other stat still works.",
	int = "Intellect from two non-class consumables doesn't stack in Forever, and none adds to Arcane Intellect.",
	spirit = "Spirit from two non-class consumables doesn't stack in Forever, and none adds to Divine Spirit.",
	stam = "Stamina from two non-class consumables doesn't stack in Forever.",
	heal = "Healing elixirs don't stack.",
	mageblood = "Mageblood ranks replace each other.",
	food = "Only one Well Fed buff can be active.",
	alcohol = "Only one alcohol buff can be active.",
	physdmg = "Elixir of Minor Force and Bogling Root are one slot (+1 physical damage); only one counts.",
	imbue = "One scroll imbue per weapon.",
	weapon = "One oil or stone per weapon (fine if they go on different weapons; oils only on the main hand).",
	poison = "One poison per weapon (fine if they go on different weapons). Poisons stack with a stone.",
	ap = "Attack-power buffs (Firewater, Juju Might) don't stack.",
	juju_res = "Juju resistance buffs don't stack.",
	blasted = "Only one Blasted Lands buff can be active.",
}
ns.STACK_REASONS.camp = "Only one Camp Benefits buff at a time: one campfire is enough."
for _, group in ipairs(ns.CAMP_OBJECTS) do
	ns.STACK_REASONS["camp_" .. strlower(group[1]:gsub(" ", ""))] = "Higher-tier camp objects include the lower tier's buff, and you can place only one camp object an hour."
end

-- Shared cooldowns: items in the same group can't be used back to back. Every potion shares
-- one 2-minute cooldown; runes, healthstones and mana gems share another. Custom items with "Potion" in
-- the name join the potion group automatically.
ns.COOLDOWNS = {
	potion = { label = "potion", minutes = 2 },
	rune = { label = "rune / healthstone", minutes = 2 },
	explosive = { label = "explosive", minutes = 1 },
}
for _, id in ipairs({
	250943, 250937, 250949, 13442, 13455, 5634, 20008, 3387, 9030, 2459, -- combat potions
	13444, 13443, 13446, 18253, -- mana / healing
	13457, 13458, 13459, 13456, 13461, 9036, -- protection
}) do
	ns.ITEMS[tostring(id)].cd = "potion"
end
ns.ITEMS["20520"].cd = "rune"
ns.ITEMS["12662"].cd = "rune"
ns.ITEMS["9421"].cd = "rune"
for _, id in ipairs({ 10646, 260814, 18588, 260817, 284868, 277499 }) do
	ns.ITEMS[tostring(id)].cd = "explosive"
end
-- Oils only go on the main hand (or a two-hander) in WoW Forever, never the off hand
for _, def in pairs(ns.ITEMS) do
	if def.cat == "WEAPON" and def.name and def.name:find("Oil$") then
		def.mainHand = true
	end
end

-------------------------------------------------------------------------------------------
-- Default profiles: {itemID, on[, overrides]}. "off" entries are listed alternatives.
-------------------------------------------------------------------------------------------
local ON, OFF = true, false

local function E(id, on, extra)
	local e = extra or {}
	e.key = tostring(id)
	e.on = on
	return e
end

local COMMON_TAIL = {
	-- protection potions work anywhere; they start ticked only in the raids that need them
	E(13457, OFF, { raidOn = { "ONY" } }), E(13458, OFF, { raidOn = { "BD", "HS" } }), E(5634, OFF), E(9030, OFF), E(13459, OFF), E(13456, OFF), E(13461, OFF),
	E(9421, OFF),
}
-- camp kits and objects: listed (unticked) for everyone; hidden when you lack the profession
for _, key in ipairs(ns.CAMP_KEYS) do
	COMMON_TAIL[#COMMON_TAIL + 1] = E(key, OFF)
end

local ROLE_PROFILES = {
	TANK = {
		E(274275, ON), E(274274, OFF), E(13510, ON), E(13513, OFF),
		E(250329, ON), E(13453, ON), E(9206, OFF), E(3826, ON), E(20004, OFF), E(13452, ON), E(13445, OFF), E(250335, OFF), E(9088, OFF),
		E(250068, ON), E(21023, OFF), E(21151, ON),
		E(18262, ON), E(12404, OFF),
		E(246948, ON), E(12451, OFF), E(12460, OFF), E(12455, OFF), E(8411, OFF), E(8410, OFF), E(10305, OFF), E(10307, OFF),
		E(13455, ON), E(13446, ON), E(3387, OFF), E(18253, OFF), E(14530, OFF),
	},
	MSTR = {
		E(274274, ON), E(274273, OFF), E(13510, ON),
		E(250351, ON), E(13452, OFF), E(250350, OFF), E(9206, OFF), E(13453, OFF),
		E(20452, ON), E(21151, OFF),
		E(18262, ON), E(12404, OFF), E(12643, OFF), E(23122, OFF),
		E(246948, ON), E(12460, OFF), E(12820, OFF), E(12451, OFF), E(8410, OFF), E(8412, OFF), E(10310, OFF),
		E(250943, ON), E(13446, ON, { perBoss = 0.5 }), E(3387, OFF), E(15993, OFF), E(18641, OFF), E(10646, OFF),
	},
	MAGI = {
		E(274274, ON), E(274273, OFF), E(13510, ON),
		E(13452, ON), E(9187, OFF), E(250328, OFF), E(250351, OFF),
		E(250072, ON), E(13928, OFF), E(21151, OFF),
		E(18262, ON), E(12404, OFF), E(23122, OFF),
		E(246948, ON), E(12460, OFF), E(12820, OFF), E(12451, OFF), E(8412, OFF), E(10309, OFF),
		E(250943, ON), E(13446, ON, { perBoss = 0.5 }), E(3387, OFF), E(15993, OFF), E(18641, OFF),
	},
	HUNTER = {
		E(274274, ON), E(274273, OFF), E(13510, ON),
		E(13452, ON), E(9187, OFF), E(250328, OFF),
		E(250072, ON), E(13928, OFF),
		E(8412, OFF), E(10309, OFF),
		E(250943, ON), E(13444, ON, { perBoss = 1, trash = 0 }), E(13446, ON, { perBoss = 0.5 }), E(20520, OFF),
		E(18042, ON), E(11285, OFF), E(15997, OFF),
		E(15993, OFF), E(18641, OFF),
	},
	CASTER = {
		E(274273, ON), E(274276, OFF), E(13512, ON),
		E(13454, ON), E(250337, OFF),
		E(13935, ON), E(13933, OFF), E(13931, OFF), E(18254, OFF),
		E(20750, ON), E(20749, OFF), E(23123, OFF),
		E(8423, OFF), E(9179, OFF), E(10308, OFF),
		E(250937, ON), E(13444, ON), E(20520, ON), E(12662, OFF), E(13443, OFF), E(13446, OFF),
	},
	HEALER = {
		E(274276, ON), E(274273, OFF), E(13511, ON),
		E(250333, ON), E(250341, ON), E(20007, OFF), E(250337, OFF), E(13447, OFF),
		E(249870, ON), E(18254, OFF),
		E(20747, ON), E(20748, OFF),
		E(8423, OFF), E(8424, OFF), E(9179, OFF), E(10308, OFF), E(10306, OFF),
		E(250949, ON), E(13444, ON, { perBoss = 2, trash = 2 }), E(20520, ON), E(12662, OFF), E(13443, OFF), E(18253, OFF),
	},
}

-- Class reagents: plain items (one rank) and the rows above.
local function reagent(id, name, classes, level, mode, opts, note)
	opts = opts or {}
	opts.classes, opts.minLevel, opts.note = classes, level, note
	add(id, name, "REAGENT", mode, opts)
end
local function one(c)
	return { [c] = true }
end
reagent(17030, "Ankh", one("SHAMAN"), 30, "fixed", { fixed = 3 }, "Reincarnation: one per self-resurrection (1 hour cooldown).")
reagent(17058, "Fish Oil", one("SHAMAN"), 28, "fixed", { fixed = 5 }, "Water Walking.")
reagent(17057, "Shiny Fish Scales", one("SHAMAN"), 22, "fixed", { fixed = 5 }, "Water Breathing.")
reagent(5175, "Earth Totem", one("SHAMAN"), 4, "fixed", { fixed = 1 }, "Needed in your bags for Earth totems; not used up.")
reagent(5176, "Fire Totem", one("SHAMAN"), 10, "fixed", { fixed = 1 }, "Needed in your bags for Fire totems; not used up.")
reagent(5177, "Water Totem", one("SHAMAN"), 20, "fixed", { fixed = 1 }, "Needed in your bags for Water totems; not used up.")
reagent(5178, "Air Totem", one("SHAMAN"), 30, "fixed", { fixed = 1 }, "Needed in your bags for Air totems; not used up.")
reagent(17056, "Light Feather", { MAGE = true, PRIEST = true }, 12, "fixed", { fixed = 10 }, "Slow Fall (mage) and Levitate (priest).")
reagent(17020, "Arcane Powder", one("MAGE"), 56, "perHour", { rate = 3 }, "Arcane Brilliance: one per cast, an hour each.")
reagent(17031, "Rune of Teleportation", one("MAGE"), 20, "fixed", { fixed = 5 }, "Teleport to a city.")
reagent(17032, "Rune of Portals", one("MAGE"), 40, "fixed", { fixed = 5 }, "Portals for your group.")
reagent(21177, "Symbol of Kings", one("PALADIN"), 52, "perHour", { rate = 16 }, "Greater Blessings: one per cast, 15 minutes each.")
reagent(17033, "Symbol of Divinity", one("PALADIN"), 30, "fixed", { fixed = 1 }, "Divine Intervention.")
reagent(5140, "Flash Powder", one("ROGUE"), 22, "fixed", { fixed = 10 }, "Vanish.")
reagent(5530, "Blinding Powder", one("ROGUE"), 34, "fixed", { fixed = 5 }, "Blind.")
reagent(5565, "Infernal Stone", one("WARLOCK"), 50, "fixed", { fixed = 1 }, "Inferno.")
reagent(16583, "Demonic Figurine", one("WARLOCK"), 60, "fixed", { fixed = 1 }, "Ritual of Doom.")

-- Each class's reagents on its default list.
local CLASS_DEFAULTS = {
	SHAMAN = { E(17030, ON), E(5175, ON), E(5176, ON), E(5177, ON), E(5178, ON), E(17058, OFF), E(17057, OFF) },
	MAGE = { E(17020, ON), E(17056, ON), E(17031, OFF), E(17032, OFF) },
	PRIEST = { E("R_PRAYER", ON), E(17056, OFF) },
	DRUID = { E("R_GOTW", ON), E("R_REBIRTH", ON) },
	PALADIN = { E(21177, ON), E(17033, OFF) },
	ROGUE = { E(5140, ON), E(5530, ON) },
	WARLOCK = { E(5565, OFF), E(16583, OFF) },
}
ns.CLASS_REAGENT_DEFAULTS = CLASS_DEFAULTS

local SCHOOL_ELIXIR = { shadow = 9264, fire = 6373, frost = 17708, nature = 250343 }

-- Spec-specific tweaks on top of the role profile.
local SPEC_TWEAKS = {
	WARRIOR_ARMS = { E(13442, ON) },
	WARRIOR_FURY = { E(13442, ON), E(18262, ON) },
	WARRIOR_PROT = { E(13442, ON, { perBoss = 0.5 }), E(15993, OFF) },
	PALADIN_PROT = { E(13444, ON, { perBoss = 1, trash = 0 }), E(13454, OFF), E(21546, OFF) },
	PALADIN_RET = { E(13444, OFF, { perBoss = 1, trash = 0 }), E(21546, OFF) },
	SHAMAN_ENH = { E(13444, OFF, { perBoss = 1, trash = 0 }) },
	ROGUE_ASSA = { E(7676, ON), E(8928, ON), E(20844, OFF) },
	ROGUE_COMBAT = { E(7676, ON), E(8928, ON), E(20844, OFF) },
	ROGUE_SUB = { E(7676, ON), E(8928, ON), E(20844, OFF) },
	-- stones and weightstones scale feral attacks in WoW Forever; mana for powershifting
	DRUID_CAT = { E(18262, ON), E(12451, ON), E(13444, OFF), E(20520, OFF) },
	-- Brute Force already gives Strength; Mighty Rage is the bear potion
	DRUID_BEAR = { E(18262, OFF), E(12451, OFF), E(13442, ON) },
}

-- Applied last (after the leveling rows): items a spec can't use well. drop = not listed at all.
local SPEC_FINAL = {
	-- (in WoW Forever stones stack with Windfury and with poisons, and scale feral attacks,
	-- so no spec loses its weapon buffs)
}
ns.SPEC_FINAL = SPEC_FINAL

-------------------------------------------------------------------------------------------
-- WoWSims (wowsims/forever, the WoW Forever simulator): the consumables each spec's preset
-- simulates with. Applied on top of the role lists: these are ticked, and what's ticked in
-- a category WoWSims fills for the spec but isn't here becomes an unticked alternative. Healing and protection
-- potions, reagents, ammo, leveling rows and Camp stay: simulations don't model survival.
-- Flasks: a natural flask here replaces the other natural flasks (Hyjal, Barrow Deeps);
-- Titans / Supreme Power / Distilled Wisdom replace each other for the other raids.
-- Source: ui/specs/*/presets.ts and defaults.siml, 30 Dec 2026.
-------------------------------------------------------------------------------------------
ns.WOWSIMS_SOURCE = { name = "WoWSims (WoW Forever simulator) presets", url = "https://github.com/wowsims/forever", date = "30 Dec 2026" }
local WS_WARRIOR = { 274274, 20452, 260814, 18262, 10646, 12451, 12460, 5206, 8410, 12217, 13452, 13442 }
local WS_ROGUE = { 274275, 13452, 250335, 247755, 12460, 12451, 8412, 12217, 250072, 250943, 7676, 18262, 8928, 8985 }
local WS_MAGE = { 13512, 13454, 250348, 250341, 250329, 13933, 20750, 277499, 277502, 13444 }
local WS_WARLOCK = { 13512, 9264, 6373, 13935, 12662, 20750, 250937, 18588 }
local WS_HUNTER = { 274274, 250072, 12662, 18588, 20747, 10646, 12460, 12217, 8412, 13452, 9206, 250341, 13444, 250943 }
local WS_PRIEST_HEAL = { 249870, 20747, 13444, 12662, 250351, 250328, 250341, 250333 }
ns.WOWSIMS = {
	WARRIOR_FURY = WS_WARRIOR,
	WARRIOR_ARMS = WS_WARRIOR,
	-- the tank preset (BiS): survival elixirs and Stoneshield
	WARRIOR_PROT = { 13510, 20452, 9421, 260814, 18262, 21151, 12451, 12460, 8410, 12217, 13452, 250329, 9088, 13442, 13455, 250943 },
	DRUID_BEAR = { 274275, 250068, 9421, 10646, 12460, 8411, 12451, 21151, 9088, 250329, 13452, 3826, 13455, 13442 },
	DRUID_CAT = { 274274, 250072, 12662, 260817, 12643, 12460, 8412, 10646, 12451, 21151, 12217, 13452, 250329, 250341, 9088, 247755, 13454, 6373, 13444, 13442 },
	DRUID_BALANCE = { 13512, 13933, 12662, 260814, 20750, 13454, 250343, 250337, 250341, 13444, 250937, 8423 },
	DRUID_RESTO = { 250066, 13444 },
	HUNTER_BM = WS_HUNTER,
	HUNTER_MM = WS_HUNTER,
	HUNTER_SV = WS_HUNTER,
	-- one preset for all three: keep each spec's own school elixir next to it
	MAGE_ARCANE = WS_MAGE,
	MAGE_FIRE = WS_MAGE,
	MAGE_FROST = WS_MAGE,
	PALADIN_HOLY = { 250066, 13444 },
	PALADIN_PROT = { 13455, 13512, 13935, 12662, 18588, 20750, 10646, 12460, 21546, 13454, 250335, 250341, 13445, 250350, 13452 },
	PALADIN_RET = { 250937, 13444, 13512, 13933, 12662, 18262, 284868, 8410, 10646, 12217, 18269, 12460, 12451, 21546, 13452, 250329, 13454, 250341 },
	PRIEST_DISC = WS_PRIEST_HEAL,
	PRIEST_HOLY = WS_PRIEST_HEAL,
	PRIEST_SHADOW = { 13512, 13935, 12662, 20750, 9264, 13454, 250341, 250337, 250335, 13444, 250937, 8423 },
	ROGUE_ASSA = WS_ROGUE,
	ROGUE_COMBAT = WS_ROGUE,
	ROGUE_SUB = WS_ROGUE,
	SHAMAN_ELE = { 13512, 13935, 12662, 20750, 8423, 250343, 6373, 13454, 250338, 250341, 250335, 13444, 250937 },
	SHAMAN_ENH = { 13512, 250067, 12662, 260814, 18262, 10646, 12217, 12460, 8410, 12451, 21151, 250341, 250343, 13454, 9264, 13452, 9088, 250329, 6373, 13444 },
	SHAMAN_RESTO = { 13511, 249870, 20747, 13444, 12662, 250333, 250337, 250341, 250329 },
	WARLOCK_AFF = WS_WARLOCK,
	WARLOCK_DEMO = WS_WARLOCK,
	WARLOCK_DESTRO = WS_WARLOCK,
}
-- Builds: a spec's other WoWSims presets, where their consumables differ. The first is the default.
local WS_HUNTER_MELEE = {}
for _, id in ipairs(WS_HUNTER) do
	if id ~= 274274 and id ~= 20747 then
		WS_HUNTER_MELEE[#WS_HUNTER_MELEE + 1] = id
	end
end
WS_HUNTER_MELEE[#WS_HUNTER_MELEE + 1] = 274275 -- Natural Precision
WS_HUNTER_MELEE[#WS_HUNTER_MELEE + 1] = 12404 -- Dense Sharpening Stones, both hands
ns.WOWSIMS_BUILDS = {
	HUNTER_SV = {
		{ key = "ranged", name = "Ranged (turret)" },
		{ key = "melee", name = "Melee (Survival melee build)", ids = WS_HUNTER_MELEE },
	},
	WARRIOR_PROT = {
		{ key = "bis", name = "BiS gear (Titans, Stoneshield)" },
		{ key = "default", name = "Pre-BiS (Natural Precision, Greater Fortitude)",
			ids = { 274275, 20452, 9421, 260814, 12643, 10646, 17048, 12451, 12460, 5206, 8410, 12217, 13452, 9088, 250335, 13445, 250943 } },
	},
}

-- The WoWSims consumables for a spec: its chosen build, or a pasted WoWSims export.
function ns.WowSimsIDs(specKey)
	local st = ns.db and ns.db.settings
	local custom = st and st.wowsimsImport and st.wowsimsImport[specKey]
	if custom and #custom > 0 then
		return custom, "import"
	end
	local chosen = st and st.wowsimsBuild and st.wowsimsBuild[specKey]
	for _, b in ipairs(ns.WOWSIMS_BUILDS[specKey] or {}) do
		if b.key == chosen and b.ids then
			return b.ids, b.key
		end
	end
	return ns.WOWSIMS[specKey], (ns.WOWSIMS_BUILDS[specKey] and ns.WOWSIMS_BUILDS[specKey][1].key) or nil
end

-- categories WoWSims decides; the others keep the role list's picks
local WS_SCOPE = { ELIXIR = true, FOOD = true, WEAPON = true, BUFF = true, POTION = true, UTIL = true }
local NON_NATURAL_FLASK = { ["13510"] = true, ["13512"] = true, ["13511"] = true }

function ns.IsWowSimsPick(specKey, key)
	local set = ns.WowSimsIDs(specKey)
	if not set then
		return false
	end
	key = tostring(key)
	for _, id in ipairs(set) do
		if tostring(id) == key then
			return true
		end
	end
	return false
end

-- Applies WoWSims picks to a list of entries ({ key=, on=, raids= }): picks are ticked (added
-- with addEntry(id, raids) when missing), what's ticked in a category WoWSims fills becomes an
-- unticked alternative. Returns how many were ticked and unticked.
function ns.ApplyWowSimsPicks(spec, ws, entries, addEntry)
	local picks, cats, naturalPick, otherFlaskPick = {}, {}, false, false
	for _, id in ipairs(ws) do
		local key = tostring(id)
		local def = ns.ITEMS[key]
		if def then
			picks[key] = true
			cats[def.cat] = true
			if def.cat == "FLASK" then
				if NON_NATURAL_FLASK[key] then
					otherFlaskPick = true
				else
					naturalPick = true
				end
			end
		end
	end
	local on, off = 0, 0
	local replacedFlaskRaids
	local keepSchool = spec.role == "CASTER" and spec.school and SCHOOL_ELIXIR[spec.school] and tostring(SCHOOL_ELIXIR[spec.school])
	local have = {}
	for _, e in ipairs(entries) do
		have[e.key] = e
		local def = ns.ITEMS[e.key]
		if def and e.on and not picks[e.key] and e.key ~= keepSchool and not e.key:find("^L_") then
			local drop = false
			if WS_SCOPE[def.cat] and cats[def.cat] then -- only categories WoWSims fills
				drop = true
			elseif def.cat == "FLASK" then
				local nonNatural = NON_NATURAL_FLASK[e.key]
				if (nonNatural and otherFlaskPick) or (not nonNatural and naturalPick) then
					drop = true
					if nonNatural then
						replacedFlaskRaids = e.raids -- the pick takes over its raids
					end
				end
			elseif e.key == "20520" and picks["12662"] then
				drop = true -- Demonic Rune instead of Dark Rune (same cooldown)
			end
			if drop then
				e.on = false
				off = off + 1
			end
		end
	end
	for _, id in ipairs(ws) do
		local key = tostring(id)
		if picks[key] then
			local e = have[key]
			if e then
				if not e.on then
					e.on = true -- keeps its own amounts
					on = on + 1
				end
			else
				local def = ns.ITEMS[key]
				addEntry(id, def.cat == "FLASK" and NON_NATURAL_FLASK[key] and replacedFlaskRaids or nil)
				have[key] = true
				on = on + 1
			end
		end
	end
	return on, off
end

function ns.BuildDefaultProfile(specKey)
	local spec = ns.SPECS[specKey]
	local list, index = {}, {}
	local function put(e)
		local copy = {}
		for k, v in pairs(e) do
			copy[k] = v
		end
		if index[copy.key] then
			list[index[copy.key]] = copy
		else
			list[#list + 1] = copy
			index[copy.key] = #list
		end
	end
	for _, e in ipairs(ROLE_PROFILES[spec.role] or {}) do
		put(e)
	end
	if spec.role == "CASTER" and spec.school and SCHOOL_ELIXIR[spec.school] then
		put(E(SCHOOL_ELIXIR[spec.school], ON))
	end
	for _, e in ipairs(SPEC_TWEAKS[specKey] or {}) do
		put(e)
	end
	for _, e in ipairs(CLASS_DEFAULTS[spec.class] or {}) do
		if ns.ITEMS[e.key] then
			put(e)
		end
	end
	for _, e in ipairs(COMMON_TAIL) do
		put(e)
	end
	for _, key in ipairs(ns.LADDER_ROLES[spec.role] or {}) do
		put(E(key, ON))
	end
	-- WoWSims' picks for the spec
	local ws = ns.WowSimsIDs(specKey)
	if ws then
		ns.ApplyWowSimsPicks(spec, ws, list, function(id, raids)
			put(E(id, ON, raids and { raids = raids } or nil))
		end)
	end
	local drop = {}
	for _, e in ipairs(SPEC_FINAL[specKey] or {}) do
		if e.drop then
			drop[e.key] = true
		elseif index[e.key] then
			put(e)
		end
	end
	if next(drop) then
		local kept = {}
		for _, e in ipairs(list) do
			if not drop[e.key] then
				kept[#kept + 1] = e
			end
		end
		list = kept
	end
	return list
end
