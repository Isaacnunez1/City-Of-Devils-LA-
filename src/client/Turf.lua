--[[
	Turf: the Maps app on your phone: a satellite picture of the city with every place you can use, where you are, the marks you've earned and the
	way there, and who runs which block (your crew in red, rivals in blue). Also a bar at the top while somebody's taking the block you're standing on,
	and the red alert on your phone when somebody's taking one of yours.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Hoods = require(Shared:WaitForChild("Hoods"))
local Guide = require(script.Parent.Guide)
local Messages = require(script.Parent.Messages)
local Phone = require(script.Parent.Phone)
local UIKit = require(script.Parent.UIKit)

local make, round, icon, label = UIKit.make, UIKit.round, UIKit.icon, UIKit.label
local player = Players.LocalPlayer
local board = ReplicatedStorage:WaitForChild("Turf")
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local Turf = {}
local mine -- my organization's id
local YOURS, RIVAL, NOBODY = Color3.fromRGB(222, 58, 44), Color3.fromRGB(62, 112, 196), Color3.fromRGB(96, 98, 104)

local function hood()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and not player:GetAttribute("Inside") and Hoods.at(root.Position) or nil
end

local function whose(name)
	local info = board:FindFirstChild(name)
	local id = info and info:GetAttribute("OwnerId")
	return not id and NOBODY or id == mine and YOURS or RIVAL, info
end

-- The map ----------------------------------------------------------------------------
-- A satellite picture of the whole city (Shared.Atlas), with street and district names, an icon for
-- every place you can use, the blocks crews hold, and you as an arrow. North is always up.
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local Atlas = require(Shared:WaitForChild("Atlas"))
local SAT = Atlas.Sat
local CELL = SAT.Tile * SAT.Scale -- studs across one tile of the picture
local EDGE = { Min = Vector2.new(-1460, -1420), Max = Vector2.new(1820, 827) } -- the map's edge
local NEAREST, FARTHEST = 140, 3300 -- zoom: one block to the whole city
local app = Phone.app("Maps", { "map", Color3.fromRGB(70, 122, 88), 3 })
local view = round(make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(44, 40, 34), ClipsDescendants = true, Active = true }, app.page), 10)
UIKit.edge(view)
local tiles = {}
for c, column in SAT.Ids do
	for r, id in column do
		local image = make("ImageLabel", { BackgroundTransparency = 1, Image = id, ImageColor3 = Color3.fromRGB(232, 226, 216), ScaleType = Enum.ScaleType.Stretch, ZIndex = 1 }, view)
		table.insert(tiles, { image = image, corner = SAT.Origin + Vector2.new((c - 1) * CELL, (r - 1) * CELL) })
	end
end
local pins = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6 }, view) -- you and the pins, over the places
local function outline(text, alpha)
	make("UIStroke", { Color = Color3.fromRGB(12, 12, 14), Thickness = 1.5, Transparency = alpha or 0.2 }, text)
	return text
end

-- the blocks: only the ones somebody holds (or is taking) are tinted; the one you picked gets an edge
local cells = {}
for _, block in Hoods.all() do
	local cell = make("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 2 }, view)
	local edge = make("UIStroke", { Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Transparency = 0.25 }, cell)
	local words = outline(label(block.name, cell, { Size = UDim2.new(1, -4, 0, 30), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), TextXAlignment = Enum.TextXAlignment.Center, FontFace = UIKit.BOLD, TextSize = 12, TextTransparency = 0.1, ZIndex = 2 }), 0.35)
	cells[block.name] = { frame = cell, edge = edge, words = words, middle = block.middle }
end

-- street names, district names
local streets = {}
for _, s in Atlas.Streets do
	local a, b = Vector2.new(s[2], s[3]), Vector2.new(s[4], s[5])
	local text = outline(label(s[1], view, { Size = UDim2.fromOffset(120, 14), AnchorPoint = Vector2.new(0.5, 0.5), TextXAlignment = Enum.TextXAlignment.Center, FontFace = UIKit.MEDIUM, TextSize = 11, TextWrapped = false, TextColor3 = Color3.fromRGB(226, 222, 212), ZIndex = 3, Visible = false }), 0.3)
	text.Rotation = a.X == b.X and -90 or 0
	table.insert(streets, { a = a, b = b, text = text, freeway = s[1]:find("Fwy") ~= nil })
