--[[
	Pockets: what you're carrying (G key), and the window for trunks, shelves,
	stashes and boxes. Everything is a picture tile (Client.Icons). Between your
	pockets and a store you can drag a tile across, double-click it, or pick it and
	press a button (that's the way on a phone). Dragging a tile out of the pockets
	window puts it on the ground (Server.Drops). A backpack has its own half of the window (Pockets.parts.Pack,
	keys start with "bp:"), and a crate in your arms is the thing with the key "Box" (Server.Crates). The server owns all of it; this only draws.
	Cash in your pockets is player attribute Pocket; a duffel bag in your left hand is BagCash.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Fitness = require(Shared.Fitness)
local Items = require(Shared.Items)
local Goods = require(Shared.Goods)
local Threads = require(Shared.Threads)
local UIKit = require(script.Parent.UIKit)
local Icons = require(script.Parent.Icons)
local Stock = require(script.Parent.Stock)

local make = UIKit.make
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local StoreMove = Remotes:WaitForChild("StoreMove")
local Drop = Remotes:WaitForChild("Drop")

local player = Players.LocalPlayer
local Pockets = { goods = {}, parts = { Pockets = {} } } -- goods = all of it together, parts = where each thing is
local changed = Instance.new("BindableEvent")
Pockets.changed = changed.Event -- other modules listen for new contents

require(script.Parent.Prompts).idle = function(prompt) -- a press when you have no pods on you (Server.Machines sets Takes)
	local takes = prompt.Parent and prompt.Parent:GetAttribute("Takes")
	if not takes then
		return false
	end
	for _, kind in takes:split("|") do
		if Goods.count(Pockets.goods, kind) > 0 then
			return false
		end
	end
	return true
end

local CARD = Color3.fromRGB(27, 28, 30)
local WELL = Color3.fromRGB(15, 15, 17)

function Pockets.cash() -- pockets and the duffel
	return (player:GetAttribute("Pocket") or 0) + (player:GetAttribute("BagCash") or 0)
end
function Pockets.load() -- everything on you: goods, guns and cash
	return player:GetAttribute("Load") or Goods.weight(Pockets.goods)
end

local function bar(parent, props)
	local back = UIKit.round(make("Frame", { Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = UIKit.PANEL, BorderSizePixel = 0 }, parent), 2)
	for key, value in props or {} do
		back[key] = value
	end
	return UIKit.round(make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = UIKit.GREY, BorderSizePixel = 0 }, back), 2)
end

local function setWeight(label, fill, weight, limit, prefix)
	label.Text = (prefix or "") .. ("%.0f of %d lb"):format(weight, limit)
	fill.Size = UDim2.fromScale(math.clamp(weight / math.max(limit, 1), 0, 1), 1)
	fill.BackgroundColor3 = weight > limit * 0.85 and UIKit.RED or UIKit.GREY
end

local function short(n)
	if n >= 10000 then
		return ("$%.0fk"):format(n / 1000)
	elseif n >= 1000 then
		return ("$%.1fk"):format(n / 1000):gsub("%.0k", "k")
	end
	return "$" .. math.floor(n)
end

-- What's on you, as things to draw: { key, kind, name, count, tag, note, pounds, what }
-- what = "goods" | "gun" | "cash" | "bag" | "pack" (the backpack itself)
local function goodsInfo(entry, key)
	local def = Items[entry.K]
	local mag = def and def.MagFor ~= nil
	return { key = key or Goods.key(entry), kind = entry.K, name = Goods.name(entry), count = entry.N, octane = not mag and entry.Q or nil, badge = mag and entry.Q .. " rds" or nil,
		what = "goods", entry = entry, pounds = def and def.Weight, note = def and def.Note }
end
local function packInfo(entry) -- one that's off your back, in a trunk
	return { key = Goods.key(entry), kind = "Pack", name = Goods.name(entry), what = "pack", pounds = Goods.weight({ entry }), tag = ("%.0f lb"):format(Goods.weight({ entry })) }
end
local function inPack() -- what's in the bag on your back
	local list = {}
	for _, entry in Pockets.parts.Pack or {} do
		local info = goodsInfo(entry, "bp:" .. Goods.key(entry))
		table.insert(list, info)
	end
	return list
end
local function mine(everything) -- everything = the bag and what's in it too
	local list = {}
	local box = Pockets.parts.Box
	if box then
		local info = goodsInfo(box, "Box")
		info.badge, info.octane, info.note = "In your arms", nil, "A crate. It goes in a trunk, on the floor, or right where you set it up."
		table.insert(list, info)
	end
	local pocket = player:GetAttribute("Pocket") or 0
	if pocket > 0 then
		table.insert(list, { key = "Cash", kind = "Cash", name = "Cash", amount = pocket, tag = short(pocket), what = "cash",
			note = "Pockets hold up to " .. UIKit.money(Config.Duffel.Pocket) .. ". Slide to pick how much rides in the duffel." })
	end
	local bag = player:GetAttribute("BagCash")
	if bag then
		table.insert(list, { key = "Duffel", kind = "Duffel", name = "Duffel bag", amount = bag, tag = short(bag), what = "bag",
			note = "In your left hand. Heavy: it slows you down, and you shoot one-handed.", pounds = player:GetAttribute("Bag") })
	end
	for _, where in { player.Character, player:FindFirstChild("Backpack") } do
		for _, tool in where and where:GetChildren() or {} do
			local id = tool:IsA("Tool") and tool:GetAttribute("IsWeapon") and tool:GetAttribute("WeaponId")
			if id then
				local kind = tool:GetAttribute("Kind")
				local def = Items[kind]
				local melee = def and def.Melee
				table.insert(list, { key = "Gun:" .. id, kind = kind, name = def and def.Name or kind, what = "gun", duty = tostring(id):find("^duty%-") ~= nil,
					tag = not melee and tostring(tool:GetAttribute("Mag") or 0) .. " rds" or nil, pounds = def and def.Weight, note = def and def.Note })
			end
		end
	end
	for _, entry in Pockets.parts.Pockets do
		table.insert(list, goodsInfo(entry))
	end
	if everything and Pockets.parts.Pack then
		for _, info in inPack() do
			info.badge = "In your bag"
			info.octane = nil
			table.insert(list, info)
		end
		local pounds = Items.Pack.Weight + Goods.weight(Pockets.parts.Pack)
		table.insert(list, { key = "Pack", kind = "Pack", name = "Your bag", what = "pack", pounds = pounds, tag = ("%.0f lb"):format(pounds) })
	end
	return list
end

-- One tile: picture, count, octane, name. Returns the button.
local function tile(grid, order, info, selected)
	local button = UIKit.round(make("TextButton", {
		Name = info.key, Text = "", AutoButtonColor = false, BackgroundColor3 = CARD, LayoutOrder = order,
	}, grid), 7)
	make("UIStroke", { Name = "Edge", Color = selected and UIKit.HOT or UIKit.LINE, Transparency = selected and 0 or 0.55, Thickness = selected and 2 or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	local well = UIKit.round(make("Frame", { Name = "Picture", BackgroundColor3 = WELL, Size = UDim2.new(1, -8, 1, -30), Position = UDim2.fromOffset(4, 4), ClipsDescendants = true }, button), 5)
	Icons.show(info.kind, well, { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4) })
	if info.count and info.count > 1 then
		UIKit.label("x" .. info.count, well, {
			Size = UDim2.fromOffset(44, 18), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -2), TextXAlignment = Enum.TextXAlignment.Right,
			FontFace = UIKit.BOLD, TextSize = 15, TextWrapped = false,
		})
	end
	if info.badge then
		UIKit.label(info.badge, well, { Size = UDim2.new(1, -8, 0, 14), Position = UDim2.fromOffset(5, 2), TextSize = 11, FontFace = UIKit.BOLD, TextColor3 = UIKit.HOT, TextWrapped = false })
	end
	if info.tag then
		UIKit.label(info.tag, well, {
			Size = UDim2.fromOffset(70, 18), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -2), TextXAlignment = Enum.TextXAlignment.Right,
			FontFace = UIKit.BOLD, TextSize = 14, TextWrapped = false, TextColor3 = info.tagColor or (info.what == "cash" or info.what == "bag") and UIKit.MONEY or UIKit.WHITE,
		})
	end
	if info.octane then
		local chip = UIKit.round(make("Frame", { Size = UDim2.fromOffset(30, 16), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = UIKit.HOT, BackgroundTransparency = 0.15 }, well), 3)
		UIKit.label(tostring(info.octane), chip, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, FontFace = UIKit.BOLD, TextSize = 12, TextWrapped = false })
	end
	local plain = info.what == "goods" and Items[info.kind] and Items[info.kind].Name or info.name
	UIKit.label(plain, button, {
		Size = UDim2.new(1, -8, 0, 22), Position = UDim2.new(0, 4, 1, -24), TextSize = 12, FontFace = UIKit.MEDIUM,
		TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, TextColor3 = UIKit.GREY,
	})
	return button
