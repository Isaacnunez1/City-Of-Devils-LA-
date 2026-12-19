--[[
	Counter: what somebody sells (Server.Counter): the shelves in the shops, Chuy, Lefty.
	What they have is on the left with prices, what's on you is on the right, and the thing you
	picked is along the bottom, with what it does. Drag it onto your side to buy it, or out of the
	window to have it set down on the floor. Double-click buys one too. The server decides.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local UIKit = require(script.Parent.UIKit)
local Icons = require(script.Parent.Icons)
local Pockets = require(script.Parent.Pockets)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local make, kit = UIKit.make, Pockets.kit

local WIDE, TALL = 860, 520
local DARK = Color3.fromRGB(22, 22, 24)
local frame = UIKit.round(make("Frame", {
	Name = "Counter", Size = UDim2.fromOffset(WIDE, TALL), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(18, 18, 20), BackgroundTransparency = 0.02, Visible = false,
}, UIKit.gui), 14)
make("UIStroke", { Color = Color3.fromRGB(58, 59, 62), Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
UIKit.fitted(frame, WIDE, TALL, 380)
UIKit.screen(frame)

local title = UIKit.label("", frame, { Size = UDim2.new(0.5, 0, 0, 30), Position = UDim2.fromOffset(16, 10), FontFace = UIKit.BOLD, TextSize = 22, TextWrapped = false })
local purse = UIKit.label("", frame, { Size = UDim2.fromOffset(240, 30), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -60, 0, 10), FontFace = UIKit.BOLD, TextSize = 18, TextColor3 = UIKit.MONEY, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false })
local close = UIKit.button("", UIKit.DARK, frame, { Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 10) })
UIKit.edge(close)
UIKit.icon("x", close, { Size = UDim2.fromOffset(20, 20), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
close.Activated:Connect(function()
	frame.Visible = false
end)

local function side(position, size, words)
	local box = UIKit.round(make("Frame", { Size = size, Position = position, BackgroundColor3 = DARK }, frame), 8)
	make("UIStroke", { Color = UIKit.LINE, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
	local text = UIKit.label(words, box, { Size = UDim2.new(1, -20, 0, 16), Position = UDim2.fromOffset(10, 8), TextSize = 13, TextColor3 = UIKit.GREY, TextWrapped = false })
	return box, text
end
local PANEL = 104 -- the picked thing, along the bottom
local shelfBox = side(UDim2.fromOffset(16, 48), UDim2.new(0.6, -22, 1, -62 - PANEL - 8), "For sale")
local shelf = kit.grid(shelfBox, { Size = UDim2.new(1, -12, 1, -34), Position = UDim2.fromOffset(6, 28) }, UDim2.fromOffset(88, 108))
local mineBox, mineText = side(UDim2.new(0.6, 6, 0, 48), UDim2.new(0.4, -22, 1, -62 - PANEL - 8), "On you")
local mineFill = kit.bar(mineBox, { Size = UDim2.new(1, -20, 0, 5), Position = UDim2.fromOffset(10, 28) })
local mineGrid = kit.grid(mineBox, { Size = UDim2.new(1, -12, 1, -44), Position = UDim2.fromOffset(6, 40) }, UDim2.fromOffset(80, 96))

local panel = UIKit.round(make("Frame", { Size = UDim2.new(1, -32, 0, PANEL), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -14), BackgroundColor3 = DARK }, frame), 8)
make("UIStroke", { Color = UIKit.LINE, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, panel)
local well = UIKit.round(make("Frame", { Size = UDim2.fromOffset(88, 88), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = Color3.fromRGB(15, 15, 17), ClipsDescendants = true }, panel), 6)
local name = UIKit.label("", panel, { Size = UDim2.new(1, -440, 0, 24), Position = UDim2.fromOffset(108, 8), FontFace = UIKit.BOLD, TextSize = 19, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
local note = UIKit.label("", panel, { Size = UDim2.new(1, -440, 0, 38), Position = UDim2.fromOffset(108, 33), TextSize = 14, TextYAlignment = Enum.TextYAlignment.Top })
local facts = UIKit.label("", panel, { Size = UDim2.new(1, -440, 0, 18), Position = UDim2.fromOffset(108, 76), TextSize = 13, TextColor3 = UIKit.GREY, TextWrapped = false })
local buttons = make("Frame", { Size = UDim2.fromOffset(312, 88), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), BackgroundTransparency = 1 }, panel)
make("UIGridLayout", { CellSize = UDim2.fromOffset(152, 40), CellPadding = UDim2.fromOffset(8, 8), HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, buttons)

local open -- what the server last said
local picked -- the kind you picked
local tapped = { kind = nil, at = 0 }
local draw

local function buy(kind, n, floor)
	Remotes.CounterBuy:FireServer(kind, n, floor == true)
end

-- What it does, in a few words: the note, and what food and drink give you.
local function about(def)
	local use, parts = def.Use, {}
	if use and use.Food then
		table.insert(parts, "Hunger +" .. use.Food)
	end
	if use and use.Water then
		table.insert(parts, "Thirst +" .. use.Water)
	end
	if use and use.Heal then
		table.insert(parts, "Health +" .. use.Heal)
	end
	if def.Kind == "Weapon" and not def.Melee then
		table.insert(parts, def.Mag .. " in the magazine")
	end
	if def.Kind == "Machine" then
		table.insert(parts, "You set it up at your place")
	end
	if def.Weight then
		table.insert(parts, ("%g lb"):format(def.Weight))
	end
	return table.concat(parts, "  ·  ")
end

local function showPanel(item)
	for _, child in well:GetChildren() do
		if child:IsA("ViewportFrame") or child:IsA("ImageLabel") then
			child:Destroy()
		end
	end
	UIKit.clear(buttons)
	local def = item and Items[item.K]
	if open.Sell then
		UIKit.button(open.Sell, UIKit.GREEN, buttons, { LayoutOrder = 3, TextSize = 14 }).Activated:Connect(function()
			Remotes.CounterSell:FireServer()
		end)
	end
	if not def then
		name.Text = UIKit.touch() and "Tap something to see what it is" or "Pick something to see what it is"
		note.Text, facts.Text = "Drag it to your side to buy it. Drag it out of the window to have it set on the floor.", ""
		return
	end
	Icons.show(item.K, well, { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4) })
	name.Text = def.Name .. "   " .. UIKit.money(item.Price)
	note.Text, facts.Text = def.Note or "", about(def)
	if item.Left == 0 then
		facts.Text = "None left today"
		return
	end
	UIKit.button("Buy  " .. UIKit.money(item.Price), UIKit.BLUE, buttons, { LayoutOrder = 1, TextSize = 15 }).Activated:Connect(function()
		buy(item.K, 1)
	end)
	if def.Kind == "Good" and (item.Left or 5) >= 5 then
		UIKit.button("Buy 5  " .. UIKit.money(item.Price * 5), UIKit.PANEL, buttons, { LayoutOrder = 2, TextSize = 15 }).Activated:Connect(function()
			buy(item.K, 5)
		end)
	end
	UIKit.button("On the floor", UIKit.PANEL, buttons, { LayoutOrder = 4, TextSize = 15 }).Activated:Connect(function()
		buy(item.K, 1, true)
	end)
end

draw = function()
	if not open or not frame.Visible then
		return
	end
	local cash = Pockets.cash()
	purse.Text = UIKit.money(cash)
	kit.setWeight(mineText, mineFill, Pockets.load(), Config.CarryLimit, "On you: ")
	local scroll, scrollMine = shelf.CanvasPosition, mineGrid.CanvasPosition
	UIKit.clear(shelf)
	local found
	for i, item in open.List do
		local def = Items[item.K]
		if item.K == picked then
			found = item
		end
		local info = { key = item.K, kind = item.K, name = def.Name, what = "sale", tag = item.Left == 0 and "Out" or UIKit.money(item.Price), tagColor = (item.Left == 0 or item.Price > cash) and UIKit.GREY or UIKit.MONEY, badge = item.Need and "You need this" or item.Left == 1 and "Last one" or nil }
		local button = kit.tile(shelf, i, info, item.K == picked)
		button.Activated:Connect(function()
			if tapped.kind == item.K and os.clock() - tapped.at < 0.4 then
				tapped = { kind = nil, at = 0 }
				buy(item.K, 1)
				return
			end
			tapped = { kind = item.K, at = os.clock() }
			if picked ~= item.K then
				picked = item.K
				draw()
			end
		end)
		kit.drag(button, info, function(at)
			if kit.inside(mineBox, at) then
				buy(item.K, 1)
			elseif not kit.inside(frame, at) then
				buy(item.K, 1, true)
			end
		end, function(at)
			return kit.inside(mineBox, at) and "Buy it" or not kit.inside(frame, at) and "Set it on the floor" or ""
		end)
	end
	UIKit.clear(mineGrid)
	local list = kit.mine(true)
	for i, info in list do
		local button = kit.tile(mineGrid, i, info, false)
		kit.drag(button, info, function(at)
			if kit.inside(shelfBox, at) and info.kind == "Can" and open.Sell then
				Remotes.CounterSell:FireServer()
			elseif not kit.inside(frame, at) and not info.duty then
				Remotes.Drop:FireServer(info.key, info.count or info.amount or 1)
			end
		end, function(at)
			return kit.inside(shelfBox, at) and (info.kind == "Can" and open.Sell or "") or not kit.inside(frame, at) and "Drop it" or ""
		end)
	end
	if #list == 0 then
		kit.empty(mineGrid, "Nothing on you.")
	end
	task.defer(function()
		shelf.CanvasPosition, mineGrid.CanvasPosition = scroll, scrollMine
	end)
	showPanel(found)
end

Remotes:WaitForChild("Counter").OnClientEvent:Connect(function(view, fresh)
	if not fresh and not frame.Visible then
		return
	end
	open = view
	if fresh then
		picked = nil
		shelf.CanvasPosition = Vector2.zero
		for _, item in view.List do -- what Nene sent you for is already picked
			if item.Need then
				picked = item.K
				break
			end
		end
		title.Text = view.Title
		frame.Visible = true
	end
	draw()
end)

local waiting = false
local function later()
	if waiting or not frame.Visible then
		return
	end
	waiting = true
	task.defer(function()
		waiting = false
		draw()
	end)
end
for _, attribute in { "Pocket", "BagCash", "Load" } do
	player:GetAttributeChangedSignal(attribute):Connect(later)
end
Pockets.changed:Connect(later)

-- walking off ends it
task.spawn(function()
	while true do
		task.wait(0.4)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if frame.Visible and (not root or (root.Position - open.At).Magnitude > 14) then
			frame.Visible = false
		end
	end
end)

return {}
