--[[
	Crowd: the people at a street meet (Server.Races runs the meet, Shared.Street has what they say).
	Everybody has a name and a reason to be there: whoever brought the parked cars stands by them,
	a couple of people film, the rest watch. They do one thing at a time and then something else:
	cheer, clap, nod to the music, check their phone, walk over to somebody and talk. They notice
	you: what you pulled up in, donuts, winning or losing, a gun in your hand, a car coming at them.
	They only get a body when a player is close, and everything here is for show: nothing is decided.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Street = require(ReplicatedStorage.Shared.Street)
local Cars = require(script.Parent.Cars)
local Dialog = require(script.Parent.Dialog)
local People = require(script.Parent.People)
local Reputation = require(script.Parent.Reputation)
local Use = require(script.Parent.Use)

local Crowd = {}

local V, FLAT = Vector3.new, Vector3.new(1, 0, 1)
local rng = Random.new()
local C = Street.People
local NEAR = 340 -- studs: closer than this and they get bodies

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function flat(v)
	return v * FLAT
end

local function rootOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid.Health > 0 and character:FindFirstChild("HumanoidRootPart") or nil
end

local function free(one)
	local p = one.person
	return p and p:alive() and not p.leaving and not p.fighting and not p.held and not one.busy
end

local function act(one, name, seconds)
	one.person.model:SetAttribute("Act", name)
	one.till = os.clock() + (seconds or 4)
end

-- One voice at a time, so it sounds like people and not a wall of text. must = it can't wait.
local function say(m, one, text, must)
	local now = os.clock()
	if text == m.said or not one.person or not one.person:alive() or not must and now < (m.voice or 0) then
		return false
	end
	m.voice, m.said = now + 2.4, text
	one.person:say(text)
	return true
end

-- Who they are and where they stand.
local function plan(m)
	local side = m.first:Cross(V(0, 1, 0))
	local function at(along, across)
		return m.center + m.first * along + side * across
	end
	local names = { him = table.clone(C.Names.him), her = table.clone(C.Names.her) }
	local list = {}
	local function add(role, spot, look)
		local sex = rng:NextNumber() < 0.35 and "her" or "him"
		local from = names[sex]
		table.insert(list, { role = role, home = spot, look = look, sex = sex, name = table.remove(from, rng:NextInteger(1, #from)) or "Dani", till = 0 })
	end
	for _, s in { -1, 1 } do -- the two parked cars: whose it is, and somebody looking at it
		add("Owner", at(-25, s * 14.2), at(-30, s * 9))
		add("Fan", at(-31, s * 15), at(-30, s * 9))
	end
	-- the ring around the donuts, in twos and threes, not evenly spread like fence posts
	local n = 0
	while n < C.Ring do
		local a = (n / C.Ring) * 2 * math.pi + rng:NextNumber(-0.15, 0.15)
		for i = 1, math.min(rng:NextInteger(1, 3), C.Ring - n) do
			local way = a + (i - 1) * 0.2
			local dir = V(math.cos(way), 0, math.sin(way))
			if dir:Dot(m.first) > -0.8 then -- that side is where the parked cars are
				add(n % 4 == 1 and "Film" or "Fan", m.center + dir * rng:NextNumber(20, 24), m.center)
			end
			n += 1
		end
	end
	return list
end

local answer -- (m, one, player): further down

local function make(m, one)
	one.making = true
	task.spawn(function()
		local person = People.make(one.home, rng:NextInteger(1000, 90000), one.sex)
		if m.over then
			person:remove()
			return
		end
		one.person = person
		person.corners = m.away
		person:face(one.look)
		local prompt = Use.prompt(person.root, "Talk", one.name)
		prompt.MaxActivationDistance = 8
		Use.on(prompt, person.root, function(player)
			answer(m, one, player)
		end)
		one.till = os.clock() + rng:NextNumber(0, 3)
	end)
end

-- What they do with themselves --------------------------------------------------------------------------
local function clear(from, to, center) -- that walk doesn't go through the donuts
	local way = flat(to - from)
	if way.Magnitude < 1 then
		return true
	end
	local t = math.clamp(flat(center - from):Dot(way) / way:Dot(way), 0, 1)
	return (flat(from) + way * t - flat(center)).Magnitude > 16
end

-- Walks there, then turns to whatever they were looking at.
local function walk(m, one, spot, look, speed, after)
	local p = one.person
	one.trip = (one.trip or 0) + 1
	local trip = one.trip
	one.busy = true
	p.model:SetAttribute("Act", nil)
	task.spawn(function()
		p:go(V(spot.X, one.home.Y, spot.Z), speed or rng:NextNumber(5, 7))
		if one.trip ~= trip then
			return -- had to go somewhere else meanwhile
		end
		one.busy = nil
		if p:alive() and not p.leaving and not m.over then
			p:face(look or one.look)
			one.till = os.clock() + rng:NextNumber(0.5, 2)
			if after then
				after()
			end
		end
	end)
end

-- Two people talking: they face each other, one says something, the other answers.
local function chat(m, a, b)
	a.busy, b.busy, a.stop, b.stop = true, true, nil, nil
	local ta, tb = a.trip, b.trip
	task.spawn(function()
		local pa, pb = a.person, b.person
		local function ok()
			return not m.over and not a.stop and not b.stop and a.trip == ta and b.trip == tb
				and pa:alive() and pb:alive() and not pa.leaving and not pb.leaving and not pa.fighting and not pb.fighting
		end
		pa:face(pb.root.Position)
		task.wait(rng:NextNumber(0.2, 0.6))
		if ok() then
			pb:face(pa.root.Position)
			for _ = 1, rng:NextInteger(1, 2) do
				local heard = false -- all of it out loud, or none of it: half a conversation makes no sense
				for i, text in pick(C.Chats) do
					if not ok() then
						break
					end
					local one, other = i % 2 == 1 and a or b, i % 2 == 1 and b or a
					one.person.model:SetAttribute("Act", "Talk")
					other.person.model:SetAttribute("Act", i % 2 == 1 and "Arms" or "Watch")
					if i == 1 or heard then
						heard = say(m, one, text, heard)
					end
					task.wait(1.6 + #text * 0.035)
				end
			end
		end
		for one, trip in { [a] = ta or 0, [b] = tb or 0 } do
			if (one.trip or 0) == trip then
				one.busy, one.stop = nil, nil
				if one.person:alive() and not one.person.leaving and not one.person.held and not m.over then
					one.person:face(one.look)
					act(one, pick({ "Arms", "Watch", "Groove" }), rng:NextNumber(2, 5))
				end
			end
		end
	end)
end

local function neighbour(m, one, range)
	local best, far
	for _, other in m.crowd do
		if other ~= one and free(other) then
			local d = (other.person.root.Position - one.person.root.Position).Magnitude
			if d < range and (not far or d < far) then
				best, far = other, d
			end
		end
	end
	return best, far
end

-- { pose, seconds from, seconds to, how often }
local IDLE = {
	Fan = { { "Cheer", 2, 3.5, 3 }, { "Clap", 1.5, 3, 2 }, { "Groove", 5, 9, 4 }, { "Arms", 4, 8, 2 }, { "Watch", 3, 7, 2 }, { "Film", 5, 9, 2 }, { "Phone", 3, 6, 1 }, { "Point", 1.6, 2.4, 1 } },
	Film = { { "Film", 7, 13, 7 }, { "Phone", 3, 5, 3 }, { "Cheer", 1.5, 2.5, 1 } },
	Owner = { { "Arms", 4, 8, 4 }, { "Groove", 5, 9, 3 }, { "Watch", 4, 7, 2 }, { "Wipe", 4, 7, 2 }, { "Phone", 3, 5, 1 } },
}

local function carryOn(m, one)
	local roll = rng:NextNumber()
	local here = one.person.root.Position
	if roll < 0.2 then -- somebody to talk to
		local other, far = neighbour(m, one, 16)
		if other and far < 7 then
			chat(m, one, other)
			return
		elseif other and clear(here, other.person.root.Position, m.center) then
			local there = other.person.root.Position
			walk(m, one, there + flat(here - there).Unit * 4.2, there, nil, function()
				if free(one) and free(other) then
					chat(m, one, other)
				end
			end)
			return
		end
	elseif roll < 0.3 and one.role == "Fan" then -- a different view
		local to = m.center + CFrame.Angles(0, rng:NextNumber(-0.7, 0.7), 0):VectorToWorldSpace(flat(here - m.center).Unit) * rng:NextNumber(20, 24)
		if clear(here, to, m.center) and flat(to - m.center).Unit:Dot(m.first) > -0.8 then
			walk(m, one, to, m.center)
			return
		end
	elseif flat(here - one.home).Magnitude > 14 and clear(here, one.home, m.center) then
		walk(m, one, one.home, one.look)
		return
	end
	local list, total = IDLE[one.role], 0
	for _, o in list do
		total += o[4]
	end
	local r = rng:NextNumber(0, total)
	for _, o in list do
		r -= o[4]
		if r <= 0 then
			local name = o[1]
			if not m.spinning and (name == "Cheer" or name == "Clap" or name == "Point") then
				name = "Groove" -- nothing to cheer at right now
			end
			one.person:face(one.look)
			act(one, name, rng:NextNumber(o[2], o[3]))
			local said = C.Says[name]
			if said and rng:NextNumber() < 0.45 then
				say(m, one, pick(said))
			end
			return
		end
	end
end

-- Most of them do it, not quite at the same time, and one or two shout. share = how many, look = where.
function Crowd.roar(m, name, lines, share, look)
	local spoke = 0
	for _, one in m.crowd or {} do
		local p = one.person
		if not p or not p:alive() or p.leaving or p.held or p.fighting or rng:NextNumber() > (share or 1) then
			continue
		end
		one.stop = one.busy -- whoever's talking drops it and joins in next
		if not one.busy then
			one.till = os.clock() + 4
			task.delay(rng:NextNumber(0, 0.7), function()
				if not m.over and free(one) then
					if look then
						p:face(look)
					end
					act(one, rng:NextNumber() < 0.75 and name or "Clap", rng:NextNumber(2, 4))
				end
			end)
			if lines and spoke < 2 then
				task.delay(0.2 + spoke * 0.9, say, m, one, pick(lines), true)
				spoke += 1
			end
		end
	end
end

-- Somebody's racing: a few of them go see the start, and come back after.
function Crowd.toLine(m)
	local side = m.first:Cross(V(0, 1, 0))
	local line = m.center + m.first * Street.LINE
	local n = 0
	for _, one in m.crowd or {} do
		if n < 5 and one.role == "Fan" and free(one) and flat(one.person.root.Position - m.center):Dot(m.first) > 0 then
			n += 1
			local s = flat(one.person.root.Position - m.center):Dot(side) >= 0 and 1 or -1
			walk(m, one, m.center + m.first * (Street.LINE - 4 + n * 3) + side * s * 13, line, 9, function()
				act(one, pick({ "Film", "Groove", "Arms" }), Street.Lineup)
			end)
		end
	end
end

-- Talking to them ----------------------------------------------------------------------------------------
local function rideNear(m, player) -- what they came in, if it's here
	local car = Cars.last(player)
	return car and not car.gone and (car.root.Position - m.center).Magnitude < 170 and car or nil
end

local function about(car) -- what people think of it
	local record = car.record
	if (record.Hurt or 0) >= 42 then
		return pick(C.Cars.Wreck)
	elseif (record.Fuel or 0) > 0 and rng:NextNumber() < 0.5 then
		return pick(C.Cars.Redline)
	end
	return pick(C.Cars[record.Kind] or C.Cars.Any)
end

function answer(m, one, player)
	local p = one.person
	local root = rootOf(player)
	if m.over or not root or not p:alive() or p.leaving or p.fighting or p.held then
		return
	end
	if player:GetAttribute("OnDuty") then
		say(m, one, pick(C.Cop), true)
		return
	end
	one.trip = (one.trip or 0) + 1 -- whatever they were on their way to can wait
	one.busy = nil
	p:hold(true)
	p:face(root.Position)
	act(one, "Talk", 60)
	local asked = {}
	local function done()
		p:hold(false)
		if p:alive() and not p.leaving and not m.over then
			p:face(one.look)
			act(one, "Arms", 3)
		end
	end
	local function open(text)
		local choices = {}
		local function add(key, words)
			if not asked[key] then
				table.insert(choices, { key, words })
			end
		end
		if one.role == "Owner" then
			add("yours", "That your car?")
		elseif one.role == "Film" then
			add("video", "You get that on video?")
		else
			add("fast", "Who's fast out here?")
		end
		if rideNear(m, player) then
			add("mine", "What you think of my car?")
		end
		add("cops", "Cops been by?")
		table.insert(choices, { "leave", "Later." })
		local picked = false
		Dialog.open(player, p.root, one.name, text, choices, function(key)
			picked = true
			if m.over or not p:alive() or p.leaving then
				return
			end
			asked[key] = true
			if key == "leave" then
				say(m, one, pick(C.Later), true)
				done()
			elseif key == "mine" then
				local car = rideNear(m, player)
				open(car and about(car) or "What car?")
			elseif key == "cops" then -- the truth: worth asking before you line up
				local left = m.copsAt and m.copsAt - os.clock()
				open(pick(left and left < 75 and C.Cops.Soon or C.Cops.Quiet))
			else
				open(pick(C.Answers[key]))
			end
		end, function() -- walked off
			if not picked then
				done()
			end
		end)
	end
	local place = m.placed[player]
	open(pick(place == 1 and C.Hello.Won or place and C.Hello.Raced or C.Hello[one.role]))
end

-- What players do ----------------------------------------------------------------------------------------
local function closest(m, position, range)
	local best, far
	for _, one in m.crowd do
		if free(one) then
			local d = flat(one.person.root.Position - position).Magnitude
			if d < range and (not far or d < far) then
				best, far = one, d
			end
		end
	end
	return best
end

local function watch(m, player, root, now)
	local seen = m.seen[player]
	if not seen then
		seen = { turned = 0, at = now, armed = 0 }
		m.seen[player] = seen
	end
	local passed = now - seen.at
	seen.at = now
	local away = flat(root.Position - m.center).Magnitude
	if away > 75 then
		return
	end
	local car, since = Cars.last(player)
	car = car and since == 0 and not car.gone and car.seats[1].who == player and car or nil
	-- pulling up
	if not seen.hello and away < 48 then
		local one = closest(m, root.Position, 30)
		if one then
			seen.hello = true
			one.person:face(root.Position)
			act(one, car and "Point" or "Talk", 2.6)
			say(m, one, car and about(car) or pick(C.Hey), true)
		end
	end
	-- back from a race
	local place = m.result[player]
	if place and away < 60 then
		m.result[player] = nil
		Crowd.roar(m, place <= 3 and "Cheer" or "Clap", place == 1 and C.First or place <= 3 and C.Placed or C.Lost, 0.9, root.Position)
	end
	-- a weapon out: nobody wants that here
	local tool = player.Character:FindFirstChildOfClass("Tool")
	if tool and tool:GetAttribute("IsWeapon") and not player:GetAttribute("OnDuty") and now > seen.armed then
		local one = closest(m, root.Position, 13)
		if one then
			seen.armed = now + 7
			local off = flat(one.person.root.Position - root.Position)
			off = off.Magnitude > 0.5 and off.Unit or m.first
			say(m, one, pick(C.Armed), true)
			walk(m, one, one.person.root.Position + off * 8, root.Position, 11, function()
				act(one, "HandsUp", 2)
			end)
		end
	end
	if not car or car.root.Anchored then
		return
	end
	local velocity = flat(car.root.AssemblyLinearVelocity)
	local speed, spin = velocity.Magnitude, math.abs(car.root.AssemblyAngularVelocity.Y)
	-- donuts of your own
	if speed > 9 and spin > 0.9 then
		seen.turned += spin * passed
		if seen.turned > 9 then -- once and a half around
			seen.turned = 0
			Crowd.roar(m, "Cheer", C.Donut, 0.95, root.Position)
			if not seen.known then -- people talk about it, once a night
				seen.known = true
				Reputation.add(player, Street.Rep[3])
			end
		end
	else
		seen.turned = math.max(0, seen.turned - passed * 2)
	end
	-- coming right at somebody: they get out of the way
	if speed > 7 then
		local dir = velocity.Unit
		local across = dir:Cross(V(0, 1, 0))
		for _, one in m.crowd do
			local p = one.person
			if p and p:alive() and not p.leaving and not p.fighting and now > (one.dodged or 0) then
				local off = flat(p.root.Position - car.root.Position)
				local ahead, aside = off:Dot(dir), off:Dot(across)
				if ahead > 0 and ahead < speed * 0.9 + 9 and math.abs(aside) < 5.5 then
					one.dodged = now + 2.5
					p:hold(false)
					walk(m, one, p.root.Position + across * (aside >= 0 and 8 or -8), car.root.Position, 19)
					if rng:NextNumber() < 0.5 then
						say(m, one, pick(C.Dodge), true)
					end
				end
			end
		end
	end
end

-- Every quarter second while the meet's on (Server.Races).
function Crowd.tick(m)
	local now = os.clock()
	if not m.crowd then
		m.crowd, m.seen = plan(m), {}
	end
	local near = false
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and flat(root.Position - m.center).Magnitude < NEAR then
			near = true
			watch(m, player, root, now)
		end
	end
	if not near then
		return
	end
	local made = false -- one new body a tick, so nothing stutters
	for _, one in m.crowd do
		if not one.making then
			if not made then
				made = true
				make(m, one)
			end
		elseif now > one.till and free(one) then
			carryOn(m, one)
		end
	end
end

-- It's over. cops = run; otherwise they say bye and go a few at a time.
function Crowd.close(m, cops)
	m.over = true
	local run = table.clone(C.Run) -- nobody shouts the same thing
	for _, one in m.crowd or {} do
		local p = one.person
		if p and p:alive() then
			p:hold(false)
			p.model:SetAttribute("Act", nil)
			if cops then
				if #run > 0 and rng:NextNumber() < 0.4 then
					p:say(table.remove(run, rng:NextInteger(1, #run)))
				end
				p:flee(m.center)
			else
				task.delay(rng:NextNumber(0, 9), function()
					if p:alive() then
						if rng:NextNumber() < 0.3 then
							p:say(pick(C.Bye))
						end
						p:leave()
					end
				end)
			end
		end
	end
end

return Crowd