end

local function grid(parent, props, cell)
	local scroll = make("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarImageColor3 = UIKit.LINE,
	}, parent)
	for key, value in props do
		scroll[key] = value
	end
	make("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3), PaddingBottom = UDim.new(0, 4), PaddingRight = UDim.new(0, 6) }, scroll)
	make("UIGridLayout", { CellSize = cell or UDim2.fromOffset(86, 100), CellPadding = UDim2.fromOffset(7, 7), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	return scroll
end

local function empty(parent, text)
	UIKit.label(text, parent, { Size = UDim2.fromOffset(240, 30), TextColor3 = UIKit.GREY, LayoutOrder = 999 })
end

local function inside(object, at)
	local p, s = object.AbsolutePosition, object.AbsoluteSize
	return at.X >= p.X and at.X <= p.X + s.X and at.Y >= p.Y and at.Y <= p.Y + s.Y
end

-- Dragging -------------------------------------------------------------------------
-- A copy of the picture follows the pointer; where you let go decides what happens.
local drag = nil -- { info, from, start, ghost, input, onDrop(at), hint(at) -> text }
local ghost = UIKit.round(make("Frame", {
	Name = "DragGhost", Size = UDim2.fromOffset(78, 78), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = CARD, BackgroundTransparency = 0.15, Visible = false, ZIndex = 50,
}, UIKit.gui), 8)
make("UIStroke", { Color = UIKit.HOT, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, ghost)
local ghostHint = UIKit.label("", ghost, {
	Size = UDim2.fromOffset(160, 18), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -5), TextXAlignment = Enum.TextXAlignment.Center,
	FontFace = UIKit.BOLD, TextSize = 14, TextWrapped = false, ZIndex = 51,
})
make("UIStroke", { Color = WELL, Thickness = 1.5 }, ghostHint)

local function startDrag(button, info, onDrop, hint, ready) -- ready() -> false: nothing there to drag (Client.Hotbar)
	button.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch or ready and not ready() then
			return
		end
		drag = { info = info, start = input.Position, button = button, onDrop = onDrop, hint = hint, moving = false, input = input }
	end)
end

UserInputService.InputChanged:Connect(function(input)
	if not drag then
		return
	end
	local touch = input.UserInputType == Enum.UserInputType.Touch
	if input.UserInputType ~= Enum.UserInputType.MouseMovement and not (touch and input == drag.input) then
		return
	end
	local at = Vector2.new(input.Position.X, input.Position.Y)
	if not drag.moving then
		local start = Vector2.new(drag.start.X, drag.start.Y)
		if (at - start).Magnitude < 10 then
			return
		end
		drag.moving = true
		for _, child in ghost:GetChildren() do
			if child:IsA("ViewportFrame") or child:IsA("ImageLabel") then
				child:Destroy()
			end
		end
		Icons.show(drag.info.kind, ghost, { Size = UDim2.new(1, -10, 1, -10), Position = UDim2.fromOffset(5, 5), ZIndex = 50 })
		ghost.Visible = true
		local scroll = drag.button.Parent
		if scroll:IsA("ScrollingFrame") then
			drag.scroll = scroll
			scroll.ScrollingEnabled = false
		end
	end
	ghost.Position = UDim2.fromOffset(at.X, at.Y)
	ghostHint.Text = drag.hint and drag.hint(at) or ""
end)

UserInputService.InputEnded:Connect(function(input)
	if not drag then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input ~= drag.input then
		return
	end
	local was = drag
	drag = nil
	ghost.Visible = false
	if was.scroll then
		was.scroll.ScrollingEnabled = true
	end
	if was.moving then
		was.onDrop(Vector2.new(input.Position.X, input.Position.Y))
	end
end)

-- A knob you slide. fn(far) while it moves (0 = all the way left, 1 = right), done() when you let go.
-- Returns set(far), which moves the knob.
local held = nil -- { input, track, fn, done }: the one under your finger
local function slider(parent, props, fn, done)
	local track = make("TextButton", { Name = "Track", Text = "", AutoButtonColor = false, BackgroundTransparency = 1 }, parent)
	for key, value in props do
		track[key] = value
	end
	local rail = UIKit.round(make("Frame", { Size = UDim2.new(1, 0, 0, 6), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = UIKit.LINE, BorderSizePixel = 0 }, track), 3)
	local filled = UIKit.round(make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = UIKit.HOT, BorderSizePixel = 0 }, rail), 3)
	local knob = UIKit.round(make("Frame", { Size = UDim2.fromOffset(18, 18), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = UIKit.WHITE }, track), 9)
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			held = { input = input, track = track, fn = fn, done = done }
			fn(math.clamp((input.Position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1))
		end
	end)
	return function(far)
		knob.Position, filled.Size = UDim2.fromScale(far, 0.5), UDim2.fromScale(far, 1)
	end
