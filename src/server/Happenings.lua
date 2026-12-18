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
local Inventory = require(script.Parent.Inventory)
local Law = require(ReplicatedStorage.Shared.Law)
local Looks = require(script.Parent.Looks)
local Motors = require(ReplicatedStorage.Shared.Motors)
local Protection = require(script.Parent.Protection)
local Wanted = require(script.Parent.Wanted)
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
-- the same fist moves as players (Server.Brawl, drawn by Client.Bodies)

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
	a.model:SetAttribute("Fists", true)
	b.model:SetAttribute("Fists", true)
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
		local heavy = i == rounds or rng:NextNumber() < 0.2
		from.model:SetAttribute("Punch", (heavy and "Heavy" or "Jab") .. ":" .. i)
		Remotes.WorldSound:FireAllClients("Whoosh", from.root.Position + Vector3.yAxis * 1.5)
		task.wait(heavy and 0.5 or 0.12)
		if i == rounds then
			Remotes.WorldSound:FireAllClients("PunchHard", to.root.Position + Vector3.yAxis * 1.4)
			to.model:SetAttribute("Fists", nil)
			to:knock(5)
			up = { from, to }
		elseif rng:NextNumber() < 0.75 then -- some of them miss
			Remotes.WorldSound:FireAllClients("Punch", to.root.Position + Vector3.yAxis * 1.4)
			to.model:SetAttribute("Flinch", (to.model:GetAttribute("Flinch") or 0) + 1)
			to.model:SetAttribute("FlinchWay", from.root.Position)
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
			body.model:SetAttribute("Fists", nil)
			body:hold(false)
		end
	end
	return true
end

-- A car on fire: somebody sets it -----------------------------------------------------------
-- Nothing burns by itself (owner, Dec 18). Somebody walks up with a gas can, pours it over the
-- car, lights it and runs: one of the street (CarFire, below) or a player (the GasCan item,
-- Stores.uses.Fire). People nearby see it and call it in; then the crowd comes to watch.
local SMOKE, FIRE = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/fire_main.dds"
local burnt = {} -- [car] = { its paint, its color, when, the car }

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

-- A red jerry can in somebody's right hand, spilling while they pour.
local function gasCan(model)
	local hand = model:FindFirstChild("RightHand")
	if not hand then
		return nil
	end
	local can = Instance.new("Part")
	can.Name, can.Size, can.Color, can.Material = "GasCan", V3(0.5, 1.05, 0.8), Color3.fromRGB(150, 34, 28), Enum.Material.Metal
	can.CanCollide, can.CanQuery, can.CanTouch, can.Massless = false, false, false, true
	local handle = Instance.new("Part")
	handle.Name, handle.Size, handle.Color, handle.Material = "Handle", V3(0.16, 0.14, 0.5), Color3.fromRGB(120, 28, 24), Enum.Material.Metal
	handle.CanCollide, handle.CanQuery, handle.CanTouch, handle.Massless = false, false, false, true
	local spout = handle:Clone()
	spout.Name, spout.Size, spout.Color = "Spout", V3(0.14, 0.14, 0.42), Color3.fromRGB(40, 38, 36)
	for _, piece in { handle, spout } do
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = can, piece
		weld.C0 = piece == handle and CFrame.new(0, 0.58, 0) or CFrame.new(0, 0.5, -0.42) * CFrame.Angles(math.rad(-40), 0, 0)
		weld.Parent = piece
		piece.Parent = can
	end
	local grip = Instance.new("Weld")
	grip.Part0, grip.Part1, grip.C0 = hand, can, CFrame.new(0, -0.62, -0.1) * CFrame.Angles(math.rad(-50), 0, 0)
	grip.Parent = can
	can.Parent = model
	return can, emitter(spout, "rbxasset://textures/particles/sparkles_main.dds", {
		Color = ColorSequence.new(Color3.fromRGB(196, 170, 96)), LightInfluence = 1, Size = NumberSequence.new(0.12, 0.05),
		Transparency = NumberSequence.new(0.35), Rate = 0, Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(3, 5),
		Acceleration = V3(0, -40, 0), SpreadAngle = Vector2.new(6, 6), EmissionDirection = Enum.NormalId.Front,
	})
end

-- The can goes on the ground where they stood, and goes with the car.
local function drop(can, near)
	can:ClearAllChildren()
	can.Anchored, can.CanCollide = true, false
	can.CFrame = CFrame.new(near * FLAT + V3(0, near.Y - 2.6, 0)) * CFrame.Angles(math.rad(90), rng:NextNumber(0, 6), 0)
	can.Parent = workspace
	task.delay(240, can.Destroy, can)
end

-- Who saw it: anybody on the street close enough, not counting the one who did it.
local function seenBy(position, not_)
	for model, person in People.each() do
		if model ~= not_ and person:alive() and not People.isCop(model) and (person.root.Position - position).Magnitude < 45 then
			return person
		end
	end
	return nil
end

