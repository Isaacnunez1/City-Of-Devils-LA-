--[[
	CarFx: what a car gives off. Smoke when it's been through too much, fire when
	the engine goes, and the lights and siren on a police car. The server says
	what state it's in (the attributes Hurt, Burning and Siren on the car).
	Stalled = steam pouring out of the hood (Server.TruckRun). Dust: a cloud behind any car going
	fast on dirt or sand, seen from far off. Blown = it just went up (blast below).
	A stolen car shows it: Smashed = the driver's window is broken out (glass hanging in
	the frame, bits on the seat and the road), Wired = the plastic is off the steering
	column and a bundle of wires hangs under the dash.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Motors = require(ReplicatedStorage.Shared.Motors)
local Fx = require(script.Parent.Fx)
local Settings = require(script.Parent.Settings)

local V3, rgb = Vector3.new, Color3.fromRGB
local SMOKE, FIRE = "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/fire_main.dds"
local GLOW = "rbxassetid://122534088213523" -- tools/art/glow.js
local RED, BLUE = rgb(255, 36, 24), rgb(48, 92, 255)
local D = Motors.Damage

local cars = {} -- [model] = { root, def, hood, smoke, flames, bar }

local function emitter(parent, props)
	local made = Instance.new("ParticleEmitter")
	made.Rotation, made.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-35, 35)
	for key, value in props do
		made[key] = value
	end
	made.Parent = parent
	return made
end

local function fade(most)
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, most), NumberSequenceKeypoint.new(1, 1) })
end

local function place(car, name, spot) -- spot is measured from the ground under the middle of the car
	local at = Instance.new("Attachment")
	at.Name = name
	at.Position = spot - V3(0, car.def.Low[4], car.def.Low[5])
	at.Parent = car.root
	return at
end

local function engine(car)
	local hurt, burning = car.model:GetAttribute("Hurt") or 0, car.model:GetAttribute("Burning") == true
	local stalled = car.model:GetAttribute("Stalled") == true
	local on = hurt >= D.Smoke or burning or stalled
	if on and not car.smoke then
		local low = car.def.Low
		car.hood = place(car, "Hood", V3(low[1] * 0.14, low[4] + low[2] * 0.42, -low[3] * 0.34))
		car.smoke = emitter(car.hood, {
			Texture = SMOKE, LightInfluence = 1, Lifetime = NumberRange.new(1.6, 3.2), Speed = NumberRange.new(3, 6), SpreadAngle = Vector2.new(14, 14),
			WindAffectsDrag = true, Drag = 0.7, Acceleration = V3(0, 1.4, 0),
		})
	end
	if not car.smoke then
		return
	end
	local share = math.clamp((hurt - D.Smoke) / (100 - D.Smoke), 0, 1)
	local grey = 150 - share * 118
	car.smoke.Enabled = on
	car.smoke.Color = ColorSequence.new(rgb(grey, grey * 0.98, grey * 0.96))
	car.smoke.Transparency = fade(0.86 - share * 0.4)
	car.smoke.Size = NumberSequence.new(0.5 + share, 3 + share * 4)
	car.smoke.Rate = (6 + share * 14) * Settings.level().Particles
	if stalled and not burning and share < 0.5 then -- steam: white, thick, quick
		car.smoke.Color = ColorSequence.new(rgb(236, 236, 232))
		car.smoke.Transparency = fade(0.5)
		car.smoke.Size = NumberSequence.new(1.2, 5)
		car.smoke.Rate = 26 * Settings.level().Particles
	end
	if burning and not car.flames then
		car.flames = emitter(car.hood, {
			Texture = FIRE, Color = ColorSequence.new(rgb(255, 196, 110), rgb(214, 72, 24)), LightEmission = 0.75, LightInfluence = 0, Brightness = 4,
			Size = NumberSequence.new(3, 0.6), Transparency = fade(0.05), Rate = 60, Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(4, 8), SpreadAngle = Vector2.new(12, 12),
		})
		car.fire = Instance.new("PointLight")
		car.fire.Color, car.fire.Range, car.fire.Brightness = rgb(255, 142, 58), 26, 2.4
		car.fire.Parent = car.hood
		car.crackle = Instance.new("AudioPlayer")
		local speaker, wire = Instance.new("AudioEmitter"), Instance.new("Wire")
		car.crackle.Asset, car.crackle.Looping, car.crackle.Volume = "rbxassetid://84505057446001", true, 1.2 * Settings.get("Volume")
		speaker:SetDistanceAttenuation({ [0] = 1, [12] = 0.8, [60] = 0.2, [130] = 0 })
		wire.SourceInstance, wire.TargetInstance = car.crackle, speaker
		car.crackle.Parent, speaker.Parent, wire.Parent = car.hood, car.hood, car.hood
	end
	if car.flames then
		car.flames.Enabled, car.fire.Enabled = burning, burning
		if burning and not car.crackle.IsPlaying then
			car.crackle:Play()
		elseif not burning and car.crackle.IsPlaying then
			car.crackle:Stop()
		end
	end
