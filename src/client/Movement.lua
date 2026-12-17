--[[
	Movement: you walk like a person. Hold Shift to run, until you're out of
	breath. C crouches (or hold Ctrl): smaller, slower, quieter, steadier. The
	camera stays close behind you. Getting hit hurts to look at.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Audio = require(script.Parent.Audio)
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
	button.Visible = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	duck.Visible = button.Visible
end
settle()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(settle)

-- A thin line that only shows while you're short of breath.
local line = UIKit.make("Frame", {
	Name = "Breath", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -74), Size = UDim2.fromOffset(120, 2),
	BackgroundColor3 = UIKit.WHITE, BackgroundTransparency = 1, BorderSizePixel = 0,
}, UIKit.gui)

RunService.Heartbeat:Connect(function(dt)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local moving = humanoid.MoveDirection.Magnitude > 0.1
	if not moving and UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse then
		wantRun = false
	end
	if breath <= 0 then
		winded = true
	elseif breath > 0.25 then
		winded = false
	end
	local running = wantRun and moving and not winded and not Guns.aiming
	if running and crouching then
		crouch(false) -- you can't run like that
		running = not crouching
	end
	if character:GetAttribute("Winded") ~= (winded or nil) then
		character:SetAttribute("Winded", winded or nil)
	end
	stand = stand or humanoid.HipHeight
	drop += ((crouching and Config.CrouchDrop or 0) - drop) * (1 - math.exp(-10 * dt))
	humanoid.HipHeight = stand - (drop > 0.004 and drop or 0)
	local gulp = character:GetAttribute("Breath") or 0 -- water, coffee
	if gulp > (swallowed[character] or 0) then
		breath += gulp - (swallowed[character] or 0)
		swallowed[character] = gulp
	end
	local wired = (character:GetAttribute("WiredUntil") or 0) > workspace:GetServerTimeNow() and 0.6 or 1
	breath = math.clamp(breath + (running and -dt / Config.StaminaSeconds * wired or dt / Config.StaminaRecoverSeconds), 0, 1)
	if character:GetAttribute("Sprinting") ~= running then
		character:SetAttribute("Sprinting", running)
	end
	local goal = running and Config.SprintSpeed or crouching and Config.CrouchSpeed or Guns.aiming and Config.AimWalkSpeed or Config.WalkSpeed
	local now = humanoid.WalkSpeed
	humanoid.WalkSpeed = now + math.clamp(goal - now, -40 * dt, 26 * dt) -- takes a step or two to get going
	line.Size = UDim2.fromOffset(120 * breath, 2)
	local shown = breath < 0.5 and 0.35 or 1
	line.BackgroundTransparency += (shown - line.BackgroundTransparency) * math.min(dt * 6, 1)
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

return {}
