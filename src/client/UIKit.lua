--[[
	UIKit: small helpers so every screen looks the same.
]]

local Players = game:GetService("Players")

local UIKit = {}

UIKit.WHITE = Color3.fromRGB(232, 228, 220)
UIKit.DARK = Color3.fromRGB(13, 13, 14)
UIKit.PANEL = Color3.fromRGB(33, 32, 32)
UIKit.GREY = Color3.fromRGB(168, 163, 154)
UIKit.RED = Color3.fromRGB(150, 46, 38)
UIKit.BLUE = Color3.fromRGB(62, 76, 92)
UIKit.GREEN = Color3.fromRGB(66, 92, 62)

function UIKit.make(className, props, parent)
	local object = Instance.new(className)
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

function UIKit.round(object, radius)
	UIKit.make("UICorner", { CornerRadius = UDim.new(0, radius or 4) }, object)
	return object
end

-- A thin light outline, so dark panels stand out from the city.
function UIKit.edge(object)
	UIKit.make("UIStroke", {
		Color = UIKit.WHITE,
		Transparency = 0.9,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, object)
	return object
end

function UIKit.pad(object, pixels)
	UIKit.make("UIPadding", {
		PaddingTop = UDim.new(0, pixels),
		PaddingBottom = UDim.new(0, pixels),
		PaddingLeft = UDim.new(0, pixels),
		PaddingRight = UDim.new(0, pixels),
	}, object)
	return object
end

function UIKit.button(text, color, parent, props)
	local button = UIKit.make("TextButton", {
		Size = UDim2.fromOffset(120, 36),
		BackgroundColor3 = color or UIKit.PANEL,
		TextColor3 = UIKit.WHITE,
		Font = Enum.Font.BuilderSansBold,
		TextSize = 14,
		Text = text,
		AutoButtonColor = true,
	}, parent)
	for key, value in props or {} do
		button[key] = value
	end
	return UIKit.round(button)
end

function UIKit.label(text, parent, props)
	local label = UIKit.make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		TextColor3 = UIKit.WHITE,
		Font = Enum.Font.BuilderSans,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Text = text,
	}, parent)
	for key, value in props or {} do
		label[key] = value
	end
	return label
end

-- The one ScreenGui every screen lives in (stays across respawns).
local gui = UIKit.make("ScreenGui", {
	Name = "CityHUD",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, Players.LocalPlayer:WaitForChild("PlayerGui"))
UIKit.gui = gui

-- Bottom-right row of buttons (Phone, Feedback, Admin...).
UIKit.bar = UIKit.make("Frame", {
	Size = UDim2.fromOffset(500, 40),
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -16),
	BackgroundTransparency = 1,
}, gui)
UIKit.make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Right,
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, UIKit.bar)

function UIKit.barButton(text, order)
	local button = UIKit.button(text, UIKit.DARK, UIKit.bar, {
		Size = UDim2.fromOffset(86, 30),
		TextSize = 15,
		LayoutOrder = order,
		BackgroundTransparency = 0.45,
	})
	return button
end

-- Only one of these screens is open at a time: opening one closes the others.
local screens = {}
function UIKit.screen(frame)
	table.insert(screens, frame)
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if frame.Visible then
			for _, other in screens do
				if other ~= frame then
					other.Visible = false
				end
			end
		end
	end)
	return frame
end

-- A centered window with a title and a close button. Returns frame, body, close button, title label.
function UIKit.window(title, width, height)
	local frame = UIKit.round(UIKit.make("Frame", {
		Size = UDim2.fromOffset(width, height),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = UIKit.DARK,
		Visible = false,
	}, gui), 5)
	UIKit.screen(frame)
	UIKit.edge(frame)
	local titleLabel = UIKit.label(title, frame, {
		Size = UDim2.new(1, -60, 0, 40),
		Position = UDim2.fromOffset(14, 0),
		Font = Enum.Font.BuilderSansBold,
		TextSize = 18,
	})
	local close = UIKit.button("X", UIKit.PANEL, frame, {
		Size = UDim2.fromOffset(32, 32),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 4),
	})
	close.Activated:Connect(function()
		frame.Visible = false
	end)
	local body = UIKit.make("Frame", {
		Size = UDim2.new(1, -24, 1, -52),
		Position = UDim2.fromOffset(12, 42),
		BackgroundTransparency = 1,
	}, frame)
	return frame, body, close, titleLabel
end

-- A scrolling list that grows with its content.
function UIKit.list(parent, props)
	local scroll = UIKit.make("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, parent)
	for key, value in props or {} do
		scroll[key] = value
	end
	UIKit.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	return scroll
end

function UIKit.clear(container)
	for _, child in container:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

function UIKit.money(n)
	local text, done = tostring(math.floor(n)), 0
	repeat
		text, done = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
	until done == 0
	return "$" .. text
end

return UIKit