end

-- Red and blue, one side and then the other, and the wail.
local function bar(car)
	local how = car.model:GetAttribute("Siren")
	if not car.def.Bar or not how and not car.bar then
		return
	end
	if not car.bar then
		local spot = car.def.Bar
		car.bar = { sides = {} }
		for i, color in { RED, BLUE } do
			local at = place(car, "Bar", V3(i == 1 and -spot.X or spot.X, spot.Y, spot.Z))
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Shadows = color, 34, 0, false
			light.Parent = at
			local gui = Instance.new("BillboardGui")
			gui.Size, gui.LightInfluence, gui.MaxDistance, gui.Brightness = UDim2.fromScale(4.6, 3.4), 0, 600, 2.4
			local image = Instance.new("ImageLabel")
			image.Size, image.BackgroundTransparency, image.Image, image.ImageColor3 = UDim2.fromScale(1, 1), 1, GLOW, color
			image.Parent, gui.Parent = gui, at
			car.bar.sides[i] = { light = light, gui = gui }
		end
		local at = car.bar.sides[1].light.Parent
		local wail, speaker, wire = Instance.new("AudioPlayer"), Instance.new("AudioEmitter"), Instance.new("Wire")
		wail.Asset, wail.Looping = "rbxassetid://9112871933", true
		wail.PlaybackRegion, wail.LoopRegion = NumberRange.new(4, 13), NumberRange.new(4, 13)
		speaker:SetDistanceAttenuation({ [0] = 0.8, [30] = 0.55, [120] = 0.2, [420] = 0 })
		wire.SourceInstance, wire.TargetInstance = wail, speaker
		wail.Parent, speaker.Parent, wire.Parent = at, at, at
		car.bar.wail = wail
	end
	car.bar.on = how ~= nil
	car.bar.wail.Volume = 0.5 * Settings.get("Volume")
	if how == 2 and not car.bar.wail.IsPlaying then
		car.bar.wail:Play()
	elseif how ~= 2 and car.bar.wail.IsPlaying then
		car.bar.wail:Stop()
	end
	if not how then
		for _, side in car.bar.sides do
			side.light.Brightness, side.gui.Enabled = 0, false
		end
	end
end

-- Signs somebody's been at it ------------------------------------------------------------
-- Broken safety glass reads as dull grey crumbs. Never Glass material: small Glass pieces catch the
-- streetlights and bloom into glowing white squares.
local GLASS = rgb(92, 100, 100)
local function bit(car, folder, size, cf, color, material, see)
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material or Enum.Material.SmoothPlastic
	p.Reflectance = 0
	p.Transparency = see or 0
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless = false, false, false, false, true
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = car.root, p, p
	p.Parent = folder
	return p
