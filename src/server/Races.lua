--[[
	Races: night meetups, takeovers and street races (DESIGN.md 13b, part 1; data in Shared.Street).
	At night, every few minutes, a street somewhere at the edge of the city gets taken over: a
	crowd, a car doing donuts in the crossing, and Chuy running it. Chuy texts people who have a
	car. Talk to him at the wheel to race the next sprint against two cars from the meet: first
	three get paid from Chuy and get talked about. No bets. He also buys Redline cans, because
	racers want it in their tanks. Racing is a crime, and most nights the cops show up: whoever's
	still there when they do gets their plates taken.
	The other racers and the donuts are moved on each device (Client.Races) from the attributes
	the server sets, so the server knows when they finish without moving them.
]]

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Street = require(ReplicatedStorage.Shared.Street)
local Cars = require(script.Parent.Cars)
local Crowd = require(script.Parent.Crowd)
local Data = require(script.Parent.Data)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Reputation = require(script.Parent.Reputation)
local Use = require(script.Parent.Use)
local Wanted = require(script.Parent.Wanted)

local Races = {}

local V, FLAT = Vector3.new, Vector3.new(1, 0, 1)
local rng = Random.new()
local L = Street.Lines
local meet -- the one going on: { def, path, length, center, ends, copsAt, people, chuy, props, race, sold }
local nextMeet = os.clock() + rng:NextNumber(40, 90)

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function night()
	local t = Lighting.ClockTime
	return t >= Street.Night[1] or t < Street.Night[2]
end

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function folder()
	local f = workspace:FindFirstChild("Meet")
	if not f then
		f = Instance.new("Folder")
		f.Name = "Meet"
		f.Parent = workspace
	end
	return f
end

-- A car from the meet: scenery the devices move (Client.Races). Never a real car.
local GLOW = { Color3.fromRGB(150, 40, 190), Color3.fromRGB(190, 34, 30), Color3.fromRGB(40, 90, 200), Color3.fromRGB(40, 150, 90) }
local function showCar(cf, tint, lit)
	local assets = ServerStorage:FindFirstChild("CityAssets")
	local body = assets and assets:FindFirstChild(pick({ "Car1", "Car3", "Car7", "Car8", "Beater2", "Beater4" }))
	if not body then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "MeetCar"
	local p = body:Clone()
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	local paint = p:FindFirstChildOfClass("SurfaceAppearance")
	if paint and tint then
		paint.Color = tint
	end
	p.CFrame = cf * CFrame.new(0, p.Size.Y / 2, 0)
	p.Parent = m
	m.PrimaryPart = p
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- so every device can move it
	local smoke = Instance.new("ParticleEmitter") -- tire smoke, turned on by the device when it's moving
	smoke.Name = "Smoke"
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(214, 210, 204))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 9) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(1.8, 3)
	smoke.Speed = NumberRange.new(2, 5)
	smoke.SpreadAngle = Vector2.new(40, 40)
	smoke.Rate = 0
	local back = Instance.new("Attachment")
	back.Position = V(0, -p.Size.Y / 2 + 0.4, p.Size.Z / 2 - 1.5)
	back.Parent = p
	smoke.Parent = back
	if lit then -- headlights, and a light under it
		for _, s in { -1, 1 } do
			local lamp = Instance.new("Attachment")
			lamp.Position = V(s * p.Size.X * 0.34, -p.Size.Y * 0.08, -p.Size.Z / 2)
			lamp.Parent = p
			local beam = Instance.new("SpotLight")
			beam.Face, beam.Angle, beam.Range, beam.Brightness, beam.Color = Enum.NormalId.Front, 62, 34, 1.6, Color3.fromRGB(255, 226, 180)
			beam.Parent = lamp
		end
		local under = Instance.new("Attachment")
		under.Position = V(0, -p.Size.Y / 2 + 0.3, 0)
		under.Parent = p
		local glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness = pick(GLOW), 10, 1.8
		glow.Parent = under
	end
	m.Parent = folder()
	return m
end

-- The meet ---------------------------------------------------------------------------------------------
local function invite(def)
	for _, player in Players:GetPlayers() do
		if Phone.offer(player, "Chuy", pick(L.Invite):format(def.Where)) then -- only people who've been to one
			Remotes.Waypoint:FireClient(player, meet and meet.center or nil, "Meet", 240)
		end
	end
end

local talk -- (player): further down

