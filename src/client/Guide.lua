--[[
	Guide: where you're going. The job card at the top left (step and distance),
	the glowing arrows on the road, the red marker over the place, and the map in the
	corner. The goal is either a job step from the server or the last waypoint you got.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local HOT, GOLD = UIKit.HOT, Color3.fromRGB(255, 172, 44)
local METER = 3.5 -- studs
local ROADS = { -210, -70, 70, 210 } -- the middle of every street, both ways
local EDGE = 330 -- further out than this there's no street to follow

local Guide = { waypoints = {} }
local changed = Instance.new("BindableEvent")
Guide.changed = changed.Event

local job -- { Title, Step, Steps, Text, Position, Label }
local order = 0 -- whatever was set last is where you're going
local waypoints = Guide.waypoints -- [label] = { position, label, at, order }

local function root()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid.Health > 0 and character:FindFirstChild("HumanoidRootPart") or nil
end

-- What you're after right now. Returns { Title, Text, Position, Label, Step, Steps } or nil.
function Guide.goal()
	local best = job
	for label, waypoint in waypoints do
		if not best or waypoint.order > best.order then
			best = { Title = "WAYPOINT", Text = label, Position = waypoint.position, Label = label, order = waypoint.order }
		end
	end
	return best
end

function Guide.clear(label)
	if waypoints[label] then
		waypoints[label] = nil
		changed:Fire()
	end
end

function Guide.waypoint(position, label, seconds)
	label = label or "Black Market"
	if typeof(position) ~= "Vector3" then
		Guide.clear(label) -- nil means "clear it" (the dealer moved)
		return
	end
	order += 1
	local entry = { position = position, order = order }
	waypoints[label] = entry
	if type(seconds) == "number" then
		task.delay(seconds, function()
			if waypoints[label] == entry then
				Guide.clear(label)
			end
		end)
	end
	changed:Fire()
end
remotes:WaitForChild("Waypoint").OnClientEvent:Connect(Guide.waypoint)
remotes:WaitForChild("Objective").OnClientEvent:Connect(function(new)
	job = type(new) == "table" and new or nil
	if job then
		order += 1
		job.order = order
	end
	changed:Fire()
end)
-- tell the server we're listening (it might have had something for us already)
task.defer(function()
	remotes.Objective:FireServer()
end)

-- The way there: along the streets -----------------------------------------------------------
local function flat(v)
	return Vector2.new(v.X, v.Z)
end

local function near(p) -- the two closest places you could step onto a street
	local found = {}
	for _, road in ROADS do
		table.insert(found, { at = Vector2.new(road, math.clamp(p.Y, -210, 210)), road = road, down = true })
		table.insert(found, { at = Vector2.new(math.clamp(p.X, -210, 210), road), road = road, down = false })
	end
	table.sort(found, function(a, b)
		return (a.at - p).Magnitude < (b.at - p).Magnitude
	end)
	return { found[1], found[2] }
end

local nodes = {}
for _, x in ROADS do
	for _, z in ROADS do
		table.insert(nodes, { at = Vector2.new(x, z) })
	end
end

-- Returns a list of Vector2 (x, z), or nil when there are no streets between here and there.
function Guide.route(from, to)
	local a, b = flat(from), flat(to)
	if math.max(math.abs(a.X), math.abs(a.Y), math.abs(b.X), math.abs(b.Y)) > EDGE then
		return nil
	end
	local straight = (a - b).Magnitude
	if straight < 45 then
		return { a, b }
	end
	local points = { { at = a }, { at = b } }
	local ons, offs = near(a), near(b)
	for _, set in { ons, offs, nodes } do
		for _, point in set do
			table.insert(points, point)
		end
	end
	local function joined(i, j)
		if i == 1 or j == 1 then
			return table.find(ons, points[i == 1 and j or i]) and 1.35
		elseif i == 2 or j == 2 then
			return table.find(offs, points[i == 2 and j or i]) and 1.35
		end
		local p, q = points[i].at, points[j].at -- both on the same street
		return (math.abs(p.X - q.X) < 0.1 and table.find(ROADS, math.round(p.X)) or math.abs(p.Y - q.Y) < 0.1 and table.find(ROADS, math.round(p.Y))) and 1
	end
	local cost, before, done = { [1] = 0 }, {}, {}
	while true do
		local i
		for index, value in cost do
			if not done[index] and (not i or value < cost[i]) then
				i = index
			end
		end
		if not i or i == 2 then
			break
		end
		done[i] = true
		for j = 1, #points do
			local by = not done[j] and joined(i, j)
			if by then
				local total = cost[i] + (points[i].at - points[j].at).Magnitude * by
				if not cost[j] or total < cost[j] then
					cost[j], before[j] = total, i
				end
			end
		end
	end
	if not cost[2] then
		return { a, b }
	end
	local path, i = {}, 2
	while i do
		table.insert(path, 1, points[i].at)
		i = before[i]
	end
	return path
end

-- The card --------------------------------------------------------------------------------------
local card = UIKit.card(UIKit.stage, { Name = "Job", Position = UDim2.fromOffset(18, 50), Size = UDim2.fromOffset(330, 76), Visible = false })
UIKit.icon("clipboard", card, { Size = UDim2.fromOffset(25, 25), Position = UDim2.fromOffset(13, 8), ImageColor3 = HOT })
local title = UIKit.label("", card, { Size = UDim2.new(1, -130, 0, 26), Position = UDim2.fromOffset(46, 8), FontFace = UIKit.BOLD, TextSize = 19, TextColor3 = HOT, TextWrapped = false })
local step = UIKit.label("", card, { Size = UDim2.new(0, 80, 0, 26), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 8), TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right })
make("Frame", { Size = UDim2.new(1, -60, 0, 1), Position = UDim2.fromOffset(46, 38), BackgroundColor3 = UIKit.LINE, BackgroundTransparency = 0.3, BorderSizePixel = 0 }, card)
UIKit.icon("chevR", card, { Size = UDim2.fromOffset(13, 13), Position = UDim2.fromOffset(15, 50), ImageColor3 = HOT })
local words = UIKit.label("", card, { Size = UDim2.new(1, -124, 0, 28), Position = UDim2.fromOffset(34, 42), FontFace = UIKit.MEDIUM, TextSize = 18, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
make("Frame", { Size = UDim2.fromOffset(1, 18), Position = UDim2.new(1, -86, 0, 47), BackgroundColor3 = UIKit.LINE, BorderSizePixel = 0 }, card)
UIKit.icon("pinline", card, { Size = UDim2.fromOffset(17, 17), Position = UDim2.new(1, -76, 0, 48), ImageColor3 = HOT })
local far = UIKit.label("", card, { Size = UDim2.fromOffset(56, 28), Position = UDim2.new(1, -56, 0, 42), FontFace = UIKit.MEDIUM, TextSize = 17, TextWrapped = false })

-- The marker over the place --------------------------------------------------------------------------
local spot = make("Part", { Name = "GoalMarker", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one, CFrame = CFrame.new(0, -500, 0) }, workspace)
local sign = make("BillboardGui", { Name = "Goal", Size = UDim2.fromOffset(240, 70), SizeOffset = Vector2.new(0, 0.5), AlwaysOnTop = true, LightInfluence = 0, Adornee = spot, Enabled = false, ResetOnSpawn = false }, player:WaitForChild("PlayerGui"))
local signCard = UIKit.card(sign, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X }, true)
make("UIPadding", { PaddingLeft = UDim.new(0, 11), PaddingRight = UDim.new(0, 11) }, signCard)
local signText = UIKit.label("", signCard, { Size = UDim2.fromScale(0, 1), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false, FontFace = UIKit.BOLD, TextSize = 16 })
UIKit.icon("pin", sign, { Size = UDim2.fromOffset(30, 30), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 35), ImageColor3 = HOT })

-- Arrows on the road -------------------------------------------------------------------------------------
local ARROWS, GAP = 12, 11
local arrows = {}
for i = 1, ARROWS do
	local part = make("Part", { Name = "Arrow", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Transparency = 1, Size = Vector3.new(5, 0.05, 5), CFrame = CFrame.new(0, -500, 0) }, workspace)
	local gui = make("SurfaceGui", { Face = Enum.NormalId.Top, LightInfluence = 0, Brightness = 1.6, CanvasSize = Vector2.new(128, 128), MaxDistance = 190, Enabled = false, ResetOnSpawn = false, Adornee = part }, player.PlayerGui)
	arrows[i] = { part = part, gui = gui, image = make("ImageLabel", { BackgroundTransparency = 1, Image = UIKit.ART.Arrow, Size = UDim2.fromScale(1, 1) }, gui) }
end
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
local groundReady = false

local function lay(path, height)
	if not groundReady then
		local city = workspace:FindFirstChild("City")
		if not city then
			return
		end
		ground.FilterDescendantsInstances, groundReady = { city }, true
	end
	local index, walked, want = 0, 0, 12
	for i = 2, path and #path or 0 do
		local a, b = path[i - 1], path[i]
		local long = (b - a).Magnitude
		local way = long > 0.1 and (b - a) / long or Vector2.yAxis
		while index < ARROWS and want <= walked + long do
			local p = a + way * (want - walked)
			local hit = workspace:Raycast(Vector3.new(p.X, height + 2, p.Y), Vector3.yAxis * -14, ground)
			want += GAP
			if hit and hit.Normal.Y > 0.9 then
				index += 1
				local at = hit.Position + Vector3.yAxis * 0.06
				arrows[index].part.CFrame = CFrame.lookAt(at, at + Vector3.new(way.X, 0, way.Y))
				arrows[index].on = true
				arrows[index].gui.Enabled = true
			end
		end
		walked += long
	end
	for i = index + 1, ARROWS do
		arrows[i].on = false
		arrows[i].gui.Enabled = false
	end
end

-- The map in the corner ---------------------------------------------------------------------------------------
local R = 76 -- pixels
local dial = make("Frame", { Name = "Minimap", Size = UDim2.fromOffset(R * 2, R * 2), BackgroundTransparency = 1 }, UIKit.stage)
UIKit.onInput(function(touch)
	dial.AnchorPoint = Vector2.new(0, touch and 0 or 1)
	dial.Position = touch and UDim2.fromOffset(18, 134) or UDim2.new(0, 20, 1, -16)
end)
local face = make("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = UIKit.DARK, Image = UIKit.ART.Map, ImageTransparency = 0.06 }, dial)
UIKit.round(face, R)
make("UIStroke", { Color = Color3.fromRGB(12, 12, 14), Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, face)
local rim = UIKit.round(make("Frame", { Size = UDim2.new(1, 8, 1, 8), Position = UDim2.fromOffset(-4, -4), BackgroundTransparency = 1 }, dial), R + 4)
make("UIStroke", { Color = UIKit.LINE, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, rim)
local dotLayer = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2 }, dial)
local legs = {}
for i = 1, 9 do
	legs[i] = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = GOLD, BorderSizePixel = 0, Visible = false, ZIndex = 2 }, dotLayer)
