--[[
	Guns: what it feels like to hold one. Take it out and you see through your
	own eyes: your hands, your sleeves, the sights. This file is only the hands:
	it knows how to move any gun. What makes each gun different is in
	Shared.Weapons. Your device only draws it: the server checks the gun, the
	rounds, how steady you are and who got hit.

	Mouse: right = aim, left = fire, R = reload, Q / E while aiming = lean.
	Your choice of view (owner, Dec 18): scroll in all the way for the sights, scroll out to aim over
	your shoulder (pinch on phones; Settings "Aim view" remembers it). Over the shoulder you see your
	own body holding the gun (Client.Bodies), with a small dim dot only while you aim, and it's a
	little less steady than the sights (Server.Combat).
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Ballistics = require(Shared.Ballistics)
local Items = require(Shared.Items)
local Motion = require(Shared.Motion)
local Config = require(Shared.Config)
local Weapons = require(Shared.Weapons)
local Audio = require(script.Parent.Audio)
local Bodies = require(script.Parent.Bodies)
local Fx = require(script.Parent.Fx)
local Settings = require(script.Parent.Settings)
local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local models = ReplicatedStorage:WaitForChild("GunModels")
local rng = Random.new()

local Guns = { aiming = false }

local rad, sin, cos, clamp, noise = math.rad, math.sin, math.cos, math.clamp, math.noise
local V3, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local HOME = CF()

-- A spring: pulls back to its goal, with some wobble. Heavy things are slower.
local function spring(stiffness, damping)
	return { p = Vector3.zero, v = Vector3.zero, k = stiffness, d = damping }
end
local function settle(s, dt, goal, weight)
	weight = weight or 1
	local k, d = s.k / weight, s.d / math.sqrt(weight)
	local steps = math.ceil(dt / 0.008)
	local h = dt / steps
	for _ = 1, steps do
		s.v += ((goal or Vector3.zero) - s.p) * k * h - s.v * d * h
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

local gun = nil -- the one in your hands
local view = nil -- the parts you see
local cleanCF = nil -- the camera without our shake on it
local camera = workspace.CurrentCamera

local kick, twist = spring(300, 21), spring(200, 16) -- gun: position, rotation
local shake = spring(250, 18) -- camera
local sway, strafe, lag = spring(110, 12), spring(60, 10), spring(90, 11)
local aimSpring = spring(150, 21)
local aim, run, wall, up, lean, roll, low = 0, 0, 0, 0, 0, 0, 0
local climb = Vector2.zero -- kick that hasn't reached your aim yet
local owed = Vector2.zero -- kick your arms will pull back down by themselves
local bob, lastStance = 0, 0
local reloadPose = HOME
local busyAt = -1 -- the last moment a screen was open: the click that closed it isn't a shot
local wantAim, wantFire, held, leanLeft, leanRight = false, false, false, false, false
local pressedAt = 0 -- when the trigger went down
local TAP = 0.2 -- seconds: let go before this and an automatic fires just the one
local zoom = 9 -- how far back the camera was before you drew
local over = false -- aiming over the shoulder right now (else through your own eyes)
local NEAR, FAR = 4.5, 13 -- how close and how far the camera sits over your shoulder
local SHOULDER_AIM = 0.65 -- over the shoulder you're this steady compared to the sights (Server.Combat too)
local maxZoom = 13 -- the same as Client.Movement (reading it here got Roblox's 400 when this loaded first)
local turned = false -- we're turning your body to face where you look

-- The small dim dot, only while aiming over the shoulder
local dotGui = UIKit.make("ScreenGui", { Name = "AimDot", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 2 }, player:WaitForChild("PlayerGui"))
local dot = UIKit.round(UIKit.make("Frame", {
	Size = UDim2.fromOffset(4, 4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(226, 220, 208), BackgroundTransparency = 1, BorderSizePixel = 0,
}, dotGui), 2)
local dotEdge = UIKit.make("UIStroke", { Color = Color3.new(), Transparency = 1, Thickness = 1 }, dot)

-- The parts -----------------------------------------------------------------
local function buildView(look, kind)
	local folder = Instance.new("Folder")
	folder.Name = "Hands"
	local made = { folder = folder, parts = {}, hands = Weapons.hands(look) }
	local function add(name, from)
		local part = from[name]:Clone()
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Parent = folder
		made.parts[name] = { part = part, offset = CF(part:GetAttribute("Offset")) }
		return made.parts[name]
	end
	for _, name in look.Parts do
		add(name, models[kind])
	end
	for _, name in made.hands do
		local hand, sleeve = add(name, models.Hands), add(name .. "Sleeve", models.Hands)
		-- cuffs up to the wrist, so you can see what you're wearing
		sleeve.offset += (hand.offset.Position - sleeve.offset.Position).Unit * 0.62
	end
	if look.Melee then
		folder.Parent = camera
		return made
	end
	-- a barrel that's been working keeps smoking
	local tip = UIKit.make("Attachment", {}, made.parts.Barrel.part)
	tip.Position = made.parts.Barrel.offset:PointToObjectSpace(look.Muzzle)
	made.wisp = UIKit.make("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(Color3.fromRGB(170, 168, 164)), Rate = 0,
		Size = NumberSequence.new(0.05, 0.5), Lifetime = NumberRange.new(0.7, 1.5), Speed = NumberRange.new(0.2, 0.5), Rotation = NumberRange.new(0, 360),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.95), NumberSequenceKeypoint.new(0.2, 0.86), NumberSequenceKeypoint.new(1, 1) }),
		Acceleration = V3(0, 1.3, 0), SpreadAngle = Vector2.new(20, 20), Drag = 1,
	}, tip)
	folder.Parent = camera
	return made
