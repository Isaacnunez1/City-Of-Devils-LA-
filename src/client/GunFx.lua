--[[
	GunFx: what a gunshot looks and sounds like. The flash, the smoke, the brass
	on the floor, the hole in the wall and the dust that comes out of it. Used
	for your own shots and for everybody else's.
]]

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local models = ReplicatedStorage:WaitForChild("GunModels")

local GunFx = {}

GunFx.SOUNDS = {
	Shot = { 92011177452282 }, ShotTail = { 9117401872 },
	MagOut = { 9117396156 }, MagIn = { 9113104509 }, Slide = { 9117396464 },
	Dry = { 9120407587 }, Draw = { 9114701864 },
	Casing = { 9113631067, 9113631437, 9113631202 },
	Metal = { 9114115198, 9113634065 },
	Drink = { 9114172109, 9114172114 }, Coins = { 9113631067, 9113631437 },
	Glass = { 9119913393 }, Wood = { 9120957636 }, Hit = { 9119330371 },
}

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local MAX_HOLES = 60

local folder = Instance.new("Folder")
folder.Name = "GunFx"
folder.Parent = workspace
GunFx.folder = folder

local rng = Random.new()

-- An invisible point in the world to hang sound and smoke on.
local function point(position, normal, seconds)
	local part = Instance.new("Part")
	part.Size = Vector3.one * 0.05
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CFrame = normal and CFrame.lookAlong(position, normal, math.abs(normal.Y) > 0.9 and Vector3.xAxis or Vector3.yAxis) or CFrame.new(position)
	part.Parent = folder
	Debris:AddItem(part, seconds)
	return part
end

-- Plays at a place in the world. reach = how far away you can still hear it.
function GunFx.sound(kind, at, volume, reach, speed)
	local list = GunFx.SOUNDS[kind]
	local host = typeof(at) == "Vector3" and point(at, nil, 5) or at
	local player = Instance.new("AudioPlayer")
	player.Asset = "rbxassetid://" .. string.format("%d", list[rng:NextInteger(1, #list)])
	player.Volume = volume or 1
	player.PlaybackSpeed = (speed or 1) * rng:NextNumber(0.96, 1.04)
	local emitter = Instance.new("AudioEmitter")
	reach = reach or 60
	emitter:SetDistanceAttenuation({ [0] = 1, [reach * 0.08] = 0.8, [reach * 0.35] = 0.28, [reach] = 0 })
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = player, emitter
	wire.Parent, emitter.Parent, player.Parent = emitter, host, host
	player:Play()
	Debris:AddItem(player, 5)
	Debris:AddItem(emitter, 5)
end

local function emit(host, count, props)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter.Rotation = NumberRange.new(0, 360)
	for key, value in props do
		emitter[key] = value
	end
	emitter.Parent = host
	emitter:Emit(count)
	return emitter
end

local function fade(from, peak)
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, from),
		NumberSequenceKeypoint.new(0.15, peak),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- The flash at the end of the barrel: gone in a blink, and it lights up the street.
function GunFx.muzzle(cf, scale)
	local host = point(cf.Position, cf.LookVector, 1.6)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 190, 110)
	light.Brightness, light.Range, light.Shadows = 7, 16, true
	light.Parent = host
	TweenService:Create(light, TweenInfo.new(0.07), { Brightness = 0 }):Play()
	emit(host, 4, {
		Texture = FIRE, LightEmission = 1, LightInfluence = 0, Brightness = 4, LockedToPart = true,
		Color = ColorSequence.new(Color3.fromRGB(255, 226, 160), Color3.fromRGB(255, 130, 40)),
		Size = NumberSequence.new(0.16 * scale, 0.5 * scale),
		Transparency = NumberSequence.new(0.1, 1),
		Lifetime = NumberRange.new(0.035, 0.06), Speed = NumberRange.new(4 * scale, 10 * scale),
		SpreadAngle = Vector2.new(14, 14),
	})
	emit(host, 5, {
		Texture = SPARK, LightEmission = 1, LightInfluence = 0, Brightness = 3,
		Color = ColorSequence.new(Color3.fromRGB(255, 190, 110)),
		Size = NumberSequence.new(0.05 * scale, 0), Lifetime = NumberRange.new(0.04, 0.12),
		Speed = NumberRange.new(14, 34), SpreadAngle = Vector2.new(22, 22),
	})
	emit(host, 4, {
		Texture = SMOKE, LightInfluence = 1, Color = ColorSequence.new(Color3.fromRGB(176, 172, 165)),
		Size = NumberSequence.new(0.14 * scale, 1 * scale), Transparency = fade(0.9, 0.8),
		Lifetime = NumberRange.new(0.5, 1.3), Speed = NumberRange.new(1.5, 4), Drag = 4,
		SpreadAngle = Vector2.new(12, 12), RotSpeed = NumberRange.new(-40, 40), Acceleration = Vector3.new(0, 0.7, 0),
	})
end

-- The empty shell, thrown out to the right.
function GunFx.casing(cf, velocity, scale)
	local shell = models.Casing:Clone()
	shell.Size *= scale
	shell.Anchored = false
	shell.CanCollide, shell.CanQuery, shell.CanTouch = true, false, true
	shell.CustomPhysicalProperties = PhysicalProperties.new(6, 0.5, 0.45)
	shell.CollisionGroup = "Default"
	shell.CFrame = cf
	shell.AssemblyLinearVelocity = velocity
	shell.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-30, 30), rng:NextNumber(-20, 20), rng:NextNumber(-40, 40))
	shell.Parent = folder
	local rang = false
	shell.Touched:Connect(function(other)
		if not rang and other.CanCollide and not other:FindFirstAncestorOfClass("Tool") then
			rang = true
			GunFx.sound("Casing", shell.Position, 0.35, 30)
		end
	end)
	Debris:AddItem(shell, 12)
