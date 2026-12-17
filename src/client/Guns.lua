--[[
	Guns: what it feels like to hold one. Take it out and you see through your
	own eyes: your hands, your sleeves, the sights. Every shot kicks, the slide
	cycles and the brass comes out. Your device only draws it: the server checks
	the gun, the rounds and who got hit.

	Mouse: right = aim, left = fire, R = reload, Q / E while aiming = lean.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local GunFx = require(script.Parent.GunFx)
local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local models = ReplicatedStorage:WaitForChild("GunModels")
local rng = Random.new()

local Guns = { aiming = false }

local rad, sin, cos, clamp = math.rad, math.sin, math.cos, math.clamp
local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles

-- Where the gun sits in front of your eyes.
local HIP = CF(0.36, -0.5, -1.3) * ANG(rad(1), rad(2.5), rad(-7))
local ADS = CF(0, -0.183, -1.3)
local RUN = CF(0.22, -0.78, -1.15) * ANG(rad(-34), rad(34), rad(10))
local WALL = CF(0.3, -0.62, -0.95) * ANG(rad(38), rad(14), rad(-6))
local LOW = CF(0.4, -1.9, -1.1) * ANG(rad(-50), rad(10), rad(0))
local RELOAD = CF(0.2, -0.1, -1.35) * ANG(rad(20), rad(24), rad(-24))
local MUZZLE = CF(0, 0.11, -1.06)
local PORT = CF(0.09, 0.16, -0.36)
local HIP_FOV, AIM_FOV = 76, 60

-- A spring: pulls back to zero, with some wobble.
local function spring(stiffness, damping)
	return { p = Vector3.zero, v = Vector3.zero, k = stiffness, d = damping }
end
local function settle(s, dt, goal)
	local steps = math.ceil(dt / 0.008)
	local h = dt / steps
	for _ = 1, steps do
		s.v += ((goal or Vector3.zero) - s.p) * s.k * h - s.v * s.d * h
		s.p += s.v * h
	end
	return s.p
end
local function ease(now, goal, rate, dt)
	return now + (goal - now) * (1 - math.exp(-rate * dt))
end
local function smooth(x)
	x = clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function between(t, a, b)
	return smooth((t - a) / (b - a))
end

local gun = nil -- the one in your hands
local view = nil -- the parts you see
local cleanCF = nil -- the camera without our shake on it
local camera = workspace.CurrentCamera

local kick, twist = spring(320, 22), spring(210, 17) -- gun: position, rotation
local shake = spring(260, 19) -- camera
local sway, strafe = spring(120, 13), spring(60, 11)
local aim, run, wall, up, lean, roll = 0, 0, 0, 0, 0, 0
local climb = Vector2.zero -- how much of the kick stays in your aim
local slideBack, bob, lastStance = 0, 0, 0
local wantAim, wantFire, leanLeft, leanRight = false, false, false, false
local lastShot = 0
local zoom = 9 -- how far back the camera was before you drew

-- The parts -----------------------------------------------------------------
local GUN_PARTS = { "Frame", "Slide", "Trigger", "Magazine", "Dots" }
local HANDS = { "RightGrip", "LeftSupport", "LeftMagazine" }

local function buildView()
	local folder = Instance.new("Folder")
	folder.Name = "Hands"
	local made = { folder = folder, parts = {} }
	local function add(name)
		local part = models[name]:Clone()
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Parent = folder
		made.parts[name] = { part = part, offset = CF(part:GetAttribute("Offset")) }
		return made.parts[name]
	end
	for _, name in GUN_PARTS do
		add(name)
	end
	for _, name in HANDS do
		local hand, sleeve = add(name), add(name .. "Sleeve")
		-- cuffs up to the wrist, so you can see what you're wearing
		sleeve.offset += (hand.offset.Position - sleeve.offset.Position).Unit * 0.62

	end
	folder.Parent = camera
	return made
end

local function place(name, cf, hidden)
	local entry = view.parts[name]
	entry.part.CFrame = hidden and CF(0, -5000, 0) or cf * entry.offset
end

local function dressHands()
	local character = player.Character
	local colors = character and character:FindFirstChildOfClass("BodyColors")
	local arm = character and character:FindFirstChild("RightHand")
	local skin = colors and colors.RightArmColor3 or arm and arm.Color or Color3.fromRGB(150, 104, 74)
	local sleeve = character and character:GetAttribute("Sleeve")
	for _, name in HANDS do
		view.parts[name].part.Color = skin
		local cloth = view.parts[name .. "Sleeve"].part
		cloth.Transparency = sleeve and 0 or 1
		cloth.Color = sleeve or skin
	end
end

-- Screens that need the mouse -------------------------------------------------
local mouseFree = UIKit.make("TextButton", {
	Name = "FreeMouse", Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 1),
	Position = UDim2.fromOffset(-10, -10), Modal = true, Visible = false,
}, UIKit.gui)

local function screenOpen()
	for _, child in UIKit.gui:GetChildren() do
		if child:IsA("Frame") and child.Visible and child.BackgroundTransparency < 1 and child.AbsoluteSize.X > 150 and child.AbsoluteSize.Y > 150 then
			return true
		end
	end
	return UserInputService:GetFocusedTextBox() ~= nil
end

-- Reloading -------------------------------------------------------------------
local SOUND_CUES = { { 0.16, "MagOut", 0.6 }, { 0.62, "MagIn", 0.7 } }

local function reload()
	if not gun or gun.reloadAt or up < 0.9 then
		return
	end
	local total = gun.tool:GetAttribute("Ammo") or 0
	if gun.mag >= gun.def.Mag or total <= gun.mag then
		return
	end
	gun.reloadAt = os.clock()
	gun.cue, gun.dropped = 1, false
	gun.wasEmpty = gun.mag == 0
	remotes.Reload:FireServer()
end

local function dropMagazine(cf)
	local old = models.Magazine:Clone()
	old.Anchored = false
	old.CanCollide, old.CanQuery = true, false
	old.CFrame = cf
	old.AssemblyLinearVelocity = V3(0, -3, 0) + player.Character.HumanoidRootPart.AssemblyLinearVelocity
	old.AssemblyAngularVelocity = V3(2, 1, 3)
	old.Parent = GunFx.folder
	task.delay(15, old.Destroy, old)
end

-- Firing ------------------------------------------------------------------------
local function fire()
	if not gun or gun.reloadAt or up < 0.85 or run > 0.35 or wall > 0.6 or mouseFree.Visible then
		return
	end
	local now = os.clock()
	if now - lastShot < gun.def.Cooldown then
		return
	end
	lastShot = now
	gun.trigger = now
	if gun.mag <= 0 then
		GunFx.sound("Dry", view.parts.Frame.part, 0.5, 25)
		reload()
		return
	end
	gun.mag -= 1
	gun.firedAt = now

	-- it goes where the gun points, not where you wish it did
	local look = camera.CFrame
	local wobble = (1 - aim) * 1.5 + 0.12
	local speed = player.Character.HumanoidRootPart.AssemblyLinearVelocity.Magnitude
	wobble += speed * 0.06 * (1 - aim * 0.6)
	local direction = (look * ANG(rad(rng:NextNumber(-wobble, wobble)), rad(rng:NextNumber(-wobble, wobble)), 0)).LookVector
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character, GunFx.folder, camera }
	local result
	for _ = 1, 6 do
		result = workspace:Raycast(look.Position, direction * gun.def.Range, params)
		local part = result and result.Instance
		if part and part:IsA("BasePart") and part.Transparency >= 1 and not part.CanCollide and part.Name ~= "HumanoidRootPart" then
			params:AddToFilter(part)
		else
			break
		end
	end
	remotes.Shoot:FireServer(result and result.Position or look.Position + direction * gun.def.Range)

	local muzzle = gun.cf * MUZZLE
	GunFx.muzzle(muzzle, 0.9)
	GunFx.shotSound(view.parts.Frame.part)
	local right, top = gun.cf.RightVector, gun.cf.UpVector
	GunFx.casing(gun.cf * PORT, right * rng:NextNumber(6, 9) + top * rng:NextNumber(5, 8) - gun.cf.LookVector * rng:NextNumber(0, 2)
		+ player.Character.HumanoidRootPart.AssemblyLinearVelocity, 1)
	if result then
		local model = result.Instance:FindFirstAncestorOfClass("Model")
		local flesh = model ~= nil and (model:FindFirstChildOfClass("Humanoid") or model.Parent:FindFirstChildOfClass("Humanoid")) ~= nil
		GunFx.impact(result.Position, result.Normal, result.Instance, flesh)
	end

	local hard = 1 - aim * 0.35
	kick.v += V3(rng:NextNumber(-0.5, 0.5), 0.9 * hard, 5.6 * hard)
	twist.v += V3(rng:NextNumber(3.6, 4.6) * hard, rng:NextNumber(-1.2, 1.2), rng:NextNumber(-2.4, 1.4))
	shake.v += V3(rng:NextNumber(0.5, 0.75), rng:NextNumber(-0.22, 0.22), rng:NextNumber(-0.55, 0.55))
	climb += Vector2.new(rng:NextNumber(0.55, 0.85), rng:NextNumber(-0.28, 0.28)) * hard
