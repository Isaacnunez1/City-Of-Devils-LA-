--[[
	Fx: flashes, smoke, dust, sparks, splinters, brass and bullet holes.
	Everything is made once and used over and over, so a big shootout costs about
	the same as a small one. A recipe says what a burst is made of; to change
	how something looks, change its recipe.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Audio = require(script.Parent.Audio)
local Settings = require(script.Parent.Settings)

local bits = ReplicatedStorage:WaitForChild("GunModels"):WaitForChild("Bits")
local rgb, N, V3 = Color3.fromRGB, NumberRange.new, Vector3.new
local rng = Random.new()

local Fx = {}

local folder = Instance.new("Folder")
folder.Name = "Fx"
folder.Parent = workspace
Fx.folder = folder

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local DOT = "rbxasset://textures/whiteCircle.png"

local function fade(from, peak)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(0.15, peak), NumberSequenceKeypoint.new(1, 1) })
end

-- The pieces recipes are built from.
local function dust(color, size, count, thick)
	return count, {
		Texture = SMOKE, Color = ColorSequence.new(color), Size = NumberSequence.new(size * 0.12, size), Transparency = fade(0.75 - (thick or 0) * 0.3, 0.68 - (thick or 0) * 0.3),
		Lifetime = N(0.5, 1.5), Speed = N(2, 8), Drag = 5, SpreadAngle = Vector2.new(26, 26), RotSpeed = N(-50, 50), Acceleration = V3(0, 0.5, 0),
	}
end
local function grains(color, count, size, fast)
	return count, {
		Texture = DOT, LightInfluence = 1, Color = ColorSequence.new(color), Size = NumberSequence.new(size), Transparency = NumberSequence.new(0, 0.3),
		Lifetime = N(0.3, 0.8), Speed = N(4, fast or 16), SpreadAngle = Vector2.new(52, 52), Acceleration = V3(0, -48, 0),
	}
end
local function streaks(color, count, size, fast) -- long thin pieces that point where they fly
	return count, {
		Texture = DOT, LightInfluence = 1, Color = ColorSequence.new(color), Size = NumberSequence.new(size), Squash = NumberSequence.new(1.6),
		Orientation = Enum.ParticleOrientation.VelocityParallel, Lifetime = N(0.3, 0.7), Speed = N(5, fast or 18), SpreadAngle = Vector2.new(48, 48), Acceleration = V3(0, -44, 0),
	}
end
local function sparks(count, fast)
	return count, {
		Texture = SPARK, LightEmission = 1, LightInfluence = 0, Brightness = 5, Color = ColorSequence.new(rgb(255, 214, 140), rgb(255, 104, 34)),
		Size = NumberSequence.new(0.07, 0), Squash = NumberSequence.new(1.4), Orientation = Enum.ParticleOrientation.VelocityParallel,
		Lifetime = N(0.1, 0.42), Speed = N(9, fast), SpreadAngle = Vector2.new(58, 58), Acceleration = V3(0, -52, 0), Drag = 1,
	}
end
local function part(count, props)
	return { count, props }
end

