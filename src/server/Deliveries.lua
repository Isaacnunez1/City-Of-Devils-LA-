--[[
	Deliveries: the first money anybody makes here. Beto has boxes that need to be
	somewhere else. New in town, he calls you over when you walk by. He hands you a few and his number
	goes in your phone. Then people text: accept one and the door's marked on your
	Maps app. Get there before they give up, hand it over, get paid.
	What's in the boxes: stereos, sneakers, car parts. Fell off a truck.
	Who texts is a client (Server.Clients): a resident with a face, a home and a way of being.
	Trust (DESIGN.md 12b, numbers in Config.Courier): every box delivered is a point, letting him
	down costs some. A regular gets more boxes, more pay and texts; a trusted courier borrows his van
	(car.lent) for runs to the other districts and brings it back to get paid.
]]

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Cars = require(script.Parent.Cars)
local Clients = require(script.Parent.Clients)
local ClientData = require(ReplicatedStorage.Shared.Clients)
local Machines = require(script.Parent.Machines)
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
local called = {} -- [player] = when Beto last called them over
local ignored = {} -- [player] = offers in a row they never answered (a couple of those and people stop asking)
local runs = {} -- [player] = a van run: { car, own, stops, at, earned, ends }
local pingAt = {} -- [player] = when Beto texts a regular he has work
local beto -- him
local LOOKS = 1187 -- always the same face
local SPOT = Vector3.new(24, 0.6, 47)
Deliveries.SPOT = SPOT -- the admin panel's "Go to"

local ASKS = { "Need one of those boxes at %s. $%d.", "You still got packages? Bring one to %s. $%d.", "%s. One box. $%d when it's in my hands.", "Told my cousin you'd come through. %s, $%d." }
local THANKS = { "That was quick.", "You never came here.", "Good looking out.", "Still sealed? Good.", "Finally. Here." }
local HELLO = { "Boxes don't move themselves.", "You look like you got two working legs.", "Talk quiet. What's up." }

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function carrying(player)
	return Goods.count(Inventory.goods(player), "Parcel")
end

-- Trust ---------------------------------------------------------------------------------------------------
local C = Config.Courier
local function courier(player)
	local data = Data.get(player)
	if not data then
		return nil
	end
	local mine = data.Courier
	mine.Trust = mine.Trust or mine.N -- saves from before trust: every box they moved counts
	return mine
end
local function level(player) -- 1 new face, 2 regular, 3 trusted
	local mine = courier(player)
	local t = mine and mine.Trust or 0
	return t >= C.Trusted and 3 or t >= C.Regular and 2 or 1
end
Deliveries.level = level
local UP = {
	[2] = "You been solid. From now on I give you five at a time, and I'll hit you up when I got work.",
	[3] = "Come see me. I got a van that needs driving, and it pays a lot better than walking.",
}
local function trust(player, change)
	local mine = courier(player)
	if not mine then
		return
	end
	local was = level(player)
	mine.Trust = math.max(0, mine.Trust + change)
	local now = level(player)
	player:SetAttribute("Trust", mine.Trust)
	if now > was and UP[now] then
		Phone.later(player, "Beto", UP[now], "Trust")
	elseif now < was then
		Phone.later(player, "Beto", now == 1 and "I can't keep covering for you. Back to walking." or "You been slipping. No more van for now.", "Trust")
	end
end
Deliveries.trust = trust

local function back(player) -- working for him again
	local mine = courier(player)
	if mine then
		mine.Quiet, mine.Miss = nil, nil
	end
end

local function soon(player, least, most)
	nextAt[player] = os.clock() + rng:NextNumber(least, most)
end

local function drop(player, why) -- the offer's gone
	local offer = offers[player]
	if offer then
		offers[player] = nil
		if offer.client then
			Clients.free(offer.client)
		end
		Remotes.Offer:FireClient(player, "gone", offer.id, why)
	end
end

