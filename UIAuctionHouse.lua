local _, ns = ...
local UI = ns.UI
local U = UI._
local ROW_H = U.ROW_H
local TEX = U.TEX
local Button = U.Button
local IconButton = U.IconButton
local Text = U.Text
local Check = U.Check
local OpenMenu = U.OpenMenu
local CreateList = U.CreateList
local AddItemHover = U.AddItemHover

-------------------------------------------------------------------------------------------
-- Auction House tab: your shopping list next to the game's Buy and Sell tabs
-------------------------------------------------------------------------------------------
local AT = { onlyMissing = true, qty = {} }
UI.AHTabState = AT

local function ahFrame()
	return _G.AuctionHouseFrame
end

local function ahKey()
	local key = ns.db.ahTabFor
	if key == "GENERAL" then
		return nil
	end
	if key and ns.ContextEnabled(key) then
		return key
	end
	key = UI.ReadyRaid()
	if key and ns.ContextEnabled(key) then
		return key
	end
	local first = ns.ActiveContexts()[1]
	return first and first.key
end

-- Opens the game's own buy page for the item with the amount filled in: you still confirm
-- the price there.
local buyGen = 0
local keyWaiter -- waits for the AH to learn an item it hadn't seen yet

-- Opens the game's buy page for an item with the amount filled in. Returns true if it tried.
function UI.AHBuy(id, name, qty, retried)
	local frame = ahFrame()
	if not (frame and C_AuctionHouse) then
		return false
	end
	AT.Show(false)
	buyGen = buyGen + 1
	local gen = buyGen
	local itemKey = C_AuctionHouse.MakeItemKey and C_AuctionHouse.MakeItemKey(id)
	-- the game needs to know the item first, or it opens the wrong page: wait for it once
	local known = not C_AuctionHouse.GetItemKeyInfo or (itemKey and C_AuctionHouse.GetItemKeyInfo(itemKey))
	if itemKey and not known and not retried then
		if not keyWaiter then
			keyWaiter = CreateFrame("Frame")
			pcall(keyWaiter.RegisterEvent, keyWaiter, "ITEM_KEY_ITEM_INFO_RECEIVED")
		end
		keyWaiter:SetScript("OnEvent", function(self, _, itemID)
			if itemID == id and gen == buyGen then
				self:SetScript("OnEvent", nil)
				UI.AHBuy(id, name, qty, true)
			end
		end)
		C_Timer.After(2, function()
			if gen == buyGen and keyWaiter:GetScript("OnEvent") then
				keyWaiter:SetScript("OnEvent", nil)
				UI.AHBuy(id, name, qty, true)
			end
		end)
		return true
	end
	local ok = itemKey and known and pcall(function()
		frame:SelectBrowseResult({ itemKey = itemKey, minPrice = 0, totalQuantity = 0 })
	end)
	if not ok then
		-- fallback: search for the item's real name on the Buy tab
		local realName = (C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or name
		pcall(function()
			frame:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy)
			frame.SearchBar:SetSearchText(realName)
			frame.SearchBar:StartSearch()
		end)
		return true
	end
	-- fill the amount, only while the buy page still shows this item (a later Buy wins)
	local function setQty()
		if gen ~= buyGen then
			return
		end
		local cb = frame.CommoditiesBuyFrame
		local buy = type(cb) == "table" and cb.BuyDisplay
		if not (type(buy) == "table" and qty and qty > 0) then
			return
		end
		if type(cb.GetItemID) == "function" then
			local okID, shown = pcall(cb.GetItemID, cb)
			if okID and shown and shown ~= id then
				return
			end
		end
		if buy.SetQuantitySelected then
			pcall(buy.SetQuantitySelected, buy, qty)
		elseif buy.QuantityInput and buy.QuantityInput.SetQuantity then
			pcall(buy.QuantityInput.SetQuantity, buy.QuantityInput, qty)
		end
	end
	C_Timer.After(0.2, setQty)
	C_Timer.After(1, setQty)
	C_Timer.After(2, setQty)
	return true
end

