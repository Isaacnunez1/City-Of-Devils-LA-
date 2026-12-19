--[[
	Movement: you walk like a person, with weight. It takes a step to get going and
	a step to stop, and you can't turn on the spot at a run. Hold Shift to run,
	until you're out of breath. C crouches (or hold Ctrl): smaller, slower, quieter,
	steadier. Landing hard slows you down, and so does being badly hurt. Getting
	hit hurts to look at. The camera is in View, climbing over things in Climb.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Audio = require(script.Parent.Audio)
local Climb = require(script.Parent.Climb)
local Stickup = require(game:GetService("ReplicatedStorage").Shared.Stickup)
local Guns = require(script.Parent.Guns)
local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
player.CameraMaxZoomDistance = 13
player.CameraMinZoomDistance = 0.5

local wantRun = false
local breath = 1
local winded = false
local swallowed = setmetatable({}, { __mode = "k" })

local context = UIKit.make("InputContext", { Name = "Moving", Enabled = true }, ReplicatedStorage)
local action = UIKit.make("InputAction", { Name = "Run", Type = Enum.InputActionType.Bool }, context)
UIKit.make("InputBinding", { KeyCode = Enum.KeyCode.LeftShift }, action)
action.Pressed:Connect(function()
	wantRun = true
end)
action.Released:Connect(function()
	wantRun = false
end)

-- Crouching. Your body really gets lower, so cover works.
local crouching = false
local drop, stand = 0, nil -- how far down you are now, and how tall you stand
local crouchRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Crouch")
local function crouch(down)
	local character = player.Character
	if crouching == down or not character then
		return
	end
	if not down then -- no standing up into a ceiling
		local head = character:FindFirstChild("Head")
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { character }
		if head and workspace:Raycast(head.Position, Vector3.yAxis * (Config.CrouchDrop + 0.6), params) then
			return
		end
	end
	crouching = down
	character:SetAttribute("Crouching", down or nil)
	crouchRemote:FireServer(down)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		Audio.play("Cloth", root)
	end
end
local tapCrouch = UIKit.make("InputAction", { Name = "Crouch", Type = Enum.InputActionType.Bool }, context)
UIKit.make("InputBinding", { KeyCode = Enum.KeyCode.C }, tapCrouch)
UIKit.make("InputBinding", { KeyCode = Enum.KeyCode.ButtonB }, tapCrouch)
tapCrouch.Pressed:Connect(function()
	crouch(not crouching)
end)
local holdCrouch = UIKit.make("InputAction", { Name = "CrouchHold", Type = Enum.InputActionType.Bool }, context)
UIKit.make("InputBinding", { KeyCode = Enum.KeyCode.LeftControl }, holdCrouch)
holdCrouch.Pressed:Connect(function()
	crouch(true)
end)
holdCrouch.Released:Connect(function()
	crouch(false)
end)

-- A stick or a thumb can't hold a key: tap to start running, it stops when you stop.
local function toggle()
	wantRun = not wantRun
end
local tap = UIKit.make("InputAction", { Name = "RunToggle", Type = Enum.InputActionType.Bool }, context)
UIKit.make("InputBinding", { KeyCode = Enum.KeyCode.ButtonL3 }, tap)
tap.Pressed:Connect(toggle)
local button = UIKit.button("Run", UIKit.DARK, UIKit.gui, {
	Size = UDim2.fromOffset(58, 58), AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -110, 1, -50), BackgroundTransparency = 0.5, Visible = false,
})
UIKit.round(button, 29)
button.Activated:Connect(toggle)
local duck = UIKit.button("Duck", UIKit.DARK, UIKit.gui, {
	Size = UDim2.fromOffset(52, 52), AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -176, 1, -50), BackgroundTransparency = 0.5, Visible = false,
})
UIKit.round(duck, 26)
duck.Activated:Connect(function()
	crouch(not crouching)
end)
local function settle()
	button.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch and not player:GetAttribute("Flying") -- (Client.Drone has its own)
		and not player:GetAttribute("InCar") and not player:GetAttribute("OnScreen") and not player:GetAttribute("OnPhone") and not player:GetAttribute("Placing") -- what's on the screen then is right there
	duck.Visible = button.Visible
end
settle()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(settle)
for _, name in { "Flying", "InCar", "OnScreen", "OnPhone", "Placing" } do
	player:GetAttributeChangedSignal(name):Connect(settle)
end

