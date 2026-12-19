--[[
	Rooms: the inside of every place you can rent. Both the server and your
	device use this, so the green/red preview always agrees with the server.
	Coordinates are studs from the middle of the floor. The front door is in the
	-Z wall. Blocks = floor you can't build on: { x, z, width, depth }.
	A real home in the city is surveyed by the server when somebody moves in (Rooms.survey), all its
	rooms and not just the one by the door: Reach = { x from, x to, z from, z to }, Solids = walls and
	counters (like Blocks), Mask = which studs of floor you can get to. Nothing snaps to a grid.
]]

local Rooms = {}

Rooms.Sizes = {
	Studio = {
		Name = "Studio", Width = 24, Depth = 20, Height = 10, Power = 8, Rent = 60, DoorX = -8,
		Blocks = { { -8, -7.5, 5, 5 }, { 6, 8.5, 12, 3 }, { -9, 5.5, 6, 9 } },
	},
	House = {
		Name = "House", Width = 36, Depth = 28, Height = 10.5, Power = 16, Rent = 120, DoorX = -12,
		Blocks = { { -12, -11.5, 5, 5 }, { 11, 12.5, 12, 3 }, { -15, 9, 6, 10 }, { -16, -2, 4, 8 } },
	},
	Villa = { -- a house in Cresta Heights (HeightsBuilder): more room and power, rent to match, and the neighbours notice everything
		Name = "Villa", Width = 34, Depth = 26, Height = 10, Power = 28, Rent = 480, DoorX = 2,
		Blocks = { { 2, -11, 5, 4.4 } },
	},
	Mansion = { -- on Cresta Rd (EstatesBuilder): the most house there is, and two cars in the garage
		Name = "Mansion", Width = 34, Depth = 36, Height = 10, Power = 36, Rent = 720, DoorX = 3,
		Blocks = { { 3, -16, 5, 4.4 } },
	},
	Warehouse = { -- a bay at the Rust St Warehouse: lots of floor and power, and everybody knows what it costs
		Name = "Warehouse bay", Width = 60, Depth = 44, Height = 16, Power = 40, Rent = 320, DoorX = -18,
		Blocks = { { -18, -18.5, 14, 7 }, { 24.5, 17, 11, 10 }, { -23.5, 17.5, 13, 9 }, { 28, -14, 4, 12 } },
	},
}

-- Floor space after turning. r = quarter turns, any fraction of one (owner, Dec 19: it turns smoothly).
-- Returns width and depth at the closest quarter, and how far past that it's turned (radians).
function Rooms.footprint(def, r)
	local quarter = math.floor(r + 0.5)
	local tilt = (r - quarter) * math.pi / 2
	if quarter % 2 == 1 then
		return def.D, def.W, tilt
	end
	return def.W, def.D, tilt
end

-- How far a turned box reaches along x and z from its middle.
local function reach(w, d, t)
	if t == 0 then
		return w / 2, d / 2
	end
	local c, s = math.abs(math.cos(t)), math.abs(math.sin(t))
	return (w * c + d * s) / 2, (w * s + d * c) / 2
end

-- Two boxes standing in each other, at any angle: how deep, and which way out is shortest. nil = they're not.
local function sunk(x, z, w, d, t, x2, z2, w2, d2, t2)
	local dx, dz = x - x2, z - z2
	if t == 0 and t2 == 0 then
		local ox, oz = (w + w2) / 2 - math.abs(dx), (d + d2) / 2 - math.abs(dz)
		if ox <= 0.01 or oz <= 0.01 then
			return nil
		elseif ox < oz then
			return ox, dx < 0 and -1 or 1, 0
		end
		return oz, 0, dz < 0 and -1 or 1
	end
	local far = (w + d + w2 + d2) / 2
	if math.abs(dx) > far or math.abs(dz) > far then
		return nil
	end
	local c, s, c2, s2 = math.cos(t), math.sin(t), math.cos(t2), math.sin(t2)
	local least, ax, az = math.huge, 0, 0
	for i = 1, 4 do
		local nx, nz
		if i == 1 then
			nx, nz = c, -s
		elseif i == 2 then
			nx, nz = s, c
		elseif i == 3 then
			nx, nz = c2, -s2
		else
			nx, nz = s2, c2
		end
		local along = dx * nx + dz * nz
		local deep = (w * math.abs(c * nx - s * nz) + d * math.abs(s * nx + c * nz) + w2 * math.abs(c2 * nx - s2 * nz) + d2 * math.abs(s2 * nx + c2 * nz)) / 2 - math.abs(along)
		if deep <= 0.01 then
			return nil
		elseif deep < least then
			least, ax, az = deep, along < 0 and -nx or nx, along < 0 and -nz or nz
		end
	end
	return least, ax, az
