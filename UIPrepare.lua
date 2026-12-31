local _, ns = ...
local UI = ns.UI
local U = UI._
local ROW_H = U.ROW_H
local TEX = U.TEX
local Button = U.Button
local IconButton = U.IconButton
local ScaleFrame = U.ScaleFrame
local Text = U.Text
local Check = U.Check
local OpenMenu = U.OpenMenu
local FilterBar = U.FilterBar
local CreateList = U.CreateList
local SetConflictIcon = U.SetConflictIcon
local SetCooldownIcon = U.SetCooldownIcon
local AddItemHover = U.AddItemHover
local FitItemHover = U.FitItemHover
local InsertLink = U.InsertLink

-------------------------------------------------------------------------------------------
-- Prepare page
-------------------------------------------------------------------------------------------
U.P = {}
UI.prepare = U.P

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
	local list = U.P and U.P.list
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
		return U.P.rows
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
			-- WoWSims: the spec's builds, or a pasted export
			if ns.WOWSIMS[spec] then
				root:CreateDivider()
				local builds = ns.WOWSIMS_BUILDS[spec]
				local _, current = ns.WowSimsIDs(spec)
				local ws = root:CreateButton("WoWSims picks" .. (current == "import" and " |cff66bbff(your export)|r" or ""))
				ws:CreateTitle("Ticks what WoWSims simulates with")
				for _, b in ipairs(builds or { { key = nil, name = "Default preset" } }) do
					ws:CreateRadio(b.name, function()
						return current == b.key or (current == nil and b.key == nil)
					end, function()
						local on, off = ns.SetWowSimsBuild(spec, b.key)
						ns.Print("WoWSims %s for %s: %d ticked, %d now alternatives.", b.name, ns.SpecLabel(spec), on, off)
						UI.Refresh()
					end)
				end
				if current == "import" then
					ws:CreateRadio("Your pasted WoWSims export", function() return true end, function() end)
				end
				ws:CreateButton("Paste a WoWSims export...", function()
					UI.SelectTab(5)
					UI.SelectSettingsSection("import")
					ns.Print("Paste the WoWSims export (Export > JSON, or the .siml text) into the box and click Import into spec.")
				end)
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
	U.P.view = view
	UI.prepViewButton = view

	local raidLabel = Text(page, "GameFontNormalSmall", "Raids:")
	raidLabel:SetPoint("LEFT", view, "RIGHT", 14, 0)
	U.P.raidLabel = raidLabel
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
	U.P.revertAll = revertAll
	revertAll:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Reset to General", 1, 1, 1)
		GameTooltip:AddLine("Removes this list's changes, so it follows your General list again.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	revertAll:SetScript("OnLeave", GameTooltip_Hide)
	U.P.overrideInfo = Text(page, "GameFontDisableSmall", "")
	U.P.overrideInfo:SetPoint("LEFT", view, "RIGHT", 10, 0)
	-- a small reset icon right after "N changes from General" (same as Reset to General)
	local resetIcon = IconButton(page, "Interface\\Buttons\\UI-RefreshButton", 16)
	resetIcon:SetScript("OnClick", function()
		revertAll:Click()
	end)
	resetIcon:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Reset to General", 1, 1, 1)
		GameTooltip:AddLine("Removes this raid's changes, so it follows your General list again.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	resetIcon:SetScript("OnLeave", GameTooltip_Hide)
	resetIcon:Hide()
	U.P.resetIcon = resetIcon
	U.P.raidChecks = {}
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
		U.P.raidChecks[raid.key] = c
		prev = c
	end

	U.P.filter = FilterBar(page, "prepare", true)
	U.P.filter:SetPoint("TOPRIGHT", 0, 1)
	U.P.overrideInfo:SetPoint("RIGHT", U.P.filter, "LEFT", -6, 0)
	U.P.overrideInfo:SetWordWrap(false)
	U.P.overrideInfo:SetJustifyH("LEFT")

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
	U.P.fold = fold


	local list = CreateList(page)
	list:SetPoint("TOPLEFT", 0, -52)
	list:SetPoint("BOTTOMRIGHT", 0, 38)
	U.P.list = list

	-- bottom bar
	-- edit mode: category controls and the Add item / New category buttons
	-- Edit: a pencil (a tick while editing, to finish)
	local editBtn = Button(page, "", 28, 22)
	editBtn:SetPoint("BOTTOMLEFT", 0, 4)
	editBtn.icon = editBtn:CreateTexture(nil, "OVERLAY")
	editBtn.icon:SetSize(16, 16)
	editBtn.icon:SetPoint("CENTER", 0, 0)
	editBtn:SetScript("OnClick", function()
		UI.ToggleEditMode()
	end)
	editBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(UI.editMode and "Done editing" or "Edit", 1, 1, 1)
		GameTooltip:AddLine("Shows the add, rename, move and delete buttons on category headers and the edit and remove buttons on items, and enables + Item and + Category. Clicking an item opens its editor only in edit mode.", nil, nil, nil, true)
		GameTooltip:AddLine("In edit mode, drag an item onto a category to move it there, or onto another item to put it above that one.", 0.4, 0.8, 1, true)
		GameTooltip:Show()
	end)
	editBtn:SetScript("OnLeave", GameTooltip_Hide)
	U.P.editBtn = editBtn
	local addItem = Button(page, "+ Item", 64, 22)
	addItem:SetPoint("LEFT", editBtn, "RIGHT", 4, 0)
	addItem:SetScript("OnClick", function()
		UI.OpenBrowser()
	end)
	addItem:SetScript("OnReceiveDrag", function()
		UI.HandleCursorItemDrop()
	end)
	addItem:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Add an item", 1, 1, 1)
		if not UI.editMode then
			GameTooltip:AddLine("Click Edit first.", 1, 0.82, 0, true)
		end
		GameTooltip:AddLine("Search every known consumable by name and add it. You can also add one by hand from there.", nil, nil, nil, true)
		GameTooltip:AddLine("Tip: you can also drag an item from your bags onto the list.", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	addItem:SetScript("OnLeave", GameTooltip_Hide)

	addItem:SetMotionScriptsWhileDisabled(true) -- (its tooltip says to click Edit)
	U.P.addItem = addItem
	local addCat = Button(page, "+ Category", 84, 22)
	addCat:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("New category", 1, 1, 1)
		if not UI.editMode then
			GameTooltip:AddLine("Click Edit first.", 1, 0.82, 0, true)
		end
		GameTooltip:AddLine("Make your own category, then drag items into it in edit mode.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	addCat:SetScript("OnLeave", GameTooltip_Hide)
	addCat:SetMotionScriptsWhileDisabled(true)
	U.P.addCat = addCat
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
	local hideEmpty = Check(page, "Hide empty categories", function(on)
		ns.db.settings.hideEmptyCats = on or nil
		UI.Refresh()
	end, "Categories with nothing to show aren't listed (in edit mode they stay, so you can drag items into them).")
	-- the two stacked, small
	for _, c in ipairs({ hide, hideEmpty }) do
		c:SetSize(16, 16)
		c:SetHitRectInsets(0, -((c.label:GetStringWidth() or 100) + 4), 0, 0)
	end
	hideEmpty:SetPoint("TOPLEFT", hide, "BOTTOMLEFT", 0, 1)
	U.P.hideEmpty = hideEmpty
	revertAll:SetPoint("LEFT", addCat, "RIGHT", 4, 0)
	hide:SetPoint("BOTTOMLEFT", addCat, "RIGHT", 6, 0)
	U.P.hideCheck = hide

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
	U.P.send = send

	-- between the footer buttons and Send: cut short rather than run over them
	U.P.summary = Text(page, "GameFontHighlightSmall", "")
	U.P.summary:SetPoint("RIGHT", send, "LEFT", -10, 0)
	U.P.summary:SetPoint("LEFT", hide.label or hide, "RIGHT", 12, 0)
	U.P.summary:SetJustifyH("RIGHT")
	U.P.summary:SetWordWrap(false)
end

-- Edit mode is per session and starts off, so the list can't be rearranged by accident.
function UI.SetScale(v)
	v = math.floor(math.max(UI.MIN_SCALE, math.min(UI.MAX_SCALE, v)) * 10 + 0.5) / 10
	ns.db.settings.uiScale = v
	UI.ApplyScale()
	UI.Refresh()
end
UI.SetFontScale = UI.SetScale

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
	U.P.view:SetText(raid and ("|cff66bbff" .. raidInfo.name .. "|r  v") or (all and "|cffffd100All consumables|r  v") or "General  v")
	-- Send names what it sends for (the shared raid pick when this is the General list)
	local sendFor = ns.RaidByKey(raid or UI.ActiveRaid())
	U.P.send:SetText(sendFor and ("Send to Auctionator: " .. (sendFor.short or sendFor.name)) or "Send to Auctionator")
	local raidsOn = ns.GroupEnabled("RAID")
	U.P.raidLabel:SetShown(not raid and raidsOn)
	for key, c in pairs(U.P.raidChecks) do
		c:SetShown(not raid and raidsOn)
		c:SetChecked(s.raidFilter[key] and true or false)
	end
	-- Reset to General: in edit mode, in the footer
	local showRevert = raid ~= nil and UI.editMode and true or false
	U.P.revertAll:SetShown(showRevert)
	U.P.hideCheck:ClearAllPoints()
	U.P.hideCheck:SetPoint("BOTTOMLEFT", showRevert and U.P.revertAll or U.P.addCat, "RIGHT", 6, 0)
	U.P.overrideInfo:SetShown(raid ~= nil)
	U.P.resetIcon:SetShown(raid ~= nil and ns.CountRaidOverrides(specKey, raid) > 0)
	if raid then
		local n = ns.CountRaidOverrides(specKey, raid)
		U.P.revertAll:SetEnabled(n > 0)
		U.P.overrideInfo:SetText(n > 0 and string.format("|cff66bbff%d %s from General|r", n, n == 1 and "change" or "changes")
			or "Same as General")
		local w = U.P.overrideInfo:GetStringWidth() or 0
		U.P.resetIcon:ClearAllPoints()
		U.P.resetIcon:SetPoint("LEFT", U.P.overrideInfo, "LEFT", math.min(w, (U.P.overrideInfo:GetWidth() or w)) + 4, 0)
	end
	U.P.hideCheck:SetChecked(s.hideDisabled)
	U.P.hideEmpty:SetChecked(s.hideEmptyCats == true)
	U.P.editBtn.icon:SetTexture(UI.editMode and "Interface\\Buttons\\UI-CheckBox-Check"
		or "Interface\\Buttons\\UI-GuildButton-PublicNote-Up")
	if UI.editMode then
		U.P.editBtn:LockHighlight()
	else
		U.P.editBtn:UnlockHighlight()
	end
	U.P.addItem:SetEnabled(UI.editMode and true or false)
	U.P.addCat:SetEnabled(UI.editMode and true or false)
	local anyOpen = false
	for _, c in ipairs(ns.db.categories) do
		anyOpen = anyOpen or not ns.db.collapsed[c.key]
	end
	U.P.fold:SetText(anyOpen and "Collapse all" or "Expand all")
	U.P.send:SetEnabled(ns.AuctionatorAvailable() and true or false)

	local rows = ns.BuildPlan(specKey, raid and { raid = raid } or (all and { all = true }) or nil)
	U.P.rows = rows
	local byCat = {}
	for _, def in ipairs(rows) do
		byCat[def.cat] = byCat[def.cat] or {}
		table.insert(byCat[def.cat], def)
	end

	U.P.filter.updateCats()
	local filtering = UI.FilterActive("prepare")
	local list = U.P.list
	list:Begin()
	local shownAny = false
	for _, cat in ipairs(ns.db.categories) do
		local items = byCat[cat.key] or {}
		if cat.key == "CAMP" and not ns.CampShown() then
			items = nil -- Camp is off (Settings > General)
		elseif filtering then
			local kept = {}
			for _, def in ipairs(items) do
				if UI.FilterMatch("prepare", def.displayName or def.name, cat.key) then
					kept[#kept + 1] = def
				end
			end
			items = kept
		end
		-- categories with nothing matching (and Camp when it's off) aren't shown; "Hide empty
		-- categories": nor ones with nothing to show (in edit mode they stay, to drag into)
		local hideEmpty = false
		if items ~= nil and s.hideEmptyCats and not UI.editMode then
			local visible = 0
			for _, def in ipairs(items) do
				if all or not (s.hideDisabled and not def.on) then
					visible = visible + 1
				end
			end
			hideEmpty = visible == 0
		end
		if items ~= nil and not (filtering and #items == 0) and not hideEmpty then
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
					-- General list: an item limited to some raids is greyed, with where it's used
					local limited = not def.raidView and ns.RaidLimitText(def, true)
					if limited then
						name = name .. " |cffffaa33(" .. limited .. " only)|r"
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
					if def.yieldTo then
						name = name .. " |cff888888(" .. def.yieldTo .. " here)|r"
					end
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
					row.plan:SetText(def.coveredBy and ("|cff66bbffCovered by " .. def.coveredBy .. "|r") or ns.ModeSummary(def))
					local active = def.on and def.applies
					row:SetAlpha(active and (limited and 0.65 or 1) or 0.45)
					row.have:SetText((active and (def.have > 0 and "|cffffffff" or "|cff888888") or "|cffaaaaaa") .. def.have .. "|r")
					if def.alts and UI.altOpen[def.key] then
						local top = def.topID or def.id
						-- the cheapest version on the Auction House (Auctionator prices)
						local cheapest, cheapestPrice
						for _, altID in ipairs(def.alts) do
							local p = ns.PricesAvailable() and not ns.IsSoulbound(altID) and ns.ItemPrice(altID)
							if p and (not cheapestPrice or p < cheapestPrice) then
								cheapest, cheapestPrice = altID, p
							end
						end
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
							local cost = ""
							if price then
								cost = "   " .. ns.FormatMoney(price)
								if (def.need or 0) > 0 then
									cost = cost .. string.format(" |cff888888(%s for %d)|r", ns.FormatMoney(price * def.need), def.need)
								end
								if altID == cheapest and #def.alts > 1 then
									cost = cost .. " |cff55ff55cheapest|r"
								end
							end
							ar.info:SetText(string.format("%s%d in bags|r%s", have > 0 and "|cffffffff" or "|cff888888", have, cost))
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
					or "Empty - drag an item here, or use + Item (in edit mode).")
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
	U.P.summary:SetText(summary)
end

U.deathCount = deathCount
