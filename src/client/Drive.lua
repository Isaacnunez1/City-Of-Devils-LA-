--[[
	Drive: cars, on your device. When you're behind the wheel this runs the car
	(Shared.Chassis), points the camera where you're going and shows your speed.
	For every car near you it turns the wheels, works the springs, plays the
	engine and puts the right words on the doors.
	  W S or the triggers = gas and brake, A D or the stick = steer,
	  Space = handbrake, E = get out, H = horn, Shift = burn Redline
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Chassis = require(ReplicatedStorage.Shared.Chassis)
local Weapons = require(ReplicatedStorage.Shared.Weapons)
local Motors = require(ReplicatedStorage.Shared.Motors)
local Config = require(ReplicatedStorage.Shared.Config)
local Audio = require(script.Parent.Audio)
local Folks = require(script.Parent.Folks)
local Pockets = require(script.Parent.Pockets)
local Settings = require(script.Parent.Settings)
local UIKit = require(script.Parent.UIKit)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local controls = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")):GetControls()

local NEAR = 190 -- past this a car's wheels don't need to turn
local HEAR = 130
local ANG, V3 = CFrame.Angles, Vector3.new

local cars = {} -- [model] = chassis, plus what this module remembers about it
local riding, driving = nil, false -- the car you're in, and whether you're at the wheel

-- A gun out of the window: the gun has the camera then (Client.Guns), not the car.
local function armed()
	local tool = riding and player.Character and player.Character:FindFirstChildOfClass("Tool")
	return tool ~= nil and tool:GetAttribute("IsGun") == true
end

-- Engines: three recordings, blended by how hard it's working ------------------------------
local LOOPS = { { 5257533692, 0.32, 0.9 }, { 5257534962, 0.6, 1 }, { 5257536258, 1, 1 } } -- { recording, where in the rev range it was made, loudness }
local GEARS = { 0.3, 0.52, 0.76, 1.02 } -- share of top speed where it shifts
local function engine(car)
	local spot = Instance.new("Attachment")
	spot.Name = "Engine"
	spot.Position = V3(0, 0, -car.def.Low[3] * 0.3)
	local filter, emitter = Instance.new("AudioFilter"), Instance.new("AudioEmitter")
	filter.FilterType = Enum.AudioFilterType.Lowpass12dB
	filter.Frequency = 6000
	emitter:SetDistanceAttenuation({ [0] = 1, [12] = 0.8, [50] = 0.25, [HEAR] = 0 })
	local out = Instance.new("Wire")
	out.SourceInstance, out.TargetInstance, out.Parent = filter, emitter, spot
	filter.Parent, emitter.Parent = spot, spot
	local loops = {}
	for i, loop in LOOPS do
		local sound = Instance.new("AudioPlayer")
		sound.Asset = "rbxassetid://" .. string.format("%d", loop[1])
		sound.Looping, sound.Volume = true, 0
		local wire = Instance.new("Wire")
		wire.SourceInstance, wire.TargetInstance, wire.Parent = sound, filter, sound
		sound.Parent = spot
		sound:Play()
		loops[i] = sound
	end
	local squeal = Instance.new("AudioPlayer") -- tires
	squeal.Asset = "rbxassetid://9113661510"
	squeal.Looping, squeal.Volume, squeal.PlaybackRegion = true, 0, NumberRange.new(1.2, 2.6)
	squeal.LoopRegion = NumberRange.new(1.2, 2.6)
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance, wire.Parent = squeal, filter, squeal
	squeal.Parent = spot
	squeal:Play()
	spot.Parent = car.root
	car.engine = { spot = spot, loops = loops, filter = filter, squeal = squeal, revs = 0.2 }
end

local function rev(car, dt)
	local e = car.engine
	local share = math.clamp(math.abs(car.speed) / car.def.Top, 0, 1)
	local low = 0
	local goal = 0.24
	for _, high in GEARS do
		if share <= high then
			goal = 0.24 + 0.66 * (share - low * 0.45) / (high - low * 0.45)
			break
		end
		low = high
	end
	local gas = car.gas or 0.5
	goal = math.clamp(goal + gas * 0.12 + (car.model:GetAttribute("Boost") and 0.3 or 0), 0.22, 1.25)
	e.revs += (goal - e.revs) * (1 - math.exp(-7 * dt))
	local inside = car == riding
	local loud = Settings.get("Volume") * (0.16 + gas * 0.16 + share * 0.1)
	e.filter.Frequency = (inside and 1500 or 4200) + gas * 1400
	for i, loop in LOOPS do
		local off = math.abs(e.revs - loop[2]) / 0.36
		e.loops[i].Volume = math.max(0, 1 - off) ^ 0.6 * loud * loop[3]
		e.loops[i].PlaybackSpeed = math.clamp(e.revs / loop[2], 0.6, 1.5) * car.def.Pitch
	end
	e.squeal.Volume = math.clamp(car.skid * 1.4 - 0.15, 0, 1) * 0.42 * Settings.get("Volume")
end

-- Redline burns red: two flames out of the back, and the street lights up behind you ---------
local function flame(car, on)
	local fire = car.fire
	if not fire then
		if not on then
			return
		end
		fire = {}
		for _, side in { -0.55, 0.55 } do
			local spot = Instance.new("Attachment")
			spot.Name = "Flame"
			spot.CFrame = CFrame.new(car.def.Tail.X * side, 1.05 - car.def.Low[4], car.def.Low[3] / 2 + 0.35) * ANG(0, math.pi, 0)
			local jet = Instance.new("ParticleEmitter")
			jet.Texture = "rbxasset://textures/particles/fire_main.dds"
			jet.EmissionDirection = Enum.NormalId.Front
			jet.LightEmission, jet.LightInfluence, jet.Brightness = 1, 0, 3
			jet.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 190)), ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 66, 34)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 6, 10)) })
			jet.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.35, 0.9), NumberSequenceKeypoint.new(1, 0.1) })
			jet.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.6, 0.45), NumberSequenceKeypoint.new(1, 1) })
			jet.Lifetime, jet.Rate, jet.Speed = NumberRange.new(0.1, 0.2), 90, NumberRange.new(15, 24)
			jet.SpreadAngle, jet.Rotation, jet.LockedToPart = Vector2.new(5, 5), NumberRange.new(0, 360), true
			jet.Enabled, jet.Parent = false, spot
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Enabled = Color3.fromRGB(255, 70, 34), 11, 1.2, false
			light.Parent = spot
			spot.Parent = car.root
			table.insert(fire, { jet = jet, light = light })
		end
		car.fire = fire
	end
	for _, one in fire do
		one.jet.Enabled, one.light.Enabled = on, on
		if on then
			one.light.Brightness = 2.4 + math.noise(os.clock() * 14, 3) * 1.6
		end
	end
