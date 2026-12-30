-- ConsumePrep: on-screen widgets.
--   * Buff tracker: a small draggable bar with one icon per consumable type (Flask 1/1,
--     Elixirs 3/4, Food 1/1, ...). Hover a cell to see what's missing; click to open Check.
--   * Minimap button with the ConsumePrep logo.
local _, ns = ...

local issecretvalue = issecretvalue or function()
	return false
end

local ICON_FILE = "Interface\\AddOns\\ConsumePrep\\media\\icon"
local READY = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t"
local NOT_READY = "|TInterface\\RaidFrame\\ReadyCheck-NotReady:14|t"
local WAITING = "|TInterface\\RaidFrame\\ReadyCheck-Waiting:14|t"

local GREEN, YELLOW, RED, ORANGE = "|cff5cff7a", "|cffffd24a", "|cffff5c5c", "|cffffa040"

-- Cell order and labels; any other category is shown as "Other".
local CELLS = {
	{ cat = "FLASK", label = "Flask", icon = 134830 },
	{ cat = "ELIXIR", label = "Elixirs", icon = 134743 },
	{ cat = "FOOD", label = "Food", icon = 133971 },
	{ cat = "WEAPON", label = "Weapon", icon = 135225 },
	{ cat = "BUFF", label = "Buffs", icon = 134838 },
	{ cat = "CAMP", label = "Camp", icon = "Interface\\Icons\\Spell_Fire_Fire" },
	{ cat = "*", label = "Other", icon = 134400 },
}

local function fmtTime(sec)
	if not sec then
		return ""
	end
	if sec >= 3600 then
		return string.format("%dh %02dm", math.floor(sec / 3600), math.floor(sec % 3600 / 60))
	end
	return string.format("%d min", math.ceil(sec / 60))
end