end

local function place(name, cf, hidden)
	local entry = view.parts[name]
	entry.part.CFrame = hidden and CF(0, -5000, 0) or cf * entry.offset
end

-- Through your eyes you see these hands; over the shoulder you see your body's instead
local function showView(on)
	for _, entry in view.parts do
		entry.part.LocalTransparencyModifier = on and 0 or 1
	end
end

-- Which way you aim: through the sights, or over your shoulder (Settings "Aim view"). Never in a car.
local function setView(shoulder)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	over = shoulder
	showView(not shoulder)
	player:SetAttribute("Shoulder", shoulder or nil) -- Client.Bodies shows your body's gun to you
	if shoulder then
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMaxZoomDistance = FAR
		player.CameraMinZoomDistance = NEAR
	else
		if turned and humanoid then
			humanoid.AutoRotate = true
		end
		turned = false
		dot.BackgroundTransparency, dotEdge.Transparency = 1, 1
		player.CameraMinZoomDistance = 0.5
		player.CameraMaxZoomDistance = maxZoom
		player.CameraMode = Enum.CameraMode.LockFirstPerson
	end
end

local function dressHands()
	local character = player.Character
	local colors = character and character:FindFirstChildOfClass("BodyColors")
	local arm = character and character:FindFirstChild("RightHand")
	local skin = character and character:GetAttribute("Hands") or colors and colors.RightArmColor3 or arm and arm.Color or Color3.fromRGB(150, 104, 74)
	local sleeve = character and character:GetAttribute("Sleeve")
	for _, name in view.hands do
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
	if UIKit.gui.PhoneOut.Visible then
		return true
	end
	for _, child in UIKit.gui:GetChildren() do -- the phone in your pocket is always there, so that one doesn't count
		if child:IsA("Frame") and child.Name ~= "Phone" and child.Visible and child.BackgroundTransparency < 1 and child.AbsoluteSize.X > 150 and child.AbsoluteSize.Y > 150 then
			return true
		end
	end
	return UserInputService:GetFocusedTextBox() ~= nil
end

-- The car you sit in (shooting out of it), or nil.
local function ride()
	local character = player.Character
	local humanoid = character and character:GetAttribute("InCar") and character:FindFirstChildOfClass("Humanoid")
	local model = humanoid and humanoid.SeatPart
	local holder = workspace:FindFirstChild("Cars")
	while model and model.Parent ~= holder do
		model = model.Parent
	end
	return model
end

-- What our own rays pass through: you, the gun, the smoke, and the car you're shooting out of.
local function passes()
	return { player.Character, Fx.folder, camera, ride() }
end

-- Cover. Crouched behind a car (or a low wall) with a gun out, your body hides you. Aim or shoot and you
-- come up just far enough to see over it (Client.Movement reads Guns.peek); if it's too tall for that you
-- lean out at the side that's open. Let go and you're back down.
local COVER, SIDESTEP, SILL = 4.6, 0.9, 1.35 -- how near it has to be, how far you lean, and how much higher a foot on the car's sill gets you
local TUCKED = 0.95 -- how far beside your head the camera sits then (over the shoulder)
local EYES = 1.45 -- how far your head is above your hips
local tuck = 0
local covered -- { Up = studs to come up, Side = -1 or 1, Low = you can see over it standing up }
local function isCar(part)
	local at = part
	while at and at ~= workspace do
		if at.Name == "CurbCar" or at.Name == "ParkedCar" or at.Name == "Cars" and at.Parent == workspace then
			return true
		end
		at = at.Parent
	end
	return false