end
UserInputService.InputChanged:Connect(function(input)
	if held and (input == held.input or held.input.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement) then
		held.fn(math.clamp((input.Position.X - held.track.AbsolutePosition.X) / math.max(held.track.AbsoluteSize.X, 1), 0, 1))
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if held and (input == held.input or input.UserInputType == Enum.UserInputType.MouseButton1) then
		local was = held
		held = nil
		if was.done then
			was.done()
		end
	end
end)

-- Round numbers on the way from nothing to all of it.
local function rounded(amount, most)
	if amount <= 0 or amount >= most then
		return math.clamp(amount, 0, most)
	end
	local step = most > 5000 and 500 or most > 1000 and 100 or most > 200 and 20 or 1
	return math.min(math.round(amount / step) * step, most)
end

-- For the window where you buy things (Client.Counter).
Pockets.kit = { tile = tile, grid = grid, drag = startDrag, inside = inside, mine = mine, bar = bar, setWeight = setWeight, empty = empty }

-- Pockets window ----------------------------------------------------------------------
local WIDE, TALL = 660, 450
local frame = UIKit.round(make("Frame", {
	Name = "Pockets", Size = UDim2.fromOffset(WIDE, TALL), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(18, 18, 20), BackgroundTransparency = 0.02, Visible = false,
}, UIKit.gui), 14)
make("UIStroke", { Color = Color3.fromRGB(58, 59, 62), Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
UIKit.fitted(frame, WIDE, TALL, 330)
UIKit.screen(frame)
function Pockets.over(at) -- is that on the open pockets window?
	return frame.Visible and inside(frame, at)
end
-- a small screen: move up as far as it goes, so the item bar under it can be dragged to
local function lift()
	local hotbar = UIKit.stage:FindFirstChild("Hotbar")
	frame.Position = UDim2.fromScale(0.5, 0.5)
	if hotbar then
		local under = frame.AbsolutePosition.Y + frame.AbsoluteSize.Y + 8 - hotbar.AbsolutePosition.Y
		local room = frame.AbsolutePosition.Y - UIKit.gui.AbsolutePosition.Y - 4
		if under > 0 and room > 0 then
			frame.Position = UDim2.new(0.5, 0, 0.5, -math.min(under, room))
		end
	end
end

UIKit.icon("pockets", frame, { Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(16, 12), ImageColor3 = UIKit.HOT })
UIKit.label("POCKETS", frame, { Size = UDim2.fromOffset(160, 30), Position = UDim2.fromOffset(54, 12), FontFace = UIKit.BOLD, TextSize = 22, TextWrapped = false })
local closeButton = UIKit.button("", UIKit.DARK, frame, { Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 10) })
UIKit.edge(closeButton)
UIKit.icon("x", closeButton, { Size = UDim2.fromOffset(20, 20), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
closeButton.Activated:Connect(function()
	frame.Visible = false
end)
local weightText = UIKit.label("", frame, { Size = UDim2.fromOffset(220, 16), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -60, 0, 12), TextSize = 13, TextColor3 = UIKit.GREY, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false })
local weightFill = bar(frame, { Size = UDim2.fromOffset(220, 5), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -60, 0, 32) })

-- tabs
local tabs = {}
local tab = "Items"
local function tabButton(name, x)
	local button = UIKit.button(name, CARD, frame, { Size = UDim2.fromOffset(96, 30), Position = UDim2.fromOffset(x, 52), TextSize = 15 })
	make("UIStroke", { Name = "Edge", Color = UIKit.LINE, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	tabs[name] = button
	return button
end
local itemsTab = tabButton("Items", 16)
local clothesTab = tabButton("Clothes", 118)
local bodyTab = tabButton("Body", 220)
local insideTab = tabButton("Inside", 322) -- only while you're locked up
make("Frame", { Size = UDim2.new(1, -32, 0, 1), Position = UDim2.fromOffset(16, 90), BackgroundColor3 = UIKit.LINE, BackgroundTransparency = 0.4, BorderSizePixel = 0 }, frame)

local itemsPage = make("Frame", { Size = UDim2.new(1, -32, 1, -112), Position = UDim2.fromOffset(16, 100), BackgroundTransparency = 1 }, frame)
local clothesPage = make("Frame", { Size = UDim2.new(1, -32, 1, -112), Position = UDim2.fromOffset(16, 100), BackgroundTransparency = 1, Visible = false }, frame)
local bodyPage = make("Frame", { Size = UDim2.new(1, -32, 1, -112), Position = UDim2.fromOffset(16, 100), BackgroundTransparency = 1, Visible = false }, frame)
local insidePage = make("Frame", { Size = UDim2.new(1, -32, 1, -112), Position = UDim2.fromOffset(16, 100), BackgroundTransparency = 1, Visible = false }, frame)
local itemGrid = grid(itemsPage, { Size = UDim2.new(1, -232, 1, 0) })
-- the bag on your back: its own half, with its own weight
local packBox = UIKit.round(make("Frame", { Name = "Bag", Size = UDim2.new(1, -240, 0.46, 0), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(24, 25, 27), Visible = false }, itemsPage), 8)
make("UIStroke", { Color = UIKit.LINE, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, packBox)
local packText = UIKit.label("", packBox, { Size = UDim2.new(1, -130, 0, 18), Position = UDim2.fromOffset(10, 5), TextSize = 13, TextColor3 = UIKit.GREY, TextWrapped = false })
local packFill = bar(packBox, { Size = UDim2.new(1, -130, 0, 4), Position = UDim2.fromOffset(10, 26) })
local packDown = UIKit.button("Take it off", CARD, packBox, { Size = UDim2.fromOffset(98, 24), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), TextSize = 13 })
packDown.Activated:Connect(function()
	Drop:FireServer("Pack", 1)
end)
local packGrid = grid(packBox, { Size = UDim2.new(1, -8, 1, -38), Position = UDim2.fromOffset(4, 36) })
local clothesList = UIKit.list(clothesPage, {})

-- the panel on the right: the picked thing, big, and what you can do with it
local detail = UIKit.round(make("Frame", { Size = UDim2.new(0, 220, 1, 0), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), BackgroundColor3 = CARD }, itemsPage), 8)
make("UIStroke", { Color = UIKit.LINE, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, detail)
local bigWell = UIKit.round(make("Frame", { Size = UDim2.new(1, -16, 0, 118), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = WELL, ClipsDescendants = true }, detail), 6)
local detailName = UIKit.label("", detail, { Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 130), FontFace = UIKit.BOLD, TextSize = 17, TextYAlignment = Enum.TextYAlignment.Top })
local detailNote = UIKit.label("", detail, { Size = UDim2.new(1, -20, 0, 66), Position = UDim2.fromOffset(10, 170), TextSize = 13, TextColor3 = UIKit.GREY, TextYAlignment = Enum.TextYAlignment.Top })
local buttons = make("Frame", { Size = UDim2.new(1, -16, 0, 96), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8), BackgroundTransparency = 1 }, detail)
make("UIGridLayout", { CellSize = UDim2.new(0.5, -3, 0, 30), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom }, buttons)
local hintText = UIKit.label("Drag something onto the bar below to pick its number. Drag it out of this window to drop it.", detail, {
	Size = UDim2.new(1, -20, 0, 54), Position = UDim2.fromOffset(10, 130), TextSize = 13, TextColor3 = UIKit.GREY, Visible = false,
})

-- Cash or the duffel: how much goes where. The knob slides from all in your pockets to all in the bag.
local split = UIKit.round(make("Frame", { Name = "Split", Size = UDim2.new(1, -16, 0, 118), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = WELL, Visible = false }, detail), 6)
UIKit.label("In your pockets", split, { Size = UDim2.fromOffset(100, 22), Position = UDim2.fromOffset(8, 5), TextSize = 13, TextColor3 = UIKit.GREY, TextWrapped = false })
local pocketBox = UIKit.round(make("TextBox", {
	Name = "Amount", Size = UDim2.fromOffset(88, 22), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 5), BackgroundColor3 = UIKit.PANEL,
	TextColor3 = UIKit.MONEY, FontFace = UIKit.BOLD, TextSize = 14, Text = "", ClearTextOnFocus = true, PlaceholderText = "how much",
}, split), 4)
UIKit.label("In the duffel", split, { Size = UDim2.fromOffset(100, 22), Position = UDim2.fromOffset(8, 60), TextSize = 13, TextColor3 = UIKit.GREY, TextWrapped = false })
local bagText = UIKit.label("", split, { Size = UDim2.fromOffset(88, 22), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 60), FontFace = UIKit.BOLD, TextSize = 14, TextColor3 = UIKit.MONEY, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false })
local aim = 0 -- what your pockets would hold

