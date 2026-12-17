--[[
	Guide: shows what to do next. A card at the top of the screen, plus a
	yellow marker that points at the place to go (it slides along the edge of
	the screen when the place is behind you) and a light beam in the world.
	H (or a tap on the card) folds the card away. The server decides the goal.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent.UIKit)

local make, round = UIKit.make, UIKit.round
local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local YELLOW = Color3.fromRGB(255, 200, 60)
local ARRIVE = 9 -- studs: the marker hides when you're this close

local goal = nil
local goalEnds = nil
local folded = false

-- The card --------------------------------------------------------------------
local card = round(make("TextButton", {
	Name = "Objective",
	Size = UDim2.new(0.9, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 8),
	BackgroundColor3 = UIKit.DARK,
	BackgroundTransparency = 0.15,
	AutoButtonColor = false,
	Text = "",
	Visible = false,
}, UIKit.gui), 10)
make("UISizeConstraint", { MaxSize = Vector2.new(400, 400) }, card)
local stroke = make("UIStroke", {
	Color = YELLOW,
	Thickness = 1.5,
	Transparency = 0.4,
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
}, card)
UIKit.pad(card, 10)
make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, card)

local header = UIKit.label("", card, {
	Size = UDim2.new(1, 0, 0, 14),
	LayoutOrder = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = YELLOW,
})
local distanceText = UIKit.label("", header, {
	Size = UDim2.fromScale(1, 1),
	TextXAlignment = Enum.TextXAlignment.Right,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
	TextColor3 = UIKit.WHITE,
})
local title = UIKit.label("", card, {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	LayoutOrder = 2,
	Font = Enum.Font.GothamBlack,
	TextSize = 18,
})
local detail = UIKit.label("", card, {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	LayoutOrder = 3,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(215, 215, 220),
})
local bar = round(make("Frame", {
	Size = UDim2.new(1, 0, 0, 18),
	LayoutOrder = 4,
	BackgroundColor3 = UIKit.PANEL,
	Visible = false,
}, card), 6)
local fill = round(make("Frame", {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = UIKit.GREEN,
}, bar), 6)
local barText = UIKit.label("", bar, {
	Size = UDim2.fromScale(1, 1),
	ZIndex = 2,
	TextXAlignment = Enum.TextXAlignment.Center,
	Font = Enum.Font.GothamBold,
	TextSize = 12,
})

-- The marker --------------------------------------------------------------------
local marker = make("Frame", {
	Name = "ObjectiveMarker",
	Size = UDim2.fromOffset(150, 70),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 0,
}, UIKit.gui)
-- An arrow with a tail: a bare triangle looks the same pointing three ways.
local arrow = make("Frame", {
	Size = UDim2.fromOffset(36, 36),
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.fromScale(0.5, 1),
	BackgroundTransparency = 1,
}, marker)
make("UIStroke", { Thickness = 1, Transparency = 0.2 }, make("Frame", {
	Size = UDim2.fromOffset(7, 16),
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0),
	BackgroundColor3 = YELLOW,
	BorderSizePixel = 0,
}, arrow))
UIKit.label("▼", arrow, {
	Size = UDim2.fromOffset(30, 26),
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.fromScale(0.5, 1),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextSize = 26,
	TextWrapped = false,
	TextColor3 = YELLOW,
	TextStrokeTransparency = 0.2,
})
local markerText = UIKit.label("", marker, {
	Size = UDim2.new(1, 0, 0, 32),
	TextXAlignment = Enum.TextXAlignment.Center,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = YELLOW,
	TextStrokeTransparency = 0.2,
})

local beam = make("Part", {
	Name = "ObjectiveBeam",
	Shape = Enum.PartType.Cylinder,
	Size = Vector3.new(70, 1.4, 1.4),
	Anchored = true,
	CanCollide = false,
	CanQuery = false,
	CanTouch = false,
	CastShadow = false,
	Material = Enum.Material.Neon,
	Color = YELLOW,
	Transparency = 0.65,
}, nil)

-- Words that depend on your controls ------------------------------------------------
local function fillWords(text)
	local input = UserInputService.PreferredInput
	local words
	if input == Enum.PreferredInput.Touch then
		words = { press = "Tap the button", hold = "Hold the button", withdraw = "Hold Withdraw", phone = "Tap Phone" }
	elseif input == Enum.PreferredInput.Gamepad then
		words = { press = "Press X", hold = "Hold X", withdraw = "Hold Y", phone = "Open your phone" }
	else
		words = { press = "Press E", hold = "Hold E", withdraw = "Hold R", phone = "Press P" }
	end
	words.pressLower = words.press:sub(1, 1):lower() .. words.press:sub(2)
	return (text:gsub("{(%a+)}", words))
end

