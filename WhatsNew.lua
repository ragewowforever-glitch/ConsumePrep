local _, ns = ...

-- Release notes shown once after an update ("What's new" window), newest first.
-- Written for players: what the change lets you do, not how it was built.
ns.WHATS_NEW = {
	{
		version = "0.9.3",
		date = "2 Jan 2027",
		items = {
			{ "A profile for each character",
				"Each character now has its own profile, named after it and copied from |cffffd100Default|r. Picking |cffffd100Leveling|r on an alt no longer hides the raids on your main. To share one setup again, pick it under |cffffd100Settings > General > Profile|r." },
		},
	},
	{
		version = "0.9.2",
		date = "1 Jan 2027",
		items = {
			{ "Made for leveling too",
				"|cffffd100Coverage|r now suggests consumables for your level from the whole item database: scrolls, leveling food, lower-rank elixirs, spell oils and poisons. Click one to add it to your list." },
			{ "Better item browser",
				"|cffffd100Up to my level|r is on by default, a new |cffffd100Slot|r filter shows e.g. only Stamina elixirs, and the item name shows its tooltip." },
		},
	},
	{
		version = "0.9.1",
		date = "31 Dec 2026",
		items = {
			{ "Tidy up a raid's list",
				"On |cffffd100Readiness|r, items ticked only for that raid are marked |cff66bbff*|r. Right-click one to untick it, or untick them all at once. On |cffffd100Prepare|r, the small reset icon next to \"changes from General\" puts the raid back on your General list." },
			{ "Simpler bottom bar",
				"|cffffd100Edit|r is a pencil (a tick while editing), with |cffffd100+ Item|r and |cffffd100+ Category|r next to it. New: |cffffd100Hide empty categories|r." },
		},
	},
	{
		version = "0.9.0",
		date = "31 Dec 2026",
		items = {
			{ "A new Coverage tab",
				"Your slots in a list on the left (|cffffd100For your spec|r and |cffffd100Others|r), ranked by how much they matter. Pick one to see every consumable for it, what it does and how many you have, and click to tick it. A bar shows how covered you are." },
			{ "Weapons per hand",
				"Dual wielding? The weapon slot has |cffffd100Main hand|r and |cffffd100Off hand|r tabs: put a stone on one hand or both, and the amount to buy follows." },
			{ "Fewer, tidier slots",
				"Food is grouped by stat, the spell schools share one slot, Chili, Gift of Arthas and +1 damage are |cffffd100Extras|r, alcohol sits under Stamina, and Brute Force under the stats it gives. Stacking with a group buff shows in green." },
			{ "Character sheet",
				"A |cffffd100ConsumePrep|r tab below the character sheet shows or hides your stats panel, which no longer covers the sheet's side tabs." },
		},
	},
	{
		version = "0.8.3",
		date = "31 Dec 2026",
		items = {
			{ "Resistance potions anywhere",
				"Fire and Nature Protection Potions and Juju Ember work in every raid now. They start ticked in the raids that need them (fire in Onyxia, nature in Barrow Deeps and Hyjal); tick them in any other raid's list. Only the Natural flasks stay limited, because they only work in Barrow Deeps and Hyjal." },
		},
	},
	{
		version = "0.8.2",
		date = "31 Dec 2026",
		items = {
			{ "Flasks in every raid",
				"Flask of the Titans, Distilled Wisdom, Supreme Power and Chromatic Resistance are no longer Onyxia only. In Barrow Deeps and Hyjal your Natural flask still wins; tick another one in that raid's list to use it there instead." },
			{ "Clearer raid limits",
				"Items planned only for some raids are greyed in the General list and say where, like |cffffaa33(Ony only)|r." },
			{ "Raid check timers",
				"In a raid, your own row in |cffffd100Check|r now updates as soon as you eat or drink." },
		},
	},
	{
		version = "0.8.0",
		date = "30 Dec 2026",
		items = {
			{ "Class buffs",
				"|cffffd100Check|r shows the buffs your group can give you (Fortitude, Arcane Intellect, blessings...) and who to ask, and the ready check names what's missing." },
			{ "Coverage",
				"The new |cffffd100Coverage|r tab shows your buffs on the pull, one icon per slot, |cffffd100gold|r where yours and a group buff stack. Follow your group, or tick the buffs you'll have, and ConsumePrep stops buying what they replace, like Intellect scrolls when there's a mage." },
			{ "Your stats",
				"Strength, attack power, health, mana, crit and more, without buffs and with your plan: next to the Coverage tab and next to your character sheet (the ConsumePrep button in its corner shows or hides it)." },
			{ "Share in chat",
				"|cffffd100Share in chat|r puts a link to your setup in chat. Friends with ConsumePrep click it to import it." },
			{ "WoWSims builds",
				"Survival melee hunters and pre-BiS tanks get their own WoWSims picks (Prepare list menu), and you can paste a WoWSims export into Import." },
			{ "Alts and mail",
				"Your other characters' bags, bank and mail count without any other addon (combined with Syndicator if you have it), and |cffffd100Send|r warns when your bags are too full." },
			{ "Juju",
				"Jujus need the Cache of Mau'ari in your bags: tooltips, Check and Readiness tell you when it's missing." },
		},
	},
	{
		version = "0.7.0",
		date = "30 Dec 2026",
		items = {
			{ "One raid everywhere",
				"Pick a raid once (on any tab or the tracker) and Prepare, Readiness, Check, the tracker and |cffffd100Send|r all follow it. Inside a raid it's picked for you." },
			{ "A smarter tracker",
				"Show it always, only in instances and groups, or only when something is missing, and hide it in combat. With two weapons each hand counts. Out of your usual stone? It offers a weaker one you carry." },
			{ "Any client language",
				"Raids, buffs and tooltips are recognised in every client language. In a raid ConsumePrep doesn't know yet, pick it once and it's remembered." },
			{ "Share your setup",
				"Settings > Import / Export: |cffffd100Export setup|r copies your whole list (raid changes and your own items included) for a friend to paste in." },
			{ "Smoother Auction House",
				"|cffffd100Buy|r fills in the right item and amount every time, and scanning no longer gets stuck or clashes with your own searches." },
			{ "Ready check help",
				"When a ready check starts you're told what's missing. Start one yourself and you see who has no flask, elixir or food." },
			{ "Never run out by surprise",
				"A warning 3 minutes before a flask, elixir, food or weapon buff ends, and a |cffffd100usage log|r of what you used each raid night." },
			{ "Cheapest version",
				"Send to Auctionator can buy whichever version is cheapest right now, e.g. Great instead of Mighty Rage Potion." },
			{ "Every consumable built in",
				"|cffffd100Add item|r knows 781 WoW Forever consumables straight away. Plain food, enchants, writs, fishing gear, toys and other things that aren't consumables are gone." },
			{ "Stacking done right",
				"Warnings follow WoW Forever's rules: one crit elixir, one per stat, one Blasted Lands buff. Poisons stack with stones, oils go on the main hand only, and Feral and Enhancement get their stones back." },
			{ "Never miss an update",
				"When someone in your guild or group runs a newer ConsumePrep, a small green arrow next to the title (and one chat line) reminds you to update." },
			{ "Simpler",
				"|cffffd100Add item|r works without Edit mode, and the font picker is gone (Size still scales everything)." },
		},
	},
	{
		version = "0.6.0",
		date = "30 Dec 2026",
		items = {
			{ "Class reagents",
				"A new |cffffd100Class Reagents|r category: Ankh and totems, candles, Arcane Powder, Light Feathers, Symbol of Kings, Rebirth seeds, Flash Powder and more, for your class and level." },
			{ "Plan at the Auction House",
				"The ConsumePrep tab at the Auction House now has the raid's |cffffd100length|r and |cffffd100deaths|r, and |cffffd100- / +|r to buy more or less of each item." },
			{ "Release notes by version",
				"This window shows only what you haven't seen yet, one version at a time. Use |cffffd100Versions|r at the top right to read any version or the whole history." },
		},
	},
	{
		version = "0.5.0",
		date = "30 Dec 2026",
		items = {
			{ "Shop from the Auction House",
				"The Auction House has a |cffffd100ConsumePrep|r tab: what you're missing for your raid, with prices and a Buy button that fills in the amount." },
			{ "Find any consumable",
				"|cffffd100Add item|r now opens a searchable browser of every consumable. Type a few letters (\"rage\"), filter by type or level, and click Add." },
			{ "Cheaper versions",
				"Items like Mighty Rage Potion have a small |cffffd100+|r: expand it to pick Great Rage Potion or Rage Potion instead, for everything or one raid." },
			{ "What to bring",
				"The |cffffd100i|r next to a raid's name in Readiness shows what to bring for your role, with the guides it's based on." },
			{ "Soulbound at a glance",
				"A small lock on an icon means you can't buy it on the Auction House. Scan the Auction House from its window to teach ConsumePrep new items." },
		},
	},
	{
		version = "0.4.2",
		date = "30 Dec 2026",
		items = {
			{ "Bigger text that fits",
				"Settings > Look & feel > |cffffd100Size|r now scales the whole window, 70 % to 200 %. Text, rows and buttons grow together, so nothing spills over any more." },
			{ "Pick your font",
				"Choose the |cffffd100Font|r and |cffffd100Style|r (plain, outline or thick outline) and see them in a live preview. Fonts from LibSharedMedia show up too." },
			{ "Settings, reorganized",
				"Settings now has a sidebar: General, Planning, Look & feel, Notifications, Import / Export, Help & feedback and About." },
		},
	},
	{
		version = "0.4.1",
		date = "29 Dec 2026",
		items = {
			{ "Report a bug or suggest a feature",
				"Settings > Help & feedback, or |cff66bbff/cprep bug|r and |cff66bbff/cprep idea|r, gives you a link to a short form with your version and spec already filled in." },
		},
	},
	{
		version = "0.4.0",
		date = "29 Dec 2026",
		items = {
			{ "Buy the herbs, not the flask",
				"In the Send to Auctionator window, tick |cffffd100As mats|r next to an item to shop for what it's made from instead: 2 Flasks of the Titans become 60 Gromsblood, 20 Stonescale Oil and 2 Black Lotus. Materials shared by several items are added up, minus what you already have." },
			{ "Soulbound items stay off your shopping list",
				"Juju, Blasted Lands buffs and other soulbound items still count in your plan, Readiness and buff checks, but are never sent to Auctionator, because you can't buy them there. For the Blasted Lands buffs, the quest hand-in items (Snickerfang Jowl, Scorpok Pincer, ...) go on the list instead." },
			{ "Raid buff report that fits in chat",
				"Check > Raid > Report now posts one short line per missing buff, such as |cffffffffNo flask (4): ...|r, and splits long lists so nothing gets cut off. Nobody gets whispered." },
			{ "See every consumable you could use",
				"Prepare > list menu > |cffffd100All consumables I can use|r shows everything that fits your level and professions, even items not on your list. Tick one to add it." },
			{ "Drag and drop",
				"Turn on |cffffd100Edit|r and drag an item onto another category to move it there, or onto another item to reorder." },
			{ "Share your setup",
				"Settings > Import / Export > |cffffd100Export setup (CSV)|r copies your whole list for a spec: categories, order, ticks, amounts and per-raid changes. A guildmate pastes it into the same box and clicks Import." },
			{ "This window",
				"Shows once after each update. Open it again any time from Settings or with |cff66bbff/cprep news|r." },
		},
	},
	{
		version = "0.3.0",
		date = "29 Dec 2026",
		items = {
			{ "Readiness for more than raids", "Open world, Dungeons and PvP next to the raids, and you choose which ones you prepare for." },
			{ "Leveling", "Potions, elixirs and stones that always match your level, with a note when you level into better ones." },
			{ "Gold cost", "Approximate cost of your consumables from Auctionator prices." },
			{ "Search and filters", "Search box and category filter on every list." },
		},
	},
}