end
local function signs(car, fresh)
	local model, root, def = car.model, car.root, car.def
	local old = root:FindFirstChild("Signs")
	if old then
		old:Destroy()
	end
	local smashed, wired = model:GetAttribute("Smashed"), model:GetAttribute("Wired")
	if not smashed and not wired then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Signs"
	local cabin = def.Cabin
	-- measured from the ground under the middle of the car, like Motors' places
	local ground = root.CFrame * CFrame.new(0, -def.Low[4], -def.Low[5])
	local side = -cabin[1] / 2 - 0.02 -- the driver's side is -X
	local doorZ = def.Door.Z + 0.4
	local winY = cabin[4] + cabin[2] * 0.12
	if smashed then
		-- what's left in the frame: a thin fringe of crumbs along the bottom of it, flat to the door.
		-- (No dark patch over the window: the body is one mesh with the windows painted on, and a flat
		-- slab never fits their slanted shape.)
		local rng = Random.new(#model.Name)
		local h, w = cabin[2] * 0.62, 2.6
		for i = 1, 11 do
			local z = doorZ + (i - 6) / 5.4 * (w * 0.42) + rng:NextNumber(-0.05, 0.05)
			local tooth = bit(car, folder, V3(0.03, rng:NextNumber(0.04, 0.1), rng:NextNumber(0.06, 0.16)), ground * CFrame.new(side + 0.02, winY - h * 0.43 + 0.03, z) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), 0, 0), GLASS, nil, 0.4)
			tooth.Name = "Glass"
		end
		-- bits on the seat
		for i = 1, 6 do
			bit(car, folder, V3(0.1, 0.03, 0.1), ground * CFrame.new(-1.5 + rng:NextNumber(-0.5, 0.5), def.Low[4] + def.Low[2] / 2 - 0.3, def.Door.Z + rng:NextNumber(-0.4, 0.8)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), GLASS, nil, 0.2)
		end
		if fresh then -- it just went: a burst, and glass left on the road where it happened
			Fx.burst("Glass", ground * CFrame.new(side, winY, doorZ) * CFrame.Angles(0, -math.pi / 2, 0), 1.6, 1.4)
			local spill = Instance.new("Folder")
			spill.Name = "GlassOnRoad"
			for i = 1, 14 do
				local p = Instance.new("Part")
				p.Size = V3(rng:NextNumber(0.08, 0.22), 0.03, rng:NextNumber(0.08, 0.22))
				p.CFrame = ground * CFrame.new(side - rng:NextNumber(0.2, 2.2), 0.03, doorZ + rng:NextNumber(-1.4, 1.4)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
				p.Color, p.Material, p.Transparency, p.Reflectance = GLASS, Enum.Material.SmoothPlastic, 0.2, 0
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
				p.Parent = spill
			end
			spill.Parent = workspace
			task.delay(240, spill.Destroy, spill)
		end
	end
	if wired then
		-- under the wheel: the column's plastic hanging off, the wires pulled out and twisted
		-- Measured from the driver's seat, so it sits low under the wheel in every car (never up on the
		-- dash, where it showed through the windshield).
		local seat = model:FindFirstChild("Seat1", true)
		local column = seat and seat.CFrame * CFrame.new(0, 0.75, -1.05)
			or ground * CFrame.new(-1.5, def.Low[4] + def.Low[2] / 2 + 0.6, def.Door.Z - 1.2)
		bit(car, folder, V3(0.5, 0.06, 0.6), column * CFrame.new(0, -0.3, 0.1) * CFrame.Angles(0.9, 0, 0.3), rgb(28, 28, 30), Enum.Material.SmoothPlastic).Name = "Cover"
		local colors = { rgb(110, 34, 30), rgb(120, 104, 40), rgb(22, 22, 24), rgb(36, 56, 96), rgb(110, 34, 30) }
		for i, c in colors do
			local swing = (i - 3) * 0.06
			local len = 0.3 + (i % 3) * 0.1
			local wire = bit(car, folder, V3(0.035, len, 0.035), column * CFrame.new(swing, -0.2 - len / 2, (i % 2) * 0.06) * CFrame.Angles((i % 2 - 0.5) * 0.4, 0, swing), c, Enum.Material.SmoothPlastic)
			wire.Name = "Wire"
		end
		bit(car, folder, V3(0.12, 0.1, 0.12), column * CFrame.new(0.02, -0.55, 0.03), rgb(20, 20, 22), Enum.Material.Fabric).Name = "Tape" -- the twist, taped
	end
	folder.Parent = root
end

-- A door swinging open while somebody climbs in or out (model attribute Door = the seat, from
-- Server.Cars). The body is one piece, so for that second we cover its door with the dark opening
-- and swing a door of the same paint out on its hinge.
local DARK = rgb(16, 16, 18)
local function doorPiece(size, color, material, see)
	local p = Instance.new("Part")
	p.Size, p.Color, p.Material, p.Transparency = size, color, material or Enum.Material.SmoothPlastic, see or 0
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, true
	return p