end
local districts = {}
for _, d in Atlas.Districts do
	local text = outline(label(d[1], view, { Size = UDim2.fromOffset(220, 22), AnchorPoint = Vector2.new(0.5, 0.5), TextXAlignment = Enum.TextXAlignment.Center, FontFace = UIKit.BOLD, TextSize = 17, TextWrapped = false, TextColor3 = Color3.fromRGB(236, 230, 214), ZIndex = 3 }), 0.25)
	table.insert(districts, { at = Vector2.new(d[2], d[3]), text = text })
end

-- the places: public ones for everybody, plus your homes and the secret places you know
local spots = {} -- { N, I, X, Z, W, Mine, chip, name }
local folder = ReplicatedStorage:WaitForChild("Atlas", 30)
local function chip(place)
	local size = place.I == "bank" and place.N == "ATM" and 14 or 18
	local made = round(make("ImageButton", { Size = UDim2.fromOffset(size, size), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = place.Mine and Color3.fromRGB(150, 40, 30) or Color3.fromRGB(22, 22, 25), BackgroundTransparency = 0.1, AutoButtonColor = false, ZIndex = 5 }, view), size / 2)
	make("UIStroke", { Color = place.Mine and UIKit.HOT or Color3.fromRGB(210, 204, 192), Thickness = 1, Transparency = 0.35, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, made)
	icon(place.I, made, { Size = UDim2.fromOffset(size - 6, size - 6), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ImageColor3 = UIKit.WHITE, ZIndex = 5 })
	local name = outline(label(place.N, made, { Size = UDim2.fromOffset(140, 14), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 4, 0.5, 0), FontFace = UIKit.MEDIUM, TextSize = 11, TextWrapped = false, TextColor3 = UIKit.WHITE, ZIndex = 5 }), 0.25)
	place.chip, place.name, place.at = made, name, Vector2.new(place.X, place.Z)
	return made
end
local chosen -- the place whose card is open
local function load()
	for _, place in spots do
		place.chip:Destroy()
	end
	table.clear(spots)
	for _, text in { folder and folder:GetAttribute("Places"), player:GetAttribute("MapMarks") } do
		local ok, list = pcall(HttpService.JSONDecode, HttpService, text or "[]")
		for _, place in ok and list or {} do
			table.insert(spots, place)
			chip(place).Activated:Connect(function()
				chosen = place
			end)
		end
	end
	chosen = nil
end
if folder then
	folder:GetAttributeChangedSignal("Places"):Connect(load)
end
player:GetAttributeChangedSignal("MapMarks"):Connect(load)
load()

local here = outline(label("", view, { Size = UDim2.new(1, -64, 0, 24), Position = UDim2.fromOffset(12, 8), FontFace = UIKit.BOLD, TextSize = 20, ZIndex = 6 }))
local owner = outline(label("", view, { Size = UDim2.new(1, -64, 0, 18), Position = UDim2.fromOffset(12, 31), TextSize = 15, ZIndex = 6 }))
local compass = round(make("Frame", { Size = UDim2.fromOffset(32, 32), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 10), BackgroundColor3 = UIKit.DARK, BackgroundTransparency = 0.15, ZIndex = 6 }, view), 16)
UIKit.edge(compass)
round(make("Frame", { Size = UDim2.fromOffset(2, 7), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 3), BackgroundColor3 = UIKit.HOT, BorderSizePixel = 0, ZIndex = 6 }, compass), 1)
label("N", compass, { Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, 4), TextXAlignment = Enum.TextXAlignment.Center, FontFace = UIKit.BOLD, TextSize = 13, ZIndex = 6 })
local legend = UIKit.card(view, { Size = UDim2.fromOffset(122, 82), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8), ZIndex = 6 })
for i, key in { { "Your Crew", YOURS }, { "Rival Crew", RIVAL }, { "Unclaimed", NOBODY } } do
	round(make("Frame", { Size = UDim2.fromOffset(15, 15), Position = UDim2.fromOffset(10, i * 24 - 14), BackgroundColor3 = key[2], ZIndex = 6 }, legend), 3)
	label(key[1], legend, { Size = UDim2.new(1, -38, 0, 20), Position = UDim2.fromOffset(34, i * 24 - 17), TextSize = 16, ZIndex = 6 })
