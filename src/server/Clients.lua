--[[
	Clients: who Beto's boxes go to (DESIGN.md 12b item 15). Every client is a resident
	of The Flats (Server.Residents), so the face at the door is somebody you'll pass on the
	street, and they remember you. Each one gets a way of being from Shared.Clients.

	The first order comes "from Beto" (they got your number from him); after that they're
	saved in your phone under their own name. Saved per player as data.Clients[key] =
	{ N = boxes, Like = how they feel about you }. Server.Deliveries runs the job and asks
	this module who, where, what they say and what they pay.
]]

local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Shared = require(ReplicatedStorage.Shared.Clients)
local Data = require(script.Parent.Data)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Residents = require(script.Parent.Residents)

local Clients = {}

local rng = Random.new()
local cast = {} -- { key, name, kind, def, life, door }
local byKey = {}
local lastOf = setmetatable({}, { __mode = "k" }) -- [player] = the last two who texted: somebody else's turn

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

-- "%s" the address, "%d" the pay.
local function say(line, address, pay)
	return (line:gsub("%%s", address or ""):gsub("%%d", tostring(pay or "")))
end

function Clients.get(key)
	return byKey[key]
end

-- What this player has going with them.
function Clients.record(player, c)
	local data = Data.get(player)
	if not data then
		return nil
	end
	data.Clients = data.Clients or {}
	return data.Clients[c.key]
end

local function evening()
	local hour = Lighting.ClockTime
	return hour >= Shared.Evening[1] and hour <= Shared.Evening[2]
end

-- Who texts next: somebody home, not too close, more often the ones who like you.
function Clients.pick(player, root, new)
	local data = Data.get(player)
	local mine = data and data.Clients or {}
	local list, total = {}, 0
	for _, c in cast do
		local door = c.door
		local life = c.life
		local far = door.Parent and (door.Position - root.Position).Magnitude or 0
		if far > 100 and (door:GetAttribute("OwnerId") or 0) == 0 and os.clock() >= (life.away or 0) and not life.body and not c.busy and not (lastOf[player] and table.find(lastOf[player], c))
			and (not c.def.Evening or evening()) then
			if new and (far > 300 or door.Position.Y > 6.5 or c.def.Wait or c.def.Cop or c.def.Offer or c.def.Evening or c.def.Where ~= "Door" and c.def.Where ~= "Porch") then
				continue -- the first few are simple: somebody at their front door
			end
			local record = mine[c.key]
			local weight = math.max(0.2, 1 + (record and record.Like or 0) * 0.25)
			if record and record.Like <= Shared.Like.Least then
				weight = 0 -- done with you
			end
			total += weight
			table.insert(list, { c, total })
		end
	end
	local roll = rng:NextNumber() * total
	for _, entry in list do
		if roll <= entry[2] then
			lastOf[player] = { entry[1], lastOf[player] and lastOf[player][1] }
			return entry[1]
		end
	end
	return nil
end

-- The text that offers the job. The first one says Beto gave them the number.
function Clients.ask(player, c, address, pay)
	local data = Data.get(player)
	data.Clients = data.Clients or {}
	local first = data.Clients[c.key] == nil
	if first then
		data.Clients[c.key] = { N = 0, Like = 0 }
		Phone.add(player, c.key)
	end
	Phone.text(player, c.key, say(pick(first and c.def.Intro or c.def.Ask), address, pay))
end

-- Pay, after how they feel about you (the cheap one haggles at the door: Server.Deliveries).
function Clients.pay(player, c, pay)
	local record = Clients.record(player, c)
	local like = record and record.Like or 0
	return math.floor(pay * (c.def.Pay or 1) * (1 + like * Shared.Like.Tip) / 5 + 0.5) * 5
end

function Clients.text(player, c, field, address, pay)
	local lines = c.def[field]
	if lines then
		Phone.text(player, c.key, say(pick(lines), address, pay))
		return true
	end
	return false
end

function Clients.line(c, field)
	local lines = c.def[field]
	return lines and pick(lines) or nil
end

-- They stay home while you're on your way.
function Clients.hold(c, seconds)
	c.busy = os.clock() + seconds
	c.door:SetAttribute("Expecting", true) -- (takes the FOR RENT sign down: Server.Property)
	-- inside until it's over: the one who opens the door is made by Server.Deliveries, and there's only one of them
	c.away = os.clock() + seconds
	c.life.away = math.max(c.life.away or 0, c.away)
	task.delay(seconds, function()
		if c.busy and os.clock() >= c.busy - 0.1 then
			c.door:SetAttribute("Expecting", nil)
			c.busy = nil
		end
	end)
end

function Clients.free(c, met) -- met = they came to the door, and are still walking off
	c.door:SetAttribute("Expecting", nil)
	c.busy = nil
	if c.life.away == c.away then -- (not if somebody put them in the hospital)
		c.life.away = os.clock() + (met and 150 or 0)
	end
end

-- Where they meet you, and who.
function Clients.spot(c)
	local upstairs = c.door.Position.Y > 6.5 -- on a walkway: no yard, no gate, no garage up there
	return c.door.CFrame * Shared.Spots[(not upstairs or c.def.Where == "Window" or c.def.Where == "Porch") and c.def.Where or "Door"]
end
function Clients.body(c)
	return c.life.template -- the same face as on the street (nil until it's been made)
end

-- A cop standing near their door?
function Clients.copsNear(c)
	for _, person in People.each() do
		if person.cop and person:alive() and (person.root.Position - c.door.Position).Magnitude < Shared.CopRange then
			return true
		end
	end
	return false
end

-- How it went: they like you more or less, and so does the street.
function Clients.went(player, c, how) -- "fast", "slow", "late"
	local record = Clients.record(player, c)
	if not record then
		return
	end
	local L = Shared.Like
	local change = how == "fast" and L.Fast or how == "late" and L.Late or L.Slow
	record.Like = math.clamp(record.Like + change, L.Least, L.Most)
	if how ~= "late" then
		record.N += 1
	end
	Residents.feel(c.life, player, how == "late" and -4 or how == "fast" and 4 or 2, 0)
end

function Clients.init()
	local homes = workspace:FindFirstChild("Homes")
	for i, life in Residents.list() do
		local address = life.home and life.home.address
		local door = address and homes and homes:FindFirstChild(address)
		if door and door:IsA("BasePart") and not door:GetAttribute("Out") and door:GetAttribute("Size") ~= "Warehouse" then
			local kind = Shared.Order[(#cast % #Shared.Order) + 1]
			local c = { key = "Client" .. life.id, name = life.name, kind = kind, def = Shared.Kinds[kind], life = life, door = door }
			table.insert(cast, c)
			byKey[c.key] = c
			Config.Contacts[c.key] = { Name = life.name, Asks = { "You need another one?" } }
			Phone.onAsk(c.key, function(player)
				Phone.text(player, c.key, pick(c.def.Reply))
			end)
		end
	end
	local names = {}
	for _, c in cast do
		names[c.key] = c.name
	end
	ReplicatedStorage:SetAttribute("Clients", HttpService:JSONEncode(names)) -- Client.Phone adds them as contacts
end

return Clients