local function allCash()
	return (player:GetAttribute("Pocket") or 0) + (player:GetAttribute("BagCash") or 0)
end

local setKnob
local function showSplit(pocket)
	local all = allCash()
	local most = math.min(all, Config.Duffel.Pocket)
	aim = math.clamp(math.floor(pocket), 0, most)
	local far = most > 0 and 1 - aim / most or 0
	setKnob(far)
	if not pocketBox:IsFocused() then
		pocketBox.Text = UIKit.money(aim)
	end
	bagText.Text = UIKit.money(all - aim)
end

local function sendSplit()
	Remotes.Split:FireServer(aim)
	task.delay(0.8, function() -- what they really let you do
		if not held then
			showSplit(player:GetAttribute("Pocket") or 0)
		end
	end)
end

setKnob = slider(split, { Size = UDim2.new(1, -32, 0, 28), Position = UDim2.fromOffset(16, 30) }, function(far)
	local most = math.min(allCash(), Config.Duffel.Pocket)
	showSplit(rounded(most * (1 - far), most))
end, sendSplit)
pocketBox.FocusLost:Connect(function()
	local typed = tonumber((pocketBox.Text:gsub("[^%d]", "")))
	showSplit(typed or aim)
	if typed then
		sendSplit()
	end
end)
for i, side in { { "All on me", math.huge }, { "All in duffel", 0 } } do
	UIKit.button(side[1], UIKit.PANEL, split, { Size = UDim2.new(0.5, -11, 0, 24), Position = UDim2.new((i - 1) / 2, i == 1 and 8 or 3, 0, 88), TextSize = 12 }).Activated:Connect(function()
		showSplit(side[2] == 0 and 0 or math.min(allCash(), Config.Duffel.Pocket))
		sendSplit()
	end)
end

UIKit.onSmall(function(small) -- on a phone the words take the picture's place (it's on the tile already)
	bigWell.Visible = not small
	local top = small and 8 or 130
	detailName.Position, detailNote.Position, hintText.Position = UDim2.fromOffset(10, top), UDim2.fromOffset(10, top + 40), UDim2.fromOffset(10, top)
end)

local picked = nil -- key of the picked tile

local function dropIt(info, count)
	if info.what == "gun" and info.duty then
		return
	end
	Drop:FireServer(info.key, count)
end

local function act(text, color, order, fn)
	local button = UIKit.button(text, color, buttons, { LayoutOrder = order, TextSize = 14 })
	button.Activated:Connect(fn)
	return button
end