-- Hole = mark it leaves, Chip = colour of pieces that fly off, Sound = what you hear
local RECIPES = {
	Muzzle = { Pool = 10, Light = { rgb(255, 188, 108), 3.6, 16 }, Parts = {
		part(4, { Texture = FIRE, LightEmission = 1, LightInfluence = 0, Brightness = 5, LockedToPart = true, Color = ColorSequence.new(rgb(255, 230, 170), rgb(255, 128, 38)),
			Size = NumberSequence.new(0.16, 0.5), Transparency = NumberSequence.new(0.05, 1), Lifetime = N(0.03, 0.055), Speed = N(4, 11), SpreadAngle = Vector2.new(13, 13) }),
		part(2, { Texture = FIRE, LightEmission = 1, LightInfluence = 0, Brightness = 4, LockedToPart = true, Color = ColorSequence.new(rgb(255, 200, 120)),
			Size = NumberSequence.new(0.1, 0.28), Transparency = NumberSequence.new(0.2, 1), Lifetime = N(0.03, 0.05), Speed = N(2, 5), SpreadAngle = Vector2.new(80, 80) }),
		part(6, { Texture = SPARK, LightEmission = 1, LightInfluence = 0, Brightness = 3, Color = ColorSequence.new(rgb(255, 190, 110)),
			Size = NumberSequence.new(0.05, 0), Lifetime = N(0.04, 0.14), Speed = N(14, 38), SpreadAngle = Vector2.new(20, 20) }),
		part(5, { Texture = SMOKE, Color = ColorSequence.new(rgb(178, 174, 167)), Size = NumberSequence.new(0.14, 1.1), Transparency = fade(0.88, 0.8),
			Lifetime = N(0.5, 1.5), Speed = N(2, 6), Drag = 4.5, SpreadAngle = Vector2.new(13, 13), RotSpeed = N(-40, 40), Acceleration = V3(0, 0.8, 0) }),
	} },
	Concrete = { Pool = 10, Hole = "Hole", Chip = rgb(142, 138, 130), Sound = "HitHard", Parts = { part(dust(rgb(168, 162, 150), 1.7, 6)), part(dust(rgb(190, 184, 172), 0.8, 4, 1)), part(grains(rgb(120, 116, 108), 12, 0.06)) } },
	Asphalt = { Pool = 4, Hole = "Hole", Chip = rgb(60, 59, 57), Sound = "HitHard", Parts = { part(dust(rgb(110, 106, 100), 1.3, 6)), part(grains(rgb(54, 53, 52), 12, 0.06)) } },
	Brick = { Pool = 5, Hole = "Hole", Chip = rgb(130, 78, 58), Sound = "HitHard", Parts = { part(dust(rgb(158, 104, 82), 1.6, 7)), part(grains(rgb(122, 70, 52), 14, 0.07)) } },
	Wood = { Pool = 6, Hole = "HoleWood", Chip = rgb(150, 112, 72), Sound = "HitWood", Parts = { part(dust(rgb(148, 120, 88), 0.9, 4)), part(streaks(rgb(172, 132, 88), 14, 0.07)) } },
	Metal = { Pool = 6, Hole = "HoleMetal", Sound = "HitMetal", Light = { rgb(255, 180, 90), 2.5, 7 }, Parts = { part(sparks(16, 30)), part(dust(rgb(120, 118, 114), 0.5, 2)) } },
	Glass = { Pool = 5, Hole = "HoleGlass", Chip = rgb(190, 206, 210), Sound = "HitGlass", Parts = {
		part(18, { Texture = DOT, LightInfluence = 0.8, Brightness = 1.6, Color = ColorSequence.new(rgb(214, 228, 232)), Size = NumberSequence.new(0.06), Transparency = NumberSequence.new(0.15, 0.6),
			Lifetime = N(0.4, 1), Speed = N(3, 13), SpreadAngle = Vector2.new(60, 60), Acceleration = V3(0, -44, 0), RotSpeed = N(-400, 400) }),
		part(dust(rgb(206, 214, 216), 0.6, 3)) } },
	Dirt = { Pool = 5, Sound = "HitDirt", Parts = { part(dust(rgb(112, 92, 68), 1.6, 7)), part(grains(rgb(78, 62, 44), 18, 0.08, 20)) } },
	Cloth = { Pool = 3, Sound = "HitDirt", Parts = { part(dust(rgb(170, 164, 156), 0.8, 5)) } },
	Slash = { Pool = 4, Parts = { -- torn cloth and dust, nothing else
		part(dust(rgb(176, 170, 162), 0.7, 5)),
		part(streaks(rgb(128, 122, 114), 7, 0.025, 9)),
		part(2, { Texture = SPARK, LightInfluence = 0.4, Color = ColorSequence.new(rgb(236, 232, 224)), Size = NumberSequence.new(0.5, 0.1), Squash = NumberSequence.new(2.2),
			Transparency = NumberSequence.new(0.35, 1), Lifetime = N(0.06, 0.1), Speed = N(0, 0), Rotation = N(-50, 50) }) } },
	Body = { Pool = 6, Sound = "HitBody", Parts = {
		part(7, { Texture = SMOKE, Color = ColorSequence.new(rgb(92, 14, 12)), Size = NumberSequence.new(0.12, 0.6), Transparency = fade(0.45, 0.4),
			Lifetime = N(0.18, 0.4), Speed = N(2, 6), Drag = 5, SpreadAngle = Vector2.new(35, 35) }) } },
}

local KINDS = {
	Asphalt = "Asphalt", Brick = "Brick", Wood = "Wood", WoodPlanks = "Wood", Cardboard = "Wood",
	Metal = "Metal", DiamondPlate = "Metal", CorrodedMetal = "Metal", Foil = "Metal",
	Glass = "Glass", ForceField = "Glass", Neon = "Glass",
	Grass = "Dirt", LeafyGrass = "Dirt", Ground = "Dirt", Mud = "Dirt", Sand = "Dirt", Fabric = "Cloth", Carpet = "Cloth", Leather = "Cloth",
}

-- Bursts ------------------------------------------------------------------------------
local pools = {}
local lights = {} -- [light] = how fast it goes out