-- The fire, from the moment it's lit. by = the player who lit it (or nil).
local function burn(it, by)
	local car = it.model
	local body = car:FindFirstChild("Body")
	if not body then
		return
	end
	local middle = body.Position
	require(script.Parent.Radio).news("Somebody set a car on fire over in " .. tostring(Hoods.at(middle) or "the Flats") .. ". Fire department's taking their time, as usual.")
	Residents.remark(middle, 60, Lives.Fire, 2)
	Residents.gather(middle, 110, 17, 60)
	if it.owner then -- somebody's own car: it's done, and Ray hears about it (Server.Cars), then it goes up
		it.record.Hurt = 99.9
		Cars.hurt(it, 1, "shot")
		it.burning = os.clock() + Motors.Damage.Burns
		it.blowAt = os.clock() + rng:NextNumber(Motors.Damage.Blow[1], Motors.Damage.Blow[2])
		it.lighter = by
		car:SetAttribute("Burning", true)
		Residents.happened("fire", "somebody burned up a car on " .. Hoods.at(middle) .. ".", middle, by, 110)
		return
	end
	local paint = body:FindFirstChildOfClass("SurfaceAppearance")
	it.strip = true -- nobody's driving this one anywhere
	car:SetAttribute("Strip", true)
	burnt[car] = { paint, paint and paint.Color, os.clock(), it }
	local owner = pick(Residents.list())
	Residents.happened("fire", "somebody burned up " .. owner.name .. "'s car on " .. Hoods.at(middle) .. ".", middle, by, 110)
	local size = body.Size
	local hood = Instance.new("Part") -- what burns: where the gas went first, then all of it
	hood.Name, hood.Transparency, hood.Anchored = "Fire", 1, true
	hood.CanCollide, hood.CanQuery, hood.CanTouch = false, false, false
	hood.Size = V3(size.X * 0.7, 0.5, size.Z * 0.4)
	hood.CFrame = body.CFrame * CFrame.new(0, size.Y * 0.14, size.Z * -0.2)
	hood.Parent = car
	Remotes.WorldSound:FireAllClients("Ignite", middle)
	local smoke = emitter(hood, SMOKE, {
		Color = ColorSequence.new(Color3.fromRGB(26, 25, 25)), Size = NumberSequence.new(3, 10), Transparency = fade(0.55), Rate = 22,
		Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(4, 7), SpreadAngle = Vector2.new(10, 10), WindAffectsDrag = true, Drag = 0.4,
	})
	local flames = emitter(hood, FIRE, {
		Color = ColorSequence.new(Color3.fromRGB(255, 196, 110), Color3.fromRGB(214, 72, 24)), LightEmission = 0.75, LightInfluence = 0, Brightness = 4,
		Size = NumberSequence.new(4.2, 0.8), Transparency = fade(0.05), Rate = 90, Lifetime = NumberRange.new(0.6, 1.4), Speed = NumberRange.new(5, 10), SpreadAngle = Vector2.new(9, 9),
	})
	flames:Emit(60) -- the gas goes up all at once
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

	local blowAt = rng:NextNumber(Motors.Damage.Blow[1], Motors.Damage.Blow[2]) -- then it goes up (Cars.explode)
	local long = blowAt + rng:NextNumber(25, 40)
	local started = os.clock()
	while os.clock() - started < long do
		local at = math.min((os.clock() - started) / 20, 1) -- it spreads to all of it
		hood.Size = V3(size.X * 0.7, 0.5, size.Z * (0.4 + at * 0.45))
		hood.CFrame = body.CFrame * CFrame.new(0, size.Y * (0.14 + at * 0.08), size.Z * -0.2 * (1 - at))
		if paint then
			paint.Color = burnt[car][2]:Lerp(Color3.fromRGB(30, 27, 25), at)
		end
		glow.Brightness = rng:NextNumber(1.9, 3)
		for _, player in os.clock() - started > 1.5 and Players:GetPlayers() or {} do -- a second and a half to get back
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and not player:GetAttribute("Inside") then
				local p = hood.CFrame:PointToObjectSpace(root.Position) -- only in the flames
				if math.abs(p.X) < hood.Size.X / 2 + 1.2 and math.abs(p.Z) < hood.Size.Z / 2 + 1.2 and math.abs(p.Y) < 7 then
					player.Character.Humanoid:TakeDamage(3)
				end
			end
		end
		if blowAt and os.clock() - started > blowAt then
			blowAt = nil
			Cars.explode(it, by)
			flames.Rate, smoke.Rate = 120, 30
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
end

-- Cars that can be set on fire: parked, nobody in them, not already burnt.
local function burnable(it)
	return it and not it.gone and not it.strip and not it.traffic and not it.armored and not it.burning and not Cars.busy(it) and it.root.Anchored and burnt[it.model] == nil
end

