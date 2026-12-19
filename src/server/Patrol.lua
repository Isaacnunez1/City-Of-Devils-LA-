--[[
	Patrol: police cars. A couple of them always drive around. When you're wanted
	they come with the siren on: down the middle of the road, through the lights,
	right behind you if you drive. Stop, or go on foot, and they get out and it's
	between you and them (Server.Police). They get back in when it's over.
	How a car drives is Server.Traffic; this decides where it goes and how fast.
	Also: the two cars parked at the substation for players who are cops, pulling
	people over with the lights on, and going through somebody's trunk.
	The numbers are in Shared.Motors.Patrol.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Goods = require(ReplicatedStorage.Shared.Goods)
local Items = require(ReplicatedStorage.Shared.Items)
local Motors = require(ReplicatedStorage.Shared.Motors)
local Badge = require(script.Parent.Badge)
local Cars = require(script.Parent.Cars)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Moderation = require(script.Parent.Moderation)
local Police = require(script.Parent.Police)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Theft = require(script.Parent.Theft)
local Traffic = require(script.Parent.Traffic)
local Use = require(script.Parent.Use)
local Wanted = require(script.Parent.Wanted)

local Patrol = {}

local K = Motors.Patrol
local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()
local cars = {} -- the police cars out there: what Server.Traffic calls a driver, plus hunt, where, units
local coming = 0 -- when the next one can be sent

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function bodyOf(player)
	local character = player and player.Parent and player.Character
	local root, humanoid = character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 and not player:GetAttribute("Inside") then
		return root, character
	end
	return nil
end

local function watched(position)
	local near = math.huge
	for _, player in Players:GetPlayers() do
		local root = bodyOf(player)
		if root then
			near = math.min(near, (root.Position - position).Magnitude)
		end
	end
	return near
end

local function siren(d, how) -- 2 = lights and noise, 1 = lights, nil = off
	local model = d.car.model
	if model:GetAttribute("Siren") ~= how then
		model:SetAttribute("Siren", how)
	end
	local loud = how == 2
	if (d.siren or false) ~= loud then
		d.siren = loud or nil
		return true
	end
	return false
end

local function sees(d, root, character)
	local head = character:FindFirstChild("Head")
	local eye = d.car.root.Position + Vector3.yAxis * 2.6
	local way = head and head.Position - eye
	local reach = (Lighting.ClockTime > 19 or Lighting.ClockTime < 5.8) and K.Dark or K.Reach
	if not head or way.Magnitude > reach * (character:GetAttribute("Crouching") and 0.6 or 1) then
		return false
	elseif not d.hunt and way.Magnitude > 16 and d.car.root.CFrame.LookVector:Dot(way.Unit) < 0 then
		return false -- nobody checks the mirror
	end
	return Wanted.clear(eye, head.Position)
end

-- What the cars see counts like what a cop on foot sees (Server.Police asks).
function Police.carSees(player, root, character, who) -- who = only if they'd know who it is
	for _, d in cars do
		if who and d.hunt ~= player and not Police.known(player, d.car.root.Position, root) then
			continue
		end
		if not d.out and not d.car.gone and os.clock() > (d.blind and d.blind[player] or 0) and sees(d, root, character) then
			return true
		end
	end
	return false
end

-- Out of the car, and back in -----------------------------------------------------------------
local function drop(d) -- it's not ours any more
	d.over, d.hunt, d.where = nil, nil, nil
	local index = table.find(cars, d)
	if index then
		table.remove(cars, index)
	end
	Traffic.forget(d)
end

local function board(d, unit) -- one of them walks back. True once they're in, or there's nothing to get into
	local person, car = unit.person, d.car
	if car.gone or not table.find(cars, d) or not d.out then
		unit.ride = nil
		return false
	end
	person.model:SetAttribute("Act", nil)
	local side = (car.root.CFrame * CFrame.new((unit.side or 1) * (car.def.Low[1] / 2 + 2), 0, -0.5)).Position
	local goal = Vector3.new(side.X, person.root.Position.Y, side.Z)
	local made = person:go(goal, (unit.recall or 0) > os.clock() and unit.who.Legs or 9)
	if not person:alive() then
		return true
	elseif unit.target or car.gone or not d.out then
		return false
	elseif made or ((person.root.Position - goal) * FLAT).Magnitude < 6 then
		Remotes.WorldSound:FireAllClients("CarDoor", car.root.Position)
		d.aboard = (d.aboard or 0) + 1
		person:remove()
		return true
	end
	unit.tries = (unit.tries or 0) + 1
	if unit.tries > 5 then -- can't find the way back: somebody else picks them up
		unit.ride = nil
	end
	return false
end

local function bail(d)
	if d.out or d.leaving then
		return
	end
	d.leaving = true
	d.aim, d.aimWant = d.car.root.Position + d.car.root.CFrame.LookVector * 14, 0
	local since = os.clock()
	while not d.car.gone and Cars.speedOf(d.car) > 3 and os.clock() - since < 2.2 do
		task.wait(0.05)
	end
	d.leaving = nil
	if d.car.gone or not table.find(cars, d) then
		return
	end
	local car, player = d.car, d.hunt
	d.units, d.aboard = {}, 0
	for i = 1, K.Crew do
		local side = i == 1 and -1 or 1
		local spot = Cars.beside(car, i).Position - Vector3.new(0, 3.2, 0)
		local unit = Police.hire(spot, false, player)
		if unit then
			unit.side, unit.spot = side, not player and d.where or nil
			unit.ride = function(who)
				return board(d, who)
			end
			table.insert(d.units, unit)
		end
	end
	if #d.units == 0 then -- everybody's busy already
		d.aim = nil
		return
	end
	d.out, d.outAt = true, os.clock()
	siren(d, 1)
	Traffic.stop(d)
	d.aim = nil
	car.model:SetAttribute("Open", true) -- doors open, keys in it. Somebody could take it.
	Remotes.WorldSound:FireAllClients("CarDoor", car.root.Position)
end

local function resume(d)
	d.out, d.units, d.hunt, d.where = nil, nil, nil, nil
	d.car.model:SetAttribute("Open", nil)
	siren(d, nil)
	Traffic.start(d)
	d.cruise = rng:NextNumber(22, 27)
	Traffic.route(d)
	d.driving = true
end

local function minding(d) -- the car's parked and they're out of it
	local car = d.car
	if car.seats[1].who or car.holder then -- somebody took it!
		for _, unit in d.units do
			unit.ride = nil
			if unit.person:alive() then
				unit.person:say(pick({ "They're in the car! Somebody's in the car!", "That's OUR car!", "Stop! That's a police car!" }))
			end
		end
		d.out = nil
		drop(d)
		car.traffic = nil
		Theft.adopt(car)
		return
	end
	local left, close = 0, 0
	for _, unit in d.units do
		if unit.person:alive() and unit.person.model.Parent then
			left += 1
			local runner = unit.target
			local root = bodyOf(runner)
			if root and runner:GetAttribute("InCar") and Cars.speedOf((Cars.last(runner))) > 14 and (root.Position - unit.person.root.Position).Magnitude > 34 and (unit.person.root.Position - car.root.Position).Magnitude < 60 and not Police.holding(runner) then
				d.after = runner -- they're driving off: back in the car
				unit.recall = os.clock() + 7
				unit.target, unit.seeing = nil, nil
				unit.person.trip += 1
			end
		end
	end
	if left == 0 then
		local after = d.after
		d.after = nil
		if d.aboard > 0 and (car.record.Hurt or 0) < 100 then
			resume(d)
			if after and Wanted.level(after) > 0 then
				d.hunt = after
			end
		else -- nobody came back
			drop(d)
			d.out = nil
			car.traffic = nil
			siren(d, nil)
			Theft.adopt(car, true)
		end
	end
end

-- Chasing --------------------------------------------------------------------------------------------
local function chase(d, now)
	local player, car = d.hunt, d.car
	local root, character = bodyOf(player)
	local last, ago = nil, math.huge
	if player.Parent then
		last, ago = Wanted.last(player)
	end
	if not player.Parent or Wanted.level(player) == 0 or Police.holding(player) or not last or ago > 45 then
		d.hunt, d.where, d.aim = nil, nil, nil
		siren(d, nil)
		Traffic.route(d)
		return
	end
	local from = car.root.Position
	local seeing = root and sees(d, root, character)
	if seeing then
		Wanted.saw(player)
		last = root.Position
	end
	local ride = root and player:GetAttribute("InCar") and Cars.last(player) or nil
	local speed = ride and Cars.speedOf(ride) or 0
	local away = ((last - from) * FLAT).Magnitude
	local moving = ride ~= nil and speed > 9
	local level = math.clamp(Wanted.level(player), 1, 4)
	d.chase = K.Chase[level]
	d.near = not moving and away < 62 and (d.near or now) or nil
	if not moving and (away < K.Away or d.near and now - d.near > 3.5) then
		task.spawn(bail, d)
		return
	end
	local changed = siren(d, 2)
	d.where = last
	if seeing and away < 80 and (root.Position.Y - from.Y) < 14 then -- right there: never mind the lanes
		local velocity = ride and ride.root.AssemblyLinearVelocity * FLAT or Vector3.zero
		local goal = root.Position + velocity * math.clamp(away / 90, 0.1, 0.5)
		local way = (goal - from) * FLAT
		local angle = math.acos(math.clamp(way.Magnitude > 0.1 and way.Unit:Dot((car.root.CFrame.LookVector * FLAT).Unit) or 1, -1, 1))
		d.aim = goal
		d.aimWant = math.min(math.max(speed, 18) + K.Bump[level], K.Chase[level] * 1.15) * math.clamp(1.25 - angle * 0.75, 0.25, 1)
		if not moving then
			d.aimWant = math.min(d.aimWant, math.max(away - K.Away, 0) + 9)
		end
		return
	end
	if d.aim or changed or now > (d.think or 0) then
		d.aim, d.think = nil, now + 4
		Traffic.route(d)
	end
end

local function cruise(d, now)
	for _, player in Players:GetPlayers() do
		local root, character = bodyOf(player)
		if root and Wanted.level(player) > 0 and not Police.holding(player) and not (d.blind and now < (d.blind[player] or 0)) and Police.known(player, d.car.root.Position, root) and sees(d, root, character) then
			d.hunt, d.call = player, nil
			return
		end
	end
	if d.call then -- somebody heard something
		if ((d.call - d.car.root.Position) * FLAT).Magnitude < 45 or now > d.callTill then
			d.where, d.call = nil, nil
			siren(d, nil)
			d.frozen = now + 5 -- a look out of the window
		else
			d.where = d.call
		end
	end
end

local function add(near)
	local d = Traffic.join(true, near)
	if d then
		d.cruise = rng:NextNumber(22, 27)
		d.blind = {}
		table.insert(cars, d)
	end
	return d
end

-- Dispatch wants somebody there. True if a car's on its way.
function Police.backup(player, where)
	local level = Wanted.level(player)
	local on, best, how = 0, nil, nil
	for _, d in cars do
		if d.hunt == player or d.units and #d.units > 0 and (d.units[1].target == player) then
			on += 1
		elseif not d.hunt and not d.out and not d.leaving and d.driving then
			local away = (d.car.root.Position - where).Magnitude
			if away < 420 and (not how or away < how) then
				best, how = d, away
			end
		end
	end
	if on >= math.max(math.ceil(level * 0.75), 1) then
		return true -- they're coming, give them a minute
	end
	if not best and #cars < K.Roaming + (K.More[level] or 0) and os.clock() > coming then
		coming = os.clock() + 8
		best = add(where)
	end
	if best then
		best.hunt, best.call = player, nil
		return true
	end
	return false
end

function Police.callCar(position) -- not worth a siren: lights, and a look
	local best, how
	for _, d in cars do
		local away = not d.hunt and not d.out and not d.call and d.driving and (d.car.root.Position - position).Magnitude or math.huge
		if away < 400 and (not how or away < how) then
			best, how = d, away
		end
	end
	if best then
		best.call, best.where, best.callTill = position, position, os.clock() + 40
		siren(best, 1)
		Traffic.route(best)
	end
end

Traffic.onQuit = function(d) -- stuck, or the engine's gone: they go on without it
	local car = d.car
	if car.gone then
		drop(d)
	elseif watched(car.root.Position) > 110 then
		drop(d)
		car.npc = nil
		Cars.remove(car)
	elseif (car.record.Hurt or 0) < 100 and not d.hunt then -- turns around and tries again
		d.lost, d.stuck = 0, 0
		d.giveUp = (d.giveUp or 0) + 1
		if d.giveUp > 3 then
			d.hunt = nil
			task.spawn(bail, d)
			return
		end
		Traffic.route(d)
		d.driving = true
	else
		bail(d)
		if not d.out then
			drop(d)
			Traffic.stop(d)
			Theft.adopt(car, true)
		end
	end
end

-- Trunks --------------------------------------------------------------------------------------------------
-- Takes the guns and everything Redline out of a trunk. Returns what it was, in words, and what it's worth to a cop.
local function empty(car)
	local trunk, found, worth = car.record.Trunk, {}, 0
	local guns = #trunk.Guns
	if guns > 0 then
		table.clear(trunk.Guns)
		table.insert(found, guns == 1 and "a weapon" or guns .. " weapons")
		worth += guns * K.Pay.Gun
	end
	local drums = car.record.Drums
	if drums and #drums > 0 then
		table.insert(found, #drums == 1 and "a drum of Redline" or #drums .. " drums of Redline")
		worth += #drums * K.Pay.Goods * 10
		table.clear(drums)
		Cars.showDrums(car)
	end
	for i = #trunk.Items, 1, -1 do
		local entry = trunk.Items[i]
		if Police.ILLEGAL[entry.K] then
			table.remove(trunk.Items, i)
			table.insert(found, entry.N .. " " .. Items[entry.K].Name:lower() .. (entry.N > 1 and (entry.K == "Can" or entry.K == "Drum") and "s" or ""))
			worth += entry.N * K.Pay.Goods
		end
	end
	return found, worth
end

-- Arrested next to the car you came in: they look in that too (Server.Police).
Police.trunk = function(player)
	local car, ago = Cars.last(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not car or ago > 60 or not root or (car.root.Position - root.Position).Magnitude > 60 or not Cars.mine(player, car) or car.def.Police and not car.holder then
		return {}
	end
	if car.holder and car.owner ~= player then -- and it goes back to whoever it belongs to
		local owner = car.owner
		car.holder, car.tracker = nil, nil
		for _, name in { "Tracked", "Open", "Holder" } do
			car.model:SetAttribute(name, nil)
		end
		if owner then
			Remotes.notify(owner, "The police found your " .. car.def.Plain .. ".")
			Remotes.Waypoint:FireClient(owner, car.root.Position, "Your " .. car.def.Plain, 120)
			return {} -- what's in there is the owner's
		end
	end
	local found = empty(car)
	for i, what in found do
		found[i] = what .. " from the trunk"
	end
	return found
end

-- A player in uniform opens it. They need a reason.
local function reason(car)
	if car.holder then
		return "It's stolen."
	end
	for _, player in Players:GetPlayers() do
		local last, ago = Cars.last(player)
		if last == car and (ago < 90 or car.owner == player) and (Wanted.level(player) > 0 or Police.holding(player)) then
			return player.DisplayName .. " is wanted."
		end
	end
	return nil
end

local function bust(cop, car, d) -- what they had in there
	local dirty = rng:NextNumber() < K.Dirty
	if not dirty then
		Remotes.Say:FireAllClients(car.model, pick(K.Clean))
		Remotes.notify(cop, "Nothing. Let them go.")
		d.frozen = os.clock() + 2.5
		d.pulled, d.cleared = nil, os.clock() + 120
		return
	end
	Remotes.Say:FireAllClients(car.model, pick(K.Dirt))
	task.wait(1.2)
	if car.gone or not d.driving then
		return
	end
	Traffic.stop(d)
	Traffic.forget(d)
	car.traffic = nil
	Theft.adopt(car, true)
	local person = Traffic.hop(d)
	person:hold(true)
	person.model:SetAttribute("Act", "Cuffed")
	Badge.credit(cop, K.Pay.Bust, pick({ "Redline in the trunk", "stolen plates in the trunk", "a gun under the spare" }))
	task.wait(7)
	if person:alive() then
		person:fade()
	end
end

Cars.searchable = function(car, hatch)
	if car.def.Police then
		return
	end
	local prompt = Use.prompt(hatch, "Search it", "", K.Search, Enum.KeyCode.R)
	prompt.Name, prompt.MaxActivationDistance = "Search", 7
	prompt.PromptButtonHoldBegan:Connect(function(cop)
		if cop:GetAttribute("OnDuty") then
			Remotes.WorldSound:FireAllClients("TrunkOpen", hatch.Position)
		end
	end)
	prompt.Enabled = false
	CollectionService:AddTag(prompt, "CopPrompt")
	Use.on(prompt, hatch, function(cop)
		if not cop:GetAttribute("OnDuty") or Cars.speedOf(car) > 2 or car.def.Police then
			return
		end
		local d = Traffic.driverOf(car)
		if d then
			if d.pulled then
				bust(cop, car, d)
			else
				Remotes.notify(cop, "Pull them over first. Lights on, right behind them.")
			end
			return
		end
		local why = reason(car)
		if not why then
			Remotes.notify(cop, "You need a reason. Stolen, or whoever drives it is wanted.")
			return
		end
		local found, worth = empty(car)
		if #found == 0 then
			Remotes.notify(cop, why .. " Nothing in the trunk, though.")
			return
		end
		Remotes.notify(cop, "Found " .. table.concat(found, ", ") .. ".")
		Inventory.addCash(cop, worth, "Evidence", "job")
		Moderation.log("Police", "Took " .. table.concat(found, ", ") .. " out of a trunk", cop)
		if car.owner and car.owner ~= cop then
			Remotes.notify(car.owner, "The police went through your trunk. They took " .. table.concat(found, ", ") .. ".")
		end
	end)
end

-- Lights on, right behind somebody: they pull over.
local function stops(now)
	for _, player in Players:GetPlayers() do
		local car = player:GetAttribute("OnDuty") and player:GetAttribute("InCar") and Cars.last(player)
		if car and car.def.Police and car.seats[1].who == player and car.model:GetAttribute("Siren") then
			for _, d in Traffic.drivers do
				local off = car.root.CFrame:PointToObjectSpace(d.car.root.Position)
				if not d.police and d.driving and not d.pulled and now > (d.cleared or 0) and math.abs(off.X) < 7 and off.Z < -6 and off.Z > -K.Stop - 12 then
					d.behind_ = (d.behind_ or 0) + 0.25
					if d.behind_ > 2 then
						d.behind_, d.pulled = 0, now + 45
						Remotes.Say:FireAllClients(d.car.model, pick(K.Yes))
						Remotes.notify(player, "They're pulling over. Check the trunk, or let them go.")
					end
				end
			end
		end
	end
	for _, d in Traffic.drivers do
		if d.pulled then
			if now > d.pulled then
				d.pulled, d.cleared = nil, now + 120
			else
				if now > d.pulled - 42.8 and not Traffic.crossing(d.car.root.Position) then -- to the right first, and not in the middle of a crossing
					d.frozen = now + 0.6
				end
			end
		end
	end
end

-- The two at the substation ------------------------------------------------------------------------------------
local duty = {}
local function stocked()
	local station = workspace.City:FindFirstChild("Station")
	local desk = station and station.Spots:FindFirstChild("Desk")
	for i = 1, desk and 2 or 0 do
		local car = duty[i]
		if car and not car.gone then
			local far = (car.root.Position - desk.Position).Magnitude > 60
			if Cars.busy(car) then
				duty[i .. "at"] = os.clock()
			elseif (far or (car.record.Hurt or 0) >= 60) and os.clock() - (duty[i .. "at"] or 0) > 90 and watched(car.root.Position) > 90 then
				Cars.remove(car) -- left somewhere: somebody brings it back
			end
		end
		if not car or car.gone then
			local spot = Cars.free(desk.Position * FLAT + Vector3.new(i * 9 - 14, 0, -22), "Cruiser")
			if watched(spot.Position) > 40 or not car then
				duty[i] = Theft.make("Cruiser", spot)
			end
		end
	end
end

function Patrol.list() -- for testing from Studio
	local list = {}
	for _, d in cars do
		local p = d.car.root.Position
		table.insert(list, ("%s (%d, %d) %.0f of %.0f hunt %s where %s aim %s units %s hurt %d stuck %.1f lost %.1f"):format(d.out and "out" or d.leaving and "stopping" or d.driving and "driving" or "?", p.X, p.Z, d.car.root.AssemblyLinearVelocity.Magnitude, d.want or 0,
			d.hunt and d.hunt.Name or "-", d.where and ("%d,%d"):format(d.where.X, d.where.Z) or "-", tostring(d.aim ~= nil), d.units and #d.units or "-", d.car.record.Hurt or 0, d.stuck or 0, d.lost or 0))
	end
	return list
end

function Patrol.where(index) -- for testing
	return cars[index] and cars[index].car.root.CFrame
end

function Patrol.init()
	task.spawn(function()
		task.wait(6)
		local slow = 0
		while true do
			task.wait(0.25)
			local now = os.clock()
			for _, d in table.clone(cars) do
				local ok, problem = pcall(function()
					if d.car.gone then
						drop(d)
					elseif d.out then
						minding(d)
					elseif d.leaving or not d.driving then
						return
					elseif d.hunt then
						chase(d, now)
					else
						cruise(d, now)
					end
				end)
				if not ok then
					warn("Patrol: " .. tostring(problem))
				end
			end
			local ok, problem = pcall(stops, now)
			if not ok then
				warn("Patrol: " .. tostring(problem))
			end
			if now > slow and #Players:GetPlayers() > 0 then
				slow = now + 3
				stocked()
				local idle = 0
				for _, d in table.clone(cars) do
					if not d.hunt and not d.out and not d.call and not d.leaving then
						idle += 1
						if idle > K.Roaming and watched(d.car.root.Position) > 130 then -- the extra ones go home
							drop(d)
							d.car.npc = nil
							Cars.remove(d.car)
						end
					end
				end
				if #cars < K.Roaming then
					add()
				end
			end
		end
	end)
end

return Patrol
