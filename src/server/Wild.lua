--[[
	Wild: Diablo Thorn growing wild on The Hills (HillsBuilder H.thorn puts the spots, parts tagged
	WildThorn). Each one is a bush you can pick for a few pods, of worse octane than a looked-after plant.
	Then it grows back. Picking it is a crime if somebody sees you (Law.Crimes.Picking).
	Numbers: Config.Wild.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)
local Use = require(script.Parent.Use)

local Wild = {}
local rng = Random.new()

local function show(spot, name, scale)
	local old = spot:FindFirstChild("Bush")
	if old then
		old:Destroy()
	end
	local assets = ServerStorage:FindFirstChild("CityAssets")
	local original = assets and assets:FindFirstChild(name)
	if not original then
		return
	end
	local bush = original:Clone()
	bush.Name = "Bush"
	bush.Size *= scale
	bush.Anchored, bush.CanCollide, bush.CanTouch, bush.CanQuery = true, false, false, false
	bush.CFrame = spot.CFrame * CFrame.new(0, spot.Size.Y / 2 + bush.Size.Y / 2 - 0.2, 0) * CFrame.Angles(0, spot:GetAttribute("Turn") or 0, 0)
	bush.Parent = spot
end

local function setup(spot)
	if spot:GetAttribute("Wild") then
		return
	end
	spot:SetAttribute("Wild", true)
	local W = Config.Wild
	local scale = spot:GetAttribute("Scale") or 1
	local ready = true
	show(spot, "Thorn4", scale)
	local prompt = Use.prompt(spot, "Pick the pods", "Wild Diablo Thorn", W.Hold)
	Use.on(prompt, spot, function(player)
		if not ready then
			return
		end
		local n = rng:NextInteger(W.Pods[1], W.Pods[2])
		if Inventory.room(player, "Pods") < n then
			Remotes.notify(player, "You can't carry any more.")
			return
		end
		ready = false
		prompt.Enabled = false
		local octane = rng:NextNumber(W.Octane[1], W.Octane[2])
		Inventory.addGoods(player, "Pods", n, octane)
		Remotes.notify(player, n .. " wild thorn pods, " .. math.floor(octane + 0.5) .. " octane.")
		Protection.crime(player, "picking wild Diablo Thorn", "Picking")
		show(spot, "Thorn2", scale)
		task.delay(W.Regrow / 2, function()
			show(spot, "Thorn3", scale)
		end)
		task.delay(W.Regrow, function()
			show(spot, "Thorn4", scale)
			ready = true
			prompt.Enabled = true
		end)
	end)
end

function Wild.init()
	CollectionService:GetInstanceAddedSignal("WildThorn"):Connect(setup)
	for _, spot in CollectionService:GetTagged("WildThorn") do
		task.spawn(setup, spot)
	end
end

return Wild