end

-- The people inside: you can't see through these windows ----------------------------------------
local function veil(character)
	local hidden = character:GetAttribute("InCar") and 1 or 0
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			item.LocalTransparencyModifier = hidden
		end
	end
end
Folks.watch(function(character)
	character:GetAttributeChangedSignal("InCar"):Connect(function()
		veil(character)
	end)
	character.DescendantAdded:Connect(function(item)
		if character:GetAttribute("InCar") and (item:IsA("BasePart") or item:IsA("Decal")) then
			item.LocalTransparencyModifier = 1
		end
	end)
	if character:GetAttribute("InCar") then
		veil(character)
	end
end)

-- What the doors say ---------------------------------------------------------------------------------
local function friendly(model)
	local id = tostring(player.UserId)
	return tostring(model:GetAttribute("OwnerId")) == id or ("," .. (model:GetAttribute("Friends") or "") .. ","):find("," .. id .. ",", 1, true) ~= nil
end

local function carrying(kind)
	for _, entry in Pockets.goods do
		if entry.K == kind then
			return true
		end
	end
	return false
end
local function carryingCan()
	return carrying("Can")
end

local function label(car)
	local model = car.model
	local ours = friendly(model)
	local driver = (model:GetAttribute("Driver") or 0) ~= 0
	local stranger = model:GetAttribute("Driver") == -1 -- somebody who lives here is at the wheel
	local slow = (car.root.Anchored or car.root.AssemblyLinearVelocity.Magnitude < 7) and not model:GetAttribute("Strip") -- a parked car can keep a stale speed here
	local open, thief = model:GetAttribute("Open"), model:GetAttribute("Holder") == model:GetAttribute("Driver")
	local function set(part, name, on)
		local handle = model:FindFirstChild(part)
		local prompt = handle and handle:FindFirstChild(name)
		if prompt and prompt.Enabled ~= on then
			prompt.Enabled = on
		end
	end
	set("Left", "Drive", ours and not driver and slow)
	local cops = stranger and Motors.Kinds[model:GetAttribute("Kind")].Police -- nobody pulls them out
	set("Left", "Pull", driver and slow and not cops and (not ours or thief) and model:GetAttribute("Driver") ~= player.UserId)
	set("Left", "Jimmy", (model:GetAttribute("Hurt") or 0) < 100 and not ours and not driver and slow and not open)
	local jimmy = model:FindFirstChild("Left") and model.Left:FindFirstChild("Jimmy")
	if jimmy and jimmy.Enabled then -- with a lockpick it's quiet; without one the window goes (Server.Theft)
		local words = carrying("Lockpick") and "Pick the lock" or "Smash the window"
		if jimmy.ActionText ~= words then
			jimmy.ActionText = words
		end
	end
	set("Left", "Wire", not ours and not driver and slow and open == true)
	local wire = model:FindFirstChild("Left") and model.Left:FindFirstChild("Wire")
	if wire and wire.Enabled then -- the keys are still in it when the driver got out to fight (Server.Traffic)
		local words = model:GetAttribute("Keys") and "Take it" or "Hotwire it"
		if wire.ActionText ~= words then
			wire.ActionText = words
		end
	end
	set("Cap", "Pour", ours and slow and carryingCan())
	set("Right", "Ride", (ours or driver) and not stranger and slow and not model:GetAttribute("Full"))
	set("Hatch", "Trunk", ours and slow)
	local trunk = model:FindFirstChild("Hatch") and model.Hatch:FindFirstChild("Trunk")
	local word = player:GetAttribute("Crate") and "Put it in the trunk" or "Open the trunk"
	if trunk and trunk.ActionText ~= word then
		trunk.ActionText = word
	end
	set("Hatch", "Pry", not ours and slow)
	set("Right", "Stash", ours and slow and model:GetAttribute("Stash") ~= nil) -- the hidden compartment
	local back = model:FindFirstChild("Back") -- a box truck's back doors and the drums in it (Server.Cars)
	if back then
		local open, hauling, drums = model:GetAttribute("BackOpen") == true, player:GetAttribute("Hauling") ~= nil, model:GetAttribute("Drums") or 0
		set("Back", "Doors", ours and slow)
		local doors = back:FindFirstChild("Doors")
		local words = open and "Close the back" or "Open the back"
		if doors and doors.ActionText ~= words then
			doors.ActionText = words
		end
		set("Back", "Load", open and slow and hauling and drums < Config.Port.Load)
		set("Back", "Unload", open and slow and not hauling and drums > 0)
		local unload = back:FindFirstChild("Unload")
		local count = drums .. (drums == 1 and " drum" or " drums") .. " inside"
		if unload and unload.ObjectText ~= count then
			unload.ObjectText = count
		end
	end
