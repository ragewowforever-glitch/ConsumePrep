local _, ns = ...
local UI = ns.UI
local U = UI._
local ROW_H = U.ROW_H
local MODE_LABEL = U.MODE_LABEL
local Button = U.Button
local Text = U.Text
local Check = U.Check
local EditBox = U.EditBox
local Panel = U.Panel
local OpenMenu = U.OpenMenu
local filterState = U.filterState
local SearchBox = U.SearchBox
local FilterBar = U.FilterBar
local CreateList = U.CreateList
local SetConflictIcon = U.SetConflictIcon
local AddItemHover = U.AddItemHover
local FitItemHover = U.FitItemHover
local InsertLink = U.InsertLink

-------------------------------------------------------------------------------------------
-- Small dialogs: text input and confirm
-------------------------------------------------------------------------------------------
local ask
function UI.AskText(title, initial, onOk)
	if not ask then
		ask = Panel(UIParent, "ConsumePrepAskText")
		tinsert(UISpecialFrames, "ConsumePrepAskText")
		ask:SetSize(320, 110)
		ask:SetPoint("CENTER", 0, 120)
		ask:SetFrameStrata("DIALOG")
		ask:EnableMouse(true)
		ask.title = Text(ask, "GameFontNormal", "")
		ask.title:SetPoint("TOP", 0, -14)
		ask.edit = EditBox(ask, 260)
		ask.edit:SetPoint("TOP", 0, -40)
		ask.ok = Button(ask, OKAY or "OK", 90, 22)
		ask.ok:SetPoint("BOTTOMRIGHT", ask, "BOTTOM", -4, 12)
		ask.cancel = Button(ask, CANCEL or "Cancel", 90, 22)
		ask.cancel:SetPoint("BOTTOMLEFT", ask, "BOTTOM", 4, 12)
		ask.cancel:SetScript("OnClick", function()
			ask:Hide()
		end)
		ask.ok:SetScript("OnClick", function()
			ask:Hide()
			if ask.onOk then
				ask.onOk(ask.edit:GetText())
			end
		end)
		ask.edit:SetScript("OnEnterPressed", function()
			ask.ok:Click()
		end)
		ask.edit:SetScript("OnEscapePressed", function()
			ask:Hide()
		end)
	end
	ask.title:SetText(title)
	ask:SetHeight(96 + math.max(0, (ask.title:GetStringHeight() or 14) - 14))
	ask:Raise()
	ask.edit:SetText(initial or "")
	ask.onOk = onOk
	ask:Show()
	ask.edit:SetFocus()
	ask.edit:HighlightText()
end

local confirm
-- okOnly: a notice with a single OK button.
function UI.Confirm(message, onYes, okOnly)
	if not confirm then
		confirm = Panel(UIParent, "ConsumePrepConfirm")
		tinsert(UISpecialFrames, "ConsumePrepConfirm")
		confirm:SetSize(340, 110)
		confirm:SetPoint("CENTER", 0, 120)
		confirm:SetFrameStrata("FULLSCREEN_DIALOG")
		confirm:EnableMouse(true)
		confirm.text = Text(confirm, "GameFontHighlight", "")
		confirm.text:SetPoint("TOPLEFT", 14, -14)
		confirm.text:SetPoint("TOPRIGHT", -14, -14)
		confirm.text:SetJustifyH("CENTER")
		confirm.yes = Button(confirm, YES or "Yes", 90, 22)
		confirm.yes:SetPoint("BOTTOMRIGHT", confirm, "BOTTOM", -4, 12)
		confirm.no = Button(confirm, NO or "No", 90, 22)
		confirm.no:SetPoint("BOTTOMLEFT", confirm, "BOTTOM", 4, 12)
		confirm.no:SetScript("OnClick", function()
			confirm:Hide()
		end)
		confirm.yes:SetScript("OnClick", function()
			confirm:Hide()
			if confirm.onYes then
				confirm.onYes()
			end
		end)
	end
	confirm.text:SetText(message)
	-- grow with the message so long text never runs into the buttons
	confirm:SetHeight(math.max(90, (confirm.text:GetStringHeight() or 14) + 62))
	confirm:Raise()
	confirm.onYes = onYes
	confirm.no:SetShown(not okOnly)
	confirm.yes:ClearAllPoints()
	if okOnly then
		confirm.yes:SetText(OKAY or "OK")
		confirm.yes:SetPoint("BOTTOM", confirm, "BOTTOM", 0, 12)
	else
		confirm.yes:SetText(YES or "Yes")
		confirm.yes:SetPoint("BOTTOMRIGHT", confirm, "BOTTOM", -4, 12)
	end
	confirm:Show()
end

-------------------------------------------------------------------------------------------
-- Send dialog: pick items and quantities before creating the Auctionator list
-------------------------------------------------------------------------------------------
local SD

local function CreateSendRow(parent)
	local row = CreateFrame("Button", nil, parent)
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.check:SetSize(20, 20)
	row.check:SetPoint("LEFT", 4, 0)
	row.check:SetScript("OnClick", function(self)
		local c = row.cand
		c.checked = self:GetChecked() and true or false
		ns.SetSendChoice(SD.specKey, c.key, c.checked)
		UI.RefreshSendDialog(true)
	end)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.icon:SetPoint("LEFT", row.check, "RIGHT", 2, 0)
	row.lock = UI.SoulboundBadge(row, row.icon)
	row.name = Text(row, "GameFontHighlight", "")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetWidth(230)
	row.name:SetWordWrap(false)
	row.have = Text(row, "GameFontHighlight", "")
	row.have:SetPoint("LEFT", 300, 0)
	row.need = Text(row, "GameFontHighlight", "")
	row.need:SetPoint("LEFT", 350, 0)
	row.qty = EditBox(row, 46)
	row.qty:SetPoint("LEFT", 404, 0)
	row.qty:SetJustifyH("CENTER")
	row.qty:SetScript("OnTextChanged", function(self, user)
		if user and row.cand then
			local n = tonumber(self:GetText())
			row.cand.qty = n and math.max(0, math.floor(n)) or 0
			-- typing an amount ticks the item
			if row.cand.qty > 0 and not row.cand.checked then
				row.cand.checked = true
				row.check:SetChecked(true)
				ns.SetSendChoice(SD.specKey, row.cand.key, true)
			end
			UI.RefreshSendDialog(true)
		end
	end)
	row.qty:SetScript("OnTabPressed", function(self)
		self:ClearFocus()
	end)
	-- send the crafting / quest materials instead of the item
	row.mats = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.mats:SetSize(20, 20)
	row.mats:SetPoint("LEFT", 474, 0)
	row.mats:SetScript("OnClick", function(self)
		local c = row.cand
		c.asMats = self:GetChecked() and true or false
		ns.SetSendAsMats(SD.specKey, c.key, c.asMats)
		c.sendable = not c.soulbound or c.asMats
		if not c.sendable then
			c.checked = false
		elseif c.soulbound and c.asMats and not c.checked then
			c.checked = true
		end
		UI.RefreshSendDialog()
	end)
	row.mats:SetScript("OnEnter", function(self)
		local c = row.cand
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("As materials", 1, 1, 1)
		if c and c.recipe then
			GameTooltip:AddLine(c.recipe.quest and ("Send the items for the " .. c.recipe.quest .. ":") or "Send what it's crafted from instead:", 0.8, 0.8, 0.8, true)
			local crafts = math.ceil((c.qty or 0) / math.max(1, c.recipe.makes or 1))
			for _, m in ipairs(c.recipe.mats) do
				GameTooltip:AddDoubleLine(m[3], tostring(m[2] * math.max(crafts, 1)), 1, 1, 1, 1, 1, 1)
			end
			if c.recipe.learned then
				GameTooltip:AddLine("Recipe read from your profession window.", 0.5, 0.5, 0.5)
			end
		end
		GameTooltip:Show()
	end)
	row.mats:SetScript("OnLeave", GameTooltip_Hide)
	AddItemHover(row, function(r)
		return r.cand and r.cand.def
	end)
	row:SetScript("OnClick", function(self)
		self.check:Click()
	end)
	return row
end