local function finish(player, how) -- how = what the job's card on the phone says from now on
	local job = active[player]
	if job then
		if job.id and player.Parent then
			Remotes.Offer:FireClient(player, "over", job.id, how or "Called off")
		end
		job.done = true
		active[player] = nil
		if job.client then
			Clients.free(job.client, job.person ~= nil)
		end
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
	local new = data.Courier.N < Config.ParcelNew -- the first few are close by, with nothing tricky about them
	local doors, close = {}, {}
	for _, door in workspace.Homes:GetChildren() do
		local far = (door.Position - root.Position).Magnitude
		if far > 100 and far < 260 and new and door.Position.Y < 6.5 and door:GetAttribute("Size") ~= "Warehouse" and not door:GetAttribute("Out") and (door:GetAttribute("OwnerId") or 0) == 0 then
			table.insert(close, door)
		end
		if far > 100 and door.Position.Y < 6.5 and door:GetAttribute("Size") ~= "Warehouse" and not door:GetAttribute("Out") and (door:GetAttribute("OwnerId") or 0) == 0 then
			table.insert(doors, door)
		end
	end
	doors = #close > 0 and close or doors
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
	local client = Clients.pick(player, root, new) -- somebody who lives here, if anybody's home
	local door = client and client.door or pick(doors)
	local far = math.min((door.Position - root.Position).Magnitude, 420)
	local pay = math.floor((Config.ParcelPay[1] + far * Config.ParcelPay[2]) * (1 + math.min(data.Courier.N, 20) * 0.015) * C.Pay[level(player)] / 5 + 0.5) * 5
	local address = door:GetAttribute("Address") or door.Name
	if client then
		from = client.key
		pay = Clients.pay(player, client, pay)
		Clients.hold(client, Config.OfferSeconds + Config.ParcelSeconds + 30)
	end
	local offer = { id = HttpService:GenerateGUID(false), from = from, door = door, pay = pay, ends = os.clock() + Config.OfferSeconds, client = client }
	offers[player] = offer
	if client then
		Clients.ask(player, client, address, pay)
	else
		Phone.text(player, from, pick(ASKS):format(address, pay))
	end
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
	offers[player], ignored[player] = nil, nil
	active[player] = { id = offer.id, from = offer.from, door = offer.door, pay = offer.pay, ends = os.clock() + Config.ParcelSeconds, at = os.clock(), client = offer.client }
	Remotes.Offer:FireClient(player, "taken", offer.id)
	Remotes.Waypoint:FireClient(player, offer.door.Position, "Delivery", nil, true)
	if offer.client then
		task.delay(1.6, Clients.text, player, offer.client, "Ok")
	else
		task.delay(1.6, Phone.text, player, offer.from, "Bet. Five minutes.")
	end
end

local nextStop -- (player, run): further down

local function inBack(run) -- the boxes still in the van (or their own car)
	local car = run and run.car
	return car and not car.gone and Goods.count(car.record.Trunk.Items, "Parcel") or 0
end

