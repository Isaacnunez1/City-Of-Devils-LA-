--[[
	Residents: the people who live here. Each one has a name, a job, a place to
	sleep, people they like and people they don't, and a day to get through. They
	remember you, and they tell each other what they saw.

	The whole neighborhood runs all the time, but mostly as numbers: somebody gets
	a body only while a player is close enough to see them, and goes back to being
	a dot on the map when nobody is. Who they can be is in Server.Lives.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Data = require(script.Parent.Data)
local Lives = require(script.Parent.Lives)
local Looks = require(script.Parent.Looks)
local People = require(script.Parent.People)
local Stores = require(script.Parent.Stores)
local Weather = require(script.Parent.Weather)

local Residents = {}

local V3 = Vector3.new
local HOUR = Config.DayLengthMinutes * 60 / 24 -- seconds in a game hour
local FLAT = V3(1, 0, 1)
local rng = Random.new()
local all = {} -- everybody
local spots = {} -- [what] = { { pos, look, seat, middle, roam, indoors, user }, ... }
local news, newsId = {}, 0
local visiting = {} -- [life] = true: people of the other districts who are out right now (Residents.visitor)

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function fill(line, name)
	return (line:gsub("%%s", function()
		return name
	end))
end

-- Places ------------------------------------------------------------------------------
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Include
local function ground(position)
	local hit = workspace:Raycast(position + V3(0, 3, 0), V3(0, -14, 0), floorParams)
	return hit and hit.Position or V3(position.X, 0.6, position.Z)
end

local function spot(what, position, look, more)
	local s = more or {}
	s.what, s.pos, s.look = what, ground(position), look
	spots[what] = spots[what] or {}
	table.insert(spots[what], s)
end

local function findSpots()
	floorParams.FilterDescendantsInstances = { workspace.City }
	for _, thing in workspace.City:GetDescendants() do
		if thing:IsA("Model") then
			local cf = thing:GetPivot()
			if thing.Name == "Bench" then
				for _, x in { -1.25, 1.25 } do
					spot("bench", (cf * CFrame.new(x, -1, -2.4)).Position, cf.LookVector, { seat = cf * CFrame.new(x, 0, -0.3) })
				end
			elseif thing.Name == "BusStop" then
				for _, x in { -3.2, 0, 3.2 } do
					spot("bus", (cf * CFrame.new(x, -4, -1.4)).Position, cf.LookVector)
				end
			elseif thing.Name == "TacoTruck" then
				for i = 0, 4 do -- a line at the window in the back, a little crooked
					spot("truck", (cf * CFrame.new(1.2 + i * 0.55 + (i % 2) * 0.5, -5, 10.8 + i * 3.4)).Position, cf.LookVector)
				end
			end
		end
	end
	for i, x in { -14, -5, 4, 13 } do
		spot("court", V3(x, 1, 161 + (i % 2) * 7), nil, { middle = V3(0, 0, 165) })
	end
	for i, corner in People.corners do -- small groups, facing each other
		if i % 3 == 0 then
			for k = 1, 3 do
				local a = k / 3 * math.pi * 2 + i
				spot("corner", corner + V3(math.cos(a) * 2.2, 0.4, math.sin(a) * 2.2), nil, { middle = corner })
			end
		end
	end
	for _, place in { workspace.JobPickup, workspace.JobDropoff } do -- back and forth with boxes
		local side = math.sign(place.Position.X)
		for i = -1, 1, 2 do
			local a = ground(place.Position + V3(side * 5, -2, i * 3))
			spot("boxes", a, nil, { roam = { a, ground(place.Position + V3(side * 26, -2, i * 3)) } })
		end
	end
	spot("guard", workspace.JobPickup.Position + V3(6, -2, 7), V3(1, 0, 0))
	for _, door in workspace.Homes:GetChildren() do
		if door:IsA("BasePart") and door:GetAttribute("Size") ~= "Warehouse" and not door:GetAttribute("Out") then -- Out: a home outside The Flats
			spot("home", (door.CFrame * CFrame.new(1.2, 0, -2.6)).Position, nil, { indoors = true, address = door.Name })
			spot("yard", (door.CFrame * CFrame.new(3, -2, -9)).Position, door.CFrame.LookVector, { address = door.Name })
		end
	end
end

-- Ways to walk: along the sidewalks and over the crosswalks.
local links = {}
local function linkUp()
	for i, a in People.corners do
		links[i] = {}
		for j, b in People.corners do
			local way = (a - b) * FLAT
			if i ~= j and (math.abs(way.X) < 1 or math.abs(way.Z) < 1) and way.Magnitude < 95 then
				table.insert(links[i], j)
			end
		end
	end
end

local function nearest(position)
	local best, far = 1, math.huge
	for i, corner in People.corners do
		local away = ((corner - position) * FLAT).Magnitude
		if away < far then
			best, far = i, away
		end
	end
	return best, far
end

local function route(from, to)
	if ((to - from) * FLAT).Magnitude < 40 then
		return { to }
	end
	local start, finish = nearest(from), nearest(to)
	local cost, via, open = { [start] = 0 }, {}, { start }
	while #open > 0 do
		local at = 1
		for i = 2, #open do
			if cost[open[i]] < cost[open[at]] then
				at = i
			end
		end
		local node = table.remove(open, at)
		if node == finish then
			break
		end
		for _, other in links[node] do
			local c = cost[node] + (People.corners[node] - People.corners[other]).Magnitude
			if not cost[other] or c < cost[other] then
				cost[other], via[other] = c, node
				table.insert(open, other)
			end
		end
	end
	local points, node = { to }, finish
	while node do
		table.insert(points, 1, People.corners[node])
		node = via[node]
	end
	return points
end

-- Memory --------------------------------------------------------------------------------
-- What they think of you is saved with you: L = likes you, F = scared of you, M = told you their name.
-- People from other districts only remember you while you're in the city (life.brief), not in your save.
local function memory(life, player)
	if life.brief then
		return life.brief[player] or { L = 0, F = 0 }
	end
	local data = Data.get(player)
	local known = data and data.Known
	return known and known[life.id] or { L = 0, F = 0 }
end

function Residents.feel(life, player, like, fear)
	local data = Data.get(player)
	if not data then
		return
	end
	local m = memory(life, player)
	m.L, m.F = math.clamp(math.round(m.L + like), -100, 100), math.clamp(math.round(m.F + fear), 0, 100)
	if life.brief then
		life.brief[player] = m
		return
	end
	data.Known = data.Known or {}
	data.Known[life.id] = m
end

-- Something worth talking about. Whoever was close enough saw it; everybody else has to be told.
local function happened(key, text, position, by, range)
	for _, item in news do
		if item.key == key and os.clock() - item.at < 90 then
			return
		end
	end
	newsId += 1
	table.insert(news, { id = newsId, key = key, text = text, at = os.clock(), by = by })
	if #news > 14 then
		table.remove(news, 1)
	end
	for _, life in all do
		if not life.inside and ((life.pos - position) * FLAT).Magnitude < range then
			life.knows[newsId] = true
			if by then
				Residents.feel(life, by, -12, 30)
			end
		end
	end
	for life in visiting do
		if life.body and life.body:alive() and ((life.body.root.Position - position) * FLAT).Magnitude < range then
			life.knows[newsId] = true
			if by then
				Residents.feel(life, by, -12, 30)
			end
		end
	end
end

local function tell(life, other) -- passes on the newest thing the other one hasn't heard
	for i = #news, 1, -1 do
		local item = news[i]
		if life.knows[item.id] and not other.knows[item.id] then
			other.knows[item.id] = true
			if item.by and item.by.Parent then
				Residents.feel(other, item.by, -5, 14)
			end
			return item
		end
	end
	return nil
end

-- Who they are ----------------------------------------------------------------------------
local function sorted(map)
	local list = {}
	for name in map do
		table.insert(list, name)
	end
	table.sort(list)
	return list
end

local function rollEverybody()
	local roll = Random.new(90011) -- the same neighborhood in every server
	local names = { him = table.clone(Lives.Names.him), her = table.clone(Lives.Names.her) }
	local voices = sorted(Lives.Voices)
	table.sort(spots.home, function(a, b)
		return a.address < b.address
	end)
	for _, jobName in sorted(Lives.Jobs) do
		local job = Lives.Jobs[jobName]
		for n = 1, job.N do
			local sex = job.Sex or (roll:NextNumber() < 0.6 and "her" or "him")
			if #names[sex] == 0 then
				sex = sex == "her" and "him" or "her"
			end
			if #names[sex] == 0 then
				break
			end
			local voice = Lives.Voices[voices[roll:NextInteger(1, #voices)]]
			local home = spots.home[#all * 7 % #spots.home + 1]
			table.insert(all, {
				id = jobName .. n, name = table.remove(names[sex], roll:NextInteger(1, #names[sex])), sex = sex, job = job, voice = voice, home = home,
				seed = 5000 + #all * 41, looks = sex == "her" and 0 or job.Looks[n % #job.Looks + 1],
				bold = math.clamp(voice.Bold + roll:NextNumber(-0.15, 0.15), 0, 1), warm = math.clamp(voice.Warm + roll:NextNumber(-0.15, 0.15), 0, 1), nosy = voice.Nosy,
				early = roll:NextNumber(-0.7, 0.7), pace = roll:NextNumber(5.8, 7.8),
				friends = {}, knows = {}, quiet = {}, talked = 0, shaken = 0, away = 0, change = 0,
				pos = home.pos, spot = home, there = true, inside = true, route = {}, step = 1,
			})
		end
	end
	for _, life in all do -- a couple of friends, and maybe somebody they can't stand
		for _ = 1, 2 do
			local other = all[roll:NextInteger(1, #all)]
			if other ~= life and not table.find(life.friends, other) then
				table.insert(life.friends, other)
				table.insert(other.friends, life)
			end
		end
		local other = all[roll:NextInteger(1, #all)]
		if roll:NextNumber() < 0.45 and other ~= life and not table.find(life.friends, other) then
			life.rival = other
		end
	end
end

-- Their day -----------------------------------------------------------------------------------
local OUTSIDE = { bench = true, court = true, truck = true, corner = true, yard = true, walk = true }

local function plan(life)
	local now = os.clock()
	if now < life.away then
		return "gone" -- in the hospital
	elseif now < life.shaken then
		return "home"
	elseif life.called then -- something to see
		if now < life.called.till then
			return "look"
		end
		life.called = nil
	end
	local hour = (Lighting.ClockTime + life.early) % 24
	local what = life.job.Day[#life.job.Day][2]
	for _, block in life.job.Day do
		if hour >= block[1] then
			what = block[2]
		end
	end
	if OUTSIDE[what] and Weather.raining() then
		return "home"
	end
	return what
end

local choose
function choose(life, what)
	if what == "look" then
		return life.called.spot
	elseif what == "yard" then
		for _, s in spots.yard do
			if s.address == life.home.address and not s.user then
				return s
			end
		end
		return life.home
	elseif what == "walk" then
		local choices, nearest, best = {}, nil, math.huge
		for _, corner in People.corners do
			local away = (corner - life.pos).Magnitude
			if away > 30 and away < 160 then
				table.insert(choices, corner)
			elseif away > 30 and away < best then
				nearest, best = corner, away
			end
		end
		if #choices == 0 then
			table.insert(choices, nearest or People.corners[1])
		end
		return { what = "walk", pos = pick(choices) + V3(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)), rest = rng:NextNumber(3, 14) }
	elseif what == "gone" then -- out past the edge of the neighborhood
		local edge
		repeat
			edge = pick(People.corners)
		until math.max(math.abs(edge.X), math.abs(edge.Z)) > 180
		return { what = "gone", pos = edge, indoors = true }
	elseif what == "errand" then
		local inside, counter = People.places()
		return inside and { what = "errand", pos = inside, look = ((counter - inside) * FLAT).Unit, rest = rng:NextNumber(14, 40) } or life.home
	elseif what == "home" then
		return life.home
	end
	local best, bestScore
	for _, s in spots[what] or {} do
		if not s.user then
			local score = rng:NextNumber(0, 40) - ((s.pos - life.pos) * FLAT).Magnitude * 0.25
			for _, other in spots[what] do -- next to a friend, and never next to that one
				if other.user and (other.pos - s.pos).Magnitude < 9 then
					score += table.find(life.friends, other.user) and 60 or life.rival == other.user and -80 or 8
				end
			end
			if not bestScore or score > bestScore then
				best, bestScore = s, score
			end
		end
	end
	if not best and OUTSIDE[what] then -- no room: somewhere else, then
		return choose(life, what == "corner" and "walk" or "corner")
	end
	return best or life.home
end

local function setGoal(life, what)
	if life.spot.user == life then
		life.spot.user = nil
	end
	local s = choose(life, what)
	if not s.indoors then
		s.user = life
	end
	life.fresh = life.there and 2 or 0 -- just walking out of somewhere
	life.want, life.spot, life.there, life.inside = what, s, false, false
	life.route, life.step = route(life.pos, s.pos), 1
	life.change += 1
end

-- Bodies ----------------------------------------------------------------------------------------
local bodies = 0

local function act(body, name)
	body.model:SetAttribute("Act", name)
end

local function drop(body)
	if body.box then
		body.box:Destroy()
		body.box = nil
	end
	act(body, nil)
end

local function lift(body)
	local part = Instance.new("Part")
	part.Name, part.Size, part.Material, part.Color = "Box", V3(1.7, 1.3, 1.5), Enum.Material.Cardboard, Color3.fromRGB(140, 104, 66)
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = body.model.UpperTorso, part, CFrame.new(0, -0.35, -1.75)
	weld.Parent = part
	part.Parent = body.model
	body.box = part
	act(body, "Carry")
end

local function walkTo(life, body, point, rate)
	for _ = 1, 4 do
		while body.held and body:alive() do
			task.wait(0.3)
		end
		if not body:alive() or body.leaving or life.body ~= body then
			return false
		end
		local hurry = os.clock() < life.shaken and 1.9 or Weather.raining() and 1.5 or 1
		if body:go(point, life.pace * hurry * (rate or 1)) or ((body.root.Position - point) * FLAT).Magnitude < 4 then
			return true
		end
		task.wait(0.2)
	end
	return true -- couldn't quite get there; carry on from here
end

local function settle(life, body)
	local s = life.spot
	if s.user ~= life and not s.indoors then -- somebody else got there first
		setGoal(life, life.want)
		return
	elseif s.seat then
		body:sit(CFrame.lookAlong(V3(s.seat.X, s.pos.Y + Config.SeatHeight, s.seat.Z), s.look))
		act(body, rng:NextNumber() < 0.35 and "Phone" or nil)
	elseif s.middle then
		body:face(s.middle)
		act(body, s.what == "look" and pick({ "Phone", "Phone", "Arms", "None" }) or pick({ "Arms", "Phone", "None", "None" }))
	else
		if s.look then
			body:face(body.root.Position + s.look * 5)
		end
		act(body, s.what == "bus" and pick({ "Phone", "Phone", "Arms" }) or s.what == "truck" and pick({ "Phone", "Arms", "None", "None" }) or s.what == "guard" and "Arms" or nil)
	end
end

-- Back and forth with boxes until something else comes up.
local function haul(life, body, change)
	for i, point in life.spot.roam do
		if not body:alive() or body.leaving then
			return
		end
		if i == 2 then
			lift(body)
		end
		local made = walkTo(life, body, point, i == 2 and 0.8 or 1)
		drop(body)
		if not made or life.change ~= change then
			return
		end
		task.wait(rng:NextNumber(1, 2.5))
	end
end

-- Runs while they have a body: go where the day says, then do what you do there.
local function drive(life, body)
	local change = life.change
	if life.there and not life.spot.roam then
		settle(life, body)
	elseif not life.there then
		change = nil
	end
	while life.body == body and body:alive() and not body.leaving do
		if change ~= life.change then
			change = life.change
			drop(body)
			local made = true
			for i = life.step, #life.route do
				life.step = i
				if not walkTo(life, body, life.route[i]) or life.change ~= change then
					made = false
					break
				end
			end
			if made and life.change == change and life.body == body then
				life.there = true
				if life.spot.indoors then
					life.inside, life.body = true, nil
					body:fade()
					return
				end
				settle(life, body)
			end
		elseif life.there and life.spot.roam and not body.held then
			haul(life, body, change)
		end
		task.wait(0.3)
	end
end

local function embody(life)
	bodies += 1
	local body = People.make(life.pos, life.template)
	body.life, life.body = life, body
	if life.route[life.step] and not life.there then
		body:face(life.route[life.step])
	end
	body.onFall = function(killer)
		life.fell = { killer }
	end
	body.model.Destroying:Once(function()
		bodies -= 1
	end)
	People.onStroller(body)
	task.spawn(drive, life, body)
end

-- What they do about you ---------------------------------------------------------------------------
local function once(life, what, seconds) -- so nobody repeats themselves
	local now = os.clock()
	if now < (life.quiet[what] or 0) or now < life.talked then
		return false
	end
	life.quiet[what], life.talked = now + seconds, now + 4
	return true
end

local function reactTo(life, body, player, root, humanoid)
	local away = (root.Position - body.root.Position).Magnitude
	if away > 18 then
		return
	end
	local m, voice, key = memory(life, player), life.voice, player.UserId
	local tool = player.Character:FindFirstChildOfClass("Tool")
	if tool and tool:GetAttribute("IsGun") then
		if once(life, "gun" .. key, 25) then
			body:say(pick(voice.gun))
			Residents.feel(life, player, -2, 4)
			if life.brief and life.bold < 0.5 and not body.held then
				body:flee(root.Position)
			elseif life.bold < 0.5 then
				life.shaken = os.clock() + HOUR * 2 -- going inside
			end
		end
	elseif away < 3.6 and root.AssemblyLinearVelocity.Magnitude > 13 then
		if once(life, "bump", 12) then
			body:say(pick(voice.bump))
		end
	elseif away > 12 then
		return
	elseif m.F > 55 then
		if once(life, "fear" .. key, 60) then
			body:say(pick(voice.scared))
			if life.bold < 0.7 and not body.held then
				if life.brief then
					body:flee(root.Position)
				else
					setGoal(life, "walk") -- anywhere you aren't
				end
			end
		end
	elseif humanoid.Health < humanoid.MaxHealth * 0.4 then
		if once(life, "hurt" .. key, 60) then
			body:say(pick(voice.hurt))
		end
	elseif not body.held and rng:NextNumber() < 0.35 and body.root.CFrame.LookVector:Dot((root.Position - body.root.Position).Unit) > 0.2 then
		if m.L >= 10 then
			if once(life, "hi" .. key, 150) then
				body:say(fill(pick(voice.friend), player.DisplayName))
				body:wave()
			end
		elseif m.L > -10 and life.warm > 0.5 and once(life, "hi" .. key, 400) then
			body:say(pick(voice.hi))
		end
	end
end

local function react(life, body)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root, humanoid = character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 and not player:GetAttribute("Inside") then
			reactTo(life, body, player, root, humanoid)
		end
	end
end

local function lead(item) -- how they bring it up
	local start = pick(Lives.NewsLead)
	return start .. " " .. (start:find("[%.%?!]$") and item.text:gsub("^%l", string.upper) or item.text)
end

-- Two people standing around, talking. This is how news gets across the neighborhood.
local chats = {} -- what hasn't been said lately
local function chat(life)
	if not life.there or life.inside or os.clock() < (life.nextChat or 0) then
		return
	end
	for _, other in all do
		if other ~= life and other.there and not other.inside and (other.pos - life.pos).Magnitude < 7 and other ~= life.rival and life ~= other.rival then
			life.nextChat = os.clock() + rng:NextNumber(14, 34) * (1.5 - life.nosy)
			other.nextChat = life.nextChat + rng:NextNumber(2, 8)
			local item = tell(life, other)
			local a, b = life.body, other.body
			if a and b and not a.held and not b.held and a:alive() and b:alive() then
				if #chats == 0 then
					chats = table.clone(Lives.Chat)
				end
				local line = table.remove(chats, rng:NextInteger(1, #chats)) -- everything gets said once before anything gets said twice
				a:face(other.pos)
				b:face(life.pos)
				a:say(item and lead(item) or line[1])
				task.delay(item and 3.8 or 2.6, function()
					if life.body == a and other.body == b and not b.held then
						b:say(item and pick(Lives.Agree) or line[2])
					end
				end)
				task.delay(8, function() -- back to what they were doing
					for person, body in { [life] = a, [other] = b } do
						local s = person.spot
						if person.body == body and person.there and not body.held and not body.leaving and not body.sitting and s.look then
							body:face(body.root.Position + s.look * 5)
						end
					end
				end)
			end
			return
		end
	end
end

-- The people of the other districts (Server.Strollers) -----------------------------------------------
-- Somebody who talks, reacts and remembers like a resident, but has no home or day plan here.
function Residents.visitor(district, n)
	local d = Lives.Districts[district]
	if not d then
		return nil
	end
	local roll = Random.new(#district * 7919 + n * 104729) -- the same people in every server
	local her = n > #d.him
	local voices = sorted(Lives.Voices)
	local voice = Lives.Voices[voices[roll:NextInteger(1, #voices)]]
	return {
		id = district .. n, name = her and d.her[n - #d.him] or d.him[n], sex = her and "her" or "him", job = { about = d.about }, voice = voice, chats = d.chat,
		seed = 20000 + #district * 1000 + n * 41, looks = her and 0 or n % 8 + 1,
		bold = math.clamp(voice.Bold + roll:NextNumber(-0.15, 0.15), 0, 1), warm = math.clamp(voice.Warm + roll:NextNumber(-0.15, 0.15), 0, 1), nosy = voice.Nosy,
		pace = roll:NextNumber(5.8, 7.8), friends = {}, knows = {}, quiet = {}, talked = 0, shaken = 0, away = 0, brief = setmetatable({}, { __mode = "k" }),
	}
end

function Residents.arrive(life, body) -- they're out on the street now
	body.life, life.body, visiting[life] = life, body, true
	body.onFall = function()
		life.away = os.clock() + 600 -- the hospital
	end
	body.model.Destroying:Once(function()
		if life.body == body then
			life.body, visiting[life] = nil, nil
		end
	end)
	People.onStroller(body)
end
Residents.notice = react -- what they do about the players around them

-- Two of them standing close: one says something, the other answers. True if they did.
function Residents.small(a, b)
	local one, two = a.body, b.body
	if os.clock() < (a.nextChat or 0) or os.clock() < (b.nextChat or 0) or not one or not two or one.held or two.held or one.leaving or two.leaving then
		return false
	end
	a.nextChat = os.clock() + rng:NextNumber(18, 40)
	b.nextChat = a.nextChat
	local item = tell(a, b)
	local line = rng:NextNumber() < 0.6 and pick(a.chats) or pick(Lives.Chat)
	two.trip += 1 -- stops walking for it
	two.humanoid:MoveTo(two.root.Position)
	one:face(two.root.Position)
	two:face(one.root.Position)
	one:say(item and lead(item) or line[1])
	task.delay(item and 3.8 or 2.8, function()
		if b.body == two and two:alive() and not two.held and not two.leaving then
			two:say(item and pick(Lives.Agree) or line[2])
		end
	end)
	return true
end

-- Talking to them (Server.Street asks) ---------------------------------------------------------------
function Residents.title(life, player)
	return memory(life, player).M and life.name or "Somebody from around here"
end

function Residents.greet(life, player)
	local m = memory(life, player)
	if m.F > 55 then
		return pick(life.voice.scared)
	elseif m.L >= 10 then
		return fill(pick(life.voice.friend), player.DisplayName)
	end
	return pick(life.voice.what)
end

-- "How you doing?" They warm up to you a little each day.
function Residents.hey(life, player)
	local today = workspace:GetAttribute("Day")
	if life.quiet["day" .. player.UserId] ~= today then
		life.quiet["day" .. player.UserId] = today
		Residents.feel(life, player, 3 + life.warm * 6, -4)
	end
	local m = memory(life, player)
	if not m.M and m.L > 4 and m.F < 40 then
		m.M = true
		return fill(pick(life.voice.intro), life.name)
	end
	local roll = rng:NextNumber()
	if roll < 0.35 then
		return pick(life.job.about)
	elseif roll < 0.6 then
		return pick(Lives.Weather[Weather.kind()] or Lives.NoNews)
	elseif roll < 0.82 and #life.friends > 0 then
		local friend = pick(life.friends)
		return fill(pick(Lives.Friend[friend.sex]), friend.name)
	end
	return life.rival and fill(pick(Lives.Rival), life.rival.name) or pick(life.job.about)
end

-- "What's been going on?"
function Residents.gossip(life, player)
	if memory(life, player).L < -20 then
		return "Ask somebody else."
	end
	for i = #news, 1, -1 do
		local item = news[i]
		if life.knows[item.id] then
			return item.by == player and "You asking me? You was there." or lead(item)
		end
	end
	return pick(Lives.NoNews)
end

-- Running it -------------------------------------------------------------------------------------------
local function closest(position) -- how far the nearest player is
	local near = math.huge
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and not player:GetAttribute("Inside") then
			near = math.min(near, (root.Position - position).Magnitude)
		end
	end
	return near
end

-- Shot. They live, but they're gone for a while, and their friends know who did it.
local function hospital(life)
	local killer = life.fell[1]
	life.fell, life.body = nil, nil
	life.away = os.clock() + rng:NextNumber(1, 2) * 24 * HOUR
	if killer and killer.Parent then
		Residents.feel(life, killer, -60, 70)
		for _, friend in life.friends do
			Residents.feel(friend, killer, -35, 20)
		end
	end
	setGoal(life, "gone")
	life.there, life.inside, life.pos = true, true, life.spot.pos
end

local function decide(life, body, dt)
	local want = plan(life)
	if want ~= life.want or life.spot.gone then
		if body and Weather.raining() and OUTSIDE[life.want] and rng:NextNumber() < 0.5 then
			body:say(pick(Lives.Rain))
		end
		setGoal(life, want)
	elseif life.there and life.spot.rest then
		life.spot.rest -= dt
		if life.spot.rest <= 0 then
			setGoal(life, Weather.raining() and "home" or want == "errand" and "walk" or want)
			life.want = want -- done shopping: they wander until the next thing
		end
	end
end

local function drift(life, dt) -- just a dot, moving along the sidewalk
	life.fresh -= 1
	local left = life.pace * dt
	while left > 0 and life.route[life.step] do
		local way = life.route[life.step] - life.pos
		if way.Magnitude <= left then
			left -= way.Magnitude
			life.pos = life.route[life.step]
			life.step += 1
		else
			life.pos += way.Unit * left
			left = 0
		end
	end
	if not life.route[life.step] then
		life.there, life.inside = true, life.spot.indoors == true
	end
end

local function tick(life, dt)
	local body = life.body
	if life.fell then
		hospital(life)
		return
	elseif body and not body.model.Parent then -- ran for it
		life.body, body = nil, nil
		life.shaken = os.clock() + HOUR * rng:NextNumber(2, 4)
	end
	if body then
		life.pos = body:feet()
		if body.leaving then
			return
		elseif closest(life.pos) > Config.PeopleFar and not body.held then
			life.body = nil
			body:remove()
			return
		end
	end
	if not (body and body.held) then
		decide(life, body, dt)
	end
	if body then
		react(life, body)
	elseif not life.there then
		drift(life, dt)
	end
	chat(life)
	if #life.friends > 0 and rng:NextNumber() < dt / 75 then -- and they text each other
		tell(life, pick(life.friends))
	end
end

-- Who gets a body: the closest ones, up to the limit. Never in the middle of a wall.
local function cast()
	local list = {}
	for _, life in all do
		if not life.body and not life.inside and life.template then
			local _, off = nearest(life.pos)
			local clear = life.there or life.fresh > 0 or off < 3 or life.step > 1 and life.step < #life.route
			local near = clear and closest(life.pos) or math.huge
			if near < Config.PeopleNear then
				table.insert(list, { near, life })
			end
		end
	end
	table.sort(list, function(a, b)
		return a[1] < b[1]
	end)
	for i = 1, math.min(#list, Config.PeopleBodies - bodies, 2) do
		embody(list[i][2])
	end
end

-- For the things that happen on the street (Server.Happenings) ----------------------------------------
Residents.happened = happened

local function around(position, range)
	local list = {}
	for _, life in all do
		local body = life.body
		if not life.inside and life.want ~= "gone" and not (body and (body.held or body.leaving)) and os.clock() > life.shaken and ((life.pos - position) * FLAT).Magnitude < range then
			table.insert(list, life)
		end
	end
	table.sort(list, function(a, b)
		return (a.pos - position).Magnitude < (b.pos - position).Magnitude
	end)
	return list
end

-- The curious ones come and stand around it.
function Residents.gather(position, range, ring, seconds)
	local came = 0
	for _, life in around(position, range) do
		if came < 7 and life.want ~= "boxes" and life.want ~= "guard" and rng:NextNumber() < life.nosy + 0.25 then
			came += 1
			local a = math.atan2(life.pos.Z - position.Z, life.pos.X - position.X) + rng:NextNumber(-0.5, 0.5)
			local at = ground(position + V3(math.cos(a), 0, math.sin(a)) * (ring + rng:NextNumber(0, 3)))
			life.called = { till = os.clock() + seconds * rng:NextNumber(0.8, 1.15), spot = { what = "look", pos = at, middle = position } }
		end
	end
	return came
end

-- Somebody close by says something about it.
function Residents.remark(position, range, lines, count)
	for _, life in around(position, range) do
		if life.body and (count or 1) > 0 and once(life, "remark", 8) then
			count = (count or 1) - 1
			life.body:say(pick(lines))
		end
	end
end

-- Two people close to each other who could get into it. Ones who can't stand each other first.
function Residents.beef(position, range)
	local best, how
	for _, a in around(position, range) do
		for _, b in around(a.pos, 32) do
			if a ~= b and a.body and b.body and a.sex == "him" and b.sex == "him" and not a.body.sitting and not b.body.sitting and not table.find(a.friends, b) then
				local score = a.bold + b.bold + ((a.rival == b or b.rival == a) and 5 or 0)
				if score > 0.9 and (not how or score > how) then
					best, how = { a, b }, score
				end
			end
		end
	end
	return best and best[1], best and best[2]
end

-- It's over: the loser goes home, and neither of them forgets.
function Residents.settled(winner, loser)
	winner.rival, loser.rival = loser, winner
	loser.shaken = os.clock() + HOUR * 3
end

-- A place to stand in line, for as long as it's there.
function Residents.addSpot(what, position, look)
	spot(what, position, look)
	return spots[what][#spots[what]]
end

function Residents.dropSpot(s)
	s.gone = true
	local i = table.find(spots[s.what], s)
	if i then
		table.remove(spots[s.what], i)
	end
end

function Residents.seats()
	return spots.bench
end

-- For the admin panel and tests.
function Residents.list()
	return all
end

-- Whoever works the window of the taco truck.
local function cook(truck)
	local cf = truck:GetPivot() * CFrame.new(1, -3.5, 4.6)
	local person = People.make(cf.Position, 7741, "her")
	person.brave, person.safe = true, true -- behind a ton of steel
	person.root.Anchored = true
	person.root.CFrame = CFrame.lookAlong(person.root.Position, -cf.LookVector)
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness = Color3.fromRGB(255, 214, 150), 9, 0.9
	lamp.Parent = person.model.Head
	local window = Instance.new("Part")
	window.Name, window.Size, window.Transparency = "Window", Vector3.one, 1
	window.Anchored, window.CanCollide, window.CanQuery, window.CanTouch = true, false, false, false
	window.CFrame = truck:GetPivot() * CFrame.new(1.2, -2.2, 8.6)
	window.Parent = truck
	Stores.shelf(window, "TacoTruck")
end

function Residents.init()
	findSpots()
	linkUp()
	rollEverybody()
	for _, life in all do -- the day is already going when you get here
		setGoal(life, plan(life))
		life.pos, life.there, life.inside = life.spot.pos, true, life.spot.indoors == true
	end
	People.onDanger(function(position, range)
		if range >= Config.GunshotRange then
			local hood = Hoods.at(position)
			happened("shots" .. hood, "somebody was shooting on " .. hood .. ".", position, nil, 130)
		end
	end)
	People.onKill(function(player, position, person)
		local life = person.life
		happened("drop" .. (life and life.id or "") .. player.UserId, ("%s got shot on %s. Whoever did it had on: %s."):format(life and life.name or "somebody", Hoods.at(position), Looks.describe(player):lower()), position, player, 75)
	end)
	task.spawn(function()
		for _, life in all do
			local ok, model = pcall(Looks.npc, nil, life.seed, false, life.looks)
			if ok then
				life.template = model
			else
				warn("Could not make " .. life.name .. ": " .. tostring(model))
			end
			task.wait(0.25)
		end
	end)
	for _, thing in workspace.City:GetDescendants() do
		if thing:IsA("Model") and thing.Name == "TacoTruck" then
			task.spawn(cook, thing)
		end
	end
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.5)
			local now = os.clock()
			for _, life in all do
				local ok, err = pcall(tick, life, now - last)
				if not ok then
					warn("Resident " .. life.name .. ": " .. tostring(err))
				end
			end
			last = now
			cast()
		end
	end)
end

return Residents