local function showDetail(info)
	for _, child in bigWell:GetChildren() do
		if child:IsA("ViewportFrame") or child:IsA("ImageLabel") then
			child:Destroy()
		end
	end
	for _, child in buttons:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	hintText.Visible = info == nil
	local money = info ~= nil and (info.what == "cash" or info.what == "bag")
	local words = info ~= nil and not (money and UIKit.small()) -- on a phone the slider takes their place
	detailName.Visible, detailNote.Visible = words, words
	split.Visible, bigWell.Visible = money, not money and not UIKit.small()
	if money and not held then
		showSplit(player:GetAttribute("Pocket") or 0)
	end
	if not info then
		return
	end
	Icons.show(info.kind, bigWell, { Size = UDim2.new(1, -16, 1, -12), Position = UDim2.fromOffset(8, 6) })
	local name = info.name
	if info.what == "cash" or info.what == "bag" then
		name = info.name .. "  " .. UIKit.money(info.amount)
	elseif info.count and info.count > 1 then
		name = info.count .. "  " .. info.name
	end
	detailName.Text = name
	local lines = {}
	if info.note then
		table.insert(lines, info.note)
	end
	if info.what == "cash" or info.what == "bag" then
		local dirty = math.min(player:GetAttribute("Dirty") or 0, (player:GetAttribute("Pocket") or 0) + (player:GetAttribute("BagCash") or 0))
		if dirty > 0 then
			table.insert(lines, UIKit.money(dirty) .. " of your cash is dirty.")
		end
	end
	if info.pounds then
		table.insert(lines, info.what == "bag" and ("%.0f lb"):format(info.pounds) or ("%.1f lb"):format(info.pounds) .. (info.count and info.count > 1 and " each" or ""))
	end
	detailNote.Text = table.concat(lines, "\n")
	local def = Items[info.kind]
	if info.what == "goods" and def then
		if def.Kind == "Machine" then
			act("Set up", UIKit.GREEN, 1, function()
				frame.Visible = false
				require(script.Parent.Placement).start(info.kind)
			end)
		elseif def.Use then
			act(def.Use.Verb, UIKit.BLUE, 1, function()
				Remotes.UseItem:FireServer(info.kind)
			end)
		end
		local inBag = info.key:sub(1, 3) == "bp:"
		if info.key ~= "Box" and Pockets.parts.Pack then
			act(inBag and "To pockets" or "To your bag", UIKit.PANEL, 5, function()
				Remotes.Pack:FireServer(info.key, info.count)
			end)
		end
		if info.key == "Box" then
			act("Put it down", UIKit.PANEL, 3, function()
				dropIt(info, 1)
			end)
		elseif info.kind ~= "Drum" then
			if info.count > 1 then
				act("Drop 1", UIKit.PANEL, 2, function()
					dropIt(info, 1)
				end)
			end
			act(info.count > 1 and "Drop all" or "Drop", UIKit.PANEL, 3, function()
				dropIt(info, info.count)
			end)
		end
	elseif info.what == "keys" then
		act("Press it", UIKit.BLUE, 1, function()
			Remotes.Keys:FireServer()
		end)
	elseif info.what == "fists" then
		local Fists = require(script.Parent.Fists)
		act(Fists.up() and "Put them down" or "Put them up", UIKit.BLUE, 1, function()
			frame.Visible = false
			Fists.toggle()
		end)
	elseif info.what == "cash" then
		for i, n in { 100, 1000 } do
			if info.amount > n then
				act("Drop " .. UIKit.money(n), UIKit.PANEL, i, function()
					dropIt(info, n)
				end)
			end
		end
		act("Drop all", UIKit.PANEL, 3, function()
			dropIt(info, info.amount)
		end)
	elseif info.what == "bag" then
		act("Put it down", UIKit.PANEL, 1, function()
			dropIt(info, 1)
		end)
	elseif info.what == "gun" and not info.duty then
		act("Drop", UIKit.PANEL, 1, function()
			dropIt(info, 1)
		end)
	end
	-- on or off the item bar, without dragging
	local Hotbar = require(script.Parent.Hotbar)
	local key = Hotbar.keyOf(info)
	if key then
		local on = Hotbar.has(key)
		act(on and "Off the bar" or "On the bar", UIKit.PANEL, 4, function()
			if on then
				Hotbar.takeOff(key)
			elseif not Hotbar.add(key) then
				require(script.Parent.Messages).popup("The bar is full. Take something off it first.")
			end
			Pockets.draw()
		end)
	end
end

local function drawItems()
	local load = Pockets.load()
	setWeight(weightText, weightFill, load, Config.CarryLimit)
	if load > Config.CarryLimit then
		weightText.Text ..= ", too heavy to run"
	end
	UIKit.clear(itemGrid)
	local list = mine()
	if player:GetAttribute("CarKeys") then
		table.insert(list, { key = "Keys", kind = "Keys", name = "Car keys", what = "keys", note = "Press it near your car and it chirps. From far off, it marks the way there." })
	end
	table.insert(list, { key = "Fists", kind = "Fists", name = "Fists", what = "fists", note = "Always on you. Off the bar they leave a number free for something else." })
	local Hotbar = require(script.Parent.Hotbar)
	local found = nil
	if picked == "Cash" and Pockets.cash() > 0 and (player:GetAttribute("Pocket") or 0) == 0 then
		picked = "Duffel" -- it's all in there now
	elseif picked == "Duffel" and not player:GetAttribute("BagCash") then
		picked = "Cash"
	end
	local bag = Pockets.parts.Pack
	packBox.Visible = bag ~= nil
	itemGrid.Size = UDim2.new(1, -232, bag and 0.54 or 1, bag and -8 or 0)
	local cut = #list
	UIKit.clear(packGrid)
	if bag then
		setWeight(packText, packFill, Goods.weight(bag), Pockets.parts.Holds or 1, (Threads.Items[Pockets.parts.Wear or ""] or { Name = "Bag" }).Name .. ": ")
		table.move(inPack(), 1, #bag, #list + 1, list)
		if #bag == 0 then
			empty(packGrid, "Empty. Drag things in here.")
		end
	end
	for i, info in list do
		if info.key == picked then
			found = info
		end
		local inBag = i > cut
		local moves = bag ~= nil and info.what == "goods" and info.key ~= "Box"
		local button = tile(inBag and packGrid or itemGrid, i, info, info.key == picked)
		button.Activated:Connect(function()
			picked = info.key
			Pockets.draw()
		end)
		local key = Hotbar.keyOf(info)
		local stays = info.what == "keys" or info.what == "fists" -- can't be dropped
		startDrag(button, info, function(at)
			local slot = Hotbar.slotAt(at)
			if slot then
				if key then
					Hotbar.put(key, slot)
				end
			elseif not inside(frame, at) then
				if not stays then
					dropIt(info, info.count or info.amount or 1)
				end
			elseif moves and inside(inBag and itemGrid or packBox, at) then
				Remotes.Pack:FireServer(info.key, info.count)
			end
		end, function(at)
			return Hotbar.slotAt(at) and (key and "Put it here" or "Can't go here") or moves and inside(inBag and itemGrid or packBox, at) and (inBag and "To your pockets" or "Into your bag") or inside(frame, at) and "" or not stays and "Drop it" or ""
		end)
	end
	if #list == 0 then
		empty(itemGrid, "Nothing on you.")
	end
	if not found then
		picked = nil
	end
	showDetail(found)
end

local function closetRow(order, text, buttonText, color, action, drop)
	local line = UIKit.round(make("Frame", { Size = UDim2.new(1, -6, 0, 42), BackgroundColor3 = CARD, LayoutOrder = order }, clothesList), 6)
	UIKit.label(text, line, { Size = UDim2.new(1, drop and -200 or -110, 1, 0), Position = UDim2.fromOffset(12, 0), TextTruncate = Enum.TextTruncate.AtEnd })
	if drop then
		UIKit.button("Drop", UIKit.PANEL, line, { Size = UDim2.fromOffset(84, 28), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -98, 0.5, 0), TextSize = 14 }).Activated:Connect(drop)
	end
	if not action then
		UIKit.label(buttonText, line, { Size = UDim2.fromOffset(84, 28), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), TextSize = 14, TextColor3 = UIKit.GREY, TextXAlignment = Enum.TextXAlignment.Center })
		return
	end
	UIKit.button(buttonText, color, line, { Size = UDim2.fromOffset(84, 28), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), TextSize = 14 }).Activated:Connect(action)
end

