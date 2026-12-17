--[[
	Messages: the cards at the top of the screen ("+$50 Run job"), and the big red
	screen ("You've chosen this life."). Keeps the last few for the phone.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent.UIKit)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local make = UIKit.make
local Messages = { log = {} } -- newest first: { text, icon, at }

local MAX_CARDS = 3
local SHOW_SECONDS = 4.5

-- Everything at the top in the middle stacks in here (the claim bar too).
Messages.top = make("Frame", {
	Name = "Top", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(520, 260), BackgroundTransparency = 1,
}, UIKit.stage)
Messages.top.Position = UDim2.new(0.5, 0, 0, 10)
make("UIListLayout", { Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, Messages.top)

local cards = {}
local count = 0

local function drop(card)
	local index = table.find(cards, card)
	if index then
		table.remove(cards, index)
		card:Destroy()
	end
end

-- icon = one of the drawn ones. Money you just got is picked out by itself.
function Messages.popup(text, icon)
	text = tostring(text)
	local money = text:sub(1, 2) == "+$"
	icon = icon or money and "note" or nil
	table.insert(Messages.log, 1, { text = text, icon = icon or "bell", at = os.clock(), hour = Lighting.ClockTime })
	Messages.log[13] = nil
	count += 1
	local card = UIKit.card(Messages.top, { Size = UDim2.new(), AutomaticSize = Enum.AutomaticSize.XY, LayoutOrder = count, Name = "Card" })
	local edge = card.Edge
	if money then
		edge.Color = UIKit.MONEY
	end
	make("UIPadding", { PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9), PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, card)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, card)
	local picture
	if money then
		picture = make("ImageLabel", { BackgroundTransparency = 1, Image = UIKit.ART.Cash, Size = UDim2.fromOffset(38, 23) }, card)
	elseif icon then
		picture = UIKit.icon(icon, card, { Size = UDim2.fromOffset(20, 20), ImageColor3 = UIKit.HOT })
	end
	local words = UIKit.label("", card, {
		Size = UDim2.new(), AutomaticSize = Enum.AutomaticSize.XY, FontFace = UIKit.MEDIUM, TextSize = 18, LayoutOrder = 2, RichText = money,
	})
	local amount, rest = text:match("^(%+%$[%d,]+)(.*)$")
	words.Text = money and "<b>" .. amount .. "</b>" .. rest:gsub("[<>&]", "") or text
	make("UISizeConstraint", { MaxSize = Vector2.new(430, 200) }, words)
	table.insert(cards, card)
	if #cards > MAX_CARDS then
		drop(cards[1])
	end
	local function fade(hidden, seconds)
		local info = TweenInfo.new(seconds)
		TweenService:Create(card, info, { BackgroundTransparency = hidden and 1 or 0.12 }):Play()
		TweenService:Create(words, info, { TextTransparency = hidden and 1 or 0 }):Play()
		TweenService:Create(edge, info, { Transparency = hidden and 1 or 0.25 }):Play()
		if picture then
			TweenService:Create(picture, info, { ImageTransparency = hidden and 1 or 0 }):Play()
		end
	end
	card.BackgroundTransparency, words.TextTransparency, edge.Transparency = 1, 1, 1
	fade(false, 0.18)
	task.delay(SHOW_SECONDS, function()
		if card.Parent then
			fade(true, 0.5)
			task.wait(0.5)
			drop(card)
		end
	end)
end

-- The big one: the whole screen goes red for a moment.
local red = make("CanvasGroup", {
	Name = "Big", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(30, 8, 8), GroupTransparency = 1, Visible = false, BorderSizePixel = 0, ZIndex = 20,
}, make("ScreenGui", { Name = "CityRed", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50 }, UIKit.hud.Parent))
make("ImageLabel", {
	BackgroundTransparency = 1, Image = UIKit.ART.City, Size = UDim2.fromScale(1, 0.62), ScaleType = Enum.ScaleType.Crop, ImageColor3 = Color3.fromRGB(214, 196, 196),
}, red)
local low = make("Frame", { Size = UDim2.fromScale(1, 0.42), Position = UDim2.fromScale(0, 0.58), BackgroundColor3 = Color3.fromRGB(18, 9, 10), BorderSizePixel = 0 }, red)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(255, 120, 110)) }, low)
local bigTitle = UIKit.label("", red, {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromScale(0.8, 0.3), FontFace = UIKit.SLANT, TextScaled = true,
	TextColor3 = Color3.fromRGB(232, 56, 40), TextXAlignment = Enum.TextXAlignment.Center,
})
make("UITextSizeConstraint", { MaxTextSize = 92 }, bigTitle)
make("UIStroke", { Color = Color3.fromRGB(20, 6, 6), Thickness = 3, Transparency = 0.35 }, bigTitle)
local bigText = UIKit.label("", red, {
	AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.66), Size = UDim2.fromScale(0.8, 0.07), TextScaled = true,
	FontFace = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Medium, Enum.FontStyle.Italic), TextXAlignment = Enum.TextXAlignment.Center,
})
make("UITextSizeConstraint", { MaxTextSize = 30 }, bigText)

local shownAt = 0
function Messages.big(title, text)
	shownAt = os.clock()
	local mine = shownAt
	bigTitle.Text = title:upper()
	bigText.Text = text or ""
	red.Visible = true
	TweenService:Create(red, TweenInfo.new(0.5), { GroupTransparency = 0.04 }):Play()
	task.delay(3.4, function()
		if shownAt == mine then
			TweenService:Create(red, TweenInfo.new(1.1), { GroupTransparency = 1 }):Play()
			task.wait(1.1)
			if shownAt == mine then
				red.Visible = false
			end
		end
	end)
end

Remotes:WaitForChild("Notify").OnClientEvent:Connect(function(text)
	Messages.popup(text)
end)
Remotes:WaitForChild("BigMessage").OnClientEvent:Connect(Messages.big)

return Messages