local function CreateSendDialog()
	SD = Panel(UIParent, "ConsumePrepSendDialog")
	SD:SetSize(580, 470)
	SD:SetPoint("CENTER", 0, 20)
	SD:SetFrameStrata("DIALOG")
	SD:EnableMouse(true)
	SD:SetMovable(true)
	SD:RegisterForDrag("LeftButton")
	SD:SetScript("OnDragStart", SD.StartMoving)
	SD:SetScript("OnDragStop", SD.StopMovingOrSizing)
	SD:Hide()
	tinsert(UISpecialFrames, "ConsumePrepSendDialog")

	SD.title = Text(SD, "GameFontNormalLarge", "Send to Auctionator")
	SD.title:SetPoint("TOPLEFT", 14, -12)
	local close = CreateFrame("Button", nil, SD, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)
	SD.sub = Text(SD, "GameFontHighlightSmall", "")
	SD.sub:SetPoint("TOPLEFT", 14, -34)
	SD.sub:SetPoint("RIGHT", SD, "RIGHT", -14, 0)

	local hdr = CreateFrame("Frame", nil, SD)
	hdr:SetPoint("TOPLEFT", 12, -56)
	hdr:SetPoint("TOPRIGHT", -30, -56)
	hdr:SetHeight(16)
	local function col(text, x)
		local fs = Text(hdr, "GameFontNormalSmall", text)
		fs:SetPoint("LEFT", x, 0)
	end
	col("Consumable", 28)
	col("Have", 300)
	col("Need", 350)
	col("Send", 410)
	col("As mats", 462)

	SD.filter = FilterBar(SD, "send", false)
	SD.filter:SetPoint("TOPRIGHT", -30, -8)

	SD.list = CreateList(SD)
	SD.list:SetPoint("TOPLEFT", 12, -74)
	SD.list:SetPoint("BOTTOMRIGHT", -12, 76)

	local all = Button(SD, "All", 60, 20)
	all:SetPoint("BOTTOMLEFT", 12, 46)
	all:SetScript("OnClick", function()
		for _, c in ipairs(SD.cands) do
			if UI.FilterMatch("send", c.name) then
			c.checked = true
			ns.SetSendChoice(SD.specKey, c.key, true)
			end
		end
		UI.RefreshSendDialog()
	end)
	local none = Button(SD, "None", 60, 20)
	none:SetPoint("LEFT", all, "RIGHT", 4, 0)
	none:SetScript("OnClick", function()
		for _, c in ipairs(SD.cands) do
			if UI.FilterMatch("send", c.name) then
			c.checked = false
			ns.SetSendChoice(SD.specKey, c.key, false)
			end
		end
		UI.RefreshSendDialog()
	end)
	local missing = Button(SD, "Only missing", 100, 20)
	missing:SetPoint("LEFT", none, "RIGHT", 4, 0)
	missing:SetScript("OnClick", function()
		ns.ClearSendChoices(SD.specKey)
		UI.OpenSendDialog(SD.raidKey)
	end)
	missing:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Only missing", 1, 1, 1)
		GameTooltip:AddLine("Forget your ticks and amounts: tick only what you're short of, with the missing amount.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	missing:SetScript("OnLeave", GameTooltip_Hide)

	SD.cheap = Check(SD, "Buy the cheapest version", function(on)
		ns.db.settings.sendCheapest = on or nil
		UI.RefreshSendDialog()
	end, "Items with weaker versions (Mighty / Great Rage Potion, Elemental / Dense Sharpening Stone) are sent as whichever version is cheapest on the Auction House right now, same amount. Needs Auctionator prices.")
	SD.cheap:SetPoint("BOTTOMLEFT", 240, 44)

	SD.total = Text(SD, "GameFontHighlightSmall", "")
	SD.total:SetPoint("BOTTOMRIGHT", -14, 50)
	SD.total:SetJustifyH("RIGHT")

	local hint = Text(SD, "GameFontDisableSmall", "Ticks are remembered per spec. Soulbound items can't be bought: they're left out, or sent as their quest materials. Tick As mats to buy what an item is made from.")
	hint:SetPoint("BOTTOMLEFT", 14, 16)
	hint:SetPoint("RIGHT", SD, "RIGHT", -200, 0)

	SD.send = Button(SD, "Send", 90, 22)
	SD.send:SetPoint("BOTTOMRIGHT", -12, 12)
	SD.send:SetScript("OnClick", function()
		local entries = ns.ExpandEntries(SD.cands)
		if ns.SendEntries(ns.ListNameFor(SD.specKey, SD.raidKey), entries) then
			SD:Hide()
		end
	end)
	local cancel = Button(SD, "Cancel", 80, 22)
	cancel:SetPoint("RIGHT", SD.send, "LEFT", -4, 0)
	cancel:SetScript("OnClick", function()
		SD:Hide()
	end)
end

-- raidKey nil = the Prepare plan; otherwise one raid from the Raid Ready tab.
function UI.OpenSendDialog(raidKey)
	if not ns.AuctionatorAvailable() then
		ns.Print("Auctionator is not loaded. Use the Import / Export tab to copy the list instead.")
		return
	end
	if not SD then
		CreateSendDialog()
	end
	SD.specKey = UI.GetViewSpec()
	SD.raidKey = raidKey
	SD.cands = ns.SendCandidates(SD.specKey, raidKey)
	local raid = raidKey and ns.RaidByKey(raidKey)
	SD.title:SetText(raid and ("Send to Auctionator - " .. raid.name) or "Send to Auctionator")
	local scope = raid and string.format("%s, %.1f h", raid.name, ns.db.settings.raidHours[raidKey] or 2)
		or string.format("%.1f h plan", ns.db.settings.hours)
	SD.sub:SetText(string.format("%s (%s)  ->  list \"%s\"", ns.SpecLabel(SD.specKey), scope, ns.ListNameFor(SD.specKey, raidKey)))
	SD:Show()
	SD:Raise()
	UI.RefreshSendDialog()
end

-- keepRows: only update totals (avoid rebuilding while typing in a quantity box)
function UI.RefreshSendDialog(keepRows)
	if not SD or not SD:IsShown() then
		return
	end
	-- what will actually be sent (materials added up, soulbound items left out)
	local entries = ns.ExpandEntries(SD.cands)
	local count, units = #entries, 0
	for _, e in ipairs(entries) do
		units = units + e.qty
	end
	local text = string.format("Sending |cffffffff%d|r items, |cffffffff%d|r units", count, units)
	if ns.PricesAvailable() then
		local cost, _, unpriced = ns.CostOf(ns.ExpandEntries(SD.cands), function(d) return d.qty end)
		if cost > 0 then
			text = text .. string.format(", about %s%s", ns.FormatMoney(cost),
				unpriced > 0 and string.format(" |cff888888(%d not priced)|r", unpriced) or "")
		end
	end
	local need, free = ns.BagSpace(entries)
	if need > 0 then
		text = text .. (need > free and string.format("\n|cffff6655Needs about %d bag slots, you have %d free|r", need, free)
			or string.format("\n|cff888888About %d bag slots (%d free)|r", need, free))
	end
	SD.total:SetText(text)
	SD.send:SetEnabled(count > 0)
	local swaps = 0
	for _, c in ipairs(SD.cands) do
		if c.cheapID and c.checked then
			swaps = swaps + 1
		end
	end
	SD.cheap:SetShown(swaps > 0)
	SD.cheap:SetChecked(ns.db.settings.sendCheapest and true or false)
	SD.cheap.label:SetText(string.format("Buy the cheapest version (%d item%s)", swaps, swaps == 1 and "" or "s"))
	if keepRows then
		for _, row in ipairs(SD.list.used) do
			if row.cand then
				row:SetAlpha(row.cand.checked and 1 or 0.5)
			end
		end
		return
	end
	local list = SD.list
	list:Begin()
	if #SD.cands == 0 then
		local row = list:Acquire("empty", function(parent)
			local r = CreateFrame("Frame", nil, parent)
			r.text = Text(r, "GameFontDisableSmall", "")
			r.text:SetPoint("LEFT", 8, 0)
			return r
		end, 20)
		row.text:SetText("Nothing planned for this scope.")
	end
	for _, c in ipairs(SD.cands) do
		if UI.FilterMatch("send", c.name) then
		local row = list:Acquire("send", CreateSendRow, ROW_H)
		row.cand = c
		row.check:SetChecked(c.checked)
		row.icon:SetTexture(ns.ItemIcon(c.def))
		row.lock:SetShown(c.soulbound and true or false)
		row.name:SetText(ns.ItemQualityColor(c.def) .. c.name .. "|r" .. (c.soulbound and " |cffff8800(soulbound)|r" or ""))
		SetConflictIcon(row, c.def, row.name)
		row.mats:SetShown(c.recipe ~= nil)
		row.mats:SetChecked(c.asMats and true or false)
		row.check:SetEnabled(c.sendable ~= false)
		FitItemHover(row)
		row.have:SetText((c.short == 0 and "|cff55ff55" or "|cffffcc44") .. c.have .. "|r")
		row.need:SetText(c.need)
		row.qty:SetText(tostring(c.qty))
		row:SetAlpha(c.checked and 1 or 0.5)
		end
	end
	list:Finish()
end

-------------------------------------------------------------------------------------------
-- Item editor (add / edit)
-------------------------------------------------------------------------------------------

local function parseNum(text)
	local s = (text or ""):gsub(",", ".")
	return tonumber(strtrim(s))
end

local function CreateEditor()
	U.E = Panel(UIParent, "ConsumePrepEditor")
	U.E:SetSize(440, 470)
	U.E:SetPoint("CENTER", 240, 0)
	U.E:SetFrameStrata("DIALOG")
	U.E:EnableMouse(true)
	U.E:SetMovable(true)
	U.E:RegisterForDrag("LeftButton")
	U.E:SetScript("OnDragStart", U.E.StartMoving)
	U.E:SetScript("OnDragStop", U.E.StopMovingOrSizing)
	U.E:Hide()
	tinsert(UISpecialFrames, "ConsumePrepEditor")
	UI.editor = U.E

	U.E.title = Text(U.E, "GameFontNormalLarge", "")
	U.E.title:SetPoint("TOPLEFT", 14, -12)
	local close = CreateFrame("Button", nil, U.E, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)

	-- item slot: drag an item here
	local slot = CreateFrame("Button", nil, U.E, "BackdropTemplate")
	slot:SetSize(40, 40)
	slot:SetPoint("TOPLEFT", 14, -40)
	slot.icon = slot:CreateTexture(nil, "ARTWORK")
	slot.icon:SetAllPoints()
	slot:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	local function takeCursor()
		local kind, id = GetCursorInfo()
		if kind == "item" and id then
			ClearCursor()
			U.E.id:SetText(tostring(id))
			local name = C_Item.GetItemNameByID(id)
			if name then
				U.E.name:SetText(name)
			else
				ns.RequestItem(id)
				C_Timer.After(0.5, function()
					local n = C_Item.GetItemNameByID(id)
					if n and U.E:IsShown() then
						U.E.name:SetText(n)
					end
				end)
			end
			U.E:RefreshIcon()
		end
	end
	slot:SetScript("OnReceiveDrag", takeCursor)
	slot:SetScript("OnClick", takeCursor)
	slot:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local id = tonumber(U.E.id:GetText())
		if id then
			GameTooltip:SetItemByID(id)
		else
			GameTooltip:SetText("Drop an item here", 1, 1, 1)
			GameTooltip:AddLine("Drag an item from your bags (or pick one up and click) to fill in its name and ID.", nil, nil, nil, true)
		end
		GameTooltip:Show()
	end)
	slot:SetScript("OnLeave", GameTooltip_Hide)
	U.E.slot = slot

	function U.E:RefreshIcon()
		local id = tonumber(self.id:GetText())
		self.slot.icon:SetTexture(id and C_Item.GetItemIconByID(id) or 134400)
	end

	local y = -40
	local function label(text, x, yy)
		local fs = Text(U.E, "GameFontNormalSmall", text)
		fs:SetPoint("TOPLEFT", x, yy)
		return fs
	end

	label("Name", 64, y)
	U.E.name = EditBox(U.E, 250)
	U.E.name:SetPoint("TOPLEFT", 66, y - 14)
	U.E.pick = Button(U.E, "Database", 80, 20)
	U.E.pick:SetPoint("LEFT", U.E.name, "RIGHT", 6, 0)
	U.E.pick:SetScript("OnClick", function(self)
		UI.OpenDatabaseMenu(self)
	end)
	y = y - 44
	label("Item ID", 14, y)
	U.E.id = EditBox(U.E, 90, true)
	U.E.id:SetPoint("TOPLEFT", 16, y - 14)
	U.E.id:SetScript("OnTextChanged", function()
		U.E:RefreshIcon()
	end)
	label("Category", 130, y)
	U.E.cat = Button(U.E, "", 160, 20)
	U.E.cat:SetPoint("TOPLEFT", 130, y - 14)
	U.E.cat:SetScript("OnClick", function(self)
		OpenMenu(self, function(_, root)
			for _, c in ipairs(ns.db.categories) do
				root:CreateRadio(c.name, function()
					return U.E.state.cat == c.key
				end, function()
					U.E.state.cat = c.key
					U.E:Update()
				end)
			end
			root:CreateDivider()
			root:CreateButton("New category...", function()
				UI.AskText("New category name", "", function(text)
					local cat = ns.AddCategory(text)
					if cat then
						U.E.state.cat = cat.key
						U.E:Update()
					end
				end)
			end)
		end)
	end)
	y = y - 46

	label("How to compute the amount", 14, y)
	U.E.mode = Button(U.E, "", 260, 20)
	U.E.mode:SetPoint("TOPLEFT", 16, y - 14)
	U.E.mode:SetScript("OnClick", function(self)
		OpenMenu(self, function(_, root)
			for _, m in ipairs({ "duration", "perBoss", "perHour", "fixed" }) do
				root:CreateRadio(MODE_LABEL[m], function()
					return U.E.state.mode == m
				end, function()
					U.E.state.mode = m
					U.E:Update()
				end)
			end
		end)
	end)
	y = y - 44

	-- mode-specific fields
	U.E.durGroup = CreateFrame("Frame", nil, U.E)
	U.E.durGroup:SetPoint("TOPLEFT", 0, y)
	U.E.durGroup:SetSize(440, 70)
	local function glabel(parent, text, x, yy)
		local fs = Text(parent, "GameFontNormalSmall", text)
		fs:SetPoint("TOPLEFT", x, yy)
		return fs
	end
	glabel(U.E.durGroup, "Buff duration (min)", 14, 0)
	U.E.dur = EditBox(U.E.durGroup, 60, true)
	U.E.dur:SetPoint("TOPLEFT", 16, -14)
	glabel(U.E.durGroup, "Charges per item", 140, 0)
	U.E.charges = EditBox(U.E.durGroup, 50, true)
	U.E.charges:SetPoint("TOPLEFT", 142, -14)
	glabel(U.E.durGroup, "Applied at once", 260, 0)
	U.E.mult = EditBox(U.E.durGroup, 50, true)
	U.E.mult:SetPoint("TOPLEFT", 262, -14)
	U.E.persist = Check(U.E.durGroup, "Survives death (flask / weapon buff)", nil, "If unticked, a re-buff is counted for each expected death.")
	U.E.persist:SetPoint("TOPLEFT", 12, -40)
	U.E.durHint = Text(U.E.durGroup, "GameFontDisableSmall", "")
	U.E.durHint:SetPoint("LEFT", U.E.persist.label, "RIGHT", 10, 0)

	U.E.rateGroup = CreateFrame("Frame", nil, U.E)
	U.E.rateGroup:SetPoint("TOPLEFT", 0, y)
	U.E.rateGroup:SetSize(440, 70)
	glabel(U.E.rateGroup, "Uses per raid hour", 14, 0)
	U.E.rate = EditBox(U.E.rateGroup, 60, true)
	U.E.rate:SetPoint("TOPLEFT", 16, -14)
	local rh = Text(U.E.rateGroup, "GameFontDisableSmall", "e.g. mana potions on cooldown: ~4-6 per hour of fights")
	rh:SetPoint("TOPLEFT", 100, -18)

	U.E.bossGroup = CreateFrame("Frame", nil, U.E)
	U.E.bossGroup:SetPoint("TOPLEFT", 0, y)
	U.E.bossGroup:SetSize(440, 70)
	glabel(U.E.bossGroup, "Uses per attempt", 14, 0)
	U.E.perBoss = EditBox(U.E.bossGroup, 60, true)
	U.E.perBoss:SetPoint("TOPLEFT", 16, -14)
	glabel(U.E.bossGroup, "+ per hour of trash", 140, 0)
	U.E.trash = EditBox(U.E.bossGroup, 60, true)
	U.E.trash:SetPoint("TOPLEFT", 142, -14)
	local bh = Text(U.E.bossGroup, "GameFontDisableSmall", "Need = per attempt x (bosses + deaths) + trash x raid hours.\n0.5 = every other attempt. Deaths are set on Readiness.")
	bh:SetPoint("TOPLEFT", 16, -38)
	bh:SetJustifyH("LEFT")

	U.E.fixedGroup = CreateFrame("Frame", nil, U.E)
	U.E.fixedGroup:SetPoint("TOPLEFT", 0, y)
	U.E.fixedGroup:SetSize(440, 70)
	glabel(U.E.fixedGroup, "Amount per raid night", 14, 0)
	U.E.fixed = EditBox(U.E.fixedGroup, 60, true)
	U.E.fixed:SetPoint("TOPLEFT", 16, -14)
	local fh = Text(U.E.fixedGroup, "GameFontDisableSmall", "Not scaled by raid time (e.g. fire protection for Onyxia)")
	fh:SetPoint("TOPLEFT", 100, -18)
	y = y - 74

	U.E.raidsLabel = label("Only needed in (none ticked = everywhere)", 14, y)
	U.E.raidsLabel:SetWidth(420)
	U.E.raidsLabel:SetJustifyH("LEFT")
	U.E.raidChecks = {}
	local prev
	for i, raid in ipairs(ns.RAIDS) do
		local c = Check(U.E, raid.name)
		if prev then
			c:SetPoint("LEFT", prev.label, "RIGHT", 10, -1)
		else
			c:SetPoint("TOPLEFT", 12, y - 14)
		end
		U.E.raidChecks[raid.key] = c
		prev = c
	end
	y = y - 44

	label("Note (shown in tooltip)", 14, y)
	U.E.note = EditBox(U.E, 400)
	U.E.note:SetPoint("TOPLEFT", 16, y - 14)
	y = y - 44

	U.E.on = Check(U.E, "Ticked - untick to keep it as an alternative", nil)
	U.E.on:SetPoint("TOPLEFT", 12, y)

	U.E.scope = Text(U.E, "GameFontDisableSmall", "Name, ID, category and note are shared by all specs. Amount settings, raids and on/off are per spec.")
	U.E.scope:SetPoint("BOTTOMLEFT", 14, 44)
	U.E.scope:SetPoint("RIGHT", U.E, "RIGHT", -14, 0)
	U.E.scope:SetJustifyH("LEFT")

	U.E.save = Button(U.E, "Save", 90, 22)
	U.E.save:SetPoint("BOTTOMRIGHT", -12, 12)
	U.E.cancel = Button(U.E, "Cancel", 80, 22)
	U.E.cancel:SetPoint("RIGHT", U.E.save, "LEFT", -4, 0)
	U.E.cancel:SetScript("OnClick", function()
		U.E:Hide()
	end)
	U.E.remove = Button(U.E, "Remove", 80, 22)
	U.E.remove:SetPoint("BOTTOMLEFT", 12, 12)
	U.E.remove:SetScript("OnClick", function()
		if U.E.key then
			ns.RemoveItemFromSpec(UI.GetViewSpec(), U.E.key)
		end
		U.E:Hide()
		UI.Refresh()
	end)
	U.E.reset = Button(U.E, "Defaults", 80, 22)
	U.E.reset:SetPoint("LEFT", U.E.remove, "RIGHT", 4, 0)
	U.E.reset:SetScript("OnClick", function()
		if not U.E.key then
			return
		end
		local entry = ns.GetSpecState(UI.GetViewSpec()).items[U.E.key]
		if entry then
			for _, f in ipairs(ns.PLAN_FIELDS) do
				entry[f] = nil
			end
		end
		ns.db.overrides[U.E.key] = nil
		UI.OpenEditor(U.E.key)
		UI.Refresh()
	end)

	U.E.save:SetScript("OnClick", function()
		UI.SaveEditor()
	end)

	function U.E:Update()
		local cat = ns.GetCategory(self.state.cat)
		self.cat:SetText(cat and cat.name or "Other")
		self.mode:SetText(MODE_LABEL[self.state.mode] or "?")
		self.durGroup:SetShown(self.state.mode == "duration")
		self.rateGroup:SetShown(self.state.mode == "perHour")
		self.bossGroup:SetShown(self.state.mode == "perBoss")
		self.fixedGroup:SetShown(self.state.mode == "fixed")
	end