end
local function swing(car)
	local model, def = car.model, car.def
	local index = model:GetAttribute("Door")
	if index then
		car.doorIndex = index
	end
	car.doorWant = index and 1 or 0
	if car.doorRun or not index then
		return
	end
	local low, cabin = def.Low, def.Cabin
	local side = index % 2 == 1 and -1 or 1
	local seatZ = def.Door.Z + (index > 2 and 3.8 or 0.2)
	local L = index > 2 and 3 or 3.4
	local front = seatZ + 0.1 - L / 2
	local sill, belt, roof = low[4] - low[2] / 2 + 0.45, low[4] + low[2] / 2 - 0.05, cabin[4] + cabin[2] / 2 - 0.2
	local skin, glassX = low[1] / 2 + 0.03, cabin[1] / 2 + 0.03
	local body = model:FindFirstChild("Body")
	local look = body and body:FindFirstChildOfClass("SurfaceAppearance")
	local paint = (look and look.Color or rgb(120, 120, 120)):Lerp(rgb(20, 20, 20), 0.5)
	local folder = Instance.new("Folder")
	folder.Name = "Door"
	local hole = { -- { part, where in the car's ground frame }
		{ doorPiece(V3(0.05, belt - sill, L), DARK), CFrame.new(side * skin, (sill + belt) / 2, front + L / 2) },
		{ doorPiece(V3(0.05, roof - belt, L * 0.92), DARK), CFrame.new(side * glassX, (belt + roof) / 2, front + L / 2) },
	}
	local hinge = CFrame.new(side * (skin + 0.06), 0, front)
	local leaf = { -- swings: where in the hinge's frame
		{ doorPiece(V3(0.14, belt - sill, L), paint, Enum.Material.Metal), CFrame.new(0, (sill + belt) / 2, L / 2) },
		{ doorPiece(V3(0.06, roof - belt - 0.15, L * 0.86), rgb(22, 26, 30), Enum.Material.SmoothPlastic, 0.45), CFrame.new(side * (glassX - skin) * 0.6, (belt + roof) / 2 - 0.05, L * 0.5) },
		{ doorPiece(V3(0.1, 0.14, L * 0.9), paint, Enum.Material.Metal), CFrame.new(side * (glassX - skin) * 0.7, roof - 0.07, L * 0.48) },
		{ doorPiece(V3(0.1, roof - belt, 0.14), paint, Enum.Material.Metal), CFrame.new(side * (glassX - skin) * 0.6, (belt + roof) / 2, L * 0.93) },
		{ doorPiece(V3(0.08, 0.1, 0.5), rgb(30, 30, 30)), CFrame.new(side * 0.08, belt - 0.35, L * 0.8) }, -- the handle
	}
	for _, piece in hole do
		piece[1].Parent = folder
	end
	for _, piece in leaf do
		piece[1].Parent = folder
	end
	-- the hidden compartment in the door (model attribute Panel): the trim on the inside drops away from
	-- a dark hole. Closed, the trim sits flush over it.
	local trimH, trimL, trimY = (belt - sill) * 0.62, L * 0.62, sill + (belt - sill) * 0.12
	local cavity = doorPiece(V3(0.03, trimH * 0.9, trimL * 0.9), DARK)
	local trim = doorPiece(V3(0.05, trimH, trimL), rgb(74, 68, 60), Enum.Material.Fabric)
	cavity.Parent, trim.Parent = folder, folder
	local panelOpen = 0
	folder.Parent = workspace
	car.doorRun = true
	local open = 0
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		local root = car.root
		if not root.Parent or not model.Parent then
			open = 0
			car.doorWant = 0
		end
		open += math.clamp(car.doorWant - open, -dt * 4.5, dt * 3.4)
		if open <= 0 and car.doorWant == 0 then
			connection:Disconnect()
			folder:Destroy()
			car.doorRun = nil
			if model:GetAttribute("Door") then -- opened again while it was shutting
				swing(car)
			end
			return
		end
		local ground = root.CFrame * CFrame.new(0, -low[4], -low[5])
		for _, piece in hole do
			piece[1].CFrame = ground * piece[2]
		end
		local turned = ground * hinge * CFrame.Angles(0, side * 1.1 * math.sin(open * math.pi / 2), 0)
		for _, piece in leaf do
			piece[1].CFrame = turned * piece[2]
		end
		panelOpen += math.clamp(((model:GetAttribute("Panel") and car.doorIndex == 2) and 1 or 0) - panelOpen, -dt * 3, dt * 2.2)
		cavity.CFrame = turned * CFrame.new(-side * 0.075, trimY + trimH / 2, L * 0.5)
		trim.CFrame = turned * CFrame.new(-side * 0.1, trimY, L * 0.5) * CFrame.Angles(0, 0, side * 0.62 * math.sin(panelOpen * math.pi / 2)) * CFrame.new(0, trimH / 2, 0)
	end)
