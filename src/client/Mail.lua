--[[
	Mail: a letter on lined paper (Server.Mail). It stays up till you put it away; the older ones are
	underneath it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(script.Parent.UIKit)

local PAPER, RULE, INK = Color3.fromRGB(226, 217, 190), Color3.fromRGB(150, 170, 186), Color3.fromRGB(38, 42, 66)
local HANDS = { Enum.Font.PatrickHand, Enum.Font.Kalam, Enum.Font.IndieFlower } -- everybody writes their own way

local letters, at = {}, 1

local sheet = UIKit.make("Frame", {
	Name = "Letter", Size = UDim2.fromOffset(470, 600), AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = PAPER, BorderSizePixel = 0, Rotation = -1, Visible = false,
}, UIKit.gui)
UIKit.fitted(sheet, 470, 600)
UIKit.screen(sheet)
UIKit.make("UIGradient", { Rotation = 70, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(214, 206, 190)) }, sheet)
for y = 96, 520, 30 do
	UIKit.make("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.fromOffset(0, y), BackgroundColor3 = RULE, BackgroundTransparency = 0.45, BorderSizePixel = 0 }, sheet)
end
UIKit.make("Frame", { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.fromOffset(52, 0), BackgroundColor3 = Color3.fromRGB(190, 104, 96), BackgroundTransparency = 0.4, BorderSizePixel = 0 }, sheet)
UIKit.label("INSPECTED  -  LOS DIABLOS COUNTY", sheet, { -- they read everything first
	Size = UDim2.fromOffset(250, 20), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 12), Rotation = -3,
	TextColor3 = Color3.fromRGB(150, 60, 50), TextTransparency = 0.25, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right,
})
local from = UIKit.label("", sheet, { Size = UDim2.new(1, -90, 0, 34), Position = UDim2.fromOffset(64, 46), TextColor3 = INK, TextSize = 25, TextTruncate = Enum.TextTruncate.AtEnd })
local text = UIKit.label("", sheet, {
	Size = UDim2.new(1, -90, 0, 420), Position = UDim2.fromOffset(64, 98), TextColor3 = INK, TextSize = 26, LineHeight = 1,
	TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top,
})
local older = UIKit.button("Older", UIKit.PANEL, sheet, { Size = UDim2.fromOffset(96, 34), Position = UDim2.new(0, 64, 1, -48) })
local newer = UIKit.button("Newer", UIKit.PANEL, sheet, { Size = UDim2.fromOffset(96, 34), Position = UDim2.new(0, 168, 1, -48) })
local close = UIKit.button("Put it away", UIKit.BLUE, sheet, { Size = UDim2.fromOffset(130, 34), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -18, 1, -48) })

local function show(index)
	at = math.clamp(index, 1, #letters)
	local letter = letters[at]
	local sum = 0
	for _, b in { letter[1]:byte(1, -1) } do
		sum += b
	end
	local hand = Font.fromEnum(HANDS[sum % #HANDS + 1])
	from.FontFace, text.FontFace = hand, hand
	from.Text, text.Text = "From " .. letter[1], letter[2]
	older.Visible, newer.Visible = at < #letters, at > 1
	sheet.Visible = true
end
older.Activated:Connect(function()
	show(at + 1)
end)
newer.Activated:Connect(function()
	show(at - 1)
end)
close.Activated:Connect(function()
	sheet.Visible = false
end)

ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Mail").OnClientEvent:Connect(function(pages)
	if type(pages) == "table" and #pages > 0 then
		letters = pages
		show(1)
	end
end)

return {}
