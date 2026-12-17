--[[
	Messages: small pop-ups and the big centered message
	(e.g. "You've chosen this life.").
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent.UIKit)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local Messages = {}

function Messages.popup(text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "City Of Devils (LA)",
			Text = text,
			Duration = 3,
		})
	end)
end

local holder = UIKit.make("Frame", {
	Size = UDim2.new(1, 0, 0, 120),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.62), -- below the objective card and its marker
	BackgroundTransparency = 1,
	Visible = false,
}, UIKit.gui)
local bigTitle = UIKit.label("", holder, {
	Size = UDim2.new(1, 0, 0, 60),
	TextXAlignment = Enum.TextXAlignment.Center,
	Font = Enum.Font.GothamBlack,
	TextSize = 42,
	TextColor3 = UIKit.RED,
	TextStrokeTransparency = 0.3,
})
local bigText = UIKit.label("", holder, {
	Size = UDim2.new(1, 0, 0, 30),
	Position = UDim2.fromOffset(0, 62),
	TextXAlignment = Enum.TextXAlignment.Center,
	Font = Enum.Font.GothamBold,
	TextSize = 22,
	TextStrokeTransparency = 0.3,
})

local shownAt = 0
function Messages.big(title, text)
	shownAt = os.clock()
	local mine = shownAt
	bigTitle.Text = title
	bigText.Text = text or ""
	bigTitle.TextTransparency, bigTitle.TextStrokeTransparency = 1, 1
	bigText.TextTransparency, bigText.TextStrokeTransparency = 1, 1
	holder.Visible = true
	local info = TweenInfo.new(0.8)
	TweenService:Create(bigTitle, info, { TextTransparency = 0, TextStrokeTransparency = 0.3 }):Play()
	TweenService:Create(bigText, info, { TextTransparency = 0, TextStrokeTransparency = 0.3 }):Play()
	task.delay(4, function()
		if shownAt ~= mine then
			return
		end
		TweenService:Create(bigTitle, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(bigText, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(0.8)
		if shownAt == mine then
			holder.Visible = false
		end
	end)
end

Remotes:WaitForChild("Notify").OnClientEvent:Connect(Messages.popup)
Remotes:WaitForChild("BigMessage").OnClientEvent:Connect(Messages.big)

return Messages