local function handOver(player, job)
	if job.done or job.paying or active[player] ~= job or not job.person:alive() then
		return
	end
	local want = job.boxes or 1
	local run = job.run
	if run then -- from their hands first, then from the back if it's parked right there
		local have = carrying(player)
		local near = run.car and not run.car.gone and (run.car.root.Position - job.person.root.Position).Magnitude < 30
		if have + (near and inBack(run) or 0) < want then
			job.person:say(near and "That's not all of it." or "Where's the rest? Bring the van around.")
			return
		end
		local took = Inventory.takeGoods(player, "Parcel", want)
		if took < want then
			Goods.take(run.car.record.Trunk.Items, "Parcel", want - took)
			Machines.touch(run.car.trunk)
		end
	elseif Inventory.takeGoods(player, "Parcel", 1) < 1 then
		job.person:say("Where's my box?")
		return
	end
	local mine = courier(player)
	mine.N += want
	trust(player, run and 0 or 1)
	local client = job.client
	if client then
		job.paying = true -- nobody hands it over twice, and the job waits while they look at it or count
		local pay = job.pay
		if client.def.Check then -- opens it and looks before paying
			job.person:say(Clients.line(client, "Check"))
			task.wait(2.6)
		end
		if client.def.Offer and not job.neighbor then -- tries to pay less: take it or push back
			local low = math.floor(pay * 0.7 / 5 + 0.5) * 5
			local answered = Instance.new("BindableEvent")
			local said = nil
			Dialog.open(player, job.person.root, client.name, (Clients.line(client, "Offer"):gsub("%%d", tostring(low))), {
				{ "take", "Take the $" .. low },
				{ "push", '"We said $' .. pay .. '."' },
			}, function(key)
				said = key
				answered:Fire()
			end, function()
				answered:Fire()
			end)
			task.delay(20, answered.Fire, answered)
			answered.Event:Wait()
			answered:Destroy()
			Dialog.close(player)
			if said == "push" and rng:NextNumber() < 0.65 then
				job.person:say(Clients.line(client, "Gave"))
			else
				pay = low
				job.person:say(said == "push" and Clients.line(client, "Kept") or Clients.line(client, "Thanks"))
			end
		else
			job.person:say(job.neighbor and "Thanks." or Clients.line(client, "Thanks"))
		end
		if client.def.Gift and not job.neighbor then -- a plate or a cold drink with the money
			Inventory.addGoods(player, pick(client.def.Gift), 1)
		end
		Inventory.addCash(player, pay, "Delivery", "job", true)
		local left = (job.ends - os.clock()) / Config.ParcelSeconds
		Clients.went(player, client, left > ClientData.Fast and "fast" or "slow")
	else
		job.person:say(pick(THANKS))
		if run and not run.own then
			run.earned += job.pay -- paid when the van's back
		else
			Inventory.addCash(player, job.pay, "Delivery", "job", true) -- Beto pays cash and asks nothing: it's dirty
		end
	end
	finish(player, "Delivered")
	if run then
		nextStop(player, run)
	elseif carrying(player) > 0 then
		soon(player, 5, 10)
	elseif Phone.settled(player) or mine.N > Config.ParcelHand then -- (after the very first ones it's Nene who writes: Server.Primer)
		task.delay(4, Phone.text, player, "Beto", pick({ "You're out. Come get more.", "I got another stack here. Come through." }))
	end
end

-- They open up when you're close.
local function comeOut(player, job)
	local client = job.client
	local easy = not Phone.settled(player) -- the first ones are just: walk up, hand it over
	if client and client.def.Wait and not job.waited and not easy then -- not home yet: wait a minute
		job.waited = true
		Clients.text(player, client, "Wait")
		task.wait(rng:NextNumber(25, 40))
	end
	if client and client.def.Cop and not job.circled and not easy and Clients.copsNear(client) then -- a cop on the street: go around
		job.circled = true
		Clients.text(player, client, "Cop")
		task.wait(ClientData.CopWait)
	end
	if job.done then
		return
	end
	local front = client and Clients.spot(client) or job.door.CFrame * CFrame.new(1.5, 0, -5.5)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { workspace.Homes, workspace.People }
	local floor = workspace:Raycast(Vector3.new(front.X, job.door.Position.Y + 1, front.Z), Vector3.new(0, -14, 0), params)
	local who = rng:NextInteger(1000, 90000)
	if client then
		job.neighbor = not client.def.Brother and rng:NextNumber() < ClientData.Neighbor -- somebody else takes it in
		if not job.neighbor and not client.def.Brother then
			who = Clients.body(client) or client.life.seed -- the same face you see on the street
		end
	end
	local person = People.make(floor and floor.Position or Vector3.new(front.X, 0.6, front.Z), who, "him")
	if client then
		task.delay(0.6, function()
			if person:alive() then
				person:say(job.neighbor and pick(ClientData.NeighborLines) or Clients.line(client, "Door"))
			end
		end)
	end
	if job.done then
		person:remove()
		return
	end
	job.person = person
	person:face((front * CFrame.new(0, 0, -10)).Position)
	local many = (job.boxes or 1) > 1
	local prompt = Use.first(Use.prompt(person.root, many and "Hand them over" or "Hand it over", many and job.boxes .. " packages" or "One package", 0.6))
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
			Phone.text(player, job.from, job.run and "I heard shots. Forget it, I'm not coming out." or "I heard shots. Forget it. Keep the box.")
			finish(player)
			if job.run then
				job.run.missed = true
				nextStop(player, job.run)
			else
				soon(player, 30, 60)
			end
		end
	end
	person.onFall = function()
		finish(player)
		if job.run then
			job.run.missed = true
			nextStop(player, job.run)
		else
			soon(player, 60, 120)
		end
	end
end

-- Van runs -------------------------------------------------------------------------------------------------
-- A load in the back, a few stops in the other districts (doors with Out), then the van back to him.
local function outOfTown(count)
	local doors = {}
	for _, door in workspace.Homes:GetChildren() do
		if door:GetAttribute("Out") and door.Position.Y < 12 and door:GetAttribute("Size") ~= "Warehouse" and (door:GetAttribute("OwnerId") or 0) == 0 then
			table.insert(doors, door)
		end
	end
	local picked = {}
	for _ = 1, 60 do
		if #picked >= count or #doors == 0 then
			break
		end
		local door = table.remove(doors, rng:NextInteger(1, #doors))
		local apart = true
		for _, other in picked do
			if (other.Position - door.Position).Magnitude < 160 then
				apart = false
			end
		end
		if apart then
			table.insert(picked, door)
		end
	end
	-- in the order you'd drive them: always the nearest one next
	local route, from = {}, SPOT
	while #picked > 0 do
		local best, at = math.huge, 1
		for i, door in picked do
			local far = (door.Position - from).Magnitude
			if far < best then
				best, at = far, i
			end
		end
		local door = table.remove(picked, at)
		table.insert(route, door)
		from = door.Position
	end
	return route
end

local function endRun(player, how) -- "back", "done" (their own car), "gone" (they didn't bring it back), "left"
	local run = runs[player]
	if not run then
		return
	end
	runs[player] = nil
	finish(player)
	local car = run.car
	if player.Parent then
		Remotes.Waypoint:FireClient(player, nil, "Van")
	end
	local mine = courier(player)
	if how == "back" then
		local hurt = car.record.Hurt or 0
		local repair = math.floor(hurt * C.Van.Repair / 5 + 0.5) * 5
		local pay = math.max(0, run.earned - repair)
		if pay > 0 then
			Inventory.addCash(player, pay, "Van run", "job", true)
		end
		if hurt > 60 then
			trust(player, -C.Van.Wreck)
			Phone.text(player, "Beto", ("Look at my van. $%d of that is going to fixing it."):format(repair))
		else
			trust(player, run.missed and 0 or C.Van.Run)
			Phone.text(player, "Beto", repair > 0 and ("Good run. I took $%d out for the dents."):format(repair) or pick({ "Good run. Same time next week.", "Keys on the seat. Good looking out." }))
		end
	elseif how == "done" then
		trust(player, run.missed and 0 or C.Van.Run)
		Phone.text(player, "Beto", "That's all of them. Good work.")
	elseif how == "gone" and not run.own then
		trust(player, -C.Van.Abandon)
		if mine then
			mine.Ban = os.time() + C.Van.Ban
		end
		Phone.text(player, "Beto", "Where's my van? Don't even call me about the van for a while.")
	end
	if car and not car.gone and not run.own then
		-- out of their hands: the parcels go back with it, nobody can drive it off
		car.lent = nil
		Goods.take(car.record.Trunk.Items, "Parcel", 999)
		Machines.touch(car.trunk)
		task.spawn(function()
			while not car.gone and Cars.busy(car) do
				task.wait(5)
			end
			if not car.gone then
				Cars.remove(car)
			end
		end)
	elseif car and not car.gone and run.own then
		Goods.take(car.record.Trunk.Items, "Parcel", 999) -- whatever's left, he gets back some other way
		Machines.touch(car.trunk)
	end
end

function nextStop(player, run)
	run.at += 1
	local stop = run.stops[run.at]
	if not stop then
		if run.own then
			endRun(player, "done")
		else
			run.returning = true
			Phone.text(player, "Beto", "That's the last one. Bring my van back to the plaza.")
			Remotes.Waypoint:FireClient(player, run.home, "Van", nil, true)
		end
		return
	end
	local job = { from = "Beto", door = stop.door, pay = stop.pay, ends = run.ends, boxes = stop.boxes, run = run }
	active[player] = job
	local address = stop.door:GetAttribute("Address") or stop.door.Name
	Phone.text(player, "Beto", ("%s: %d %s, %s. $%d."):format(stop.door:GetAttribute("Out"), stop.boxes, stop.boxes == 1 and "box" or "boxes", address, stop.pay))
	Remotes.Waypoint:FireClient(player, stop.door.Position, "Delivery", nil, true)
end

local function startRun(player, own)
	local doors = outOfTown(rng:NextInteger(C.Van.Stops[1], C.Van.Stops[2]))
	if #doors == 0 then
		beto:say("Nobody's buying out there today. Come back later.")
		return
	end
	local car
	if own then
		car = own
		if Goods.room(car.record.Trunk.Items, car.def.Trunk, "Parcel") < C.Van.Boxes[1] then
			beto:say("Your trunk's full of junk. Clear it out first.")
			return
		end
	else
		local spot = Cars.free(beto.root.Position, "Van")
		car = Cars.spawn(nil, { Id = HttpService:GenerateGUID(false), Kind = "Van", Tint = 1, Hurt = 0, Trunk = { Items = {}, Cash = 0, Guns = {} } }, spot)
		car.lent = player
		car.model:SetAttribute("Lent", player.UserId)
	end
	local boxes = rng:NextInteger(C.Van.Boxes[1], C.Van.Boxes[2])
	if own then
		boxes = math.min(boxes, Goods.room(car.record.Trunk.Items, car.def.Trunk, "Parcel"))
	end
	Goods.add(car.record.Trunk.Items, "Parcel", boxes)
	Machines.touch(car.trunk)
	local stops, left = {}, boxes
	for i, door in doors do
		local n = i == #doors and left or math.max(1, math.floor(boxes / #doors + rng:NextNumber(-1, 1) + 0.5))
		n = math.min(n, left - (#doors - i))
		left -= n
		local far = math.min((door.Position - beto.root.Position).Magnitude, 1600)
		table.insert(stops, { door = door, boxes = n, pay = math.floor((C.Van.PerBox + far * 0.03) * n / 5 + 0.5) * 5 })
	end
	back(player)
	local run = { car = car, own = own ~= nil, stops = stops, at = 0, earned = 0, ends = os.clock() + C.Van.Minutes * 60, home = SPOT }
	runs[player] = run
	if own then
		beto:say(("%d in your trunk. Don't get pulled over."):format(boxes))
	else
		beto:say(pick({ "It's the white one. Don't scratch it.", "Keys are in it. Bring it back in one piece." }))
		Remotes.Waypoint:FireClient(player, car.root.Position, "Van", 60)
	end
	task.delay(3, nextStop, player, run)
end
Deliveries.run = function(player) -- for testing from Studio
	startRun(player, nil)
	return runs[player]
end

-- Beto ---------------------------------------------------------------------------------------------
local function give(player)
	local got = Inventory.addGoods(player, "Parcel", C.Hand[level(player)])
	if got < 1 then
		beto:say("You're loaded down. Go empty your pockets first.")
		return
	end
	Remotes.notify(player, got .. (got == 1 and " package" or " packages") .. " to move.")
	if Phone.add(player, "Beto") then
		beto:say("People text you, you bring it. Don't open nothing.")
		task.delay(2.5, Phone.text, player, "Beto", "It's Beto. Somebody's gonna text you where to bring it. Hit Accept, then follow the light. Hold Shift to run.")
		soon(player, 9, 11)
	else
		beto:say(pick({ "Same deal. Go.", "Keep them dry.", "You're making me look good." }))
		soon(player, 5, 10)
	end
	ignored[player] = nil
	back(player)
end

local function talk(player)
	if player:GetAttribute("OnDuty") then
		beto:say("I'm just waiting on my ride, officer.")
		return
	end
	local left, known = carrying(player), Phone.has(player, "Beto")
	local run = runs[player]
	if run then
		beto:say(run.returning and "Park it right here." or ("You got %d stops left. Go."):format(#run.stops - run.at + 1))
		return
	elseif left > 0 then
		beto:say(("You still got %d on you. Move those first."):format(left))
		return
	end
	local mine = courier(player)
	local banned = mine and (mine.Ban or 0) > os.time()
	local function ownCar()
		local car = Cars.out[player]
		return car and not car.gone and not car.def.Cargo and (car.root.Position - beto.root.Position).Magnitude < 60 and car or nil
	end
	local function open(line, asked)
		local choices = { { "take", known and "Give me some more." or "I'll move them." } }
		if level(player) >= 3 then
			if not banned then
				table.insert(choices, 1, { "van", "Give me the van." })
			end
			if ownCar() then
				table.insert(choices, 2, { "own", "I'll take a load in my car." })
			end
		end
		if not asked then
			table.insert(choices, { "what", "What's in them?" })
		end
		table.insert(choices, { "leave", "Not today." })
		Dialog.open(player, beto.root, "Beto", line, choices, function(index)
			local here = beto and beto:alive() and carrying(player) == 0 and not runs[player]
			if index == "what" then
				open("Stereos, sneakers, car parts. Fell off a truck. You don't open them, I don't ask where you went.", true)
			elseif index == "take" and here then
				give(player)
			elseif index == "van" and here and level(player) >= 3 then
				startRun(player, nil)
			elseif index == "own" and here and level(player) >= 3 and ownCar() then
				startRun(player, ownCar())
			end
		end)
	end
	open(known and pick(HELLO) or "You look like you could use some money. I got boxes that need to be somewhere else.")
end

local function arrive(position) -- him, standing there
	beto = People.make(position, LOOKS, "him")
	local me = beto
	me.brave = true
	local prompt = Use.first(Use.prompt(me.root, "Talk", "Beto"))
	prompt.MaxActivationDistance = 8
	Use.on(prompt, me.root, talk)
	me.onFall = function()
		beto = nil
		task.delay(90, arrive, SPOT)
	end
	me:face(position + Vector3.new(0, 0, 10))
	while me:alive() do
		task.wait(rng:NextNumber(6, 14))
		me.model:SetAttribute("Act", pick({ "Burner", "Watch", "Arms" }))
	end
end

-- He stays on his corner (your map says he's there), and calls over anybody new who walks by.
local function call(player, now)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not beto or not beto:alive() or not root or now - (called[player] or -999) < 45 then
		return
	end
	local away = (beto.root.Position - root.Position).Magnitude
	if away < 48 and away > 9 then
		called[player] = now
		beto.model:SetAttribute("Act", nil)
		beto:face(root.Position)
		beto:say(pick({ "Ay. You new around here? Come here a second.", "You. Yeah, you. You want to make some money?" }))
	end
end

-- Keeping up with it -----------------------------------------------------------------------------------
local function follow(player, now)
	local job, offer = active[player], offers[player]
	local free = Use.alive(player) and not player:GetAttribute("NoPhone") and not player:GetAttribute("OnDuty") and not player:GetAttribute("Jailed")
	local run = runs[player]
	if run then
		local car = run.car
		if car.gone or not car.model.Parent or (not run.own and now > run.ends) then -- (fell off the map, blown up, towed)
			endRun(player, "gone")
			return
		elseif run.own and now > run.ends then
			Phone.text(player, "Beto", "Took too long. They found somebody else.")
			endRun(player, "late")
			return
		elseif run.returning and ((car.root.Position - run.home) * Vector3.new(1, 0, 1)).Magnitude < C.Van.Back and not car.seats[1].who then
			endRun(player, "back")
			return
		elseif run.returning then
			return
		end
	end
	if job and job.paying then
		return -- they have the box and are paying
	elseif job then
		if not job.run and carrying(player) < 1 then
			Phone.text(player, job.from, "Beto said you lost the box. Forget it.")
			trust(player, -C.Lose)
			finish(player)
		elseif job.run and carrying(player) + inBack(job.run) < (job.boxes or 1) then
			Phone.text(player, "Beto", "Where are my boxes? Forget it, bring the van back.")
			trust(player, -C.Lose)
			job.run.at = #job.run.stops
			job.run.missed = true
			finish(player)
			nextStop(player, job.run)
		elseif now > job.ends then
			if job.client then -- they remember, and they tell Beto
				Clients.text(player, job.client, "Late")
				Clients.went(player, job.client, "late")
			else
				Phone.text(player, job.from, "I'm not standing out here all night. Forget it.")
			end
			trust(player, -C.Late)
			finish(player, "Too late")
			soon(player, 25, 50)
		elseif job.client and job.client.def.Nag and not job.nagged and not job.person and now - job.at > 75 then
			job.nagged = true
			Clients.text(player, job.client, "Nag")
		elseif not job.person and not job.coming and Use.alive(player) and Use.near(player, job.door, 100) then
			job.coming = true
			task.spawn(comeOut, player, job)
		end
	elseif offer then
		if now > offer.ends then
			drop(player, "Somebody else took it.")
			ignored[player] = (ignored[player] or 0) + 1
			soon(player, 12, 30)
			if ignored[player] == 2 then
				Phone.later(player, "Beto", "You busy? I'll tell people to stop texting. Hit me up when you want to move those.", "Beto", true)
			end
		end
	elseif run then
		return
	elseif now > nextAt[player] then
		soon(player, 4, 8)
		if (ignored[player] or 0) >= 2 then
			return -- they'll text when they're ready ("Anybody need something?")
		elseif free and carrying(player) > 0 then
			if Phone.occupied(player, "InCar") == nil and not player:GetAttribute("Job") and not player:GetAttribute("Heist") and ask(player) then
				soon(player, 20, 45)
			end
		elseif free and carrying(player) == 0 and level(player) >= 2 and Phone.has(player, "Beto") and now > (pingAt[player] or 0) then
			local mine = courier(player)
			if not mine or mine.Quiet then
				return -- they're doing something else now. They'll text if they want work
			elseif (mine.Miss or 0) >= C.Quit then
				if Phone.offer(player, "Beto", "Looks like you got your own thing going. I'll leave you alone. Text me if you ever want work.") then
					mine.Quiet, mine.Miss = true, nil
				end
			elseif Phone.offer(player, "Beto", level(player) >= 3 and pick({ "Van's free if you want it. Come through.", "I got a load going out of town. You around?" }) or pick({ "Got a stack for you. Come through.", "You working today? I got boxes." })) then
				mine.Miss = (mine.Miss or 0) + 1
				pingAt[player] = now + rng:NextNumber(C.Ping[1], C.Ping[2])
			end
		end
	end
	if free and not Phone.has(player, "Beto") and not player:GetAttribute("Inside") and not player:GetAttribute("InCar") then
		call(player, now)
	end
end

function Deliveries.setup(player)
	pingAt[player] = os.clock() + rng:NextNumber(C.Ping[1], C.Ping[2]) / 2
	soon(player, 20, 40)
	local mine = courier(player)
	if mine then
		player:SetAttribute("Trust", mine.Trust)
	end
end

function Deliveries.cleanup(player)
	endRun(player, "left")
	finish(player)
	offers[player], nextAt[player], called[player], pingAt[player], ignored[player] = nil, nil, nil, nil, nil
end

function Deliveries.init()
	task.spawn(arrive, SPOT)
	table.insert(Phone.working, function(player)
		return active[player] ~= nil or runs[player] ~= nil or offers[player] ~= nil or (ignored[player] or 0) < 2 and carrying(player) > 0
	end)
	Phone.onAsk("Beto", function(player, index)
		back(player)
		if index == 1 then
			Phone.text(player, "Beto", "Same spot. Plaza, 7th St side.")
			Remotes.Waypoint:FireClient(player, SPOT, "Beto", 240, "light")
		elseif carrying(player) < 1 then
			Phone.text(player, "Beto", "You're empty. Come get some more first.")
		elseif active[player] or offers[player] then
			Phone.text(player, "Beto", "One at a time.")
		else
			Phone.text(player, "Beto", "Let me ask around.")
			ignored[player] = nil
			soon(player, 4, 9)
		end
	end)
	Security.on(Remotes.Offer, { rate = 2, burst = 4, types = { "string", "string" } }, function(player, what, id)
		local offer = offers[player]
		if player:GetAttribute("NoPhone") or Phone.answer(player, what, id) or not offer or offer.id ~= id then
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
