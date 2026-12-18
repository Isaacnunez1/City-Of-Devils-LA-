--[[
	Dialog: somebody talking to you, and what you can say back. Press the number,
	tap it, or pick it with a controller.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local pick = remotes:WaitForChild("DialogPick")

local frame = UIKit.round(make("Frame", {
	Name = "Dialog", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(430, 160),
	AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = UIKit.DARK, BackgroundTransparency = 0.18, Visible = false,
}, UIKit.gui), 5)
UIKit.edge(frame)
UIKit.pad(frame, 12)
make("UIListLayout", { Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, frame)
UIKit.screen(frame)

local who = UIKit.label("", frame, { Size = UDim2.new(1, 0, 0, 16), TextColor3 = UIKit.GREY, TextSize = 14, LayoutOrder = 1 })
local line = UIKit.label("", frame, {
	Size = UDim2.new(1, 0, 0, 26), AutomaticSize = Enum.AutomaticSize.Y, TextSize = 18, FontFace = UIKit.MEDIUM, LayoutOrder = 2,
})
make("Frame", { Size = UDim2.new(1, 0, 0, 4), BackgroundTransparency = 1, LayoutOrder = 3 }, frame)

local context = make("InputContext", { Name = "Dialog", Enabled = false, Priority = 2100, Sink = true }, ReplicatedStorage)
local KEYS = { -- up to eight things to say (a ninth would be left off)
	Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four,
	Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight,
}
local current, choices, buttons = nil, {}, {}

local function shut()
	current = nil
	context.Enabled = false
	frame.Visible = false
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(frame) then
		GuiService.SelectedObject = nil
	end
end

local function say(index)
	local choice = choices[index]
	if current and choice then
		pick:FireServer(current, choice[1])
		shut()
	end
end

for index, key in KEYS do
	local button = UIKit.button("", UIKit.PANEL, frame, {
		Size = UDim2.new(1, 0, 0, 32), LayoutOrder = 3 + index, TextXAlignment = Enum.TextXAlignment.Left, TextSize = 15,
		FontFace = UIKit.MEDIUM, BackgroundTransparency = 0.2, Visible = false,
	})
	make("UIPadding", { PaddingLeft = UDim.new(0, 10) }, button)
	button.Activated:Connect(function()
		say(index)
	end)
	local action = make("InputAction", { Name = "Say" .. index, Type = Enum.InputActionType.Bool }, context)
	make("InputBinding", { KeyCode = key }, action)
	action.Pressed:Connect(function()
		say(index)
	end)
	buttons[index] = button
end

frame:GetPropertyChangedSignal("Visible"):Connect(function()
	Players.LocalPlayer:SetAttribute("Talking", frame.Visible or nil) -- takes the item bar's place (Hotbar), so you can see their face
	if not frame.Visible and current then -- opened something else instead
		pick:FireServer(current, "leave")
		shut()
	end
end)

remotes:WaitForChild("Dialog").OnClientEvent:Connect(function(id, name, text, options)
	if not id then
		shut()
		return
	end
	current, choices = id, options
	who.Text, line.Text = name, text
	local keyboard = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	for index, button in buttons do
		local choice = options[index]
		button.Visible = choice ~= nil
		if choice then
			button.Text = (keyboard and index .. "   " or "") .. choice[2]
		end
	end
	context.Enabled = true
	frame.Visible = true
	if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		GuiService.SelectedObject = buttons[1]
	end
end)

Players.LocalPlayer.CharacterAdded:Connect(shut)

return {}
