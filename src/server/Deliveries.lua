--[[
	Deliveries: the first money anybody makes here. Beto has boxes that need to be
	somewhere else. New in town, he walks up to you. He hands you a few and his number
	goes in your phone. Then people text: accept one and the door's marked on your
	Maps app. Get there before they give up, hand it over, get paid.
	What's in the boxes: stereos, sneakers, car parts. Fell off a truck.
]]

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Data = require(script.Parent.Data)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Use = require(script.Parent.Use)

local Deliveries = {}

local rng = Random.new()
local offers = {} -- [player] = { id, from, door, pay, ends }
local active = {} -- [player] = { from, door, pay, ends, person, prompt, done }
local nextAt = {} -- [player] = when the next text comes
local approached = {} -- [player] = when Beto last walked up to them
local beto, busy -- him, and who he's on his way to
local LOOKS = 1187 -- always the same face
local SPOT = Vector3.new(24, 0.6, 47)

local ASKS = { "Need one of those boxes at %s. $%d.", "You still got packages? Bring one to %s. $%d.", "%s. One box. $%d when it's in my hands.", "Told my cousin you'd come through. %s, $%d." }
local THANKS = { "That was quick.", "You never came here.", "Good looking out.", "Still sealed? Good.", "Finally. Here." }
local HELLO = { "Boxes don't move themselves.", "You look like you got two working legs.", "Talk quiet. What's up." }

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function carrying(player)
	return Goods.count(Inventory.goods(player), "Parcel")
end

local function soon(player, least, most)
	nextAt[player] = os.clock() + rng:NextNumber(least, most)
end

local function drop(player, why) -- the offer's gone
	local offer = offers[player]
	if offer then
		offers[player] = nil
		Remotes.Offer:FireClient(player, "gone", offer.id, why)
	end
end

local function finish(player)
	local job = active[player]
	if job then
		job.done = true
		active[player] = nil
		if player.Parent then
			Remotes.Waypoint:FireClient(player, nil, "Delivery")
		end
		if job.prompt then
			job.prompt:Destroy()
		end
		if job.person and job.person:alive() then
			job.person:leave()
		end
	end
end

