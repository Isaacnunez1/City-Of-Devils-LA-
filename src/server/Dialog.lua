--[[
	Dialog: talking to somebody and picking what to say. The server decides which
	lines you get; your device only sends back which one you picked.
]]

local HttpService = game:GetService("HttpService")

local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Use = require(script.Parent.Use)

local Dialog = {}

local open = {} -- [player] = { id, part, choices, pick, closed }

-- choices = { { "key", "What you say" }, ... }. pick(key) runs once; closed() if they walk away.
function Dialog.open(player, part, who, line, choices, pick, closed)
	Dialog.close(player)
	if #choices > 8 then -- Client.Dialog has eight buttons
		warn(("Dialog: %s has %d choices, only 8 show"):format(tostring(who), #choices))
	end
	local talk = { id = HttpService:GenerateGUID(false), part = part, choices = choices, pick = pick, closed = closed }
	open[player] = talk
	Remotes.Dialog:FireClient(player, talk.id, who, line, choices, part)
end

function Dialog.close(player)
	local talk = open[player]
	if talk then
		open[player] = nil
		if player.Parent then
			Remotes.Dialog:FireClient(player, nil)
		end
		if talk.closed then
			task.spawn(talk.closed)
		end
	end
end

function Dialog.talking(player) -- the talk box is open
	return open[player] ~= nil
end

function Dialog.cleanup(player)
	local talk = open[player]
	open[player] = nil
	if talk and talk.closed then
		task.spawn(talk.closed)
	end
end

function Dialog.init()
	Security.on(Remotes.DialogPick, { rate = 4, burst = 6, types = { "string", "string" } }, function(player, id, key)
		local talk = open[player]
		if not talk or talk.id ~= id then
			return
		end
		local valid = false
		for _, choice in talk.choices do
			valid = valid or choice[1] == key
		end
		open[player] = nil
		if valid and key ~= "leave" and Use.alive(player) and talk.part:IsDescendantOf(workspace) and Use.near(player, talk.part) then
			talk.pick(key)
			if not open[player] and talk.closed then
				talk.closed()
			end
		elseif talk.closed then
			talk.closed()
		end
	end)
	task.spawn(function() -- walked away
		while true do
			task.wait(0.5)
			for player, talk in open do
				if not Use.alive(player) or not talk.part:IsDescendantOf(workspace) or not Use.near(player, talk.part) then
					Dialog.close(player)
				end
			end
		end
	end)
end

return Dialog
