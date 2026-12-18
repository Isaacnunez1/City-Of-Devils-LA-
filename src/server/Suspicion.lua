--[[
	Suspicion: how much the neighborhood has noticed about each home. Smell, noise,
	people in and out, shots close by. Filters and blankets help, and so does time.
	At each stage something happens you can see, and at 100 there's a warrant
	(Server.Raids). Numbers and lines are in Shared.Raid.
	Saved with the home: Sus = the score, Stage = the last warning they got,
	Proof = what player cops have on it, Cool = seconds until it can be raided again,
	Moss = seconds until the detective takes money again, Sealed = police tape.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Raid = require(ReplicatedStorage.Shared.Raid)
local Rooms = require(ReplicatedStorage.Shared.Rooms)
local Combat = require(script.Parent.Combat)
local Data = require(script.Parent.Data)
local Death = require(script.Parent.Death)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Machines = require(script.Parent.Machines)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Property = require(script.Parent.Property)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Use = require(script.Parent.Use)
local Wanted = require(script.Parent.Wanted)

local Suspicion = {}

local rng = Random.new()
local lately = {} -- [address .. what] = when it last counted
local watch -- the detective: { place, car, person }
local template

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

Suspicion.full = function() end -- (place) when there's enough for a warrant. Server.Raids fills this in

function Suspicion.of(place)
	return place.home and place.home.Sus or 0
end

local function stageOf(score)
	local stage = 0
	for i, at in Raid.Stages do
		if score >= at then
			stage = i
		end
	end
	return stage
end

-- What's running in there, and what's left of the smell and the noise.
local function read(place)
	local smell, noise, filters, foam = 0, 0, 0, 0
	for _, live in place.site.live do
		local kind = live.record.K
		filters += kind == "Filter" and 1 or 0
		foam += kind == "Foam" and 1 or 0
		if Machines.working(live) then
			smell += Raid.Smell[kind] or 0
			noise += Raid.Noise[kind] or 0
		end
	end
	return smell * Raid.Filter ^ math.min(filters, Raid.MostGear), noise * Raid.Foam ^ math.min(foam, Raid.MostGear)
end
Suspicion.read = read

function Suspicion.add(place, amount)
	local home = place.home
	if not home or home.Sealed then
		return
	end
	if amount > 0 then -- the neighbours in some districts notice more (Config.Districts: Cresta Heights)
		local rules = place.door and Config.Districts[place.door:GetAttribute("Out") or ""]
		amount *= rules and rules.Notice or 1
	end
	home.Sus = math.clamp((home.Sus or 0) + amount, 0, 100)
end

-- The same thing again a second later isn't news.
local function once(place, what, every)
	local key = place.address .. what
	if os.clock() - (lately[key] or -999) < every then
		return false
	end
	lately[key] = os.clock()
	return true
end

local function near(position, range, fn)
	for _, place in Property.all() do
		if place.owner and (place.door.Position - position).Magnitude < range then
			fn(place)
		end
	end
end

-- The car down the street --------------------------------------------------------------------
local LANE = 13.8 -- the middle of the parked cars, from the middle of the road
local ROADS = { -210, -70, 70, 210 }

-- A free piece of curb somewhere down the street from a door. Returns where the car stands.
function Suspicion.curb(position, least, most)
	local best, bestScore
	local overlap = OverlapParams.new()
	overlap.FilterDescendantsInstances = { workspace.People }
	for _, road in ROADS do
		for _, side in { -1, 1 } do
			for along = Hoods.REACH.West + 6, Hoods.REACH.East - 6, 6 do
				local clear = true
				for _, cross in ROADS do
					clear = clear and math.abs(along - cross) > 32
				end
				for _, upright in clear and { true, false } or {} do
					local spot = upright and Vector3.new(road + side * LANE, 0, along) or Vector3.new(along, 0, road + side * LANE)
					if upright and (along < Hoods.REACH.North or along > Hoods.REACH.South) then
						continue
					end
					local away = ((spot - position) * Vector3.new(1, 0, 1)).Magnitude
					if away > least and away < most then
						local cf = CFrame.new(spot) * CFrame.Angles(0, upright and 0 or math.pi / 2, 0)
						local score = away + rng:NextNumber(0, 8)
						if (not bestScore or score < bestScore) and #workspace:GetPartBoundsInBox(cf * CFrame.new(0, 3.6, 0), Vector3.new(7, 4, 15), overlap) == 0 then
							best, bestScore = cf, score
						end
					end
				end
			end
		end
	end
	return best
end

local function unwatch()
	if watch then
		local old = watch
		watch = nil
		if old.person:alive() then
			old.person:fade()
		end
		task.delay(0.6, old.car.Destroy, old.car)
	end
end
Suspicion.unwatch = unwatch

local function talkToHim(player, place, person)
	local who = Raid.Detective
	local home = place.home
	if place.owner ~= player or not home or player:GetAttribute("OnDuty") then
		person:say(pick(who.Stranger))
		return
	end
	local price = Rooms.Sizes[place.size].Rent * who.Price
	local function ask(line)
		Dialog.open(player, person.root, "Man in a leather jacket", line, {
			{ "why", "What are you doing on my street?" },
			{ "pay", "\"I bet $" .. price .. " makes this the wrong address.\"" },
			{ "leave", "Walk away" },
		}, function(key)
			if not person:alive() or place.owner ~= player or not place.home then
				return
			elseif key == "why" then
				ask(who.Why)
			elseif (home.Moss or 0) > 0 then
				person:say(who.Again_)
			elseif Inventory.cash(player) < price then
				Remotes.notify(player, "You don't have that on you.")
			elseif rng:NextNumber() < who.Yes then
				Inventory.takeCash(player, price, "Paid off " .. who.Name)
				home.Sus, home.Proof, home.Moss = math.min(home.Sus or 0, who.Down), nil, who.Again
				home.Stage = stageOf(home.Sus)
				person:say(who.Took)
				task.delay(3, unwatch)
			else
				person:say(who.Refused)
				Suspicion.add(place, who.No)
				Wanted.add(player, "Bribe", 1, Looks.masked(player))
			end
		end)
	end
	ask(pick(who.Owner))
end

local function stakeout(place)
	local cf = Suspicion.curb(place.door.Position, 26, 95)
	if not cf or not template then
		return
	end
	local car = ServerStorage.CityAssets.Beater4:Clone()
	car.Name = "QuietCar"
	car.CFrame = cf * CFrame.new(0, car.Size.Y / 2, 0)
	car.Anchored = true
	car.Parent = workspace.City
	-- he leans on the side by the sidewalk
	local road = math.huge
	for _, r in ROADS do
		local off = math.abs(cf.LookVector.X) < 0.5 and cf.X - r or cf.Z - r
		road = math.abs(off) < math.abs(road) and off or road
	end
	local out = math.abs(cf.LookVector.X) < 0.5 and Vector3.new(math.sign(road), 0, 0) or Vector3.new(0, 0, math.sign(road))
	local person = People.make(cf.Position + out * 5.4 + Vector3.yAxis * 0.6, template)
	person.brave, person.cop = true, Raid.Detective
	person.model:SetAttribute("Act", "Arms")
	person.root.CFrame = CFrame.lookAt(person.root.Position, Vector3.new(place.door.Position.X, person.root.Position.Y, place.door.Position.Z))
	person.onHit = function(player)
		Wanted.add(player, "Cop", 1, Looks.masked(player))
	end
	person.onFall = function(player)
		if player then
			Wanted.add(player, "CopDown", 1, Looks.masked(player))
		end
		Suspicion.add(place, 25)
	end
	watch = { place = place, car = car, person = person }
	local prompt = Use.prompt(person.root, "Talk", "")
	prompt.MaxActivationDistance = 7
	Use.on(prompt, person.root, function(player)
		person:face(player.Character.HumanoidRootPart.Position)
		talkToHim(player, place, person)
	end)
	return watch
end

-- ----------------------------------------------------------------------------------------------
local function tick(place, minutes)
	local home = place.home
	if home.Moss then
		home.Moss = home.Moss > 0 and home.Moss - minutes * 60 or nil
	end
	if home.Cool then
		home.Cool = home.Cool > 0 and home.Cool - minutes * 60 or nil
	end
	if home.Sealed or Protection.isProtected(place.owner) then
		return
	end
	local smell, noise = read(place)
	local busy = smell + noise > 0
	Suspicion.add(place, (smell + noise - (busy and Raid.Calm or Raid.Idle)) * minutes)
	local score = home.Sus
	local stage, was = stageOf(score), home.Stage or 0
	if stage > was then
		home.Stage = stage
		Phone.text(place.owner, "Landlord", Raid.Warn[stage])
		if stage == 1 and Phone.has(place.owner, "Supplier") then
			task.delay(25, Phone.text, place.owner, "Supplier", Raid.Chuy)
		end
	elseif stage < was and score < Raid.Stages[was] - 12 then
		home.Stage = was - 1
	end
	if score >= 100 then
		Suspicion.full(place)
	end
end

function Suspicion.init()
	-- what Lenny hears
	Suspicion.talk = function(player) -- about the one people talk about most
		local hottest
		for _, place in Property.placesOf(player) do
			if not hottest or Suspicion.of(place) > Suspicion.of(hottest) then
				hottest = place
			end
		end
		return hottest and (#Property.placesOf(player) > 1 and hottest.address .. ": " or "") .. Raid.Talk[stageOf(Suspicion.of(hottest)) + 1] or nil
	end
	Property.talk = Suspicion.talk
	Property.onEnter(function(player, place, kicked)
		if not place.owner or Machines.evidence(place.site) == 0 then
			return
		end
		if kicked then
			Suspicion.add(place, Raid.Kicked)
		elseif once(place, "visit" .. player.UserId, Raid.Visit.Every) then
			Suspicion.add(place, player == place.owner and Raid.Visit.Owner or Raid.Visit.Other)
		end
	end)
	Machines.check = function(player, live)
		local place
		for _, other in Property.placesOf(live.site.owner) do
			if other.site == live.site then
				place = other
			end
		end
		if not place then
			Remotes.notify(player, "It's not doing much out here.")
			return
		end
		local smell, noise = read(place)
		local left = live.record.K == "Filter" and smell or noise
		local words = live.record.K == "Filter" and { "The air's clean. Nobody can smell a thing.", "There's a little smell left. You'd have to know.", "You can still smell it from the hallway." }
			or { "Quiet. Nobody hears a thing.", "A little hum gets through.", "The whole building can hear this." }
		Remotes.notify(player, words[left < 0.3 and 1 or left < 1.2 and 2 or 3])
	end
	Combat.onFire(function(player)
		local inside = Property.inside(player)
		if inside then
			if once(inside, "shots", Raid.ShotsEvery) then
				Suspicion.add(inside, Raid.Shots)
			end
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and not player:GetAttribute("OnDuty") then
			near(root.Position, Raid.ShotsRange, function(place)
				if once(place, "shots", Raid.ShotsEvery) then
					Suspicion.add(place, Raid.Shots)
				end
			end)
		end
	end)
	local function killed(position)
		if position then
			near(position, Raid.KilledRange, function(place)
				Suspicion.add(place, Raid.Killed)
			end)
		end
	end
	Death.onDeath(function(_, position, killer)
		if killer then
			killed(position)
		end
	end)
	People.onKill(function(_, position)
		killed(position)
	end)
	Wanted.onAdd(function(player, kind)
		if kind == "Redline" or kind == "Corner" then -- known for it: every place they rent gets looked at
			for _, place in Property.placesOf(player) do
				Suspicion.add(place, Raid.Known)
			end
		end
	end)

	task.spawn(function()
		local ok, model = pcall(Looks.npc, "Detective", Raid.Detective.Seed, "him")
		template = ok and model or nil
		local last = os.clock()
		while true do
			task.wait(5)
			local minutes = math.min(os.clock() - last, 10) / 60
			last = os.clock()
			local hottest
			for _, place in Property.all() do
				if place.owner and Data.get(place.owner) and place.home then
					local good, err = pcall(tick, place, minutes)
					if not good then
						warn("Suspicion: " .. tostring(err))
					end
					if (place.home.Stage or 0) >= 2 and not place.home.Sealed and (not hottest or Suspicion.of(place) > Suspicion.of(hottest)) then
						hottest = place
					end
				end
			end
			if watch and (not watch.place.owner or watch.place.home.Sealed or (watch.place.home.Stage or 0) < 2) then
				unwatch()
			elseif not watch and hottest and once(hottest, "stakeout", 90) then
				stakeout(hottest)
			end
		end
	end)
end

return Suspicion