-- Somebody texts --------------------------------------------------------------------------
local function ask(player)
	local data = Data.get(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not data or not root then
		return false
	end
	local doors = {}
	for _, door in workspace.Homes:GetChildren() do
		local far = (door.Position - root.Position).Magnitude
		if far > 100 and door.Position.Y < 6.5 and door:GetAttribute("Size") ~= "Warehouse" and not door:GetAttribute("Out") and (door:GetAttribute("OwnerId") or 0) == 0 then
			table.insert(doors, door)
		end
	end
	if #doors == 0 then
		return false
	end
	local from = "Beto"
	if rng:NextNumber() < 0.4 then
		local known = {}
		for who in data.Customers do
			table.insert(known, who)
		end
		from = known[1] and pick(known) or from
	end
	local door = pick(doors)
	local far = math.min((door.Position - root.Position).Magnitude, 420)
	local pay = math.floor((Config.ParcelPay[1] + far * Config.ParcelPay[2]) * (1 + math.min(data.Courier.N, 20) * 0.015) / 5 + 0.5) * 5
	local offer = { id = HttpService:GenerateGUID(false), from = from, door = door, pay = pay, ends = os.clock() + Config.OfferSeconds }
	offers[player] = offer
	local address = door:GetAttribute("Address") or door.Name
	Phone.text(player, from, pick(ASKS):format(address, pay))
	Remotes.Offer:FireClient(player, "new", offer.id, { Contact = from, Where = address, Pay = pay, Position = door.Position })
	return true
end
Deliveries.force = ask -- for testing from Studio

local function accept(player)
	local offer = offers[player]
	if not offer or active[player] then
		return
	elseif carrying(player) < 1 then
		Remotes.notify(player, "You don't have a package on you.")
		return
	end
	offers[player] = nil
	active[player] = { from = offer.from, door = offer.door, pay = offer.pay, ends = os.clock() + Config.ParcelSeconds }
	Remotes.Offer:FireClient(player, "taken", offer.id)
	Remotes.Waypoint:FireClient(player, offer.door.Position, "Delivery", nil, true)
	task.delay(1.6, Phone.text, player, offer.from, "Bet. Five minutes.")
end

local function handOver(player, job)
	if job.done or active[player] ~= job or not job.person:alive() then
		return
	elseif Inventory.takeGoods(player, "Parcel", 1) < 1 then
		job.person:say("Where's my box?")
		return
	end
	local mine = Data.get(player).Courier
	mine.N += 1
	job.person:say(pick(THANKS))
	Inventory.addCash(player, job.pay, "Delivery", "job", true) -- Beto pays cash and asks nothing: it's dirty
	finish(player)
	if carrying(player) > 0 then
		soon(player, 10, 28)
	else
		task.delay(4, Phone.text, player, "Beto", mine.N <= Config.ParcelHand and "That's all of them? Alright. Come see me, I got more." or pick({ "You're out. Come get more.", "I got another stack here. Come through." }))
	end
end

-- They open up when you're close.
local function comeOut(player, job)
	local front = job.door.CFrame * CFrame.new(1.5, 0, -5.5)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { workspace.Homes, workspace.People }
	local floor = workspace:Raycast(Vector3.new(front.X, job.door.Position.Y + 1, front.Z), Vector3.new(0, -14, 0), params)
	local person = People.make(floor and floor.Position or Vector3.new(front.X, 0.6, front.Z), rng:NextInteger(1000, 90000), "him")
	if job.done then
		person:remove()
		return
	end
	job.person = person
	person:face((front * CFrame.new(0, 0, -10)).Position)
	local prompt = Use.prompt(person.root, "Hand it over", "One package", 0.6)
	prompt.Parent = nil
	prompt:SetAttribute("OnlyFor", player.UserId)
	CollectionService:AddTag(prompt, "Private")
	prompt.Parent = person.root
	job.prompt = prompt
	Use.on(prompt, person.root, function(who)
		if who == player then
			handOver(player, job)
		end
	end)
	person.onScare = function()
		if not job.done then
			Phone.text(player, job.from, "I heard shots. Forget it. Keep the box.")
			finish(player)
			soon(player, 30, 60)
		end
	end
	person.onFall = function()
		finish(player)
		soon(player, 60, 120)
	end
end

-- Beto ---------------------------------------------------------------------------------------------
local function give(player)
	local got = Inventory.addGoods(player, "Parcel", Config.ParcelHand)
	if got < 1 then
		beto:say("You're loaded down. Go empty your pockets first.")
		return
	end
	Remotes.notify(player, got .. (got == 1 and " package" or " packages") .. " to move.")
	if Phone.add(player, "Beto") then
		beto:say("People text you, you bring it. Don't open nothing.")
		task.delay(5, Phone.text, player, "Beto", "It's Beto. I gave your number to some people. They'll text you where.")
		soon(player, 14, 20)
	else
		beto:say(pick({ "Same deal. Go.", "Keep them dry.", "You're making me look good." }))
		soon(player, 8, 22)
	end
end

local function talk(player)
	if player:GetAttribute("OnDuty") then
		beto:say("I'm just waiting on my ride, officer.")
		return
	end
	local left, known = carrying(player), Phone.has(player, "Beto")
	if left > 0 then
		beto:say(("You still got %d on you. Move those first."):format(left))
		return
	end
	local function open(line, asked)
		local choices = { { "take", known and "Give me some more." or "I'll move them." } }
		if not asked then
			table.insert(choices, { "what", "What's in them?" })
		end
		table.insert(choices, { "leave", "Not today." })
		Dialog.open(player, beto.root, "Beto", line, choices, function(index)
			if index == "what" then
				open("Stereos, sneakers, car parts. Fell off a truck. You don't open them, I don't ask where you went.", true)
			elseif index == "take" and beto and beto:alive() and carrying(player) == 0 then
				give(player)
			end
		end)
	end
	open(known and pick(HELLO) or "You look like you could use some money. I got boxes that need to be somewhere else.")
end

local function arrive(position) -- him, standing there
	beto = People.make(position, LOOKS, "him")
	local me = beto
	me.brave = true
	local prompt = Use.prompt(me.root, "Talk", "Beto")
	prompt.MaxActivationDistance = 8
	Use.on(prompt, me.root, talk)
	me.onFall = function()
		busy, beto = nil, nil
		task.delay(90, arrive, SPOT)
	end
	me:face(position + Vector3.new(0, 0, 10))
	while me:alive() do
		task.wait(rng:NextNumber(6, 14))
		if not busy then
			me.model:SetAttribute("Act", pick({ "Burner", "Watch", "Arms" }))
		end
	end
end

-- He walks up to somebody new, says his piece, and goes back to his corner.
local function approach(player)
	local function rootOf()
		return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	end
	local root = rootOf()
	if busy or not beto or not beto:alive() or not root then
		return
	end
	busy = player
	approached[player] = os.clock()
	if (beto.root.Position - root.Position).Magnitude > 110 then -- around the nearest corner they can't see
		local corner = People.hiddenCorner(root.Position, 32, 100)
		beto.trip += 1
		beto.model:PivotTo(CFrame.new(corner + Vector3.new(0, (beto.model:GetAttribute("StandHeight") or 3) + 0.1, 0)))
	end
	beto.model:SetAttribute("Act", nil)
	for _ = 1, 4 do -- they might be walking too
		root = rootOf()
		if not root or player:GetAttribute("Inside") or not beto or not beto:alive() then
			break
		end
		local way = (beto.root.Position - root.Position) * Vector3.new(1, 0, 1)
		if way.Magnitude < 11 then
			break
		end
		beto:go(root.Position + way.Unit * 6 - Vector3.new(0, 2.6, 0), 9)
	end
	root = rootOf()
	if root and beto and beto:alive() and (beto.root.Position - root.Position).Magnitude < 16 then
		beto:face(root.Position)
		beto:say("Ay. You new around here? Come here a second.")
		local since = os.clock()
		while os.clock() - since < 24 and player.Parent and beto and beto:alive() and not Phone.has(player, "Beto") do
			task.wait(0.5)
		end
		task.wait(5)
	end
	if beto and beto:alive() then
		beto:go(SPOT)
	end
	busy = nil
end

-- Keeping up with it -----------------------------------------------------------------------------------
local function follow(player, now)
	local job, offer = active[player], offers[player]
	local free = Use.alive(player) and not player:GetAttribute("NoPhone") and not player:GetAttribute("OnDuty") and not player:GetAttribute("Jailed")
	if job then
		if carrying(player) < 1 then
			Phone.text(player, job.from, "Beto said you lost the box. Forget it.")
			finish(player)
		elseif now > job.ends then
			Phone.text(player, job.from, "I'm not standing out here all night. Forget it.")
			finish(player)
			soon(player, 25, 50)
		elseif not job.person and not job.coming and Use.alive(player) and Use.near(player, job.door, 100) then
			job.coming = true
			task.spawn(comeOut, player, job)
		end
	elseif offer then
		if now > offer.ends then
			drop(player, "Somebody else took it.")
			soon(player, 12, 30)
		end
	elseif now > nextAt[player] then
		soon(player, 20, 45)
		if free and carrying(player) > 0 then
			ask(player)
		end
	end
	if not busy and free and not Phone.has(player, "Beto") and not player:GetAttribute("Inside") and not player:GetAttribute("InCar") and now - (approached[player] or -999) > 200 then
		task.spawn(function()
			local ok, problem = pcall(approach, player)
			if not ok then
				busy = nil
				warn("Beto: " .. tostring(problem))
			end
		end)
	end
end

function Deliveries.setup(player)
	approached[player] = os.clock() - 190 -- ten seconds to look around first
	soon(player, 20, 40)
end

function Deliveries.cleanup(player)
	finish(player)
	offers[player], nextAt[player], approached[player] = nil, nil, nil
	if busy == player then
		busy = nil
	end
end

function Deliveries.init()
	task.spawn(arrive, SPOT)
	Phone.onAsk("Beto", function(player, index)
		if index == 1 then
			Phone.text(player, "Beto", "Same spot. Plaza, 7th St side.")
			Remotes.Waypoint:FireClient(player, SPOT, "Beto", 240)
		elseif carrying(player) < 1 then
			Phone.text(player, "Beto", "You're empty. Come get some more first.")
		elseif active[player] or offers[player] then
			Phone.text(player, "Beto", "One at a time.")
		else
			Phone.text(player, "Beto", "Let me ask around.")
			soon(player, 4, 9)
		end
	end)
	Security.on(Remotes.Offer, { rate = 2, burst = 4, types = { "string", "string" } }, function(player, what, id)
		local offer = offers[player]
		if not offer or offer.id ~= id or player:GetAttribute("NoPhone") then
			return
		elseif what == "accept" then
			accept(player)
		elseif what == "pass" then
			drop(player, "Passed")
			soon(player, 15, 35)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				if nextAt[player] then
					follow(player, now)
				end
			end
		end
	end)
end

return Deliveries