local function host(recipe)
	local at = Instance.new("Part")
	at.Size, at.Transparency, at.Anchored = Vector3.one * 0.05, 1, true
	at.CanCollide, at.CanQuery, at.CanTouch, at.CastShadow = false, false, false, false
	local made = { part = at, emitters = {} }
	for _, piece in recipe.Parts do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled, emitter.EmissionDirection, emitter.Rotation = false, Enum.NormalId.Front, N(0, 360)
		for key, value in piece[2] do
			emitter[key] = value
		end
		emitter.Parent = at
		table.insert(made.emitters, { emitter, piece[1], emitter.Size })
	end
	if recipe.Light then
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range, light.Enabled = recipe.Light[1], 0, recipe.Light[3], false
		light.Parent = at
		made.light = light
	end
	at.Parent = folder
	return made
end

local function bigger(sequence, scale)
	local keys = {}
	for i, key in sequence.Keypoints do
		keys[i] = NumberSequenceKeypoint.new(key.Time, math.min(key.Value * scale, 10), key.Envelope)
	end
	return NumberSequence.new(keys)
end

local function facing(position, normal)
	return CFrame.lookAlong(position, normal, math.abs(normal.Y) > 0.9 and Vector3.xAxis or Vector3.yAxis)
end

-- amount = 1 is normal. Shotgun pellets use less each.
function Fx.burst(name, cf, scale, amount)
	local recipe = RECIPES[name]
	local pool = pools[name]
	if not pool then
		pool = { next = 0 }
		pools[name] = pool
	end
	pool.next = pool.next % recipe.Pool + 1
	local made = pool[pool.next]
	if not made then
		made = host(recipe)
		pool[pool.next] = made
	end
	made.part.CFrame = cf
	local share = Settings.level().Particles * (amount or 1)
	scale = scale or 1
	for _, entry in made.emitters do
		if made.scale ~= scale then
			entry[1].Size = scale == 1 and entry[3] or bigger(entry[3], scale)
		end
		entry[1]:Emit(math.max(1, math.round(entry[2] * share)))
	end
	made.scale = scale
	if made.light then
		made.light.Shadows = Settings.level().Shadows
		made.light.Range = recipe.Light[3] * (0.6 + scale * 0.4)
		made.light.Brightness = recipe.Light[2] * scale
		made.light.Enabled = true
		lights[made.light] = recipe.Light[2] * scale / 0.075
	end
end

-- Things that fall: brass, shells, chips -------------------------------------------------
local loose = { Casing = {}, Hull = {}, Chip = {} }

local function drop(kind, limit, make, cf, velocity, spin)
	local list = loose[kind]
	if limit <= 0 then
		return
	end
	list.next = (list.next or 0) % limit + 1
	local piece = list[list.next]
	if not piece or not piece.part.Parent then
		piece = { part = make() }
		piece.part.Anchored, piece.part.CanCollide, piece.part.CanQuery, piece.part.CanTouch = false, true, false, true
		piece.part.Parent = folder
		list[list.next] = piece
		if kind ~= "Chip" then
			piece.part.Touched:Connect(function(other)
				if not piece.rang and other.CanCollide and not other:FindFirstAncestorOfClass("Tool") then
					piece.rang = true
					Audio.play(kind, piece.part.Position)
				end
			end)
		end
	end
	piece.rang, piece.born = false, os.clock()
	piece.part.Anchored = false
	piece.part.CFrame = cf
	piece.part.AssemblyLinearVelocity, piece.part.AssemblyAngularVelocity = velocity, spin
	return piece.part
end

local function shell(kind)
	local made = bits[kind]:Clone()
	made.CustomPhysicalProperties = PhysicalProperties.new(6, 0.5, kind == "Hull" and 0.25 or 0.45)
	return made
end

function Fx.casing(kind, cf, velocity, scale)
	local size = bits[kind].Size * (scale or 1)
	local made = drop(kind, Settings.level().Shells, function()
		return shell(kind)
	end, cf, velocity, V3(rng:NextNumber(-30, 30), rng:NextNumber(-20, 20), rng:NextNumber(-40, 40)))
	if made then
		made.Size = size
	end
end

local function chip()
	local made = Instance.new("WedgePart")
	made.Material = Enum.Material.Concrete
	made.CastShadow = false
	return made
end