local function render()
	card.Visible = goal ~= nil
	if not goal then
		marker.Visible = false
		beam.Parent = nil
		return
	end
	header.Text = goal.Step and ("OBJECTIVE " .. goal.Step .. " OF " .. goal.Steps) or "OBJECTIVE"
	title.Text = goal.Title
	detail.Text = fillWords(goal.Detail)
	detail.Visible = not folded
	bar.Visible = goal.Goal ~= nil and not folded
	if goal.Goal then
		local ratio = math.clamp(goal.Progress / goal.Goal, 0, 1)
		TweenService:Create(fill, TweenInfo.new(0.4), { Size = UDim2.fromScale(ratio, 1) }):Play()
		barText.Text = "$" .. goal.Progress .. " / $" .. goal.Goal
	end
	if goal.Target and not goal.Radius then
		beam.CFrame = CFrame.new(goal.Target + Vector3.new(0, 35, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		beam.Parent = workspace
	else
		beam.Parent = nil
	end
end

local lastId = nil
Remotes:WaitForChild("Objective").OnClientEvent:Connect(function(newGoal)
	goal = type(newGoal) == "table" and newGoal or nil
	goalEnds = goal and goal.Seconds and os.clock() + goal.Seconds
	if goal and goal.Id ~= lastId then
		lastId = goal.Id
		folded = false
		-- flash, so you notice there's something new
		stroke.Color, stroke.Thickness, stroke.Transparency = UIKit.WHITE, 4, 0
		TweenService:Create(stroke, TweenInfo.new(1.2), { Color = YELLOW, Thickness = 1.5, Transparency = 0.4 }):Play()
	end
	render()
end)

local function toggle()
	folded = not folded
	render()
end
card.Activated:Connect(toggle)

local context = make("InputContext", { Name = "GuideContext" }, script)
local action = make("InputAction", { Name = "FoldObjective", Type = Enum.InputActionType.Bool }, context)
make("InputBinding", { Name = "KeyboardBinding", KeyCode = Enum.KeyCode.H }, action)
make("InputBinding", { Name = "GamepadBinding", KeyCode = Enum.KeyCode.DPadUp }, action)
action.Pressed:Connect(toggle)

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(render)

-- Every frame: move the marker ------------------------------------------------------
RunService.RenderStepped:Connect(function()
	if not goal then
		return
	end
	card.Visible = not UIKit.topCovered(130) -- make room for tall windows on small screens
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	local info = ""
	if goalEnds then
		local left = math.max(0, math.ceil(goalEnds - os.clock()))
		info = ("%d:%02d left   "):format(left // 60, left % 60)
	end
	if not goal.Target or not root or not camera then
		marker.Visible = false
		distanceText.Text = info
		return
	end

	local offset = goal.Target - root.Position
	local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
	if goal.Radius and distance <= goal.Radius then
		marker.Visible = false
		distanceText.Text = "He's close. Check the alleys."
		return
	end
	-- the beam fades out as you walk up, so it never covers you or the place
	beam.Transparency = 1 - 0.35 * math.clamp((distance - ARRIVE) / 25, 0, 1)
	distanceText.Text = info .. (distance <= ARRIVE and "You're here" or math.floor(distance) .. " studs")
	if distance <= ARRIVE then
		marker.Visible = false
		return
	end

	marker.Visible = true
	markerText.Text = goal.Label .. "\n" .. math.floor(distance) .. " studs"
	local size = UIKit.gui.AbsoluteSize
	local point = camera:WorldToScreenPoint(goal.Target + Vector3.new(0, 6, 0))
	-- stay clear of the card, however tall it is right now
	local cardBottom = card.AbsolutePosition.Y + card.AbsoluteSize.Y - UIKit.gui.AbsolutePosition.Y
	local marginX, bottom = 85, size.Y - 100
	local top = math.min(card.Visible and cardBottom + 45 or 80, bottom - 40)
	local onScreen = point.Z > 0 and point.X > marginX and point.X < size.X - marginX
		and point.Y > 0 and point.Y < bottom
	if onScreen then
		marker.Position = UDim2.fromOffset(point.X, math.max(point.Y - 35, top))
		arrow.Rotation = 0
	else
		-- behind you or off to the side: slide along the edge and point that way
		local rel = camera.CFrame:PointToObjectSpace(goal.Target)
		local direction = Vector2.new(rel.X, math.max(-rel.Y, rel.Z * 0.5))
		if point.Z > 0 then
			direction = Vector2.new(rel.X, -rel.Y)
		end
		direction = direction.Magnitude > 0.01 and direction.Unit or Vector2.new(0, 1)
		local center = Vector2.new(size.X / 2, (top + bottom) / 2)
		local half = Vector2.new(size.X / 2 - marginX, (bottom - top) / 2)
		local scale = math.min(half.X / math.max(math.abs(direction.X), 0.001), half.Y / math.max(math.abs(direction.Y), 0.001))
		local spot = center + direction * scale
		marker.Position = UDim2.fromOffset(spot.X, spot.Y)
		arrow.Rotation = math.deg(math.atan2(direction.Y, direction.X)) - 90
	end
end)

return {}