local function start(def)
	local path, length = Street.path(def.Route)
	local center = V(def.Route[1][1], 0.6, def.Route[1][2])
	local first = (V(def.Route[2][1], 0, def.Route[2][2]) - center * FLAT).Unit
	meet = {
		def = def, path = path, length = length, center = center, first = first,
		ends = os.clock() + Street.Last, copsAt = rng:NextNumber() < Street.CopOdds and os.clock() + rng:NextNumber(Street.Cops[1], Street.Cops[2]) or nil,
		props = {}, sold = {}, placed = {}, result = {}, id = HttpService:GenerateGUID(false),
	}
	require(script.Parent.Radio).news("Word is there's a takeover going on out at " .. def.Where .. ". You didn't hear it from me.")
	-- where they run to when it's over: back up the streets around the crossing
	local away = {}
	for _, way in { first, -first, first:Cross(V(0, 1, 0)), -first:Cross(V(0, 1, 0)) } do
		table.insert(away, center + way * 150)
	end
	meet.away = away
	-- the car doing donuts in the middle, and two more parked by it, one with the radio up (Client.Races)
	local donut = showCar(CFrame.new(center) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), pick(Street.Tints), true)
	if donut then
		donut:SetAttribute("Angle", rng:NextNumber(0, 6))
		meet.donut, meet.showAt = donut, os.clock() + 2
		donut:SetAttribute("Donut", center)
		donut:SetAttribute("Radius", 9)
		CollectionService:AddTag(donut, "MeetCar")
		table.insert(meet.props, donut)
	end
	local side = first:Cross(V(0, 1, 0))
	for _, s in { -1, 1 } do
		local spot = center - first * 30 + side * s * 9
		local parked = showCar(CFrame.lookAt(spot, spot + first), pick(Street.Tints), true)
		if parked then
			if s == 1 then
				parked:SetAttribute("Radio", rng:NextNumber() < 0.8 and 1 or 2)
				parked:SetAttribute("Running", true)
				CollectionService:AddTag(parked, "Speaker") -- (Client.Radio)
			end
			CollectionService:AddTag(parked, "MeetCar")
			table.insert(meet.props, parked)
		end
	end
	-- Memo, by the line (contact key "Chuy"; not Chuy with the gear, Server.Supplier)
	local spot = center + first * (Street.LINE - 8) + side * 14
	local chuy = People.make(spot, 4417, "him")
	chuy.brave, chuy.corners = true, away
	chuy:face(center + first * Street.LINE)
	local prompt = Use.first(Use.prompt(chuy.root, "Talk", "Memo"))
	prompt.MaxActivationDistance = 9
	Use.on(prompt, chuy.root, function(player)
		talk(player)
	end)
	meet.chuy = chuy
	invite(def)
end

local function stop(cops)
	local m = meet
	if not m then
		return
	end
	meet = nil
	nextMeet = os.clock() + rng:NextNumber(Street.Gap[1], Street.Gap[2])
	if cops then
		require(script.Parent.Radio).news("Cops broke up the street meet out at " .. m.def.Where .. ". Everybody scattered.")
		Remotes.WorldSound:FireAllClients("Siren", m.center + m.first * 120)
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			if root and ((root.Position - m.center) * FLAT).Magnitude < 160 then
				Remotes.notify(player, L.Cops)
				Wanted.add(player, "Takeover") -- they took plates
			end
		end
		if m.chuy and m.chuy:alive() then
			m.chuy:say(L.Cops)
		end
	end
	Crowd.close(m, cops)
	if m.chuy and m.chuy:alive() then
		if cops then
			m.chuy:flee(m.center)
		else
			m.chuy:leave()
		end
	end
	if m.race then
		for player in m.race.entrants do
			Remotes.Waypoint:FireClient(player, nil, "Race")
		end
	end
	-- the cars drive off up the street, one after the other (Client.Races)
	local after = cops and 0.6 or 5
	for _, prop in m.props do
		if prop.Parent and not prop:GetAttribute("Race") then
			prop:SetAttribute("Way", m.first)
			prop:SetAttribute("Leave", workspace:GetServerTimeNow() + after)
			after += cops and 0.7 or 2.5
		end
	end
	task.delay(after + 7, function()
		for _, prop in m.props do
			prop:Destroy()
		end
	end)
end

-- The race ---------------------------------------------------------------------------------------------
local function atWheel(player)
	local car = Cars.last(player)
	return car and not car.gone and car.seats[1].who == player and car or nil
end

-- Talking doesn't work from the driver's seat, so a car parked close by is enough to get in the race.
local function brought(player)
	local car = Cars.last(player)
	return car and not car.gone and meet and ((car.root.Position - meet.center) * FLAT).Magnitude < 170 and car or nil
end

