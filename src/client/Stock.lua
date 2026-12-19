--[[
	Stock: what's on the shelf in front of you, and your closet. Buying something
	to wear puts it on right away, and the camera turns around so you can see yourself.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Stock = require(Shared.Stock)
local Threads = require(Shared.Threads)
local Facing = require(script.Parent.Facing)
local UIKit = require(script.Parent.UIKit)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local module = { own = {}, wear = {} }
local changed = Instance.new("BindableEvent")
module.changed = changed.Event

local frame, body, _, title = UIKit.window("", 330, 360, 270)
frame.AnchorPoint, frame.Position = Vector2.new(1, 0.5), UDim2.new(1, -24, 0.5, 0) -- off to the side, so you can see yourself
local purse = UIKit.label("", body, { TextColor3 = UIKit.GREY, TextSize = 13, Size = UDim2.new(1, 0, 0, 16) })
local list = UIKit.list(body, { Size = UDim2.new(1, 0, 1, -22), Position = UDim2.fromOffset(0, 22) })
local grid = UIKit.grid(body, { Size = UDim2.new(1, 0, 1, -22), Position = UDim2.fromOffset(0, 22), Visible = false }) -- clothes and haircuts
local function count() -- what you can spend, and how much more you can carry
	local me = Players.LocalPlayer
	purse.Text = ("You have %s  ·  carrying %.0f of %d lb"):format(UIKit.money((me:GetAttribute("Pocket") or 0) + (me:GetAttribute("BagCash") or 0)), me:GetAttribute("Load") or 0, Config.CarryLimit)
end
for _, name in { "Pocket", "BagCash", "Load" } do
	Players.LocalPlayer:GetAttributeChangedSignal(name):Connect(count)
end
local open, from, tags = nil, nil, {} -- tags[id] = { price today, how many are left }

-- The catalog already has a photo of everything you can wear.
function module.photo(picture, item)
	local part = item.Parts[1]
	if part then
		UIKit.make("ImageLabel", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Fit, ImageColor3 = item.Tint or Color3.new(1, 1, 1),
			Image = ("rbxthumb://type=Asset&id=%d&w=150&h=150"):format(part[1]),
		}, picture)
	elseif item.Hands then -- a pair of gloves, flat on the table
		for i, x in { 0.31, 0.69 } do
			local palm = UIKit.round(UIKit.make("Frame", { BackgroundColor3 = item.Hands, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.62), Size = UDim2.fromScale(0.25, 0.4) }, picture), 6)
			for n = 0, 3 do
				UIKit.round(UIKit.make("Frame", { BackgroundColor3 = item.Hands, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(n * 0.26, 0.2), Size = UDim2.fromScale(0.22, (n == 0 or n == 3) and 0.6 or 0.75) }, palm), 4)
			end
			UIKit.round(UIKit.make("Frame", { BackgroundColor3 = item.Hands, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(i == 1 and 1.12 or -0.12, 0.42), Rotation = i == 1 and 28 or -28, Size = UDim2.fromScale(0.26, 0.5) }, palm), 4)
			UIKit.make("UIStroke", { Color = item.Hands:Lerp(Color3.new(1, 1, 1), 0.25), Thickness = 1 }, palm)
		end
	else
		UIKit.icon(item.Slot == "Hair" and "person" or "horns", picture, { Size = UDim2.fromOffset(44, 44), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ImageColor3 = UIKit.GREY })
	end
end

