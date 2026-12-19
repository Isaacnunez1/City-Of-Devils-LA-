--[[
	TruckRun: Fausto buys whole drums of Redline (MAP step 3, DESIGN "the desert route").
	Once you fill drums, Fausto asks every so often if you have some for him. Say yes and they have to be
	brought in a box truck to El Pozo, the dry well out in the desert on his side (Smuggle.Truck.Meet,
	built by DesertBuilder D.pozo). His cousin Chato waits there with a pickup: back the truck up, open
	it and talk to him. Same pay whichever way you come:
	  * through the checkpoint: they open the back of every truck (Smuggle.Found.Cargo in Server.Checkpoint)
	  * the dirt back road and the gap in the fence: the sensors and the patrol trucks (Server.BorderWatch),
	    and a long rough drive where a loaded truck can overheat (below), its dust seen from far off
	    (Client.CarFx).
	The money is cash, dirty, and has to come back over the line too.
	Saved as data.Fausto.Truck = { Next, Order = { N, Left, Until } } (os.time()).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Smuggle = require(ReplicatedStorage.Shared.Smuggle)
local Cars = require(script.Parent.Cars)
local Data = require(script.Parent.Data)
local Dock = require(script.Parent.Dock)
local Inventory = require(script.Parent.Inventory)
local Moderation = require(script.Parent.Moderation)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Use = require(script.Parent.Use)

local TruckRun = {}

local T = Smuggle.Truck
local L, C = Smuggle.Lines, Smuggle.Lines.Chato
local V3 = Vector3.new
local FLAT = V3(1, 0, 1)
local SEED = 9024 -- Chato: always the same face and clothes
local NEAR = 300
local DUSTY = {
	[Enum.Material.Sand] = true, [Enum.Material.Ground] = true, [Enum.Material.Mud] = true, [Enum.Material.Rock] = true,
	[Enum.Material.Sandstone] = true, [Enum.Material.Salt] = true, [Enum.Material.Grass] = true, [Enum.Material.LeafyGrass] = true,
}
local rng = Random.new()
local person -- Chato, while somebody is close
local selling = {}
local rough = {} -- [car] = seconds on dirt since the last roll
local stalls = {} -- [car] = { prompt, at, since }

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function recordOf(player)
	local data = Data.get(player)
	if not data then
		return nil
	end
	data.Fausto = data.Fausto or {}
	data.Fausto.Truck = data.Fausto.Truck or {}
	return data.Fausto.Truck
end

function TruckRun.worth(octane)
	return math.floor(Dock.worth(octane) * T.Pay / 10 + 0.5) * 10
end

local function showWay(player)
	Remotes.Waypoint:FireClient(player, T.Meet + V3(0, 3, 0), "El Pozo", 1500, "light")
end

local function done(t)
	t.Order = nil
	t.Next = os.time() + rng:NextInteger(T.Every[1], T.Every[2])
end

-- He asks if you have them. Nothing starts until you say yes (Phone.deal). Never more than you could fill.
local function newOrder(player, t, asked)
	local want = math.clamp(rng:NextInteger(T.Want[1], T.Want[2]), 1, math.max(T.Want[1], Data.made(player, "Drum")))
	local first = not t.Met
	return Phone.deal(player, "Fausto", t, first and L.TruckHello:format(want) or pick(L.TruckOrder):format(want), {
		Title = want .. " drums", Note = ("El Pozo, box truck. About $%d."):format(TruckRun.worth(90) * want), Yes = "I got you", No = "I don't have any",
	}, T.Every, function()
		t.Met = true
		t.Order = { N = want, Left = want, Until = os.time() + T.Within }
		Phone.text(player, "Fausto", L.TruckWhere)
		showWay(player)
	end, asked)
end

function TruckRun.ask(player) -- they texted him looking for work (Server.Fausto)
	local t = recordOf(player)
	return t ~= nil and not t.Order and Data.made(player, "Drum") >= Config.Wholesale.Drums and newOrder(player, t, true)
end

local function think(player)
	local t = recordOf(player)
	if not t then
		return
	end
	local now = os.time()
	local big = Data.made(player, "Drum") >= Config.Wholesale.Drums
	if t.Order then
		if not big then -- (from before he only wrote to people who fill drums)
			t.Order, t.Met = nil, nil
		elseif now > t.Order.Until then
			if t.Order.Left < t.Order.N then
				Phone.later(player, "Fausto", L.TruckLate, "Truck")
			end
			done(t)
		end
		return
	end
	if not big or t.Off or Data.get(player).Fausto.Off or Protection.isProtected(player) or not Phone.has(player, "Fausto") then -- not in the drum business yet
		return
	end
	if not t.Next then
		t.Next = now + T.First
	elseif now >= t.Next then
		newOrder(player, t)
	end
end

-- What Fausto says when you ask him (Server.Fausto calls this).
function TruckRun.status(player)
	local t = recordOf(player)
	if t and t.Order then
		return ("And %d drums at El Pozo. %d minutes."):format(t.Order.Left, math.max(1, math.floor((t.Order.Until - os.time()) / 60)))
	end
	return nil
end

function TruckRun.where(player)
	local t = recordOf(player)
	if t and t.Order then
		Phone.text(player, "Fausto", L.TruckWhere)
		showWay(player)
		return true
	end
	return false
end

-- The hand-off at El Pozo -------------------------------------------------------------------------
local function truckFor(player)
	local best, nearest
	for _, car in Cars.all do
		local back = car.def.Cargo and not car.gone and car.model:FindFirstChild("Back")
		if back and Cars.mine(player, car) then
			local away = ((back.Position - T.Meet) * FLAT).Magnitude
			if away < T.Near and (not nearest or away < nearest) then
				best, nearest = car, away
			end
		end
	end
	return best
end

local function sell(player, made)
	local t = recordOf(player)
	if not t or not t.Order then
		made:say(pick(C.Idle))
		return
	end
	if selling[player] then
		return
	end
	local car = truckFor(player)
	if not car then
		made:say(pick(C.NoTruck))
		return
	elseif not car.backOpen then
		made:say(pick(C.Shut))
		return
	elseif #(car.record.Drums or {}) == 0 then
		made:say(pick(C.Empty))
		return
	end
	selling[player] = true
	made:say(pick(C.Start))
	made.model:SetAttribute("Act", "Watch")
	local pay, count = 0, 0
	-- the best drums first, only as many as he asked for
	table.sort(car.record.Drums, function(a, b)
		return a < b
	end)
	while #car.record.Drums > 0 and count < t.Order.Left do
		task.wait(T.Unload)
		if car.gone or not car.backOpen or Cars.speedOf(car) > 4 or not player.Parent or not Use.alive(player) then
			break
		end
		local q = table.remove(car.record.Drums)
		Cars.showDrums(car)
		pay += TruckRun.worth(q)
		count += 1
		Remotes.WorldSound:FireAllClients("TrunkOpen", car.model.Back.Position)
	end
	selling[player] = nil
	if made.model.Parent then
		made.model:SetAttribute("Act", "Arms")
	end
	if count == 0 or not player.Parent then
		return
	end
	Inventory.addCash(player, pay, ("Sold %d %s at El Pozo"):format(count, count == 1 and "drum" or "drums"), "crime")
	Moderation.log("Border", ("Sold %d drums to Fausto for $%d"):format(count, pay), player)
	t.Order.Left -= count
	if t.Order.Left <= 0 then
		made:say(pick(C.Paid))
		done(t)
	else
		made:say(C.Short:format(t.Order.N))
	end
end

local function needed()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and ((root.Position - T.Meet) * FLAT).Magnitude < NEAR then
			return true
		end
	end
	return false
end

local function body()
	local want = needed()
	if want and not (person and person:alive() and person.model.Parent) then
		local ok, made = pcall(People.make, T.Meet + V3(0, 3, 0), SEED, "him")
		if not ok or not made then
			return
		end
		person = made
		person.model:SetAttribute("Act", "Arms")
		task.delay(1, function()
			if person == made then
				made:face(T.Meet + V3(0, 0, -12)) -- looking north, where the trucks come from
			end
		end)
		local root = person.root
		local prompt = Use.first(Use.prompt(root, "Talk", "Chato", 0.4))
		prompt.MaxActivationDistance = 7
		Use.on(prompt, root, function(player)
			if person == made then
				made:face(player.Character.HumanoidRootPart.Position)
				sell(player, made)
			end
		end)
	elseif not want and person then
		if person.model.Parent then
			person.model:Destroy()
		end
		person = nil
	end
end

-- Breakdowns: a loaded truck on dirt, out past the city -----------------------------------------
local function outThere(p)
	return p.Z > 500 or (p.X > T.Pinch[1] and p.Z > T.Pinch[2] and p.X < T.Pinch[3] and p.Z < T.Pinch[4])
end

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Include
ray.FilterDescendantsInstances = { workspace.Terrain }

local function onDirt(car)
	local hit = workspace:Raycast(car.root.Position + V3(0, 2, 0), V3(0, -14, 0), ray)
	if not hit or not DUSTY[hit.Material] then
		return false
	end
	-- a road deck or a lot over the sand counts as paved
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { workspace.Terrain, car.model, workspace:FindFirstChild("Cars") }
	local part = workspace:Raycast(car.root.Position + V3(0, 2, 0), V3(0, -14, 0), params)
	return not part or part.Distance > hit.Distance + 0.5
end

local function unstall(car)
	local s = stalls[car]
	stalls[car] = nil
	if s and s.at then
		s.at:Destroy()
	end
	if car.model.Parent then
		car.model:SetAttribute("Stalled", nil)
	end
end

local function stall(car, driver)
	car.model:SetAttribute("Stalled", true)
	local low = car.def.Low
	local at = Instance.new("Attachment")
	at.Name = "Hood"
	at.Position = low and V3(0, low[2] * 0.42, -low[3] * 0.45 - (low[5] or 0)) or V3(0, 2, -9) -- the front of the hood (Client.CarFx place)
	at.Parent = car.root
	local prompt = Use.prompt(at, "Fix", "Engine", T.Fix, Enum.KeyCode.F) -- E belongs to the truck's own doors
	prompt.MaxActivationDistance = 9
	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if stalls[car] and Use.alive(player) and not player:GetAttribute("InCar") and root and (root.Position - at.WorldPosition).Magnitude < 14 then
			unstall(car)
			Remotes.notify(player, L.Fixed)
		end
	end)
	stalls[car] = { at = at, since = os.clock() }
	Remotes.WorldSound:FireAllClients("CarDoor", car.root.Position)
	if driver then
		Remotes.notify(driver, pick(L.Overheat))
	end
end

local function engines(dt)
	for car, s in stalls do
		if car.gone or not car.model.Parent then
			stalls[car] = nil
		elseif os.clock() - s.since > T.Cool then
			unstall(car)
		end
	end
	for _, car in Cars.all do
		local driver = car.seats and car.seats[1] and car.seats[1].who
		if car.def.Cargo and not car.gone and driver and not stalls[car] and #(car.record.Drums or {}) > 0
			and Cars.speedOf(car) > 8 and outThere(car.root.Position) and onDirt(car) then
			rough[car] = (rough[car] or 0) + dt
			if rough[car] >= T.Rough then
				rough[car] = 0
				if rng:NextNumber() < T.Chance then
					stall(car, typeof(driver) == "Instance" and driver or nil)
				end
			end
		end
	end
	for car in rough do
		if car.gone then
			rough[car] = nil
		end
	end
end

function TruckRun.stall(car) -- for tests
	stall(car, nil)
end

function TruckRun.init()
	Players.PlayerRemoving:Connect(function(player)
		selling[player] = nil
	end)
	task.spawn(function()
		local tick = 0
		while true do
			task.wait(1)
			tick += 1
			local ok, err = pcall(engines, 1)
			if not ok then
				warn("TruckRun engines: " .. tostring(err))
			end
			if tick % 2 == 0 then
				ok, err = pcall(body)
				if not ok then
					warn("TruckRun body: " .. tostring(err))
				end
			end
			if tick % 20 == 0 then
				for _, player in Players:GetPlayers() do
					ok, err = pcall(think, player)
					if not ok then
						warn("TruckRun: " .. tostring(err))
					end
				end
			end
		end
	end)
end

return TruckRun
