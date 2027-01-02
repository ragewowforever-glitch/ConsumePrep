local _, ns = ...
local UI = ns.UI
local U = UI._
local TEX = U.TEX
local Button = U.Button
local IconButton = U.IconButton
local Text = U.Text
local Check = U.Check
local EditBox = U.EditBox
local Slider = U.Slider
local Panel = U.Panel
local OpenMenu = U.OpenMenu

-------------------------------------------------------------------------------------------
-- Import / Export page
-------------------------------------------------------------------------------------------
local I = {}

function UI.BuildImportPage(page)
	local help = Text(page, "GameFontHighlightSmall",
		"Paste a setup someone shared (Export setup), or a plain list: one item per line, amounts optional, [brackets] or # for a category.\n" ..
		"|cffaaaaaaExamples:|r  12x Major Mana Potion   |   Flask of the Titans, 2   |   item:13457 5   |   shift-clicked [item links]   |   [My Raid Stuff]")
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
		local text = eb:GetText()
		if ns.LooksLikeWowSims(text) then
			local r, unknown = ns.ImportWowSims(specKey, text)
			if r then
				ns.Print("WoWSims export applied to %s: %d consumables (%d ticked, %d now alternatives)%s.", ns.SpecLabel(specKey),
					r.found, r.on, r.off, r.unknown > 0 and string.format(", |cffff9900%d not in ConsumePrep|r", r.unknown) or "")
			else
				ns.Print("No consumables ConsumePrep knows were found in that WoWSims export (%d unknown).", unknown or 0)
			end
			UI.SelectTab(1)
			return
		end
		local stats = ns.ImportText(specKey, text, I.replace:GetChecked())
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
	-- one format to share a setup; the shopping list is plain text for anything else
	local exportCSV = Button(page, "Export setup", 120, 24)
	exportCSV:SetPoint("BOTTOMLEFT", 0, 34)
	local exportShop = Button(page, "Copy shopping list", 140, 24)
	exportShop:SetPoint("LEFT", exportCSV, "RIGHT", 4, 0)
	exportShop:SetScript("OnClick", function()
		eb:SetText(ns.ExportText(UI.GetViewSpec(), true))
		eb:HighlightText()
		eb:SetFocus()
	end)
	exportCSV:SetScript("OnClick", function()
		eb:SetText(ns.ExportCSV(UI.GetViewSpec()))
		eb:HighlightText()
		eb:SetFocus()
	end)
	exportCSV:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Export setup", 1, 1, 1)
		GameTooltip:AddLine("Your whole list for this spec: categories, order, ticks, amounts and per-raid changes. Copy it (Ctrl+C) and share it; pasting it back here and clicking Import restores it.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	exportCSV:SetScript("OnLeave", GameTooltip_Hide)
	local share = Button(page, "Share in chat", 120, 24)
	share:SetPoint("LEFT", exportShop, "RIGHT", 4, 0)
	share:SetScript("OnClick", function()
		ns.Share.ToChat(UI.GetViewSpec())
	end)
	share:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Share in chat", 1, 1, 1)
		GameTooltip:AddLine("Puts a link to this spec's setup in your chat box. Players with ConsumePrep can click it to import it (you need to be online). Others just see the text. Also |cff66bbff/cprep share|r.", nil, nil, nil, true)
		GameTooltip:Show()
	end)
	share:SetScript("OnLeave", GameTooltip_Hide)
end

-------------------------------------------------------------------------------------------
-- Settings page
-------------------------------------------------------------------------------------------
U.S = {}

