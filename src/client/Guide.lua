--[[
	Guide: the marks on your map. An accepted delivery, the dealer's address, your
	car: the server sends them (Remotes.Waypoint) and the Maps app draws them.
	Nothing here is drawn on the game screen, on purpose.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local REACH = require(ReplicatedStorage.Shared:WaitForChild("Hoods")).REACH

local player = Players.LocalPlayer
local ROADS = { -210, -70, 70, 210 } -- the middle of every street, both ways
local EDGE = 400 -- further out than this there's no street to follow
local EAST = 380 -- the streets that cross Palmera go on to the freeway

local Guide = { waypoints = {}, position = Vector3.zero }
local changed = Instance.new("BindableEvent")
Guide.changed = changed.Event

local order = 0 -- whatever was set last is where you're going
local waypoints = Guide.waypoints -- [label] = { position, order, stay }

-- Where you're going right now: { Position, Label } or nil.
function Guide.goal()
	local best, bestLabel
	for label, waypoint in waypoints do
		if not best or waypoint.order > best.order then
			best, bestLabel = waypoint, label
		end
	end
	return best and { Position = best.position, Label = bestLabel } or nil
end

-- The newest one that gets a light in the sky: a job you took, your first day (Server.Primer), or
-- somebody you asked "where you at?" (stay = "light").
function Guide.headed()
	local best
	for _, waypoint in waypoints do
		if (waypoint.stay or waypoint.light) and (not best or waypoint.order > best.order) then
			best = waypoint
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

-- stay = it doesn't go away when you get there (the server takes it off when it's done). "light" = it does,
-- but there's a light over it until then.
function Guide.waypoint(position, label, seconds, stay)
	label = label or "Lefty"
	if typeof(position) ~= "Vector3" then
		Guide.clear(label) -- nil means "clear it" (the dealer moved)
		return
	end
	order += 1
	local entry = { position = position, order = order, stay = stay == true, light = stay == "light" }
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
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Waypoint").OnClientEvent:Connect(Guide.waypoint)

-- The way there: along the streets -----------------------------------------------------------
local function flat(v)
	return Vector2.new(v.X, v.Z)
end

local function near(p) -- the two closest places you could step onto a street
	local found = {}
	for _, road in ROADS do
		table.insert(found, { at = Vector2.new(road, math.clamp(p.Y, REACH.North, REACH.South)) })
		table.insert(found, { at = Vector2.new(math.clamp(p.X, REACH.West, EAST), road) })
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
	if (a - b).Magnitude < 45 then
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

-- Where you are on the map (it stays at the door while you're inside somewhere).
RunService.Heartbeat:Connect(function()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or player:GetAttribute("Inside") or math.abs(root.Position.Y) > 120 then
		return
	end
	Guide.position = root.Position
	for label, waypoint in waypoints do
		local off = root.Position - waypoint.position
		if not waypoint.stay and Vector2.new(off.X, off.Z).Magnitude <= Config.WaypointArriveDistance and math.abs(off.Y) < 60 then
			Guide.clear(label)
		end
	end
end)

return Guide