end

-- A burning car going up (model attribute Blown = server time, Server.Cars.explode). Layered so it
-- doesn't look cheap: a white flash, a fireball that rolls up into black smoke, a dust ring along
-- the ground, sparks and burning pieces of the car, the glass blown out, the car jumping on its
-- wheels, and the camera shaking for anybody close.
local TweenService = game:GetService("TweenService")
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local shaking = {} -- { at, strength, until }

local function seq(points) -- { { time, value } } -> NumberSequence
	local list = {}
	for _, p in points do
		table.insert(list, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(list)
end

local function shake(center)
	local camera = workspace.CurrentCamera
	local away = (camera.CFrame.Position - center).Magnitude
	if away > 140 then
		return
	end
	local strength = math.clamp(1 - away / 140, 0, 1) ^ 1.6 * 2.2
	table.insert(shaking, { os.clock(), strength, os.clock() + 0.6 + strength * 0.5 })
end
RunService:BindToRenderStep("CarBlastShake", Enum.RenderPriority.Camera.Value + 2, function()
	if #shaking == 0 then
		return
	end
	local now, pitch, yaw = os.clock(), 0, 0
	for i = #shaking, 1, -1 do
		local s = shaking[i]
		if now > s[3] then
			table.remove(shaking, i)
		else
			local left = 1 - (now - s[1]) / (s[3] - s[1])
			pitch += math.noise(now * 22, 1.3) * s[2] * left * left
			yaw += math.noise(now * 22, 7.9) * s[2] * left * left
		end
	end
	local camera = workspace.CurrentCamera
	camera.CFrame *= CFrame.Angles(math.rad(pitch), math.rad(yaw), 0)
end)

local function anchor(cf, size)
	local part = Instance.new("Part")
	part.Name, part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Transparency = "Blast", true, false, false, false, 1
	part.Size, part.CFrame = size or V3(1, 1, 1), cf
	part.Parent = workspace
	return part
end

local function piece(at, color, size, material, way, fire)
	local bit = Instance.new("Part")
	bit.Name, bit.Size, bit.Color, bit.Material = "Wreckage", size, color, material
	bit.CanQuery, bit.CanTouch, bit.CollisionGroup = false, false, "Cars"
	bit.CFrame = CFrame.new(at) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
	bit.Parent = workspace
	bit.AssemblyLinearVelocity = way
	bit.AssemblyAngularVelocity = V3(math.random(-14, 14), math.random(-14, 14), math.random(-14, 14))
	if fire then
		emitter(bit, {
			Texture = FIRE, Color = ColorSequence.new(rgb(255, 200, 120), rgb(220, 80, 30)), LightEmission = 0.8, LightInfluence = 0,
			Size = NumberSequence.new(1.1, 0.2), Transparency = fade(0.1), Rate = 40, Lifetime = NumberRange.new(0.25, 0.5), Speed = NumberRange.new(0.5, 2),
		})
		emitter(bit, {
			Texture = SMOKE, Color = ColorSequence.new(rgb(40, 38, 36)), Size = NumberSequence.new(0.8, 3), Transparency = fade(0.6),
			Rate = 14, Lifetime = NumberRange.new(1, 2), Speed = NumberRange.new(0.5, 1.5),
		})
	end
	task.delay(7, function()
		for _, e in bit:GetChildren() do
			if e:IsA("ParticleEmitter") then
				e.Enabled = false
			end
		end
		TweenService:Create(bit, TweenInfo.new(3), { Transparency = 1 }):Play()
		task.wait(3.2)
		bit:Destroy()
	end)
end

local function blast(car)
	local model, root, def = car.model, car.root, car.def
	local blown = model:GetAttribute("Blown")
	if not blown or workspace:GetServerTimeNow() - blown > 3 or car.blown == blown or not root.Parent then
		return -- old news (it streamed in after)
	end
	car.blown = blown
	local low = def.Low
	local ground = root.CFrame * CFrame.new(0, -low[4], -low[5])
	local center = (ground * CFrame.new(0, low[2] * 0.55, 0)).Position
	local level = Settings.level().Particles
	local function emit(e, n)
		e:Emit(math.max(1, math.round(n * level)))
	end
	shake(center)

	-- the flash
	local core = anchor(CFrame.new(center), V3(1, 1, 1))
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = rgb(255, 196, 120), 70, 14, true
	light.Parent = core
	TweenService:Create(light, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0, Range = 30 }):Play()
	local flash = emitter(core, { -- the first instant: white-hot, big, gone
		Texture = FIRE, Enabled = false, LightEmission = 1, LightInfluence = 0, Brightness = 8,
		Color = ColorSequence.new(rgb(255, 250, 236), rgb(255, 200, 120)), Size = seq({ { 0, 10 }, { 1, 16 } }),
		Transparency = seq({ { 0, 0.1 }, { 1, 1 } }), Lifetime = NumberRange.new(0.12, 0.22), Speed = NumberRange.new(0, 4), SpreadAngle = Vector2.new(180, 180),
	})
	emit(flash, 8)

	-- the fireball: one burst every way, one rolling up out of it
	local ball = emitter(core, {
		Texture = FIRE, Enabled = false, LightEmission = 0.9, LightInfluence = 0, Brightness = 5,
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 246, 214)), ColorSequenceKeypoint.new(0.25, rgb(255, 178, 74)), ColorSequenceKeypoint.new(0.7, rgb(206, 64, 18)), ColorSequenceKeypoint.new(1, rgb(60, 24, 14)) }),
		Size = seq({ { 0, 3 }, { 0.3, 11 }, { 1, 15 } }), Transparency = seq({ { 0, 0 }, { 0.6, 0.2 }, { 1, 1 } }),
		Lifetime = NumberRange.new(0.7, 1.2), Speed = NumberRange.new(16, 34), SpreadAngle = Vector2.new(180, 180), Drag = 5,
		Acceleration = V3(0, 22, 0),
	})
	emit(ball, 46)
	local rise = emitter(core, {
		Texture = FIRE, Enabled = false, LightEmission = 0.8, LightInfluence = 0, Brightness = 4, EmissionDirection = Enum.NormalId.Top,
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 214, 140)), ColorSequenceKeypoint.new(0.5, rgb(232, 96, 30)), ColorSequenceKeypoint.new(1, rgb(50, 22, 14)) }),
		Size = seq({ { 0, 5 }, { 0.4, 13 }, { 1, 18 } }), Transparency = seq({ { 0, 0.05 }, { 0.7, 0.35 }, { 1, 1 } }),
		Lifetime = NumberRange.new(1.2, 1.9), Speed = NumberRange.new(24, 42), SpreadAngle = Vector2.new(22, 22), Drag = 2.6,
	})
	emit(rise, 22)
	-- black smoke that the fireball turns into, climbing for a while
	local smoke = emitter(core, {
		Texture = SMOKE, Enabled = false, EmissionDirection = Enum.NormalId.Top, LightInfluence = 0.5,
		Color = ColorSequence.new(rgb(26, 24, 23), rgb(56, 52, 49)), Size = seq({ { 0, 7 }, { 0.4, 18 }, { 1, 30 } }),
		Transparency = seq({ { 0, 1 }, { 0.08, 0.15 }, { 0.6, 0.4 }, { 1, 1 } }), Lifetime = NumberRange.new(6, 10),
		Speed = NumberRange.new(16, 32), SpreadAngle = Vector2.new(32, 32), Drag = 1.1, Acceleration = V3(0, 9, 0), WindAffectsDrag = true,
	})
	task.delay(0.12, emit, smoke, 30)
	task.delay(0.6, function() -- then a black column that keeps climbing a while
		smoke.Speed, smoke.Rate, smoke.Enabled = NumberRange.new(8, 14), 4 * level, true
		task.wait(18)
		smoke.Enabled = false
	end)
	-- the dust ring along the ground: eight puffs pointing out all around
	local floor = anchor(ground * CFrame.new(0, 0.6, 0))
	for i = 1, 8 do
		local at = Instance.new("Attachment")
		at.CFrame = CFrame.Angles(0, i * math.pi / 4, 0)
		at.Parent = floor
		local ring = emitter(at, {
			Texture = SMOKE, Enabled = false, EmissionDirection = Enum.NormalId.Front,
			Color = ColorSequence.new(rgb(96, 88, 78)), Size = seq({ { 0, 2.5 }, { 1, 8 } }), Transparency = seq({ { 0, 0.55 }, { 1, 1 } }),
			Lifetime = NumberRange.new(0.7, 1.2), Speed = NumberRange.new(38, 58), SpreadAngle = Vector2.new(4, 20), Drag = 3.6,
		})
		emit(ring, 8)
	end
	-- sparks and glowing bits
	local sparks = emitter(core, {
		Texture = SPARK, Enabled = false, LightEmission = 1, LightInfluence = 0, Brightness = 6,
		Color = ColorSequence.new(rgb(255, 210, 130), rgb(255, 110, 40)), Size = seq({ { 0, 0.35 }, { 1, 0 } }),
		Lifetime = NumberRange.new(1, 2.4), Speed = NumberRange.new(40, 95), SpreadAngle = Vector2.new(70, 70),
		EmissionDirection = Enum.NormalId.Top, Acceleration = V3(0, -70, 0), Drag = 0.6,
	})
	emit(sparks, 140)

	-- the glass goes, and pieces of the car fly
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and (part.Material == Enum.Material.Glass or part.Name:find("Glass") or part.Name:find("Window")) and part.Transparency < 1 then
			Fx.burst("Glass", part.CFrame * CFrame.Angles(math.rad(-90), 0, 0), 2.2, 2)
			part.LocalTransparencyModifier = 1
		end
	end
	local body = model:FindFirstChild("Body")
	local paint = body and body.Color or rgb(40, 38, 36)
	local pieces = math.max(3, math.round(10 * level))
	for i = 1, pieces do
		local out = CFrame.Angles(0, math.random() * math.pi * 2, 0).LookVector
		local big = i <= 2
		piece(center + out * 1.5 + V3(0, 1, 0), i % 3 == 0 and paint:Lerp(rgb(30, 28, 26), 0.6) or rgb(38, 36, 34),
			big and V3(2.6, 0.18, 2) or V3(math.random(4, 14) / 10, math.random(2, 8) / 10, math.random(4, 14) / 10),
			big and Enum.Material.Metal or Enum.Material.CorrodedMetal,
			out * math.random(18, 42) + V3(0, math.random(40, 75), 0), i <= 5)
	end

	-- the car jumps on its wheels and comes down hard
	local base = model:GetPivot()
	local side = math.random() < 0.5 and -1 or 1
	local started = os.clock()
	local hop
	hop = RunService.Heartbeat:Connect(function()
		local t = os.clock() - started
		if not model.Parent or not root.Anchored then
			hop:Disconnect()
			return
		end
		if t > 0.7 then
			model:PivotTo(base)
			hop:Disconnect()
			return
		end
		local up = math.sin(math.min(t / 0.7, 1) * math.pi)
		model:PivotTo(base * CFrame.new(0, up * 2.6, 0) * CFrame.Angles(math.rad(up * 7), 0, math.rad(up * 9 * side)))
	end)

	task.delay(32, function()
		core:Destroy()
		floor:Destroy()
	end)