-------------------------------------------------------------------------------------------
-- Tracker data (pure: testable)
-------------------------------------------------------------------------------------------
-- Groups the self-check slots into tracker cells: { label, icon, up, total, expiring, entries }
function ns.TrackerCells(entries)
	local byCat = {}
	for _, cell in ipairs(CELLS) do
		byCat[cell.cat] = { label = cell.label, icon = cell.icon, cat = cell.cat, up = 0, total = 0, entries = {} }
	end
	for _, e in ipairs(entries) do
		local cat = e.used[1].cat
		local cell = byCat[cat] or byCat["*"]
		cell.total = cell.total + 1
		if e.status == "active" or e.status == "expiring" then
			cell.up = cell.up + 1
		end
		if e.status == "expiring" then
			cell.expiring = true
		end
		table.insert(cell.entries, e)
	end
	local cells = {}
	local hidden = ns.db and ns.db.settings.trackerHidden or {}
	for _, c in ipairs(CELLS) do
		local cell = byCat[c.cat]
		if cell.total > 0 and not hidden[c.label] then
			-- show the icon of the item you actually use for this type
			local first = cell.entries[1]
			local def = (first.active and first.active.def) or first.used[1]
			if def.id and C_Item.GetItemIconByID then
				cell.icon = C_Item.GetItemIconByID(def.id) or cell.icon
			end
			cells[#cells + 1] = cell
		end
	end
	return cells
end

-------------------------------------------------------------------------------------------
-- Tracker frame
-------------------------------------------------------------------------------------------
local Tracker = {}
ns.Tracker = Tracker

local T -- the frame
local lastCells, lastChecked, staleInCombat, lastEntries

local CELL_W, CELL_H, PAD, LABEL_W = 54, 26, 4, 34

local function cellTooltip(cellFrame)
	local cell = cellFrame.cell
	-- the quick check panel already shows all of this; don't cover it with a tooltip
	if not cell or (ns.Tracker.PanelShown and ns.Tracker.PanelShown()) then
		return
	end
	-- show the tooltip on the side away from where the quick check panel opens
	local openUp = ns.Tracker.PanelDirection and ns.Tracker.PanelDirection()
	GameTooltip:SetOwner(cellFrame, openUp and "ANCHOR_BOTTOM" or "ANCHOR_TOP")
	GameTooltip:SetText(string.format("%s  %d/%d", cell.label, cell.up, cell.total), 1, 1, 1)
	local raid = ns.RaidByKey(ns.CheckRaidKey())
	GameTooltip:AddLine(string.format("%s - %s", ns.SpecLabel(ns.GetCurrentSpec()), raid and raid.name or ""), 0.6, 0.6, 0.6)
	local missing = 0
	for _, e in ipairs(cell.entries) do
		if e.status == "active" then
			GameTooltip:AddDoubleLine(READY .. " " .. e.active.def.displayName, fmtTime(e.active.remaining), 0.8, 1, 0.8, 0.6, 0.6, 0.6)
		elseif e.status == "expiring" then
			GameTooltip:AddDoubleLine(WAITING .. " " .. e.active.def.displayName, "expires in " .. fmtTime(e.active.remaining), 1, 0.85, 0.4, 1, 0.7, 0.3)
		else
			missing = missing + 1
			local right
			if e.use then
				right = e.useIsAlt and string.format("use %s (%d)", e.use.displayName, e.useCount) or string.format("%d in bags", e.useCount)
			else
				right = "none in bags"
			end
			GameTooltip:AddDoubleLine(NOT_READY .. " " .. e.label, right, 1, 0.5, 0.5, e.use and 1 or 1, e.use and 0.82 or 0.36, e.use and 0 or 0.36)
		end
	end
	if missing > 0 then
		GameTooltip:AddLine(" ")
	end
	GameTooltip:AddLine("Click: quick check for this type.  Shift-click: full Check tab.", 0.5, 0.5, 0.5)
	GameTooltip:AddLine("Right-click: choose raid and what to show.", 0.5, 0.5, 0.5)
	if staleInCombat then
		GameTooltip:AddLine("In combat - showing your last check.", 1, 0.6, 0.2)
	end
	GameTooltip:Show()
end

local function openCheck()
	if not ConsumePrepFrame or not ConsumePrepFrame:IsShown() then
		ns.UI.Toggle()
	end
	ns.UI.SelectTab(3)
end

-- Right-click menu: which raid to track for, which buff types to show, lock / hide.
function Tracker.OpenMenu(owner)
	local s = ns.db.settings
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle("Track for")
		local _, inside = ns.CheckRaidKey()
		for _, raid in ipairs(ns.ActiveContexts()) do
			root:CreateRadio(raid.name, function()
				return (ns.CheckRaidKey()) == raid.key
			end, function()
				ns.UI.SetActiveRaid(raid.key)
			end)
		end
		if inside then
			root:CreateTitle("|cff888888(where you are is used automatically)|r")
		end
		root:CreateDivider()
		root:CreateTitle("Show")
		for _, c in ipairs(CELLS) do
			root:CreateCheckbox(c.label, function()
				return not (s.trackerHidden and s.trackerHidden[c.label])
			end, function()
				s.trackerHidden = s.trackerHidden or {}
				s.trackerHidden[c.label] = not s.trackerHidden[c.label] or nil
				Tracker.Update()
			end)
		end
		root:CreateDivider()
		root:CreateButton("Choose items (Prepare tab)...", function()
			if not ConsumePrepFrame or not ConsumePrepFrame:IsShown() then
				ns.UI.Toggle()
			end
			ns.UI.SelectTab(1)
		end)
		root:CreateCheckbox("Lock position", function()
			return s.trackerLocked
		end, function()
			s.trackerLocked = not s.trackerLocked
		end)
		root:CreateButton("Hide tracker", function()
			s.showTracker = false
			ns.UpdateWidgets()
			ns.Print("Buff tracker hidden. Turn it back on in Settings or with /cprep tracker.")
		end)
	end)
end

-------------------------------------------------------------------------------------------
-- Quick check panel: click the tracker to open a compact list of your buffs right next to
-- it, with Use / Refresh buttons. It opens below the tracker, or above it when there isn't
-- room below (and is kept inside the screen sideways).
-------------------------------------------------------------------------------------------
local QP -- the panel
local quickUse = {} -- secure buttons (on UIParent, positioned over the rows)
local QP_W, QP_ROW, QP_HEAD, QP_FOOT = 350, 24, 24, 28

