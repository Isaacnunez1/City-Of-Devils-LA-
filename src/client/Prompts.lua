--[[
	Prompts: our own small "E  Pick up box" label for everything you can use.
	Works with keyboard, controller and touch (tap it, or hold it).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent.UIKit)
local make = UIKit.make

local WIDTH, HEIGHT = 250, 40
local PAD = {
	[Enum.KeyCode.ButtonX] = "X", [Enum.KeyCode.ButtonY] = "Y",
	[Enum.KeyCode.ButtonA] = "A", [Enum.KeyCode.ButtonB] = "B",
}

local holder = make("ScreenGui", { Name = "Prompts", ResetOnSpawn = false }, Players.LocalPlayer:WaitForChild("PlayerGui"))

local function keyName(prompt, inputType)
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "•"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return PAD[prompt.GamepadKeyCode] or "X"
	end
	local text = UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
	return text ~= "" and text or prompt.KeyboardKeyCode.Name
end

ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
	if prompt.Style == Enum.ProximityPromptStyle.Default then
		return
	end
	local gui = make("BillboardGui", {
		Adornee = prompt.Parent,
		AlwaysOnTop = true,
		Active = true,
		LightInfluence = 0,
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		SizeOffset = Vector2.new(prompt.UIOffset.X / WIDTH, prompt.UIOffset.Y / HEIGHT),
	}, holder)
	local panel = UIKit.round(make("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		AutoButtonColor = false,
		BackgroundColor3 = UIKit.DARK,
		BackgroundTransparency = 0.3,
		Text = "",
	}, gui), 4)
	make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 12) }, panel)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, panel)
	local key = UIKit.round(UIKit.label(keyName(prompt, inputType), panel, {
		Size = UDim2.fromOffset(28, 28),
		BackgroundTransparency = 0,
		BackgroundColor3 = UIKit.WHITE,
		TextColor3 = UIKit.DARK,
		Font = Enum.Font.BuilderSansBold,
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Center,
		ClipsDescendants = true,
	}), 3)
	-- fills up while you hold the key
	local fill = make("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = UIKit.RED,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
	}, key)
	local words = make("Frame", {
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		LayoutOrder = 1,
	}, panel)
	local hasObject = prompt.ObjectText ~= ""
	local action = UIKit.label("", words, {
		Size = UDim2.new(0, 0, 0, 18),
		Position = UDim2.fromOffset(0, hasObject and 4 or 11),
		AutomaticSize = Enum.AutomaticSize.X,
		TextWrapped = false,
		Font = Enum.Font.BuilderSansBold,
		TextSize = 16,
	})
	local object = UIKit.label("", words, {
		Size = UDim2.new(0, 0, 0, 14),
		Position = UDim2.fromOffset(0, 21),
		AutomaticSize = Enum.AutomaticSize.X,
		TextWrapped = false,
		TextColor3 = UIKit.GREY,
		TextSize = 13,
	})
	local function write()
		action.Text, object.Text = prompt.ActionText, prompt.ObjectText
	end
	write()

	local tween
	local function grow(size, seconds)
		if tween then
			tween:Cancel()
		end
		tween = TweenService:Create(fill, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, size) })
		tween:Play()
	end
	local connections = {
		prompt.Changed:Connect(write),
		prompt.PromptButtonHoldBegan:Connect(function()
			grow(1, prompt.HoldDuration)
		end),
		prompt.PromptButtonHoldEnded:Connect(function()
			grow(0, 0.12)
		end),
		panel.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldBegin()
			end
		end),
		panel.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldEnd()
			end
		end),
	}
	prompt.PromptHidden:Once(function()
		for _, connection in connections do
			connection:Disconnect()
		end
		gui:Destroy()
	end)
end)

-- Some choices are only for one person (your own corner, your own customer).
local function private(prompt)
	local me = Players.LocalPlayer.UserId
	local only, never = prompt:GetAttribute("OnlyFor"), prompt:GetAttribute("NotFor")
	if only and only ~= me or never and never == me then
		prompt.Enabled = false
	end
end
CollectionService:GetInstanceAddedSignal("Private"):Connect(private)
for _, prompt in CollectionService:GetTagged("Private") do
	private(prompt)
end

return {}