end

-- Opens the editor. key=nil creates a new item (optionally in category catKey).
-------------------------------------------------------------------------------------------
-- Item browser: search every known consumable and add it to your list
-------------------------------------------------------------------------------------------
local BR
local BROWSER_LIMIT = 250

-- How a newly added item is planned, from its type.
local function defaultsFor(sub, id)
	local dur = ns.Database.Duration(id)
	if sub == 3 then
		return { mode = "duration", dur = dur or 120 }
	elseif sub == 2 or sub == 5 or sub == 6 or sub == 4 then
		return { mode = "duration", dur = dur or 60 }
	elseif sub == 1 or sub == 0 or sub == 7 then
		return { mode = "perBoss", perBoss = 1 }
	end
	return { mode = "fixed", fixed = 1 }
end

-- Adds an item (built-in or not) to the current spec's list, in a category. Returns its key.
function UI.AddFromBrowser(result, catKey)
	local spec = UI.GetViewSpec()
	local key = ns.FindItemKey(result.id, nil)
	if not key then
		local fields = defaultsFor(result.sub, result.id)
		fields.name, fields.id, fields.cat = result.name, result.id, catKey or "OTHER"
		key = ns.CreateCustomItem(fields)
	elseif catKey and ns.GetDef(key).cat ~= catKey and not ns.GetSpecState(spec).items[key] then
		ns.SetDefFields(key, { cat = catKey })
	end
	local entry = ns.AddItemToSpec(spec, key, true)
	entry.on = true
	ns.db.collapsed[ns.GetDef(key).cat] = nil
	UI.Refresh()
	return key
end

local function onList(id)
	local key = ns.FindItemKey(id, nil)
	return key and ns.GetSpecState(UI.GetViewSpec()).items[key] ~= nil
end

local function CreateBrowserRow(parent)
	local row = CreateFrame("Button", nil, parent)
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(20, 20)
	row.icon:SetPoint("LEFT", 6, 0)
	row.lock = UI.SoulboundBadge(row, row.icon)
	row.name = Text(row, "GameFontHighlight", "")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -300, 0)
	row.name:SetWordWrap(false)
	row.kind = Text(row, "GameFontDisableSmall", "")
	row.kind:SetPoint("LEFT", row, "RIGHT", -296, 0)
	row.kind:SetWidth(120)
	row.kind:SetWordWrap(false)
	row.price = Text(row, "GameFontHighlightSmall", "")
	row.price:SetPoint("LEFT", row, "RIGHT", -172, 0)
	row.price:SetWidth(80)
	row.price:SetJustifyH("RIGHT")
	row.add = Button(row, "Add", 70, 20)
	row.add:SetPoint("RIGHT", -6, 0)
	row.add:SetScript("OnClick", function()
		UI.AddFromBrowser(row.result, BR.cat)
		UI.RefreshBrowser()
	end)
	AddItemHover(row, function(r)
		return r.result and { id = r.result.id, name = r.result.name, plain = true }
	end)
	row:SetScript("OnClick", function(self)
		if IsShiftKeyDown() and self.result then
			InsertLink({ id = self.result.id, name = self.result.name })
		end
	end)
	return row
end

function UI.OpenBrowser(catKey)
	if not BR then
		BR = Panel(UIParent, "ConsumePrepBrowser")
		BR:SetSize(680, 540)
		BR:SetPoint("CENTER", 40, 0)
		BR:SetFrameStrata("DIALOG")
		BR:EnableMouse(true)
		BR:SetMovable(true)
		BR:RegisterForDrag("LeftButton")
		BR:SetScript("OnDragStart", BR.StartMoving)
		BR:SetScript("OnDragStop", BR.StopMovingOrSizing)
		tinsert(UISpecialFrames, "ConsumePrepBrowser")
		local title = Text(BR, "GameFontNormalLarge", "Find a consumable")
		title:SetPoint("TOPLEFT", 14, -12)
		local close = CreateFrame("Button", nil, BR, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", -2, -2)
		BR.info = Text(BR, "GameFontDisableSmall", "")
		BR.info:SetPoint("LEFT", title, "RIGHT", 12, -1)

		-- wait for a short pause in typing: the database can hold thousands of items
		local typed = 0
		BR.search = SearchBox(BR, "browser", 220, function()
			typed = typed + 1
			local mine = typed
			C_Timer.After(0.15, function()
				if mine == typed then
					UI.RefreshBrowser()
				end
			end)
		end)
		BR.search:SetPoint("TOPLEFT", 16, -44)
		BR.type = Button(BR, "", 160, 22)
		BR.type:SetPoint("LEFT", BR.search, "RIGHT", 10, 0)
		BR.type:SetScript("OnClick", function(self)
			OpenMenu(self, function(_, root)
				root:CreateRadio("All types", function() return BR.sub == nil end, function()
					BR.sub = nil
					UI.RefreshBrowser()
				end)
				for _, sub in ipairs({ 3, 2, 1, 5, 6, 4, 7, 0, 8 }) do
					root:CreateRadio(ns.SubclassName(sub), function() return BR.sub == sub end, function()
						BR.sub = sub
						UI.RefreshBrowser()
					end)
				end
			end)
		end)
		BR.catBtn = Button(BR, "", 200, 22)
		BR.catBtn:SetPoint("TOPRIGHT", -16, -44)
		BR.catBtn:SetScript("OnClick", function(self)
			OpenMenu(self, function(_, root)
				root:CreateTitle("Add to category")
				for _, c in ipairs(ns.db.categories) do
					root:CreateRadio(c.name, function() return BR.cat == c.key end, function()
						BR.cat = c.key
						UI.RefreshBrowser()
					end)
				end
			end)
		end)
		local addTo = Text(BR, "GameFontHighlightSmall", "Add to")
		addTo:SetPoint("RIGHT", BR.catBtn, "LEFT", -6, 0)

		BR.usable = Check(BR, "Up to my level", function(on)
			-- remembered; on unless you turn it off
			ns.db.settings.browserAllLevels = (not on) or nil
			BR.onlyUsable = on
			UI.RefreshBrowser()
		end, "Hide items that need a higher level than yours. On by default.")
		BR.usable:SetPoint("TOPLEFT", 12, -70)
		BR.buyable = Check(BR, "Buyable only (no soulbound)", function(on)
			BR.onlyBuyable = on
			UI.RefreshBrowser()
		end, "Hide soulbound items, which can't be bought on the Auction House.")
		BR.buyable:SetPoint("LEFT", BR.usable.label, "RIGHT", 16, -1)
		-- what it gives, like Coverage's slots (Stamina elixirs: type Elixir + slot Stamina)
		BR.slotBtn = Button(BR, "", 200, 22)
		BR.slotBtn:SetPoint("TOPRIGHT", -16, -68)
		BR.slotBtn:SetScript("OnClick", function(self)
			OpenMenu(self, function(_, root)
				root:CreateRadio("Any slot", function() return BR.slot == nil end, function()
					BR.slot, BR.retries = nil, 0
					UI.RefreshBrowser()
				end)
				for _, f in ipairs(ns.Database.SLOT_FILTERS) do
					root:CreateRadio(f[2], function() return BR.slot == f[1] end, function()
						BR.slot, BR.retries = f[1], 0
						UI.RefreshBrowser()
					end)
				end
			end)
		end)
		BR.slotBtn:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText("Slot", 1, 1, 1)
			GameTooltip:AddLine("Only items that give this, like the slots in Coverage. Combine it with the type: Elixir + Stamina.", nil, nil, nil, true)
			GameTooltip:AddLine("Read from the item's tooltip, so an item the game hasn't loaded yet shows up a moment later.", 0.7, 0.7, 0.7, true)
			GameTooltip:Show()
		end)
		BR.slotBtn:SetScript("OnLeave", GameTooltip_Hide)
		local slotLabel = Text(BR, "GameFontHighlightSmall", "Slot")
		slotLabel:SetPoint("RIGHT", BR.slotBtn, "LEFT", -6, 0)

		local head = BR:CreateTexture(nil, "ARTWORK")
		head:SetColorTexture(1, 0.82, 0, 0.3)
		head:SetHeight(1)
		head:SetPoint("TOPLEFT", 12, -98)
		head:SetPoint("TOPRIGHT", -12, -98)
		BR.list = CreateList(BR)
		BR.list:SetPoint("TOPLEFT", 10, -102)
		BR.list:SetPoint("BOTTOMRIGHT", -10, 44)

		BR.count = Text(BR, "GameFontDisableSmall", "")
		BR.count:SetPoint("BOTTOMLEFT", 16, 18)
		BR.manual = Button(BR, "Add manually...", 120, 22)
		BR.manual:SetPoint("BOTTOMRIGHT", -14, 12)
		BR.manual:SetScript("OnClick", function()
			BR:Hide()
			UI.OpenEditor(nil, BR.cat)
		end)
		BR.scan = Button(BR, "Scan the Auction House", 170, 22)
		BR.scan:SetPoint("RIGHT", BR.manual, "LEFT", -6, 0)
		BR.scan:SetScript("OnClick", function()
			UI.StartAHScan()
		end)
		ns.AHScan.onChange = function()
			if BR and BR:IsShown() then
				UI.RefreshBrowser()
			end
			UI.RefreshSettings()
		end
	end
	BR.cat = catKey or BR.cat or "OTHER"
	BR.onlyUsable = not ns.db.settings.browserAllLevels
	BR.usable:SetChecked(BR.onlyUsable)
	BR.buyable:SetChecked(BR.onlyBuyable and true or false)
	BR:Show()
	BR.search:SetFocus()
	UI.RefreshBrowser()
