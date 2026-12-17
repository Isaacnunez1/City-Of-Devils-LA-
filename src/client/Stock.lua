--[[
	Stock: what's on the shelf in front of you, and your closet. Buying something
	to wear puts it on right away, so you can see it on yourself.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local Stock = require(Shared.Stock)
local Threads = require(Shared.Threads)
local UIKit = require(script.Parent.UIKit)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local module = { own = {}, wear = {} }
local changed = Instance.new("BindableEvent")
module.changed = changed.Event

local frame, body, _, title = UIKit.window("", 330, 360)
frame.AnchorPoint, frame.Position = Vector2.new(1, 0.5), UDim2.new(1, -24, 0.5, 0) -- off to the side, so you can see yourself
local list = UIKit.list(body)
local open, from, tags = nil, nil, {} -- tags[id] = { price today, how many are left }

local function draw()
	if not open then
		return
	end
	UIKit.clear(list)
	local stock = Stock[open]
	for i, id in stock.Items or stock.Wear do
		local def = stock.Items and Items[id] or Threads.Items[id]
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
			Font = Enum.Font.BuilderSansBold, TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false,
		})
		if note then
			UIKit.label(note, line, {
				Size = UDim2.new(1, -100, 0, 16), Position = UDim2.fromOffset(10, 26),
				TextColor3 = UIKit.GREY, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false,
			})
		end
		local on = def.Slot and module.wear[def.Slot] == id
		local mine = def.Slot and def.Slot ~= "Hair" and module.own[id]
		UIKit.button(on and "Got it on" or mine and "Wear" or left == 0 and "Out" or "$" .. price, (on or left == 0 and not mine) and UIKit.PANEL or mine and UIKit.GREEN or UIKit.BLUE, line, {
			Size = UDim2.fromOffset(78, 30), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0),
		}).Activated:Connect(function()
			if on or left == 0 and not mine then
				return
			elseif mine then
				Remotes.ClosetWear:FireServer(id)
			else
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
	title.Text = Stock[name].Name
	frame.Size = UDim2.fromOffset(330, math.min(60 + #(Stock[name].Items or Stock[name].Wear) * 54, 380))
	frame.Visible = true
	draw()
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
