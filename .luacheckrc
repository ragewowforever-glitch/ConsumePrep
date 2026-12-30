-- luacheck settings for ConsumePrep (WoW Forever addon, Lua 5.1).
std = "lua51"
max_line_length = false
codes = true

-- the addon's own saved variables and slash command globals
globals = {
	"ConsumePrepDB", "ConsumePrepCharDB", "ConsumePrep_OnAddonCompartmentClick",
	"SLASH_CONSUMEPREP1", "SLASH_CONSUMEPREP2", "SlashCmdList",
}

-- the game's API and frames ConsumePrep reads
read_globals = {
	"date", "time", -- WoW keeps these from the os library
	"ITEM_OPENABLE", "UnitIsUnit", "IsInGuild", "BreakUpLargeNumbers", "GetCritChance", "GetSpellBonusDamage", "GetSpellBonusHealing", "GetSpellCritChance", "UnitArmor", "UnitAttackPower", "UnitHealthMax", "UnitPowerMax", "UnitRangedAttackPower", "UnitStat", "GetRaidRosterInfo", "GetSpellTexture", "UnitPowerType", "ATTACHMENTS_MAX_RECEIVE", "ATTACHMENTS_MAX_SEND", "GetInboxItem", "GetInboxNumItems", "GetRealmName", "GetSendMailItem", "UnitFactionGroup", "UnitIsGroupLeader", "UnitIsGroupAssistant", "DoReadyCheck", "UIErrorsFrame",
	"AuctionHouseFrameDisplayMode", "Auctionator", "CANCEL", "C_AddOns", "C_AuctionHouse", "C_ChatInfo",
	"C_ClassTalents", "C_Container", "C_Item", "C_Secrets", "C_SpecializationInfo", "C_Spell",
	"C_Timer", "C_TooltipInfo", "C_TradeSkillUI", "C_Traits", "C_UnitAuras", "ChatEdit_InsertLink",
	"ChatFontNormal", "ChatFrameUtil", "ChatFrame_OpenChat", "ClearCursor", "ConsumePrepFrame", "CreateFrame",
	"DEFAULT_CHAT_FRAME", "Enum", "GameTooltip", "GameTooltip_Hide", "GetBuildInfo", "GetCursorInfo",
	"GetCursorPosition", "GetInstanceInfo", "GetInventoryItemID", "GetNumGroupMembers", "GetNumSkillLines", "GetNumSubgroupMembers",
	"GetProfessionInfo", "GetProfessions", "GetSkillLineInfo", "GetSpellInfo", "GetTime", "GetWeaponEnchantInfo",
	"ITEM_MIN_SKILL", "ITEM_QUALITY_COLORS", "ITEM_SPELL_TRIGGER_ONUSE", "InCombatLockdown", "IsInGroup", "IsInInstance",
	"IsInRaid", "IsPlayerSpell", "IsShiftKeyDown", "IsSpellKnown", "LE_PARTY_CATEGORY_HOME", "LE_PARTY_CATEGORY_INSTANCE",
	"MenuUtil", "Minimap", "NO", "OKAY", "PanelTemplates_DeselectTab", "PanelTemplates_SelectTab",
	"PanelTemplates_TabResize", "PanelTemplates_UpdateTabs", "PlaySound", "RAID_CLASS_COLORS", "ReloadUI", "SOUNDKIT",
	"Syndicator", "UIParent", "UISpecialFrames", "UnitClass", "UnitExists", "UnitGUID",
	"UnitIsConnected", "UnitIsVisible", "UnitLevel", "UnitName", "YES", "hooksecurefunc",
	"issecretvalue", "strlower", "strtrim", "strupper", "tinsert", "wipe",
}

ignore = {
	"212", -- unused argument (event handlers take fixed arguments)
	"213", -- unused loop variable
}

exclude_files = { "tests/", "tools/", ".luarocks", "ItemDB.lua" }

files["tests/run.lua"] = { std = "+max" }
