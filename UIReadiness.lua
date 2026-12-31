local _, ns = ...
local UI = ns.UI
local U = UI._
local issecretvalue = issecretvalue or function()
	return false
end
local ROW_H = U.ROW_H
local TEX = U.TEX
local Button = U.Button
local IconButton = U.IconButton
local Text = U.Text
local OpenMenu = U.OpenMenu
local FilterBar = U.FilterBar
local CreateList = U.CreateList
local SetConflictIcon = U.SetConflictIcon
local AddItemHover = U.AddItemHover
local FitItemHover = U.FitItemHover
local InsertLink = U.InsertLink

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
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:SetScript("OnClick", function(self, button)
		if IsShiftKeyDown() then
			InsertLink(self.def)
			return
		end
		local def, raid = self.def, UI.ReadyRaid()
		if button == "RightButton" and def and raid then
			local r = ns.RaidByKey(raid)
			OpenMenu(self, function(_, root)
				root:CreateTitle(def.displayName or def.name)
				root:CreateButton("Untick for " .. (r and r.name or raid), function()
					ns.SetRaidFields(UI.GetViewSpec(), raid, def.key, { on = false })
					ns.Print("Unticked %s for %s.", def.displayName or def.name, r and r.name or raid)
					UI.Refresh()
				end)
			end)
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

	local note = Text(page, "GameFontDisableSmall", "Counts include bags, bank (open it once to update), mail and your other characters. Right-click an item to untick it for this raid.")
	note:SetPoint("BOTTOMLEFT", 2, 10)
	note:SetPoint("BOTTOMRIGHT", -170, 10)
	note:SetJustifyH("LEFT")
	-- untick everything ticked only for this raid (back to the General list's picks)
	R.raidOnlyBtn = Button(page, "", 164, 20)
	R.raidOnlyBtn:SetPoint("BOTTOMRIGHT", -2, 6)
	R.raidOnlyBtn:SetScript("OnClick", function(self)
		local raid, spec = UI.ReadyRaid(), UI.GetViewSpec()
		local keys = self.keys or {}
		local r = ns.RaidByKey(raid)
		UI.Confirm(string.format("Untick the %d items ticked only for %s?\nYour General list's picks stay.", #keys, r and r.name or raid), function()
			for _, key in ipairs(keys) do
				ns.SetRaidFields(spec, raid, key, { on = false })
			end
			ns.Print("Unticked %d items for %s.", #keys, r and r.name or raid)
			UI.Refresh()
		end)
	end)
	R.raidOnlyBtn:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Ticked only for this raid", 1, 1, 1)
		GameTooltip:AddLine("Items marked |cff66bbff*|r are ticked in this raid's list but not in General (for example from Coverage). This unticks them for this raid.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	R.raidOnlyBtn:SetScript("OnLeave", GameTooltip_Hide)
	R.raidOnlyBtn:Hide()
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
		header.bosses:SetText(U.deathCount(r.deaths))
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
		local raidOnlyKeys = {}
		for _, def in ipairs(r.items) do
			if def.overridden and def.overridden.on == true and not def.generalOn then
				raidOnlyKeys[#raidOnlyKeys + 1] = def.key
			end
		end
		R.raidOnlyBtn.keys = raidOnlyKeys
		R.raidOnlyBtn:SetText(string.format("Untick %d raid-only", #raidOnlyKeys))
		R.raidOnlyBtn:SetShown(#raidOnlyKeys > 0 and not raid.activity)
		local shown = 0
		for _, def in ipairs(r.items) do
			if UI.FilterMatch("ready", def.displayName or def.name, def.cat) then
			shown = shown + 1
			local row = list:Acquire("ready", CreateReadyRow, ROW_H)
			row.def = def
			row.status:SetTexture(def.readyState == "full" and TEX.ready or (def.readyState == "partial" and TEX.waiting or TEX.notReady))
			row.icon:SetTexture(ns.ItemIcon(def))
			row.lock:SetShown(def.id and ns.IsSoulbound(def.id) or false)
			-- ticked only in this raid's list (unticked in General)
			local raidOnly = def.overridden and def.overridden.on == true and not def.generalOn
			row.name:SetText((raidOnly and "|cff66bbff*|r " or "") .. ns.ItemQualityColor(def) .. def.displayName .. "|r"
				.. (raidOnly and " |cff66bbff(this raid only)|r" or ""))
			SetConflictIcon(row, def, row.name)
			FitItemHover(row)
			row.count:SetText(string.format("%s%d|r / %d", def.short == 0 and "|cff55ff55" or (def.have > 0 and "|cffffcc44" or "|cffff5555"), def.have, def.need))
			local price = ns.ItemPrice(def.id)
			local cost = price and def.short > 0 and ("  |cffaaaaaa" .. ns.FormatMoney(price * def.short) .. "|r") or ""
			local tool = ns.MissingTool(def)
			row.missing:SetText(def.short > 0 and string.format("|cffff7777need %d more|r%s", def.short, cost)
				or (tool and ("|cffff7777needs " .. tool .. "|r"))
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
