--[[
	Traffic: the people who live here, in their cars. They really drive (the same
	springs and tires as yours, Shared.Chassis): keep to their lane, stop at the
	lights, brake for anybody in the road, honk at whoever's in the way. Every so
	often they park, get out, walk into a shop or a house or just around the
	block, and drive off again. Their car is a real car: you can drag them out of
	it, or take it while they're inside. The numbers are in Shared.Motors.Traffic.
]]

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Chassis = require(ReplicatedStorage.Shared.Chassis)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Heists = require(ReplicatedStorage.Shared.Heists)
local Motors = require(ReplicatedStorage.Shared.Motors)
local Signals = require(ReplicatedStorage.Shared.Signals)
local Cars = require(script.Parent.Cars)
local People = require(script.Parent.People)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Theft = require(script.Parent.Theft)
local Wanted = require(script.Parent.Wanted)

local Traffic = { quits = {} } -- quits = who gave up and why, for testing

local V3, FLAT = Vector3.new, Vector3.new(1, 0, 1)
local T = Motors.Traffic
local rng = Random.new()

-- The streets: four each way, crossing in sixteen places.
local ROADS = { -210, -70, 70, 210 }
local LANE, PARKED, HALF, HOLD = 5.4, 13.8, 22, 14 -- studs from the middle of the road, to the crossing, and where they wait before it
local WAYS = { [0] = V3(0, 0, -1), V3(1, 0, 0), V3(0, 0, 1), V3(-1, 0, 0) } -- north, east, south, west: the next one is always to the right
local BRAKE = 15 -- studs a second, every second

local drivers = {} -- everybody out there
local boxes = {} -- [crossing] = { [driver] = { from, to } }

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function crossing(ix, iz)
	return V3(ROADS[ix], 0, ROADS[iz])
end

local function lane(point, way, along, off) -- in their lane, that far past the middle of a crossing
	return point + WAYS[way] * along + WAYS[(way + 1) % 4] * (off or LANE)
end

local function middle(d) -- with the siren on they go straight up the middle and everybody moves over
	return d.siren and 0.4 or LANE
end

local function beyond(ix, iz, way) -- the next crossing that way, if there is one
	ix, iz = ix + WAYS[way].X, iz + WAYS[way].Z
	return ROADS[ix] and ROADS[iz] and ix, iz
end

-- Lalo's first bay (owner, Dec 19): somebody turns in off Rust St, has it looked at, backs out again.
-- Never while there's any other car in it or in front of it.
local G = {
	lane = V3(-215.4, 0, -141), bend = V3(-215.4, 0, -124), curb = V3(-232, 0, -123.4), door = V3(-241, 0, -121.5), bay = V3(-257, 0, -121.2),
	wait = V3(-243.6, 0.6, -130.6), face = V3(-250.5, 0.6, -131.2), away = V3(-215.4, 0, -145),
}
local function inGarage(position, deep) -- deep = in the bay itself
	return position.X > -277 and position.X < (deep and -246 or -224) and position.Z > -129.5 and position.Z < -112.5
end
local function garageFree(d)
	for _, car in Cars.all do
		if car ~= d.car and not car.gone and inGarage(car.root.Position) then
			return false
		end
	end
	for _, other in drivers do
		if other ~= d and other.goal and other.goal.garage then
			return false
		end
	end
	return true
end

local function watcher(position) -- how far the nearest player is
	local near = math.huge
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and not player:GetAttribute("Inside") then
			near = math.min(near, (root.Position - position).Magnitude)
		end
	end
	return near
end

-- The way there -----------------------------------------------------------------------------
-- d.points = what's ahead: { p = where, v = how fast at most, gate = the crossing it's in front of, free = the one it's past }
local function add(d, p, v, more)
	local point = more or {}
	point.p, point.v = p, v or math.huge
	table.insert(d.points, point)
end

local function straight(d, from, to)
	local long = (to - from).Magnitude
	for i = 1, math.ceil(long / 4) do
		add(d, from:Lerp(to, i / math.ceil(long / 4)))
	end
end

-- Turns to make to end up at that crossing going that way.
local function plan(ix, iz, way, goal)
	local start = ix .. "," .. iz .. "," .. way
	local seen, queue, at = { [start] = true }, { { ix, iz, way, nil, nil } }, 1
	while queue[at] do
		local here = queue[at]
		if at > 1 and here[1] == goal.ix and here[2] == goal.iz and here[3] == goal.way then
			local turns = {}
			while here[4] do
				table.insert(turns, 1, here[3])
				here = here[4]
			end
			return turns
		end
		for _, turn in { 0, 1, 3 } do
			local nextWay = (here[3] + turn) % 4
			local jx, jz = beyond(here[1], here[2], nextWay)
			if jx and not seen[jx .. "," .. jz .. "," .. nextWay] then
				seen[jx .. "," .. jz .. "," .. nextWay] = true
				table.insert(queue, { jx, jz, nextWay, here })
			end
		end
		at += 1
	end
	return {}
end

-- A curb with room to pull in: nothing around it, and not right at a corner.
local ways = nil -- the driveways (DrivewayBuilder): nobody parks in front of one
local function driveway(spot)
	if not ways then
		ways = {}
		local stage = workspace.City:FindFirstChild("Driveways")
		for _, m in stage and stage:GetChildren() or {} do
			local cf, size = m:GetBoundingBox()
			table.insert(ways, { cf.Position, math.abs((cf:VectorToWorldSpace(size) * FLAT):Dot(V3(1, 0, 0))), math.abs((cf:VectorToWorldSpace(size) * FLAT):Dot(V3(0, 0, 1))) })
		end
	end
	for _, way in ways do
		local off = spot.p - way[1]
		local along = spot.way % 2 == 0
		if math.abs(along and off.X or off.Z) < 18 and math.abs(along and off.Z or off.X) < (along and way[3] or way[2]) / 2 + 8 then
			return true
		end
	end
	return false