end

local middle, span = Vector2.zero, 420 -- what's in the middle, and how many studs across
local following, picked = true, nil
local function zoom(by)
	span = math.clamp(span * by, NEAREST, FARTHEST)
end
local buttons = {}
local function button(name, y, fn)
	local made = round(make("TextButton", { Text = "", Size = UDim2.fromOffset(40, 40), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -8, 1, y), BackgroundColor3 = UIKit.DARK, ZIndex = 6 }, view), 8)
	UIKit.edge(made)
	icon(name, made, { Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 6 })
	made.Activated:Connect(fn)
	table.insert(buttons, made)
end
button("center", -8, function()
	following, picked = true, nil
	span = math.min(span, 700)
end)
button("minus", -56, function()
	zoom(1.5)
end)
button("plus", -100, function()
	zoom(1 / 1.5)
end)

-- the way to where you're going, drawn along the streets, and what it is
local legs = {}
for i = 1, 12 do
	legs[i] = round(make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(74, 136, 226), BorderSizePixel = 0, Visible = false }, pins), 3)
end
local route, routeAt = nil, 0
local trip = UIKit.card(view, { Size = UDim2.new(1, -16, 0, 40), Position = UDim2.fromOffset(8, 56), ZIndex = 6, Visible = false })
UIKit.onSmall(function(small) -- on a phone screen the map is short: where you're going sits at the bottom, out of its way
	trip.AnchorPoint = Vector2.new(0, small and 1 or 0)
	trip.Size = UDim2.new(1, small and -64 or -16, 0, 40)
	trip.Position = small and UDim2.new(0, 8, 1, -8) or UDim2.fromOffset(8, 56)
end)
icon("pin", trip, { Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0), ImageColor3 = UIKit.HOT, ZIndex = 6 })
local tripName = label("", trip, { Size = UDim2.new(1, -110, 1, 0), Position = UDim2.fromOffset(38, 0), FontFace = UIKit.BOLD, TextSize = 16, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 })
local tripFar = label("", trip, { Size = UDim2.fromOffset(70, 40), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 16, ZIndex = 6 })
-- your own pin: tap the map (or a place, then Pin) to drop it, tap it again (or the x) to take it off
local PINNED = "Pinned"
local pinnedName -- the place you pinned, if it was one
local unpin = round(make("TextButton", { Text = "", Size = UDim2.fromOffset(28, 28), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), BackgroundColor3 = UIKit.PANEL, AutoButtonColor = true, Visible = false, ZIndex = 7 }, trip), 14)
icon("x", unpin, { Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 7 })
unpin.Activated:Connect(function()
	Guide.clear(PINNED)
end)

-- the card for a place you tapped: what it is, how far, and Pin
local card = UIKit.card(view, { Size = UDim2.new(1, -64, 0, 76), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8), ZIndex = 7, Visible = false })
local cardIcon = icon("box", card, { Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(10, 10), ZIndex = 7 })
local cardName = label("", card, { Size = UDim2.new(1, -74, 0, 20), Position = UDim2.fromOffset(42, 8), FontFace = UIKit.BOLD, TextSize = 16, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 7 })
local cardWhat = label("", card, { Size = UDim2.new(1, -52, 0, 18), Position = UDim2.fromOffset(42, 28), TextSize = 13, TextColor3 = UIKit.GREY, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 7 })
local cardFar = label("", card, { Size = UDim2.fromOffset(90, 22), Position = UDim2.fromOffset(42, 48), TextSize = 13, ZIndex = 7 })
local cardPin = round(make("TextButton", { Text = "Pin", Size = UDim2.fromOffset(74, 26), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -8, 1, -8), BackgroundColor3 = UIKit.BLUE, TextColor3 = UIKit.WHITE, FontFace = UIKit.BOLD, TextSize = 14, ZIndex = 7 }, card), 7)
local cardShut = round(make("TextButton", { Text = "", Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 6), BackgroundColor3 = UIKit.PANEL, ZIndex = 8 }, card), 12)
icon("x", cardShut, { Size = UDim2.fromOffset(14, 14), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 8 })
cardShut.Activated:Connect(function()
	chosen = nil
end)
cardPin.Activated:Connect(function()
	if chosen then
		Guide.waypoint(Vector3.new(chosen.X, Guide.position.Y, chosen.Z), PINNED)
		pinnedName = chosen.N
		chosen = nil
	end
end)

