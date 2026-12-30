local _, ns = ...

-------------------------------------------------------------------------------------------
-- Raid consumable guides (the "Guide" button on each raid in Readiness).
-- Built only from WoW Forever sources, checked 30 Dec 2026. Forever's raids are new, so the
-- raid notes are early reports; every guide lists its sources.
-- classicwowforever.com content is CC BY 4.0 (credit: Classic WoW Forever).
-------------------------------------------------------------------------------------------
ns.GUIDE_CHECKED = "30 Dec 2026"

ns.GUIDE_SOURCES = {
	CWF = { name = "Classic WoW Forever: raid consumables by spec (CC BY 4.0, updated 23 Dec 2026)", url = "https://classicwowforever.com/raid-consumables/" },
	MYTHICSIM = { name = "MythicSim: consumables ranked by simulation (ranked 27 Dec 2026)", url = "https://mythicsim.com/wow-forever/consumables" },
	TAVERN_BD = { name = "Warcraft Tavern: Barrow Deeps raid guide", url = "https://www.warcrafttavern.com/forever/guides/barrow-deeps/" },
	WIKI_BD = { name = "warcraft.wiki.gg: Barrow Deeps (instance)", url = "https://warcraft.wiki.gg/wiki/Barrow_Deeps_(instance)" },
	LFCARRY_BD = { name = "LFCarry: Barrow Deeps guide (a boosting site)", url = "https://lfcarry.com/guides/wow-forever-barrow-deeps" },
	TAVERN_HS = { name = "Warcraft Tavern: Hyjal Summit raid guide", url = "https://www.warcrafttavern.com/forever/guides/hyjal-summit/" },
	LEPRE_HS = { name = "LepreStore: Hyjal Summit guide after the nerfs (updated 28 Dec 2026)", url = "https://leprestore.com/guides/world-of-warcraft-forever/wow-forever-hyjal-summit-raid-guide/" },
	GAMESGG_ONY = { name = "games.gg: WoW Forever Onyxia raid guide", url = "https://games.gg/world-of-warcraft/guides/world-of-warcraft-forever-onyxia-raid-guide/" },
	WOWHEAD = { name = "Wowhead: WoW Forever raid guides", url = "https://www.wowhead.com/forever/guides/raids" },
	WOWSIMS = { name = "WoWSims: the WoW Forever simulator's preset consumables per spec (30 Dec 2026)", url = "https://github.com/wowsims/forever" },
}

ns.GUIDE_ROLES = {
	{ key = "TANK", name = "Tank" },
	{ key = "MSTR", name = "Melee (Strength)" },
	{ key = "MAGI", name = "Melee (Agility)" },
	{ key = "HUNTER", name = "Hunter" },
	{ key = "CASTER", name = "Caster" },
	{ key = "HEALER", name = "Healer" },
}

-- Per role. only / skip = raid keys where the line applies / doesn't.
local NAT = { BD = true, HS = true }
local ONY = { ONY = true }
ns.GUIDE_ROLE_PICKS = {
	TANK = {
		{ 274275, "Natural flask: +30 Stamina, and 2% less chance to be dodged or parried in Hyjal and Barrow Deeps.", only = NAT, src = "CWF" },
		{ 13510, "The flask for Onyxia's Lair: +1200 maximum health.", only = ONY, src = "CWF" },
		{ 250335, "+400 maximum health.", src = "CWF" },
		{ 13445, "+450 armor.", src = "CWF" },
		{ 13452, "Agility and crit; also on MythicSim's top three for tanks.", src = "MYTHICSIM" },
		{ 13455, "2,000 armor for 2 minutes for the big hits; shares the potion cooldown.", src = "CWF" },
		{ 13442, "Warriors: rage and Strength; MythicSim's top potion for warrior and bear tanks.", src = "MYTHICSIM" },
		{ 20452, "+20 Strength food.", src = "CWF" },
		{ 13446, "Spares for the pull that goes wrong.", src = "CWF" },
	},
	MSTR = {
		{ 274273, "Natural flask: +30 Stamina, and +2% hit in Hyjal and Barrow Deeps.", only = NAT, src = "CWF" },
		{ 13510, "The flask for Onyxia's Lair.", only = ONY, src = "CWF" },
		{ 13452, "Agility and crit.", src = "CWF" },
		{ 12451, "Strength; Elixir of Greater Strength is the cheaper choice.", src = "CWF" },
		{ 12460, "Attack power, one a pull.", src = "CWF" },
		{ 13442, "One a pull; the top potion for warriors.", src = "MYTHICSIM" },
		{ 18262, "Both weapons, every 30 minutes.", src = "CWF" },
		{ 20452, "+20 Strength food.", src = "CWF" },
	},
	MAGI = {
		{ 274274, "Natural flask: +30 Stamina, and +2% crit in Hyjal and Barrow Deeps.", only = NAT, src = "CWF" },
		{ 13510, "The flask for Onyxia's Lair.", only = ONY, src = "CWF" },
		{ 13452, "Agility and crit.", src = "CWF" },
		{ 250350, "+18 Strength and Agility.", src = "CWF" },
		{ 12451, "Strength.", src = "CWF" },
		{ 12460, "Attack power, one a pull.", src = "CWF" },
		{ 250943, "MythicSim's top potion for rogues and cat druids.", src = "MYTHICSIM" },
		{ 7676, "Rogues: 100 energy at once, one a pull.", src = "CWF" },
		{ 250072, "+20 Agility food.", src = "CWF" },
	},
	HUNTER = {
		{ 13452, "Agility and crit; in MythicSim's top three for every hunter spec.", src = "MYTHICSIM" },
		{ 13444, "MythicSim's top potion for Beast Mastery and weaving Marksmanship.", src = "MYTHICSIM" },
		{ 250943, "MythicSim's top potion for turret Marksmanship.", src = "MYTHICSIM" },
		{ 250072, "Agility food; MythicSim's pick for hunters.", src = "MYTHICSIM" },
	},
	CASTER = {
		{ 13512, "+150 spell damage for 2 hours.", src = "CWF" },
		{ 13454, "+35 spell damage.", src = "CWF" },
		{ 6373, "Fire casters: more fire damage, stacks with Greater Arcane Elixir.", src = "CWF" },
		{ 9264, "Shadow casters: more shadow damage.", src = "CWF" },
		{ 250937, "New in Forever: +47 spell damage for 30 seconds, one a pull.", src = "CWF" },
		{ 13444, "Spares; MythicSim's top potion for warlocks, fire and frost mages and shadow priests.", src = "MYTHICSIM" },
		{ 20750, "Up to 24 spell damage (Brilliant Wizard Oil isn't out yet).", src = "CWF" },
		{ 13933, "MythicSim's food pick for casters.", src = "MYTHICSIM" },
		{ 13935, "+28 spell damage food.", src = "CWF" },
	},
	HEALER = {
		{ 13511, "+2,000 maximum mana for 2 hours.", src = "CWF" },
		{ 250341, "Mana regeneration.", src = "CWF" },
		{ 250333, "+40 healing.", src = "CWF" },
		{ 13444, "One a pull.", src = "CWF" },
		{ 20520, "Mana for some health, on its own cooldown (not the potions').", src = "CWF" },
		{ 20747, "Mana regeneration and healing (Brilliant Mana Oil isn't out yet).", src = "CWF" },
		{ 249870, "+44 healing food.", src = "CWF" },
	},
}