end

local DUST = {
	Grass = Color3.fromRGB(84, 68, 48), Ground = Color3.fromRGB(96, 78, 56), Sand = Color3.fromRGB(150, 128, 98),
	Wood = Color3.fromRGB(132, 100, 68), WoodPlanks = Color3.fromRGB(132, 100, 68), Brick = Color3.fromRGB(140, 92, 72),
}
local METAL = { Metal = true, DiamondPlate = true, CorrodedMetal = true, Foil = true }

local holes = {}
local function hole(position, normal, part)
	local mark = models.Hole:Clone()
	mark.Size *= rng:NextNumber(0.6, 0.85)
	mark.Anchored = false
	mark.CanCollide, mark.CanQuery, mark.CanTouch, mark.Massless = false, false, false, true
	mark.CFrame = CFrame.lookAlong(position + normal * 0.012, normal, math.abs(normal.Y) > 0.9 and Vector3.xAxis or Vector3.yAxis)
		* CFrame.Angles(0, 0, rng:NextNumber(0, 6.28))
	if part.Anchored then
		mark.Anchored = true
	else
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = part, mark
		weld.Parent = mark
	end
	mark.Parent = folder
	table.insert(holes, mark)
	if #holes > MAX_HOLES then
		table.remove(holes, 1):Destroy()
	end
	Debris:AddItem(mark, 90)
end

-- Where the bullet landed.
function GunFx.impact(position, normal, part, flesh)
	local host = point(position, normal, 2)
	if flesh then
		emit(host, 7, {
			Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(96, 14, 12)),
			Size = NumberSequence.new(0.12, 0.6), Transparency = fade(0.45, 0.4),
			Lifetime = NumberRange.new(0.18, 0.4), Speed = NumberRange.new(2, 6), Drag = 5, SpreadAngle = Vector2.new(35, 35),
		})
		return
	end
	if not part or not part.Parent then
		return
	end
	local material = part:IsA("Terrain") and "Ground" or part.Material.Name
	if not part:IsA("Terrain") and part.Transparency < 0.9 then
		hole(position, normal, part)
	end
	if METAL[material] then
		emit(host, 12, {
			Texture = SPARK, LightEmission = 1, LightInfluence = 0, Brightness = 4,
			Color = ColorSequence.new(Color3.fromRGB(255, 200, 120), Color3.fromRGB(255, 110, 40)),
			Size = NumberSequence.new(0.07, 0), Lifetime = NumberRange.new(0.1, 0.35),
			Speed = NumberRange.new(8, 24), SpreadAngle = Vector2.new(55, 55), Acceleration = Vector3.new(0, -50, 0),
		})
		GunFx.sound("Metal", host, 0.45, 70)
		return
	end
	local dust = ColorSequence.new(DUST[material] or Color3.fromRGB(150, 144, 134))
	emit(host, 7, {
		Texture = SMOKE, Color = dust, Size = NumberSequence.new(0.15, 1.5), Transparency = fade(0.65, 0.55),
		Lifetime = NumberRange.new(0.5, 1.2), Speed = NumberRange.new(2, 7), Drag = 5,
		SpreadAngle = Vector2.new(28, 28), RotSpeed = NumberRange.new(-50, 50),
	})
	emit(host, 9, { -- chips
		Texture = "rbxasset://textures/whiteCircle.png", LightInfluence = 1, Color = ColorSequence.new((DUST[material] or Color3.fromRGB(150, 144, 134)):Lerp(Color3.new(), 0.45)), Size = NumberSequence.new(0.05), Lifetime = NumberRange.new(0.25, 0.6),
		Speed = NumberRange.new(5, 15), SpreadAngle = Vector2.new(50, 50), Acceleration = Vector3.new(0, -45, 0),
	})
end

function GunFx.shotSound(host)
	GunFx.sound("Shot", host, 1.1, 420)
	GunFx.sound("ShotTail", host, 0.5, 600)
end

-- Things breaking out in the world.
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("WorldSound").OnClientEvent:Connect(function(kind, position)
	if GunFx.SOUNDS[kind] and typeof(position) == "Vector3" then
		local close = kind == "Drink" or kind == "Coins"
		GunFx.sound(kind, position, close and 0.5 or 1, close and 25 or kind == "Hit" and 60 or 160)
	end
end)

return GunFx
