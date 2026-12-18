--[[
	Happenings: things that go down on the street whether you're part of them or
	not. Each one is an entry in KINDS: how likely it is, what hours it can happen,
	and a function that runs it from start to finish. To add one, add an entry.
	In a Studio test, set the workspace attribute ForceEvent to its name to see it now.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Cars = require(script.Parent.Cars)
local Lives = require(script.Parent.Lives)
local People = require(script.Parent.People)
local Remotes = require(script.Parent.Remotes)
local Residents = require(script.Parent.Residents)
local Stores = require(script.Parent.Stores)
local Weather = require(script.Parent.Weather)

local Happenings = {}

local V3 = Vector3.new
local FLAT = V3(1, 0, 1)
local HOUR = Config.DayLengthMinutes * 60 / 24
local rng = Random.new()

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

-- Where the players are, not counting anybody inside a home.
local function eyes()
	local list = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and not player:GetAttribute("Inside") then
			table.insert(list, root.Position)
		end
	end
	return list
end

local function closest(position)
	local near = math.huge
	for _, at in eyes() do
		near = math.min(near, ((at - position) * FLAT).Magnitude)
	end
	return near
end

-- A fight --------------------------------------------------------------------------------
local PUNCH = Instance.new("Animation")
PUNCH.AnimationId = "rbxassetid://522635514"

local function fight()
	local watching = eyes()
	if #watching == 0 then
		return false
	end
	local one, two = Residents.beef(pick(watching), 110)
	if not one then
		return false
	end
	local a, b = one.body, two.body
	local function still()
		return one.body == a and two.body == b and a:alive() and b:alive() and not a.leaving and not b.leaving
	end
	a:hold(true)
	b:hold(true)
	a.model:SetAttribute("Act", nil)
	b.model:SetAttribute("Act", nil)
	a:say(pick(Lives.Fight.start))
	b:face(a.root.Position)
	local middle = b.root.Position
	a:go(middle + (a.root.Position - middle).Unit * 3, 9)
	if still() then
		a:face(middle)
		b:say(pick(Lives.Fight.back))
		Residents.gather(middle, 60, 7, 24)
		task.wait(2.2)
	end
	local rounds = rng:NextInteger(4, 7)
	local up = { a, b }
	for i = 1, rounds do
		if not still() then
			break
		end
		local from, to = up[i % 2 + 1], up[(i + 1) % 2 + 1]
		if (from.root.Position - to.root.Position).Magnitude > 4.2 then
			from:go(to.root.Position + (from.root.Position - to.root.Position).Unit * 2.8, 10)
		end
		if not still() then
			break
		end
		from:face(to.root.Position)
		to:face(from.root.Position)
		local track = from.humanoid:FindFirstChildOfClass("Animator"):LoadAnimation(PUNCH)
		track.Priority = Enum.AnimationPriority.Action
		track:Play(0.05, 1, rng:NextNumber(1.2, 1.5))
		task.wait(0.22)
		if i == rounds then
			Remotes.WorldSound:FireAllClients("Hit", to.root.Position)
			to:knock(5)
			up = { from, to }
		elseif rng:NextNumber() < 0.75 then -- some of them miss
			Remotes.WorldSound:FireAllClients("Hit", to.root.Position)
			to.root:ApplyImpulse((to.root.Position - from.root.Position).Unit * FLAT * 13 * to.root.AssemblyMass)
		end
		Residents.remark(middle, 24, Lives.Fight.crowd, 1)
		task.wait(rng:NextNumber(0.6, 1.4))
	end
	if still() then
		local winner, loser = up[1].life, up[2].life
		up[1]:say(pick(Lives.Fight.over))
		Residents.happened("fight", one.name .. " and " .. two.name .. " got into it on " .. Hoods.at(middle) .. ". " .. winner.name .. " dropped him.", middle, nil, 70)
		Residents.settled(winner, loser)
		task.wait(5.5)
	end
	for _, body in { a, b } do
		if body:alive() then
			body:hold(false)
		end
	end
	return true
end

-- A car on fire ----------------------------------------------------------------------------
local SMOKE, FIRE = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/fire_main.dds"
local burnt = {} -- [car] = { its paint, when }

local function emitter(parent, texture, props)
	local made = Instance.new("ParticleEmitter")
	made.Texture, made.Rotation, made.RotSpeed = texture, NumberRange.new(0, 360), NumberRange.new(-30, 30)
	for key, value in props do
		made[key] = value
	end
	made.Parent = parent
	return made
end

local function fade(most)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, most), NumberSequenceKeypoint.new(1, 1) })
end