end
local function blocked(from, way, far)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = passes()
	local hit = workspace:Raycast(from, way * far, params)
	if hit and isCar(hit.Instance) then -- (a car's body is only a picture to walk into, but not to shoot into)
		return hit
	elseif not hit or not hit.Instance.CanCollide then
		return nil
	end
	local model = hit.Instance:FindFirstAncestorOfClass("Model")
	return not (model and model:FindFirstChildOfClass("Humanoid")) and hit or nil
end
local function findCover(head, crouched)
	local way = camera.CFrame.LookVector
	way = V3(way.X, math.max(way.Y, -0.12), way.Z).Unit
	-- where your eyes are when you aren't coming up, from the ground (your body is always a little behind)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local under = RaycastParams.new()
	under.FilterDescendantsInstances = { character }
	local floor = root and workspace:Raycast(root.Position, V3(0, -7, 0), under)
	if not floor then
		return nil
	end
	local eyes = floor.Position.Y + (character:GetAttribute("StandHeight") or 3.3) + EYES - (crouched and Config.CrouchDrop or 0)
	local base = V3(head.Position.X, eyes, head.Position.Z)
	local front = blocked(base, way, COVER) or blocked(base - V3(0, 0.3, 0), way, COVER)
	if not front then
		return nil
	end
	local car = isCar(front.Instance)
	local most = (crouched and Config.CrouchDrop or 0) + (car and SILL or 0)
	local right = camera.CFrame.RightVector
	local eye = over and right * TUCKED + V3(0, 0.3, 0) -- over the shoulder your view has to clear it too
	for up = 0.15, most, 0.1 do
		local at = base + V3(0, up, 0)
		if not blocked(at, way, COVER) and not blocked(at - V3(0, 0.22, 0), way, COVER) and not (eye and blocked(at + eye, way, COVER + 1)) then
			return { Up = math.min(up + 0.08, most), Low = true, Eyes = eyes }
		end
	end
	for _, side in { 1, -1 } do
		if not blocked(base, right * side, SIDESTEP + 0.3) and not blocked(base + right * side * SIDESTEP, way, COVER) then
			return { Side = side, Low = car }
		end
	end
	return { Low = car or not blocked(base + V3(0, most + 1.2, 0), way, COVER) }
end

local function rootVelocity()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and not ride() and root.AssemblyLinearVelocity or Vector3.zero -- in a car you sit still
end

-- Things that happen at a moment in a movement ----------------------------------
-- The gun in your body's hands (Client.Bodies), where everybody else sees it.
local function bodyFrame()
	local handle = gun and gun.tool:FindFirstChild("Handle")
	local frame = handle and models:FindFirstChild(gun.kind) and models[gun.kind]:FindFirstChild("Frame")
	return frame and handle.CFrame * CF(-frame:GetAttribute("Offset") * Weapons.TOOL_SCALE) or nil
end

local function eject(count)
	local body = over and bodyFrame()
	local base, scale = body or gun.cf, body and Weapons.TOOL_SCALE or 1
	local right, top, ahead = base.RightVector, base.UpVector, base.LookVector
	for i = 1, count do
		local from = base * CF(gun.look.Port * scale)
		local throw
		if count > 1 then -- shaken out of a cylinder
			from *= CF(cos(i) * 0.07, sin(i) * 0.07, 0)
			throw = -ahead * rng:NextNumber(2.5, 4.5) + right * rng:NextNumber(-0.8, 0.8)
		else
			throw = right * rng:NextNumber(6, 9.5) + top * rng:NextNumber(4.5, 8) - ahead * rng:NextNumber(0, 2)
		end
		Fx.casing(gun.look.Shell, from, throw + rootVelocity(), 1)
	end
end

local function act(event)
	local what = event[2]
	if what == "sound" then
		Audio.play(event[3], view.parts.Frame.part, { Vol = event[4] })
	elseif what == "push" then
		kick.v += event[3]
		twist.v += event[4]
	elseif what == "eject" then
		eject(event[3])
	elseif what == "load" then
		gun.mag = math.min(gun.mag + 1, gun.item.Mag, gun.total)
	elseif what == "drop" then
		local name = event[3]
		local old = models[gun.kind][name]:Clone()
		old.Anchored, old.CanCollide, old.CanQuery = false, false, false
		task.delay(0.3, function() -- clear of your own legs first, then it hits the ground
			if old.Parent then
				old.CanCollide = true
			end
		end)
		old.CFrame = view.parts[name].part.CFrame
		local body = over and bodyFrame()
		if body then -- out of the gun in your body's hands
			local at = gun.cf:ToObjectSpace(old.CFrame)
			old.Size *= Weapons.TOOL_SCALE
			old.CFrame = body * CF(at.Position * Weapons.TOOL_SCALE) * at.Rotation
		end
		old.AssemblyLinearVelocity = -gun.cf.UpVector * 4 + rootVelocity()
		old.AssemblyAngularVelocity = V3(2, 1, 3)
		old.Parent = Fx.folder
		task.delay(1, function()
			Audio.play("HitHard", old.Position, { Vol = 0.5, Speed = 0.8 })
		end)
		task.delay(20, old.Destroy, old)
	end
end

-- Reloading: one movement, or Start, then Each until it's full, then Finish ---------
local function enter(step, name)
	gun.step, gun.stepName, gun.stepAt, gun.seen = step, name, os.clock(), -1
end

local function after() -- how many rounds the next magazine has (Server.Inventory says)
	return math.min(gun.tool:GetAttribute("Next") or gun.total, gun.item.Mag)
end

local function reload()
	if not gun or gun.look.Melee or gun.step or gun.leaving or up < 0.95 or os.clock() - gun.firedAt < gun.look.Cycle.Seconds * 0.8 then
		return
	end
	if gun.mag >= gun.item.Mag or gun.total <= gun.mag or not gun.look.Reload.Each and after() <= gun.mag then
		return
	end
	gun.wasEmpty = gun.mag == 0
	local steps = gun.look.Reload
	if steps.Each then
		enter(steps.Start, "Start")
	else
		enter(steps, "Only")
	end
	remotes.Reload:FireServer()
end

-- What the reload is doing right now. Returns the step and how far into it we are.
local function advance(now)
	local step = gun.step
	if not step then
		return nil, 0
	end
	local t = now - gun.stepAt
	Motion.events(step.Events, gun.seen, t, act)
	if gun.wasEmpty then
		Motion.events(step.WhenEmpty, gun.seen, t, act)
	end
	if step.LoadAt and gun.stepName == "Only" and gun.seen < step.LoadAt and t >= step.LoadAt then
		gun.loaded = after()
	end
	if step.Release and t >= step.Release then
		gun.open = false
	end
	gun.seen = t
	if t >= step.Seconds then
		local steps = gun.look.Reload
		if gun.stepName == "Only" then
			gun.mag, gun.step, gun.open = gun.loaded or after(), nil, false
		elseif gun.stepName == "Finish" then
			gun.step, gun.open = nil, false
		elseif gun.mag < gun.item.Mag and gun.total > gun.mag then
			enter(steps.Each, "Each")
		else
			enter(steps.Finish, "Finish")
		end
		return gun.step, 0
	end
	return step, t
end

-- Firing ------------------------------------------------------------------------
local function heatNow(now)
	return math.max(gun.heat - (now - gun.heatAt) * gun.look.Handling.Spread.Cool, 0)
end

-- A swing. Where it lands is felt here at once; who it hurts is up to the server.
local function swing(now)
	local mine, item = gun, gun.item
	mine.ready, mine.firedAt, mine.cycled = now + item.Cooldown, now, -1
	mine.swing = (mine.swing or 0) % #mine.look.Swings + 1
	mine.cycle = mine.look.Swings[mine.swing]
	shake.v += V3(0.15, mine.swing == 1 and 0.5 or -0.5, mine.swing == 1 and 0.7 or -0.7) * Settings.get("Shake")
	Audio.play(mine.look.Sounds.Swing, view.parts.Frame.part)
	task.delay(item.Strike, function()
		if gun ~= mine or mine.leaving then
			return
		end
		local eye = cleanCF or camera.CFrame
		remotes.Shoot:FireServer(eye.Position + eye.LookVector * 10)
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { player.Character, Fx.folder, camera }
		local hit = workspace:Spherecast(eye.Position, 0.7, eye.LookVector * (item.Range - 0.7), params) or workspace:Raycast(eye.Position, eye.LookVector * item.Range, params)
		if hit then
			local model = hit.Instance:FindFirstAncestorOfClass("Model")
			local flesh = model ~= nil and (model:FindFirstChildOfClass("Humanoid") or model.Parent:FindFirstChildOfClass("Humanoid")) ~= nil
			Fx.slash(hit.Position, hit.Normal, hit.Instance, flesh)
			kick.v += V3(0, 0, flesh and 2.4 or 4) -- it stops against something
			shake.v += V3(-0.5, 0, 0) * Settings.get("Shake")
		end
	end)
	return true
end

local function fire(now)
	if not gun or gun.leaving or up < 0.92 or mouseFree.Visible then
		return false
	end
	if gun.look.Melee then
		return now >= gun.ready and swing(now)
	end
	if run > 0.35 or wall > 0.6 or covered and covered.Up and player.Character.Head.Position.Y < covered.Eyes + covered.Up - 0.3 or covered and covered.Side and math.abs(lean) < 0.75 then
		return false -- (still coming out from behind the car)
	end
	if gun.step then
		if not gun.look.Reload.Each or gun.mag <= 0 then
			return false
		end
		gun.step = nil -- shoot with what's in it
	end
	if now < gun.ready then
		return false
	end
	gun.trigger = now
	if gun.mag <= 0 then
		held = false
		gun.ready = now + 0.25
		Audio.play("Dry", view.parts.Frame.part)
		reload()
		return true
	end
	gun.ready = math.max(gun.ready, now - 0.03) + gun.item.Cooldown
	local seed = gun.total
	gun.mag -= 1
	gun.total -= 1
	gun.firedAt, gun.cycled = now, -1
	gun.open = gun.mag <= 0
	local character = player.Character
	local handling, item = gun.look.Handling, gun.item

	-- it goes where the gun points, not where you wish it did
	local velocity = rootVelocity()
	local warm = heatNow(now)
	gun.heat, gun.heatAt = warm + 1, now
	gun.smoke = math.min(gun.smoke + 1, 14)
	local spread = Ballistics.spread(handling, {
		Aim = Guns.aiming and (over and SHOULDER_AIM or 1) or 0, Speed = V3(velocity.X, 0, velocity.Z).Magnitude, Air = math.abs(velocity.Y) > 8,
		Crouch = character:GetAttribute("Crouching") == true, Heat = warm,
		OneHand = character:GetAttribute("Bag") ~= nil and not gun.look.OneHand,
	})
	local eye = over and gun.eye or camera.CFrame
	local start = eye.Position
	local head = character:FindFirstChild("Head")
	if over and head then -- over the shoulder: from beside your head along the same line, so nothing behind you gets hit
		start += eye.LookVector * math.max((head.Position - eye.Position):Dot(eye.LookVector), 0)
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = passes()
	local function cast(direction)
		local result
		for _ = 1, 6 do
			result = workspace:Raycast(start, direction * item.Range, params)
			local part = result and result.Instance
			if part and part:IsA("BasePart") and part.Transparency >= 1 and not part.CanCollide and part.Name ~= "HumanoidRootPart" then
				params:AddToFilter(part)
			else
				break
			end
		end
		return result, result and result.Position or start + direction * item.Range
	end
	local _, target = cast(eye.LookVector)
	remotes.Shoot:FireServer(target)

	local body = over and bodyFrame()
	if not gun.look.Wires then
		Fx.muzzle(body and body * CF(gun.look.Muzzle * Weapons.TOOL_SCALE) or gun.cf * CF(gun.look.Muzzle), gun.look.Flash)
	end
	if over then
		Bodies.fired(character) -- your arms take the kick, like everybody else's
	end
	Audio.shot(gun.look, view.parts.Frame.part, true)
	local pellets = Ballistics.pellets(item, spread, seed)
	for _, pellet in pellets do
		local result, position = cast(Ballistics.turn(eye.LookVector, pellet))
		if gun.look.Wires then
			local model = result and result.Instance:FindFirstAncestorOfClass("Model")
			Fx.wires(((body or gun.cf) * CF(gun.look.Muzzle * (body and Weapons.TOOL_SCALE or 1))).Position, position, model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil)
		elseif result then
			local model = result.Instance:FindFirstAncestorOfClass("Model")
			local flesh = model ~= nil and (model:FindFirstChildOfClass("Humanoid") or model.Parent:FindFirstChildOfClass("Humanoid")) ~= nil
			Fx.impact(position, result.Normal, result.Instance, flesh, 1 / (#pellets) ^ 0.6, eye.Position)
		end
	end

	-- the kick
	local k = handling.Kick
	local hard = (1 - aim * 0.3) * (character:GetAttribute("Crouching") and 0.82 or 1)
	local function either(x)
		return rng:NextNumber(-x, x)
	end
	kick.v += V3(either(k.Side), k.Up * hard, k.Back * hard * rng:NextNumber(0.9, 1.1))
	twist.v += V3(k.Flip * hard * rng:NextNumber(0.88, 1.12), either(k.Roll * 0.5), either(k.Roll))
	shake.v += V3(k.Shake, either(k.Shake * 0.35), either(k.Shake * 0.85)) * Settings.get("Shake")
	climb += Vector2.new(rng:NextNumber(k.Climb[1], k.Climb[2]), either(k.Drift)) * hard
	return true
end

-- Taking it out and putting it away ------------------------------------------------
local function finish() -- empty hands again
	if not gun then
		return
	end
	gun.connection:Disconnect()
	gun = nil
	Guns.aiming = false
	wantFire = false
	ProximityPromptService.Enabled = true
	if view then
		view.folder:Destroy()
		view = nil
	end
end

local function lookBack() -- step back behind yourself, as far as you were before
	wantAim, held, leanLeft, leanRight = false, false, false, false
	if cleanCF then
		camera.CFrame = cleanCF
		cleanCF = nil
	end
	camera.FieldOfView = 70
	mouseFree.Visible = false
	UserInputService.MouseIconEnabled = true
	if over then -- back to the normal camera, as far back as you had it
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	over = false
	player:SetAttribute("Shoulder", nil)
	dot.BackgroundTransparency, dotEdge.Transparency = 1, 1
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if turned and humanoid then
		humanoid.AutoRotate = true
	end
	turned = false
	player.CameraMaxZoomDistance = maxZoom
	player.CameraMode = Enum.CameraMode.Classic
	player.CameraMinZoomDistance = zoom
	task.delay(0.15, function()
		if not gun then
			player.CameraMinZoomDistance = 0.5
		end
	end)
end

local function draw(tool)
	UIKit.gui.PhoneOut.Visible = false -- one or the other: with the phone up you couldn't aim (owner, Dec 19)
	finish()
	local kind = tool:GetAttribute("Kind")
	local look, item = Weapons[kind], Items[kind]
	gun = {
		tool = tool, kind = kind, look = look, item = item, mag = tool:GetAttribute("Mag") or 0, total = tool:GetAttribute("Ammo") or 0, cf = camera.CFrame,
		trigger = 0, firedAt = 0, ready = 0, heat = 0, heatAt = 0, smoke = 0, cycled = 9, seen = -1, drawn = os.clock(),
	}
	gun.open = gun.mag <= 0
	local mine = gun
	local function check() -- trust our own count while shooting, the server's when the dust settles
		task.delay(0.45, function()
			if gun == mine and not mine.step and os.clock() - mine.firedAt > 0.4 then
				mine.mag, mine.total = tool:GetAttribute("Mag"), tool:GetAttribute("Ammo")
				mine.open = mine.mag <= 0
			end
		end)
	end
	gun.connection = tool.AttributeChanged:Connect(check)
	up, aim, run, wall, lean, roll = 0, 0, 0, 0, 0, 0
	Guns.peek, covered = 0, nil
	aimSpring.p, aimSpring.v = Vector3.zero, Vector3.zero
	climb, owed, reloadPose = Vector2.zero, Vector2.zero, HOME
	camera = workspace.CurrentCamera
	view = buildView(look, kind)
	dressHands()
	if player.CameraMode ~= Enum.CameraMode.LockFirstPerson and player.Character:FindFirstChild("Head") then
		local away = (camera.CFrame.Position - player.Character.Head.Position).Magnitude
		zoom = away > 2 and math.clamp(away, 5, player.CameraMaxZoomDistance) or zoom
	end
	over = nil -- the view is set on the first frame (Guns.step: through the sights or over the shoulder)
	if not look.Melee then
		Audio.ready(look)
	end
	Audio.play(look.Sounds.Draw or "Draw", view.parts.Frame.part)
	Audio.play("Cloth", view.parts.Frame.part)
end

local function inHand()
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	return tool and tool:GetAttribute("IsWeapon") and Weapons[tool:GetAttribute("Kind")] and tool or nil
end

local function stow() -- it goes back in your waistband; then whatever's next comes out
	if gun and not gun.leaving then
		gun.leaving, gun.leftFrom, gun.step = os.clock(), up, nil
		wantFire = false
		Audio.play("Stow", view.parts.Frame.part)
	end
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
	if not root or not humanoid or humanoid.Health <= 0 then
		finish()
		lookBack()
		return
	end
	if gun.tool.Parent ~= character then
		stow()
	end
	dt = math.min(dt, 0.1)
	local now = os.clock()
	local look = gun.look
	local handling = look.Handling
	local weight = handling.Weight

	-- coming out or going away
	if gun.leaving then
		up = gun.leftFrom * (1 - clamp((now - gun.leaving) / handling.StowTime, 0, 1))
		if up <= 0 then
			local following = inHand()
			finish()
			if following then
				draw(following)
			else
				lookBack()
			end
			return
		end
	elseif up < 1 then
		local before = up
		up = clamp((now - gun.drawn) / handling.DrawTime, 0, 1)
		if before < 0.75 and up >= 0.75 then -- it arrives with some weight
			twist.v += V3(-1.4, 0.4, 0.8) * weight ^ 0.5
			kick.v += V3(0, 1, -0.6) * weight ^ 0.5
		end
	end

	local shoulder = Settings.get("Shoulder") == 1 and not ride() and not look.Melee
	if shoulder ~= over then
		setView(shoulder)
	end
	local busy = screenOpen()
	mouseFree.Visible = busy
	UserInputService.MouseIconEnabled = busy
	if over and not busy then
		-- you face where you look, and the mouse stays in the middle like through the sights
		local flatLook = camera.CFrame.LookVector * V3(1, 0, 1)
		if flatLook.Magnitude > 0.1 and not character:GetAttribute("HeldUp") then
			humanoid.AutoRotate, turned = false, true
			root.CFrame = CFrame.lookAlong(root.Position, flatLook.Unit)
		end
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		end
	end
	if busy then
		busyAt = now
	end
	if now - busyAt < 0.15 then
		wantFire = false
	end
	if busy then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default -- first person holds it in the middle, and then you can't click anything
	end
	if not busy then
		if wantFire then
			wantFire = false
			if not fire(now) and (covered and (covered.Up or covered.Side) and now - pressedAt < 0.6 or not look.Auto and now < gun.ready and gun.ready - now < 0.12) then
				wantFire = held -- a click a hair early still counts
			end
		elseif held and look.Auto and now - pressedAt > TAP and pressedAt > busyAt + 0.15 then
			fire(now)
		end
	end

	-- what you're doing
	local velocity = rootVelocity()
	local flat = V3(velocity.X, 0, velocity.Z)
	local speed = flat.Magnitude
	local moving, t = advance(now)
	local sprinting = character:GetAttribute("Sprinting") == true and speed > 11 and not wantAim
	local crouched = character:GetAttribute("Crouching") == true
	local aimed = wantAim and not look.Melee and not busy and not sprinting and not moving and not gun.leaving and up > 0.6
	if aimed ~= Guns.aiming then
		Guns.aiming = aimed
		ProximityPromptService.Enabled = not aimed
		Audio.play("Cloth", view.parts.Frame.part, { Vol = 0.5 })
		if aimed then
			Audio.play("Gear", view.parts.Frame.part, { Vol = 0.5 })
		end
	end
	local face = character:FindFirstChild("Head")
	covered = face and not look.Melee and not ride() and findCover(face, crouched) or nil
	local popped = wantAim or held or wantFire or now - gun.firedAt < 0.7
	local rise = covered and covered.Up and popped and not busy and not moving and covered.Up or 0
	if rise > 0 and Guns.peek > 0 and math.abs(rise - Guns.peek) < 0.25 then
		rise = math.max(rise, Guns.peek) -- don't bob up and down over a bump in the hood
		covered.Up = rise
	end
	Guns.peek = rise
	tuck = ease(tuck, rise > 0 and 1 or 0, 9, dt)
	local quick = 0.2 / handling.AimTime
	aimSpring.k, aimSpring.d = 420 * quick * quick, 36 * quick
	aim = settle(aimSpring, dt, V3(aimed and wall < 0.5 and 1 or 0, 0, 0)).X
	local steady = clamp(aim, 0, 1)
	run = ease(run, sprinting and not moving and 1 or 0, 8 / weight ^ 0.5, dt)
	low = ease(low, crouched and 1 or 0, 9, dt)
	local leanGoal = aimed and (leanRight and 1 or 0) - (leanLeft and 1 or 0) or 0
	if leanGoal == 0 and covered and covered.Side and popped and not busy and not moving then
		leanGoal = covered.Side
	end
	lean = ease(lean, leanGoal, 8, dt)

	-- the kick goes into your aim, then your arms bring most of it back down
	local give = climb * (1 - math.exp(-18 * dt))
	climb -= give
	owed += give * handling.Kick.Settle
	local back = Vector2.zero
	if now - gun.firedAt > 0.09 then
		back = owed * (1 - math.exp(-5.5 * dt))
		owed -= back
	end
	local clean = camera.CFrame
	local turn = Vector3.zero -- how fast you're looking around
	if lastLook then
		local dx, dy = lastLook:ToObjectSpace(clean):ToOrientation()
		if dx < 0 then -- pulled it down yourself: your arms have less left to do
			owed = Vector2.new(math.max(owed.X + math.deg(dx), 0), owed.Y)
		end
		turn = V3(clamp(dx / dt, -9, 9), clamp(dy / dt, -9, 9), 0)
	end
	clean *= ANG(rad(give.X - back.X), rad(give.Y - back.Y), 0)
	local pitch, yaw = clean:ToOrientation()
	clean = CF(clean.Position) * CFrame.fromOrientation(clamp(pitch, rad(-80), rad(80)), yaw, 0)
	cleanCF, lastLook = clean, clean

	-- landing
	local shakes, bobs = Settings.get("Shake"), Settings.get("Bob")
	local falling = humanoid.FloorMaterial == Enum.Material.Air
	if airborne and not falling then
		local hit = clamp(-lastY, 0, 60)
		shake.v += V3(-hit * 0.035, 0, 0) * shakes
		kick.v += V3(0, -hit * 0.05 * weight, 0)
		twist.v += V3(-hit * 0.03 * weight, 0, 0)
	end
	airborne = falling
	if falling then
		lastY = velocity.Y
	end

	local side, ahead = clean.RightVector:Dot(flat), clean.LookVector:Dot(flat)
	roll = ease(roll, (-side * 0.0035 + clamp(turn.Y, -6, 6) * 0.006) * bobs, 7, dt)
	local soft = 1 - steady * 0.8
	bob += dt * (falling and 0 or speed) * (0.66 - clamp(speed - 9, 0, 11) * 0.015)
	local pace = clamp(speed / 9, 0, 2) * (falling and 0.2 or 1)
	local uneven = 1 + noise(bob * 0.21, 3) * 0.5 -- no two steps the same
	local walk = V3(sin(bob) * 0.022, -math.abs(cos(bob)) * 0.027 * uneven, sin(bob * 2) * 0.006) * pace * soft
	-- breathing: slow when you're calm, quick and shallow when you're hurt or been running
	local strain = 1 + (1 - humanoid.Health / humanoid.MaxHealth) * 0.8 + (character:GetAttribute("Winded") and 0.9 or 0)
	gun.breath = (gun.breath or 0) + dt * strain
	local b = gun.breath
	local breathe = V3(noise(b * 0.42, 1) * 0.011, sin(b * 1.5) * 0.0055 + noise(b * 0.5, 7) * 0.007, 0) * (1 - steady * 0.62) * (0.7 + strain * 0.3) * (crouched and 0.7 or 1)

	-- your head
	local s = settle(shake, dt)
	local leanShift = lean * 0.9
	if math.abs(leanShift) > 0.02 then -- not through walls
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = passes()
		local hit = workspace:Raycast(clean.Position, clean.RightVector * (leanShift + math.sign(leanShift) * 0.4), params)
		if hit then
			leanShift = math.sign(leanShift) * math.max(hit.Distance - 0.4, 0)
		end
	end
	local headBob = V3(sin(bob) * 0.028, -math.abs(cos(bob)) * 0.05 * uneven, 0) * pace * (1 - steady * 0.6) * bobs
	local final = clean * CF(V3(leanShift, -math.abs(lean) * 0.12, 0) + headBob)
		* ANG(s.X * 0.16 + breathe.Y * 0.25, s.Y * 0.16 + breathe.X * 0.2, s.Z * 0.16 + roll - lean * rad(13) + sin(bob) * 0.005 * pace * bobs)
	local car = ride()
	if car then -- shooting from a car: your head goes to the window on your side, under the roof
		local seat = humanoid.SeatPart
		local frame = car:GetPivot()
		local side = seat and math.sign(frame:PointToObjectSpace(seat.Position).X) or -1
		final = final + frame.RightVector * (side == 0 and -1 or side) * 0.85 - frame.UpVector * 0.4
	end
	local head = character:FindFirstChild("Head")
	if over and head then -- over your right shoulder, closer in while you aim, never through a wall
		local want = final * CF(2.3 - (2.3 - TUCKED) * tuck, 0.55 - 0.15 * tuck, -1.1 * steady)
		local from = head.Position + V3(0, 0.4, 0)
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = passes()
		local hit = workspace:Spherecast(from, 0.3, want.Position - from, params)
		final = hit and (want - want.Position + from + (want.Position - from).Unit * math.max(hit.Distance - 0.05, 0)) or want
	end
	camera.CFrame = final
	gun.eye = final
	local wide = Settings.get("Fov")
	if over then
		camera.FieldOfView = wide - 12 * steady + run * 4
		local seen = steady > 0.5 and not busy and not gun.leaving
		dot.BackgroundTransparency = seen and 0.55 or 1
		dotEdge.Transparency = seen and 0.8 or 1
	else
		camera.FieldOfView = wide + (look.AimFov - wide) * steady + run * 4
	end

	-- something right in front of you: pull the gun in
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = passes()
	local long = math.max(-look.Muzzle.Z - look.Hip.Z * 1, 2.2) + 0.25
	local hit = workspace:Raycast(over and head and head.Position or final.Position, final.LookVector * long, params)
	local tight = hit and not look.Melee and hit.Instance.CanCollide and clamp((long - hit.Distance) / (long * 0.4), 0, 1) or 0
	if covered and (covered.Low or covered.Side) then
		tight = math.min(tight, 0.25) -- a car or a low wall: the gun stays pointed where you look
	end
	wall = ease(wall, tight, 11 / weight ^ 0.4, dt)

	-- the gun: it's heavier than your eyes, so it follows them
	local sw = settle(sway, dt, V3(turn.X, turn.Y, 0), weight)
	local st = settle(strafe, dt, V3(side / 9, 0, ahead / 9), weight)
	local lg = settle(lag, dt, V3(0, clamp(velocity.Y, -40, 40) / 40, 0), weight)
	local k, w = settle(kick, dt, nil, weight ^ 0.6), settle(twist, dt, nil, weight ^ 0.6)
	local cycle = gun.cycle or look.Cycle
	local since = now - gun.firedAt
	if gun.cycled < cycle.Seconds then
		Motion.events(cycle.Events, gun.cycled, since, act)
		gun.cycled = since
	end
	local cycling = since < cycle.Seconds and not moving
	local wanted = moving and moving.Gun and Motion.at(moving.Gun, t) or cycling and cycle.Gun and Motion.at(cycle.Gun, since) or HOME
	reloadPose = reloadPose:Lerp(wanted, 1 - math.exp(-24 * dt)) -- so cutting it short isn't a jump

	local ads = CF(0, -look.Sight, -look.AimAt)
	local pose = look.Hip:Lerp(ads, aim)
	local arc = sin(math.pi * steady) -- it swings up to your eye, it doesn't slide
	pose = pose * CF(0, -0.035 * arc * weight, 0) * ANG(rad(1.5) * arc, 0, rad(-4) * arc * (aimed and 1 or -0.6))
	pose = pose:Lerp(look.Wall, wall * (moving and 0.3 or 1))
	pose = pose:Lerp(look.Run, smooth(run) * ((moving or cycling and look.Melee) and 0 or 1))
	local out = 1 - (1 - up) ^ 3
	pose = look.Low:Lerp(pose, out)
	pose = CF(reloadPose.Position) * pose * reloadPose.Rotation
	local loose = 1 - steady * 0.72
	local heavy = weight ^ 0.5
	local swing = run * speed / 20
	local cf = final
		* CF(walk * heavy + breathe * 2.2 * heavy + V3(sin(bob) * 0.1 * swing, math.abs(cos(bob)) * 0.08 * swing, cos(bob * 2) * 0.03 * swing))
		* CF((sw.Y * 0.016 - st.X * 0.02) * loose * heavy, (-sw.X * 0.014 - lg.Y * 0.09 - low * 0.02) * loose * heavy, st.Z * 0.03 * loose)
		* pose
		* CF(V3(k.X * 0.05, k.Y * 0.06, k.Z * 0.16))
		* ANG(w.X * 0.16 - sw.X * 0.016 * loose * heavy + sin(bob + 0.7) * 0.05 * swing, w.Y * 0.1 - sw.Y * 0.022 * loose * heavy + sin(bob) * 0.09 * swing,
			w.Z * 0.14 - (st.X * 0.05 + low * 0.09) * loose + sin(bob) * 0.012 * pace * loose + noise(b * 0.3, 11) * 0.02 * loose)
	gun.cf = cf

	-- every piece of it
	local tracks = moving and moving.Parts or cycling and cycle.Parts or nil
	for _, name in look.Parts do
		local at, hidden = cf, false
		if look.Only and look.Only[name] then
			hidden = not (moving and tracks and tracks[name])
		end
		if tracks and tracks[name] then
			at = cf * (moving and Weapons.piece(moving, name, t) or Motion.at(tracks[name], since))
		end
		if gun.open and look.Empty[name] and not (moving and tracks and tracks[name]) and since > 0.025 then
			at = cf * look.Empty[name]
		end
		if name == "Trigger" then
			at = cf * CF(0, 0, 0.018 * clamp(1 - (now - gun.trigger) / 0.12, 0, 1))
		end
		hidden = hidden or moving and moving.Hide and moving.Hide[name] and Motion.inside(moving.Hide[name], t)
		place(name, at, hidden)
	end
	place(view.hands[1], cf)
	place(view.hands[1] .. "Sleeve", cf)
	local hands = moving and moving.Hands or cycling and cycle.Hands or nil
	local show = moving and moving.Show
	for i, name in view.hands do
		if i == 1 then
			continue
		end
		local visible = name == look.Left and not (player.Character and player.Character:GetAttribute("Bag")) -- that hand's holding the duffel bag
		if show then -- (it still comes up to change the magazine)
			visible = show[name] ~= nil and Motion.inside(show[name], t)
		end
		local at = visible and hands and hands[name] and cf * Motion.at(hands[name], moving and t or since) or cf
		place(name, at, not visible)
		place(name .. "Sleeve", at, not visible)
	end

	gun.smoke = math.max(gun.smoke - dt * 2.2, 0)
	if view.wisp then
		view.wisp.Rate = since > 0.12 and not over and gun.smoke * 2 * Settings.level().Particles or 0
	end

	-- through your eyes your body's gun would be in the way; over the shoulder it's the one you see
	for _, part in gun.tool:GetChildren() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = over and 0 or 1
		end
	end
	if over then -- your body aims where you look right away, not when the server says so
		character:SetAttribute("Pitch", pitch)
		character:SetAttribute("Aiming", aimed or nil)
	end

	if now - lastStance > 0.1 then
		lastStance = now
		remotes.Stance:FireServer(pitch, math.abs(lean) < 0.05 and 0 or lean, aimed, nil, over == true, Guns.peek)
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
		button.Name = name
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
	wantFire, held, pressedAt = true, true, os.clock()
end, function()
	held = false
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

-- Changing view: scroll in all the way for the sights, scroll out for over the shoulder;
-- pinch on a phone, the right stick click on a controller. Settings remembers it.
local function viewTo(shoulder)
	if gun and not gun.look.Melee and not ride() and not screenOpen() then
		Settings.put("Shoulder", shoulder and 1 or 0)
	end
end
control("View", { K.ButtonR3 }, nil, nil, function()
	viewTo(not over)
end)
UserInputService.InputChanged:Connect(function(input, eaten)
	if eaten or input.UserInputType ~= Enum.UserInputType.MouseWheel or not gun then
		return
	end
	if input.Position.Z < 0 and not over then
		viewTo(true)
	elseif input.Position.Z > 0 and over and cleanCF then
		local head = player.Character and player.Character:FindFirstChild("Head")
		if head and (cleanCF.Position - head.Position).Magnitude <= NEAR + 1 then -- already as close as it goes
			viewTo(false)
		end
	end
end)
UserInputService.TouchPinch:Connect(function(_, scale, _, state, eaten)
	if eaten or state ~= Enum.UserInputState.End or not gun then
		return
	end
	if scale < 0.8 and not over then
		viewTo(true)
	elseif scale > 1.25 and over then
		viewTo(false)
	end
end)

local function onCharacter(character)
	local function check()
		local tool = inHand()
		if gun and gun.tool ~= tool then
			stow() -- the next one comes out when this one's away
		elseif gun and gun.leaving and gun.tool == tool then
			gun.leaving, gun.drawn = nil, os.clock() - up * gun.look.Handling.DrawTime -- changed your mind
		elseif tool and not gun then
			draw(tool)
		end
		for _, name in { "Reload", "AimTouch" } do
			touch[name].Visible = tool ~= nil and not Weapons[tool:GetAttribute("Kind")].Melee
		end
		touch.Fire.Text = touch.AimTouch.Visible and "Fire" or "Swing"
		context.Enabled = tool ~= nil
		touch.Visible = tool ~= nil and UserInputService.PreferredInput == Enum.PreferredInput.Touch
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
player.CharacterRemoving:Connect(function()
	if gun then
		finish()
		lookBack()
	end
end)

-- For the hotbar.
function Guns.current()
	if gun and not gun.leaving then
		return gun.tool, gun.mag, gun.total
	end
	return nil
end

return Guns