end

function UI.RefreshBrowser()
	if not BR or not BR:IsShown() then
		return
	end
	local cat = ns.GetCategory(BR.cat)
	BR.catBtn:SetText((cat and cat.name or "Other") .. "  v")
	BR.type:SetText((BR.sub and ns.SubclassName(BR.sub) or "All types") .. "  v")
	local slotName = "Any slot"
	for _, f in ipairs(ns.Database.SLOT_FILTERS) do
		if f[1] == BR.slot then
			slotName = f[2]
		end
	end
	BR.slotBtn:SetText(slotName .. "  v")
	local shipped, learned = ns.Database.Count()
	BR.info:SetText(string.format("%d consumables in the database%s", shipped + learned,
		learned > 0 and string.format(" (%d learned)", learned) or ""))
	local text = filterState("browser").text or ""
	local results = ns.Database.Search({ text = text, sub = BR.sub, usable = BR.onlyUsable, buyable = BR.onlyBuyable, slot = BR.slot })
	-- some tooltips weren't loaded yet: look again shortly (a few times at most)
	if results.pending and (BR.retries or 0) < 5 then
		BR.retries = (BR.retries or 0) + 1
		C_Timer.After(0.5, UI.RefreshBrowser)
	elseif not results.pending then
		BR.retries = 0
	end
	local list = BR.list
	list:Begin()
	local prices = ns.PricesAvailable()
	for i = 1, math.min(#results, BROWSER_LIMIT) do
		local r = results[i]
		local row = list:Acquire("result", CreateBrowserRow, ROW_H + 2)
		row.result = r
		local def = { id = r.id, name = r.name }
		row.icon:SetTexture(r.icon or ns.ItemIcon(def))
		row.lock:SetShown(r.soulbound or (not r.bindKnown and ns.IsSoulbound(r.id)) or false)
		row.name:SetText(ns.ItemQualityColor(def) .. r.name .. "|r")
		FitItemHover(row) -- the tooltip over the name too, not just the icon
		local kind = r.sub and ns.SubclassName(r.sub) or ""
		if (r.minLevel or 0) > 1 then
			kind = kind .. string.format("  |cff%sLv %d|r", r.minLevel > (ns.PlayerLevel() or 60) and "ff5555" or "888888", r.minLevel)
		end
		row.kind:SetText(kind)
		local price = prices and ns.ItemPrice(r.id)
		row.price:SetText(price and ns.FormatMoney(price) or "")
		local listed = onList(r.id)
		row.add:SetText(listed and "On list" or "Add")
		row.add:SetEnabled(not listed)
	end
	if #results == 0 then
		local row = list:Acquire("empty", function(parent)
			local f = CreateFrame("Frame", nil, parent)
			f.text = Text(f, "GameFontDisableSmall", "")
			f.text:SetPoint("LEFT", 12, 0)
			return f
		end, 24)
		row.text:SetText(shipped + learned == 0 and "The item database is empty. Scan the Auction House, or add the item manually." or "Nothing matches. Try fewer letters, another type, or Add manually.")
	end
	list:Finish()
	BR.count:SetText(#results > BROWSER_LIMIT and string.format("Showing %d of %d. Type more to narrow it down.", BROWSER_LIMIT, #results)
		or string.format("%d found", #results))
	local scanning = ns.AHScan.scanning
	BR.scan:SetText(scanning and "Scanning..." or "Scan the Auction House")
	BR.scan:SetEnabled(not scanning)
end

-- From Settings or the browser: warns when the Auction House isn't open.
function UI.StartAHScan()
	local ok, why = ns.AHScan.Start()
	if not ok then
		UI.Confirm(why, nil, true)
	end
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
					local listed = state.items[item.key] ~= nil
					local prof = ns.ItemProfession(item)
					local profNote = ""
					if prof and not ns.PlayerProfessions()[prof] then
						profNote = " |cffff7777(needs " .. prof .. ")|r"
					end
					sub:CreateButton((listed and "|cff888888" or "") .. item.name .. (listed and " (on list)|r" or "") .. profNote, function()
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

U.parseNum = parseNum
U.CreateEditor = CreateEditor
U.onList = onList

-------------------------------------------------------------------------------------------
-- Coverage: one row per buff slot. What your list gives, what your group gives, the result.
-------------------------------------------------------------------------------------------
local CV
local SP -- the stats side panel
local CV_TEX = { ok = U.TEX.ready, group = U.TEX.ready, clash = U.TEX.notReady, open = U.TEX.waiting }

local function raidTag(d, general)
	if not general or not d.raids or not next(d.raids) then
		return ""
	end
	local t = {}
	for _, r in ipairs(ns.RAIDS) do
		if d.raids[r.key] then
			t[#t + 1] = r.short or r.name
		end
	end
	return #t > 0 and (" |cff888888(" .. table.concat(t, ", ") .. ")|r") or ""
end

local function itemList(defs, general, grey)
	local t = {}
	for _, d in ipairs(defs or {}) do
		local name = d.displayName or d.name
		t[#t + 1] = (grey and ("|cff888888" .. name .. "|r") or name) .. raidTag(d, general)
	end
	return table.concat(t, ", ")
end

-- Which list the window shows: on Prepare, the list you're editing (General or one raid);
-- elsewhere the raid you picked.
function UI.CoverageScope()
	return UI.GetViewSpec(), UI.ReadyRaid and UI.ReadyRaid() or nil
end

-- A Coverage suggestion from the item database becomes an item of yours (with its slot), not
-- ticked yet. Returns the real item.
function UI.AdoptSuggestion(def)
	if not (def and def.fromDB) then
		return def
	end
	local spec = UI.CoverageScope()
	local key = ns.FindItemKey(def.id, nil)
	if not key then
		local fields = defaultsFor(def.sub, def.id)
		fields.name, fields.id, fields.cat, fields.note = def.name, def.id, def.cat or "OTHER", def.note
		fields.stack = def.stack
		if def.cat == "WEAPON" then
			fields.persist = true
		end
		key = ns.CreateCustomItem(fields)
	end
	ns.AddItemToSpec(spec, key, false)
	local real = ns.GetEffective(spec, key)
	return real or def
end

-- Tick or untick an item from the Coverage window (in the list it shows: General or a raid).
local function setTicked(def, on)
	local spec, raid = UI.CoverageScope()
	if on and def.fromDB then
		def = UI.AdoptSuggestion(def)
	elseif on and def.notListed then
		ns.AddItemToSpec(spec, def.key, false)
	end
	if raid then
		ns.SetRaidFields(spec, raid, def.key, { on = on })
	else
		ns.SetSpecFields(spec, def.key, { on = on })
	end
	UI.Refresh()
end
UI.CoverageSetTicked = setTicked

-- Dual wield: put a weapon item on one hand or take it off (the Coverage tab's hand tabs).
-- One item per hand: what was on that hand moves off it. On neither hand: unticked.
function UI.CoverageSetHand(sl, def, hand, on)
	local spec, raid = UI.CoverageScope()
	if on and def.fromDB then
		def = UI.AdoptSuggestion(def)
	end
	local function where(d)
		local m, o = false, false
		for _, x in ipairs(sl.hands.main) do
			m = m or x.key == d.key
		end
		for _, x in ipairs(sl.hands.off) do
			o = o or x.key == d.key
		end
		return m, o
	end
	local function apply(d, m, o)
		local fields
		if not m and not o then
			fields = { on = false, hand = "__nil" }
		else
			fields = { on = true, hand = (m and o) and "both" or (m and "main" or "off") }
		end
		if not ns.GetSpecState(spec).items[d.key] then
			ns.AddItemToSpec(spec, d.key, false)
		end
		if raid then
			ns.SetRaidFields(spec, raid, d.key, fields)
		else
			ns.SetSpecFields(spec, d.key, fields)
		end
	end
	if on then
		-- what's on this hand now moves off it
		for _, x in ipairs(sl.hands[hand]) do
			if x.key ~= def.key then
				local m, o = where(x)
				if hand == "main" then
					m = false
				else
					o = false
				end
				apply(x, m, o)
			end
		end
	end
	local m, o = where(def)
	if hand == "main" then
		m = on
	else
		o = on
	end
	apply(def, m, o)
	UI.Refresh()
end

-- Whether an item is ticked in the list the window shows (General or a raid).
function UI.CoverageIsTicked(key)
	local spec, raid = UI.CoverageScope()
	if not ns.GetSpecState(spec).items[key] then
		return false
	end
	local def = ns.GetEffective(spec, key, raid)
	return def ~= nil and def.on ~= false
end

-- Click a slot: a menu of its items to tick and untick.
local function slotMenu(owner, sl)
	OpenMenu(owner, function(_, root)
		root:CreateTitle(sl.label)
		local seen = {}
		local function entry(d, note)
			if seen[d.key] then
				return
			end
			seen[d.key] = true
			-- read the list as it is now (the menu stays open while you click)
			local function ticked()
				return UI.CoverageIsTicked(d.key)
			end
			root:CreateCheckbox((d.displayName or d.name) .. (note and (" |cff888888" .. note .. "|r") or ""), ticked, function()
				local on = not ticked()
				if on and not ns.GetSpecState((UI.CoverageScope())).items[d.key] then
					d.notListed = true
				end
				setTicked(d, on)
			end)
		end
		for _, d in ipairs(sl.items) do
			entry(d)
		end
		for _, d in ipairs(sl.skip) do
			entry(d, "(not needed)")
		end
		for _, d in ipairs(sl.partial) do
			entry(d, "(part replaced)")
		end
		for _, d in ipairs(sl.options) do
			entry(d)
		end
		if #sl.extra > 0 then
			root:CreateTitle("Not on your list")
			for i = 1, math.min(#sl.extra, 8) do
				entry(sl.extra[i])
			end
		end
		if not next(seen) then
			root:CreateTitle("|cff888888Only a group buff fills this slot.|r")
		end
	end)
end

-- Left-click: untick what fills the slot (your own items; a group buff stays), or, when
-- nothing of yours is ticked, tick the suggestion.
local function toggleSlot(sl)
	local names = {}
	for _, list in ipairs({ sl.items, sl.skip, sl.partial }) do
		for _, d in ipairs(list) do
			if UI.CoverageIsTicked(d.key) then
				setTicked(d, false)
				names[#names + 1] = d.displayName or d.name
			end
		end
	end
	if #names > 0 then
		ns.Print("Unticked %s.", table.concat(names, ", "))
		return
	end
	local sug = sl.options[1] or sl.extra[1]
	if sug then
		setTicked(sug, true)
		ns.Print("Ticked %s.", sug.displayName or sug.name)
	end
end

UI.CoverageToggle = toggleSlot

function UI.CoverageTooltip(self)
	do
		local sl = self.slot
		if not sl then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(sl.label, 1, 1, 1)
		local general = self.general
		if #sl.items > 0 then
			GameTooltip:AddLine("From your list: " .. itemList(sl.items, general), 0.85, 0.85, 0.85, true)
		end
		for _, g in ipairs(sl.group) do
			if g.replaces then
				GameTooltip:AddLine("From your group: " .. g.name .. " (replaces consumables for this stat)", 0.4, 0.75, 1, true)
			elseif #sl.items > 0 then
				GameTooltip:AddLine("Stacks: " .. g.name .. " adds on top of your consumable. Both count.", 0.4, 1, 0.4, true)
			else
				GameTooltip:AddLine("From your group: " .. g.name .. " (a consumable here would stack with it)", 0.4, 0.75, 1, true)
			end
		end
		if #sl.skip > 0 then
			GameTooltip:AddLine("Not needed, not bought: " .. itemList(sl.skip, general), 0.4, 1, 0.4, true)
		end
		if #sl.partial > 0 then
			GameTooltip:AddLine("Only this part is replaced (the rest still counts): " .. itemList(sl.partial, general), 0.7, 0.7, 0.7, true)
		end
		if #sl.options > 0 then
			GameTooltip:AddLine("Unticked on your list: " .. itemList(sl.options, general), 0.6, 0.6, 0.6, true)
		end
		if #sl.extra > 0 then
			GameTooltip:AddLine("Not on your list: " .. itemList({ unpack(sl.extra, 1, math.min(#sl.extra, 6)) }, false), 0.6, 0.6, 0.6, true)
		end
		GameTooltip:AddLine("Click: untick this slot's items (or tick the suggestion).  Right-click: choose items.", 0.4, 1, 0.4, true)
		local reason = sl.state == "clash" and ns.STACK_REASONS[sl.slot]
		if reason then
			GameTooltip:AddLine(reason, 1, 0.47, 0.4, true)
		end
		GameTooltip:Show()
	end
end

local BORDER = { ok = { 0.25, 0.85, 0.3 }, group = { 0.3, 0.65, 1 }, clash = { 1, 0.35, 0.3 }, open = { 0.35, 0.35, 0.35 },
	stack = { 0.4, 1, 0.4 } }

-- your consumable and a group buff both count in this slot: the best case
local function stacks(sl)
	return sl.state == "ok" and #sl.group > 0
end

local function groupIcon(g)
	local b = g and ns.ClassBuffs.ByKey(g.key)
	return b and ns.ClassBuffs.Icon(b)
end

-------------------------------------------------------------------------------------------
-- Slot list view: the slots on the left (what fills each, how many you have), and on the
-- right every consumable for the picked slot, to tick and untick.
-------------------------------------------------------------------------------------------
local SLOT_W, SLOT_H, ITEM_H = 236, 40, 26

local function haveText(n)
	return n > 0 and ("|cffffffff" .. n .. "|r") or "|cff6666660|r"
end

local function CreateSlotButton(parent)
	local b = CreateFrame("Button", nil, parent)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b.sel = b:CreateTexture(nil, "BACKGROUND")
	b.sel:SetAllPoints()
	b.sel:SetColorTexture(1, 0.82, 0, 0.12)
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	b.border = b:CreateTexture(nil, "BORDER")
	b.border:SetSize(34, 34)
	b.border:SetPoint("LEFT", 4, 0)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(30, 30)
	b.icon:SetPoint("CENTER", b.border, "CENTER")
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b.count = Text(b, "NumberFontNormalSmall", "")
	b.count:SetPoint("BOTTOMRIGHT", b.border, "BOTTOMRIGHT", -1, 2)
	b.label = Text(b, "GameFontDisableSmall", "")
	b.label:SetPoint("TOPLEFT", b.border, "TOPRIGHT", 8, -1)
	b.label:SetPoint("RIGHT", b, "RIGHT", -24, 0)
	b.label:SetJustifyH("LEFT")
	b.label:SetWordWrap(false)
	b.name = Text(b, "GameFontHighlight", "")
	b.name:SetPoint("BOTTOMLEFT", b.border, "BOTTOMRIGHT", 8, 1)
	b.name:SetPoint("RIGHT", b, "RIGHT", -24, 0)
	b.name:SetJustifyH("LEFT")
	b.name:SetWordWrap(false)
	b.status = b:CreateTexture(nil, "OVERLAY")
	b.status:SetSize(14, 14)
	b.status:SetPoint("RIGHT", -6, 0)
	b:SetScript("OnClick", function(self, button)
		if not self.slot then
			return
		end
		if button == "RightButton" then
			slotMenu(self, self.slot)
			return
		end
		CV.selSlot = self.slot.slot
		UI.RefreshCoverage()
	end)
	b:SetScript("OnEnter", function(self)
		UI.CoverageTooltip(self)
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	return b
end

local function CreateSlotItemRow(parent)
	local row = CreateFrame("Button", nil, parent)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	row.box = row:CreateTexture(nil, "ARTWORK")
	row.box:SetSize(20, 20)
	row.box:SetPoint("LEFT", 2, 0)
	row.box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
	row.tick = row:CreateTexture(nil, "OVERLAY")
	row.tick:SetAllPoints(row.box)
	row.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(22, 22)
	row.icon:SetPoint("LEFT", row.box, "RIGHT", 4, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	row.have = Text(row, "GameFontHighlightSmall", "")
	row.have:SetPoint("RIGHT", -4, 0)
	row.have:SetWidth(36)
	row.have:SetJustifyH("RIGHT")
	row.state = Text(row, "GameFontDisableSmall", "")
	row.state:SetPoint("RIGHT", row.have, "LEFT", -8, 0)
	row.state:SetWidth(120)
	row.state:SetJustifyH("RIGHT")
	row.state:SetWordWrap(false)
	row.name = Text(row, "GameFontHighlightSmall", "")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetWidth(190)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.effect = Text(row, "GameFontDisableSmall", "")
	row.effect:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
	row.effect:SetPoint("RIGHT", row.state, "LEFT", -8, 0)
	row.effect:SetJustifyH("LEFT")
	row.effect:SetWordWrap(false)
	row:SetScript("OnClick", function(self, button)
		local d = self.def
		if not d then
			return
		end
		if IsShiftKeyDown and IsShiftKeyDown() and d.id then
			InsertLink(d)
			return
		end
		if self.hand and self.slot then
			UI.CoverageSetHand(self.slot, d, self.hand, not self.inHand)
			return
		end
		local on = not UI.CoverageIsTicked(d.key)
		if on and not ns.GetSpecState((UI.CoverageScope())).items[d.key] then
			d.notListed = true
		end
		setTicked(d, on)
	end)
	row:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if self.def and self.def.id then
			GameTooltip:SetItemByID(self.def.id)
		elseif self.groupBuff then
			GameTooltip:SetText(self.groupBuff.name, 0.4, 0.75, 1)
			GameTooltip:AddLine(self.groupBuff.replaces and "From your group. It replaces consumables for this stat, so they aren't bought."
				or "From your group. It stacks with a consumable here.", 1, 1, 1, true)
		end
		if self.def then
			if self.haveDetail then
				local d = self.haveDetail
				GameTooltip:AddLine(string.format("You have %d: bags %d, bank %d, mail %d, other characters %d", self.haveN,
					d.bags or 0, d.bank or 0, d.mail or 0, d.alts or 0), 0.8, 0.8, 0.8, true)
			end
			GameTooltip:AddLine("Click to tick or untick it. Shift-click to link.", 0.4, 1, 0.4)
		end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	return row
end

local function CreateSlotView()
	local SV = CreateFrame("Frame", nil, CV)
	SV:SetPoint("TOPLEFT", 14, -166)
	SV:SetPoint("BOTTOMRIGHT", -14, 70)
	CV.slotView = SV
	-- the sidebar's tabs: the slots that help your spec, and the others
	SV.sideTabs = {}
	for i, t in ipairs({ { "mine", "For your spec" }, { "others", "Others" } }) do
		local b = Button(SV, t[2], SLOT_W / 2 - 2, 20)
		b:SetPoint("TOPLEFT", (i - 1) * (SLOT_W / 2 + 2), 0)
		b:SetScript("OnClick", function()
			CV.sideTab = t[1]
			UI.RefreshCoverage()
		end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(t[2], 1, 1, 1)
			GameTooltip:AddLine(t[1] == "mine" and "Slots that make your class and spec stronger."
				or "Slots that do nothing for your class and spec (Intellect for a warrior, Strength for a mage...). Anything ticked here still counts.", nil, nil, nil, true)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", GameTooltip_Hide)
		b.tab, b.label = t[1], t[2]
		SV.sideTabs[i] = b
	end
	SV.left = CreateList(SV)
	SV.left:SetPoint("TOPLEFT", 0, -24)
	SV.left:SetPoint("BOTTOMLEFT", 0, 0)
	SV.left:SetWidth(SLOT_W)
	local sep = SV:CreateTexture(nil, "ARTWORK")
	sep:SetColorTexture(1, 1, 1, 0.08)
	sep:SetPoint("TOPLEFT", SV, "TOPLEFT", SLOT_W + 10, 0)
	sep:SetPoint("BOTTOMLEFT", SV.left, "BOTTOMRIGHT", 10, 0)
	sep:SetWidth(1)
	SV.head = Text(SV, "GameFontNormal", "")
	SV.head:SetPoint("TOPLEFT", SV, "TOPLEFT", SLOT_W + 22, -2)
	SV.head:SetPoint("RIGHT", SV, "RIGHT", 0, 0)
	SV.head:SetJustifyH("LEFT")
	SV.hint = Text(SV, "GameFontDisableSmall", "")
	SV.hint:SetPoint("TOPLEFT", SV.head, "BOTTOMLEFT", 0, -4)
	SV.hint:SetPoint("RIGHT", SV, "RIGHT", 0, 0)
	SV.hint:SetJustifyH("LEFT")
	SV.right = CreateList(SV)
	SV.right:SetPoint("TOPLEFT", SV, "TOPLEFT", SLOT_W + 20, -40)
	SV.right:SetPoint("BOTTOMRIGHT", 0, 0)
	-- the weapon slot with two weapons: a tab per hand
	SV.tabs = {}
	for i, t in ipairs({ { "main", "Main hand" }, { "off", "Off hand" } }) do
		local b = Button(SV, t[2], 84, 20)
		b:SetPoint("TOPRIGHT", SV, "TOPRIGHT", -(2 - i) * 88, 0)
		b:SetScript("OnClick", function()
			CV.hand = t[1]
			UI.RefreshCoverage()
		end)
		b.hand = t[1]
		SV.tabs[i] = b
	end
	return SV
end

local function CreateSlotHeader(parent)
	local row = CreateFrame("Frame", nil, parent)
	row.text = Text(row, "GameFontNormalSmall", "")
	row.text:SetPoint("BOTTOMLEFT", 2, 3)
	local line = row:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 0.82, 0, 0.25)
	line:SetPoint("BOTTOMLEFT", 0, 1)
	line:SetPoint("BOTTOMRIGHT", 0, 1)
	line:SetHeight(1)
	return row
end

-- every item for one slot: yours first, then the rest of your list, then the rest you could use.
-- hand ("main" / "off"): the weapon slot for one hand (no oils on the off hand).
local function slotItems(sl, hand)
	local out, seen = {}, {}
	local function fits(d)
		return not (hand == "off" and d.mainHand)
	end
	local function add(d, kind)
		if d and not seen[d.key] and fits(d) then
			seen[d.key] = true
			out[#out + 1] = { def = d, kind = kind }
		end
	end
	if hand and sl.hands then
		for _, d in ipairs(sl.hands[hand]) do
			add(d, #sl.hands[hand] > 1 and "clash" or "ticked")
		end
		for _, d in ipairs(sl.items) do
			add(d, "otherhand")
		end
	end
	for _, d in ipairs(sl.items) do
		add(d, sl.state == "clash" and "clash" or "ticked")
	end
	for _, d in ipairs(sl.partial) do
		add(d, "partial")
	end
	for _, d in ipairs(sl.skip) do
		add(d, "skip")
	end
	local rest = {}
	for _, d in ipairs(sl.options) do
		rest[#rest + 1] = { def = d, kind = "listed" }
	end
	for _, d in ipairs(sl.extra) do
		rest[#rest + 1] = { def = d, kind = "extra" }
	end
	for _, r in ipairs(rest) do
		r.have = ns.GetHave(r.def)
	end
	-- what you own first, then the list's own, then the strongest (newer items have higher IDs)
	table.sort(rest, function(a, b)
		if (a.have > 0) ~= (b.have > 0) then
			return a.have > 0
		end
		if a.kind ~= b.kind then
			return a.kind == "listed"
		end
		return (tonumber(a.def.id) or 0) > (tonumber(b.def.id) or 0)
	end)
	for _, r in ipairs(rest) do
		add(r.def, r.kind)
	end
	return out
end

local KIND_TEXT = {
	ticked = "|cff55ff55ticked|r",
	clash = "|cffff7766ticked, doesn't stack|r",
	partial = "|cff888888ticked, part replaced|r",
	skip = "|cff55ff55ticked, not needed|r",
	listed = "|cff888888on your list|r",
	otherhand = "|cff888888ticked, other hand|r",
	extra = "|cff666666not on your list|r",
}

local function fillSlotView(slots)
	local SV = CV.slotView
	local sel
	for _, sl in ipairs(slots) do
		if sl.slot == CV.selSlot then
			sel = sl
		end
	end
	sel = sel or slots[1]
	CV.selSlot = sel and sel.slot
	local left = SV.left
	SV.shownSlots, SV.shownItems = {}, {}
	left:Begin()
	for _, sl in ipairs(slots) do
		local b = left:Acquire("slot", CreateSlotButton, SLOT_H)
		SV.shownSlots[#SV.shownSlots + 1] = b
		b.slot, b.general = sl, CV.general
		b.sel:SetShown(sl == sel)
		local stacked = stacks(sl)
		local c = BORDER[stacked and "stack" or sl.state]
		b.border:SetColorTexture(c[1], c[2], c[3], 1)
		local mine = sl.items[1] or sl.partial[1] or sl.skip[1]
		local g = sl.group[1]
		local name, icon, n
		if sl.hands and (sl.hands.main[1] or sl.hands.off[1]) then
			local mh, oh = sl.hands.main[1], sl.hands.off[1]
			name = (mh and (mh.displayName or mh.name) or "|cff666666none|r") .. " |cff888888/|r "
				.. (oh and (oh.displayName or oh.name) or "|cff666666none|r")
			icon = ns.ItemIcon(mh or oh)
			n = ns.GetHave(mh or oh)
		elseif mine then
			name, icon = mine.displayName or mine.name, ns.ItemIcon(mine)
			n = ns.GetHave(mine)
			if g then
				name = name .. " |cff66ff66+ " .. g.name .. "|r"
			end
		elseif g then
			name, icon = "|cff66bbff" .. g.name .. "|r", groupIcon(g)
		else
			name, icon = "|cff666666none|r", "Interface\\Icons\\INV_Misc_QuestionMark"
		end
		b.icon:SetTexture(icon)
		b.icon:SetDesaturated(sl.state == "open")
		b.icon:SetAlpha(sl.state == "open" and 0.45 or 1)
		b.count:SetText(n and (n > 0 and n or "|cffff55550|r") or "")
		b.label:SetText((stacked and "|cff66ff66" or "") .. sl.label)
		b.name:SetText(name)
		b.status:SetTexture(CV_TEX[sl.state])
	end
	left:Finish()

	local right = SV.right
	right:Begin()
	if not sel then
		SV.head:SetText("")
		SV.hint:SetText("|cff888888Nothing on this list gives a buff yet.|r")
		right:Finish()
		return
	end
	local hand = sel.hands and (CV.hand or "main") or nil
	for _, b in ipairs(SV.tabs) do
		b:SetShown(hand ~= nil)
		if hand == b.hand then
			b:LockHighlight()
		else
			b:UnlockHighlight()
		end
	end
	local items = slotItems(sel, hand)
	SV.head:SetText((hand and (hand == "main" and "Main hand weapon" or "Off hand weapon") or sel.label)
		.. string.format("  |cff888888%d usable|r", #items))
	-- food: grouped by the stat it gives; the spell-school slot: by school
	local foodStat, sectionLabel
	if sel.sections then
		local rank = {}
		for i, k in ipairs(sel.parts or {}) do
			rank[k] = i
		end
		for _, it in ipairs(items) do
			it.stat = it.def.stack or "other"
			it.ticked = it.kind ~= "listed" and it.kind ~= "extra"
		end
		table.sort(items, function(a, b)
			if a.stat ~= b.stat then
				return (rank[a.stat] or 99) < (rank[b.stat] or 99)
			end
			if a.ticked ~= b.ticked then
				return a.ticked
			end
			return (tonumber(a.def.id) or 0) > (tonumber(b.def.id) or 0)
		end)
		foodStat = true
		sectionLabel = function(stat)
			return ns.ClassBuffs.SLOT_LABELS[stat] or "Other"
		end
	elseif sel.slot == "food" then
		local ST = ns.Stats
		local order = { "str", "agi", "sta", "int", "spi", "crit", "ap", "sp", "heal", "hp5", "mp5" }
		local rank = {}
		for i, k in ipairs(order) do
			rank[k] = i
		end
		foodStat = function(d)
			local st = (ST and ST.ITEMS[tonumber(d.id) or 0]) or (d.id and ns.Database.ItemStats(d.id))
			local best, v = nil, -1
			for k, x in pairs(st or {}) do
				if type(x) == "number" and x > v and k ~= "natural" then
					best, v = k, x
				end
			end
			return best or "other", v
		end
		for _, it in ipairs(items) do
			it.stat, it.value = foodStat(it.def)
			it.ticked = it.kind ~= "listed" and it.kind ~= "extra"
		end
		-- the stat group with your ticked food first, then the usual order; strongest first
		local first
		for _, it in ipairs(items) do
			if it.ticked then
				first = first or it.stat
			end
		end
		table.sort(items, function(a, b)
			if a.stat ~= b.stat then
				if a.stat == first or b.stat == first then
					return a.stat == first
				end
				return (rank[a.stat] or 99) < (rank[b.stat] or 99)
			end
			if a.ticked ~= b.ticked then
				return a.ticked
			end
			return (a.value or 0) > (b.value or 0)
		end)
	end
	-- the stacking rule only when two ticked items here really don't stack
	local reason = sel.state == "clash" and ns.STACK_REASONS[sel.slot]
	SV.hint:SetText(reason and ("|cffff7766" .. reason .. "|r")
		or (hand and "Click an item to put it on this hand or take it off. One item per hand."
		or "Click an item to tick or untick it."))
	for _, g in ipairs(sel.group) do
		local row = right:Acquire("item", CreateSlotItemRow, ITEM_H)
		row.def, row.groupBuff, row.haveDetail = nil, g, nil
		row.box:Hide()
		row.tick:Hide()
		row.icon:SetTexture(groupIcon(g))
		row.icon:SetDesaturated(false)
		row.name:SetText("|cff66bbff" .. g.name .. "|r")
		row.effect:SetText(g.replaces and "replaces consumables for this stat" or "stacks with a consumable here")
		row.state:SetText("|cff66bbfffrom your group|r")
		row.have:SetText("")
		row:SetAlpha(1)
	end
	local lastStat
	for _, it in ipairs(items) do
		local d = it.def
		if foodStat and it.stat ~= lastStat then
			lastStat = it.stat
			local h = right:Acquire("hdr", CreateSlotHeader, 22)
			h.text:SetText(sectionLabel and sectionLabel(it.stat)
				or ((ns.Stats.LABELS[it.stat] or (it.stat == "hp5" and "Health regeneration") or "Other") .. " food"))
		end
		local row = right:Acquire("item", CreateSlotItemRow, ITEM_H)
		SV.shownItems[#SV.shownItems + 1] = row
		local n, detail = ns.GetHave(d)
		row.def, row.groupBuff, row.haveN, row.haveDetail = d, nil, n, detail
		local ticked = it.kind == "ticked" or it.kind == "clash" or it.kind == "partial" or it.kind == "skip"
		-- a hand tab: the box shows this hand only
		row.hand, row.slot, row.inHand = hand, sel, nil
		if hand then
			row.inHand = ticked
		end
		row.box:Show()
		row.tick:SetShown(ticked)
		row.icon:SetTexture(ns.ItemIcon(d))
		row.icon:SetDesaturated(n == 0 and not ticked)
		row.name:SetText(ns.ItemQualityColor(d) .. (d.displayName or d.name or "?") .. "|r")
		row.effect:SetText(d.note or "")
		row.state:SetText(KIND_TEXT[it.kind] or "")
		row.have:SetText(haveText(n))
		row:SetAlpha((ticked or n > 0) and 1 or 0.7)
	end
	if #items == 0 and #sel.group == 0 then
		local row = right:Acquire("item", CreateSlotItemRow, ITEM_H)
		row.def, row.groupBuff = nil, nil
		row.box:Hide()
		row.tick:Hide()
		row.icon:SetTexture(nil)
		row.name:SetText("|cff888888none|r")
		row.effect:SetText("")
		row.state:SetText("")
		row.have:SetText("")
	end
	right:Finish()
end

local function CreateCoverage(page)
	-- laid out with a 14 px margin and the old window's header height, so its offsets line up
	CV = CreateFrame("Frame", nil, page)
	CV:SetPoint("TOPLEFT", page, "TOPLEFT", -14, 34)
	CV:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 14, -12)
	CV:SetScript("OnSizeChanged", function()
		UI.RefreshCoverage()
	end)
	CV:SetScript("OnHide", function()
		if SP then
			SP:Hide()
		end
	end)
	CV:SetScript("OnShow", function()
		UI.RefreshCoverage()
	end)
	CV.sub = Text(CV, "GameFontHighlightSmall", "")
	CV.sub:SetPoint("TOPLEFT", 14, -34)
	CV.sub:SetPoint("RIGHT", CV, "RIGHT", -14, 0)
	CV.sub:SetJustifyH("LEFT")

	CV.statsCheck = Check(CV, "Show stats", function(on)
		ns.db.settings.coverageStats = on and true or false
		UI.RefreshCoverage()
	end, "Your stats without buffs and with your plan, in a panel next to the window.")
	CV.statsCheck:SetPoint("TOPRIGHT", -100, -30)
	-- 1. the group buffs to simulate
	local head = Text(CV, "GameFontNormal", "1. Group buffs you'll have")
	head:SetPoint("TOPLEFT", 14, -56)

	local follow = Check(CV, "Follow my group", function(on)
		ns.db.settings.assumeFromGroup = on or nil
		UI.Refresh()
	end, "Read the classes in your group or raid and count on the buffs they can give you (one blessing per paladin). Updates as people join and leave. Off, or out of a group: your own ticks below.")
	follow:SetPoint("TOPRIGHT", -330, -52)
	CV.follow = follow
	local fromGroup = Button(CV, "Copy my group", 110, 20)
	fromGroup:SetPoint("TOPRIGHT", -80, -52)
	fromGroup:SetScript("OnClick", function()
		if not (IsInGroup and IsInGroup()) then
			ns.Print("You're not in a group: tick the buffs you expect by hand.")
			return
		end
		ns.ClassBuffs.AssumeFromGroup()
		UI.Refresh()
	end)
	local none = Button(CV, "None", 60, 20)
	none:SetPoint("LEFT", fromGroup, "RIGHT", 4, 0)
	none:SetScript("OnClick", function()
		ns.db.settings.assumeBuffs = nil
		UI.Refresh()
	end)
	CV.checks = {}
	for i, b in ipairs(ns.ClassBuffs.LIST) do
		local g = ns.ClassBuffs.GIVES[b.key]
		local tip = g and g.replaces and "Replaces consumables that give this stat: they're marked not needed and aren't bought."
			or "Stacks with consumables (shown for the overview)."
		local c = Check(CV, b.name, function(on)
			ns.db.settings.assumeFromGroup = nil -- ticking by hand
			ns.ClassBuffs.SetAssumed(b.key, on)
			UI.Refresh()
		end, tip)
		c:SetPoint("TOPLEFT", 14 + ((i - 1) % 4) * 184, -74 - math.floor((i - 1) / 4) * 22)
		c.key = b.key
		CV.checks[#CV.checks + 1] = c
	end

	-- 2. your slots: on the left what fills each, on the right every item for the picked one
	local head2 = Text(CV, "GameFontNormal", "2. Your slots")
	head2:SetPoint("TOPLEFT", 14, -126)
	CV.verdict = Text(CV, "GameFontNormal", "")
	CV.verdict:SetPoint("LEFT", head2, "RIGHT", 12, 0)
	-- how covered you are: your consumables (green), then your group's buffs (blue)
	local barBg = CV:CreateTexture(nil, "ARTWORK")
	barBg:SetColorTexture(0.15, 0.15, 0.15, 1)
	barBg:SetPoint("TOPLEFT", 14, -146)
	barBg:SetPoint("TOPRIGHT", -14, -146)
	barBg:SetHeight(14)
	CV.barFill = CV:CreateTexture(nil, "OVERLAY")
	CV.barFill:SetPoint("TOPLEFT", barBg, "TOPLEFT")
	CV.barFill:SetHeight(14)
	CV.barFill:SetColorTexture(0.1, 0.45, 0.15, 1)
	CV.barGroup = CV:CreateTexture(nil, "OVERLAY")
	CV.barGroup:SetPoint("TOPLEFT", CV.barFill, "TOPRIGHT")
	CV.barGroup:SetHeight(14)
	CV.barGroup:SetColorTexture(0.12, 0.3, 0.6, 1)
	CV.barText = Text(CV, "GameFontHighlightSmall", "")
	CV.barText:SetPoint("CENTER", barBg, "CENTER", 0, 0)
	CV.barText:SetDrawLayer("OVERLAY", 7)
	-- (dark fills and a black shadow, so the white text reads on them)
	if CV.barText.SetShadowColor then
		CV.barText:SetShadowColor(0, 0, 0, 1)
		CV.barText:SetShadowOffset(1, -1)
	end
	-- hover: what the colours mean, with the counts
	local barHover = CreateFrame("Frame", nil, CV)
	barHover:SetPoint("TOPLEFT", barBg, "TOPLEFT", 0, 2)
	barHover:SetPoint("BOTTOMRIGHT", barBg, "BOTTOMRIGHT", 0, -2)
	barHover:EnableMouse(true)
	barHover:SetScript("OnEnter", function(self)
		local b = CV.barInfo or {}
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText(string.format("%d of %d slots covered (%d%%)", b.filled or 0, b.total or 0, b.pct or 0), 1, 1, 1)
		GameTooltip:AddDoubleLine("|cff2fa83dGreen|r: your consumables", tostring(b.mine or 0), 0.85, 0.85, 0.85, 1, 1, 1)
		if (b.stack or 0) > 0 then
			GameTooltip:AddDoubleLine("   of them stacking with a group buff", tostring(b.stack), 0.4, 1, 0.4, 1, 1, 1)
		end
		GameTooltip:AddDoubleLine("|cff3d7fd9Blue|r: only your group's buffs", tostring(b.group or 0), 0.85, 0.85, 0.85, 1, 1, 1)
		GameTooltip:AddDoubleLine("|cff666666Dark|r: empty slots", tostring(b.open or 0), 0.85, 0.85, 0.85, 1, 1, 1)
		if (b.clash or 0) > 0 then
			GameTooltip:AddDoubleLine("|cffff7766Of the green|r: two items that don't stack", tostring(b.clash), 0.85, 0.85, 0.85, 1, 1, 1)
		end
		GameTooltip:AddLine("Counts the slots for your spec, plus any other slot you ticked something for.", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	barHover:SetScript("OnLeave", GameTooltip_Hide)
	CV.barHover = barHover
	CreateSlotView()

	-- 3. what you don't need with these group buffs
	CV.skipText = Text(CV, "GameFontHighlightSmall", "")
	CV.skipText:SetPoint("BOTTOMLEFT", 14, 42)
	CV.skipText:SetPoint("RIGHT", CV, "RIGHT", -150, 0)
	CV.skipText:SetJustifyH("LEFT")
	CV.skipText:SetHeight(22)
	CV.untick = Button(CV, "Untick them", 120, 22)
	CV.untick:SetPoint("BOTTOMRIGHT", -14, 42)
	CV.untick:SetScript("OnClick", function()
		local spec, raid = UI.CoverageScope()
		local n = 0
		for _, d in ipairs(ns.ClassBuffs.Skippable(spec, raid)) do
			if raid then
				ns.SetRaidFields(spec, raid, d.key, { on = false })
			else
				ns.SetSpecFields(spec, d.key, { on = false })
			end
			n = n + 1
		end
		ns.Print("Unticked %d item%s your group buffs replace.", n, n == 1 and "" or "s")
		UI.Refresh()
	end)
	CV.untick:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Untick them", 1, 1, 1)
		GameTooltip:AddLine("They already aren't bought while these group buffs are ticked. Unticking takes them off your list for good (tick them again on the Prepare tab).", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	CV.untick:SetScript("OnLeave", GameTooltip_Hide)
	CV.summary = Text(CV, "GameFontHighlightSmall", "")
	CV.summary:SetPoint("BOTTOMLEFT", 14, 16)
	CV.summary:SetPoint("RIGHT", CV, "RIGHT", -14, 0)
	CV.summary:SetJustifyH("LEFT")
end

local function fmtStat(stat)
	if ns.Stats.PERCENT[stat] then
		return function(v) return string.format("%.1f%%", v or 0) end
	end
	return function(v) return BreakUpLargeNumbers and BreakUpLargeNumbers(math.floor((v or 0) + 0.5)) or tostring(math.floor((v or 0) + 0.5)) end
end

-- The stats side panel: docked to the main window's right (left if there's no room), like the
-- character sheet. Shown with the Coverage tab; "Show stats" hides it.
local SP_GROUPS = {
	{ "Attributes", { "str", "agi", "sta", "int", "spi" } },
	{ "Melee / ranged", { "ap", "crit" } },
	{ "Spell", { "sp", "heal", "scrit", "mp5" } },
	{ "Defense", { "hp", "mana", "armor" } },
}
local SP_W, SP_ROW = 236, 16

local function CreateStatsPanel(parent, name)
	local P = Panel(parent, name)
	P:SetWidth(SP_W)
	P:EnableMouse(true)
	P.title = Text(P, "GameFontNormal", "Your stats")
	P.title:SetPoint("TOPLEFT", 12, -10)
	P.spec = Text(P, "GameFontDisableSmall", "")
	P.spec:SetPoint("TOPLEFT", 12, -26)
	P.spec:SetPoint("RIGHT", P, "RIGHT", -10, 0)
	P.spec:SetJustifyH("LEFT")
	P.spec:SetWordWrap(false)
	local function colHead(text, x)
		local fs = Text(P, "GameFontNormalSmall", text)
		fs:SetPoint("TOPRIGHT", P, "TOPLEFT", x, -46)
		fs:SetJustifyH("RIGHT")
		return fs
	end
	colHead("No buffs", 150)
	colHead("Planned", SP_W - 12)
	P.rows, P.heads = {}, {}
	local y = -64
	for _, g in ipairs(SP_GROUPS) do
		local h = Text(P, "GameFontNormalSmall", "|cffffd100" .. g[1] .. "|r")
		h:SetPoint("TOPLEFT", 12, y)
		P.heads[#P.heads + 1] = h
		y = y - SP_ROW
		for _, stat in ipairs(g[2]) do
			local r = CreateFrame("Frame", nil, P)
			r:SetPoint("TOPLEFT", 10, y)
			r:SetPoint("RIGHT", P, "RIGHT", -10, 0)
			r:SetHeight(SP_ROW)
			local hl = r:CreateTexture(nil, "HIGHLIGHT")
			hl:SetAllPoints()
			hl:SetColorTexture(1, 1, 1, 0.06)
			r.label = Text(r, "GameFontHighlightSmall", ns.Stats.LABELS[stat])
			r.label:SetPoint("LEFT", 4, 0)
			r.base = Text(r, "GameFontHighlightSmall", "")
			r.base:SetPoint("RIGHT", r, "LEFT", 140, 0)
			r.base:SetJustifyH("RIGHT")
			r.plan = Text(r, "GameFontHighlightSmall", "")
			r.plan:SetPoint("RIGHT", 0, 0)
			r.plan:SetJustifyH("RIGHT")
			r.stat = stat
			r:EnableMouse(true)
			r:SetScript("OnEnter", function(self)
				if not self.fmt then
					return
				end
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetText(ns.Stats.LABELS[self.stat], 1, 1, 1)
				GameTooltip:AddDoubleLine("Without buffs", self.fmt(self.unbuffed), 0.8, 0.8, 0.8, 1, 1, 1)
				GameTooltip:AddDoubleLine("With your plan", self.fmt(self.planned), 0.8, 0.8, 0.8, 0.3, 1, 0.3)
				GameTooltip:AddDoubleLine("You now", self.fmt(self.now), 0.6, 0.6, 0.6, 0.8, 0.8, 0.8)
				GameTooltip:AddLine("With your plan = your ticked consumables (one per slot) plus the group buffs you'll have. An estimate: talents and set bonuses that scale stats aren't counted.", 0.6, 0.6, 0.6, true)
				GameTooltip:Show()
			end)
			r:SetScript("OnLeave", GameTooltip_Hide)
			P.rows[#P.rows + 1] = r
			y = y - SP_ROW
		end
		y = y - 6
	end
	P.note = Text(P, "GameFontDisableSmall", "")
	P.note:SetPoint("TOPLEFT", 12, y - 4)
	P.note:SetPoint("RIGHT", P, "RIGHT", -10, 0)
	P.note:SetJustifyH("LEFT")
	P:SetHeight(-y + 60)
	return P
end

local function placeStatsPanel()
	SP:ClearAllPoints()
	local right = U.F:GetRight() or 0
	local screen = UIParent:GetRight() or 99999
	local scale = (U.F:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
	if right * scale + SP_W * scale > screen then
		SP:SetPoint("TOPRIGHT", U.F, "TOPLEFT", 2, 0)
	else
		SP:SetPoint("TOPLEFT", U.F, "TOPRIGHT", -2, 0)
	end
end

function UI.StatsPanel()
	return SP
end

function UI.RefreshCoverageStats(spec, raid)
	local show = ns.db.settings.coverageStats ~= false
	if CV.statsCheck then
		CV.statsCheck:SetChecked(show)
	end
	if not show then
		if SP then
			SP:Hide()
		end
		return
	end
	if not SP then
		SP = CreateStatsPanel(CV, "ConsumePrepStatsPanel")
	end
	placeStatsPanel()
	SP:Show()
	UI.FillStatsPanel(SP, spec, raid)
end

function UI.FillStatsPanel(P, spec, raid)
	local ok, cmp = pcall(ns.Stats.Compare, spec, raid)
	local specDef = ns.SPECS[spec]
	local _, myClass = UnitClass("player")
	P.spec:SetText(ns.SpecLabel(spec) .. (raid and ns.RaidByKey(raid) and ("  -  " .. ns.RaidByKey(raid).name) or ""))
	if not ok or not cmp then
		P.note:SetText("Stats aren't available right now.")
		return
	end
	-- the role's stats bright, the others dim
	local role = specDef and ns.Stats.ROLE_STATS[specDef.role] or ns.Stats.ROLE_STATS.MSTR
	local main = {}
	for _, k in ipairs(role) do
		main[k] = true
	end
	for _, r in ipairs(P.rows) do
		local stat = r.stat
		local fmt = fmtStat(stat)
		r.fmt = fmt
		r.unbuffed, r.planned, r.now = cmp.unbuffed[stat] or 0, cmp.planned[stat] or 0, cmp.now[stat] or 0
		local diff = r.planned - r.unbuffed
		local up = math.abs(diff) >= (ns.Stats.PERCENT[stat] and 0.05 or 0.5)
		r.base:SetText(fmt(r.unbuffed))
		r.plan:SetText(up and ("|cff55ff55" .. fmt(r.planned) .. "|r") or fmt(r.planned))
		r:SetAlpha(main[stat] and 1 or 0.5)
	end
	local other = specDef and specDef.class ~= myClass
	P.note:SetText(other and ("|cffffcc44Your character's stats, not a " .. ns.SpecLabel(spec) .. "'s.|r")
		or (cmp.readable and "Green: higher with your plan. Hover a stat for details."
			or "In combat buffs can't be read: 'No buffs' may include some."))
end

function UI.CoverageSlotView()
	return CV and CV.slotView
end

function UI.CoverageBar()
	return CV and CV.barHover, CV and CV.barInfo
end

function UI.BuildCoveragePage(page)
	CreateCoverage(page)
end

function UI.OpenCoverage()
	if not (U.F and U.F:IsShown()) then
		UI.Toggle()
	end
	UI.SelectTab(4)
end

function UI.RefreshCoverage()
	-- only while the Coverage tab is open
	if not CV or not (U.F and U.F:IsShown() and ns.db.lastTab == 4) then
		if SP then
			SP:Hide()
		end
		return
	end
	local spec, raid = UI.CoverageScope()
	local r = raid and ns.RaidByKey(raid)
	local general = raid == nil
	CV.general = general
	CV.sub:SetText(ns.SpecLabel(spec) .. "  |cff888888" .. (r and r.name or "General list (every raid and activity)") .. "|r")
	local following = ns.ClassBuffs.FollowGroup() and IsInGroup and IsInGroup()
	CV.follow:SetChecked(ns.ClassBuffs.FollowGroup())
	local assumed = ns.ClassBuffs.Assumed(spec)
	for _, c in ipairs(CV.checks) do
		c:SetChecked(assumed[c.key] == true)
		c:SetAlpha(following and 0.6 or 1)
	end
	local all = ns.ClassBuffs.Coverage(spec, raid, true)
	-- the sidebar tab: your spec's slots, or the others
	local mine, others = {}, {}
	for _, sl in ipairs(all) do
		table.insert(sl.relevant and mine or others, sl)
	end
	local tab = CV.sideTab == "others" and "others" or "mine"
	for _, b in ipairs(CV.slotView.sideTabs) do
		b:SetText(string.format("%s (%d)", b.label, b.tab == "mine" and #mine or #others))
		if b.tab == tab then
			b:LockHighlight()
		else
			b:UnlockHighlight()
		end
	end
	-- counted: your spec's slots, and any other slot you ticked something for
	local slots = {}
	for _, sl in ipairs(all) do
		if sl.relevant or sl.state ~= "open" then
			slots[#slots + 1] = sl
		end
	end
	local filled, clashes, open, groupN, stackN, mineN = 0, 0, 0, 0, 0, 0
	for _, sl in ipairs(slots) do
		if sl.state == "clash" then
			clashes, filled, mineN = clashes + 1, filled + 1, mineN + 1
		elseif sl.state == "ok" then
			filled, mineN = filled + 1, mineN + 1
		elseif sl.state == "group" then
			filled, groupN = filled + 1, groupN + 1
		else
			open = open + 1
		end
		if stacks(sl) then
			stackN = stackN + 1
		end
	end
	fillSlotView(tab == "others" and others or mine)
	local w = CV:GetWidth() - 28
	local total = math.max(1, #slots)
	CV.barFill:SetWidth(math.max(0.01, w * mineN / total))
	CV.barGroup:SetWidth(math.max(0.01, w * groupN / total))
	local pct = math.floor(filled / total * 100 + 0.5)
	CV.barText:SetText(#slots > 0 and string.format("%d%% covered", pct) or "")
	CV.barInfo = { filled = filled, total = #slots, pct = #slots > 0 and pct or 0, mine = mineN, group = groupN,
		open = open, clash = clashes, stack = stackN }
	local stackText = stackN > 0 and string.format("  |cff66ff66+%d stacking|r", stackN) or ""
	if #slots == 0 then
		CV.verdict:SetText("")
	elseif open == 0 and clashes == 0 then
		CV.verdict:SetText("|cff55ff55Fully covered|r" .. (groupN > 0 and string.format(" |cff888888(%d from your group)|r", groupN) or "") .. stackText)
	else
		local bits = {}
		if open > 0 then
			bits[#bits + 1] = string.format("|cffffcc44%d empty|r", open)
		end
		if clashes > 0 then
			bits[#bits + 1] = string.format("|cffff7766%d wasted|r", clashes)
		end
		CV.verdict:SetText(string.format("|cffffffff%d / %d|r covered  ", filled, #slots) .. table.concat(bits, ", ") .. stackText)
	end
	UI.RefreshCoverageStats(spec, raid)
	local skip = ns.ClassBuffs.Skippable(spec, raid)
	CV.skipText:SetText(#skip > 0 and ("|cffffd100Not needed with these group buffs:|r |cff55ff55" .. itemList(skip, general) .. "|r  |cff888888- these aren't bought now.|r")
		or "|cff888888Not needed with these group buffs: nothing (Arcane Intellect, Divine Spirit and Fortitude replace consumables).|r")
	CV.untick:SetEnabled(#skip > 0)
	CV.summary:SetText(string.format("|cffffffff%d|r of |cffffffff%d|r slots covered%s%s. Bright green: yours and a group buff stack. Right-click a slot to choose its items.", filled, #slots,
		clashes > 0 and string.format(", |cffff7766%d with two items that don't stack|r", clashes) or "",
		open > 0 and string.format(", |cffffcc44%d empty|r", open) or ""))
end

-------------------------------------------------------------------------------------------
-- The same stats panel next to the character sheet (C). Settings > Look & feel, or its X.
-------------------------------------------------------------------------------------------
local CP
local function charPanelWanted()
	return ns.db and ns.db.settings and ns.db.settings.charStats ~= false
end

-- How far the character sheet's own parts (its side tabs: Reputation, PvP, ...) stick out
-- past its right edge, so the panel sits clear of them. At least 32 px for the side tabs.
local function charSheetOverhang(cf)
	local right = cf.GetRight and cf:GetRight()
	local most = 32
	if not right or not cf.GetChildren then
		return most
	end
	for _, child in ipairs({ cf:GetChildren() }) do
		if child ~= CP and child.IsShown and child:IsShown() and child.GetRight then
			local r = child:GetRight()
			-- (only parts hanging just past the edge; something far away isn't part of the sheet)
			if r and r > right and r - right < 120 then
				most = math.max(most, math.ceil(r - right))
			end
		end
	end
	return most
end

function UI.CharStatsPanel()
	return CP
end

-- A small button in the character sheet's bottom-right corner: shows / hides the panel.
local CB_BTN
local TAB_W, TAB_H = 118, 22

-- Below the sheet's bottom-right corner, like WowSims' button; moved left past any other
-- addon's button hanging there (WowSims' included), so none overlap.
local function placeCharTab(cf, b)
	b:ClearAllPoints()
	local cfRight, cfBottom = cf.GetRight and cf:GetRight(), cf.GetBottom and cf:GetBottom()
	local right = cfRight
	if cfRight and cfBottom and cf.GetChildren then
		local hanging = {}
		for _, child in ipairs({ cf:GetChildren() }) do
			local cname = child.GetName and child:GetName()
			-- (the game's own bottom tabs stay put on the left)
			local blizzTab = type(cname) == "string" and cname:find("^CharacterFrameTab") ~= nil
			if child ~= b and child ~= CP and not blizzTab and child.IsShown and child:IsShown() and child.GetTop then
				local top, l, r = child:GetTop(), child:GetLeft(), child:GetRight()
				if top and l and r and math.abs(top - cfBottom) <= 8 and r > cfRight - 400 then
					hanging[#hanging + 1] = { l, r }
				end
			end
		end
		for _ = 1, 10 do
			local moved = false
			for _, h in ipairs(hanging) do
				if h[1] < right and h[2] > right - TAB_W then
					right, moved = h[1] - 2, true
				end
			end
			if not moved then
				break
			end
		end
	end
	b:SetPoint("TOPRIGHT", cf, "BOTTOMRIGHT", right and cfRight and (right - cfRight) or 0, 0)
end

local function charToggleButton(cf)
	if CB_BTN then
		return CB_BTN
	end
	local b = CreateFrame("Button", "ConsumePrepCharStatsToggle", cf, "UIPanelButtonTemplate")
	b:SetSize(TAB_W, TAB_H)
	b:SetFrameLevel((cf.GetFrameLevel and cf:GetFrameLevel() or 1) + 10)
	b:SetText("|TInterface\\AddOns\\ConsumePrep\\media\\icon:16:16:0:0|t ConsumePrep")
	b:RegisterForClicks("AnyUp")
	b:SetScript("OnClick", function()
		ns.db.settings.charStats = not charPanelWanted()
		UI.RefreshCharStats()
	end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:SetText("ConsumePrep stats", 1, 1, 1)
		GameTooltip:AddLine(charPanelWanted() and "Click to hide your stats with your planned consumables and group buffs."
			or "Click to show your stats without buffs and with your planned consumables and group buffs.", 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	CB_BTN = b
	return b
end

function UI.CharStatsToggle()
	return CB_BTN
end

function UI.RefreshCharStats()
	local cf = _G.CharacterFrame
	if cf and ns.db then
		local btn = charToggleButton(cf)
		placeCharTab(cf, btn)
		if btn.LockHighlight then
			if charPanelWanted() then
				btn:LockHighlight()
			else
				btn:UnlockHighlight()
			end
		end
	end
	if not cf or not cf:IsShown() or not charPanelWanted() then
		if CP then
			CP:Hide()
		end
		return
	end
	if not CP then
		CP = CreateStatsPanel(cf, "ConsumePrepCharStats")
		CP:SetFrameStrata("HIGH")
		local close = CreateFrame("Button", nil, CP, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", 0, 0)
		close:SetScript("OnClick", function()
			ns.db.settings.charStats = false
			CP:Hide()
			ns.Print("Stats next to the character sheet are off. The ConsumePrep tab below the sheet turns them back on.")
		end)
		CP.title:SetText("ConsumePrep stats")
	end
	CP:ClearAllPoints()
	CP:SetPoint("TOPLEFT", cf, "TOPRIGHT", charSheetOverhang(cf) + 4, 0)
	CP:Show()
	UI.FillStatsPanel(CP, ns.GetCurrentSpec(), UI.ReadyRaid and UI.ReadyRaid() or nil)
end

do
	local hooked = false
	local function hook()
		local cf = _G.CharacterFrame
		if hooked or not cf then
			return
		end
		hooked = true
		cf:HookScript("OnShow", function()
			UI.RefreshCharStats()
		end)
		cf:HookScript("OnHide", function()
			if CP then
				CP:Hide()
			end
		end)
	end
	hook()
	-- buffs and gear change the numbers: refresh while it's open (at most twice a second)
	local ev = CreateFrame("Frame")
	ev:RegisterEvent("PLAYER_LOGIN")
	ev:RegisterEvent("UNIT_AURA")
	ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
	local pending = false
	ev:SetScript("OnEvent", function(_, event, unit)
		if event == "PLAYER_LOGIN" then
			hook()
			return
		end
		if event == "UNIT_AURA" and unit ~= "player" then
			return
		end
		if CP and CP:IsShown() and not pending then
			pending = true
			C_Timer.After(0.5, function()
				pending = false
				UI.RefreshCharStats()
			end)
		end
	end)
end