local function carFire()
	local cars = {}
	for _, it in Cars.all do -- parked, and nobody you know
		if not it.owner and not it.holder and not it.strip and not it.traffic and not Cars.busy(it) and it.root.Anchored then
			local away = closest(it.root.Position)
			if away > 35 and away < 130 then
				table.insert(cars, it)
			end
		end
	end
	local it = #cars > 0 and pick(cars)
	local car = it and it.model
	local body = car and car:FindFirstChild("Body")
	local paint = body and body:FindFirstChildOfClass("SurfaceAppearance")
	if not paint then
		return false
	end
	it.strip = true -- nobody's driving this one anywhere
	require(script.Parent.Radio).news("There's a car on fire over in " .. tostring(Hoods.at(it.root.Position) or "the Flats") .. ". Fire department's taking their time, as usual.")
	car:SetAttribute("Strip", true)
	burnt[car] = { paint, paint.Color, os.clock(), it }
	local size, middle = body.Size, body.Position
	local hood = Instance.new("Part") -- what burns: the engine first, then all of it
	hood.Name, hood.Transparency, hood.Anchored = "Fire", 1, true
	hood.CanCollide, hood.CanQuery, hood.CanTouch = false, false, false
	hood.Size = V3(size.X * 0.6, 0.5, size.Z * 0.24)
	hood.CFrame = body.CFrame * CFrame.new(0, size.Y * 0.12, size.Z * -0.32)
	hood.Parent = car
	local smoke = emitter(hood, SMOKE, {
		Color = ColorSequence.new(Color3.fromRGB(96, 94, 92)), Size = NumberSequence.new(1.5, 8), Transparency = fade(0.72), Rate = 12,
		Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(4, 7), SpreadAngle = Vector2.new(10, 10), WindAffectsDrag = true, Drag = 0.4,
	})
	task.wait(rng:NextNumber(9, 14))

	smoke.Color = ColorSequence.new(Color3.fromRGB(26, 25, 25))
	smoke.Rate, smoke.Transparency, smoke.Size, smoke.Lifetime = 22, fade(0.55), NumberSequence.new(3, 10), NumberRange.new(5, 8)
	local flames = emitter(hood, FIRE, {
		Color = ColorSequence.new(Color3.fromRGB(255, 196, 110), Color3.fromRGB(214, 72, 24)), LightEmission = 0.75, LightInfluence = 0, Brightness = 4,
		Size = NumberSequence.new(4.2, 0.8), Transparency = fade(0.05), Rate = 90, Lifetime = NumberRange.new(0.6, 1.4), Speed = NumberRange.new(5, 10), SpreadAngle = Vector2.new(9, 9),
	})
	local embers = emitter(hood, "rbxasset://textures/particles/sparkles_main.dds", {
		Color = ColorSequence.new(Color3.fromRGB(255, 150, 60)), LightEmission = 1, LightInfluence = 0, Brightness = 4, Size = NumberSequence.new(0.14, 0),
		Rate = 14, Lifetime = NumberRange.new(1.5, 3.5), Speed = NumberRange.new(6, 14), SpreadAngle = Vector2.new(24, 24), WindAffectsDrag = true, Drag = 0.8,
	})
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness, glow.Shadows = Color3.fromRGB(255, 142, 58), 34, 2.6, true
	glow.Parent = hood
	local sound, speaker, wire = Instance.new("AudioPlayer"), Instance.new("AudioEmitter"), Instance.new("Wire")
	sound.Asset, sound.Looping, sound.Volume = "rbxassetid://84505057446001", true, 1.4
	speaker:SetDistanceAttenuation({ [0] = 1, [12] = 0.8, [60] = 0.2, [130] = 0 })
	wire.SourceInstance, wire.TargetInstance = sound, speaker
	sound.Parent, speaker.Parent, wire.Parent = hood, hood, hood
	sound:Play()
	Residents.remark(middle, 60, Lives.Fire, 2)
	Residents.gather(middle, 110, 17, 60)
	local owner = pick(Residents.list())
	Residents.happened("fire", "somebody burned up " .. owner.name .. "'s car on " .. Hoods.at(middle) .. ".", middle, nil, 110)

	local long = rng:NextNumber(60, 85)
	local started = os.clock()
	while os.clock() - started < long do
		local at = math.min((os.clock() - started) / 25, 1) -- it spreads to the back
		hood.Size = V3(size.X * 0.6, 0.5, size.Z * (0.24 + at * 0.6))
		hood.CFrame = body.CFrame * CFrame.new(0, size.Y * (0.12 + at * 0.1), size.Z * -0.32 * (1 - at))
		paint.Color = burnt[car][2]:Lerp(Color3.fromRGB(30, 27, 25), at)
		glow.Brightness = rng:NextNumber(1.9, 3)
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and not player:GetAttribute("Inside") then
				local p = body.CFrame:PointToObjectSpace(root.Position)
				if math.abs(p.X) < size.X / 2 + 2 and math.abs(p.Z) < size.Z / 2 + 2 and math.abs(p.Y) < 7 then
					player.Character.Humanoid:TakeDamage(3)
				end
			end
		end
		if Weather.raining() then
			long -= 0.15 -- rain puts it out sooner
		end
		if rng:NextNumber() < 0.012 then
			Residents.remark(middle, 40, Lives.Fire, 1)
		end
		task.wait(0.15)
	end
	flames.Enabled, embers.Enabled, glow.Enabled = false, false, false
	sound:Stop()
	smoke.Rate, smoke.Transparency = 6, fade(0.7)
	task.wait(50)
	smoke.Enabled = false
	task.wait(9)
	hood:Destroy()
	return true
