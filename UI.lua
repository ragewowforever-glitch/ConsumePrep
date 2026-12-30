-- ConsumePrep: user interface. Built from plain frames plus a few long-lived Blizzard
-- templates (UIPanelButtonTemplate, UICheckButtonTemplate, InputBoxTemplate) and MenuUtil.
local ADDON, ns = ...
local UI = {}
ns.UI = UI

local issecretvalue = issecretvalue or function()
	return false
end

local ROW_H = 22
local FONT = "GameFontHighlightSmall"
local BACKDROP = {
	-- solid background: the tooltip one lets windows behind show through
	bgFile = "Interface\\Buttons\\WHITE8x8",
	edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 14,
	insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

local TEX = {
	plus = "Interface\\Buttons\\UI-PlusButton-Up",
	minus = "Interface\\Buttons\\UI-MinusButton-Up",
	up = "Interface\\ChatFrame\\UI-ChatIcon-ScrollUp-Up",
	down = "Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up",
	close = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
	edit = "Interface\\Buttons\\UI-GuildButton-PublicNote-Up",
	gear = "Interface\\Buttons\\UI-OptionsButton",
	ready = "Interface\\RaidFrame\\ReadyCheck-Ready",
	notReady = "Interface\\RaidFrame\\ReadyCheck-NotReady",
	waiting = "Interface\\RaidFrame\\ReadyCheck-Waiting",
	arrow = "Interface\\ChatFrame\\ChatFrameExpandArrow",
	revert = "Interface\\Buttons\\UI-RefreshButton",
}

local MODE_LABEL = {
	duration = "Keep buff up (per duration)",
	perHour = "Uses per raid hour",
	perBoss = "Uses per attempt (+ trash per hour)",
	fixed = "Fixed amount per raid",
}

-------------------------------------------------------------------------------------------
-- Widget helpers
-------------------------------------------------------------------------------------------
local function Button(parent, text, w, h)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w or 100, h or 22)
	b:SetText(text or "")
	return b
end

local function IconButton(parent, texture, size, tip)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size or 16, size or 16)
	b:SetNormalTexture(texture)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	if tip then
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(tip, 1, 1, 1)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", GameTooltip_Hide)
	end
	return b
end

-- Copies of the game's font objects with the chosen font and style; changing them updates
-- every text in the window at once (font strings follow their font object).
-- Size is not done here: the whole window scales (UI.ApplyScale), so text and layout grow together.
local fontCache = {}

UI.FONTS = {
	{ key = "default", name = "Game default" },
	{ key = "FRIZ", name = "Friz Quadrata", path = "Fonts\\FRIZQT__.TTF" },
	{ key = "ARIAL", name = "Arial Narrow (thin)", path = "Fonts\\ARIALN.TTF" },
	{ key = "SKURRI", name = "Skurri", path = "Fonts\\SKURRI.TTF" },
	{ key = "MORPHEUS", name = "Morpheus", path = "Fonts\\MORPHEUS.TTF" },
}
UI.FONT_STYLES = {
	{ key = "default", name = "Game default" },
	{ key = "NONE", name = "Plain", flags = "" },
	{ key = "OUTLINE", name = "Outline (bolder)", flags = "OUTLINE" },
	{ key = "THICKOUTLINE", name = "Thick outline (boldest)", flags = "THICKOUTLINE" },
}

