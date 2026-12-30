-- ConsumePrep: user interface. Built from plain frames plus a few long-lived Blizzard
-- templates (UIPanelButtonTemplate, UICheckButtonTemplate, InputBoxTemplate) and MenuUtil.
local _, ns = ...
local UI = {}
ns.UI = UI
UI._ = {} -- private: what the UI files share
local U = UI._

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

-- Text uses the game's own fonts; size comes from the window scale (Settings > Look > Size).
function UI.ApplyFontScale() end
UI.ApplyFont = UI.ApplyFontScale

local function Text(parent, font, text)
	local fs = parent:CreateFontString(nil, "OVERLAY", font or FONT)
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
	if def.handShared then
		GameTooltip:AddLine("One hand each: another stone or poison covers the other hand.", 0.6, 0.6, 0.6, true)
	end
	if def.needs then
		local missing = ns.MissingTool(def)
		local name = missing or ns.TOOL_NAMES[def.needs] or (ns.Database and ns.Database.Name(def.needs)) or "it"
		GameTooltip:AddLine(missing and ("Needs " .. name .. " in your bags: you don't have it.")
			or ("Used from " .. name .. " (in your bags)."), missing and 1 or 0.6, missing and 0.4 or 0.8, missing and 0.3 or 0.6, true)
	end
	local viewSpec = UI.GetViewSpec and UI.GetViewSpec()
	if viewSpec and def.key and ns.IsWowSimsPick(viewSpec, def.key) then
		GameTooltip:AddLine("WoWSims pick for " .. ns.SpecLabel(viewSpec) .. " (WoW Forever simulator)", 0.5, 0.8, 1, true)
	end
	-- what you really used here on your last nights (usage log)
	local raidKey = ns.CheckRaidKey and ns.CheckRaidKey()
	if def.id and raidKey and ns.Raid then
		local avg, nights = ns.Raid.AverageUse(raidKey, def.id)
		if avg then
			GameTooltip:AddDoubleLine(string.format("Used here (last %d night%s)", nights, nights == 1 and "" or "s"),
				string.format("%.1f a night", avg), 0.8, 0.8, 0.8, 1, 1, 1)
		end
	end
	if def.haveDetail then
		local d = def.haveDetail
		GameTooltip:AddDoubleLine("Have", string.format("%d  (bags %d, bank %d%s%s)", def.have, d.bags, d.bank,
			(d.mail or 0) > 0 and (", mail " .. d.mail) or "", d.alts > 0 and (", other characters " .. d.alts) or ""), 0.8, 0.8, 0.8, 1, 1, 1)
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

-- shared with the other UI files (UIPrepare.lua, UISettings.lua, ...)
U.issecretvalue = issecretvalue
U.ROW_H = ROW_H
U.TEX = TEX
U.MODE_LABEL = MODE_LABEL
U.Button = Button
U.IconButton = IconButton
U.ScaleFrame = ScaleFrame
U.Text = Text
U.Check = Check
U.EditBox = EditBox
U.Slider = Slider
U.Panel = Panel
U.OpenMenu = OpenMenu
U.filterState = filterState
U.SearchBox = SearchBox
U.FilterBar = FilterBar
U.classColored = classColored
U.CreateList = CreateList
U.SetConflictIcon = SetConflictIcon
U.SetCooldownIcon = SetCooldownIcon
U.AddItemHover = AddItemHover
U.FitItemHover = FitItemHover
U.InsertLink = InsertLink
U.FONT = FONT
U.BACKDROP = BACKDROP

