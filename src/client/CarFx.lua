--[[
	CarFx: what a car gives off. Smoke when it's been through too much, fire when
	the engine goes, and the lights and siren on a police car. The server says
	what state it's in (the attributes Hurt, Burning and Siren on the car).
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
	local on = hurt >= D.Smoke or burning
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
		for _, name in { "Hurt", "Burning" } do
			model:GetAttributeChangedSignal(name):Connect(function()
				engine(car)
			end)
		end
		model:GetAttributeChangedSignal("Siren"):Connect(function()
			bar(car)
		end)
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