end

-- Taking it out and putting it away ------------------------------------------------
local function holster()
	if not gun then
		return
	end
	for _, connection in gun.connections do
		connection:Disconnect()
	end
	gun = nil
	Guns.aiming = false
	wantAim, wantFire, leanLeft, leanRight = false, false, false, false
	ProximityPromptService.Enabled = true
	if view then
		view.folder:Destroy()
		view = nil
	end
	if cleanCF then
		camera.CFrame = cleanCF
		cleanCF = nil
	end
	camera.FieldOfView = 70
	mouseFree.Visible = false
	UserInputService.MouseIconEnabled = true
	player.CameraMode = Enum.CameraMode.Classic
	-- step back behind yourself, as far as you were before
	player.CameraMinZoomDistance = zoom
	task.delay(0.15, function()
		if not gun then
			player.CameraMinZoomDistance = 0.5
		end
	end)
end

local function draw(tool)
	holster()
	local def = Items[tool:GetAttribute("Kind") or "Pistol"]
	gun = { tool = tool, def = def, mag = tool:GetAttribute("Mag") or 0, cf = camera.CFrame, connections = {}, trigger = 0, firedAt = 0 }
	local mine = gun
	table.insert(gun.connections, tool:GetAttributeChangedSignal("Mag"):Connect(function()
		local real = tool:GetAttribute("Mag")
		-- trust our own count while shooting, the server's when it goes up or the dust settles
		if real > mine.mag and not mine.reloadAt or real < mine.mag then
			task.delay(0.4, function()
				if gun == mine and not mine.reloadAt and os.clock() - mine.firedAt > 0.35 then
					mine.mag = tool:GetAttribute("Mag")
				end
			end)
		end
	end))
	up, aim, run, wall, lean, roll = 0, 0, 0, 0, 0, 0
	climb = Vector2.zero
	camera = workspace.CurrentCamera
	view = buildView()
	dressHands()
	if gun and player.Character:FindFirstChild("Head") then
		local away = (camera.CFrame.Position - player.Character.Head.Position).Magnitude
		zoom = away > 2 and math.clamp(away, 5, player.CameraMaxZoomDistance) or zoom
	end
	player.CameraMinZoomDistance = 0.5
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	GunFx.sound("Draw", view.parts.Frame.part, 0.5, 25)
end

