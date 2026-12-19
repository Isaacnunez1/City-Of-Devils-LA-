--[[
	Drones: drone runs over the border fence (DESIGN.md section 3, docs/MAP.md).
	Rent a house on Fence Row, buy a drone from Chuy, and fly up to Config.Drone.Load cans
	from the pad in your back yard to the drop point on the other side, for cash.
	The server flies it: your device only sends the stick (Client.Drone). You stand in the
	yard holding the controller, so watch your back.
	  * Border patrol lights sweep the other side (Shared.Border): stay in one too long and
	    they see it, call it in (heat) and shoot at it.
	  * Wind pushes it, the battery runs down, and anybody can shoot it.
	  * Shot down or out of battery, it's broken. Whatever it carried lands with it, for anybody
	    who can reach it. Land it yourself (E) and it comes down whole, where it is.
]]

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Border = require(ReplicatedStorage.Shared.Border)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Inventory = require(script.Parent.Inventory)
local Use = require(script.Parent.Use)
local Protection = require(script.Parent.Protection)
local Combat = require(script.Parent.Combat)
local Supplier = require(script.Parent.Supplier)
local Moderation = require(script.Parent.Moderation)

local D = Config.Drone
local V3 = Vector3.new

local Drones = {}
Drones.onDrop = function() end -- (player, cans) a drop made it (Server.Fausto)
local runs = {} -- [player] = the flight
local folder

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function letGo(run)
	local player = run.player
	if runs[player] == run then
		runs[player] = nil
	end
	local root = rootOf(player)
	if root and run.anchored == root then
		Security.allowTeleport(player, 2)
		root.Anchored = false
	end
	player:SetAttribute("Flying", nil)
	if player.Parent then
		Remotes.Drone:FireClient(player, nil)
	end
end

-- What it was carrying (and the drone, if it came down whole) waits where it landed.
local function leaveIt(run, whole)
	local model, body = run.model, run.body
	local things = {}
	for _, stack in run.cans do
		table.insert(things, { K = "Can", N = stack.N, Q = stack.Q })
	end
	if whole then
		table.insert(things, { K = "Drone", N = 1 })
	end
	task.spawn(function()
		local waited = 0
		while body.Parent and waited < 6 and body.AssemblyLinearVelocity.Magnitude > 0.5 do
			waited += task.wait(0.25)
		end
		if not body.Parent then
			return
		end
		body.Anchored = true
		if #things == 0 then
			task.delay(8, function()
				model:Destroy()
			end)
			return
		end
		local prompt = Use.prompt(body, "Pick up", whole and "Drone" or "Cans", 0.6)
		Use.on(prompt, body, function(player)
			for i = #things, 1, -1 do
				local thing = things[i]
				local got = Inventory.addGoods(player, thing.K, thing.N, thing.Q)
				thing.N -= got
				if thing.N <= 0 then
					table.remove(things, i)
				end
			end
			if #things == 0 then
				model:Destroy()
			else
				Remotes.notify(player, "You can't carry any more")
			end
		end)
		task.delay(D.Grab, function()
			model:Destroy()
		end)
	end)
end

-- It comes down: broken (shot, out of battery) or whole (you landed it somewhere).
local function down(run, why, whole)
	if run.down then
		return
	end
	run.down = true
	run.speed.Enabled, run.level.Enabled = false, false
	run.model:SetAttribute("Down", true)
	if not whole then
		for _, p in run.model:GetChildren() do
			if p.Name == "Led" then
				p.Material, p.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(40, 40, 40)
			end
		end
		run.body.AssemblyAngularVelocity = V3(math.random() * 6 - 3, 4, math.random() * 6 - 3)
	else
		run.speed.Enabled = true -- set down slowly
		run.speed.VectorVelocity = V3(0, -6, 0)
		task.delay(4, function()
			run.speed.Enabled = false
		end)
	end
	if why and run.player.Parent then
		Remotes.notify(run.player, why)
	end
	letGo(run)
	leaveIt(run, whole)
end

-- Back on its pad: the drone and anything still in the bag go back in your pockets.
local function home(run)
	run.down = true
	for _, stack in run.cans do
		Inventory.addGoods(run.player, "Can", stack.N, stack.Q)
	end
	Inventory.addGoods(run.player, "Drone", 1)
	run.model:Destroy()
	letGo(run)
end

local function deliver(run)
	local pay = 0
	for _, stack in run.cans do
		pay += Supplier.canPrice(D.Pay, stack.Q or 90) * stack.N
	end
	local count = run.load
	run.cans, run.load = {}, 0
	run.model:SetAttribute("Load", 0)
	run.model.Cargo.Transparency = 1
	Inventory.addCash(run.player, pay, "Drone drop", "crime")
	task.spawn(Drones.onDrop, run.player, count) -- Server.Fausto counts it toward his order
	Moderation.log("Drone", ("Dropped %d cans over the border for $%d"):format(count, pay), run.player)
	Remotes.Waypoint:FireClient(run.player, run.pad.Position + V3(0, 3, 0), "Your yard", 180)
