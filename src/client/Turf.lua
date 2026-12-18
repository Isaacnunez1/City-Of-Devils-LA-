--[[
	Turf: the Maps app on your phone: where you are, the marks you've earned and the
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
local app = Phone.app("Maps", { "map", Color3.fromRGB(70, 122, 88), 3 })
local view = round(make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(18, 19, 22), ClipsDescendants = true, Active = true }, app.page), 10)
UIKit.edge(view)
local picture = make("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = UIKit.ART.Map }, view)
local pins = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 }, view)
local cells = {}
local REACH = { X = NumberRange.new(-505, 505), Y = NumberRange.new(-505, 505) } -- how far the map can scroll: every block, and a bit
for _, block in Hoods.all() do
	local m = block.middle
	REACH.X = NumberRange.new(math.min(REACH.X.Min, m.X - 75), math.max(REACH.X.Max, m.X + 75))
	REACH.Y = NumberRange.new(math.min(REACH.Y.Min, m.Y - 75), math.max(REACH.Y.Max, m.Y + 75))
end
for _, block in Hoods.all() do
	local name = block.name
	do -- (one cell)
		local cell = make("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 0.72, BorderSizePixel = 0, ZIndex = 2 }, view)
		local edge = make("UIStroke", { Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Transparency = 0.25 }, cell)
		local words = label(name, cell, { Size = UDim2.new(1, -4, 0, 34), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), TextXAlignment = Enum.TextXAlignment.Center, FontFace = UIKit.BOLD, TextSize = 14, ZIndex = 2 })
		make("UIStroke", { Color = Color3.new(), Transparency = 0.5 }, words)
		cells[name] = { button = cell, edge = edge, middle = block.middle }
	end
end
local here = label("", view, { Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(12, 8), FontFace = UIKit.BOLD, TextSize = 20, ZIndex = 5 })
local owner = label("", view, { Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(12, 31), TextSize = 15, ZIndex = 5 })
for _, text in { here, owner } do
	make("UIStroke", { Color = Color3.fromRGB(12, 12, 14), Thickness = 1.5, Transparency = 0.2 }, text)
end
local legend = UIKit.card(view, { Size = UDim2.fromOffset(122, 82), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 8, 1, -8), ZIndex = 5 })
for i, key in { { "Your Crew", YOURS }, { "Rival Crew", RIVAL }, { "Unclaimed", NOBODY } } do
	round(make("Frame", { Size = UDim2.fromOffset(15, 15), Position = UDim2.fromOffset(10, i * 24 - 14), BackgroundColor3 = key[2], ZIndex = 5 }, legend), 3)
	label(key[1], legend, { Size = UDim2.new(1, -38, 0, 20), Position = UDim2.fromOffset(34, i * 24 - 17), TextSize = 16, ZIndex = 5 })
end

local middle, span = Vector2.zero, 420 -- what's in the middle, and how many studs across
local following, picked = true, nil
local function button(name, y, fn)
	local made = round(make("TextButton", { Text = "", Size = UDim2.fromOffset(40, 40), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -8, 1, y), BackgroundColor3 = UIKit.DARK, ZIndex = 5 }, view), 8)
	UIKit.edge(made)
	icon(name, made, { Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 5 })
	made.Activated:Connect(fn)
end
button("center", -8, function()
	following, picked = true, nil
end)
button("minus", -56, function()
	span = math.min(span * 1.35, 620)
end)
button("plus", -100, function()
	span = math.max(span / 1.35, 150)
end)

-- the way to where you're going, drawn along the streets, and what it is
local legs = {}
for i = 1, 12 do
	legs[i] = round(make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(74, 136, 226), BorderSizePixel = 0, Visible = false }, pins), 3)