local function CreateAHRow(parent)
	local row = CreateFrame("Button", nil, parent)
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(22, 22)
	row.icon:SetPoint("LEFT", 8, 0)
	row.lock = UI.SoulboundBadge(row, row.icon)
	row.name = Text(row, "GameFontHighlight", "")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -370, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.count = Text(row, "GameFontHighlight", "")
	row.count:SetPoint("RIGHT", row, "RIGHT", -290, 0)
	row.price = Text(row, "GameFontHighlightSmall", "")
	row.price:SetPoint("RIGHT", row, "RIGHT", -160, 0)
	row.plus = IconButton(row, TEX.plus, 16, "Buy one more")
	row.plus:SetPoint("RIGHT", -10, 0)
	row.buy = Button(row, "Buy", 100, 20)
	row.buy:SetPoint("RIGHT", row.plus, "LEFT", -3, 0)
	row.minus = IconButton(row, TEX.minus, 16, "Buy one less")
	row.minus:SetPoint("RIGHT", row.buy, "LEFT", -3, 0)
	local function bumpQty(delta)
		local e = row.entry
		AT.qty[e.key] = math.max(1, math.min(1000, (AT.qty[e.key] or row.qty) + delta * (IsShiftKeyDown() and 5 or 1)))
		AT.qtyFor = AT.qtyFor or {}
		AT.qtyFor[e.key] = e.short
		UI.RefreshAHTab()
	end
	row.plus:SetScript("OnClick", function()
		bumpQty(1)
	end)
	row.minus:SetScript("OnClick", function()
		bumpQty(-1)
	end)
	row.buy:SetMotionScriptsWhileDisabled(true)
	row.buy:SetScript("OnClick", function()
		local e = row.entry
		UI.AHBuy(e.def.id, e.name, row.qty)
	end)
	row.buy:SetScript("OnEnter", function(self)
		local e = row.entry
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		if e.soulbound then
			GameTooltip:SetText("Soulbound", 1, 1, 1)
			GameTooltip:AddLine("This isn't sold on the Auction House." .. (e.recipe and " Use Send to Auctionator to shop for what it's made from." or ""), nil, nil, nil, true)
		else
			GameTooltip:SetText("Buy " .. e.name, 1, 1, 1)
			GameTooltip:AddLine("Opens the Auction House's buy page with the amount filled in. You confirm the price there.", nil, nil, nil, true)
		end
		GameTooltip:Show()
	end)
	row.buy:SetScript("OnLeave", GameTooltip_Hide)
	AddItemHover(row, function(r)
		return r.entry and r.entry.def
	end)
	return row
end