end

local function add(model)
	task.spawn(function()
		model:WaitForChild("Eye", 10)
		local car = Chassis.new(model)
		if car and model.Parent then
			car.joints, car.spin, car.gas, car.was = {}, 0, 0, 0
			for i = 1, 4 do
				local wheel = model:FindFirstChild("Wheel" .. i)
				car.joints[i] = wheel and wheel:FindFirstChild("Joint")
			end
			cars[model] = car
			label(car)
		end
	end)
end
CollectionService:GetInstanceAddedSignal("Car"):Connect(add)
CollectionService:GetInstanceRemovedSignal("Car"):Connect(function(model)
	cars[model] = nil
end)
for _, model in CollectionService:GetTagged("Car") do
	add(model)
end
task.spawn(function()
	while true do
		task.wait(0.3)
		for _, car in cars do
			label(car)
		end
	end
end)

-- Keys ----------------------------------------------------------------------------------------------------
local context = UIKit.make("InputContext", { Name = "DriveKeys", Enabled = false, Priority = 2000, Sink = true }, ReplicatedStorage)
local function key(name, kind, ...)
	local action = UIKit.make("InputAction", { Name = name, Type = kind or Enum.InputActionType.Bool }, context)
	for _, code in { ... } do
		UIKit.make("InputBinding", { KeyCode = code }, action)
	end
	return action