end
local route, routeAt = nil, 0
local trip = UIKit.card(view, { Size = UDim2.new(1, -16, 0, 40), Position = UDim2.fromOffset(8, 56), ZIndex = 5, Visible = false })
icon("pin", trip, { Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0), ImageColor3 = UIKit.HOT, ZIndex = 5 })
local tripName = label("", trip, { Size = UDim2.new(1, -110, 1, 0), Position = UDim2.fromOffset(38, 0), FontFace = UIKit.BOLD, TextSize = 16, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
local tripFar = label("", trip, { Size = UDim2.fromOffset(70, 40), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 0), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 16, ZIndex = 5 })
-- your own pin: tap the map to drop it, tap it again (or the x) to take it off
local PINNED = "Pinned"
local unpin = round(make("TextButton", { Text = "", Size = UDim2.fromOffset(28, 28), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), BackgroundColor3 = UIKit.PANEL, AutoButtonColor = true, Visible = false, ZIndex = 6 }, trip), 14)
icon("x", unpin, { Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 6 })
unpin.Activated:Connect(function()
	Guide.clear(PINNED)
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
end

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
	-- the map reaches past the picture (which is The Flats, x and z -512 to 512) out to every district's blocks
	local function hold(v, lo, hi)
		return lo > hi and (lo + hi) / 2 or math.clamp(v, lo, hi)
	end
	middle = Vector2.new(hold(middle.X, REACH.X.Min + wide / 2, REACH.X.Max - wide / 2), hold(middle.Y, REACH.Y.Min + tall / 2, REACH.Y.Max - tall / 2))
	local function place(p)
		return UDim2.fromScale((p.X - middle.X) / wide + 0.5, (p.Y - middle.Y) / tall + 0.5)
	end
	picture.Position, picture.Size = place(Vector2.new(-512, -512)), UDim2.fromScale(1024 / wide, 1024 / tall)
	local at = hood()
	for name, cell in cells do
		local color, info = whose(name)
		local corner = place(cell.middle - Vector2.one * 58)
		cell.button.Position, cell.button.Size = corner, UDim2.fromScale(116 / wide, 116 / tall)
		cell.button.BackgroundColor3, cell.edge.Color = color, color
		local claim = info and info:GetAttribute("Claim")
		cell.button.BackgroundTransparency = claim and 0.5 + math.sin(os.clock() * 5) * 0.25 or color == NOBODY and 0.9 or 0.6
		cell.edge.Thickness = (name == (picked or at)) and 3 or 1.5
	end
	local name = picked or at
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	here.Text = name or (root and Hoods.district(root.Position)) or "The Flats"
	if name then
		local _, info = whose(name)
		local claim = info and info:GetAttribute("Claim")
		owner.Text = claim and claim .. " is taking it" or info and info:GetAttribute("Owner") and "Run by " .. info:GetAttribute("Owner") or "Nobody runs it. Hang your shoes here."
	else
		owner.Text = ""
	end
	local count = 1
	local look = workspace.CurrentCamera.CFrame.LookVector
	pin(1, place(Vector2.new(Guide.position.X, Guide.position.Z)), "nav", UIKit.WHITE, math.deg(math.atan2(look.X, -look.Z)), 28)
	local goal = Guide.goal()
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
		tripName.Text = own and "Your pin" or goal.Label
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
end
-- drag it around, tap a block to see whose it is
local drag
for name, cell in cells do
	cell.button.Activated:Connect(function()
		picked = name
	end)
end
local function grab(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		drag = { from = input.Position, middle = middle, input = input, at = os.clock() }
	end
end
view.InputBegan:Connect(grab)
for _, cell in cells do
	cell.button.InputBegan:Connect(grab)
end
local UserInputService = game:GetService("UserInputService")
UserInputService.InputChanged:Connect(function(input)
	if drag and (input.UserInputType == Enum.UserInputType.MouseMovement or input == drag.input) then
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
		local tap = not drag.moved and os.clock() - drag.at < 0.5 and Turf.shown and drag.from
		drag = nil
		if tap then -- where on the map: put your pin there, or take it off if you tapped it
			local gui = view:FindFirstAncestorWhichIsA("ScreenGui")
			local inset = gui and gui.IgnoreGuiInset and game:GetService("GuiService"):GetGuiInset() or Vector2.zero
			local px = Vector2.new(tap.X, tap.Y) + inset
			local rel = (px - view.AbsolutePosition) / view.AbsoluteSize - Vector2.new(0.5, 0.5)
			if math.abs(rel.X) > 0.5 or math.abs(rel.Y) > 0.5 then
				return
			end
			for _, over in { trip, legend, here, owner } do -- the buttons and cards on the map aren't the map
				local o, s = over.AbsolutePosition, over.AbsoluteSize
				if over.Visible and px.X >= o.X and px.Y >= o.Y and px.X <= o.X + s.X and px.Y <= o.Y + s.Y then
					return
				end
			end
			if px.X > view.AbsolutePosition.X + view.AbsoluteSize.X - 56 and px.Y > view.AbsolutePosition.Y + view.AbsoluteSize.Y - 156 then
				return -- zoom and center
			end
			local spot = middle + Vector2.new(rel.X * Turf.shown.wide, rel.Y * Turf.shown.tall)
			local old = Guide.waypoints[PINNED]
			local pixels = view.AbsoluteSize.X / Turf.shown.wide
			if old and (Vector2.new(old.position.X, old.position.Z) - spot).Magnitude * pixels < 18 then
				Guide.clear(PINNED)
			else
				Guide.waypoint(Vector3.new(spot.X, Guide.position.Y, spot.Y), PINNED)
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
