--[[
	FeedbackUI: the Feedback app on your phone. Send a suggestion or report a bug
	straight to the developer.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UIKit = require(script.Parent.UIKit)

local SendFeedback = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("SendFeedback")

local frame, body = UIKit.window("Suggestions & Bugs", 380, 330)

local kind = "Suggestion"
local suggestion = UIKit.button("Suggestion", UIKit.BLUE, body, { Size = UDim2.new(0.5, -4, 0, 34) })
local bug = UIKit.button("Bug", UIKit.PANEL, body, {
	Size = UDim2.new(0.5, -4, 0, 34),
	Position = UDim2.new(0.5, 4, 0, 0),
})

local box = UIKit.round(UIKit.make("TextBox", {
	Size = UDim2.new(1, 0, 1, -100),
	Position = UDim2.fromOffset(0, 42),
	BackgroundColor3 = UIKit.PANEL,
	TextColor3 = UIKit.WHITE,
	PlaceholderText = "Your idea for the game...",
	PlaceholderColor3 = UIKit.GREY,
	FontFace = UIKit.REGULAR,
	TextSize = 14,
	TextWrapped = true,
	MultiLine = true,
	ClearTextOnFocus = false,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	Text = "",
}, body))
UIKit.pad(box, 8)

local send = UIKit.button("Send", UIKit.GREEN, body, {
	Size = UDim2.new(1, 0, 0, 40),
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
})

local function choose(newKind)
	kind = newKind
	suggestion.BackgroundColor3 = kind == "Suggestion" and UIKit.BLUE or UIKit.PANEL
	bug.BackgroundColor3 = kind == "Bug" and UIKit.RED or UIKit.PANEL
	box.PlaceholderText = kind == "Bug" and "What went wrong? Where were you, what did you do?"
		or "Your idea for the game..."
end

suggestion.Activated:Connect(function()
	choose("Suggestion")
end)
bug.Activated:Connect(function()
	choose("Bug")
end)
local Phone = require(script.Parent.Phone)
Phone.app("Feedback", { "feedback", Color3.fromRGB(64, 104, 148), 11 }, function()
	Phone.home()
	frame.Visible = true
end)

box:GetPropertyChangedSignal("Text"):Connect(function()
	if #box.Text > Config.FeedbackMaxLength then
		box.Text = box.Text:sub(1, Config.FeedbackMaxLength)
	end
end)

send.Activated:Connect(function()
	if #box.Text < 5 then
		return
	end
	SendFeedback:FireServer(kind, box.Text)
	box.Text = ""
	frame.Visible = false
end)

return {}
