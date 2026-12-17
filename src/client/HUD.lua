--[[
	HUD: your cash and bank money, small, in the corner, and what corner of the
	city you're on. It only shows numbers the server already sent.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Hoods = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Hoods"))
local Law = require(game:GetService("ReplicatedStorage").Shared:WaitForChild("Law"))
local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local player = Players.LocalPlayer

local GAIN = Color3.fromRGB(150, 190, 140)
local LOST = Color3.fromRGB(200, 88, 74)

local panel = make("Frame", {
	Name = "Money",
	Size = UDim2.fromOffset(320, 110),
	BackgroundTransparency = 1,
}, UIKit.gui)
local layout = make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, panel)

local function line(order, size, font, color)
	local label = UIKit.label("", panel, {
		Size = UDim2.new(1, 0, 0, size + 2),
		LayoutOrder = order,
		Font = font,
		TextSize = size,
		TextColor3 = color,
		TextWrapped = false,
	})
	make("UIStroke", { Color = Color3.new(), Thickness = 1, Transparency = 0.6 }, label)
	return label
end

local cashText = line(1, 28, Enum.Font.BuilderSansBold, UIKit.WHITE)
local bankText = line(2, 15, Enum.Font.BuilderSansMedium, UIKit.GREY)
local place = line(3, 15, Enum.Font.BuilderSansMedium, UIKit.GREY)

-- What the police have on you. Brighter while somebody's looking right at you.
local wanted = line(0, 16, Enum.Font.BuilderSansBold, LOST)
wanted.Visible = false
local function police()
	local jailed = player:GetAttribute("Jailed")
	if jailed then
		wanted.Visible = true
		wanted.TextColor3 = Color3.fromRGB(214, 150, 96)
		wanted.Text = (jailed >= 3600 and ("%d:%02d:%02d"):format(jailed // 3600, jailed % 3600 // 60, jailed % 60) or ("%d:%02d"):format(jailed // 60, jailed % 60)) .. " left, for " .. (player:GetAttribute("JailedFor") or "something")
		return
	end
	local duty = player:GetAttribute("OnDuty")
	if duty then
		wanted.Visible = true
		wanted.TextColor3 = Color3.fromRGB(150, 170, 196)
		wanted.Text = duty .. ", on duty"
		return
	end
	local level = player:GetAttribute("Wanted") or 0
	wanted.Visible = level > 0
	if level > 0 then
		local spotted = player:GetAttribute("Spotted")
		wanted.Text = (spotted and "They see you" or Law.Levels[level].Says) .. ", for " .. (player:GetAttribute("WantedFor") or "something")
		TweenService:Create(wanted, TweenInfo.new(0.3), { TextColor3 = spotted and Color3.fromRGB(255, 96, 78) or Color3.fromRGB(226, 150, 138) }):Play()
	end
end
for _, name in { "Wanted", "WantedFor", "Spotted", "Jailed", "OnDuty" } do
	player:GetAttributeChangedSignal(name):Connect(police)
end
police()

-- On touch screens the bottom corner is for walking, so move up.
local function settle()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	layout.VerticalAlignment = touch and Enum.VerticalAlignment.Top or Enum.VerticalAlignment.Bottom
	panel.AnchorPoint = Vector2.new(0, touch and 0 or 1)
	panel.Position = touch and UDim2.new(0, 16, 0, 8) or UDim2.new(0, 20, 1, -18)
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

-- Counts up or down to the new amount, tinted for a moment.
local function watch(value, label, suffix, color)
	local shown = make("NumberValue", { Value = value.Value }, script)
	local function draw()
		label.Text = commas(shown.Value + 0.5) .. suffix
	end
	shown.Changed:Connect(draw)
	draw()
	value.Changed:Connect(function(new)
		label.TextColor3 = new >= shown.Value and GAIN or LOST
		TweenService:Create(shown, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Value = new }):Play()
		TweenService:Create(label, TweenInfo.new(1.6), { TextColor3 = color }):Play()
	end)
end

task.spawn(function()
	local stats = player:WaitForChild("leaderstats")
	watch(stats:WaitForChild("Cash"), cashText, "", UIKit.WHITE)
	watch(stats:WaitForChild("Bank"), bankText, " in the bank", UIKit.GREY)
end)

task.spawn(function()
	while true do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local minutes = math.floor(Lighting.ClockTime * 6) * 10
			local hour = math.floor(minutes / 60)
			place.Text = ("%s, %d:%02d %s"):format(player:GetAttribute("Inside") or Hoods.at(root.Position), (hour + 11) % 12 + 1, minutes % 60, hour < 12 and "AM" or "PM")
		end
		task.wait(0.5)
	end
end)

return {}