local STATUS_TEXTURE = {
	active = "Interface\\RaidFrame\\ReadyCheck-Ready",
	expiring = "Interface\\RaidFrame\\ReadyCheck-Waiting",
	missing = "Interface\\RaidFrame\\ReadyCheck-NotReady",
	none = "Interface\\RaidFrame\\ReadyCheck-NotReady",
}

local function hideQuickUse()
	if InCombatLockdown() then
		return
	end
	for _, b in ipairs(quickUse) do
		b:Hide()
	end
end

local function getQuickUse(i)
	local b = quickUse[i]
	if not b then
		b = CreateFrame("Button", "ConsumePrepQuickUse" .. i, UIParent, "SecureActionButtonTemplate, UIPanelButtonTemplate")
		b:SetSize(64, 18)
		b:SetFrameStrata("HIGH")
		b:SetFrameLevel(math.min(9000, ((QP and QP:GetFrameLevel()) or 1) + 30))
		b:RegisterForClicks("AnyUp", "AnyDown")
		b:SetAttribute("type", "item")
		b:Hide()
		-- a short hint only; the item tooltip is on the row's icon and name
		b:HookScript("OnEnter", function(self)
			if self.def then
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:SetText("Use " .. (self.def.displayName or self.def.name or "item"), 1, 1, 1)
				local n = self.def.id and ns.bagCounts[self.def.id]
				if n then
					GameTooltip:AddLine(string.format("%d in your bags", n), 0.7, 0.7, 0.7)
				end
				GameTooltip:Show()
			end
		end)
		b:HookScript("OnLeave", GameTooltip_Hide)
		quickUse[i] = b
	end
	return b
end

local function createPanelRow(parent)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(QP_W - 12, QP_ROW)
	r.status = r:CreateTexture(nil, "ARTWORK")
	r.status:SetSize(14, 14)
	r.status:SetPoint("LEFT", 2, 0)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(18, 18)
	r.icon:SetPoint("LEFT", r.status, "RIGHT", 4, 0)
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
	r.name:SetWidth(165)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.state = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	r.state:SetPoint("LEFT", r.name, "RIGHT", 4, 0)
	r.state:SetPoint("RIGHT", r, "RIGHT", -70, 0)
	r.state:SetJustifyH("LEFT")
	r.state:SetWordWrap(false)
	-- item tooltip over the icon and the name only
	r.hover = CreateFrame("Frame", nil, r)
	r.hover:SetPoint("LEFT", r.icon, "LEFT", 0, 0)
	r.hover:SetHeight(QP_ROW)
	r.hover:SetWidth(190)
	r.hover:EnableMouse(true)
	r.hover:SetScript("OnEnter", function(self)
		local def = r.shownDef
		if def and def.id then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetItemByID(def.id)
			GameTooltip:Show()
		end
	end)
	r.hover:SetScript("OnLeave", GameTooltip_Hide)
	-- where the secure Use button goes
	r.usePH = CreateFrame("Frame", nil, r)
	r.usePH:SetSize(64, 18)
	r.usePH:SetPoint("RIGHT", 0, 0)
	return r
end

