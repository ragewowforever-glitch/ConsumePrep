local _, ns = ...

-- What a consumable is made from, for "As materials" in the Send to Auctionator window.
-- makes = items per craft. quest = the item is a quest reward: the materials are what you hand in.
-- Recipes learned from your own profession window replace these (see ns.LearnRecipes).
-- Forever-only items (the Natural flasks, new elixirs) have no built-in recipe yet.
local VIAL, IMBUED = { 8925, 1, "Crystal Vial" }, { 18256, 1, "Imbued Vial" }
local function R(id, mats, extra)
	local r = extra or {}
	r.mats, r.makes = mats, r.makes or 1
	ns.RECIPES[id] = r
end
ns.RECIPES = {}

-- Flasks
R(13510, { { 8846, 30, "Gromsblood" }, { 13423, 10, "Stonescale Oil" }, { 13468, 1, "Black Lotus" } })
R(13512, { { 13463, 30, "Dreamfoil" }, { 13465, 10, "Mountain Silversage" }, { 13468, 1, "Black Lotus" } })
R(13511, { { 13463, 30, "Dreamfoil" }, { 13467, 10, "Icecap" }, { 13468, 1, "Black Lotus" } })
R(13513, { { 13467, 30, "Icecap" }, { 13465, 10, "Mountain Silversage" }, { 13468, 1, "Black Lotus" } })
-- Elixirs
R(13452, { { 13465, 2, "Mountain Silversage" }, { 13466, 2, "Plaguebloom" }, VIAL })
R(13453, { { 8846, 2, "Gromsblood" }, { 13466, 2, "Plaguebloom" }, VIAL })
R(13447, { { 13463, 1, "Dreamfoil" }, { 13466, 2, "Plaguebloom" }, VIAL })
R(13454, { { 13463, 3, "Dreamfoil" }, { 13465, 1, "Mountain Silversage" }, VIAL })
R(13445, { { 13423, 2, "Stonescale Oil" }, { 8838, 1, "Sungrass" }, VIAL })
R(9206, { { 8838, 1, "Sungrass" }, { 8846, 1, "Gromsblood" }, VIAL })
-- Potions
R(13446, { { 13464, 2, "Golden Sansam" }, { 13465, 1, "Mountain Silversage" }, VIAL })
R(13444, { { 13463, 3, "Dreamfoil" }, { 13467, 2, "Icecap" }, VIAL })
R(13442, { { 8846, 3, "Gromsblood" }, VIAL })
R(13457, { { 7068, 1, "Elemental Fire" }, { 8839, 1, "Blindweed" }, VIAL })
R(13458, { { 7067, 1, "Elemental Earth" }, { 8839, 1, "Blindweed" }, VIAL })
R(13456, { { 7070, 1, "Elemental Water" }, { 8839, 1, "Blindweed" }, VIAL })
R(13461, { { 11176, 1, "Dream Dust" }, { 13463, 1, "Dreamfoil" }, VIAL })
-- Weapon enhancements
R(18262, { { 7067, 2, "Elemental Earth" }, { 12365, 3, "Dense Stone" } })
R(12404, { { 12365, 1, "Dense Stone" } })
R(12643, { { 12365, 1, "Dense Stone" }, { 14047, 1, "Runecloth" } })
R(20749, { { 14344, 2, "Large Brilliant Shard" }, { 4625, 3, "Firebloom" }, IMBUED })
R(20748, { { 14344, 2, "Large Brilliant Shard" }, { 8831, 3, "Purple Lotus" }, IMBUED })
-- Food
R(20452, { { 20424, 1, "Sandworm Meat" }, { 3713, 1, "Soothing Spices" } })
R(13928, { { 13755, 1, "Raw Winter Squid" }, { 3713, 1, "Soothing Spices" } })
R(13931, { { 13759, 1, "Raw Nightfin Snapper" }, { 159, 1, "Refreshing Spring Water" } })
R(18254, { { 18255, 1, "Runn Tum Tuber" }, { 3713, 1, "Soothing Spices" } })

-- Blasted Lands buffs: quest rewards from Bloodmage Drazial / Lynnore. The parts drop from
-- Blasted Lands beasts and can be bought; the reward itself is one item per hand-in.
local QUEST = "Blasted Lands quest (Bloodmage Drazial / Lynnore)"
R(8410, { { 8391, 3, "Snickerfang Jowl" }, { 8392, 2, "Blasted Boar Lung" }, { 8393, 1, "Scorpok Pincer" } }, { quest = QUEST })
R(8411, { { 8392, 3, "Blasted Boar Lung" }, { 8393, 2, "Scorpok Pincer" }, { 8394, 1, "Basilisk Brain" } }, { quest = QUEST })
R(8412, { { 8393, 3, "Scorpok Pincer" }, { 8396, 2, "Vulture Gizzard" }, { 8392, 1, "Blasted Boar Lung" } }, { quest = QUEST })
R(8423, { { 8394, 10, "Basilisk Brain" }, { 8396, 2, "Vulture Gizzard" } }, { quest = QUEST })
R(8424, { { 8396, 10, "Vulture Gizzard" }, { 8391, 2, "Snickerfang Jowl" } }, { quest = QUEST })
