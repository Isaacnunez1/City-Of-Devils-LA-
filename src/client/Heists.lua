--[[
	Heists: a job's prompts (Server.Heists) show only to the crew on it (player attribute Heist),
	and only the one for the step it's at (ReplicatedStorage.Heists attribute <job> = phase).
	While the drill runs, a thin bar over the safe shows how far it's got.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(script.Parent.UIKit)

local me = Players.LocalPlayer
local state = ReplicatedStorage:WaitForChild("Heists")

local Heists = {}

local bars = {} -- [job] = BillboardGui

local function show(prompt)
	local job = prompt:GetAttribute("Job")
	prompt.Enabled = job ~= nil and me:GetAttribute("Heist") == job and state:GetAttribute(job) == prompt:GetAttribute("Phase")
end

local function bar(job, part)
	local gui = bars[job]
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = "HeistDrill"
		gui.Size = UDim2.fromOffset(150, 26)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 3.4, -0.6)
		gui.MaxDistance = 40
		gui.AlwaysOnTop = false
		local back = UIKit.round(UIKit.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(20, 21, 23), BackgroundTransparency = 0.25 }, gui), 6)
		UIKit.make("TextLabel", {
			Name = "Words", Size = UDim2.new(1, -12, 0, 14), Position = UDim2.fromOffset(6, 2), BackgroundTransparency = 1,
			Text = "Drilling", TextColor3 = Color3.fromRGB(220, 216, 206), TextSize = 12, FontFace = UIKit.MEDIUM, TextXAlignment = Enum.TextXAlignment.Left,
		}, back)
		local track = UIKit.round(UIKit.make("Frame", { Size = UDim2.new(1, -12, 0, 5), Position = UDim2.new(0, 6, 1, -9), BackgroundColor3 = Color3.fromRGB(60, 60, 62) }, back), 3)
		UIKit.round(UIKit.make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(214, 160, 60) }, track), 3)
		gui.Parent = me:WaitForChild("PlayerGui")
		bars[job] = gui
	end
	gui.Adornee = part
	return gui
end

local function drill(job)
	local progress = state:GetAttribute(job .. "Drill")
	local part
	for _, prompt in CollectionService:GetTagged("HeistPrompt") do
		if prompt:GetAttribute("Job") == job and prompt:GetAttribute("Phase") == "open" then
			part = prompt.Parent
		end
	end
	if progress and part and me:GetAttribute("Heist") == job then
		local gui = bar(job, part)
		gui.Enabled = true
		local back = gui:FindFirstChildOfClass("Frame")
		back.Words.Text = ("Drilling  %d%%"):format(math.floor(progress * 100))
		back:FindFirstChild("Frame").Fill.Size = UDim2.fromScale(progress, 1)
	elseif bars[job] then
		bars[job].Enabled = false
	end
end

local function all()
	for _, prompt in CollectionService:GetTagged("HeistPrompt") do
		show(prompt)
	end
end

do
	CollectionService:GetInstanceAddedSignal("HeistPrompt"):Connect(show)
	me:GetAttributeChangedSignal("Heist"):Connect(all)
	state.AttributeChanged:Connect(function(name)
		if name:sub(-5) == "Drill" then
			drill(name:sub(1, -6))
		else
			all()
			drill(name)
		end
	end)
	all()
end

return Heists
