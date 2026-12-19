--[[
	ShipRun: smuggling by sea (MAP step 6). Teo, the bosun of the Estrella del Sur, the old freighter at
	Pier 9 (PortBuilder P.ships), takes drums of Redline aboard and sails them south. Once you know Ozzie,
	Teo texts every so often for a number of drums: drive them into Terminal 4 in a box truck after dark,
	back it up to the bow at the north end of Pier 9, open it and talk to him. His crew rolls them into
	the sling. He pays more than Ozzie, less than Fausto's long desert run.
	The risk is the port itself:
	  * he's only on the quay at night (Smuggle.Ship.Night): in the day customs walk the quay
	  * a port cop at the truck gate may note a truck coming in with drums in it (crime Docks)
	The money is cash, dirty.
	Saved as data.Ship = { Next, Met, Order = { N, Left, Until } } (os.time()).
]]

local Lighting = game:GetService("Lighting")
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

local ShipRun = {}

local S = Smuggle.Ship
local L, C = S.Lines, S.Lines.Teo
local V3 = Vector3.new
local FLAT = V3(1, 0, 1)
local SEED = 6620 -- Teo: always the same face and clothes
local NEAR = 300
local rng = Random.new()
local person -- Teo, while somebody is close at night
local selling = {}
local inPort = {} -- [car] = inside Terminal 4 the last time we looked (nil = not seen yet)

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function recordOf(player)
	local data = Data.get(player)
	if not data then
		return nil
	end
	data.Ship = data.Ship or {}
	return data.Ship
end

function ShipRun.worth(octane)
	return math.floor(Dock.worth(octane) * S.Pay / 10 + 0.5) * 10
end

function ShipRun.night()
	local hour = Lighting.ClockTime
	return hour >= S.Night[1] or hour < S.Night[2]
end

local function showWay(player)
	Remotes.Waypoint:FireClient(player, S.Meet + V3(0, 3, 0), "Pier 9", 1200, "light")
end

local function done(t)
	t.Order = nil
	t.Next = os.time() + rng:NextInteger(S.Every[1], S.Every[2])
end

-- He asks if you have them. Nothing starts until you say yes (Phone.deal). Never more than you could fill.
local function newOrder(player, t, forced, asked)
	local want = math.clamp(rng:NextInteger(S.Want[1], S.Want[2]), 1, math.max(S.Want[1], Data.made(player, "Drum")))
	local function start()
		t.Order = { N = want, Left = want, Until = os.time() + S.Within }
		showWay(player)
	end
	if forced then
		start()
		return true
	end
	return Phone.deal(player, "Teo", t, pick(L.Order):format(want), {
		Title = want .. " drums", Note = ("Pier 9, after dark. About $%d."):format(ShipRun.worth(90) * want), Yes = "I got you", No = "I don't have any",
	}, S.Every, function()
		Phone.text(player, "Teo", L.Where)
		start()
	end, asked)
end

local function think(player)
	local t = recordOf(player)
	if not t then
		return
	end
	local now = os.time()
	if t.Order then
		if now > t.Order.Until then
			if t.Order.Left < t.Order.N then
				Phone.later(player, "Teo", L.Late, "Teo")
			end
			done(t)
		end
		return
	end
	if t.Off or Data.made(player, "Drum") < Config.Wholesale.Drums or not Phone.has(player, "Teo") then -- he only writes people he's met
		return
	end
	if not t.Next then
		t.Next = now + S.First
	elseif now >= t.Next then
		newOrder(player, t)
	end
end

-- You found him at Pier 9, or somebody sent you (Server.Primer). Only people who fill drums.
function ShipRun.meet(player)
	local t = recordOf(player)
	if t and not Protection.isProtected(player) and Data.made(player, "Drum") >= Config.Wholesale.Drums and Phone.add(player, "Teo") then
		t.Met = true
		Phone.later(player, "Teo", L.Hello, "Teo")
		return true
	end
	return false
end

function ShipRun.order(player) -- for tests: an order right now
	local t = recordOf(player)
	if t then
		t.Met = true
		Phone.add(player, "Teo")
		newOrder(player, t, true)
		return t.Order
	end
end

-- The hand-off at Pier 9 -------------------------------------------------------------------------
local function truckFor(player)
	local best, nearest
	for _, car in Cars.all do
		local back = car.def.Cargo and not car.gone and car.model:FindFirstChild("Back")
		if back and Cars.mine(player, car) then
			local away = ((back.Position - S.Meet) * FLAT).Magnitude
			if away < S.Near and (not nearest or away < nearest) then
				best, nearest = car, away
			end
		end
	end
	return best