local pinPool = {}
local function pin(i, at, kind, color, turn, size)
	local made = pinPool[i]
	if not made then
		made = icon(kind, pins, { AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 4 })
		pinPool[i] = made
	end
	UIKit.setIcon(made, kind)
	made.Visible, made.Position, made.ImageColor3, made.Rotation, made.Size = true, at, color, turn or 0, UDim2.fromOffset(size, size)
	made.AnchorPoint = Vector2.new(0.5, kind == "pin" and 1 or 0.5)
	made.ZIndex = kind == "nav" and 6 or 4
end
local me = round(make("Frame", { Size = UDim2.fromOffset(30, 30), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(74, 136, 226), BackgroundTransparency = 0.45, ZIndex = 5 }, pins), 15)
make("UIStroke", { Color = UIKit.WHITE, Thickness = 1.5, Transparency = 0.2 }, me)

local function draw()
	if not app.page.Visible then
		return
	end
	local size = view.AbsoluteSize / math.max(view.AbsoluteSize.X, 1)
	if following then
		middle = Vector2.new(Guide.position.X, Guide.position.Z)
	end
	local wide, tall = span, span * size.Y
	Turf.shown = { wide = wide, tall = tall }
	local function hold(v, lo, hi)
		return lo > hi and (lo + hi) / 2 or math.clamp(v, lo, hi)
	end
	middle = Vector2.new(hold(middle.X, EDGE.Min.X + wide / 2, EDGE.Max.X - wide / 2), hold(middle.Y, EDGE.Min.Y + tall / 2, EDGE.Max.Y - tall / 2))
	local function place(p)
		return UDim2.fromScale((p.X - middle.X) / wide + 0.5, (p.Y - middle.Y) / tall + 0.5)
	end
	local function shows(p, pad)
		return math.abs(p.X - middle.X) < wide / 2 + pad and math.abs(p.Y - middle.Y) < tall / 2 + pad
	end
	for _, tile in tiles do
		tile.image.Position, tile.image.Size = place(tile.corner), UDim2.fromScale(CELL / wide, CELL / tall)
	end
	-- blocks
	local at = hood()
	for name, cell in cells do
		local color, info = whose(name)
		local claim = info and info:GetAttribute("Claim")
		local mark = name == (picked or at)
		local held = color ~= NOBODY or claim ~= nil
		cell.frame.Visible = (held or mark) and shows(cell.middle, 80)
		if cell.frame.Visible then
			cell.frame.Position, cell.frame.Size = place(cell.middle - Vector2.one * 58), UDim2.fromScale(116 / wide, 116 / tall)
			cell.frame.BackgroundColor3, cell.edge.Color = color, mark and not held and UIKit.WHITE or color
			cell.frame.BackgroundTransparency = claim and 0.55 + math.sin(os.clock() * 5) * 0.2 or held and 0.68 or 1
			cell.edge.Thickness = mark and 2.5 or 1.5
			cell.edge.Transparency = held and 0.2 or 0.45
			cell.words.Visible = span < 300
		end
	end
	-- names
	for _, street in streets do
		local ab = street.b - street.a
		local t = math.clamp((middle - street.a):Dot(ab) / ab:Dot(ab), 0.04, 0.96)
		local p = street.a + ab * t
		local seen = (span < 900 or street.freeway and span < 2400) and shows(p, -12)
		street.text.Visible = seen
		if seen then
			street.text.Position = place(p)
		end
	end
	for _, d in districts do
		d.text.Visible = span > 480 and shows(d.at, 60)
		if d.text.Visible then
			d.text.Position = place(d.at)
			d.text.TextSize = span > 1500 and 13 or 17
			d.text.TextTransparency = math.clamp((900 - span) / 420, 0, 0.6)
		end
	end
	for _, spot in spots do
		local atm = spot.N == "ATM"
		local seen = shows(spot.at, 20) and (spot.Mine or (atm and span < 700) or (not atm and (span < 1600 or spot.I ~= "food" and spot.I ~= "box")))
		spot.chip.Visible = seen
		if seen then
			spot.chip.Position = place(spot.at)
			spot.name.Visible = spot == chosen or (not atm and span < (spot.Mine and 700 or 300))
		end
	end
	-- the header: the block you're on, or the one you tapped
	local name = picked or at
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	here.Text = name or (root and Hoods.district(root.Position)) or "Los Diablos"
	local story = (player:GetAttribute("Story") or "") ~= "" -- (who runs what comes later)
	if name and not story then
		local _, info = whose(name)
		local claim = info and info:GetAttribute("Claim")
		owner.Text = claim and claim .. " is taking it" or info and info:GetAttribute("Owner") and "Run by " .. info:GetAttribute("Owner") or "Nobody runs it. Hang your shoes here."
	else
		owner.Text = ""
	end
	-- you, the pins, the way there
	local count = 1
	local look = workspace.CurrentCamera.CFrame.LookVector
	local you = place(Vector2.new(Guide.position.X, Guide.position.Z))
	me.Position = you
	pin(1, you, "nav", UIKit.WHITE, math.deg(math.atan2(look.X, -look.Z)), 22)
	local goal = Guide.goal()
	if not Guide.waypoints[PINNED] then
		pinnedName = nil
	end
	if os.clock() - routeAt > 0.4 then
		routeAt = os.clock()
		route = goal and Guide.route(Guide.position, goal.Position) or nil
	end
	local pixels = view.AbsoluteSize.X / UIKit.phoneScale() / wide
	for i, leg in legs do
		local a, b = route and route[i], route and route[i + 1]
		leg.Visible = b ~= nil
		if b then
			leg.Position = place((a + b) / 2)
			leg.Size = UDim2.fromOffset((b - a).Magnitude * pixels + 4, 5)
			leg.Rotation = math.deg(math.atan2(b.Y - a.Y, b.X - a.X))
		end
	end
	trip.Visible = goal ~= nil
	if goal then
		local own = goal.Label == PINNED
		tripName.Text = own and (pinnedName or "Your pin") or goal.Label
		tripFar.Text = ("%d m"):format((Guide.position - goal.Position).Magnitude / 3.5)
		tripFar.Position = UDim2.new(1, own and -42 or -12, 0, 0)
		unpin.Visible = own
		count += 1
		pin(count, place(Vector2.new(goal.Position.X, goal.Position.Z)), "pin", UIKit.HOT, 0, 34)
	end
	for _, waypoint in Guide.waypoints do
		if not goal or waypoint.position ~= goal.Position then
			count += 1
			pin(count, place(Vector2.new(waypoint.position.X, waypoint.position.Z)), "pin", Color3.fromRGB(255, 172, 44), 0, 28)
		end
	end
	for i = count + 1, #pinPool do
		pinPool[i].Visible = false
	end
	-- the card of the place you tapped
	card.Visible = chosen ~= nil
	legend.Visible = chosen == nil and not story and not UIKit.small()
	if chosen then
		UIKit.setIcon(cardIcon, chosen.I)
		cardName.Text = chosen.N
		cardWhat.Text = chosen.W or ""
		cardFar.Text = ("%d m away"):format((Vector2.new(Guide.position.X, Guide.position.Z) - chosen.at).Magnitude / 3.5)
	end
