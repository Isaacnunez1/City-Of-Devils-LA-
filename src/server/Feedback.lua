--[[
	Feedback: the in-game Suggestions / Bugs button. Messages are filtered
	(Roblox requires it), saved, and shown in the admin panel.
]]

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Moderation = require(script.Parent.Moderation)

local Feedback = {}

local store = DataStoreService:GetDataStore("Feedback_v1")
local KEEP = 200
local recent = {} -- this server's copy, newest last
local lastSent = {}

local function filter(player, text)
	local ok, result = pcall(function()
		local filtered = TextService:FilterStringAsync(text, player.UserId)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if ok then
		return result
	end
	return nil
end

local function save(entry)
	local ok, err = pcall(function()
		store:UpdateAsync("latest", function(list)
			list = type(list) == "table" and list or {}
			table.insert(list, entry)
			while #list > KEEP do
				table.remove(list, 1)
			end
			return list
		end)
	end)
	if not ok then
		warn("Feedback not saved (normal in Studio without API access): " .. tostring(err))
	end
end

-- Newest first, up to n entries (from the saved list if possible).
function Feedback.list(n)
	local list = recent
	local ok, saved = pcall(function()
		return store:GetAsync("latest")
	end)
	if ok and type(saved) == "table" then
		list = saved
	end
	local out = {}
	for i = #list, math.max(1, #list - n + 1), -1 do
		table.insert(out, list[i])
	end
	return out
end

function Feedback.init()
	Security.on(Remotes.SendFeedback, { rate = 0.2, burst = 2, types = { "string", "string" } }, function(player, kind, text)
		if kind ~= "Suggestion" and kind ~= "Bug" then
			return
		end
		text = text:gsub("^%s+", ""):gsub("%s+$", "")
		if #text < 5 then
			Remotes.notify(player, "Write a little more first.")
			return
		end
		if #text > Config.FeedbackMaxLength then
			text = text:sub(1, Config.FeedbackMaxLength)
		end
		local now = os.clock()
		if lastSent[player] and now - lastSent[player] < Config.FeedbackCooldown then
			Remotes.notify(player, "You can send another one in a minute.")
			return
		end
		lastSent[player] = now
		local clean = filter(player, text)
		if not clean then
			Remotes.notify(player, "Couldn't send that right now. Try again soon.")
			return
		end
		local entry = { t = os.time(), kind = kind, user = player.Name, userId = player.UserId, text = clean }
		table.insert(recent, entry)
		while #recent > KEEP do
			table.remove(recent, 1)
		end
		Moderation.log(kind, clean, player)
		task.spawn(save, entry)
		Remotes.notify(player, "Thanks! Your " .. kind:lower() .. " was sent to the developer.")
	end)
end

function Feedback.cleanup(player)
	lastSent[player] = nil
end

return Feedback