end
local function curbNear(near, kind)
	local def = Motors.Kinds[kind]
	local params = OverlapParams.new()
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = { workspace.People }
	local spots = {}
	for i = 1, 4 do
		for k = 1, 3 do
			for along = ROADS[k] + 48, ROADS[k + 1] - 46, 6 do
				table.insert(spots, { p = V3(ROADS[i] + PARKED, 0, along), way = 0, ix = i, iz = k })
				table.insert(spots, { p = V3(ROADS[i] - PARKED, 0, along), way = 2, ix = i, iz = k + 1 })
				table.insert(spots, { p = V3(along, 0, ROADS[i] + PARKED), way = 1, ix = k + 1, iz = i })
				table.insert(spots, { p = V3(along, 0, ROADS[i] - PARKED), way = 3, ix = k, iz = i })
			end
		end
	end
	table.sort(spots, function(a, b)
		return (a.p - near).Magnitude < (b.p - near).Magnitude
	end)
	for i = 1, math.min(#spots, 60) do
		local spot = spots[i]
		local taken = false
		for _, d in drivers do
			taken = taken or d.goal ~= nil and (d.goal.p - spot.p).Magnitude < 40
		end
		if not taken and not driveway(spot) then
			local cf = CFrame.lookAlong(spot.p, WAYS[spot.way]) * CFrame.new(0, 3.6, 1)
			if #workspace:GetPartBoundsInBox(cf, V3(def.Low[1] + 0.8, 5, 35), params) == 0 then
				return spot
			end
		end
	end
	return nil
end

-- Where they're headed, and what for.
local function errand(d)
	local roll = d.armored and 0 or rng:NextNumber() -- the cash truck only stops at shops (pickups)
	local near, what
	if roll < 0.5 then
		local inside, counter = People.places()
		if inside then
			near, what = inside, { kind = "shop", pos = inside, look = counter }
		end
	elseif roll < 0.8 then
		local doors = {}
		for _, door in workspace.Homes:GetChildren() do
			if door:IsA("BasePart") and door.Position.Y < 6.5 and door:GetAttribute("Size") ~= "Warehouse" and not door:GetAttribute("Out") then
				table.insert(doors, door)
			end
		end
		local door = pick(doors)
		local out = (door.CFrame * CFrame.new(1.2, 0, -2.8)).Position
		near, what = out, { kind = "home", pos = out, look = door.Position }
	end
	if not near then
		near = pick(People.corners) + V3(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3))
		what = { kind = "walk", pos = near }
	end
	local spot = curbNear(near, d.kind)
	if not spot then
		return false
	end
	d.goal, d.what = spot, what
	d.turns = plan(d.ix, d.iz, d.way, spot)
	return true
end