end
-- drag it around, zoom with the wheel or a pinch, tap to pin
local drag
local function over(gui, px)
	local o, s = gui.AbsolutePosition, gui.AbsoluteSize
	return gui.Visible and px.X >= o.X and px.Y >= o.Y and px.X <= o.X + s.X and px.Y <= o.Y + s.Y
end
view.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		drag = { from = input.Position, middle = middle, input = input, at = os.clock() }
	end
end)
view.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		zoom(input.Position.Z > 0 and 1 / 1.25 or 1.25)
	end
end)
local pinchFrom
UserInputService.TouchPinch:Connect(function(_, scale, _, state)
	if not app.page.Visible then
		return
	end
	if state == Enum.UserInputState.Begin then
		pinchFrom = span
		drag = nil
	elseif pinchFrom and scale > 0 then
		span = math.clamp(pinchFrom / scale, NEAREST, FARTHEST)
		if state == Enum.UserInputState.End then
			pinchFrom = nil
		end
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if drag and not pinchFrom and (input.UserInputType == Enum.UserInputType.MouseMovement or input == drag.input) then
		local moved = input.Position - drag.from
		if math.abs(moved.X) + math.abs(moved.Y) > 6 then
			drag.moved = true
			following = false
			middle = drag.middle - Vector2.new(moved.X, moved.Y) * span / view.AbsoluteSize.X
		end
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if drag and (input.UserInputType == Enum.UserInputType.MouseButton1 or input == drag.input) then
		local tap = not drag.moved and not pinchFrom and os.clock() - drag.at < 0.5 and Turf.shown and drag.from
		drag = nil
		if tap then -- where on the map: put your pin there, or take it off if you tapped it
			local gui = view:FindFirstAncestorWhichIsA("ScreenGui")
			local inset = gui and gui.IgnoreGuiInset and game:GetService("GuiService"):GetGuiInset() or Vector2.zero
			local px = Vector2.new(tap.X, tap.Y) + inset
			local rel = (px - view.AbsolutePosition) / view.AbsoluteSize - Vector2.new(0.5, 0.5)
			if math.abs(rel.X) > 0.5 or math.abs(rel.Y) > 0.5 then
				return
			end
			for _, thing in { trip, legend, here, owner, compass, card, table.unpack(buttons) } do -- the buttons and cards on the map aren't the map
				if over(thing, px) then
					return
				end
			end
			for _, spot in spots do -- a place: its card opens instead
				if over(spot.chip, px) then
					return
				end
			end
			chosen = nil
			local spot = middle + Vector2.new(rel.X * Turf.shown.wide, rel.Y * Turf.shown.tall)
			picked = nil
			for blockName, cell in cells do
				if math.abs(cell.middle.X - spot.X) < 70 and math.abs(cell.middle.Y - spot.Y) < 70 then
					picked = blockName
				end
			end
			local old = Guide.waypoints[PINNED]
			local pixels = view.AbsoluteSize.X / Turf.shown.wide
			if old and (Vector2.new(old.position.X, old.position.Z) - spot).Magnitude * pixels < 18 then
				Guide.clear(PINNED)
			else
				Guide.waypoint(Vector3.new(spot.X, Guide.position.Y, spot.Y), PINNED)
				pinnedName = nil
			end
		end
	end
end)
game:GetService("RunService").RenderStepped:Connect(draw)
Phone.map = app.show

