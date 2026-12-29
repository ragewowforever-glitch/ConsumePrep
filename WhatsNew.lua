local _, ns = ...

-- Release notes shown once after an update ("What's new" window), newest first.
-- Written for players: what the change lets you do, not how it was built.
ns.WHATS_NEW = {
	{
		version = "0.4.1",
		-- players who already saw the 0.4.0 window aren't shown it again
		seenAs = { "0.4.0" },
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
			{ "Report a bug or suggest a feature",
				"Settings > |cffffd100Report a bug|r / |cffffd100Suggest a feature|r, or |cff66bbff/cprep bug|r and |cff66bbff/cprep idea|r, gives you a link to a short form with your version and spec already filled in." },
			{ "This window",
				"Shows once after each update. Open it again any time from Settings or with |cff66bbff/cprep news|r." },
		},
	},
	{
		version = "0.3.0",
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

function ns.WhatsNewFor(versionKey)
	for _, e in ipairs(ns.WHATS_NEW) do
		if e.version == versionKey then
			return e
		end
	end
end

-- Decides whether to show the window after login: only after an update, never for a new
-- player (they get the setup instead) or for a development copy.
function ns.ShouldShowWhatsNew()
	local key = ns.VersionKey(ns.AddonVersion())
	if not key then
		return false
	end
	local seen = ns.db.whatsNewSeen
	if seen == key then
		return false
	end
	if ns.db.settings and ns.db.settings.whatsNewPopup == false then
		ns.db.whatsNewSeen = key
		return false
	end
	if not seen and not ns.db.setupDone then
		ns.db.whatsNewSeen = key
		return false
	end
	local entry = ns.WhatsNewFor(key)
	if entry and seen then
		for _, v in ipairs(entry.seenAs or {}) do
			if v == seen then
				ns.db.whatsNewSeen = key
				return false
			end
		end
	end
	if not entry then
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
ns.CURSEFORGE_URL = "https://www.curseforge.com/wow/addons/consumeprep-raid-consumable-planner"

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