-- Every frame ------------------------------------------------------------------------
RunService:BindToRenderStep("GunCameraClean", Enum.RenderPriority.Camera.Value - 1, function()
	if gun and cleanCF then
		camera.CFrame = cleanCF -- or our shake would pile up in your aim
	end
end)

local lastLook, lastY, airborne = nil, 0, false

local function step(dt)
	if not gun then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or gun.tool.Parent ~= character then
		holster()
		return
	end
	dt = math.min(dt, 0.1)
	local now = os.clock()

	local busy = screenOpen()
	mouseFree.Visible = busy
	UserInputService.MouseIconEnabled = busy
	if wantFire and not busy then
		wantFire = false
		fire()
	end

	-- what you're doing
	local velocity = root.AssemblyLinearVelocity
	local flat = V3(velocity.X, 0, velocity.Z)
	local speed = flat.Magnitude
	local reloading = gun.reloadAt ~= nil
	local sprinting = character:GetAttribute("Sprinting") == true and speed > 11 and not wantAim
	local aimed = wantAim and not busy and not sprinting and not reloading
	if aimed ~= Guns.aiming then
		Guns.aiming = aimed
		ProximityPromptService.Enabled = not aimed
	end
	up = ease(up, 1, 9, dt)
	aim = ease(aim, aimed and wall < 0.5 and 1 or 0, 14, dt)
	run = ease(run, sprinting and not reloading and 1 or 0, 9, dt)
	local leanGoal = aimed and (leanRight and 1 or 0) - (leanLeft and 1 or 0) or 0
	lean = ease(lean, leanGoal, 9, dt)

	-- part of the kick stays in your aim, so you have to pull back down
	local give = climb * (1 - math.exp(-16 * dt))
	climb -= give
	local clean = camera.CFrame * ANG(rad(give.X), rad(give.Y), 0)
	local pitch, yaw = clean:ToOrientation()
	clean = CF(clean.Position) * CFrame.fromOrientation(clamp(pitch, rad(-80), rad(80)), yaw, 0)
	cleanCF = clean

	-- how fast you're looking around
	local turn = Vector3.zero
	if lastLook then
		local dx, dy = lastLook:ToObjectSpace(clean):ToOrientation()
		turn = V3(clamp(dx / dt, -9, 9), clamp(dy / dt, -9, 9), 0)
	end
	lastLook = clean

	-- landing
	local falling = humanoid.FloorMaterial == Enum.Material.Air
	if airborne and not falling then
		shake.v += V3(-clamp(-lastY, 0, 60) * 0.035, 0, 0)
		kick.v += V3(0, -clamp(-lastY, 0, 60) * 0.05, 0)
	end
	airborne = falling
	if falling then
		lastY = velocity.Y
	end

	local side = clean.RightVector:Dot(flat)
	roll = ease(roll, -side * 0.0035 - clamp(turn.Y, -6, 6) * -0.006, 7, dt)
	local soft = 1 - aim * 0.8
	bob += dt * (falling and 0 or speed) * 0.62
	local pace = clamp(speed / 9, 0, 2)
	local walk = V3(sin(bob) * 0.022, -math.abs(cos(bob)) * 0.026, 0) * pace * soft
	local breathe = V3(sin(now * 0.9) * 0.0035, sin(now * 1.35) * 0.005, 0) * (1 - aim * 0.55)

	-- your head
	local s = settle(shake, dt)
	local leanShift = lean * 0.9
	if math.abs(leanShift) > 0.02 then -- not through walls
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { character, camera, GunFx.folder }
		local hit = workspace:Raycast(clean.Position, clean.RightVector * (leanShift + math.sign(leanShift) * 0.4), params)
		if hit then
			leanShift = math.sign(leanShift) * math.max(hit.Distance - 0.4, 0)
		end
	end
	local headBob = V3(sin(bob) * 0.025, -math.abs(cos(bob)) * 0.045, 0) * pace * (1 - aim * 0.6)
	local final = clean * CF(V3(leanShift, -math.abs(lean) * 0.12, 0) + headBob)
		* ANG(s.X * 0.16 + breathe.Y * 0.25, s.Y * 0.16 + breathe.X * 0.2, s.Z * 0.16 + roll - lean * rad(13) + sin(bob) * 0.004 * pace)
	camera.CFrame = final
	camera.FieldOfView = HIP_FOV + (AIM_FOV - HIP_FOV) * aim + run * 4

	-- something right in front of you: pull the gun in
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character, camera, GunFx.folder }
	local hit = workspace:Raycast(final.Position, final.LookVector * 2.6, params)
	wall = ease(wall, hit and hit.Instance.CanCollide and clamp((2.5 - hit.Distance) / 0.9, 0, 1) or 0, 12, dt)

	-- reloading
	local tilt, magDown, hand, support = 0, 0, 0, 1
	local t = nil
	if gun.reloadAt then
		t = (now - gun.reloadAt) / gun.def.ReloadSeconds
		while gun.cue <= #SOUND_CUES and t >= SOUND_CUES[gun.cue][1] do
			GunFx.sound(SOUND_CUES[gun.cue][2], view.parts.Frame.part, SOUND_CUES[gun.cue][3], 35)
			gun.cue += 1
		end
		tilt = between(t, 0, 0.17) * (1 - between(t, 0.8, 1))
		support = 1 - between(t, 0.04, 0.2) + between(t, 0.78, 0.94)
		if t >= 0.18 and not gun.dropped then
			gun.dropped = true
			dropMagazine(gun.cf * view.parts.Magazine.offset * CF(0, -0.35, 0))
			twist.v += V3(0.8, 0, 0.6)
		end
		hand = between(t, 0.2, 0.48) -- comes up with the new one
		magDown = t < 0.56 and 2.6 + (0.62 - 2.6) * hand or 0.62 * (1 - between(t, 0.57, 0.63))
		if t >= 0.625 and not gun.seated then
			gun.seated = true
			kick.v += V3(0, 1.5, 0)
			twist.v += V3(1.2, 0, -0.8)
		end
		if t >= 0.8 and gun.wasEmpty and not gun.released then
			gun.released = true
			GunFx.sound("Slide", view.parts.Frame.part, 0.6, 35)
			kick.v += V3(0, 0, -1.6)
			twist.v += V3(-1.2, 0, 0)
		end
		if t >= 1 then
			gun.reloadAt, gun.seated, gun.released = nil, nil, nil
			gun.mag = math.min(gun.tool:GetAttribute("Ammo") or 0, gun.def.Mag)
		end
	end

	-- the gun
	local sw = settle(sway, dt, V3(turn.X, turn.Y, 0))
	local st = settle(strafe, dt, V3(side / 9, 0, 0))
	local k, w = settle(kick, dt), settle(twist, dt)
	local pose = HIP:Lerp(ADS, smooth(aim))
	pose = pose:Lerp(RELOAD, tilt)
	pose = pose:Lerp(WALL, wall * (1 - tilt))
	pose = pose:Lerp(RUN, run * (1 - tilt))
	pose = LOW:Lerp(pose, smooth(up))
	local loose = 1 - aim * 0.72
	local swing = run * speed / 20
	local cf = final
		* CF(walk + breathe * 2.2 + V3(sin(bob) * 0.1 * swing, math.abs(cos(bob)) * 0.07 * swing, 0))
		* CF(sw.Y * 0.016 * loose, -sw.X * 0.014 * loose, 0)
		* pose
		* CF(V3(k.X * 0.05, k.Y * 0.06, k.Z * 0.16))
		* ANG(w.X * 0.16 - sw.X * 0.016 * loose, w.Y * 0.1 - sw.Y * 0.022 * loose, w.Z * 0.14 - st.X * 0.05 * loose + sin(bob) * 0.012 * pace * loose)
	gun.cf = cf

	local sinceShot = now - gun.firedAt
	local open = sinceShot < 0.09 and (sinceShot < 0.025 and sinceShot / 0.025 or 1 - (sinceShot - 0.025) / 0.065) or 0
	if gun.mag <= 0 and not (gun.released) and sinceShot >= 0.02 then
		open = 1 -- locked back: empty
	end
	slideBack = math.max(open, gun.mag <= 0 and 0 or ease(slideBack, 0, 60, dt))
	if gun.released then
		slideBack = 0
	end
	local pull = clamp(1 - (now - gun.trigger) / 0.12, 0, 1)

	place("Frame", cf)
	place("Slide", cf * CF(0, 0, 0.25 * slideBack))
	place("Dots", cf * CF(0, 0, 0.25 * slideBack))
	place("Trigger", cf * CF(0, 0, 0.018 * pull))
	place("RightGrip", cf)
	place("RightGripSleeve", cf)
	local away = 1 - clamp(support, 0, 1)
	local supportCF = cf * CF(-0.5 * away, -1.9 * away, 0.5 * away) * ANG(rad(-25) * away, 0, rad(20) * away)
	place("LeftSupport", supportCF, away > 0.98)
	place("LeftSupportSleeve", supportCF, away > 0.98)
	if t and t >= 0.18 then
		local magCF = cf * CF(0, -magDown, -0.16 * magDown * -1)
		local leave = between(t, 0.68, 0.84)
		local handCF = magCF * CF(-0.4 * leave, -2.2 * leave, 0.4 * leave)
		place("Magazine", magCF, t < 0.2)
		place("LeftMagazine", handCF, leave > 0.98)
		place("LeftMagazineSleeve", handCF, leave > 0.98)
	else
		place("Magazine", cf)
		place("LeftMagazine", cf, true)
		place("LeftMagazineSleeve", cf, true)
	end

	-- your own third-person gun would be in the way
	for _, part in gun.tool:GetChildren() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = 1
		end
	end

	if now - lastStance > 0.1 then
		lastStance = now
		remotes.Stance:FireServer(pitch, math.abs(lean) < 0.05 and 0 or lean, aimed)
	end