-- A few seconds after it lands, stop simulating it. Later, put it away.
task.spawn(function()
	while true do
		task.wait(1)
		local now = os.clock()
		for kind, list in loose do
			for _, piece in list do
				if type(piece) == "table" and piece.born then
					local age = now - piece.born
					if age > (kind == "Chip" and 9 or 40) then
						piece.part.CFrame, piece.part.Anchored, piece.born = CFrame.new(0, -400, 0), true, nil
					elseif age > 4 and not piece.part.Anchored then
						piece.part.Anchored = true
					end
				end
			end
		end
	end
end)

-- Bullet holes ----------------------------------------------------------------------------
local marks = {}

local function mark(kind, position, normal, on)
	local made = bits[kind]:Clone()
	made.Size *= rng:NextNumber(0.6, 0.85)
	made.CanCollide, made.CanQuery, made.CanTouch, made.Massless, made.CastShadow = false, false, false, true, false
	made.CFrame = facing(position + normal * 0.012, normal) * CFrame.Angles(0, 0, kind == "HoleWood" and 0 or rng:NextNumber(0, 6.28))
	made.Anchored = on.Anchored
	if not on.Anchored then
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = on, made
		weld.Parent = made
	end
	made.Parent = folder
	table.insert(marks, { made, os.clock(), on })
	while #marks > Settings.level().Marks do
		table.remove(marks, 1)[1]:Destroy()
	end
end

task.spawn(function()
	while true do
		task.wait(3)
		for i = #marks, 1, -1 do -- they go when the wall goes, or after a few minutes
			local entry = marks[i]
			if os.clock() - entry[2] > 240 or not entry[3].Parent or entry[3].Transparency >= 1 then
				entry[1]:Destroy()
				table.remove(marks, i)
			end
		end
	end
end)

-- Where a bullet landed. amount = less for each pellet of a shotgun.
function Fx.slash(position, normal, on, flesh) -- a blade landing
	if flesh then
		Fx.burst("Slash", facing(position, normal), 1, 1)
		Audio.play("KnifeHit", position)
	elseif typeof(on) == "Instance" and on:IsA("BasePart") then
		local kind = KINDS[on.Material.Name] or "Concrete"
		Fx.burst(kind, facing(position, normal), 0.45, 0.35)
		Audio.play(RECIPES[kind].Sound == "HitDirt" and "HitDirt" or "KnifeWall", position)
	end
end

-- A bullet that skips off instead of going in: a hot streak flying off at a low angle,
-- sometimes skipping once more off the ground, with the whine. Only off hard things.
local SKIPS = { Concrete = 1, Asphalt = 1, Brick = 0.7, Metal = 1.6 }
local flying = 0
local skipParams = RaycastParams.new()
skipParams.FilterType = Enum.RaycastFilterType.Exclude
function Fx.ricochet(position, normal, way, kind)
	if flying >= 6 then
		return
	end
	local d = way.Unit
	local out = d - 2 * d:Dot(normal) * normal -- the mirror of how it came in
	out = (out + rng:NextUnitVector() * 0.22 + normal * rng:NextNumber(0.05, 0.25)).Unit
	Fx.burst("Metal", facing(position, (out + normal).Unit), 0.35, kind == "Metal" and 0.5 or 0.25)
	Audio.play(kind == "Metal" and "RicochetMetal" or "Ricochet", position)
	local streak = Instance.new("Part")
	streak.Name = "Ricochet"
	streak.Size = V3(0.05, 0.05, 1.6)
	streak.Material, streak.Color = Enum.Material.Neon, rgb(255, 206, 140)
	streak.Anchored, streak.CanCollide, streak.CanQuery, streak.CanTouch, streak.CastShadow = true, false, false, false, false
	streak.CFrame = CFrame.lookAt(position, position + out)
	streak.Parent = folder
	flying += 1
	local character = game.Players.LocalPlayer.Character
	skipParams.FilterDescendantsInstances = { folder, character, workspace.CurrentCamera }
	local at, velocity = position + out * 0.1, out * rng:NextNumber(120, 190)
	local life, skipped, whizzed = 0, false, false
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		life += dt
		local nextAt = at + velocity * dt
		velocity -= V3(0, 50 * dt, 0)
		local hit = workspace:Raycast(at, nextAt - at, skipParams)
		if hit then
			if not skipped and rng:NextNumber() < 0.45 then -- skips once more, slower and lower
				skipped = true
				local n = hit.Normal
				velocity = (velocity - 2 * velocity:Dot(n) * n) * 0.45
				nextAt = hit.Position + n * 0.05
				Fx.burst("Concrete", facing(hit.Position, n), 0.3, 0.25)
			else
				Fx.burst("Concrete", facing(hit.Position, hit.Normal), 0.35, 0.3)
				life = 1
			end
		end
		if not whizzed and life > 0.04 then -- it can come your way
			whizzed = true
			Audio.whiz(at, at + velocity.Unit * 60)
		end
		streak.CFrame = CFrame.lookAt(nextAt, nextAt + velocity)
		streak.Transparency = math.clamp(life / 0.4, 0, 1) * 0.9
		at = nextAt
		if life >= 0.4 then
			connection:Disconnect()
			streak:Destroy()
			flying -= 1
		end
	end)
