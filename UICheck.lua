local _, ns = ...
local UI = ns.UI
local U = UI._
local ROW_H = U.ROW_H
local TEX = U.TEX
local Button = U.Button
local Text = U.Text
local OpenMenu = U.OpenMenu
local FilterBar = U.FilterBar
local classColored = U.classColored
local CreateList = U.CreateList
local AddItemHover = U.AddItemHover
local FitItemHover = U.FitItemHover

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
		b:SetFrameLevel(math.min(9000, ((U.F and U.F:GetFrameLevel()) or 1) + 60))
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
	if not U.F or not U.F:IsShown() or ns.db.lastTab ~= 3 or C.view ~= "me" or not C.meRows then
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
					GameTooltip:AddDoubleLine(b.name, fmtTime(ns.TimeLeft(b)), 1, 1, 1, 0.7, 0.7, 0.7)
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
	C.ready = Button(page, "Ready check", 100, 22)
	C.ready:SetPoint("RIGHT", C.report, "LEFT", -6, 0)
	C.ready:SetScript("OnClick", function()
		ns.Raid.StartReadyCheck()
	end)
	C.ready:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Ready check", 1, 1, 1)
		local mode = ns.db.settings.readyCheckReport or "group"
		local after = mode == "group" and "a second later who has no flask, elixir or food is posted to the group"
			or mode == "me" and "a second later you see who has no flask, elixir or food"
			or "no buff report follows (Settings > Notifications)"
		GameTooltip:AddLine("Starts WoW's ready check; " .. after .. ".", nil, nil, nil, true)
		if not ns.Raid.CanReadyCheck() then
			GameTooltip:AddLine("Only the raid leader or an assist can start one.", 1, 0.4, 0.4, true)
		end
		GameTooltip:Show()
	end)
	C.ready:SetScript("OnLeave", GameTooltip_Hide)
	-- raid view: the "When I start a ready check" setting, as a quick checkbox
	C.postReport = U.Check(page, "Post the buff report after my ready check", function(on)
		ns.db.settings.readyCheckReport = on and "group" or "me"
		if UI.RefreshSettings then
			UI.RefreshSettings()
		end
	end, "When you start a ready check, who has no flask, elixir or food is posted to raid/party chat a second later. Unticked: only you see it. Settings > Notifications can also switch it off.")
	C.postReport:SetPoint("BOTTOMLEFT", 0, 2)
	C.footer = Text(page, "GameFontDisableSmall", "")
	C.footer:SetPoint("BOTTOMLEFT", 2, 8)
	C.footer:SetPoint("RIGHT", C.ready, "LEFT", -10, 0)
end

local checkRaidKey = function()
	return ns.CheckRaidKey()
end

function UI.RefreshCheck()
	local isMe = C.view == "me"
	-- the selected view is highlighted, like the main tabs (not greyed out)
	U.markButton(C.meBtn, isMe)
	U.markButton(C.raidBtn, not isMe)
	C.meList:SetShown(isMe)
	C.raidList:SetShown(not isMe)
	C.report:SetShown(not isMe)
	C.ready:SetShown(not isMe)
	C.postReport:SetShown(not isMe)
	C.postReport:SetChecked((ns.db.settings.readyCheckReport or "group") == "group")
	C.footer:SetShown(isMe)
	C.ready:SetEnabled(ns.Raid.CanReadyCheck())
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
			elseif e.status == "missing" and ns.MissingTool(e.use or e.used[1]) then
				missing = missing + 1
				row.state:SetText(string.format("|cffffcc44Missing|r - |cffff5555needs %s in your bags|r", ns.MissingTool(e.use or e.used[1])))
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
		-- class buffs your group can give you
		local cbs = ns.ClassBuffs.Expected(specKey)
		if #cbs > 0 then
			local head = list:Acquire("cbhead", function(parent)
				local r = CreateFrame("Frame", nil, parent)
				r.text = Text(r, "GameFontNormal", "")
				r.text:SetPoint("BOTTOMLEFT", 8, 3)
				return r
			end, 26)
			head.text:SetText("Class buffs from your group")
			for _, cb in ipairs(cbs) do
				local row = list:Acquire("me", CreateMeRow, 26)
				row.entry = nil
				row.status:SetTexture(cb.status == "active" and STATUS_TEX.active or cb.status == "missing" and STATUS_TEX.none or STATUS_TEX.expiring)
				row.icon:SetTexture(cb.healthstone and 135230 or ns.ClassBuffs.Icon(cb.buff))
				row.name:SetText(ns.ClassBuffs.Label(cb))
				FitItemHover(row)
				local who = table.concat(cb.from, ", ")
				if cb.status == "active" then
					row.state:SetText("|cff55ff55Active|r" .. (cb.remaining and ("  |cffaaaaaa" .. fmtTime(cb.remaining) .. "|r") or "")
						.. (cb.count and string.format("  |cffaaaaaa(%d in bags)|r", cb.count) or ""))
				elseif cb.status == "missing" then
					row.state:SetText("|cffffcc44Missing|r - ask |cffffffff" .. who .. "|r" .. (cb.buff and cb.buff.talent and " |cff888888(if talented)|r" or ""))
				else
					row.state:SetText("|cff888888Can't be read in combat|r")
				end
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
		C.status:SetText(string.format("%d players  |  flask: |cffffffff%d/%d|r   food: |cffffffff%d/%d|r  |  |cff888888hover a player for details; only players near you can be checked|r", #group, flasked, counted, fed, counted))
	end
end

local raidRefreshQueued = false
function UI.OnBuffsChanged(unit)
	if U.F and U.F:IsShown() and ns.db.lastTab == 3 then
		if C.view == "me" then
			if unit and unit ~= "player" then
				return
			end
			ns.RequestRefresh()
			return
		end
		-- raid view: other players' buffs change all the time; redraw at most once a second,
		-- and only the Check tab
		if not raidRefreshQueued then
			raidRefreshQueued = true
			C_Timer.After(1, function()
				raidRefreshQueued = false
				if U.F:IsShown() and ns.db.lastTab == 3 and C.view ~= "me" then
					UI.RefreshCheck()
				end
			end)
		end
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
	if U.F and U.F:IsShown() and ns.db.lastTab == 3 then
		C.status:SetText("|cffff9900In combat - buffs can't be read until combat ends.|r")
	end
end

function UI.OnCombatEnd()
	ns.RequestRefresh()
end