-- Weight. Takes what the keys, stick or thumb ask for and turns it into what a body
-- can do. Runs right after Roblox reads the controls.
local controls = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")):GetControls()
local wish, glide = Vector3.zero, Vector3.zero
local stumble = 0 -- 1 = just landed hard
local climbed = 0
RunService:BindToRenderStep("Weight", Enum.RenderPriority.Input.Value + 1, function(dt)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		wish, glide = Vector3.zero, Vector3.zero
		return
	end
	local push = controls:GetMoveVector()
	local look = workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = look.Magnitude > 0.01 and look.Unit or workspace.CurrentCamera.CFrame.UpVector * Vector3.new(1, 0, 1)
	wish = look * -push.Z + look:Cross(Vector3.yAxis) * push.X
	wish = wish.Magnitude > 1 and wish.Unit or wish
	local fast = math.clamp((humanoid.WalkSpeed - Config.WalkSpeed) / (Config.SprintSpeed - Config.WalkSpeed), 0, 1)
	local rate = humanoid.FloorMaterial == Enum.Material.Air and 1.6 or Config.Grip + (Config.SprintGrip - Config.Grip) * fast
	local change = wish - glide
	glide = change.Magnitude <= rate * dt and wish or glide + change.Unit * rate * dt
	player:Move(glide, false)
end)

-- The hills. How steep the open ground under you is, and how much of it you're walking up
-- (rise over run: 1 = a 45 degree climb, below 0 = going down). Roads, steps and floors are 0.
local feel = RaycastParams.new()
feel.RespectCanCollide = true
local function slope(character, humanoid)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return 0, 0
	end
	feel.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(root.Position, Vector3.yAxis * -(humanoid.HipHeight + root.Size.Y / 2 + 2.5), feel)
	if not hit or hit.Instance ~= workspace.Terrain then
		return 0, 0
	end
	local normal = hit.Normal
	local way = glide.Magnitude > 0.1 and glide.Unit or Vector3.zero
	return math.deg(math.acos(math.clamp(normal.Y, -1, 1))), math.clamp(-normal:Dot(way) / math.max(normal.Y, 0.2), -3, 3)
end

-- What the HUD shows: how much breath you have, and the most you can have while you're hungry or thirsty.
local Moving = { breath = 1, cap = 1 }

RunService.Heartbeat:Connect(function(dt)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local moving = wish.Magnitude > 0.1
	if not moving and UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse then
		wantRun = false
	end
	if breath <= 0 then
		winded = true
	elseif breath > Config.CatchBreath then
		winded = false
	end
	local ahead = not Guns.current() or wish:Dot(workspace.CurrentCamera.CFrame.LookVector) > 0.25 -- nobody sprints backwards
	local steep, rise = slope(character, humanoid)
	local hill = Config.Hill
	local climbing = math.max(rise, 0)
	local running = wantRun and not player:GetAttribute("InCar") and moving and ahead and not winded and not Guns.aiming and not player:GetAttribute("HandsUp") and not player:GetAttribute("Hauling") and not player:GetAttribute("Crate") and not player:GetAttribute("Dragging") and (player:GetAttribute("Load") or 0) <= Config.CarryLimit
	if running and crouching then
		crouch(false) -- you can't run like that
		running = not crouching
	end
	if character:GetAttribute("Winded") ~= (winded or nil) then
		character:SetAttribute("Winded", winded or nil)
	end
	stand = stand or humanoid.HipHeight
	local peek = Guns.current() and Guns.peek or 0 -- up from behind cover to shoot (Client.Guns)
	local low = crouching and Config.CrouchDrop or 0
	drop += (low - peek - drop) * (1 - math.exp(-(peek > 0 and 15 or 10) * dt))
	local share = crouching and peek > 0 and math.min(math.round(peek / Config.CrouchDrop * 10) / 10, 1) or nil
	if character:GetAttribute("Peek") ~= share then
		character:SetAttribute("Peek", share)
	end
	humanoid.HipHeight = stand - (math.abs(drop) > 0.004 and drop or 0)
	local gulp = character:GetAttribute("Breath") or 0 -- water, coffee
	if gulp > (swallowed[character] or 0) then
		breath += gulp - (swallowed[character] or 0)
		swallowed[character] = gulp
	end
	local wired = (character:GetAttribute("WiredUntil") or 0) > workspace:GetServerTimeNow() and 0.6 or 1
	local need = math.min(player:GetAttribute("Food") or 100, player:GetAttribute("Water") or 100)
	local cap = need <= 0 and Config.EmptyBreath or need < Config.NeedLow and Config.LowBreath or 1
	Moving.cap += (cap - Moving.cap) * math.min(dt * 2, 1)
	local back = need < Config.NeedLow and 0.5 or 1 -- you don't catch it as fast either
	local bag = player:GetAttribute("Bag") or 0 -- pounds of duffel bag in your left hand (Server.Inventory)
	local lugging = 1 + bag / Config.Duffel.Breath -- running with it takes it out of you
	local lungs = 1 + (player:GetAttribute("Wind") or 0)
	local uphill = math.max(climbing - hill.Tires, 0) * hill.Breath / lungs * wired * lugging -- even at a walk
	local spent = (running and 1 / (Config.StaminaSeconds * lungs) * wired * lugging or 0) + uphill
	breath = math.clamp(breath + (spent > 0 and -spent or back / Config.StaminaRecoverSeconds) * dt, 0, Moving.cap)
	if character:GetAttribute("Sprinting") ~= running then
		character:SetAttribute("Sprinting", running)
	end
	local goal = running and Config.SprintSpeed or crouching and Config.CrouchSpeed or Guns.aiming and Config.AimWalkSpeed or Config.WalkSpeed
	local hurt = humanoid.Health / humanoid.MaxHealth < Config.LimpBelow or (character:GetAttribute("LimpUntil") or 0) > workspace:GetServerTimeNow()
	stumble = math.max(stumble - dt * 1.8, 0)
	if player:GetAttribute("HandsUp") then
		goal = math.min(goal, Stickup.Walk)
	end
	if (player:GetAttribute("Load") or 0) > Config.CarryLimit or player:GetAttribute("Hauling") or player:GetAttribute("Crate") or player:GetAttribute("Dragging") then -- a drum on a hand truck (Server.Haul) is heavier than anything in your pockets
		goal *= Config.LoadedSpeed
	end
	if bag > 0 then
		goal *= math.max(Config.Duffel.Slowest, 1 - bag * Config.Duffel.Slow)
	end
	goal *= (hurt and Config.LimpSpeed or 1) * (1 - stumble * 0.65)
	goal *= climbing > 0 and (winded and climbing > hill.Tires and hill.Winded or 1) / (1 + climbing * hill.Slow) or 1 / (1 + math.max(-rise - 0.3, 0) * hill.Down)
	humanoid.MaxSlopeAngle = steep > 0 and hill.Slip or 89
	if climbed ~= Climb.climbed then
		climbed = Climb.climbed
		breath -= Config.ClimbBreath
	end
	humanoid.JumpPower = steep > hill.NoJump and 0 or (crouching or winded or hurt) and Config.TiredJump or Config.Jump
	local now = humanoid.WalkSpeed
	humanoid.WalkSpeed = now + math.clamp(goal - now, -40 * dt, 26 * dt) -- takes a step or two to get going

	Moving.breath = breath
end)