local function createPanel()
	QP = CreateFrame("Frame", "ConsumePrepQuickCheck", UIParent, "BackdropTemplate")
	if ns.UI and ns.UI.ScaleFrame then
		ns.UI.ScaleFrame(QP)
	end
	QP:SetSize(QP_W, 100)
	QP:SetFrameStrata("HIGH")
	QP:SetClampedToScreen(true)
	QP:EnableMouse(true)
	QP:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
	QP:SetBackdropColor(0.04, 0.05, 0.08, 0.92)
	QP:SetBackdropBorderColor(1, 1, 1, 0.12)
	QP:Hide()
	QP:SetScript("OnHide", hideQuickUse)
	QP.title = QP:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	QP.title:SetPoint("TOPLEFT", 8, -7)
	QP.title:SetPoint("RIGHT", -26, 0)
	QP.title:SetJustifyH("LEFT")
	local close = CreateFrame("Button", nil, QP, "UIPanelCloseButton")
	close:SetSize(20, 20)
	close:SetPoint("TOPRIGHT", 0, 0)
	close:SetScript("OnClick", function()
		QP:Hide()
	end)
	QP.close = close
	QP.rows = {}
	local full = CreateFrame("Button", nil, QP, "UIPanelButtonTemplate")
	full:SetSize(84, 18)
	full:SetPoint("BOTTOMRIGHT", -6, 5)
	full:SetText("Full check")
	full:SetScript("OnClick", function()
		QP:Hide()
		openCheck()
	end)
	QP.full = full
	local recheck = CreateFrame("Button", nil, QP, "UIPanelButtonTemplate")
	recheck:SetSize(70, 18)
	recheck:SetPoint("RIGHT", full, "LEFT", -4, 0)
	recheck:SetText("Re-check")
	recheck:SetScript("OnClick", function()
		Tracker.Update()
	end)
	QP.recheck = recheck
	QP.note = QP:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	QP.note:SetPoint("BOTTOMLEFT", 8, 9)
	QP.note:SetPoint("RIGHT", recheck, "LEFT", -4, 0)
	QP.note:SetJustifyH("LEFT")
end

-- Opens below the tracker, or above when the space below is too small (and there's more above).
-- Sideways it lines up with the tracker's left edge, or its right edge near the screen's right side.
function Tracker.PanelDirection()
	local h = QP and QP:GetHeight() or 0
	local below = T:GetBottom()
	local top = T:GetTop()
	local screenH = UIParent:GetHeight()
	local above = (top and screenH) and (screenH - top) or nil
	local openUp = (below and above and below < h + 4 and above > below) and true or false
	local left, screenW = T:GetLeft(), UIParent:GetWidth()
	local alignRight = (left and screenW and left + QP_W > screenW) and true or false
	return openUp, alignRight
end

function Tracker.PlacePanel()
	if not (QP and T) then
		return
	end
	local openUp, alignRight = Tracker.PanelDirection()
	local side = alignRight and "RIGHT" or "LEFT"
	QP:ClearAllPoints()
	if openUp then
		QP:SetPoint("BOTTOM" .. side, T, "TOP" .. side, 0, 2)
	else
		QP:SetPoint("TOP" .. side, T, "BOTTOM" .. side, 0, -2)
	end
	QP.openUp = openUp
end

local function layoutQuickUse()
	hideQuickUse()
	if InCombatLockdown() or ns.inCombat or not (QP and QP:IsShown()) then
		return
	end
	local uiScale = UIParent:GetEffectiveScale() or 1
	local n = 0
	for _, r in ipairs(QP.rows) do
		local e = r.entry
		if r:IsShown() and e and e.use and e.status ~= "active" then
			local cx, cy = r.usePH:GetCenter()
			if cx and cy then
				n = n + 1
				local b = getQuickUse(n)
				-- the button takes the panel's size (Settings > Look > Size) and sits on its row
				local scale = (r.usePH:GetEffectiveScale() or uiScale) / uiScale
				b:SetScale(scale)
				b:ClearAllPoints()
				b:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx, cy)
				b:SetAttribute("item", "item:" .. e.use.id)
				b:SetAttribute("target-slot", e.slot)
				b.def = e.use
				b:SetText(e.status == "expiring" and "Refresh" or "Use")
				b:Show()
			end
		end
	end
end