end
local held = { gas = 0, brake = 0, hand = false }
local leave = key("GetOut", nil, Enum.KeyCode.E, Enum.KeyCode.ButtonY)
local horn = key("Horn", nil, Enum.KeyCode.H, Enum.KeyCode.ButtonL3)
local lights = key("Lights", nil, Enum.KeyCode.L)
local hand = key("Handbrake", nil, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
local gas = key("Gas", Enum.InputActionType.Direction1D, Enum.KeyCode.ButtonR2)
local brake = key("Brake", Enum.InputActionType.Direction1D, Enum.KeyCode.ButtonL2)
gas.StateChanged:Connect(function(value)
	held.gas = value
end)
brake.StateChanged:Connect(function(value)
	held.brake = value
end)
hand.Pressed:Connect(function()
	held.hand = true
end)
hand.Released:Connect(function()
	held.hand = false
end)
local burn = key("Burn", nil, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonB)
local burning = false
local function boost(on)
	on = on and driving and riding ~= nil and (riding.model:GetAttribute("Fuel") or 0) > 0
	if on ~= burning then
		burning = on
		Remotes.Boost:FireServer(on)
	end
end
burn.Pressed:Connect(function()
	boost(true)
end)
burn.Released:Connect(function()
	boost(false)
end)
local gotIn = 0
local function getOut()
	if riding and os.clock() - gotIn > 0.6 then
		Remotes.CarOut:FireServer()
	end
end
leave.Pressed:Connect(getOut)
local function honk()
	if driving then
		Remotes.Horn:FireServer()
	end
end
horn.Pressed:Connect(honk)
local function beams()
	if driving and riding then
		Audio.play("Dry", riding.root, { Vol = 0.25 })
		Remotes.Lights:FireServer()
	end
end
lights.Pressed:Connect(beams)

-- What you need to know when you get in (the keys, the tracker), gone after a few seconds, and the Redline while it burns. No numbers stay on screen. ---
local dash = UIKit.make("Frame", {
	Name = "Dash", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -100), Size = UDim2.fromOffset(150, 54),
	BackgroundTransparency = 1, Visible = false,
}, UIKit.gui)