-- Pain --------------------------------------------------------------------------
local pain = UIKit.make("ColorCorrectionEffect", { Name = "Pain" }, Lighting)
local blur = UIKit.make("BlurEffect", { Name = "PainBlur", Size = 0 }, Lighting)
local function onCharacter(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	local last = humanoid.Health
	crouching, drop, stand = false, 0, nil
	pain.Saturation, pain.TintColor, pain.Brightness = 0, Color3.new(1, 1, 1), 0
	local falling = 0
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false) -- Climb does this; Roblox thinks stacked boxes are a ladder
	humanoid.StateChanged:Connect(function(_, state)
		if state == Enum.HumanoidStateType.Jumping then
			breath -= Config.JumpBreath
		elseif state == Enum.HumanoidStateType.Landed then
			local root = character:FindFirstChild("HumanoidRootPart")
			stumble = math.clamp((falling - 22) / 45, 0, 1)
			if root and stumble > 0.1 then
				humanoid.WalkSpeed *= 1 - stumble * 0.7
			end
			falling = 0
		end
	end)
	humanoid.FreeFalling:Connect(function(falls)
		while falls and humanoid.FloorMaterial == Enum.Material.Air and character.Parent do
			local root = character:FindFirstChild("HumanoidRootPart")
			falling = math.max(falling, root and -root.AssemblyLinearVelocity.Y or 0)
			task.wait()
		end
	end)
	humanoid.HealthChanged:Connect(function(health)
		local weak = 1 - math.clamp(health / humanoid.MaxHealth / 0.5, 0, 1) -- the world goes grey as you bleed
		if health < last - 1 then
			pain.TintColor, pain.Brightness = Color3.fromRGB(255, 120, 110), -0.12
			blur.Size = 14
		end
		last = health
		TweenService:Create(pain, TweenInfo.new(0.9), { TintColor = Color3.new(1, 1, 1), Brightness = -0.05 * weak, Saturation = -0.75 * weak }):Play()
		TweenService:Create(blur, TweenInfo.new(0.7), { Size = 0 }):Play()
	end)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

-- Breath spent on something other than running (a punch, catching one: Client.Fists).
function Moving.spend(amount)
	breath = math.max(breath - amount, 0)
	Moving.breath = breath
end

return Moving
