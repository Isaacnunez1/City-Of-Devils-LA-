--[[
	Crossing: the lines of cars at the border checkpoint (tools/build_linea.luau, L.checkpoint).
	Only for looks, like the freeway cars: every device runs its own, only while it's close.
	The long line comes north into the city on the east lane, a short one goes south on the west.
	The front car stops at the booth, waits, the arm goes up, it drives off and turns onto Hwy 66,
	the rest creep up. Cars going south come off Hwy 66 and join their line.
	Real cars use the same lanes: the pretend ones wait behind them, and one that would be inside a real car is not drawn.
]]

local Lighting = game:GetService("Lighting")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local V3 = Vector3.new
local DECK = 0.9 -- the checkpoint road's top
local CENTER, SEE = V3(910, 0, 640), 560
local HWY_WEST, HWY_EAST = 461, 475 -- Hwy 66's lanes (z): west on the north side, east on the south side
local LINES = {
	-- the lane's x, which way it drives (z up = south), where the first one stops, where the line starts, how many, how long at the booth
	{ x = 917.5, dir = -1, stop = 548, back = 830, count = 15, wait = { 7, 14 } }, -- north, into the city: the long line
	{ x = 902.5, dir = 1, stop = 572, back = 482, count = 4, wait = { 3, 6 } }, -- south, out: hardly anybody
}
local GAP = 16.2 -- front of one to the front of the next, standing still
local CREEP, DRIVE = 7, 34 -- how fast they move up in the line, and drive on the road
local CLEAR = 8.5 -- a pretend car this close to a real one isn't drawn (it would be inside it)
local real = {} -- where the players' and the city's real cars are by the booths, found every frame

local shelf = ReplicatedStorage:WaitForChild("FreewayCars", 10)
if not shelf then
	return {}
end
local kinds = shelf:GetChildren()

local folder = Instance.new("Folder")
folder.Name = "CrossingTraffic"

-- How high the road is here: asked once per spot, kept once it's been seen (the city streams in).
local heights = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
local function height(x, z)
	local key = math.floor(x / 6) .. "," .. math.floor(z / 6)
	local h = heights[key]
	if h then
		return h
	end
	local city = workspace:FindFirstChild("City")
	if not city then
		return DECK
	end
	params.FilterDescendantsInstances = { city }
	local hit = workspace:Raycast(V3(x, 10, z), V3(0, -30, 0), params) -- from low down: not the signs and lamps over the road
	if hit then
		heights[key] = hit.Position.Y
		return hit.Position.Y
	end
	return DECK
end

