--[[
	Dock: Ozzie buys Redline by the drum at the Terminal 4 workshop, at the south end of the port
	(Config.Port). Back a box truck up to his door with the back open and talk to him: his guys roll
	the drums off one at a time and he pays Port.Share of the street price for each, in cash. It's
	dirty money: you lose it if you die on the way home.
	He texts you the first time you get a drum on a hand truck (Server.Haul).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Cars = require(script.Parent.Cars)
local Data = require(script.Parent.Data)
local Haul = require(script.Parent.Haul)
local Inventory = require(script.Parent.Inventory)
local Moderation = require(script.Parent.Moderation)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Supplier = require(script.Parent.Supplier)
local Use = require(script.Parent.Use)

local Dock = {}

Dock.boost = 1 -- what he pays, times this (a ship in port, Server.Events)

local P = Config.Port
local V3 = Vector3.new
local FLAT = V3(1, 0, 1)
local SEED = 5150 -- always the same face and clothes
local NEAR = 320 -- he's only there while somebody is around
local rng = Random.new()
local person
local selling = {} -- [player] = true while his guys unload

local L = {
	Hello = "This is Ozzie, Terminal 4. Heard you fill drums now. I take them by the truckload. Box truck, back it up to the workshop at the south end of the port.",
	Price = "%d a drum for 90 octane, cash. Better octane, better money. Bring a full truck, it's worth the drive.",
	Where = "The workshop at the south end of Terminal 4, past the truck lot. Back it right up to the door and open it up.",
	NoTruck = { "Where's the truck?", "Bring the truck around to the door first.", "I don't see a truck, man." },
	Shut = { "Open the back up.", "Doors are shut, man." },
	Empty = { "That truck's empty.", "Nothing back there." },
	Start = { "Alright. Boys, get the hand trucks.", "Okay. Roll 'em off.", "Let's go, get it off quick." },
	Paid = { "There you go. Count it in the truck, not here.", "Pleasure. Bring me more.", "Good. Same time next week." },
	Idle = { "You got drums or what?", "I'm busy.", "Forklift's broke again." },
	Busy = "Hold on, they're still on it.",
}

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

-- What one drum is worth to him, by its octane.
function Dock.worth(octane)
	return math.floor(Supplier.canPrice(P.Street, octane or 90) * P.Gallons * P.Share / 10 + 0.5) * 10
end

local function showWay(player)
	Remotes.Waypoint:FireClient(player, P.Buyer + V3(0, 3, 0), "Ozzie", 1200, "light")
end

-- Their box truck, backed up close enough to his door.
local function truckFor(player)
	local best, nearest
	for _, car in Cars.all do
		local back = car.def.Cargo and not car.gone and car.model:FindFirstChild("Back")
		if back and Cars.mine(player, car) then
			local away = ((back.Position - P.Buyer) * FLAT).Magnitude
			if away < P.Near and (not nearest or away < nearest) then
				best, nearest = car, away
			end
		end
	end
	return best
end

local function sell(player, made)
	if selling[player] then
		made:say(L.Busy)
		return
	end
	local car = truckFor(player)
	if not car then
		made:say(pick(L.NoTruck))
		return
	elseif not car.backOpen then
		made:say(pick(L.Shut))
		return
	elseif #(car.record.Drums or {}) == 0 then
		made:say(pick(L.Empty))
		return
	end
	selling[player] = true
	made:say(pick(L.Start))
	made.model:SetAttribute("Act", "Watch")
	local pay, count = 0, 0
	while #car.record.Drums > 0 do
		task.wait(P.Unload)
		if car.gone or not car.backOpen or Cars.speedOf(car) > 4 or not player.Parent or not Use.alive(player) then
			break
		end
		local q = table.remove(car.record.Drums)
		Cars.showDrums(car)
		pay += math.floor(Dock.worth(q) * Dock.boost / 10 + 0.5) * 10
		count += 1
		Remotes.WorldSound:FireAllClients("TrunkOpen", car.model.Back.Position)
	end
	selling[player] = nil
	if made.model.Parent then
		made.model:SetAttribute("Act", "Arms")
	end
	if count > 0 and player.Parent then
		Inventory.addCash(player, pay, ("Sold %d %s at the port"):format(count, count == 1 and "drum" or "drums"), "crime")
		Protection.crime(player, "sold Redline at the port", "Redline")
		Moderation.log("Port", ("Sold %d drums to Ozzie for $%d"):format(count, pay), player)
		made:say(pick(L.Paid))
	end
end

local function needed()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and ((root.Position - P.Buyer) * FLAT).Magnitude < NEAR then
			return true
		end
	end
	return false
end

local function body()
	local want = needed()
	if want and not (person and person:alive() and person.model.Parent) then
		local ok, made = pcall(People.make, P.Buyer + V3(0, 3, 0), SEED, "him")
		if not ok or not made then
			return
		end
		person = made
		person.model:SetAttribute("Act", "Arms")
		task.delay(1, function()
			if person == made then
				made:face(P.Buyer + V3(0, 0, -12)) -- out at the lot, where the trucks back up
			end
		end)
		local root = person.root
		local prompt = Use.first(Use.prompt(root, "Talk", "Ozzie", 0.4))
		prompt.MaxActivationDistance = 7
		Use.on(prompt, root, function(player)
			if person ~= made then
				return
			end
			made:face(player.Character.HumanoidRootPart.Position)
			if Phone.add(player, "Ozzie") then -- you found him on your own
				Phone.text(player, "Ozzie", L.Hello)
			end
			sell(player, made)
		end)
	elseif not want and person then
		if person.model.Parent then
			person.model:Destroy()
		end
		person = nil
	end
end

function Dock.init()
	Haul.onTake(function(player)
		if Phone.add(player, "Ozzie") then
			task.wait(6)
			if player.Parent then
				local data = Data.get(player)
				data.Ozzie = data.Ozzie or {}
				Phone.deal(player, "Ozzie", data.Ozzie, L.Hello, { Title = "Drums for Ozzie", Note = ("Terminal 4, box truck. About $%d each."):format(Dock.worth(90)), Yes = "I got some", No = "Not now" },
					{ 1800, 3000 }, function()
						Phone.text(player, "Ozzie", L.Where)
						showWay(player)
					end, true)
			end
		end
	end)
	Phone.onAsk("Ozzie", function(player, index)
		if index == 1 then
			Phone.text(player, "Ozzie", L.Price:format(Dock.worth(90)))
		else
			Phone.text(player, "Ozzie", L.Where)
			showWay(player)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(2)
			local ok, err = pcall(body)
			if not ok then
				warn("Dock body: " .. tostring(err))
			end
		end
	end)
end

return Dock