end

local function sell(player, made)
	local t = recordOf(player)
	if not t or not t.Order then
		made:say(ShipRun.meet(player) and C.Met or pick(C.Idle))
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
	table.sort(car.record.Drums, function(a, b) -- the best drums first, only as many as he asked for
		return a < b
	end)
	while #car.record.Drums > 0 and count < t.Order.Left do
		task.wait(S.Unload)
		if car.gone or not car.backOpen or Cars.speedOf(car) > 4 or not player.Parent or not Use.alive(player) then
			break
		end
		local q = table.remove(car.record.Drums)
		Cars.showDrums(car)
		pay += ShipRun.worth(q)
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
	Inventory.addCash(player, pay, ("Sold %d %s at Pier 9"):format(count, count == 1 and "drum" or "drums"), "crime")
	Moderation.log("Port", ("Sold %d drums to Teo for $%d"):format(count, pay), player)
	t.Order.Left -= count
	if t.Order.Left <= 0 then
		made:say(pick(C.Paid))
		done(t)
	else
		made:say(C.Short:format(t.Order.N))
	end
end

local function needed()
	if not ShipRun.night() then
		return false
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and ((root.Position - S.Meet) * FLAT).Magnitude < NEAR then
			return true
		end
	end
	return false
end

local function body()
	local want = needed()
	if want and not (person and person:alive() and person.model.Parent) then
		local ok, made = pcall(People.make, S.Meet + V3(0, 3, 0), SEED, "him")
		if not ok or not made then
			return
		end
		person = made
		made.model:SetAttribute("Act", "Arms")
		task.delay(1, function()
			if person == made then
				made:face(S.Meet + V3(12, 0, 0)) -- toward the yard, where the trucks come from
			end
		end)
		local root = made.root
		local prompt = Use.first(Use.prompt(root, "Talk", "Teo", 0.4))
		prompt.MaxActivationDistance = 7
		Use.on(prompt, root, function(player)
			if person == made then
				made:face(player.Character.HumanoidRootPart.Position)
				if ShipRun.night() then
					sell(player, made)
				else
					made:say(pick(C.Day))
				end
			end
		end)
	elseif not want and person then
		if person.model.Parent then
			person.model:Destroy()
		end
		person = nil
	end
end

-- The truck gate: a port cop may note a truck coming in with drums in it --------------------------
local function inside(p)
	local b = S.Port
	return p.X > b[1] and p.X < b[2] and p.Z > b[3] and p.Z < b[4]
end

local function gate()
	for _, car in Cars.all do
		if car.gone or not car.def.Cargo then
			inPort[car] = nil
			continue
		end
		local now = inside(car.root.Position)
		if now and inPort[car] == false then -- came in from outside (one brought to you here doesn't count)
			local driver = car.seats and car.seats[1] and car.seats[1].who
			if typeof(driver) == "Instance" and driver:IsA("Player") and #(car.record.Drums or {}) > 0 and rng:NextNumber() < S.Spotted then
				Remotes.notify(driver, L.Gate)
				Protection.crime(driver, "drove drums into the port", "Docks")
			end
		end
		inPort[car] = now
	end
end

function ShipRun.init()
	Phone.onAsk("Teo", function(player, index)
		local t = recordOf(player)
		if index == 1 then
			if t and t.Order then
				Phone.text(player, "Teo", L.Status:format(t.Order.Left, math.max(1, math.floor((t.Order.Until - os.time()) / 60))))
			elseif not t or Data.made(player, "Drum") < Config.Wholesale.Drums or not newOrder(player, t, false, true) then
				Phone.text(player, "Teo", L.None)
			end
		elseif index == 2 then
			Phone.text(player, "Teo", L.Where)
			showWay(player)
		else
			Phone.text(player, "Teo", L.When)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		selling[player] = nil
	end)
	task.spawn(function()
		local tick = 0
		while true do
			task.wait(1)
			tick += 1
			local ok, err = pcall(gate)
			if not ok then
				warn("ShipRun gate: " .. tostring(err))
			end
			if tick % 2 == 0 then
				ok, err = pcall(body)
				if not ok then
					warn("ShipRun body: " .. tostring(err))
				end
			end
			if tick % 20 == 0 then
				for _, player in Players:GetPlayers() do
					ok, err = pcall(think, player)
					if not ok then
						warn("ShipRun: " .. tostring(err))
					end
				end
			end
		end
	end)
end

return ShipRun