function Tracker.RefreshPanel(entries)
	if not (QP and QP:IsShown()) then
		return
	end
	local raid = ns.RaidByKey(ns.CheckRaidKey())
	local all = entries or QP.lastEntries or {}
	QP.lastEntries = all
	-- a clicked cell shows only its buff type; the raid name shows everything
	local list, filterLabel = all, nil
	if QP.filter then
		list = {}
		for _, cell in ipairs(ns.TrackerCells(all)) do
			if cell.cat == QP.filter then
				list, filterLabel = cell.entries, cell.label
			end
		end
	end
	local up = 0
	for i, e in ipairs(list) do
		local r = QP.rows[i] or createPanelRow(QP)
		QP.rows[i] = r
		r.entry = e
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", QP, "TOPLEFT", 6, -(QP_HEAD + (i - 1) * QP_ROW))
		r.status:SetTexture(STATUS_TEXTURE[e.status])
		local shown = (e.active and e.active.def) or e.use or e.used[1]
		r.icon:SetTexture(ns.ItemIcon(shown))
		r.name:SetText(e.label)
		r.shownDef = shown
		r.hover:SetWidth(18 + 6 + math.min(r.name:GetStringWidth() or 165, 165))
		if e.status == "active" then
			up = up + 1
			r.state:SetText(GREEN .. fmtTime(e.active.remaining) .. "|r")
		elseif e.status == "expiring" then
			up = up + 1
			r.state:SetText(ORANGE .. fmtTime(e.active.remaining) .. "|r")
		elseif e.use then
			r.state:SetText(e.useIsAlt and (YELLOW .. e.use.displayName .. "|r") or string.format("%s%d in bags|r", YELLOW, e.useCount))
		else
			r.state:SetText(RED .. "0 in bags|r")
		end
		r:Show()
	end
	for i = #list + 1, #QP.rows do
		QP.rows[i]:Hide()
		QP.rows[i].entry = nil
	end
	QP.title:SetText(string.format("%s%s  %s%d/%d up|r", raid and raid.name or "", filterLabel and (" - " .. filterLabel) or "",
		up == #list and GREEN or YELLOW, up, #list))
	if #list == 0 then
		QP.note:SetText(QP.filter and "Nothing to show." or "Nothing planned for this raid.")
	elseif staleInCombat then
		QP.note:SetText(ORANGE .. "In combat - last check|r")
	elseif QP.filter then
		QP.note:SetText("Raid name: show all")
	else
		QP.note:SetText("")
	end
	QP:SetHeight(QP_HEAD + math.max(1, #list) * QP_ROW + QP_FOOT)
	Tracker.PlacePanel()
	layoutQuickUse()
end

-- filter: a cell's category key to show only that buff type, nil for all of them.
-- Clicking what's already shown closes the panel; clicking something else switches to it.
function Tracker.TogglePanel(show, filter)
	if not T then
		return
	end
	if not QP then
		createPanel()
	end
	if show == nil then
		show = not (QP:IsShown() and QP.filter == filter)
	end
	QP.filter = filter
	if show then
		if GameTooltip:IsOwned(T) or (GameTooltip:GetOwner() and GameTooltip:GetOwner():GetParent() == T) then
			GameTooltip:Hide()
		end
		QP:Show()
		Tracker.Update()
	else
		QP:Hide()
	end
end

function Tracker.PanelShown()
	return QP and QP:IsShown() and true or false
end

function Tracker.OnCombatStart()
	-- PLAYER_REGEN_DISABLED: last chance to hide the secure buttons
	for _, b in ipairs(quickUse) do
		b:Hide()
	end
	if T and ns.db.settings.trackerHideCombat and not Tracker.preview then
		T:Hide()
		if QP then
			QP:Hide()
		end
		return
	end
	if QP and QP:IsShown() then
		staleInCombat = true
		Tracker.RefreshPanel()
	end
end

local function onTrackerMoved()
	if QP and QP:IsShown() then
		Tracker.PlacePanel()
		layoutQuickUse()
	end
end

local function createCell(parent)
	local c = CreateFrame("Button", nil, parent)
	c:SetSize(CELL_W, CELL_H)
	c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	c:RegisterForDrag("LeftButton")
	c.icon = c:CreateTexture(nil, "ARTWORK")
	c.icon:SetSize(20, 20)
	c.icon:SetPoint("LEFT", 3, 0)
	c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	c.text:SetPoint("LEFT", c.icon, "RIGHT", 4, 0)
	local hl = c:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.08)
	c:SetScript("OnEnter", cellTooltip)
	c:SetScript("OnLeave", GameTooltip_Hide)
	c:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			Tracker.OpenMenu(self)
		elseif IsShiftKeyDown() then
			openCheck()
		else
			Tracker.TogglePanel(nil, self.cell and self.cell.cat)
		end
	end)
	c:SetScript("OnDragStart", function()
		if not ns.db.settings.trackerLocked then
			hideQuickUse()
			T:StartMoving()
		end
	end)
	c:SetScript("OnDragStop", function()
		T:StopMovingOrSizing()
		local point, _, rel, x, y = T:GetPoint()
		ns.db.trackerPos = { point, rel, x, y }
		onTrackerMoved()
	end)
	return c
end

local function createTracker()
	T = CreateFrame("Frame", "ConsumePrepTracker", UIParent, "BackdropTemplate")
	-- follows Settings > Look > Size, like the main window
	if ns.UI and ns.UI.ScaleFrame then
		ns.UI.ScaleFrame(T)
	end
	T:SetSize(120, CELL_H + PAD * 2)
	T:SetFrameStrata("MEDIUM")
	T:SetClampedToScreen(true)
	T:SetMovable(true)
	T:EnableMouse(true)
	T:RegisterForDrag("LeftButton")
	T:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
	T:SetBackdropColor(0.04, 0.05, 0.08, 0.78)
	T:SetBackdropBorderColor(1, 1, 1, 0.12)
	T:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" then
			Tracker.OpenMenu(self)
		elseif not self.dragging then
			Tracker.TogglePanel()
		end
		self.dragging = nil
	end)
	T:SetScript("OnDragStart", function(self)
		if not ns.db.settings.trackerLocked then
			self.dragging = true
			hideQuickUse()
			self:StartMoving()
		end
	end)
	T:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, rel, x, y = self:GetPoint()
		ns.db.trackerPos = { point, rel, x, y }
		onTrackerMoved()
	end)
	-- thin accent line on the left
	local accent = T:CreateTexture(nil, "ARTWORK")
	accent:SetPoint("TOPLEFT", 1, -1)
	accent:SetPoint("BOTTOMLEFT", 1, 1)
	accent:SetWidth(2)
	accent:SetColorTexture(0.36, 1, 0.56, 0.9)
	T.accent = accent
	T.raidLabel = T:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	T.raidLabel:SetPoint("LEFT", 7, 0)
	-- the raid name opens the quick check with every buff
	local raidBtn = CreateFrame("Button", nil, T)
	raidBtn:SetPoint("TOPLEFT", 3, -1)
	raidBtn:SetPoint("BOTTOMLEFT", 3, 1)
	raidBtn:SetWidth(LABEL_W)
	raidBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	raidBtn:RegisterForDrag("LeftButton")
	local rhl = raidBtn:CreateTexture(nil, "HIGHLIGHT")
	rhl:SetAllPoints()
	rhl:SetColorTexture(1, 1, 1, 0.08)
	raidBtn:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			Tracker.OpenMenu(self)
		elseif IsShiftKeyDown() then
			openCheck()
		else
			Tracker.TogglePanel(nil, nil)
		end
	end)
	raidBtn:SetScript("OnEnter", function(self)
		if Tracker.PanelShown() then
			return
		end
		local raid = ns.RaidByKey(ns.CheckRaidKey())
		GameTooltip:SetOwner(self, Tracker.PanelDirection() and "ANCHOR_BOTTOM" or "ANCHOR_TOP")
		GameTooltip:SetText(raid and raid.name or "ConsumePrep", 1, 1, 1)
		GameTooltip:AddLine("Click: all buffs.  Click an icon: just that type.", 0.5, 0.5, 0.5)
		GameTooltip:AddLine("Shift-click: full Check tab.  Right-click: options.", 0.5, 0.5, 0.5)
		GameTooltip:Show()
	end)
	raidBtn:SetScript("OnLeave", GameTooltip_Hide)
	raidBtn:SetScript("OnDragStart", function()
		if not ns.db.settings.trackerLocked then
			hideQuickUse()
			T:StartMoving()
		end
	end)
	raidBtn:SetScript("OnDragStop", function()
		T:StopMovingOrSizing()
		local point, _, rel, x, y = T:GetPoint()
		ns.db.trackerPos = { point, rel, x, y }
		onTrackerMoved()
	end)
	T.raidBtn = raidBtn
	T.cells = {}
	T.empty = T:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	T.empty:SetPoint("CENTER")
	T.empty:SetText("ConsumePrep: nothing planned")
	local p = ns.db.trackerPos
	if p then
		T:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	else
		T:SetPoint("TOP", UIParent, "TOP", 0, -120)
	end
