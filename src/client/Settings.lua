--[[
	Settings: how the game looks and feels on your device. Other modules read
	Settings.get("Shake") and listen to Settings.changed. The server only
	remembers your choices for next time.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Settings")

local Settings = {}
local event = Instance.new("BindableEvent")
Settings.changed = event.Event

local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
local values = { Graphics = touch and 1 or 2, Shake = 0.8, Bob = 0.7, Fov = 78, Volume = 0.8, Shoulder = 0 } -- Shoulder 1 = aim over the shoulder (Client.Guns)

-- What each graphics level pays for.
--   Particles = share of them    Marks = bullet holes kept    Shells = brass on the floor
--   Chips = pieces that fly off  Shadows = gunfire throws shadows
--   Echo = real acoustics        People = how far away bodies get the full treatment
--   Rain = how far around you it rains (squares)   Sway = how far away trees move
local LEVELS = {
	{ Particles = 0.45, Marks = 24, Shells = 10, Chips = 0, Shadows = false, Echo = false, People = 80, Rain = 3, Sway = 0 },
	{ Particles = 0.8, Marks = 70, Shells = 24, Chips = 2, Shadows = true, Echo = true, People = 140, Rain = 5, Sway = 130 },
	{ Particles = 1.15, Marks = 160, Shells = 48, Chips = 4, Shadows = true, Echo = true, People = 200, Rain = 6, Sway = 260 },
}

function Settings.get(name)
	return values[name]
end

function Settings.level()
	return LEVELS[math.clamp(math.round(values.Graphics), 1, 3)]
end

local function apply(name)
	if name == "Graphics" then
		pcall(function()
			SoundService.AcousticSimulationEnabled = Settings.level().Echo
		end)
	end
	event:Fire(name, values[name])
end

local frame, body = UIKit.window("Settings", 380, 376, 280)
local rows = UIKit.list(body)
local redraw = {}

local function row(order, text)
	local line = make("Frame", { Size = UDim2.new(1, -8, 0, 46), BackgroundTransparency = 1, LayoutOrder = order }, rows)
	UIKit.label(text, line, { Size = UDim2.new(0.42, 0, 1, 0), TextSize = 15, FontFace = UIKit.MEDIUM })
	return line
end

local function set(name, value, send)
	values[name] = value
	if redraw[name] then
		redraw[name]()
	end
	apply(name)
	if send then
		remote:FireServer(name, value)
	end
end

-- Low / Medium / High
local line = row(1, "Graphics")
local picks = {}
for i, text in { "Low", "Medium", "High" } do
	picks[i] = UIKit.button(text, UIKit.PANEL, line, {
		Size = UDim2.new(0.18, 0, 0, 30), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.42 + (i - 1) * 0.195, 0, 0.5, 0), TextSize = 13,
	})
	picks[i].Activated:Connect(function()
		set("Graphics", i, true)
	end)
end
redraw.Graphics = function()
	for i, button in picks do
		button.BackgroundColor3 = i == values.Graphics and UIKit.BLUE or UIKit.PANEL
	end
end

local function slider(order, text, name, low, high, show)
	local holder = row(order, text)
	local bar = UIKit.round(make("TextButton", {
		Text = "", AutoButtonColor = false, Size = UDim2.new(0.42, 0, 0, 22), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0.42, 0.5), BackgroundColor3 = UIKit.PANEL,
	}, holder))
	local fill = UIKit.round(make("Frame", { Size = UDim2.fromScale(0.5, 1), BackgroundColor3 = UIKit.BLUE, BorderSizePixel = 0 }, bar))
	local number = UIKit.label("", holder, { Size = UDim2.new(0.14, 0, 1, 0), Position = UDim2.fromScale(0.86, 0), TextColor3 = UIKit.GREY, TextXAlignment = Enum.TextXAlignment.Right })
	redraw[name] = function()
		local share = (values[name] - low) / (high - low)
		fill.Size = UDim2.fromScale(math.max(share, 0.02), 1)
		number.Text = show(values[name])
	end
	local dragging = false
	local function to(x)
		local share = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		set(name, math.round((low + (high - low) * share) * 100) / 100)
	end
	bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			to(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			to(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			remote:FireServer(name, values[name])
		end
	end)
end
local function percent(x)
	return math.round(x * 100) .. "%"
end
slider(2, "Camera shake", "Shake", 0, 1, percent)
slider(3, "Head movement", "Bob", 0, 1, percent)
slider(4, "Field of view", "Fov", 65, 95, function(x)
	return math.round(x) .. ""
end)
slider(5, "Gun and effects volume", "Volume", 0, 1, percent)

-- Aiming through the sights or over the shoulder (the mouse wheel changes it too, Client.Guns)
local viewLine = row(6, "Aim view")
local views = {}
for i, text in { "Sights", "Shoulder" } do
	views[i] = UIKit.button(text, UIKit.PANEL, viewLine, {
		Size = UDim2.new(0.28, 0, 0, 30), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.42 + (i - 1) * 0.29, 0, 0.5, 0), TextSize = 13,
	})
	views[i].Activated:Connect(function()
		set("Shoulder", i - 1, true)
	end)
end
redraw.Shoulder = function()
	for i, button in views do
		button.BackgroundColor3 = i - 1 == values.Shoulder and UIKit.BLUE or UIKit.PANEL
	end
end

for _, draw in redraw do
	draw()
end
task.defer(apply, "Graphics")

remote.OnClientEvent:Connect(function(saved)
	for name, value in saved or {} do
		if values[name] then
			set(name, value)
		end
	end
end)

function Settings.put(name, value) -- changed from somewhere else (the mouse wheel on a gun): remembered
	if values[name] ~= value then
		set(name, value, true)
	end
end

function Settings.open() -- from the phone
	frame.Visible = true
end

return Settings