end

local function add(model)
	task.spawn(function()
		local root = model:WaitForChild("Chassis", 10)
		local def = Motors.Kinds[model:GetAttribute("Kind") or ""]
		if not root or not def or not model.Parent then
			return
		end
		local car = { model = model, root = root, def = def }
		cars[model] = car
		engine(car)
		bar(car)
		for _, name in { "Hurt", "Burning", "Stalled" } do
			model:GetAttributeChangedSignal(name):Connect(function()
				engine(car)
			end)
		end
		model:GetAttributeChangedSignal("Chirp"):Connect(function() -- the owner's keys: the corners blink orange twice
			local lights = {}
			for _, x in { -1, 1 } do
				for _, z in { -1, 1 } do
					local spot = Instance.new("Attachment")
					spot.Position = Vector3.new(x * def.Low[1] * 0.42, def.Low[2] * 0.1, z * (def.Low[3] / 2 + 0.3))
					spot.Parent = root
					local glow = Instance.new("PointLight")
					glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(255, 150, 40), 7, 2.2
					glow.Parent = spot
					table.insert(lights, glow)
				end
			end
			for i = 1, 4 do
				for _, glow in lights do
					glow.Enabled = i % 2 == 1
				end
				task.wait(0.16)
			end
			for _, glow in lights do
				glow.Parent:Destroy()
			end
		end)
		model:GetAttributeChangedSignal("Siren"):Connect(function()
			bar(car)
		end)
		model:GetAttributeChangedSignal("Blown"):Connect(function()
			blast(car)
		end)
		model:GetAttributeChangedSignal("Door"):Connect(function()
			swing(car)
		end)
		swing(car)
		signs(car, false)
		for _, name in { "Smashed", "Wired" } do
			model:GetAttributeChangedSignal(name):Connect(function()
				signs(car, name == "Smashed" and model:GetAttribute("Smashed") == true)
			end)
		end
		model:GetAttributeChangedSignal("Dented"):Connect(function() -- the windshield goes, and the paint flies
			if model:GetAttribute("Dented") and root.Parent then
				local nose = root.CFrame * CFrame.new(0, def.Low[2] * 0.4, -def.Low[3] / 2)
				Fx.burst("Glass", nose * CFrame.Angles(math.rad(50), 0, 0), 2.4, 2)
				Fx.burst("Metal", nose, 2, 2)
			end
		end)
	end)