function UI.RefreshAHTab()
	local P = AT.panel
	if not (P and P:IsShown()) then
		return
	end
	local spec = UI.GetViewSpec()
	local key = ahKey()
	local raid = key and ns.RaidByKey(key)
	P.forBtn:SetText("For: " .. (raid and raid.name or "General list"))
	P.plan:SetShown(raid ~= nil)
	P.planNote:SetShown(raid == nil)
	if raid then
		local hours = ns.db.settings.raidHours[key] or raid.hours
		local deaths = ns.RaidDeaths(key)
		P.hours:SetText(string.format("%.1f h", hours))
		P.deaths:SetText(string.format("%d %s", deaths, deaths == 1 and "death" or "deaths"))
		P.reset:SetShown(hours ~= raid.hours or deaths > 0)
		local attempts = ns.RaidAttempts(key)
		P.attempts:SetText(attempts > 0 and string.format("|cff888888%d %s|r", attempts, attempts == 1 and (raid.unit or "attempt") or (raid.units or "attempts")) or "")
	end
	if AT.lastKey ~= (key or "GENERAL") then
		AT.lastKey = key or "GENERAL"
		wipe(AT.qty)
	end
	P.only:SetChecked(AT.onlyMissing)
	local AH = ns.AHScan
	P.scan:SetText(AH.scanning and "Scanning..." or "Scan consumables")
	P.send:SetEnabled(ns.AuctionatorAvailable())
	local list = P.list
	list:Begin()
	local total, missingCost, unpriced = 0, 0, 0
	for _, e in ipairs(ns.SendCandidates(spec, key)) do
		if not AT.onlyMissing or e.short > 0 then
			total = total + 1
			local row = list:Acquire("item", CreateAHRow, ROW_H + 6)
			row.entry = e
			row.icon:SetTexture(e.def.icon or (e.def.id and select(5, C_Item.GetItemInfoInstant(e.def.id))) or 134400)
			row.lock:SetShown(e.soulbound and true or false)
			row.name:SetText(e.name)
			local color = e.short == 0 and "|cff55ff55" or (e.have > 0 and "|cffffcc44" or "|cffff5555")
			row.count:SetText(string.format("%s%d|r / %d", color, e.have, e.need))
			local price = e.def.id and ns.ItemPrice(e.def.id)
			if price then
				row.price:SetText(ns.FormatMoney(price) .. " |cff888888each|r")
				missingCost = missingCost + price * e.short
			else
				row.price:SetText("|cff888888no price|r")
				if e.short > 0 then
					unpriced = unpriced + 1
				end
			end
			-- an amount you set lasts until what you're missing changes (you bought some)
			AT.qtyFor = AT.qtyFor or {}
			if AT.qty[e.key] and AT.qtyFor[e.key] ~= e.short then
				AT.qty[e.key] = nil
			end
			local n = AT.qty[e.key] or (e.short > 0 and e.short or e.need)
			row.qty = n
			row.buy:SetText(e.soulbound and "Soulbound" or ("Buy " .. n))
			row.buy:SetEnabled(not e.soulbound and e.def.id ~= nil)
			row.plus:SetShown(not e.soulbound)
			row.minus:SetShown(not e.soulbound)
		end
	end
	if total == 0 then
		local row = list:Acquire("empty", function(parent)
			local r = CreateFrame("Frame", nil, parent)
			r.text = Text(r, "GameFontHighlight", "")
			r.text:SetPoint("LEFT", 12, 0)
			return r
		end, 40)
		row.text:SetText(AT.onlyMissing and "|cff55ff55You have everything for this.|r Untick \"Only what I'm missing\" to see the whole list." or "Nothing planned. Add items on ConsumePrep's Prepare tab.")
	end
	list:Finish()
	if ns.PricesAvailable() then
		P.total:SetText(string.format("Missing items cost about |cffffffff%s|r%s", ns.FormatMoney(missingCost),
			unpriced > 0 and string.format(" |cff888888(+%d without a price)|r", unpriced) or ""))
	else
		P.total:SetText("|cff888888Prices need Auctionator.|r")
	end
	if AH.last then
		P.scanInfo:SetText(string.format("Last scan %s: %d new", AH.last.at, AH.last.new))
	else
		P.scanInfo:SetText("Teaches ConsumePrep new items")
	end
end