ns.RAID_GUIDES = {
	BD = {
		confidence = "Early reports",
		about = {
			"10 players, 9 bosses; Umbrinoth is a hidden boss after Sonya Darkhallow.",
			"The Natural flasks give their bonus here (and in Hyjal), on top of +30 Stamina.",
			"Enemies' melee damage was lowered by 25% in the 10 Dec hotfix.",
			"No guide maps every boss's damage school yet; the protection potions below come from a single early guide.",
		},
		aboutSources = { "TAVERN_BD", "WIKI_BD", "CWF" },
		extras = {
			{ 13458, "Before the spider and corrupted treant pulls (venom and nature damage).", src = "LFCARRY_BD" },
			{ 13459, "For the demonic jailers' shadow bolts; pairs with a priest's Shadow Protection.", src = "LFCARRY_BD" },
			{ 14530, "Heals 2,000 over 8 seconds between poison phases (First Aid 290).", src = "LFCARRY_BD" },
		},
		sources = { "CWF", "MYTHICSIM", "TAVERN_BD", "WIKI_BD", "LFCARRY_BD", "WOWHEAD" },
	},
	HS = {
		confidence = "Early reports",
		about = {
			"20 players, 13 bosses, weekly lockout, no attunement.",
			"The Natural flasks give their bonus here (and in Barrow Deeps), on top of +30 Stamina.",
			"Bosses were nerfed between 10 and 17 Dec; guides from before 16 Dec are out of date.",
			"Bandalar deals Nature damage: a Wild Slash cone and a Thorns Aura that hits melee attackers.",
			"Guides advise against stockpiling resistance potions until a fight calls for them.",
		},
		aboutSources = { "TAVERN_HS", "LEPRE_HS", "CWF" },
		extras = {
			{ 13458, "Melee and tanks on Bandalar (Nature damage).", src = "LEPRE_HS" },
		},
		sources = { "CWF", "MYTHICSIM", "TAVERN_HS", "LEPRE_HS", "WOWHEAD" },
	},
	ONY = {
		confidence = "Forever guides",
		about = {
			"Onyxia's breath, Deep Breath and the lava are Fire damage.",
			"The Natural flasks don't give their bonus here, only the +30 Stamina; Flask of the Titans is the flask for Onyxia.",
			"Drink a Greater Fire Protection Potion as she takes off: it absorbs fire damage for 2 minutes.",
		},
		aboutSources = { "GAMESGG_ONY", "CWF" },
		extras = {
			{ 13457, "Drink as Onyxia takes off; absorbs fire damage for 2 minutes.", src = "GAMESGG_ONY" },
		},
		sources = { "CWF", "MYTHICSIM", "GAMESGG_ONY", "WOWHEAD" },
	},
}

-- The role a spec plays (for the guide's default role).
function ns.SpecRole(specKey)
	for _, class in ipairs(ns.CLASSES or {}) do
		for _, spec in ipairs(class.specs or {}) do
			if spec.key == specKey then
				return spec.role
			end
		end
	end
end

-- WoWSims' preset for one spec, as guide lines. Natural flasks only where they work.
local NATURAL_RAIDS = { BD = true, HS = true }
function ns.WowSimsGuidePicks(raidKey, specKey)
	local out = {}
	for _, id in ipairs(ns.WOWSIMS and ns.WOWSIMS[specKey] or {}) do
		local def = ns.ITEMS[tostring(id)]
		local natural = def and def.name and def.name:find("^Flask of Natural")
		if def and not (natural and not NATURAL_RAIDS[raidKey]) then
			out[#out + 1] = { id = id, why = def.note or "", src = "WOWSIMS" }
		end
	end
	return out
end

-- A raid's guide lines for one role: { id=, why=, src= }, filtered to that raid.
function ns.GuidePicks(raidKey, role)
	local out = {}
	for _, p in ipairs(ns.GUIDE_ROLE_PICKS[role] or {}) do
		if (not p.only or p.only[raidKey]) and not (p.skip and p.skip[raidKey]) then
			out[#out + 1] = { id = p[1], why = p[2], src = p.src }
		end
	end
	return out
end