end
local gem = UIKit.icon("diamond", dotLayer, { Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(0.5, 0.5), ImageColor3 = GOLD, ZIndex = 3 })
local me = UIKit.icon("nav", dotLayer, { Size = UDim2.fromOffset(25, 25), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 4 })
local north = UIKit.round(UIKit.label("N", dial, {
	Size = UDim2.fromOffset(20, 20), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, -3), BackgroundTransparency = 0, BackgroundColor3 = UIKit.DARK,
	TextXAlignment = Enum.TextXAlignment.Center, FontFace = UIKit.BOLD, TextSize = 15, ZIndex = 5,
}), 10)

local reach = 95 -- studs from the middle to the rim
local function drawMap(at, facing, path, goal)
	local size = 512 -- the picture: one pixel is one stud, the city's middle in its middle
	face.ImageRectOffset = Vector2.new(size + at.X - reach, size + at.Z - reach)
	face.ImageRectSize = Vector2.new(reach * 2, reach * 2)
	me.Rotation = math.deg(math.atan2(facing.X, -facing.Z))
	local k = R / reach
	local middle, limit = Vector2.new(at.X, at.Z), reach - 3
	local used = 0
	for i = 2, path and #path or 0 do
		local a, b = path[i - 1] - middle, path[i] - middle
		-- only the bit that's inside the circle
		local d = b - a
		local A, B, C = d:Dot(d), 2 * a:Dot(d), a:Dot(a) - limit * limit
		local inside = B * B - 4 * A * C
		if A > 0.01 and inside > 0 and used < #legs then
			local s = math.sqrt(inside)
			local t1, t2 = math.clamp((-B - s) / (2 * A), 0, 1), math.clamp((-B + s) / (2 * A), 0, 1)
			if t2 - t1 > 0.001 then
				local p, q = (a + d * t1) * k, (a + d * t2) * k
				used += 1
				local leg, mid, way = legs[used], (p + q) / 2, q - p
				leg.Size = UDim2.fromOffset(way.Magnitude + 3, 4)
				leg.Position = UDim2.new(0.5, mid.X, 0.5, mid.Y)
				leg.Rotation = math.deg(math.atan2(way.Y, way.X))
				leg.Visible = true
			end
		end
	end
	for i = used + 1, #legs do
		legs[i].Visible = false
	end
	gem.Visible = goal ~= nil
	if goal then
		local off = Vector2.new(goal.X, goal.Z) - middle
		off = off.Magnitude > limit and off.Unit * limit or off
		gem.Position = UDim2.new(0.5, off.X * k, 0.5, off.Y * k)
	end
