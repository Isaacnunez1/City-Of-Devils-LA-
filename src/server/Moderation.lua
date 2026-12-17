--[[
	Moderation: bans, kicks and the watch list.

	The rules you chose:
	  * Hard proof of cheating (firing a trap remote, a non-admin calling admin
	    tools) = automatic ban.
	  * Signs that could just be lag (moving too fast, a sudden jump) only add
	    "suspicion". Too much suspicion = a friendly kick, never a ban on its own.
	    3 kicks within 7 days = ban.
	  * First ban lasts 1 week. After it, the account stays "watched":
	    any new alarm on a watched account = permanent ban.
	  * Bans use Roblox's own ban system, which also blocks alt accounts.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local Moderation = {}

local store = DataStoreService:GetDataStore("Moderation_v1")
local records = {} -- [userId] = { Bans, Flagged, Kicks = {times} }
local events = {} -- newest last, for the admin panel
local listeners = {}

local EVENT_LOG_SIZE = 100

local function key(userId)
	return "m_" .. userId
end

local function blank()
	return { Bans = 0, Flagged = false, Kicks = {} }
end

function Moderation.log(kind, text, player)
	local entry = {
		t = os.time(),
		kind = kind,
		text = text,
		user = player and player.Name or nil,
		userId = player and player.UserId or nil,
	}
	table.insert(events, entry)
	while #events > EVENT_LOG_SIZE do
		table.remove(events, 1)
	end
	print(("[%s] %s%s"):format(kind, player and (player.Name .. ": ") or "", text))
	for _, fn in listeners do
		task.spawn(fn, entry)
	end
end

function Moderation.onEvent(fn)
	table.insert(listeners, fn)
end

function Moderation.events()
	return events
end

local function read(userId)
	local ok, result = pcall(function()
		return store:GetAsync(key(userId))
	end)
	if ok and type(result) == "table" then
		result.Kicks = result.Kicks or {}
		return result
	end
	return blank()
end

local function write(userId)
	local record = records[userId]
	if not record then
		return
	end
	pcall(function()
		store:UpdateAsync(key(userId), function(old)
			old = old or blank()
			-- merge, so two servers never undo each other's bans
			old.Bans = math.max(old.Bans or 0, record.Bans)
			old.Flagged = old.Flagged or record.Flagged
			old.Kicks = record.Kicks
			return old
		end)
	end)
end

function Moderation.record(userId)
	return records[userId]
end

function Moderation.load(player)
	local record = read(player.UserId)
	records[player.UserId] = record
	player:SetAttribute("Watched", record.Flagged == true)
	if record.Flagged then
		Moderation.log("Watch", "Watched account joined", player)
	end
end

function Moderation.forget(player)
	records[player.UserId] = nil
end

-- Bans a player. userId can be offline; player may be nil.
function Moderation.ban(player, reason, byAdmin)
	local userId = player.UserId
	local record = records[userId] or read(userId)
	records[userId] = record
	record.Bans += 1
	record.Flagged = true
	local permanent = record.Bans >= 2
	local duration = permanent and -1 or Config.FirstBanSeconds
	write(userId)

	local shown = permanent
		and "You are permanently banned from City Of Devils."
		or "You are banned from City Of Devils for 1 week."
	local ok, err = pcall(function()
		Players:BanAsync({
			UserIds = { userId },
			ApplyToUniverse = true,
			Duration = duration,
			DisplayReason = shown,
			PrivateReason = reason,
			ExcludeAltAccounts = false,
		})
	end)
	if not ok then
		-- Studio (or the ban service is down): at least remove them from this server.
		warn("BanAsync failed (normal in Studio): " .. tostring(err))
		if player.Parent then
			player:Kick(shown)
		end
	end
	Moderation.log("Ban", (permanent and "PERMANENT ban: " or "1-week ban: ") .. reason
		.. (byAdmin and (" (by " .. byAdmin.Name .. ")") or ""), player)
end

-- Called when a player's suspicion gets too high (could be cheating, could be lag).
function Moderation.suspicionKick(player, reason)
	local record = records[player.UserId]
	if not record then
		player:Kick("Connection problem detected. Please rejoin.")
		return
	end
	local now = os.time()
	local window = Config.KickWindowDays * 24 * 60 * 60
	local kept = {}
	for _, t in record.Kicks do
		if now - t < window then
			table.insert(kept, t)
		end
	end
	table.insert(kept, now)
	record.Kicks = kept

	if record.Flagged and record.Bans >= 1 then
		Moderation.ban(player, "Watched account tripped an alarm again: " .. reason)
	elseif #kept >= Config.KicksBeforeBan then
		Moderation.ban(player, #kept .. " suspicion kicks in " .. Config.KickWindowDays .. " days. Last: " .. reason)
	else
		write(player.UserId)
		Moderation.log("Kick", "Suspicion kick " .. #kept .. "/" .. Config.KicksBeforeBan .. ": " .. reason, player)
		player:Kick("Something looked off with your connection or movement. Please rejoin.")
	end
end

function Moderation.kick(player, byAdmin)
	Moderation.log("Kick", "Kicked by " .. byAdmin.Name, player)
	player:Kick("You were kicked by a moderator.")
end

-- Unbans, but the account stays watched.
function Moderation.unban(userId, byAdmin)
	local ok, err = pcall(function()
		Players:UnbanAsync({ UserIds = { userId }, ApplyToUniverse = true })
	end)
	Moderation.log("Unban", "User " .. userId .. " unbanned by " .. byAdmin.Name
		.. (ok and " (still watched)" or (" FAILED: " .. tostring(err))))
	return ok
end

-- Marks something for a human to look at, without punishing anyone.
function Moderation.flag(player, text)
	Moderation.log("Flag", text, player)
end

function Moderation.isStudio()
	return RunService:IsStudio()
end

return Moderation