end

-- The power ----------------------------------------------------------------------------------
local function powerCut()
	local watching = eyes()
	if #watching == 0 then
		return false
	end
	local at = pick(watching)
	local hood = Hoods.at(at)
	workspace:SetAttribute("Blackout", hood) -- Client.CityLights turns everything off
	require(script.Parent.Radio).news("The lights just went out over in " .. tostring(hood or "the Flats") .. ". Check on your people.")
	Remotes.WorldSound:FireAllClients("PowerCut", at + V3(0, 25, 0))
	task.wait(1.5)
	Residents.remark(at, 70, Lives.Dark, 2)
	Residents.happened("dark", "the power went out on " .. hood .. ". Again.", at, nil, 90)
	task.wait(rng:NextNumber(3, 6) * HOUR)
	workspace:SetAttribute("Blackout", nil)
	return true
end

-- A fruit cart --------------------------------------------------------------------------------
local box = OverlapParams.new()
box.FilterType = Enum.RaycastFilterType.Exclude

-- Somewhere along a sidewalk with room for a cart. Its back is to the street.
local function pitch()
	box.FilterDescendantsInstances = { workspace:FindFirstChild("People") }
	for _ = 1, 60 do
		local middle = V3(rng:NextInteger(Hoods.WEST, 2), 0, rng:NextInteger(Hoods.NORTH, 1)) * Hoods.SIZE
		local side = CFrame.Angles(0, rng:NextInteger(0, 3) * math.pi / 2, 0)
		local cf = CFrame.new(middle) * side * CFrame.new(47.5, 0.6, rng:NextNumber(-36, 36)) * CFrame.Angles(0, math.pi, 0)
		local away = closest(cf.Position)
		if away > 35 and away < 120 and #workspace:GetPartBoundsInBox(cf * CFrame.new(0.5, 4, 0), V3(9, 6, 8), box) == 0 then
			return cf
		end
	end
	return nil
end

