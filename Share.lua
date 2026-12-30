local _, ns = ...

-------------------------------------------------------------------------------------------
-- Share a setup in chat as a link: "[ConsumePrep: Fury setup #3]" is sent as plain text (the
-- server lets it through; without the addon it stays text). With the addon, a chat filter
-- turns it into a link; a click asks the sender's addon for the setup over the hidden addon
-- channel (a whisper), which answers with the setup export in parts, and you're asked
-- before anything is imported. Only setups you shared are ever sent, and only on request.
-------------------------------------------------------------------------------------------
local Share = {}
ns.Share = Share

local PREFIX = "ConsumePrep"
local CHUNK = 200 -- characters of the setup per addon message (the limit is 255)
local MAX_PARTS = 150
local SEND_GAP = 0.12 -- seconds between parts
local WAIT = 30 -- seconds to wait for a setup after clicking its link
local KEEP = 10 -- setups you shared that can still be asked for

local incoming = {} -- "sender#id" -> { parts = {}, n =, spec =, label =, at = }
local lastClick = { link = nil, at = 0 }

local function now()
	return GetTime and GetTime() or 0
end

local function shares()
	ns.root.shares = ns.root.shares or { nextID = 1, list = {} }
	return ns.root.shares
end

-- The plain text that goes into chat.
function Share.LinkText(label, id)
	return string.format("[ConsumePrep: %s #%d]", label, id)
end