local under = UIKit.label("", dash, { Size = UDim2.new(1, 320, 0, 16), Position = UDim2.fromOffset(-160, 34), TextWrapped = false, TextColor3 = UIKit.GREY, TextXAlignment = Enum.TextXAlignment.Center })
UIKit.make("UIStroke", { Thickness = 1, Transparency = 0.6, Color = Color3.new() }, under)
local tank = UIKit.round(UIKit.make("Frame", { Name = "Tank", Size = UDim2.fromOffset(96, 5), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 54), BackgroundColor3 = UIKit.PANEL, BackgroundTransparency = 0.3, Visible = false }, dash), 2)
local level = UIKit.round(UIKit.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = UIKit.HOT }, tank), 2)
local warning = UIKit.label("", dash, { Size = UDim2.new(1, 120, 0, 20), Position = UDim2.new(0, -60, 0, 10), TextColor3 = UIKit.HOT, TextSize = 15, FontFace = UIKit.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
UIKit.make("UIStroke", { Thickness = 1, Transparency = 0.6, Color = Color3.new() }, warning)
local touch = {}
local function gauges()
	local model = riding.model
	local fuel = model:GetAttribute("Fuel") or 0
	local clear = UIKit.touch() and not player:GetAttribute("OnPhone") and not player:GetAttribute("OnScreen") -- (not on top of the phone)
	for i, button in touch do
		button.Visible = clear and (driving or i == 1) and (i ~= 4 or fuel > 0) -- nothing to boost with, no button
	end
	tank.Visible = fuel > 0 and (burning or os.clock() - gotIn < 7)
	level.Size = UDim2.fromScale(math.clamp(fuel / Motors.Boost.Tank, 0, 1), 1)
	local left = (model:GetAttribute("Tracked") or 0) - workspace:GetServerTimeNow()
	warning.Text = left > 0 and (left < 15 or os.clock() - gotIn < 7) and ("TRACKED  %d:%02d"):format(left // 60, left % 60) or ""
	if burning and fuel <= 0 then
		burning = false
	end
end
-- by your right thumb, off the road: the brake lowest (Client.Radio has the sixth spot)
local THUMB = { { 1, 2 }, { 0, 2 }, { 0, 0 }, { 0, 1 }, { 2, 2 } } -- columns from the right, rows from the bottom
for i, info in { { "Out", getOut }, { "Horn", honk }, { "Brake" }, { "Boost" }, { "Lights", beams } } do
	local button = UIKit.button(info[1], UIKit.DARK, UIKit.gui, {
		Size = UDim2.fromOffset(60, 60), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20 - THUMB[i][1] * 68, 1, -20 - THUMB[i][2] * 68), BackgroundTransparency = 0.35, Visible = false,
	})
	UIKit.round(button, 30)
	if info[2] then
		button.Activated:Connect(info[2])
	elseif info[1] == "Boost" then
		button.InputBegan:Connect(function()
			boost(true)
		end)
		button.InputEnded:Connect(function()
			boost(false)
		end)
	else
		button.InputBegan:Connect(function()
			held.hand = true
		end)
		button.InputEnded:Connect(function()
			held.hand = false
		end)
	end
	touch[i] = button
end

-- Getting in and out ---------------------------------------------------------------------------------------------
local zoomed = nil
local looked, yawed = 0, nil -- when you last moved the camera yourself
local stowedAt = 0 -- when a gun last went away in here
local function inside(car, wheel)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if riding then
		riding.gas = 0
	end
	if car and not riding then
		gotIn = os.clock()
		looked = 0
	end
	riding, driving = car, wheel
	burning = false
	held.gas, held.brake, held.hand = 0, 0, false
	context.Enabled = car ~= nil
	ProximityPromptService.Enabled = car == nil
	dash.Visible = car ~= nil
	local thumb = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	for i, button in touch do
		button.Visible = car ~= nil and thumb and (wheel or i == 1)
	end
	if humanoid then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, car == nil)
	end
	if car then
		zoomed = zoomed or player.CameraMaxZoomDistance
		camera.CameraSubject = car.model:FindFirstChild("Eye") or car.root
		player.CameraMaxZoomDistance = car.def.Far + 8
		player.CameraMinZoomDistance = car.def.Far
		task.delay(0.3, function()
			if riding == car then
				player.CameraMinZoomDistance = 8
			end
		end)
		local fuel = wheel and (car.model:GetAttribute("Fuel") or 0) > 0
		under.Text = (UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse and (not wheel and "E  get out" or (car.def.Police and "H  siren    " or "H  honk    ") .. "L  lights    " .. (fuel and "SHIFT  boost    " or "") .. "E  get out") or "")
		task.delay(7, function()
			under.Text = ""
		end)
	elseif zoomed then
		player.CameraMaxZoomDistance, player.CameraMinZoomDistance = zoomed, 0.5
		zoomed = nil
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.FieldOfView = 70
	end
end

local function seat()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local part = humanoid and humanoid.Health > 0 and player:GetAttribute("InCar") and humanoid.SeatPart
	local car = part and cars[part.Parent] or nil
	local wheel = car ~= nil and part.Name == "Seat1"
	if car ~= riding or wheel ~= driving then
		inside(car, wheel)
	end
end

UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		or input.KeyCode == Enum.KeyCode.Thumbstick2 and input.Position.Magnitude > 0.25 then
		looked = os.clock()
	end
end)
UserInputService.TouchMoved:Connect(function(input, used)
	if not used then
		looked = os.clock()
	end
end)