end
RunService:BindToRenderStep("GunView", Enum.RenderPriority.Camera.Value + 1, step)

-- Controls -------------------------------------------------------------------------------
local context = UIKit.make("InputContext", { Name = "GunControls", Enabled = false, Priority = 1500 }, ReplicatedStorage)
local touch = UIKit.make("Frame", {
	Name = "GunTouch", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false,
}, UIKit.gui)

local function control(name, keys, label, position, pressed, released)
	local action = UIKit.make("InputAction", { Name = name, Type = Enum.InputActionType.Bool }, context)
	for _, key in keys do
		UIKit.make("InputBinding", { KeyCode = key }, action)
	end
	if label then
		local button = UIKit.button(label, UIKit.DARK, touch, {
			Size = UDim2.fromOffset(64, 64), AnchorPoint = Vector2.new(1, 1), Position = position, BackgroundTransparency = 0.5,
		})
		UIKit.round(button, 32)
		UIKit.make("InputBinding", { UIButton = button }, action)
	end
	action.Pressed:Connect(pressed)
	if released then
		action.Released:Connect(released)
	end
end

local K = Enum.KeyCode
control("Fire", { K.MouseLeftButton, K.ButtonR2 }, "Fire", UDim2.new(1, -110, 1, -120), function()
	wantFire = true
end, function()
	wantFire = false
end)
control("Reload", { K.R, K.ButtonX }, "Reload", UDim2.new(1, -30, 1, -200), reload)
control("LeanLeft", { K.Q, K.DPadLeft }, nil, nil, function()
	leanLeft = true
end, function()
	leanLeft = false
end)
control("LeanRight", { K.E, K.DPadRight }, nil, nil, function()
	leanRight = true
end, function()
	leanRight = false
end)
control("Aim", { K.MouseRightButton, K.ButtonL2 }, nil, nil, function()
	wantAim = true
end, function()
	wantAim = false
end)
control("AimTouch", {}, "Aim", UDim2.new(1, -110, 1, -200), function()
	wantAim = not wantAim
end)

local function onCharacter(character)
	local function check()
		local tool = character:FindFirstChildOfClass("Tool")
		if tool and tool:GetAttribute("IsGun") then
			if not gun or gun.tool ~= tool then
				draw(tool)
			end
		elseif gun then
			holster()
		end
		context.Enabled = gun ~= nil
		touch.Visible = gun ~= nil and UserInputService.PreferredInput == Enum.PreferredInput.Touch
	end
	character.ChildAdded:Connect(check)
	character.ChildRemoved:Connect(function()
		task.defer(check)
	end)
	check()
end
if player.Character then
	onCharacter(player.Character)
end
player.CharacterAdded:Connect(onCharacter)
player.CharacterRemoving:Connect(holster)

-- For the hotbar.
function Guns.current()
	return gun and gun.tool, gun and gun.mag
end

return Guns