-- Somebody from the street does it: walks up, pours, lights it, runs.
local function carFire()
	local cars = {}
	for _, it in Cars.all do -- parked, and nobody you know
		if burnable(it) and not it.owner and not it.holder then
			local away = closest(it.root.Position)
			if away > 30 and away < 110 then
				table.insert(cars, it)
			end
		end
	end
	local it = #cars > 0 and pick(cars)
	local body = it and it.model:FindFirstChild("Body")
	if not body then
		return false
	end
	local side = body.CFrame * CFrame.new(body.Size.X / 2 + 1.8, 0, -body.Size.Z * 0.15)
	local person = People.make(People.hiddenCorner(side.Position, 45, 150), rng:NextInteger(1, 99999), "him")
	person.model:SetAttribute("Arsonist", true)
	local made = person:go(side.Position * FLAT + V3(0, person.root.Position.Y, 0), 8)
	if not made or not person:alive() or not burnable(it) then
		person:remove()
		return false
	end
	person:hold(true)
	person:face(body.Position)
	local can, spill = gasCan(person.model)
	person.model:SetAttribute("Act", "Pour")
	if spill then
		spill.Rate = 60
	end
	Remotes.WorldSound:FireAllClients("Pour", person.root.Position)
	local front = body.CFrame * CFrame.new(body.Size.X / 2 + 1.8, 0, -body.Size.Z * 0.42)
	task.wait(2.2)
	if person:alive() then
		person:go(front.Position * FLAT + V3(0, person.root.Position.Y, 0), 3)
		person:face(body.Position)
	end
	task.wait(1.6)
	if not person:alive() or person.leaving or not burnable(it) then -- somebody stopped him
		if can then
			drop(can, person.root.Position)
		end
		person.model:SetAttribute("Act", nil)
		person:hold(false)
		return true
	end
	if can then
		drop(can, person.root.Position)
	end
	person.model:SetAttribute("Act", nil)
	local where = person.root.Position
	task.wait(0.6) -- the lighter
	task.spawn(burn, it, nil)
	person:hold(false)
	person:say(pick(Lives.Arson.run))
	person:leave(19)
	task.delay(1.5, function()
		local saw = seenBy(where, person.model)
		if saw then
			saw:say(pick(Lives.Arson.saw))
		end
		Wanted.call(where) -- somebody calls it in: the cops come look for him
	end)
	return true
end

-- A player does it, with a gas can from their pockets (Items.GasCan, Use.Keep = "Fire").
local pouring = {}
Stores.uses.Fire = function(player, kind)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or pouring[player] or player:GetAttribute("InCar") or player:GetAttribute("Inside") or player:GetAttribute("Downed") or player:GetAttribute("Jailed") then
		return
	end
	local best, how
	for _, it in Cars.all do
		local body = it.model:FindFirstChild("Body")
		if body then
			local p = body.CFrame:PointToObjectSpace(root.Position)
			local away = math.max(math.abs(p.X) - body.Size.X / 2, math.abs(p.Z) - body.Size.Z / 2, 0)
			if away < 4 and math.abs(p.Y) < 6 and (not how or away < how) then
				best, how = it, away
			end
		end
	end
	if not best then
		Remotes.notify(player, "Get right up next to a car to pour it.")
		return
	elseif best.owner == player or best.lent == player then
		Remotes.notify(player, "That's your own ride.")
		return
	elseif Cars.busy(best) then
		Remotes.notify(player, "Somebody's in it.")
		return
	elseif not burnable(best) then
		Remotes.notify(player, "Not that one.")
		return
	end
	pouring[player] = true
	local can, spill = gasCan(character)
	character:SetAttribute("Act", "Pour")
	if spill then
		spill.Rate = 60
	end
	Remotes.WorldSound:FireAllClients("Pour", root.Position)
	local body, stayed = best.model.Body, true
	for _ = 1, 16 do -- four seconds, right next to it
		task.wait(0.25)
		local p = root.Parent and body.CFrame:PointToObjectSpace(root.Position)
		if not p or player:GetAttribute("Downed") or player:GetAttribute("Stunned") or player:GetAttribute("InCar")
			or math.max(math.abs(p.X) - body.Size.X / 2, math.abs(p.Z) - body.Size.Z / 2) > 6 or not burnable(best) or Cars.busy(best) then
			stayed = false
			break
		end
	end
	character:SetAttribute("Act", nil)
	if can then
		if stayed then
			drop(can, root.Position)
		else
			can:Destroy()
		end
	end
	if not stayed or Inventory.takeGoods(player, kind, 1) < 1 then
		pouring[player] = nil
		return
	end
	task.wait(0.4) -- the lighter
	pouring[player] = nil
	local before = Wanted.level(player)
	Protection.crime(player, "setting a car on fire", "Arson")
	task.spawn(burn, best, player)
	task.delay(1.5, function() -- no cop or camera got it, but people on the street did
		local saw = seenBy(root.Position)
		if saw and player.Parent and Wanted.level(player) <= before then
			saw:say(pick(Lives.Arson.saw))
			local masked = Looks.masked(player)
			Wanted.add(player, "Arson", masked and Law.Masked or 1, masked)
			Remotes.notify(player, "Somebody saw you light it. They're calling it in.")
		end
		Wanted.call(root.Position)
	end)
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
	CarFire = { Odds = 1.2, Run = carFire }, -- somebody sets one (owner, Dec 18): never by itself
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