-- The built-in fonts, plus any from LibSharedMedia when another addon provides it.
function UI.FontList()
	local list = {}
	for _, f in ipairs(UI.FONTS) do
		list[#list + 1] = f
	end
	local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
	if LSM and LSM.List then
		local seen = {}
		for _, f in ipairs(UI.FONTS) do
			seen[f.name] = true
		end
		for _, name in ipairs(LSM:List("font") or {}) do
			if not seen[name] then
				list[#list + 1] = { key = "LSM:" .. name, name = name, path = LSM:Fetch("font", name) }
			end
		end
	end
	return list
end

local function fontPath(key)
	for _, f in ipairs(UI.FontList()) do
		if f.key == key then
			return f.path
		end
	end
end

local function fontFlags(key)
	for _, f in ipairs(UI.FONT_STYLES) do
		if f.key == key then
			return f.flags
		end
	end
end

local function applyFontScale(f)
	local path, size, flags = f.basePath, f.baseSize, f.baseFlags
	if path and size then
		local s = ns.db and ns.db.settings or {}
		local ok = f:SetFont(fontPath(s.fontFace) or path, size, fontFlags(s.fontStyle) or flags or "")
		if ok == false then
			f:SetFont(path, size, flags or "")
		end
	end
end

-- Window scale: every ConsumePrep window (not the tracker) grows and shrinks as a whole.
local scaledFrames = {}
UI.MIN_SCALE, UI.MAX_SCALE = 0.7, 2.0
UI.MIN_W, UI.MIN_H = 780, 600 -- the main window's smallest size (its layout needs this)

function UI.Scale()
	local s = ns.db and ns.db.settings and ns.db.settings.uiScale or 1
	return math.max(UI.MIN_SCALE, math.min(UI.MAX_SCALE, s))
end

local function ScaleFrame(f)
	scaledFrames[#scaledFrames + 1] = f
	f:SetScale(UI.Scale())
	if f.SetClampedToScreen then
		f:SetClampedToScreen(true)
	end
	return f
end
UI.ScaleFrame = ScaleFrame

-- Shrinks the main window if it would no longer fit on screen at this scale.
function UI.FitToScreen(frame)
	if not (frame and frame.GetEffectiveScale and UIParent.GetWidth) then
		return
	end
	local ratio = (UIParent:GetEffectiveScale() or 1) / (frame:GetEffectiveScale() or 1)
	local maxW = (UIParent:GetWidth() or 0) * ratio - 20
	local maxH = (UIParent:GetHeight() or 0) * ratio - 20
	local w, h = frame:GetWidth(), frame:GetHeight()
	if maxW > 0 and maxH > 0 and w and h and (w > maxW or h > maxH) then
		frame:SetSize(math.max(UI.MIN_W, math.min(w, maxW)), math.max(UI.MIN_H, math.min(h, maxH)))
	end
	-- still too big at the smallest size the layout allows: draw it smaller instead
	local fit = math.min(maxW / UI.MIN_W, maxH / UI.MIN_H)
	if maxW > 0 and maxH > 0 and fit < 1 then
		frame:SetScale((frame:GetScale() or 1) * fit)
	end
end

function UI.ApplyScale()
	local s = UI.Scale()
	for _, f in ipairs(scaledFrames) do
		f:SetScale(s)
	end
	UI.FitToScreen(_G.ConsumePrepFrame)
	if UI.LayoutUseButtons then
		UI.LayoutUseButtons()
	end
end

local function ScaledFont(name)
	local base = _G[name]
	if not (CreateFont and base and base.GetFont) then
		return nil
	end
	local f = fontCache[name]
	if not f then
		f = CreateFont("ConsumePrepFont_" .. name)
		f:CopyFontObject(base)
		f.basePath, f.baseSize, f.baseFlags = base:GetFont()
		fontCache[name] = f
		applyFontScale(f)
	end
	return f
end

function UI.ApplyFontScale()
	for _, f in pairs(fontCache) do
		applyFontScale(f)
	end
end
UI.ApplyFont = UI.ApplyFontScale

local function Text(parent, font, text)
	local fs = parent:CreateFontString(nil, "OVERLAY", font or FONT)
	local scaled = ScaledFont(font or FONT)
	if scaled then
		fs:SetFontObject(scaled)
	end
	fs:SetText(text or "")
	fs:SetJustifyH("LEFT")
	return fs
end

local function Check(parent, label, onClick, tip)
	local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	c:SetSize(22, 22)
	-- the label is the box's child, so it hides with it
	c.label = Text(c, "GameFontHighlightSmall", label)
	c.label:SetPoint("LEFT", c, "RIGHT", 1, 1)
	c:SetHitRectInsets(0, -((c.label:GetStringWidth() or 60) + 4), 0, 0)
	c:SetScript("OnClick", function(self)
		if onClick then
			onClick(self:GetChecked() and true or false)
		end
	end)
	if tip then
		c:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(label, 1, 1, 1)
			GameTooltip:AddLine(tip, nil, nil, nil, true)
			GameTooltip:Show()
		end)
		c:SetScript("OnLeave", GameTooltip_Hide)
	end
	return c
end

local function EditBox(parent, w, numeric)
	local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	e:SetSize(w or 120, 20)
	e:SetAutoFocus(false)
	e:SetFontObject(ChatFontNormal)
	if numeric then
		e:SetNumeric(false) -- allow decimals; validated on save
	end
	e:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	e:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)
	return e
end

local function Slider(parent, width, minV, maxV, step, onChange, vertical)
	local s = CreateFrame("Slider", nil, parent, "BackdropTemplate")
	if vertical then
		s:SetOrientation("VERTICAL")
		s:SetSize(14, width)
		s:SetBackdrop({
			bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
			edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
			tile = true, tileSize = 8, edgeSize = 8,
			insets = { left = 3, right = 3, top = 3, bottom = 3 },
		})
		s:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
		local thumb = s:GetThumbTexture()
		thumb:SetSize(18, 24)
	else
		s:SetOrientation("HORIZONTAL")
		s:SetSize(width, 16)
		s:SetBackdrop({
			bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
			edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
			tile = true, tileSize = 8, edgeSize = 8,
			insets = { left = 3, right = 3, top = 6, bottom = 6 },
		})
		s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	end
	s:SetMinMaxValues(minV, maxV)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	s:EnableMouseWheel(true)
	s:SetScript("OnMouseWheel", function(self, delta)
		self:SetValue(self:GetValue() + (vertical and -delta or delta) * step)
	end)
	s:SetScript("OnValueChanged", function(self, value, userInput)
		if onChange and not self.silent then
			onChange(value, userInput)
		end
	end)
	function s:SetValueSilent(v)
		self.silent = true
		self:SetValue(v)
		self.silent = false
	end
	return s
end

local function Panel(parent, name)
	local f = CreateFrame("Frame", name, parent, "BackdropTemplate")
	f:SetBackdrop(BACKDROP)
	f:SetBackdropColor(0.06, 0.06, 0.08, 0.96)
	f:SetBackdropBorderColor(0.5, 0.5, 0.55, 1)
	if parent == UIParent then
		ScaleFrame(f)
	end
	return f
end

local function OpenMenu(owner, generator)
	if MenuUtil and MenuUtil.CreateContextMenu then
		MenuUtil.CreateContextMenu(owner, generator)
	else
		ns.Print("Menus are unavailable in this client.")
	end
end

-------------------------------------------------------------------------------------------
-- Search box + category filter, one per tab (kept for the session).
-------------------------------------------------------------------------------------------
UI.filters = {}

local function filterState(key)
	UI.filters[key] = UI.filters[key] or { text = "" }
	return UI.filters[key]
end

-- True when a row passes the tab's search text and category filter.
function UI.FilterMatch(key, name, cat)
	local f = UI.filters[key]
	if not f then
		return true
	end
	if f.cats and cat and not f.cats[cat] then
		return false
	end
	if f.text ~= "" then
		local plain = (name or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		if not strlower(plain):find(f.text, 1, true) then
			return false
		end
	end
	return true
end

-- Click: show / hide one category, the rest stay as they are. only: show just this one.
function UI.ToggleFilterCategory(key, cat, only)
	local f = filterState(key)
	if only then
		f.cats = { [cat] = true }
		return
	end
	if f.cats == nil then
		f.cats = {}
		for _, c in ipairs(ns.db.categories) do
			f.cats[c.key] = true
		end
	end
	f.cats[cat] = (not f.cats[cat]) or nil
	-- everything ticked again = no filter
	local all = true
	for _, c in ipairs(ns.db.categories) do
		all = all and f.cats[c.key] == true
	end
	if all then
		f.cats = nil
	end
end

function UI.FilterActive(key)
	local f = UI.filters[key]
	return f and (f.text ~= "" or f.cats ~= nil) or false
end

function UI.SetFilterText(key, text)
	filterState(key).text = strlower(strtrim(text or ""))
	UI.Refresh()
end

local function SearchBox(parent, key, w, onChange)
	local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	e:SetSize(w, 20)
	e:SetAutoFocus(false)
	e:SetFontObject(ChatFontNormal)
	e:SetTextInsets(0, 16, 0, 0)
	local ph = e:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	ph:SetPoint("LEFT", 2, 0)
	ph:SetText("Search...")
	local clear = CreateFrame("Button", nil, e)
	clear:SetSize(14, 14)
	clear:SetPoint("RIGHT", -2, 0)
	clear:SetNormalTexture("Interface\\Buttons\\UI-StopButton")
	clear:SetHighlightTexture("Interface\\Buttons\\UI-StopButton")
	clear:Hide()
	local function update()
		local t = e:GetText() or ""
		ph:SetShown(t == "" and not e:HasFocus())
		clear:SetShown(t ~= "")
	end
	e:SetScript("OnTextChanged", function(self, user)
		update()
		if user ~= false then
			filterState(key).text = strlower(strtrim(self:GetText() or ""))
			onChange()
		end
	end)
	e:SetScript("OnEditFocusGained", update)
	e:SetScript("OnEditFocusLost", update)
	e:SetScript("OnEscapePressed", function(self)
		self:SetText("")
		self:ClearFocus()
	end)
	e:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)
	clear:SetScript("OnClick", function()
		e:SetText("")
		filterState(key).text = ""
		update()
		onChange()
	end)
	e.placeholder, e.clear = ph, clear
	return e
end

-- Search box with a "Categories" menu next to it. Returns the frame (anchor it yourself).
local function FilterBar(parent, key, withCats)
	local bar = CreateFrame("Frame", nil, parent)
	bar:SetSize(withCats and 290 or 160, 22)
	local onChange = function()
		UI.Refresh()
		if UI.RefreshSendDialog then
			UI.RefreshSendDialog()
		end
	end
	bar.search = SearchBox(bar, key, 160, onChange)
	bar.search:SetPoint("LEFT", 6, 0)
	if withCats then
		local b = Button(bar, "All categories", 120, 20)
		b:SetPoint("LEFT", bar.search, "RIGHT", 4, 0)
		b:SetScript("OnClick", function(self)
			OpenMenu(self, function(_, root)
				local f = filterState(key)
				root:CreateTitle("Show categories (shift-click: only that one)")
				root:CreateButton("Show all", function()
					f.cats = nil
					onChange()
				end)
				for _, c in ipairs(ns.db.categories) do
					root:CreateCheckbox(c.name, function()
						return f.cats == nil or f.cats[c.key] == true
					end, function()
						UI.ToggleFilterCategory(key, c.key, IsShiftKeyDown and IsShiftKeyDown())
						onChange()
					end)
				end
			end)
		end)
		bar.cats = b
		bar.updateCats = function()
			local f = UI.filters[key]
			local n = 0
			for _ in pairs(f and f.cats or {}) do
				n = n + 1
			end
			local total = #ns.db.categories
			b:SetText(not (f and f.cats) and "All categories" or string.format("%d of %d categories", n, total))
		end
	end
	return bar
end
UI.FilterBar = FilterBar

local function classColored(classFile, text)
	local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
	if c and c.colorStr then
		return "|c" .. c.colorStr .. text .. "|r"
	end
	return text
end

-------------------------------------------------------------------------------------------
-- Scroll list with pooled rows
-------------------------------------------------------------------------------------------
local function CreateList(parent)
	local list = CreateFrame("Frame", nil, parent)
	local sf = CreateFrame("ScrollFrame", nil, list)
	sf:SetPoint("TOPLEFT")
	sf:SetPoint("BOTTOMRIGHT", -18, 0)
	local child = CreateFrame("Frame", nil, sf)
	child:SetSize(1, 1)
	sf:SetScrollChild(child)
	list.scroll, list.child = sf, child

	local bar = Slider(list, 100, 0, 0, 1, function(v)
		sf:SetVerticalScroll(v)
		if list.onScroll then
			list.onScroll()
		end
	end, true)
	bar:SetPoint("TOPRIGHT", 0, -2)
	bar:SetPoint("BOTTOMRIGHT", 0, 2)
	list.bar = bar

	sf:EnableMouseWheel(true)
	sf:SetScript("OnMouseWheel", function(_, delta)
		bar:SetValue(bar:GetValue() - delta * ROW_H * 2)
	end)
	sf:SetScript("OnSizeChanged", function(self, w)
		child:SetWidth(w)
	end)

	list.pools = {}
	list.used = {}

	function list:Begin()
		for _, row in ipairs(self.used) do
			row:Hide()
			row.inUse = false
		end
		wipe(self.used)
		self.y = 0
	end

	function list:Acquire(kind, factory, height)
		local pool = self.pools[kind]
		if not pool then
			pool = {}
			self.pools[kind] = pool
		end
		local row
		for _, r in ipairs(pool) do
			if not r.inUse then
				row = r
				break
			end
		end
		if not row then
			row = factory(self.child)
			pool[#pool + 1] = row
		end
		row.inUse = true
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -self.y)
		row:SetPoint("RIGHT", self.child, "RIGHT", 0, 0)
		row:SetHeight(height or ROW_H)
		row:Show()
		self.y = self.y + (height or ROW_H)
		self.used[#self.used + 1] = row
		return row
	end

	function list:Finish()
		self.child:SetHeight(math.max(1, self.y))
		local maxScroll = math.max(0, self.y - sf:GetHeight())
		bar:SetMinMaxValues(0, maxScroll)
		bar:SetShown(maxScroll > 0)
		if bar:GetValue() > maxScroll then
			bar:SetValue(maxScroll)
		end
		sf:SetVerticalScroll(math.min(bar:GetValue(), maxScroll))
	end

	-- accept items dragged onto the list
	child:EnableMouse(true)
	child:SetScript("OnReceiveDrag", function()
		UI.HandleCursorItemDrop()
	end)
	child:SetScript("OnMouseUp", function()
		if GetCursorInfo() == "item" then
			UI.HandleCursorItemDrop()
		end
	end)
	return list
end

-------------------------------------------------------------------------------------------
-- Tooltips
-------------------------------------------------------------------------------------------
local function ShowItemTooltip(owner, def, rows)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	if def.plain then
		GameTooltip:SetItemByID(def.id)
		GameTooltip:Show()
		return
	end
	if def.id then
		GameTooltip:SetItemByID(def.id)
	else
		GameTooltip:SetText(def.displayName or def.name, 1, 1, 1)
		GameTooltip:AddLine("Unknown item ID - drag the item onto this row's edit dialog, or carry one in your bags to link it.", 1, 0.5, 0.2, true)
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine("ConsumePrep", 0.2, 1, 0.6)
	local mode = MODE_LABEL[def.mode] or def.mode
	GameTooltip:AddDoubleLine("Planning", mode, 0.8, 0.8, 0.8, 1, 1, 1)
	if def.mode == "duration" then
		GameTooltip:AddDoubleLine("Buff duration", string.format("%d min%s", def.dur or 0, def.durLearned and " (from tooltip)" or ""), 0.8, 0.8, 0.8, 1, 1, 1)
		if (def.charges or 1) > 1 then
			GameTooltip:AddDoubleLine("Charges per item", def.charges, 0.8, 0.8, 0.8, 1, 1, 1)
		end
		if (def.mult or 1) > 1 then
			GameTooltip:AddDoubleLine("Applications at once", def.mult, 0.8, 0.8, 0.8, 1, 1, 1)
		end
		GameTooltip:AddDoubleLine("Survives death", def.persist and "yes" or "no (re-buff counted)", 0.8, 0.8, 0.8, 1, 1, 1)
	end
	if def.need then
		GameTooltip:AddDoubleLine("Needed", def.need, 0.8, 0.8, 0.8, 1, 1, 1)
	end
	if def.haveDetail then
		local d = def.haveDetail
		GameTooltip:AddDoubleLine("Have", string.format("%d  (bags %d, bank %d%s)", def.have, d.bags, d.bank, d.alts > 0 and (", alts " .. d.alts) or ""), 0.8, 0.8, 0.8, 1, 1, 1)
		if d.altList then
			for _, a in ipairs(d.altList) do
				GameTooltip:AddDoubleLine("   " .. a.name, a.count, 0.6, 0.6, 0.6, 0.8, 0.8, 0.8)
			end
		end
	end
	if def.raids and next(def.raids) then
		local names = {}
		for _, raid in ipairs(ns.RAIDS) do
			if def.raids[raid.key] then
				names[#names + 1] = raid.name
			end
		end
		GameTooltip:AddDoubleLine("Only for", table.concat(names, ", "), 0.8, 0.8, 0.8, 1, 0.82, 0)
	end
	if def.conflicts then
		local names = {}
		for _, c in ipairs(def.conflicts) do
			names[#names + 1] = c.name
		end
		GameTooltip:AddLine("Doesn't stack with: " .. table.concat(names, ", "), 1, 0.5, 0.1, true)
	end
	if def.needProf then
		local have = ns.PlayerProfessions()[def.needProf]
		local text = "Requires " .. def.needProf .. (def.needProfRank and (" (" .. def.needProfRank .. ")") or "")
		if not have then
			GameTooltip:AddLine(text .. " - you don't have it", 1, 0.4, 0.4, true)
		elseif type(have) == "number" and def.needProfRank and have < def.needProfRank then
			GameTooltip:AddLine(string.format("%s - your skill is %d", text, have), 1, 0.8, 0.3, true)
		else
			GameTooltip:AddLine(text, 0.6, 0.6, 0.6, true)
		end
	end
	if def.sharedCd then
		GameTooltip:AddLine(string.format("Shares the %d-min %s cooldown with: %s", def.sharedCd.minutes, def.sharedCd.label,
			table.concat(def.sharedCd.partners, ", ")), 0.4, 0.75, 1, true)
	end
	if def.note and def.note ~= "" then
		GameTooltip:AddLine(def.note, 0.7, 0.7, 1, true)
	end
	GameTooltip:AddLine("Click to edit. Shift-click to link.", 0.5, 0.5, 0.5)
	GameTooltip:Show()
end

-- Warning icon shown after an item's name when it doesn't stack with another used item.
local function ConflictTooltip(owner, def)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	if def.conflict then
		GameTooltip:SetText("Doesn't stack", 1, 0.55, 0.1)
	else
		GameTooltip:SetText("Partly overlaps", 0.4, 0.75, 1)
	end
	local byReason, order = {}, {}
	for _, c in ipairs(def.conflicts or {}) do
		if not byReason[c.reason] then
			byReason[c.reason] = {}
			order[#order + 1] = c.reason
		end
		table.insert(byReason[c.reason], c.name)
	end
	for _, reason in ipairs(order) do
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("With: |cffffffff" .. table.concat(byReason[reason], ", ") .. "|r", 1, 0.82, 0, true)
		GameTooltip:AddLine(reason, 0.8, 0.8, 0.8, true)
	end
	GameTooltip:AddLine(" ")
	if def.conflict then
		GameTooltip:AddLine("Untick the one you won't use, or limit each to different raids in the editor.", 0.5, 0.5, 0.5, true)
	else
		GameTooltip:AddLine("Fine to keep both if you want the other effects.", 0.5, 0.5, 0.5, true)
	end
	GameTooltip:Show()
end

local function AddConflictIcon(row)
	local b = CreateFrame("Button", nil, row)
	b:SetSize(16, 16)
	b:SetNormalTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
	b:SetScript("OnEnter", function(self)
		if row.conflictDef then
			ConflictTooltip(self, row.conflictDef)
		end
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:Hide()
	row.conflictIcon = b
	return b
end

-- Shows or hides the row's conflict icon right after the name text.
local function SetConflictIcon(row, def, nameFS)
	local icon = row.conflictIcon or AddConflictIcon(row)
	row.conflictDef = def
	if def and (def.conflict or def.overlap) then
		icon:SetNormalTexture(def.conflict and "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew" or "Interface\\FriendsFrame\\InformationIcon")
		local w = math.min(nameFS:GetStringWidth() or 0, nameFS:GetWidth() or 0)
		icon:ClearAllPoints()
		icon:SetPoint("LEFT", nameFS, "LEFT", w + 4, 0)
		icon:Show()
	else
		icon:Hide()
	end
end

local function CooldownTooltip(owner, def)
	local cd = def.sharedCd
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText("Shared " .. cd.label .. " cooldown (" .. cd.minutes .. " min)", 0.4, 0.75, 1)
	GameTooltip:AddLine("Using one puts the others on cooldown too:", 1, 0.82, 0, true)
	GameTooltip:AddLine(table.concat(cd.partners, ", "), 1, 1, 1, true)
	GameTooltip:AddLine(" ")
	GameTooltip:AddDoubleLine("Planned for the group:", string.format("%.1f / h", cd.perHour), 0.7, 0.7, 0.7, 1, 1, 1)
	GameTooltip:AddDoubleLine("The cooldown allows at most:", string.format("%d / h", cd.maxPerHour), 0.7, 0.7, 0.7, 1, 1, 1)
	if cd.over then
		GameTooltip:AddLine("You've planned more than you can drink. Lower some amounts so you don't overbuy.", 1, 0.4, 0.4, true)
	else
		GameTooltip:AddLine("The maximum assumes you drink one every time it's ready for the whole raid; in practice you'll use fewer.", 0.5, 0.5, 0.5, true)
	end
	GameTooltip:Show()
end

local function SetCooldownIcon(row, def, anchor)
	local b = row.cdIcon
	if not b then
		b = CreateFrame("Button", nil, row)
		b:SetSize(14, 14)
		b.tex = b:CreateTexture(nil, "ARTWORK")
		b.tex:SetAllPoints()
		-- a pocket watch, so it can't be mistaken for the yellow "?" of an unknown item
		b.tex:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
		b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		b:SetScript("OnEnter", function(self)
			if row.cdDef and row.cdDef.sharedCd then
				CooldownTooltip(self, row.cdDef)
			end
		end)
		b:SetScript("OnLeave", GameTooltip_Hide)
		row.cdIcon = b
	end
	row.cdDef = def
	if def and def.sharedCd then
		b:ClearAllPoints()
		if row.conflictIcon and row.conflictIcon:IsShown() then
			b:SetPoint("LEFT", row.conflictIcon, "RIGHT", 2, 0)
		else
			local w = math.min(anchor:GetStringWidth() or 0, anchor:GetWidth() or 0)
			b:SetPoint("LEFT", anchor, "LEFT", w + 4, 0)
		end
		if def.sharedCd.over then
			b.tex:SetVertexColor(1, 0.35, 0.35)
		else
			b.tex:SetVertexColor(1, 1, 1)
		end
		b:Show()
	else
		b:Hide()
	end
end

-- Item tooltips only show over an item's icon and name, not the whole row. A small hover
-- frame covers those two; clicks and drops on it are passed on to the row.
local function AddItemHover(row, getDef, getRows)
	local h = CreateFrame("Button", nil, row)
	h:SetPoint("LEFT", row.icon, "LEFT", 0, 0)
	h:SetHeight(20)
	h:SetWidth(20)
	h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	h:SetScript("OnEnter", function(self)
		local def = getDef(row)
		if def then
			ShowItemTooltip(self, def, getRows and getRows())
		end
		if row.LockHighlight then
			row:LockHighlight()
		end
	end)
	h:SetScript("OnLeave", function()
		GameTooltip_Hide()
		if row.UnlockHighlight then
			row:UnlockHighlight()
		end
	end)
	h:SetScript("OnClick", function(_, button)
		local f = row:GetScript("OnClick")
		if f then
			f(row, button)
		end
	end)
	h:SetScript("OnReceiveDrag", function()
		local f = row:GetScript("OnReceiveDrag")
		if f then
			f(row)
		end
	end)
	row.hover = h
	return h
end

-- Sizes the hover frame to the icon plus the visible part of the name.
local function FitItemHover(row)
	if not row.hover then
		return
	end
	local text = row.name:GetStringWidth() or 0
	local box = row.name:GetWidth() or 0
	if box > 0 then
		text = math.min(text, box)
	end
	row.hover:SetWidth((row.icon:GetWidth() or 18) + 6 + text)
end

UI.ShowItemTooltip = ShowItemTooltip

local function InsertLink(def)
	if not def.id then
		return
	end
	local _, link = C_Item.GetItemInfo(def.id)
	if not link then
		return
	end
	if ChatFrameUtil and ChatFrameUtil.InsertLink then
		ChatFrameUtil.InsertLink(link)
	elseif ChatEdit_InsertLink then
		ChatEdit_InsertLink(link)
	end
end

-------------------------------------------------------------------------------------------
-- Main frame
-------------------------------------------------------------------------------------------
local F
local P -- Prepare page (filled in further down)

function UI.GetViewSpec()
	return ns.GetCurrentSpec()
end

-- Prepare tab list: nil = General, or a raid key (that raid's overrides).
-- "All consumables": every built-in item you can use; ticking one adds it to the General list.
function UI.PrepAll()
	return ns.db.prepView == "ALL"
end

function UI.PrepRaid()
	local r = ns.db.prepView
	return r and ns.ContextEnabled(r) and r or nil
end

-- Adds an item to the list being viewed. In a raid view it goes on the General list unticked
-- and is ticked for that raid only.
function UI.AddToView(specKey, key)
	local raid = UI.PrepRaid()
	if raid then
		if not ns.GetSpecState(specKey).items[key] then
			ns.AddItemToSpec(specKey, key, false)
		end
		ns.SetRaidFields(specKey, raid, key, { on = true })
	else
		ns.AddItemToSpec(specKey, key, true)
	end
end

local function CreateMainFrame()
	F = Panel(UIParent, "ConsumePrepFrame")
	F:SetSize(780, 600)
	F:SetPoint("CENTER")
	F:SetFrameStrata("HIGH")
	F:SetToplevel(true)
	F:EnableMouse(true)
	F:SetMovable(true)
	F:SetClampedToScreen(true)
	F:RegisterForDrag("LeftButton")
	F:SetScript("OnDragStart", function(self)
		UI.HideUseButtons()
		self:StartMoving()
	end)
	F:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, rel, x, y = self:GetPoint()
		ns.db.framePos = { point, rel, x, y }
		UI.LayoutUseButtons()
	end)
	F:HookScript("OnHide", function()
		UI.HideUseButtons()
		-- Esc closes the tutorial along with the window (it would point at nothing)
		if UI.TutorialShown() then
			UI.EndTutorial()
		end
	end)
	F:Hide()
	tinsert(UISpecialFrames, "ConsumePrepFrame")

	-- resizable from the bottom-right corner; size is remembered
	F:SetResizable(true)
	if F.SetResizeBounds then
		F:SetResizeBounds(UI.MIN_W, UI.MIN_H, 1600, 1200)
	end
	if ns.db.frameSize then
		F:SetSize(math.max(780, ns.db.frameSize[1]), math.max(600, ns.db.frameSize[2]))
	end
	local grip = CreateFrame("Button", nil, F)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -3, 3)
	grip:SetFrameLevel((F:GetFrameLevel() or 1) + 20)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	-- Our own sizing: pin the top-left corner where it is, then follow the cursor from the
	-- current size (StartSizing on a centred frame grows both ways and jumps on the first move).
	local MIN_W, MIN_H, MAX_W, MAX_H = 780, 600, 1600, 1200
	grip:SetScript("OnMouseDown", function(self, button)
		if button and button ~= "LeftButton" then
			return
		end
		UI.HideUseButtons()
		local scale = F:GetEffectiveScale()
		local left, top = F:GetLeft(), F:GetTop()
		if left and top then
			F:ClearAllPoints()
			F:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
		end
		local cx, cy = GetCursorPosition()
		local w, h = F:GetWidth(), F:GetHeight()
		self.sizing = true
		self:SetScript("OnUpdate", function()
			local x, y = GetCursorPosition()
			local nw = math.max(MIN_W, math.min(MAX_W, w + (x - cx) / scale))
			local nh = math.max(MIN_H, math.min(MAX_H, h - (y - cy) / scale))
			F:SetSize(nw, nh)
		end)
	end)
	grip:SetScript("OnMouseUp", function(self)
		if not self.sizing then
			return
		end
		self.sizing = nil
		self:SetScript("OnUpdate", nil)
		ns.db.frameSize = { math.floor(F:GetWidth() + 0.5), math.floor(F:GetHeight() + 0.5) }
		local point, _, rel, x, y = F:GetPoint()
		ns.db.framePos = { point, rel, x, y }
		UI.Refresh()
		UI.LayoutUseButtons()
	end)
	F.grip = grip

	local title = Text(F, "GameFontNormalLarge", "ConsumePrep")
	title:SetPoint("TOPLEFT", 14, -12)
	local sub = Text(F, "GameFontDisableSmall", "raid consumable planner")
	sub:SetPoint("LEFT", title, "RIGHT", 8, -1)

	local close = CreateFrame("Button", nil, F, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)

	-- spec selector
	local specBtn = Button(F, "", 260, 22)
	specBtn:SetPoint("TOPLEFT", 12, -38)
	specBtn:SetScript("OnClick", function(self)
		OpenMenu(self, function(_, root)
			root:CreateTitle("Choose class & spec")
			root:CreateCheckbox("Auto-detect from my talents", function()
				return ns.cdb.auto
			end, function()
				ns.SetSpec(nil)
				UI.Refresh()
			end)
			root:CreateDivider()
			for _, class in ipairs(ns.CLASSES) do
				local sub = root:CreateButton(classColored(class.file, class.name))
				for _, spec in ipairs(class.specs) do
					sub:CreateRadio(spec.name .. "  |cff888888(" .. ns.ROLES[spec.role] .. ")|r", function()
						return UI.GetViewSpec() == spec.key and not ns.cdb.auto
					end, function()
						ns.SetSpec(spec.key)
						UI.Refresh()
					end)
				end
			end
		end)
	end)
	F.specBtn = specBtn
	F.specInfo = Text(F, "GameFontDisableSmall", "")
	F.specInfo:SetPoint("LEFT", sub, "RIGHT", 14, 0)

	-- tabs: Prepare / Readiness / Check, plus a cogwheel for Settings (Options + Import/Export).
	-- Page indexes: 1 Prepare, 2 Readiness, 3 Check, 4 Import / Export, 5 Options.
	F.tabs, F.pages = {}, {}
	local cog = CreateFrame("Button", nil, F)
	cog:SetSize(24, 24)
	cog:SetPoint("TOPRIGHT", -14, -37)
	cog:SetNormalTexture(TEX.gear)
	cog:SetPushedTexture(TEX.gear)
	cog:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	cog:SetScript("OnClick", function()
		UI.SelectTab(5)
	end)
	cog:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:SetText("Settings", 1, 1, 1)
		GameTooltip:AddLine("Options, Import / Export, help and feedback", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	cog:SetScript("OnLeave", GameTooltip_Hide)
	F.cog = cog

	-- feedback, one click away (also in Settings > Help & feedback)
	local bug = CreateFrame("Button", nil, F)
	bug:SetSize(22, 22)
	bug:SetPoint("RIGHT", cog, "LEFT", -4, 0)
	bug:SetNormalTexture("Interface\\HelpFrame\\HelpIcon-Bug")
	bug:SetPushedTexture("Interface\\HelpFrame\\HelpIcon-Bug")
	bug:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	bug:SetScript("OnClick", function(self)
		OpenMenu(self, function(_, root)
			root:CreateTitle("Feedback")
			root:CreateButton("Report a bug", function()
				UI.OpenFeedback("bug")
			end)
			root:CreateButton("Suggest a feature", function()
				UI.OpenFeedback("idea")
			end)
		end)
	end)
	bug:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:SetText("Report a bug or suggest a feature", 1, 1, 1)
		GameTooltip:AddLine("Something wrong or missing? Tell us: it takes a minute and gets fixed fast.", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	bug:SetScript("OnLeave", GameTooltip_Hide)
	F.bug = bug

	local tabNames = { "Prepare", "Readiness", "Check" }
	local prev = bug
	for i = #tabNames, 1, -1 do
		local b = Button(F, tabNames[i], 104, 22)
		b:SetPoint("RIGHT", prev, "LEFT", prev == bug and -8 or -2, 0)
		b:SetScript("OnClick", function()
			UI.SelectTab(i)
		end)
		F.tabs[i] = b
		prev = b
	end


	for i = 1, 5 do
		local page = CreateFrame("Frame", nil, F)
		page:SetPoint("TOPLEFT", 12, -66)
		page:SetPoint("BOTTOMRIGHT", -12, 12)
		page:Hide()
		F.pages[i] = page
	end

	UI.BuildPreparePage(F.pages[1])
	UI.BuildReadyPage(F.pages[2])
	UI.BuildCheckPage(F.pages[3])
	UI.BuildSettingsPage(F.pages[5]) -- Import / Export is one of its sections

	if ns.db.framePos then
		local p = ns.db.framePos
		F:ClearAllPoints()
		F:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	end
	UI.SelectTab(math.min(ns.db.lastTab or 1, #F.pages))
end

local function markButton(b, on)
	if on then
		b:LockHighlight()
	else
		b:UnlockHighlight()
	end
	local fs = b.GetFontString and b:GetFontString()
	if fs then
		fs:SetTextColor(1, on and 1 or 0.82, on and 1 or 0)
	end
end

function UI.SelectTab(i, section)
	if i == 4 then
		-- Import / Export lives in Settings now
		i, section = 5, "import"
	end
	if not F.pages[i] then
		i = 1
	end
	ns.db.lastTab = i
	local inSettings = i == 5
	for j, page in ipairs(F.pages) do
		page:SetShown(i == j)
	end
	for j, b in pairs(F.tabs) do
		markButton(b, i == j)
	end
	if inSettings then
		F.cog:LockHighlight()
		UI.SelectSettingsSection(section or ns.db.lastSettingsTab)
	else
		F.cog:UnlockHighlight()
	end
	UI.Refresh()
end

-------------------------------------------------------------------------------------------
-- First-time setup: what do you play?
-------------------------------------------------------------------------------------------
local SU
local function CreateSetup()
	SU = Panel(UIParent, "ConsumePrepSetup")
	SU:SetSize(340, 326)
	SU:SetPoint("CENTER", 0, 60)
	SU:SetFrameStrata("DIALOG")
	SU:EnableMouse(true)
	SU:SetMovable(true)
	SU:RegisterForDrag("LeftButton")
	SU:SetScript("OnDragStart", SU.StartMoving)
	SU:SetScript("OnDragStop", SU.StopMovingOrSizing)
	SU:Hide()
	tinsert(UISpecialFrames, "ConsumePrepSetup")
	local title = Text(SU, "GameFontNormalLarge", "Welcome to ConsumePrep")
	title:SetPoint("TOP", 0, -14)
	local sub = Text(SU, "GameFontHighlightSmall", "What do you play? You can change this any time in Settings.")
	sub:SetPoint("TOP", 0, -38)
	sub:SetWidth(300)
	local close = CreateFrame("Button", nil, SU, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)

	local function done()
		local first = not ns.db.setupDone
		ns.db.setupDone = true
		SU:Hide()
		UI.Refresh()
		if S and S.updaters then
			UI.RefreshSettings()
		end
		ns.Tracker.Update()
		if first and not ns.db.tutorialDone and F and F:IsShown() then
			UI.StartTutorial()
		end
	end
	SU.buttons = {}
	local y = -66
	for _, p in ipairs(ns.ACTIVITY_PRESETS) do
		local b = Button(SU, p.label .. "  |cffaaaaaa- " .. p.desc .. "|r", 300, 26)
		b:SetPoint("TOP", 0, y)
		b:SetScript("OnClick", function()
			ns.ApplyPreset(p.key)
			done()
		end)
		SU.buttons[p.key] = b
		y = y - 32
	end
	local custom = Button(SU, "Custom  |cffaaaaaa- choose below|r", 300, 26)
	custom:SetPoint("TOP", 0, y)
	SU.buttons.CUSTOM = custom
	y = y - 34
	SU.checks, SU.order = {}, {}
	for _, g in ipairs(ns.ACTIVITY_GROUPS) do
		local c
		c = Check(SU, g.label, function(on)
			if not ns.SetGroupEnabled(g.key, on) then
				c:SetChecked(true)
				ns.Print("Keep at least one activity switched on.")
			end
		end)
		-- two per row, so longer (or larger) labels never run into the next box
		local n = #SU.order + 1
		SU.order[n] = c
		c:SetPoint("TOPLEFT", (n % 2 == 1) and 60 or 220, y - math.floor((n - 1) / 2) * 26)
		SU.checks[g.key] = c
	end
	SU.customDone = Button(SU, "Done", 100, 22)
	SU.customDone:SetPoint("BOTTOM", 0, 14)
	SU.customDone:SetScript("OnClick", done)
	local function showCustom(on)
		for key, c in pairs(SU.checks) do
			c:SetShown(on)
			c:SetChecked(ns.GroupEnabled(key))
		end
		SU.customDone:SetShown(on)
	end
	custom:SetScript("OnClick", function()
		showCustom(true)
	end)
	SU.showCustom = showCustom
end

function UI.OpenSetup()
	if not SU then
		CreateSetup()
	end
	SU.showCustom(ns.CurrentPreset() == "CUSTOM" and ns.db.setupDone == true)
	SU:Show()
	SU:Raise()
end

function UI.Toggle()
	if not F then
		CreateMainFrame()
	end
	if F:IsShown() then
		F:Hide()
	else
		ns.ScanBags()
		F:Show()
		UI.Refresh()
		if not ns.db.setupDone then
			UI.OpenSetup()
		elseif not ns.db.tutorialDone then
			UI.StartTutorial()
		end
	end
end

-------------------------------------------------------------------------------------------
-- What's new: shown once after an update, reopened from Settings or /cprep news
-------------------------------------------------------------------------------------------
local WN
-- view: "new" (what you haven't seen, the default), a version key, or "all".
local function whatsNewGroups(view, versionKey)
	if view == "all" then
		local list = {}
		for _, e in ipairs(ns.WHATS_NEW) do
			if not ns.VersionLess(versionKey, e.version) then
				list[#list + 1] = e
			end
		end
		return list, "Every version"
	elseif view ~= "new" then
		local e = ns.WhatsNewFor(view)
		return { e }, "Version " .. view
	end
	local since = ns.WhatsNewSince(ns.db.whatsNewSeen or "0.3.1", versionKey)
	if #since.groups == 1 then
		return since.groups, "New since your last update"
	elseif #since.groups > 1 then
		return since.groups, string.format("New since your last update (%d versions)", #since.groups)
	end
	return nil
end

function UI.ShowWhatsNew(versionKey, view)
	versionKey = versionKey or ns.VersionKey(ns.AddonVersion()) or ns.WHATS_NEW[1].version
	view = view or "new"
	local groups, label = whatsNewGroups(view, versionKey)
	if not groups or #groups == 0 then
		-- nothing unseen (e.g. opened by hand): show the whole history
		view = "all"
		groups, label = whatsNewGroups(view, versionKey)
	end
	if not WN then
		WN = Panel(UIParent, "ConsumePrepWhatsNew")
		WN:SetSize(480, 440)
		WN:SetPoint("CENTER", 0, 60)
		WN:SetFrameStrata("DIALOG")
		WN:SetBackdropBorderColor(1, 0.82, 0, 1)
		WN:EnableMouse(true)
		WN:SetMovable(true)
		WN:RegisterForDrag("LeftButton")
		WN:SetScript("OnDragStart", WN.StartMoving)
		WN:SetScript("OnDragStop", WN.StopMovingOrSizing)
		WN:SetClampedToScreen(true)
		tinsert(UISpecialFrames, "ConsumePrepWhatsNew")
		WN.logo = WN:CreateTexture(nil, "ARTWORK")
		WN.logo:SetSize(32, 32)
		WN.logo:SetPoint("TOPLEFT", 14, -12)
		WN.logo:SetTexture("Interface\\AddOns\\ConsumePrep\\media\\icon")
		WN.title = Text(WN, "GameFontNormalLarge", "")
		WN.title:SetPoint("TOPLEFT", WN.logo, "TOPRIGHT", 10, -2)
		WN.sub = Text(WN, "GameFontDisableSmall", "")
		WN.sub:SetPoint("TOPLEFT", WN.title, "BOTTOMLEFT", 0, -3)
		WN.pick = Button(WN, "Versions", 120, 20)
		WN.pick:SetPoint("TOPRIGHT", -14, -16)
		WN.pick:SetScript("OnClick", function(self)
			OpenMenu(self, function(_, root)
				local key = WN.shownFor
				if whatsNewGroups("new", key) then
					root:CreateRadio("New for you", function() return WN.view == "new" end, function()
						UI.ShowWhatsNew(key, "new")
					end)
				end
				root:CreateRadio("Every version", function() return WN.view == "all" end, function()
					UI.ShowWhatsNew(key, "all")
				end)
				root:CreateDivider()
				for _, e in ipairs(ns.WHATS_NEW) do
					if not ns.VersionLess(key, e.version) then
						root:CreateRadio("Version " .. e.version .. (e.date and ("  |cff888888" .. e.date .. "|r") or ""), function()
							return WN.view == e.version
						end, function()
							UI.ShowWhatsNew(key, e.version)
						end)
					end
				end
			end)
		end)
		local sf = CreateFrame("ScrollFrame", nil, WN)
		sf:SetPoint("TOPLEFT", 16, -56)
		sf:SetPoint("BOTTOMRIGHT", -16, 46)
		local child = CreateFrame("Frame", nil, sf)
		child:SetSize(448, 10)
		sf:SetScrollChild(child)
		sf:EnableMouseWheel(true)
		sf:SetScript("OnMouseWheel", function(self, delta)
			local max = math.max(0, child:GetHeight() - self:GetHeight())
			self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - delta * 30)))
		end)
		WN.body = Text(child, "GameFontHighlight", "")
		WN.body:SetPoint("TOPLEFT")
		WN.body:SetWidth(440)
		WN.body:SetJustifyH("LEFT")
		WN.body:SetSpacing(3)
		WN.child, WN.scroll = child, sf
		WN.ok = Button(WN, "Got it", 90, 24)
		WN.ok:SetPoint("BOTTOMRIGHT", -14, 12)
		WN.ok:SetScript("OnClick", function()
			WN:Hide()
		end)
		WN.open = Button(WN, "Open ConsumePrep", 140, 24)
		WN.open:SetPoint("RIGHT", WN.ok, "LEFT", -6, 0)
		WN.open:SetScript("OnClick", function()
			WN:Hide()
			if not (F and F:IsShown()) then
				UI.Toggle()
			end
		end)
		WN:SetScript("OnHide", function(self)
			-- seen: don't show this version again
			if self.versionKey then
				ns.db.whatsNewSeen = self.versionKey
			end
		end)
	end
	WN.versionKey = ns.VersionKey(ns.AddonVersion()) or nil
	WN.shownFor, WN.view = versionKey, view
	WN.title:SetText("What's new in ConsumePrep " .. versionKey)
	WN.sub:SetText(label)
	local parts = {}
	for _, e in ipairs(groups) do
		-- a version header when there's more than one
		if #groups > 1 then
			parts[#parts + 1] = "|cff66bbffVersion " .. e.version .. "|r" .. (e.date and ("  |cff888888" .. e.date .. "|r") or "")
		end
		for _, it in ipairs(e.items) do
			parts[#parts + 1] = "|cffffd100" .. it[1] .. "|r\n" .. it[2]
		end
	end
	WN.body:SetText(table.concat(parts, "\n\n"))
	WN.child:SetHeight((WN.body:GetStringHeight() or 300) + 10)
	WN.scroll:SetVerticalScroll(0)
	WN:Show()
end

-- Copy-a-link window (WoW can't open a browser).
local LK
function UI.ShowLink(title, text, url)
	if not LK then
		LK = Panel(UIParent, "ConsumePrepLink")
		LK:SetSize(520, 150)
		LK:SetPoint("CENTER", 0, 120)
		LK:SetFrameStrata("DIALOG")
		LK:SetBackdropBorderColor(1, 0.82, 0, 1)
		LK:EnableMouse(true)
		LK:SetMovable(true)
		LK:RegisterForDrag("LeftButton")
		LK:SetScript("OnDragStart", LK.StartMoving)
		LK:SetScript("OnDragStop", LK.StopMovingOrSizing)
		tinsert(UISpecialFrames, "ConsumePrepLink")
		LK.title = Text(LK, "GameFontNormalLarge", "")
		LK.title:SetPoint("TOPLEFT", 14, -12)
		LK.text = Text(LK, "GameFontHighlightSmall", "")
		LK.text:SetPoint("TOPLEFT", LK.title, "BOTTOMLEFT", 0, -6)
		LK.text:SetPoint("RIGHT", -14, 0)
		LK.text:SetJustifyH("LEFT")
		LK.box = EditBox(LK, 490)
		LK.box:SetPoint("TOPLEFT", 16, -72)
		LK.box:SetAutoFocus(false)
		-- keep the link intact if someone types in it
		LK.box:SetScript("OnTextChanged", function(self, user)
			if user then
				self:SetText(LK.url)
				self:HighlightText()
			end
		end)
		LK.box:SetScript("OnEscapePressed", function()
			LK:Hide()
		end)
		LK.hint = Text(LK, "GameFontDisableSmall", "Press Ctrl+C (Cmd+C on Mac) to copy, then paste it into your browser.")
		LK.hint:SetPoint("TOPLEFT", LK.box, "BOTTOMLEFT", -2, -6)
		LK.close = Button(LK, "Close", 80, 22)
		LK.close:SetPoint("BOTTOMRIGHT", -12, 10)
		LK.close:SetScript("OnClick", function()
			LK:Hide()
		end)
	end
	LK.url = url
	LK.title:SetText(title)
	LK.text:SetText(text or "")
	LK.box:SetText(url)
	LK:Show()
	LK.box:SetFocus()
	LK.box:HighlightText()
end

function UI.OpenFeedback(kind)
	if kind == "bug" then
		UI.ShowLink("Report a bug", "Opens a GitHub bug report with your version, spec and addons filled in. A free GitHub account is needed. Please describe what happened and how to make it happen again.", ns.IssueURL("bug"))
	else
		UI.ShowLink("Suggest a feature", "Opens a GitHub feature request. Tell what you'd like and the situation behind it.", ns.IssueURL("idea"))
	end
end

function UI.CheckWhatsNew()
	local show, key = ns.ShouldShowWhatsNew()
	if show then
		UI.ShowWhatsNew(key)
	end
end

-------------------------------------------------------------------------------------------
-- Guided tutorial: a callout that walks through the window, step by step
-------------------------------------------------------------------------------------------
local TU
UI.TUTORIAL = {
	{ tab = 1, target = function() return F.specBtn end, title = "Your class and spec",
		text = "ConsumePrep detects your class and spec. Click here to plan for any other spec." },
	{ tab = 1, target = function() return P.view end, title = "Which list you're editing",
		text = "General is the list for everything. Pick an activity or a raid here to change items for it only; the rest keeps following General." },
	{ tab = 1, target = function() return P.list end, title = "Your consumables",
		text = "Tick what you use, untick alternatives you don't buy (e.g. Juju vs Firewater). Plan is how much you need, Have is what you own. Hover an icon or name for its tooltip." },
	{ tab = 1, target = function() return P.editBtn end, title = "Edit mode",
		text = "Add item finds any consumable. Turn on Edit to make categories, move or remove items, and change amounts, durations or the raids an item is for." },
	{ tab = 1, target = function() return P.send end, title = "Send to Auctionator",
		text = "Opens a list of what to buy. Untick items or raise amounts, then send it as an Auctionator shopping list (needs Auctionator)." },
	{ tab = 2, target = function() return F.tabs[2] end, title = "Readiness",
		text = "How ready you are for open world, dungeons, each raid and PvP. Set the time and how many deaths you expect here; amounts follow them." },
	{ tab = 3, target = function() return F.tabs[3] end, title = "Check",
		text = "Which buffs you have on right now, and Use buttons for missing ones you carry. Switch to Raid to check the whole group." },
	{ tracker = true, target = function()
			return ns.Tracker.SetPreview(true)
		end, title = "Buff tracker",
		text = "This small bar shows your buffs at a glance: Flask 1/1, Elixirs 2/2 and so on. Hover it for what's missing, click it for a quick check with Use buttons, right-click for what it tracks, drag to move." },
	{ tab = 5, target = function() return F.cog end, title = "Settings",
		text = "What you play, the tracker, minimap button, text size, profiles and resets. You can replay this tutorial here. That's it - good luck!" },
}

local function CreateTutorial()
	TU = Panel(UIParent, "ConsumePrepTutorial")
	TU:SetSize(300, 130)
	TU:SetFrameStrata("FULLSCREEN_DIALOG")
	TU:EnableMouse(true)
	TU:SetBackdropBorderColor(1, 0.82, 0, 1)
	TU.title = Text(TU, "GameFontNormal", "")
	TU.title:SetPoint("TOPLEFT", 12, -10)
	TU.step = Text(TU, "GameFontDisableSmall", "")
	TU.step:SetPoint("TOPRIGHT", -12, -12)
	TU.text = Text(TU, "GameFontHighlightSmall", "")
	TU.text:SetPoint("TOPLEFT", 12, -30)
	TU.text:SetWidth(276)
	TU.text:SetJustifyH("LEFT")
	TU.skip = Button(TU, "Skip", 60, 20)
	TU.skip:SetPoint("BOTTOMLEFT", 10, 10)
	TU.skip:SetScript("OnClick", function()
		UI.EndTutorial()
	end)
	TU.next = Button(TU, "Next", 70, 20)
	TU.next:SetPoint("BOTTOMRIGHT", -10, 10)
	TU.next:SetScript("OnClick", function()
		UI.TutorialStep(TU.index + 1)
	end)
	TU.back = Button(TU, "Back", 60, 20)
	TU.back:SetPoint("RIGHT", TU.next, "LEFT", -6, 0)
	TU.back:SetScript("OnClick", function()
		UI.TutorialStep(TU.index - 1, -1)
	end)
	-- gold frame around the thing being explained
	TU.glow = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
	TU.glow:SetFrameStrata("FULLSCREEN_DIALOG")
	TU.glow:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
	TU.glow:SetBackdropBorderColor(1, 0.82, 0, 1)
	TU.glow:Hide()
	TU:Hide()
end

-- dir: which way to skip steps whose target isn't there (e.g. the tracker is off)
function UI.TutorialStep(i, dir)
	dir = dir or 1
	local steps = UI.TUTORIAL
	while steps[i] and not (steps[i].tab and F) and not steps[i].target() do
		i = i + dir
	end
	if i < 1 then
		i = 1
	end
	local step = steps[i]
	if not step then
		return UI.EndTutorial()
	end
	TU.index = i
	if step.tab and F then
		if not F:IsShown() then
			F:Show()
		end
		UI.SelectTab(step.tab)
		UI.Refresh()
	end
	if not step.tracker then
		ns.Tracker.SetPreview(false)
	end
	local target = step.target()
	TU.title:SetText(step.title)
	local text = step.text
	if step.tracker and not ns.db.settings.showTracker then
		text = text .. "\n\n|cffffd100It's switched off right now: turn on \"Show buff tracker on screen\" in Settings to keep it.|r"
	end
	TU.text:SetText(text)
	TU.step:SetText(string.format("%d / %d", i, #steps))
	TU.back:SetEnabled(i > 1)
	TU.next:SetText(i == #steps and "Finish" or "Next")
	TU:SetHeight(math.max(110, (TU.text:GetStringHeight() or 40) + 74))
	TU:ClearAllPoints()
	TU.glow:ClearAllPoints()
	if target then
		TU.glow:SetPoint("TOPLEFT", target, "TOPLEFT", -4, 4)
		TU.glow:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", 4, -4)
		TU.glow:Show()
		-- below the target if there's room, otherwise above
		local bottom = target:GetBottom() or 400
		if bottom > TU:GetHeight() + 20 then
			TU:SetPoint("TOP", target, "BOTTOM", 0, -10)
		else
			TU:SetPoint("BOTTOM", target, "TOP", 0, 10)
		end
	else
		TU.glow:Hide()
		TU:SetPoint("CENTER", 0, 120)
	end
	TU:Show()
	TU:Raise()
end

function UI.StartTutorial()
	if not F then
		CreateMainFrame()
	end
	if not TU then
		CreateTutorial()
	end
	if not F:IsShown() then
		ns.ScanBags()
		F:Show()
	end
	UI.TutorialStep(1)
end

function UI.EndTutorial()
	ns.db.tutorialDone = true
	ns.Tracker.SetPreview(false)
	if TU then
		TU:Hide()
		TU.glow:Hide()
	end
	if F and F:IsShown() then
		UI.SelectTab(1)
		UI.Refresh()
	end
	if S and S.updaters then
		UI.RefreshSettings()
	end
end

function UI.TutorialShown()
	return TU and TU:IsShown() or false
end

function UI.OnLoad()
	-- frame is built lazily on first open
end

-- Level-up note above the window: what's new for your level, until you dismiss it.
local LN
local function UpdateLevelNews()
	local news = ns.LevelNews()
	if not news or not F or not F:IsShown() then
		if LN then
			LN:Hide()
		end
		return
	end
	if not LN then
		LN = Panel(F, "ConsumePrepLevelNews")
		LN:SetPoint("BOTTOMLEFT", F, "TOPLEFT", 0, 2)
		LN:SetPoint("BOTTOMRIGHT", F, "TOPRIGHT", 0, 2)
		LN:SetHeight(42)
		LN:SetBackdropBorderColor(1, 0.82, 0, 1)
		LN.icon = LN:CreateTexture(nil, "ARTWORK")
		LN.icon:SetSize(26, 26)
		LN.icon:SetPoint("LEFT", 10, 0)
		LN.icon:SetTexture("Interface\\Icons\\Spell_Holy_SurgeOfLight")
		LN.text = Text(LN, "GameFontHighlightSmall", "")
		LN.text:SetPoint("LEFT", LN.icon, "RIGHT", 8, 0)
		LN.text:SetPoint("RIGHT", LN, "RIGHT", -100, 0)
		LN.text:SetJustifyH("LEFT")
		LN.ok = Button(LN, "Got it", 76, 22)
		LN.ok:SetPoint("RIGHT", -10, 0)
		LN.ok:SetScript("OnClick", function()
			ns.DismissLevelNews()
		end)
	end
	local names = {}
	for _, n in ipairs(news.items) do
		names[#names + 1] = "|cffffffff" .. n.name .. "|r" .. (n.replaces and ("|cff888888 (was " .. n.replaces .. ")|r") or "")
	end
	LN.text:SetText(string.format("|cffffd100Level %d - new for you:|r %s", news.level, table.concat(names, ", ")))
	-- grow with the list, and sit below the window when there's no room above it
	LN:SetHeight(math.max(42, (LN.text:GetStringHeight() or 14) + 20))
	LN:ClearAllPoints()
	local top, screenTop = F:GetTop(), UIParent:GetTop()
	if top and screenTop and (top * (F:GetEffectiveScale() or 1)) + LN:GetHeight() * (F:GetEffectiveScale() or 1) > screenTop * (UIParent:GetEffectiveScale() or 1) then
		LN:SetPoint("TOPLEFT", F, "BOTTOMLEFT", 0, -2)
		LN:SetPoint("TOPRIGHT", F, "BOTTOMRIGHT", 0, -2)
	else
		LN:SetPoint("BOTTOMLEFT", F, "TOPLEFT", 0, 2)
		LN:SetPoint("BOTTOMRIGHT", F, "TOPRIGHT", 0, 2)
	end
	LN:Show()
end
UI.UpdateLevelNews = UpdateLevelNews

function UI.Refresh()
	if ns.Tracker then
		ns.Tracker.Request()
	end
	UpdateLevelNews()
	if UI.RefreshAHTab then
		UI.RefreshAHTab()
	end
	if not F or not F:IsShown() then
		return
	end
	local specKey = UI.GetViewSpec()
	local spec = ns.SPECS[specKey]
	F.specBtn:SetText(classColored(spec.class, ns.SpecLabel(specKey)) .. "  |cffaaaaaav|r")
	local _, myClass = UnitClass("player")
	local info = ns.cdb.auto and "auto-detected from talents" or "chosen manually"
	if spec.class ~= myClass then
		info = info .. " |cffff9900(not your class - counts are still yours)|r"
	end
	F.specInfo:SetText(ns.ROLES[spec.role] .. ", " .. info)
	local tab = ns.db.lastTab or 1
	if tab == 1 then
		UI.RefreshPrepare()
	elseif tab == 2 then
		UI.RefreshReady()
	elseif tab == 3 then
		UI.RefreshCheck()
	elseif tab == 5 then
		UI.RefreshSettings()
	end
	if tab ~= 3 then
		UI.HideUseButtons()
	end
	if UI.editor and UI.editor:IsShown() and UI.editor.RefreshIcon then
		UI.editor:RefreshIcon()
	end
end

-------------------------------------------------------------------------------------------
-- Prepare page
-------------------------------------------------------------------------------------------
P = {}
UI.prepare = P

local function CreateHeaderRow(parent)
	local row = CreateFrame("Button", nil, parent)
	local bg = row:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.25, 0.22, 0.12, 0.55)
	row.toggle = row:CreateTexture(nil, "ARTWORK")
	row.toggle:SetSize(14, 14)
	row.toggle:SetPoint("LEFT", 4, 0)
	row.name = Text(row, "GameFontNormal", "")
	row.name:SetPoint("LEFT", row.toggle, "RIGHT", 6, 0)
	row.count = Text(row, "GameFontDisableSmall", "")
	row.count:SetPoint("LEFT", row.name, "RIGHT", 6, 0)

	row.del = IconButton(row, TEX.close, 16, "Delete category (items move to Other)")
	row.del:SetPoint("RIGHT", -4, 0)
	row.down = IconButton(row, TEX.down, 18, "Move category down")
	row.down:SetPoint("RIGHT", row.del, "LEFT", -2, 0)
	row.up = IconButton(row, TEX.up, 18, "Move category up")
	row.up:SetPoint("RIGHT", row.down, "LEFT", 0, 0)
	row.rename = IconButton(row, TEX.edit, 16, "Rename category")
	row.rename:SetPoint("RIGHT", row.up, "LEFT", -4, 0)
	row.add = IconButton(row, TEX.plus, 16, "Add an item to this category")
	row.add:SetPoint("RIGHT", row.rename, "LEFT", -4, 0)

	row:SetScript("OnClick", function(self)
		-- while searching every category with matches stays open
		if self.filtering then
			return
		end
		ns.db.collapsed[self.catKey] = not ns.db.collapsed[self.catKey] or nil
		UI.Refresh()
	end)
	row.add:SetScript("OnClick", function(self)
		UI.OpenBrowser(self:GetParent().catKey)
	end)
	row.rename:SetScript("OnClick", function(self)
		local key = self:GetParent().catKey
		local cat = ns.GetCategory(key)
		UI.AskText("Rename category", cat and cat.name or "", function(text)
			ns.RenameCategory(key, text)
			UI.Refresh()
		end)
	end)
	row.up:SetScript("OnClick", function(self)
		ns.MoveCategory(self:GetParent().catKey, -1)
		UI.Refresh()
	end)
	row.down:SetScript("OnClick", function(self)
		ns.MoveCategory(self:GetParent().catKey, 1)
		UI.Refresh()
	end)
	row.del:SetScript("OnClick", function(self)
		local key = self:GetParent().catKey
		local cat = ns.GetCategory(key)
		UI.Confirm(string.format("Delete category \"%s\"?\nIts items move to \"Other\".", cat and cat.name or key), function()
			ns.DeleteCategory(key)
			UI.Refresh()
		end)
	end)
	return row
end

-- Prepare columns, measured from the row's right edge (the edit buttons sit right of Have).
local COLS = { plan = 230, have = 110 }

UI.altOpen = {}

-- Small lock on an item icon: soulbound, so it can't be bought on the Auction House.
function UI.SoulboundBadge(parent, icon)
	local b = CreateFrame("Frame", nil, parent)
	b:SetSize(11, 11)
	b:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 3, -2)
	b:SetFrameLevel((parent:GetFrameLevel() or 1) + 5)
	b.tex = b:CreateTexture(nil, "OVERLAY")
	b.tex:SetAllPoints()
	b.tex:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-LOCK")
	b:EnableMouse(true)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Soulbound", 1, 0.53, 0)
		GameTooltip:AddLine("Can't be bought on the Auction House. It still counts in your plan and checks, but isn't sent to Auctionator.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	b:Hide()
	return b
end

-- One weaker version under an item row; click to use it instead.
function UI.CreateAltRow(parent)
	local row = CreateFrame("Button", nil, parent)
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.05)
	local guide = row:CreateTexture(nil, "BACKGROUND")
	guide:SetColorTexture(1, 0.82, 0, 0.25)
	guide:SetWidth(1)
	guide:SetPoint("TOPLEFT", 28, 0)
	guide:SetPoint("BOTTOMLEFT", 28, 0)
	row.radio = CreateFrame("CheckButton", nil, row, "UIRadioButtonTemplate")
	row.radio:SetSize(16, 16)
	row.radio:SetPoint("LEFT", 40, 0)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(16, 16)
	row.icon:SetPoint("LEFT", row.radio, "RIGHT", 4, 0)
	row.lock = UI.SoulboundBadge(row, row.icon)
	row.name = Text(row, "GameFontHighlightSmall", "")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -(COLS.plan + 8), 0)
	row.name:SetWordWrap(false)
	row.info = Text(row, "GameFontDisableSmall", "")
	row.info:SetPoint("LEFT", row, "RIGHT", -COLS.plan, 0)
	row.info:SetPoint("RIGHT", row, "RIGHT", -6, 0)
	row.info:SetWordWrap(false)
	local function pick()
		local def, id = row.parentDef, row.altID
		local top = def.topID or def.id
		local value = (id == top) and "__nil" or id
		local raid = UI.PrepRaid()
		if raid then
			ns.SetRaidFields(UI.GetViewSpec(), raid, def.key, { pick = (id == top) and top or id })
		else
			ns.SetSpecFields(UI.GetViewSpec(), def.key, { pick = value })
		end
		UI.Refresh()
	end
	row:SetScript("OnClick", pick)
	row.radio:SetScript("OnClick", pick)
	AddItemHover(row, function(r)
		return r.def
	end)
	return row
end

-------------------------------------------------------------------------------------------
-- Drag and drop (edit mode): drag an item onto a category header to move it there, or onto
-- another item to put it just above that one.
-------------------------------------------------------------------------------------------
local Drag
local function dropTarget()
	local list = P and P.list
	if not (list and list.scroll and list.scroll:IsMouseOver()) then
		return nil
	end
	for _, r in ipairs(list.used) do
		if r:IsShown() and r:IsMouseOver() then
			if r.catKey then
				return r.catKey, nil, r
			elseif r.def and not r.def.notListed then
				return r.def.cat, r.def, r
			end
		end
	end
end

function UI.StartItemDrag(row)
	local def = row and row.def
	if not UI.editMode or not def or def.notListed then
		return
	end
	if not Drag then
		Drag = ScaleFrame(CreateFrame("Frame", "ConsumePrepDrag", UIParent, "BackdropTemplate"))
		Drag:SetFrameStrata("TOOLTIP")
		Drag:SetSize(220, 24)
		if Drag.SetBackdrop then
			Drag:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
			Drag:SetBackdropColor(0.08, 0.08, 0.1, 0.92)
			Drag:SetBackdropBorderColor(1, 0.82, 0, 0.8)
		end
		Drag.icon = Drag:CreateTexture(nil, "ARTWORK")
		Drag.icon:SetSize(18, 18)
		Drag.icon:SetPoint("LEFT", 4, 0)
		Drag.text = Text(Drag, "GameFontHighlightSmall", "")
		Drag.text:SetPoint("LEFT", Drag.icon, "RIGHT", 6, 0)
		Drag.text:SetPoint("RIGHT", -6, 0)
		Drag.text:SetWordWrap(false)
		Drag.mark = UIParent:CreateTexture(nil, "OVERLAY")
		Drag.mark:SetColorTexture(1, 0.82, 0, 0.9)
		Drag:SetScript("OnUpdate", function(self)
			local x, y = GetCursorPosition()
			local scale = UIParent:GetEffectiveScale()
			self:ClearAllPoints()
			self:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x / scale + 12, y / scale)
			local cat, target, r = dropTarget()
			self.mark:ClearAllPoints()
			if r then
				self.mark:SetParent(r)
				self.mark:SetDrawLayer("OVERLAY")
				if target then
					-- line above the item it will land before
					self.mark:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 1)
					self.mark:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, 1)
					self.mark:SetHeight(2)
				else
					self.mark:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
					self.mark:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 0)
					self.mark:SetHeight(2)
				end
				self.mark:Show()
				local c = ns.GetCategory(cat)
				self.text:SetText((self.name or "") .. "  |cff888888→ " .. (c and c.name or "?") .. "|r")
			else
				self.mark:Hide()
				self.text:SetText(self.name or "")
			end
		end)
	end
	Drag.def = def
	Drag.name = def.displayName or ns.ItemName(def)
	Drag.icon:SetTexture(ns.ItemIcon(def))
	Drag.text:SetText(Drag.name)
	GameTooltip:Hide()
	Drag:Show()
end

function UI.StopItemDrag()
	if not Drag or not Drag:IsShown() then
		return
	end
	Drag:Hide()
	Drag.mark:Hide()
	local cat, target = dropTarget()
	if cat then
		ns.MoveItemTo(UI.GetViewSpec(), Drag.def.key, cat, target and target.key)
		ns.db.collapsed[cat] = nil
		UI.Refresh()
	end
end

local function CreateItemRow(parent)
	local row = CreateFrame("Button", nil, parent)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:RegisterForDrag("LeftButton")
	row:SetScript("OnDragStart", UI.StartItemDrag)
	row:SetScript("OnDragStop", UI.StopItemDrag)
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)

	row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.check:SetSize(20, 20)
	row.check:SetPoint("LEFT", 18, 0)
	row.check:SetScript("OnClick", function(self)
		local on = self:GetChecked() and true or false
		local raid = UI.PrepRaid()
		if raid then
			ns.SetRaidFields(UI.GetViewSpec(), raid, row.def.key, { on = on })
		else
			ns.SetSpecFields(UI.GetViewSpec(), row.def.key, { on = on })
		end
		UI.Refresh()
	end)
	row.check:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Use this consumable", 1, 1, 1)
		local raid = UI.PrepRaid()
		if raid then
			GameTooltip:AddLine("Only changes " .. ns.RaidByKey(raid).name .. ". The General list stays as it is.", nil, nil, nil, true)
		else
			GameTooltip:AddLine("Untick to keep it listed as an alternative without buying it. Every raid and activity follows this unless you change it there.", nil, nil, nil, true)
		end
		GameTooltip:Show()
	end)
	row.check:SetScript("OnLeave", GameTooltip_Hide)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.icon:SetPoint("LEFT", row.check, "RIGHT", 2, 0)
	row.lock = UI.SoulboundBadge(row, row.icon)
	row.name = Text(row, "GameFontHighlight", "")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -(COLS.plan + 8), 0)
	row.name:SetWordWrap(false)

	-- weaker versions of this item, folded underneath
	row.alts = IconButton(row, TEX.plus, 14, "")
	row.alts:SetPoint("LEFT", 2, 0)
	row.alts:SetScript("OnClick", function()
		local key = row.def.key
		UI.altOpen[key] = not UI.altOpen[key] or nil
		UI.Refresh()
	end)
	row.alts:SetScript("OnEnter", function(self)
		local def = row.def
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Other versions", 1, 1, 1)
		GameTooltip:AddLine("Weaker but cheaper versions of " .. (def.topName or def.name or "this item") .. ". Open to pick one instead; the amounts stay the same.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	row.alts:SetScript("OnLeave", GameTooltip_Hide)

	row.plan = Text(row, "GameFontDisableSmall", "")
	row.plan:SetPoint("LEFT", row, "RIGHT", -COLS.plan, 0)
	row.plan:SetPoint("RIGHT", row, "RIGHT", -(COLS.have + 6), 0)
	row.plan:SetWordWrap(false)
	row.have = Text(row, "GameFontHighlight", "")
	row.have:SetPoint("LEFT", row, "RIGHT", -COLS.have, 0)

	row.remove = IconButton(row, TEX.close, 14, "Remove from this spec's list")
	row.remove:SetPoint("RIGHT", -6, 0)
	row.remove:SetScript("OnClick", function()
		ns.RemoveItemFromSpec(UI.GetViewSpec(), row.def.key)
		UI.Refresh()
	end)
	row.edit = IconButton(row, TEX.edit, 14, "Edit")
	row.edit:SetPoint("RIGHT", row.remove, "LEFT", -6, 0)
	row.edit:SetScript("OnClick", function()
		UI.OpenEditor(row.def.key)
	end)
	-- raid view: item changed for this raid -> click to follow General again
	row.revert = CreateFrame("Button", nil, row)
	row.revert:SetSize(16, 16)
	row.revert:SetPoint("RIGHT", row.edit, "LEFT", -6, 0)
	row.revert:SetNormalTexture(TEX.revert)
	row.revert:SetHighlightTexture(TEX.revert)
	row.revert:SetScript("OnClick", function()
		local raid = UI.PrepRaid()
		if raid then
			ns.ClearRaidOverride(UI.GetViewSpec(), raid, row.def.key)
			UI.Refresh()
		end
	end)
	row.revert:SetScript("OnEnter", function(self)
		local def = row.def
		local raid = UI.PrepRaid()
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Changed for " .. (raid and ns.RaidByKey(raid).name or "this raid"), 0.4, 0.75, 1)
		local g = raid and ns.GetEffective(UI.GetViewSpec(), def.key, raid, true)
		if g then
			GameTooltip:AddDoubleLine("General:", (g.on and "ticked" or "unticked") .. ", " .. ns.ModeSummary(g), 0.7, 0.7, 0.7, 1, 1, 1)
			GameTooltip:AddDoubleLine("This raid:", (def.on and "ticked" or "unticked") .. ", " .. ns.ModeSummary(def), 0.7, 0.7, 0.7, 0.4, 0.75, 1)
		end
		GameTooltip:AddLine("Click to use the General setting again.", 0.5, 0.5, 0.5)
		GameTooltip:Show()
	end)
	row.revert:SetScript("OnLeave", GameTooltip_Hide)
	row.revert:Hide()

	row:SetScript("OnClick", function(self, button)
		if IsShiftKeyDown() then
			InsertLink(self.def)
		elseif button == "LeftButton" and UI.editMode then
			UI.OpenEditor(self.def.key)
		end
	end)
	AddItemHover(row, function(r)
		return r.def
	end, function()
		return P.rows
	end)
	row:SetScript("OnReceiveDrag", function()
		UI.HandleCursorItemDrop()
	end)
	return row
end

-- Collapse everything if anything is open, otherwise expand everything.
function UI.ToggleAllCategories()
	local anyOpen = false
	for _, c in ipairs(ns.db.categories) do
		anyOpen = anyOpen or not ns.db.collapsed[c.key]
	end
	for _, c in ipairs(ns.db.categories) do
		ns.db.collapsed[c.key] = anyOpen or nil
	end
	UI.Refresh()
end

local function deathCount(n)
	n = n or 0
	return string.format("%d %s", n, n == 1 and "death" or "deaths")
end

-- One raid (or activity) for every tab, the tracker and Send: where you are, else your pick.
function UI.ReadyRaid()
	return (ns.CheckRaidKey())
end
UI.ActiveRaid = UI.ReadyRaid

function UI.ResetRaidLength(raidKey)
	local raid = ns.RaidByKey(raidKey)
	local s = ns.db.settings
	s.raidHours[raidKey] = raid.hours
	s.raidDeaths[raidKey] = 0
	UI.Refresh()
end

-- Picks the raid everywhere: Prepare (when it shows a raid), Readiness, Check and the tracker.
-- nil = back to automatic (where you are).
function UI.SetReadyRaid(key)
	ns.db.readyRaid = nil
	if key then
		ns.db.settings.checkRaid = key
		ns.PickedRaidInside(key)
		local _, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
		ns.insidePick = instanceType ~= "none" and { key = key, instance = instanceID } or nil
		local r = ns.RaidByKey(key)
		if r and not r.activity then
			ns.db.readyLastRaid = key
		end
		if ns.db.prepView and ns.db.prepView ~= "ALL" then
			ns.db.prepView = key
		end
	else
		ns.insidePick = nil
	end
	UI.Refresh()
	if ns.Tracker then
		ns.Tracker.Update()
	end
end
UI.SetActiveRaid = UI.SetReadyRaid

function UI.BuildPreparePage(page)
	-- which list: General or one raid's overrides
	local view = Button(page, "", 150, 22)
	view:SetPoint("TOPLEFT", 0, 0)
	view:SetScript("OnClick", function(self)
		OpenMenu(self, function(_, root)
			root:CreateRadio("General (everything)", function()
				return UI.PrepRaid() == nil and not UI.PrepAll()
			end, function()
				ns.db.prepView = nil
				UI.Refresh()
			end)
			root:CreateRadio("All consumables I can use", function()
				return UI.PrepAll()
			end, function()
				ns.db.prepView = "ALL"
				UI.Refresh()
			end)
			root:CreateDivider()
			root:CreateTitle("Change for one activity")
			local spec = UI.GetViewSpec()
			local function changed(key)
				local n = ns.CountRaidOverrides(spec, key)
				return n > 0 and string.format(" |cff66bbff(%d changed)|r", n) or ""
			end
			local function radio(parent, raid)
				parent:CreateRadio(raid.name .. changed(raid.key), function()
					return UI.PrepRaid() == raid.key
				end, function()
					ns.db.prepView = raid.key
					UI.SetActiveRaid(raid.key)
				end)
			end
			local raidsMenu
			for _, raid in ipairs(ns.ActiveContexts()) do
				if raid.activity then
					radio(root, raid)
				else
					-- the raids sit together in a submenu, in the activities' order
					if not raidsMenu then
						local n = 0
						for _, r in ipairs(ns.RAIDS) do
							n = n + ns.CountRaidOverrides(spec, r.key)
						end
						raidsMenu = root:CreateButton("Raids" .. (n > 0 and string.format(" |cff66bbff(%d changed)|r", n) or ""))
					end
					radio(raidsMenu, raid)
				end
			end
		end)
	end)
	view:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Which list to edit", 1, 1, 1)
		GameTooltip:AddLine("General is your default list. Pick a raid or activity (open world, dungeons, PvP) to change items or amounts for it only; everything else follows General.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	view:SetScript("OnLeave", GameTooltip_Hide)
	P.view = view
	UI.prepViewButton = view

	local raidLabel = Text(page, "GameFontNormalSmall", "Raids:")
	raidLabel:SetPoint("LEFT", view, "RIGHT", 14, 0)
	P.raidLabel = raidLabel
	local revertAll = Button(page, "Reset to General", 120, 22)
	revertAll:SetScript("OnClick", function()
		local raid = UI.PrepRaid()
		if raid then
			UI.Confirm("Use the General list for " .. ns.RaidByKey(raid).name .. " again?\nAll changes for this raid are removed.", function()
				ns.ClearRaidOverrides(UI.GetViewSpec(), raid)
				UI.Refresh()
			end)
		end
	end)
	P.revertAll = revertAll
	revertAll:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Reset to General", 1, 1, 1)
		GameTooltip:AddLine("Removes this list's changes, so it follows your General list again.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	revertAll:SetScript("OnLeave", GameTooltip_Hide)
	P.overrideInfo = Text(page, "GameFontDisableSmall", "")
	P.overrideInfo:SetPoint("LEFT", view, "RIGHT", 10, 0)
	P.raidChecks = {}
	local prev = raidLabel
	for _, raid in ipairs(ns.RAIDS) do
		local c = Check(page, raid.short, function(on)
			ns.db.settings.raidFilter[raid.key] = on
			UI.Refresh()
		end, "Include consumables that are only needed for " .. raid.name .. ".")
		if prev == raidLabel then
			c:SetPoint("LEFT", raidLabel, "RIGHT", 4, 0)
		else
			c:SetPoint("LEFT", prev.label, "RIGHT", 8, -1)
		end
		P.raidChecks[raid.key] = c
		prev = c
	end

	P.filter = FilterBar(page, "prepare", true)
	P.filter:SetPoint("TOPRIGHT", 0, 1)
	P.overrideInfo:SetPoint("RIGHT", P.filter, "LEFT", -6, 0)
	P.overrideInfo:SetWordWrap(false)

	-- column headers
	local hdr = CreateFrame("Frame", nil, page)
	hdr:SetPoint("TOPLEFT", 0, -34)
	hdr:SetPoint("TOPRIGHT", -18, -34)
	hdr:SetHeight(16)
	local function col(text, x)
		local fs = Text(hdr, "GameFontNormalSmall", text)
		fs:SetPoint("LEFT", hdr, "RIGHT", -x, 0)
	end
	local first = Text(hdr, "GameFontNormalSmall", "Consumable")
	first:SetPoint("LEFT", 40, 0)
	col("Plan", COLS.plan)
	col("Have", COLS.have)
	local fold = Button(page, "Collapse all", 96, 18)
	fold:SetPoint("LEFT", first, "RIGHT", 12, 0)
	fold:SetScript("OnClick", function()
		UI.ToggleAllCategories()
	end)
	P.fold = fold


	local list = CreateList(page)
	list:SetPoint("TOPLEFT", 0, -52)
	list:SetPoint("BOTTOMRIGHT", 0, 34)
	P.list = list

	-- bottom bar
	-- edit mode: category controls and the Add item / New category buttons
	local editBtn = Button(page, "Edit", 60, 22)
	editBtn:SetPoint("BOTTOMLEFT", 0, 4)
	editBtn:SetScript("OnClick", function()
		UI.ToggleEditMode()
	end)
	editBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(UI.editMode and "Done editing" or "Edit mode", 1, 1, 1)
		GameTooltip:AddLine("Shows the add, rename, move and delete buttons on category headers and the edit and remove buttons on items, and enables Add item and New category. Clicking an item opens its editor only in edit mode.", nil, nil, nil, true)
		GameTooltip:AddLine("In edit mode, drag an item onto a category to move it there, or onto another item to put it above that one.", 0.4, 0.8, 1, true)
		GameTooltip:Show()
	end)
	editBtn:SetScript("OnLeave", GameTooltip_Hide)
	P.editBtn = editBtn
	local addItem = Button(page, "Add item", 90, 22)
	addItem:SetPoint("LEFT", editBtn, "RIGHT", 4, 0)
	addItem:SetScript("OnClick", function()
		UI.OpenBrowser()
	end)
	addItem:SetScript("OnReceiveDrag", function()
		UI.HandleCursorItemDrop()
	end)
	addItem:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Add item", 1, 1, 1)
		GameTooltip:AddLine("Search every known consumable by name and add it. You can also add one by hand from there.", nil, nil, nil, true)
		GameTooltip:AddLine("Tip: you can also drag an item from your bags onto the list.", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	addItem:SetScript("OnLeave", GameTooltip_Hide)

	P.addItem = addItem
	local addCat = Button(page, "New category", 100, 22)
	P.addCat = addCat
	addCat:SetPoint("LEFT", addItem, "RIGHT", 4, 0)
	addCat:SetScript("OnClick", function()
		UI.AskText("New category name", "", function(text)
			ns.AddCategory(text)
			UI.Refresh()
		end)
	end)

	local hide = Check(page, "Hide unticked items", function(on)
		ns.db.settings.hideDisabled = on
		UI.Refresh()
	end)
	revertAll:SetPoint("LEFT", addCat, "RIGHT", 4, 0)
	hide:SetPoint("LEFT", addCat, "RIGHT", 6, 0)
	P.hideCheck = hide

	local send = Button(page, "Send to Auctionator", 210, 24)
	send:SetPoint("BOTTOMRIGHT", 0, 3)
	send:SetScript("OnClick", function()
		UI.OpenSendDialog(UI.PrepRaid() or UI.ReadyRaid())
	end)
	send:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Send to Auctionator", 1, 1, 1)
		local raidKey = UI.PrepRaid() or UI.ReadyRaid()
		GameTooltip:AddLine("Amounts for " .. ns.RaidByKey(raidKey).name .. " (time and deaths are set on the Readiness tab).", 0.7, 0.7, 0.7, true)
		GameTooltip:AddLine(string.format("Choose what to send and how many, then create (or replace) the shopping list \"%s\".", ns.ListNameFor(UI.GetViewSpec(), raidKey)), nil, nil, nil, true)
		if not ns.AuctionatorAvailable() then
			GameTooltip:AddLine("Auctionator is not loaded.", 1, 0.3, 0.3)
		end
		GameTooltip:Show()
	end)
	send:SetScript("OnLeave", GameTooltip_Hide)
	P.send = send

	-- between the footer buttons and Send: cut short rather than run over them
	P.summary = Text(page, "GameFontHighlightSmall", "")
	P.summary:SetPoint("RIGHT", send, "LEFT", -10, 0)
	P.summary:SetPoint("LEFT", hide.label or hide, "RIGHT", 12, 0)
	P.summary:SetJustifyH("RIGHT")
	P.summary:SetWordWrap(false)
end

-- Edit mode is per session and starts off, so the list can't be rearranged by accident.
function UI.SetScale(v)
	v = math.floor(math.max(UI.MIN_SCALE, math.min(UI.MAX_SCALE, v)) * 10 + 0.5) / 10
	ns.db.settings.uiScale = v
	UI.ApplyScale()
	UI.Refresh()
end
UI.SetFontScale = UI.SetScale

function UI.SetFontFace(key)
	ns.db.settings.fontFace = key
	UI.ApplyFont()
	UI.Refresh()
end

function UI.SetFontStyle(key)
	ns.db.settings.fontStyle = key
	UI.ApplyFont()
	UI.Refresh()
end

function UI.ToggleEditMode(on)
	if on == nil then
		on = not UI.editMode
	end
	UI.editMode = on and true or nil
	UI.Refresh()
end

function UI.RefreshPrepare()
	local s = ns.db.settings
	local specKey = UI.GetViewSpec()
	local raid = UI.PrepRaid()
	local raidInfo = raid and ns.RaidByKey(raid)
	local all = UI.PrepAll()
	P.view:SetText(raid and ("|cff66bbff" .. raidInfo.name .. "|r  v") or (all and "|cffffd100All consumables|r  v") or "General  v")
	-- Send names what it sends for (the shared raid pick when this is the General list)
	local sendFor = ns.RaidByKey(raid or UI.ActiveRaid())
	P.send:SetText(sendFor and ("Send to Auctionator: " .. (sendFor.short or sendFor.name)) or "Send to Auctionator")
	local raidsOn = ns.GroupEnabled("RAID")
	P.raidLabel:SetShown(not raid and raidsOn)
	for key, c in pairs(P.raidChecks) do
		c:SetShown(not raid and raidsOn)
		c:SetChecked(s.raidFilter[key] and true or false)
	end
	-- Reset to General: in edit mode, in the footer
	local showRevert = raid ~= nil and UI.editMode and true or false
	P.revertAll:SetShown(showRevert)
	P.hideCheck:ClearAllPoints()
	P.hideCheck:SetPoint("LEFT", showRevert and P.revertAll or P.addCat, "RIGHT", 6, 0)
	P.overrideInfo:SetShown(raid ~= nil)
	if raid then
		local n = ns.CountRaidOverrides(specKey, raid)
		P.revertAll:SetEnabled(n > 0)
		P.overrideInfo:SetText(n > 0 and string.format("|cff66bbff%d %s from General|r", n, n == 1 and "change" or "changes")
			or "Same as General")
	end
	P.hideCheck:SetChecked(s.hideDisabled)
	P.editBtn:SetText(UI.editMode and "Done" or "Edit")
	if UI.editMode then
		P.editBtn:LockHighlight()
	else
		P.editBtn:UnlockHighlight()
	end
	P.addItem:SetEnabled(true) -- adding is always allowed; edit mode is for moving, renaming and removing
	P.addCat:SetEnabled(UI.editMode and true or false)
	local anyOpen = false
	for _, c in ipairs(ns.db.categories) do
		anyOpen = anyOpen or not ns.db.collapsed[c.key]
	end
	P.fold:SetText(anyOpen and "Collapse all" or "Expand all")
	P.send:SetEnabled(ns.AuctionatorAvailable() and true or false)

	local rows = ns.BuildPlan(specKey, raid and { raid = raid } or (all and { all = true }) or nil)
	P.rows = rows
	local byCat = {}
	for _, def in ipairs(rows) do
		byCat[def.cat] = byCat[def.cat] or {}
		table.insert(byCat[def.cat], def)
	end

	P.filter.updateCats()
	local filtering = UI.FilterActive("prepare")
	local list = P.list
	list:Begin()
	local shownAny = false
	for _, cat in ipairs(ns.db.categories) do
		local items = byCat[cat.key] or {}
		if filtering then
			local kept = {}
			for _, def in ipairs(items) do
				if UI.FilterMatch("prepare", def.displayName or def.name, cat.key) then
					kept[#kept + 1] = def
				end
			end
			items = kept
		end
		if filtering and #items == 0 then
			-- hide categories with nothing matching
		else
			shownAny = true
		local enabled = 0
		for _, def in ipairs(items) do
			-- counted like the footer: ticked and planned for the raids shown
			if def.on and def.applies ~= false then
				enabled = enabled + 1
			end
		end
		local collapsed = ns.db.collapsed[cat.key]
		local header = list:Acquire("header", CreateHeaderRow, 22)
		header.catKey = cat.key
		header.name:SetText(cat.name)
		header.count:SetText(string.format("%d / %d ticked", enabled, #items))
		local edit = UI.editMode and true or false
		header.add:SetShown(edit)
		header.rename:SetShown(edit)
		header.up:SetShown(edit)
		header.down:SetShown(edit)
		header.del:SetShown(edit and cat.key ~= "OTHER")
		if filtering then
			collapsed = false -- searching opens the categories with matches
		end
		header.filtering = filtering
		header.toggle:SetTexture(collapsed and TEX.plus or TEX.minus)
		if not collapsed then
			for _, def in ipairs(items) do
				if all or not (s.hideDisabled and not def.on) then
					local row = list:Acquire("item", CreateItemRow, ROW_H)
					row.def = def
					row.check:SetChecked(def.on)
					row.icon:SetTexture(ns.ItemIcon(def))
					local name = ns.ItemQualityColor(def) .. (def.displayName or "?") .. "|r"
					if def.raids and next(def.raids) then
						local tags = {}
						for _, raid in ipairs(ns.RAIDS) do
							if def.raids[raid.key] then
								tags[#tags + 1] = raid.short
							end
						end
						name = name .. " |cff888888[" .. table.concat(tags, "/") .. "]|r"
					end
					if not def.id then
						name = name .. " |cffff5555?|r"
					end
					if def.notListed then
						name = name .. " |cff888888(not on your list)|r"
					end
					if def.overridden then
						name = "|cff66bbff*|r " .. name
					end
					row.revert:SetShown(def.overridden and true or false)
					row.edit:SetShown(UI.editMode and true or false)
					row.remove:SetShown(UI.editMode and true or false)
					if def.picked then
						name = name .. " |cff888888(instead of " .. (def.topName or "?") .. ")|r"
					end
					row.name:SetText(name)
					row.lock:SetShown(def.id and ns.IsSoulbound(def.id) or false)
					row.alts:SetShown(def.alts ~= nil)
					if def.alts then
						row.alts:SetNormalTexture(UI.altOpen[def.key] and TEX.minus or TEX.plus)
					end
					SetConflictIcon(row, def, row.name)
					SetCooldownIcon(row, def, row.name)
					FitItemHover(row)
					row.plan:SetText(ns.ModeSummary(def))
					local active = def.on and def.applies
					row:SetAlpha(active and 1 or 0.45)
					row.have:SetText((active and (def.have > 0 and "|cffffffff" or "|cff888888") or "|cffaaaaaa") .. def.have .. "|r")
					if def.alts and UI.altOpen[def.key] then
						local top = def.topID or def.id
						for _, altID in ipairs(def.alts) do
							local ar = list:Acquire("alt", UI.CreateAltRow, ROW_H - 2)
							ar.parentDef, ar.altID = def, altID
							local chosen = (def.id == altID)
							ar.radio:SetChecked(chosen)
							local adef = { id = altID, name = ns.Database.Name(altID) or ("item:" .. altID) }
							ar.def = adef
							ar.icon:SetTexture(ns.ItemIcon(adef))
							ar.lock:SetShown(ns.IsSoulbound(altID))
							local label = ns.ItemQualityColor(adef) .. ns.ItemName(adef) .. "|r"
							if altID == top then
								label = label .. " |cff888888(strongest)|r"
							end
							ar.name:SetText(label)
							local price = ns.PricesAvailable() and ns.ItemPrice(altID)
							local have = ns.bagCounts[altID] or 0
							ar.info:SetText(string.format("%s%d in bags|r%s", have > 0 and "|cffffffff" or "|cff888888", have,
								price and ("   " .. ns.FormatMoney(price)) or ""))
						end
					end
				end
			end
			if #items == 0 then
				local row = list:Acquire("empty", function(parent)
					local r = CreateFrame("Frame", nil, parent)
					r.text = Text(r, "GameFontDisableSmall", "")
					r.text:SetPoint("LEFT", 44, 0)
					return r
				end, 18)
				row.text:SetText(UI.editMode and "Empty - use + on the header or drag an item here."
					or "Empty - drag an item here, or use Add item.")
			end
		end
		end
	end
	if filtering and not shownAny then
		local row = list:Acquire("empty", function(parent)
			local r = CreateFrame("Frame", nil, parent)
			r.text = Text(r, "GameFontDisableSmall", "")
			r.text:SetPoint("LEFT", 44, 0)
			return r
		end, 18)
		row.text:SetText("Nothing matches the search or category filter.")
	end
	list:Finish()
	local ticked, listed = 0, 0
	for _, def in ipairs(rows) do
		listed = listed + 1
		if def.on and def.applies then
			ticked = ticked + 1
		end
	end
	local summary = string.format("|cffffffff%d|r of %d ticked", ticked, listed)
	for _, c in pairs(rows.cooldowns or {}) do
		if c.over then
			summary = string.format("|cffff5555%ss over cooldown|r   ", (c.label:gsub("^%l", string.upper))) .. summary
			break
		end
	end
	local conflicts = ns.CountConflicts(rows)
	if conflicts > 0 then
		summary = string.format("|cffff8800%d don't stack|r   ", conflicts) .. summary
	end
	P.summary:SetText(summary)
end

-------------------------------------------------------------------------------------------
-- Raid Ready page
-------------------------------------------------------------------------------------------
local R = {}

-- Raid readiness states: everything / some / nothing yet / nothing planned
local READY_TEX = { ready = TEX.ready, partial = TEX.waiting, none = TEX.notReady, empty = TEX.waiting }
local READY_COLOR = { ready = { 0.33, 1, 0.33 }, partial = { 1, 0.8, 0.27 }, none = { 1, 0.33, 0.33 }, empty = { 0.5, 0.5, 0.5 } }

local function CreateRaidHeader(parent)
	local row = CreateFrame("Button", nil, parent)
	local bg = row:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.12, 0.18, 0.28, 0.7)
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.05)
	row.status = row:CreateTexture(nil, "ARTWORK")
	row.status:SetSize(20, 20)
	row.status:SetPoint("LEFT", 8, 0)
	row.name = Text(row, "GameFontNormalLarge", "")
	row.name:SetPoint("LEFT", row.status, "RIGHT", 6, 0)
	-- what to bring (sources-backed guide)
	row.guide = IconButton(row, "Interface\\FriendsFrame\\InformationIcon", 16)
	row.guide:SetPoint("LEFT", row.name, "RIGHT", 6, 0)
	row.guide:SetScript("OnClick", function()
		UI.OpenRaidGuide(row.raidKey)
	end)
	row.guide:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Raid guide", 1, 1, 1)
		GameTooltip:AddLine("What to bring for this raid, by role, with sources.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	row.guide:SetScript("OnLeave", GameTooltip_Hide)
	-- readiness bar
	row.bar = CreateFrame("Frame", nil, row)
	row.bar:SetSize(70, 8)
	row.bar:SetPoint("LEFT", row.guide, "RIGHT", 8, 0)
	local barBg = row.bar:CreateTexture(nil, "BACKGROUND")
	barBg:SetAllPoints()
	barBg:SetColorTexture(0, 0, 0, 0.6)
	row.barFill = row.bar:CreateTexture(nil, "ARTWORK")
	row.barFill:SetPoint("TOPLEFT")
	row.barFill:SetPoint("BOTTOMLEFT")
	row.barFill:SetWidth(1)
	row.info = Text(row, "GameFontHighlightSmall", "")
	row.info:SetPoint("LEFT", row.bar, "RIGHT", 8, 0)

	-- raid length and boss count (quantities scale with both)
	row.bPlus = IconButton(row, TEX.plus, 16, "One more expected death: a re-buff of elixirs, food and juju, and another boss attempt for potions")
	row.bPlus:SetPoint("RIGHT", -8, 0)
	row.bosses = Text(row, "GameFontHighlight", "")
	row.bosses:SetPoint("RIGHT", row.bPlus, "LEFT", -4, 0)
	row.bMinus = IconButton(row, TEX.minus, 16, "Fewer")
	row.bMinus:SetPoint("RIGHT", row.bosses, "LEFT", -4, 0)
	row.plus = IconButton(row, TEX.plus, 16, "Longer raid")
	row.plus:SetPoint("RIGHT", row.bMinus, "LEFT", -12, 0)
	row.hours = Text(row, "GameFontHighlight", "")
	row.hours:SetPoint("RIGHT", row.plus, "LEFT", -4, 0)
	row.minus = IconButton(row, TEX.minus, 16, "Shorter raid")
	row.minus:SetPoint("RIGHT", row.hours, "LEFT", -4, 0)
	-- back to the raid's default length and attempts (only shown when changed)
	row.reset = CreateFrame("Button", nil, row)
	row.reset:SetSize(16, 16)
	row.reset:SetPoint("RIGHT", row.minus, "LEFT", -8, 0)
	row.reset:SetNormalTexture(TEX.revert)
	row.reset:SetHighlightTexture(TEX.revert)
	row.reset:SetScript("OnClick", function()
		UI.ResetRaidLength(row.raidKey)
	end)
	row.reset:SetScript("OnEnter", function(self)
		local raid = ns.RaidByKey(row.raidKey)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Reset time and deaths", 1, 1, 1)
		GameTooltip:AddLine(string.format("Back to %.1f h and 0 deaths for %s.", raid.hours, raid.name), nil, nil, nil, true)
		GameTooltip:Show()
	end)
	row.reset:SetScript("OnLeave", GameTooltip_Hide)
	local lbl = row.reset
	local function bump(delta)
		local h = ns.db.settings.raidHours
		local raid = ns.RaidByKey(row.raidKey)
		h[row.raidKey] = math.max(0.5, math.min(10, (h[row.raidKey] or raid.hours) + delta))
		UI.Refresh()
	end
	local function bumpBosses(delta)
		local d = ns.db.settings.raidDeaths
		d[row.raidKey] = math.max(0, math.min(40, (d[row.raidKey] or 0) + delta))
		UI.Refresh()
	end
	row.plus:SetScript("OnClick", function()
		bump(0.5)
	end)
	row.minus:SetScript("OnClick", function()
		bump(-0.5)
	end)
	row.bPlus:SetScript("OnClick", function()
		bumpBosses(1)
	end)
	row.bMinus:SetScript("OnClick", function()
		bumpBosses(-1)
	end)

	-- per-raid shopping list for what's missing
	row.buy = Button(row, "Send to Auctionator", 150, 20)
	row.buy:SetPoint("RIGHT", lbl, "LEFT", -12, 0)
	-- the status text stops before the button instead of running under it
	row.info:SetPoint("RIGHT", row.buy, "LEFT", -6, 0)
	row.info:SetJustifyH("LEFT")
	row.info:SetWordWrap(false)
	row.buy:SetMotionScriptsWhileDisabled(true)
	row.buy:SetScript("OnClick", function()
		UI.OpenSendDialog(row.raidKey)
	end)
	row.buy:SetScript("OnEnter", function(self)
		local raid = ns.RaidByKey(row.raidKey)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Send missing items for " .. raid.name .. " to Auctionator", 1, 1, 1)
		if not ns.AuctionatorAvailable() then
			GameTooltip:AddLine("Auctionator is not loaded.", 1, 0.3, 0.3)
		else
			if (row.missingCount or 0) == 0 then
				GameTooltip:AddLine("Nothing missing - you can still pick items to buy extra.", 0.3, 1, 0.3, true)
			else
				GameTooltip:AddLine(string.format("%d items short.", row.missingCount), 1, 0.8, 0.3)
			end
			GameTooltip:AddLine(string.format("Choose what to send and how many, then create the list \"%s\".",
				ns.ListNameFor(UI.GetViewSpec(), row.raidKey)), nil, nil, nil, true)
		end
		GameTooltip:Show()
	end)
	row.buy:SetScript("OnLeave", GameTooltip_Hide)
	return row
end

local function CreateReadyRow(parent)
	local row = CreateFrame("Button", nil, parent)
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	row.status = row:CreateTexture(nil, "ARTWORK")
	row.status:SetSize(14, 14)
	row.status:SetPoint("LEFT", 28, 0)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.icon:SetPoint("LEFT", row.status, "RIGHT", 6, 0)
	row.lock = UI.SoulboundBadge(row, row.icon)
	row.name = Text(row, "GameFontHighlight", "")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.count = Text(row, "GameFontHighlight", "")
	row.count:SetPoint("LEFT", 420, 0)
	row.missing = Text(row, "GameFontHighlightSmall", "")
	row.missing:SetPoint("LEFT", 520, 0)
	AddItemHover(row, function(r)
		return r.def
	end)
	row:SetScript("OnClick", function(self)
		if IsShiftKeyDown() then
			InsertLink(self.def)
		end
	end)
	return row
end

local function readyMenuLabel(raid, specKey)
	local r = ns.RaidReadiness(specKey, raid.key)
	local c = READY_COLOR[r.state]
	local status = r.state == "empty" and "nothing planned" or (r.state == "ready" and "ready" or string.format("%d%%", r.percent))
	return string.format("%s  |cff%02x%02x%02x%s|r", raid.name, c[1] * 255, c[2] * 255, c[3] * 255, status)
end

local READY_TABS = {
	{ label = "World", key = "WORLD" },
	{ label = "Dungeons", key = "DUNGEON" },
	{ label = "Raid", raid = true },
	{ label = "PvP", key = "PVP" },
}

function UI.BuildReadyPage(page)
	R.tabs = {}
	local prevTab
	for i, t in ipairs(READY_TABS) do
		local b = Button(page, t.label, 92, 22)
		if prevTab then
			b:SetPoint("LEFT", prevTab, "RIGHT", 2, 0)
		else
			b:SetPoint("TOPLEFT", 0, 0)
		end
		b:SetScript("OnClick", function()
			if t.raid then
				local last = ns.db.readyLastRaid
				UI.SetReadyRaid((last and ns.RaidByKey(last) and not ns.RaidByKey(last).activity) and last or ns.RAIDS[1].key)
			else
				UI.SetReadyRaid(t.key)
			end
		end)
		R.tabs[i] = b
		prevTab = b
	end
	R.raidBtn = Button(page, "", 170, 22)
	R.raidBtn:SetPoint("LEFT", prevTab, "RIGHT", 10, 0)
	R.raidBtn:SetScript("OnClick", function(self)
		local specKey = UI.GetViewSpec()
		OpenMenu(self, function(_, root)
			root:CreateTitle("Show raid")
			for _, raid in ipairs(ns.RAIDS) do
				root:CreateRadio(readyMenuLabel(raid, specKey), function()
					return UI.ReadyRaid() == raid.key
				end, function()
					UI.SetReadyRaid(raid.key)
				end)
			end
		end)
	end)
	R.raidBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:SetText("Which raid", 1, 1, 1)
		GameTooltip:AddLine("The menu shows how ready you are for each raid.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	R.raidBtn:SetScript("OnLeave", GameTooltip_Hide)
	R.top = Text(page, "GameFontHighlightSmall", "")
	R.filter = FilterBar(page, "ready", true)
	R.filter:SetPoint("TOPRIGHT", 0, -25)
	R.top:SetPoint("TOPLEFT", 2, -30)
	R.top:SetPoint("RIGHT", R.filter, "LEFT", -6, 0)
	R.top:SetWordWrap(false)
	R.top:SetJustifyH("LEFT")
	local list = CreateList(page)
	list:SetPoint("TOPLEFT", 0, -48)
	list:SetPoint("BOTTOMRIGHT", 0, 52)
	R.list = list
	-- gold totals for the selected raid / activity (from Auctionator's prices)
	R.cost = Text(page, "GameFontHighlight", "")
	R.cost:SetPoint("BOTTOMLEFT", 2, 30)
	R.cost:SetPoint("BOTTOMRIGHT", -2, 30)
	R.cost:SetJustifyH("LEFT")
	UI.readyCostText = function()
		return R.cost:GetText()
	end

	local note = Text(page, "GameFontDisableSmall", "Counts include bags and bank (open your bank once to update it); alts via Syndicator if enabled in Settings.")
	note:SetPoint("BOTTOMLEFT", 2, 10)
	note:SetPoint("BOTTOMRIGHT", -2, 10)
end

function UI.RefreshReady()
	local specKey = UI.GetViewSpec()
	local guid = UnitGUID("player")
	local rec = guid and not issecretvalue(guid) and ns.db.chars[guid]
	local bankInfo
	if rec and rec.bankTime then
		local mins = math.floor((time() - rec.bankTime) / 60)
		bankInfo = mins < 60 and string.format("%d min ago", mins) or string.format("%.1f h ago", mins / 60)
	else
		bankInfo = "|cffff9900never - open your bank once|r"
	end
	R.top:SetText(string.format("|cffffffff%s|r.  Buffer: %d%%.  Bank scanned: %s",
		ns.SpecLabel(specKey), ns.db.settings.buffer, bankInfo))

	local raid = ns.RaidByKey(UI.ReadyRaid())
	R.raidBtn:SetText(raid.name .. "  v")
	R.raidBtn:SetShown(not raid.activity)
	local prevTab
	for i, t in ipairs(READY_TABS) do
		local b = R.tabs[i]
		local shown = ns.GroupEnabled(t.raid and "RAID" or t.key)
		b:SetShown(shown)
		if shown then
			b:ClearAllPoints()
			if prevTab then
				b:SetPoint("LEFT", prevTab, "RIGHT", 2, 0)
			else
				b:SetPoint("TOPLEFT", R.tabs[1]:GetParent(), "TOPLEFT", 0, 0)
			end
			prevTab = b
		end
	end
	R.raidBtn:ClearAllPoints()
	R.raidBtn:SetPoint("LEFT", prevTab, "RIGHT", 10, 0)
	for i, t in ipairs(READY_TABS) do
		local on = (t.raid and not raid.activity) or t.key == raid.key
		local c = READY_COLOR[ns.RaidReadiness(specKey, t.raid and (not raid.activity and raid.key or ns.db.readyLastRaid or ns.RAIDS[1].key) or t.key).state]
		R.tabs[i]:SetText(string.format("|cff%02x%02x%02x%s|r", c[1] * 255, c[2] * 255, c[3] * 255, t.label))
		if on then
			R.tabs[i]:LockHighlight()
		else
			R.tabs[i]:UnlockHighlight()
		end
	end

	local list = R.list
	list:Begin()
	do
		local r = ns.RaidReadiness(specKey, raid.key)
		local header = list:Acquire("raid", CreateRaidHeader, 28)
		header.raidKey = raid.key
		header.name:SetText(raid.name)
		header.guide:SetShown(ns.RAID_GUIDES[raid.key] ~= nil)
		header.hours:SetText(string.format("%.1f h", r.hours))
		header.reset:SetShown(r.hours ~= raid.hours or r.deaths > 0)
		header.bosses:SetText(deathCount(r.deaths))
		header.missingCount = r.missing
		header.buy:SetEnabled(ns.AuctionatorAvailable() and r.total > 0)
		local color = READY_COLOR[r.state]
		header.status:SetTexture(READY_TEX[r.state])
		header.bar:SetShown(r.state ~= "empty")
		header.barFill:SetWidth(math.max(1, 70 * r.percent / 100))
		header.barFill:SetColorTexture(color[1], color[2], color[3], 0.9)
		if r.state == "empty" then
			header.info:SetText("|cffaaaaaanothing planned|r")
		elseif r.state == "ready" then
			header.info:SetText(string.format("|cff55ff55RAID READY|r  (%d consumables)", r.total))
		elseif r.state == "partial" then
			header.info:SetText(string.format("|cffffcc44%d%% ready|r  |cffaaaaaa%d/%d short|r", r.percent, r.missing, r.total))
		else
			header.info:SetText(string.format("|cffff5555Nothing yet|r  |cffaaaaaa%d to get|r", r.total))
		end
		if ns.PricesAvailable() and r.usePriced > 0 then
			R.cost:SetText(string.format("|cffaaaaaaGold (Auctionator prices):|r  about %s to use%s%s",
				ns.FormatMoney(r.useCost),
				r.buyCost > 0 and ("  |cffaaaaaa·|r  " .. ns.FormatMoney(r.buyCost) .. " to buy what's missing") or "",
				r.useUnpriced > 0 and string.format("  |cff888888(%d not priced)|r", r.useUnpriced) or ""))
		elseif ns.PricesAvailable() then
			R.cost:SetText("|cff888888No Auctionator prices yet for these items: run a scan at the auction house.|r")
		else
			R.cost:SetText("")
		end
		R.filter.updateCats()
		local shown = 0
		for _, def in ipairs(r.items) do
			if UI.FilterMatch("ready", def.displayName or def.name, def.cat) then
			shown = shown + 1
			local row = list:Acquire("ready", CreateReadyRow, ROW_H)
			row.def = def
			row.status:SetTexture(def.readyState == "full" and TEX.ready or (def.readyState == "partial" and TEX.waiting or TEX.notReady))
			row.icon:SetTexture(ns.ItemIcon(def))
			row.lock:SetShown(def.id and ns.IsSoulbound(def.id) or false)
			row.name:SetText(ns.ItemQualityColor(def) .. def.displayName .. "|r")
			SetConflictIcon(row, def, row.name)
			FitItemHover(row)
			row.count:SetText(string.format("%s%d|r / %d", def.short == 0 and "|cff55ff55" or (def.have > 0 and "|cffffcc44" or "|cffff5555"), def.have, def.need))
			local price = ns.ItemPrice(def.id)
			local cost = price and def.short > 0 and ("  |cffaaaaaa" .. ns.FormatMoney(price * def.short) .. "|r") or ""
			row.missing:SetText(def.short > 0 and string.format("|cffff7777need %d more|r%s", def.short, cost)
				or (price and def.need > 0 and ("|cff888888" .. ns.FormatMoney(price * def.need) .. " worth|r") or ""))
			end
		end
		if shown == 0 and #r.items > 0 then
			local row = list:Acquire("empty", function(parent)
				local f = CreateFrame("Frame", nil, parent)
				f.text = Text(f, "GameFontDisableSmall", "")
				f.text:SetPoint("LEFT", 30, 0)
				return f
			end, 18)
			row.text:SetText("Nothing matches the search or category filter.")
		end
	end
	list:Finish()
end

-------------------------------------------------------------------------------------------
-- Check page: buffs applied right now. "Me" = your buffs vs your plan, with secure Use
-- buttons for items in your bags; "Raid" = flask / elixirs / food per group member.
-------------------------------------------------------------------------------------------
local C = { view = "me" }

local STATUS_TEX = { active = TEX.ready, expiring = TEX.waiting, missing = TEX.notReady, none = TEX.notReady }

local function fmtTime(sec)
	if not sec then
		return ""
	end
	if sec >= 3600 then
		return string.format("%dh %02dm", math.floor(sec / 3600), math.floor(sec % 3600 / 60))
	end
	return string.format("%d min", math.ceil(sec / 60))
end

-- Secure "Use" buttons. They live on UIParent and are only positioned over the rows (never
-- anchored to them), so the addon's own frames stay unprotected and can open/close in combat.
local useButtons = {}

local function GetUseButton(i)
	local b = useButtons[i]
	if not b then
		b = CreateFrame("Button", "ConsumePrepUseButton" .. i, UIParent, "SecureActionButtonTemplate, UIPanelButtonTemplate")
		b:SetSize(96, 20)
		-- the window's own layer, above its rows: other windows on top still cover it
		b:SetFrameStrata("HIGH")
		b:SetFrameLevel(math.min(9000, ((F and F:GetFrameLevel()) or 1) + 60))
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
		useButtons[i] = b
	end
	return b
end

function UI.HideUseButtons()
	if InCombatLockdown() then
		return
	end
	for _, b in ipairs(useButtons) do
		b:Hide()
	end
end

function UI.LayoutUseButtons()
	if InCombatLockdown() or ns.inCombat then
		return
	end
	UI.HideUseButtons()
	if not F or not F:IsShown() or ns.db.lastTab ~= 3 or C.view ~= "me" or not C.meRows then
		return
	end
	local sf = C.meList.scroll
	local top, bottom = sf:GetTop(), sf:GetBottom()
	local uiScale = UIParent:GetEffectiveScale()
	local n = 0
	for _, row in ipairs(C.meRows) do
		local e = row.entry
		if e and e.use and e.status ~= "active" then
			local cx, cy = row.usePH:GetCenter()
			local rt, rb = row:GetTop(), row:GetBottom()
			if cx and top and rt and rb and rt <= top + 1 and rb >= bottom - 1 then
				n = n + 1
				local b = GetUseButton(n)
				local scale = row.usePH:GetEffectiveScale() / uiScale
				-- same size as the (possibly scaled) window, placed over the row's placeholder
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

local function CreateMeRow(parent)
	local row = CreateFrame("Button", nil, parent)
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	row.status = row:CreateTexture(nil, "ARTWORK")
	row.status:SetSize(16, 16)
	row.status:SetPoint("LEFT", 8, 0)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(20, 20)
	row.icon:SetPoint("LEFT", row.status, "RIGHT", 6, 0)
	row.name = Text(row, "GameFontHighlight", "")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetWidth(260)
	row.name:SetWordWrap(false)
	row.state = Text(row, "GameFontHighlightSmall", "")
	row.state:SetPoint("LEFT", 330, 0)
	row.state:SetWidth(280)
	row.state:SetWordWrap(false)
	row.usePH = CreateFrame("Frame", nil, row)
	row.usePH:SetSize(96, 20)
	row.usePH:SetPoint("RIGHT", -8, 0)
	AddItemHover(row, function(r)
		local e = r.entry
		return e and ((e.active and e.active.def) or e.use or e.used[1])
	end)
	return row
end

local function CreateRaidCheckHeader(parent)
	local row = CreateFrame("Frame", nil, parent)
	local bg = row:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.12, 0.18, 0.28, 0.7)
	local function col(text, x)
		local fs = Text(row, "GameFontNormalSmall", text)
		fs:SetPoint("LEFT", x, 0)
	end
	col("Player", 10)
	col("Flask", 240)
	col("Elixirs", 320)
	col("Food", 410)
	col("Other", 490)
	return row
end

local function CreateRaidCheckRow(parent)
	local row = CreateFrame("Button", nil, parent)
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	row.name = Text(row, "GameFontHighlight", "")
	row.name:SetPoint("LEFT", 10, 0)
	row.name:SetWidth(220)
	row.name:SetWordWrap(false)
	row.flask = row:CreateTexture(nil, "ARTWORK")
	row.flask:SetSize(16, 16)
	row.flask:SetPoint("LEFT", 248, 0)
	row.elixir = Text(row, "GameFontHighlight", "")
	row.elixir:SetPoint("LEFT", 334, 0)
	row.food = row:CreateTexture(nil, "ARTWORK")
	row.food:SetSize(16, 16)
	row.food:SetPoint("LEFT", 416, 0)
	row.other = Text(row, "GameFontHighlight", "")
	row.other:SetPoint("LEFT", 500, 0)
	row.note = Text(row, "GameFontDisableSmall", "")
	row.note:SetPoint("LEFT", 240, 0)
	row:SetScript("OnEnter", function(self)
		local e = self.entry
		if not e then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(classColored(e.class, e.name))
		if e.offline then
			GameTooltip:AddLine("Offline", 0.6, 0.6, 0.6)
		elseif e.far then
			GameTooltip:AddLine("Too far away to read buffs", 0.6, 0.6, 0.6)
		else
			local any = false
			for _, bucket in ipairs({ "flask", "elixir", "food", "other" }) do
				for _, b in ipairs(e[bucket]) do
					any = true
					GameTooltip:AddDoubleLine(b.name, fmtTime(b.remaining), 1, 1, 1, 0.7, 0.7, 0.7)
				end
			end
			if not any then
				GameTooltip:AddLine("No consumable buffs", 1, 0.4, 0.4)
			end
		end
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	return row
end

function UI.BuildCheckPage(page)
	C.page = page
	C.meBtn = Button(page, "Me", 80, 22)
	C.meBtn:SetPoint("TOPLEFT", 0, -2)
	C.meBtn:SetScript("OnClick", function()
		C.view = "me"
		UI.Refresh()
	end)
	C.raidBtn = Button(page, "Raid", 80, 22)
	C.raidBtn:SetPoint("LEFT", C.meBtn, "RIGHT", 4, 0)
	C.raidBtn:SetScript("OnClick", function()
		C.view = "raid"
		UI.Refresh()
	end)

	-- what to check against (Me view): any raid or activity
	C.raidChoice = {}
	C.forBtn = Button(page, "", 170, 20)
	C.forBtn:SetPoint("TOPRIGHT", -86, -3)
	C.forBtn:SetScript("OnClick", function(self)
		OpenMenu(self, function(_, root)
			root:CreateTitle("Check buffs for")
			for _, raid in ipairs(ns.ActiveContexts()) do
				root:CreateRadio(raid.name, function()
					return UI.ActiveRaid() == raid.key
				end, function()
					UI.SetActiveRaid(raid.key)
				end)
			end
			local _, inside = ns.CheckRaidKey()
			if inside then
				root:CreateTitle("|cff888888(where you are is used automatically)|r")
			end
		end)
	end)
	C.forLabel = Text(page, "GameFontNormalSmall", "Check for:")
	C.forLabel:SetPoint("RIGHT", C.forBtn, "LEFT", -6, 0)
	local refresh = Button(page, "Refresh", 80, 20)
	refresh:SetPoint("TOPRIGHT", 0, -3)
	refresh:SetScript("OnClick", function()
		ns.ScanBags()
		ns.ResetConsumableIndex()
		UI.Refresh()
	end)

	C.status = Text(page, "GameFontHighlightSmall", "")
	C.filter = FilterBar(page, "check", true)
	C.filter:SetPoint("TOPRIGHT", 0, -25)
	C.status:SetPoint("TOPLEFT", 2, -30)
	C.status:SetPoint("RIGHT", C.filter, "LEFT", -6, 0)
	C.status:SetWordWrap(false)

	C.meList = CreateList(page)
	C.meList:SetPoint("TOPLEFT", 0, -48)
	C.meList:SetPoint("BOTTOMRIGHT", 0, 30)
	C.meList.onScroll = function()
		UI.LayoutUseButtons()
	end
	C.raidList = CreateList(page)
	C.raidList:SetPoint("TOPLEFT", 0, -48)
	C.raidList:SetPoint("BOTTOMRIGHT", 0, 30)

	C.report = Button(page, "Report to group", 130, 22)
	C.report:SetPoint("BOTTOMRIGHT", 0, 2)
	C.report:SetScript("OnClick", function()
		ns.SendGroupReport(ns.GroupReportText(ns.BuildGroupCheck()))
	end)
	C.report:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Report to group", 1, 1, 1)
		GameTooltip:AddLine("Posts who has no flask or food buff to raid/party chat.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	C.report:SetScript("OnLeave", GameTooltip_Hide)
	C.footer = Text(page, "GameFontDisableSmall", "")
	C.footer:SetPoint("BOTTOMLEFT", 2, 8)
	C.footer:SetPoint("RIGHT", C.report, "LEFT", -10, 0)
end

local checkRaidKey = function()
	return ns.CheckRaidKey()
end

function UI.RefreshCheck()
	local isMe = C.view == "me"
	-- the selected view is highlighted, like the main tabs (not greyed out)
	markButton(C.meBtn, isMe)
	markButton(C.raidBtn, not isMe)
	C.meList:SetShown(isMe)
	C.raidList:SetShown(not isMe)
	C.report:SetShown(not isMe)
	C.forLabel:SetShown(isMe)
	local raidKey, inRaid = checkRaidKey()
	C.forBtn:SetShown(isMe)
	C.forBtn:SetText(ns.RaidByKey(raidKey).name .. "  v")

	local readable, why = ns.AurasReadable()
	if not readable then
		C.status:SetText(why == "combat" and "|cffff9900In combat - buffs can't be read until combat ends.|r"
			or "|cffff9900Buffs are hidden by the game right now.|r")
		UI.HideUseButtons()
		return
	end

	if isMe then
		local specKey = UI.GetViewSpec()
		local raid = ns.RaidByKey(raidKey)
		local entries = ns.BuildSelfCheck(specKey, raidKey)
		local active, missing = 0, 0
		local list = C.meList
		list:Begin()
		C.meRows = {}
		C.filter.cats:Show()
		C.filter.updateCats()
		local all = entries
		entries = {}
		for _, e in ipairs(all) do
			local d = e.used[1]
			local names = e.label
			for _, x in ipairs(e.used) do
				names = names .. " " .. (x.displayName or x.name or "")
			end
			if UI.FilterMatch("check", names, d and d.cat) then
				entries[#entries + 1] = e
			end
		end
		for _, e in ipairs(entries) do
			local row = list:Acquire("me", CreateMeRow, 26)
			row.entry = e
			C.meRows[#C.meRows + 1] = row
			row.status:SetTexture(STATUS_TEX[e.status])
			local shown = (e.active and e.active.def) or e.use or e.used[1]
			row.icon:SetTexture(ns.ItemIcon(shown))
			local label = e.label
			if #e.used > 1 then
				label = label .. string.format(" |cff888888+%d|r", #e.used - 1)
			end
			row.name:SetText(label)
			FitItemHover(row)
			if e.status == "active" then
				active = active + 1
				local who = e.active.def.displayName
				row.state:SetText("|cff55ff55Active|r  " .. (who ~= e.label and (who .. "  ") or "") .. "|cffaaaaaa" .. fmtTime(e.active.remaining) .. "|r")
			elseif e.status == "expiring" then
				active = active + 1
				row.state:SetText("|cffffcc44Expires in " .. fmtTime(e.active.remaining) .. "|r" ..
					(e.use and string.format("  |cffaaaaaa(%d in bags)|r", e.useCount) or ""))
			elseif e.status == "missing" then
				missing = missing + 1
				if e.useIsAlt then
					row.state:SetText(string.format("|cffffcc44Missing|r - use |cffffffff%s|r instead (%d in bags)", e.use.displayName, e.useCount))
				else
					row.state:SetText(string.format("|cffffcc44Missing|r - %d in bags", e.useCount))
				end
			else
				missing = missing + 1
				row.state:SetText("|cffff5555Missing - none in your bags|r")
			end
		end
		if #entries == 0 then
			local row = list:Acquire("empty", function(parent)
				local r = CreateFrame("Frame", nil, parent)
				r.text = Text(r, "GameFontDisableSmall", "")
				r.text:SetPoint("LEFT", 10, 0)
				return r
			end, 22)
			row.text:SetText(UI.FilterActive("check") and #all > 0 and "Nothing matches the search or category filter."
				or "No buffs planned for this raid. Tick flasks, elixirs or food on the Prepare tab.")
		end
		list:Finish()
		C.status:SetText(string.format("%s  |  %s%s: |cffffffff%d|r of |cffffffff%d|r buffs up%s",
			ns.SpecLabel(specKey), raid.name, inRaid and " (you're here)" or "", active, #entries,
			missing > 0 and string.format(", |cffffcc44%d missing|r", missing) or "  |cff55ff55- all set!|r"))
		C.footer:SetText("Use buttons work out of combat. Weapon buffs go on the hand that needs them (main hand first). Potions are on the Readiness tab.")
		UI.LayoutUseButtons()
	else
		UI.HideUseButtons()
		local group = ns.BuildGroupCheck()
		local list = C.raidList
		list:Begin()
		list:Acquire("rcheader", CreateRaidCheckHeader, 20)
		local flasked, fed, counted = 0, 0, 0
		-- raid view: search by player name (categories don't apply)
		C.filter.cats:Hide()
		local members = {}
		for _, e in ipairs(group) do
			if UI.FilterMatch("check", e.name) then
				members[#members + 1] = e
			end
		end
		group = members
		for _, e in ipairs(group) do
			local row = list:Acquire("rcrow", CreateRaidCheckRow, ROW_H)
			row.entry = e
			row.name:SetText(classColored(e.class, e.name))
			local readableUnit = not e.offline and not e.far
			row.flask:SetShown(readableUnit)
			row.food:SetShown(readableUnit)
			row.elixir:SetShown(readableUnit)
			row.other:SetShown(readableUnit)
			row.note:SetShown(not readableUnit)
			if readableUnit then
				counted = counted + 1
				row.flask:SetTexture(#e.flask > 0 and TEX.ready or TEX.notReady)
				row.food:SetTexture(#e.food > 0 and TEX.ready or TEX.notReady)
				row.elixir:SetText(#e.elixir > 0 and ("|cff55ff55" .. #e.elixir .. "|r") or "|cffff55550|r")
				row.other:SetText(#e.other > 0 and tostring(#e.other) or "|cff888888-|r")
				if #e.flask > 0 then
					flasked = flasked + 1
				end
				if #e.food > 0 then
					fed = fed + 1
				end
			else
				row.note:SetText(e.offline and "offline" or "out of range")
			end
		end
		list:Finish()
		C.status:SetText(string.format("%d players  |  flask: |cffffffff%d/%d|r   food: |cffffffff%d/%d|r", #group, flasked, counted, fed, counted))
		C.footer:SetText("Hover a player for their buffs and time left. Only players near you can be checked.")
	end
end

function UI.OnBuffsChanged(unit)
	if F and F:IsShown() and ns.db.lastTab == 3 then
		if C.view == "me" and unit and unit ~= "player" and unit ~= nil then
			return
		end
		ns.RequestRefresh()
	end
end

function UI.OnCombatStart()
	-- PLAYER_REGEN_DISABLED fires just before lockdown: last chance to hide secure buttons
	for _, b in ipairs(useButtons) do
		b:Hide()
	end
	if ns.Tracker and ns.Tracker.OnCombatStart then
		ns.Tracker.OnCombatStart()
	end
	if F and F:IsShown() and ns.db.lastTab == 3 then
		C.status:SetText("|cffff9900In combat - buffs can't be read until combat ends.|r")
	end
end

function UI.OnCombatEnd()
	ns.RequestRefresh()
end

-------------------------------------------------------------------------------------------
-- Import / Export page
-------------------------------------------------------------------------------------------
local I = {}

function UI.BuildImportPage(page)
	local help = Text(page, "GameFontHighlightSmall",
		"One item per line. Quantities are optional and become a fixed amount per raid. Lines in [brackets] or starting with # set the category (created if new).\n" ..
		"|cffaaaaaaExamples:|r  12x Major Mana Potion   |   Flask of the Titans, 2   |   Elixir of the Mongoose x6   |   item:13457 5   |   shift-clicked [item links]   |   [My Raid Stuff]")
	help:SetPoint("TOPLEFT", 4, -2)
	help:SetPoint("TOPRIGHT", -4, -2)
	help:SetJustifyH("LEFT")
	help:SetSpacing(2)

	local box = Panel(page)
	box:SetPoint("TOPLEFT", help, "BOTTOMLEFT", -4, -6)
	box:SetPoint("BOTTOMRIGHT", 0, 64)
	local sf = CreateFrame("ScrollFrame", nil, box)
	sf:SetPoint("TOPLEFT", 8, -8)
	sf:SetPoint("BOTTOMRIGHT", -8, 8)
	local eb = CreateFrame("EditBox", nil, sf)
	eb:SetMultiLine(true)
	eb:SetAutoFocus(false)
	eb:SetFontObject(ChatFontNormal)
	eb:SetWidth(700)
	eb:SetScript("OnEscapePressed", eb.ClearFocus)
	eb:SetScript("OnCursorChanged", function(self, _, y, _, h)
		local top = sf:GetVerticalScroll()
		local height = sf:GetHeight()
		y = -y
		if y < top then
			sf:SetVerticalScroll(y)
		elseif y + h > top + height then
			sf:SetVerticalScroll(y + h - height)
		end
	end)
	sf:SetScrollChild(eb)
	sf:SetScript("OnSizeChanged", function(_, w)
		eb:SetWidth(w)
	end)
	sf:EnableMouseWheel(true)
	sf:SetScript("OnMouseWheel", function(self, delta)
		local maxScroll = math.max(0, eb:GetHeight() - self:GetHeight())
		self:SetVerticalScroll(math.max(0, math.min(maxScroll, self:GetVerticalScroll() - delta * 30)))
	end)
	box:EnableMouse(true)
	box:SetScript("OnMouseDown", function()
		eb:SetFocus()
	end)
	I.edit = eb

	-- typing [item links] into the box via shift-click
	if ChatFrameUtil and ChatFrameUtil.InsertLink then
		hooksecurefunc(ChatFrameUtil, "InsertLink", function(link)
			if eb:HasFocus() and link then
				eb:Insert(link)
			end
		end)
	elseif ChatEdit_InsertLink then
		hooksecurefunc("ChatEdit_InsertLink", function(link)
			if eb:HasFocus() and link then
				eb:Insert(link)
			end
		end)
	end

	local import = Button(page, "Import into spec", 130, 24)
	import:SetPoint("BOTTOMLEFT", 0, 4)
	import:SetScript("OnClick", function()
		local specKey = UI.GetViewSpec()
		local stats = ns.ImportText(specKey, eb:GetText(), I.replace:GetChecked())
		ns.Print("Imported into %s: %d added, %d updated, %d new categories%s%s.", ns.SpecLabel(specKey),
			stats.added, stats.updated, stats.categories,
			(stats.overrides or 0) > 0 and string.format(", %d raid/activity changes", stats.overrides) or "",
			stats.unresolved > 0 and string.format(", |cffff9900%d without item ID|r (shown with ?)", stats.unresolved) or "")
		UI.SelectTab(1)
	end)
	local replace = Check(page, "Replace current list", nil, "Clear this spec's list before importing. Otherwise items are merged.")
	replace:SetPoint("LEFT", import, "RIGHT", 8, 0)
	I.replace = replace

	local clear = Button(page, "Clear", 60, 24)
	clear:SetPoint("BOTTOMRIGHT", 0, 4)
	clear:SetScript("OnClick", function()
		eb:SetText("")
	end)
	local exportShop = Button(page, "Export shopping list", 150, 24)
	exportShop:SetScript("OnClick", function()
		eb:SetText(ns.ExportText(UI.GetViewSpec(), true))
		eb:HighlightText()
		eb:SetFocus()
	end)
	local export = Button(page, "Export plan", 100, 24)
	export:SetPoint("BOTTOMLEFT", 0, 34)
	exportShop:SetPoint("LEFT", export, "RIGHT", 4, 0)
	export:SetScript("OnClick", function()
		eb:SetText(ns.ExportText(UI.GetViewSpec(), false))
		eb:HighlightText()
		eb:SetFocus()
	end)
	local exportCSV = Button(page, "Export setup (CSV)", 140, 24)
	exportCSV:SetPoint("LEFT", exportShop, "RIGHT", 4, 0)
	exportCSV:SetScript("OnClick", function()
		eb:SetText(ns.ExportCSV(UI.GetViewSpec()))
		eb:HighlightText()
		eb:SetFocus()
	end)
	exportCSV:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Export setup (CSV)", 1, 1, 1)
		GameTooltip:AddLine("Your whole list for this spec: categories, order, ticks, amounts and per-raid changes. Copy it (Ctrl+C) and share it; pasting it back here and clicking Import restores it.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	exportCSV:SetScript("OnLeave", GameTooltip_Hide)
end

-------------------------------------------------------------------------------------------
-- Settings page
-------------------------------------------------------------------------------------------
local S = {}

-- Settings: a sidebar of sections on the left, the chosen section on the right.
UI.SETTINGS_SECTIONS = {
	{ key = "general", name = "General", icon = "Interface\\Icons\\INV_Misc_Book_09",
		desc = "What you play, what you prepare for, and which profile you use." },
	{ key = "planning", name = "Planning", icon = "Interface\\Icons\\INV_Potion_54",
		desc = "How amounts are worked out, what counts as yours, and what's listed." },
	{ key = "look", name = "Look & feel", icon = "Interface\\Icons\\INV_Misc_Gear_01",
		desc = "Size, font and style of the window, the buff tracker and the minimap button." },
	{ key = "alerts", name = "Notifications", icon = "Interface\\Icons\\Spell_Holy_SurgeOfLight",
		desc = "What ConsumePrep tells you, and when." },
	{ key = "database", name = "Item database", icon = "Interface\\Icons\\INV_Misc_Book_11",
		desc = "Every consumable ConsumePrep knows, and how to find new ones." },
	{ key = "import", name = "Import / Export", icon = "Interface\\Icons\\INV_Letter_15",
		desc = "Paste items in, or copy your list, shopping list or whole setup out to share." },
	{ key = "help", name = "Help & feedback", icon = "Interface\\Icons\\INV_Misc_QuestionMark",
		desc = "Tutorial, guide, chat commands, and how to report a bug or suggest an idea." },
	{ key = "about", name = "About", icon = "Interface\\AddOns\\ConsumePrep\\media\\icon",
		desc = "Version, links and which helper addons were found." },
}

-- A scrolling body for one section, with a simple top-to-bottom layout.
local function SettingsBody(area)
	local sf = CreateFrame("ScrollFrame", nil, area)
	sf:SetPoint("TOPLEFT")
	sf:SetPoint("BOTTOMRIGHT", -18, 0)
	local body = CreateFrame("Frame", nil, sf)
	body:SetSize(500, 400)
	sf:SetScrollChild(body)
	local bar = Slider(area, 100, 0, 0, 1, function(v)
		sf:SetVerticalScroll(v)
	end, true)
	bar:SetPoint("TOPRIGHT", 0, -2)
	bar:SetPoint("BOTTOMRIGHT", 0, 2)
	sf:EnableMouseWheel(true)
	sf:SetScript("OnMouseWheel", function(_, delta)
		bar:SetValue(bar:GetValue() - delta * 40)
	end)
	local L = { body = body, y = -2, extra = 0 }
	function L.line(h)
		local cur = L.y
		L.y = L.y - (h or 28)
		return cur
	end
	function L.update()
		local h = -L.y + (L.extra or 0) + 16
		body:SetHeight(h)
		local max = math.max(0, h - (sf:GetHeight() or 0))
		bar:SetMinMaxValues(0, max)
		bar:SetShown(max > 0)
		if bar:GetValue() > max then
			bar:SetValue(max)
		end
	end
	sf:SetScript("OnSizeChanged", function(_, w)
		body:SetWidth(w)
		L.update()
	end)
	-- a gold heading with a thin line running to the right edge
	function L.heading(text)
		if L.y < -10 then
			L.line(12)
		end
		local cur = L.line(26)
		local t = Text(body, "GameFontNormal", text)
		t:SetPoint("TOPLEFT", 2, cur - 4)
		local rule = body:CreateTexture(nil, "ARTWORK")
		rule:SetColorTexture(1, 0.82, 0, 0.18)
		rule:SetHeight(1)
		rule:SetPoint("LEFT", t, "RIGHT", 8, 0)
		rule:SetPoint("RIGHT", body, "RIGHT", -4, 0)
		return t
	end
	-- a grey note; long text wraps and takes as many lines as it needs
	function L.note(text, h)
		local cur = L.y
		local t = Text(body, "GameFontDisableSmall", text)
		t:SetPoint("TOPLEFT", 6, cur - 1)
		t:SetPoint("RIGHT", body, "RIGHT", -6, 0)
		t:SetJustifyH("LEFT")
		t:SetWordWrap(true)
		local width = (body:GetWidth() or 0) - 12
		local lineH = (t.GetLineHeight and t:GetLineHeight()) or 12
		local lines
		if width > 100 then
			t:SetWidth(width)
			lines = math.max(1, math.floor(((t:GetStringHeight() or lineH) / math.max(1, lineH)) + 0.5))
		else
			-- not laid out yet: estimate from the text length (about 6 px a character)
			lines = math.max(1, math.ceil(((text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):len() * 6) / 560))
		end
		L.line(math.max(h or 18, lines * (lineH + 2) + 4))
		return t
	end
	function L.check(label, getter, setter, tip, indent)
		local cur = L.line(26)
		local c = Check(body, label, function(on)
			setter(on)
		end, tip)
		c:SetPoint("TOPLEFT", 4 + (indent or 0), cur)
		S.updaters[#S.updaters + 1] = function()
			c:SetChecked(getter() and true or false)
		end
		return c, cur
	end
	S.layouts[#S.layouts + 1] = L
	return L
end

local function nameOf(list, key)
	for _, f in ipairs(list) do
		if f.key == key then
			return f.name
		end
	end
	return list[1].name
end

function UI.BuildSettingsPage(outer)
	S.updaters, S.layouts, S.sections, S.nav = {}, {}, {}, {}
	UI.settingsSections = S.sections
	local st = function()
		return ns.db.settings
	end
	local function setting(field, after)
		return function()
			return st()[field]
		end, function(on)
			st()[field] = on
			if after then
				after(on)
			else
				ns.RequestRefresh()
			end
		end
	end

	-- sidebar
	local nav = Panel(outer)
	nav:SetPoint("TOPLEFT", 0, 0)
	nav:SetPoint("BOTTOMLEFT", 0, 0)
	nav:SetWidth(156)
	nav:SetBackdropColor(0.03, 0.03, 0.04, 0.85)
	nav:SetBackdropBorderColor(0.3, 0.3, 0.33, 1)
	for i, sec in ipairs(UI.SETTINGS_SECTIONS) do
		local b = CreateFrame("Button", nil, nav)
		b:SetHeight(30)
		b:SetPoint("TOPLEFT", 4, -6 - (i - 1) * 32)
		b:SetPoint("RIGHT", nav, "RIGHT", -4, 0)
		b.bg = b:CreateTexture(nil, "BACKGROUND")
		b.bg:SetAllPoints()
		b.bg:SetColorTexture(1, 0.82, 0, 0.12)
		b.bg:Hide()
		b.bar = b:CreateTexture(nil, "ARTWORK")
		b.bar:SetColorTexture(1, 0.82, 0, 1)
		b.bar:SetWidth(3)
		b.bar:SetPoint("TOPLEFT")
		b.bar:SetPoint("BOTTOMLEFT")
		b.bar:Hide()
		local hl = b:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetColorTexture(1, 1, 1, 0.06)
		b.icon = b:CreateTexture(nil, "ARTWORK")
		b.icon:SetSize(20, 20)
		b.icon:SetPoint("LEFT", 10, 0)
		b.icon:SetTexture(sec.icon)
		if sec.icon:find("Icons") then
			b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		end
		b.label = Text(b, "GameFontHighlight", sec.name)
		b.label:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
		b.label:SetPoint("RIGHT", b, "RIGHT", -4, 0)
		b.label:SetWordWrap(false)
		b:SetScript("OnClick", function()
			UI.SelectSettingsSection(sec.key)
		end)
		S.nav[sec.key] = b
	end
	local navVersion = Text(nav, "GameFontDisableSmall", "")
	navVersion:SetPoint("BOTTOMLEFT", 12, 10)
	navVersion:SetPoint("RIGHT", nav, "RIGHT", -8, 0)
	navVersion:SetWordWrap(false)
	S.updaters[#S.updaters + 1] = function()
		local v = ns.AddonVersion()
		navVersion:SetText(ns.VersionKey(v) and ("Version " .. ns.VersionKey(v)) or "Development copy")
	end

	-- one frame per section: title, description, a gold rule, then the body
	local function section(key)
		local sec
		for _, s2 in ipairs(UI.SETTINGS_SECTIONS) do
			if s2.key == key then
				sec = s2
			end
		end
		local f = CreateFrame("Frame", nil, outer)
		f:SetPoint("TOPLEFT", nav, "TOPRIGHT", 14, 0)
		f:SetPoint("BOTTOMRIGHT", outer, "BOTTOMRIGHT", 0, 0)
		f:Hide()
		local title = Text(f, "GameFontNormalLarge", sec.name)
		title:SetPoint("TOPLEFT", 0, -2)
		local desc = Text(f, "GameFontDisableSmall", sec.desc)
		desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
		desc:SetPoint("RIGHT", f, "RIGHT", -4, 0)
		desc:SetJustifyH("LEFT")
		local rule = f:CreateTexture(nil, "ARTWORK")
		rule:SetColorTexture(1, 0.82, 0, 0.35)
		rule:SetHeight(1)
		rule:SetPoint("TOPLEFT", 0, -44)
		rule:SetPoint("TOPRIGHT", 0, -44)
		f.area = CreateFrame("Frame", nil, f)
		f.area:SetPoint("TOPLEFT", 0, -52)
		f.area:SetPoint("BOTTOMRIGHT")
		S.sections[key] = f
		return f
	end

	---------------------------------------------------------------- General
	do
		local L = SettingsBody(section("general").area)
		L.heading("What I play")
		local cur = L.line(30)
		local presets = {}
		for _, p in ipairs(ns.ACTIVITY_PRESETS) do
			presets[#presets + 1] = p
		end
		presets[#presets + 1] = { key = "CUSTOM", label = "Custom", desc = "Tick what you do below" }
		for i, p in ipairs(presets) do
			local b = Button(L.body, p.label, 100, 22)
			b:SetPoint("TOPLEFT", 4 + (i - 1) * 104, cur)
			b:SetScript("OnClick", function()
				if p.key ~= "CUSTOM" then
					ns.ApplyPreset(p.key)
				end
				UI.Refresh()
				UI.RefreshSettings()
				ns.Tracker.Update()
			end)
			b:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:AddLine(p.label)
				GameTooltip:AddLine(p.desc, 1, 1, 1, true)
				GameTooltip:Show()
			end)
			b:SetScript("OnLeave", GameTooltip_Hide)
			S.updaters[#S.updaters + 1] = function()
				if ns.CurrentPreset() == p.key then
					b:LockHighlight()
				else
					b:UnlockHighlight()
				end
			end
		end
		L.note("A quick way to set the activities below, the same as the first-time setup.")

		L.heading("I prepare for")
		for _, g in ipairs(ns.ACTIVITY_GROUPS) do
			local c
			c = L.check(g.label, function()
				return ns.GroupEnabled(g.key)
			end, function(on)
				if not ns.SetGroupEnabled(g.key, on) then
					c:SetChecked(true)
					ns.Print("Keep at least one activity switched on.")
				end
				UI.Refresh()
				UI.RefreshSettings()
				ns.Tracker.Update()
			end, "Switch off what you never do. It's hidden from the list menu, the Readiness tab, Check and the tracker; your lists for it are kept.")
		end

		L.heading("Profile")
		cur = L.line(30)
		local prof = Button(L.body, "", 190, 22)
		prof:SetPoint("TOPLEFT", 4, cur)
		prof:SetScript("OnClick", function(self)
			UI.OpenProfileMenu(self)
		end)
		S.updaters[#S.updaters + 1] = function()
			prof:SetText(ns.CurrentProfile() .. "  v")
		end
		local reset = Button(L.body, "Reset...", 100, 22)
		reset:SetPoint("LEFT", prof, "RIGHT", 8, 0)
		reset:SetScript("OnClick", function(self)
			UI.OpenResetMenu(self)
		end)
		L.note("A profile holds your lists for every spec, raid changes, categories, custom items and planning settings.", 16)
		L.note("Each character remembers its profile. Bag, bank and alt counts are shared by all profiles.", 16)
	end

	---------------------------------------------------------------- Planning
	do
		local L = SettingsBody(section("planning").area)
		L.heading("Amounts")
		local cur = L.line(26)
		local l = Text(L.body, "GameFontHighlight", "Safety buffer")
		l:SetPoint("TOPLEFT", 6, cur - 4)
		local val = Text(L.body, "GameFontNormal", "")
		val:SetPoint("LEFT", l, "RIGHT", 8, 0)
		local s = Slider(L.body, 220, 0, 100, 5, function(v)
			st().buffer = v
			val:SetText(string.format("%d%%", v))
			ns.RequestRefresh()
		end)
		s:SetPoint("TOPLEFT", 190, cur - 2)
		S.updaters[#S.updaters + 1] = function()
			s:SetValueSilent(st().buffer)
			val:SetText(string.format("%d%%", st().buffer))
		end
		L.note("Extra on top of every computed amount, in case a fight runs long.")

		L.heading("What counts as mine")
		L.check("Subtract what I already own from the shopping list", setting("subtractOwned"))
		L.check("Count my bank", setting("countBank"), "Bank contents are remembered after you open your bank once.")
		L.check("Count items on my alts (Syndicator / Baganator)", setting("countAlts"), "Uses Syndicator's data for your other characters (bags, bank, mail).")

		L.heading("What's listed")
		L.check("Hide items that need a profession I don't have", setting("hideProfItems"), "e.g. grenades and sapper charges need Engineering, Heavy Runecloth Bandage needs First Aid.")
		L.check("Hide items above my level", setting("hideHighLevel"), "While leveling, items you can't use yet are hidden, and the leveling rows show the best version for your level.")

		L.heading("Item data")
		L.check("Read buff duration and charges from item tooltips", setting("learnTooltips"), "Keeps durations correct even if Forever changes them. Your own overrides still win.")
		cur = L.line(28)
		local relearn = Button(L.body, "Re-read tooltips", 130, 22)
		relearn:SetPoint("TOPLEFT", 30, cur)
		relearn:SetScript("OnClick", function()
			wipe(ns.db.learned.dur)
			wipe(ns.db.learned.auraDur)
			wipe(ns.db.learned.charges)
			ReloadUI()
		end)
		local rh = Text(L.body, "GameFontDisableSmall", "Forget what was read and start over (reloads the UI).")
		rh:SetPoint("LEFT", relearn, "RIGHT", 8, 0)
		rh:SetPoint("RIGHT", L.body, "RIGHT", -6, 0)
		rh:SetJustifyH("LEFT")

		L.heading("Auctionator")
		cur = L.line(30)
		local nl = Text(L.body, "GameFontHighlight", "List name")
		nl:SetPoint("TOPLEFT", 6, cur - 5)
		local eb = EditBox(L.body, 220)
		eb:SetPoint("TOPLEFT", 110, cur)
		eb:SetScript("OnTextChanged", function(self, user)
			if user then
				st().listName = self:GetText()
			end
		end)
		S.updaters[#S.updaters + 1] = function()
			if not eb:HasFocus() then
				eb:SetText(st().listName or "")
			end
		end
		L.note("Put %s in the name for one list per spec, e.g. \"Prep %s\" gives \"Prep Warrior - Fury\".")
	end

	---------------------------------------------------------------- Look & feel
	do
		local L = SettingsBody(section("look").area)
		L.heading("Window")
		local cur = L.line(30)
		local fl = Text(L.body, "GameFontHighlight", "Size")
		fl:SetPoint("TOPLEFT", 6, cur - 5)
		local fMinus = IconButton(L.body, TEX.minus, 16, "Smaller")
		fMinus:SetPoint("TOPLEFT", 110, cur - 3)
		local fVal = Text(L.body, "GameFontNormal", "")
		fVal:SetPoint("LEFT", fMinus, "RIGHT", 4, 0)
		fVal:SetWidth(48)
		fVal:SetJustifyH("CENTER")
		local fPlus = IconButton(L.body, TEX.plus, 16, "Larger")
		fPlus:SetPoint("LEFT", fVal, "RIGHT", 4, 0)
		local sh = Text(L.body, "GameFontDisableSmall", "Text and layout grow together, so nothing spills over.")
		sh:SetPoint("LEFT", fPlus, "RIGHT", 10, 0)
		sh:SetPoint("RIGHT", L.body, "RIGHT", -6, 0)
		sh:SetJustifyH("LEFT")
		local function showScale()
			fVal:SetText(string.format("%d%%", UI.Scale() * 100 + 0.5))
		end
		fMinus:SetScript("OnClick", function()
			UI.SetScale(UI.Scale() - 0.1)
			showScale()
		end)
		fPlus:SetScript("OnClick", function()
			UI.SetScale(UI.Scale() + 0.1)
			showScale()
		end)

		local function menuRow(label, list, field, apply)
			local c2 = L.line(30)
			local t = Text(L.body, "GameFontHighlight", label)
			t:SetPoint("TOPLEFT", 6, c2 - 5)
			local b = Button(L.body, "", 210, 22)
			b:SetPoint("TOPLEFT", 110, c2)
			b:SetScript("OnClick", function(self)
				OpenMenu(self, function(_, root)
					for _, f in ipairs(list()) do
						root:CreateRadio(f.name, function()
							return (st()[field] or "default") == f.key
						end, function()
							apply(f.key)
							UI.RefreshSettings()
						end)
					end
				end)
			end)
			S.updaters[#S.updaters + 1] = function()
				b:SetText(nameOf(list(), st()[field] or "default") .. "  v")
			end
			return b
		end
		menuRow("Font", UI.FontList, "fontFace", UI.SetFontFace)
		menuRow("Style", function()
			return UI.FONT_STYLES
		end, "fontStyle", UI.SetFontStyle)
		L.note("Fonts from LibSharedMedia appear here too when another addon provides them.")

		L.heading("Preview")
		cur = L.line(78)
		local pv = Panel(L.body)
		pv:SetPoint("TOPLEFT", 4, cur)
		pv:SetPoint("RIGHT", L.body, "RIGHT", -6, 0)
		pv:SetHeight(72)
		pv:SetBackdropColor(0, 0, 0, 0.35)
		local function sample(font, icon, text, y)
			local ic = pv:CreateTexture(nil, "ARTWORK")
			ic:SetSize(18, 18)
			ic:SetPoint("TOPLEFT", 10, y)
			ic:SetTexture(icon)
			local t = Text(pv, font, text)
			t:SetPoint("LEFT", ic, "RIGHT", 8, 0)
		end
		sample("GameFontNormal", "Interface\\Icons\\INV_Potion_62", "Flask of the Titans   |cff55ff552 / 2|r", -8)
		sample("GameFontHighlight", "Interface\\Icons\\INV_Potion_32", "Elixir of the Mongoose   |cffffaa331 / 6|r", -30)
		local small = Text(pv, "GameFontHighlightSmall", "|cffaaaaaaSmall text: 4 in bags, 2 in the bank, 30 min left|r")
		small:SetPoint("TOPLEFT", 36, -54)

		L.heading("On screen")
		local _, ty = L.check("Show buff tracker on screen", setting("showTracker", ns.UpdateWidgets), "A small bar showing Flask 1/1, Elixirs 2/2, Food... Hover for what's missing, click to open the quick check, drag to move.")
		do -- when it shows
			local c2 = L.line(28)
			local t = Text(L.body, "GameFontHighlightSmall", "Show it")
			t:SetPoint("TOPLEFT", 30, c2 - 6)
			local modes = {
				{ key = "always", name = "Always" },
				{ key = "instance", name = "In instances and groups" },
				{ key = "missing", name = "Only when something is missing" },
			}
			local b = Button(L.body, "", 230, 22)
			b:SetPoint("TOPLEFT", 90, c2)
			b:SetScript("OnClick", function(self)
				OpenMenu(self, function(_, root)
					for _, m in ipairs(modes) do
						root:CreateRadio(m.name, function()
							return (st().trackerShow or "always") == m.key
						end, function()
							st().trackerShow = m.key
							ns.UpdateWidgets()
							UI.RefreshSettings()
						end)
					end
				end)
			end)
			S.updaters[#S.updaters + 1] = function()
				local cur = st().trackerShow or "always"
				for _, m in ipairs(modes) do
					if m.key == cur then
						b:SetText(m.name .. "  v")
					end
				end
			end
		end
		L.check("Hide it in combat", setting("trackerHideCombat", ns.UpdateWidgets), "Buffs can't be read in combat anyway; it comes back when combat ends.", 24)
		L.check("Lock it in place", setting("trackerLocked", ns.UpdateWidgets), "Stop the tracker from being dragged.", 24)
		local resetPos = Button(L.body, "Reset position", 110, 20)
		resetPos:SetPoint("TOPLEFT", 300, ty - 2)
		resetPos:SetScript("OnClick", function()
			ns.Tracker.ResetPosition()
		end)
		L.check("Show minimap button", setting("showMinimap", ns.UpdateWidgets), "Left-click opens ConsumePrep, right-click opens Check. Drag it around the minimap.")
	end

	---------------------------------------------------------------- Notifications
	do
		local L = SettingsBody(section("alerts").area)
		L.heading("In chat")
		L.check("Print readiness when I enter a raid", setting("readyAlert"), "When you enter a raid, a short summary of what you're missing is printed in chat.")
		L.heading("Pop-ups")
		L.check("Tell me when I level into new consumables", setting("levelNotify"), "After a level up, a note lists what's new for you (e.g. Greater Healing Potion at 21). Dismiss it once seen.")
		L.check("Show what's new after an update", function()
			return st().whatsNewPopup ~= false
		end, function(on)
			st().whatsNewPopup = on
		end, "A short list of new features the first time you log in after ConsumePrep updates.")
		L.check("Show the tutorial next time I open ConsumePrep", function()
			return not ns.db.tutorialDone
		end, function(on)
			ns.db.tutorialDone = not on
		end, "A short guided tour of the window.")
	end

	---------------------------------------------------------------- Item database
	do
		local L = SettingsBody(section("database").area)
		L.heading("What's in it")
		local cur = L.line(66)
		local stats = Text(L.body, "GameFontHighlight", "")
		stats:SetPoint("TOPLEFT", 6, cur - 2)
		stats:SetPoint("RIGHT", L.body, "RIGHT", -6, 0)
		stats:SetJustifyH("LEFT")
		stats:SetSpacing(4)
		S.updaters[#S.updaters + 1] = function()
			local shipped, learned = ns.Database.Count()
			local info = ns.ITEMDB_INFO or {}
			stats:SetText(string.format("|cffffffff%d|r consumables came with ConsumePrep%s.\n|cffffffff%d|r more learned on this account (bags, bank, Auction House).",
				shipped, (info.built or "") ~= "" and string.format(" |cff888888(scanned %s, game %s)|r", info.built, info.client or "?") or "", learned))
		end
		cur = L.line(30)
		local browse = Button(L.body, "Open the item browser", 170, 22)
		browse:SetPoint("TOPLEFT", 4, cur)
		browse:SetScript("OnClick", function()
			UI.OpenBrowser()
		end)

		L.heading("At the Auction House")
		cur = L.line(26)
		local tabCheck = Check(L.body, "Show the ConsumePrep tab at the Auction House", function(on)
			ns.db.settings.ahTab = on
			UI.AHTabShow()
		end, "A tab next to Buy and Sell with your shopping list, a Buy button for each item and the scan.")
		tabCheck:SetPoint("TOPLEFT", 4, cur)
		S.updaters[#S.updaters + 1] = function()
			tabCheck:SetChecked(ns.db.settings.ahTab ~= false)
		end
		cur = L.line(30)
		local scan = Button(L.body, "Scan the Auction House", 180, 22)
		scan:SetPoint("TOPLEFT", 4, cur)
		scan:SetScript("OnClick", function()
			UI.StartAHScan()
		end)
		local last = Text(L.body, "GameFontDisableSmall", "")
		last:SetPoint("LEFT", scan, "RIGHT", 10, 0)
		S.updaters[#S.updaters + 1] = function()
			local AH = ns.AHScan
			scan:SetText(AH.scanning and "Scanning..." or "Scan the Auction House")
			if AH.last then
				last:SetText(string.format("Last scan %s: %d listed, %d new.", AH.last.at, AH.last.seen, AH.last.new))
			else
				last:SetText(AH.IsOpen() and "|cff55ff55The Auction House is open.|r" or "Open the Auction House first.")
			end
		end
		L.note("Asks the Auction House for every consumable listed right now and adds the ones ConsumePrep doesn't know. The same button is on the ConsumePrep tab at the Auction House. Anything you or Auctionator search for there is remembered too.")
	end

	---------------------------------------------------------------- Import / Export
	UI.BuildImportPage(section("import").area)

	---------------------------------------------------------------- Help & feedback
	do
		local L = SettingsBody(section("help").area)
		local function buttons(list)
			local cur = L.line(30)
			local prev
			for _, b in ipairs(list) do
				local btn = Button(L.body, b[1], b[2], 22)
				if prev then
					btn:SetPoint("LEFT", prev, "RIGHT", 6, 0)
				else
					btn:SetPoint("TOPLEFT", 4, cur)
				end
				btn:SetScript("OnClick", b[3])
				prev = btn
				if b[4] then
					UI[b[4]] = btn
				end
			end
		end
		L.heading("Getting started")
		buttons({
			{ "Start tutorial", 120, function() UI.StartTutorial() end, "tutorialButton" },
			{ "Setup...", 90, function() UI.OpenSetup() end },
			{ "What's new", 100, function() UI.ShowWhatsNew() end },
		})
		L.note("The tutorial walks through the window; Setup asks what you play.")
		L.heading("Found a problem or have an idea?")
		buttons({
			{ "Report a bug", 120, function() UI.OpenFeedback("bug") end },
			{ "Suggest a feature", 140, function() UI.OpenFeedback("idea") end },
		})
		L.note("Gives you a link to a short GitHub form with your version and spec filled in.")
		L.heading("Guide")
		buttons({
			{ "Open the guide", 130, function()
				UI.ShowLink("ConsumePrep guide", "The full guide with screenshots: every tab, setting and command.", ns.REPO_URL .. "#readme")
			end },
		})
		L.heading("Chat commands")
		local lines = {}
		for _, c in ipairs(ns.SLASH_HELP) do
			lines[#lines + 1] = string.format("|cff66bbff%s|r  |cffaaaaaa%s|r", c[1] == "" and "/cprep" or ("/cprep " .. c[1]), c[2])
		end
		local cur = L.line(#lines * 16 + 6)
		local t = Text(L.body, "GameFontHighlightSmall", table.concat(lines, "\n"))
		t:SetPoint("TOPLEFT", 6, cur - 2)
		t:SetSpacing(3)
	end

	---------------------------------------------------------------- About
	do
		local L = SettingsBody(section("about").area)
		local cur = L.line(70)
		local logo = L.body:CreateTexture(nil, "ARTWORK")
		logo:SetSize(56, 56)
		logo:SetPoint("TOPLEFT", 4, cur - 4)
		logo:SetTexture("Interface\\AddOns\\ConsumePrep\\media\\icon")
		local name = Text(L.body, "GameFontNormalLarge", "ConsumePrep")
		name:SetPoint("TOPLEFT", logo, "TOPRIGHT", 12, -4)
		local ver = Text(L.body, "GameFontHighlight", "")
		ver:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
		local tag = Text(L.body, "GameFontDisableSmall", "Plan, buy and check your consumables for raids, dungeons, PvP and leveling.")
		tag:SetPoint("TOPLEFT", ver, "BOTTOMLEFT", 0, -4)
		S.updaters[#S.updaters + 1] = function()
			local v = ns.VersionKey(ns.AddonVersion())
			ver:SetText(v and ("Version " .. v) or "Development copy")
		end
		L.heading("Links")
		cur = L.line(30)
		local gh = Button(L.body, "GitHub", 100, 22)
		gh:SetPoint("TOPLEFT", 4, cur)
		gh:SetScript("OnClick", function()
			UI.ShowLink("ConsumePrep on GitHub", "Source code, the guide, bug reports and ideas.", ns.REPO_URL)
		end)
		local cf = Button(L.body, "CurseForge", 110, 22)
		cf:SetPoint("LEFT", gh, "RIGHT", 6, 0)
		cf:SetScript("OnClick", function()
			UI.ShowLink("ConsumePrep on CurseForge", "Download, updates and comments.", ns.CURSEFORGE_URL)
		end)
		L.note("Made by ragewowforever-glitch. Free and open source (MIT license).")
		L.heading("Integrations")
		cur = L.line(4)
		S.status = Text(L.body, "GameFontHighlightSmall", "")
		S.status:SetPoint("TOPLEFT", 6, cur)
		S.status:SetPoint("RIGHT", L.body, "RIGHT", -6, 0)
		S.status:SetJustifyH("LEFT")
		S.status:SetSpacing(3)
		S.statusLayout = L
	end
end

-- Old saved values were page numbers (4 = Import / Export, 5 = Options).
local function settingsKey(v)
	if v == 4 then
		return "import"
	elseif type(v) ~= "string" then
		return "general"
	end
	return v
end

function UI.SelectSettingsSection(key)
	key = settingsKey(key)
	if not (S.sections and S.sections[key]) then
		key = "general"
	end
	ns.db.lastSettingsTab = key
	for k, f in pairs(S.sections or {}) do
		f:SetShown(k == key)
	end
	for k, b in pairs(S.nav or {}) do
		local on = k == key
		b.bg:SetShown(on)
		b.bar:SetShown(on)
		b.label:SetTextColor(on and 1 or 0.85, on and 0.82 or 0.85, on and 0 or 0.85)
	end
	UI.RefreshSettings()
end

local function afterReset(msg, ...)
	ns.Print(msg, ...)
	ns.UpdateWidgets()
	UI.Refresh()
end

-- Puts the window, tracker and minimap button back where they start, at the default size.
function UI.ApplyDefaultLayout()
	ns.Tracker.ResetPosition()
	ns.MinimapButton.ResetPosition()
	UI.ApplyFontScale()
	UI.ApplyScale()
	if F then
		F:ClearAllPoints()
		F:SetPoint("CENTER")
		F:SetSize(780, 600)
		UI.LayoutUseButtons()
	end
	ns.UpdateWidgets()
end

function UI.OpenProfileMenu(owner)
	local function report(ok, err)
		if not ok and err then
			ns.Print("|cffff5555%s|r", err)
		end
		ns.UpdateWidgets()
		UI.Refresh()
	end
	OpenMenu(owner, function(_, root)
		root:CreateTitle("Use profile")
		for _, name in ipairs(ns.ProfileNames()) do
			root:CreateRadio(name, function()
				return ns.CurrentProfile() == name
			end, function()
				report(ns.SetProfile(name))
				ns.Print("Using profile |cffffffff%s|r.", name)
			end)
		end
		root:CreateDivider()
		root:CreateButton("New profile (defaults)...", function()
			UI.AskText("Name for the new profile", "", function(text)
				if ns.root.profiles[strtrim(text or "")] then
					ns.Print("|cffff5555A profile with that name already exists.|r")
					return
				end
				report(ns.SetProfile(text))
			end)
		end)
		root:CreateButton("Copy current profile...", function()
			UI.AskText("Name for the copy of " .. ns.CurrentProfile(), ns.CurrentProfile() .. " copy", function(text)
				report(ns.CopyProfile(text))
			end)
		end)
		local current = ns.CurrentProfile()
		if current ~= "Default" then
			root:CreateButton("Rename " .. current .. "...", function()
				UI.AskText("New name for " .. current, current, function(text)
					report(ns.RenameProfile(current, text))
				end)
			end)
		end
		local others = {}
		for _, name in ipairs(ns.ProfileNames()) do
			if name ~= current and name ~= "Default" then
				others[#others + 1] = name
			end
		end
		if #others > 0 then
			local del = root:CreateButton("Delete")
			for _, name in ipairs(others) do
				del:CreateButton(name, function()
					UI.Confirm("Delete the profile \"" .. name .. "\"?", function()
						report(ns.DeleteProfile(name))
					end)
				end)
			end
		end
	end)
end

function UI.OpenResetMenu(owner)
	local specKey = UI.GetViewSpec()
	local specName = ns.SpecLabel(specKey)
	OpenMenu(owner, function(_, root)
		root:CreateTitle("Reset (profile: " .. ns.CurrentProfile() .. ")")

		local raids = root:CreateButton("Raid / activity changes")
		for _, raid in ipairs(ns.CONTEXTS) do
			local sub = raids:CreateButton(raid.name)
			sub:CreateButton(specName .. " only", function()
				UI.Confirm(string.format("Remove all %s changes for %s?\nThat raid will follow the General list again.", raid.name, specName), function()
					ns.ResetRaidChanges(raid.key, specKey)
					afterReset("%s now follows General for %s.", raid.name, specName)
				end)
			end)
			sub:CreateButton("All specs", function()
				UI.Confirm(string.format("Remove all %s changes for every spec?", raid.name), function()
					ns.ResetRaidChanges(raid.key)
					afterReset("%s now follows General for every spec.", raid.name)
				end)
			end)
		end

		local cats = root:CreateButton("Category (" .. specName .. ")")
		for _, cat in ipairs(ns.db.categories) do
			cats:CreateButton(cat.name, function()
				UI.Confirm(string.format("Put \"%s\" on the %s list back to the defaults?\nItems you added there are removed from this spec's list.", cat.name, specName), function()
					ns.ResetSpecCategory(specKey, cat.key)
					afterReset("%s reset for %s.", cat.name, specName)
				end)
			end)
		end

		root:CreateButton(specName .. " list (General and raids)", function()
			UI.Confirm("Reset " .. specName .. " to the default list?\nCustom items on this spec and its raid changes are removed.", function()
				ns.ResetSpec(specKey)
				afterReset("Reset %s to defaults.", specName)
			end)
		end)
		root:CreateButton("Categories (names and order)", function()
			UI.Confirm("Restore the default categories?\nCustom categories are removed and their items move to Other.", function()
				ns.ResetCategories()
				afterReset("Categories restored.")
			end)
		end)
		root:CreateDivider()
		root:CreateButton("Profile \"" .. ns.CurrentProfile() .. "\"", function()
			UI.Confirm("Reset the profile \"" .. ns.CurrentProfile() .. "\" to defaults?\nAll its lists, raid changes, categories, custom items and settings are lost, and the window, tracker and minimap button go back to their default size and place. Other profiles are kept.", function()
				ns.ResetProfile()
				UI.ApplyDefaultLayout()
				UI.SelectTab(1)
				afterReset("Profile %s reset to defaults.", ns.CurrentProfile())
			end)
		end)
		root:CreateButton("|cffff5555Everything (all profiles)|r", function()
			UI.Confirm("Reset ConsumePrep completely?\nEvery profile, list, custom item, category and setting is lost.\nBag/bank counts are kept.", function()
				ns.ResetAll()
				UI.ApplyDefaultLayout()
				ns.Print("Reset to default.")
				UI.SelectTab(1)
			end)
		end)
	end)
end

function UI.RefreshSettings()
	for _, fn in ipairs(S.updaters) do
		fn()
	end
	local function yes(v)
		return v and "|cff55ff55found|r" or "|cffff5555not loaded|r"
	end
	local syn = Syndicator and Syndicator.API and true
	S.status:SetText(
		"Integrations\n" ..
		"  Auctionator: " .. yes(ns.AuctionatorAvailable()) .. "  - shopping lists with quantities\n" ..
		"  Syndicator: " .. yes(syn) .. "  - counts on alts (installed with Baganator)\n" ..
		"  SharedForeverUI2 item catalog: " .. yes(_G.SharedForeverUI2_ItemCatalogNames) .. "  - resolves typed names to item IDs on import\n" ..
		"Your professions: |cffffffff" .. UI.ProfessionList() .. "|r\n\n" ..
		"|cffaaaaaaBag and bank counts work without any bag addon.|r")
	if S.statusLayout then
		S.statusLayout.extra = (S.status:GetStringHeight() or 0)
	end
	for _, L in ipairs(S.layouts or {}) do
		L.update()
	end
end

function UI.ProfessionList()
	local names = {}
	for name, rank in pairs(ns.PlayerProfessions()) do
		names[#names + 1] = type(rank) == "number" and string.format("%s (%d)", name, rank) or name
	end
	table.sort(names)
	return #names > 0 and table.concat(names, ", ") or "none found"
end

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
	SD.total:SetText(text)
	SD.send:SetEnabled(count > 0)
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
local E

local function parseNum(text)
	local s = (text or ""):gsub(",", ".")
	return tonumber(strtrim(s))
end

local function CreateEditor()
	E = Panel(UIParent, "ConsumePrepEditor")
	E:SetSize(440, 470)
	E:SetPoint("CENTER", 240, 0)
	E:SetFrameStrata("DIALOG")
	E:EnableMouse(true)
	E:SetMovable(true)
	E:RegisterForDrag("LeftButton")
	E:SetScript("OnDragStart", E.StartMoving)
	E:SetScript("OnDragStop", E.StopMovingOrSizing)
	E:Hide()
	tinsert(UISpecialFrames, "ConsumePrepEditor")
	UI.editor = E

	E.title = Text(E, "GameFontNormalLarge", "")
	E.title:SetPoint("TOPLEFT", 14, -12)
	local close = CreateFrame("Button", nil, E, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)

	-- item slot: drag an item here
	local slot = CreateFrame("Button", nil, E, "BackdropTemplate")
	slot:SetSize(40, 40)
	slot:SetPoint("TOPLEFT", 14, -40)
	slot.icon = slot:CreateTexture(nil, "ARTWORK")
	slot.icon:SetAllPoints()
	slot:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	local function takeCursor()
		local kind, id = GetCursorInfo()
		if kind == "item" and id then
			ClearCursor()
			E.id:SetText(tostring(id))
			local name = C_Item.GetItemNameByID(id)
			if name then
				E.name:SetText(name)
			else
				ns.RequestItem(id)
				C_Timer.After(0.5, function()
					local n = C_Item.GetItemNameByID(id)
					if n and E:IsShown() then
						E.name:SetText(n)
					end
				end)
			end
			E:RefreshIcon()
		end
	end
	slot:SetScript("OnReceiveDrag", takeCursor)
	slot:SetScript("OnClick", takeCursor)
	slot:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		local id = tonumber(E.id:GetText())
		if id then
			GameTooltip:SetItemByID(id)
		else
			GameTooltip:SetText("Drop an item here", 1, 1, 1)
			GameTooltip:AddLine("Drag an item from your bags (or pick one up and click) to fill in its name and ID.", nil, nil, nil, true)
		end
		GameTooltip:Show()
	end)
	slot:SetScript("OnLeave", GameTooltip_Hide)
	E.slot = slot

	function E:RefreshIcon()
		local id = tonumber(self.id:GetText())
		self.slot.icon:SetTexture(id and C_Item.GetItemIconByID(id) or 134400)
	end

	local y = -40
	local function label(text, x, yy)
		local fs = Text(E, "GameFontNormalSmall", text)
		fs:SetPoint("TOPLEFT", x, yy)
		return fs
	end

	label("Name", 64, y)
	E.name = EditBox(E, 250)
	E.name:SetPoint("TOPLEFT", 66, y - 14)
	E.pick = Button(E, "Database", 80, 20)
	E.pick:SetPoint("LEFT", E.name, "RIGHT", 6, 0)
	E.pick:SetScript("OnClick", function(self)
		UI.OpenDatabaseMenu(self)
	end)
	y = y - 44
	label("Item ID", 14, y)
	E.id = EditBox(E, 90, true)
	E.id:SetPoint("TOPLEFT", 16, y - 14)
	E.id:SetScript("OnTextChanged", function()
		E:RefreshIcon()
	end)
	label("Category", 130, y)
	E.cat = Button(E, "", 160, 20)
	E.cat:SetPoint("TOPLEFT", 130, y - 14)
	E.cat:SetScript("OnClick", function(self)
		OpenMenu(self, function(_, root)
			for _, c in ipairs(ns.db.categories) do
				root:CreateRadio(c.name, function()
					return E.state.cat == c.key
				end, function()
					E.state.cat = c.key
					E:Update()
				end)
			end
			root:CreateDivider()
			root:CreateButton("New category...", function()
				UI.AskText("New category name", "", function(text)
					local cat = ns.AddCategory(text)
					if cat then
						E.state.cat = cat.key
						E:Update()
					end
				end)
			end)
		end)
	end)
	y = y - 46

	label("How to compute the amount", 14, y)
	E.mode = Button(E, "", 260, 20)
	E.mode:SetPoint("TOPLEFT", 16, y - 14)
	E.mode:SetScript("OnClick", function(self)
		OpenMenu(self, function(_, root)
			for _, m in ipairs({ "duration", "perBoss", "perHour", "fixed" }) do
				root:CreateRadio(MODE_LABEL[m], function()
					return E.state.mode == m
				end, function()
					E.state.mode = m
					E:Update()
				end)
			end
		end)
	end)
	y = y - 44

	-- mode-specific fields
	E.durGroup = CreateFrame("Frame", nil, E)
	E.durGroup:SetPoint("TOPLEFT", 0, y)
	E.durGroup:SetSize(440, 70)
	local function glabel(parent, text, x, yy)
		local fs = Text(parent, "GameFontNormalSmall", text)
		fs:SetPoint("TOPLEFT", x, yy)
		return fs
	end
	glabel(E.durGroup, "Buff duration (min)", 14, 0)
	E.dur = EditBox(E.durGroup, 60, true)
	E.dur:SetPoint("TOPLEFT", 16, -14)
	glabel(E.durGroup, "Charges per item", 140, 0)
	E.charges = EditBox(E.durGroup, 50, true)
	E.charges:SetPoint("TOPLEFT", 142, -14)
	glabel(E.durGroup, "Applied at once", 260, 0)
	E.mult = EditBox(E.durGroup, 50, true)
	E.mult:SetPoint("TOPLEFT", 262, -14)
	E.persist = Check(E.durGroup, "Survives death (flask / weapon buff)", nil, "If unticked, a re-buff is counted for each expected death.")
	E.persist:SetPoint("TOPLEFT", 12, -40)
	E.durHint = Text(E.durGroup, "GameFontDisableSmall", "")
	E.durHint:SetPoint("LEFT", E.persist.label, "RIGHT", 10, 0)

	E.rateGroup = CreateFrame("Frame", nil, E)
	E.rateGroup:SetPoint("TOPLEFT", 0, y)
	E.rateGroup:SetSize(440, 70)
	glabel(E.rateGroup, "Uses per raid hour", 14, 0)
	E.rate = EditBox(E.rateGroup, 60, true)
	E.rate:SetPoint("TOPLEFT", 16, -14)
	local rh = Text(E.rateGroup, "GameFontDisableSmall", "e.g. mana potions on cooldown: ~4-6 per hour of fights")
	rh:SetPoint("TOPLEFT", 100, -18)

	E.bossGroup = CreateFrame("Frame", nil, E)
	E.bossGroup:SetPoint("TOPLEFT", 0, y)
	E.bossGroup:SetSize(440, 70)
	glabel(E.bossGroup, "Uses per attempt", 14, 0)
	E.perBoss = EditBox(E.bossGroup, 60, true)
	E.perBoss:SetPoint("TOPLEFT", 16, -14)
	glabel(E.bossGroup, "+ per hour of trash", 140, 0)
	E.trash = EditBox(E.bossGroup, 60, true)
	E.trash:SetPoint("TOPLEFT", 142, -14)
	local bh = Text(E.bossGroup, "GameFontDisableSmall", "Need = per attempt x (bosses + deaths) + trash x raid hours.\n0.5 = every other attempt. Deaths are set on Readiness.")
	bh:SetPoint("TOPLEFT", 16, -38)
	bh:SetJustifyH("LEFT")

	E.fixedGroup = CreateFrame("Frame", nil, E)
	E.fixedGroup:SetPoint("TOPLEFT", 0, y)
	E.fixedGroup:SetSize(440, 70)
	glabel(E.fixedGroup, "Amount per raid night", 14, 0)
	E.fixed = EditBox(E.fixedGroup, 60, true)
	E.fixed:SetPoint("TOPLEFT", 16, -14)
	local fh = Text(E.fixedGroup, "GameFontDisableSmall", "Not scaled by raid time (e.g. fire protection for Onyxia)")
	fh:SetPoint("TOPLEFT", 100, -18)
	y = y - 74

	E.raidsLabel = label("Only needed in (none ticked = everywhere)", 14, y)
	E.raidsLabel:SetWidth(420)
	E.raidsLabel:SetJustifyH("LEFT")
	E.raidChecks = {}
	local prev
	for i, raid in ipairs(ns.RAIDS) do
		local c = Check(E, raid.name)
		if prev then
			c:SetPoint("LEFT", prev.label, "RIGHT", 10, -1)
		else
			c:SetPoint("TOPLEFT", 12, y - 14)
		end
		E.raidChecks[raid.key] = c
		prev = c
	end
	y = y - 44

	label("Note (shown in tooltip)", 14, y)
	E.note = EditBox(E, 400)
	E.note:SetPoint("TOPLEFT", 16, y - 14)
	y = y - 44

	E.on = Check(E, "Ticked - untick to keep it as an alternative", nil)
	E.on:SetPoint("TOPLEFT", 12, y)

	E.scope = Text(E, "GameFontDisableSmall", "Name, ID, category and note are shared by all specs. Amount settings, raids and on/off are per spec.")
	E.scope:SetPoint("BOTTOMLEFT", 14, 44)
	E.scope:SetPoint("RIGHT", E, "RIGHT", -14, 0)
	E.scope:SetJustifyH("LEFT")

	E.save = Button(E, "Save", 90, 22)
	E.save:SetPoint("BOTTOMRIGHT", -12, 12)
	E.cancel = Button(E, "Cancel", 80, 22)
	E.cancel:SetPoint("RIGHT", E.save, "LEFT", -4, 0)
	E.cancel:SetScript("OnClick", function()
		E:Hide()
	end)
	E.remove = Button(E, "Remove", 80, 22)
	E.remove:SetPoint("BOTTOMLEFT", 12, 12)
	E.remove:SetScript("OnClick", function()
		if E.key then
			ns.RemoveItemFromSpec(UI.GetViewSpec(), E.key)
		end
		E:Hide()
		UI.Refresh()
	end)
	E.reset = Button(E, "Defaults", 80, 22)
	E.reset:SetPoint("LEFT", E.remove, "RIGHT", 4, 0)
	E.reset:SetScript("OnClick", function()
		if not E.key then
			return
		end
		local entry = ns.GetSpecState(UI.GetViewSpec()).items[E.key]
		if entry then
			for _, f in ipairs(ns.PLAN_FIELDS) do
				entry[f] = nil
			end
		end
		ns.db.overrides[E.key] = nil
		UI.OpenEditor(E.key)
		UI.Refresh()
	end)

	E.save:SetScript("OnClick", function()
		UI.SaveEditor()
	end)

	function E:Update()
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

		BR.usable = Check(BR, "Usable at my level", function(on)
			BR.onlyUsable = on
			UI.RefreshBrowser()
		end, "Hide items that need a higher level than yours.")
		BR.usable:SetPoint("TOPLEFT", 12, -70)
		BR.buyable = Check(BR, "Buyable only (no soulbound)", function(on)
			BR.onlyBuyable = on
			UI.RefreshBrowser()
		end, "Hide soulbound items, which can't be bought on the Auction House.")
		BR.buyable:SetPoint("LEFT", BR.usable.label, "RIGHT", 16, -1)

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
	BR.usable:SetChecked(BR.onlyUsable and true or false)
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
	local shipped, learned = ns.Database.Count()
	BR.info:SetText(string.format("%d consumables in the database%s", shipped + learned,
		learned > 0 and string.format(" (%d learned)", learned) or ""))
	local text = filterState("browser").text or ""
	local results = ns.Database.Search({ text = text, sub = BR.sub, usable = BR.onlyUsable, buyable = BR.onlyBuyable })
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

-------------------------------------------------------------------------------------------
-- Raid guide: what to bring for one raid, by role, with sources
-------------------------------------------------------------------------------------------
local GD

local function guideRole()
	return ns.db.guideRole or ns.SpecRole(UI.GetViewSpec()) or "MSTR"
end

local function roleName(key)
	for _, r in ipairs(ns.GUIDE_ROLES) do
		if r.key == key then
			return r.name
		end
	end
	return key
end

local function CreateGuideText(parent)
	local row = CreateFrame("Frame", nil, parent)
	row.text = Text(row, "GameFontHighlight", "")
	row.text:SetPoint("TOPLEFT", 10, -2)
	row.text:SetPoint("RIGHT", -10, 0)
	row.text:SetJustifyH("LEFT")
	return row
end

local function CreateGuideHeading(parent)
	local row = CreateFrame("Frame", nil, parent)
	row.text = Text(row, "GameFontNormal", "")
	row.text:SetPoint("BOTTOMLEFT", 6, 3)
	local line = row:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 0.82, 0, 0.25)
	line:SetHeight(1)
	line:SetPoint("BOTTOMLEFT", 6, 0)
	line:SetPoint("BOTTOMRIGHT", -6, 0)
	return row
end

local function CreateGuidePick(parent)
	local row = CreateFrame("Frame", nil, parent)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(22, 22)
	row.icon:SetPoint("TOPLEFT", 10, -3)
	row.lock = UI.SoulboundBadge(row, row.icon)
	row.name = Text(row, "GameFontHighlight", "")
	row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
	row.name:SetPoint("RIGHT", row, "RIGHT", -110, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.why = Text(row, "GameFontDisableSmall", "")
	row.why:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
	row.why:SetPoint("RIGHT", row, "RIGHT", -110, 0)
	row.why:SetJustifyH("LEFT")
	row.add = Button(row, "Add", 90, 20)
	row.add:SetPoint("TOPRIGHT", -10, -4)
	row.add:SetScript("OnClick", function()
		local rec = ns.Database.Record(row.id)
		UI.AddFromBrowser({ id = row.id, name = row.itemName, sub = rec and rec[2] })
		UI.RefreshGuide()
	end)
	AddItemHover(row, function(r)
		return r.id and { id = r.id, name = r.itemName, plain = true }
	end)
	return row
end

local function CreateGuideSource(parent)
	local row = CreateFrame("Button", nil, parent)
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetColorTexture(1, 1, 1, 0.06)
	row.text = Text(row, "GameFontHighlightSmall", "")
	row.text:SetPoint("LEFT", 10, 0)
	row.text:SetPoint("RIGHT", -10, 0)
	row.text:SetJustifyH("LEFT")
	row.text:SetWordWrap(false)
	row:SetScript("OnClick", function(self)
		UI.ShowLink(self.src.name, "Open this page in your browser.", self.src.url)
	end)
	return row
end

local function addText(list, text, color)
	local row = list:Acquire("text", CreateGuideText, 18)
	row.text:SetText(text)
	if color then
		row.text:SetTextColor(color[1], color[2], color[3])
	else
		row.text:SetTextColor(0.9, 0.9, 0.9)
	end
	local h = math.max(18, (row.text:GetStringHeight() or 14) + 6)
	row:SetHeight(h)
	return row
end

local function addPick(list, p)
	local row = list:Acquire("pick", CreateGuidePick, 40)
	local def = ns.FindItemKey(p.id, nil) and ns.GetDef(ns.FindItemKey(p.id, nil))
	local name = (def and def.name) or ns.Database.Name(p.id) or ("item " .. p.id)
	row.id, row.itemName = p.id, name
	row.icon:SetTexture(select(5, C_Item.GetItemInfoInstant(p.id)) or 134400)
	row.lock:SetShown(ns.IsSoulbound and ns.IsSoulbound(p.id) or false)
	local have = ns.GetItemCount and ns.GetItemCount(p.id) or 0
	row.name:SetText(name .. (have > 0 and string.format("  |cff888888%d in bags|r", have) or ""))
	row.why:SetText(p.why)
	local key = ns.FindItemKey(p.id, nil)
	local entry = key and ns.GetSpecState(UI.GetViewSpec()).items[key]
	if entry and entry.on ~= false then
		row.add:SetText("On your list")
		row.add:Disable()
	else
		row.add:SetText(entry and "Turn on" or "Add")
		row.add:Enable()
	end
end

function UI.RefreshGuide()
	if not (GD and GD:IsShown()) then
		return
	end
	local raid = ns.RaidByKey(GD.raidKey)
	local guide = ns.RAID_GUIDES[GD.raidKey]
	local role = guideRole()
	GD.title:SetText(raid.name .. ": what to bring")
	GD.roleBtn:SetText("Role: " .. roleName(role))
	local list = GD.list
	list:Begin()
	if guide then
		local h = list:Acquire("heading", CreateGuideHeading, 24)
		h.text:SetText("About the raid  |cff888888(" .. guide.confidence .. ")|r")
		for _, line in ipairs(guide.about) do
			addText(list, "•  " .. line)
		end
		h = list:Acquire("heading", CreateGuideHeading, 28)
		h.text:SetText("For " .. roleName(role) .. "s")
		for _, p in ipairs(ns.GuidePicks(GD.raidKey, role)) do
			addPick(list, p)
		end
		if guide.extras and #guide.extras > 0 then
			h = list:Acquire("heading", CreateGuideHeading, 28)
			h.text:SetText("For this raid")
			for _, p in ipairs(guide.extras) do
				addPick(list, { id = p[1], why = p[2], src = p.src })
			end
		end
		h = list:Acquire("heading", CreateGuideHeading, 28)
		h.text:SetText("Sources  |cff888888(checked " .. ns.GUIDE_CHECKED .. "; click one for its link)|r")
		for _, key in ipairs(guide.sources) do
			local src = ns.GUIDE_SOURCES[key]
			local row = list:Acquire("source", CreateGuideSource, 18)
			row.src = src
			row.text:SetText("|cff66bbff" .. src.name .. "|r")
		end
		addText(list, "Forever's raids are new: these are early recommendations. Your own logs beat any guide.", { 0.6, 0.6, 0.6 })
	else
		addText(list, "No guide for this yet.")
	end
	list:Finish()
end

function UI.OpenRaidGuide(raidKey)
	if not GD then
		GD = Panel(UIParent, "ConsumePrepGuide")
		GD:SetSize(560, 560)
		GD:SetPoint("CENTER", 120, 0)
		GD:SetFrameStrata("DIALOG")
		GD:EnableMouse(true)
		GD:SetMovable(true)
		GD:SetClampedToScreen(true)
		GD:RegisterForDrag("LeftButton")
		GD:SetScript("OnDragStart", GD.StartMoving)
		GD:SetScript("OnDragStop", GD.StopMovingOrSizing)
		tinsert(UISpecialFrames, "ConsumePrepGuide")
		GD.title = Text(GD, "GameFontNormalLarge", "")
		GD.title:SetPoint("TOPLEFT", 14, -12)
		local close = CreateFrame("Button", nil, GD, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", -2, -2)
		GD.roleBtn = Button(GD, "Role", 170, 22)
		GD.roleBtn:SetPoint("TOPLEFT", 12, -38)
		GD.roleBtn:SetScript("OnClick", function(self)
			OpenMenu(self, function(_, root)
				for _, r in ipairs(ns.GUIDE_ROLES) do
					root:CreateRadio(r.name, function()
						return guideRole() == r.key
					end, function()
						ns.db.guideRole = r.key
						UI.RefreshGuide()
					end)
				end
			end)
		end)
		local tip = Text(GD, "GameFontDisableSmall", "Add puts an item on your General list.")
		tip:SetPoint("LEFT", GD.roleBtn, "RIGHT", 10, 0)
		GD.list = CreateList(GD)
		GD.list:SetPoint("TOPLEFT", 6, -68)
		GD.list:SetPoint("BOTTOMRIGHT", -8, 10)
	end
	GD.raidKey = raidKey
	GD:Show()
	UI.RefreshGuide()
end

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
		if not (F and F:IsShown()) then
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
	if not E then
		CreateEditor()
	end
	local specKey = UI.GetViewSpec()
	local raid = UI.PrepRaid()
	E.key = key
	E.raid = raid
	E.specKey = specKey -- saving goes to this spec, even if you switch spec while it's open
	local def = key and ns.GetEffective(specKey, key, raid) or {
		name = "", mode = "fixed", dur = 60, fixed = 1, rate = 1, mult = 1, charges = 1, on = true,
		cat = catKey or "OTHER",
	}
	if prefill then
		for k, v in pairs(prefill) do
			def[k] = v
		end
	end
	E.title:SetText((key and "Edit consumable" or "Add consumable") .. (raid and (" |cff66bbff- " .. ns.RaidByKey(raid).name .. " only|r") or ""))
	E.raidsLabel:SetText(raid and ("Amounts and tick here apply to " .. ns.RaidByKey(raid).name .. " only. Name, item and category are shared.")
		or "Only needed in (none ticked = everywhere)")
	for _, c in pairs(E.raidChecks) do
		c:SetShown(not raid)
	end
	E.name:SetText(def.name or "")
	E.id:SetText(def.id and tostring(def.id) or "")
	E.dur:SetText(tostring(def.dur or 60))
	E.charges:SetText(tostring(def.charges or 1))
	E.mult:SetText(tostring(def.mult or 1))
	E.persist:SetChecked(def.persist and true or false)
	E.rate:SetText(tostring(def.rate or 1))
	E.fixed:SetText(tostring(def.fixed or 1))
	E.perBoss:SetText(tostring(def.perBoss or 1))
	E.trash:SetText(tostring(def.trash or 0))
	E.note:SetText(def.note or "")
	E.on:SetChecked(def.on ~= false)
	for rk, c in pairs(E.raidChecks) do
		c:SetChecked(def.raids and def.raids[rk] and true or false)
	end
	E.state = { cat = def.cat or "OTHER", mode = def.mode or "fixed" }
	E.durHint:SetText(def.durLearned == "buff" and "(measured from your buff)" or (def.durLearned and "(duration read from tooltip)" or ""))
	E.remove:SetShown(key ~= nil)
	E.reset:SetShown(key ~= nil and ns.IsBuiltin(key))
	E.pick:SetShown(key == nil)
	E:Update()
	E:RefreshIcon()
	E:Show()
	E:Raise()
end

function UI.SaveEditor()
	local specKey = E.specKey or UI.GetViewSpec()
	local name = strtrim(E.name:GetText() or "")
	local id = tonumber(E.id:GetText())
	if name == "" and id then
		name = C_Item.GetItemNameByID(id) or ("item:" .. id)
	end
	if name == "" then
		ns.Print("Please enter a name or drop an item.")
		return
	end
	local key = E.key
	if not key then
		key = ns.FindItemKey(id, name)
		if not key then
			key = ns.CreateCustomItem({ name = name, id = id, cat = E.state.cat, mode = E.state.mode })
		end
		UI.AddToView(specKey, key)
	end
	local note = strtrim(E.note:GetText() or "")
	ns.SetDefFields(key, { name = name, id = id or false, cat = E.state.cat, note = note })
	if ns.db.custom[key] and not id then
		ns.db.custom[key].id = nil
	end
	if ns.db.overrides[key] and ns.db.overrides[key].id == false then
		ns.db.overrides[key].id = nil
	end

	local raids = {}
	for rk, c in pairs(E.raidChecks) do
		if c:GetChecked() then
			raids[rk] = true
		end
	end
	local base = ns.ITEMS[key] or ns.db.custom[key] or {}
	local fields = {
		on = E.on:GetChecked() and true or false,
		mode = E.state.mode,
		raids = next(raids) and raids or (base.raids and {} or "__nil"),
	}
	local dur, charges, mult = parseNum(E.dur:GetText()), parseNum(E.charges:GetText()), parseNum(E.mult:GetText())
	local rate, fixed = parseNum(E.rate:GetText()), parseNum(E.fixed:GetText())
	if E.state.mode == "duration" then
		local learned = id and (ns.db.learned.auraDur[id] or ns.db.learned.dur[id])
		if dur and dur > 0 and dur ~= (learned or base.dur) then
			fields.dur = dur
		end
		fields.charges = charges and charges >= 1 and math.floor(charges) or nil
		fields.mult = mult and mult >= 1 and math.floor(mult) or nil
		fields.persist = E.persist:GetChecked() and true or false
	elseif E.state.mode == "perHour" then
		fields.rate = rate and rate >= 0 and rate or 0
	elseif E.state.mode == "perBoss" then
		local pb, tr = parseNum(E.perBoss:GetText()), parseNum(E.trash:GetText())
		fields.perBoss = pb and pb >= 0 and pb or 0
		fields.trash = tr and tr >= 0 and tr or 0
	else
		fields.fixed = fixed and fixed >= 0 and math.floor(fixed) or 0
	end
	if E.raid then
		fields.raids = nil
		for _, f in ipairs({ "dur", "charges", "mult", "rate", "fixed", "perBoss", "trash", "persist" }) do
			if fields[f] == nil then
				fields[f] = "__nil"
			end
		end
		-- untouched values equal General and are dropped by SetRaidFields
		local general = ns.GetEffective(specKey, key, E.raid, true)
		for _, f in ipairs({ "dur", "charges", "mult" }) do
			if fields[f] == "__nil" and general[f] ~= nil and E.state.mode == "duration" then
				fields[f] = general[f]
			end
		end
		ns.SetRaidFields(specKey, E.raid, key, fields)
	else
		ns.SetSpecFields(specKey, key, fields)
	end
	E:Hide()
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
						E:Hide()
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
		if n and E and E:IsShown() and E.name:GetText() == "" then
			E.name:SetText(n)
		end
	end)
end
