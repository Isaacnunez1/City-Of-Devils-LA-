--[[
	Main: starts every server system in order and handles players joining
	and leaving. Each system lives in its own module next to this script.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local Data = require(script.Parent.Data)
local Moderation = require(script.Parent.Moderation)
local Security = require(script.Parent.Security)
local Inventory = require(script.Parent.Inventory)
local Combat = require(script.Parent.Combat)
local Death = require(script.Parent.Death)
local Feedback = require(script.Parent.Feedback)
local Admin = require(script.Parent.Admin)
local World = require(script.Parent.World)
local Guide = require(script.Parent.Guide)

-- The server decides when you spawn (after your save has loaded).
Players.CharacterAutoLoads = false

Inventory.setEarnHook(Security.onEarn)
Combat.init()
Death.init()
Feedback.init()
Admin.init()
World.init()
Guide.init()

local function onPlayerAdded(player)
	Moderation.load(player)
	if not player.Parent then
		return
	end

	local profile, problem = Data.load(player)
	if not player.Parent then
		if profile then
			Data.save(player, true)
			Data.remove(player)
		end
		return
	end
	if problem == "locked" then
		player:Kick("Your data is still open in another server. Wait a minute and rejoin.")
		return
	elseif problem == "error" then
		Data.useTemporary(player)
		Remotes.notify(player, "Saving is offline right now: progress in this session won't be kept.")
	end

	Inventory.refresh(player)
	Admin.setup(player)
	World.setupPlayer(player)
	Death.setup(player)
	player.CharacterAdded:Connect(function(character)
		if player:GetAttribute("Frozen") then
			local root = character:WaitForChild("HumanoidRootPart", 5)
			if root then
				root.Anchored = true
			end
		end
	end)
	Death.spawn(player)
	if player.Presence ~= Enum.PlayerPresence.Connected then
		player:GetPropertyChangedSignal("Presence"):Wait() -- still loading, or watching an ad
	end
	Guide.welcome(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do -- anyone who joined before this script ran
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	Death.onLeaving(player)
	Data.save(player, true)
	Data.remove(player)
	Moderation.forget(player)
	Security.cleanup(player)
	Combat.cleanup(player)
	Feedback.cleanup(player)
	World.cleanup(player)
	Guide.cleanup(player)
end)

game:BindToClose(function()
	local waiting = 0
	for _, player in Players:GetPlayers() do
		waiting += 1
		task.spawn(function()
			Data.save(player, true)
			waiting -= 1
		end)
	end
	local started = os.clock()
	while waiting > 0 and os.clock() - started < 25 do
		task.wait(0.1)
	end
end)

task.spawn(function()
	while true do
		task.wait(Config.AutosaveSeconds)
		for _, player in Data.players() do
			if player.Parent then
				task.spawn(Data.save, player, false)
			end
		end
	end
end)
