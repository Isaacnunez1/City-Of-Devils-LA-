--[[
	Homes: the words on every front door (they're different for the owner, for a
	stranger and for a vacant place), and the quick fade when you walk in or out.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)
local Intro = require(script.Parent.Intro)

local player = Players.LocalPlayer

local function inner(door) -- standing on the room side of a real door
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return door:GetAttribute("Real") and root ~= nil and door.CFrame:PointToObjectSpace(root.Position).Z > 0.3
end

local function describe(door, prompt)
	local owner = door:GetAttribute("OwnerId") or 0
	local address = door:GetAttribute("Address")
	local action, object, hold
	local gate = door:GetAttribute("Size") == "Warehouse" -- a roll-up gate, not a door
	if inner(door) and (owner ~= player.UserId or door:GetAttribute("Sealed")) then
		action, object, hold = door:GetAttribute("Open") and (gate and "Pull the gate down" or "Shut the door") or (gate and "Lift the gate" or "Open the door"), "", 0.15
	elseif owner == 0 then
		action, object, hold = "Rent this place", address .. "  $" .. (door:GetAttribute("Rent") or 0) .. " a day", 1
	elseif door:GetAttribute("Sealed") then
		action, object, hold = "Cut the tape", "Sealed by the police", Config.BreakInSeconds
	elseif owner == player.UserId and door:GetAttribute("Real") then
		action, object, hold = door:GetAttribute("Open") and (gate and "Pull the gate down" or "Shut the door") or (gate and "Unlock the gate" or "Unlock the door"), address, 0.15
		if door:GetAttribute("Broken") then
			action = gate and "Fix the gate" or "Fix the door"
		end
	elseif owner == player.UserId then
		action, object, hold = "Go in", address, 0.15
	elseif door:GetAttribute("Broken") then
		action, object, hold = door:GetAttribute("Real") and "Walk in" or "Go in", "The door's off its hinges", 0.15
	else
		action, object, hold = "Kick the door in", address, Config.BreakInSeconds
	end
	prompt.ActionText, prompt.ObjectText, prompt.HoldDuration = action, object, hold
end

local watched = {} -- a door can load in more than once
local function watch(door)
	local prompt = door:WaitForChild("DoorPrompt", 30)
	if not prompt then
		return
	end
	local function refresh()
		describe(door, prompt)
	end
	if watched[door] then
		refresh()
		return
	end
	watched[door] = true
	for _, name in { "OwnerId", "Broken", "Rent", "Sealed", "Open", "Real" } do
		door:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()
end

-- Which side of the door you're on changes the words, so a door on screen is looked at again.
local ProximityPromptService = game:GetService("ProximityPromptService")
local shown = {}
ProximityPromptService.PromptShown:Connect(function(prompt)
	if prompt.Name == "DoorPrompt" and prompt.Parent and prompt.Parent:GetAttribute("Real") then
		shown[prompt] = true
		describe(prompt.Parent, prompt)
	end
end)
ProximityPromptService.PromptHidden:Connect(function(prompt)
	shown[prompt] = nil
end)
task.spawn(function()
	while true do
		task.wait(0.3)
		for prompt in shown do
			if prompt.Parent then
				describe(prompt.Parent, prompt)
			else
				shown[prompt] = nil
			end
		end
	end
end)

task.spawn(function()
	local homes = workspace:WaitForChild("Homes", 30)
	if not homes then
		return
	end
	homes.ChildAdded:Connect(watch)
	for _, door in homes:GetChildren() do
		task.spawn(watch, door)
	end
end)

-- Only the owner can pick machines up or see what's under the floor.
local function hide(prompt)
	if prompt.Name == "Seam" and prompt:IsA("BasePart") then -- your floor stash: a thin line only you see
		local model = prompt:FindFirstAncestorOfClass("Model")
		if model and model:GetAttribute("OwnerId") == player.UserId then
			prompt.Transparency = 0.25
		end
		return
	end
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local model = prompt:FindFirstAncestorOfClass("Model")
	while model and not model:GetAttribute("OwnerId") do
		model = model:FindFirstAncestorOfClass("Model")
	end
	if prompt.Name == "Found" then
		prompt.Enabled = model ~= nil and model:GetAttribute("OwnerId") ~= player.UserId
	elseif model and model:GetAttribute("OwnerId") ~= player.UserId and (prompt.Name == "PickUp" or prompt.Name == "Turn" or model:GetAttribute("Hidden")) then
		prompt.Enabled = false
	elseif model and model:GetAttribute("OwnerId") == player.UserId and prompt.Name == "Steal" then -- (your own TV: pick it up instead)
		prompt.Enabled = false
	end
end
for _, name in { "Interiors", "StreetMachines" } do
	task.spawn(function()
		local folder = workspace:WaitForChild(name, 30)
		if folder then
			folder.DescendantAdded:Connect(function(item)
				task.defer(hide, item)
			end)
			for _, item in folder:GetDescendants() do
				hide(item)
			end
		end
	end)
end

local was = nil
player:GetAttributeChangedSignal("Inside"):Connect(function()
	local address = player:GetAttribute("Inside") or was
	was = player:GetAttribute("Inside")
	local homes = workspace:FindFirstChild("Homes")
	local door = homes and address and homes:FindFirstChild(address)
	if door and door:GetAttribute("Real") then
		return -- you walked in through the door: nothing to hide
	end
	Intro.blink()
end)

return {}