end

local function launch(player, pad)
	if runs[player] or player:GetAttribute("Flying") then
		return
	end
	if not ("|" .. (player:GetAttribute("Homes") or "") .. "|"):find("|" .. tostring(pad:GetAttribute("Address")) .. "|", 1, true) or player:GetAttribute("Inside") then
		Remotes.notify(player, "This isn't your yard")
		return
	end
	if Goods.count(Inventory.goods(player), "Drone") < 1 then
		Remotes.notify(player, "You need a drone. Chuy has them")
		return
	end
	local root = rootOf(player)
	if not root then
		return
	end
	Inventory.takeGoods(player, "Drone", 1)
	-- the best cans you have, up to what it carries
	local stacks = {}
	for _, entry in Inventory.goods(player) do
		if entry.K == "Can" then
			table.insert(stacks, { key = Goods.key(entry), Q = entry.Q or 90, N = entry.N })
		end
	end
	table.sort(stacks, function(a, b)
		return a.Q > b.Q
	end)
	local cans, load = {}, 0
	for _, stack in stacks do
		local want = math.min(stack.N, D.Load - load)
		if want <= 0 then
			break
		end
		local taken, octane = Inventory.takeGoods(player, stack.key, want)
		if taken > 0 then
			table.insert(cans, { N = taken, Q = octane or stack.Q })
			load += taken
		end
	end

	local model, body = Border.drone(pad.CFrame * CFrame.new(0, 2, 0))
	model:SetAttribute("Pilot", player.UserId)
	model:SetAttribute("Load", load)
	model:SetAttribute("Battery", 1)
	model.Cargo.Transparency = load > 0 and 0 or 1
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CollisionGroup = "Drones"
		end
	end
	local at = Instance.new("Attachment")
	at.Parent = body
	local speed = Instance.new("LinearVelocity")
	speed.Attachment0, speed.RelativeTo = at, Enum.ActuatorRelativeTo.World
	speed.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	speed.MaxForce, speed.VectorVelocity = 6000, Vector3.zero
	speed.Parent = body
	local level = Instance.new("AlignOrientation")
	level.Mode, level.Attachment0 = Enum.OrientationAlignmentMode.OneAttachment, at
	level.MaxTorque, level.Responsiveness = 4000, 25
	level.CFrame = pad.CFrame.Rotation
	level.Parent = body
	model.Name = player.Name
	model.Parent = folder
	body:SetNetworkOwner(nil)

	local run = {
		player = player, model = model, body = body, speed = speed, level = level, pad = pad,
		cans = cans, load = load, battery = 1, health = D.Health, stick = Vector3.zero, vel = Vector3.zero,
		yaw = select(2, pad.CFrame:ToEulerAnglesYXZ()), exposure = 0, flown = 0,
	}
	runs[player] = run
	root.Anchored = true
	run.anchored = root
	player:SetAttribute("Flying", true)
	if load > 0 then
		run.drop = math.random(#Border.DROPS)
		Remotes.Waypoint:FireClient(player, Border.DROPS[run.drop] + V3(0, 3, 0), "Drop", 240, "light")
	end
	Remotes.Drone:FireClient(player, model)
	Moderation.log("Drone", ("Launched with %d cans from %s"):format(load, tostring(pad:GetAttribute("Address"))), player)
end

local function step(run, dt, t)
	local player, body = run.player, run.body
	if not body.Parent then
		letGo(run)
		return
	end
	if not player.Parent or not Use.alive(player) or player:GetAttribute("Cuffed") or player:GetAttribute("Jailed") or rootOf(player) ~= run.anchored then
		down(run, nil, true)
		return
	end
	run.battery -= dt / D.Battery * (run.load > 0 and 1.15 or 1)
	if run.battery <= 0 then
		down(run, "The drone's battery died")
		return
	end
	local p = body.Position
	local s = run.stick
	local want = V3(s.X * D.Speed, s.Y * D.Climb, s.Z * D.Speed) + Border.wind(t, workspace:GetAttribute("Weather"))
	local box = Border.BOX
	if p.X < box.West then
		want = V3(math.max(want.X, 10), want.Y, want.Z)
	elseif p.X > box.East then
		want = V3(math.min(want.X, -10), want.Y, want.Z)
	end
	if p.Z < box.North then
		want = V3(want.X, want.Y, math.max(want.Z, 10))
	elseif p.Z > box.South then
		want = V3(want.X, want.Y, math.min(want.Z, -10))
	end
	if p.Y > box.Ceiling then
		want = V3(want.X, math.min(want.Y, -4), want.Z)
	end
	run.vel = run.vel:Lerp(want, math.min(1, dt * 2.6))
	run.speed.VectorVelocity = run.vel
	local flat = V3(run.vel.X, 0, run.vel.Z)
	if flat.Magnitude > 3 then
		local aim = math.atan2(-flat.X, -flat.Z)
		local diff = (aim - run.yaw + math.pi) % (2 * math.pi) - math.pi
		run.yaw += diff * math.min(1, dt * 3)
	end
	local facing = CFrame.Angles(0, run.yaw, 0)
	local local_ = facing:VectorToObjectSpace(run.vel)
	run.level.CFrame = facing * CFrame.Angles(math.clamp(local_.Z * 0.012, -0.35, 0.35), 0, math.clamp(-local_.X * 0.012, -0.35, 0.35))
	run.flown = math.max(run.flown, (p - run.pad.Position).Magnitude)

	-- the patrol lights
	local lit = Border.lit(p, t)
	run.exposure = lit and run.exposure + dt or math.max(0, run.exposure - dt * 0.5)
	run.model:SetAttribute("Lit", lit or nil)
	if run.exposure >= D.SpotSeconds then
		if not run.spotted then
			run.spotted = true
			run.model:SetAttribute("Spotted", true)
			Protection.crime(player, "drone run", "Smuggling")
			Remotes.notify(player, "Border patrol has your drone in the light")
		end
		run.health -= lit and D.Burn * dt or 0 -- they shoot at what they can see
		if run.health <= 0 then
			down(run, "Border patrol shot your drone down")
			return
		end
	end

	-- the drop
	if run.drop and run.load > 0 then
		local drop = Border.DROPS[run.drop]
		if V3(p.X - drop.X, 0, p.Z - drop.Z).Magnitude < 8 and p.Y - drop.Y < 14 then
			deliver(run)
		end
	end
	-- back on the pad
	local pad = run.pad.Position
	if run.flown > 14 and V3(p.X - pad.X, 0, p.Z - pad.Z).Magnitude < 5 and p.Y - pad.Y < 5 then
		home(run)
		return
	end
	local battery = math.floor(run.battery * 100) / 100
	if run.model:GetAttribute("Battery") ~= battery then
		run.model:SetAttribute("Battery", battery)
	end
	run.model:SetAttribute("Health", math.max(0, math.floor(run.health)))
end

function Drones.leaving(player)
	local run = runs[player]
	if run then
		down(run, nil, true)
	end
end

function Drones.init()
	folder = Instance.new("Folder")
	folder.Name = "Drones"
	folder.Parent = workspace
	PhysicsService:RegisterCollisionGroup("Drones")
	PhysicsService:RegisterCollisionGroup("MapEdge")
	PhysicsService:CollisionGroupSetCollidable("Drones", "MapEdge", false)
	pcall(PhysicsService.CollisionGroupSetCollidable, PhysicsService, "Drones", "People", false)
	pcall(PhysicsService.CollisionGroupSetCollidable, PhysicsService, "Drones", "Cars", false)
	for _, wall in workspace:GetDescendants() do -- the walls at the edge of the map stop people, not drones
		if wall.Name == "MapEdge" and wall:IsA("BasePart") then
			wall.CollisionGroup = "MapEdge"
		end
	end
	for _, pad in CollectionService:GetTagged("DronePad") do
		local prompt = Use.prompt(pad, "Fly the drone", "Drone pad", 0.5)
		Use.on(prompt, pad, function(player)
			launch(player, pad)
		end)
	end
	Security.on(Remotes.DroneStick, { rate = 30, burst = 40, types = { "Vector3" } }, function(player, stick)
		local run = runs[player]
		if run and not run.down then
			run.stick = V3(math.clamp(stick.X, -1, 1), math.clamp(stick.Y, -1, 1), math.clamp(stick.Z, -1, 1))
			if V3(run.stick.X, 0, run.stick.Z).Magnitude > 1 then
				local flat = V3(run.stick.X, 0, run.stick.Z).Unit
				run.stick = V3(flat.X, run.stick.Y, flat.Z)
			end
		end
	end)
	Security.on(Remotes.Drone, { rate = 2, burst = 4, types = { "string" } }, function(player, what)
		local run = runs[player]
		if run and not run.down and what == "land" then
			down(run, nil, true)
		end
	end)
	Combat.onBullet(function(shooter, part, _, damage)
		local model = part:FindFirstAncestorOfClass("Model")
		if not model or model.Parent ~= folder then
			return
		end
		for _, run in runs do
			if run.model == model and not run.down then
				run.health -= damage or 25
				if run.health <= 0 then
					down(run, shooter == run.player and "You shot your own drone" or "Somebody shot your drone down")
				end
			end
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		local t = workspace:GetServerTimeNow()
		for _, run in runs do
			if not run.down then
				local ok, err = pcall(step, run, dt, t)
				if not ok then
					warn("Drone: " .. tostring(err))
					down(run, nil, true)
				end
			end
		end
	end)
end

return Drones