-- "v0.4.0-beta" / "0.4.0" -> "0.4.0"; nil for a development copy.
function ns.VersionKey(v)
	if type(v) ~= "string" or v == "" or v:find("@") then
		return nil
	end
	return v:match("^v?(%d+%.%d+%.?%d*)")
end

function ns.AddonVersion()
	local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
	local ok, v = pcall(get, "ConsumePrep", "Version")
	return ok and v or nil
end

-- "0.4.2" < "0.4.10"
function ns.VersionLess(a, b)
	local pa, pb = {}, {}
	for n in tostring(a or ""):gmatch("%d+") do
		pa[#pa + 1] = tonumber(n)
	end
	for n in tostring(b or ""):gmatch("%d+") do
		pb[#pb + 1] = tonumber(n)
	end
	for i = 1, math.max(#pa, #pb) do
		local x, y = pa[i] or 0, pb[i] or 0
		if x ~= y then
			return x < y
		end
	end
	return false
end

-- All notes newer than `seen` up to `current`, newest first, as one entry.
function ns.WhatsNewSince(seen, current)
	-- groups: one per version (newest first); items: all of them in that order
	local items, groups = {}, {}
	for _, e in ipairs(ns.WHATS_NEW) do
		local newer = not seen or ns.VersionLess(seen, e.version)
		local notAhead = not current or not ns.VersionLess(current, e.version)
		if newer and notAhead then
			groups[#groups + 1] = e
			for _, it in ipairs(e.items) do
				items[#items + 1] = it
			end
		end
	end
	return { version = current or (ns.WHATS_NEW[1] and ns.WHATS_NEW[1].version), items = items, groups = groups }
end

function ns.WhatsNewFor(versionKey)
	for _, e in ipairs(ns.WHATS_NEW) do
		if e.version == versionKey then
			return e
		end
	end
end

-- Decides whether to show the window after login: only after an update, never for a new
-- player (they get the setup instead) or for a development copy.
-- The running version's key. A local copy from git has "@project-version@" (the packager fills
-- it in), so it counts as the newest release in the notes.
function ns.CurrentVersionKey()
	local key = ns.VersionKey(ns.AddonVersion())
	if not key and ns.WHATS_NEW[1] then
		key = ns.WHATS_NEW[1].version
	end
	return key
end

-- Release notes you haven't read yet (the "new" icon next to the title).
function ns.HasUnreadNews()
	local key = ns.CurrentVersionKey()
	local seen = ns.db and ns.db.whatsNewSeen
	if not key or seen == key then
		return false
	end
	return #ns.WhatsNewSince(seen or "0.3.1", key).items > 0
end

function ns.ShouldShowWhatsNew()
	local key = ns.CurrentVersionKey()
	if not key then
		return false
	end
	local seen = ns.db.whatsNewSeen
	if seen == key then
		return false
	end
	-- pop-up off: no window, but the icon next to the title stays until you read them
	if ns.db.settings and ns.db.settings.whatsNewPopup == false then
		return false
	end
	if not seen and not ns.db.setupDone then
		ns.db.whatsNewSeen = key
		return false
	end
	if #ns.WhatsNewSince(seen or "0.3.1", key).items == 0 then
		ns.db.whatsNewSeen = key
		return false
	end
	return true, key
end

-------------------------------------------------------------------------------------------
-- Feedback: links to a GitHub issue form with version, spec and addons already filled in.
-- WoW can't open a browser, so the link is shown to copy.
-------------------------------------------------------------------------------------------
ns.REPO_URL = "https://github.com/ragewowforever-glitch/ConsumePrep"
ns.CURSEFORGE_URL = "https://www.curseforge.com/wow/addons/consumeprep"

local function urlEncode(s)
	return (tostring(s or ""):gsub("[^%w%-%._~]", function(c)
		return string.format("%%%02X", string.byte(c))
	end))
end

local function loaded(name)
	local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
	local ok, v = pcall(f, name)
	return ok and v
end

-- kind: "bug" or "idea". No character or realm names are included.
function ns.IssueURL(kind)
	local version = ns.AddonVersion()
	if not ns.VersionKey(version) then
		version = "dev"
	end
	local spec = ns.GetCurrentSpec and ns.GetCurrentSpec()
	local level = ns.PlayerLevel and ns.PlayerLevel() or (UnitLevel and UnitLevel("player")) or "?"
	local character = string.format("%s, level %s", spec and ns.SpecLabel(spec) or "?", tostring(level))
	local addons = {}
	for _, a in ipairs({ "Auctionator", "Baganator", "Syndicator", "Bagnon" }) do
		if loaded(a) then
			addons[#addons + 1] = a
		end
	end
	local params = {
		"template=" .. (kind == "bug" and "bug_report.yml" or "feature_request.yml"),
		"version=" .. urlEncode(tostring(version):gsub("^v", "")),
		"character=" .. urlEncode(character),
	}
	if kind == "bug" then
		params[#params + 1] = "addons=" .. urlEncode(#addons > 0 and table.concat(addons, ", ") or "none")
	end
	return ns.REPO_URL .. "/issues/new?" .. table.concat(params, "&")
end
