--[[
	Haul: a 55-gallon drum of Redline on a hand truck. A full drum is far too heavy for your
	pockets, so drums only ever are:
	  * in a drum filler (Server.Machines),
	  * on your hand truck, one at a time, saved as data.Haul = { Q = octane },
	  * standing loose where somebody let go of it (dead, hands up), for anybody to wheel away,
	  * in the back of a box truck (Server.Cars), until Ozzie buys them at the port (Server.Dock).
	While you push one you're slow, can't run (Client.Movement), can't pull a gun and can't get in a
	car. Player attribute Hauling = its octane; the character's Act is "Push" (Client.Bodies).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(script.Parent.Data)
local Remotes = require(script.Parent.Remotes)
local Use = require(script.Parent.Use)
local Protection = require(script.Parent.Protection)
local Moderation = require(script.Parent.Moderation)

local Haul = {}

local P = Config.Port
local V3, CF = Vector3.new, CFrame.new
local STEEL, RED = Color3.fromRGB(70, 74, 78), Color3.fromRGB(150, 36, 28)
local loose = Instance.new("Folder")
loose.Name = "LooseDrums"
loose.Parent = workspace

local takeHooks = {}
function Haul.onTake(fn) -- fn(player, octane) whenever somebody gets a drum on their hand truck
	table.insert(takeHooks, fn)
end

-- A drum, standing up: the model from CityAssets, or a red cylinder if it's missing.
function Haul.drum()
	local assets = ServerStorage:FindFirstChild("CityAssets")
	local source = assets and assets:FindFirstChild("Drum")
	local drum = source and source:Clone()
	if not drum then
		drum = Instance.new("Part")
		drum.Shape = Enum.PartType.Cylinder
		drum.Size, drum.Color, drum.Material = V3(3.2, 1.82, 1.82), RED, Enum.Material.Metal
	end
	drum.Name = "Drum"
	drum.Anchored, drum.CanCollide, drum.CanQuery, drum.CanTouch, drum.Massless = false, false, false, false, true
	return drum
end

local function upright(drum) -- the CFrame that stands it up, for the cylinder stand-in
	return drum:IsA("Part") and drum.Shape == Enum.PartType.Cylinder and CFrame.Angles(0, 0, math.pi / 2) or CFrame.identity
end
Haul.upright = upright
function Haul.tall(drum)
	return drum:IsA("Part") and drum.Shape == Enum.PartType.Cylinder and drum.Size.X or drum.Size.Y
end

local function piece(parent, size, cf, color, material, shape)
	local part = Instance.new("Part")
	part.Size, part.CFrame, part.Color, part.Material = size, cf, color, material or Enum.Material.Metal
	part.Shape = shape or Enum.PartType.Block
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, false, true
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- The hand truck with a drum on it, in front of them, leaning back onto its wheels.
local function dress(character)
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local old = character:FindFirstChild("HandTruck")
	if old then
		old:Destroy()
	end
	if not root or not humanoid then
		return
	end
	local model = Instance.new("Model")
	model.Name = "HandTruck"
	local ground = -(humanoid.HipHeight + root.Size.Y / 2)
	local tilt = math.rad(32)
	-- the wheels on the ground out front, the frame leaning back up to the handles
	local frame = root.CFrame * CF(0, ground + 0.5, -2.75) * CFrame.Angles(tilt, 0, 0)
	for _, x in { -0.72, 0.72 } do
		piece(model, V3(0.14, 4.3, 0.14), frame * CF(x, 2.05, 0.12), STEEL)
		piece(model, V3(0.32, 1, 1), frame * CF(x * 1.33, 0, 0.18) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(24, 24, 24), Enum.Material.Rubber, Enum.PartType.Cylinder)
	end
	for _, y in { 1.2, 2.6 } do
		piece(model, V3(1.44, 0.1, 0.1), frame * CF(0, y, 0.12), STEEL)
	end
	piece(model, V3(1.7, 0.14, 0.14), frame * CF(0, 4.15, 0.18), Color3.fromRGB(30, 30, 30), Enum.Material.Rubber) -- the grip
	piece(model, V3(1.6, 0.1, 0.9), frame * CF(0, -0.42, -0.42), STEEL) -- the toe plate
	local drum = Haul.drum()
	drum.CFrame = frame * CF(0, -0.37 + Haul.tall(drum) / 2, -0.98) * upright(drum)
	drum.Parent = model
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = root, part, part
		end
	end
	model.Parent = character
end

local function strip(character)
	if character then
		local truck = character:FindFirstChild("HandTruck")
		if truck then
			truck:Destroy()
		end
		if character:GetAttribute("Act") == "Push" then
			character:SetAttribute("Act", nil)
		end
	end
end

local function show(player)
	local data = Data.get(player)
	local character = player.Character
	local q = data and data.Haul and data.Haul.Q
	player:SetAttribute("Hauling", q)
	if not character then
		return
	end
	if q then
		dress(character)
		character:SetAttribute("Act", "Push")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:UnequipTools()
		end
	else
		strip(character)
	end
end

function Haul.has(player) -- the octane of the drum they're pushing, or nil
	local data = Data.get(player)
	return data and data.Haul and data.Haul.Q
end

-- Puts a drum on their hand truck. False if their hands aren't free.
function Haul.take(player, octane)
	local data = Data.get(player)
	if not data or not Use.alive(player) then
		return false
	elseif data.Haul or data.Box then
		Remotes.notify(player, data.Box and "Put the crate down first." or "One drum at a time.")
		return false
	elseif player:GetAttribute("InCar") or player:GetAttribute("HandsUp") or player:GetAttribute("Jailed") then
		return false
	end
	data.Haul = { Q = math.round((octane or 90) * 10) / 10 }
	show(player)
	Remotes.WorldSound:FireAllClients("TrunkOpen", player.Character:GetPivot().Position)
	for _, fn in takeHooks do
		task.spawn(fn, player, data.Haul.Q)
	end
	return true
end

-- Takes the drum off their hand truck (into a truck, back in the filler). Returns its octane.
function Haul.give(player)
	local data = Data.get(player)
	local q = data and data.Haul and data.Haul.Q
	if q then
		data.Haul = nil
		show(player)
	end
	return q
end

-- A drum standing on its own in the street: anybody can wheel it off.
local function stand(position, octane, owner)
	local drum = Haul.drum()
	drum.Anchored, drum.CanCollide, drum.CanQuery, drum.Massless = true, true, true, false
	local floor = workspace:Raycast(position + V3(0, 3, 0), V3(0, -12, 0))
	local y = floor and floor.Position.Y or position.Y - 3
	drum.CFrame = CF(position.X, y + Haul.tall(drum) / 2, position.Z) * CFrame.Angles(0, math.random() * 6, 0) * upright(drum)
	drum:SetAttribute("Octane", octane)
	drum:SetAttribute("OwnerId", owner and owner.UserId or 0)
	local prompt = Use.prompt(drum, "Wheel it", "Drum of Redline", 0.8, Enum.KeyCode.E)
	prompt.MaxActivationDistance = 7
	Use.on(prompt, drum, function(player)
		if not drum.Parent or Haul.has(player) then
			if drum.Parent then
				Remotes.notify(player, "One drum at a time.")
			end
			return
		end
		if Haul.take(player, drum:GetAttribute("Octane")) then
			drum:Destroy()
			local whose = owner and owner.Parent and owner ~= player and owner
			if whose then
				Protection.crime(player, "took " .. whose.Name .. "'s drum", "Theft")
			end
		end
	end)
	drum.Parent = loose
	task.delay(P.Loose, function()
		if drum.Parent then
			drum:Destroy()
		end
	end)
	return drum
end

-- They let go of it: it stands right where they are.
function Haul.drop(player, why)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local position = root and (root.CFrame * CF(0, 0, -2.6)).Position
	local q = Haul.give(player)
	if q and position then
		stand(position, q, player)
		Moderation.log("Haul", player.Name .. " let go of a drum (" .. tostring(why) .. ")", player)
	end
end

function Haul.onDeath(player, position)
	local data = Data.get(player)
	local q = data and data.Haul and data.Haul.Q
	if q then
		data.Haul = nil
		player:SetAttribute("Hauling", nil)
		strip(player.Character)
		if position then
			stand(position + V3(2, 0, 0), q, player)
		end
	end
end

-- Locked up: the police keep it.
function Haul.seize(player)
	if Haul.give(player) then
		Moderation.log("Haul", player.Name .. "'s drum was seized", player)
		return 1
	end
	return 0
end

function Haul.init()
	local function joined(player)
		player.CharacterAdded:Connect(function(character)
			task.defer(show, player)
			character.ChildAdded:Connect(function(child) -- both hands are on the hand truck
				if child:IsA("Tool") and Haul.has(player) then
					task.defer(function()
						if child.Parent == character then
							child.Parent = player:FindFirstChildOfClass("Backpack")
							Remotes.notify(player, "Both hands are on the hand truck.")
						end
					end)
				end
			end)
		end)
		player:GetAttributeChangedSignal("HandsUp"):Connect(function()
			if player:GetAttribute("HandsUp") and Haul.has(player) then
				Haul.drop(player, "hands up")
			end
		end)
		player:GetAttributeChangedSignal("Jailed"):Connect(function()
			if player:GetAttribute("Jailed") then
				Haul.seize(player)
			end
		end)
		if player.Character then
			task.defer(show, player)
		end
	end
	Players.PlayerAdded:Connect(joined)
	for _, player in Players:GetPlayers() do
		joined(player)
	end
end

return Haul
