--[[
	EstatesBuilder: every house in The Hills is a home (owner, 2026-12-19: "make every house already furnished,
	and then you can change it ... use it for your product, or just to live and place your cars there").
	Takes the villas (HeightsBuilder, CH_Villas) and the mansions (HillsBuilder, H_Mansions) as they stand and
	opens them up: a hollow house with a kitchen, a bedroom and furniture you can see before you rent it, a back
	door to the pool, a garage with a gate (attribute Garage = the address: Server.Property says who opens it,
	Server.Cars lifts it for the renter's car), a drive that meets the road, and foundations down to the ground.
	Nothing moves and no address changes. Safe to run again. Only runs in Studio, after HeightsBuilder.all(),
	HillsBuilder.mansions(), LandBuilder.land() and every CityBuilder.homes():
	  require(ServerStorage.EstatesBuilder).all()   then CityBuilder.streaming()
	A house's frame L is its lot: on the pad at the street, -Z = the street, the view behind (+Z).
]]

local CollectionService = game:GetService("CollectionService")
local T = require(script.Parent.CityBuilder).tools
local Kit = require(script.Parent.KitBuilder)
local solid, deco, words, at, turn, prop, model = T.solid, T.deco, T.words, T.at, T.turn, T.prop, T.model
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local DARK, CONCRETE, STONE = rgb(30, 30, 32), rgb(166, 162, 154), rgb(132, 122, 106)

local E = {}

local only = RaycastParams.new()
only.FilterType = Enum.RaycastFilterType.Include
only.FilterDescendantsInstances = { workspace.Terrain }
local function ground(p)
	local hit = workspace:Raycast(V(p.X, 700, p.Z), V(0, -1000, 0), only)
	return hit and hit.Position.Y or 0
end

-- What each kind of house is. box = the house (middle of its floor in L, size), holes as in Kit.hollow.
E.KINDS = {
	Villa = {
		pad = V(52, 1, 54), box = V(36, 11, 28), at = V(-6, 0, 26),
		holes = {
			{ "Front", 2, 0, 3.8, 7.6, "door" }, { "Front", 11, 2.2, 8, 5.6, "pane" }, { "Front", -11, 2.2, 8, 5.6, "pane" },
			{ "Back", -8, 1, 14, 7.6, "pane" }, { "Back", 3, 0, 3.8, 7.6, "door" }, { "Back", 11, 1, 10, 7.6, "pane" },
			{ "Left", 0, 2.4, 10, 5, "pane" },
		},
		garage = V(12.6, 10, 24), garageAt = V(18.8, 0, 24), gate = 10,
		drive = { 13.2, 24.4 }, walk = { -5.6, -2.4 },
		wall = 5.6, partition = -0.5, kitchen = { -3, 10 }, island = V(9.5, 0, 3),
		furniture = {
			{ "Rug", -3.5, -6.5, 0 }, { "TV", -3.5, -12, 2 }, { "CoffeeTable", -3.5, -7, 0 }, { "Sofa", -3.5, -2.6, 0 },
			{ "Armchair", -10, -7, 3 }, { "FloorLamp", -7.4, -12, 0 }, { "FloorBed", -13.6, 9.4, 3 }, { "FloorLamp", -16, 12.6, 0 },
		},
		bed = 9.4,
	},
	Mansion = {
		pad = V(64, 1, 70), box = V(36, 11, 38), at = V(-9, 0, 36),
		holes = {
			{ "Front", 3, 0, 3.8, 7.6, "door" }, { "Front", 12, 2.2, 7, 5.6, "pane" }, { "Front", -10, 2.2, 12, 5.6, "pane" },
			{ "Back", -9, 1, 14, 7.6, "pane" }, { "Back", 3, 0, 3.8, 7.6, "door" }, { "Back", 12, 1, 9, 7.6, "pane" },
			{ "Left", 0, 2.4, 14, 5, "pane" }, { "Right", 13, 1, 8, 7.6, "pane" },
		},
		garage = V(17.5, 11, 26), garageAt = V(18.25, 0, 30), gate = 14,
		drive = { 11, 25.5 },
		wall = 8, partition = -1, kitchen = { -8, 7 }, island = V(9, 0, -1),
		furniture = {
			{ "Rug", -1.5, -11, 0 }, { "TV", -1.5, -17, 2 }, { "CoffeeTable", -1.5, -11, 0 }, { "Sofa", -1.5, -6.6, 0 },
			{ "Armchair", -8.5, -11, 3 }, { "FloorLamp", -5.6, -17, 0 }, { "FloorBed", -13.6, 12.6, 3 }, { "FloorLamp", -16, 16.6, 0 },
			{ "Sofa", 10, 11, 2 }, { "CoffeeTable", 10, 14.6, 0 }, { "FloorLamp", 15.6, 11, 0 },
		},
		bed = 12.6,
	},
}

local function bench(f, c, long) -- a run of kitchen counter. c = the floor, middle of it, -Z = the room
	solid(f, V(long, 3, 2), c * at(0, 1.5, 0), rgb(226, 222, 212), M.Wood)
	deco(f, V(long, 0.4, 1.8), c * at(0, 0.2, -0.02), DARK, M.Wood)
	solid(f, V(long + 0.1, 0.22, 2.2), c * at(0, 3.1, -0.05), rgb(74, 72, 70), M.Marble)
	for x = -long / 2 + 1, long / 2 - 0.9, 1.9 do -- the doors
		deco(f, V(1.75, 2.3, 0.08), c * at(x, 1.65, -1.03), rgb(214, 208, 196), M.Wood)
		deco(f, V(0.08, 0.7, 0.1), c * at(x + 0.65, 2.2, -1.1), rgb(120, 112, 96), M.Metal)
	end
end

-- The inside. F = the middle of the floor, -Z = the front door. W, D = the floor between the walls.
local function inside(f, F, W, D, k)
	local wallColor = rgb(224, 218, 206)
	-- the kitchen on the wall by the garage: counters, a stove, a sink, cabinets, the fridge, an island
	local z0, z1 = k.kitchen[1], k.kitchen[2]
	local run = F * at(W / 2 - 1.05, 0, (z0 + z1) / 2) * turn(pi / 2)
	bench(f, run, z1 - z0)
	deco(f, V(2.6, 0.06, 1.7), run * at(1.5, 3.24, -0.05), rgb(22, 22, 24), M.Glass) -- the hob
	deco(f, V(2.6, 2.2, 0.1), run * at(1.5, 1.6, -1.07), rgb(40, 40, 42), M.Metal) -- the oven under it
	deco(f, V(2.2, 0.06, 1.2), run * at(-3.4, 3.23, -0.1), rgb(170, 172, 172), M.DiamondPlate) -- the sink
	deco(f, V(0.14, 1, 0.14), run * at(-3.4, 3.7, 0.7), rgb(190, 192, 192), M.Metal)
	deco(f, V(0.14, 0.14, 0.8), run * at(-3.4, 4.2, 0.35), rgb(190, 192, 192), M.Metal)
	deco(f, V(z1 - z0, 2.4, 1.2), run * at(0, 7.2, 0.4), rgb(226, 222, 212), M.Wood)
	deco(f, V(z1 - z0, 1.9, 0.06), run * at(0, 4.8, 0.97), rgb(196, 192, 184), M.Slate)
	prop(f, "Fridge", F * at(W / 2 - 1.5, 0, z0 - 1.6) * turn(pi / 2), nil, true)
	local top = F * CFrame.new(k.island)
	solid(f, V(2.4, 3, 6), top * at(0, 1.5, 0), rgb(92, 84, 74), M.Wood)
	solid(f, V(3.2, 0.24, 7), top * at(0, 3.12, 0), rgb(210, 206, 198), M.Marble)
	-- the bedroom in the back corner, its doorway near the living room
	local right, deep, tall = k.partition, D / 2, k.box.Y - 0.9
	local gap0, gap1 = right - 5.2, right - 1.2
	solid(f, V(gap0 + W / 2, tall, 0.4), F * at((gap0 - W / 2) / 2, tall / 2, k.wall), wallColor, M.Plaster)
	solid(f, V(right - gap1, tall, 0.4), F * at((right + gap1) / 2, tall / 2, k.wall), wallColor, M.Plaster)
	solid(f, V(gap1 - gap0, tall - 7.8, 0.4), F * at((gap0 + gap1) / 2, 7.8 + (tall - 7.8) / 2, k.wall), wallColor, M.Plaster)
	solid(f, V(0.4, tall, deep - k.wall), F * at(right, tall / 2, (deep + k.wall) / 2), wallColor, M.Plaster)
	deco(f, V(0.35, 3.6, 5.8), F * at(-W / 2 + 0.2, 1.8, k.bed), rgb(96, 72, 54), M.Wood) -- the headboard
	solid(f, V(1.2, 1.7, 1.2), F * at(-W / 2 + 0.8, 0.85, k.bed - 3), rgb(96, 72, 54), M.Wood)
	-- furniture that becomes yours when you rent it (attribute Comes: Server.Property furnish)
	for _, it in k.furniture do
		local kind, cf = it[1], F * at(it[2], 0.06, it[3]) * turn(it[4] * pi / 2)
		local p
		if kind == "Rug" then
			p = deco(f, V(6, 0.12, 4), cf, rgb(122, 60, 50), M.Fabric)
		else
			p = prop(f, kind, cf, nil, true)
		end
		p:SetAttribute("Comes", kind)
	end
end

-- The edge of a pad, piece by piece: a stone wall where the hill stands above it, a foundation down to the
-- ground where it falls away.
local NOTCH = 10 -- how far into the lot the drive slopes
local function edges(f, L, x0, x1, z0, z1, d0, d1)
	local walls, feet = 0, 0
	local function side(a, b, out, front)
		local len = (b - a).Magnitude
		local n = math.ceil(len / 9)
		for i = 1, n do
			local p, q = a:Lerp(b, (i - 1) / n), a:Lerp(b, i / n)
			local high, low = -math.huge, math.huge
			for _, s in { 0.1, 0.5, 0.9 } do
				for _, off in { 1.2, 3 } do
					local y = ground(L * (p:Lerp(q, s) + out * off)) - L.Y
					high, low = math.max(high, y), math.min(low, y)
				end
			end
			local mid = (p + q) / 2
			local face = L * CFrame.lookAt(mid, mid + out)
			if high > 0.8 and not front then
				local h = math.min(high + 1.2, 26)
				solid(f, V(len / n + 0.05, h + 2, 1.4), face * at(0, h / 2 - 1, -0.5), STONE, M.Cobblestone)
				walls += 1
			end
			if low < -0.8 then
				local h = math.min(-low + 1.5, 60)
				solid(f, V(len / n + 0.05, h, 1), face * at(0, -0.9 - h / 2, 0.6), rgb(150, 146, 138), M.Concrete)
				feet += 1
			end
		end
	end
	side(V(x0, 0, z1), V(x1, 0, z1), V(0, 0, 1))
	side(V(x0, 0, z0), V(x0, 0, z1), V(-1, 0, 0))
	side(V(x1, 0, z0), V(x1, 0, z1), V(1, 0, 0))
	side(V(x0, 0, z0), V(d0, 0, z0), V(0, 0, -1), true)
	side(V(d1, 0, z0), V(x1, 0, z0), V(0, 0, -1), true)
	for _, x in { d0 - 0.3, d1 + 0.3 } do -- either side of the drive, where it dips or climbs
		solid(f, V(0.6, 5, NOTCH), L * at(x, -3, z0 + NOTCH / 2), rgb(150, 146, 138), M.Concrete)
	end
	return walls, feet
end

-- From the pad to the road, in strips, so it follows a road that climbs past a level lot.
local function apron(f, L, x0, x1, roads, back)
	local n = math.max(1, math.round((x1 - x0) / 2.4))
	local w = (x1 - x0) / n
	for i = 1, n do
		local x = x0 + (i - 0.5) * w
		local far
		for z = -2, -10, -0.5 do -- the first asphalt out from the lot
			local hit = workspace:Raycast(L * V(x, 6, z), V(0, -14, 0), roads)
			if hit then
				far = L:PointToObjectSpace(hit.Position) - V(0, 0, 0.8)
				break
			end
		end
		if far then
			local from, to = L * V(x, 0.02, back or 0.5), L * (far + V(0, 0.02, 0))
			local c = CFrame.lookAt((from + to) / 2, to, L.UpVector)
			solid(f, V(w + 0.1, back and 3 or 1, (to - from).Magnitude), c * at(0, back and -1.5 or -0.5, 0), CONCRETE, M.Concrete)
		end
	end
end

local function lease(door, L, x) -- the board on the grass; Server.Property hides it once somebody lives there
	local old = door:FindFirstChild("ForRent")
	if old then
		old:Destroy()
	end
	local board = deco(door, V(2.6, 1.7, 0.1), L * at(x, 3.2, -2.4), rgb(236, 232, 222), M.SmoothPlastic)
	board.Name = "ForRent"
	words(board, "FOR LEASE\nFURNISHED", rgb(120, 40, 34), Enum.Font.GothamBold, Enum.NormalId.Front)
	deco(board, V(0.18, 3.4, 0.18), L * at(x, 1.7, -2.3), DARK, M.Metal)
end

local function gone(p)
	if p then
		p:Destroy()
	end
end

local function like(a, b)
	return (a - b).Magnitude < 0.05
end

local function open(m, kind, address, homes, roads)
	local k = E.KINDS[kind]
	local L = m:GetAttribute("Lot") -- (kept from the first time: the slab is cut for the drive below)
	for _, p in m:GetChildren() do
		if not L and p:IsA("BasePart") and like(p.Size, k.pad) then
			L = p.CFrame * at(0, 0.5, -k.pad.Z / 2)
			m:SetAttribute("Lot", L)
			p:Destroy()
		end
	end
	assert(L, "no pad: " .. address)
	local tone, mat
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and (like(p.Size, V(1.6, 4.6, 1.6)) or like(p.Size, V(30, 10, 34))) then
			tone, mat = p.Color, p.Material
			break
		end
	end
	assert(tone, "no walls: " .. address)
	gone(m:FindFirstChild("Shell"))
	gone(m:FindFirstChild("Garage"))
	gone(m:FindFirstChild("Estate"))
	local extra = model(m, "Estate")
	-- the slab, with a notch where the drive slopes to meet the road
	local w, d0, d1 = k.pad.X / 2, k.drive[1], k.drive[2]
	for _, e in { { -w, w, NOTCH, k.pad.Z }, { -w, d0, 0, NOTCH }, { d1, w, 0, NOTCH } } do
		solid(extra, V(e[2] - e[1], 1, e[4] - e[3]), L * at((e[1] + e[2]) / 2, -0.5, (e[3] + e[4]) / 2), CONCRETE, M.Concrete)
	end
	-- the painted-on doors and windows, the solid boxes, the car in the drive, the old walls and columns
	local half, front = k.box / 2, k.at.Z - k.box.Z / 2
	for _, p in m:GetChildren() do
		local spot = p.Name == "Cypress" and L:PointToObjectSpace(p:GetBoundingBox().Position)
		if p.Name == "CurbCar" or p.Name == "Gate" or spot and spot.Z < 12 and spot.X > d0 - 2 and spot.X < d1 + 2 then -- (or a tree in the drive)
			p:Destroy()
		elseif p:IsA("BasePart") then
			local o, s = L:PointToObjectSpace(p.Position), p.Size
			local slats = p.Material == M.Wood and math.abs(s.Y - 10) < 0.05 and s.X < 1
			local flat = o.Y > 0.9 and o.Y < 9.4 and s.Y < 9.5 and not slats
			local onFront = math.abs(o.Z - front) < 0.9
			if flat and (onFront or math.abs(o.Z - (k.at.Z + half.Z)) < 0.9 or kind == "Mansion" and math.abs(o.Z - 43) < 0.9) and math.abs(o.X) < 26.8 and math.min(s.X, s.Z) < 0.6 then
				p:Destroy()
			elseif like(s, k.box) or like(s, k.garage) or like(s, V(54, 11, 26)) or kind == "Mansion" and like(s, V(56, 0.8, 28)) or kind == "Mansion" and (like(s, V(37, 0.8, 39)) or like(s, V(18.5, 0.8, 27))) then
				p:Destroy()
			elseif p.Material == M.Cobblestone and math.max(s.X, s.Z) > 50 then
				p:Destroy()
			elseif p.Material == M.Concrete and s.X == s.Z and (math.abs(s.X - 1.8) < 0.01 or math.abs(s.X - 2.4) < 0.01) and o.Y < 0 then
				p:Destroy()
			elseif kind == "Mansion" and (math.abs(s.Y - 7) < 0.01 and p.Material == M.Plaster or like(s, V(16, 0.08, 16))) or like(s, V(12, 0.1, 12)) then
				p:Destroy() -- the wall on the street and the old drive: again below, open at the garage
			end
		end
	end
	for _, p in m:GetChildren() do -- the old paper-thin sign and its post
		local l = p:IsA("BasePart") and p:FindFirstChildWhichIsA("SurfaceGui") and p:FindFirstChildWhichIsA("TextLabel", true)
		if l and l.Text:find("FOR LEASE") then
			for _, q in m:GetChildren() do
				if q ~= p and q:IsA("BasePart") and like(q.Size, V(0.18, 3.2, 0.18)) and (q.Position - p.Position).Magnitude < 2.5 then
					q:Destroy()
				end
			end
			p:Destroy()
		end
	end
	-- the house
	local box = solid(m, k.box, L * CFrame.new(k.at) * at(0, half.Y, 0), rgb(200, 200, 200), mat)
	box.Color = tone
	local F = L * CFrame.new(k.at) * at(0, 0.1, 0)
	local covered = kind == "Mansion"
	for _, p in m:GetChildren() do
		covered = covered or p:IsA("BasePart") and like(p.Size, V(37.2, 0.9, 29.2))
	end
	if not covered then
		solid(m, V(37.2, 0.9, 29.2), L * CFrame.new(k.at) * at(0, k.box.Y + 0.45, 0), DARK, M.Concrete)
	end
	Kit.hollow(box, { name = "Shell", fill = "villa", holes = k.holes, beams = false })
	local shell = m.Shell
	inside(shell, F, k.box.X - 1.6, k.box.Z - 1.6, k)
	local g = solid(m, k.garage, L * CFrame.new(k.garageAt) * at(0, k.garage.Y / 2, 0), rgb(200, 200, 200), mat)
	g.Color = tone
	Kit.hollow(g, { name = "Garage", fill = "garage", holes = { { "Front", 0, 0, k.gate, 8, "gate" } }, beams = false })
	m.Garage.Gate:SetAttribute("Garage", address)
	if kind == "Mansion" then
		for _, b in { { k.box, k.at }, { k.garage, k.garageAt } } do
			solid(m, V(b[1].X + 1, 0.8, b[1].Z + 1), L * CFrame.new(b[2]) * at(0, b[1].Y + 0.4, 0), rgb(60, 60, 62), M.Concrete)
		end
		for _, e in { { -32, -7 }, { -3, k.drive[1] - 0.5 }, { k.drive[2] + 0.5, 32 } } do
			solid(extra, V(e[2] - e[1], 7, 1), L * at((e[1] + e[2]) / 2, 3.5, 0.5), tone, M.Plaster).Color = tone
			deco(extra, V(e[2] - e[1] + 0.3, 0.35, 1.4), L * at((e[1] + e[2]) / 2, 7.15, 0.5), DARK, M.Concrete)
		end
		deco(extra, V(3.6, 0.1, 16), L * at(-5.4, 0.05, 8.6), rgb(150, 140, 124), M.Slate)
		for _, x in { d0 - 0.4, d1 + 0.4 } do -- the gates, standing open against the walls
			local leaf = model(extra, "OpenGate")
			local c = L * at(x, 0, 1.2)
			for z = 0, 6.4, 0.8 do
				deco(leaf, V(0.18, 6, 0.18), c * at(0, 3.1, z), DARK, M.Metal)
			end
			for _, y in { 0.4, 3, 6 } do
				deco(leaf, V(0.2, 0.25, 6.6), c * at(0, y, 3.2), DARK, M.Metal)
			end
		end
		local plate = deco(extra, V(2, 1, 0.12), L * at(-1.6, 4.6, -0.08), rgb(40, 40, 42), M.Metal)
		words(plate, address:match("%d+"), rgb(214, 196, 150), Enum.Font.Fondamento, Enum.NormalId.Front)
		for _, x in { -29, 0, 29 } do -- the deck stands on columns
			for _, z in { 78, 86 } do
				local p = L * at(x, 0, z)
				local h = p.Y - ground(p.Position) + 3
				if h > 3.4 then
					solid(extra, V(2.4, h, 2.4), CFrame.new(p.X, p.Y - 1 - h / 2, p.Z), rgb(150, 146, 138), M.Concrete)
				end
			end
		end
	end
	-- doors: the front one is the home's, the back one goes to the pool
	local address0 = homes:FindFirstChild(address)
	for _, d in shell:GetChildren() do
		local slab = d.Name == "Door" and d:FindFirstChild("Slab")
		if slab then
			slab.Color = rgb(96, 70, 48)
			if L:PointToObjectSpace(slab.Position).Z > k.at.Z then
				d:SetAttribute("Garage", address)
			else
				local door = address0 or deco(homes, V(4, 7.6, 0.6), CFrame.new(), DARK, M.SmoothPlastic)
				door.CFrame = CFrame.new(slab.Position) * (slab.CFrame - slab.Position)
				door.Name, door.Transparency, door.CanCollide = address, 1, false
				door:SetAttribute("Address", address)
				door:SetAttribute("Size", kind)
				door:SetAttribute("Out", "Cresta Heights")
				lease(door, L, kind == "Villa" and -14 or -12)
			end
		end
	end
	m:SetAttribute("Address", address)
	local room = deco(shell, V(k.box.X - 2.2, 0.2, k.box.Z - 2.2), F * at(0, 0.1, 0), DARK, M.SmoothPlastic)
	room.Name, room.Transparency, room.CanCollide = "Room", 1, false
	room:SetAttribute("Address", address)
	CollectionService:AddTag(room, "HomeRoom")
	-- the rails the road put across the way in
	local cut = 0
	for _, p in workspace:GetPartBoundsInBox(L * at((d0 + d1) / 2, 1, -4), V(d1 - d0 + 1, 8, 6)) do
		if (p.Parent.Name == "H_Road" or p.Parent.Name == "CH_Villas") and math.abs(L:PointToObjectSpace(p.Position).X - (d0 + d1) / 2) < (d1 - d0) / 2 + 4 and (p.Material == M.DiamondPlate or p.Material == M.Wood) then
			p:Destroy()
			cut += 1
		end
	end
	apron(extra, L, d0, d1, roads, NOTCH)
	if k.walk then
		apron(extra, L, k.walk[1], k.walk[2], roads)
	else
		apron(extra, L, -7, -3, roads)
	end
	local walls, feet = edges(extra, L, -w, w, 0, k.pad.Z, d0, d1)
	return ("%s: %d walls, %d foundations, %d rails"):format(address, walls, feet, cut)
end

function E.all()
	local City, homes = workspace.City, workspace:FindFirstChild("Homes")
	assert(homes, "run CityBuilder.homes() first")
	local roads = RaycastParams.new()
	roads.FilterType = Enum.RaycastFilterType.Include
	local lanes = {}
	for _, f in { City.H_Road, City.CH_Villas } do
		for _, p in f:GetChildren() do
			if p:IsA("BasePart") and p.Material == M.Asphalt then
				table.insert(lanes, p)
			end
		end
	end
	roads.FilterDescendantsInstances = lanes
	local out, mansions = {}, {}
	for _, m in City.CH_Villas:GetChildren() do
		if m.Name == "Villa" then
			table.insert(out, open(m, "Villa", m:GetAttribute("Address"), homes, roads))
			task.wait()
		end
	end
	for _, m in City.H_Mansions:GetChildren() do
		if m.Name == "Mansion" then
			table.insert(mansions, m)
		end
	end
	table.sort(mansions, function(a, b) -- numbered up the hill: Cresta Rd runs west
		return a:GetBoundingBox().X > b:GetBoundingBox().X
	end)
	for i, m in mansions do
		table.insert(out, open(m, "Mansion", m:GetAttribute("Address") or (800 + i * 20) .. " Cresta Rd", homes, roads))
		task.wait()
	end
	return table.concat(out, "\n")
end

return E
