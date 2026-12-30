local _, ns = ...

-------------------------------------------------------------------------------------------
-- Update notice. WoW addons can't go online, so copies of ConsumePrep tell each other their
-- version over the hidden addon channel (guild, group). When someone runs a newer release,
-- you get one chat line per session and a small icon next to the title that links to
-- CurseForge. Local copies from git ("@project-version@") neither announce nor get told.
-------------------------------------------------------------------------------------------
local Update = {}
ns.Update = Update

local PREFIX = "ConsumePrep"
local GROUP_COOLDOWN = 60 -- seconds between announcements to a group
local lastSent = {}
local toldThisSession = false

local function myKey()
	return ns.VersionKey(ns.AddonVersion())
end

-- The newest release someone else has been seen running (kept across sessions), or nil
-- once you've updated to it.
function Update.Newer()
	local mine, seen = myKey(), ns.root and ns.root.newestVersion
	if not mine or not seen then
		return nil
	end
	if ns.VersionLess(mine, seen) then
		return seen
	end
	ns.root.newestVersion = nil
	return nil
end

function Update.Enabled()
	return not (ns.db and ns.db.settings and ns.db.settings.updateNotice == false)
end

-- "v:0.7.0" from someone else. Only plain release numbers count, and only a small step
-- ahead (a made-up "99.0.0" is ignored).
function Update.OnVersion(text, sender)
	local mine = myKey()
	local theirs = type(text) == "string" and text:match("^v:(%d+%.%d+%.%d+)$")
	if not mine or not theirs or not ns.VersionLess(mine, theirs) then
		return false
	end
	local major, theirMajor = tonumber(mine:match("^(%d+)")), tonumber(theirs:match("^(%d+)"))
	if theirMajor > major + 1 then
		return false
	end
	if not (ns.root.newestVersion and not ns.VersionLess(ns.root.newestVersion, theirs)) then
		ns.root.newestVersion = theirs
	end
	if Update.Enabled() and not toldThisSession then
		toldThisSession = true
		ns.Print(string.format("A newer ConsumePrep is out: |cffffd100%s|r (you have %s). Update it in the CurseForge app when you get a moment.", ns.root.newestVersion, mine))
	end
	if ns.UI and ns.UI.UpdateNewsIcon then
		ns.UI.UpdateNewsIcon()
	end
	return true
end

function Update.Send(channel)
	local mine = myKey()
	local send = C_ChatInfo and C_ChatInfo.SendAddonMessage
	if not mine or not send then
		return false
	end
	local now = GetTime and GetTime() or 0
	if lastSent[channel] and now - lastSent[channel] < GROUP_COOLDOWN then
		return false
	end
	lastSent[channel] = now
	pcall(send, PREFIX, "v:" .. mine, channel)
	return true
end

function Update.Announce()
	if IsInGuild and IsInGuild() then
		Update.Send("GUILD")
	end
	if IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE or 2) then
		Update.Send("INSTANCE_CHAT")
	elseif IsInRaid and IsInRaid() then
		Update.Send("RAID")
	elseif IsInGroup and IsInGroup() then
		Update.Send("PARTY")
	end
end

-- Click on the icon: the CurseForge page to copy.
function Update.ShowLink()
	ns.UI.ShowLink("Update ConsumePrep",
		string.format("ConsumePrep %s is out (you have %s). Update it in the CurseForge app, or download it from this page:", tostring(Update.Newer()), tostring(myKey())),
		ns.CURSEFORGE_URL)
end

local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "GROUP_ROSTER_UPDATE", "CHAT_MSG_ADDON" }) do
	pcall(f.RegisterEvent, f, e)
end
f:SetScript("OnEvent", function(_, event, prefix, text, _, sender)
	if event == "CHAT_MSG_ADDON" then
		if prefix == PREFIX then
			Update.OnVersion(text, sender)
		end
	elseif event == "PLAYER_LOGIN" then
		if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
			pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
		end
		if C_Timer then
			C_Timer.After(15, Update.Announce)
		end
	elseif event == "GROUP_ROSTER_UPDATE" then
		if C_Timer then
			C_Timer.After(3, Update.Announce)
		end
	end
end)
