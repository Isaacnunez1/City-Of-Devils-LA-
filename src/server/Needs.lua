--[[
	Needs: food and water. Both run down while you're out there, water a little
	faster, faster still if you run. Low: you can't catch your breath (Movement on
	your device). Empty: it starts costing you health, down to barely standing. It
	won't kill you by itself. The shops and the taco truck sell what fixes it.
	How much each thing gives you is Use.Food and Use.Water in Shared.Items.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(script.Parent.Data)
local Remotes = require(script.Parent.Remotes)

local Needs = {}

local EVERY = 2 -- seconds
local told = {} -- [player] = { Food = level, Water = level } they've already been warned about
local WARN = {
	Food = { "You're getting hungry.", "You're starving. Eat something." },
	Water = { "Your mouth's dry. Drink something.", "You need water. Now." },
}

local function show(player, data)
	player:SetAttribute("Food", math.ceil(data.Food))
	player:SetAttribute("Water", math.ceil(data.Water))
end

function Needs.feed(player, food, water)
	local data = Data.get(player)
	if data then
		data.Food = math.clamp(data.Food + (food or 0), 0, 100)
		data.Water = math.clamp(data.Water + (water or 0), 0, 100)
		show(player, data)
		require(script.Parent.Primer).did(player, "ate")
	end
end

local function step(player, data)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or player:GetAttribute("Jailed") then -- they feed you in there
		return
	end
	local root = player.Character:FindFirstChild("HumanoidRootPart")
	local running = root and not player:GetAttribute("InCar") and root.AssemblyLinearVelocity.Magnitude > 14
	data.Food = math.max(data.Food - 100 * EVERY / (Config.FoodMinutes * 60), 0)
	data.Water = math.max(data.Water - 100 * EVERY / (Config.WaterMinutes * 60) * (running and 1.3 or 1), 0)
	show(player, data)
	local mine = told[player] or {}
	told[player] = mine
	for name, lines in WARN do
		local level = data[name] <= 0 and 2 or data[name] < Config.NeedLow and 1 or 0
		if level > (mine[name] or 0) then
			Remotes.notify(player, lines[level])
		end
		mine[name] = level
	end
	if (data.Food <= 0 or data.Water <= 0) and humanoid.Health > Config.NeedFloor then
		humanoid.Health = math.max(humanoid.Health - Config.NeedHurts * EVERY, Config.NeedFloor)
	end
end

function Needs.setup(player)
	local data = Data.get(player)
	if not data then
		return
	end
	show(player, data)
	player.CharacterAdded:Connect(function() -- whoever patched you up gave you something
		local now = Data.get(player)
		if now then
			now.Food, now.Water = math.max(now.Food, 55), math.max(now.Water, 55)
			show(player, now)
		end
	end)
end

function Needs.init()
	Players.PlayerRemoving:Connect(function(player)
		told[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(EVERY)
			for _, player in Players:GetPlayers() do
				local data = Data.get(player)
				if data then
					step(player, data)
				end
			end
		end
	end)
end

return Needs
