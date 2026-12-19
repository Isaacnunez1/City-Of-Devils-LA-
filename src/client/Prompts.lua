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
	idle = nil, -- function(prompt) -> true for a machine you have nothing for: the one next to it goes first (Client.Pockets)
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

-- One key, one thing: when more than one prompt on the same key is in reach, the one you're looking
-- at gets it, not just the nearest (a press behind the bench, a door next to a trash can). Somebody
-- you deal with face to face (tag FirstPrompt, Use.first on the server) always wins while you're in
-- reach of them and looking their way. The others go quiet until you turn to them.
-- And nothing speaks up behind your back: walking down a sidewalk full of parked cars isn't a row of
-- "Smash the window" (for those you have to be looking right at it).
local all, quieted = {}, {} -- quieted[prompt] = its real reach
local function track(object)
	if object:IsA("ProximityPrompt") then
		all[object] = true
	end
end
workspace.DescendantAdded:Connect(track)
workspace.DescendantRemoving:Connect(function(object)
	if quieted[object] then
		object.MaxActivationDistance = quieted[object]
	end
	all[object], quieted[object] = nil, nil
end)
for _, object in workspace:GetDescendants() do
	track(object)
end
local function spotOf(prompt)
	local parent = prompt.Parent
	return parent and (parent:IsA("Attachment") and parent.WorldPosition or parent:IsA("BasePart") and parent.Position) or nil
end
local NEARBY, LOOK = 30, 20 -- studs around you that are worth checking; degrees off your aim that count like a whole reach away
local near, nearAt = {}, 0
local held = 0 -- until when one is being held down: nothing changes under your finger
ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
	held = os.clock() + prompt.HoldDuration + 0.5
end)
ProximityPromptService.PromptButtonHoldEnded:Connect(function()
	held = 0
end)
local function restore(prompt)
	local reach = quieted[prompt]
	if reach then
		quieted[prompt] = nil
		prompt.MaxActivationDistance = reach
	end
end
local winner = {} -- [key] = who has it now
local FACING, RIGHT_AT = 0.2, 0.8 -- how squarely you have to look toward a thing (1 = dead on)
local LOW = Vector3.new(1, 0.4, 1) -- something at your feet is hardly "off to the side"
local SEEN = 0.75 -- or it's this close to the middle of the picture
local BEHIND = -0.4 -- (but not if it's at your back: standing between the camera and you isn't being looked at)
local picky = {} -- [prompt] = true: parked cars and trash
-- Nothing works through a wall: the fridge in a store isn't for somebody out in the alley behind it.
local wallRay = RaycastParams.new()
wallRay.RespectCanCollide = true
local function walled(prompt, character, from, at)
	local cars = workspace:FindFirstChild("Cars")
	if cars and prompt:IsDescendantOf(cars) then
		return false
	end
	wallRay.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(from, at - from, wallRay)
	local wall = hit and hit.Instance
	return wall ~= nil and wall.Anchored and wall.Size.Y >= 6 and math.max(wall.Size.X, wall.Size.Z) >= 6 and hit.Distance < (at - from).Magnitude - 1
end
local function sortOut(root, camera)
	local from, eye, look = root.Position, camera.CFrame.Position, camera.CFrame.LookVector
	local flat = look * Vector3.new(1, 0, 1)
	flat = flat.Magnitude > 0.05 and flat.Unit or nil
	local best, score, rivals, quiet = {}, {}, {}, {}
	local humanoid = root.Parent:FindFirstChildOfClass("Humanoid")
	local free = flat and humanoid and not humanoid.Sit and not humanoid.SeatPart and not Players.LocalPlayer:GetAttribute("Sleeping") -- (sitting or lying down you look all over)
	for _, prompt in near do
		local at = prompt.Parent and prompt.Enabled and not prompt.RequiresLineOfSight and spotOf(prompt)
		local reach = quieted[prompt] or prompt.MaxActivationDistance
		local away = at and (at - from).Magnitude or math.huge
		if reach > 0 and away <= reach then
			local key = prompt.KeyboardKeyCode
			local side = (at - from) * Vector3.new(1, 0, 1)
			local seen = flat and ((at - eye) * Vector3.new(1, 0, 1)).Unit:Dot(flat) > SEEN and (side.Magnitude < 1.5 or side.Unit:Dot(flat) > BEHIND) -- the camera is behind you: somebody at your elbow is in plain sight
			local ahead = not flat or side.Magnitude < 1.5 or side.Unit:Dot(flat) > (picky[prompt] and RIGHT_AT or FACING) or seen and not picky[prompt]
			if free and not ahead or walled(prompt, root.Parent, from, at) then
				quiet[prompt] = true
				continue
			end
			local off = math.deg((look * LOW):Angle((at - eye) * LOW))
			local s = away / reach * 0.8 + math.min(off / LOOK, 3)
			if Prompts.idle and Prompts.idle(prompt) then
				s += 4 -- (more than looking away can cost)
			end
			if prompt.Parent.Name == "Grab" and side.Magnitude < 3 then
				s -= 0.7 -- something lying at your feet: you walked up to it (Server.Drops)
			end
			if prompt:HasTag("FirstPrompt") then
				if flat and (side.Magnitude < 1.5 or side.Unit:Dot(flat) > 0.5 or seen) then
					s -= 100
				end
			elseif winner[key] == prompt then
				s -= 0.15 -- (so it doesn't flicker between two)
			end
			rivals[key] = rivals[key] or {}
			table.insert(rivals[key], prompt)
			if not best[key] or s < score[key] then
				best[key], score[key] = prompt, s
			end
		end
	end
	winner = best
	for key, list in rivals do
		for _, prompt in list do
			if prompt ~= best[key] then
				quiet[prompt] = true
			end
		end
	end
	for prompt in quieted do
		if not quiet[prompt] then
			restore(prompt)
		end
	end
	for prompt in quiet do
		if not quieted[prompt] then
			quieted[prompt] = prompt.MaxActivationDistance
			prompt.MaxActivationDistance = 0
		end
	end
end
task.spawn(function()
	while true do
		task.wait(0.12)
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local camera = workspace.CurrentCamera
		if root and camera and os.clock() > held then
			if os.clock() > nearAt then
				nearAt = os.clock() + 0.5
				table.clear(near)
				for prompt in all do
					local at = spotOf(prompt)
					if at and (at - root.Position).Magnitude < NEARBY then
						picky[prompt] = prompt.ActionText:find("^Smash") or prompt.ActionText:find("^Pry") or prompt.Parent.Name == "TrashCan" or nil
						table.insert(near, prompt)
					end
				end
			end
			sortOut(root, camera)
		end
	end
end)

return Prompts