-- Every moment -----------------------------------------------------------------------------------------------------------
local crunched = 0
RunService.PreSimulation:Connect(function(dt)
	seat()
	for model, car in cars do
		local mine = car == riding and driving
		if not car.root.Parent then
			continue
		end
		if mine and not car.root.Anchored then
			local push = controls:GetMoveVector()
			local go = math.clamp(-push.Z + held.gas - held.brake, -1, 1)
			if player:GetAttribute("Cuffed") then
				go = 0
			end
			car.ignoreAt = car.ignoreAt or 0
			if os.clock() > car.ignoreAt then
				car.ignoreAt = os.clock() + 1
				local people = {}
				for _, other in Players:GetPlayers() do
					if other.Character and other.Character:GetAttribute("InCar") then
						table.insert(people, other.Character)
					end
				end
				Chassis.ignore(car, people)
			end
			car.kick = model:GetAttribute("Boost") and model:GetAttribute("Kick") or nil
			if model:GetAttribute("Stalled") then -- overheated out in the desert (Server.TruckRun): no power until it's fixed
				go = 0
			end
			local turn = math.clamp(push.X, -1, 1)
			if armed() then -- one hand on the wheel, eyes down the sights
				local t = os.clock()
				turn = turn * 0.6 + math.noise(t * 0.9, 7) * 0.35 * math.clamp(math.abs(car.speed) / 30, 0.2, 1)
			end
			Chassis.step(car, go, turn, held.hand, model:GetAttribute("Fill") or 0, dt)
			car.gas += (math.max(go * (car.speed > -2 and 1 or -1), 0) - car.gas) * math.min(dt * 8, 1)
			car.braking = go < -0.1 and car.speed > 2 or held.hand

			-- stuck on its side: rock it back over
			local root = car.root
			if root.CFrame.UpVector.Y < 0.35 and root.AssemblyLinearVelocity.Magnitude < 5 then
				car.tipped = (car.tipped or 0) + dt
				if car.tipped > 2.2 then
					car.tipped = 0
					local look = root.CFrame.LookVector * V3(1, 0, 1)
					root.CFrame = CFrame.lookAlong(root.Position + V3(0, 2.5, 0), look.Magnitude > 0.1 and look or Vector3.zAxis)
					root.AssemblyAngularVelocity = Vector3.zero
				end
			else
				car.tipped = 0
			end
			-- hitting things
			local velocity = root.AssemblyLinearVelocity
			local lost = ((car.before or velocity) - velocity).Magnitude
			if lost > 11 and os.clock() - crunched > 0.5 then
				crunched = os.clock()
				Audio.play(lost > 24 and "Crunch" or "Scrape", root, { Vol = math.clamp(lost / 45, 0.3, 1) })
				car.shake = math.clamp(lost / 40, 0.15, 1)
			end
			car.before = velocity
		elseif not mine then
			car.before = nil
		end
	end
end)

RunService.PreAnimation:Connect(function(dt)
	local eye = workspace.CurrentCamera.CFrame.Position
	for model, car in cars do
		local root = car.root
		local away = (root.Position - eye).Magnitude
		local running = model:GetAttribute("Running")
		local idle = not running and root.Anchored and car.settled and not car.engine and not car.fire
		if idle and car.idle then
			continue -- parked: nothing to do
		end
		car.idle = idle
		if running and away < HEAR and not car.engine then
			engine(car)
		elseif car.engine and (not running or away > HEAR + 20) then
			car.engine.spot:Destroy()
			car.engine = nil
		end
		if not (car == riding and driving) and not root.Anchored then
			local cf, velocity = root.CFrame, root.AssemblyLinearVelocity
			local speed = velocity:Dot(cf.LookVector)
			car.gas += ((speed > car.speed + 0.02 and 0.8 or 0.15) - car.gas) * math.min(dt * 3, 1)
			-- how hard they're slowing down, smoothed: what comes over the network jumps around every frame, and the lights flickered
			car.slow = (car.slow or 0) + ((car.speed - speed) / math.max(dt, 1 / 240) - (car.slow or 0)) * math.min(dt * 5, 1)
			local now = os.clock()
			if speed > 2 and car.slow > 7 then
				car.brakeTill = now + 0.5
			end
			car.braking = now < (car.brakeTill or 0) or math.abs(speed) < 1 and model:GetAttribute("Driver") ~= 0 -- foot on it at a red light
			if model:GetAttribute("Driver") == -1 then -- people who live here: the server knows when they mean it
				car.braking = model:GetAttribute("Brake") == true
			end
			car.speed = speed
			local turn = math.abs(speed) > 3 and math.clamp(root.AssemblyAngularVelocity.Y * 9 / speed, -0.6, 0.6) or 0
			car.steer += (turn - car.steer) * math.min(dt * 7, 1)
			car.skid += (math.clamp(math.abs(velocity:Dot(cf.RightVector)) / 14 - 0.35, 0, 1) - car.skid) * math.min(dt * 6, 1)
		elseif root.Anchored then
			car.speed, car.skid, car.gas, car.steer = 0, 0, 0, car.steer * 0.9
		end
		if car.engine then
			rev(car, dt)
		end
		if away < NEAR and (not root.Anchored or not car.settled) then
			car.settled = root.Anchored
			if not (car == riding and driving) or root.Anchored then
				Chassis.look(car)
			end
			car.spin = (car.spin - car.speed / car.radius * dt) % (math.pi * 2)
			for i, joint in car.joints do
				local wheel = car.wheels[i]
				wheel.shown = (wheel.shown or 0.5) + (wheel.squeeze - (wheel.shown or 0.5)) * math.min(dt * 22, 1)
				local spin = (held.hand and car == riding and driving and i > 2) and (car.stuckSpin or car.spin) or car.spin
				joint.Transform = CFrame.new(0, wheel.shown - 0.5, 0) * ANG(0, wheel.front and car.steer or 0, 0) * ANG(i % 2 == 0 and -spin or spin, 0, 0)
			end
			car.stuckSpin = held.hand and (car.stuckSpin or car.spin) or nil
		elseif not root.Anchored then
			car.settled = false
		end
		flame(car, model:GetAttribute("Boost") == true and away < 220)
		-- brake lights
		for _, item in root:GetChildren() do
			local glow = item.Name == "Tail" and item:FindFirstChildOfClass("PointLight")
			if glow then
				local night = root:FindFirstChild("Lamp") and root.Lamp.SpotLight.Enabled
				glow.Enabled = running and (night or car.braking) or false
				glow.Brightness = car.braking and (night and 0.9 or 0.5) or 0.35 -- (a glow on the bumper, not a red street: owner, Dec 19)
				glow.Range = car.braking and 6 or 5
			end
		end
	end
end)

