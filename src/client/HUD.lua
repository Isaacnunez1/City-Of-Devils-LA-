--[[
	HUD: where you are (top left), your money and what the police have on you (top
	right), and your health. It only shows numbers the server already sent.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Hoods = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Hoods"))
local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local player = Players.LocalPlayer
local HOT = UIKit.HOT
local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right

-- The badge: LOS DIABLOS | FLATS PLAZA ------------------------------------------------
local badge = UIKit.card(UIKit.stage, { Name = "Badge", Position = UDim2.fromOffset(18, 8), Size = UDim2.fromOffset(330, 34) })
make("ImageLabel", { BackgroundTransparency = 1, Image = UIKit.ART.Logo, Size = UDim2.fromOffset(132, 33), Position = UDim2.fromOffset(8, 1), ScaleType = Enum.ScaleType.Fit }, badge)
make("Frame", { Size = UDim2.fromOffset(1, 20), Position = UDim2.fromOffset(150, 7), BackgroundColor3 = UIKit.LINE, BorderSizePixel = 0 }, badge)
local place = UIKit.label("", badge, { Size = UDim2.new(1, -172, 1, 0), Position = UDim2.fromOffset(162, 0), FontFace = UIKit.MEDIUM, TextSize = 15, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })

-- Money and the police ---------------------------------------------------------------------
local side = make("Frame", { Name = "Money", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 0, 8), Size = UDim2.fromOffset(262, 140), BackgroundTransparency = 1 }, UIKit.stage)
make("UIListLayout", { Padding = UDim.new(0, 7), HorizontalAlignment = Enum.HorizontalAlignment.Right, SortOrder = Enum.SortOrder.LayoutOrder }, side)

local function row(order, hot)
	return UIKit.card(side, { Size = UDim2.new(1, 0, 0, 38), LayoutOrder = order }, hot)
end

local cashRow = row(1, true)
cashRow.Edge.Transparency = 0.45
local cashText = UIKit.label("", cashRow, { Size = UDim2.new(1, -134, 1, 0), Position = UDim2.fromOffset(14, 0), FontFace = UIKit.BOLD, TextSize = 21, TextWrapped = false, RichText = true })
UIKit.icon("warn", cashRow, { Size = UDim2.fromOffset(17, 17), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -114, 0.5, 0), ImageColor3 = HOT })
UIKit.label("Lost if you die", cashRow, { Size = UDim2.fromOffset(92, 38), Position = UDim2.new(1, -93, 0, 0), TextSize = 14, TextWrapped = false })
local bankRow = row(2)
UIKit.icon("bank", bankRow, { Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 13, 0.5, 0) })
local bankText = UIKit.label("", bankRow, { Size = UDim2.new(1, -56, 1, 0), Position = UDim2.fromOffset(46, 0), FontFace = UIKit.BOLD, TextSize = 20, TextWrapped = false, RichText = true })

