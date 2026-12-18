--[[
	Hands: putting them up. H (or the button) whenever you like, and only then: nothing
	else ever puts them up for you. If somebody points a gun at you up close, or a cop
	tells you to, it says so in the middle of the screen; you choose to give up, run or
	fight. In a car it says to get out (hands go up on your feet). Somebody at your car door
	(attribute Jacked, Server.Cars): with a gun, get out or floor it; with bare hands, floor it or F to shove them off.
	Also what a taser does to you: your legs stop listening.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Guns = require(script.Parent.Guns)
local UIKit = require(script.Parent.UIKit)
local Stickup = require(ReplicatedStorage.Shared.Stickup)

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Hands")
local RED = Color3.fromRGB(226, 96, 78)

local button = UIKit.button("", UIKit.DARK, UIKit.gui, {
	Name = "HandsUp", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -128), Size = UDim2.fromOffset(300, 52),
	BackgroundTransparency = 0.25, Visible = false, AutoButtonColor = false,
})
local edge = UIKit.make("UIStroke", { Color = RED, Thickness = 1, Transparency = 0.3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
local why = UIKit.label("", button, {
	Size = UDim2.new(1, -16, 0, 16), Position = UDim2.fromOffset(8, 6), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, TextColor3 = UIKit.GREY,
})
local what = UIKit.label("", button, {
	Size = UDim2.new(1, -16, 0, 22), Position = UDim2.fromOffset(8, 23), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 18, FontFace = UIKit.BOLD,
})

local function up()
	return player:GetAttribute("HandsUp") == true
end

local function key(out)
	local kind = UserInputService.PreferredInput
	if out then
		return kind == Enum.PreferredInput.Touch and "" or kind == Enum.PreferredInput.Gamepad and "Y   " or "E   "
	end
	return kind == Enum.PreferredInput.Touch and "" or kind == Enum.PreferredInput.Gamepad and "D-pad down   " or "H   "
end
local function shoveKey()
	local kind = UserInputService.PreferredInput
	return kind == Enum.PreferredInput.Touch and "" or kind == Enum.PreferredInput.Gamepad and "D-pad up   " or "F   "
end
local function jacked() -- somebody's at your door, gun ("Gun") or hands ("Hands")
	return player:GetAttribute("InCar") and player:GetAttribute("Jacked") or nil
end

local function show()
	local held, ordered = player:GetAttribute("HeldUp"), player:GetAttribute("Ordered")
	local gone = player:GetAttribute("Cuffed") or player:GetAttribute("Stunned") or player:GetAttribute("Booked")
	local jack = jacked()
	button.Visible = not gone and (up() or held ~= nil or ordered ~= nil or jack ~= nil)
	-- in a car the speed and the tracker are down there
	button.Position = UDim2.new(0.5, 0, 1, player:GetAttribute("InCar") and -190 or -128)
	if jack and not ordered then
		local who = player:GetAttribute("JackedBy") or "Somebody"
		why.Text = jack == "Gun" and who .. " has a gun on you. Out, or floor it" or who .. " is pulling at your door. Drive, or"
		what.Text = jack == "Gun" and key(true) .. "Get out of the car" or shoveKey() .. "Shove them off"
		what.TextColor3, edge.Transparency = RED, 0.3
	elseif player:GetAttribute("InCar") and not up() then -- hands up starts with getting out
		why.Text = (ordered or held == "Police") and "Police" or "There's a gun on you"
		what.Text = key(true) .. "Get out of the car"
		what.TextColor3, edge.Transparency = RED, 0.3
	elseif up() then
		why.Text = ordered and "They're coming to cuff you" or held and "They can take whatever you've got" or "Your hands are up"
		what.Text = key() .. "Put them down"
		what.TextColor3, edge.Transparency = UIKit.WHITE, 0.8
	else
		why.Text = (ordered or held == "Police") and "Police" or "There's a gun on you"
		what.Text = key() .. "Put your hands up"
		what.TextColor3, edge.Transparency = RED, 0.3
	end
end
for _, name in { "HandsUp", "HeldUp", "Ordered", "Cuffed", "Stunned", "Booked", "InCar", "Jacked", "JackedBy" } do
	player:GetAttributeChangedSignal(name):Connect(show)
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(show)
show()

local function toggle()
	if player:GetAttribute("InCar") then
		return -- E gets you out (Client.Drive); then H
	end
	remote:FireServer(not up())
end
local function shove()
	if jacked() == "Hands" then
		ReplicatedStorage.Remotes.Jack:FireServer()
	end
end
button.Activated:Connect(function()
	if jacked() == "Hands" then
		shove()
	elseif player:GetAttribute("InCar") then
		ReplicatedStorage.Remotes.CarOut:FireServer()
	else
		toggle()
	end
end)
local context = UIKit.make("InputContext", { Name = "HandsKeys", Enabled = true }, ReplicatedStorage)
local action = UIKit.make("InputAction", { Name = "HandsUp", Type = Enum.InputActionType.Bool }, context)
UIKit.make("InputBinding", { KeyCode = Enum.KeyCode.H }, action)
UIKit.make("InputBinding", { KeyCode = Enum.KeyCode.DPadDown }, action)
action.Pressed:Connect(function()
	if not UserInputService:GetFocusedTextBox() then
		toggle()
	end
end)
local shoving = UIKit.make("InputAction", { Name = "Shove", Type = Enum.InputActionType.Bool }, context)
UIKit.make("InputBinding", { KeyCode = Enum.KeyCode.F }, shoving)
UIKit.make("InputBinding", { KeyCode = Enum.KeyCode.DPadUp }, shoving)
shoving.Pressed:Connect(function()
	if not UserInputService:GetFocusedTextBox() then
		shove()
	end
end)

-- Tased: stiff, and over you go, flat on your face.
local tip -- what turns you over
local function shocked()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then
		return
	end
	if player:GetAttribute("Stunned") then
		humanoid.PlatformStand = true
		local look = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
		local hinge = UIKit.make("Attachment", { Name = "TipOver" }, root)
		tip = UIKit.make("AlignOrientation", {
			Name = "TipOver", Mode = Enum.OrientationAlignmentMode.OneAttachment, Attachment0 = hinge, Responsiveness = 9, MaxTorque = 1e7,
			CFrame = CFrame.lookAlong(Vector3.zero, look) * CFrame.Angles(math.rad(-88), 0, math.rad(6)),
		}, root)
		local thrown = character:GetAttribute("Thrown") -- hit by a car (Server.Cars): off your feet
		root:ApplyImpulse((typeof(thrown) == "Vector3" and thrown or look * 6 + Vector3.yAxis * 3) * root.AssemblyMass)
	elseif humanoid.PlatformStand then
		if tip then
			tip.Attachment0:Destroy()
			tip:Destroy()
			tip = nil
		end
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end
player:GetAttributeChangedSignal("Stunned"):Connect(shocked)

local daze = UIKit.make("BlurEffect", { Name = "Shock", Size = 0 }, game:GetService("Lighting"))
RunService.RenderStepped:Connect(function(dt)
	local on = player:GetAttribute("Stunned") == true
	daze.Size += ((on and 10 or 0) - daze.Size) * math.min(dt * 7, 1)
	daze.Enabled = daze.Size > 0.2
	if on then
		local t = os.clock() * 46
		workspace.CurrentCamera.CFrame *= CFrame.Angles(math.noise(t, 1) * 0.016, math.noise(t, 2) * 0.016, math.noise(t, 3) * 0.022)
	end
end)

-- You can't use things while you're aiming, except go through the pockets of whoever you're aiming at.
task.spawn(function()
	local was = false
	while true do
		task.wait(0.15)
		if Guns.aiming then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local near = false
			for _, prompt in root and CollectionService:GetTagged("RobPrompt") or {} do
				near = near or prompt.Parent and prompt.Parent:IsA("BasePart") and not prompt.Parent:IsDescendantOf(player.Character) and (prompt.Parent.Position - root.Position).Magnitude < Stickup.HandReach + 2
			end
			if near ~= was then
				was = near
				ProximityPromptService.Enabled = near
			end
		else
			was = false
		end
	end
end)

return {}
