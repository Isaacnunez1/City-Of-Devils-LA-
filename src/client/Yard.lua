--[[
	Yard: the jail yard's one button (Server.Yard). With the basketball in your hands, click
	(right trigger, or the button on a phone) to shoot; in a handball rally, the same to hit it
	back. Nothing else shows: the ball, the hoop and the chalk on the wall say the rest.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent.UIKit)

local me = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Yard")

local Yard = {}

local function doing()
	local c = me.Character
	if not c then
		return nil
	end
	return c:GetAttribute("Ball") and "shoot" or c:GetAttribute("Rally") and "hit" or nil
end

-- above the fists (they'd punch instead), and it keeps the click to itself
local context = UIKit.make("InputContext", { Name = "YardKeys", Enabled = false, Priority = 1500, Sink = true }, ReplicatedStorage)
local action = UIKit.make("InputAction", { Name = "Throw", Type = Enum.InputActionType.Bool }, context)
for _, key in { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 } do
	UIKit.make("InputBinding", { KeyCode = key }, action)
end
action.Pressed:Connect(function()
	local what = doing()
	if what then
		remote:FireServer(what)
	end
end)

local touch = UIKit.button("Shoot", UIKit.DARK, UIKit.gui, {
	Name = "YardTouch", Size = UDim2.fromOffset(72, 72), AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -110, 1, -120), BackgroundTransparency = 0.5, Visible = false,
})
UIKit.round(touch, 36)
UIKit.make("InputBinding", { UIButton = touch }, action)

-- A chow tray in your hands (Server.Chow): F throws it. Not a click, or everybody would lose their lunch.
local trayKeys = UIKit.make("InputContext", { Name = "TrayKeys", Enabled = false, Priority = 1500, Sink = true }, ReplicatedStorage)
local throw = UIKit.make("InputAction", { Name = "ThrowTray", Type = Enum.InputActionType.Bool }, trayKeys)
for _, key in { Enum.KeyCode.F, Enum.KeyCode.ButtonR2 } do
	UIKit.make("InputBinding", { KeyCode = key }, throw)
end
local trayTouch = UIKit.button("Throw", UIKit.DARK, UIKit.gui, {
	Name = "TrayTouch", Size = UDim2.fromOffset(72, 72), AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -110, 1, -120), BackgroundTransparency = 0.5, Visible = false,
})
UIKit.round(trayTouch, 36)
UIKit.make("InputBinding", { UIButton = trayTouch }, throw)
throw.Pressed:Connect(function()
	remote:FireServer("tray")
end)

RunService.Heartbeat:Connect(function()
	local carrying = me.Character ~= nil and me.Character:GetAttribute("Tray") == true
	trayKeys.Enabled = carrying
	trayTouch.Visible = carrying and UserInputService.PreferredInput == Enum.PreferredInput.Touch
	local what = doing()
	context.Enabled = what ~= nil
	touch.Visible = what ~= nil and UserInputService.PreferredInput == Enum.PreferredInput.Touch
	if what then
		touch.Text = what == "shoot" and "Shoot" or "Hit"
	end
end)

return Yard