-- WANTED, with stars. The same card says how long you've got in a cell, or your rank on duty.
local lawRow = row(3, true)
lawRow.Visible = false
local lawIcon = UIKit.icon("camera", lawRow, { Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 11, 0.5, 0), ImageColor3 = HOT })
local lawText = UIKit.label("WANTED", lawRow, { Size = UDim2.new(1, -58, 1, 0), Position = UDim2.fromOffset(46, 0), FontFace = UIKit.BOLD, TextSize = 20, TextColor3 = HOT, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
local stars = {}
for i = 1, 5 do
	stars[i] = UIKit.icon("star", lawRow, { Size = UDim2.fromOffset(21, 21), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12 - (5 - i) * 23, 0.5, 0), ImageColor3 = HOT })
end
local why = UIKit.label("", side, { Size = UDim2.new(1, -4, 0, 18), LayoutOrder = 4, TextXAlignment = RIGHT, TextSize = 15, TextColor3 = UIKit.WHITE, TextWrapped = false, Visible = false, FontFace = UIKit.MEDIUM })
make("UIStroke", { Color = Color3.new(), Transparency = 0.45 }, why)

local function clock(seconds)
	return seconds >= 3600 and ("%d:%02d:%02d"):format(seconds // 3600, seconds % 3600 // 60, seconds % 60) or ("%d:%02d"):format(seconds // 60, seconds % 60)
end

local function police()
	local jailed, duty, level = player:GetAttribute("Jailed"), player:GetAttribute("OnDuty"), player:GetAttribute("Wanted") or 0
	local wanted = not jailed and not duty and level > 0
	lawRow.Visible = jailed ~= nil or duty ~= nil or wanted
	why.Visible = jailed ~= nil or wanted
	for i, star in stars do
		star.Visible = wanted
		UIKit.setIcon(star, i <= level and "star" or "starline")
		star.ImageTransparency = i <= level and 0 or 0.45
	end
	local color = duty and not jailed and Color3.fromRGB(116, 170, 232) or HOT
	lawText.TextColor3, lawIcon.ImageColor3, lawRow.Edge.Color = color, color, color
	if jailed then
		UIKit.setIcon(lawIcon, "lock")
		lawText.Text = clock(jailed) .. " LEFT"
		why.Text = "For " .. (player:GetAttribute("JailedFor") or "something")
	elseif duty then
		UIKit.setIcon(lawIcon, "shield")
		lawText.Text = duty:upper() .. ", ON DUTY"
	elseif wanted then
		UIKit.setIcon(lawIcon, "camera")
		lawText.Text = "WANTED"
		why.Text = (player:GetAttribute("Spotted") and "They see you. For " or "For ") .. (player:GetAttribute("WantedFor") or "something")
	end
end
for _, name in { "Wanted", "WantedFor", "Spotted", "Jailed", "OnDuty" } do
	player:GetAttributeChangedSignal(name):Connect(police)
end
police()

-- The stars flash while somebody's looking right at you.
RunService.Heartbeat:Connect(function()
	if lawRow.Visible then
		lawRow.Edge.Thickness = player:GetAttribute("Spotted") and 1 + math.abs(math.sin(os.clock() * 6)) * 1.8 or 1
	end
end)

-- Counts up or down to the new amount, tinted for a moment.
local function watch(value, label, word, color)
	local shown = make("NumberValue", { Value = value.Value }, script)
	local function draw()
		label.Text = ('%s <font size="15" color="#F2EFE9">%s</font>'):format(UIKit.money(shown.Value + 0.5), word)
	end
	label.TextColor3 = color
	shown.Changed:Connect(draw)
	draw()
	value.Changed:Connect(function(new)
		label.TextColor3 = new >= shown.Value and UIKit.MONEY or Color3.fromRGB(255, 150, 130)
		TweenService:Create(shown, TweenInfo.new(0.5, Enum.EasingStyle.Quad), { Value = new }):Play()
		TweenService:Create(label, TweenInfo.new(1.6), { TextColor3 = color }):Play()
	end)
end
task.spawn(function()
	local stats = player:WaitForChild("leaderstats")
	watch(stats:WaitForChild("Cash"), cashText, "CASH", HOT)
	watch(stats:WaitForChild("Bank"), bankText, "BANK", UIKit.WHITE)
end)

-- Health ------------------------------------------------------------------------------------
local health = UIKit.card(UIKit.stage, { Name = "Health", AnchorPoint = Vector2.new(0, 1), Size = UDim2.fromOffset(190, 30) })
local heart = UIKit.icon("heart", health, { Size = UDim2.fromOffset(19, 19), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 18, 0.5, 0), ImageColor3 = HOT })
local track = UIKit.round(make("Frame", { Size = UDim2.new(1, -44, 0, 10), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 34, 0.5, 0), BackgroundColor3 = Color3.fromRGB(58, 26, 24), BorderSizePixel = 0 }, health), 4)
local ghost = UIKit.round(make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(150, 120, 112), BorderSizePixel = 0 }, track), 4)
local fill = UIKit.round(make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = HOT, BorderSizePixel = 0 }, track), 4)
UIKit.onInput(function(touch)
	health.Position = touch and UDim2.new(0, 18, 1, -12) or UDim2.new(0, 186, 1, -16)
end)

RunService.Heartbeat:Connect(function(dt)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local share = humanoid and math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1) or 0
	fill.Size = UDim2.fromScale(share, 1)
	ghost.Size = UDim2.fromScale(math.max(share, ghost.Size.X.Scale - dt * 0.35), 1) -- what you just lost drains away
	local beat = share < 0.35 and 1 + math.max(math.sin(os.clock() * 8), 0) * 0.25 or 1
	heart.Size = UDim2.fromOffset(19 * beat, 19 * beat)
end)

task.spawn(function()
	while true do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local minutes = math.floor(Lighting.ClockTime * 6) * 10
			local hour = math.floor(minutes / 60)
			place.Text = ("%s  ·  %d:%02d %s"):format((player:GetAttribute("Inside") or Hoods.at(root.Position)):upper(), (hour + 11) % 12 + 1, minutes % 60, hour < 12 and "AM" or "PM")
		end
		task.wait(0.5)
	end
end)

-- Nothing on the screen while you take a picture, or while the screen's black.
local function hide()
	UIKit.hud.Enabled = not player:GetAttribute("Booked")
end
player:GetAttributeChangedSignal("Booked"):Connect(hide)
hide()

return {}