end

function Fx.impact(position, normal, on, flesh, amount, from)
	amount = amount or 1
	local quiet = amount < 1 and rng:NextNumber() > 0.4
	if flesh then
		Fx.burst("Body", facing(position, normal), 1, amount)
		Audio.play("HitBody", position, { Vol = amount })
		return
	end
	if typeof(on) ~= "Instance" or not on.Parent or not on:IsA("BasePart") then
		return
	end
	local ground = on:IsA("Terrain")
	local clear = not ground and on.Transparency > 0.25 and on.Transparency < 1
	local kind = ground and "Dirt" or clear and "Glass" or KINDS[on.Material.Name] or "Concrete"
	local recipe = RECIPES[kind]
	Fx.burst(kind, facing(position, normal), amount < 1 and 0.8 or 1, amount)
	if not quiet then
		Audio.play(recipe.Sound, position, { Vol = 0.4 + amount * 0.6 })
	end
	-- now and then it skips off instead, mostly when it comes in low and flat
	local skips = SKIPS[kind]
	if skips and typeof(from) == "Vector3" and (position - from).Magnitude > 4 then
		local way = (position - from).Unit
		local flat = 1 - math.abs(way:Dot(normal))
		if rng:NextNumber() < (0.03 + 0.22 * flat ^ 3) * skips * (amount < 1 and 0.5 or 1) then
			Fx.ricochet(position, normal, way, kind)
			return -- it didn't go in: no hole
		end
	end
	if recipe.Hole and not ground and on.Transparency < 0.95 then
		mark(recipe.Hole, position, normal, on)
	end
	if recipe.Chip and amount >= 1 then
		for _ = 1, Settings.level().Chips do
			local way = facing(position, normal) * CFrame.Angles(rng:NextNumber(-0.9, 0.9), rng:NextNumber(-0.9, 0.9), 0)
			local made = drop("Chip", Settings.level().Chips * 8, chip, way * CFrame.new(0, 0, -0.1), way.LookVector * rng:NextNumber(6, 17), rng:NextUnitVector() * 30)
			if made then
				made.Size = V3(rng:NextNumber(0.04, 0.12), rng:NextNumber(0.04, 0.09), rng:NextNumber(0.05, 0.14))
				made.Color = recipe.Chip
			end
		end
	end
end

-- Two thin wires, and sparks where they land. They sag and drop after a moment.
function Fx.wires(from, to, live)
	local pieces = {}
	local COUNT = 6
	for side = -1, 1, 2 do
		local last = from + V3(0, side * 0.04, 0)
		for i = 1, COUNT do
			local t = i / COUNT
			local at = from:Lerp(to, t) + V3(0, side * 0.04 + side * 0.22 * t - math.sin(t * math.pi) * 0.3, 0)
			local wire = Instance.new("Part")
			wire.Anchored, wire.CanCollide, wire.CanQuery, wire.CanTouch, wire.CastShadow = true, false, false, false, false
			wire.Size = V3(0.02, 0.02, (at - last).Magnitude)
			wire.Color, wire.Material = Color3.fromRGB(150, 148, 140), Enum.Material.Metal
			wire.CFrame = CFrame.lookAt((at + last) / 2, at)
			wire.Parent = folder
			table.insert(pieces, wire)
			last = at
		end
	end
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = Color3.fromRGB(150, 190, 255), 9, 0
	light.Parent = pieces[COUNT]
	task.spawn(function()
		for _ = 1, live and 16 or 3 do
			light.Brightness = live and rng:NextNumber(0, 3.5) or 0
			task.wait(0.06)
		end
		for _, wire in pieces do
			wire.Anchored = false
		end
		light.Enabled = false
		task.wait(1.2)
		for _, wire in pieces do
			wire:Destroy()
		end
	end)
end

-- The flash at the end of the barrel lights up the whole street for a blink.
function Fx.muzzle(cf, scale)
	Fx.burst("Muzzle", cf, scale)
end

RunService.RenderStepped:Connect(function(dt)
	for light, rate in lights do
		local left = light.Brightness - rate * dt
		light.Brightness = math.max(left, 0)
		if left <= 0 then
			light.Enabled = false
			lights[light] = nil
		end
	end
end)

return Fx