local function drawWear(wear)
	local at = grid.CanvasPosition
	UIKit.clear(grid)
	for i, id in wear do
		local item = Threads.Items[id]
		local price, left = item.Price, nil
		if tags[id] then
			price, left = tags[id][1], tags[id][2]
		end
		local on = module.wear[item.Slot] == id
		local mine = item.Slot ~= "Hair" and module.own[id]
		local out = left == 0 and not mine and not on
		local picture = UIKit.tile(grid, i, item.Name, on, nil, function()
			if mine then
				Remotes.ClosetWear:FireServer(id) -- again takes it off
			elseif not on and not out then
				Remotes.StockBuy:FireServer(open, id)
			end
		end)
		module.photo(picture, item)
		if item.Holds then -- a bag: how much more you carry with it
			UIKit.label("+" .. item.Holds .. " lb", picture, { Size = UDim2.new(1, -8, 0, 16), Position = UDim2.fromOffset(5, 3), FontFace = UIKit.BOLD, TextSize = 13, TextColor3 = UIKit.HOT, TextWrapped = false, ZIndex = 3 })
		end
		local tag = UIKit.round(UIKit.label(on and "Got it on" or mine and "In your pocket" or out and "None left" or left == 1 and "Last one  $" .. price or "$" .. price, picture, {
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 18), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -3, 1, -3), ZIndex = 3,
			BackgroundColor3 = UIKit.DARK, BackgroundTransparency = 0.15, FontFace = UIKit.BOLD, TextSize = 13, TextWrapped = false, TextColor3 = (on or mine or out) and UIKit.GREY or UIKit.WHITE,
		}), 3)
		UIKit.make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5) }, tag)
	end
	task.defer(function()
		grid.CanvasPosition = at
	end)
end

local function draw()
	if not open then
		return
	end
	local stock = Stock[open]
	list.Visible, grid.Visible = stock.Wear == nil, stock.Wear ~= nil
	if stock.Wear then
		drawWear(stock.Wear)
		return
	end
	UIKit.clear(list)
	for i, id in stock.Items do
		local def = Items[id]
		local price, left = def.Price, nil
		if tags[id] then
			price, left = tags[id][1], tags[id][2]
		end
		local note = left == 0 and "None left today" or left == 1 and "Last one" or def.Note
		local line = UIKit.round(UIKit.make("Frame", {
			Size = UDim2.new(1, -8, 0, note and 48 or 40), BackgroundColor3 = UIKit.PANEL, LayoutOrder = i,
		}, list))
		UIKit.label(def.Name, line, {
			Size = UDim2.new(1, -100, 0, note and 20 or 40), Position = UDim2.fromOffset(10, note and 5 or 0),
			FontFace = UIKit.BOLD, TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false,
		})
		if note then
			UIKit.label(note, line, {
				Size = UDim2.new(1, -100, 0, 16), Position = UDim2.fromOffset(10, 26),
				TextColor3 = UIKit.GREY, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false,
			})
		end
		UIKit.button(left == 0 and "Out" or "$" .. price, left == 0 and UIKit.PANEL or UIKit.BLUE, line, {
			Size = UDim2.fromOffset(78, 30), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0),
		}).Activated:Connect(function()
			if left ~= 0 then
				Remotes.StockBuy:FireServer(open, id)
			end
		end)
	end
end

Remotes:WaitForChild("Closet").OnClientEvent:Connect(function(own, wear)
	module.own, module.wear = own, wear
	draw()
	changed:Fire()
end)
Remotes:WaitForChild("StockOpen").OnClientEvent:Connect(function(name, position, now)
	if not position then -- just what's left on the one you're looking at
		if open == name then
			tags = now
			draw()
		end
		return
	end
	open, from, tags = name, position, now or {}
	local stock = Stock[name]
	title.Text = stock.Name
	grid.CanvasPosition = Vector2.zero
	frame.Size = stock.Wear and UDim2.fromOffset(372, math.min(82 + math.ceil(#stock.Wear / 3) * 134, 450)) or UDim2.fromOffset(330, math.min(82 + #stock.Items * 54, 400))
	count()
	frame.Visible = true
	draw()
	if stock.Wear then
		local slot = Threads.Items[stock.Wear[1]].Slot
		Facing.start(frame, function()
			return slot == "Hair" or slot == "Chain" or slot == "Hat"
		end)
	end
end)
frame:GetPropertyChangedSignal("Visible"):Connect(function()
	if not frame.Visible then
		open = nil
	end
end)

task.spawn(function() -- walking off
	while true do
		task.wait(0.4)
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if open and (not root or (root.Position - from).Magnitude > 13) then
			frame.Visible = false
		end
	end
end)

return module