-- Through the next crossing and on to the one after.
local function onward(d)
	local way
	if d.where then -- a police car that has somewhere to be: whichever turn gets it closer
		local best
		for _, turn in { 0, 1, 3 } do
			local next_ = (d.way + turn) % 4
			local jx, jz = beyond(d.ix, d.iz, next_)
			if jx then
				local here, there = crossing(d.ix, d.iz), crossing(jx, jz)
				local t = math.clamp((d.where - here):Dot(there - here) / (there - here):Dot(there - here), 0, 1)
				local score = ((d.where - here:Lerp(there, t)) * FLAT).Magnitude * 3 + ((d.where - there) * FLAT).Magnitude + (turn == 0 and 0 or 14)
				if not best or score < best then
					best, way = score, next_
				end
			end
		end
	elseif d.goal and #d.turns > 0 then
		way = table.remove(d.turns, 1)
	else
		local choices = {}
		for _, turn in { 0, 0, 0, 1, 1, 3 } do
			if beyond(d.ix, d.iz, (d.way + turn) % 4) then
				table.insert(choices, (d.way + turn) % 4)
			end
		end
		way = pick(choices)
	end
	local at = crossing(d.ix, d.iz)
	local off = middle(d)
	local a, b = lane(at, d.way, -HALF, off), lane(at, way, HALF, off)
	local key = d.ix .. "," .. d.iz
	if way == d.way then
		for i = 1, 10 do
			add(d, a:Lerp(b, i / 10))
		end
	else
		local bend = at + WAYS[(d.way + 1) % 4] * off + WAYS[(way + 1) % 4] * off
		for i = 1, 10 do
			local t = i / 10
			add(d, a:Lerp(bend, t):Lerp(bend:Lerp(b, t), t), (d.siren and T.Turn * 1.75 or T.Turn) + (way == (d.way + 1) % 4 and 0 or 3))
		end
	end
	d.points[#d.points].free = key
	d.points[#d.points - 10].gate = { key = key, from = d.way, to = way, ix = d.ix, iz = d.iz, out = b }
	local nx, nz = beyond(d.ix, d.iz, way)
	d.ix, d.iz, d.way = nx, nz, way
	local finish = lane(crossing(nx, nz), way, -HALF, off)
	if d.goal and #d.turns == 0 and d.goal.ix == nx and d.goal.iz == nz and d.goal.way == way then -- this is the street: pull in
		if d.goal.garage then -- off the street and into the bay
			straight(d, b, G.lane)
			d.points[#d.points].garage = true -- one last look: is it still empty?
			for i = 1, 8 do
				local t = i / 8
				add(d, G.lane:Lerp(G.bend, t):Lerp(G.bend:Lerp(G.curb, t), t), 8)
			end
			straight(d, G.curb, G.door)
			straight(d, G.door, G.bay)
			for i = #d.points - 8, #d.points do
				d.points[i].v = 7
			end
			d.points[#d.points].last = true
			d.ending = true
			return
		end
		local spot, right = d.goal.p, WAYS[(way + 1) % 4] * (PARKED - LANE)
		straight(d, b, spot - right - WAYS[way] * 25)
		for i = 1, 8 do
			local t = i / 8
			add(d, spot - right * (1 - t * t * (3 - 2 * t)) - WAYS[way] * (25 - 24 * t), 11)
		end
		add(d, spot + WAYS[way] * 1.5, 5, { last = true })
		d.ending = true
	else
		straight(d, b, finish)
		d.trips -= 1
		if d.trips <= 0 and not d.police and not d.goal and not errand(d) then
			d.trips = d.armored and 1 or 3
		end
	end
end

-- What's in front of them ---------------------------------------------------------------------
local sirens = {} -- the police cars making noise right now
local things = {} -- everybody and everything that could be in the road, looked up a few times a second
local function look()
	things, sirens = {}, {}
	for _, car in Cars.all do
		if car.model:GetAttribute("Siren") == 2 and not car.root.Anchored then
			table.insert(sirens, car)
		end
		local cf, half = car.root.CFrame, car.def.Low[3] / 2 - 3.2
		local velocity = car.root.Anchored and Vector3.zero or car.root.AssemblyLinearVelocity
		for _, z in { -half, 0, half } do
			table.insert(things, { (cf * CFrame.new(0, 0, z)).Position, 6.2, velocity, car })
		end
	end
	for _, person in People.each() do
		if person:alive() then
			table.insert(things, { person.root.Position, 4.4, person.root.AssemblyLinearVelocity * 0.4, person })
		end
	end
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and not player:GetAttribute("InCar") and not player:GetAttribute("Inside") then
			local moving = root.AssemblyLinearVelocity * FLAT
			table.insert(things, { root.Position, 4.8, moving * 0.4, player })
			if moving.Magnitude > 3 then -- where they'll be in a second: drivers see somebody stepping out
				table.insert(things, { root.Position + moving * 0.9, 4.2, moving * 0.4, player })
			end
		end
	end
end

-- How many studs are free ahead, and what's at the end of them.
local function room(d, reach)
	local car, position = d.car, d.car.root.Position
	local close = {}
	for _, thing in things do
		local way = (thing[1] - position) * FLAT
		if thing[4] ~= car and way.Magnitude < reach + 12 and math.abs(thing[1].Y - position.Y) < 7 then
			table.insert(close, thing)
		end
	end
	if #close == 0 then
		return math.huge
	end
	local long, last = 0, position
	local front = car.def.Low[3] / 2
	for i = d.at, #d.points do
		local p = d.points[i].p
		long += ((p - last) * FLAT).Magnitude
		last = p
		if long > reach then
			break
		end
		for _, thing in close do
			if ((thing[1] - p) * FLAT).Magnitude < thing[2] - (d.siren and thing[4] ~= nil and typeof(thing[4]) ~= "Instance" and thing[4].npc and 1.2 or 0) and (p - position):Dot(thing[1] - position) > 0 then
				local gap = ((thing[1] - position) * FLAT).Magnitude
				if thing[4] ~= d.ignore or os.clock() > (d.ignoreTill or 0) then
					return math.max(math.min(gap, long) - front - thing[2] * 0.55, 0), thing
				end
			end
		end
	end
	return math.huge
end

local function siren(position, reach, ahead) -- one that's close, and coming this way
	for _, car in sirens do
		local off = (car.root.Position - position) * FLAT
		if off.Magnitude < reach and (not ahead or off:Dot(car.root.CFrame.LookVector) < 4) then
			return car
		end
	end
	return nil
end

local function mayEnter(d, gate, far)
	if d.siren then
		return true -- everybody else stops
	elseif siren(crossing(gate.ix, gate.iz), 85, true) and not (boxes[gate.key] and boxes[gate.key][d]) then
		return false
	end
	local inside = boxes[gate.key]
	if inside and inside[d] then
		return true
	end
	local lit = (gate.ix == 2 or gate.ix == 3) and (gate.iz == 2 or gate.iz == 3) and workspace:GetAttribute("Blackout") ~= Hoods.at(crossing(gate.ix, gate.iz))
	if lit and os.clock() > d.panic then
		local says = Signals.look(gate.from % 2 == 0 and "NS" or "EW")
		if says == "Red" or says == "Yellow" and far > 10 then
			return false
		end
	elseif not lit and far > 12 then
		return false, true -- a stop sign nobody put up: slow down and look first
	end
	for _, trip in inside or {} do -- fine if they came from the same side, or head on with neither turning left
		local facing = (trip.from + 2) % 4 == gate.from and trip.to ~= (trip.from + 3) % 4 and gate.to ~= (gate.from + 3) % 4
		if trip.from ~= gate.from and not facing then
			return false
		end
	end
	for _, thing in things do -- no sitting in the middle of it
		if thing[4] ~= d.car and thing[3].Magnitude < 4 and ((thing[1] - gate.out - WAYS[gate.to] * 6) * FLAT).Magnitude < 8 then
			return false
		end
	end
	boxes[gate.key] = inside or {}
	boxes[gate.key][d] = { from = gate.from, to = gate.to }
	return true
end

local function letGo(d)
	for _, inside in boxes do
		inside[d] = nil
	end
end

-- Rubbing against somebody: back up a little, and if that doesn't do it slip by.
local function slip(d) -- through a gap that's a little too tight
	local car = d.car
	for _, name in { "Chassis", "Cabin" } do
		car.model[name].CollisionGroup = "Ghosts"
	end
	task.delay(5, function()
		if not car.gone then
			for _, name in { "Chassis", "Cabin" } do
				car.model[name].CollisionGroup = "Cars"
			end
		end
	end)
end

local function shake(d)
	local now = os.clock()
	d.shaken = (now - (d.shookAt or 0) < 14 and d.shaken or 0) + 1
	d.shookAt, d.back = now, now + 1.3
	if d.shaken >= 2 then
		slip(d)
	end
end

-- Is the lane next to a parked car empty enough to pull out into?
local function laneFree(position, way)
	for _, thing in things do
		local off = (thing[1] - position) * FLAT
		local along, across = off:Dot(WAYS[way]), math.abs(off:Dot(WAYS[(way + 1) % 4]) + PARKED - LANE)
		if across < 5 and along > -34 - thing[3]:Dot(WAYS[way]) * 0.6 and along < 30 then
			return false
		end
	end
	return true
end

local function honk(d)
	if os.clock() > d.honked then
		d.honked = os.clock() + rng:NextNumber(3, 8)
		Remotes.WorldSound:FireAllClients(d.car.def.Heavy and "TruckHorn" or "Horn", d.car.root.Position)
	end
end

-- Around something that isn't going to move: over the line and back.
local function goAround(d, thing)
	local clear = true
	local from = d.car.root.Position
	local ahead = d.car.root.CFrame.LookVector * FLAT
	local left = -WAYS[(d.way + 1) % 4] * 9.4
	if d.points[d.at] and math.abs(ahead.Unit:Dot(WAYS[d.way])) < 0.9 then
		return
	end
	for _, other in things do
		local way = (other[1] - from - left) * FLAT
		if other[4] ~= d.car and other[4] ~= thing[4] and math.abs(way:Dot(left.Unit)) < 6 and way:Dot(WAYS[d.way]) > -6 and way:Dot(WAYS[d.way]) < 62 then
			clear = false
		end
	end
	local finish = d.at
	for i = d.at, #d.points do
		if (d.points[i].p - thing[1]):Dot(WAYS[d.way]) > 21 then
			break
		end
		finish = i
		clear = clear and not d.points[i].gate and not d.points[i].last
	end
	if clear then
		for i = d.at, finish do
			local past = (d.points[i].p - thing[1]):Dot(WAYS[d.way])
			local by = math.clamp((past + 21) / 8, 0, 1) * math.clamp((21 - past) / 8, 0, 1)
			d.points[i].p += left * by
			d.points[i].v = math.min(d.points[i].v, 13)
		end
	end
end

-- Backwards out of Lalo's bay, tail up the street, then on south like everybody else.
local function backOut(d)
	local from = d.car.root.Position * FLAT
	d.points, d.at, d.ending, d.goal, d.what, d.arrived = {}, 1, nil, nil, nil, nil
	if from.X < G.door.X then
		straight(d, from, G.door)
		from = G.door
	end
	if from.X < G.curb.X then
		straight(d, from, G.curb)
		from = G.curb
	end
	local bend = V3(G.away.X, 0, from.Z - 1)
	local finish = bend - V3(0, 0, 17)
	for i = 1, 8 do
		local t = i / 8
		add(d, from:Lerp(bend, t):Lerp(bend:Lerp(finish, t), t))
	end
	d.reverse, d.waited = true, 0
end
local function backing(d)
	local car = d.car
	local position = car.root.Position
	if ((d.points[#d.points].p - position) * FLAT).Magnitude < 3.5 or d.at == #d.points then
		d.reverse = nil
		d.ix, d.iz, d.way = 1, 2, 2
		d.points, d.at = {}, 1
		straight(d, position * FLAT, lane(crossing(1, 2), 2, -HALF))
		return
	end
	local gap = room(d, 16)
	local blocked = gap < 4
	if position.X < -238 then -- still inside: let the street go by first
		for _, thing in things do
			local off = thing[1] - V3(-215.4, 0, -136)
			if thing[4] ~= car and math.abs(off.X) < 7 and off.Z < 14 and off.Z > -24 - math.max(thing[3].Z, 0) * 2.2 then
				blocked = true
			end
		end
	end
	d.waited = blocked and d.waited + 0.1 or 0
	if d.waited > 12 then
		honk(d)
	end
	if d.waited > 40 then -- somebody left a car across the driveway for good
		d.waited = 0
		slip(d)
		d.ignore, d.ignoreTill = select(2, room(d, 16)), os.clock() + 6
		d.ignore = d.ignore and d.ignore[4]
	end
	d.want, d.stuck, d.lost, d.off = blocked and 0 or 5.5, 0, 0, false
	if os.clock() < (d.frozen or 0) then
		d.want = 0
	end
end

-- Ten times a second: how fast they want to go right now.
local function think(d)
	if d.reverse then
		backing(d)
		return
	end
	local car, now = d.car, os.clock()
	local speed = math.max(car.root.AssemblyLinearVelocity:Dot(car.root.CFrame.LookVector), 0)
	local position = car.root.Position
	while #d.points - d.at < 26 and not d.ending do
		onward(d)
	end
	local rushing = now < d.panic
	local coming = not d.police and siren(position, 95, true)
	d.over = (coming or d.pulled) and true or nil
	local want = d.siren and d.chase or (coming or d.pulled) and 9 or rushing and T.Rush or ((workspace:GetAttribute("Wet") or 0) > 0.3 and d.cruise * 0.85 or d.cruise)
	local brake = (d.siren or rushing) and 28 or BRAKE
	local long, last, waiting = 0, position, false
	for i = d.at, #d.points do
		local point = d.points[i]
		long += ((point.p - last) * FLAT).Magnitude
		last = point.p
		if long > 80 then
			break
		end
		if point.garage and long < 14 and d.goal then
			if garageFree(d) then
				point.garage = nil
			else -- somebody's in there after all: drive on
				d.points, d.at, d.ending, d.goal, d.what, d.trips = {}, 1, nil, nil, nil, 3
				straight(d, position * FLAT, lane(crossing(d.ix, d.iz), d.way, -HALF))
				break
			end
		end
		want = math.min(want, math.sqrt(math.min(point.v * (rushing and not d.police and 1.35 or 1), 999) ^ 2 + 2 * brake * math.max(long - 3, 0)))
		if point.gate then
			local may, slow = mayEnter(d, point.gate, long - HOLD)
			if not may then
				local left = math.max(long - (coming and HOLD * 0.35 or HOLD), 0) -- up and over to the right for a siren
				want = math.min(want, math.sqrt(2 * brake * left + (slow and 64 or 0)))
				waiting = left < 3
				break
			end
		elseif point.last then
			want = math.min(want, math.sqrt(2 * 5 * math.max(long - 0.4, 0)) + 0.4)
		end
	end
	local gap, thing = room(d, 16 + speed * 1.9)
	d.behind = thing and (typeof(thing[4]) == "Instance" and thing[4].Name or thing[4].def and (thing[4].npc and "traffic" or "a car") or "somebody")
	if thing then
		local along = math.max(thing[3]:Dot(car.root.CFrame.LookVector), 0)
		local left = gap - 3.5
		want = math.min(want, left <= 0 and along * 0.7 or math.sqrt(2 * brake * left) + along * 0.8)
		local onFoot = typeof(thing[4]) == "Instance" or thing[4].model and not thing[4].def -- a player, or one of the people
		if onFoot and speed > 6 and gap < 10 + speed * 0.9 then
			honk(d) -- leaning on the horn as they brake
		end
		if want < 2 and speed < 2 then
			d.stuck += 0.1
			local other = typeof(thing[4]) ~= "Instance" and thing[4] or {} -- empty = a player on foot
			local still = not other.npc
			if d.stuck > 2.5 and still then
				honk(d)
			end
			local standing = typeof(thing[4]) == "Instance" and thing[3].Magnitude < 0.6 -- a player who won't move
			if d.stuck > 3.5 and still and (other.model and other.root.Anchored or standing and d.stuck > 5) and not d.tried then
				d.tried = true
				task.delay(6, function()
					d.tried = nil
				end)
				goAround(d, thing)
			elseif d.siren and d.stuck > 0.8 and other.npc then -- no time for this
				d.stuck, d.ignore, d.ignoreTill = 0, other, now + 4
				slip(d)
			elseif d.stuck > 14 and other.npc then -- two people waiting on each other
				d.ignore, d.ignoreTill = other, now + 4
			end
		end
	end
	if d.aim then -- somebody right in front of it (Server.Patrol says where and how fast)
		want, thing = d.aimWant, nil
	end
	if not thing or speed > 3 or waiting then
		d.stuck = math.max(d.stuck - 0.2, 0)
	end
	if d.goal and d.goal.garage and d.stuck > 5 and position.X < -221 then -- somebody's in the way in there: never mind
		backOut(d)
		return
	end
	d.lost = (speed < 1 and not waiting and not thing or car.root.CFrame.UpVector.Y < 0.4 or d.off) and d.lost + 0.1 or 0
	if d.lost > 1.5 and now > (d.shookAt or 0) + 3.5 then
		shake(d)
	end
	if now < (d.frozen or 0) then -- somebody's got the door
		want, d.lost, d.stuck = 0, 0, 0
	end
	d.want = want
	-- the red lights at the back (Client.Drive): on when they really slow down or stand still, never blinking
	local slowing = want < 0.6 or want < speed - (d.slowing and 1 or 5)
	if slowing then
		d.slowTill = now + 0.8
	end
	slowing = slowing or now < (d.slowTill or 0) and speed > want - 6
	if slowing ~= (d.slowing or false) then
		d.slowing = slowing
		car.model:SetAttribute("Brake", slowing or nil)
	end
end

local function steer(d, dt)
	local car = d.car
	local root, def = car.root, car.def
	local position = root.Position
	local speed = root.AssemblyLinearVelocity:Dot(root.CFrame.LookVector)
	local ahead = math.clamp(5.5 + math.abs(speed) * 0.32, 6, d.police and 22 or 16)
	d.shift = math.clamp((d.shift or 0) + (d.over and 2.4 or -2.4) * dt, 0, 1.9) -- out of the way of a siren
	while not d.aim and d.points[d.at + 1] do -- what's behind them is done with
		local point, after = d.points[d.at], d.points[d.at + 1]
		if ((after.p - position) * FLAT).Magnitude > ((point.p - position) * FLAT).Magnitude and ((point.p - position) * FLAT).Magnitude > 4 then
			break
		end
		if point.free and boxes[point.free] then
			boxes[point.free][d] = nil
		end
		d.at += 1
	end
	if d.at > 40 and not d.aim then
		d.points = table.move(d.points, d.at, #d.points, 1, {})
		d.at = 1
	end
	local goal = d.points[d.at].p
	d.off = not d.aim and ((goal - position) * FLAT).Magnitude > 18
	for i = d.at, #d.points do
		goal = d.points[i].p
		if ((goal - position) * FLAT).Magnitude > ahead then
			break
		end
	end
	goal = d.aim or goal
	if d.shift > 0 then
		goal += root.CFrame.RightVector * FLAT * d.shift
	end
	local here = root.CFrame:PointToObjectSpace(V3(goal.X, position.Y, goal.Z))
	local reach = math.max(here.X * here.X + here.Z * here.Z, 1)
	local base = def.Wheel[5] - def.Wheel[4]
	local angle = math.atan(base * 2 * here.X / reach)
	local most = math.rad(def.Turn) / (1 + (math.abs(speed) / 34) ^ 1.6)
	local turn = math.clamp(angle / most, -1, 1)
	local err = d.want - speed
	local go, hand = 0, false
	if d.reverse then
		hand = d.want < 0.6
		go = not hand and math.clamp((-d.want - speed) / 5, -0.7, 0.4) or 0
	elseif d.want < 0.6 and speed < 2.5 then
		hand = true
	elseif err > 0 then
		go = math.clamp(err / 5, 0, 1) * ((os.clock() < d.panic or d.siren) and 1 or 0.62)
	elseif err < -0.8 and speed > 2.2 then
		go = -math.clamp(-err / 12, 0.08, 1)
	end
	if os.clock() < (d.back or 0) then
		go, turn, hand = -0.8, -turn, false
	end
	Chassis.step(d.chassis, go, turn, hand, 0.15, dt)
	local last = d.points[#d.points]
	if last.last and not d.aim and (((last.p - position) * FLAT).Magnitude < 2.2 or d.at == #d.points and math.abs(speed) < 0.5) then
		d.arrived = true
	end
end

-- Behind the wheel, and out from behind it ---------------------------------------------------------
local function start(d)
	local car = d.car
	car.npc, car.traffic, car.rolling, car.lit = true, true, nil, nil
	for _, item in car.root:GetDescendants() do
		if item:IsA("SpotLight") then
			item.Shadows = false
		end
	end
	car.model:SetAttribute("Running", true)
	if not car.def.Police and rng:NextNumber() < 0.35 then -- some of them have the radio on (Client.Radio)
		car.model:SetAttribute("Radio", rng:NextInteger(1, #require(ReplicatedStorage.Shared.Radio).Stations))
	end
	Cars.show(car)
	d.chassis = Chassis.new(car.model)
	local ignore = { workspace.People } -- the springs don't push off anybody's head
	for _, item in CollectionService:GetTagged("Person") do
		if not item:IsDescendantOf(workspace.People) then
			table.insert(ignore, item)
		end
	end
	Chassis.ignore(d.chassis, ignore)
	d.points, d.at, d.want, d.stuck, d.lost, d.off = {}, 1, 0, 0, 0, false
	d.arrived, d.ending, d.goal, d.what, d.ignore, d.reverse = nil, nil, nil, nil, nil, nil
	d.turns, d.trips, d.cruise = {}, rng:NextInteger(2, 5), rng:NextNumber(T.Cruise[1], T.Cruise[2])
	car.root.Anchored = false
	car.root:SetNetworkOwner(nil)
end

local function stop(d) -- the engine's off and nobody's in it
	local car = d.car
	letGo(d)
	d.driving = false
	car.npc = nil
	car.model:SetAttribute("Running", nil)
	car.model:SetAttribute("Radio", nil)
	Cars.show(car)
	if not car.seats[1].who then
		car.root.AssemblyLinearVelocity, car.root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		car.root.Anchored = true
	end
end

local function forget(d) -- they're somebody else's problem now
	letGo(d)
	d.gone, d.driving = true, false
	local index = table.find(drivers, d)
	if index then
		table.remove(drivers, index)
	end
end

local function hop(d) -- their body, next to the car
	local spot = Cars.beside(d.car, 1).Position - V3(0, 3.2, 0)
	Remotes.WorldSound:FireAllClients("CarDoor", d.car.root.Position)
	return People.make(spot, d.face)
end

local function taken(d, from)
	local car = d.car
	return car.gone or car.heist ~= nil or car.holder ~= nil or car.seats[1].who ~= nil or car.strip or (car.root.Position - from).Magnitude > 7
end

-- Parked: go do what they came for, come back, drive off.
local function visit(d)
	stop(d)
	local car, what = d.car, d.what
	local left = car.root.Position
	local function wait(least, most) -- does somebody take it in the meantime?
		local till = os.clock() + rng:NextNumber(least, most)
		while os.clock() < till and not taken(d, left) do
			task.wait(0.5)
		end
	end
	task.wait(rng:NextNumber(0.8, 2))
	local person
	if watcher(left) > 190 then
		wait(25, 60)
	else
		person = hop(d)
		person:go(what.pos)
		if what.kind == "home" and person:alive() and not person.leaving then
			person:face(what.look)
			task.wait(0.6)
			person:fade()
			wait(20, 55)
			person = watcher(left) < 190 and People.make(what.pos, d.face) or nil
		elseif person:alive() and not person.leaving then
			if what.look then
				person:face(what.look)
			end
			person.model:SetAttribute("Act", (what.kind == "walk" or what.kind == "garage") and pick({ "Phone", "Arms", "Phone" }) or nil)
			if what.kind == "garage" then
				task.spawn(Traffic.onGarage, car, person)
				wait(Motors.Lalo.Stay[1], Motors.Lalo.Stay[2])
			else
				wait(12, 32)
			end
			person.model:SetAttribute("Act", nil)
		end
	end
	if person then
		if not person:alive() or person.leaving then -- ran for it, or worse: the car stays where it is
			car.traffic = nil
			if not car.armored then -- the cash truck is never left for anybody to take (Server.Heists)
				Theft.adopt(car)
			end
			forget(d)
			return
		elseif not car.gone then
			person:go(Cars.beside(car, 1).Position - V3(0, 3.2, 0))
		end
	end
	if taken(d, left) then
		if person and person:alive() then
			person:go(left)
			person:say(pick(T.Gone))
			person.model:SetAttribute("Act", "Phone")
			Wanted.call(left)
			task.wait(6)
			if person:alive() then
				person.model:SetAttribute("Act", nil)
				person:leave()
			end
		end
		if not car.gone then
			car.traffic = nil
			if not car.armored then -- the cash truck is never left for anybody to take (Server.Heists)
				Theft.adopt(car)
			end
		end
		forget(d)
		return
	end
	if person then
		if not person:alive() or person.leaving then
			car.traffic = nil
			if not car.armored then -- the cash truck is never left for anybody to take (Server.Heists)
				Theft.adopt(car)
			end
			forget(d)
			return
		end
		Remotes.WorldSound:FireAllClients("CarDoor", car.root.Position)
		person:remove()
	end
	-- back in the lane: out past whoever parked in front
	local spot = d.goal
	start(d)
	Remotes.WorldSound:FireAllClients("Ignition", car.root.Position)
	if spot.garage then
		backOut(d)
		task.wait(1.2)
		d.driving = not car.gone
		return
	end
	d.ix, d.iz, d.way = spot.ix, spot.iz, spot.way
	local ahead, right = WAYS[d.way], WAYS[(d.way + 1) % 4] * (PARKED - LANE)
	local from = car.root.Position * FLAT
	add(d, from + ahead * 2, 10)
	for i = 1, 7 do
		local t = i / 7
		add(d, from + ahead * (2 + 22 * t) - right * (t * t * (3 - 2 * t)), 12)
	end
	straight(d, d.points[#d.points].p, lane(crossing(d.ix, d.iz), d.way, -HALF))
	task.wait(1.2)
	local since = os.clock()
	while not laneFree(from, d.way) and os.clock() - since < 30 and not car.gone do -- checks the mirror
		task.wait(0.3)
	end
	d.driving = true
end

local function touching(car)
	local params = OverlapParams.new()
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = { car.model }
	local names = {}
	for _, part in workspace:GetPartsInPart(car.root, params) do
		table.insert(names, part:GetFullName())
	end
	for _, part in workspace:GetPartBoundsInBox(car.root.CFrame, car.root.Size + V3(0.8, 0, 0.8), params) do
		table.insert(names, part:GetFullName())
	end
	return table.concat(names, " + ")
end

-- It won't move, or it's on its roof: they leave it there.
local function quit(d)
	local car = d.car
	local p = car.root.Position
	if car.armored then -- the cash truck goes back to the depot (Server.Heists sends another)
		forget(d)
		car.npc = nil
		Cars.remove(car)
		return
	end
	table.insert(Traffic.quits, ("%s (%d, %d) way %d stuck %.1f lost %.1f off %s wants %.1f, %s in front, up %.2f, height %.1f, ground %d, touching %s"):format(d.kind, p.X, p.Z, d.way, d.stuck, d.lost, tostring(d.off), d.want, tostring(d.behind), car.root.CFrame.UpVector.Y, p.Y, d.chassis.ground, touching(car)))
	if watcher(car.root.Position) > 260 then
		forget(d)
		car.npc = nil
		Cars.remove(car)
		return
	end
	stop(d)
	forget(d)
	car.traffic = nil
	car.root.Anchored = false
	car.rolling = os.clock() -- Server.Cars puts it back on its wheels
	Theft.adopt(car, true)
	local person = hop(d)
	task.wait(0.4)
	person:say(pick(T.Quit))
	task.wait(1.5)
	if person:alive() then
		person:leave()
	end
end

local function driverOf(car)
	for _, d in drivers do
		if d.car == car and d.driving then
			return d
		end
	end
	return nil
end

local J = T.Jack

local function roll(odds) -- { { name, chance }, ... }
	local r, sum = rng:NextNumber(), 0
	for _, entry in odds do
		sum += entry[2]
		if r <= sum then
			return entry[1]
		end
	end
	return odds[#odds][1]
end

local function openDoor(car) -- the driver's door swings open (Client.CarFx), then shuts
	car.model:SetAttribute("Door", 1)
	task.delay(2.4, function()
		if car.model.Parent and car.model:GetAttribute("Door") == 1 and not car.seats[1].who then
			car.model:SetAttribute("Door", nil)
		end
	end)
end

-- They floored it while you had the door: it might take you down with it.
local function doorHit(who, car)
	local character = who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or who:GetAttribute("InCar") or rng:NextNumber() > J.Door then
		return
	end
	local away = (root.Position - car.root.Position) * Vector3.new(1, 0, 1)
	if away.Magnitude > 8 or away.Magnitude < 0.1 then
		return
	end
	humanoid:TakeDamage(J.Hurt)
	Remotes.WorldSound:FireAllClients("HitBody", root.Position)
	character:SetAttribute("Thrown", away.Unit * 26 + car.root.AssemblyLinearVelocity * 0.4 + Vector3.yAxis * 9)
	character:SetAttribute("LimpUntil", workspace:GetServerTimeNow() + 6)
	require(script.Parent.Police).stun(who, 1.4)
	task.delay(1, function()
		if character.Parent then
			character:SetAttribute("Thrown", nil)
		end
	end)
end

-- Somebody grabbed the door: they give up, floor it, lock up or get out swinging.
function Cars.grab(who, car, armed)
	local d = driverOf(car)
	if car.armored then -- the guard won't open up, gun or not
		if d and os.clock() > (d.said or 0) then
			d.said = os.clock() + 4
			Remotes.Say:FireAllClients(car.model, pick(Heists.Lines.Guards))
		end
		Remotes.notify(who, Heists.Lines.Locked)
		return
	end
	if not d or os.clock() < (d.frozen or 0) or os.clock() < d.panic or os.clock() < (d.locked or 0) then
		return
	end
	-- what they do is up to them: a gun out mostly gets the car, bare hands mostly don't (owner, Dec 18)
	local how = roll(armed and J.Armed or J.Bare)
	d.jack = { who = who, how = how }
	if how == "Floor" then
		Remotes.Say:FireAllClients(car.model, pick(T.Away))
		d.panic, d.ignore, d.ignoreTill = os.clock() + 9, who, os.clock() + 3
		Protection.crime(who, "tried to pull somebody out of their car", "Carjack")
		task.delay(0.4, doorHit, who, car)
	elseif how == "Lock" then
		Remotes.WorldSound:FireAllClients("DoorLocked", car.root.Position)
		Remotes.Say:FireAllClients(car.model, pick(J.Locked))
		d.locked = os.clock() + 4
		Protection.crime(who, "tried to pull somebody out of their car", "Carjack")
		task.delay(rng:NextNumber(1.2, 2.2), function()
			if driverOf(car) == d then
				d.panic, d.ignore, d.ignoreTill = os.clock() + 9, who, os.clock() + 3
			end
		end)
	elseif how == "Fight" then -- out of the car, fists up; the car stays where it is
		Protection.crime(who, "tried to pull somebody out of their car", "Carjack")
		stop(d)
		forget(d)
		car.traffic = nil
		Theft.adopt(car)
		openDoor(car)
		car.model:SetAttribute("Open", true) -- door open, keys in it: whoever's standing after can take it
		car.model:SetAttribute("Keys", true)
		local person = hop(d)
		person:say(pick(J.Fight))
		require(script.Parent.Brawl).fight(person, who)
	else -- "Comply" or "Give": they freeze while you pull
		d.frozen = os.clock() + 2.8
	end
end

function Cars.yank(who, car)
	local d = driverOf(car)
	if d and os.clock() < (d.locked or 0) then
		Remotes.notify(who, J.LockedNote)
		return
	elseif not d or car.armored or os.clock() > (d.frozen or 0) + 1 then
		return
	end
	local how = d.jack and d.jack.how or "Give"
	stop(d)
	forget(d)
	car.traffic = nil
	Theft.adopt(car)
	Protection.crime(who, "pulled somebody out of their car", "Carjack")
	openDoor(car)
	local person = hop(d)
	local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
	if how == "Comply" and root then -- out with their hands up, backing away from the gun
		Theft.take(who, car, true)
		person.model:SetAttribute("Act", "HandsUp")
		person:face(root.Position)
		person:say(pick(rng:NextNumber() < 0.6 and J.Beg or J.Curse))
		local back = (person.root.Position - root.Position) * Vector3.new(1, 0, 1)
		back = back.Magnitude > 0.1 and back.Unit or -car.root.CFrame.RightVector
		person.humanoid.AutoRotate = false -- eyes on the gun the whole way back
		person:go(person.root.Position + back * 7, 5)
		task.wait(0.8)
		if person:alive() then
			person.humanoid.AutoRotate = true
			person.model:SetAttribute("Act", nil)
			person:flee(car.root.Position)
		end
		task.delay(rng:NextNumber(5, 9), function() -- once you're gone, some of them call it in
			if who.Parent and rng:NextNumber() < J.Call then
				local masked = require(script.Parent.Looks).masked(who)
				if Wanted.add(who, "Carjack", masked and require(ReplicatedStorage.Shared.Law).Masked or 1, masked) then
					Remotes.notify(who, J.Called)
				end
			end
		end)
		return
	end
	-- dragged out by the shirt: they stumble and go down, then run
	Theft.take(who, car, true)
	person:knock(1.1)
	person:say(pick(T.Yell))
	task.wait(1.6)
	if person:alive() then
		person:flee(car.root.Position)
	end
end

-- For police cars (Server.Patrol): where the car is now, and the road from there. Called again whenever they change their mind.
function Traffic.route(d)
	local position, look = d.car.root.Position, d.car.root.CFrame.LookVector
	local best, score
	for way = 0, 3 do
		local straightOn = look:Dot(WAYS[way])
		local across = way % 2 == 0 and position.X or position.Z
		local road = 1
		for k = 2, 4 do
			if math.abs(ROADS[k] - across) < math.abs(ROADS[road] - across) then
				road = k
			end
		end
		local found, gap
		for k = 1, 4 do
			local ix, iz = way % 2 == 0 and road or k, way % 2 == 0 and k or road
			local far = (crossing(ix, iz) - position):Dot(WAYS[way])
			if far > HALF + 6 and (not gap or far < gap) then
				found, gap = { ix = ix, iz = iz, way = way }, far
			end
		end
		local worth = found and straightOn * 60 - math.abs(ROADS[road] - across)
		if found and (not score or worth > score) then
			best, score = found, worth
		end
	end
	letGo(d)
	d.ix, d.iz, d.way = best.ix, best.iz, best.way
	d.points, d.at, d.ending, d.goal, d.arrived = {}, 1, nil, nil, nil
	local finish = lane(crossing(d.ix, d.iz), d.way, -HALF, middle(d))
	local from = position * FLAT
	local along = WAYS[d.way]
	local merge = finish - along * math.max((finish - from):Dot(along) - 22, 0) -- into the lane, then down it
	straight(d, from, merge)
	if (finish - merge).Magnitude > 1 then
		straight(d, merge, finish)
	end
end

function Traffic.crossing(position) -- is that in the middle of one?
	local on = 0
	for _, road in ROADS do
		on += (math.abs(position.X - road) < HALF + 4 and 1 or 0) + (math.abs(position.Z - road) < HALF + 4 and 1 or 0)
	end
	return on > 1
end

-- Keeping enough of them out there --------------------------------------------------------------------------
local function join(police, near, kind, tint) -- kind and tint: a set one (Server.Heists' cash truck)
	local best, far
	for _ = 1, near and 40 or 10 do -- somewhere nobody's looking
		local ix, iz, way = rng:NextInteger(1, 4), rng:NextInteger(1, 4), rng:NextInteger(0, 3)
		local jx, jz = beyond(ix, iz, way)
		if jx then
			local at = lane(crossing(ix, iz), way, rng:NextNumber(HALF + 8, 60))
			local away = math.min(watcher(at), 400) + rng:NextNumber(0, 30)
			for _, thing in things do
				if ((thing[1] - at) * FLAT).Magnitude < 24 then
					away = 0
				end
			end
			if near then -- help's coming: not too far off, but out of sight
				local gap = ((near - at) * FLAT).Magnitude
				away = away > 100 and gap < 330 and away - gap * 0.9 + 400 or 0
			end
			if away > (near and 100 or 220) and (not far or away > far) then
				best, far = { at = at, ix = jx, iz = jz, way = way }, away
			end
		end
	end
	if not best then
		return
	end
	kind = kind or police and "Cruiser" or Theft.kind()
	local car = Theft.make(kind, CFrame.lookAlong(best.at, WAYS[best.way]), tint)
	local d = { car = car, kind = kind, face = People.face(), ix = best.ix, iz = best.iz, way = best.way, panic = 0, honked = 0, police = police }
	start(d)
	straight(d, best.at, lane(crossing(d.ix, d.iz), d.way, -HALF))
	d.driving = true
	table.insert(drivers, d)
	return d
end
Traffic.join, Traffic.start, Traffic.stop, Traffic.forget, Traffic.taken, Traffic.hop = join, start, stop, forget, taken, hop
Traffic.drivers, Traffic.driverOf = drivers, driverOf
Traffic.onGarage = function() end -- (car, person): somebody's car is in Lalo's first bay (Server.Mechanic)
function Traffic.inGarage(car)
	return inGarage(car.root.Position, true)
end
-- Whoever gets there soonest goes to Lalo. Also a test hook.
function Traffic.customer()
	local best, turns
	for _, d in drivers do
		local car = d.car
		if d.driving and not d.police and not d.armored and not d.goal and not d.ending and not d.reverse and not car.gone and not car.heist and not car.def.Heavy and car.def.Low[3] < 19 and car.def.Low[1] < 8.5 then
			local way = plan(d.ix, d.iz, d.way, { ix = 1, iz = 2, way = 2 })
			if #way > 0 and (not turns or #way < #turns) and garageFree(d) then
				best, turns = d, way
			end
		end
	end
	if best then
		best.goal = { p = G.lane, ix = 1, iz = 2, way = 2, garage = true }
		best.what = { kind = "garage", pos = G.wait, look = G.face }
		best.turns = turns
	end
	return best and best.kind
end
Traffic.onQuit = function() end -- (d) a police car that can't go on (Server.Patrol)

function Traffic.count() -- for testing from Studio
	local list = {}
	for _, line in Traffic.quits do
		table.insert(list, "QUIT " .. line)
	end
	for _, d in drivers do
		local p = d.car.root.Position
		table.insert(list, ("%s %s (%d, %d) %.0f of %.0f stuck %.1f lost %.1f%s"):format(d.kind, d.driving and "driving" or "parked", p.X, p.Z, d.car.root.AssemblyLinearVelocity.Magnitude, d.want or 0, d.stuck or 0, d.lost or 0, d.what and " > " .. d.what.kind or ""))
	end
	return list
end

function Traffic.init()
	PhysicsService:RegisterCollisionGroup("Ghosts")
	for _, name in { "Ghosts", "Cars", "People" } do
		PhysicsService:CollisionGroupSetCollidable("Ghosts", name, false)
	end
	People.onDanger(function(position, range)
		for _, d in drivers do
			if d.driving and not d.police and (d.car.root.Position - position).Magnitude < range then
				d.panic = os.clock() + rng:NextNumber(6, 12)
			end
		end
	end)
	-- somebody ran into them, or the engine's gone
	Cars.onWreck = function(car)
		local d = driverOf(car)
		if d then
			d.lost = 99 -- gets out and leaves it there
		end
	end
	Cars.onCrash = function(car, lost)
		local d = driverOf(car)
		local by, near
		for _, player in Players:GetPlayers() do
			local ride, ago = Cars.last(player)
			local away = ride and ride ~= car and ago < 1 and ride.seats[1].who == player and (ride.root.Position - car.root.Position).Magnitude
			if away and away < 32 and (not near or away < near) then
				by, near = player, away
			end
		end
		if not d or d.police or not by or os.clock() < (d.upset or 0) then
			return
		end
		d.upset = os.clock() + 12
		d.frozen = os.clock() + (lost > 26 and 5 or 3)
		task.wait(0.7)
		if car.npc then
			Remotes.Say:FireAllClients(car.model, pick(T.Hit))
		end
		if car.npc and lost > T.Report then -- (nobody calls it in over a scratch)
			Protection.crime(by, "hit somebody's car", by:GetAttribute("OnDuty") and "Nothing" or "Crash")
		end
	end
	RunService.Heartbeat:Connect(function(dt)
		for _, d in drivers do
			if d.driving and #d.points > 0 and not d.car.gone then
				steer(d, dt)
			end
		end
	end)
	task.spawn(function() -- Lalo's customers, while somebody's around to see them
		while true do
			task.wait(rng:NextNumber(Motors.Lalo.Every[1], Motors.Lalo.Every[2]))
			while watcher(G.bay) > 230 do
				task.wait(5)
			end
			Traffic.customer()
		end
	end)
	task.spawn(function()
		while not People.face() do
			task.wait(0.5)
		end
		local nextOne = 0
		while true do
			task.wait(0.1)
			look()
			for _, d in table.clone(drivers) do
				if d.car.gone then
					if d.driving then
						forget(d)
					end
				elseif d.driving then
					local ok, problem = pcall(think, d)
					if not ok then
						warn("Traffic: " .. tostring(problem))
						d.lost += 1
					end
					if d.arrived then
						d.driving = false
						task.spawn(visit, d)
					elseif d.lost > 9 or d.stuck > 45 then
						d.driving = false
						task.spawn(d.police and Traffic.onQuit or quit, d)
					end
				end
			end
			local count = 0
			for _, d in drivers do
				count += d.police and 0 or 1
			end
			if count < T.Drivers and os.clock() > nextOne then
				nextOne = os.clock() + 1.5
				join()
			end
		end
	end)
end

return Traffic
