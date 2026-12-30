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
	-- placeholders and unused
	"deprecated", "unused", "%[ph%]", "%[dep%]", "%(dnd%)", "^qa", "^test%f[%A]", " test item",
	"runecarving test", "test food",
}