local function buildPanel(frame)
	local P = CreateFrame("Frame", "ConsumePrepAHPanel", frame, "BackdropTemplate")
	P:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -58)
	P:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 28)
	P:SetFrameLevel((frame:GetFrameLevel() or 1) + 40)
	P:EnableMouse(true)
	local bg = P:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.05, 0.05, 0.07, 1)
	local title = Text(P, "GameFontNormalLarge", "ConsumePrep shopping list")
	title:SetPoint("TOPLEFT", 14, -12)
	P.forBtn = Button(P, "For", 200, 22)
	P.forBtn:SetPoint("LEFT", title, "RIGHT", 16, 0)
	P.forBtn:SetScript("OnClick", function(self)
		OpenMenu(self, function(_, root)
			root:CreateRadio("General list", function()
				return ahKey() == nil
			end, function()
				ns.db.ahTabFor = "GENERAL"
				UI.RefreshAHTab()
			end)
			for _, c in ipairs(ns.ActiveContexts()) do
				root:CreateRadio(c.name, function()
					return ahKey() == c.key
				end, function()
					ns.db.ahTabFor = c.key
					UI.RefreshAHTab()
				end)
			end
		end)
	end)
	P.only = Check(P, "Only what I'm missing", function(on)
		AT.onlyMissing = on
		UI.RefreshAHTab()
	end)
	P.only:SetPoint("LEFT", P.forBtn, "RIGHT", 14, 0)
	P.scan = Button(P, "Scan consumables", 140, 22)
	P.scan:SetPoint("TOPRIGHT", -12, -10)
	P.scan:SetScript("OnClick", function()
		UI.StartAHScan()
		UI.RefreshAHTab()
	end)
	P.scan:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Scan consumables", 1, 1, 1)
		GameTooltip:AddLine("Asks the Auction House for every consumable listed right now and adds any ConsumePrep doesn't know yet to its item database.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	P.scan:SetScript("OnLeave", GameTooltip_Hide)
	P.scanInfo = Text(P, "GameFontDisableSmall", "")
	P.scanInfo:SetPoint("TOPRIGHT", P.scan, "BOTTOMRIGHT", 0, -3)
	-- planning: the same raid length and deaths as the Readiness tab
	P.plan = CreateFrame("Frame", nil, P)
	P.plan:SetPoint("TOPLEFT", 14, -40)
	P.plan:SetSize(560, 22)
	local function bumpHours(delta)
		local key = ahKey()
		local raid = key and ns.RaidByKey(key)
		local h = ns.db.settings.raidHours
		h[key] = math.max(0.5, math.min(10, (h[key] or raid.hours) + delta))
		wipe(AT.qty)
		UI.Refresh()
	end
	local function bumpDeaths(delta)
		local key = ahKey()
		local d = ns.db.settings.raidDeaths
		d[key] = math.max(0, math.min(40, (d[key] or 0) + delta))
		wipe(AT.qty)
		UI.Refresh()
	end
	local lenLabel = Text(P.plan, "GameFontHighlightSmall", "Length")
	lenLabel:SetPoint("LEFT", 0, 0)
	local hMinus = IconButton(P.plan, TEX.minus, 16, "Shorter")
	hMinus:SetPoint("LEFT", lenLabel, "RIGHT", 8, 0)
	P.hours = Text(P.plan, "GameFontHighlight", "")
	P.hours:SetPoint("LEFT", hMinus, "RIGHT", 4, 0)
	P.hours:SetWidth(46)
	local hPlus = IconButton(P.plan, TEX.plus, 16, "Longer")
	hPlus:SetPoint("LEFT", P.hours, "RIGHT", 4, 0)
	hMinus:SetScript("OnClick", function() bumpHours(-0.5) end)
	hPlus:SetScript("OnClick", function() bumpHours(0.5) end)
	local dLabel = Text(P.plan, "GameFontHighlightSmall", "Expected deaths")
	dLabel:SetPoint("LEFT", hPlus, "RIGHT", 20, 0)
	local dMinus = IconButton(P.plan, TEX.minus, 16, "Fewer")
	dMinus:SetPoint("LEFT", dLabel, "RIGHT", 8, 0)
	P.deaths = Text(P.plan, "GameFontHighlight", "")
	P.deaths:SetPoint("LEFT", dMinus, "RIGHT", 4, 0)
	P.deaths:SetWidth(62)
	local dPlus = IconButton(P.plan, TEX.plus, 16, "One more expected death: a re-buff of elixirs, food and juju, and another boss attempt for potions")
	dPlus:SetPoint("LEFT", P.deaths, "RIGHT", 4, 0)
	dMinus:SetScript("OnClick", function() bumpDeaths(-1) end)
	dPlus:SetScript("OnClick", function() bumpDeaths(1) end)
	P.attempts = Text(P.plan, "GameFontDisableSmall", "")
	P.attempts:SetPoint("LEFT", dPlus, "RIGHT", 10, 0)
	P.reset = IconButton(P.plan, TEX.revert, 16, "Back to the default length and 0 deaths")
	P.reset:SetPoint("LEFT", P.attempts, "RIGHT", 10, 0)
	P.reset:SetScript("OnClick", function()
		wipe(AT.qty)
		UI.ResetRaidLength(ahKey())
	end)
	P.planNote = Text(P, "GameFontDisableSmall", "The General list uses Settings > Planning. Pick a raid or activity to set its length and deaths here.")
	P.planNote:SetPoint("TOPLEFT", 14, -44)
	local head = Text(P, "GameFontDisableSmall", "Item")
	head:SetPoint("TOPLEFT", 44, -70)
	local headHave = Text(P, "GameFontDisableSmall", "Have / need")
	headHave:SetPoint("TOPRIGHT", P, "TOPRIGHT", -290, -70)
	local headPrice = Text(P, "GameFontDisableSmall", "Price")
	headPrice:SetPoint("TOPRIGHT", P, "TOPRIGHT", -180, -70)
	local headBuy = Text(P, "GameFontDisableSmall", "Buy  |cff666666(shift: 5)|r")
	headBuy:SetPoint("TOPRIGHT", P, "TOPRIGHT", -36, -70)
	P.list = CreateList(P)
	P.list:SetPoint("TOPLEFT", 4, -86)
	P.list:SetPoint("BOTTOMRIGHT", -6, 40)
	P.total = Text(P, "GameFontHighlight", "")
	P.total:SetPoint("BOTTOMLEFT", 14, 14)
	P.send = Button(P, "Send to Auctionator", 160, 22)
	P.send:SetPoint("BOTTOMRIGHT", -12, 10)
	P.send:SetScript("OnClick", function()
		UI.OpenSendDialog(ahKey())
	end)
	P.open = Button(P, "Open ConsumePrep", 140, 22)
	P.open:SetPoint("RIGHT", P.send, "LEFT", -8, 0)
	P.open:SetScript("OnClick", function()
		if not (U.F and U.F:IsShown()) then
			UI.Toggle()
		end
	end)
	P:SetScript("OnShow", UI.RefreshAHTab)
	P:Hide()
	return P
end

-- Lights our tab and shows the panel (or the reverse).
function AT.Show(on)
	if not AT.panel then
		return
	end
	AT.panel:SetShown(on)
	if AT.tab and PanelTemplates_SelectTab then
		if on then
			PanelTemplates_SelectTab(AT.tab)
			local frame = ahFrame()
			for _, t in ipairs(frame and frame.Tabs or {}) do
				PanelTemplates_DeselectTab(t)
			end
		else
			PanelTemplates_DeselectTab(AT.tab)
			local frame = ahFrame()
			if frame and frame.Tabs and frame.selectedTab and PanelTemplates_UpdateTabs then
				pcall(PanelTemplates_UpdateTabs, frame)
			end
		end
	end
end

-- The bottom-edge tabs of the Auction House: the game's and other addons'.
local function bottomTabs(frame)
	local out, bottom = {}, frame:GetBottom()
	if not bottom then
		return out
	end
	local function take(f)
		if f ~= AT.tab and type(f.LeftActive) == "table" and f:IsVisible() then
			local top = f:GetTop()
			if top and math.abs(top - bottom) < 15 then
				out[#out + 1] = f
			end
		end
	end
	for _, f in ipairs({ frame:GetChildren() }) do
		if f ~= AT.holder then
			take(f)
			if type(f.LeftActive) ~= "table" and f.GetChildren then
				for _, c in ipairs({ f:GetChildren() }) do
					take(c)
				end
			end
		end
	end
	return out
end

local function placeTab()
	local frame = ahFrame()
	if not (frame and AT.tab) then
		return
	end
	local last, right
	for _, t in ipairs(bottomTabs(frame)) do
		local x = t:GetRight()
		if x and (not right or x > right) then
			last, right = t, x
		end
	end
	AT.tab:ClearAllPoints()
	if last then
		AT.tab:SetPoint("TOPLEFT", last, "TOPRIGHT", 3, 0)
	else
		AT.tab:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 20, 2)
	end
	AT.tab:Show()
end

function UI.AHTabShow()
	local frame = ahFrame()
	if not frame or ns.db.settings.ahTab == false then
		if AT.tab then
			AT.tab:Hide()
		end
		return
	end
	if not AT.tab then
		AT.holder = CreateFrame("Frame", nil, frame)
		AT.holder:SetSize(1, 1)
		AT.holder:SetPoint("TOPLEFT", frame, "BOTTOMLEFT")
		local ok, tab = pcall(CreateFrame, "Button", "ConsumePrepAHTab", AT.holder, "AuctionHouseFrameTabTemplate")
		if not ok then
			tab = Button(AT.holder, "ConsumePrep", 110, 28)
		end
		tab:SetScript("OnShow", nil)
		tab:SetScript("OnEvent", nil)
		tab:SetText("ConsumePrep")
		if PanelTemplates_TabResize and tab.LeftActive then
			pcall(PanelTemplates_TabResize, tab, 20, nil, 70)
		end
		tab:SetScript("OnClick", function()
			if PlaySound and SOUNDKIT then
				PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
			end
			AT.Show(not AT.panel:IsShown())
		end)
		AT.tab = tab
		AT.panel = buildPanel(frame)
		if frame.SetDisplayMode then
			hooksecurefunc(frame, "SetDisplayMode", function()
				if AT.panel:IsShown() then
					AT.Show(false)
				end
			end)
		end
		if PanelTemplates_DeselectTab then
			pcall(PanelTemplates_DeselectTab, tab)
		end
	end
	AT.tab:Hide()
	-- after other addons have put their tabs down (some add theirs later)
	C_Timer.After(0.2, placeTab)
	C_Timer.After(1.5, placeTab)
end

function UI.OpenEditor(key, catKey, prefill)
	if not U.E then
		U.CreateEditor()
	end
	local specKey = UI.GetViewSpec()
	local raid = UI.PrepRaid()
	U.E.key = key
	U.E.raid = raid
	U.E.specKey = specKey -- saving goes to this spec, even if you switch spec while it's open
	local def = key and ns.GetEffective(specKey, key, raid) or {
		name = "", mode = "fixed", dur = 60, fixed = 1, rate = 1, mult = 1, charges = 1, on = true,
		cat = catKey or "OTHER",
	}
	if prefill then
		for k, v in pairs(prefill) do
			def[k] = v
		end
	end
	U.E.title:SetText((key and "Edit consumable" or "Add consumable") .. (raid and (" |cff66bbff- " .. ns.RaidByKey(raid).name .. " only|r") or ""))
	U.E.raidsLabel:SetText(raid and ("Amounts and tick here apply to " .. ns.RaidByKey(raid).name .. " only. Name, item and category are shared.")
		or "Only needed in (none ticked = everywhere)")
	for _, c in pairs(U.E.raidChecks) do
		c:SetShown(not raid)
	end
	U.E.name:SetText(def.name or "")
	U.E.id:SetText(def.id and tostring(def.id) or "")
	U.E.dur:SetText(tostring(def.dur or 60))
	U.E.charges:SetText(tostring(def.charges or 1))
	U.E.mult:SetText(tostring(def.mult or 1))
	U.E.persist:SetChecked(def.persist and true or false)
	U.E.rate:SetText(tostring(def.rate or 1))
	U.E.fixed:SetText(tostring(def.fixed or 1))
	U.E.perBoss:SetText(tostring(def.perBoss or 1))
	U.E.trash:SetText(tostring(def.trash or 0))
	U.E.note:SetText(def.note or "")
	U.E.on:SetChecked(def.on ~= false)
	for rk, c in pairs(U.E.raidChecks) do
		c:SetChecked(def.raids and def.raids[rk] and true or false)
	end
	U.E.state = { cat = def.cat or "OTHER", mode = def.mode or "fixed" }
	U.E.durHint:SetText(def.durLearned == "buff" and "(measured from your buff)" or (def.durLearned and "(duration read from tooltip)" or ""))
	U.E.remove:SetShown(key ~= nil)
	U.E.reset:SetShown(key ~= nil and ns.IsBuiltin(key))
	U.E.pick:SetShown(key == nil)
	U.E:Update()
	U.E:RefreshIcon()
	U.E:Show()
	U.E:Raise()
end

function UI.SaveEditor()
	local specKey = U.E.specKey or UI.GetViewSpec()
	local name = strtrim(U.E.name:GetText() or "")
	local id = tonumber(U.E.id:GetText())
	if name == "" and id then
		name = C_Item.GetItemNameByID(id) or ("item:" .. id)
	end
	if name == "" then
		ns.Print("Please enter a name or drop an item.")
		return
	end
	local key = U.E.key
	if not key then
		key = ns.FindItemKey(id, name)
		if not key then
			key = ns.CreateCustomItem({ name = name, id = id, cat = U.E.state.cat, mode = U.E.state.mode })
		end
		UI.AddToView(specKey, key)
	end
	local note = strtrim(U.E.note:GetText() or "")
	ns.SetDefFields(key, { name = name, id = id or false, cat = U.E.state.cat, note = note })
	if ns.db.custom[key] and not id then
		ns.db.custom[key].id = nil
	end
	if ns.db.overrides[key] and ns.db.overrides[key].id == false then
		ns.db.overrides[key].id = nil
	end

	local raids = {}
	for rk, c in pairs(U.E.raidChecks) do
		if c:GetChecked() then
			raids[rk] = true
		end
	end
	local base = ns.ITEMS[key] or ns.db.custom[key] or {}
	local fields = {
		on = U.E.on:GetChecked() and true or false,
		mode = U.E.state.mode,
		raids = next(raids) and raids or (base.raids and {} or "__nil"),
	}
	local dur, charges, mult = U.parseNum(U.E.dur:GetText()), U.parseNum(U.E.charges:GetText()), U.parseNum(U.E.mult:GetText())
	local rate, fixed = U.parseNum(U.E.rate:GetText()), U.parseNum(U.E.fixed:GetText())
	if U.E.state.mode == "duration" then
		local learned = id and (ns.db.learned.auraDur[id] or ns.db.learned.dur[id])
		if dur and dur > 0 and dur ~= (learned or base.dur) then
			fields.dur = dur
		end
		fields.charges = charges and charges >= 1 and math.floor(charges) or nil
		fields.mult = mult and mult >= 1 and math.floor(mult) or nil
		fields.persist = U.E.persist:GetChecked() and true or false
	elseif U.E.state.mode == "perHour" then
		fields.rate = rate and rate >= 0 and rate or 0
	elseif U.E.state.mode == "perBoss" then
		local pb, tr = U.parseNum(U.E.perBoss:GetText()), U.parseNum(U.E.trash:GetText())
		fields.perBoss = pb and pb >= 0 and pb or 0
		fields.trash = tr and tr >= 0 and tr or 0
	else
		fields.fixed = fixed and fixed >= 0 and math.floor(fixed) or 0
	end
	if U.E.raid then
		fields.raids = nil
		for _, f in ipairs({ "dur", "charges", "mult", "rate", "fixed", "perBoss", "trash", "persist" }) do
			if fields[f] == nil then
				fields[f] = "__nil"
			end
		end
		-- untouched values equal General and are dropped by SetRaidFields
		local general = ns.GetEffective(specKey, key, U.E.raid, true)
		for _, f in ipairs({ "dur", "charges", "mult" }) do
			if fields[f] == "__nil" and general[f] ~= nil and U.E.state.mode == "duration" then
				fields[f] = general[f]
			end
		end
		ns.SetRaidFields(specKey, U.E.raid, key, fields)
	else
		ns.SetSpecFields(specKey, key, fields)
	end
	U.E:Hide()
	UI.Refresh()
end

-- Menu of built-in items not yet on the current spec's list.
function UI.OpenDatabaseMenu(owner)
	local specKey = UI.GetViewSpec()
	local state = ns.GetSpecState(specKey)
	OpenMenu(owner, function(_, root)
		root:CreateTitle("Built-in consumables")
		for _, cat in ipairs(ns.DEFAULT_CATEGORIES) do
			local entries = {}
			for key, item in pairs(ns.ITEMS) do
				if item.cat == cat.key then
					entries[#entries + 1] = item
				end
			end
			if #entries > 0 then
				table.sort(entries, function(a, b)
					return a.name < b.name
				end)
				local sub = root:CreateButton(cat.name)
				for _, item in ipairs(entries) do
					local onList = state.items[item.key] ~= nil
					local prof = ns.ItemProfession(item)
					local profNote = ""
					if prof and not ns.PlayerProfessions()[prof] then
						profNote = " |cffff7777(needs " .. prof .. ")|r"
					end
					sub:CreateButton((onList and "|cff888888" or "") .. item.name .. (onList and " (on list)|r" or "") .. profNote, function()
						U.E:Hide()
						UI.AddToView(specKey, item.key)
						UI.Refresh()
						UI.OpenEditor(item.key)
					end)
				end
			end
		end
	end)
end

-- Item dropped on the list or the Add button: open the editor pre-filled.
function UI.HandleCursorItemDrop()
	local kind, id = GetCursorInfo()
	if kind ~= "item" or not id then
		return
	end
	ClearCursor()
	local specKey = UI.GetViewSpec()
	local key = ns.FindItemKey(id)
	if key then
		UI.AddToView(specKey, key)
		UI.Refresh()
		UI.OpenEditor(key)
		return
	end
	ns.RequestItem(id)
	UI.OpenEditor(nil, nil, { id = id, name = C_Item.GetItemNameByID(id) or "" })
	C_Timer.After(0.5, function()
		local n = C_Item.GetItemNameByID(id)
		if n and U.E and U.E:IsShown() and U.E.name:GetText() == "" then
			U.E.name:SetText(n)
		end
	end)
end