-- A way to drive: points, and how far along each one is.
local function path(points)
	local p = { points = points, at = { 0 } }
	for i = 2, #points do
		p.at[i] = p.at[i - 1] + (points[i] - points[i - 1]).Magnitude
	end
	p.length = p.at[#points]
	return p
end
local function along(p, s) -- where on it, and which way it's going
	for i = 2, #p.points do
		if s <= p.at[i] or i == #p.points then
			local a, b = p.points[i - 1], p.points[i]
			local t = math.clamp((s - p.at[i - 1]) / (p.at[i] - p.at[i - 1]), 0, 1)
			return a:Lerp(b, t), (b - a).Unit
		end
	end
end
local function turnOff(x, stop, east) -- from the booth up to Hwy 66, then along it till it's out of sight
	local z = east and HWY_EAST or HWY_WEST
	return path({ V3(x, 0, stop), V3(x, 0, z + (east and 14 or 6)), V3(x + (east and 12 or -12), 0, z), V3(east and 1300 or 520, 0, z) })
end
local function turnIn(x, back, east) -- from far along Hwy 66 to the end of the line
	local z = east and HWY_WEST or HWY_EAST
	local from = east and 1300 or 520
	return path({ V3(from, 0, z), V3(x + (east and 12 or -12), 0, z), V3(x, 0, z + 12), V3(x, 0, back) })
end

local function lamp(size, color)
	local p = Instance.new("Part")
	p.Size, p.Color, p.Material = size, color, Enum.Material.Neon
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Parent = folder
	return p
end

local cars = {}
for li, line in LINES do
	line.cars = {} -- standing in line, front first
	for i = 1, line.count do
		local body = kinds[(i * 5 + li) % #kinds + 1]:Clone()
		body.CanCollide, body.CanQuery, body.CanTouch = false, false, false
		body.Parent = folder
		local car = {
			line = line, body = body, state = "line",
			z = line.stop - line.dir * GAP * (i - 1),
			speed = 0, waited = 0, wait = math.random(line.wait[1], line.wait[2]),
			lift = body.Size.Y / 2 + 0.02, long = body.Size.Z / 2 + 0.06,
			back = lamp(V3(body.Size.X * 0.8, 0.26, 0.1), Color3.fromRGB(190, 24, 18)),
			front = lamp(V3(body.Size.X * 0.8, 0.3, 0.1), Color3.fromRGB(255, 236, 200)),
		}
		table.insert(line.cars, car)
		table.insert(cars, car)
	end
end

-- The arms over the lanes: up while a car goes through. They're the server's parts, moved here
-- only for looks; Lane = the lane's x. When the place streams them out, they're found again.
local arms = {}
local function findArms()
	local city = workspace:FindFirstChild("City")
	local stage = city and city:FindFirstChild("L_Checkpoint")
	for m in arms do
		if not m:IsDescendantOf(workspace) then
			arms[m] = nil
		end
	end
	if not stage then
		return
	end
	for _, m in stage:GetChildren() do
		local lane = m.Name == "Arm" and m:IsA("Model") and m:GetAttribute("Lane")
		if lane and not arms[m] then
			local pieces = {}
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") then
					table.insert(pieces, { p, p.CFrame })
				end
			end
			if #pieces > 0 then
				local far = pieces[1] -- the hinge: the end nearest its post, the piece furthest from the lane
				for _, piece in pieces do
					if math.abs(piece[2].Position.X - lane) > math.abs(far[2].Position.X - lane) then
						far = piece
					end
				end
				local side = math.sign(far[2].Position.X - lane)
				local hinge = far[2] * CFrame.new(side * far[1].Size.X / 2, 0, 0)
				arms[m] = { model = m, lane = lane, pieces = pieces, hinge = CFrame.new(hinge.Position), side = side, up = 0 }
			end
		end
	end
end
local function armFor(x)
	for _, a in arms do
		if math.abs(a.lane - x) < 2 then
			return a
		end
	end
end

local function step(line, dt)
	local list = line.cars
	local open = false
	-- the ones standing in line
	for i, car in list do
		local ahead = list[i - 1]
		local limit = ahead and ahead.z - line.dir * GAP or line.stop
		for _, at in real do -- a real car in this lane, in front: wait behind it
			if math.abs(at.X - line.x) < 3.5 and (at.Z - car.z) * line.dir > 3 and (at.Z - line.dir * GAP - limit) * line.dir < 0 then
				limit = at.Z - line.dir * GAP
			end
		end
		local room = (limit - car.z) * line.dir
		if room > 0.3 then
			car.speed = math.min(CREEP, car.speed + 6 * dt, room * 1.6)
			car.z += line.dir * car.speed * dt
		else
			car.speed = 0
		end
	end
	local first = list[1]
	if first and math.abs(first.z - line.stop) < 0.5 then -- at the booth
		first.waited += dt
		if first.waited > first.wait - 1.2 then
			open = true
		end
		if first.waited > first.wait then -- through
			table.remove(list, 1)
			first.state = "out"
			first.route = line.dir < 0 and turnOff(line.x, line.stop, math.random() < 0.6) or path({ V3(line.x, 0, line.stop), V3(line.x, 0, 830) })
			first.s, first.speed = 0, 0
		end
	end
	-- the ones driving off, or coming to join the line
	for _, car in cars do
		if car.line == line and car.state ~= "line" then
			car.speed = math.min(DRIVE, car.speed + 10 * dt)
			car.s += car.speed * dt
			if car.state == "out" and car.s < 16 then
				open = true -- still under the arm
			end
			if car.s >= car.route.length then
				if car.state == "out" then -- gone: comes back round to the end of the line
					car.state = "in"
					local last = list[#list]
					local back = line.back
					if last and (last.z - line.dir * GAP - back) * line.dir < 0 then
						back = last.z - line.dir * GAP
					end
					car.route = line.dir < 0 and path({ V3(line.x, 0, back + 60), V3(line.x, 0, back) }) or turnIn(line.x, back, math.random() < 0.5)
					car.s, car.speed = 0, line.dir < 0 and CREEP or DRIVE * 0.6
					car.waited, car.wait = 0, math.random(line.wait[1], line.wait[2])
				else
					car.state, car.z, car.speed = "line", car.route.points[#car.route.points].Z, 0
					table.insert(list, car)
				end
			end
		end
	end
	return open
end

local night, lastFind = nil, 0
RunService.Heartbeat:Connect(function(dt)
	local camera = workspace.CurrentCamera
	local p = camera.CFrame.Position
	if (V3(p.X, 0, p.Z) - CENTER).Magnitude > SEE or math.abs(p.Y) > 150 then
		folder.Parent = nil
		return
	end
	folder.Parent = workspace
	if os.clock() - lastFind > 3 then
		lastFind = os.clock()
		findArms()
	end
	dt = math.min(dt, 0.1)
	table.clear(real)
	for _, model in CollectionService:GetTagged("Car") do
		local root = model.PrimaryPart
		if root and (V3(root.Position.X, 0, root.Position.Z) - CENTER).Magnitude < 260 then
			table.insert(real, root.Position)
		end
	end
	for _, line in LINES do
		local open = step(line, dt)
		local arm = armFor(line.x)
		if arm and (arm.model:GetAttribute("Clear") or 0) > workspace:GetServerTimeNow() then
			open = true -- a real car or person the agents waved through (Server.Checkpoint)
		end
		if arm then
			arm.up = math.clamp(arm.up + (open and 1 or -1) * dt * 1.2, 0, 1)
		end
	end
	local dark = Lighting.ClockTime > 17.7 or Lighting.ClockTime < 6.3
	if dark ~= night then
		night = dark
		for _, car in cars do
			car.front.Transparency, car.back.Transparency = dark and 0 or 1, dark and 0 or 1
		end
	end
	local parts, frames = {}, {}
	for _, car in cars do
		local where, look
		if car.state == "line" then
			where, look = V3(car.line.x, 0, car.z), V3(0, 0, car.line.dir)
		else
			where, look = along(car.route, car.s)
		end
		local cf = CFrame.lookAt(V3(where.X, height(where.X, where.Z) + car.lift, where.Z), V3(where.X, height(where.X, where.Z) + car.lift, where.Z) + look)
		table.insert(parts, car.body)
		table.insert(frames, cf)
		local inside = false
		for _, at in real do
			if (V3(at.X, 0, at.Z) - V3(where.X, 0, where.Z)).Magnitude < CLEAR then
				inside = true
			end
		end
		local hide = inside and 1 or 0
		if car.body.LocalTransparencyModifier ~= hide then
			car.body.LocalTransparencyModifier, car.front.LocalTransparencyModifier, car.back.LocalTransparencyModifier = hide, hide, hide
		end
		if dark then
			table.insert(parts, car.front)
			table.insert(frames, cf * CFrame.new(0, -0.3, -car.long))
			table.insert(parts, car.back)
			table.insert(frames, cf * CFrame.new(0, -0.1, car.long))
		end
	end
	for _, arm in arms do
		local tilt = CFrame.Angles(0, 0, -arm.side * arm.up * math.rad(80))
		for _, piece in arm.pieces do
			if piece[1].Parent then
				table.insert(parts, piece[1])
				table.insert(frames, arm.hinge * tilt * arm.hinge:Inverse() * piece[2])
			end
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end)

return {}
