--[[
	Mechanic: where you get your car fixed (owner, Dec 19). Lalo works the open bay at Rust St
	Llantas (FlatsBuilder W_RustWest, the middle roll-up door). The first bay is for the street's own
	customers (Server.Traffic drives them in and out); when it's empty it's as good as the other one, and
	nobody pulls in while a player's car is there. Drive into a bay, or leave the car right in front of it, get out and talk to him. He fixes any car you're using, yours or not: all
	of it, or just enough to run right for half. It takes him a little while and he really does it.
	Prices come from Cars.price (Motors.Damage.Fix), his lines and timings are Motors.Lalo.
	A car that doesn't start anymore: Ray tows it and fixes it (text him).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Motors = require(ReplicatedStorage.Shared.Motors)
local Cars = require(script.Parent.Cars)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Jobs = require(script.Parent.Jobs)
local Looks = require(script.Parent.Looks)
local Moderation = require(script.Parent.Moderation)
local Remotes = require(script.Parent.Remotes)
local Traffic = require(script.Parent.Traffic)
local Use = require(script.Parent.Use)

local Mechanic = {}
local L = Motors.Lalo
local BAYS = {} -- each looking out of its door, at Rust St
for i, at in { L.Bay, L.Second } do
	BAYS[i] = CFrame.lookAt(at, at + Vector3.new(1, 0, 0))
end
Mechanic.where = L.Bay + Vector3.new(20, 0, 0) -- on the street side, to send people to

local rng = Random.new()
local lalo
local working = false

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end
local function says(line)
	Remotes.Say:FireAllClients(lalo, line)
end

-- In the bay, or on the ground right in front of it.
local function inReach(car)
	for _, bay in BAYS do
		local at = bay:PointToObjectSpace(car.root.Position)
		if math.abs(at.X) < 9.5 and at.Z > -L.Front and at.Z < 12 and math.abs(at.Y) < 8 then
			return true
		end
	end
	return false
end

-- Their own car there, the one they last drove, or the nearest one nobody's sitting in.
local function carFor(player)
	local mine, last = Cars.out[player], Cars.last(player)
	if mine and not mine.gone and inReach(mine) then
		return mine
	elseif last and not last.gone and not last.npc and last.model.Parent and inReach(last) then
		return last
	end
	return nil
end

local function goTo(cf) -- he walks over to it, and back
	local root, humanoid = lalo.HumanoidRootPart, lalo:FindFirstChildOfClass("Humanoid")
	local goal = CFrame.new(cf.X, root.Position.Y, cf.Z) * cf.Rotation
	root.Anchored = false
	humanoid.WalkSpeed = 6
	humanoid:MoveTo(goal.Position)
	local since = os.clock()
	while os.clock() - since < 5 and ((root.Position - goal.Position) * Vector3.new(1, 0, 1)).Magnitude > 0.8 do
		task.wait()
	end
	root.Anchored = true
	root.CFrame = goal
end

local function repair(player, car, price, left)
	working = true
	car.strip = true -- nobody drives it off, breaks into it or shoots it up while he's on it
	local root = car.root
	local still = root.Anchored
	root.Anchored = true
	says(pick(L.Start))
	local home = lalo.HumanoidRootPart.CFrame
	local half, long = car.def.Low[1] / 2, car.def.Low[3] / 2
	-- the side of the car he's on already, up by the engine
	local side = root.CFrame:PointToObjectSpace(home.Position).X < 0 and -1 or 1
	local spot = (root.CFrame * CFrame.new(side * (half + 1.7), 0, -long * 0.55)).Position
	goTo(CFrame.lookAt(spot, Vector3.new(root.Position.X, spot.Y, root.Position.Z)))
	lalo:SetAttribute("Act", "Push")
	local spark = Instance.new("Part")
	spark.Name, spark.Size, spark.Transparency = "Torch", Vector3.new(0.3, 0.3, 0.3), 1
	spark.Anchored, spark.CanCollide, spark.CanQuery, spark.CanTouch = true, false, false, false
	spark.CFrame = root.CFrame * CFrame.new(side * half, 0.4, -long * 0.6)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Enabled = Color3.fromRGB(168, 204, 255), 15, 5, false
	light.Parent = spark
	spark.Parent = workspace
	local finish = os.clock() + L.Seconds
	while os.clock() < finish and not car.gone do
		Remotes.WorldSound:FireAllClients(rng:NextNumber() < 0.75 and "Wrench" or "HitMetal", root.Position)
		for _ = 1, rng:NextInteger(3, 7) do -- the torch
			light.Enabled = not light.Enabled
			task.wait(rng:NextNumber(0.04, 0.12))
		end
		light.Enabled = false
		task.wait(rng:NextNumber(0.5, 0.9))
	end
	spark:Destroy()
	lalo:SetAttribute("Act", nil)
	if not car.gone then
		Cars.fix(car, left)
		root.Anchored = still
		car.strip = nil
		says(pick(left and L.Half or L.Done))
		Moderation.log("Cars", ("Lalo fixed a %s for $%d"):format(car.def.Name, price), player)
	end
	goTo(home)
	working = false
end

local function talk(player)
	local torso = lalo.HumanoidRootPart
	if working then
		says(L.Busy)
		return
	end
	local car = carFor(player)
	local job = Jobs.offer("Garage", player) -- he hires too (Shared.Work)
	local line, choices, half = pick(L.Hello), {}, nil
	local price = car and not car.burning and Cars.price(car.record)
	if car and car.burning then
		says(L.Fire)
		return
	elseif price then
		table.insert(choices, { "all", "Fix all of it, $" .. price })
		half = math.max(math.floor(price * L.HalfPay / 5) * 5, Motors.Damage.Least)
		if (car.record.Hurt or 0) > L.HalfLeft + 10 and half < price then
			table.insert(choices, { "half", "Just make it run right, $" .. half })
		end
	else
		line = car and L.Fine:format(car.def.Plain) or pick(L.None)
	end
	if job then
		table.insert(choices, job)
	end
	table.insert(choices, { "leave", "Not now" })
	Dialog.open(player, torso, "Lalo", line, choices, function(key)
		if key == "work" or key == "quit" then
			Jobs.answer("Garage", player, key)
			return
		elseif key ~= "all" and key ~= "half" then
			return
		end
		local now = key == "all" and Cars.price(car.record) or half
		if working then
			says(L.Busy)
		elseif car.gone or not inReach(car) or not now then
			says(pick(L.None))
		elseif Cars.busy(car) then
			says(L.Out)
		elseif not Inventory.payBill(player, now, "Car repairs") then
			says(L.Short:format(now))
		else
			Remotes.WorldSound:FireAllClients("Coins", torso.Position)
			local ok, problem = pcall(repair, player, car, now, key == "half" and L.HalfLeft or nil)
			if not ok then
				working = false
				car.strip = nil
				lalo:SetAttribute("Act", nil)
				warn("Mechanic: " .. tostring(problem))
			end
		end
	end)
end

function Mechanic.state() -- for tests
	return { working = working, at = lalo and lalo:GetPivot().Position }
end

-- Somebody from the street left their car in the first bay (Server.Traffic).
local function customer(car, person)
	local lines = pick(L.Customer)
	person:say(lines[1])
	task.wait(2.2)
	if not working then
		says(lines[2])
	end
	while not car.gone and car.root.Anchored and car.model.Parent and not car.holder and person:alive() and Traffic.inGarage(car) do
		Remotes.WorldSound:FireAllClients(rng:NextNumber() < 0.8 and "Wrench" or "HitMetal", car.root.Position)
		task.wait(rng:NextNumber(1.2, 3.5))
	end
end

function Mechanic.init()
	Traffic.onGarage = customer
	lalo = Looks.npc("Lalo")
	lalo.Name = "Lalo"
	lalo:PivotTo(CFrame.lookAlong(L.Stand + Vector3.new(0, lalo:GetAttribute("StandHeight"), 0), Vector3.new(1, 0, -0.5).Unit))
	lalo.HumanoidRootPart.Anchored = true
	lalo.Parent = workspace
	CollectionService:AddTag(lalo, "Person")
	Use.idle(lalo)
	local body = { root = lalo.HumanoidRootPart, model = lalo }
	function body:say(text)
		says(text)
	end
	function body:alive()
		return true
	end
	Jobs.host("Garage", body)
	Use.on(Use.first(Use.prompt(lalo.HumanoidRootPart, "Talk", "Lalo")), lalo.HumanoidRootPart, talk)

	-- somebody pulls in with a beat up car: he tells them what to do
	local told = {}
	task.spawn(function()
		while true do
			task.wait(1.2)
			for _, car in table.clone(Cars.all) do
				local driver = not car.gone and not car.npc and car.seats[1] and car.seats[1].who
				if driver and not working and inReach(car) and Cars.speedOf(car) < 2 and (told[driver] or 0) < os.clock() then
					told[driver] = os.clock() + 60
					says(Cars.price(car.record) and L.Pull or L.Fine:format(car.def.Plain))
				end
			end
			for who in told do
				if not who.Parent then
					told[who] = nil
				end
			end
		end
	end)
end

return Mechanic
