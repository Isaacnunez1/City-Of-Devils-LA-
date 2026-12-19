--[[
	Wanted: what the police have on you. Nobody knows about a crime unless a cop
	or a camera saw it. Stay out of sight and it cools off. A camera that only got
	a mask doesn't know you: change clothes and it's over. Saved with you, so
	leaving the game doesn't clear it.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Law = require(ReplicatedStorage.Shared.Law)
local Combat = require(script.Parent.Combat)
local Data = require(script.Parent.Data)
local Looks = require(script.Parent.Looks)
local Moderation = require(script.Parent.Moderation)
local People = require(script.Parent.People)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)

local Wanted = {}

local DAY = Config.DayLengthMinutes * 60
local seen = {} -- [player] = { at = when somebody last saw them, where = position }
local lately = {} -- [player] = { [crime] = when }, so one shootout isn't forty crimes
local hiding = {} -- [player] = { heat, level } when they lost you: it runs down from there
local changedAt = {} -- [player] = last time new clothes helped

-- Server.Police fills these in.
Wanted.copSees = function() end -- (player) -> true if a cop is looking at them
Wanted.call = function() end -- (position) somebody heard something

local function rootOf(player)
	local character = player.Character
	local root, humanoid = character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChildOfClass("Humanoid")
	return root and humanoid and humanoid.Health > 0 and root or nil
end

-- Cameras ---------------------------------------------------------------------------
local cameras = {} -- { { model, eye = CFrame looking where it looks, name, broken = when } }

local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Include

local function clear(from, to)
	return workspace:Raycast(from, to - from, sight) == nil
end
Wanted.clear = clear

function Wanted.camera(position) -- the one that can see this spot, if any
	for _, camera in cameras do
		local way = position - camera.eye.Position
		if not camera.broken and way.Magnitude < Law.CameraReach and camera.eye.LookVector:Dot(way.Unit) > 0.35
			and Hoods.at(camera.eye.Position) ~= workspace:GetAttribute("Blackout") and clear(camera.eye.Position, position) then
			return camera
		end
	end
	return nil
end

-- A camera sees somebody standing around here (not just on the exact spot).
function Wanted.covered(spot)
	for _, off in { Vector3.zero, Vector3.new(6, 0, 0), Vector3.new(-6, 0, 0), Vector3.new(0, 0, 6), Vector3.new(0, 0, -6) } do
		local camera = Wanted.camera(spot + off + Vector3.yAxis * 2)
		if camera then
			return camera
		end
	end
	return nil
end

local function findCameras()
	for _, model in CollectionService:GetTagged("SecurityCamera") do
		local camera = { model = model, eye = model.Lens.CFrame, name = model:GetAttribute("Place") }
		table.insert(cameras, camera)
		camera.light = model.Lens:FindFirstChild("Light")
	end
	Combat.onBullet(function(player, part)
		for _, camera in cameras do
			if not camera.broken and part:IsDescendantOf(camera.model) then
				Protection.crime(player, "shot out a camera", "Camera") -- it saw that coming
				camera.broken = os.clock()
				camera.model:SetAttribute("Broken", true)
				camera.model:PivotTo(camera.model:GetPivot() * CFrame.Angles(math.rad(-38), math.rad(14), 0)) -- hanging there
				camera.light.Enabled = false
				Remotes.WorldSound:FireAllClients("Glass", camera.eye.Position)
				Remotes.notify(player, "That camera's dead. They'll replace it in a couple days.")
			end
		end
	end)
end

-- The record ---------------------------------------------------------------------------
local function record(player)
	local data = Data.get(player)
	if not data then
		return nil
	end
	data.Wanted = data.Wanted or { H = 0 } -- H = heat, Why = the worst of it, W = how bad that was, F = they know your face
	return data.Wanted
end

local function show(player)
	local r = record(player)
	local level = r and Law.level(r.H) or 0
	if player:GetAttribute("Wanted") ~= level then
		player:SetAttribute("Wanted", level)
	end
	player:SetAttribute("WantedFor", level > 0 and r.Why or nil)
end

function Wanted.level(player)
	return player:GetAttribute("Wanted") or 0
end

-- A ticket's worth of trouble, not a trip to County (Law.Crimes Small).
function Wanted.small(player)
	local r = record(player)
	return r ~= nil and r.S == true and Wanted.level(player) == 1
end

function Wanted.knowsFace(player)
	local r = record(player)
	return r ~= nil and r.F == true
end

local addHooks = {}
Wanted.boost = function() -- (player) how much more a crime counts where they are (a crackdown, Server.Events)
	return 1
end

-- Some districts call everything in (Config.Districts: Cresta Heights).
function Wanted.placeBoost(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local rules = root and Config.Districts[Hoods.district(root.Position)]
	return rules and rules.Heat or 1
end

function Wanted.onAdd(fn) -- fn(player, kind)
	table.insert(addHooks, fn)
end

-- They did something, and somebody knows it was them.
function Wanted.add(player, kind, scale, masked)
	local r, crime = record(player), Law.Crimes[kind]
	local past = lately[player] or {}
	lately[player] = past
	if not r or not crime or os.clock() - (past[kind] or -999) < (crime.Every or 5) then
		return false
	end
	past[kind] = os.clock()
	r.S = crime.Small and (Law.level(r.H) == 0 or r.S) or nil -- nothing but small stuff so far
	r.H = math.min(r.H + crime.Heat * (scale or 1) * Wanted.boost(player) * Wanted.placeBoost(player), Law.Most)
	if crime.Heat > (r.W or 0) then
		r.Why, r.W = crime.Name, crime.Heat
	end
	r.C = r.C or {} -- how many times for each thing (bail goes by it: Server.Court)
	r.C[kind] = (r.C[kind] or 0) + 1
	r.F = r.F or not masked
	Wanted.saw(player)
	show(player)
	Moderation.log("Police", "Wanted for " .. crime.Name, player)
	for _, fn in addHooks do
		task.spawn(fn, player, kind)
	end
	return true
end

function Wanted.drop(player)
	local data = Data.get(player)
	if data then
		data.Wanted = nil
	end
	seen[player], lately[player], hiding[player] = nil, nil, nil
	player:SetAttribute("Searching", nil)
	player:SetAttribute("Wanted", 0)
	player:SetAttribute("WantedFor", nil)
	player:SetAttribute("Spotted", nil)
end

-- A cop or a camera has eyes on them right now.
function Wanted.saw(player)
	local root = rootOf(player)
	if root then
		seen[player] = { at = os.clock(), where = root.Position }
		hiding[player] = nil
		if player:GetAttribute("Searching") then
			player:SetAttribute("Searching", nil)
		end
	end
end

function Wanted.last(player) -- where they were last seen, and how long ago
	local s = seen[player]
	if s then
		return s.where, os.clock() - s.at
	end
	return nil, math.huge
end

-- Bare hands on something (Law.Prints): the lab gets to it a while later, wherever you are by then.
local function prints(player, kind, crime)
	local P = Law.Prints
	if not crime.Prints or player:GetAttribute("OnDuty") or Looks.gloved(player) or math.random() > P.Chance then
		return
	end
	task.delay(math.random(P.Wait[1], P.Wait[2]), function()
		local r = player.Parent and record(player)
		if not r or player:GetAttribute("Jailed") or player:GetAttribute("OnDuty") then
			return
		end
		r.H = math.min(r.H + crime.Heat * P.Heat, Law.Most)
		if crime.Heat > (r.W or 0) then
			r.Why, r.W = crime.Name, crime.Heat
		end
		r.F, r.S = true, nil
		show(player)
		Remotes.notify(player, ("They pulled your prints off %s. Gloves next time."):format(crime.Prints))
	end)
end

local function onCrime(player, kind)
	local root, crime = rootOf(player), Law.Crimes[kind]
	if not root or not crime or kind == "Firing" and player:GetAttribute("OnDuty") then
		return
	end
	local position, masked = root.Position, Looks.masked(player)
	local inside = player:GetAttribute("Inside")
	if not inside and Wanted.copSees(player) then
		Wanted.add(player, kind, 1, masked)
		return
	end
	local camera = not inside and Wanted.camera(position + Vector3.yAxis * 2)
	if not camera or masked then
		prints(player, kind, crime)
	end
	if camera then
		if Wanted.add(player, kind, masked and Law.Masked or 1, masked) then
			Remotes.notify(player, masked and "The camera at " .. camera.name .. " got somebody in a mask." or "The camera at " .. camera.name .. " got your face.")
		end
	elseif crime.Loud then
		Wanted.call(position)
	end
end

-- New clothes. If all they had was a mask and an outfit, they've got nothing now.
function Wanted.changed(player)
	local r = record(player)
	local _, ago = Wanted.last(player)
	if not r or Wanted.level(player) == 0 or ago < Law.Forget then
		return
	end
	if not r.F then
		Wanted.drop(player)
		Remotes.notify(player, "New clothes. They're looking for somebody else now.")
	elseif os.clock() - (changedAt[player] or -999) > 240 then
		changedAt[player] = os.clock()
		r.H *= 0.6
		hiding[player] = nil
		show(player)
	end
end

function Wanted.setup(player)
	show(player)
end

function Wanted.cleanup(player)
	seen[player], lately[player], changedAt[player], hiding[player] = nil, nil, nil, nil
end

-- Nobody can see them: how much heat comes off this second (Law.Search).
local function cooling(player, r, root, where)
	local S = Law.Search
	local from = hiding[player]
	if not from then
		from = { heat = r.H, level = math.max(Law.level(r.H), 1) }
		hiding[player] = from
	end
	local rate = from.heat / S.Lose[from.level]
	if player:GetAttribute("Inside") then
		rate *= S.Inside
	elseif root and where then
		if ((root.Position - where) * Vector3.new(1, 0, 1)).Magnitude > S.Zone[from.level] then
			rate *= S.Far
		end
		if Hoods.district(root.Position) ~= Hoods.district(where) then
			rate *= S.Hood
		end
	end
	return rate
end

function Wanted.init()
	sight.FilterDescendantsInstances = { workspace.City, workspace.Shops }
	findCameras()
	Protection.onCrime(onCrime)
	Combat.onFire(function(player)
		if not Protection.isProtected(player) then
			onCrime(player, "Firing")
		end
	end)
	task.spawn(function() -- who's on camera right now: player attribute OnCamera = where (Client.HUD shows a mark, owner Dec 18)
		while true do
			task.wait(0.4)
			for _, player in Players:GetPlayers() do
				local root = rootOf(player)
				local camera = root and not player:GetAttribute("Inside") and not player:GetAttribute("Jailed") and Wanted.camera(root.Position + Vector3.yAxis * 2)
				local seen = camera and (camera.name or "a camera") or nil
				if player:GetAttribute("OnCamera") ~= seen then
					player:SetAttribute("OnCamera", seen)
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local r = Data.get(player) and Data.get(player).Wanted
				if r and r.H > 0 then
					local root = rootOf(player)
					-- cameras know who they're looking for
					if root and not player:GetAttribute("Inside") and Wanted.level(player) >= Law.Search.Cameras and not Looks.masked(player) and r.F and Wanted.camera(root.Position + Vector3.yAxis * 2) then
						Wanted.saw(player)
					end
					local where, ago = Wanted.last(player)
					local before = Wanted.level(player)
					if ago > Law.Search.Grace[math.max(before, 1)] and not player:GetAttribute("Cuffed") then
						r.H = math.max(r.H - cooling(player, r, root, where), 0)
						if before > 0 and Law.level(r.H) == 0 then
							Wanted.drop(player)
							Remotes.notify(player, "You lost them. Nobody's looking for you now.")
						else
							if before > 0 and not player:GetAttribute("Searching") then
								player:SetAttribute("Searching", true) -- (Client.HUD: the stars blink)
							end
							show(player)
						end
					end
				end
			end
			for _, camera in cameras do
				if camera.broken and os.clock() - camera.broken > Law.CameraDays * DAY then
					camera.broken = nil
					camera.model:SetAttribute("Broken", nil)
					camera.model:PivotTo(camera.model:GetPivot() * CFrame.Angles(math.rad(-38), math.rad(14), 0):Inverse())
					camera.light.Enabled = true
				end
			end
		end
	end)
end

return Wanted