end

local function overlaps(x, z, w, d, x2, z2, w2, d2)
	return math.abs(x - x2) < (w + w2) / 2 - 0.01 and math.abs(z - z2) < (d + d2) / 2 - 0.01
end

local function limits(size)
	if size.Reach then
		return table.unpack(size.Reach)
	end
	return -size.Width / 2, size.Width / 2, -size.Depth / 2, size.Depth / 2
end

local function floorAt(size, x, z)
	local x0, x1, z0 = limits(size)
	local across = math.ceil(x1 - x0)
	local i = math.clamp(math.floor(x - x0), 0, across - 1)
	local at = math.floor(z - z0) * across + i + 1
	return string.sub(size.Mask, at, at) == "1"
end

-- others = list of { X, Z, W, D, T } already standing in the room. t, T = how far it's turned past W and D
-- (the third thing Rooms.footprint returns).
function Rooms.fits(size, x, z, w, d, others, t)
	t = t or 0
	local x0, x1, z0, z1 = limits(size)
	local ex, ez = reach(w, d, t)
	if x - ex < x0 - 0.01 or x + ex > x1 + 0.01 or z - ez < z0 - 0.01 or z + ez > z1 + 0.01 then
		return false
	end
	local c, s = math.cos(t), math.sin(t)
	if size.Mask then -- is there floor under it, on this side of the walls?
		for _, spot in { { 0, 0 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local a, b = spot[1] * math.max(w / 2 - 0.6, 0), spot[2] * math.max(d / 2 - 0.6, 0)
			if not floorAt(size, x + a * c + b * s, z - a * s + b * c) then
				return false
			end
		end
	end
	for _, b in size.Solids or {} do
		if sunk(x, z, w, d, t, b[1], b[2], b[3], b[4], 0) then
			return false
		end
	end
	for _, b in size.Blocks do
		if sunk(x, z, w, d, t, b[1], b[2], b[3], b[4], 0) then
			return false
		end
	end
	for _, o in others do
		if sunk(x, z, w, d, t, o.X, o.Z, o.W, o.D, o.T or 0) then
			return false
		end
	end
	return true
end

-- Where it ends up when you aim at x, z: right there if it fits, slid out of whatever's in the way if not.
-- Returns x, z, and whether it fits.
function Rooms.settle(size, x, z, w, d, others, t)
	t = t or 0
	local x0, x1, z0, z1 = limits(size)
	local ex, ez = reach(w, d, t)
	if x1 - x0 < ex * 2 or z1 - z0 < ez * 2 then
		return x, z, false
	end
	local function push(b, bz, bw, bd, bt) -- the short way out
		local deep, nx, nz = sunk(x, z, w, d, t, b, bz, bw, bd, bt or 0)
		if deep then
			x += nx * deep
			z += nz * deep
		end
	end
	for _ = 1, 4 do
		x, z = math.clamp(x, x0 + ex, x1 - ex), math.clamp(z, z0 + ez, z1 - ez)
		if Rooms.fits(size, x, z, w, d, others, t) then
			return x, z, true
		end
		for _, b in size.Solids or {} do
			push(b[1], b[2], b[3], b[4])
		end
		for _, b in size.Blocks do
			push(b[1], b[2], b[3], b[4])
		end
		for _, o in others do
			push(o.X, o.Z, o.W, o.D, o.T)
		end
	end
	local best, bx, bz = math.huge, x, z -- a tight corner: the closest spot around here
	for dx = -3, 3, 0.5 do
		for dz = -3, 3, 0.5 do
			local away = dx * dx + dz * dz
			if away < best and Rooms.fits(size, x + dx, z + dz, w, d, others, t) then
				best, bx, bz = away, x + dx, z + dz
			end
		end
	end
	return bx, bz, best < math.huge
end

-- Looks over a whole home: every wall and counter, and which floor you can walk to from its middle.
-- bounds = how far its walls are, doorZ = where the front door's wall is, skip = things to leave out.
function Rooms.survey(origin, bounds, doorZ, skip)
	local x0, x1, z0, z1 = bounds[1], bounds[2], math.max(bounds[3], doorZ), bounds[4]
	local mid = origin * CFrame.new((x0 + x1) / 2, 1.8, (z0 + z1) / 2)
	local look = OverlapParams.new()
	look.RespectCanCollide, look.FilterDescendantsInstances = true, skip
	local solids, area = {}, (x1 - x0) * (z1 - z0)
	for _, part in workspace:GetPartBoundsInBox(mid, Vector3.new(x1 - x0 + 1, 1.5, z1 - z0 + 1), look) do
		if part.Name ~= "Slab" and not part:FindFirstAncestor("Door") and not part:IsA("Terrain") then
			local cf, s = origin:ToObjectSpace(part.CFrame), part.Size
			local r, u, b = cf.RightVector * s.X, cf.UpVector * s.Y, cf.LookVector * s.Z
			local w, d = math.abs(r.X) + math.abs(u.X) + math.abs(b.X), math.abs(r.Z) + math.abs(u.Z) + math.abs(b.Z)
			if not (part:IsA("MeshPart") and w * d > area * 0.4) then -- (a whole building in one piece isn't in the way)
				local function tidy(n)
					return math.floor(n * 100 + 0.5) / 100
				end
				table.insert(solids, { tidy(cf.X), tidy(cf.Z), tidy(w), tidy(d) })
			end
		end
	end
	local ray = RaycastParams.new()
	ray.RespectCanCollide, ray.FilterDescendantsInstances = true, skip
	local across, down = math.ceil(x1 - x0), math.ceil(z1 - z0)
	local function open(x, z, w, d)
		for _, b in solids do
			if overlaps(x, z, w, d, b[1], b[2], b[3], b[4]) then
				return false
			end
		end
		return true
	end
	local function indoors(x, z)
		local from = origin * Vector3.new(x, 2.4, z)
		local floor = workspace:Raycast(from, Vector3.new(0, -3.2, 0), ray)
		return floor ~= nil and math.abs(floor.Position.Y - origin.Y) < 0.5 and workspace:Raycast(from, Vector3.new(0, 24, 0), ray) ~= nil
	end
	local seen, queue = {}, {}
	local function visit(i, k)
		local key = k * across + i + 1
		if i >= 0 and k >= 0 and i < across and k < down and not seen[key] then
			local x, z = x0 + i + 0.5, z0 + k + 0.5
			if open(x, z, 0.1, 0.1) and indoors(x, z) then
				seen[key] = true
				table.insert(queue, { i, k })
			end
		end
	end
	for away = 0, 4 do -- from the middle of the room, or the closest free floor to it
		for i = -away, away do
			for k = -away, away do
				if #queue == 0 then
					visit(math.floor(-x0) + i, math.floor(-z0) + k)
				end
			end
		end
	end
	local n = 1
	while queue[n] do
		local i, k = queue[n][1], queue[n][2]
		n += 1
		local x, z = x0 + i + 0.5, z0 + k + 0.5
		for _, step in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			if open(x + step[1] / 2, z + step[2] / 2, math.abs(step[1]) + 0.1, math.abs(step[2]) + 0.1) then -- (no wall in between)
				visit(i + step[1], k + step[2])
			end
		end
	end
	local mask = table.create(across * down, "0")
	for key in seen do
		mask[key] = "1"
	end
	-- floor right up against a wall: the stud itself is half wall
	for _, at in queue do
		for _, step in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local i, k = at[1] + step[1], at[2] + step[2]
			if i >= 0 and k >= 0 and i < across and k < down and not open(x0 + i + 0.5, z0 + k + 0.5, 0.1, 0.1) then
				mask[k * across + i + 1] = "1"
			end
		end
	end
	return { x0, x1, z0, z1 }, solids, table.concat(mask), #queue
end

-- Snaps so the edges of a machine always land on whole studs.
function Rooms.snap(value, width)
	local half = width % 2 == 1 and 0.5 or 0
	return math.floor(value - half + 0.5) + half
end

return Rooms