local function goal(race, player) -- the next corner they have to make, or the finish
	local i = race.next[player]
	local p = meet.def.Route[i]
	return p and V(p[1], 0.6, p[2])
end

local function settle(race, player, time) -- where they placed, against the meet's cars and everybody who finished before
	local place = 1
	for _, ghost in race.ghosts do
		if ghost.time < time then
			place += 1
		end
	end
	for _, t in race.times do
		if t < time then
			place += 1
		end
	end
	table.insert(race.times, time)
	meet.placed[player], meet.result[player] = place, place -- they hear about it back at the crossing (Server.Crowd)
	Remotes.Waypoint:FireClient(player, nil, "Race")
	local secs = ("%.1f"):format(time)
	if place <= #Street.Prize then
		local cash = Street.Prize[place]
		Inventory.addCash(player, cash, "Race prize", "crime")
		Reputation.add(player, Street.Rep[place])
		Phone.text(player, "Chuy", (place == 1 and pick(L.Win) or L.Place[place - 1]) .. (" %s seconds. $%d."):format(secs, cash))
	else
		Phone.text(player, "Chuy", pick(L.Lost) .. (" %s seconds."):format(secs))
	end
end

local function go(race)
	local m = meet
	race.started = os.clock()
	race.ghosts = {}
	local side = m.first:Cross(V(0, 1, 0))
	-- who's actually on the line, at the wheel
	local line = m.path[1]
	for player in table.clone(race.entrants) do
		local car = atWheel(player)
		if not car or ((car.root.Position - line) * FLAT).Magnitude > Street.Line then
			race.entrants[player] = nil
			Remotes.notify(player, "You weren't on the line.")
		else
			Protection.crime(player, "street racing", "StreetRace")
			race.next[player] = 2
			Remotes.Waypoint:FireClient(player, goal(race, player), "Race", nil, true)
		end
	end
	if next(race.entrants) == nil then
		m.race = nil
		return
	end
	for i = 1, Street.Racers do
		local pace = rng:NextNumber(Street.Pace[1], Street.Pace[2])
		local offset = (i == 1 and -1 or 1) * 6
		local car = showCar(Street.at(m.path, 0, offset), pick(Street.Tints))
		if car then
			car:SetAttribute("Race", m.id)
			car:SetAttribute("Start", workspace:GetServerTimeNow())
			car:SetAttribute("Pace", pace)
			car:SetAttribute("Side", offset)
			CollectionService:AddTag(car, "MeetCar")
			table.insert(m.props, car)
		end
		table.insert(race.ghosts, { time = m.length / pace + 1.5, car = car }) -- (+1.5: getting up to speed, as Client.Races draws it)
	end
	m.chuy:say("Go!")
	Crowd.roar(m, "Cheer", Street.People.Start, 0.8, m.center + m.first * Street.LINE)
end

local function line(player)
	local m = meet
	if not m or not brought(player) then
		return
	end
	if m.race and m.race.started then
		m.chuy:say(L.Busy)
		return
	end
	local race = m.race
	if not race then
		race = { entrants = {}, next = {}, times = {}, at = os.clock() + Street.Lineup }
		m.race = race
		Crowd.toLine(m)
	end
	race.entrants[player] = true
	local left = math.max(1, math.floor(race.at - os.clock()))
	m.chuy:say(pick(L.Lined):format(left))
	Remotes.Waypoint:FireClient(player, m.path[1], "Race", left + 2, true)
end
Races.line = line -- for testing from Studio

local function sell(player)
	local m = meet
	local data = Data.get(player)
	if not m or not data then
		return
	end
	local room = Street.Buys.Most - (m.sold[player] or 0)
	if room <= 0 then
		m.chuy:say(L.Full)
		return
	end
	local have = Goods.count(data.Goods, "Can")
	if have < 1 then
		m.chuy:say(L.NoCans)
		return
	end
	local n = math.min(have, room)
	local taken, octane = Inventory.takeGoods(player, "Can", n)
	if taken < 1 then
		return
	end
	local each = Config.Port.Street * (1 + math.max(0, (octane or 90) - 90) * Config.OctaneBonus) * Street.Buys.Bonus
	local pay = math.floor(each * taken / 5 + 0.5) * 5
	m.sold[player] = (m.sold[player] or 0) + taken
	m.chuy:say(L.Cans:format(taken, pay))
	Inventory.addCash(player, pay, ("Sold %d %s to racers"):format(taken, taken == 1 and "can" or "cans"), "crime")
end