-- YOUR BLOCK IS BEING CLAIMED ------------------------------------------------------------
local alert = Phone.app("Alert")
local red = round(make("ImageLabel", { Size = UDim2.new(1, 28, 1, 136), Position = UDim2.fromOffset(-14, -106), BackgroundColor3 = Color3.fromRGB(70, 12, 12), Image = UIKit.ART.City, ScaleType = Enum.ScaleType.Crop, ImageColor3 = Color3.fromRGB(150, 60, 55), ZIndex = 4 }, alert.page), 32)
make("UIStroke", { Color = UIKit.HOT, Thickness = 2, Transparency = 0.4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, red)
local triangle = icon("warn", red, { Size = UDim2.fromOffset(96, 96), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 78), ImageColor3 = Color3.fromRGB(255, 96, 78), ZIndex = 5 })
label("YOUR BLOCK IS BEING CLAIMED!", red, { Size = UDim2.new(1, -30, 0, 80), Position = UDim2.fromOffset(15, 190), FontFace = UIKit.SLANT, TextSize = 31, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5 })
local function rule(y)
	make("Frame", { Size = UDim2.new(1, -40, 0, 1), Position = UDim2.fromOffset(20, y), BackgroundColor3 = UIKit.HOT, BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 5 }, red)
end
rule(284)
icon("pin", red, { Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(30, 297), ImageColor3 = Color3.fromRGB(255, 110, 92), ZIndex = 5 })
local where = label("", red, { Size = UDim2.new(1, -80, 0, 34), Position = UDim2.fromOffset(68, 294), TextSize = 23, TextWrapped = false, FontFace = UIKit.MEDIUM, ZIndex = 5 })
rule(340)
icon("clock", red, { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(44, 362), ImageColor3 = Color3.fromRGB(255, 110, 92), ZIndex = 5 })
local count = label("", red, { Size = UDim2.new(1, -90, 0, 44), Position = UDim2.fromOffset(92, 357), FontFace = UIKit.BOLD, TextSize = 38, TextColor3 = Color3.fromRGB(255, 130, 112), TextWrapped = false, ZIndex = 5 })
local show = round(make("TextButton", { Text = "Show on map", Size = UDim2.new(1, -36, 0, 48), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 18, 1, -44), BackgroundColor3 = UIKit.BLUE, TextColor3 = UIKit.WHITE, FontFace = UIKit.BOLD, TextSize = 20, ZIndex = 5 }, red), 9)
make("UIStroke", { Color = UIKit.HOT, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, show)
local taking -- the block on the alert
show.Activated:Connect(function()
	picked, following = taking, false
	middle = cells[taking] and cells[taking].middle or middle
	app.show()
end)

-- Somebody's taking this block ---------------------------------------------------------
local bar = UIKit.card(Messages.top, { Name = "Claim", Size = UDim2.fromOffset(300, 48), LayoutOrder = -1, Visible = false })
local words = label("", bar, { Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 2), TextXAlignment = Enum.TextXAlignment.Center, FontFace = UIKit.BOLD, TextSize = 17, TextWrapped = false })
local track = round(make("Frame", { Size = UDim2.new(1, -24, 0, 6), Position = UDim2.fromOffset(12, 33), BackgroundColor3 = UIKit.PANEL }, bar), 3)
local fill = round(make("Frame", { Size = UDim2.fromScale(0, 1) }, track), 3)

