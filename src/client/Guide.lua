--[[
	Guide: the marks on your map. An accepted delivery, the dealer's address, your
	car: the server sends them (Remotes.Waypoint) and the Maps app draws them.
	Nothing here is drawn on the game screen, on purpose.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Ways = require(ReplicatedStorage.Shared:WaitForChild("Ways"))

local player = Players.LocalPlayer

local Guide = { waypoints = {}, position = Vector3.zero, PINNED = "Pinned" }
local changed = Instance.new("BindableEvent")
Guide.changed = changed.Event

local LONG = 900
local order = 0 -- whatever was set last is where you're going
local waypoints = Guide.waypoints -- [label] = { position, order, stay }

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
	if entry.light and type(seconds) == "number" then
		seconds = math.max(seconds, LONG) -- (a place you're walking to doesn't vanish on the way; the server takes it off if it's over)
	end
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

-- The way there ------------------------------------------------------------------------------
-- The place you pinned wins, then what you said yes to, then whatever was marked last.
-- Returns its mark ({ position, order, name }) and its label, or nil.
function Guide.target()
	local pin = waypoints[Guide.PINNED]
	if pin then
		return pin, Guide.PINNED
	end
	local best, bestLabel
	for label, waypoint in waypoints do
		local strong, bestStrong = waypoint.stay or waypoint.light, best and (best.stay or best.light)
		if not best or strong and not bestStrong or (not strong) == (not bestStrong) and waypoint.order > best.order then
			best, bestLabel = waypoint, label
		end
	end
	return best, bestLabel
end

function Guide.driving()
	return player:GetAttribute("InCar") and true or false
end

-- Guide.way is the way there right now, as points (x, z), starting where you are. It's worked out again
-- when the target changes, when you get in or out of a car and when you leave it; until then the part
-- you already did just falls away. Guide.left = how many studs of road are left.
Guide.way, Guide.left = nil, 0
local full, fullFor, fullDriving, leg -- the whole route, what it goes to, and which piece of it you're on
local lastTry = 0
local function follow()
	local target = Guide.target()
	if not target then
		Guide.way, Guide.full, full, fullFor = nil, nil, nil, nil
		return
	end
	local me = Vector2.new(Guide.position.X, Guide.position.Z)
	local driving = Guide.driving()
	local off, at, best = math.huge, nil, nil
	if full and fullFor == target and fullDriving == driving then
		for i = math.max(leg - 1, 1), math.min(leg + 3, #full - 1) do
			local a, b = full[i], full[i + 1]
			local d = b - a
			local t = d.Magnitude > 0.1 and math.clamp((me - a):Dot(d) / d:Dot(d), 0, 1) or 1
			local far = (a + d * t - me).Magnitude
			if far < off - 0.5 then
				off, at, best = far, a + d * t, i
			end
		end
	end
	if off > (driving and 45 or 34) and os.clock() - lastTry > (off < 1e6 and 1 or 0) then
		lastTry = os.clock()
		full, fullFor, fullDriving, leg = Ways.route(Guide.position, target.position, driving), target, driving, 1
		at, best = me, 1
	end
	if not best then
		return
	end
	leg = best
	Guide.full, Guide.leg = full, leg
	local way = { me }
	if (at - me).Magnitude > 2 then
		table.insert(way, at)
	end
	for i = best + 1, #full do
		table.insert(way, full[i])
	end
	Guide.way, Guide.left = way, Ways.length(way)
end

-- Your own pin: somewhere on the map, with the name of the place if it was one. nil takes it off.
function Guide.pin(position, name)
	Guide.waypoint(position, Guide.PINNED)
	if waypoints[Guide.PINNED] then
		waypoints[Guide.PINNED].name = name
	end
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

task.spawn(function()
	while true do
		follow()
		task.wait(0.15)
	end
end)
changed.Event:Connect(function()
	follow()
end)

return Guide