end

-- Keeping it all up to date -----------------------------------------------------------------------------------
local path, pathAt = nil, 0
local last = Vector3.zero -- where the map stays while you're inside
Guide.position = last
changed.Event:Connect(function()
	pathAt = 0
end)

RunService.RenderStepped:Connect(function()
	local body = root()
	if not body then
		return
	end
	local inside = player:GetAttribute("Inside") ~= nil or math.abs(body.Position.Y) > 120
	local at = inside and last or body.Position
	last = at
	Guide.position = at
	local goal = Guide.goal()
	local now = os.clock()
	if now - pathAt > 0.35 then
		pathAt = now
		path = goal and Guide.route(at, goal.Position) or nil
		local meters = goal and (body.Position - goal.Position).Magnitude / METER or 0
		for label, waypoint in waypoints do
			if not inside and (body.Position - waypoint.position).Magnitude <= Config.WaypointArriveDistance then
				Guide.clear(label)
			end
		end
		card.Visible = goal ~= nil
		if goal then
			title.Text = (goal.Title or "CURRENT JOB"):upper()
			step.Text = goal.Step and ("Step %d of %d"):format(goal.Step, goal.Steps) or ""
			words.Text = goal.Text
			far.Text = inside and "Outside" or ("%d m"):format(meters)
			signText.Text = goal.Step and "JOB: " .. goal.Label or goal.Label
			spot.CFrame = CFrame.new(goal.Position + Vector3.new(0, 5.5, 0))
		end
		sign.Enabled = goal ~= nil and not inside and meters > 4
		lay(not inside and goal and meters * METER > 22 and path or nil, body.Position.Y)
	end
	-- light runs along the arrows toward where you're going
	for i, arrow in arrows do
		if arrow.on then
			local wave = math.max(math.sin(now * 5 - i * 0.75), 0)
			local away = (arrow.part.Position - body.Position).Magnitude
			arrow.image.ImageTransparency = math.clamp(0.5 - wave * 0.45 + math.max(away - 90, 0) / 120 + math.max(14 - away, 0) / 14, 0, 1)
		end
	end
	reach += ((player:GetAttribute("InCar") and 150 or 95) - reach) * 0.05
	local look = workspace.CurrentCamera.CFrame.LookVector
	drawMap(at, inside and Vector3.zAxis * -1 or look, path, goal and goal.Position)
end)

return Guide