-- Remember a setup as shared and return its chat text.
function Share.Offer(specKey)
	local s = shares()
	local id = s.nextID
	s.nextID = id + 1
	s.list[id] = { spec = specKey, at = time() }
	-- keep the newest few
	local ids = {}
	for k in pairs(s.list) do
		ids[#ids + 1] = k
	end
	table.sort(ids)
	for i = 1, #ids - KEEP do
		s.list[ids[i]] = nil
	end
	local label = (ns.SpecLabel(specKey) or specKey):gsub("[%[%]#|]", "") .. " setup"
	return Share.LinkText(label, id)
end

-- "Share in chat": put the link text into the chat box.
function Share.ToChat(specKey)
	local text = Share.Offer(specKey)
	local insert = _G.ChatEdit_InsertLink
	if not (insert and insert(text)) then
		local open = _G.ChatFrame_OpenChat or (_G.ChatFrameUtil and _G.ChatFrameUtil.OpenChat)
		if open then
			open(text)
		else
			ns.Print("Paste this into chat: %s", text)
		end
	end
	return text
end

-- Chat filter: the plain text becomes a clickable link (only on your screen).
function Share.Filter(_, _, msg, author, ...)
	if type(msg) ~= "string" or issecretvalue(msg) or not msg:find("[ConsumePrep: ", 1, true) then
		return false, msg, author, ...
	end
	if type(author) ~= "string" or issecretvalue(author) then
		return false, msg, author, ...
	end
	local out = msg:gsub("%[ConsumePrep: ([^%]#|]+) #(%d+)%]", function(label, id)
		return string.format("|Haddon:ConsumePrep:share:%s:%s|h|cff66bbff[ConsumePrep: %s]|r|h", author, id, label)
	end)
	return false, out, author, ...
end

-- A click on a link: ask its sender.
function Share.OnLink(link)
	if type(link) ~= "string" then
		return false
	end
	local author, id = link:match("^addon:ConsumePrep:share:([^:]+):(%d+)$")
	if not author then
		return false
	end
	-- some clients report a click twice (the hook and the event)
	if lastClick.link == link and now() - lastClick.at < 0.5 then
		return true
	end
	lastClick.link, lastClick.at = link, now()
	local me = UnitName("player")
	if author == me or author:match("^([^%-]+)") == me then
		local own = shares().list[tonumber(id)]
		if own then
			ns.Print("That's your own %s setup.", ns.SpecLabel(own.spec) or own.spec)
		end
		return true
	end
	incoming[author .. "#" .. id] = { parts = {}, at = now() }
	local send = C_ChatInfo and C_ChatInfo.SendAddonMessage
	if send then
		pcall(send, PREFIX, "sreq:" .. id, "WHISPER", author)
		ns.Print("Asking %s for the setup...", author)
	end
	if C_Timer then
		C_Timer.After(WAIT, function()
			local r = incoming[author .. "#" .. id]
			if r and not r.done and now() - r.at >= WAIT - 1 then
				incoming[author .. "#" .. id] = nil
				ns.Print("%s didn't answer (offline, or ConsumePrep isn't running for them).", author)
			end
		end)
	end
	return true
end

-- Someone clicked your link: send the setup in parts, if it's one you shared.
function Share.Answer(id, sender)
	local send = C_ChatInfo and C_ChatInfo.SendAddonMessage
	if not send then
		return false
	end
	local offer = shares().list[tonumber(id)]
	if not offer then
		pcall(send, PREFIX, "sx:" .. id, "WHISPER", sender)
		return false
	end
	local text = ns.ExportCSV(offer.spec)
	local parts = {}
	for i = 1, #text, CHUNK do
		parts[#parts + 1] = text:sub(i, i + CHUNK - 1)
	end
	if #parts > MAX_PARTS then
		return false
	end
	local label = (ns.SpecLabel(offer.spec) or offer.spec):gsub("[:|]", "")
	pcall(send, PREFIX, string.format("sh:%s:%d:%s:%s", id, #parts, offer.spec, label), "WHISPER", sender)
	for i, part in ipairs(parts) do
		local msg = string.format("sd:%s:%d:%s", id, i, part)
		if C_Timer and SEND_GAP > 0 then
			C_Timer.After(i * SEND_GAP, function()
				pcall(send, PREFIX, msg, "WHISPER", sender)
			end)
		else
			pcall(send, PREFIX, msg, "WHISPER", sender)
		end
	end
	return true
end

-- the request for (sender, id); names may come with or without "-Realm"
local function base(name)
	return (name:match("^([^%-]+)") or name)
end
local function findIncoming(sender, id)
	local key = sender .. "#" .. id
	if incoming[key] then
		return key, incoming[key]
	end
	for k, r in pairs(incoming) do
		local who, kid = k:match("^(.*)#(%d+)$")
		if kid == id and base(who) == base(sender) then
			return k, r
		end
	end
end

local function complete(key, r, sender)
	r.done = true
	incoming[key] = nil
	local text = table.concat(r.parts)
	local spec = r.spec
	if not ns.SPECS[spec] then
		ns.Print("%s's setup is for a spec this version doesn't know.", sender)
		return
	end
	Share.pending = { spec = spec, text = text, sender = sender }
	local message = string.format("Import %s's |cffffd100%s|r setup?\n\nIt replaces your %s list (raid changes included). To keep yours, make a new profile first (Settings > Profiles).",
		sender, ns.SpecLabel(spec), ns.SpecLabel(spec))
	if ns.UI and ns.UI.Confirm then
		ns.UI.Confirm(message, function()
			Share.ImportPending()
		end)
	end
end

function Share.ImportPending()
	local p = Share.pending
	Share.pending = nil
	if not p then
		return false
	end
	local stats = ns.ImportText(p.spec, p.text, true)
	ns.Print("Imported %s's %s setup (%d items).", p.sender, ns.SpecLabel(p.spec), (stats and ((stats.added or 0) + (stats.updated or 0))) or 0)
	if ns.RequestRefresh then
		ns.RequestRefresh()
	end
	return true
end

-- Addon messages: sreq (asked for a setup), sh (header), sd (a part), sx (no longer shared).
function Share.OnMessage(text, sender)
	if type(text) ~= "string" or type(sender) ~= "string" then
		return
	end
	local id = text:match("^sreq:(%d+)$")
	if id then
		Share.Answer(id, sender)
		return
	end
	local key
	id = text:match("^sx:(%d+)$")
	if id then
		key = findIncoming(sender, id)
		if key then
			incoming[key] = nil
			ns.Print("%s no longer shares that setup.", sender)
		end
		return
	end
	local hid, n, spec, label = text:match("^sh:(%d+):(%d+):([%u_]+):(.*)$")
	if hid then
		local _, r = findIncoming(sender, hid)
		n = tonumber(n)
		if r and n and n >= 1 and n <= MAX_PARTS then
			r.n, r.spec, r.label = n, spec, label
		end
		return
	end
	local did, i, part = text:match("^sd:(%d+):(%d+):(.*)$")
	if did then
		local r
		key, r = findIncoming(sender, did)
		i = tonumber(i)
		if r and r.n and i and i >= 1 and i <= r.n then
			r.parts[i] = part
			for k = 1, r.n do
				if not r.parts[k] then
					return
				end
			end
			complete(key, r, sender)
		end
	end
end

-- wiring
local CHAT_EVENTS = {
	"CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID",
	"CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
	"CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_CHANNEL", "CHAT_MSG_INSTANCE_CHAT",
	"CHAT_MSG_INSTANCE_CHAT_LEADER",
}
local addFilter = _G.ChatFrame_AddMessageEventFilter or (_G.ChatFrameUtil and _G.ChatFrameUtil.AddMessageEventFilter)
if addFilter then
	for _, e in ipairs(CHAT_EVENTS) do
		pcall(addFilter, e, Share.Filter)
	end
end
if hooksecurefunc and _G.SetItemRef then
	hooksecurefunc("SetItemRef", function(link)
		Share.OnLink(link)
	end)
end
if _G.EventRegistry and _G.EventRegistry.RegisterCallback then
	pcall(_G.EventRegistry.RegisterCallback, _G.EventRegistry, "SetItemRef", function(_, link)
		Share.OnLink(link)
	end, Share)
end

local f = CreateFrame("Frame")
pcall(f.RegisterEvent, f, "CHAT_MSG_ADDON")
f:SetScript("OnEvent", function(_, _, prefix, text, _, sender)
	if prefix == PREFIX then
		Share.OnMessage(text, sender)
	end
end)