local warned = {} -- [block] = the claim you were already told about
task.spawn(function()
	while true do
		local at = hood()
		local info = at and board:FindFirstChild(at)
		local claim = info and info:GetAttribute("Claim")
		bar.Visible = claim ~= nil
		if claim then
			local ours = info:GetAttribute("ClaimId") == mine
			words.Text = info:GetAttribute("Stopped") or ours and "Taking " .. at or claim .. " is taking " .. at
			fill.BackgroundColor3 = info:GetAttribute("Stopped") and UIKit.GREY or ours and YOURS or RIVAL
			fill:TweenSize(UDim2.fromScale(info:GetAttribute("Progress") or 0, 1), Enum.EasingDirection.Out, Enum.EasingStyle.Linear, 0.5, true)
		end
		for _, block in board:GetChildren() do
			local id = block:GetAttribute("ClaimId")
			if id and id ~= mine and mine and block:GetAttribute("OwnerId") == mine then
				if warned[block.Name] ~= id then
					warned[block.Name] = id
					taking = block.Name
					alert.show()
				end
			else
				warned[block.Name] = nil
				if taking == block.Name and alert.page.Visible then
					Phone.home()
				end
			end
		end
		if alert.page.Visible and taking then
			local block = board:FindFirstChild(taking)
			local left = block and math.ceil((1 - (block:GetAttribute("Progress") or 0)) * Config.ClaimSeconds) or 0
			where.Text = taking
			count.Text = block and block:GetAttribute("Stopped") and "Stopped" or ("%d:%02d left"):format(left // 60, left % 60)
			triangle.ImageTransparency = 0.15 + math.abs(math.sin(os.clock() * 4)) * 0.35
		end
		task.wait(0.25)
	end
end)

remotes:WaitForChild("Org").OnClientEvent:Connect(function(new)
	mine = new.id
end)

return Turf
