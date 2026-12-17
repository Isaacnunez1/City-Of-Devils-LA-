--[[
	Messages: quiet lines of text in the corner, and the big centered message
	(e.g. "You've chosen this life.").
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent.UIKit)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local make = UIKit.make
local Messages = {}

local MAX_LINES = 4
local SHOW_SECONDS = 4.5

-- The stack sits just above your money (below it on touch screens).
local stack = make("Frame", {
	Name = "Lines",
	Size = UDim2.fromOffset(320, 200),
	BackgroundTransparency = 1,
}, UIKit.gui)
local layout = make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, stack)

local function settle()
	local touch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	stack.AnchorPoint = Vector2.new(0, touch and 0 or 1)
	stack.Position = touch and UDim2.new(0, 16, 0, 96) or UDim2.new(0, 20, 1, -110)
	layout.VerticalAlignment = touch and Enum.VerticalAlignment.Top or Enum.VerticalAlignment.Bottom
end
settle()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(settle)

local lines = {}
local count = 0

local function drop(line)
	local index = table.find(lines, line)
	if index then
		table.remove(lines, index)
		line:Destroy()
	end
end

function Messages.popup(text)
	count += 1
	local line = UIKit.round(UIKit.label(tostring(text), stack, {
		Size = UDim2.new(),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = UIKit.DARK,
		BackgroundTransparency = 1,
		TextTransparency = 1,
		Font = Enum.Font.BuilderSansMedium,
		TextSize = 16,
		LayoutOrder = count,
	}), 3)
	make("UISizeConstraint", { MaxSize = Vector2.new(320, 200) }, line)
	make("UIPadding", {
		PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10),
	}, line)
	table.insert(lines, line)
	if #lines > MAX_LINES then
		drop(lines[1])
	end
	TweenService:Create(line, TweenInfo.new(0.18), { TextTransparency = 0, BackgroundTransparency = 0.35 }):Play()
	task.delay(SHOW_SECONDS, function()
		if line.Parent then
			TweenService:Create(line, TweenInfo.new(0.5), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
			task.wait(0.5)
			drop(line)
		end
	end)
end

local holder = make("Frame", {
	Size = UDim2.new(1, 0, 0, 90),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.2),
	BackgroundTransparency = 1,
	Visible = false,
}, UIKit.gui)
local bigTitle = UIKit.label("", holder, {
	Size = UDim2.new(1, 0, 0, 44),
	TextXAlignment = Enum.TextXAlignment.Center,
	Font = Enum.Font.BuilderSansBold,
	TextSize = 38,
})
local bigText = UIKit.label("", holder, {
	Size = UDim2.new(1, 0, 0, 26),
	Position = UDim2.fromOffset(0, 46),
	TextXAlignment = Enum.TextXAlignment.Center,
	TextSize = 19,
	TextColor3 = UIKit.GREY,
})

local shownAt = 0
function Messages.big(title, text)
	shownAt = os.clock()
	local mine = shownAt
	bigTitle.Text = title
	bigText.Text = text or ""
	bigTitle.TextTransparency, bigText.TextTransparency = 1, 1
	holder.Visible = true
	TweenService:Create(bigTitle, TweenInfo.new(1.4), { TextTransparency = 0 }):Play()
	TweenService:Create(bigText, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.9), { TextTransparency = 0 }):Play()
	task.delay(5, function()
		if shownAt ~= mine then
			return
		end
		TweenService:Create(bigTitle, TweenInfo.new(1), { TextTransparency = 1 }):Play()
		TweenService:Create(bigText, TweenInfo.new(1), { TextTransparency = 1 }):Play()
		task.wait(1)
		if shownAt == mine then
			holder.Visible = false
		end
	end)
end

Remotes:WaitForChild("Notify").OnClientEvent:Connect(Messages.popup)
Remotes:WaitForChild("BigMessage").OnClientEvent:Connect(Messages.big)

return Messages