-------------------------------------------------------------------------------------------
-- Main frame
-------------------------------------------------------------------------------------------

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
	U.F = Panel(UIParent, "ConsumePrepFrame")
	U.F:SetSize(780, 600)
	U.F:SetPoint("CENTER")
	U.F:SetFrameStrata("HIGH")
	U.F:SetToplevel(true)
	U.F:EnableMouse(true)
	U.F:SetMovable(true)
	U.F:SetClampedToScreen(true)
	U.F:RegisterForDrag("LeftButton")
	U.F:SetScript("OnDragStart", function(self)
		UI.HideUseButtons()
		self:StartMoving()
	end)
	U.F:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, rel, x, y = self:GetPoint()
		ns.db.framePos = { point, rel, x, y }
		UI.LayoutUseButtons()
	end)
	U.F:HookScript("OnHide", function()
		UI.HideUseButtons()
		-- Esc closes the tutorial along with the window (it would point at nothing)
		if UI.TutorialShown() then
			UI.EndTutorial()
		end
	end)
	U.F:Hide()
	tinsert(UISpecialFrames, "ConsumePrepFrame")

	-- resizable from the bottom-right corner; size is remembered
	U.F:SetResizable(true)
	if U.F.SetResizeBounds then
		U.F:SetResizeBounds(UI.MIN_W, UI.MIN_H, 1600, 1200)
	end
	if ns.db.frameSize then
		U.F:SetSize(math.max(780, ns.db.frameSize[1]), math.max(600, ns.db.frameSize[2]))
	end
	local grip = CreateFrame("Button", nil, U.F)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -3, 3)
	grip:SetFrameLevel((U.F:GetFrameLevel() or 1) + 20)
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
		local scale = U.F:GetEffectiveScale()
		local left, top = U.F:GetLeft(), U.F:GetTop()
		if left and top then
			U.F:ClearAllPoints()
			U.F:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
		end
		local cx, cy = GetCursorPosition()
		local w, h = U.F:GetWidth(), U.F:GetHeight()
		self.sizing = true
		self:SetScript("OnUpdate", function()
			local x, y = GetCursorPosition()
			local nw = math.max(MIN_W, math.min(MAX_W, w + (x - cx) / scale))
			local nh = math.max(MIN_H, math.min(MAX_H, h - (y - cy) / scale))
			U.F:SetSize(nw, nh)
		end)
	end)
	grip:SetScript("OnMouseUp", function(self)
		if not self.sizing then
			return
		end
		self.sizing = nil
		self:SetScript("OnUpdate", nil)
		ns.db.frameSize = { math.floor(U.F:GetWidth() + 0.5), math.floor(U.F:GetHeight() + 0.5) }
		local point, _, rel, x, y = U.F:GetPoint()
		ns.db.framePos = { point, rel, x, y }
		UI.Refresh()
		UI.LayoutUseButtons()
	end)
	U.F.grip = grip

	local title = Text(U.F, "GameFontNormalLarge", "ConsumePrep")
	title:SetPoint("TOPLEFT", 14, -12)
	local sub = Text(U.F, "GameFontDisableSmall", "consumable planner")
	sub:SetPoint("LEFT", title, "RIGHT", 8, -1)
	-- unread release notes: a small icon after the subtitle, until you've read them
	local news = IconButton(U.F, "Interface\\GossipFrame\\AvailableQuestIcon", 16)
	news:SetPoint("LEFT", sub, "RIGHT", 6, 1)
	news:SetScript("OnClick", function()
		UI.ShowWhatsNew()
	end)
	news:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("What's new", 1, 1, 1)
		GameTooltip:AddLine("ConsumePrep " .. tostring(ns.CurrentVersionKey()) .. " has new things you haven't read yet. Click to see them.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	news:SetScript("OnLeave", GameTooltip_Hide)
	news:Hide()
	U.F.news = news
	-- a newer release is out (heard from guild or group members running it)
	local upd = IconButton(U.F, "Interface\\Buttons\\UI-MicroStream-Green", 14)
	upd:SetPoint("LEFT", news, "RIGHT", 4, 0)
	upd:SetScript("OnClick", function()
		ns.Update.ShowLink()
	end)
	upd:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Update available", 0.4, 1, 0.4)
		GameTooltip:AddLine("ConsumePrep " .. tostring(ns.Update.Newer()) .. " is out. Update it in the CurseForge app. Click for the link.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	upd:SetScript("OnLeave", GameTooltip_Hide)
	upd:Hide()
	U.F.update = upd

	local close = CreateFrame("Button", nil, U.F, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)

	-- spec selector
	local specBtn = Button(U.F, "", 260, 22)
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
				local classMenu = root:CreateButton(classColored(class.file, class.name))
				for _, spec in ipairs(class.specs) do
					classMenu:CreateRadio(spec.name .. "  |cff888888(" .. ns.ROLES[spec.role] .. ")|r", function()
						return UI.GetViewSpec() == spec.key and not ns.cdb.auto
					end, function()
						ns.SetSpec(spec.key)
						UI.Refresh()
					end)
				end
			end
		end)
	end)
	U.F.specBtn = specBtn
	U.F.specInfo = Text(U.F, "GameFontDisableSmall", "")
	U.F.specInfo:SetPoint("LEFT", sub, "RIGHT", 14, 0)

	-- tabs: Prepare / Readiness / Check, plus a cogwheel for Settings (Options + Import/Export).
	-- Page indexes: 1 Prepare, 2 Readiness, 3 Check, 4 Import / Export, 5 Options.
	U.F.tabs, U.F.pages = {}, {}
	local cog = CreateFrame("Button", nil, U.F)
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
	U.F.cog = cog

	-- feedback, one click away (also in Settings > Help & feedback)
	local bug = CreateFrame("Button", nil, U.F)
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
	U.F.bug = bug

	-- Coverage: from every tab
	local cover = CreateFrame("Button", nil, U.F)
	cover:SetSize(22, 22)
	cover:SetPoint("RIGHT", bug, "LEFT", -4, 0)
	cover:SetNormalTexture("Interface\\Icons\\Spell_Holy_WordFortitude")
	cover:SetPushedTexture("Interface\\Icons\\Spell_Holy_WordFortitude")
	cover:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	cover:SetScript("OnClick", function()
		UI.OpenCoverage()
	end)
	cover:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:SetText("Coverage", 1, 1, 1)
		GameTooltip:AddLine("Every buff slot you can fill (flask, food, each stat...): what your list gives, what your group gives, and what's still empty. Tick the group buffs you'll have, or follow your group, and skip consumables they replace.", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	cover:SetScript("OnLeave", GameTooltip_Hide)
	U.F.cover = cover

	local tabNames = { "Prepare", "Readiness", "Check" }
	local prev = cover
	for i = #tabNames, 1, -1 do
		local b = Button(U.F, tabNames[i], 104, 22)
		b:SetPoint("RIGHT", prev, "LEFT", prev == cover and -8 or -2, 0)
		b:SetScript("OnClick", function()
			UI.SelectTab(i)
		end)
		U.F.tabs[i] = b
		prev = b
	end


	for i = 1, 5 do
		local page = CreateFrame("Frame", nil, U.F)
		page:SetPoint("TOPLEFT", 12, -66)
		page:SetPoint("BOTTOMRIGHT", -12, 12)
		page:Hide()
		U.F.pages[i] = page
	end

	UI.BuildPreparePage(U.F.pages[1])
	UI.BuildReadyPage(U.F.pages[2])
	UI.BuildCheckPage(U.F.pages[3])
	UI.BuildSettingsPage(U.F.pages[5]) -- Import / Export is one of its sections

	if ns.db.framePos then
		local p = ns.db.framePos
		U.F:ClearAllPoints()
		U.F:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	end
	UI.SelectTab(math.min(ns.db.lastTab or 1, #U.F.pages))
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
	if not U.F.pages[i] then
		i = 1
	end
	ns.db.lastTab = i
	local inSettings = i == 5
	for j, page in ipairs(U.F.pages) do
		page:SetShown(i == j)
	end
	for j, b in pairs(U.F.tabs) do
		markButton(b, i == j)
	end
	if inSettings then
		U.F.cog:LockHighlight()
		UI.SelectSettingsSection(section or ns.db.lastSettingsTab)
	else
		U.F.cog:UnlockHighlight()
	end
	UI.Refresh()
end

-------------------------------------------------------------------------------------------
-- First-time setup: what do you play?
-------------------------------------------------------------------------------------------
local SU
local function CreateSetup()
	SU = Panel(UIParent, "ConsumePrepSetup")
	SU:SetSize(340, 352)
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
		if U.S and U.S.updaters then
			UI.RefreshSettings()
		end
		ns.Tracker.Update()
		if first and not ns.db.tutorialDone and U.F and U.F:IsShown() then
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
	do -- Camp (on unless unticked)
		local c = Check(SU, "Camp", function(on)
			ns.db.settings.showCamp = on and true or false
		end)
		local n = #SU.order + 1
		SU.order[n] = c
		c:SetPoint("TOPLEFT", (n % 2 == 1) and 60 or 220, y - math.floor((n - 1) / 2) * 26)
		SU.campCheck = c
	end
	SU.customDone = Button(SU, "Done", 100, 22)
	SU.customDone:SetPoint("BOTTOM", 0, 14)
	SU.customDone:SetScript("OnClick", done)
	local function showCustom(on)
		for key, c in pairs(SU.checks) do
			c:SetShown(on)
			c:SetChecked(ns.GroupEnabled(key))
		end
		SU.campCheck:SetShown(on)
		SU.campCheck:SetChecked(ns.CampShown())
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
	if not U.F then
		CreateMainFrame()
	end
	if U.F:IsShown() then
		U.F:Hide()
	else
		ns.ScanBags()
		U.F:Show()
		UI.Refresh()
		if not ns.db.setupDone then
			UI.OpenSetup()
		elseif not ns.db.tutorialDone then
			UI.StartTutorial()
		elseif ns.ShouldShowWhatsNew() then
			UI.ShowWhatsNew()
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
	versionKey = versionKey or ns.CurrentVersionKey()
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
			if not (U.F and U.F:IsShown()) then
				UI.Toggle()
			end
		end)
		WN:SetScript("OnHide", function(self)
			-- seen: don't show this version again
			if self.versionKey then
				ns.db.whatsNewSeen = self.versionKey
			end
			UI.UpdateNewsIcon()
		end)
	end
	WN.versionKey = ns.CurrentVersionKey()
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

function UI.UpdateNewsIcon()
	if U.F and U.F.news then
		local unread = ns.HasUnreadNews()
		U.F.news:SetShown(unread)
		local newer = ns.Update and ns.Update.Enabled() and ns.Update.Newer()
		U.F.update:ClearAllPoints()
		if unread then
			U.F.update:SetPoint("LEFT", U.F.news, "RIGHT", 4, 0)
		else
			U.F.update:SetPoint("LEFT", U.F.news, "LEFT", 0, 0)
		end
		U.F.update:SetShown(newer and true or false)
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
	{ tab = 1, target = function() return U.F.specBtn end, title = "Your class and spec",
		text = "ConsumePrep detects your class and spec. Click here to plan for any other spec." },
	{ tab = 1, target = function() return U.P.view end, title = "Which list you're editing",
		text = "General is the list for everything. Pick an activity or a raid here to change items for it only; the rest keeps following General." },
	{ tab = 1, target = function() return U.P.list end, title = "Your consumables",
		text = "Tick what you use, untick alternatives you don't buy (e.g. Juju vs Firewater). Plan is how much you need, Have is what you own. Hover an icon or name for its tooltip." },
	{ tab = 1, target = function() return U.P.editBtn end, title = "Edit mode",
		text = "Add item finds any consumable. Turn on Edit to make categories, move or remove items, and change amounts, durations or the raids an item is for." },
	{ tab = 1, target = function() return U.P.send end, title = "Send to Auctionator",
		text = "Opens a list of what to buy. Untick items or raise amounts, then send it as an Auctionator shopping list (needs Auctionator)." },
	{ tab = 2, target = function() return U.F.tabs[2] end, title = "Readiness",
		text = "How ready you are for open world, dungeons, each raid and PvP. Set the time and how many deaths you expect here; amounts follow them." },
	{ tab = 3, target = function() return U.F.tabs[3] end, title = "Check",
		text = "Which buffs you have on right now, and Use buttons for missing ones you carry. Switch to Raid to check the whole group." },
	{ tracker = true, target = function()
			return ns.Tracker.SetPreview(true)
		end, title = "Buff tracker",
		text = "This small bar shows your buffs at a glance: Flask 1/1, Elixirs 2/2 and so on. Hover it for what's missing, click it for a quick check with Use buttons, right-click for what it tracks, drag to move." },
	{ tab = 5, target = function() return U.F.cog end, title = "Settings",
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
	while steps[i] and not (steps[i].tab and U.F) and not steps[i].target() do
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
	if step.tab and U.F then
		if not U.F:IsShown() then
			U.F:Show()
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
	if not U.F then
		CreateMainFrame()
	end
	if not TU then
		CreateTutorial()
	end
	if not U.F:IsShown() then
		ns.ScanBags()
		U.F:Show()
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
	if U.F and U.F:IsShown() then
		UI.SelectTab(1)
		UI.Refresh()
	end
	if U.S and U.S.updaters then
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
	if not news or not U.F or not U.F:IsShown() then
		if LN then
			LN:Hide()
		end
		return
	end
	if not LN then
		LN = Panel(U.F, "ConsumePrepLevelNews")
		LN:SetPoint("BOTTOMLEFT", U.F, "TOPLEFT", 0, 2)
		LN:SetPoint("BOTTOMRIGHT", U.F, "TOPRIGHT", 0, 2)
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
	local top, screenTop = U.F:GetTop(), UIParent:GetTop()
	if top and screenTop and (top * (U.F:GetEffectiveScale() or 1)) + LN:GetHeight() * (U.F:GetEffectiveScale() or 1) > screenTop * (UIParent:GetEffectiveScale() or 1) then
		LN:SetPoint("TOPLEFT", U.F, "BOTTOMLEFT", 0, -2)
		LN:SetPoint("TOPRIGHT", U.F, "BOTTOMRIGHT", 0, -2)
	else
		LN:SetPoint("BOTTOMLEFT", U.F, "TOPLEFT", 0, 2)
		LN:SetPoint("BOTTOMRIGHT", U.F, "TOPRIGHT", 0, 2)
	end
	LN:Show()
end
UI.UpdateLevelNews = UpdateLevelNews

function UI.Refresh()
	if ns.Tracker then
		ns.Tracker.Request()
	end
	UI.UpdateNewsIcon()
	UpdateLevelNews()
	if UI.RefreshAHTab then
		UI.RefreshAHTab()
	end
	if UI.RefreshCoverage then
		UI.RefreshCoverage()
	end
	if not U.F or not U.F:IsShown() then
		return
	end
	local specKey = UI.GetViewSpec()
	local spec = ns.SPECS[specKey]
	U.F.specBtn:SetText(classColored(spec.class, ns.SpecLabel(specKey)) .. "  |cffaaaaaav|r")
	local _, myClass = UnitClass("player")
	local info = ns.cdb.auto and "auto-detected from talents" or "chosen manually"
	if spec.class ~= myClass then
		info = info .. " |cffff9900(not your class - counts are still yours)|r"
	end
	U.F.specInfo:SetText(ns.ROLES[spec.role] .. ", " .. info)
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

U.CreateMainFrame = CreateMainFrame
U.markButton = markButton
