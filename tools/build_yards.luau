--[[
	YardsBuilder: the bare lot in the north-west, between the river channel and Downtown, north of D1
	(owner's map notes, 2026-12-18: "give these areas more depth and details ... done with a purpose").
	Only runs in Studio, after WorldBuilder, CityBuilder and DowntownBuilder:
	  require(ServerStorage.YardsBuilder).all()   then CityBuilder.streaming()
	  - Depot St (stage Y_Road): from Downtown's west street (x -490) through a cut in its west sidewalk to the river.
	  - Metro Division 9 (stage Y_Buses): the city bus yard north of Depot St: rows of parked buses, the wash and
	    fuel canopy, the maintenance garage, the dispatch office.
	  - Arroyo Field (stage Y_Field): a worn little ballpark south-west of Depot St, with lights and bleachers.
	  - The police impound (stage Y_Impound): LDPD's tow yard south-east of Depot St, full of towed cars.
	Cars and buses here are scenery (never CurbCar): a city yard and a police lot are not for stealing from.
	Same rules as CityBuilder: every "cf" is on the ground, fronts face -Z.
]]

local B = require(script.Parent.CityBuilder)
local T = B.tools
local solid, deco, cyl, words, at, turn, prop, model, stage, tag = T.solid, T.deco, T.cyl, T.words, T.at, T.turn, T.prop, T.model, T.stage, T.tag
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local ASPHALT, YELLOW, WHITE, STEEL, DARK = rgb(60, 60, 60), rgb(196, 160, 56), rgb(210, 206, 196), rgb(140, 142, 140), rgb(30, 30, 32)
local CONCRETE, DIRT, GRASS = rgb(150, 146, 138), rgb(150, 112, 78), rgb(104, 112, 70)

local Y = {}
Y.LOT = { -912, -548, -1410, -936 } -- x from / to, z from / to
Y.ROAD = { z = -1190, wide = 26, x0 = -905, x1 = -509 } -- x1 = Downtown's street edge
Y.CUT = { -545, -509 } -- Downtown's west sidewalk, cut where Depot St goes through
Y.BUSES = { -900, -560, -1404, -1212 }
Y.FIELD = { -900, -736, -1168, -942 }
Y.IMPOUND = { -722, -560, -1168, -942 }

local function slab(f, box, color, mat, top)
	local w, d = box[2] - box[1], box[4] - box[3]
	return solid(f, V(w, 1.2, d), CFrame.new((box[1] + box[2]) / 2, (top or 0.05) - 0.6, (box[3] + box[4]) / 2), color, mat)
end

local function sign(f, cf, w, h, text, color, ink, legs)
	for _, x in { -w / 2 + 0.5, w / 2 - 0.5 } do
		deco(f, V(0.35, (legs or 3) + h, 0.35), cf * at(x, ((legs or 3) + h) / 2, 0.12), STEEL, M.Metal)
	end
	local s = deco(f, V(w, h, 0.18), cf * at(0, (legs or 3) + h / 2, 0), color, M.SmoothPlastic)
	words(s, text, ink, Enum.Font.GothamBold, Enum.NormalId.Front)
	return s
end

-- A fence round a box, with gaps: gaps = { { side, from, to } }, side "N", "S", "E" or "W".
local function fenceBox(f, box, height, gaps)
	local sides = {
		N = { V(box[1], 0, box[3]), V(box[2], 0, box[3]), "x" },
		S = { V(box[1], 0, box[4]), V(box[2], 0, box[4]), "x" },
		W = { V(box[1], 0, box[3]), V(box[1], 0, box[4]), "z" },
		E = { V(box[2], 0, box[3]), V(box[2], 0, box[4]), "z" },
	}
	for name, s in sides do
		local a, b, axis = s[1], s[2], s[3]
		local cuts = {}
		for _, g in gaps or {} do
			if g[1] == name then
				table.insert(cuts, { g[2], g[3] })
			end
		end
		table.sort(cuts, function(p, q)
			return p[1] < q[1]
		end)
		local from = axis == "x" and a.X or a.Z
		local to = axis == "x" and b.X or b.Z
		local function piece(u0, u1)
			if u1 - u0 > 1 then
				local p = axis == "x" and V(u0, 0, a.Z) or V(a.X, 0, u0)
				local q = axis == "x" and V(u1, 0, a.Z) or V(a.X, 0, u1)
				T.fence(f, p, q, height)
			end
		end
		for _, c in cuts do
			piece(from, c[1])
			from = c[2]
		end
		piece(from, to)
	end
end

-- A security camera on a bracket (the same as Cresta Heights'): Server.Wanted watches through it.
local function camera(f, base, look, place)
	local m = model(f, "SecurityCamera")
	m:SetAttribute("Place", place)
	local spot = (base * at(0, 0, -1.5)).Position
	local face = CFrame.lookAt(spot, look)
	deco(m, V(0.5, 0.5, 0.12), base * at(0, -0.5, -0.06), STEEL, M.Metal)
	deco(m, V(0.16, 0.16, 1.5), base * at(0, -0.5, -0.75), STEEL, M.Metal)
	local body = prop(m, "SecurityCamera", CFrame.new(), 0.85)
	body.CFrame = face
	body.CanQuery = true -- a bullet can find it
	local lens = deco(m, V(0.09, 0.09, 0.05), face * at(0.2, -0.02, -0.74), rgb(190, 30, 24), M.Neon)
	lens.Name = "Lens"
	local light = Instance.new("PointLight")
	light.Name, light.Color, light.Range, light.Brightness = "Light", rgb(255, 40, 30), 2, 0.15
	light.Parent = lens
	m.PrimaryPart = body
	m.WorldPivot = base * at(0, -0.62, -1.5)
	tag(m, "SecurityCamera")
	return m
end

-- A tall pole with lamps on top, lit at night like the streetlights.
local function lightPole(f, cf, tall, heads)
	cyl(f, tall, 1.1, cf * at(0, tall / 2, 0), STEEL, M.Metal)
	deco(f, V(heads * 2.4 + 1, 0.5, 0.5), cf * at(0, tall, 0), STEEL, M.Metal)
	for k = 1, heads do
		local x = (k - (heads + 1) / 2) * 2.4
		local lamp = deco(f, V(1.8, 1.1, 1.2), cf * at(x, tall + 0.9, -0.3) * CFrame.Angles(-0.3, 0, 0), rgb(220, 214, 190), M.Neon)
		local light = Instance.new("SpotLight")
		light.Range, light.Brightness, light.Angle, light.Face = 70, 2.2, 75, Enum.NormalId.Front
		light.Color, light.Enabled = rgb(255, 224, 170), false
		light.Parent = lamp
		tag(lamp, "StreetLamp")
	end
end

function Y.ground()
	local L = Y.LOT
	workspace.Terrain:FillBlock(CFrame.new((L[1] + L[2]) / 2, 31, (L[3] + L[4]) / 2), V(L[2] - L[1], 60, L[4] - L[3]), M.Air)
	-- Downtown's west sidewalk and fence open where Depot St comes through
	local d = workspace.City:FindFirstChild("D_Ground")
	local z0, z1 = Y.ROAD.z - Y.ROAD.wide / 2, Y.ROAD.z + Y.ROAD.wide / 2
	local cut = 0
	if d then
		for _, p in d:GetDescendants() do
			if p:IsA("BasePart") and p.Name ~= "Asphalt" then
				local lo, hi = p.Position.Z - p.Size.Z / 2, p.Position.Z + p.Size.Z / 2
				local x = p.Position.X
				if x > Y.CUT[1] - 3 and x < Y.CUT[2] and lo < z0 and hi > z1 and p.Size.X < 40 and p.Size.Z > 60 then
					-- split it: the part north of the road and the part south of it
					local north = p:Clone()
					north.Size = V(p.Size.X, p.Size.Y, z0 - lo)
					north.CFrame = p.CFrame * CFrame.new(0, 0, ((lo + z0) / 2) - p.Position.Z)
					north.Parent = p.Parent
					local south = p
					south.Size = V(p.Size.X, p.Size.Y, hi - z1)
					south.CFrame = CFrame.new(p.Position.X, p.Position.Y, (z1 + hi) / 2) * (p.CFrame - p.CFrame.Position)
					cut += 1
				elseif x > Y.CUT[1] - 3 and x < Y.CUT[2] and p.Position.Z > z0 - 1 and p.Position.Z < z1 + 1 and p.Size.Magnitude < 40 then
					p:Destroy() -- posts, kerb bits, a tree in the way
					cut += 1
				end
			end
		end
		-- the chain-link fence models: rebuilt in two pieces
		for _, m in d:GetChildren() do
			if m:IsA("Model") and m.Name == "Fence" then
				local box, size = m:GetBoundingBox()
				if math.abs(box.Position.X - (-543)) < 3 and size.Z > 60 and box.Position.Z - size.Z / 2 < z0 and box.Position.Z + size.Z / 2 > z1 then
					local lo, hi = box.Position.Z - size.Z / 2, box.Position.Z + size.Z / 2
					local x = box.Position.X
					local h = size.Y - 0.3
					m:Destroy()
					T.fence(d, V(x, 0.6, lo + 0.15), V(x, 0.6, z0 - 2), h)
					T.fence(d, V(x, 0.6, z1 + 2), V(x, 0.6, hi - 0.15), h)
					cut += 1
				end
			end
		end
	end
	return cut
end

function Y.road()
	local cut = Y.ground()
	return stage("Y_Road", function(f)
		local R = Y.ROAD
		local len = R.x1 - R.x0
		local c = CFrame.new((R.x0 + R.x1) / 2, 0, R.z) * turn(pi / 2) -- along X
		solid(f, V(R.wide, 1.2, len), c * at(0, -0.65, 0), ASPHALT, M.Asphalt)
		for z = -len / 2 + 6, len / 2 - 6, 14 do
			deco(f, V(0.3, 0.05, 7), c * at(0, -0.03, z), YELLOW, M.SmoothPlastic)
		end
		for _, x in { -R.wide / 2 + 0.8, R.wide / 2 - 0.8 } do
			deco(f, V(0.3, 0.05, len - 40), c * at(x, -0.03, 20), WHITE, M.SmoothPlastic)
		end
		-- a sidewalk on each side, west of Downtown
		for _, s in { -1, 1 } do
			local z = R.z + s * (R.wide / 2 + 3.5)
			solid(f, V(len - 36, 0.7, 7), CFrame.new((R.x0 + R.x1) / 2 - 18, 0.25, z), CONCRETE, M.Concrete)
		end
		local r = Random.new(9)
		for _ = 1, 14 do
			deco(f, V(r:NextNumber(3, 8), 0.04, r:NextNumber(2, 5)), CFrame.new(r:NextNumber(R.x0 + 10, R.x1 - 10), -0.04, R.z + r:NextNumber(-9, 9)) * turn(r:NextNumber(0, 3)), rgb(42, 42, 44), M.Asphalt)
		end
		for x = R.x0 + 40, R.x1 - 60, 80 do
			for _, s in { -1, 1 } do
				local z = R.z + s * (R.wide / 2 + 5.5)
				T.streetLamp(f, CFrame.lookAt(V(x + (s > 0 and 40 or 0), 0.6, z), V(x + (s > 0 and 40 or 0), 0.6, R.z)))
			end
		end
		-- the end at the river: barrier and signs
		deco(f, V(1, 2.8, R.wide), CFrame.new(R.x0 - 1, 1.4, R.z), rgb(226, 190, 40), M.SmoothPlastic)
		for k = -2, 2 do
			deco(f, V(1.1, 0.6, 2.4), CFrame.new(R.x0 - 1, 2.2, R.z + k * 5), DARK, M.SmoothPlastic)
		end
		local s = sign(f, CFrame.lookAt(V(-530, 0.6, R.z - R.wide / 2 - 4), V(-530, 0.6, R.z - R.wide / 2 - 14)) * turn(pi / 2), 6, 1.2, "DEPOT ST", rgb(30, 90, 60), WHITE, 7)
		words(s, "DEPOT ST", WHITE, Enum.Font.Oswald, Enum.NormalId.Back)
	end) .. " | " .. cut .. " Downtown pieces opened"
end

function Y.buses()
	local A = Y.BUSES
	return stage("Y_Buses", function(f)
		slab(f, A, rgb(70, 70, 70), M.Asphalt)
		fenceBox(f, A, 10, { { "S", -880, -850 }, { "S", -640, -610 } })
		local r = Random.new(77)
		-- painted bays and the buses in them: four rows, noses to the aisle
		local rows = { -1384, -1338, -1288, -1242 }
		for i, z in rows do
			local face = i % 2 == 1 and 0 or pi -- rows face each other across the aisles
			for x = -868, -700, 12.5 do
				deco(f, V(0.3, 0.05, 40), CFrame.new(x - 6.25, 0.07, z), WHITE, M.SmoothPlastic)
				if r:NextNumber() < 0.82 then
					local bus = prop(f, "Bus", CFrame.new(x, 0.05, z) * turn(face + r:NextNumber(-0.02, 0.02)), nil, true)
					bus.Name = "Bus"
				end
			end
		end
		-- the wash and fuel canopy
		local cc = CFrame.new(-650, 0.05, -1316)
		for _, x in { -18, 18 } do
			for _, z in { -24, 0, 24 } do
				solid(f, V(1.6, 16, 1.6), cc * at(x, 8, z), rgb(200, 196, 186), M.Metal)
			end
		end
		solid(f, V(44, 1.6, 58), cc * at(0, 16.8, 0), rgb(214, 210, 200), M.Metal)
		deco(f, V(44.4, 1.2, 0.3), cc * at(0, 16.4, -29.1), rgb(196, 112, 52), M.SmoothPlastic)
		for _, x in { -8, 8 } do
			solid(f, V(3, 1, 10), cc * at(x, 0.55, 0), CONCRETE, M.Concrete)
			solid(f, V(2.2, 6, 1.6), cc * at(x, 3.5, 0), rgb(176, 170, 160), M.Metal)
			deco(f, V(1.6, 1.4, 0.1), cc * at(x, 4.6, -0.85), DARK, M.Glass)
		end
		for k = 0, 3 do -- the wash brushes
			cyl(f, 1.6, 12, cc * at(-12 + k * 8, 6, 22) * CFrame.Angles(0, 0, pi / 2), rgb(46, 74, 120), M.Fabric)
		end
		for k = 1, 8 do
			lightPole(f, CFrame.new(-890 + (k % 4) * 60, 0.05, k <= 4 and -1362 or -1264), 26, 2)
		end
		-- the maintenance garage: brick, three tall doors, a roof sign
		local g = CFrame.lookAt(V(-600, 0.05, -1366), V(-600, 0.05, -1376)) -- doors face the yard (south)
		solid(f, V(70, 22, 40), g * at(0, 11, -14), rgb(150, 92, 70), M.Brick)
		deco(f, V(71, 1.2, 41), g * at(0, 22.6, -14), rgb(90, 86, 80), M.Concrete)
		for k = -1, 1 do
			deco(f, V(16, 17, 0.3), g * at(k * 22, 8.5, 6.1), rgb(160, 160, 150), M.CorrodedMetal)
			for y = 1, 16, 1.2 do
				deco(f, V(16, 0.12, 0.35), g * at(k * 22, y, 6.2), rgb(120, 120, 112), M.Metal)
			end
			T.wallLamp(f, g * at(k * 22, 18.4, 6.6))
		end
		local plate = deco(f, V(30, 3, 0.3), g * at(0, 20.2, 6.3), rgb(226, 220, 204), M.SmoothPlastic)
		words(plate, "DIVISION 9  MAINTENANCE", rgb(40, 40, 42), Enum.Font.Oswald, Enum.NormalId.Front)
		prop(f, "RoofHVAC", g * at(-20, 23.2, -20), nil, true)
		prop(f, "RoofHVAC", g * at(14, 23.2, -10), nil, true)
		-- dispatch office by the gate
		local o = CFrame.lookAt(V(-600, 0.05, -1228), V(-600, 0.05, -1240))
		solid(f, V(26, 10, 12), o * at(0, 5, 0), rgb(196, 184, 160), M.Plaster)
		deco(f, V(27, 0.8, 13), o * at(0, 10.4, 0), rgb(90, 86, 80), M.Concrete)
		for _, x in { -8, 2 } do
			local w = deco(f, V(6, 3.4, 0.2), o * at(x, 5.6, 6.05), rgb(50, 56, 60), M.Glass)
			w.Transparency = 0.25
			tag(deco(f, V(5.6, 3, 0.1), o * at(x, 5.6, 5.9), rgb(36, 36, 38), M.SmoothPlastic), "NightWindow")
		end
		T.wallLamp(f, o * at(9, 8.4, 6.4))
		sign(f, CFrame.lookAt(V(-865, 0.05, -1208), V(-865, 0.05, -1200)), 14, 3.2, "LOS DIABLOS METRO\nDIVISION 9  BUS YARD", rgb(226, 220, 204), rgb(150, 74, 36), 2)
		sign(f, CFrame.lookAt(V(-625, 0.05, -1208), V(-625, 0.05, -1200)), 8, 2, "EMPLOYEES ONLY\nNO PUBLIC ACCESS", rgb(226, 220, 204), rgb(150, 30, 26), 2)
		T.dumpster(f, CFrame.lookAt(V(-560 - 6, 0.05, -1300), V(-570, 0.05, -1300)))
		for k = 0, 5 do
			prop(f, "Drum", CFrame.new(-664 + k * 2.4, 0.05, -1394) * turn(r:NextNumber(0, 6)), nil, true)
		end
	end)
end

function Y.field()
	local A = Y.FIELD
	return stage("Y_Field", function(f)
		local r = Random.new(5)
		slab(f, A, GRASS, M.Grass, 0.1)
		-- home plate in the south-east corner, the diamond opening north-west
		local home = CFrame.new(A[2] - 30, 0.1, A[4] - 30) * turn(pi / 4) -- facing out to the field (north-west)
		local function dirt(cf, size)
			deco(f, size, cf, DIRT, M.Ground)
		end
		dirt(home * at(0, 0.06, -42) * turn(pi / 4), V(70, 0.1, 70)) -- the infield
		local grass = deco(f, V(46, 0.12, 46), home * at(0, 0.07, -42) * turn(pi / 4), GRASS, M.Grass)
		grass.Color = GRASS:Lerp(rgb(130, 126, 80), 0.3)
		cyl(f, 0.6, 9, home * at(0, 0.2, -42), DIRT, M.Ground) -- the mound
		for _, b in { { 0, 0 }, { 30, -30 }, { 0, -60 }, { -30, -30 } } do
			deco(f, V(1.4, 0.2, 1.4), home * at(b[1] * 0.9, 0.2, b[2] * 0.9) * turn(pi / 4), WHITE, M.SmoothPlastic)
		end
		for _, s in { -1, 1 } do -- foul lines
			deco(f, V(0.4, 0.05, 120), home * turn(s * pi / 4) * at(0, 0.14, -60), WHITE, M.SmoothPlastic)
		end
		-- the backstop: tall chain-link behind home
		for k = -2, 2 do
			local a = home * turn(pi + k * 0.3) * at(0, 0, -14)
			local b = home * turn(pi + (k + 1) * 0.3) * at(0, 0, -14)
			if k < 2 then
				T.fence(f, a.Position, b.Position, 16)
			end
		end
		-- dugouts and bleachers along the baselines
		for _, s in { -1, 1 } do
			local d = home * turn(s * pi / 4) * at(-s * 10, 0, -30) * turn(-s * pi / 2)
			solid(f, V(18, 0.8, 6), d * at(0, 0.4, 0), CONCRETE, M.Concrete)
			solid(f, V(18, 6, 0.6), d * at(0, 3.4, 3), rgb(160, 156, 146), M.Concrete)
			solid(f, V(19, 0.5, 7), d * at(0, 6.6, 0.4), rgb(70, 74, 82), M.Metal)
			solid(f, V(16, 0.6, 1.2), d * at(0, 1.6, 2), rgb(120, 96, 70), M.Wood)
			local bl = home * turn(s * pi / 4) * at(-s * 22, 0, -56) * turn(-s * pi / 2)
			for k = 0, 4 do
				solid(f, V(24, 0.4, 2), bl * at(0, 0.8 + k * 1.2, k * 2), rgb(170, 170, 166), M.Metal)
				deco(f, V(24, 1.2, 0.2), bl * at(0, 0.3 + k * 1.2, k * 2 - 1), STEEL, M.Metal)
			end
		end
		-- the outfield: fence round the open side, a scoreboard, the lights
		fenceBox(f, A, 8, { { "E", A[4] - 70, A[4] - 50 } })
		local sb = CFrame.lookAt(V(A[1] + 30, 0.1, A[3] + 30), (home * at(0, 0, 0)).Position)
		for _, x in { -6, 6 } do
			solid(f, V(0.8, 14, 0.8), sb * at(x, 7, 0.6), STEEL, M.Metal)
		end
		local board = solid(f, V(18, 8, 0.6), sb * at(0, 16, 0), rgb(30, 54, 40), M.Metal)
		words(board, "ARROYO FIELD\nHOME  0   VISITORS  0", rgb(226, 220, 200), Enum.Font.Oswald, Enum.NormalId.Front)
		for _, p in { { A[1] + 6, A[3] + 6 }, { A[2] - 6, A[3] + 6 }, { A[1] + 6, A[4] - 6 }, { A[2] - 6, A[4] - 70 } } do
			lightPole(f, CFrame.lookAt(V(p[1], 0.1, p[2]), (home * at(0, 0, -50)).Position * V(1, 0, 1) + V(0, 0.1, 0)), 42, 3)
		end
		sign(f, CFrame.lookAt(V(A[2] + 0.5, 0.1, A[4] - 76), V(A[2] + 10, 0.1, A[4] - 76)), 10, 2.4, "ARROYO FIELD\nCITY OF LOS DIABLOS  PARKS", rgb(46, 84, 60), rgb(226, 220, 200), 2)
		for _ = 1, 8 do -- worn patches
			deco(f, V(r:NextNumber(5, 14), 0.1, r:NextNumber(4, 10)), CFrame.new(r:NextNumber(A[1] + 10, A[2] - 60), 0.12, r:NextNumber(A[3] + 10, A[4] - 60)) * turn(r:NextNumber(0, 3)), rgb(130, 118, 86), M.Ground)
		end
		T.trashCan(f, CFrame.new(A[2] - 8, 0.1, A[4] - 42))
		T.bench(f, CFrame.lookAt(V(A[2] - 12, 0.1, A[4] - 46), V(A[2] - 40, 0.1, A[4] - 46)))
	end)
end

function Y.impound()
	local A = Y.IMPOUND
	return stage("Y_Impound", function(f)
		local r = Random.new(31)
		slab(f, A, rgb(76, 74, 70), M.Asphalt)
		fenceBox(f, A, 12, { { "N", -620, -596 } })
		-- razor wire on top
		for _, e in { { V(A[1], 0, A[3]), V(A[2], 0, A[3]) }, { V(A[2], 0, A[3]), V(A[2], 0, A[4]) }, { V(A[2], 0, A[4]), V(A[1], 0, A[4]) }, { V(A[1], 0, A[4]), V(A[1], 0, A[3]) } } do
			for _, h in { 12.5, 13.1 } do
				deco(f, V(0.1, 0.1, (e[2] - e[1]).Magnitude), CFrame.lookAt((e[1] + e[2]) / 2 + V(0, h, 0), e[2] + V(0, h, 0)), STEEL, M.Metal)
			end
		end
		-- rows of towed cars, some smashed, tagged with orange stickers
		local KINDS = { "Car1", "Car2", "Car3", "Car4", "Car5", "Beater1", "Beater2", "Beater3", "Beater4", "Beater5", "Pickup1", "Wreck" }
		for z = A[3] + 18, A[4] - 30, 26 do
			for x = A[1] + 12, A[2] - 50, 9.5 do
				if r:NextNumber() < 0.8 then
					local car = prop(f, KINDS[r:NextInteger(1, #KINDS)], CFrame.new(x, 0.05, z) * turn((z // 26) % 2 == 0 and 0 or pi) * turn(r:NextNumber(-0.06, 0.06)), nil, true)
					car.Name = "Towed"
					deco(f, V(1.6, 1.2, 0.05), CFrame.new(x + 1.2, 3.4, z) * turn(r:NextNumber(-0.1, 0.1)), rgb(236, 120, 40), M.SmoothPlastic)
				end
			end
		end
		-- the tow trucks by the office, the office, the gate
		for k = 0, 2 do
			prop(f, "TowTruck", CFrame.new(A[2] - 30, 0.05, A[3] + 30 + k * 30) * turn(pi / 2), nil, true) -- its front is +Z
		end
		local o = CFrame.lookAt(V(A[2] - 14, 0.05, A[4] - 22), V(A[2] - 30, 0.05, A[4] - 22))
		solid(f, V(18, 10, 12), o * at(0, 5, 0), rgb(176, 170, 156), M.Concrete)
		deco(f, V(19, 0.8, 13), o * at(0, 10.4, 0), rgb(80, 78, 74), M.Concrete)
		local w = deco(f, V(8, 3, 0.2), o * at(-3, 5.4, -6.05), rgb(50, 56, 60), M.Glass)
		w.Transparency = 0.25
		for x = -7, 1, 1 do
			deco(f, V(0.15, 3, 0.15), o * at(x, 5.4, -6.25), DARK, M.Metal) -- bars
		end
		deco(f, V(3.6, 7.4, 0.2), o * at(5, 3.7, -6.05), rgb(96, 100, 104), M.Metal)
		T.wallLamp(f, o * at(5, 8.6, -6.4))
		camera(f, o * at(-8, 9.6, -6.1), V((A[1] + A[2]) / 2, 0, (A[3] + A[4]) / 2), "the police impound")
		camera(f, CFrame.lookAt(V(-596, 13, A[3] + 0.5), V(-596, 13, A[3] - 10)), V(-608, 0, A[3] - 20), "the police impound gate")
		sign(f, CFrame.lookAt(V(-580, 0.05, A[3] - 1), V(-580, 0.05, A[3] - 10)), 12, 3.2, "LOS DIABLOS POLICE\nOFFICIAL POLICE GARAGE  IMPOUND", rgb(32, 46, 80), rgb(226, 220, 204), 2)
		sign(f, CFrame.lookAt(V(-640, 0.05, A[3] - 1), V(-640, 0.05, A[3] - 10)), 7, 2, "NO TRESPASSING\nAREA UNDER SURVEILLANCE", rgb(226, 220, 204), rgb(150, 30, 26), 2)
		for _, p in { { A[1] + 4, A[3] + 4 }, { A[2] - 4, A[3] + 4 }, { A[1] + 4, A[4] - 4 }, { A[2] - 4, A[4] - 4 } } do
			lightPole(f, CFrame.lookAt(V(p[1], 0.05, p[2]), V((A[1] + A[2]) / 2, 0.05, (A[3] + A[4]) / 2)), 28, 2)
		end
	end)
end

function Y.all()
	local out = {}
	for _, step in { Y.road, Y.buses, Y.field, Y.impound } do
		local ok, r = pcall(step)
		table.insert(out, tostring(r))
		if not ok then
			break
		end
		task.wait()
	end
	return table.concat(out, "\n")
end

return Y