function talk(player)
	local m = meet
	if not m or not m.chuy:alive() then
		return
	end
	if player:GetAttribute("OnDuty") then
		m.chuy:say("We're just hanging out, officer.")
		return
	end
	local function open(text, asked)
		local choices = {}
		if brought(player) then
			table.insert(choices, { "race", "I'm in." })
		end
		table.insert(choices, { "cans", "Racers need Redline?" })
		if not asked then
			table.insert(choices, { "what", "What is this?" })
		end
		table.insert(choices, { "leave", "Just watching." })
		Dialog.open(player, m.chuy.root, "Memo", text, choices, function(index)
			if meet ~= m then
				return
			elseif index == "race" then
				line(player)
			elseif index == "cans" then
				sell(player)
			elseif index == "what" then
				open(L.What, true)
			end
		end)
	end
	Phone.add(player, "Chuy")
	open(brought(player) and pick(L.Hello) or L.NoCar)
end

-- Keeping up with it -----------------------------------------------------------------------------------
local function tick()
	local now = os.clock()
	if not meet then
		if now > nextMeet and night() then
			start(Street.Meets[rng:NextInteger(1, #Street.Meets)])
		end
		return
	end
	local m = meet
	if m.copsAt and now > m.copsAt then
		stop(true)
		return
	elseif now > m.ends then
		stop(false)
		return
	end
	Crowd.tick(m)
	-- the car in the middle: a run of donuts, then it rests and people talk
	if m.donut and m.donut.Parent and now > m.showAt then
		if m.spinning then
			m.donut:SetAttribute("Angle", (m.donut:GetAttribute("Angle") or 0) + Street.spun(m.spinning, m.spinning))
			m.donut:SetAttribute("Spin", nil)
			m.spinning = nil
			m.showAt = now + rng:NextNumber(Street.Show.Off[1], Street.Show.Off[2])
			Crowd.roar(m, "Clap", Street.People.Next, 0.5)
		else
			m.spinning = rng:NextNumber(Street.Show.On[1], Street.Show.On[2])
			m.showAt = now + m.spinning
			m.donut:SetAttribute("SpinFor", m.spinning)
			m.donut:SetAttribute("Spin", workspace:GetServerTimeNow())
			Crowd.roar(m, "Cheer", Street.People.Says.Cheer, 0.6, m.center)
		end
	end
	local race = m.race
	if not race then
		return
	end
	if not race.started then
		if now >= race.at then
			go(race)
		end
		return
	end
	local over = now - race.started > Street.Limit
	for player in race.entrants do
		local i = race.next[player]
		local target = i and goal(race, player)
		local root = rootOf(player)
		if not player.Parent or not target then
			race.entrants[player] = nil
		elseif over then
			race.entrants[player] = nil
			Remotes.Waypoint:FireClient(player, nil, "Race")
			Phone.text(player, "Chuy", "You didn't even finish.")
		elseif root and ((root.Position - target) * FLAT).Magnitude < Street.Gate then
			if i >= #m.def.Route then
				race.entrants[player] = nil
				settle(race, player, now - race.started)
			else
				race.next[player] = i + 1
				Remotes.Waypoint:FireClient(player, goal(race, player), "Race", nil, true)
			end
		end
	end
	if next(race.entrants) == nil then
		local last = 0
		for _, ghost in race.ghosts do
			last = math.max(last, ghost.time)
		end
		if now - race.started > last + 3 or over then
			for _, ghost in race.ghosts do
				if ghost.car then
					ghost.car:Destroy()
				end
			end
			m.race = nil
		end
	end
end

function Races.force(name) -- for testing from Studio: a meet now, wherever
	if meet then
		stop(false)
	end
	start(Street.meet(name) or Street.Meets[1])
	return meet.center
end
function Races.cops() -- for testing
	stop(true)
end
function Races.state() -- for testing
	return meet and { name = meet.def.Name, racing = meet.race ~= nil, started = meet.race and meet.race.started ~= nil } or nil
end

function Races.cleanup(player)
	if meet then
		meet.placed[player], meet.result[player] = nil, nil
		if meet.seen then
			meet.seen[player] = nil
		end
		if meet.race then
			meet.race.entrants[player] = nil
		end
	end
end

function Races.init()
	Phone.onAsk("Chuy", function(player)
		if meet then
			Phone.text(player, "Chuy", "Pull up. " .. meet.def.Where .. ".")
			Remotes.Waypoint:FireClient(player, meet.center, "Meet", 240)
		else
			Phone.text(player, "Chuy", L.Nothing)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, problem = pcall(tick)
			if not ok then
				warn("Races: " .. tostring(problem))
			end
		end
	end)
end

return Races
