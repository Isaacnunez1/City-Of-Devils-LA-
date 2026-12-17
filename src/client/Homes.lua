--[[
	Homes: the words on every front door (they're different for the owner, for a
	stranger and for a vacant place), and the quick fade when you walk in or out.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local Intro = require(script.Parent.Intro)

local player = Players.LocalPlayer

local function describe(door, prompt)
	local owner = door:GetAttribute("OwnerId") or 0
	local address = door:GetAttribute("Address")
	local action, object, hold
	if owner == 0 then
		action, object, hold = "Rent this place", address .. "  $" .. (door:GetAttribute("Rent") or 0) .. " a day", 1
	elseif owner == player.UserId then
		action, object, hold = "Go in", address, 0.15
	elseif door:GetAttribute("Broken") then
		action, object, hold = "Go in", "The door's off its hinges", 0.15
	else
		action, object, hold = "Kick the door in", address, Config.BreakInSeconds
	end
	prompt.ActionText, prompt.ObjectText, prompt.HoldDuration = action, object, hold
end

local function watch(door)
	local prompt = door:WaitForChild("DoorPrompt", 30)
	if not prompt then
		return
	end
	local function refresh()
		describe(door, prompt)
	end
	for _, name in { "OwnerId", "Broken", "Rent" } do
		door:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()
end

task.spawn(function()
	local homes = workspace:WaitForChild("Homes", 30)
	for _, door in homes and homes:GetChildren() or {} do
		task.spawn(watch, door)
	end
end)

-- Only the owner can pick machines up or see what's under the floor.
local function machine(model)
	if not model:IsA("Model") or not model:GetAttribute("OwnerId") or model:GetAttribute("OwnerId") == player.UserId then
		return
	end
	local body = model:WaitForChild("Body", 10)
	if not body then
		return
	end
	local function hide(item)
		if item:IsA("ProximityPrompt") and (item.Name == "PickUp" or model:GetAttribute("Hidden")) then
			item.Enabled = false
		end
	end
	for _, item in body:GetChildren() do
		hide(item)
	end
	body.ChildAdded:Connect(hide)
end
for _, name in { "Interiors", "StreetMachines" } do
	task.spawn(function()
		local folder = workspace:WaitForChild(name, 30)
		if folder then
			folder.DescendantAdded:Connect(function(item)
				task.defer(machine, item)
			end)
			for _, item in folder:GetDescendants() do
				task.spawn(machine, item)
			end
		end
	end)
end

player:GetAttributeChangedSignal("Inside"):Connect(function()
	Intro.blink()
end)

return {}