local function vendor()
	local cf = pitch()
	local asset = ServerStorage.CityAssets:FindFirstChild("FruitCart")
	if not cf or not asset or Weather.raining() then
		return false
	end
	local person = People.make(People.hiddenCorner(cf.Position, 50, 170), 7745, "him")
	local cart = asset:Clone()
	local tall = cart.Size.Y / 2
	cart.CanCollide, cart.CanTouch, cart.Massless, cart.Anchored = false, false, true, false
	local feet = person.model:GetAttribute("StandHeight") or 3
	local function push() -- hands on the handle, cart in front
		person.model:SetAttribute("Act", "Push")
		cart.Anchored, cart.CanCollide = false, false
		cart.CFrame = person.root.CFrame * CFrame.new(0, tall - feet, -5) * CFrame.Angles(0, math.pi, 0)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = person.root, cart, cart
		return weld
	end
	local weld = push()
	cart.Parent = person.model
	local made = person:go((cf * CFrame.new(-3.4, 0, 0)).Position, 5)
	if not made or not person:alive() then
		person:remove()
		return false
	end
	weld:Destroy()
	person.model:SetAttribute("Act", nil)
	cart.Anchored = true
	cart.Parent = workspace
	cart.CFrame = cf * CFrame.new(0, tall, 0)
	cart.CanCollide = true
	person.root.CFrame = cf * CFrame.new(-3.4, feet, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	local counter = Instance.new("Part")
	counter.Name, counter.Size, counter.Transparency = "Counter", Vector3.one, 1
	counter.Anchored, counter.CanCollide, counter.CanQuery, counter.CanTouch = true, false, false, false
	counter.CFrame = cf * CFrame.new(1.5, 3.4, 0)
	counter.Parent = cart
	Stores.shelf(counter, "FruitCart")
	local line = {}
	for i = 1, 3 do
		table.insert(line, Residents.addSpot("truck", (cf * CFrame.new(4 + (i % 2) * 0.4, 0, -4.4 + i * 2.2)).Position, -cf.RightVector))
	end
	Residents.gather(cf.Position, 70, 6, 30)

	local till = os.clock() + rng:NextNumber(5, 9) * HOUR
	while os.clock() < till and person:alive() and not person.leaving and not Weather.raining() do
		if rng:NextNumber() < 0.07 then
			person:say(pick(Lives.Vendor))
		end
		task.wait(1)
	end
	counter:Destroy()
	for _, s in line do
		Residents.dropSpot(s)
	end
	if person:alive() and not person.leaving then
		person:say("That's it for today.")
		task.wait(2)
		push()
		cart.Parent = person.model
		person:leave(5)
	else -- ran for it, or worse: the cart stays there a while
		task.delay(120, cart.Destroy, cart)
	end
	return true
end

-- All of them -----------------------------------------------------------------------------------
local KINDS = {
	Fight = { Odds = 4, Run = fight },
	Vendor = { Odds = 3, Hours = { 8, 17 }, Run = vendor },
	CarFire = { Odds = 1.2, Run = carFire },
	PowerCut = { Odds = 1.3, Hours = { 18, 28 }, Run = powerCut },
}
local going = {}
Happenings.log = {} -- { name, when, how it went }, for the admin panel and tests

function Happenings.add(name, kind) -- another module's happening: { Odds, Hours, Run } (Server.Events)
	KINDS[name] = kind
end

-- Runs one to the end. false = it couldn't happen right now.
local function run(name)
	if going[name] then
		return false
	end
	going[name] = true
	local entry = { name, os.clock(), "started" }
	table.insert(Happenings.log, entry)
	if #Happenings.log > 30 then
		table.remove(Happenings.log, 1)
	end
	local ok, result = pcall(KINDS[name].Run)
	if not ok then
		warn("Happening " .. name .. ": " .. tostring(result))
	end
	entry[3] = ok and result and "done" or "couldn't"
	going[name] = nil
	return ok and result
end

local function choose(tried)
	local hour, total, open = Lighting.ClockTime, 0, {}
	for name, kind in KINDS do
		local hours = kind.Hours
		if not going[name] and not tried[name] and (not hours or hour >= hours[1] and hour < hours[2] or hour + 24 < hours[2]) then
			total += kind.Odds
			table.insert(open, name)
		end
	end
	local at = rng:NextNumber(0, total)
	for _, name in open do
		at -= KINDS[name].Odds
		if at <= 0 then
			return name
		end
	end
	return nil
end

function Happenings.init()
	if RunService:IsStudio() then
		workspace:GetAttributeChangedSignal("ForceEvent"):Connect(function()
			local name = workspace:GetAttribute("ForceEvent")
			if KINDS[name] then
				run(name)
			end
		end)
	end
	task.spawn(function()
		while true do
			task.wait(rng:NextNumber(Config.EventEvery[1], Config.EventEvery[2]))
			if #eyes() > 0 then
				task.spawn(function()
					local tried = {}
					for _ = 1, 4 do -- nobody around to fight, no room for the cart: something else, then
						local name = choose(tried)
						if not name or run(name) then
							break
						end
						tried[name] = true
						task.wait(1)
					end
				end)
			end
			for car, was in burnt do -- the city tows it when nobody's looking
				if was[4].gone or os.clock() - was[3] > 24 * HOUR and closest(car:GetPivot().Position) > 120 then
					Cars.remove(was[4])
					burnt[car] = nil
				end
			end
		end
	end)
end

return Happenings
