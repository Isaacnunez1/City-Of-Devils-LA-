--[[
	Labels: small signs floating in the world. "ATM" over the cash machines when
	you're close, and the blue tag over new players nobody can hurt yet.
	To label something else, give the part the tag `Labelled` and an attribute `Label`.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local me = Players.LocalPlayer
local holder = make("ScreenGui", { Name = "Labels", ResetOnSpawn = false, Enabled = true }, me:WaitForChild("PlayerGui"))
local BLUE = Color3.fromRGB(90, 178, 240)

-- A card with a little arrow under it, over `adornee`.
local function sign(adornee, text, up, reach, color, icon)
	local gui = make("BillboardGui", { Adornee = adornee, Size = UDim2.fromOffset(240, 52), StudsOffsetWorldSpace = Vector3.new(0, up, 0), SizeOffset = Vector2.new(0, 0.5), MaxDistance = reach, LightInfluence = 0, AlwaysOnTop = true }, holder)
	local card = UIKit.card(gui, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X })
	card.Edge.Color, card.Edge.Transparency = color, 0.15
	make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, card)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, card)
	if icon then
		UIKit.icon(icon, card, { Size = UDim2.fromOffset(18, 18), ImageColor3 = color, LayoutOrder = 1 })
	end
	UIKit.label(text, card, { Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false, FontFace = UIKit.BOLD, TextSize = 16, LayoutOrder = 2 })
	UIKit.icon("down", gui, { Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 33), ImageColor3 = color })
	return gui
end

-- Things ------------------------------------------------------------------------------
local things = {}
local function add(part)
	if not things[part] and part:IsA("BasePart") then
		things[part] = sign(part, part:GetAttribute("Label") or part.Name, part.Size.Y / 2 + 0.5, 75, UIKit.WHITE)
	end
end
local function drop(part)
	if things[part] then
		things[part]:Destroy()
		things[part] = nil
	end
end
CollectionService:GetInstanceAddedSignal("Labelled"):Connect(add)
CollectionService:GetInstanceRemovedSignal("Labelled"):Connect(drop)
for _, part in CollectionService:GetTagged("Labelled") do
	add(part)
end
local function atm(part)
	if part.Name == "ATM" then
		add(part)
	end
end
workspace.ChildAdded:Connect(atm)
workspace.ChildRemoved:Connect(drop)
for _, part in workspace:GetChildren() do
	atm(part)
end

-- New players ------------------------------------------------------------------------------
local tags = {}
local function tag(player)
	if tags[player] then
		tags[player]:Destroy()
		tags[player] = nil
	end
	local head = player.Character and player.Character:FindFirstChild("Head")
	if head and player:GetAttribute("Protected") then
		local gui = sign(head, "New player · protected", 1.1, 45, BLUE, "shield")
		gui.AlwaysOnTop = false
		tags[player] = gui
		if player == me then -- you only need to read it once
			task.delay(12, function()
				gui:Destroy()
			end)
		end
	end
end
local function watch(player)
	player:GetAttributeChangedSignal("Protected"):Connect(function()
		tag(player)
	end)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Head", 10)
		tag(player)
	end)
	tag(player)
end
Players.PlayerAdded:Connect(watch)
Players.PlayerRemoving:Connect(function(player)
	if tags[player] then
		tags[player]:Destroy()
		tags[player] = nil
	end
end)
for _, player in Players:GetPlayers() do
	watch(player)
end

return {}
