--[[
	Guide: the job card. Broke and with nowhere to live, it walks you through the
	first loop: grab a box, drop it off, put the money in the bank, rent a place. After
	that it only shows up while you're running a box. The player's device draws the
	card, the arrows and the marker (Client.Guide).
]]

local Players = game:GetService("Players")

local Remotes = require(script.Parent.Remotes)
local Data = require(script.Parent.Data)
local Property = require(script.Parent.Property)
local Security = require(script.Parent.Security)

local Guide = {}

local now = {} -- [player] = the step they're on

local function nearestVacant(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local best, gap
	for _, place in Property.all() do
		local door = place.door
		if door and place.size ~= "Warehouse" and (door:GetAttribute("OwnerId") or 0) == 0 and not door:GetAttribute("Sealed") then
			local far = root and (root.Position - door.Position).Magnitude or 0
			if not gap or far < gap then
				best, gap = place, far
			end
		end
	end
	return best
end

local STEPS = {
	grab = function()
		return 1, "Grab a box at the warehouse", workspace.JobPickup.Position, "Warehouse"
	end,
	drop = function()
		return 2, "Take it to Diablo Freight", workspace.JobDropoff.Position, "Diablo Freight"
	end,
	bank = function()
		return 3, "Put your cash in the bank", workspace.ATM.Position, "ATM"
	end,
	home = function(player)
		local place = nearestVacant(player)
		if place then
			return 4, "Rent a place: " .. place.address, place.door.Position, place.address
		end
	end,
}

local function show(player, step)
	now[player] = step
	local number, text, position, label
	if step then
		number, text, position, label = STEPS[step](player)
	end
	if number then
		local data = Data.get(player)
		Remotes.Objective:FireClient(player, { Title = "CURRENT JOB", Step = number, Steps = data and data.Home and 3 or 4, Text = text, Position = position, Label = label })
	else
		now[player] = nil
		Remotes.Objective:FireClient(player, nil)
	end
end

-- The cheapest place you could rent right now.
local function cheapest()
	local least = math.huge
	for _, place in Property.all() do
		if place.door and (place.door:GetAttribute("OwnerId") or 0) == 0 then
			least = math.min(least, place.door:GetAttribute("Rent") or math.huge)
		end
	end
	return least
end

local function nextStep(player)
	local data = Data.get(player)
	if not data or data.Home or player:GetAttribute("OnDuty") or player:GetAttribute("Jailed") then
		return nil
	end
	return data.Cash + data.Bank >= cheapest() and "home" or "grab"
end

-- They did something: "grab", "drop", "bank" or "home".
function Guide.did(player, what)
	if what == "grab" then
		show(player, "drop")
	elseif what == "drop" then
		show(player, "bank")
	elseif what == "bank" then
		if now[player] == "bank" or now[player] == nil then
			show(player, nextStep(player))
		end
	elseif what == "home" then
		show(player, nil)
	end
end

function Guide.setup(player)
	if not now[player] then
		local data = Data.get(player)
		local step = data and data.Protected and nextStep(player) or nil -- only for people who just got here
		if step then
			show(player, step)
		end
	end
	player.CharacterAdded:Connect(function() -- you dropped, and the cash went with you
		local data = Data.get(player)
		if now[player] == "bank" and data and data.Cash < 1 then
			show(player, nextStep(player))
		end
	end)
	player:GetAttributeChangedSignal("CarryingBox"):Connect(function()
		if now[player] == "drop" and not player:GetAttribute("CarryingBox") then -- dropped, or they died with it
			task.defer(function()
				if now[player] == "drop" then
					show(player, nextStep(player))
				end
			end)
		end
	end)
end

function Guide.init()
	Security.on(Remotes.Objective, { rate = 1, burst = 3, types = {} }, function(player)
		show(player, now[player])
	end)
	Players.PlayerRemoving:Connect(function(player)
		now[player] = nil
	end)
end

return Guide
