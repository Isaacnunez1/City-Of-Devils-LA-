--[[
	Turf: who runs which block. A map on your phone, and a small bar at the top
	while somebody's taking the block you're standing on.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hoods = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Hoods"))
local UIKit = require(script.Parent.UIKit)
local Phone = require(script.Parent.Phone)

local make = UIKit.make
local player = Players.LocalPlayer
local board = ReplicatedStorage:WaitForChild("Turf")
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local Turf = {}
local mine -- my organization's id
local NOBODY = Color3.fromRGB(38, 37, 36)
local OTHERS = {
	Color3.fromRGB(120, 48, 40), Color3.fromRGB(74, 66, 104), Color3.fromRGB(124, 88, 42), Color3.fromRGB(52, 84, 100), Color3.fromRGB(106, 58, 84),
}

local function colorOf(id)
	if not id then
		return NOBODY
	elseif id == mine then
		return UIKit.GREEN
	end
	local sum = 0
	for i = 1, #id do
		sum += id:byte(i) * i
	end
	return OTHERS[sum % #OTHERS + 1]
end

local function hood()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and not player:GetAttribute("Inside") and Hoods.at(root.Position) or nil
end

-- The map ----------------------------------------------------------------------------
local cells = {}
local app
local function draw()
	if not app.page.Visible then
		return
	end
	local at = hood()
	for name, cell in cells do
		local info = board:FindFirstChild(name)
		local owner, claim = info and info:GetAttribute("Owner"), info and info:GetAttribute("Claim")
		cell.frame.BackgroundColor3 = colorOf(info and info:GetAttribute("OwnerId"))
		cell.owner.Text = claim and claim .. " is taking it" or owner or "Nobody"
		cell.owner.TextColor3 = claim and Color3.fromRGB(214, 120, 92) or UIKit.GREY
		cell.edge.Transparency = name == at and 0.15 or 0.92
		cell.edge.Thickness = name == at and 2 or 1
	end
end
app = Phone.app("Map", function()
	app.title("Los Diablos")
	draw()
end)
local grid = make("Frame", { Size = UDim2.new(1, 0, 0, 260), BackgroundTransparency = 1 }, app.page)
for row, names in Hoods.GRID do
	for column, name in names do
		local cell = UIKit.round(make("Frame", {
			Size = UDim2.new(1 / 3, -6, 1 / 3, -6), Position = UDim2.new((column - 1) / 3, 3, (row - 1) / 3, 3), BackgroundColor3 = NOBODY,
		}, grid), 3)
		local edge = make("UIStroke", { Color = UIKit.WHITE, Transparency = 0.92, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, cell)
		UIKit.label(name, cell, {
			Size = UDim2.new(1, -8, 0, 28), Position = UDim2.fromOffset(5, 5), TextSize = 12, Font = Enum.Font.BuilderSansBold, TextYAlignment = Enum.TextYAlignment.Top,
		})
		local owner = UIKit.label("", cell, {
			Size = UDim2.new(1, -8, 0, 36), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 5, 1, -5), TextSize = 11, TextYAlignment = Enum.TextYAlignment.Bottom,
		})
		cells[name] = { frame = cell, owner = owner, edge = edge }
	end
end
UIKit.label("Hang your shoes on a block and hold it to make it yours.", app.page, {
	Size = UDim2.new(1, -8, 0, 34), Position = UDim2.fromOffset(4, 266), TextColor3 = UIKit.GREY, TextYAlignment = Enum.TextYAlignment.Top,
})

-- Somebody's taking this block ---------------------------------------------------------
local bar = make("Frame", {
	Name = "Claim", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(250, 40),
	BackgroundTransparency = 1, Visible = false,
}, UIKit.gui)
local words = UIKit.label("", bar, { TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.BuilderSansBold, TextSize = 16, TextWrapped = false })
make("UIStroke", { Color = Color3.new(), Transparency = 0.6 }, words)
local track = UIKit.round(make("Frame", {
	Size = UDim2.new(1, 0, 0, 5), Position = UDim2.fromOffset(0, 24), BackgroundColor3 = UIKit.DARK, BackgroundTransparency = 0.35,
}, bar), 3)
local fill = UIKit.round(make("Frame", { Size = UDim2.fromScale(0, 1) }, track), 3)

task.spawn(function()
	while true do
		local at = hood()
		local info = at and board:FindFirstChild(at)
		local claim = info and info:GetAttribute("Claim")
		bar.Visible = claim ~= nil
		if claim then
			local ours = info:GetAttribute("ClaimId") == mine
			words.Text = info:GetAttribute("Stopped") or ours and "Taking " .. at or claim .. " is taking " .. at
			fill.BackgroundColor3 = info:GetAttribute("Stopped") and UIKit.GREY or ours and Color3.fromRGB(126, 158, 112) or Color3.fromRGB(176, 70, 56)
			fill:TweenSize(UDim2.fromScale(info:GetAttribute("Progress") or 0, 1), Enum.EasingDirection.Out, Enum.EasingStyle.Linear, 0.5, true)
		end
		draw()
		task.wait(0.5)
	end
end)

remotes:WaitForChild("Org").OnClientEvent:Connect(function(view)
	mine = view.id
	draw()
end)

return Turf