end
CollectionService:GetInstanceAddedSignal("Car"):Connect(add)
CollectionService:GetInstanceRemovedSignal("Car"):Connect(function(model)
	cars[model] = nil
end)
for _, model in CollectionService:GetTagged("Car") do
	add(model)
end

-- Dust behind cars on dirt and sand: a check a few times a second for the ones close enough to see.
local DUSTY = {
	[Enum.Material.Sand] = rgb(186, 164, 128), [Enum.Material.Ground] = rgb(150, 128, 98), [Enum.Material.Mud] = rgb(140, 118, 92),
	[Enum.Material.Sandstone] = rgb(178, 140, 104), [Enum.Material.Salt] = rgb(200, 192, 176), [Enum.Material.Rock] = rgb(150, 140, 128),
}
local below = RaycastParams.new()
below.FilterType = Enum.RaycastFilterType.Include
below.FilterDescendantsInstances = { workspace.Terrain }
local function dust(car, camera)
	local speed = car.root.AssemblyLinearVelocity.Magnitude
	local far = (car.root.Position - camera).Magnitude
	local color
	if speed > 14 and far < 900 then
		local hit = workspace:Raycast(car.root.Position + V3(0, 1, 0), V3(0, -10, 0), below)
		color = hit and DUSTY[hit.Material]
	end
	if color and not car.dust then
		local low = car.def.Low
		car.dust = emitter(place(car, "Dust", V3(0, 0.6, (low and low[3] or 16) * 0.45)), {
			Texture = SMOKE, LightInfluence = 1, Lifetime = NumberRange.new(2.5, 4.5), Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(40, 20),
			WindAffectsDrag = true, Drag = 1.2, Acceleration = V3(0, 1, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20),
		})
	end
	if car.dust then
		car.dust.Enabled = color ~= nil
		if color then
			local share = math.clamp((speed - 14) / 50, 0, 1)
			car.dust.Color = ColorSequence.new(color)
			car.dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2 + share * 2), NumberSequenceKeypoint.new(1, 9 + share * 9) })
			car.dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
			car.dust.Rate = (10 + share * 30) * Settings.level().Particles
		end
	end
end
task.spawn(function()
	while true do
		task.wait(0.3)
		local camera = workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position
		if camera then
			for _, car in cars do
				if car.root.Parent then
					local ok = pcall(dust, car, camera)
					if not ok and car.dust then
						car.dust.Enabled = false
					end
				end
			end
		end
	end
end)

-- two quick flashes on one side, two on the other
RunService.PreRender:Connect(function()
	local beat = (os.clock() * 2.1) % 1
	for _, car in cars do
		if car.bar and car.bar.on then
			for i, side in car.bar.sides do
				local at = (beat + (i - 1) * 0.5) % 1
				local lit = at < 0.14 or at > 0.22 and at < 0.4
				if side.lit ~= lit then
					side.lit = lit
					side.light.Brightness, side.gui.Enabled = lit and 2.4 or 0, lit
				end
			end
		end
		if car.fire and car.fire.Enabled then
			car.fire.Brightness = 2.2 + math.noise(os.clock() * 9, 4) * 1.4
		end
	end
end)

return {}
