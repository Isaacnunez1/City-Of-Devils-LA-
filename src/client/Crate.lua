--[[
	Crate: what you can do with the crate in your arms (Server.Crates). X puts it down, R sets a machine up
	where you're standing. The two buttons show for a few seconds when you pick one up; on a phone they stay.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Items = require(ReplicatedStorage:WaitForChild("Shared").Items)
local UIKit = require(script.Parent.UIKit)
local Placement = require(script.Parent.Placement)

local player = Players.LocalPlayer
local Drop = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Drop")

local bar = UIKit.make("Frame", {
	Name = "CrateBar", Size = UDim2.fromOffset(320, 34), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -112), BackgroundTransparency = 1, Visible = false,
}, UIKit.gui)
UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, bar)
UIKit.onSmall(function(small)
	bar.AnchorPoint, bar.Position = Vector2.new(0.5, small and 0 or 1), small and UDim2.new(0.62, 0, 0, 6) or UDim2.new(0.5, 0, 1, -112)
end)

local context = UIKit.make("InputContext", { Name = "CrateKeys", Enabled = false, Priority = 500, Sink = true }, ReplicatedStorage)
local function control(order, words, key, pad, fn)
	local button = UIKit.button(words, UIKit.DARK, bar, { Size = UDim2.fromOffset(132, 34), LayoutOrder = order, BackgroundTransparency = 0.3, TextSize = 15 })
	local action = UIKit.make("InputAction", { Name = words }, context)
	UIKit.make("InputBinding", { KeyCode = key }, action)
	UIKit.make("InputBinding", { KeyCode = pad }, action)
	action.Pressed:Connect(function()
		if not player:GetAttribute("Placing") then
			fn()
		end
	end)
	button.Activated:Connect(fn)
	return button
end
local setUp = control(1, "Set it up", Enum.KeyCode.R, Enum.KeyCode.ButtonY, function()
	local kind = player:GetAttribute("Crate")
	if kind and Items[kind] and Items[kind].Kind == "Machine" then
		Placement.start(kind)
	end
end)
local down = control(2, "Put it down", Enum.KeyCode.X, Enum.KeyCode.ButtonB, function()
	Drop:FireServer("Box", 1)
end)

local shown = 0
local function show()
	local kind = player:GetAttribute("Crate")
	local placing = player:GetAttribute("Placing")
	context.Enabled = kind ~= nil and not placing and not player:GetAttribute("OnScreen")
	bar.Visible = context.Enabled and (UIKit.touch() or os.clock() - shown < 8)
	local keys = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	setUp.Visible = kind ~= nil and Items[kind] ~= nil and Items[kind].Kind == "Machine"
	setUp.Text, down.Text = "Set it up" .. (keys and "  R" or ""), "Put it down" .. (keys and "  X" or "")
end
player:GetAttributeChangedSignal("Crate"):Connect(function()
	shown = os.clock()
	show()
	task.delay(8.1, show)
end)
player:GetAttributeChangedSignal("Placing"):Connect(show)
player:GetAttributeChangedSignal("OnScreen"):Connect(show)
show()

return {}