local function drawClothes()
	UIKit.clear(clothesList)
	closetRow(0, "How you look", "Change", UIKit.BLUE, function()
		require(script.Parent.Mirror).open()
	end)
	-- What you have on. Only a mask, gloves and a hoodie or jacket come off.
	local order = 0
	for _, slot in Threads.Slots do
		for _, id in Threads.inSlot(slot) do
			if Stock.own[id] then
				local on = Stock.wear[slot] == id
				local free = Threads.Off[slot]
				order += 1
				local holds = on and Threads.Items[id].Holds -- a bag with things in it comes off as it is, onto the floor
				closetRow(order + (free and 0 or 100), Threads.Items[id].Name, not free and "On you" or holds and "Put down" or on and "Take off" or "Put on", on and UIKit.PANEL or UIKit.GREEN, free and function()
					if holds then
						Drop:FireServer("Pack", 1)
						return
					end
					Remotes.ClosetWear:FireServer(id)
				end or nil, free and not on and function()
					Remotes.Drop:FireServer("Thread:" .. id, 1)
				end or nil)
			end
		end
	end
end

-- Locked up: who your people are in there, who runs it, what's next (Server.Inside writes it: InsideCard)
local insideList = UIKit.list(insidePage, {})
local function drawInside()
	UIKit.clear(insideList)
	local ok, card = pcall(function()
		return HttpService:JSONDecode(player:GetAttribute("InsideCard") or "")
	end)
	if not ok then
		UIKit.label("Nobody knows you in here yet. Give it a minute.", insideList, { Size = UDim2.new(1, 0, 0, 40), TextSize = 16, TextColor3 = UIKit.GREY })
		return
	end
	local head = UIKit.round(make("Frame", { Size = UDim2.new(1, -8, 0, 62), BackgroundColor3 = CARD, LayoutOrder = 0 }, insideList), 8)
	UIKit.label(card.Title, head, { Size = UDim2.new(1, -24, 0, 28), Position = UDim2.fromOffset(12, 6), FontFace = UIKit.BOLD, TextSize = 21, TextWrapped = false })
	UIKit.label(card.Sub, head, { Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(12, 35), TextSize = 14, TextColor3 = UIKit.GREY, TextWrapped = false })
	for i, row in card.Rows do
		local line = make("Frame", { Size = UDim2.new(1, -8, 0, 38), BackgroundTransparency = 1, LayoutOrder = i }, insideList)
		UIKit.label(row[1], line, { Size = UDim2.new(0.32, -12, 1, 0), Position = UDim2.fromOffset(12, 0), TextSize = 14, TextColor3 = UIKit.GREY })
		UIKit.label(row[2], line, { Size = UDim2.new(0.68, -12, 1, 0), Position = UDim2.fromScale(0.32, 0), FontFace = UIKit.MEDIUM, TextSize = 15, TextColor3 = row[3] and UIKit.HOT or UIKit.WHITE })
		make("Frame", { Size = UDim2.new(1, -24, 0, 1), Position = UDim2.new(0, 12, 1, -1), BackgroundColor3 = UIKit.LINE, BackgroundTransparency = 0.6, BorderSizePixel = 0 }, line)
	end
end
local function jailed()
	local inside = player:GetAttribute("Jailed") ~= nil
	if insideTab.Visible ~= inside then
		insideTab.Visible = inside
		tab = inside and "Inside" or tab == "Inside" and "Items" or tab -- the first thing you see when you open it in there
	end
end
insideTab.Visible = false
jailed()
player:GetAttributeChangedSignal("Jailed"):Connect(jailed)
player:GetAttributeChangedSignal("InsideCard"):Connect(function()
	if frame.Visible and tab == "Inside" then
		drawInside()
	end
end)
insideTab.Activated:Connect(function()
	tab = "Inside"
	Pockets.draw()
end)

function Pockets.draw()
	for name, button in tabs do
		local on = name == tab
		button.BackgroundColor3 = on and UIKit.BLUE or CARD
		button.Edge.Color = on and UIKit.HOT or UIKit.LINE
	end
	itemsPage.Visible, clothesPage.Visible, bodyPage.Visible = tab == "Items", tab == "Clothes", tab == "Body"
	insidePage.Visible = tab == "Inside"
	if tab == "Inside" then
		drawInside()
	elseif tab == "Items" then
		drawItems()
	elseif tab == "Clothes" then
		drawClothes()
	end
end

-- Your body: how strong you are, how long you can run, and a set of something wherever you're standing (Server.Muscle)
local function bodyRow(y, name, attribute, note)
	local row = UIKit.round(make("Frame", { Size = UDim2.new(1, 0, 0, 64), Position = UDim2.fromOffset(0, y), BackgroundColor3 = CARD }, bodyPage), 6)
	UIKit.label(name, row, { Size = UDim2.new(0.5, 0, 0, 22), Position = UDim2.fromOffset(12, 6), FontFace = UIKit.BOLD, TextSize = 16 })
	UIKit.label(note, row, { Size = UDim2.new(0.5, 0, 0, 22), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 6), TextSize = 13, TextColor3 = UIKit.GREY, TextXAlignment = Enum.TextXAlignment.Right })
	local fill = bar(row, { Size = UDim2.new(1, -24, 0, 8), Position = UDim2.fromOffset(12, 40) })
	local function set()
		fill.Size = UDim2.fromScale(math.clamp((player:GetAttribute(attribute) or 0) / 100, 0.01, 1), 1)
	end
	set()
	player:GetAttributeChangedSignal(attribute):Connect(set)
end
bodyRow(0, "Strength", "Strength", "How hard your hands hit")
bodyRow(72, "Wind", "Lungs", "How long you can run")
UIKit.label("Work out right where you are. It fades if you stop for long enough. Equipment builds you up faster.", bodyPage, { Size = UDim2.new(1, 0, 0, 36), Position = UDim2.fromOffset(2, 144), TextSize = 14, TextColor3 = UIKit.GREY })
for i, kind in Fitness.Anywhere do
	UIKit.button(Fitness.Kinds[kind].Name, UIKit.BLUE, bodyPage, { Size = UDim2.new(1 / 3, -8, 0, 44), Position = UDim2.new((i - 1) / 3, (i - 1) * 4, 0, 188), TextSize = 16 }).Activated:Connect(function()
		frame.Visible = false
		Remotes.Muscle:FireServer(kind)
	end)
end
bodyTab.Activated:Connect(function()
	tab = "Body"
	Pockets.draw()
end)

itemsTab.Activated:Connect(function()
	tab = "Items"
	Pockets.draw()
end)
clothesTab.Activated:Connect(function()
	tab = "Clothes"
	Pockets.draw()
end)