-- The camera swings around behind you when you leave it alone.
RunService:BindToRenderStep("DriveLook", Enum.RenderPriority.Camera.Value - 1, function(dt)
	if not riding then
		return
	end
	local character = player.Character
	if character then
		for _, item in character:GetDescendants() do -- Roblox's camera keeps bringing you back
			if item:IsA("BasePart") and item.LocalTransparencyModifier < 1 then
				item.LocalTransparencyModifier = 1
			end
		end
	end
	local camera, root = workspace.CurrentCamera, riding.root
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if armed() then
		if humanoid and camera.CameraSubject ~= humanoid then
			camera.CameraSubject = humanoid -- through your own eyes, out the window
		end
		return
	elseif humanoid and camera.CameraSubject == humanoid then -- the gun went away: back outside the car
		camera.CameraSubject = riding.model:FindFirstChild("Eye") or riding.root
		stowedAt = os.clock()
	end
	if ProximityPromptService.Enabled then -- the gun turned them back on when it went away
		ProximityPromptService.Enabled = false
	end
	if player.CameraMinZoomDistance < 8 and os.clock() - gotIn > 0.3 and os.clock() - stowedAt > 0.3 then
		player.CameraMinZoomDistance = 8
	end
	local flat = V3(1, 0, 1)
	local ahead = root.CFrame.LookVector * flat
	local speed = riding.speed
	if os.clock() - looked > 1.4 and ahead.Magnitude > 0.2 and (math.abs(speed) > 4 or os.clock() - gotIn < 1) then
		local velocity = root.AssemblyLinearVelocity * flat
		local way = ahead.Unit
		if velocity.Magnitude > 12 and speed > 0 then
			way = (way * 0.65 + velocity.Unit * 0.35).Unit -- in a slide, look where you're going
		elseif speed < -6 then
			way = -way
		end
		local look = camera.CFrame.LookVector
		local now, goal = math.atan2(-look.X, -look.Z), math.atan2(-way.X, -way.Z)
		local turn = (goal - now + math.pi) % (math.pi * 2) - math.pi
		local pitch = math.asin(math.clamp(look.Y, -1, 1))
		local rate = 1 - math.exp(-(1.6 + math.min(math.abs(speed) / 22, 2.4)) * dt)
		if os.clock() - gotIn < 0.4 then
			rate = 1 - math.exp(-9 * dt)
		end
		camera.CFrame = CFrame.new(camera.CFrame.Position) * ANG(0, now + turn * rate, 0) * ANG(pitch + (-0.2 - pitch) * rate * 0.7, 0, 0)
	end
end)
RunService:BindToRenderStep("DriveFeel", Enum.RenderPriority.Camera.Value + 2, function(dt)
	if not riding or armed() then
		return
	end
	local camera = workspace.CurrentCamera
	local share = math.clamp(math.abs(riding.speed) / riding.def.Top, 0, 1)
	gauges()
	local burns = riding.model:GetAttribute("Boost")
	camera.FieldOfView += (70 + share * 13 + (burns and 11 or 0) - camera.FieldOfView) * math.min(dt * 4, 1)
	local shake = (riding.shake or 0)
	riding.shake = math.max(shake - dt * 2.2, 0)
	local rough = (share ^ 2 * 0.035 + shake * 0.5 + (burns and 0.05 or 0)) * Settings.get("Shake")
	if rough > 0.001 then
		local now = os.clock() * 17
		camera.CFrame *= CFrame.new(math.noise(now, 1) * rough, math.noise(now, 5) * rough, 0) * ANG(0, 0, math.noise(now, 9) * rough * 0.05)
	end

end)

