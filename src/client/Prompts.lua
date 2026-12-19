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

local Prompts = {
	hint = nil, -- function(prompt) -> one plain line to show under it, or nil (Client.Primer)
}

local WIDTH, HEIGHT = 340, 42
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
	local touch = inputType == Enum.ProximityPromptInputType.Touch
	local gui = make("BillboardGui", {
		Adornee = prompt.Parent,
		AlwaysOnTop = true,
		Active = touch, -- with a mouse it must never swallow a shot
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
		Interactable = touch,
		BackgroundColor3 = UIKit.DARK,
		BackgroundTransparency = 0.14,
		Text = "",
	}, gui), 7)
	UIKit.edge(panel)
	make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 13) }, panel)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 10),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, panel)
	-- A hold shows a ring that fills up; a tap shows the key.
	local key, half = nil, {}
	local function build()
		if key then
			key:Destroy()
		end
		table.clear(half)
		local hold = prompt.HoldDuration > 0.2
		key = make("Frame", { Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1 }, panel)
		if hold then
			local back = UIKit.round(make("Frame", { Size = UDim2.new(1, -6, 1, -6), Position = UDim2.fromOffset(3, 3), BackgroundTransparency = 1 }, key), 13)
			make("UIStroke", { Color = UIKit.WHITE, Thickness = 3, Transparency = 0.72 }, back)
			for side = 0, 1 do -- two halves, each uncovered as it turns
				local clip = make("Frame", { Size = UDim2.new(0.5, 3, 1, 6), Position = side == 0 and UDim2.new(0.5, 0, 0, -3) or UDim2.new(0, -3, 0, -3), BackgroundTransparency = 1, ClipsDescendants = true }, key)
				local ring = UIKit.round(make("Frame", { Size = UDim2.fromOffset(20, 20), Position = side == 0 and UDim2.fromOffset(-10, 6) or UDim2.fromOffset(6, 6), BackgroundTransparency = 1 }, clip), 13)
				local stroke = make("UIStroke", { Color = UIKit.HOT, Thickness = 3 }, ring)
				half[side + 1] = make("UIGradient", {
					Rotation = side * 180, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.499, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0) }),
				}, stroke)
			end
		else
			local cap = UIKit.round(UIKit.label(keyName(prompt, inputType), key, {
				Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = UIKit.WHITE, TextColor3 = UIKit.DARK, FontFace = UIKit.BOLD, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Center,
			}), 5)
			cap.Name = "Key"
		end
	end
	-- 0 to 1: how much of the ring is red
	local function turn(share)
		if half[1] then
			half[1].Rotation = 180 + math.clamp(share * 2, 0, 1) * 180
			half[2].Rotation = 0 + math.clamp(share * 2 - 1, 0, 1) * 180
		end
	end
	build()
	turn(0)
	local words = make("Frame", {
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		LayoutOrder = 1,
	}, panel)
	local action = UIKit.label("", words, {
		Size = UDim2.new(0, 0, 0, 18),
		AutomaticSize = Enum.AutomaticSize.X,
		TextWrapped = false,
		FontFace = UIKit.MEDIUM,
		TextSize = 17,
	})
	local object = UIKit.label("", words, {
		Size = UDim2.new(0, 0, 0, 14),
		Position = UDim2.fromOffset(0, 21),
		AutomaticSize = Enum.AutomaticSize.X,
		TextWrapped = false,
		TextColor3 = UIKit.GREY,
		TextSize = 14,
	})
	local was = prompt.HoldDuration > 0.2
	local function write()
		local hold = prompt.HoldDuration > 0.2
		if hold ~= was then
			was = hold
			build()
			turn(0)
		end
		local name = keyName(prompt, inputType)
		action.Text = hold and (name ~= "•" and "[" .. name .. "] " or "") .. "Hold – " .. prompt.ActionText or prompt.ActionText
		object.Text = prompt.ObjectText
		action.Position = UDim2.fromOffset(0, prompt.ObjectText ~= "" and 3 or 11)
	end
	write()
	local hint = Prompts.hint and Prompts.hint(prompt)
	if hint then -- something you've never used: one line under the label, dim and small
		local below = make("BillboardGui", {
			Adornee = prompt.Parent, AlwaysOnTop = true, LightInfluence = 0,
			Size = UDim2.fromOffset(WIDTH, 26),
			SizeOffset = Vector2.new(prompt.UIOffset.X / WIDTH, prompt.UIOffset.Y / 26 - (HEIGHT / 2 + 17) / 26),
		}, holder)
		prompt.PromptHidden:Once(function()
			below:Destroy()
		end)
		prompt.Triggered:Once(function() -- used now: the line goes
			below:Destroy()
		end)
		local line = UIKit.round(UIKit.label(hint, below, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0, 0, 1, 0), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false,
			BackgroundTransparency = 0.35, BackgroundColor3 = UIKit.DARK, TextColor3 = UIKit.GREY, TextSize = 14,
		}), 6)
		make("UIPadding", { PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9) }, line)
	end

	local amount = make("NumberValue", {}, gui)
	amount.Changed:Connect(turn)
	local tween
	local function grow(size, seconds)
		if tween then
			tween:Cancel()
		end
		tween = TweenService:Create(amount, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Value = size })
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

-- Somebody you deal with face to face (tag FirstPrompt, Use.first on the server) wins their key:
-- while you're in reach of them and looking their way, prompts on the same key around you (a parked
-- car's window, a door, the shoes on the wire) go quiet, or the nearest one would take the key off
-- them. Turn to the car and it's the car again.
local all, quieted = {}, {} -- quieted[prompt] = its real reach
local function track(object)
	if object:IsA("ProximityPrompt") then
		all[object] = true
	end
end
workspace.DescendantAdded:Connect(track)
workspace.DescendantRemoving:Connect(function(object)
	all[object], quieted[object] = nil, nil
end)
for _, object in workspace:GetDescendants() do
	track(object)
end
local function spotOf(prompt)
	local parent = prompt.Parent
	return parent and (parent:IsA("Attachment") and parent.WorldPosition or parent:IsA("BasePart") and parent.Position) or nil
end
task.spawn(function()
	while true do
		task.wait(0.2)
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local keys = {}
		local camera = workspace.CurrentCamera
		local look = camera and camera.CFrame.LookVector * Vector3.new(1, 0, 1)
		if root and look and look.Magnitude > 0.05 then
			look = look.Unit
			for _, first in CollectionService:GetTagged("FirstPrompt") do
				local at = first.Enabled and spotOf(first)
				local toward = at and (at - root.Position) * Vector3.new(1, 0, 1)
				if at and (at - root.Position).Magnitude <= first.MaxActivationDistance + 1 and (toward.Magnitude < 1.5 or toward.Unit:Dot(look) > 0.5) then
					keys[first.KeyboardKeyCode] = true
				end
			end
		end
		for prompt, reach in quieted do
			if not keys[prompt.KeyboardKeyCode] then
				quieted[prompt] = nil
				prompt.MaxActivationDistance = reach
			end
		end
		if root and next(keys) then
			for prompt in all do
				if keys[prompt.KeyboardKeyCode] and not quieted[prompt] and prompt.MaxActivationDistance > 0 and not prompt:HasTag("FirstPrompt") then
					local at = spotOf(prompt)
					if at and (at - root.Position).Magnitude < 16 then
						quieted[prompt] = prompt.MaxActivationDistance
						prompt.MaxActivationDistance = 0
					end
				end
			end
		end
	end
end)

return Prompts
