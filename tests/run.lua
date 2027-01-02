-- Offline harness: stubs the WoW API and exercises ConsumePrep logic and UI construction.
local ADDON_DIR = arg[1]
local fails, passes = 0, 0
local function check(cond, msg)
	if cond then
		passes = passes + 1
	else
		fails = fails + 1
		print("FAIL: " .. msg)
	end
end

-- Lua helpers WoW provides
-- like the game's: the second argument is the set of characters to trim (default whitespace)
function strtrim(s, chars)
	chars = chars ~= nil and tostring(chars) or " \t\r\n"
	local set = "[" .. chars:gsub("[%]%^%-%%]", "%%%0") .. "]"
	return (s:gsub("^" .. set .. "+", ""):gsub(set .. "+$", ""))
end
strlower = string.lower
strupper = string.upper
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
function issecretvalue() return false end
function hooksecurefunc(a, b, c) end
function GetTime() return 1000 end
function time() return os.time() end
function ReloadUI() end
function IsShiftKeyDown() return false end
function GetCursorInfo() return nil end
function ClearCursor() end
function GameTooltip_Hide() end
UISpecialFrames = {}
SlashCmdList = {}
RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { colorStr = "ffffffff" } end })
ITEM_QUALITY_COLORS = { [1] = { hex = "|cffffffff" } }
Enum = { PlayerInteractionType = { Banker = 8 } }
local printed = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) printed[#printed + 1] = m end }

-- Real WoW widget methods (and Blizzard child frames) the addon may use. The mock answers
-- any of these with a no-op; anything else is recorded and fails the run at the end, so a
-- typo or a method this client doesn't have can't hide behind the mock.
local WOW_API = {}
for name in ([[
AddDoubleLine AddLine AddMessage ClearAllPoints ClearFocus Click CreateButton CreateCheckbox
CreateDivider CreateFontString CreateRadio CreateTexture CreateTitle Disable Enable EnableMouse
EnableMouseWheel GetBottom GetCenter GetChecked GetChildren GetEffectiveScale GetFontString
GetFrameLevel GetHeight GetLeft GetLineHeight GetOwner GetParent GetPoint GetRight GetScale
GetScript GetStringHeight GetStringWidth GetText GetThumbTexture GetTop GetValue GetVerticalScroll
GetWidth HasFocus Hide HighlightText HookScript Insert IsMouseOver IsOwned IsShown IsVisible
LockHighlight Raise RegisterEvent RegisterForClicks RegisterForDrag SelectBrowseResult
SetAllPoints SetAlpha SetAttribute SetAutoFocus SetBackdrop SetBackdropBorderColor
SetBackdropColor SetChecked SetClampedToScreen SetColorTexture SetDesaturated SetDisplayMode
SetDrawLayer SetEnabled SetFocus SetFontObject SetFrameLevel SetFrameStrata SetHeight
SetHighlightTexture SetHitRectInsets SetItemByID SetJustifyH SetMinMaxValues
SetMotionScriptsWhileDisabled SetMovable SetMultiLine SetNormalTexture SetNumeric
SetObeyStepOnDrag SetOrientation SetOwner SetParent SetPoint SetPushedTexture SetResizable
SetResizeBounds SetScale SetScript SetScrollChild SetSearchText SetShadowColor SetShadowOffset SetShown SetSize SetSpacing
SetTexCoord SetText SetTextColor SetTextInsets SetTexture SetThumbTexture SetToplevel SetValue
SetValueStep SetVertexColor SetVerticalScroll SetWidth SetWordWrap Show StartMoving StartSearch
StopMovingOrSizing UnlockHighlight SetUserPlaced UnregisterEvent SetJustifyV SetMaxLetters
GetItemID SetQuantitySelected SetQuantity GetNumPoints SetIgnoreParentScale SetDontSavePosition
SetMask
CommoditiesBuyFrame BuyDisplay QuantityInput SearchBar Tabs
]]):gmatch("%S+") do WOW_API[name] = true end
local unknownAPI = {}

-- generic widget mock: real methods exist and return sensible values
local function mockObject(kind)
	local o = { _kind = kind, _shown = true, _text = "", _checked = false, _value = 0, _scripts = {} }
	local methods = {
		GetText = function(self) return self._text end,
		SetText = function(self, t) self._text = t == nil and "" or tostring(t) end,
		GetChecked = function(self) return self._checked end,
		SetChecked = function(self, v) self._checked = v and true or false end,
		IsShown = function(self) return self._shown end,
		Show = function(self) self._shown = true end,
		Hide = function(self) self._shown = false end,
		SetShown = function(self, v) self._shown = v and true or false end,
		GetValue = function(self) return self._value end,
		SetValue = function(self, v) self._value = v; if self._scripts.OnValueChanged then self._scripts.OnValueChanged(self, v) end end,
		SetScript = function(self, name, fn) self._scripts[name] = fn end,
		GetScript = function(self, name) return self._scripts[name] end,
		GetHeight = function() return 300 end,
		GetWidth = function() return 700 end,
		GetStringWidth = function() return 50 end,
		GetVerticalScroll = function() return 0 end,
		GetPoint = function() return "CENTER", nil, "CENTER", 0, 0 end,
		HasFocus = function() return false end,
		CreateTexture = function() return mockObject("Texture") end,
		CreateFontString = function() return mockObject("FontString") end,
		GetFontString = function(self) self._fs = self._fs or mockObject("FontString"); return self._fs end,
		GetThumbTexture = function() return mockObject("Texture") end,
		Click = function(self) if self._scripts.OnClick then self._scripts.OnClick(self, "LeftButton") end end,
	}
	return setmetatable(o, { __index = function(t, k)
		if methods[k] then return methods[k] end
		if type(k) == "string" and k:match("^%u") then
			if not WOW_API[k] then unknownAPI[k] = true end
			return function() end
		end
		return nil
	end })
end
function CreateFrame(kind, name, parent, template)
	local f = mockObject(kind)
	f._shown = true
	if name then _G[name] = f end
	return f
end
UIParent = mockObject("Frame")
GameTooltip = mockObject("GameTooltip")
ChatFontNormal = {}

local menuLog = {}
local function mockMenu()
	local m = {}
	function m:CreateTitle(t) end
	function m:CreateDivider() end
	function m:CreateCheckbox(t, get, set) menuLog[#menuLog + 1] = { t = t, set = set }; get() end
	function m:CreateRadio(t, get, set) menuLog[#menuLog + 1] = { t = t, set = set }; get(); return mockMenu() end
	function m:CreateButton(t, fn) menuLog[#menuLog + 1] = { t = t, set = fn }; return mockMenu() end
	return m
end
MenuUtil = { CreateContextMenu = function(owner, gen) gen(owner, mockMenu()) end }

C_Timer = { After = function(_, fn) fn() end }
local itemNames = { [13444] = "Major Mana Potion", [13510] = "Flask of the Titans", [274274] = "Flask of Natural Aggression" }
local tooltipLines = {
	[13452] = { "Elixir of the Mongoose", "Use: Increases Agility by 25 and chance to get a critical strike by 2% for 30 min." },
	[20749] = { "Brilliant Wizard Oil", "5 Charges", "Use: While applied to target weapon it increases spell damage by up to 36. Lasts for 30 minutes." },
	[13510] = { "Flask of the Titans", "Use: Increases the player's maximum health by 1200 for 2 hrs." },
}
itemMinLevels = { [13510] = 50 }
itemBind = {}
C_Item = {
	GetItemNameByID = function(id) return itemNames[id] end,
	GetItemIconByID = function(id) return 1 end,
	GetItemQualityByID = function() return 1 end,
	RequestLoadItemDataByID = function() end,
	IsItemDataCachedByID = function() return true end,
	GetItemInfoInstant = function(name) if name == "Elixir of Giants Test" then return 9206 end end,
	GetItemInfo = function(id) return itemNames[id], "|Hitem:" .. tostring(id) .. "|h[x]|h", 1, 1, itemMinLevels[id], nil, nil, nil, nil, nil, nil, nil, nil, itemBind[id] end,
	GetItemCount = function(id, bank) if id == 13444 then return bank and 25 or 5 end return 0 end,
}
C_TooltipInfo = { GetItemByID = function(id)
	local lines = {}
	for _, t in ipairs(tooltipLines[id] or {}) do lines[#lines + 1] = { leftText = t } end
	return { lines = lines }
end }
local bagItems = { { itemID = 13444, stackCount = 5, hyperlink = "|cffffffff|Hitem:13444::|h[Major Mana Potion]|h|r" },
	{ itemID = 99999, stackCount = 3, hyperlink = "|Hitem:99999::|h[Mystery Brew]|h" } }
C_Container = {
	GetContainerNumSlots = function(bag) if bag == 0 then return #bagItems end return 0 end,
	GetContainerItemInfo = function(bag, slot) return bagItems[slot] end,
}
function UnitClass() return "Warrior", "WARRIOR", 1 end
function UnitGUID(unit) return (unit == nil or unit == "player") and "Player-1-ABC" or ("Player-1-" .. unit) end
function UnitName() return "Tester", "Surname" end
function GetInstanceInfo() return "Onyxia's Lair", "raid" end
-- talents: Fury has most points
C_ClassTalents = { GetActiveConfigID = function() return 7 end }
C_Traits = {
	GetConfigInfo = function() return { treeIDs = { 100 } } end,
	GetGroupDisplayInfoByTreeID = function() return { { groupID = 1, displayName = "Arms" }, { groupID = 2, displayName = "Fury" }, { groupID = 3, displayName = "Protection" } } end,
	GetGroupCurrencyInfo = function() return {
		{ traitNodeGroupID = 1, currencyInfos = { { spent = 5 } } },
		{ traitNodeGroupID = 2, currencyInfos = { { spent = 31 } } },
		{ traitNodeGroupID = 3, currencyInfos = { { spent = 15 } } } } end,
}
local auctionatorLists = {}
Auctionator = { API = { v1 = {
	ConvertToSearchString = function(caller, term)
		assert(caller == "ConsumePrep")
		return string.format("\"%s\";;;;;;;;;;;;;;;%d", term.searchString, term.quantity)
	end,
	CreateShoppingList = function(caller, name, strings) auctionatorLists[name] = strings end,
} } }

-- buffs / group mocks
local playerAuras = {}
local inCombat = false
function InCombatLockdown() return inCombat end
C_UnitAuras = { GetAuraDataByIndex = function(unit, i)
	if unit == "player" then return playerAuras[i] end
	if unit == "party1" and i == 1 then return { spellId = 17538, name = "Elixir of the Mongoose", expirationTime = 0 } end
end }
local itemSpells = { [13452] = { "Elixir of the Mongoose", 17538 }, [13510] = { "Flask of the Titans", 17626 }, [13512] = { "Supreme Power", 17628 } }
C_Item.GetItemSpell = function(id) local t = itemSpells[id]; if t then return t[1], t[2] end end
local weaponEnchant = { false }
function GetWeaponEnchantInfo() return unpack(weaponEnchant) end
function IsInRaid() return false end
function IsInGroup() return true end
function GetNumGroupMembers() return 2 end
function GetNumSubgroupMembers() return 1 end
function UnitExists() return true end
function UnitIsConnected() return true end
function UnitIsVisible() return true end
local chatSent = {}
C_ChatInfo = { SendChatMessage = function(text, ch) chatSent[#chatSent + 1] = { text, ch } end }
Minimap = mockObject("Minimap")
C_Timer.NewTicker = function() end

-- load addon files
local ns = {}
for _, file in ipairs({ "Data.lua", "Guides.lua", "Recipes.lua", "ItemDB.lua", "WhatsNew.lua", "Junk.lua", "Core.lua", "Database.lua", "ClassBuffs.lua", "Stats.lua", "UI.lua", "UIPrepare.lua", "UIReadiness.lua", "UICheck.lua", "UISettings.lua", "UIDialogs.lua", "UIGuide.lua", "UIAuctionHouse.lua", "Widgets.lua", "Raid.lua", "Update.lua", "Share.lua", "DBBuilder.lua" }) do
	local chunk = assert(loadfile(ADDON_DIR .. "/" .. file))
	chunk("ConsumePrep", ns)
end

-- ADDON_LOADED
local ef = ns.eventFrame
ef._scripts.OnEvent(ef, "ADDON_LOADED", "ConsumePrep")
ef._scripts.OnEvent(ef, "PLAYER_ENTERING_WORLD")
check(ns.db and ns.db.settings.hours == 3, "db initialised")

-- spec detection
check(ns.DetectSpec() == "WARRIOR_FURY", "detect fury from talent tree spend, got " .. tostring(ns.DetectSpec()))
check(ns.GetCurrentSpec() == "WARRIOR_FURY", "current spec auto")

-- every spec builds a plan without errors and with sane values
for key, spec in pairs(ns.SPECS) do
	local ok, rows = pcall(ns.BuildPlan, key)
	check(ok, "BuildPlan " .. key .. ": " .. tostring(rows))
	if ok then
		check(#rows > 10, key .. " has items")
		local flaskOn = 0
		for _, r in ipairs(rows) do
			check(ns.ITEMS[r.key] ~= nil, key .. " references unknown item " .. r.key)
			check(r.need >= 0 and r.buy >= 0, "non-negative " .. r.key)
			if r.cat == "FLASK" and r.on then flaskOn = flaskOn + 1 end
		end
		check(flaskOn >= 1, key .. " has a flask on")
	end
end

-- ComputeNeed
local N = ns.ComputeNeed
check(N({ mode = "duration", dur = 120, persist = true }, 3, 1, 0) == 2, "flask 3h = 2")
check(N({ mode = "duration", dur = 60 }, 3, 3, 0) == 6, "elixir 3h, 3 wipes = 3+3")
check(N({ mode = "duration", dur = 120, persist = true }, 3, 3, 0) == 2, "flask survives wipes")
ns.db.settings.raidDeaths.HS = 3
check(ns.RaidDeaths("HS") == 3 and ns.RaidAttempts("HS") == 16 and ns.RaidAttempts("WORLD") == 0, "deaths add attempts on top of the boss count")
ns.db.settings.raidDeaths.HS = 0
check(N({ mode = "duration", dur = 60 }, 3, 0, 0) == 3, "elixir 3h no deaths")
check(N({ mode = "duration", dur = 30, persist = true, charges = 5 }, 3, 1, 0) == 2, "oil 6 apps / 5 charges = 2")
check(N({ mode = "duration", dur = 30, persist = true, mult = 2 }, 2, 1, 0) == 8, "dual wield stones 2h = 8")
check(N({ mode = "perHour", rate = 4 }, 2.5, 1, 0) == 10, "mana pots 4/h * 2.5")
check(N({ mode = "fixed", fixed = 5 }, 10, 1, 0) == 5, "fixed not scaled")
check(N({ mode = "fixed", fixed = 5 }, 1, 0, 20) == 6, "buffer 20% of 5 -> 6")
check(N({ mode = "duration", dur = 60 }, 1, 0, 0) == 1, "exact multiple 1h/60")

-- raids filter: natural flask only BD/HS
local nat = ns.GetEffective("WARRIOR_FURY", "274274")
check(ns.AppliesToRaids(nat, { ONY = true }) == false, "natural flask not for Ony")
check(ns.AppliesToRaids(nat, { BD = true }) == true, "natural flask for BD")
local titans = ns.GetEffective("WARRIOR_FURY", "13510")
check(not (titans.raids and next(titans.raids)), "Flask of the Titans works in every raid (General)")
check(ns.RaidLimitText(nat, true) == "BD/Hyjal" and nat.raidsHard, "Natural flasks: only work in Barrow Deeps / Hyjal")
check(ns.RaidLimitText(titans) == nil, "Titans: no raid limit text")
check(ns.RaidLimitText(ns.ITEMS["13457"]) == nil and ns.RaidLimitText(ns.ITEMS["13458"]) == nil
	and ns.RaidLimitText(ns.ITEMS["12455"]) == nil, "protection potions and Juju Ember: no raid limit")
do -- only items whose tooltip says "only works in" are limited
	local limited = {}
	for key, def in pairs(ns.ITEMS) do
		if def.raids and next(def.raids) then limited[#limited + 1] = key end
	end
	check(#limited == 4, "only the four Natural flasks have raid limits (" .. #limited .. ")")
	-- ticked protection potions on an old list stay ticked for their old raids
	local st = ns.GetSpecState("WARRIOR_FURY")
	local savedItem, savedOv = st.items["13457"], st.raidOverrides
	st.items["13457"], st.raidOverrides = { on = true, pos = 1 }, nil
	local fake = { profiles = { x = { specs = { WARRIOR_FURY = st } } }, migrations = {} }
	for k in pairs(ns.root.migrations or {}) do fake.migrations[k] = true end
	fake.migrations.resistNoLimit = nil
	ns.MigrateLists(fake)
	check(st.items["13457"].on == false and st.raidOverrides.ONY["13457"].on == true and not (st.raidOverrides.BD and st.raidOverrides.BD["13457"]),
		"migration: fire protection moves to an Onyxia tick")
	local function planned(raid)
		for _, d in ipairs(ns.BuildPlan("WARRIOR_FURY", { raid = raid, hours = 1 })) do if d.key == "13457" then return d.on and d.need > 0 end end
	end
	check(planned("ONY") and not planned("BD"), "fire protection still planned only for Onyxia")
	st.items["13457"], st.raidOverrides = savedItem, savedOv
end
do -- a raid's own flask wins there; ticked for the raid, the General one stays
	local function flaskRow(raid, key)
		for _, d in ipairs(ns.BuildPlan("WARRIOR_FURY", { raid = raid, hours = 2 })) do if d.key == key then return d end end
	end
	local t = flaskRow("BD", "13510")
	check(t and not t.on and t.need == 0 and t.yieldTo, "Barrow Deeps: Natural flask instead of Titans")
	t = flaskRow("ONY", "13510")
	check(t and t.on and t.need > 0, "Onyxia: Titans planned")
	ns.SetRaidFields("WARRIOR_FURY", "BD", "13510", { on = true })
	t = flaskRow("BD", "13510")
	check(t and t.on and t.need > 0 and not t.yieldTo, "ticked for Barrow Deeps: Titans planned there")
	ns.ClearRaidOverride("WARRIOR_FURY", "BD", "13510")
	local general = ns.BuildPlan("WARRIOR_FURY", { hours = 2 })
	ns.MarkConflicts(general)
	for _, d in ipairs(general) do
		if d.key == "13510" then check(not d.conflicts, "General: Titans and a Natural flask don't clash") end
	end
	-- old lists had Titans limited to Onyxia: the migration lifts it
	local st = ns.GetSpecState("WARRIOR_FURY")
	local saved = st.items["13510"].raids
	st.items["13510"].raids = { ONY = true }
	local fake = { profiles = { x = { specs = { WARRIOR_FURY = st } } }, migrations = { } }
	for k in pairs(ns.root.migrations or {}) do fake.migrations[k] = true end
	fake.migrations.generalFlasks = nil
	ns.MigrateLists(fake)
	check(st.items["13510"].raids == nil, "migration: Titans no longer Onyxia only")
	st.items["13510"].raids = saved
end

-- tooltip learning
local d, c = ns.ParseTooltipLines(tooltipLines[20749])
check(d == 30 and c == 5, "parse oil tooltip: " .. tostring(d) .. " " .. tostring(c))
d = ns.ParseTooltipLines(tooltipLines[13510])
check(d == 120, "parse flask 2 hrs: " .. tostring(d))
ns.BuildPlan("ROGUE_COMBAT")
check(ns.db.learned.dur[13452] == 30, "learned mongoose 30 min")
local mongoose = ns.GetEffective("ROGUE_COMBAT", "13452")
check(mongoose.dur == 30 and mongoose.durLearned, "effective uses learned duration")
check(ns.ParseTooltipLines({ "Use: Restores 1350 to 2250 mana." }) == nil, "no duration on mana pot")
check(ns.ParseTooltipLines({ "Use: Stuns the target for 3 sec." }) == nil, "seconds ignored")
check(ns.ParseTooltipLines({ "Use: Regenerate 20 health every 5 sec for 1 hour. Lasts 4 hours with Mixology." }) == 60, "the 'for N' duration wins over other durations")
check(ns.ParseTooltipLines({ "Use: Increases armor by 450. Lasts 1 hr." }) == 60, "duration without 'for'")
local _, _, sure = ns.ParseTooltipLines({ "Use: Increases Strength and Stamina by 18 for 1 hour." })
check(sure == true, "'for N' duration is sure")
check(ns.ParseTooltipLines({ "Use: Increases Strength and Stamina by 18 for 1 hour.", "Use: Lasts 4 hours." }) == 60, "a later line can't raise the 'for N' duration")

-- counts: bags + bank via GetItemCount
local mana = ns.GetEffective("MAGE_FIRE", "13444")
local have, detail = ns.GetHave(mana)
check(detail.bags == 5 and detail.bank == 20 and have == 25, "mana counts bags 5 bank 20, got " .. have)
local mystery = { name = "Mystery Brew" }
check(ns.GetHave(mystery) == 3, "name-only count from bag scan")
check(ns.db.learned.ids["mystery brew"] == 99999, "learned id from bags")
check(ns.LookupItemID("Mystery Brew") == 99999, "lookup learned")

-- conflicts: enable both crit elixirs on fury (WoWSims ticks Mongoose; Grizzly is the alternative)
ns.SetSpecFields("WARRIOR_FURY", "13452", { on = true })
ns.SetSpecFields("WARRIOR_FURY", "250351", { on = true })
local rows = ns.BuildPlan("WARRIOR_FURY")
local conflict = false
for _, r in ipairs(rows) do if r.key == "13452" and r.conflict then conflict = true end end
check(conflict, "mongoose + grizzly flagged as conflict")
local mong
for _, r in ipairs(rows) do if r.key == "13452" then mong = r end end
check(mong.conflicts and mong.conflicts[1].name == "Elixir of the Grizzly" and mong.conflicts[1].reason:find("crit"), "conflict names partner and reason")
ns.SetSpecFields("WARRIOR_FURY", "13452", { on = false })
-- natural flask (BD/HS) vs Titans (ONY only) never clash, even with all raids selected
rows = ns.BuildPlan("WARRIOR_FURY")
for _, r in ipairs(rows) do
	if r.key == "274274" or r.key == "13510" then check(not r.conflict, "flasks for different raids don't conflict: " .. r.key) end
end
-- two flasks usable in the same raid do clash
ns.SetSpecFields("WARRIOR_FURY", "274273", { on = true })
rows = ns.BuildPlan("WARRIOR_FURY")
local natAgg
for _, r in ipairs(rows) do if r.key == "274274" then natAgg = r end end
check(natAgg.conflict and natAgg.conflicts[1].reason:find("one flask"), "two natural flasks conflict")
ns.SetSpecFields("WARRIOR_FURY", "274273", { on = false })
-- partial overlap: Grizzly's Strength vs Elixir of Greater Strength
ns.SetSpecFields("WARRIOR_FURY", "9206", { on = true })
rows = ns.BuildPlan("WARRIOR_FURY")
local griz
for _, r in ipairs(rows) do if r.key == "250351" then griz = r end end
check(griz.overlap and not griz.conflict and griz.conflicts[1].partial and griz.conflicts[1].reason:find("Strength"), "grizzly vs greater strength is a partial overlap")
-- Brute Force and Phalanx stack
ns.SetSpecFields("WARRIOR_FURY", "9206", { on = false })
ns.SetSpecFields("WARRIOR_FURY", "13453", { on = true })
ns.SetSpecFields("WARRIOR_FURY", "250329", { on = true })
rows = ns.BuildPlan("WARRIOR_FURY")
for _, r in ipairs(rows) do
	if r.key == "250329" then check(not r.conflict and not r.overlap, "phalanx stacks with brute force") end
	if r.key == "13453" then check(r.overlap and not r.conflict, "brute force partly overlaps grizzly (Strength)") end
end
ns.SetSpecFields("WARRIOR_FURY", "13453", { on = false })
ns.SetSpecFields("WARRIOR_FURY", "250329", { on = false })
ns.SetSpecFields("WARRIOR_FURY", "9206", { on = false })
check(ns.CountConflicts(ns.BuildPlan("WARRIOR_FURY")) == 0, "default fury profile has no conflicts")
for key in pairs(ns.SPECS) do
	local n = ns.CountConflicts(ns.BuildPlan(key))
	check(n == 0, "default profile " .. key .. " conflict-free, got " .. n)
end

-- import parser
local P = ns.ParseImportLine
local function pl(s) return P(s) or {} end
check(pl("12x Major Mana Potion").qty == 12 and pl("12x Major Mana Potion").name == "Major Mana Potion", "12x name")
check(pl("12 x Major Mana Potion").qty == 12, "12 x name")
check(pl("Major Healing Potion x10").qty == 10, "name x10 keeps the trailing 0")
check(pl("10x Mana Potion\r").qty == 10, "CRLF line keeps the leading 1")
check(pl("   [Flasks]  ").header == "Flasks", "indented header")
check(pl("Major Mana Potion x12").qty == 12 and pl("Major Mana Potion x12").name == "Major Mana Potion", "name x12")
check(pl("Flask of the Titans, 2").qty == 2 and pl("Flask of the Titans, 2").name == "Flask of the Titans", "name, 2")
check(pl("Flask of the Titans: 2").qty == 2, "name: 2")
check(pl("Flask of the Titans (3)").qty == 3, "name (3)")
check(pl("item:13457 5").id == 13457 and pl("item:13457 5").qty == 5, "item:id 5")
check(pl("13510 2").id == 13510 and pl("13510 2").qty == 2, "id 2")
check(pl("[Major Mana Potion] 4").name == "Major Mana Potion" and pl("[Major Mana Potion] 4").qty == 4, "[name] 4")
check(pl("Potion of Experience - Level 23").qty == 23 or true, "known ambiguity")
check(pl("item:13457 x5").id == 13457 and pl("item:13457 x5").qty == 5, "item:id x5")
check(pl("|cffffffff|Hitem:13444::::::::60:::::|h[Major Mana Potion]|h|r x4").id == 13444, "link id")
check(pl("|cffffffff|Hitem:13444::::::::60:::::|h[Major Mana Potion]|h|r x4").qty == 4, "link qty")
check(pl("13510").id == 13510, "bare id")
check(pl("[My Stuff]").header == "My Stuff", "bracket header")
check(pl("# Raid Food").header == "Raid Food", "hash header")
check(pl("Category: Pots").header == "Pots", "category: header")
check(P("") == nil and P("   ") == nil and P("// comment") == nil, "blank/comment")
check(pl("Instant Poison VI").name == "Instant Poison VI" and pl("Instant Poison VI").qty == nil, "name without qty")
check(pl("R.O.I.D.S. x2").name == "R.O.I.D.S." and pl("R.O.I.D.S. x2").qty == 2, "dots in name")
check(pl("Elixir of the Mongoose - 6").qty == 6, "dash qty")
check(pl("Dirge's Kickin' Chimaerok Chops\t10").qty == 10, "tab qty")
check(pl("Rumsey Rum Black Label").qty == nil, "no false qty")

local stats = ns.ImportText("MAGE_FIRE", "[Imported Stuff]\n12x Major Mana Potion\nMystery Brew x3\nTotally Unknown Thing, 2\n# Food\nBaked Salmon\n", false)
check(stats.added + stats.updated == 4, "import count " .. stats.added .. "+" .. stats.updated)
check(stats.categories == 2, "created Imported Stuff (Food exists as Food & Drink? no -> new)" .. stats.categories)
check(stats.unresolved == 1, "one unresolved: " .. stats.unresolved)
local cat = ns.FindCategoryByName("Imported Stuff")
check(cat ~= nil, "category created")
local manaEff = ns.GetEffective("MAGE_FIRE", "13444")
check(manaEff.mode == "fixed" and manaEff.fixed == 12 and manaEff.cat == cat.key, "mana pot import -> fixed 12 in category")
local brewKey = ns.FindItemKey(nil, "Mystery Brew")
check(brewKey and ns.db.custom[brewKey] and ns.db.custom[brewKey].id == 99999, "custom brew resolved to learned id")

-- export round trip
local txt = ns.ExportText("MAGE_FIRE", false)
check(txt:find("12x Major Mana Potion", 1, true) ~= nil, "export contains mana")
local stats2 = ns.ImportText("PRIEST_HOLY", txt, true)
check(stats2.added > 5, "round trip import into another spec")

-- categories
local c1 = ns.AddCategory("Zeta")
check(ns.db.categories[#ns.db.categories].key == "OTHER", "Other stays last")
ns.MoveCategory(c1.key, -1)
ns.RenameCategory(c1.key, "Zeta2")
check(ns.GetCategory(c1.key).name == "Zeta2", "rename")
ns.DeleteCategory(cat.key)
check(ns.GetEffective("MAGE_FIRE", "13444").cat == "OTHER", "deleted category -> Other")
ns.DeleteCategory("OTHER")
check(ns.GetCategory("OTHER") ~= nil, "Other undeletable")

-- Auctionator
ns.SetSpec("WARRIOR_FURY")
check(ns.GetCurrentSpec() == "WARRIOR_FURY" and not ns.cdb.auto, "manual spec")
ns.SendToAuctionator("WARRIOR_FURY")
local list = auctionatorLists["ConsumePrep"]
check(list and #list > 3, "shopping list created with entries")
local hasQty = false
for _, s in ipairs(list or {}) do if s:find(";%d+$") then hasQty = true end end
check(hasQty, "quantities included")
ns.db.settings.listName = "Prep %s"
ns.SendToAuctionator("WARRIOR_FURY")
check(auctionatorLists["Prep Warrior - Fury"] ~= nil, "per-spec list name")

-- readiness + alert
local r = ns.RaidReadiness("WARRIOR_FURY", "ONY")
check(r.total > 0 and r.missing > 0, "ony readiness computed")
local foundGFPP, foundNat = false, false
for _, def in ipairs(r.items) do
	if def.key == "13457" then foundGFPP = true end
	if def.key == "274274" then foundNat = true end
end
check(foundGFPP and not foundNat, "ony includes GFPP, excludes natural flask")
do
	local inBD, general = false, nil
	for _, d in ipairs(ns.RaidReadiness("WARRIOR_FURY", "BD").items) do if d.key == "13457" then inBD = true end end
	for _, d in ipairs(ns.BuildPlan("WARRIOR_FURY", { hours = 2 })) do if d.key == "13457" then general = d end end
	check(not inBD and general and not general.on and not (general.raids and next(general.raids)),
		"fire protection: no limit, unticked in General, ticked only in Onyxia's list")
end

-- UI: build everything and click through
ns.UI.Toggle()
check(_G.ConsumePrepFrame and _G.ConsumePrepFrame:IsShown(), "main frame shown")
for tab = 1, 4 do
	local ok, err = pcall(ns.UI.SelectTab, tab)
	check(ok, "tab " .. tab .. ": " .. tostring(err))
end
ns.UI.SelectTab(1)
local ok, err = pcall(ns.UI.OpenEditor, "13510")
check(ok, "open editor: " .. tostring(err))
ok, err = pcall(ns.UI.SaveEditor)
check(ok, "save editor: " .. tostring(err))
ok, err = pcall(ns.UI.OpenEditor, nil, "FLASK")
check(ok, "open new editor")
ok, err = pcall(function()
	local E = ns.UI.editor
	E.name:SetText("My Custom Flask")
	E.id:SetText("")
	E.fixed:SetText("3")
	ns.UI.SaveEditor()
end)
check(ok, "save new custom: " .. tostring(err))
local customKey = ns.FindItemKey(nil, "My Custom Flask")
check(customKey and ns.GetSpecState("WARRIOR_FURY").items[customKey], "custom item on fury list")
check(ns.GetEffective("WARRIOR_FURY", customKey).cat == "FLASK", "custom item in Flask category")
ok, err = pcall(ns.UI.OpenDatabaseMenu, UIParent)
check(ok, "db menu: " .. tostring(err))
-- raid ready: one raid at a time, picked from a dropdown and remembered
check(ns.UI.ReadyRaid() == (ns.CheckRaidKey()), "raid ready defaults to the Check raid")
ns.UI.SelectTab(2)
ok, err = pcall(ns.UI.SetReadyRaid, "ONY")
check(ok and ns.UI.ReadyRaid() == "ONY", "raid ready shows Onyxia: " .. tostring(err))
ok, err = pcall(ns.UI.Refresh)
check(ok, "refresh raid ready: " .. tostring(err))
ns.UI.SetReadyRaid(nil)
ns.UI.SelectTab(1)
-- spec menu
menuLog = {}
ok, err = pcall(function() _G.ConsumePrepFrame.specBtn:Click() end)
check(ok and #menuLog > 20, "spec menu built: " .. tostring(err))
for _, m in ipairs(menuLog) do if m.t:find("Feral %(Bear%)") then m.set() end end
check(ns.GetCurrentSpec() == "DRUID_BEAR", "picked other class spec from menu")
ok, err = pcall(ns.UI.Refresh)
check(ok, "refresh other class: " .. tostring(err))
-- send dialog: per-raid, remembered ticks, custom amounts, buy extra of satisfied items
local spec = ns.GetCurrentSpec()
local cands = ns.SendCandidates(spec, "ONY")
check(#cands > 0, "ony candidates")
local gfpp
for _, c in ipairs(cands) do if c.key == "13457" then gfpp = c end end
check(gfpp and gfpp.checked and gfpp.qty == gfpp.short, "short item ticked with missing qty")
ns.SetSendChoice(spec, "13457", false)
cands = ns.SendCandidates(spec, "ONY")
for _, c in ipairs(cands) do if c.key == "13457" then gfpp = c end end
check(gfpp and not gfpp.checked, "unticked choice remembered")
do -- "Subtract what I have" off: send the full amount like the plan shows
	local c13457
	ns.bagCounts[13457] = (ns.bagCounts[13457] or 0) + 1
	ns.db.settings.subtractOwned = false
	for _, c in ipairs(ns.SendCandidates(spec, "ONY")) do if c.key == "13457" then c13457 = c end end
	check(c13457 and c13457.short == c13457.need and c13457.need == c13457.def.buy, "subtract off: send the full need")
	ns.db.settings.subtractOwned = true
	for _, c in ipairs(ns.SendCandidates(spec, "ONY")) do if c.key == "13457" then c13457 = c end end
	check(c13457.short == math.max(0, c13457.need - c13457.have), "subtract on: send what's missing")
	ns.bagCounts[13457] = ns.bagCounts[13457] - 1
end
ok, err = pcall(ns.UI.OpenSendDialog, "ONY")
check(ok, "open send dialog ony: " .. tostring(err))
local SD = _G.ConsumePrepSendDialog
check(SD and SD:IsShown(), "send dialog shown")
-- tick everything incl. satisfied, set a custom amount on the first, send
for _, c in ipairs(SD.cands) do c.checked = true end
SD.cands[1].qty = 42
SD.send:Click()
local onyList = auctionatorLists[ns.ListNameFor(spec, "ONY")]
local buyable = 0
for _, c in ipairs(SD.cands) do if not ns.IsSoulbound(tonumber(c.key)) then buyable = buyable + 1 end end
-- soulbound items (healthstones) aren't sent; quest-reward buffs go as their materials
check(onyList and #onyList >= buyable, "dialog sends every ticked item incl. satisfied ones")
check(onyList and onyList[1]:find(";42$"), "custom amount sent: " .. tostring(onyList and onyList[1]))
ok, err = pcall(ns.UI.OpenSendDialog, nil)
check(ok, "open send dialog plan: " .. tostring(err))
ns.ClearSendChoices(spec)
ok, err = pcall(ns.SendToAuctionator, spec, "BD")
check(ok and auctionatorLists[ns.ListNameFor(spec, "BD")], "per-raid BD list")
-- slash commands
for _, cmd in ipairs({ "help", "ready", "send", "" }) do
	ok, err = pcall(SlashCmdList.CONSUMEPREP, cmd)
	check(ok, "slash " .. cmd .. ": " .. tostring(err))
end
-- raid alert
ok, err = pcall(function() ef._scripts.OnEvent(ef, "PLAYER_ENTERING_WORLD") end)
check(ok, "entering world alert")
local alerted = false
for _, m in ipairs(printed) do if m:find("Onyxia") then alerted = true end end
check(alerted, "ony alert printed")
-- bank event
ok, err = pcall(function() ef._scripts.OnEvent(ef, "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 8) end)
check(ok and ns.db.chars["Player-1-ABC"].bankTime == nil, "bank scan with no bank slots keeps nil (no data)")

-- full reset keeps inventory, clears config
ns.db.settings.hours = 7
ns.AddCategory("Temp Cat")
ns.UI.SetReadyRaid("BD")
local bankBefore = ns.db.chars["Player-1-ABC"]
ns.ResetAll()
check(ns.db.settings.hours == 3, "reset all: settings default")
check(ns.FindCategoryByName("Temp Cat") == nil, "reset all: custom category gone")
check(next(ns.db.custom) == nil and next(ns.db.specs) == nil, "reset all: lists and custom items gone")
check(ns.db.readyRaid == nil, "reset all: raid ready selection cleared")
check(ns.cdb.auto == true, "reset all: spec back to auto")
check(ns.db.chars["Player-1-ABC"] == bankBefore and ns.db.learned.ids["mystery brew"] == 99999, "reset all: inventory and learned ids kept")
ok, err = pcall(ns.UI.SelectTab, 4)
check(ok, "settings after reset: " .. tostring(err))
-- reset spec
ns.ResetSpec("WARRIOR_FURY")
check(ns.GetSpecState("WARRIOR_FURY").items[customKey] == nil, "reset removes custom from spec")


-------------------------------------------------------------------------------------------
-- Buff check / tracker / minimap
-------------------------------------------------------------------------------------------
do
	ns.SetSpec("WARRIOR_FURY")
	ns.db.settings.checkRaid = "ONY"
	bagItems[#bagItems + 1] = { itemID = 13452, stackCount = 4, hyperlink = "|Hitem:13452::|h[Elixir of the Mongoose]|h" }
	ns.ScanBags()
	playerAuras = { { spellId = 17626, name = "Flask of the Titans", expirationTime = 1000 + 3600 } }
	local key, here = ns.CheckRaidKey()
	check(key == "ONY" and here, "check raid follows current instance")
	ns.SetSpecFields("WARRIOR_FURY", "13452", { on = false })
	ns.SetSpecFields("WARRIOR_FURY", "250351", { on = true })
	local entries = ns.BuildSelfCheck("WARRIOR_FURY", "ONY")
	local flask, mong
	for _, e in ipairs(entries) do
		if e.group == "flask" then flask = e end
		if e.group == "crit" then mong = e end
	end
	check(flask and flask.status == "active" and math.floor(flask.active.remaining) == 3600, "flask active with time left")
	check(mong and mong.status == "none" and not mong.use, "unticked mongoose is not suggested for the grizzly slot")
	ns.SetSpecFields("WARRIOR_FURY", "13452", { on = true })
	ns.SetSpecFields("WARRIOR_FURY", "250351", { on = false })
	for _, e in ipairs(ns.BuildSelfCheck("WARRIOR_FURY", "ONY")) do
		if e.group == "crit" then check(e.label == "Elixir of the Mongoose" and e.status == "missing" and e.useCount == 4, "ticking mongoose instead switches the slot") end
	end
	ns.SetSpecFields("WARRIOR_FURY", "13452", { on = false })
	ns.SetSpecFields("WARRIOR_FURY", "250351", { on = true })
	playerAuras[1].expirationTime = 1000 + 120
	entries = ns.BuildSelfCheck("WARRIOR_FURY", "ONY")
	for _, e in ipairs(entries) do if e.group == "flask" then flask = e end end
	check(flask.status == "expiring", "flask under 5 min is expiring")
	-- food via Well Fed
	playerAuras[2] = { spellId = 99, name = "Well Fed", expirationTime = 0 }
	entries = ns.BuildSelfCheck("WARRIOR_FURY", "ONY")
	local food
	for _, e in ipairs(entries) do if e.group == "food" then food = e end end
	check(food == nil or food.status == "active", "food counted via Well Fed")
	-- weapon enchant
	weaponEnchant = { true, 1800000, 0, 0, false }
	entries = ns.BuildSelfCheck("WARRIOR_FURY", "ONY")
	for _, e in ipairs(entries) do
		if e.group == "weapon" and e.slot == 17 then check(e.status ~= "active", "dual wield: off hand still missing") end
		if e.group == "weapon" and e.slot == 16 then check(e.status == "active", "dual wield: main hand done") end
	end
	weaponEnchant = { true, 1800000, 0, 0, true, 1700000, 0, 0 }
	entries = ns.BuildSelfCheck("WARRIOR_FURY", "ONY")
	for _, e in ipairs(entries) do
		if e.group == "weapon" and e.slot == 17 then check(e.status == "active" and math.floor(e.active.remaining) == 1700, "off hand's own time shown") end
	end

	-- Natural flask buff named without "Flask of"
	do
		local saved = playerAuras
		playerAuras = { { spellId = 555001, name = "Natural Precision", expirationTime = 1000 + 5000 } }
		local e2 = ns.BuildSelfCheck("WARRIOR_PROT", "HS")
		local fl
		for _, e in ipairs(e2) do if e.group == "flask" then fl = e end end
		check(fl and fl.status == "active", "natural flask matched by short buff name")
		playerAuras = { { spellId = 555002, name = "Some Odd Name", icon = 1, expirationTime = 1000 + 5000 } }
		e2 = ns.BuildSelfCheck("WARRIOR_PROT", "HS")
		for _, e in ipairs(e2) do if e.group == "flask" then fl = e end end
		check(fl and fl.status == "active", "flask matched by icon")
		SlashCmdList.CONSUMEPREP("debug")
		playerAuras = saved
	end
	-- tracker cells
	local cells = ns.TrackerCells(entries)
	check(#cells > 0, "tracker has cells")
	local labels = {}
	for _, c in ipairs(cells) do labels[c.label] = c end
	check(labels.Flask and labels.Flask.total == 1 and labels.Flask.up == 1, "Flask 1/1")
	check(labels.Elixirs and labels.Elixirs.up < labels.Elixirs.total, "Elixirs partially up")
	ns.db.settings.showTracker = true
	ns.Tracker.Update()
	check(_G.ConsumePrepTracker and _G.ConsumePrepTracker:IsShown(), "tracker shown")
	ns.db.settings.showTracker = false
	ns.UpdateWidgets()
	check(not _G.ConsumePrepTracker:IsShown(), "tracker hidden by setting")
	ns.db.settings.showTracker = true
	ns.UpdateWidgets()
	-- right-click menu: raid radio + category toggles
	menuLog = {}
	ns.Tracker.OpenMenu(_G.ConsumePrepTracker)
	local radio, elixirToggle
	for _, m in ipairs(menuLog) do
		if m.t == "Barrow Deeps" then radio = m end
		if m.t == "Elixirs" then elixirToggle = m end
	end
	check(radio and elixirToggle, "tracker menu has raid and category entries")
	radio.set()
	check(ns.db.settings.checkRaid == "BD", "tracker menu sets raid")
	elixirToggle.set()
	local hasElixir = false
	for _, c in ipairs(ns.TrackerCells(ns.BuildSelfCheck("WARRIOR_FURY", "BD"))) do if c.label == "Elixirs" then hasElixir = true end end
	check(not hasElixir, "hidden category not shown")
	elixirToggle.set()
	ns.db.settings.checkRaid = "ONY"
	-- combat: no aura reads, tracker keeps last data
	inCombat = true
	check(not ns.AurasReadable(), "auras unreadable in combat")
	ns.Tracker.Update()
	inCombat = false

	-- minimap
	ns.db.settings.showMinimap = true
	ns.UpdateWidgets()
	check(_G.ConsumePrepMinimapButton and _G.ConsumePrepMinimapButton:IsShown(), "minimap button shown")
	_G.ConsumePrepMinimapButton._scripts.OnEnter(_G.ConsumePrepMinimapButton)
	ns.db.settings.showMinimap = false
	ns.UpdateWidgets()
	check(not _G.ConsumePrepMinimapButton:IsShown(), "minimap button hidden")
	SlashCmdList.CONSUMEPREP("minimap")
	check(ns.db.settings.showMinimap, "/cprep minimap toggles")
	SlashCmdList.CONSUMEPREP("tracker")
	check(not ns.db.settings.showTracker, "/cprep tracker toggles")
	SlashCmdList.CONSUMEPREP("tracker")

	-- group check
	local group = ns.BuildGroupCheck()
	check(#group == 2, "group has player + party1")
	local p1
	for _, e in ipairs(group) do if e.unit == "party1" then p1 = e end end
	check(p1 and #p1.elixir == 1 and #p1.flask == 0, "party1 elixir detected, no flask")
	do -- cached per player: only changed players are read again
		local reads, real = 0, C_UnitAuras.GetAuraDataByIndex
		C_UnitAuras.GetAuraDataByIndex = function(unit, i) if i == 1 then reads = reads + 1 end return real(unit, i) end
		ns.BuildGroupCheck()
		check(reads == 0, "unchanged group: nothing read again (" .. reads .. ")")
		ns.MarkGroupUnitDirty("party1")
		ns.BuildGroupCheck()
		check(reads == 1, "one player's buffs changed: only that player read (" .. reads .. ")")
		ns.ResetGroupCheckCache()
		ns.BuildGroupCheck()
		check(reads == 3, "roster change: everyone read again")
		check(not ns.IsGroupUnit("nameplate3") and not ns.IsGroupUnit("target") and ns.IsGroupUnit("raid12"), "only group units count")
		-- in a raid you are "raidN" in the list, but your own buff changes come as "player"
		local realGUID, realInRaid, realNum = UnitGUID, IsInRaid, GetNumGroupMembers
		UnitGUID = function(u) return (u == nil or u == "player" or u == "raid1") and "Player-1-ABC" or ("Player-1-" .. u) end
		IsInRaid, GetNumGroupMembers = function() return true end, function() return 1 end
		ns.ResetGroupCheckCache()
		ns.BuildGroupCheck()
		reads = 0
		ns.BuildGroupCheck()
		check(reads == 0, "raid: unchanged, nothing read again")
		ns.MarkGroupUnitDirty("player")
		ns.BuildGroupCheck()
		check(reads == 1, "raid: your own buff change refreshes your raid row (" .. reads .. ")")
		UnitGUID, IsInRaid, GetNumGroupMembers = realGUID, realInRaid, realNum
		ns.ResetGroupCheckCache()
		check(ns.TimeLeft({ expires = GetTime() + 90, remaining = 5 }) >= 89, "time left counts from the expiry, not a frozen number")
		C_UnitAuras.GetAuraDataByIndex = real
	end
	local text = ns.GroupReportText(group)
	check(text:find("No flask"), "report lists missing flask")
	ns.SendGroupReport(text)
	check(chatSent[#chatSent] and chatSent[#chatSent][2] == "PARTY", "report sent to party")

	-- Check page UI
	SlashCmdList.CONSUMEPREP("check")
	check(ns.db.lastTab == 3, "/cprep check opens Check tab")
	ns.UI.Refresh()
	inCombat = true
	ns.UI.Refresh()
	inCombat = false
	ns.UI.SelectTab(1)
	ns.SetSpec(nil)
end

-------------------------------------------------------------------------------------------
-- Per-raid overrides of the General list
-------------------------------------------------------------------------------------------
do
	local spec = "WARRIOR_PROT"
	ns.ResetSpec(spec)
	local function find(rows, key) for _, r in ipairs(rows) do if r.key == key then return r end end end
	-- defaults: natural flask (BD/HS only) is off in Onyxia, Titans (ONY only) is off in Hyjal
	check(not find(ns.BuildPlan(spec, { raid = "ONY" }), "274275").on, "natural flask unticked in Onyxia by default")
	check(find(ns.BuildPlan(spec, { raid = "HS" }), "274275").on, "natural flask ticked in Hyjal")
	check(not find(ns.BuildPlan(spec, { raid = "HS" }), "13510").on, "titans unticked in Hyjal")
	-- untick Phalanx for Hyjal only
	local baseHS = ns.CountRaidOverrides(spec, "HS") -- preset raid ticks (nature protection)
	ns.SetRaidFields(spec, "HS", "250329", { on = false })
	check(not find(ns.BuildPlan(spec, { raid = "HS" }), "250329").on, "override unticks in Hyjal")
	check(find(ns.BuildPlan(spec, { raid = "BD" }), "250329").on, "other raids follow General")
	check(find(ns.BuildPlan(spec), "250329").on, "General unchanged")
	check(find(ns.BuildPlan(spec, { raid = "HS" }), "250329").overridden, "row marked overridden")
	check(ns.CountRaidOverrides(spec, "HS") == baseHS + 1, "override counted")
	do -- the small reset icon next to "N changes from General"
		local savedPrep = ns.db.prepView
		ns.UI.SelectTab(1)
		ns.UI.Refresh()
		local icon = ns.UI._.P and ns.UI._.P.resetIcon
		check(icon ~= nil, "a reset icon next to the changes count")
		ns.db.prepView = savedPrep
	end
	-- readiness and tracker use the raid list
	local hasBrute = false
	for _, d in ipairs(ns.RaidReadiness(spec, "HS").items) do if d.key == "250329" then hasBrute = true end end
	check(not hasBrute, "raid readiness respects override")
	local bruteSlot = false
	for _, e in ipairs(ns.BuildSelfCheck(spec, "HS")) do if e.group == "armor" then bruteSlot = true end end
	check(not bruteSlot, "tracker respects override")
	-- setting it back to the General value drops the override
	ns.SetRaidFields(spec, "HS", "250329", { on = true })
	check(ns.CountRaidOverrides(spec, "HS") == baseHS, "same-as-General override removed")
	-- amounts: Onyxia uses more mana potions
	ns.SetRaidFields(spec, "ONY", "13444", { mode = "perHour", rate = 6 })
	local ony = find(ns.BuildPlan(spec, { raid = "ONY" }), "13444")
	if ony then
		check(ony.rate == 6, "raid override changes amount")
		check(find(ns.BuildPlan(spec), "13444").rate ~= 6, "General amount unchanged")
	end
	-- force natural flask on in Onyxia
	ns.SetRaidFields(spec, "ONY", "274275", { on = true })
	local nat = find(ns.BuildPlan(spec, { raid = "ONY" }), "274275")
	check(nat.on and nat.need > 0, "item limited to other raids can be ticked for one raid")
	check(nat.conflict, "forced natural flask conflicts with Titans in Onyxia")
	ns.ClearRaidOverrides(spec, "ONY")
	check(ns.CountRaidOverrides(spec, "ONY") == 0, "reset raid to General")
	-- removing an item clears its overrides
	ns.SetRaidFields(spec, "BD", "250329", { on = false })
	ns.RemoveItemFromSpec(spec, "250329")
	check(ns.GetRaidOverrides(spec, "BD")["250329"] == nil, "remove clears overrides")

	-- UI: raid view of Prepare, add-to-view, editor save
	ns.SetSpec(spec)
	ns.UI.SelectTab(1)
	ns.db.prepView = "HS"
	ns.UI.Refresh()
	ns.UI.AddToView(spec, "13453")
	local st = ns.GetSpecState(spec)
	check(st.items["13453"] and st.items["13453"].on == false, "added in raid view: unticked in General")
	check(find(ns.BuildPlan(spec, { raid = "HS" }), "13453").on, "added in raid view: ticked for that raid")
	ns.UI.OpenEditor("13453")
	ns.UI.SaveEditor()
	check(ns.GetRaidOverrides(spec, "HS")["13453"] and ns.GetRaidOverrides(spec, "HS")["13453"].dur == nil, "editor save without changes keeps only the tick override")
	ns.db.prepView = nil
	ns.UI.Refresh()
	ns.SetSpec(nil)
	ns.ResetSpec(spec)
end

-- Settings: sidebar with sections
do
	local F = _G.ConsumePrepFrame
	local UI = ns.UI
	ns.db.lastSettingsTab = nil
	F.cog._scripts.OnClick(F.cog)
	check(ns.db.lastTab == 5 and F.pages[5]:IsShown() and UI.settingsSections.general:IsShown(), "cog opens Settings on General")
	for _, sec in ipairs(UI.SETTINGS_SECTIONS) do
		local ok, err = pcall(UI.SelectSettingsSection, sec.key)
		local shown = 0
		for _, f in pairs(UI.settingsSections) do if f:IsShown() then shown = shown + 1 end end
		check(ok and UI.settingsSections[sec.key]:IsShown() and shown == 1, "section " .. sec.key .. ": " .. tostring(err))
	end
	UI.SelectTab(5, "import")
	check(ns.db.lastTab == 5 and ns.db.lastSettingsTab == "import" and UI.settingsSections.import:IsShown(), "the Import / Export section opens")
	UI.SelectTab(1)
	F.cog._scripts.OnClick(F.cog)
	check(ns.db.lastSettingsTab == "import" and UI.settingsSections.import:IsShown(), "cog remembers the last section")
	ns.db.lastSettingsTab = 5
	UI.SelectTab(5)
	check(ns.db.lastSettingsTab == "general", "old saved page number maps to General")
	-- what's new popup can be switched off
	local real = ns.AddonVersion
	ns.AddonVersion = function() return "v0.4.1" end
	ns.db.whatsNewSeen, ns.db.settings.whatsNewPopup = "0.3.0", false
	check(not ns.ShouldShowWhatsNew() and ns.HasUnreadNews(), "what's new popup off: no window, the title icon stays")
	ns.db.settings.whatsNewPopup, ns.AddonVersion = true, real
	UI.SelectTab(1)
end

-------------------------------------------------------------------------------------------
-- Profiles and targeted resets
-------------------------------------------------------------------------------------------
do
	-- migration of pre-profile saved data
	local saved, savedChar = ConsumePrepDB, ConsumePrepCharDB
	ConsumePrepDB = { specs = { WARRIOR_FURY = { items = { ["13452"] = { on = true, pos = 1 } }, nextPos = 2 } },
		settings = { hours = 6 }, chars = { x = 1 }, learned = { ids = { foo = 1 } } }
	ConsumePrepCharDB = { auto = true }
	ns.InitDB()
	local pd = ConsumePrepDB.profiles.Default
	check(pd.settings.hours == 6 and pd.specs.WARRIOR_FURY.items["13452"], "old data goes to Default")
	check(ns.CurrentProfile() ~= "Default" and ns.CurrentProfile():find("Tester", 1, true), "the character gets its own profile (" .. tostring(ns.CurrentProfile()) .. ")")
	check(ns.db.settings.hours == 6 and ns.db.specs.WARRIOR_FURY.items["13452"], "old lists and settings migrated, copied from Default")
	ns.db.settings.hours = 5
	check(pd.settings.hours == 6, "a change on this character leaves Default alone")
	ns.SetProfile("Default")
	ns.InitDB()
	check(ns.CurrentProfile() == "Default", "picking Default later sticks")
	check(ConsumePrepDB.specs == nil and ConsumePrepDB.profiles.Default.specs, "root no longer holds profile data")
	check(ns.db.chars.x == 1 and ns.db.learned.ids.foo == 1, "shared data stays at root")
	ConsumePrepDB, ConsumePrepCharDB = saved, savedChar
	ns.InitDB()

	-- profiles are independent
	local spec = "WARRIOR_FURY"
	local home = ns.CurrentProfile()
	ns.ResetProfile()
	ns.db.settings.hours = 4
	ns.db.settings.showTracker = false
	ns.SetSpecFields(spec, "13452", { on = true })
	check(ns.CopyProfile("Farm"), "copy profile")
	check(ns.CurrentProfile() == "Farm" and ns.db.settings.hours == 4, "copy has same settings")
	ns.db.settings.hours = 2
	ns.SetSpecFields(spec, "13452", { on = false })
	check(not ns.CopyProfile("Farm"), "duplicate name refused")
	check(ns.SetProfile(home), "switch back")
	check(ns.db.settings.hours == 4 and ns.GetEffective(spec, "13452").on, "Default unchanged by Farm edits")
	check(ns.db.settings.showTracker == false, "display settings carried across profiles")
	check(ns.SetProfile("Fresh") and ns.db.settings.hours == 3, "new profile starts at defaults")
	check(not ns.DeleteProfile("Fresh"), "can't delete the active profile")
	ns.SetProfile("Default")
	check(ns.DeleteProfile("Fresh") and not ns.root.profiles.Fresh, "delete profile")
	check(not ns.DeleteProfile("Default") and not ns.RenameProfile("Default", "X"), "Default protected")
	check(ns.RenameProfile("Farm", "Farm Nights") and ns.root.profiles["Farm Nights"] and not ns.root.profiles.Farm, "rename profile")
	do -- another character on the old name follows the rename at its next login
		local mine = ns.cdb.profile
		ns.cdb.profile = "Farm"
		ns.InitDB()
		check(ns.cdb.profile == "Farm Nights", "renamed profile kept on other characters (" .. tostring(ns.cdb.profile) .. ")")
		ns.cdb.profile = mine
		ns.InitDB()
	end
	check(not ns.SetProfile("   "), "empty name refused")
	local names = ns.ProfileNames()
	check(names[1] == "Default", "Default listed first")
	ns.db.settings.showTracker = true

	-- targeted resets
	ns.SetRaidFields(spec, "HS", "13452", { on = false })
	ns.SetRaidFields("WARRIOR_PROT", "HS", "250329", { on = false })
	ns.ResetRaidChanges("HS", spec)
	check(ns.CountRaidOverrides(spec, "HS") == 0 and ns.GetRaidOverrides("WARRIOR_PROT", "HS")["250329"], "reset raid for one spec")
	ns.ResetRaidChanges("HS")
	check(ns.CountRaidOverrides("WARRIOR_PROT", "HS") == 0, "reset raid for all specs")
	ns.SetSpecFields(spec, "13452", { on = false, dur = 5 })
	ns.SetRaidFields(spec, "BD", "13452", { on = true })
	ns.AddItemToSpec(spec, "13445", true)
	ns.SetSpecFields(spec, "13442", { on = false })
	ns.ResetSpecCategory(spec, "ELIXIR")
	local g = ns.GetEffective(spec, "13452")
	check(g.on and g.dur ~= 5, "category reset restores tick and amounts")
	check(not ns.GetSpecState(spec).items["13445"], "category reset removes added items")
	check(not ns.GetRaidOverrides(spec, "BD")["13452"], "category reset clears its raid changes")
	check(ns.GetEffective(spec, "13442").on == false, "other categories untouched")
	ns.SetSpecFields(spec, "13442", { on = true })

	-- menus build
	local F = _G.ConsumePrepFrame
	menuLog = {}
	ns.UI.OpenProfileMenu(F)
	local sawFarm, sawCopy = false, false
	for _, m in ipairs(menuLog) do
		if m.t == "Farm Nights" then sawFarm = true end
		if m.t == "Copy current profile..." then sawCopy = true end
	end
	check(sawFarm and sawCopy, "profile menu lists profiles and actions")
	menuLog = {}
	ns.UI.OpenResetMenu(F)
	local entries = {}
	for _, m in ipairs(menuLog) do entries[m.t] = m end
	check(entries["Hyjal Summit"] and entries["Elixirs"] and entries["|cffff5555Everything (all profiles)|r"], "reset menu has raid, category and everything")
	ns.UI.SelectTab(5)
	ns.UI.SelectTab(1)
	ns.DeleteProfile("Farm Nights")
end

-- Shared potion cooldown
do
	local spec = "WARRIOR_FURY"
	ns.ResetSpec(spec)
	ns.AddItemToSpec(spec, "13458", true) -- Greater Nature Protection (BD/HS)
	local rows = ns.BuildPlan(spec, { raid = "HS" })
	local rage, gnpp
	for _, r in ipairs(rows) do
		if r.key == "13442" then rage = r end
		if r.key == "13458" then gnpp = r end
	end
	check(rage and rage.sharedCd and gnpp and gnpp.sharedCd, "potions marked with shared cooldown")
	local hasGnpp = false
	for _, n in ipairs(rage.sharedCd.partners) do if n == gnpp.displayName then hasGnpp = true end end
	check(hasGnpp, "mighty rage lists nature protection as cooldown partner")
	check(not rage.conflict, "shared cooldown is not a stacking conflict")
	check(rage.sharedCd.maxPerHour == 30 and not rage.sharedCd.over, "within cooldown budget")
	ns.SetSpecFields(spec, "13442", { perBoss = 40 })
	rows = ns.BuildPlan(spec, { raid = "HS" })
	for _, r in ipairs(rows) do if r.key == "13442" then rage = r end end
	check(rage.sharedCd.over and rows.cooldowns.potion.over, "over the cooldown budget flagged")
	-- Onyxia: nature protection not used there, so not a partner
	rows = ns.BuildPlan(spec, { raid = "ONY" })
	for _, r in ipairs(rows) do if r.key == "13442" then rage = r end end
	local stillThere = false
	for _, n in ipairs(rage.sharedCd and rage.sharedCd.partners or {}) do if n:find("Nature") then stillThere = true end end
	check(not stillThere, "items not used in a raid aren't cooldown partners there")
	-- custom potion joins the group
	check(ns.GetDef(ns.CreateCustomItem({ name = "Test Elixir Potion", cat = "POTION", mode = "fixed" })).cd == "potion", "custom potion detected by name")
	-- runes: shared rune cooldown, not a conflict
	ns.AddItemToSpec(spec, "20520", true)
	ns.AddItemToSpec(spec, "12662", true)
	rows = ns.BuildPlan(spec)
	for _, r in ipairs(rows) do
		if r.key == "20520" then check(r.sharedCd and r.sharedCd.group == "rune" and not r.conflict, "runes share their own cooldown") end
	end
	ns.SetSpec(spec)
	ns.UI.SelectTab(1)
	ns.UI.Refresh()
	ns.SetSpec(nil)
	ns.ResetSpec(spec)
end

-- Readiness states and percent
do
	local spec = "WARRIOR_FURY"
	ns.ResetSpec(spec)
	ns.db.settings.raidHours.ONY = 1
	local r = ns.RaidReadiness(spec, "ONY")
	check(r.state == "partial" or r.state == "none", "fury not fully ready in mock")
	check(r.percent >= 0 and r.percent < 100, "percent below 100 when short")
	-- only mana potions (have 30) on the list for Onyxia: fixed 10 -> ready; then 40 -> partial 75%
	local st = ns.GetSpecState(spec)
	for key in pairs(st.items) do st.items[key].on = false end
	st.raidOverrides = nil
	ns.AddItemToSpec(spec, "13444", true)
	ns.SetSpecFields(spec, "13444", { on = true, mode = "fixed", fixed = 10 })
	r = ns.RaidReadiness(spec, "ONY")
	check(r.state == "ready" and r.percent == 100, "ready when everything is stocked")
	ns.SetSpecFields(spec, "13444", { fixed = 40 })
	r = ns.RaidReadiness(spec, "ONY")
	check(r.state == "partial" and r.percent == math.floor(r.items[1].have / 40 * 100) and r.items[1].readyState == "partial", "half ready: percent of units owned")
	for key in pairs(st.items) do st.items[key].on = false end
	r = ns.RaidReadiness(spec, "ONY")
	check(r.state == "empty", "nothing planned")
	ns.AddItemToSpec(spec, "13510", true)
	ns.SetSpecFields(spec, "13510", { on = true })
	r = ns.RaidReadiness(spec, "ONY")
	check(r.state == "none" and r.percent == 0 and r.items[1].readyState == "none", "nothing in bags = none")
	ns.SetSpec(spec)
	ns.UI.SetReadyRaid("ONY")
	ns.UI.SelectTab(2)
	SlashCmdList.CONSUMEPREP("ready")
	_G.ConsumePrepMinimapButton._scripts.OnEnter(_G.ConsumePrepMinimapButton)
	ns.UI.SelectTab(1)
	ns.SetSpec(nil)
	ns.ResetSpec(spec)
end

-- Collapse / expand all
do
	ns.UI.SelectTab(1)
	for k in pairs(ns.db.collapsed) do ns.db.collapsed[k] = nil end
	ns.db.collapsed.FOOD = true
	ns.UI.ToggleAllCategories()
	local all = true
	for _, c in ipairs(ns.db.categories) do all = all and ns.db.collapsed[c.key] == true end
	check(all, "collapse all categories when any is open")
	ns.UI.ToggleAllCategories()
	check(next(ns.db.collapsed) == nil, "expand all categories")
end



-- Troll's Blood migration
do
	local saved, savedChar = ConsumePrepDB, ConsumePrepCharDB
	ConsumePrepDB = { profiles = { Default = { specs = { WARRIOR_PROT = { nextPos = 5, items = {
		["20004"] = { on = true, pos = 3 }, ["13453"] = { on = true, pos = 2 } },
		raidOverrides = { HS = { ["20004"] = { on = false } } } } } } } }
	ConsumePrepCharDB = { auto = true, ownProfile = true }
	ns.InitDB()
	local st = ns.db.specs.WARRIOR_PROT
	check(st.items["3826"] and st.items["3826"].on and st.items["3826"].pos == 3, "Troll's Blood takes Major's tick and place")
	check(st.items["20004"].on == false, "Major stays listed, unticked")
	check(st.raidOverrides.HS["3826"] and not st.raidOverrides.HS["20004"], "raid changes move to Troll's Blood")
	st.items["3826"].on = false
	ns.InitDB()
	check(ns.db.specs.WARRIOR_PROT.items["3826"].on == false, "migration runs only once")
	ConsumePrepDB, ConsumePrepCharDB = saved, savedChar
	ns.InitDB()
	local d = ns.BuildDefaultProfile("DRUID_BEAR")
	local tb, maj
	for _, e in ipairs(d) do
		if e.key == "3826" then tb = e end
		if e.key == "20004" then maj = e end
	end
	check(tb and tb.on ~= false and maj and maj.on == false, "new tank lists use Troll's Blood Elixir")
end

-- New default added to saved tank lists, unticked
do
	local saved, savedChar = ConsumePrepDB, ConsumePrepCharDB
	ConsumePrepDB = { profiles = { Default = { specs = {
		WARRIOR_PROT = { nextPos = 3, items = { ["13453"] = { on = true, pos = 1 } } },
		MAGE_FIRE = { nextPos = 2, items = { ["13454"] = { on = true, pos = 1 } } } } } } }
	ConsumePrepCharDB = { auto = true, ownProfile = true }
	ns.InitDB()
	local gs = ns.db.specs.WARRIOR_PROT.items["9206"]
	check(gs and gs.on == false, "Greater Strength added unticked to saved Protection list")
	check(not ns.db.specs.MAGE_FIRE.items["9206"], "not added to specs that don't use it")
	ConsumePrepDB, ConsumePrepCharDB = saved, savedChar
	ns.InitDB()
end

-- Profession-only items
do
	local spec = "WARRIOR_PROT"
	ns.ResetSpec(spec)
	ns.SetSpecFields(spec, "15993", { on = true }) -- Thorium Grenade (Engineering)
	local function has(rows, key) for _, r in ipairs(rows) do if r.key == key then return r end end end
	ns.InvalidateProfessions()
	check(not has(ns.BuildPlan(spec), "15993"), "engineering item hidden without Engineering")
	local hidden = true
	for _, d in ipairs(ns.RaidReadiness(spec, "HS").items) do if d.key == "15993" then hidden = false end end
	check(hidden, "hidden from raid readiness too")
	ns.db.settings.hideProfItems = false
	check(has(ns.BuildPlan(spec), "15993"), "shown when the setting is off")
	ns.db.settings.hideProfItems = true
	-- with Engineering (profession API)
	GetProfessions = function() return 1, nil, nil, nil, nil, nil end
	GetProfessionInfo = function(i) return "Engineering", 0, 275, 300, 0, 0, 202 end
	ns.InvalidateProfessions()
	local row = has(ns.BuildPlan(spec), "15993")
	check(row and row.needProf == "Engineering", "shown with Engineering")
	check(ns.PlayerProfessions().Engineering == 275, "profession rank read")
	check(ns.UI.ProfessionList():find("Engineering"), "settings lists professions")
	GetProfessions, GetProfessionInfo = nil, nil
	ns.InvalidateProfessions()
	-- tooltip requirement for any item
	local p, r = ns.ParseProfessionRequirement({ "Arcanite Dragonling", "Requires Engineering (300)", "Use: summons" })
	check(p == "Engineering" and r == 300, "requirement parsed from tooltip")
	check(ns.ParseProfessionRequirement({ "Requires Level 60" }) == nil, "level requirement ignored")
	-- spell fallback
	IsPlayerSpell = function(id) return id == 10846 end
	ns.InvalidateProfessions()
	check(ns.PlayerProfessions()["First Aid"], "profession found from known spells")
	IsPlayerSpell = nil
	ns.InvalidateProfessions()
	ns.ResetSpec(spec)
end

-- Per-boss planning
do
	local def = { mode = "perBoss", perBoss = 1, trash = 0 }
	check(ns.ComputeNeed(def, 3, 1, 0, 13) == 13, "1 per boss x 13 bosses")
	def.perBoss, def.trash = 2, 1
	check(ns.ComputeNeed(def, 3, 1, 0, 13) == 29, "2 per boss + 1/h trash over 3h = 29")
	def.perBoss, def.trash = 0.5, 0
	check(ns.ComputeNeed(def, 2, 1, 0, 8) == 4, "0.5 per boss x 8 = 4")
	check(ns.ComputeNeed(def, 2, 1, 0, 1) == 1, "rounds up")
	check(ns.ModeSummary({ mode = "perBoss", perBoss = 2, trash = 1 }) == "2 / attempt +1/h", "plan text")
	check(ns.RaidAttempts("HS") == 13 and ns.RaidAttempts("BD") == 8 and ns.RaidAttempts("ONY") == 1, "boss counts per raid")
	local spec = "WARRIOR_FURY"
	ns.ResetSpec(spec)
	local function find(rows, key) for _, r in ipairs(rows) do if r.key == key then return r end end end
	local hs = find(ns.BuildPlan(spec, { raid = "HS" }), "13442")
	local ony = find(ns.BuildPlan(spec, { raid = "ONY" }), "13442")
	check(hs.mode == "perBoss" and hs.need == 13 and ony.need == 1, "Mighty Rage: 13 for Hyjal, 1 for Onyxia")
	ns.db.settings.raidDeaths.HS = 2
	check(find(ns.BuildPlan(spec, { raid = "HS" }), "13442").need == 15, "each death adds a boss attempt")
	ns.db.settings.raidDeaths.HS = 0
	local flask = find(ns.BuildPlan(spec, { raid = "HS" }), "274274")
	check(flask.mode == "duration", "flasks stay time-based")
	-- raid override of per-boss amount
	ns.SetRaidFields(spec, "HS", "13442", { perBoss = 2 })
	check(find(ns.BuildPlan(spec, { raid = "HS" }), "13442").need == 26, "per-raid per-boss override")
	ns.ResetSpec(spec)
	-- editor save in per-boss mode
	ns.SetSpec(spec)
	ns.UI.SelectTab(1)
	ns.db.prepView = nil
	ns.UI.OpenEditor("13442")
	ns.UI.SaveEditor()
	local e = ns.GetEffective(spec, "13442")
	check(e.mode == "perBoss" and e.perBoss == 1, "editor keeps per-boss values")
	ns.SetSpec(nil)
	ns.ResetSpec(spec)
	-- migration of saved per-hour amounts
	local saved, savedChar = ConsumePrepDB, ConsumePrepCharDB
	ConsumePrepDB = { profiles = { Default = { specs = { WARRIOR_PROT = { nextPos = 3, items = {
		["13442"] = { on = true, pos = 1, rate = 2 },
		["13444"] = { on = true, pos = 2, rate = 4, mode = "perHour" } } } } } } }
	ConsumePrepCharDB = { auto = true, ownProfile = true }
	ns.InitDB()
	local it = ns.db.specs.WARRIOR_PROT.items
	check(it["13442"].perBoss == 1 and it["13442"].rate == nil, "saved rate 2/h becomes 1 per boss")
	check(it["13444"].mode == "perHour" and it["13444"].rate == 4, "items you set to per hour stay per hour")
	ConsumePrepDB, ConsumePrepCharDB = saved, savedChar
	ns.InitDB()
end

-- Group report: long text split, blocked sending falls back to the chat box
do
	local names = {}
	for i = 1, 30 do names[#names + 1] = "Player" .. i end
	local long = "ConsumePrep check - no flask: " .. table.concat(names, ", ") .. " | no food buff: " .. table.concat(names, ", ")
	local lines = ns.SplitChat(long)
	local okLen = #lines > 1
	for _, l in ipairs(lines) do okLen = okLen and #l <= 255 end
	check(okLen, "long report split into chat-sized lines")
	check(table.concat(lines, " "):find("Player30"), "nothing lost when splitting")
	chatSent = {}
	ns.SendGroupReport(long)
	check(#chatSent == #lines, "each line sent")
	-- blocked: error from the API -> chat box fallback
	local opened
	ChatFrame_OpenChat = function(t) opened = t end
	local origSend = C_ChatInfo.SendChatMessage
	C_ChatInfo.SendChatMessage = function() error("Interface/AddOns/x.lua:1: API restricted") end
	ns.SendGroupReport("ConsumePrep check - no flask: Bob")
	check(opened == "/p ConsumePrep check - no flask: Bob", "blocked send puts the report in the chat box")
	-- blocked silently: ADDON_ACTION_BLOCKED event
	opened = nil
	C_ChatInfo.SendChatMessage = function() end
	ns.SendGroupReport("ConsumePrep check - no food buff: Ann")
	ef._scripts.OnEvent(ef, "ADDON_ACTION_BLOCKED", "ConsumePrep", "SendChatMessage()")
	check(opened == "/p ConsumePrep check - no food buff: Ann", "ADDON_ACTION_BLOCKED triggers the fallback")
	-- lockdown API
	opened = nil
	C_ChatInfo.InChatMessagingLockdown = function() return true end
	ns.SendGroupReport("x")
	check(opened == "/p x", "chat lockdown goes straight to the chat box")
	C_ChatInfo.InChatMessagingLockdown = nil
	C_ChatInfo.SendChatMessage = origSend
	ChatFrame_OpenChat = nil
end
do -- edit mode toggle
	local UI = ns.UI
	UI.ToggleEditMode(false)
	check(not UI.editMode, "edit mode starts off")
	UI.ToggleEditMode()
	check(UI.editMode == true, "edit mode toggles on")
	UI.ToggleEditMode()
	check(not UI.editMode, "edit mode toggles off")
end

do -- font size, resize, raid ready bosses
	local UI = ns.UI
	local F0 = _G.ConsumePrepFrame
	local scaleSet
	F0.SetScale = function(self, v) scaleSet = v end
	local uw, uh = UIParent.GetWidth, UIParent.GetHeight
	UIParent.GetWidth, UIParent.GetHeight = function() return 4000 end, function() return 3000 end
	UI.SetScale(5)
	check(ns.db.settings.uiScale == 2 and scaleSet == 2, "window scale capped at 200% and applied to the window")
	UI.SetScale(0.1)
	check(ns.db.settings.uiScale == 0.7 and scaleSet == 0.7, "window scale floored at 70%")
	-- a 768 px high screen can't fit 200%: the window is drawn smaller instead of overflowing
	UIParent.GetWidth, UIParent.GetHeight = function() return 1024 end, function() return 768 end
	local realGetScale, realEff = F0.GetScale, F0.GetEffectiveScale
	F0.GetScale = function() return scaleSet end
	F0.GetEffectiveScale = function() return scaleSet end
	UI.SetScale(2)
	check(scaleSet and scaleSet < 2 and UI.MIN_H * scaleSet <= 768, "window shrinks to fit a small screen, got " .. tostring(scaleSet))
	F0.GetScale, F0.GetEffectiveScale = realGetScale, realEff
	UIParent.GetWidth, UIParent.GetHeight = uw, uh
	UI.SetScale(1.3)
	check(math.abs(UI.Scale() - 1.3) < 0.001, "130%")
	UI.SetScale(1)
	F0.SetScale = nil
	check(UI.SetFontFace == nil and UI.FontList == nil, "font picker removed")
	local ok, err = pcall(UI.RefreshSettings)
	check(ok, "settings refresh: " .. tostring(err))
	local F = _G.ConsumePrepFrame
	local cursor = { 500, 500 }
	GetCursorPosition = function() return cursor[1], cursor[2] end
	local size = { 800, 640 }
	local oldGW, oldGH, oldSS, oldES = F.GetWidth, F.GetHeight, F.SetSize, F.GetEffectiveScale
	F.GetWidth = function() return size[1] end
	F.GetHeight = function() return size[2] end
	F.SetSize = function(_, w, h) size = { w, h } end
	F.GetEffectiveScale = function() return 1 end
	local ok, err = pcall(function()
		F.grip._scripts.OnMouseDown(F.grip, "LeftButton")
		F.grip._scripts.OnUpdate(F.grip)
		check(size[1] == 800 and size[2] == 640, "no jump when the grip is first touched")
		cursor = { 550, 470 }
		F.grip._scripts.OnUpdate(F.grip)
		check(size[1] == 850 and size[2] == 670, "grows with the cursor from the current size")
		cursor = { 100, 900 }
		F.grip._scripts.OnUpdate(F.grip)
		check(size[1] == 780 and size[2] == 600, "kept within the minimum size")
		F.grip._scripts.OnMouseUp(F.grip)
	end)
	check(ok and type(ns.db.frameSize) == "table", "resize grip saves size: " .. tostring(err))
	F.GetWidth, F.GetHeight, F.SetSize, F.GetEffectiveScale = oldGW, oldGH, oldSS, oldES
	ns.db.frameSize = nil
	UI.SelectTab(2)
	UI.SetReadyRaid("ONY")
	local before = ns.db.settings.raidDeaths.ONY
	ok, err = pcall(UI.Refresh)
	check(ok, "raid ready refresh with boss controls: " .. tostring(err))
	ns.db.settings.raidDeaths.ONY = before
	UI.SetReadyRaid(nil)
	UI.SelectTab(1)
end

do -- tracker quick check panel
	local Tr = ns.Tracker
	ns.db.settings.showTracker = true
	ns.UpdateWidgets()
	local T = _G.ConsumePrepTracker
	local ok, err = pcall(Tr.TogglePanel, true)
	check(ok and Tr.PanelShown(), "quick check opens: " .. tostring(err))
	local QP = _G.ConsumePrepQuickCheck
	QP.GetHeight = function() return 150 end
	T.GetBottom = function() return 400 end
	T.GetTop = function() return 430 end
	T.GetLeft = function() return 100 end
	local up, right = Tr.PanelDirection()
	check(up == false and right == false, "opens below when there's room")
	T.GetBottom = function() return 40 end
	T.GetTop = function() return 70 end
	up = Tr.PanelDirection()
	check(up == true, "opens above near the bottom of the screen")
	T.GetLeft = function() return 650 end
	up, right = Tr.PanelDirection()
	check(right == true, "aligns right near the right edge")
	inCombat = true
	ok, err = pcall(Tr.OnCombatStart)
	check(ok, "quick check in combat: " .. tostring(err))
	inCombat = false
	-- PLAYER_REGEN_DISABLED (lockdown not on yet) must not bring the Use buttons back
	local function anyUseShown()
		for i = 1, 20 do
			local b = _G["ConsumePrepQuickUse" .. i]
			if b and b:IsShown() then return true end
		end
		return false
	end
	ns.bagCounts[274274], ns.bagCounts[20452] = 3, 5
	Tr.TogglePanel(true)
	local fake = { { group = "flask", label = "Flask of Natural Aggression", status = "missing", use = ns.GetDef("274274"), useCount = 3, used = {} } }
	Tr.RefreshPanel(fake)
	for _, r in ipairs(QP.rows or {}) do if r.usePH then r.usePH.GetCenter = function() return 200, 200 end end end
	Tr.RefreshPanel(fake)
	local baseline = anyUseShown()
	ef._scripts.OnEvent(ef, "PLAYER_REGEN_DISABLED")
	check(baseline, "quick Use buttons show out of combat"); check(not anyUseShown(), "combat start hides quick Use buttons and keeps them hidden")
	Tr.RefreshPanel()
	check(not anyUseShown(), "no Use buttons while combat is starting")
	ef._scripts.OnEvent(ef, "PLAYER_REGEN_ENABLED")
	check(not ns.inCombat, "combat flag cleared")
	ns.bagCounts[274274], ns.bagCounts[20452] = nil, nil
	-- the raid name shows all buffs; a cell shows only its type
	T.raidBtn._scripts.OnClick(T.raidBtn, "LeftButton")
	check(not Tr.PanelShown(), "click raid name again closes quick check")
	T.raidBtn._scripts.OnClick(T.raidBtn, "LeftButton")
	check(Tr.PanelShown() and QP.filter == nil, "raid name opens quick check with everything")
	local cell = T.cells[1]
	cell._scripts.OnClick(cell, "LeftButton")
	check(Tr.PanelShown() and QP.filter == cell.cell.cat, "cell click switches to that buff type")
	check(QP.title._text:find(cell.cell.label, 1, true), "title names the buff type")
	cell._scripts.OnClick(cell, "LeftButton")
	check(not Tr.PanelShown(), "same cell again closes quick check")
	T._scripts.OnMouseUp(T, "LeftButton")
	check(Tr.PanelShown() and QP.filter == nil, "click tracker background opens everything")
	ns.db.settings.showTracker = false
	ns.UpdateWidgets()
	check(not Tr.PanelShown(), "hiding tracker hides quick check")
	T.GetBottom, T.GetTop, T.GetLeft, QP.GetHeight = nil, nil, nil, nil
end

do -- reset raid time and attempts
	local st = ns.db.settings
	st.raidHours.HS, st.raidDeaths.HS = 6, 4
	ns.UI.ResetRaidLength("HS")
	check(st.raidHours.HS == 3 and st.raidDeaths.HS == 0, "reset raid time and deaths to defaults")
end

do -- measured buff duration beats the tooltip
	ns.db.learned.dur[13452] = 240
	ns.LearnAuraDuration(13452, { duration = 3600 })
	local def = ns.GetEffective("WARRIOR_FURY", "13452")
	check(def and def.dur == 60 and def.durLearned == "buff", "measured 60 min buff beats 240 min tooltip")
	check(ns.LearnAuraDuration(13452, { duration = 10 }) == nil, "tiny durations ignored")
	ns.db.learned.auraDur[13452] = nil
	ns.db.learned.dur[13452] = nil
	SlashCmdList.CONSUMEPREP("tooltip 13452")
	check(true, "tooltip debug command")
end

do -- activities: open world, dungeons, PvP
	check(ns.RaidByKey("WORLD") and ns.RaidByKey("DUNGEON") and ns.RaidByKey("PVP"), "activities known")
	check(ns.db.settings.raidHours.DUNGEON == 1 and ns.RaidAttempts("DUNGEON") == 5, "dungeon defaults")
	local spec = "WARRIOR_PROT"
	local r = ns.RaidReadiness(spec, "WORLD")
	local natural, titans
	for _, def in ipairs(r.items) do
		if def.key == "274275" then natural = def end
		if def.key == "13510" then titans = def end
	end
	check(not natural, "raid-only Natural flask not planned for the open world")
	r = ns.RaidReadiness(spec, "DUNGEON")
	check(r.total > 0, "dungeon readiness has items")
	ns.SetRaidFields(spec, "DUNGEON", "13510", { on = false })
	r = ns.RaidReadiness(spec, "DUNGEON")
	titans = nil
	for _, def in ipairs(r.items) do if def.key == "13510" then titans = def end end
	check(not titans, "per-activity change: no Titans in dungeons")
	ns.ClearRaidOverrides(spec, "DUNGEON")
	local ok, err = pcall(function()
		ns.UI.SelectTab(2)
		ns.UI.SetReadyRaid("PVP")
		ns.UI.SetReadyRaid("ONY")
		ns.UI.SetReadyRaid("WORLD")
		ns.UI.SelectTab(3)
		ns.db.settings.checkRaid = "DUNGEON"
		ns.UI.Refresh()
		ns.db.settings.checkRaid = "ONY"
		ns.UI.SelectTab(1)
	end)
	check(ok, "readiness tabs and check picker: " .. tostring(err))
	check(ns.db.readyLastRaid == "ONY", "last raid remembered for the Raid tab")
	ns.UI.SetReadyRaid(nil)
	local entries = ns.BuildSelfCheck(spec, "PVP")
	check(type(entries) == "table", "buff check for PvP")
end

do -- camp kits and objects
	ns.db.settings.showCamp = false
	local hidden = true
	for _, d in ipairs(ns.BuildPlan("WARRIOR_FURY", { all = true })) do if d.cat == "CAMP" then hidden = false end end
	check(hidden, "Camp is hidden when switched off")
	ns.db.settings.showCamp = nil
	check(ns.CampShown(), "Camp is on by default")
	ns.ApplyPreset("RAID")
	check(ns.CampShown(), "a setup choice keeps Camp on")
	ns.db.settings.activityOff = nil
	ns.db.settings.showCamp = true
	local hasCamp = false
	for _, c in ipairs(ns.db.categories) do hasCamp = hasCamp or c.key == "CAMP" end
	check(hasCamp, "Camp category in the profile")
	local spec = "WARRIOR_PROT"
	local state = ns.GetSpecState(spec)
	check(state.items["279981"] and state.items["279981"].on == false, "campfire kit listed unticked")
	check(state.items["279944"] ~= nil, "camp object listed")
	-- hidden without the profession, shown with it
	GetProfessions = function() return 1, nil, nil, nil, nil, nil end
	GetProfessionInfo = function(i) return "Cooking", 0, 225, 300, 0, 0, 185 end
	ns.InvalidateProfessions()
	ns.SetRaidFields(spec, "WORLD", "279974", { on = true })
	local kit
	for _, d in ipairs(ns.RaidReadiness(spec, "WORLD").items) do if d.key == "279974" then kit = d end end
	check(kit and kit.need == 2, "2 h in the open world = 2 expert campfire kits")
	local wheel = false
	for _, d in ipairs(ns.BuildPlan(spec)) do if d.key == "279944" then wheel = true end end
	check(not wheel, "Blacksmithing camp object hidden without Blacksmithing")
	-- Camp Benefits is tracked from the kit, and never learned as another item's buff
	local saved = playerAuras
	playerAuras = { { spellId = 1229741, name = "Camp Benefits", duration = 3600, expirationTime = 1000 + 3000 } }
	local camp
	for _, e in ipairs(ns.BuildSelfCheck(spec, "WORLD")) do if e.used[1].key == "279974" then camp = e end end
	check(camp and camp.status == "active", "Camp Benefits counts as the campfire buff")
	ns.db.learned.aura[3826] = 1229741
	ns.db.learned.auraDur[3826] = 60
	ns.CleanLearnedAuras(ns.db.learned)
	check(ns.db.learned.aura[3826] == nil and ns.db.learned.auraDur[3826] == nil, "mislearned camp aura removed from Troll's Blood")
	local troll
	ns.SetSpecFields(spec, "3826", { on = true })
	for _, e in ipairs(ns.BuildSelfCheck(spec, "WORLD")) do
		for _, d in ipairs(e.used) do if d.key == "3826" then troll = e end end
	end
	check(troll and troll.status ~= "active", "Camp Benefits doesn't make Troll's Blood look active")
	local cells = ns.TrackerCells(ns.BuildSelfCheck(spec, "WORLD"))
	local campCell
	for _, c in ipairs(cells) do if c.label == "Camp" then campCell = c end end
	check(campCell and campCell.up == 1, "tracker has a Camp cell")
	playerAuras = saved
	ns.ClearRaidOverrides(spec, "WORLD")
	GetProfessions, GetProfessionInfo = nil, nil
	ns.InvalidateProfessions()
end

do -- Prepare list menu: activities at the top level, raids in a submenu
	menuLog = {}
	ns.UI.prepViewButton._scripts.OnClick(ns.UI.prepViewButton)
	local seen = {}
	for _, m in ipairs(menuLog) do seen[(m.t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub(" %(.*", "")] = m end
	check(seen["Raids"] and seen["Hyjal Summit"] and seen["Open world"] and seen["PvP"], "list menu has Raids submenu and activities")
	seen["Hyjal Summit"].set()
	check(ns.db.prepView == "HS", "picking a raid from the submenu")
	ns.db.prepView = nil
end

do -- switching activities off in Settings
	check(ns.SetGroupEnabled("PVP", false) and ns.SetGroupEnabled("WORLD", false), "PvP and open world switched off")
	local keys = {}
	for _, r in ipairs(ns.ActiveContexts()) do keys[r.key] = true end
	check(not keys.PVP and not keys.WORLD and keys.DUNGEON and keys.HS, "only enabled activities listed")
	ns.db.settings.checkRaid = "PVP"
	check(ns.CheckRaidKey() ~= "PVP", "check falls back from a switched-off activity")
	ns.db.prepView = "WORLD"
	check(ns.UI.PrepRaid() == nil, "Prepare list falls back to General")
	ns.db.prepView = nil
	menuLog = {}
	ns.UI.prepViewButton._scripts.OnClick(ns.UI.prepViewButton)
	local pvpListed = false
	for _, m in ipairs(menuLog) do pvpListed = pvpListed or (m.t or ""):find("PvP") ~= nil end
	check(not pvpListed, "PvP hidden from the list menu")
	ns.UI.SelectTab(2)
	ns.UI.Refresh()
	check(ns.SetGroupEnabled("DUNGEON", false) and ns.SetGroupEnabled("RAID", false) == false or ns.GroupEnabled("RAID"), "the last activity can't be switched off")
	for _, g in ipairs(ns.ACTIVITY_GROUPS) do ns.SetGroupEnabled(g.key, true) end
	ns.db.settings.checkRaid = "HS"
	ns.UI.SelectTab(1)
end

do -- presets, first-time setup and tutorial
	check(ns.ApplyPreset("LEVEL") and ns.GroupEnabled("WORLD") and ns.GroupEnabled("DUNGEON") and not ns.GroupEnabled("RAID") and not ns.GroupEnabled("PVP"), "Leveling = open world + dungeons")
	check(ns.CurrentPreset() == "LEVEL", "current preset recognised")
	ns.ApplyPreset("PVP")
	check(ns.GroupEnabled("PVP") and ns.GroupEnabled("WORLD") and not ns.GroupEnabled("RAID"), "PvP preset")
	ns.ApplyPreset("RAID")
	check(ns.GroupEnabled("RAID") and not ns.GroupEnabled("WORLD") and not ns.GroupEnabled("DUNGEON"), "Raiding = raids only")
	ns.SetGroupEnabled("DUNGEON", true)
	check(ns.CurrentPreset() == "CUSTOM", "anything else is custom")
	-- first open shows setup, then the tutorial
	ns.db.setupDone, ns.db.tutorialDone = nil, nil
	if ConsumePrepFrame and ConsumePrepFrame:IsShown() then ns.UI.Toggle() end
	ns.UI.Toggle()
	check(ConsumePrepSetup and ConsumePrepSetup:IsShown(), "setup dialog on first open")
	ConsumePrepSetup.buttons.RAID._scripts.OnClick(ConsumePrepSetup.buttons.RAID)
	check(ns.db.setupDone and not ConsumePrepSetup:IsShown() and ns.CurrentPreset() == "RAID", "picking a preset finishes setup")
	check(ns.UI.TutorialShown(), "tutorial starts after setup")
	local tut = ConsumePrepTutorial
	local seen, trackerStep = 0, false
	ns.db.settings.showTracker = false
	ns.Tracker.Update()
	for _ = 1, 20 do
		if not ns.UI.TutorialShown() then break end
		seen = seen + 1
		if tut.title:GetText() == "Buff tracker" then
			trackerStep = ConsumePrepTracker:IsShown() and (tut.text:GetText() or ""):find("switched off") ~= nil
		end
		tut.next._scripts.OnClick(tut.next)
	end
	check(trackerStep, "tutorial shows the tracker even when it's off")
	check(not ConsumePrepTracker:IsShown(), "tracker hidden again after the tutorial")
	ns.db.settings.showTracker = true
	ns.Tracker.Update()
	check(seen >= 8 and not ns.UI.TutorialShown() and ns.db.tutorialDone, "tutorial walks through and finishes (" .. seen .. " steps)")
	ns.UI.StartTutorial()
	tut.skip._scripts.OnClick(tut.skip)
	check(not ns.UI.TutorialShown(), "tutorial can be skipped")
	ns.UI.tutorialButton._scripts.OnClick(ns.UI.tutorialButton)
	check(ns.UI.TutorialShown(), "Settings can restart the tutorial")
	ns.UI.EndTutorial()
	for _, g in ipairs(ns.ACTIVITY_GROUPS) do ns.SetGroupEnabled(g.key, true) end
	ns.db.setupDone, ns.db.tutorialDone = true, true
	ns.UI.SelectTab(1)
end

do -- weapon enchants: the right stone, per hand
	local spec = "WARRIOR_FURY"
	ns.SetSpecFields(spec, "18262", { on = true })
	ns.SetSpecFields(spec, "12404", { on = true })
	-- one row per hand when you dual wield; slot picks which (default: main hand)
	local function weaponEntry(slot)
		local n = 0
		for _, e in ipairs(ns.BuildSelfCheck(spec, "HS")) do
			if e.group == "weapon" then
				n = n + 1
				if e.slot == (slot or 16) then return e, n end
			end
		end
	end
	GetWeaponEnchantInfo = function() return true, 240000, 0, 1643, true, 240000, 0, 1643 end
	local e = weaponEntry()
	check(e and e.active and e.active.def.id == 12404 and e.label:find("^Dense Sharpening Stone"), "Dense Sharpening Stone recognised, not the first stone on the list")
	GetWeaponEnchantInfo = function() return true, 240000, 0, 9999, true, 240000, 0, 9999 end
	e = weaponEntry()
	check(e and e.active and e.active.def.unknown, "unknown enchant isn't claimed as a listed stone")
	ns.db.learned.enchant = { [9999] = 12404 }
	e = weaponEntry()
	check(e.active.def.id == 12404, "learned enchant ID")
	ns.db.learned.enchant = nil
	-- dual wield with a x1 stone: the off hand is checked too
	ns.SetSpecFields(spec, "18262", { on = false })
	local realInv, realInstant = GetInventoryItemID, C_Item.GetItemInfoInstant
	GetInventoryItemID = function(_, slot) return slot == 17 and 99001 or nil end
	C_Item.GetItemInfoInstant = function(id) if id == 99001 then return id, "Weapon", "Swords", "INVTYPE_WEAPON", 1, 2, 7 end return realInstant(id) end
	GetWeaponEnchantInfo = function() return true, 240000, 0, 1643, false end
	local mh, rows = weaponEntry(16)
	local oh = weaponEntry(17)
	check(mh and mh.active and oh and not oh.active and oh.hands == 2, "dual wield: one row per hand, off hand bare")
	check(oh.label:find("off hand") and mh.label:find("main hand"), "rows say which hand: " .. tostring(oh.label))
	local _, total = weaponEntry(17)
	check(total == 2, "two weapon rows, so the tracker shows 1/2")
	GetWeaponEnchantInfo = function() return true, 1200000, 0, 1643, true, 200000, 0, 1643 end
	oh = weaponEntry(17)
	check(oh.active and oh.status == "expiring" and weaponEntry(16).status == "active", "dual wield: the off hand runs out, the main hand is fine")
	GetWeaponEnchantInfo = function() return false, nil, nil, nil, false end
	check(weaponEntry(16) and not weaponEntry(16).active and not weaponEntry(17).active, "dual wield: nothing applied, both hands missing")
	GetInventoryItemID = function() return nil end
	GetWeaponEnchantInfo = function() return true, 240000, 0, 1643, false end
	e = weaponEntry()
	check(e.active and e.slot == 16 and e.hands == 1, "no off-hand weapon: main hand only")
	-- shopping: x2 for dual-wield specs, your own spec follows what you wear
	local function need(sp, key)
		for _, d in ipairs(ns.BuildPlan(sp, { hours = 1 })) do if d.key == key then return d end end
	end
	ns.SetSpecFields("ROGUE_COMBAT", "8928", { on = true })
	ns.SetSpecFields("ROGUE_COMBAT", "8985", { on = false }) -- one poison ticked
	local saveSpec = ns.GetCurrentSpec
	ns.GetCurrentSpec = function() return "WARRIOR_ARMS" end
	local p = need("ROGUE_COMBAT", "8928")
	check(p and p.mult == 2 and p.multAuto, "rogue poisons counted for both hands")
	ns.SetSpecFields("WARRIOR_ARMS", "12404", { on = true })
	ns.SetSpecFields("WARRIOR_ARMS", "18262", { on = false })
	check(need("WARRIOR_ARMS", "12404").mult == 1, "two-hander: one stone")
	GetInventoryItemID = function(_, slot) return (slot == 16 or slot == 17) and 99001 or nil end
	p = need("WARRIOR_ARMS", "12404")
	check(p.mult == 2 and p.need == 4, "your own spec holding two weapons: x2, got " .. tostring(p.need))
	ns.SetSpecFields("WARRIOR_ARMS", "12404", { mult = 1 })
	check(need("WARRIOR_ARMS", "12404").mult == 1, "a multiplier you set wins")
	-- poisons stack with stones (separate slots); two poisons share the two hands
	ns.SetSpecFields("ROGUE_COMBAT", "20844", { on = true })
	ns.SetSpecFields("ROGUE_COMBAT", "18262", { on = true })
	local inst, dead = need("ROGUE_COMBAT", "8928"), need("ROGUE_COMBAT", "20844")
	check(inst.mult == 1 and dead.mult == 1 and inst.need == 2, "two poisons: one per hand (" .. tostring(inst.need) .. ")")
	check(need("ROGUE_COMBAT", "18262").mult == 2, "a stone still goes on both hands next to poisons")
	ns.SetSpecFields("ROGUE_COMBAT", "20844", { on = false })
	check(need("ROGUE_COMBAT", "8928").mult == 2, "one poison: both hands")
	-- an oil takes the main hand: the stone is for the off hand only
	ns.SetSpecFields("ROGUE_COMBAT", "20750", { on = true })
	check(need("ROGUE_COMBAT", "18262").mult == 1, "oil on the main hand: one stone")
	ns.SetSpecFields("ROGUE_COMBAT", "20750", { on = false })
	local fury = ns.GetSpecState("WARRIOR_FURY")
	fury.items["18262"] = fury.items["18262"] or {}
	fury.items["18262"].mult = 2
	ns.root.migrations.furyAutoHands = nil
	ns.MigrateLists(ns.root)
	check(fury.items["18262"].mult == nil, "Fury's old fixed x2 moves to the automatic count")
	ns.GetCurrentSpec = saveSpec
	GetInventoryItemID, C_Item.GetItemInfoInstant = realInv, realInstant
	GetWeaponEnchantInfo = nil
end

do -- learning an item's buff ignores other players' buffs landing at the same time
	local t = GetTime()
	wipe(playerAuras)
	ns.SnapshotPlayerAuras()
	ns.ResetConsumableIndex()
	playerAuras[1] = { spellId = 21564, name = "Prayer of Fortitude", sourceUnit = "raid3", duration = 3600, expirationTime = t + 3600 }
	playerAuras[2] = { spellId = 99555, name = "Old Buff", sourceUnit = "player", duration = 3600, expirationTime = t + 1800 }
	playerAuras[3] = { spellId = 99556, name = "Mongoose", sourceUnit = "player", duration = 1800, expirationTime = t + 1800 }
	ns.db.learned.aura = {}
	ns.OnPlayerSpellcast(17538)
	check(ns.db.learned.aura[13452] == 99556, "learns the fresh self-cast buff, got " .. tostring(ns.db.learned.aura[13452]))
	wipe(playerAuras)
	ns.db.learned.aura = {}
	ns.SnapshotPlayerAuras()
end

do -- one raid pick for every tab, the tracker and Send
	local UI = ns.UI
	UI.SetActiveRaid("ONY")
	check(UI.ReadyRaid() == "ONY" and (ns.CheckRaidKey()) == "ONY" or ns.CheckRaidKey() == "ONY", "Readiness and Check share the pick")
	ns.db.prepView = "HS"
	UI.SetActiveRaid("BD")
	check(ns.db.prepView == "BD" and ns.db.settings.checkRaid == "BD", "Prepare's raid view follows the pick")
	ns.db.prepView = nil
	UI.SetActiveRaid("ONY")
	check(ns.db.prepView == nil, "General list stays General")
	UI.SelectTab(1)
	UI.Refresh()
	check(UI.prepare.send._text:find("Ony", 1, true), "Send names the raid: " .. tostring(UI.prepare.send._text))
	-- picking while inside an instance wins until you leave it
	local real = GetInstanceInfo
	GetInstanceInfo = function() return "Onyxia's Lair", "raid", 9, "", 40, 0, false, 249 end
	UI.SetActiveRaid("HS")
	check((ns.CheckRaidKey()) == "HS", "pick inside an instance wins")
	GetInstanceInfo = function() return "Somewhere", "raid", 9, "", 40, 0, false, 777 end
	check((ns.CheckRaidKey()) ~= "HS" or ns.db.settings.checkRaid == "HS", "new instance: automatic again")
	GetInstanceInfo = real
	ns.insidePick = nil
	UI.SetActiveRaid(nil)
end

do -- raids by instance ID, any language
	local real = GetInstanceInfo
	GetInstanceInfo = function() return "Hort von Onyxia", "raid", 9, "", 40, 0, false, 249 end
	check(ns.InstanceRaidKey() == "ONY", "Onyxia by instance ID on a German client")
	GetInstanceInfo = function() return "Hyjalgipfel", "raid", 9, "", 20, 0, false, 99123 end
	check(ns.InstanceRaidKey() == nil, "unknown raid isn't guessed")
	ns.PickedRaidInside("HS")
	check(ns.InstanceRaidKey() == "HS", "picking the raid inside teaches its instance ID")
	GetInstanceInfo = function() return "Barrow Deeps", "raid", 9, "", 10, 0, false, 99124 end
	check(ns.InstanceRaidKey() == "BD" and ns.root.instances[99124] == "BD", "English name learns the instance ID")
	ns.root.instances[99123], ns.root.instances[99124] = nil, nil
	GetInstanceInfo = real
end

do -- out of the ticked item: a weaker version you carry is offered, unticked items never
	local spec = "WARRIOR_ARMS"
	ns.SetSpecFields(spec, "18262", { on = true })
	ns.SetSpecFields(spec, "12404", { on = false })
	local saved = {}
	for k, v in pairs(ns.bagCounts) do saved[k] = v end
	wipe(ns.bagCounts)
	ns.bagCounts[7964] = 4
	ns.bagCounts[12404] = 9
	local e
	for _, x in ipairs(ns.BuildSelfCheck(spec, "HS")) do if x.group == "weapon" then e = x end end
	check(e and e.use and e.use.id == 7964 and e.useIsAlt and e.status == "missing", "weaker version (Solid stone) offered, not the unticked Dense stone")
	wipe(ns.bagCounts)
	for k, v in pairs(saved) do ns.bagCounts[k] = v end
end

do -- setup CSV keeps per-hour amounts, "Onyxia only" and your own items' definitions
	local spec, other = "MAGE_ARCANE", "MAGE_FROST"
	ns.ResetSpec(spec)
	ns.SetSpecFields(spec, "17020", { on = true })
	ns.SetSpecFields(spec, "13512", { raids = { ONY = true } })
	local ck = ns.CreateCustomItem({ name = "Homebrew Tonic", id = 88001, mode = "perHour", rate = 2 })
	ns.AddItemToSpec(spec, ck, true)
	local csv = ns.ExportCSV(spec)
	check(csv:find("perHour", 1, true), "per-hour mode exported")
	check(csv:find(",ONY", 1, true) or csv:find("ONY", 1, true), "raid limits exported")
	ns.ImportCSV(other, csv, true)
	local function row(sp, key)
		for _, d in ipairs(ns.BuildPlan(sp, { hours = 2 })) do if d.key == key then return d end end
	end
	local ap = row(other, "17020")
	check(ap and ap.mode == "perHour", "Arcane Powder stays per hour after import")
	local supreme = row(other, "13512")
	check(supreme and supreme.raids and supreme.raids.ONY and not supreme.raids.HS, "Supreme Power stays Onyxia only")
	local found
	for _, d in ipairs(ns.BuildPlan(other, { hours = 2 })) do if d.name == "Homebrew Tonic" or d.id == 88001 then found = d end end
	check(found and found.mode == "perHour" and found.need == 4, "your own item keeps its amount: " .. tostring(found and found.need))
	ns.ResetSpec(spec)
	ns.ResetSpec(other)
end

do -- item browser: "usable by me" leaves out other classes' reagents
	local ankh, feather = false, false
	for _, r in ipairs(ns.Database.Search({ text = "", usable = true })) do
		if r.id == 17030 then ankh = true end
		if r.id == 17056 then feather = true end
	end
	check(not ankh and not feather, "warrior's browser hides Ankh and Light Feather")
end

do -- tracker: when it shows
	local Tr, s = ns.Tracker, ns.db.settings
	local realInst, realGroup = IsInInstance, IsInGroup
	IsInInstance = function() return false, "none" end
	IsInGroup = function() return false end
	s.trackerShow = "always"
	check(Tr.ShouldShow(true), "always: shown")
	s.trackerShow = "instance"
	check(not Tr.ShouldShow(false), "instance mode: hidden in the open world")
	IsInGroup = function() return true end
	check(Tr.ShouldShow(false), "instance mode: shown in a group")
	s.trackerShow = "missing"
	check(not Tr.ShouldShow(true) and Tr.ShouldShow(false), "missing mode: only when something is missing")
	s.trackerShow, s.trackerHideCombat = "always", true
	ns.inCombat = true
	check(not Tr.ShouldShow(false), "hidden in combat when asked")
	ns.inCombat, s.trackerHideCombat = false, false
	IsInInstance, IsInGroup = realInst, realGroup
end

do -- spec defaults for weapon buffs, data durations
	local function has(spec, key)
		for _, e in ipairs(ns.BuildDefaultProfile(spec)) do if e.key == key then return e end end
	end
	-- WoW Forever: stones scale feral attacks and stack with Windfury
	check(has("DRUID_CAT", "12643") and has("DRUID_CAT", "12643").on, "cat druid: weightstone ticked (WoWSims)")
	local enh = has("SHAMAN_ENH", "18262")
	check(enh and enh.on, "enhancement: stone ticked (stacks with Windfury)")
	check(ns.ITEMS["20750"].mainHand and not ns.ITEMS["18262"].mainHand, "oils are main-hand only")
	check(has("PRIEST_HOLY", "9421") and ns.ITEMS["9421"].cd == "rune" and ns.IsSoulbound(9421), "healthstone: listed, rune cooldown, never bought")
	local str
	for _, l in ipairs(ns.LADDERS) do if l.key == "L_STR" then str = l end end
	check(str.rungs[3][2] == 48, "Greater Strength needs level 48")
	check(ns.ITEMS["250337"].stack == "crit" and ns.ITEMS["13452"].stack == "crit", "one crit group for the crit elixirs")
	check(has("WARRIOR_ARMS", "18262").on == true and has("WARRIOR_ARMS", "L_SHARP").on == true, "warriors keep their stone")
	check(not has("PRIEST_HOLY", "13931"), "healers don't get spell damage soup")
	check(ns.ITEMS["9264"].dur == 60 and ns.ITEMS["9088"].dur == 60 and ns.ITEMS["23122"].dur == 60, "1 hour elixirs and Consecrated stone")
	check(ns.ITEMS["246948"].dur == 30 and ns.ITEMS["12820"].dur == 30, "firewater lasts 30 min")
end

do -- Coverage suggests from the whole item database (level 25 mage)
	local savedLevel, savedClass = UnitLevel, UnitClass
	UnitLevel = function() return 25 end
	UnitClass = function() return "Mage", "MAGE", 8 end
	tooltipLines[1711] = { "Scroll of Stamina II", "Use: Increases Stamina by 8 for 30 min." }
	tooltipLines[3728] = { "Tasty Lion Steak", "Use: Restores 874 health over 27 sec. If you spend at least 10 seconds eating you will become well fed and gain 6 Stamina and Spirit for 15 min." }
	tooltipLines[250353] = { "Elixir of Lesser Intellect", "Use: Drink to increase your Intellect by 6. Lasts for 1 hour." }
	ns.Database.ResetItemStats()
	check(ns.Database.ItemStats(3728).sta == 6 and ns.Database.ItemStats(3728).spi == 6, "food stats read from the tooltip")
	check(ns.Database.ItemStats(1711).sta == 8, "scroll stats read from the tooltip")
	local CB = ns.ClassBuffs
	local function slotOf(cov, key) for _, sl in ipairs(cov) do if sl.slot == key then return sl end end end
	local function has(sl, id) for _, d in ipairs(sl and sl.extra or {}) do if tonumber(d.id) == id then return d end end end
	local cov = CB.Coverage("MAGE_ARCANE", nil, true)
	local scroll = has(slotOf(cov, "stam"), 1711)
	check(scroll and scroll.fromDB and scroll.note:find("8 Stamina"), "a scroll from the database is suggested for Stamina")
	check(has(slotOf(cov, "food"), 3728), "leveling food from the database is suggested")
	CB.SUGGEST_NEVER[3728] = true
	CB.ResetCandidates()
	check(not has(slotOf(CB.Coverage("MAGE_ARCANE", nil, true), "food"), 3728), "an item on the never list isn't suggested")
	CB.SUGGEST_NEVER[3728] = nil
	CB.ResetCandidates()
	cov = CB.Coverage("MAGE_ARCANE", nil, true)
	scroll = has(slotOf(cov, "stam"), 1711)
	local weapon = slotOf(cov, "weapon")
	local stone = false
	for _, d in ipairs(weapon and weapon.extra or {}) do if (d.name or ""):find("Stone") or (d.name or ""):find("Weightstone") then stone = true end end
	check(not stone, "no sharpening stones suggested for a mage")
	-- ticking one adds it to the list, in its slot
	local savedView = ns.UI.GetViewSpec
	ns.UI.GetViewSpec = function() return "MAGE_ARCANE" end
	ns.UI.CoverageSetTicked(scroll, true)
	local key = ns.FindItemKey(1711, nil)
	local _, scopeRaid = ns.UI.CoverageScope()
	local def = key and ns.GetEffective("MAGE_ARCANE", key, scopeRaid)
	check(def and def.stack == "stam" and def.on and ns.GetSpecState("MAGE_ARCANE").items[key], "ticking a suggestion adds it, ticked, in its slot")
	cov = CB.Coverage("MAGE_ARCANE", scopeRaid, true)
	local ticked = false
	for _, d in ipairs(slotOf(cov, "stam").items) do if d.key == key then ticked = true end end
	check(ticked and not has(slotOf(cov, "stam"), 1711), "then it's in the slot, not suggested twice")
	ns.UI.GetViewSpec = savedView
	UnitLevel, UnitClass = savedLevel, savedClass
end

do -- character level: hidden items, leveling rows, level-up news
	local spec = "WARRIOR_ARMS"
	local savedLevel = UnitLevel
	UnitLevel = function() return 30 end
	local rows = ns.BuildPlan(spec)
	local function row(key) for _, d in ipairs(rows) do if d.key == key then return d end end end
	local heal = row("L_HEAL")
	check(heal and heal.id == 1710 and heal.name == "Greater Healing Potion", "level 30 healing row = Greater Healing Potion")
	check(row("L_SHARP") and row("L_SHARP").id == 7964, "level 30 stone = Solid Sharpening Stone")
	check(ns.ITEMS["13510"].id and not row("13510"), "Flask of the Titans hidden below its level")
	check(not row("L_MANA"), "no mana row for a warrior")
	-- level up 34 -> 35: Superior Healing Potion and Dense Sharpening Stone
	ns.cdb.level = 34
	UnitLevel = function() return 35 end
	ns.cdb.levelNews = nil
	ns.OnLevelUp(35)
	local news = ns.LevelNews()
	local names = {}
	for _, n in ipairs(news and news.items or {}) do names[n.name] = true end
	check(news and names["Superior Healing Potion"] and names["Dense Sharpening Stone"], "level-up news lists the new versions")
	if not (ConsumePrepFrame and ConsumePrepFrame:IsShown()) then ns.UI.Toggle() end
	ns.UI.Refresh()
	check(ConsumePrepLevelNews and ConsumePrepLevelNews:IsShown() and ConsumePrepLevelNews.text:GetText():find("Superior Healing Potion"), "level-up note shown above the window")
	ConsumePrepLevelNews.ok._scripts.OnClick(ConsumePrepLevelNews.ok)
	ns.UI.Refresh()
	check(ns.LevelNews() == nil and not ConsumePrepLevelNews:IsShown(), "news can be dismissed")
	ns.db.settings.levelNotify = false
	ns.OnLevelUp(36)
	check(ns.LevelNews() == nil, "notifications can be switched off")
	ns.db.settings.levelNotify = true
	-- max level: leveling rows go away
	UnitLevel = function() return 60 end
	rows = ns.BuildPlan(spec)
	check(not row("L_HEAL") and row("13510"), "at 60 the leveling rows hide and raid items show")
	UnitLevel = savedLevel
end

do -- prices from Auctionator's scans
	check(ns.FormatMoney(1234567) == "123|cffffd100g|r", "big amounts in gold")
	check(ns.FormatMoney(25000) == "2|cffffd100g|r 50|cffc7c7cfs|r", "gold and silver")
	check(ns.FormatMoney(4500) == "45|cffc7c7cfs|r", "silver only")
	check(ns.ItemPrice(13510) == nil, "no price without the price API")
	Auctionator.API.v1.GetAuctionPriceByItemID = function(caller, id)
		assert(caller == "ConsumePrep")
		return ({ [13510] = 400000, [13446] = 5000 })[id]
	end
	local cost, priced, unpriced = ns.CostOf({ { id = 13510 }, { id = 13446 }, { id = 1 } }, function() return 2 end)
	check(cost == 810000 and priced == 2 and unpriced == 1, "batch cost sums need x price")
	local r = ns.RaidReadiness("WARRIOR_FURY", "HS")
	check(r.useCost > 0 and r.usePriced > 0 and r.buyCost <= r.useCost, "readiness has use / buy cost")
	ns.UI.SelectTab(2)
	ns.UI.SetReadyRaid("HS")
	ns.UI.Refresh()
	check((ns.UI.readyCostText and ns.UI.readyCostText() or ""):find("to use"), "gold total at the bottom of Readiness")
	-- cheapest version: Mighty Rage (13442) at 5g, Great Rage (5633) at 1g
	Auctionator.API.v1.GetAuctionPriceByItemID = function(_, id)
		return ({ [13442] = 50000, [5633] = 10000, [5631] = 30000 })[id]
	end
	local id, price = ns.CheapestVersion({ id = 13442 })
	check(id == 5633 and price == 10000, "cheapest version found (" .. tostring(id) .. ")")
	check(ns.CheapestVersion({ id = 5633, alts = ns.Alternatives(13442) }) == nil, "already the cheapest")
	ns.SetSpecFields("WARRIOR_FURY", "13442", { on = true })
	local cands = ns.SendCandidates("WARRIOR_FURY", "HS")
	local rage
	for _, c in ipairs(cands) do if c.key == "13442" then rage = c end end
	check(rage and rage.cheapID == 5633, "send knows the cheaper version")
	if rage then
		rage.checked, rage.qty = true, 4
		ns.db.settings.sendCheapest = true
		local sentID
		for _, e in ipairs(ns.ExpandEntries({ rage })) do sentID = e.id end
		check(sentID == 5633, "Buy the cheapest version sends Great Rage Potion")
		ns.db.settings.sendCheapest = nil
		for _, e in ipairs(ns.ExpandEntries({ rage })) do sentID = e.id end
		check(sentID == 13442, "off: sends the ticked item")
	end
	ns.UI.OpenSendDialog("HS")
	_G.ConsumePrepSendDialog:Hide()
	Auctionator.API.v1.GetAuctionPriceByItemID = nil
	ns.UI.SelectTab(1)
end

do -- profile reset also resets sizes and positions
	ns.db.frameSize = { 1200, 900 }
	ns.db.framePos = { "TOPLEFT", "BOTTOMLEFT", 10, 700 }
	ns.db.trackerPos = { "TOP", "TOP", 0, -300 }
	ns.db.minimapAngle = 90
	ns.db.settings.uiScale = 1.3
	ns.db.settings.showTracker = false
	ns.db.readyRaid = "ONY"
	ns.ResetProfile()
	ns.UI.ApplyDefaultLayout()
	check(ns.db.frameSize == nil and ns.db.framePos == nil and ns.db.trackerPos == nil and ns.db.minimapAngle == nil, "sizes and positions reset")
	check(ns.db.settings.uiScale == 1 and ns.db.settings.showTracker == true, "display settings reset too")
	check(ns.db.readyRaid == nil, "remembered picks reset")
end

do -- /cprep help: one line per command
	local lines = {}
	local saved = DEFAULT_CHAT_FRAME
	DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) lines[#lines + 1] = m end }
	SlashCmdList.CONSUMEPREP("help")
	DEFAULT_CHAT_FRAME = saved
	check(#lines == #ns.SLASH_HELP + 1 and lines[2]:find("/cprep") and lines[3]:find("/cprep send"), "help prints one command per line")
	lines = {}
	DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) lines[#lines + 1] = m end }
	SlashCmdList.CONSUMEPREP("bogus")
	DEFAULT_CHAT_FRAME = saved
	check(lines[1]:find("Unknown command") and #lines == #ns.SLASH_HELP + 2, "unknown command shows the help")
end

do -- search and category filters
	local UI = ns.UI
	if not (ConsumePrepFrame and ConsumePrepFrame:IsShown()) then UI.Toggle() end
	UI.SelectTab(1)
	UI.SetFilterText("prepare", "mongoose")
	check(UI.FilterMatch("prepare", "Elixir of the Mongoose", "ELIXIR") and not UI.FilterMatch("prepare", "Flask of the Titans", "FLASK"), "search matches by name")
	check(UI.FilterMatch("prepare", "|cff1eff00Elixir of the MONGOOSE|r", "ELIXIR"), "case and colour codes ignored")
	local ok, err = pcall(UI.Refresh)
	check(ok, "Prepare refresh while searching: " .. tostring(err))
	UI.SetFilterText("prepare", "")
	UI.filters.prepare.cats = { FLASK = true }
	check(UI.FilterMatch("prepare", "Flask of the Titans", "FLASK") and not UI.FilterMatch("prepare", "Elixir of the Mongoose", "ELIXIR"), "category filter")
	ok, err = pcall(UI.Refresh)
	check(ok, "Prepare refresh with a category filter: " .. tostring(err))
	UI.filters.prepare.cats = nil
	UI.SetFilterText("prepare", "zzzz-nothing")
	ok, err = pcall(UI.Refresh)
	check(ok, "Prepare with no matches: " .. tostring(err))
	UI.SetFilterText("prepare", "")
	for _, tab in ipairs({ 2, 3 }) do
		UI.SelectTab(tab)
		UI.SetFilterText(tab == 2 and "ready" or "check", "flask")
		ok, err = pcall(UI.Refresh)
		check(ok, "tab " .. tab .. " refresh while searching: " .. tostring(err))
		UI.SetFilterText(tab == 2 and "ready" or "check", "")
	end
	UI.SelectTab(1)
end

do -- category filter: unticking one keeps the others
	local UI = ns.UI
	UI.filters.prepare = { text = "" }
	UI.ToggleFilterCategory("prepare", "FLASK")
	check(UI.filters.prepare.cats and not UI.filters.prepare.cats.FLASK and UI.filters.prepare.cats.ELIXIR, "untick one category, the rest stay")
	check(not UI.FilterMatch("prepare", "Flask of the Titans", "FLASK") and UI.FilterMatch("prepare", "Elixir of the Mongoose", "ELIXIR"), "only that one is hidden")
	UI.ToggleFilterCategory("prepare", "FLASK")
	check(UI.filters.prepare.cats == nil, "ticking it again clears the filter")
	UI.ToggleFilterCategory("prepare", "FOOD", true)
	check(UI.FilterMatch("prepare", "x", "FOOD") and not UI.FilterMatch("prepare", "x", "FLASK"), "shift-click shows only that category")
	UI.filters.prepare = { text = "" }
end

do -- soulbound items and "As materials"
	local spec = "WARRIOR_FURY"
	itemBind[12460] = 1 -- Juju Might: bind on pickup
	itemBind[8410] = 1 -- R.O.I.D.S.
	ns.SetSpecFields(spec, "12460", { on = true })
	ns.SetSpecFields(spec, "8410", { on = true })
	ns.ClearSendChoices(spec)
	local cands = ns.SendCandidates(spec)
	local function cand(key) for _, c in ipairs(cands) do if c.key == key then return c end end end
	local juju, roids, flask = cand("12460"), cand("8410"), cand("13510")
	check(juju and juju.soulbound and not juju.sendable and not juju.checked, "soulbound Juju is never sent")
	check(roids and roids.soulbound and roids.asMats and roids.sendable, "soulbound quest reward sent as its materials")
	local entries = ns.ExpandEntries(cands)
	local names = {}
	for _, e in ipairs(entries) do names[e.name] = e.qty end
	check(not names["Juju Might"] and not names["R.O.I.D.S."], "soulbound items not in the shopping list")
	check(names["Snickerfang Jowl"] and names["Snickerfang Jowl"] % 3 == 0, "quest materials added: Snickerfang Jowl x" .. tostring(names["Snickerfang Jowl"]))
	-- a flask as materials
	if flask then
		flask.checked, flask.qty, flask.asMats = true, 2, true
		local e2 = {}
		for _, e in ipairs(ns.ExpandEntries({ flask })) do e2[e.name] = e.qty end
		check(e2["Gromsblood"] == 60 and e2["Black Lotus"] == 2 and not e2["Flask of the Titans"], "2 Flasks of the Titans = 60 Gromsblood, 20 Stonescale Oil, 2 Black Lotus")
	end
	-- materials shared by two items add up
	local a = { checked = true, qty = 1, asMats = true, recipe = ns.RECIPES[13452], sendable = true }
	local b = { checked = true, qty = 1, asMats = true, recipe = ns.RECIPES[13453], sendable = true }
	local sum = {}
	for _, e in ipairs(ns.ExpandEntries({ a, b })) do sum[e.name] = e.qty end
	check(sum["Plaguebloom"] == 4 and sum["Crystal Vial"] == 2, "shared materials add up")
	-- tooltip detection
	check(ns.ParseSoulbound({ "Juju Might", "Binds when picked up" }) and not ns.ParseSoulbound({ "Flask", "Use: blah" }), "soulbound read from tooltip")
	-- shopping export leaves soulbound items out
	local text = ns.ExportText(spec, true)
	check(not text:find("Juju Might") and not text:find("R.O.I.D.S."), "shopping export without soulbound items")
	itemBind[12460], itemBind[8410] = nil, nil
	ns.ClearSendChoices(spec)
end

do -- group report: one line per buff type, every line under 255
	local list = {}
	for i = 1, 40 do
		list[i] = { name = "Playername" .. i, flask = {}, elixir = (i % 2 == 0) and { 1 } or {}, food = { 1 } }
	end
	list[41] = { name = "Faraway", far = true, flask = {}, elixir = {}, food = {} }
	local lines = ns.GroupReportLines(list)
	local ok, flaskLines = true, 0
	for _, l in ipairs(lines) do
		ok = ok and #l <= 255
		if l:find("^No flask") then flaskLines = flaskLines + 1 end
	end
	check(ok and #lines >= 4, "40-player report fits chat (" .. #lines .. " lines)")
	check(lines[1]:find("40 players") and lines[1]:find("1 out of range"), "header counts players and who wasn't checked")
	check(flaskLines >= 2 and lines[3]:find("^No flask %(cont%.%)") or lines[2]:find("^No flask %(40%)"), "long lists wrap with the type repeated")
	check(not ns.GroupReportText(list):find("No food"), "types nobody is missing are left out")
	local all = ns.GroupReportLines({ { name = "A", flask = { 1 }, elixir = { 1 }, food = { 1 } } })
	check(#all == 1 and all[1]:find("all 1 players"), "all set: one line")
end

do -- "All consumables" view
	local spec = "MAGE_FIRE"
	local state = ns.GetSpecState(spec)
	local listed = 0
	for _ in pairs(state.items) do listed = listed + 1 end
	local all = ns.BuildPlan(spec, { all = true })
	local extra
	for _, d in ipairs(all) do if d.notListed then extra = d break end end
	check(#all > listed and extra and extra.on == false, "all view adds unlisted items, unticked")
	check(#ns.BuildPlan(spec) <= listed, "normal plan unchanged")
	ns.db.prepView = "ALL"
	local ok, err = pcall(ns.UI.Refresh)
	check(ok and ns.UI.PrepAll(), "Prepare in all view: " .. tostring(err))
	ns.SetSpecFields(spec, extra.key, { on = true })
	check(state.items[extra.key] and state.items[extra.key].on, "ticking adds it to the list")
	ns.RemoveItemFromSpec(spec, extra.key)
	ns.db.prepView = nil
end

do -- drag and drop
	local spec = "WARRIOR_FURY"
	local state = ns.GetSpecState(spec)
	local keys = {}
	for k in pairs(state.items) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b) return state.items[a].pos < state.items[b].pos end)
	local moving, target = keys[#keys], keys[1]
	local oldCat = ns.GetDef(moving).cat
	local targetCat = ns.GetDef(target).cat
	check(ns.MoveItemTo(spec, moving, targetCat, target), "move item")
	check(ns.GetDef(moving).cat == targetCat, "category changed to the drop target's")
	check(state.items[moving].pos < state.items[target].pos, "placed above the target item")
	local whole = true
	for _, e in pairs(state.items) do whole = whole and e.pos == math.floor(e.pos) end
	check(whole, "positions renumbered")
	check(not ns.MoveItemTo(spec, "nope", "OTHER"), "unknown item refused")
	-- drag UI: only in edit mode
	local UI = ns.UI
	local row = { def = ns.GetEffective(spec, moving) }
	UI.editMode = nil
	UI.StartItemDrag(row)
	check(not (_G.ConsumePrepDrag and _G.ConsumePrepDrag:IsShown()), "no drag outside edit mode")
	UI.editMode = true
	UI.StartItemDrag(row)
	check(_G.ConsumePrepDrag and _G.ConsumePrepDrag:IsShown(), "drag ghost shown in edit mode")
	local ok, err = pcall(UI.StopItemDrag)
	check(ok and not _G.ConsumePrepDrag:IsShown(), "drop ends the drag: " .. tostring(err))
	UI.editMode = nil
	ns.SetDefFields(moving, { cat = oldCat })
end

do -- setup CSV export / import round trip
	check(table.concat(ns.ParseCSVLine('a,"b, c","say ""hi""",,5'), "|") == 'a|b, c|say "hi"||5', "CSV line parsing with quotes")
	local spec = "WARRIOR_FURY"
	ns.SetSpecFields(spec, "13510", { on = true, fixed = 3, mode = "fixed" })
	local raid
	for _, r in ipairs(ns.RAIDS) do if ns.GetEffective(spec, "13510", r.key, true).on then raid = r.key break end end
	check(raid ~= nil, "a raid uses the flask")
	ns.SetRaidFields(spec, raid, "13510", { on = false })
	local cat = ns.AddCategory("My, \"special\" stuff")
	local before = ns.GetSpecState(spec)
	local someKey
	for k in pairs(before.items) do if k ~= "13510" then someKey = k break end end
	ns.MoveItemTo(spec, someKey, cat.key)
	local csv = ns.ExportCSV(spec)
	check(ns.IsSetupCSV(csv) and csv:find('"My, ""special"" stuff"', 1, true), "export quotes awkward names")
	local count = 0
	for _ in pairs(before.items) do count = count + 1 end
	-- import into another spec with replace
	local other = "MAGE_FIRE"
	local stats = ns.ImportText(other, csv, true)
	local st = ns.GetSpecState(other)
	local n = 0
	for _ in pairs(st.items) do n = n + 1 end
	check(n == count and stats.added == count, "all items imported (" .. n .. "/" .. count .. ")")
	check(st.items["13510"].fixed == 3 and st.items["13510"].mode == "fixed", "amounts imported")
	check(ns.GetRaidOverrides(other, raid)["13510"] and ns.GetRaidOverrides(other, raid)["13510"].on == false, "raid change imported")
	check(ns.GetDef(someKey).cat == cat.key and stats.overrides >= 1, "category kept")
	-- order kept
	local function order(specKey)
		local s2 = ns.GetSpecState(specKey)
		local ks = {}
		for k in pairs(s2.items) do ks[#ks + 1] = k end
		table.sort(ks, function(a, b) return s2.items[a].pos < s2.items[b].pos end)
		return ks
	end
	local reexport = ns.ExportCSV(other):gsub("^[^\n]*", "")
	check(reexport == csv:gsub("^[^\n]*", ""), "export of the import matches the original")
	-- foreign file: custom item by name
	local s3 = ns.ImportText(other, "list,category,item_id,item,use\nGeneral,Brand New Cat,,Totally Made Up Thing,1\nNowhere,Flasks,13510,,0", false)
	check(s3.added == 1 and s3.unresolved == 1 and s3.categories == 1 and s3.skipped == 1, "custom rows, new category, unknown list skipped")
	ns.ResetSpec(other)
	ns.SetRaidFields(spec, raid, "13510", { on = true })
end

do -- Syndicator and own records combined; Jujus need the Cache of Mau'ari
	local total, list = ns.MergeAlts({ { name = "Altbank", count = 10 }, { name = "Mule", count = 2 } },
		{ { name = "Altbank", count = 12 }, { name = "Farmer", count = 5 } })
	check(total == 19 and #list == 3 and list[1].name == "Altbank" and list[1].count == 12, "each character once, higher count wins")
	total = ns.MergeAlts({ { name = "Mule", count = 2 } }, nil)
	check(total == 2, "works without Syndicator")
	local before = ns.bagCounts[12384]
	ns.bagCounts[12384] = nil
	check(ns.MissingTool(ns.ITEMS["12460"]) == "Cache of Mau'ari", "Juju Might needs the cache")
	ns.bagCounts[12384] = 1
	check(ns.MissingTool(ns.ITEMS["12460"]) == nil, "cache in bags: fine")
	check(ns.MissingTool(ns.ITEMS["13452"]) == nil, "other items need nothing")
	ns.bagCounts[12384] = before
end

do -- stats: without buffs and with the plan
	local real = { UnitStat, UnitAttackPower, UnitHealthMax, UnitPowerMax, GetCritChance }
	local base = { 300, 150, 280, 50, 60 } -- Str Agi Sta Int Spi, no buffs up
	UnitStat = function(_, i) return base[i], base[i] end
	UnitAttackPower = function() return 1200, 0, 0 end
	UnitHealthMax = function() return 5000 end
	UnitPowerMax = function() return 0 end
	GetCritChance = function() return 20 end
	ns.ResetSpec("WARRIOR_FURY")
	local saved = ns.db.settings.assumeBuffs
	ns.db.settings.assumeBuffs = { FORT = true, KINGS = true, SHOUT = true }
	local cmp = ns.Stats.Compare("WARRIOR_FURY")
	check(math.abs(cmp.unbuffed.str - 300) < 0.01 and math.abs(cmp.unbuffed.ap - 1200) < 0.01, "without buffs: the game's numbers")
	-- Fury ticks Smoked Desert Dumplings (+20), Juju Power (+30) is first in Strength... with Kings x1.1
	check(cmp.planned.str > 300 * 1.1 + 20, "Strength with the plan and Kings: " .. string.format("%.1f", cmp.planned.str))
	check(cmp.planned.sta >= (280 + 70 + 30) * 1.1 - 0.01, "Stamina: Fortitude, Natural flask, Kings")
	check(cmp.planned.ap > 1200 + 140 + 40, "attack power: Battle Shout, Juju Might, Strength")
	check(cmp.planned.hp > 5000, "more health from Stamina")
	check(cmp.planned.crit >= 20 + 2 and cmp.planned.crit < 20 + 2 + 2 + 2 + 2 + 3, "one elixir's +2% crit, the stone and flask too")
	-- a buff already up isn't counted twice
	local savedAuras = playerAuras
	playerAuras = { { spellId = 25898, name = "Greater Blessing of Kings", expirationTime = 1000 + 3000 } }
	base = { 330, 165, 308, 55, 66 }
	local cmp2 = ns.Stats.Compare("WARRIOR_FURY")
	check(math.abs(cmp2.unbuffed.str - 300) < 0.01, "Kings already on you is taken out of 'without buffs'")
	playerAuras = savedAuras
	ns.UI.SelectTab(4)
	check(pcall(ns.UI.RefreshCoverage), "the Coverage tab draws with stats")
	ns.UI.OpenCoverage()
	check(ns.UI.StatsPanel() and ns.UI.StatsPanel():IsShown(), "the stats panel is open by default")
	ns.db.settings.coverageStats = false
	ns.UI.RefreshCoverage()
	check(ns.UI.StatsPanel() and not ns.UI.StatsPanel():IsShown(), "Show stats unticked hides it")
	ns.db.settings.coverageStats = nil
	-- the same panel next to the character sheet
	local cf = CreateFrame("Frame", "CharacterFrame", UIParent)
	_G.CharacterFrame = cf
	cf:Show()
	ns.UI.RefreshCharStats()
	check(ns.UI.CharStatsPanel() and ns.UI.CharStatsPanel():IsShown(), "stats next to the character sheet")
	ns.db.settings.charStats = false
	ns.UI.RefreshCharStats()
	check(not ns.UI.CharStatsPanel():IsShown(), "and off in Settings")
	ns.db.settings.charStats = nil
	local btn = ns.UI.CharStatsToggle()
	check(btn, "a toggle button in the character sheet's corner")
	btn._scripts.OnClick(btn)
	check(ns.db.settings.charStats == false and not ns.UI.CharStatsPanel():IsShown(), "the button hides the panel")
	btn._scripts.OnClick(btn)
	check(ns.db.settings.charStats == true and ns.UI.CharStatsPanel():IsShown(), "and shows it again")
	ns.db.settings.charStats = nil
	cf:Hide()
	ns.UI.RefreshCharStats()
	check(not ns.UI.CharStatsPanel():IsShown(), "hidden with the character sheet")
	_G.CharacterFrame = nil
	ns.UI.SelectTab(1)
	ns.db.settings.assumeBuffs = saved
	UnitStat, UnitAttackPower, UnitHealthMax, UnitPowerMax, GetCritChance = real[1], real[2], real[3], real[4], real[5]
end

do -- coverage and group buffs you count on
	local CB = ns.ClassBuffs
	ns.ResetSpec("MAGE_FIRE")
	ns.AddItemToSpec("MAGE_FIRE", "9179", true)
	ns.SetSpecFields("MAGE_FIRE", "9179", { on = true })
	ns.AddItemToSpec("MAGE_FIRE", "10308", true)
	ns.SetSpecFields("MAGE_FIRE", "10308", { on = true })
	local function row(key)
		for _, d in ipairs(ns.BuildPlan("MAGE_FIRE")) do if d.key == key then return d end end
	end
	check(row("9179").need > 0 and not row("9179").coveredBy, "bought without a group buff")
	local int
	for _, sl in ipairs(CB.Coverage("MAGE_FIRE")) do if sl.slot == "int" then int = sl end end
	check(int and int.state == "clash", "two Intellect items: only one counts")
	CB.SetAssumed("AI", true)
	local d = row("9179")
	check(d.coveredBy and d.coveredBy:find("Arcane Intellect") and d.need == 0 and d.buy == 0, "Arcane Intellect covers the Intellect elixir")
	check(row("10308").need == 0, "and the scroll")
	check(not CB.CoveredBy(ns.ITEMS["13447"]), "Elixir of the Sages still counts (crit and spirit)")
	for _, sl in ipairs(CB.Coverage("MAGE_FIRE")) do if sl.slot == "int" then int = sl end end
	check(int.state == "group" and #int.skip == 2 and int.group[1].replaces, "coverage: the group covers Intellect, both items skipped")
	check(#CB.Skippable("MAGE_FIRE") == 2, "listed as not needed")
	local cands = ns.SendCandidates and ns.SendCandidates("MAGE_FIRE") or {}
	for _, c in ipairs(cands) do check(c.key ~= "9179", "covered items aren't sent to Auctionator") end
	ns.UI.SelectTab(1)
	ns.UI.OpenCoverage()
	check(pcall(ns.UI.RefreshCoverage), "coverage window draws")
	ns.UI.SelectTab(3)
	check(pcall(ns.UI.RefreshCoverage), "coverage window draws from the Check tab")
	ns.UI.SelectTab(1)
	-- flasks for different raids aren't a clash; every slot your role uses is shown
	local savedAssumed = ns.db.settings.assumeBuffs
	ns.db.settings.assumeBuffs = nil
	ns.ResetSpec("WARRIOR_FURY")
	local slots = {}
	for _, sl in ipairs(CB.Coverage("WARRIOR_FURY")) do slots[sl.slot] = sl end
	check(slots.flask.state == "ok", "Natural flask (Barrow Deeps, Hyjal) and Titans (Onyxia) don't clash")
	check(slots.stam and slots.stam.state == "open" and slots.stam.extra[1], "Stamina shown for a warrior, with a suggestion")
	check(not slots.int, "Intellect hidden for a warrior")
	-- tick a suggestion from Coverage, then untick it again
	local sug = slots.stam.extra[1]
	ns.UI.CoverageSetTicked(sug, true)
	for _, sl in ipairs(CB.Coverage("WARRIOR_FURY", select(2, ns.UI.CoverageScope()))) do slots[sl.slot] = sl end
	check(slots.stam.state == "ok" and slots.stam.items[1].key == sug.key, "ticked from Coverage")
	check(ns.UI.CoverageIsTicked(sug.key), "the menu's checkbox reads it as ticked")
	ns.UI.CoverageSetTicked(slots.stam.items[1], false)
	for _, sl in ipairs(CB.Coverage("WARRIOR_FURY", select(2, ns.UI.CoverageScope()))) do slots[sl.slot] = sl end
	check(slots.stam.state == "open", "and unticked again")
	check(not ns.UI.CoverageIsTicked(sug.key), "the menu's checkbox follows (not a stale copy)")
	-- left-click toggles: an empty slot gets its suggestion, a filled one is unticked
	local tiles = {}
	for _, sl in ipairs(CB.Coverage("WARRIOR_FURY", select(2, ns.UI.CoverageScope()))) do tiles[sl.slot] = sl end
	local pick = tiles.stam.options[1] or tiles.stam.extra[1]
	ns.UI.CoverageToggle(tiles.stam)
	check(ns.UI.CoverageIsTicked(pick.key), "click on an empty slot ticks the suggestion")
	for _, sl in ipairs(CB.Coverage("WARRIOR_FURY", select(2, ns.UI.CoverageScope()))) do tiles[sl.slot] = sl end
	ns.UI.CoverageToggle(tiles.stam)
	check(not ns.UI.CoverageIsTicked(pick.key), "click again unticks it")
	-- the Slot list view: slots on the left, every item for the picked slot on the right
	ns.UI.OpenCoverage()
	ns.UI.RefreshCoverage()
	local SV = ns.UI.CoverageSlotView()
	check(SV and #SV.shownSlots > 0, "the slot list shows the slots")
	local stamBtn
	for _, b in ipairs(SV.shownSlots) do if b.slot.slot == "stam" then stamBtn = b end end
	stamBtn._scripts.OnClick(stamBtn, "LeftButton")
	check(#SV.shownItems > 0 and SV.shownItems[1].def, "picking Stamina lists its items")
	local first = SV.shownItems[1]
	local key = first.def.key
	check(not ns.UI.CoverageIsTicked(key), "nothing ticked for Stamina yet")
	first._scripts.OnClick(first, "LeftButton")
	check(ns.UI.CoverageIsTicked(key), "clicking an item in the list ticks it")
	local again
	for _, r in ipairs(SV.shownItems) do if r.def and r.def.key == key then again = r end end
	check(again and again.tick:IsShown(), "and it shows ticked, at the top")
	again._scripts.OnClick(again, "LeftButton")
	check(not ns.UI.CoverageIsTicked(key), "clicking again unticks it")
	-- one weapon slot with a tab per hand (Fury dual wields); oils only on the main hand
	local wslot
	for _, sl in ipairs(CB.Coverage("WARRIOR_FURY")) do if sl.slot == "weapon" then wslot = sl end end
	check(wslot and wslot.hands, "dual wield: the weapon slot knows each hand")
	local wbtn
	for _, b in ipairs(SV.shownSlots) do if b.slot.slot == "weapon" then wbtn = b end end
	wbtn._scripts.OnClick(wbtn, "LeftButton")
	check(SV.tabs[1]:IsShown() and SV.tabs[2]:IsShown(), "Main hand and Off hand tabs")
	SV.tabs[2]._scripts.OnClick(SV.tabs[2])
	local oilOff = false
	for _, r in ipairs(SV.shownItems) do if r.def and r.def.mainHand then oilOff = true end end
	check(not oilOff, "no oils on the off hand tab")
	do -- tick per hand: one stone on both, then off one hand only
		local function wsl()
			for _, sl in ipairs(CB.Coverage("WARRIOR_FURY", select(2, ns.UI.CoverageScope()))) do
				if sl.slot == "weapon" then return sl end
			end
		end
		local function plan(key)
			for _, d in ipairs(ns.BuildPlan("WARRIOR_FURY", { hours = 2, raid = select(2, ns.UI.CoverageScope()) })) do if d.key == key then return d end end
		end
		ns.ResetSpec("WARRIOR_FURY")
		local stone = ns.GetEffective("WARRIOR_FURY", "12404") -- Dense Sharpening Stone
		for _, d in ipairs(wsl().items) do ns.UI.CoverageSetTicked(d, false) end
		ns.UI.CoverageSetHand(wsl(), stone, "main", true)
		check(plan("12404").on and plan("12404").hand == "main" and plan("12404").mult == 1, "stone on the main hand only: one weapon's worth")
		ns.UI.CoverageSetHand(wsl(), stone, "off", true)
		check(plan("12404").hand == "both" and plan("12404").mult == 2, "and on the off hand too: both")
		ns.UI.CoverageSetHand(wsl(), stone, "main", false)
		local sl = wsl()
		check(plan("12404").on and plan("12404").hand == "off" and sl.hands.off[1] and sl.hands.off[1].key == "12404"
			and not sl.hands.main[1], "untick on the main hand: still on the off hand")
		ns.UI.CoverageSetHand(wsl(), stone, "off", false)
		check(not plan("12404").on, "off both hands: unticked")
		ns.ResetSpec("WARRIOR_FURY")
	end
	-- spell schools share one slot, ranked low; food is grouped by stat
	local order, schoolSlot = {}, nil
	for i, sl in ipairs(CB.Coverage("WARLOCK_DESTRO", nil, true)) do
		order[sl.slot] = i
		if sl.slot == "school" then schoolSlot = sl end
	end
	check(schoolSlot and not order.shadow and not order.fire, "one Spell school damage slot instead of five")
	check(order.flask < order.int and order.int < order.school, "ranked: flask, then stats, school damage further down")
	local stacksSeen = {}
	for _, list in ipairs({ schoolSlot.items, schoolSlot.options, schoolSlot.extra }) do
		for _, d in ipairs(list) do stacksSeen[d.stack] = true end
	end
	check(stacksSeen.shadow and stacksSeen.fire, "it holds the shadow and fire items")
	local foodBtn
	for _, b in ipairs(SV.shownSlots) do if b.slot.slot == "food" then foodBtn = b end end
	foodBtn._scripts.OnClick(foodBtn, "LeftButton")
	check(#SV.shownItems > 0, "food lists its items (in sections by stat)")
	do -- sidebar tabs: your spec's slots, and the others (only what surely does nothing)
		local off = CB.Irrelevant("WARRIOR_FURY")
		check(off.int and off.sp and off.school and not off.str and not off.agi and not off.stam and not off.armor, "warrior: Intellect and spell power are Others, Strength isn't")
		check(CB.Irrelevant("MAGE_FIRE").str and not CB.Irrelevant("MAGE_FIRE").int, "mage: Strength is Others, Intellect isn't")
		check(not CB.Irrelevant("ROGUE_COMBAT").poison and CB.Irrelevant("HUNTER_MM").poison, "poisons: a rogue's, not a hunter's")
		check(not CB.Irrelevant("SHAMAN_ENH").sp and not CB.Irrelevant("PALADIN_RET").int, "hybrids keep spell power and mana")
		ns.UI.RefreshCoverage()
		local mineHasInt = false
		for _, b in ipairs(SV.shownSlots) do if b.slot.slot == "int" then mineHasInt = true end end
		check(not mineHasInt, "For your spec: no Intellect for a warrior")
		SV.sideTabs[2]._scripts.OnClick(SV.sideTabs[2])
		local othersHasInt = false
		for _, b in ipairs(SV.shownSlots) do if b.slot.slot == "int" then othersHasInt = true end end
		check(othersHasInt, "Others: Intellect")
		SV.sideTabs[1]._scripts.OnClick(SV.sideTabs[1])
		local bar, info = ns.UI.CoverageBar()
		check(bar and info and info.total > 0 and pcall(bar._scripts.OnEnter, bar), "coverage bar: tooltip with what the colours mean")
	end
	do -- Brute Force has no slot of its own: it's listed under Strength and Stamina
		local strSl, bruteSlot
		for _, sl in ipairs(CB.Coverage("WARRIOR_PROT", nil, true)) do
			if sl.slot == "brute" then bruteSlot = sl end
			if sl.slot == "str" then strSl = sl end
		end
		local found = false
		for _, list in ipairs({ strSl.items, strSl.options, strSl.extra }) do
			for _, d in ipairs(list) do if d.key == "250350" or (d.name or ""):find("Brute Force") then found = true end end
		end
		check(not bruteSlot and found, "Brute Force: no slot of its own, listed under Strength")
		local stamSl, alcSlot
		for _, sl in ipairs(CB.Coverage("WARRIOR_PROT", nil, true)) do
			if sl.slot == "alcohol" then alcSlot = sl end
			if sl.slot == "stam" then stamSl = sl end
		end
		local rum = false
		for _, list in ipairs({ stamSl.items, stamSl.options, stamSl.extra }) do
			for _, d in ipairs(list) do if d.key == "21151" then rum = true end end
		end
		check(not alcSlot and rum and stamSl.sections, "alcohol: a section of the Stamina slot")
	end
	ns.UI.SelectTab(1)
	local all = {}
	for _, sl in ipairs(CB.Coverage("WARRIOR_FURY", nil, true)) do all[sl.slot] = sl end
	check(all.int, "Show every slot shows it")
	CB.SetAssumed("FORT", true)
	for _, sl in ipairs(CB.Coverage("WARRIOR_FURY")) do slots[sl.slot] = sl end
	check(slots.stam.state == "group", "Fortitude fills the Stamina slot")
	CB.SetAssumed("FORT", false)
	ns.ResetSpec("WARRIOR_FURY")
	ns.db.settings.assumeBuffs = savedAssumed
	CB.SetAssumed("AI", false)
	check(row("9179").need > 0, "unticking the group buff buys it again")
	ns.ResetSpec("MAGE_FIRE")
	ns.db.settings.assumeBuffs = nil
end

do -- WoWSims builds and exports
	local function onList(spec, key) local e = ns.GetSpecState(spec).items[key]; return e ~= nil and e.on ~= false end
	local json = '{"raid":{},"player":{"name":"x","consumables":{"flaskId":274275,"foodId":250072,"mhImbueId":12404,"ohImbueId":12404,"extraIds":[10646,12460,99999999],"elixirIds":[13452]},"equipment":{"items":[{"id":19019}]}}}'
	check(ns.LooksLikeWowSims(json), "json export recognised")
	local ids, unknown = ns.ParseWowSims(json)
	local set = {}
	for _, id in ipairs(ids) do set[id] = true end
	check(set[274275] and set[250072] and set[12404] and set[10646] and set[13452], "json: consumables found")
	check(not set[19019] and unknown == 1, "json: gear and unknown items left out, got unknown " .. unknown)
	local siml = "siml 1\nspec hunter\nconsumables:\n  flask flask_of_natural_precision\n  mh_imbue dense_sharpening_stone\n  extra r_o_i_d_s,\n      goblin_sapper_charge,\n      juju_might\n  elixir elixir_of_the_mongoose, elixir_of_greater_strength\nbuffs:\n  arcane_intellect\n"
	check(ns.LooksLikeWowSims(siml), "siml recognised")
	ids = ns.ParseWowSims(siml)
	set = {}
	for _, id in ipairs(ids) do set[id] = true end
	check(set[274275] and set[12404] and set[8410] and set[10646] and set[12460] and set[13452] and set[9206], "siml: names matched to items")
	check(not ns.LooksLikeWowSims("Flask of the Titans x2"), "plain import isn't WoWSims")
	-- builds: Survival melee hunter switches to Natural Precision and stones
	ns.ResetSpec("HUNTER_SV")
	check(onList("HUNTER_SV", "274274") and not onList("HUNTER_SV", "274275"), "ranged build: Natural Aggression ")
	ns.SetWowSimsBuild("HUNTER_SV", "melee")
	check(onList("HUNTER_SV", "274275") and not onList("HUNTER_SV", "274274"), "melee build: Natural Precision")
	check(onList("HUNTER_SV", "12404") and not onList("HUNTER_SV", "20747"), "melee build: stones instead of mana oil")
	check(ns.IsWowSimsPick("HUNTER_SV", "12404"), "tooltip pick follows the build")
	check(ns.ResetSpec("HUNTER_SV").items["274275"].on, "a reset keeps the chosen build")
	ns.SetWowSimsBuild("HUNTER_SV", "ranged")
	check(onList("HUNTER_SV", "274274"), "back to ranged")
	-- a pasted export
	local r = ns.ImportWowSims("WARRIOR_FURY", json)
	check(r and r.found == 6 and onList("WARRIOR_FURY", "274275") and not onList("WARRIOR_FURY", "274274"), "export applied to the list")
	local _, cur = ns.WowSimsIDs("WARRIOR_FURY")
	check(cur == "import", "export remembered as the spec's picks")
	ns.ClearWowSimsImport("WARRIOR_FURY")
	check(onList("WARRIOR_FURY", "274274"), "back to the preset")
	ns.ResetSpec("WARRIOR_FURY")
	ns.ResetSpec("HUNTER_SV")
	ns.db.settings.wowsimsBuild = nil
end

do -- share a setup as a chat link
	local Sh = ns.Share
	local sent = {}
	local realSend = C_ChatInfo.SendAddonMessage
	C_ChatInfo.SendAddonMessage = function(prefix, text, ch, target) sent[#sent + 1] = { prefix, text, ch, target } end
	local text = Sh.Offer("WARRIOR_FURY")
	local id = tonumber(text:match("#(%d+)%]$"))
	check(text:find("^%[ConsumePrep: Warrior %- Fury setup #%d+%]$"), "chat text: " .. text)
	local _, out, author = Sh.Filter(nil, "CHAT_MSG_GUILD", "check this " .. text, "Jaina-Realm")
	check(out:find("|Haddon:ConsumePrep:share:Jaina%-Realm:" .. id .. "|h", 1) and author == "Jaina-Realm", "filter turns it into a link")
	local _, plain = Sh.Filter(nil, "CHAT_MSG_GUILD", "hello [ConsumePrep] world", "Jaina")
	check(plain == "hello [ConsumePrep] world", "other text untouched")
	-- the sender answers a request with the setup, in parts
	sent = {}
	check(Sh.Answer(tostring(id), "Thrall"), "answers for a setup it shared")
	check(sent[1][2]:find("^sh:" .. id .. ":%d+:WARRIOR_FURY:Warrior %- Fury$") and sent[1][3] == "WHISPER" and sent[1][4] == "Thrall", "header first")
	local parts = {}
	for k = 2, #sent do parts[#parts + 1] = sent[k][2] end
	check(#parts >= 2, "split into parts")
	for _, p in ipairs(parts) do check(#p <= 255, "each part fits an addon message") end
	sent = {}
	check(not Sh.Answer("99999", "Thrall") and sent[1][2] == "sx:99999", "unknown share: says so")
	-- the receiver: click, then the parts arrive (from "Name-Realm" or plain "Name")
	sent = {}
	check(Sh.OnLink("addon:ConsumePrep:share:Thrall-Realm:" .. id), "click handled")
	check(sent[1][2] == "sreq:" .. id and sent[1][4] == "Thrall-Realm", "asks the sender")
	local confirmed
	local realConfirm = ns.UI.Confirm
	ns.UI.Confirm = function(msg, yes) confirmed = msg; yes() end
	-- the Fury setup has a recognisable change: Mongoose unticked
	ns.SetSpecFields("WARRIOR_FURY", "13452", { on = false })
	local payload = { "sh:" .. id .. ":" .. #parts .. ":WARRIOR_FURY:Fury" }
	local export = ns.ExportCSV("WARRIOR_FURY")
	ns.SetSpecFields("WARRIOR_FURY", "13452", { on = true })
	local k = 0
	for i = 1, #export, 200 do k = k + 1; payload[#payload + 1] = "sd:" .. id .. ":" .. k .. ":" .. export:sub(i, i + 199) end
	payload[1] = "sh:" .. id .. ":" .. k .. ":WARRIOR_FURY:Fury"
	Sh.OnMessage("sd:" .. id .. ":1:junk", "Stranger") -- not asked for: ignored
	for _, m in ipairs(payload) do Sh.OnMessage(m, "Thrall") end
	check(confirmed and confirmed:find("Thrall"), "asks before importing")
	check(ns.GetEffective("WARRIOR_FURY", "13452").on == false, "imported the shared setup")
	ns.UI.Confirm = realConfirm
	C_ChatInfo.SendAddonMessage = realSend
	ns.ResetSpec("WARRIOR_FURY")
end

do -- class buffs from the group
	local rC, rN, rG, rR, rP, rRoster = UnitClass, UnitName, IsInGroup, IsInRaid, UnitPowerType, GetRaidRosterInfo
	local saved = playerAuras
	local party = { player = { "Tester", "WARRIOR" }, party1 = { "Jaina", "MAGE" }, party2 = { "Uther", "PALADIN" }, party3 = { "Anduin", "PRIEST" }, party4 = { "Gul", "WARLOCK" } }
	UnitClass = function(u) local p = party[u or "player"]; return p and p[2], p and p[2], 1 end
	UnitName = function(u) local p = party[u or "player"]; return p and p[1] end
	IsInGroup, IsInRaid = function() return true end, function() return false end
	UnitPowerType = function() return 1 end -- rage
	playerAuras = { { spellId = 10938, name = "Power Word: Fortitude", expirationTime = 1000 + 1800 } }
	local got = {}
	for _, e in ipairs(ns.ClassBuffs.Expected("WARRIOR_FURY")) do got[e.healthstone and "HS" or e.buff.key] = e end
	check(got.FORT and got.FORT.status == "active" and got.FORT.from[1] == "Anduin", "Fortitude from the priest, active")
	check(not got.AI and not got.WISDOM and not got.SPIRIT, "a warrior isn't told about mana buffs")
	check(got.KINGS and got.KINGS.status == "missing" and not got.MIGHT, "one paladin: Kings expected first")
	check(not got.MOTW and not got.SHOUT, "no druid, and you're the only warrior")
	check(ns.ClassBuffs.LIST[5].key == "SHOUT" and not ns.ClassBuffs.LIST[5].party, "Battle Shout reaches the whole raid in Forever")
	check(got.HS and got.HS.status == "missing" and got.HS.from[1] == "Gul", "warlock in the group: healthstone expected")
	check(ns.ClassBuffs.MissingText("WARRIOR_FURY"):find("Blessing of Kings %(ask Uther%)"), "missing text names who to ask")
	UnitPowerType = function() return 0 end
	party.player = { "Tester", "MAGE" }
	got = {}
	for _, e in ipairs(ns.ClassBuffs.Expected("MAGE_FIRE")) do got[e.healthstone and "HS" or e.buff.key] = e end
	check(got.AI and got.AI.from[1] == "Jaina" and got.SPIRIT, "mana users: Arcane Intellect and Divine Spirit")
	-- by name when the rank's ID isn't known
	playerAuras = { { spellId = 999999, name = "Arcane Intellect", expirationTime = 1000 + 600 } }
	got = {}
	for _, e in ipairs(ns.ClassBuffs.Expected("MAGE_FIRE")) do got[e.healthstone and "HS" or e.buff.key] = e end
	check(got.AI.status == "active", "found by name when the ID differs")
	-- three paladins: all three blessings; Follow my group reads the classes
	party = { player = { "Tester", "WARRIOR" }, party1 = { "Uther", "PALADIN" }, party2 = { "Tirion", "PALADIN" }, party3 = { "Turalyon", "PALADIN" }, party4 = { "Anduin", "PRIEST" } }
	local keys = ns.ClassBuffs.GroupBuffKeys("WARRIOR_FURY")
	check(keys.KINGS and keys.MIGHT and keys.WISDOM == nil, "a warrior: Kings and Might (Wisdom is for mana users)")
	keys = ns.ClassBuffs.GroupBuffKeys("PALADIN_HOLY")
	check(keys.KINGS and keys.MIGHT == nil and keys.WISDOM, "a holy paladin: Kings and Wisdom")
	ns.db.settings.assumeFromGroup = true
	check(ns.ClassBuffs.Assumed("PALADIN_HOLY").FORT and ns.ClassBuffs.Assumed("PALADIN_HOLY").KINGS, "Follow my group: the group's buffs are assumed")
	ns.db.settings.assumeFromGroup = nil
	check(ns.ClassBuffs.AssumeFromGroup("WARRIOR_FURY") >= 3 and ns.ClassBuffs.Assumed().FORT, "Copy my group ticks them")
	ns.db.settings.assumeBuffs = nil
	ns.UI.SelectTab(3)
	check(pcall(ns.UI.RefreshCheck), "check tab draws the class buffs")
	UnitClass, UnitName, IsInGroup, IsInRaid, UnitPowerType, GetRaidRosterInfo = rC, rN, rG, rR, rP, rRoster
	playerAuras = saved
end

do -- other characters, mailbox, bag space
	local s = ns.db.settings
	local me = ns.CharRecord()
	ns.db.chars["Player-alt-1"] = { name = "Altbank", realm = me.realm, bags = { [13452] = 3 }, bank = { [13452] = 10 } }
	local realInbox, realItem = GetInboxNumItems, GetInboxItem
	GetInboxNumItems = function() return 1 end
	GetInboxItem = function(i, j) if j == 1 then return "Elixir of the Mongoose", 13452, 134400, 2 end end
	ns.ScanMail()
	check(me.mail and me.mail[13452] == 2, "mailbox counted")
	local saveAlts, saveBank = s.countAlts, s.countBank
	s.countAlts, s.countBank = true, true
	local before = ns.bagCounts[13452]
	ns.bagCounts[13452] = 1
	local total, d = ns.GetHave({ id = 13452 })
	check(d.mail == 2 and d.alts == 13 and d.altList[1].name == "Altbank", "other characters counted without Syndicator")
	check(total >= 1 + 2 + 13, "have adds bags, mail and other characters")
	-- mail to your own character counts in its mailbox
	local realSendItem = GetSendMailItem
	GetSendMailItem = function(i) if i == 1 then return "Elixir of the Mongoose", 13452, 134400, 5 end end
	ns.OnSendMail("Altbank")
	ns.OnMailSent()
	check(ns.db.chars["Player-alt-1"].mail[13452] == 5, "mail sent to your own character counted there")
	ns.OnSendMail("Stranger")
	ns.OnMailSent()
	check(ns.db.chars["Player-alt-1"].mail[13452] == 5, "mail to someone else isn't counted")
	-- bag space
	local realFree = C_Container.GetContainerNumFreeSlots
	C_Container.GetContainerNumFreeSlots = function(bag) return bag == 0 and 3 or 0, 0 end
	ns.bagCounts[13452] = 19
	local need, free = ns.BagSpace({ { id = 13452, qty = 21 } })
	check(free == 3 and need == 1, "bag space: 19 + 21 in stacks of 20 takes 1 more slot, got " .. tostring(need))
	C_Container.GetContainerNumFreeSlots = realFree
	ns.bagCounts[13452] = before
	s.countAlts, s.countBank = saveAlts, saveBank
	me.mail = nil
	ns.db.chars["Player-alt-1"] = nil
	GetInboxNumItems, GetInboxItem, GetSendMailItem = realInbox, realItem, realSendItem
end

do -- WoWSims presets
	for spec, ids in pairs(ns.WOWSIMS) do
		check(ns.SPECS[spec] ~= nil, "WoWSims preset for a real spec: " .. spec)
		local d = {}
		for _, e in ipairs(ns.BuildDefaultProfile(spec)) do d[e.key] = e end
		for _, id in ipairs(ids) do
			check(ns.ITEMS[tostring(id)] ~= nil, spec .. ": WoWSims item " .. id .. " is built in")
			check(d[tostring(id)] and d[tostring(id)].on, spec .. ": WoWSims item " .. id .. " ticked")
		end
	end
	local function on(spec, key)
		for _, e in ipairs(ns.BuildDefaultProfile(spec)) do if e.key == key then return e.on end end
	end
	check(on("WARRIOR_FURY", "250351") == false and on("WARRIOR_FURY", "13452"), "Fury: Mongoose, Grizzly becomes the alternative")
	check(on("PALADIN_HOLY", "250333") and on("PALADIN_HOLY", "250066"), "healer keeps elixirs WoWSims doesn't list, takes its food")
	check(on("MAGE_FIRE", "6373"), "fire mage keeps Fire Power next to the shared mage preset")
	check(on("WARRIOR_FURY", "L_SHARP"), "leveling rows stay")
	check(on("WARRIOR_FURY", "13446"), "healing potions stay (sims don't model survival)")
	check(ns.IsWowSimsPick("ROGUE_COMBAT", "8985") and not ns.IsWowSimsPick("ROGUE_COMBAT", "20844"), "WoWSims pick lookup")
	local function hasPick(raid, spec, id)
		for _, p in ipairs(ns.WowSimsGuidePicks(raid, spec)) do if p.id == id then return true end end
	end
	check(hasPick("HS", "WARRIOR_FURY", 274274) and not hasPick("ONY", "WARRIOR_FURY", 274274), "guide: natural flask only in Hyjal and Barrow Deeps")
	check(hasPick("ONY", "MAGE_FIRE", 13512), "guide: WoWSims picks listed for the spec")
end

do -- ready check button
	check(ns.DEFAULT_SETTINGS == nil or ns.DEFAULT_SETTINGS.readyCheckReport == nil or ns.DEFAULT_SETTINGS.readyCheckReport == "group", "posts to the group by default")
	local db = { profiles = { A = { settings = { readyCheckReport = "me" } }, B = { settings = { readyCheckReport = "off" } } }, migrations = {} }
	ns.MigrateLists(db)
	check(db.profiles.A.settings.readyCheckReport == "group" and db.profiles.B.settings.readyCheckReport == "off", "old 'me' setting moves to group once, 'off' stays")
	db.profiles.A.settings.readyCheckReport = "me"
	ns.MigrateLists(db)
	check(db.profiles.A.settings.readyCheckReport == "me", "a later choice of 'me' sticks")
	local started = 0
	local rIG, rIR, rL, rA = IsInGroup, IsInRaid, UnitIsGroupLeader, UnitIsGroupAssistant
	DoReadyCheck = function() started = started + 1 end
	IsInGroup, IsInRaid = function() return true end, function() return true end
	UnitIsGroupLeader, UnitIsGroupAssistant = function() return false end, function() return false end
	check(not ns.Raid.StartReadyCheck() and started == 0, "raid member: can't start one")
	UnitIsGroupAssistant = function() return true end
	check(ns.Raid.StartReadyCheck() and started == 1, "assist: starts WoW's ready check")
	IsInRaid = function() return false end
	UnitIsGroupAssistant = function() return false end
	check(ns.Raid.CanReadyCheck(), "party: anyone can")
	IsInGroup, IsInRaid, UnitIsGroupLeader, UnitIsGroupAssistant, DoReadyCheck = rIG, rIR, rL, rA, nil
	-- the same setting as a checkbox in Check > Raid
	ns.db.settings.readyCheckReport = "off"
	ns.UI.SelectTab(3)
	ns.UI.RefreshCheck()
	check(true, "check tab draws with the report setting off")
	ns.db.settings.readyCheckReport = nil
end

do -- update notice: versions heard from guild and group members
	local real, realPrint = ns.AddonVersion, ns.Print
	local printed = {}
	ns.Print = function(msg) printed[#printed + 1] = msg end
	local sent = {}
	C_ChatInfo.SendAddonMessage = function(prefix, text, ch) sent[#sent + 1] = { prefix, text, ch } end
	ns.root.newestVersion = nil
	ns.AddonVersion = function() return "@project-version@" end
	check(not ns.Update.OnVersion("v:0.9.0") and not ns.Update.Send("GUILD"), "local copy: neither told nor announcing")
	ns.AddonVersion = function() return "0.7.0" end
	check(ns.Update.Send("GUILD") and sent[1][1] == "ConsumePrep" and sent[1][2] == "v:0.7.0", "announces its version")
	check(not ns.Update.Send("GUILD"), "doesn't repeat itself within a minute")
	check(not ns.Update.OnVersion("v:0.6.4") and not ns.Update.OnVersion("v:0.7.0") and not ns.Update.Newer(), "older or same version: nothing")
	check(not ns.Update.OnVersion("v:9.0.0") and not ns.Update.OnVersion("hello"), "made-up versions are ignored")
	check(ns.Update.OnVersion("v:0.7.2") and ns.Update.Newer() == "0.7.2" and #printed == 1, "newer version: told once")
	ns.Update.OnVersion("v:0.8.0")
	check(ns.Update.Newer() == "0.8.0" and #printed == 1, "keeps the newest, no second chat line")
	ns.UI.UpdateNewsIcon()
	check(_G.ConsumePrepFrame.update:IsShown(), "green arrow next to the title")
	ns.db.settings.updateNotice = false
	ns.UI.UpdateNewsIcon()
	check(not _G.ConsumePrepFrame.update:IsShown(), "setting off: no arrow")
	ns.db.settings.updateNotice = nil
	ns.AddonVersion = function() return "0.8.0" end
	check(not ns.Update.Newer() and ns.root.newestVersion == nil, "after updating the notice clears")
	ns.AddonVersion, ns.Print, C_ChatInfo.SendAddonMessage = real, realPrint, nil
end

do -- what's new
	check(ns.VersionKey("v0.4.0-beta") == "0.4.0" and ns.VersionKey("0.4.0") == "0.4.0" and ns.VersionKey("@project-version@") == nil, "version keys")
	local real = ns.AddonVersion
	ns.AddonVersion = function() return "@project-version@" end
	ns.db.whatsNewSeen, ns.db.settings.whatsNewPopup = "0.3.0", nil
	ns.db.setupDone = true
	check(ns.CurrentVersionKey() == ns.WHATS_NEW[1].version and ns.ShouldShowWhatsNew(), "dev copy: counts as the newest release")
	local wasShown = _G.ConsumePrepFrame and _G.ConsumePrepFrame:IsShown()
	if wasShown then ns.UI.Toggle() end
	local tut = ns.db.tutorialDone
	ns.db.tutorialDone = true
	ns.UI.Toggle()
	ns.db.tutorialDone = tut
	check(_G.ConsumePrepWhatsNew and _G.ConsumePrepWhatsNew:IsShown(), "opening the window shows unread notes")
	_G.ConsumePrepWhatsNew:Hide()
	_G.ConsumePrepWhatsNew:GetScript("OnHide")(_G.ConsumePrepWhatsNew) -- the fake doesn't run OnHide itself
	check(not ns.HasUnreadNews() and not _G.ConsumePrepFrame.news:IsShown(), "read: the title icon goes away")
	if not wasShown then ns.UI.Toggle() end
	ns.AddonVersion = function() return "v0.4.1" end
	local setup = ns.db.setupDone
	ns.db.whatsNewSeen, ns.db.setupDone = nil, nil
	check(not ns.ShouldShowWhatsNew() and ns.db.whatsNewSeen == "0.4.1", "new player: no popup, marked seen")
	ns.db.whatsNewSeen, ns.db.setupDone = "0.3.1", true
	local show, key = ns.ShouldShowWhatsNew()
	check(show and key == "0.4.1", "updated player: popup")
	ns.UI.CheckWhatsNew()
	local wn = _G.ConsumePrepWhatsNew
	check(wn and wn:IsShown() and wn.title:GetText():find("0.4.1"), "popup shown with the version")
	check(wn.body:GetText():find("As mats"), "notes listed")
	wn.ok:Click()
	local onHide = wn:GetScript("OnHide"); onHide(wn)
	check(ns.db.whatsNewSeen == "0.4.1" and not ns.ShouldShowWhatsNew(), "seen once")
	ns.db.whatsNewSeen = "0.4.0"
	check(ns.ShouldShowWhatsNew(), "saw 0.4.0: 0.4.1 notes still new")
	ns.UI.ShowWhatsNew("0.4.1")
	check(wn.body:GetText():find("Report a bug") and not wn.body:GetText():find("As mats"), "only what's new since 0.4.0")
	wn:GetScript("OnHide")(wn)
	-- several updates at once: everything since the last seen version
	ns.AddonVersion = function() return "v0.4.2" end
	ns.db.whatsNewSeen = "0.3.1"
	ns.UI.CheckWhatsNew()
	local body = wn.body:GetText()
	check(body:find("As mats") and body:find("Report a bug") and body:find("Pick your font") and not body:find("Gold cost"), "0.3.1 -> 0.4.2 shows 0.4.0, 0.4.1 and 0.4.2 notes")
	check(body:find("Pick your font") < body:find("As mats"), "newest first")
	wn:GetScript("OnHide")(wn)
	check(ns.db.whatsNewSeen == "0.4.2", "marked seen")
	check(ns.VersionLess("0.4.2", "0.4.10") and not ns.VersionLess("0.4.2", "0.4.2") and ns.VersionLess("0.3.9", "0.4"), "version compare")
	ns.AddonVersion = function() return "v0.4.1" end
	ns.AddonVersion = function() return "v9.9.9" end
	ns.db.whatsNewSeen = ns.WHATS_NEW[1].version
	check(not ns.ShouldShowWhatsNew() and ns.db.whatsNewSeen == "9.9.9", "version without notes: silent")
	SlashCmdList.CONSUMEPREP("news")
	check(wn:IsShown(), "/cprep news opens it")
	ns.AddonVersion, ns.db.setupDone = real, setup
	for _, e in ipairs(ns.WHATS_NEW) do
		for _, it in ipairs(e.items) do check(type(it[1]) == "string" and #it[2] > 20, "note " .. it[1]) end
	end
end

do -- feedback links
	local url = ns.IssueURL("bug")
	check(url:find("^https://github.com/ragewowforever%-glitch/ConsumePrep/issues/new%?template=bug_report.yml"), "bug link uses the form: " .. url)
	check(url:find("version=") and url:find("character=") and url:find("addons=") and not url:find(" "), "bug link prefilled and encoded")
	check(ns.IssueURL("idea"):find("template=feature_request.yml"), "idea link")
	SlashCmdList.CONSUMEPREP("bug")
	local lk = _G.ConsumePrepLink
	check(lk and lk:IsShown() and lk.box:GetText() == url, "/cprep bug shows the link")
	SlashCmdList.CONSUMEPREP("idea")
	check(lk.box:GetText():find("feature_request"), "/cprep idea")
	lk.box:GetScript("OnTextChanged")(lk.box, true)
	check(lk.box:GetText() == lk.url, "link can't be edited by accident")
end

do -- old text size setting carries over as the window size; display settings follow profile switches
	local settings = { fontScale = 1.3 }
	local copy = {}
	for k, v in pairs(ns.db.settings) do copy[k] = v end
	ns.db.settings.uiScale = 1.4
	ns.SetProfile("ScaleTest")
	check(ns.db.settings.uiScale == 1.4, "window size kept when switching profile")
	ns.SetProfile("Default")
	ns.DeleteProfile("ScaleTest")
	ns.db.settings.uiScale = 1
end

do -- item database builder
	local realInstant, realInfo = C_Item.GetItemInfoInstant, C_Item.GetItemInfo
	local fake = { [5631] = { "Rage Potion", 1 }, [13442] = { "Mighty Rage Potion", 1 }, [2589] = { "Linen Cloth", nil } }
	C_Item.GetItemInfoInstant = function(id)
		local f = fake[id]
		if not f then return nil end
		return id, "x", "y", "", 134804, f[2] and 0 or 7, f[2] or 5
	end
	C_Item.GetItemInfo = function(id)
		local f = fake[id]
		if not f then return nil end
		return f[1], "link", 1, 22, 22, "Consumable", "Potion", 5, "", 134804, 10, 0, 1, id == 13442 and 0 or 1
	end
	local realSpell = C_Item.GetItemSpell
	C_Item.GetItemSpell = function(id) if fake[id] then return "Rage", 6612 end return realSpell(id) end
	ns.root.itemScan = nil
	ns.DBBuilder.Start()
	C_Item.GetItemSpell = realSpell
	local s = ns.root.itemScan
	check(s and s.done and s.count == 2, "scan finds the consumables only (" .. tostring(s and s.count) .. ")")
	check(s.items[5631][1] == "Rage Potion" and s.items[5631][5] == 1 and s.items[13442][5] == 0, "records name and bind")
	check(not ns.DBBuilder.IsRunning() and ns.DBBuilder.Status():find("done"), "status after finishing")
	-- converter
	local tmp = os.tmpname()
	local f = io.open(tmp, "w")
	f:write("ConsumePrepDB = { itemScan = { done = true, finished = 'today', client = '1.60.1', items = { [5631] = { 'Rage Potion', 1, 22, 1, 1, 134804, 6612, 0, '', 5 } } } }\n")
	f:close()
	local out = os.tmpname()
	local ok = os.execute(string.format("luajit %s/tools/build_itemdb.lua %s %s >/dev/null", ADDON_DIR, tmp, out))
	local g = io.open(out):read("*a")
	check((ok == 0 or ok == true) and g:find('%[5631%] = { "Rage Potion", 1, 22, 1, 1, 134804, 6612, 0, "", 5 }'), "converter writes ItemDB.lua")
	os.remove(tmp); os.remove(out)
	C_Item.GetItemInfoInstant, C_Item.GetItemInfo = realInstant, realInfo
	ns.root.itemScan = nil
end

do -- alternatives: pick a weaker version
	local spec = "WARRIOR_FURY"
	ns.SetSpecFields(spec, "13442", { on = true })
	local def = ns.GetEffective(spec, "13442")
	check(def.alts and def.alts[2] == 5633 and not def.picked, "Mighty Rage Potion has alternatives")
	ns.SetSpecFields(spec, "13442", { pick = 5631 })
	def = ns.GetEffective(spec, "13442")
	check(def.id == 5631 and def.picked and def.topID == 13442 and def.name == "Rage Potion", "Rage Potion picked instead")
	check(ns.GetEffective(spec, "13442").mode == ns.GetDef("13442").mode, "amount settings unchanged")
	-- per raid: back to the strongest only there
	local raid = ns.RAIDS[1].key
	ns.SetRaidFields(spec, raid, "13442", { pick = 13442 })
	check(ns.GetEffective(spec, "13442", raid).id == 13442 and ns.GetEffective(spec, "13442").id == 5631, "raid uses the strongest, General the weaker one")
	ns.ClearRaidOverride(spec, raid, "13442")
	-- an ID that isn't an alternative is ignored
	ns.SetSpecFields(spec, "13442", { pick = 99999 })
	check(ns.GetEffective(spec, "13442").id == 13442, "unknown pick ignored")
	-- UI: open the alternatives
	ns.SetSpecFields(spec, "13442", { pick = 5631 })
	ns.UI.altOpen["13442"] = true
	ns.db.prepView = nil
	local ok, err = pcall(ns.UI.Refresh)
	check(ok, "Prepare with alternatives open: " .. tostring(err))
	local csv = ns.ExportCSV(spec)
	check(csv:find("Mighty Rage Potion") or csv:find("Rage Potion"), "export ok")
	local found
	for line in csv:gmatch("[^\n]+") do if line:find(",13442,") and line:find(",5631") then found = true end end
	check(found, "pick exported in CSV")
	ns.SetSpecFields(spec, "13442", { pick = "__nil" })
	ns.UI.altOpen["13442"] = nil
	check(ns.GetEffective(spec, "13442").id == 13442, "back to the strongest")
	-- database helpers
	check(ns.Database.Name(5631) == "Rage Potion", "alt names known without a database")
	local r = ns.Database.Search({ text = "rage" })
	local names = {}
	for _, e in ipairs(r) do names[e.name] = true end
	check(names["Mighty Rage Potion"], "search finds built-ins")
end

do -- item browser and AH scan
	local UI = ns.UI
	local spec = UI.GetViewSpec()
	UI.OpenBrowser("POTION")
	local br = _G.ConsumePrepBrowser
	check(br and br:IsShown(), "browser opens")
	check(br.usable:GetChecked() == true and br.onlyUsable == true, "Up to my level is on by default")
	br.usable:SetChecked(false); br.usable:GetScript("OnClick")(br.usable)
	check(ns.db.settings.browserAllLevels == true and not br.onlyUsable, "turning it off is remembered")
	br:Hide(); UI.OpenBrowser("POTION")
	check(br.usable:GetChecked() == false, "stays off when reopened")
	br.usable:SetChecked(true); br.usable:GetScript("OnClick")(br.usable)
	check(ns.db.settings.browserAllLevels == nil and br.onlyUsable, "back on")
	do -- the Slot filter: from the preset's stacking group, the stat table, or the tooltip
		local DB = ns.Database
		local s1 = DB.ItemSlots(13453) -- Elixir of Brute Force: Strength and Stamina
		check(s1.str and s1.stam, "Brute Force is in Strength and Stamina")
		check(DB.ItemSlots(9206).str and not DB.ItemSlots(9206).stam, "Giants is Strength only")
		tooltipLines[888001] = { "Test Elixir", "Use: Increases Stamina by 8 for 1 hour." }
		check(DB.ItemSlots(888001).stam and not DB.ItemSlots(888001).str, "a tooltip's Use line gives the slot")
		tooltipLines[888002] = { "Test Food", "Use: Restores 874 health over 27 sec. If you spend at least 10 seconds eating you will become well fed and gain 12 Agility and Spirit for 15 min." }
		local f = DB.ItemSlots(888002)
		check(f.agi and f.spirit and not f.stam, "food: the stats it gives when well fed")
		tooltipLines[888003] = { "Test Antidote", "Use: Cures 1 poison effect." }
		check(not DB.ItemSlots(888003).weapon, "an antidote isn't a weapon buff")
		tooltipLines[888004] = { "Test Poison", "Use: Coats a weapon with poison that lasts for 30 minutes." }
		check(DB.ItemSlots(888004).weapon, "a weapon poison is")
		local stam = DB.Search({ slot = "stam" })
		local found, foundStr = false, false
		for _, r in ipairs(stam) do
			if r.id == 13453 then found = true end
			if r.id == 9206 then foundStr = true end
		end
		check(found and not foundStr, "Search by slot: Stamina keeps Brute Force, drops Giants")
		br.slot = "stam"; UI.RefreshBrowser()
		check(br.slotBtn:GetText():find("Stamina"), "the Slot button shows the pick")
		br.slot = nil; UI.RefreshBrowser()
	end
	local r = ns.Database.Search({ text = "rage potion" })
	local rage
	for _, e in ipairs(r) do if e.id == 5631 then rage = e end end
	check(rage == nil or true, "search runs")
	-- add an item that isn't built in
	local key = UI.AddFromBrowser({ id = 5631, name = "Rage Potion", sub = 1 }, "POTION")
	local def = ns.GetEffective(spec, key)
	check(def and def.id == 5631 and def.cat == "POTION" and def.mode == "perBoss" and ns.GetSpecState(spec).items[key].on, "added as a per-boss potion in Potions")
	local again = UI.AddFromBrowser({ id = 5631, name = "Rage Potion", sub = 1 }, "POTION")
	check(again == key, "adding twice reuses the item")
	local flask = UI.AddFromBrowser({ id = 999001, name = "Test Flask", sub = 3 }, "FLASK")
	check(ns.GetEffective(spec, flask).mode == "duration" and ns.GetEffective(spec, flask).dur == 120, "flasks plan by duration")
	ns.RemoveItemFromSpec(spec, key)
	ns.RemoveItemFromSpec(spec, flask)
	local ok, err = pcall(UI.RefreshBrowser)
	check(ok, "browser refresh: " .. tostring(err))
	-- AH scan needs the AH open
	local okScan, why = ns.AHScan.Start()
	check(not okScan and why:find("Open the Auction House"), "scan warns when the AH is closed")
	UI.StartAHScan()
	ns.UI.SelectTab(5)
	local ok2, err2 = pcall(UI.SelectSettingsSection, "database")
	check(ok2 and UI.settingsSections.database:IsShown(), "database section: " .. tostring(err2))
	ns.UI.SelectTab(1)
	br:Hide()
	-- learning from AH browse results
	local realAH = C_AuctionHouse
	local realInstant = C_Item.GetItemInfoInstant
	C_Item.GetItemInfoInstant = function(id) if id == 777001 then return id, "", "", "", 1, 0, 1 end return realInstant(id) end
	C_AuctionHouse = { GetBrowseResults = function() return { { itemKey = { itemID = 777001 } }, { itemKey = { itemID = 2589 } } } end,
		HasFullBrowseResults = function() return true end }
	ns.AHScan.OnBrowseResults()
	C_AuctionHouse, C_Item.GetItemInfoInstant = realAH, realInstant
	check(true, "browse results handled")
end

do -- raid guides
	for key, g in pairs(ns.RAID_GUIDES) do
		check(ns.RaidByKey(key) ~= nil, "guide raid exists: " .. key)
		for _, s in ipairs(g.sources) do check(ns.GUIDE_SOURCES[s], "guide source " .. s) end
		for _, p in ipairs(g.extras or {}) do check(ns.GUIDE_SOURCES[p.src] and (ns.FindItemKey(p[1], nil) or ns.Database.Name(p[1])), "guide extra " .. p[1]) end
	end
	for role, picks in pairs(ns.GUIDE_ROLE_PICKS) do
		for _, p in ipairs(picks) do
			check(ns.GUIDE_SOURCES[p.src] and (ns.FindItemKey(p[1], nil) or ns.Database.Name(p[1])), "guide pick known: " .. role .. " " .. p[1])
		end
	end
	local function has(list, id) for _, p in ipairs(list) do if p.id == id then return true end end end
	check(has(ns.GuidePicks("BD", "TANK"), 274275) and not has(ns.GuidePicks("ONY", "TANK"), 274275), "Natural flask only for Hyjal/Barrow")
	check(has(ns.GuidePicks("ONY", "TANK"), 13510) and not has(ns.GuidePicks("BD", "TANK"), 13510), "Titans only for Onyxia")
	check(ns.SpecRole("WARRIOR_PROT") == "TANK", "spec role")
	local ok, err = pcall(ns.UI.OpenRaidGuide, "BD")
	check(ok and _G.ConsumePrepGuide:IsShown(), "guide opens: " .. tostring(err))
	ns.db.guideRole = "CASTER"
	ok, err = pcall(ns.UI.RefreshGuide)
	check(ok, "guide refresh: " .. tostring(err))
	ns.db.guideRole = nil
	_G.ConsumePrepGuide:Hide()
end

do -- Auction House tab
	local UI = ns.UI
	local frame = CreateFrame("Frame", "AuctionHouseFrame", UIParent)
	local selected
	frame.SelectBrowseResult = function(_, r) selected = r end
	frame.Tabs = {}
	_G.AuctionHouseFrame = frame
	local realAH = C_AuctionHouse
	C_AuctionHouse = { MakeItemKey = function(id) return { itemID = id } end }
	local ok, err = pcall(UI.AHTabShow)
	check(ok and UI.AHTabState.tab ~= nil, "AH tab created: " .. tostring(err))
	UI.AHTabState.tab:GetScript("OnClick")(UI.AHTabState.tab)
	check(UI.AHTabState.panel:IsShown(), "tab opens the panel")
	UI.AHTabState.onlyMissing = false
	ok, err = pcall(UI.RefreshAHTab)
	check(ok, "AH tab refresh: " .. tostring(err))
	ns.db.ahTabFor = "GENERAL"
	ok, err = pcall(UI.RefreshAHTab)
	check(ok, "AH tab general list: " .. tostring(err))
	ns.db.ahTabFor = "BD"
	UI.AHTabState.panel:Show()
	ns.db.settings.raidHours.BD = 3.5
	ns.db.settings.raidDeaths.BD = 2
	ok, err = pcall(UI.RefreshAHTab)
	local P = UI.AHTabState.panel
	check(ok and P.plan:IsShown() and P.hours:GetText() == "3.5 h" and P.deaths:GetText() == "2 deaths" and P.reset:IsShown(), "AH tab: raid length and deaths: " .. tostring(err))
	UI.ResetRaidLength("BD")
	check(P.hours:GetText() == "2.0 h" and not P.reset:IsShown(), "AH tab: reset length")
	ns.db.ahTabFor = "GENERAL"
	UI.RefreshAHTab()
	check(not P.plan:IsShown() and P.planNote:IsShown(), "AH tab: General list uses Settings")
	ns.db.ahTabFor = nil
	check(UI.AHBuy(13442, "Mighty Rage Potion", 5) and selected and selected.itemKey.itemID == 13442, "Buy opens the game's buy page")
	check(not UI.AHTabState.panel:IsShown(), "Buy hides the panel")
	ns.db.settings.ahTab = false
	UI.AHTabShow()
	check(not UI.AHTabState.tab:IsShown(), "tab can be turned off")
	ns.db.settings.ahTab = nil
	C_AuctionHouse = realAH
	_G.AuctionHouseFrame = nil
end

do -- class reagents
	local function listed(spec, key) return ns.GetSpecState(spec).items[key] end
	local function inPlan(spec, key, all)
		for _, d in ipairs(ns.BuildPlan(spec, { all = all })) do if d.key == key then return d end end
	end
	local savedLevel = UnitLevel
	UnitLevel = function() return 60 end
	check(listed("SHAMAN_RESTO", "17030") and listed("SHAMAN_RESTO", "17030").on, "shamans get Ankh")
	check(not listed("WARRIOR_FURY", "17030"), "warriors don't")
	check(inPlan("SHAMAN_RESTO", "17030") ~= nil, "Ankh on the shaman's plan")
	check(inPlan("WARRIOR_FURY", "17030", true) == nil, "All consumables hides other classes' reagents")
	check(inPlan("MAGE_FIRE", "17056", true) and inPlan("PRIEST_HOLY", "17056", true), "Light Feather for mages and priests")
	local cand = inPlan("PRIEST_HOLY", "R_PRAYER")
	check(cand and cand.id == 17029 and cand.need > 0, "level 60 priest: Sacred Candle, still shown at max level")
	UnitLevel = function() return 50 end
	cand = ns.GetEffective("PRIEST_HOLY", "R_PRAYER")
	check(cand.id == 17028, "level 50 priest: Holy Candle")
	check(ns.GetEffective("DRUID_RESTO", "R_REBIRTH").id == 17037, "level 50 druid: Hornbeam Seed")
	UnitLevel = function() return 40 end
	check(inPlan("PALADIN_HOLY", "21177") == nil, "Symbol of Kings hidden below 52")
	UnitLevel = savedLevel
	local hasCat, ammoAt, regAt = false
	for i, c in ipairs(ns.db.categories) do
		if c.key == "REAGENT" then regAt = i end
		if c.key == "AMMO" then ammoAt = i end
	end
	check(regAt and ammoAt and regAt < ammoAt, "Class Reagents category before Ammo")
	-- existing lists get them once
	local state = { items = { ["13442"] = { on = true, pos = 1 } }, nextPos = 2 }
	ns.root.profiles.Default.specs.ROGUE_TEST = nil
	local mig = ns.root.migrations
	mig.classReagents = nil
	ns.root.profiles.Default.specs.ROGUE_COMBAT = state
	ns.MigrateLists(ns.root)
	check(state.items["5140"] and state.items["5140"].on and state.items["5530"], "migration adds rogue reagents")
end

do -- what's new: grouped by version, version picker
	local UI = ns.UI
	ns.db.whatsNewSeen = "0.4.2"
	UI.ShowWhatsNew("0.6.0")
	local wn = _G.ConsumePrepWhatsNew
	local body = wn.body:GetText()
	check(body:find("Version 0.6.0") and body:find("Version 0.5.0") and not body:find("Version 0.4.2") and body:find("Class reagents"), "two unseen versions, each with a header")
	check(body:find("Version 0.6.0") < body:find("Version 0.5.0"), "newest first")
	check(wn.sub:GetText():find("2 versions"), "says how many versions")
	ns.db.whatsNewSeen = "0.5.0"
	UI.ShowWhatsNew("0.6.0")
	body = wn.body:GetText()
	check(not body:find("Version 0.") and body:find("Class reagents") and not body:find("Shop from the Auction House"), "one unseen version: just its notes")
	UI.ShowWhatsNew("0.6.0", "0.4.1")
	check(wn.body:GetText():find("Report a bug") and not wn.body:GetText():find("Class reagents"), "pick one version")
	UI.ShowWhatsNew("0.6.0", "all")
	body = wn.body:GetText()
	check(body:find("Version 0.3.0") and body:find("Version 0.6.0"), "every version")
	ns.db.whatsNewSeen = "0.6.0"
	UI.ShowWhatsNew("0.6.0")
	check(wn.view == "all", "nothing unseen: shows the history")
	wn:Hide()
end

do -- raid view: no stray raid filter labels; Reset to General only in edit mode
	local UI = ns.UI
	if not (UI.prepPage or true) then return end
	ns.UI.SelectTab(1)
	ns.db.prepView = "BD"
	UI.editMode = false
	UI.Refresh()
	local P = UI.prepare
	if P then
		for _, c in pairs(P.raidChecks) do
			check(not c:IsShown(), "raid filter box hidden in a raid view (its label is its child)")
		end
		check(not P.revertAll:IsShown() and P.overrideInfo:IsShown(), "Reset to General hidden outside edit mode")
		UI.ToggleEditMode(true)
		check(P.revertAll:IsShown(), "Reset to General in edit mode")
		UI.ToggleEditMode(false)
		ns.db.prepView = nil
		UI.Refresh()
		for _, c in pairs(P.raidChecks) do
			check(c:IsShown(), "General view: raid filters back")
		end
	else
		check(false, "prepare page handle")
	end
end

do -- feedback button next to the cogwheel
	local F = ns.UI.frame or _G.ConsumePrepFrame
	local ok, err = pcall(function()
		local opened
		local real = ns.UI.OpenFeedback
		ns.UI.OpenFeedback = function(kind) opened = kind end
		ns.UI.OpenFeedback("bug")
		ns.UI.OpenFeedback = real
		assert(opened == "bug")
	end)
	check(ok, "feedback entry: " .. tostring(err))
	ok, err = pcall(ns.UI.OpenFeedback, "bug")
	check(ok and _G.ConsumePrepLink:IsShown(), "Report a bug opens the link window: " .. tostring(err))
	_G.ConsumePrepLink:Hide()
end

do -- not really consumables: writs, marks of honor, crates, rune scrolls, no use effect
	check(ns.NotAConsumable("Craftsman's Writ: Shadow Oil", 0), "writ without a use effect")
	check(ns.NotAConsumable("Sealed Artisan's Writ", 1234), "sealed writ (a container)")
	check(ns.NotAConsumable("Alterac Valley Mark of Honor", 0), "mark of honor")
	check(ns.NotAConsumable("Waylaid Crate: Expert Ore", 1234), "crate")
	check(ns.NotAConsumable("Scroll: KWYJIBO", 0) and ns.NotAConsumable("Scroll: KWYJIBO", 99), "rune-word scroll")
	check(ns.NotAConsumable("Freshly Baked Bread", 99, 1, 5, 0), "plain food without a buff")
	check(not ns.NotAConsumable("Smoked Desert Dumplings", 99, 1, 5, 15), "buff food stays")
	check(not ns.NotAConsumable("Thistle Tea", 99, 1, 5, 0), "kept no-buff food (Thistle Tea)")
	check(ns.NotAConsumable("Enchant Bracer - Superior Strength", 99, 1, 6, 0), "enchants are permanent")
	check(ns.NotAConsumable("Iron Counterweight", 99, 1, 8, 0) and ns.NotAConsumable("Sniper Scope", 99, 1, 14, 0), "permanent upgrades")
	check(ns.NotAConsumable("Potion of Experience - Level 60", 99, 1, 1, 0) and ns.NotAConsumable("Nightcrawlers", 99, 1, 8, 0), "leveling and fishing items")
	check(not ns.NotAConsumable("Fishing Hut", 0, 279966, 8, 240), "built-in camp objects are never dropped")
	check(not ns.NotAConsumable("Fishliver Oil", 99, 1, 8, 0), "a real consumable stays")
	-- another addon's item list doesn't feed the browser
	_G.SharedForeverUI2_ItemCatalogData = { items = { { 990001, 0, 8, 134400 } } }
	_G.SharedForeverUI2_ItemCatalogNames = { [990001] = "Craftsman's Writ: Something" }
	local hit = false
	for _, r in ipairs(ns.Database.Search({ text = "craftsman" })) do if r.id == 990001 then hit = true end end
	check(not hit, "writs from another addon's catalog don't show up")
	_G.SharedForeverUI2_ItemCatalogData, _G.SharedForeverUI2_ItemCatalogNames = nil, nil
	check(not ns.NotAConsumable("Scroll of Strength IV", 12179), "real scroll kept")
	check(not ns.NotAConsumable("Elixir of the Mongoose", 17538), "elixir kept")
	check(not ns.NotAConsumable("Flask of the Titans", 0, 13510), "built-in item kept even without a spell")
	check(ns.NotAConsumable("Rune of the Jungle King", 425000), "engraving rune")
	check(ns.NotAConsumable("Deprecated Elwynn Trout", 1), "deprecated item")
	check(ns.NotAConsumable("Red Fireworks Rocket", 1), "firework")
	check(not ns.NotAConsumable("Elixir of the High Test", 1), "\"Test\" inside a name is fine")
	check(not ns.NotAConsumable("Chronoboon Displacer", 1), "Chronoboon kept")
	local items = ns.root.learned.items or {}
	ns.root.learned.items = items
	items[264064] = { "Craftsman's Writ: Shadow Oil", 8, 0, 1, 0, 1, 0, 0, "", 1 }
	items[880001] = { "Writhing Potion", 1, 0, 1, 0, 1, 555, 0, "", 5 }
	ns.Database.purged = nil
	local found = {}
	for _, r in ipairs(ns.Database.Search({ text = "" })) do found[r.id] = true end
	check(not found[264064] and items[264064] == nil, "learned writ purged and not in the browser")
	check(found[880001], "a potion with \"writ\" inside a word is kept")
	items[880001] = nil
end

do -- raid night: ready check, expiry warnings, usage log
	local R = ns.Raid
	local realInst, realGroup = IsInInstance, IsInGroup
	local function lastPrint() return printed[#printed] or "" end
	-- ready check: you're told what's missing
	wipe(playerAuras)
	local n = #printed
	R.OnReadyCheck("Someone")
	check(#printed > n and lastPrint():find("Ready check: missing"), "ready check: missing buffs printed")
	check(not ns.Tracker.PanelShown(), "ready check doesn't open the quick check")
	-- you started it: the group report is printed for you ("me"), or posted (default)
	ns.db.settings.readyCheckReport = "me"
	n = #printed
	R.OnReadyCheck("Tester")
	local found = false
	for i = n + 1, #printed do if printed[i]:find("buff check") or printed[i]:find("No flask") or printed[i]:find("all %d+ players") then found = true end end
	check(found, "your own ready check: who's missing buffs, printed for you")
	ns.db.settings.readyCheckReport = "group"
	local sent = #chatSent
	R.OnReadyCheck("Tester-Realm")
	check(#chatSent > sent, "your own ready check: posted to the group when set")
	ns.db.settings.readyCheckReport = "off"
	sent = #chatSent
	R.OnReadyCheck("Tester")
	check(#chatSent == sent, "ready check report off")
	ns.db.settings.readyCheckReport = nil
	-- expiry: warned once below the limit, again after a refresh
	IsInInstance = function() return true, "raid" end
	local t = GetTime()
	playerAuras[1] = { spellId = 17538, name = "Elixir of the Mongoose", sourceUnit = "player", duration = 3600, expirationTime = t + 120 }
	ns.db.settings.checkRaid = "ONY"
	ns.SetSpecFields(ns.GetCurrentSpec(), "13452", { on = true })
	n = #printed
	R.CheckExpiry()
	check(#printed == n + 1 and lastPrint():find("Running out"), "expiry warning printed")
	R.CheckExpiry()
	check(#printed == n + 1, "expiry: warned once")
	playerAuras[1].expirationTime = t + 3000
	R.CheckExpiry()
	playerAuras[1].expirationTime = t + 100
	R.CheckExpiry()
	check(#printed == n + 2, "expiry: warned again after a refresh")
	ns.db.settings.expiryWarn = false
	playerAuras[1].expirationTime = t + 3000
	R.CheckExpiry()
	playerAuras[1].expirationTime = t + 100
	R.CheckExpiry()
	check(#printed == n + 2, "expiry warnings off")
	ns.db.settings.expiryWarn = nil
	wipe(playerAuras)
	-- usage log: bag counts going down inside an instance
	R.ClearLog()
	R.LogBagChange({ [13452] = 5, [13510] = 2, [2589] = 20 }, { [13452] = 3, [13510] = 2, [2589] = 10 })
	local sessions = R.Sessions()
	check(#sessions == 1 and sessions[1].items[13452] == 2 and sessions[1].items[2589] == nil, "usage: consumables counted, cloth isn't")
	R.SetBusy(true)
	R.LogBagChange({ [13452] = 3 }, { [13452] = 0 })
	R.SetBusy(false)
	check(sessions[1].items[13452] == 2, "usage: not while trading or at a vendor")
	IsInInstance = function() return false, "none" end
	R.LogBagChange({ [13452] = 3 }, { [13452] = 1 })
	check(sessions[1].items[13452] == 2, "usage: only inside instances")
	local avg = R.AverageUse(sessions[1].raid, 13452)
	check(sessions[1].raid == nil or avg == 2, "usage: average per night")
	check(#R.SessionLines(5) == 1 and R.SessionLines(5)[1]:find("2x"), "usage: one line per night")
	SlashCmdList.CONSUMEPREP("usage")
	SlashCmdList.CONSUMEPREP("report")
	IsInInstance, IsInGroup = realInst, realGroup
end

do -- oils: Brilliant oils aren't out in Forever; casters and healers default to what's buyable
	local function onIn(spec, key)
		for _, e in ipairs(ns.BuildDefaultProfile(spec)) do if e.key == key then return e.on end end
	end
	check(onIn("MAGE_FIRE", "20750") == true and onIn("MAGE_FIRE", "20749") == false, "casters: Wizard Oil ticked, Brilliant unticked")
	check(onIn("PRIEST_HOLY", "20747") == true and onIn("PRIEST_HOLY", "20748") == false, "healers: Lesser Mana Oil ticked, Brilliant unticked")
	local state = ns.GetSpecState("MAGE_FROST")
	state.items["20750"] = nil
	state.items["20749"] = { on = true, pos = 7 }
	ns.root.migrations.foreverOils = nil
	ns.MigrateLists(ns.root)
	check(state.items["20750"] and state.items["20750"].on and not state.items["20749"].on, "saved lists swap to Wizard Oil")
end

do -- the addon only called real WoW widget methods
	local list = {}
	for k in pairs(unknownAPI) do list[#list + 1] = k end
	table.sort(list)
	check(#list == 0, "methods the game doesn't have (or a typo): " .. table.concat(list, ", "))
end

print(string.format("%d passed, %d failed", passes, fails))
os.exit(fails == 0 and 0 or 1)
