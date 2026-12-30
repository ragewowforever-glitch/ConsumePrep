local _, ns = ...

-- Items the game files under Consumable that aren't really consumables: quest hand-ins,
-- containers, keys, learnables (engraving runes, spell notes), pets, toys and placeholders.
-- Lowercase Lua patterns, matched against the English name. Items on a built-in list are
-- never dropped. Shared with tools/build_itemdb.lua, which loads this file.
ns.NOT_CONSUMABLE = {
	-- hand-ins, tokens, containers, keys
	"%f[%a]writ%f[%A]", "mark of honor", "waylaid crate", "key$", "vip pass", "invitation",
	"wrapping paper", "wrapped gift", "treasure map", "map piece", "fragment", "mathystral amulet",
	"manual page", "doll's head", "^empty ", "friendship bracelet", "challenge to urok",
	"skeletal artifact", "severed voodoo claw", "faintly glowing skull", "wolfshead trophy",
	-- learnables
	"^rune of ", "^spell notes:", " epiphany$", "^memory of ", "^prophecy of ", "^grimoire of ",
	"^mysterious .*scroll", "familiar$",
	-- quest tools and hand-ins that have a use effect
	"cinder bracers", "crystal basilisk spine", "glowing wax stick", "gnarled harpoon",
	"nimboya's laden pike", "ogre lightning rod", "orb of corruption", "rod of necromancy",
	"ritual dagger", "spiked collar", "thaddius' lightning bolts", "unlit poor torch",
	"witherbark mallet", "weegli's barrel", "elder's moonstone", "fertile bulb", "thornling seed",
	"sprouted frond", "prototype engine", "attuned dampener", "glade crown", "glade flower",
	"prairie crown", "prairie flower", "monstrous spider fang", "eye of arachnida",
	"immature venom sac", " musk$", "adder pheromone", "portal tuner",
	-- pets, toys, fireworks, tools
	"hallowed wand", "pet bombling", "lil' smoky", "salt shaker", "world enlarger", "snowmaster",
	"harvest reaper", "ornate spyglass", "knucklebone", "mechanical greench", "mechanical yeti",
	"happy fun rock", "heavy leather ball", "bag of marbles", "crate with holes", "critter carrier",
	"pet treats", "crab treats", "fresh holly", "hardpacked snowball", "performer's wand",
	"firework", "rocket cluster", "party grenade",
	-- fishing, books, transmog, joke and leveling items
	"^ensemble: ", "for dummies$", "for beginners$", "fishing", "fish lens", "fish attractor",
	"nightcrawlers", "shiny bauble", "bright baubles", "flesh eating worm", "\"secret\" bait",
	" chum$", "crumbling hearthstone", "moist towelette", "shiny silver coin", "offering coin",
	"pop%-up shrub", "potion of experience", "tradeskill testing", "endless experience",
	"mcweaksauce", "^draught of detect",
	-- permanent upgrades, not consumables
	"^enchant ", "armor kit$", "shield spike$", "^mithril spurs$", "counterweight$",
	"weapon chain$", " scope$", "accurascope", "shield coating$",
	-- placeholders and unused
	"deprecated", "unused", "%[ph%]", "%[dep%]", "%(dnd%)", "^qa", "^test%f[%A]", " test item",
	"runecarving test", "test food",
}

-- Item types (the game's Consumable subclasses) and buff food worth keeping.
ns.SUB_FOOD, ns.SUB_ENHANCEMENT = 5, 6
-- food and drink with no buff that still matters for prep
ns.KEEP_FOOD = {
	["dragonbreath chili"] = true, ["thistle tea"] = true, ["whipper root tuber"] = true,
	["alterac manna biscuit"] = true, ["enriched manna biscuit"] = true,
	["night dragon's breath"] = true,
}

local builtinIDs
-- Not really a consumable: no use effect, plain food or drink with no buff, a permanent
-- upgrade (Item Enhancement), a rune-word scroll, or a name on the list above. Items on a
-- built-in list never count. sub and dur (buff minutes) are optional.
function ns.NotAConsumable(name, spellID, id, sub, dur)
	if not builtinIDs then
		builtinIDs = {}
		for _, def in pairs(ns.ITEMS or {}) do
			if def.id then
				builtinIDs[def.id] = true
			end
		end
	end
	id = tonumber(id)
	if id and builtinIDs[id] then
		return false
	end
	if (tonumber(spellID) or 0) == 0 then
		return true
	end
	if type(name) ~= "string" then
		return false
	end
	if name:match("^Scroll: [%u%s%-']+$") then -- Season of Discovery rune words
		return true
	end
	local lname = name:lower()
	sub = tonumber(sub)
	if sub == ns.SUB_ENHANCEMENT then
		return true
	end
	if sub == ns.SUB_FOOD and (tonumber(dur) or 0) == 0 and not ns.KEEP_FOOD[lname] then
		return true
	end
	for _, p in ipairs(ns.NOT_CONSUMABLE) do
		if lname:find(p) then
			return true
		end
	end
	return false
end