-- Guns from inside: any from the back, a small one from the wheel (Weapons.inCar). Nothing else.
local function watch(character)
	character.ChildAdded:Connect(function(item)
		if item:IsA("Tool") and character:GetAttribute("InCar") and not Weapons.inCar(item:GetAttribute("Kind") or "", driving) then
			task.defer(function()
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid:UnequipTools()
				end
			end)
		end
	end)
	-- Climbing in or out (Server.Cars walks the body): the humanoid must not fight it or fall over
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	-- nothing trips you over by itself: being knocked down, tased or shot is ours (Client.Hands, Client.Down)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local function down() -- supposed to be lying or sitting there
		return humanoid.Health <= 0 or humanoid.PlatformStand or character:GetAttribute("Boarding") or player:GetAttribute("Stunned")
			or player:GetAttribute("Downed") or character:GetAttribute("Climbing") or humanoid:GetState() == Enum.HumanoidStateType.Swimming
	end
	local function seated() -- really in a seat: SeatPart keeps naming the last one after you get up
		local weld = humanoid.SeatPart and humanoid.SeatPart:FindFirstChild("SeatWeld")
		return weld ~= nil and weld.Part1 ~= nil and weld.Part1:IsDescendantOf(character)
	end
	local function stand() -- on your feet, facing the way you were facing
		humanoid.Sit = false
		local look = root.CFrame.LookVector * V3(1, 0, 1)
		if root.CFrame.UpVector.Y < 0.9 then
			root.CFrame = CFrame.lookAlong(root.Position + V3(0, (1 - root.CFrame.UpVector.Y) * 2, 0), look.Magnitude > 0.1 and look or Vector3.zAxis)
		end
		root.AssemblyAngularVelocity = Vector3.zero
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	local function landed()
		for _, wait in { 0, 0.15, 0.4 } do -- in the seat by now, or standing in the street
			task.delay(wait, function()
				if humanoid.Parent and not seated() and not player:GetAttribute("InCar") and not down()
					and (humanoid.Sit or humanoid:GetState() == Enum.HumanoidStateType.Physics) then
					stand()
				end
			end)
		end
	end
	character:GetAttributeChangedSignal("Boarding"):Connect(function()
		if character:GetAttribute("Boarding") then
			humanoid.Sit = false
			humanoid:ChangeState(Enum.HumanoidStateType.Physics)
		else
			landed()
		end
	end)
	local leaving = player:GetAttributeChangedSignal("InCar"):Connect(function() -- jumped out, or pulled out
		if not player:GetAttribute("InCar") then
			landed()
		end
	end)
	character.Destroying:Once(function()
		leaving:Disconnect()
	end)
	-- and if you ever do end up flat on the ground, or sitting on nothing, you get back up
	task.spawn(function()
		local flat = 0
		while character.Parent and root do
			task.wait(0.25)
			local stuck = not down() and not root.Anchored and not seated()
				and (root.CFrame.UpVector.Y < 0.5 or humanoid.Sit or humanoid:GetState() == Enum.HumanoidStateType.Physics)
			flat = stuck and flat + 0.25 or 0
			if flat >= 0.75 then
				flat = 0
				stand()
			end
		end
	end)
end
player.CharacterAdded:Connect(watch)
if player.Character then
	task.spawn(watch, player.Character)
end

return {}