end

-- The tutorial shows the tracker for its step even when it's switched off, above the window.
function Tracker.SetPreview(on)
	Tracker.preview = on or nil
	Tracker.Update()
	if T then
		T:SetFrameStrata(on and "FULLSCREEN_DIALOG" or "MEDIUM")
	end
	return T
end

function Tracker.Update()
	if not ns.db then
		return
	end
	if not ns.db.settings.showTracker and not Tracker.preview then
		if T then
			T:Hide()
		end
		if QP then
			QP:Hide()
		end
		return
	end
	if not T then
		createTracker()
	end
	local cells = lastCells
	local raidKey = ns.CheckRaidKey()
	local raid = ns.RaidByKey(raidKey)
	T.raidLabel:SetText(raid and raid.short or "")
	if ns.AurasReadable() then
		local ok, entries = pcall(ns.BuildSelfCheck, ns.GetCurrentSpec(), raidKey)
		if ok then
			cells = ns.TrackerCells(entries)
			lastCells, lastChecked, staleInCombat = cells, GetTime(), false
			lastEntries = entries
		end
	else
		staleInCombat = true
	end
	cells = cells or {}
	local allUp = true
	for i, cell in ipairs(cells) do
		local c = T.cells[i] or createCell(T)
		T.cells[i] = c
		c.cell = cell
		c:ClearAllPoints()
		c:SetPoint("LEFT", T, "LEFT", PAD + 2 + LABEL_W + (i - 1) * CELL_W, 0)
		c.icon:SetTexture(cell.icon)
		c.icon:SetDesaturated(cell.up == 0)
		c.icon:SetAlpha(cell.up == 0 and 0.6 or 1)
		local color = (cell.up == cell.total) and (cell.expiring and ORANGE or GREEN) or (cell.up == 0 and RED or YELLOW)
		c.text:SetText(color .. cell.up .. "/" .. cell.total .. "|r")
		c:Show()
		if cell.up < cell.total then
			allUp = false
		end
	end
	for i = #cells + 1, #T.cells do
		T.cells[i]:Hide()
	end
	T.empty:SetShown(#cells == 0)
	T:SetWidth(#cells > 0 and (PAD * 2 + 2 + LABEL_W + #cells * CELL_W) or 170)
	T:SetAlpha(staleInCombat and 0.7 or 1)
	T:SetShown(Tracker.ShouldShow(allUp and #cells > 0))
	if not T:IsShown() and QP then
		QP:Hide()
	end
	if allUp and #cells > 0 then
		T.accent:SetColorTexture(0.36, 1, 0.56, 0.9)
	else
		T.accent:SetColorTexture(1, 0.4, 0.35, 0.9)
	end
	Tracker.RefreshPanel(lastEntries)
end

-- When the tracker is on screen (Settings > On screen > Show).
function Tracker.ShouldShow(allUp)
	if Tracker.preview then
		return true
	end
	local s = ns.db.settings
	if s.trackerHideCombat and (ns.inCombat or InCombatLockdown()) then
		return false
	end
	local mode = s.trackerShow or "always"
	if mode == "instance" then
		local inInstance, kind = IsInInstance and IsInInstance()
		return (inInstance and kind ~= "none") or (IsInGroup and IsInGroup()) or false
	elseif mode == "missing" then
		return not allUp
	end
	return true
end

local pending = false
function Tracker.Request()
	if pending then
		return
	end
	pending = true
	C_Timer.After(0.5, function()
		pending = false
		Tracker.Update()
	end)
end

function Tracker.ResetPosition()
	ns.db.trackerPos = nil
	if T then
		T:ClearAllPoints()
		T:SetPoint("TOP", UIParent, "TOP", 0, -120)
		onTrackerMoved()
	end
end

-------------------------------------------------------------------------------------------
-- Minimap button
-------------------------------------------------------------------------------------------
local MinimapButton = {}
ns.MinimapButton = MinimapButton
local M

local function placeMinimapButton()
	if not M then
		return
	end
	local angle = math.rad(ns.db.minimapAngle or 205)
	local radius = (Minimap:GetWidth() / 2) + 10
	M:ClearAllPoints()
	M:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

function MinimapButton.ResetPosition()
	placeMinimapButton()
end

local function minimapTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText("ConsumePrep", 0.36, 1, 0.56)
	local specKey = ns.GetCurrentSpec()
	GameTooltip:AddLine(ns.SpecLabel(specKey), 1, 1, 1)
	GameTooltip:AddLine(" ")
	for _, raid in ipairs(ns.ActiveContexts()) do
		local ok, r = pcall(ns.RaidReadiness, specKey, raid.key)
		if ok then
			if r.total == 0 then
				GameTooltip:AddDoubleLine(raid.name, "nothing planned", 1, 0.82, 0, 0.6, 0.6, 0.6)
			elseif r.missing == 0 then
				GameTooltip:AddDoubleLine(raid.name, READY .. " ready", 1, 0.82, 0, 0.36, 1, 0.48)
			elseif r.haveUnits > 0 then
				GameTooltip:AddDoubleLine(raid.name, string.format("%s %d%% (%d short)", WAITING, r.percent, r.missing), 1, 0.82, 0, 1, 0.8, 0.27)
			else
				GameTooltip:AddDoubleLine(raid.name, string.format("%s nothing yet", NOT_READY), 1, 0.82, 0, 1, 0.36, 0.36)
			end
		end
	end
	GameTooltip:AddLine(" ")
	local news = ns.LevelNews()
	if news then
		GameTooltip:AddLine(string.format("New at level %d: %d consumable%s (open to see)", news.level, #news.items, #news.items == 1 and "" or "s"), 1, 0.82, 0)
	end
	GameTooltip:AddLine("Left-click: open   Right-click: Check   Drag: move", 0.5, 0.5, 0.5)
	GameTooltip:Show()
end

local function createMinimapButton()
	M = CreateFrame("Button", "ConsumePrepMinimapButton", Minimap)
	M:SetSize(31, 31)
	M:SetFrameStrata("MEDIUM")
	M:SetFrameLevel(8)
	M:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	M:RegisterForDrag("LeftButton")
	M:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local bg = M:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(24, 24)
	bg:SetPoint("CENTER")
	bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	-- round "avatar": the logo masked to a circle
	local icon = M:CreateTexture(nil, "ARTWORK")
	icon:SetSize(22, 22)
	icon:SetPoint("CENTER")
	icon:SetTexture(ICON_FILE)
	if icon.SetMask then
		pcall(icon.SetMask, icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
	end
	M.icon = icon
	local border = M:CreateTexture(nil, "OVERLAY")
	border:SetSize(53, 53)
	border:SetPoint("TOPLEFT")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	M:SetScript("OnClick", function(_, button)
		if button == "RightButton" then
			openCheck()
		else
			ns.UI.Toggle()
		end
	end)
	M:SetScript("OnEnter", minimapTooltip)
	M:SetScript("OnLeave", GameTooltip_Hide)
	M:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = GetCursorPosition()
			local scale = Minimap:GetEffectiveScale()
			local cx, cy = Minimap:GetCenter()
			ns.db.minimapAngle = math.deg(math.atan2(my / scale - cy, mx / scale - cx))
			placeMinimapButton()
		end)
	end)
	M:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
	end)
	placeMinimapButton()
end

function MinimapButton.Update()
	if not ns.db or not Minimap then
		return
	end
	if ns.db.settings.showMinimap then
		if not M then
			createMinimapButton()
		end
		M:Show()
	elseif M then
		M:Hide()
	end
end

-- Keep the countdown fresh (expiring buffs) without any events.
C_Timer.NewTicker(30, function()
	if ns.db and ns.db.settings.showTracker then
		Tracker.Update()
	end
end)