-- Settings: a sidebar of sections on the left, the chosen section on the right.
UI.SETTINGS_SECTIONS = {
	{ key = "general", name = "General", icon = "Interface\\Icons\\INV_Misc_Book_09",
		desc = "What you play, what you prepare for, and which profile you use." },
	{ key = "planning", name = "Planning", icon = "Interface\\Icons\\INV_Potion_54",
		desc = "How amounts are worked out, what counts as yours, and what's listed." },
	{ key = "look", name = "Look & feel", icon = "Interface\\Icons\\INV_Misc_Gear_01",
		desc = "Size of the window, the buff tracker and the minimap button." },
	{ key = "alerts", name = "Notifications", icon = "Interface\\Icons\\Spell_Holy_SurgeOfLight",
		desc = "What ConsumePrep tells you, and when." },
	{ key = "usage", name = "Usage log", icon = "Interface\\Icons\\INV_Misc_Note_05",
		desc = "What you used on your last raid nights, counted from your bags." },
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
		U.S.updaters[#U.S.updaters + 1] = function()
			c:SetChecked(getter() and true or false)
		end
		return c, cur
	end
	U.S.layouts[#U.S.layouts + 1] = L
	return L
end

function UI.BuildSettingsPage(outer)
	U.S.updaters, U.S.layouts, U.S.sections, U.S.nav = {}, {}, {}, {}
	UI.settingsSections = U.S.sections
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
		U.S.nav[sec.key] = b
	end
	local navVersion = Text(nav, "GameFontDisableSmall", "")
	navVersion:SetPoint("BOTTOMLEFT", 12, 10)
	navVersion:SetPoint("RIGHT", nav, "RIGHT", -8, 0)
	navVersion:SetWordWrap(false)
	U.S.updaters[#U.S.updaters + 1] = function()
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
		U.S.sections[key] = f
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
			U.S.updaters[#U.S.updaters + 1] = function()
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
		L.check("Camp (campfires and camp objects)", setting("showCamp", function()
			UI.Refresh()
		end), "WoW Forever camping: campfire kits and the camp objects your professions make. Off, the Camp category is hidden.")

		L.heading("Profile")
		cur = L.line(30)
		local prof = Button(L.body, "", 190, 22)
		prof:SetPoint("TOPLEFT", 4, cur)
		prof:SetScript("OnClick", function(self)
			UI.OpenProfileMenu(self)
		end)
		U.S.updaters[#U.S.updaters + 1] = function()
			prof:SetText(ns.CurrentProfile() .. "  v")
		end
		local reset = Button(L.body, "Reset...", 100, 22)
		reset:SetPoint("LEFT", prof, "RIGHT", 8, 0)
		reset:SetScript("OnClick", function(self)
			UI.OpenResetMenu(self)
		end)
		L.note("A profile holds your lists for every spec, raid changes, categories, custom items and planning settings.", 16)
		L.note("Each character starts with its own profile (a copy of Default) and remembers the one you pick. Bag, bank and alt counts are shared by all profiles.", 16)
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
		U.S.updaters[#U.S.updaters + 1] = function()
			s:SetValueSilent(st().buffer)
			val:SetText(string.format("%d%%", st().buffer))
		end
		L.note("Extra on top of every computed amount, in case a fight runs long.")

		L.heading("What counts as mine")
		L.check("Subtract what I already own from the shopping list", setting("subtractOwned"))
		L.check("Count my bank and mailbox", setting("countBank"), "Remembered after you open your bank or mailbox once. Mail you send to one of your characters counts in its mailbox.")
		L.check("Count items on my other characters", setting("countAlts"), "Their bags, bank and mail as ConsumePrep last saw them when you played them (no other addon needed). With Syndicator / Baganator installed, both are combined: each character counts once, with the higher count.")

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
		U.S.updaters[#U.S.updaters + 1] = function()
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
		-- filled in right away, and again whenever the page is opened (a profile may differ)
		showScale()
		L.body:HookScript("OnShow", showScale)

		L.check("Show ConsumePrep stats next to the character sheet", function()
			return ns.db.settings.charStats ~= false
		end, function(on)
			ns.db.settings.charStats = on and true or false
			if UI.RefreshCharStats then
				UI.RefreshCharStats()
			end
		end, "Press C: your stats without buffs and with your plan (your spec, the raid you picked), next to the game's character sheet.")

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
			U.S.updaters[#U.S.updaters + 1] = function()
				local mode = st().trackerShow or "always"
				for _, m in ipairs(modes) do
					if m.key == mode then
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
		L.heading("Raid night")
		L.check("On a ready check, tell me what I'm missing", setting("readyCheckSelf"), "Prints what's missing or running out in chat. Click the tracker for Use buttons.")
		L.check("Warn me 3 minutes before a buff runs out", setting("expiryWarn"), "Flasks, elixirs, food and weapon buffs, in instances and groups, out of combat. Once per buff.")
		do -- when I start a ready check
			local c2 = L.line(28)
			local t = Text(L.body, "GameFontHighlightSmall", "When I start a ready check")
			t:SetPoint("TOPLEFT", 6, c2 - 6)
			local modes = {
				{ key = "me", name = "Tell me who's missing buffs" },
				{ key = "group", name = "Post it to raid or party" },
				{ key = "off", name = "Nothing" },
			}
			local b = Button(L.body, "", 210, 22)
			b:SetPoint("TOPLEFT", 180, c2)
			b:SetScript("OnClick", function(self)
				OpenMenu(self, function(_, root)
					for _, m in ipairs(modes) do
						root:CreateRadio(m.name, function()
							return (st().readyCheckReport or "group") == m.key
						end, function()
							st().readyCheckReport = m.key
							UI.RefreshSettings()
						end)
					end
				end)
			end)
			U.S.updaters[#U.S.updaters + 1] = function()
				local mode = st().readyCheckReport or "group"
				for _, m in ipairs(modes) do
					if m.key == mode then
						b:SetText(m.name .. "  v")
					end
				end
			end
		end
		L.note("Who has no flask, elixir or food: Check > Raid > |cffffd100Report to group|r, or |cff66bbff/cprep report|r.")
		L.heading("Pop-ups")
		L.check("Tell me when I level into new consumables", setting("levelNotify"), "After a level up, a note lists what's new for you (e.g. Greater Healing Potion at 21). Dismiss it once seen.")
		L.check("Show what's new after an update", function()
			return st().whatsNewPopup ~= false
		end, function(on)
			st().whatsNewPopup = on
		end, "A short list of new features the first time you log in after ConsumePrep updates.")
		L.check("Tell me when a newer version is out", setting("updateNotice"), "Learned from guild and group members who run a newer ConsumePrep: one chat line per session and a small green arrow next to the title. Update it in the CurseForge app.")
		L.check("Show the tutorial next time I open ConsumePrep", function()
			return not ns.db.tutorialDone
		end, function(on)
			ns.db.tutorialDone = not on
		end, "A short guided tour of the window.")
	end

	---------------------------------------------------------------- Usage log
	do
		local L = SettingsBody(section("usage").area)
		L.heading("Your last nights")
		L.check("Log what I use in raids and dungeons", setting("usageLog"), "Counted from your bags while you're inside (not while trading, at a vendor or the mailbox). Kept for your last 30 nights.")
		local cur = L.line(200)
		local text = Text(L.body, "GameFontHighlightSmall", "")
		text:SetPoint("TOPLEFT", 6, cur - 2)
		text:SetPoint("RIGHT", L.body, "RIGHT", -6, 0)
		text:SetJustifyH("LEFT")
		text:SetWordWrap(true)
		local clear = Button(L.body, "Clear the log", 110, 20)
		clear:SetPoint("TOPLEFT", 6, L.line(26) - 2)
		clear:SetScript("OnClick", function()
			UI.Confirm("Clear the usage log for this character?", function()
				ns.Raid.ClearLog()
				UI.RefreshSettings()
			end)
		end)
		U.S.updaters[#U.S.updaters + 1] = function()
			local lines = ns.Raid and ns.Raid.SessionLines(8) or {}
			text:SetText(#lines > 0 and table.concat(lines, "\n\n")
				or "|cff888888Nothing logged yet. What leaves your bags inside a raid or dungeon shows up here, one line per night.|r")
		end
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
		U.S.updaters[#U.S.updaters + 1] = function()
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
		U.S.updaters[#U.S.updaters + 1] = function()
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
		U.S.updaters[#U.S.updaters + 1] = function()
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
		U.S.updaters[#U.S.updaters + 1] = function()
			local v = ns.VersionKey(ns.AddonVersion())
			ver:SetText(v and ("Version " .. v) or ("Development copy (" .. tostring(ns.CurrentVersionKey()) .. ")"))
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
		U.S.status = Text(L.body, "GameFontHighlightSmall", "")
		U.S.status:SetPoint("TOPLEFT", 6, cur)
		U.S.status:SetPoint("RIGHT", L.body, "RIGHT", -6, 0)
		U.S.status:SetJustifyH("LEFT")
		U.S.status:SetSpacing(3)
		U.S.statusLayout = L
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
	if not (U.S.sections and U.S.sections[key]) then
		key = "general"
	end
	ns.db.lastSettingsTab = key
	for k, f in pairs(U.S.sections or {}) do
		f:SetShown(k == key)
	end
	for k, b in pairs(U.S.nav or {}) do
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
	if U.F then
		U.F:ClearAllPoints()
		U.F:SetPoint("CENTER")
		U.F:SetSize(780, 600)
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
	for _, fn in ipairs(U.S.updaters) do
		fn()
	end
	local function yes(v)
		return v and "|cff55ff55found|r" or "|cffff5555not loaded|r"
	end
	local syn = Syndicator and Syndicator.API and true
	U.S.status:SetText(
		"Integrations\n" ..
		"  Auctionator: " .. yes(ns.AuctionatorAvailable()) .. "  - shopping lists with quantities\n" ..
		"  Syndicator: " .. yes(syn) .. "  - counts on alts (installed with Baganator)\n" ..
		"  SharedForeverUI2 item catalog: " .. yes(_G.SharedForeverUI2_ItemCatalogNames) .. "  - resolves typed names to item IDs on import\n" ..
		"Your professions: |cffffffff" .. UI.ProfessionList() .. "|r\n\n" ..
		"|cffaaaaaaBag and bank counts work without any bag addon.|r")
	if U.S.statusLayout then
		U.S.statusLayout.extra = (U.S.status:GetStringHeight() or 0)
	end
	for _, L in ipairs(U.S.layouts or {}) do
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
