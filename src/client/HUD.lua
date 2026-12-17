--[[
	HUD: your cash, your bank money and where you are, in the corner.
	It only shows numbers the server already sent (the player list values).
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local player = Players.LocalPlayer

local MONEY = Color3.fromRGB(116, 224, 138)
local LOST = Color3.fromRGB(255, 104, 92)

-- The city is a 3 x 3 grid of blocks, 140 studs apart: west to east, north to south.
local AREAS = {
	{ "Rust St Warehouse", "Ash St Homes", "Palm Motel" },
	{ "Calle Ceniza", "Flats Plaza", "El Diablo Gas" },
	{ "Ash Alley", "Palmera Homes", "Diablo Freight" },
}

local panel = make("Frame", {
	Name = "Money",
	Size = UDim2.fromOffset(230, 92),
	BackgroundTransparency = 1,
}, UIKit.gui)
make("UIListLayout", { Padding = UDim.new(0, 1), SortOrder = Enum.SortOrder.LayoutOrder }, panel)

local function line(order, size, font, color)
	local label = UIKit.label("", panel, {
		Size = UDim2.new(1, 0, 0, size + 4),
		LayoutOrder = order,
		Font = font,
		TextSize = size,
		TextColor3 = color,
		TextWrapped = false,
	})
	make("UIStroke", { Color = Color3.new(), Thickness = 1.5, Transparency = 0.45 }, label)
	return label
end

local place = line(1, 14, Enum.Font.GothamBold, Color3.fromRGB(226, 220, 208))
local cashText = line(2, 34, Enum.Font.GothamBlack, MONEY)
local bankText = line(3, 15, Enum.Font.GothamBold, UIKit.WHITE)

-- On touch screens the bottom corner is for walking, so move up.
local function settle()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	panel.AnchorPoint = Vector2.new(0, touch and 0 or 1)
	panel.Position = touch and UDim2.new(0, 16, 0, 8) or UDim2.new(0, 20, 1, -16)
end
settle()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(settle)

local function commas(n)
	local text = tostring(math.floor(n))
	local done
	repeat
		text, done = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
	until done == 0
	return "$" .. text
end

-- Counts up or down to the new amount and flashes green or red.
local function watch(value, label, prefix, color)
	local shown = make("NumberValue", { Value = value.Value }, script)
	local function draw()
		label.Text = prefix .. commas(shown.Value + 0.5)
	end
	shown.Changed:Connect(draw)
	draw()
	value.Changed:Connect(function(new)
		label.TextColor3 = new >= shown.Value and Color3.fromRGB(214, 255, 220) or LOST
		TweenService:Create(shown, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Value = new }):Play()
		TweenService:Create(label, TweenInfo.new(0.9), { TextColor3 = color }):Play()
	end)
end

task.spawn(function()
	local stats = player:WaitForChild("leaderstats")
	watch(stats:WaitForChild("Cash"), cashText, "", MONEY)
	watch(stats:WaitForChild("Bank"), bankText, "BANK  ", UIKit.WHITE)
end)

task.spawn(function()
	while true do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local column = math.clamp(math.floor(root.Position.X / 140 + 0.5) + 2, 1, 3)
			local row = math.clamp(math.floor(root.Position.Z / 140 + 0.5) + 2, 1, 3)
			local hour = math.floor(Lighting.ClockTime)
			place.Text = ("%s   %d %s"):format(AREAS[column][row], (hour + 11) % 12 + 1, hour < 12 and "AM" or "PM")
		end
		task.wait(0.5)
	end
end)

return {}
