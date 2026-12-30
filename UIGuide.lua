local _, ns = ...
local UI = ns.UI
local U = UI._
local Button = U.Button
local Text = U.Text
local Panel = U.Panel
local OpenMenu = U.OpenMenu
local CreateList = U.CreateList
local AddItemHover = U.AddItemHover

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
		local wsPicks = ns.WowSimsGuidePicks(GD.raidKey, UI.GetViewSpec())
		if #wsPicks > 0 then
			h = list:Acquire("heading", CreateGuideHeading, 28)
			h.text:SetText("WoWSims picks for " .. ns.SpecLabel(UI.GetViewSpec()) .. "  |cff888888(what the simulator uses)|r")
			for _, p in ipairs(wsPicks) do
				addPick(list, p)
			end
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
		local sourceKeys = {}
		for _, key in ipairs(guide.sources) do
			sourceKeys[#sourceKeys + 1] = key
		end
		if #wsPicks > 0 then
			sourceKeys[#sourceKeys + 1] = "WOWSIMS"
		end
		for _, key in ipairs(sourceKeys) do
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
