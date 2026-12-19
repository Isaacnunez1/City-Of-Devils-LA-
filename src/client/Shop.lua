--[[
	Shop: what the supplier has, and what he pays for your cans.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Goods = require(Shared.Goods)
local UIKit = require(script.Parent.UIKit)
local Pockets = require(script.Parent.Pockets)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local frame, body = UIKit.window("Chuy", 400, 440, 290)
local carrying = UIKit.label("", body, { TextColor3 = UIKit.GREY, TextSize = 13, Size = UDim2.new(1, 0, 0, 16) })
local list = UIKit.list(body, { Size = UDim2.new(1, 0, 1, -70), Position = UDim2.fromOffset(0, 22) })
local sell = UIKit.button("", UIKit.GREEN, body, {
	Size = UDim2.new(1, 0, 0, 38),
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
})
sell.Activated:Connect(function()
	Remotes.ShopSell:FireServer()
end)

local lines = {}
for i, kind in Config.SupplierStock do
	local def = Items[kind]
	local line = UIKit.round(UIKit.make("Frame", {
		Size = UDim2.new(1, -8, 0, 48),
		BackgroundColor3 = UIKit.PANEL,
		LayoutOrder = i,
	}, list))
	lines[kind] = { row = line, order = i }
	UIKit.label(def.Name, line, {
		Size = UDim2.new(1, -110, 0, 20), Position = UDim2.fromOffset(10, 5),
		FontFace = UIKit.BOLD, TextSize = 15,
	})
	lines[kind].note = UIKit.label(def.Note or "", line, {
		Size = UDim2.new(1, -110, 0, 16), Position = UDim2.fromOffset(10, 26),
		TextColor3 = UIKit.GREY, TextSize = 13, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false,
	})
	UIKit.button("$" .. def.Price, UIKit.BLUE, line, {
		Size = UDim2.fromOffset(78, 32), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0),
	}).Activated:Connect(function()
		Remotes.ShopBuy:FireServer(kind)
	end)
end

-- The step Nene has you on, and what it takes: those lines say so until you have one.
local NEED = { gear = { "Pot", "Soil", "Seeds" }, plant = { "Pot", "Soil", "Seeds" }, press = { "Press", "CanningBench", "EmptyCan" }, cans = { "EmptyCan" } }
local function mark()
	local need = NEED[Players.LocalPlayer:GetAttribute("Story") or ""] or {}
	for kind, line in lines do
		local wanted = table.find(need, kind) ~= nil and Goods.count(Pockets.goods, kind) == 0
		line.note.Text = (wanted and "You need this now  ·  " or "") .. (Items[kind].Note or "")
		line.note.TextColor3 = wanted and UIKit.WHITE or UIKit.GREY
	end
end

local function weigh()
	mark()
	carrying.Text = ("You have %s  ·  carrying %.0f of %d lb"):format(UIKit.money(Pockets.cash()), Pockets.load(), Config.CarryLimit)
end
for _, name in { "Pocket", "BagCash" } do
	Players.LocalPlayer:GetAttributeChangedSignal(name):Connect(weigh)
end
Pockets.changed:Connect(weigh)

Remotes:WaitForChild("ShopOpen").OnClientEvent:Connect(function(total, count)
	local new = Players.LocalPlayer:GetAttribute("Story") ~= nil -- their first hour (Server.Primer): just the starter gear
	local need = NEED[Players.LocalPlayer:GetAttribute("Story") or ""] or {}
	for kind, line in lines do
		local at = table.find(Config.StarterGear, kind)
		line.row.Visible = not new or at ~= nil
		line.row.LayoutOrder = table.find(need, kind) or 10 + (new and at or line.order) -- what they came for is at the top
	end
	list.CanvasPosition = Vector2.zero
	sell.Visible = count > 0
	list.Size = UDim2.new(1, 0, 1, count > 0 and -70 or -22)
	sell.Text = ("Sell %d %s for $%d"):format(count, count == 1 and "can" or "cans", total)
	weigh()
	frame.Visible = true
end)

-- walking off ends the conversation
task.spawn(function()
	local player = Players.LocalPlayer
	local from
	while true do
		task.wait(0.4)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if frame.Visible and root then
			from = from or root.Position
			if (root.Position - from).Magnitude > 10 then
				frame.Visible = false
			end
		else
			from = nil
		end
	end
end)

return {}