-- Trunks, shelves, stashes and boxes ----------------------------------------------------
local SWIDE, STALL = 820, 470
local storeFrame = UIKit.round(make("Frame", {
	Name = "Store", Size = UDim2.fromOffset(SWIDE, STALL), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(18, 18, 20), BackgroundTransparency = 0.02, Visible = false,
}, UIKit.gui), 14)
make("UIStroke", { Color = Color3.fromRGB(58, 59, 62), Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, storeFrame)
UIKit.fitted(storeFrame, SWIDE, STALL, 330)
UIKit.screen(storeFrame)
local storeTitle = UIKit.label("", storeFrame, { Size = UDim2.new(1, -80, 0, 30), Position = UDim2.fromOffset(16, 10), FontFace = UIKit.BOLD, TextSize = 22, TextWrapped = false })
local storeClose = UIKit.button("", UIKit.DARK, storeFrame, { Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 10) })
UIKit.edge(storeClose)
UIKit.icon("x", storeClose, { Size = UDim2.fromOffset(20, 20), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
storeClose.Activated:Connect(function()
	storeFrame.Visible = false
end)

local function side(x, title)
	local box = UIKit.round(make("Frame", { Size = UDim2.new(0.5, -46, 1, -104), Position = x == 0 and UDim2.fromOffset(16, 48) or UDim2.new(0.5, 30, 0, 48), BackgroundColor3 = Color3.fromRGB(22, 22, 24) }, storeFrame), 8)
	local edge = make("UIStroke", { Color = UIKit.LINE, Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
	local text = UIKit.label(title, box, { Size = UDim2.new(1, -20, 0, 16), Position = UDim2.fromOffset(10, 8), TextSize = 13, TextColor3 = UIKit.GREY, TextWrapped = false })
	local fill = bar(box, { Size = UDim2.new(1, -20, 0, 5), Position = UDim2.fromOffset(10, 28) })
	local wall = grid(box, { Size = UDim2.new(1, -12, 1, -44), Position = UDim2.fromOffset(6, 40) }, UDim2.fromOffset(80, 96))
	return box, edge, text, fill, wall
end
local mineBox, _, mineText, mineFill, mineGrid = side(0, "On you")
local storeBox, _, storeText, storeFill, storeGrid = side(1, "Inside")
UIKit.icon("chevR", storeFrame, { Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -34), ImageColor3 = UIKit.LINE })
UIKit.icon("chevL", storeFrame, { Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -6), ImageColor3 = UIKit.LINE })

-- the strip along the bottom: the picked thing and the move buttons
local strip = make("Frame", { Size = UDim2.new(1, -32, 0, 40), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -10), BackgroundTransparency = 1 }, storeFrame)
local stripText = UIKit.label("", strip, { Size = UDim2.new(1, -350, 1, 0), TextSize = 14, TextColor3 = UIKit.GREY, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
local stripButtons = make("Frame", { Size = UDim2.fromOffset(340, 34), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), BackgroundTransparency = 1 }, strip)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, stripButtons)

local open = nil -- { id, items, limit, cash, guns }
local storePick = nil -- { side = "put" | "take", key }
local storeTap = { key = nil, at = 0 }
local drawStore

local function send(direction, key, n)
	if open then
		StoreMove:FireServer(open.id, direction, n and (key .. "@" .. math.floor(n)) or key)
	end
end

-- What's in the store, as things to draw.
local function theirs()
	local list = {}
	if open.cash and open.cash > 0 then
		table.insert(list, { key = "Cash", kind = "Cash", name = "Cash", amount = open.cash, tag = open.cash > 0 and short(open.cash) or nil, what = "cash" })
	end
	for _, record in open.guns or {} do
		local def = Items[record.Kind]
		table.insert(list, { key = "Gun:" .. record.Id, kind = record.Kind, name = def and def.Name or record.Kind, what = "gun", tag = def and not def.Melee and (record.Ammo or 0) .. " rds" or nil })
	end
	for _, entry in open.items do
		if entry.Items then
			table.insert(list, packInfo(entry))
		elseif entry.B then
			table.insert(list, { key = Goods.key(entry), kind = "Duffel", name = "Duffel bag", amount = entry.C or 0, tag = short(entry.C or 0), what = "bag" })
		else
			table.insert(list, { key = Goods.key(entry), kind = entry.K, name = Goods.name(entry), count = entry.N, octane = not Items[entry.K].MagFor and entry.Q or nil, badge = Items[entry.K].MagFor and entry.Q .. " rds" or nil, what = "goods" })
		end
	end
	return list
end

-- Can this go in at all? (guns only in trunks, cash only in hidden places and trunks)
local function fits(info)
	if not open then
		return false
	elseif info.what == "gun" then
		return open.guns ~= nil and not info.duty
	elseif info.what == "cash" then
		return open.cash ~= nil
	end
	return open.limit > 0
end

-- A duffel is one heavy thing: does it fit in what room is left?
local function heavy(info)
	if info.what ~= "bag" and info.what ~= "pack" or not info.pounds or not open or open.limit <= 0 then
		return false
	end
	local used = Goods.weight(open.items) + (open.guns and Goods.extra(open.guns, open.cash) or 0)
	return used + info.pounds > open.limit + 1e-4
end

local function move(direction, info, n)
	if direction == "put" and not fits(info) then
		return
	end
	if info.what == "bag" or info.what == "gun" or info.what == "pack" then
		n = nil -- one thing, all of it
	elseif n and n >= (info.count or info.amount or 0) then
		n = nil
	end
	send(direction, info.key, n)
end

local amount = nil -- how much of a pile you're about to move: { key, n, total, box, show }
local function stripFor(info, direction)
	local key = info and direction .. info.key
	local total = info and (info.count or info.amount)
	if amount and amount.key == key and amount.total == total and amount.box.Parent and fits(info) == amount.ok then
		return -- the same pile: leave what you typed alone
	end
	UIKit.clear(stripButtons)
	amount = nil
	if not info then
		stripText.Text = UIKit.touch() and "Tap something to move it, or double-tap to send all of it across." or "Drag things across, or double-click them."
		return
	end
	local name = (info.what == "cash" or info.what == "bag") and info.name .. " " .. UIKit.money(info.amount) or (info.count and info.count > 1 and info.count .. "  " or "") .. info.name
	stripText.Text = name
	if direction == "put" and not fits(info) then
		stripText.Text = name .. " — " .. (info.what == "cash" and "cash doesn't go in here" or info.what == "gun" and "guns don't go in here" or "nothing goes in here")
		return
	end
	local word = direction == "put" and "Put in" or "Take"
	local go = UIKit.button(word, UIKit.BLUE, stripButtons, { Size = UDim2.fromOffset(84, 34), LayoutOrder = 9, TextSize = 14 })
	if info.what ~= "goods" and info.what ~= "cash" or not total or total <= 1 then
		go.Activated:Connect(function()
			move(direction, info, nil)
		end)
		return
	end
	-- part of a pile: slide right for more, or type the exact number
	local cash = info.what == "cash"
	local this = { key = key, n = total, total = total, ok = fits(info) }
	local set = slider(stripButtons, { Size = UDim2.fromOffset(126, 34), LayoutOrder = 1 }, function(far)
		this.n = math.max(1, math.floor(rounded(total * far, total)))
		this.show()
	end)
	make("Frame", { Size = UDim2.fromOffset(4, 1), BackgroundTransparency = 1, LayoutOrder = 2 }, stripButtons)
	this.box = UIKit.round(make("TextBox", {
		Name = "Amount", Size = UDim2.fromOffset(96, 34), LayoutOrder = 3, BackgroundColor3 = WELL, TextColor3 = cash and UIKit.MONEY or UIKit.WHITE, FontFace = UIKit.BOLD,
		TextSize = 15, Text = "", ClearTextOnFocus = true, PlaceholderText = "how much", PlaceholderColor3 = UIKit.GREY,
	}, stripButtons), 5)
	make("UIStroke", { Color = UIKit.LINE, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, this.box)
	function this.show()
		set(this.n / total)
		this.box.Text = cash and UIKit.money(this.n) or this.n .. " of " .. total
	end
	this.box.FocusLost:Connect(function(entered)
		local typed = tonumber((this.box.Text:gsub("[^%d]", "")))
		if typed and typed > 0 then
			this.n = math.min(typed, total)
		end
		this.show()
		if entered and typed and typed > 0 then
			move(direction, info, this.n)
		end
	end)
	go.Activated:Connect(function()
		move(direction, info, this.n)
	end)
	amount = this
	this.show()
end

local function storeTile(gridFrame, order, info, direction)
	local key = direction .. info.key
	local selected = storePick and storePick.side .. storePick.key == key
	local button = tile(gridFrame, order, info, selected)
	button.Activated:Connect(function()
		if storeTap.key == key and os.clock() - storeTap.at < 0.4 then -- double-click: all of it across
			storeTap = { key = nil, at = 0 }
			move(direction, info, nil)
			return
		end
		storeTap = { key = key, at = os.clock() }
		storePick = { side = direction, key = info.key }
		drawStore()
	end)
	startDrag(button, info, function(at)
		local target = direction == "put" and storeBox or mineBox
		if inside(target, at) then
			move(direction, info, nil)
		end
	end, function(at)
		local target = direction == "put" and storeBox or mineBox
		if inside(target, at) then
			return direction == "put" and (not fits(info) and "Doesn't go in here" or heavy(info) and "Too heavy for in here" or "Put it in") or "Take it"
		end
		return ""
	end)
	return button
end

drawStore = function()
	if not open then
		return
	end
	setWeight(mineText, mineFill, Pockets.load(), Config.CarryLimit, "Pockets: ")
	local mineList = mine(true)
	UIKit.clear(mineGrid)
	local pickedInfo, pickedSide = nil, nil
	for i, info in mineList do
		storeTile(mineGrid, i, info, "put")
		if storePick and storePick.side == "put" and storePick.key == info.key then
			pickedInfo, pickedSide = info, "put"
		end
	end
	if #mineList == 0 then
		empty(mineGrid, "Nothing on you.")
	end
	if open.limit > 0 then
		setWeight(storeText, storeFill, Goods.weight(open.items) + (open.guns and Goods.extra(open.guns, open.cash) or 0), open.limit, "Inside: ")
	else
		storeText.Text, storeFill.Size = "Inside", UDim2.fromScale(0, 1)
	end
	UIKit.clear(storeGrid)
	local list = theirs()
	for i, info in list do
		storeTile(storeGrid, i, info, "take")
		if storePick and storePick.side == "take" and storePick.key == info.key then
			pickedInfo, pickedSide = info, "take"
		end
	end
	if #list == 0 then
		empty(storeGrid, "Empty.")
	end
	if not pickedInfo then
		storePick = nil
	end
	stripFor(pickedInfo, pickedSide)
end

Remotes:WaitForChild("StoreOpen").OnClientEvent:Connect(function(id, name, items, limit, cash, guns)
	local same = open and open.id == id
	open = { id = id, items = items, limit = limit, cash = cash, guns = guns }
	if not same then
		storePick = nil
	end
	storeTitle.Text = name
	storeFrame.Visible = true
	drawStore()
end)
Remotes:WaitForChild("StoreClose").OnClientEvent:Connect(function()
	open = nil
	storeFrame.Visible = false
end)
storeFrame:GetPropertyChangedSignal("Visible"):Connect(function()
	if not storeFrame.Visible and open then
		open = nil
		Remotes.StoreClose:FireServer()
	end
end)

-- Keeping both up to date ---------------------------------------------------------------
local pending = false
local function redraw()
	if pending then
		return
	end
	pending = true
	task.defer(function()
		pending = false
		if frame.Visible then
			Pockets.draw()
		end
		drawStore()
	end)
end

for _, name in { "Load", "Pocket", "BagCash", "Bag", "Dirty" } do
	player:GetAttributeChangedSignal(name):Connect(redraw)
end

local function watchTools(where)
	if where then
		where.ChildAdded:Connect(redraw)
		where.ChildRemoved:Connect(redraw)
	end
end
watchTools(player:FindFirstChild("Backpack"))
player.ChildAdded:Connect(function(child)
	if child:IsA("Backpack") then
		watchTools(child)
		redraw()
	end
end)
player.CharacterAdded:Connect(function(character)
	watchTools(character)
	redraw()
end)
watchTools(player.Character)

Remotes:WaitForChild("Goods").OnClientEvent:Connect(function(goods, parts)
	Pockets.goods = goods
	Pockets.parts = parts or { Pockets = goods }
	redraw()
	changed:Fire()
end)

Stock.changed:Connect(function()
	if frame.Visible and tab == "Clothes" then
		Pockets.draw()
	end
end)

-- G, or the button, or D-pad up on a controller
local context = make("InputContext", { Name = "PocketKeys" }, ReplicatedStorage)
local action = make("InputAction", { Name = "Pockets" }, context)
for _, key in { Enum.KeyCode.G, Enum.KeyCode.DPadUp } do
	make("InputBinding", { KeyCode = key }, action)
end
local function toggle()
	frame.Visible = not frame.Visible
	if frame.Visible then
		lift()
	end
	if frame.Visible then
		Pockets.draw()
	end
end
action.Pressed:Connect(toggle)
Pockets.toggle = toggle

-- walking away closes the shelf
task.spawn(function()
	local from
	while true do
		task.wait(0.4)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if open and root then
			from = from or root.Position
			if (root.Position - from).Magnitude > 10 then
				storeFrame.Visible = false
			end
		else
			from = nil
		end
	end
end)

return Pockets
