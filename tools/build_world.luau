--[[
	WorldBuilder: the land under all of Los Diablos (docs/MAP.md, step 2): rough ground,
	The Hills, the desert, the coast and the ocean, the river channel, and the border fence
	from the river to the east edge. Districts get built on top of it later.
	Only runs in Studio, after CityBuilder and FlatsBuilder:
	  require(ServerStorage.WorldBuilder).all()
	The ground is terrain, written in slices (W.ground(first, last) does some of the rows) so
	Studio never freezes. It never touches the hills CityBuilder already made north of The Flats.
]]

local B = require(script.Parent.CityBuilder)
local T = B.tools
local solid, deco, at, turn, picture, model, stage = T.solid, T.deco, T.at, T.turn, T.picture, T.model, T.stage
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi

local W = {}
local seed = Random.new(5060)
local function rng01()
	return seed:NextNumber()
end

-- The whole map (docs/MAP.md, version 2: the owner asked for a smaller, tighter city on Dec 17)
W.EDGES = { West = -1460, East = 1820, North = -1420, South = 827 }
W.SEA_LEVEL = -3.5
W.RIVER = { X = -985, Wide = 120, North = -1380, South = 640 } -- the concrete channel
W.FENCE = { Z = 500, West = -925, East = 1820, Gap = { 1688, 1712 }, Check = { 893, 927 } } -- the border, the gap the back road uses, and the checkpoint
-- The back road (docs/MAP.md): dirt from Canyon Fwy south through the desert to the gap in the fence.
-- It is the only way to the gap: Hwy 66 has rails there, and the dirt road goes under it in a dry wash.
W.DIRT = {
	points = {
		{ 1500, -1153 }, { 1560, -990 }, { 1720, -880 }, { 1600, -720 }, { 1380, -660 }, { 1300, -520 }, { 1480, -430 }, { 1700, -400 },
		{ 1640, -260 }, { 1690, -150 }, { 1700, 40 }, { 1600, 160 }, { 1560, 300 }, { 1700, 360 }, { 1700, 470 }, { 1700, 640 },
	},
	wide = 16,
	wash = { 1693, -87 }, -- where it goes under Hwy 66
}
local LINEA = { 472, 1350, 56, 500 } -- La Línea: ground made of parts, like The Flats
local washAt -- how deep the dry wash is here (0 to 1), made with the roads below
local CHUNK = 128
local KEEP = { -904, 704, -864, -416 } -- CityBuilder.hills: x from / to, z from / to
local SAVED = -650 -- its front, with the sign, is left as it is; north of here WorldBuilder slopes it down to Downtown
local HILLS_END = -920 -- where that slope reaches the flat
local FLATS = { -381, 472, -381, 508 } -- The Flats: its ground is parts (streets, lots), so no terrain comes up there
-- Smooth terrain shows its top about 2 studs over the height it's written at, so open ground is
-- written at -2.4 and shows at about -0.4: under the streets (0) and the sidewalks (0.6).
local SHOWS = 2
-- Where there is a town (docs/MAP.md districts, plus room around them): flat ground.
local TOWNS = {
	{ -350, 350, -350, 500 }, { -910, -350, -350, 210 }, { -490, 350, -1380, -960 }, { 490, 1050, -1330, -960 },
	{ 490, 1050, -380, 56 }, { -1380, -1045, -1380, -380 }, { -1380, -1045, -380, 420 }, { 490, 1330, 70, 490 },
	{ -1050, -350, -490, -350 }, { 350, 490, -1420, 500 }, { 850, 970, 500, 827 }, { -1440, 420, -960, -900 }, { -925, -350, 290, 500 }, -- Frontera West
}

-- The coast: where the ocean starts, going north to south (from the map plan's picture).
local COAST = {}
do
	local function quad(a, c, b)
		for k = 1, 8 do
			local t = k / 8
			local u = 1 - t
			table.insert(COAST, { u * u * a[1] + 2 * u * t * c[1] + t * t * b[1], u * u * a[2] + 2 * u * t * c[2] + t * t * b[2] })
		end
	end
	table.insert(COAST, { -1400, -1420 })
	quad({ -1400, -1420 }, { -1370, -1100 }, { -1405, -800 })
	quad({ -1405, -800 }, { -1430, -560 }, { -1395, -380 })
	for _, p in { { -1395, 300 }, { -1260, 520 }, { -1100, 600 } } do
		table.insert(COAST, p)
	end
	quad({ -1100, 600 }, { -1020, 700 }, { -1050, 827 })
	table.insert(COAST, { -1050, 960 })
end
function W.coast(z) -- x of the shore at z: the ocean is west of it
	if z <= COAST[1][2] then
		return COAST[1][1]
	end
	for i = 1, #COAST - 1 do
		local a, b = COAST[i], COAST[i + 1]
		if z <= b[2] then
			return a[1] + (b[1] - a[1]) * (z - a[2]) / math.max(b[2] - a[2], 1e-3)
		end
	end
	return COAST[#COAST][1]
end

local function smooth(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function inTown(x, z, pad)
	for _, r in TOWNS do
		if x > r[1] - pad and x < r[2] + pad and z > r[3] - pad and z < r[4] + pad then
			return true
		end
	end
	return false
end

-- How high the ground is, and what it's made of.
function W.height(x, z)
	local open = inTown(x, z, 0) and 0 or (inTown(x, z, 90) and 0.4 or 1)
	local h = -2.4 + (math.noise(x / 180, z / 180, 1.3) * 3.2 + math.noise(x / 52, z / 52, 4.4) * 0.9) * open
	local kind = "dirt"
	-- The Hills
	local hills = smooth((-1640 - z) / 280) * smooth((560 - x) / 160)
	if hills > 0 then
		local ridge = 1 - math.abs(math.noise(x / 260, z / 260, 7.1)) * 1.6
		h += hills * (60 + ridge * 120 + math.noise(x / 70, z / 70, 2.2) * 18)
		if hills > 0.25 then
			kind = "hills"
		end
	end
	-- the back of the hills behind The Flats, sloping down to Downtown
	if x > KEEP[1] - 120 and x < KEEP[2] + 120 and z < SAVED + 40 and z > HILLS_END - 10 then
		local t = smooth((-430 - z) / 260) * smooth((z - HILLS_END) / (SAVED - HILLS_END + 60)) * smooth((x - KEEP[1] + 120) / 120) * smooth((KEEP[2] + 120 - x) / 120)
		local ridge = 1 - math.abs(math.noise(x / 210, z / 210, 3.3)) * 1.7
		local bumps = math.noise(x / 60, z / 60, 8.1) * 22 + math.noise(x / 24, z / 24, 1.7) * 7
		h = math.max(h, t * (95 + ridge * 110 + bumps) - 6)
		if t > 0.2 then
			kind = "hills"
		end
	end
	-- the desert: dunes, and flat-topped rocks
	local desert = smooth((x - 1080) / 220)
	if desert > 0 then
		h += desert * (math.noise(x / 130, z / 95, 9.1) * 6 + math.noise(x / 40, z / 40, 3.3) * 1.2)
		local rock = math.noise(x / 420, z / 420, 12.7)
		if rock > 0.22 then
			h += desert * math.min((rock - 0.22) * 520, 46)
		end
		if desert > 0.4 then
			kind = "desert"
		end
	end
	-- the dry wash the back road runs down, under Hwy 66
	local wash = washAt and washAt(x, z) or 0
	if wash > 0 then
		h += (-22 - h) * wash
		kind = "wash" -- dry: under sea level, but no water in it
	end
	-- the coast and the ocean floor
	local shore = x - W.coast(z)
	if shore < 70 then
		local beach = smooth(shore / 70)
		h = h * beach + (-6.5) * (1 - beach)
		if shore < 0 then
			h = math.max(-6.5 + shore * 0.07, -34)
		end
		kind = "beach"
	end
	-- the river: dug out, the concrete channel sits in it
	local r = W.RIVER
	if math.abs(x - r.X) < r.Wide / 2 and z > r.North - 40 and z < r.South + 40 then
		h = -16
		kind = "river"
	end
	if (x > FLATS[1] and x < FLATS[2] and z > FLATS[3] and z < FLATS[4]) or (x > LINEA[1] and x < LINEA[2] and z > LINEA[3] and z < LINEA[4]) then
		h = -8
		kind = "flats"
	end
	return h, kind
end

local function material(kind, x, z, slope, h)
	if kind == "beach" then
		return M.Sand
	elseif kind == "desert" then
		return slope > 5 and M.Sandstone or M.Sand
	elseif kind == "hills" then
		return slope > 6.5 and M.Sandstone or (slope > 3.4 and M.Ground or M.LeafyGrass)
	elseif kind == "river" then
		return M.Rock
	elseif kind == "wash" then
		return slope > 6 and M.Sandstone or M.Sand
	end
	return M.Ground
end

-- Writes rows of chunks first..last (each 128 studs north to south). Rows: 1 to W.ROWS.
W.ROWS = math.ceil((W.EDGES.South + 128 - (W.EDGES.North - 3)) / CHUNK)
function W.ground(first, last)
	local terrain = workspace.Terrain
	local x0, z0 = math.floor(W.EDGES.West / 4) * 4, math.floor((W.EDGES.North - 3) / 4) * 4 -- on the voxel grid
	for row = first or 1, last or W.ROWS do
		for col = 1, math.ceil((W.EDGES.East - W.EDGES.West) / CHUNK) do
			local cx, cz = x0 + (col - 1) * CHUNK, z0 + (row - 1) * CHUNK
			local n = CHUNK / 4
			local tops, kinds = {}, {}
			local low, high = math.huge, -math.huge
			for i = 0, n + 1 do
				tops[i], kinds[i] = {}, {}
				for k = 0, n + 1 do
					local h, kind = W.height(cx + i * 4 - 2, cz + k * 4 - 2)
					tops[i][k], kinds[i][k] = h, kind
					if i >= 1 and i <= n and k >= 1 and k <= n then
						low, high = math.min(low, h), math.max(high, h)
					end
				end
			end
			local y0 = math.floor((low - 8) / 4) * 4
			local y1 = math.ceil((math.max(high, W.SEA_LEVEL) + 4) / 4) * 4
			local layers = (y1 - y0) / 4
			local region = Region3.new(V(cx, y0, cz), V(cx + CHUNK, y1, cz + CHUNK))
			local keep = cx < KEEP[2] and cx + CHUNK > KEEP[1] and cz < KEEP[4] and cz + CHUNK > SAVED
			local oldM, oldO
			if keep then
				oldM, oldO = terrain:ReadVoxels(region, 4)
			end
			local mats, occ = {}, {}
			for i = 1, n do
				mats[i], occ[i] = {}, {}
				for j = 1, layers do
					mats[i][j], occ[i][j] = {}, {}
				end
				for k = 1, n do
					local h = tops[i][k]
					local slope = math.abs(tops[i + 1][k] - tops[i - 1][k]) + math.abs(tops[i][k + 1] - tops[i][k - 1])
					local mat = material(kinds[i][k], cx + i * 4 - 2, cz + k * 4 - 2, slope / 2, h)
					for j = 1, layers do
						local y = y0 + (j - 1) * 4
						local fill = math.clamp((h - y) / 4, 0, 1)
						local m, o = M.Air, 0
						if fill > 0 then
							m, o = mat, fill
						elseif y < W.SEA_LEVEL and kinds[i][k] ~= "river" and kinds[i][k] ~= "flats" and kinds[i][k] ~= "wash"
							and (cx + i * 4 - 2) - W.coast(cz + k * 4 - 2) < 140 then -- the sea only: low ground inland (the desert) stays dry
							m, o = M.Water, math.clamp((W.SEA_LEVEL - y) / 4, 0, 1)
						end
						local vx, vz = cx + i * 4 - 2, cz + k * 4 - 2
						if keep and vx > KEEP[1] and vx < KEEP[2] and vz > SAVED and vz < KEEP[4] and oldO[i][j][k] > 0 and oldM[i][j][k] ~= M.Air then
							m, o = oldM[i][j][k], oldO[i][j][k]
						end
						mats[i][j][k], occ[i][j][k] = m, o
					end
				end
			end
			terrain:WriteVoxels(region, 4, mats, occ)
			-- and nothing left above it from before (old banks, the old back of the hills)
			local zTop = keep and math.min(cz + CHUNK, math.floor(SAVED / 4) * 4) or cz + CHUNK
			if zTop > cz then
				terrain:FillRegion(Region3.new(V(cx, y1, cz), V(cx + CHUNK, 600, zTop)), 4, M.Air)
			end
			if keep then -- the parts of the chunk beside the hills
				for _, xs in { { cx, math.floor(KEEP[1] / 4) * 4 }, { math.ceil(KEEP[2] / 4) * 4, cx + CHUNK } } do
					local a, b = math.max(xs[1], cx), math.min(xs[2], cx + CHUNK)
					if b > a and cz + CHUNK > zTop then
						terrain:FillRegion(Region3.new(V(a, y1, zTop), V(b, 600, cz + CHUNK)), 4, M.Air)
					end
				end
			end
			task.wait()
		end
	end
	local desert = workspace.City.Roads:FindFirstChild("Desert") -- the old sand slab: only under The Flats now, terrain is the rest
	if desert then
		desert.Size = V(FLATS[2] - FLATS[1], desert.Size.Y, FLATS[4] - FLATS[3])
		desert.Position = V((FLATS[1] + FLATS[2]) / 2, desert.Position.Y, (FLATS[3] + FLATS[4]) / 2)
	end
	terrain:SetMaterialColor(M.Sand, rgb(148, 130, 104))
	terrain:SetMaterialColor(M.Rock, rgb(96, 92, 86))
	terrain.WaterColor = rgb(38, 66, 72)
	terrain.WaterTransparency, terrain.WaterReflectance, terrain.WaterWaveSize, terrain.WaterWaveSpeed = 0.35, 0.55, 0.18, 7
	return "ground rows " .. tostring(first or 1) .. " to " .. tostring(last or W.ROWS)
end

-- The river: a concrete channel like the real one in LA, a trickle of green water down the middle.
function W.river()
	local r = W.RIVER
	local desert = workspace.City.Roads:FindFirstChild("Desert") -- The Flats' own ground stops at the river's east bank
	if desert and desert.Position.X - desert.Size.X / 2 < r.X + r.Wide / 2 + 4 then
		local west, east = r.X + r.Wide / 2 + 4, desert.Position.X + desert.Size.X / 2
		desert.Size = V(east - west, desert.Size.Y, desert.Size.Z)
		desert.Position = V((east + west) / 2, desert.Position.Y, desert.Position.Z)
	end
	return tostring(stage("World_River", function(f)
		local CONCRETE = rgb(148, 144, 136)
		local half, floor, deep = r.Wide / 2, 30, -14
		local slopeW = half - floor
		local rise = -0.5 - deep
		local len = math.sqrt(slopeW * slopeW + rise * rise)
		local angle = math.atan2(rise, slopeW)
		local z = r.North
		while z < r.South do
			local step = math.min(500, r.South - z)
			local mid = z + step / 2
			local base = solid(f, V(floor * 2, 2, step), at(r.X, deep - 1, mid), CONCRETE:Lerp(rgb(110, 108, 100), 0.3), M.Concrete)
			picture(base, "GroundGrime", Enum.NormalId.Top, 47, 47, 0.1)
			local moss = deco(f, V(18, 0.1, step), at(r.X, deep + 0.05, mid), rgb(70, 82, 58), M.Slate)
			moss.Transparency = 0.25
			for _, s in { -1, 1 } do
				local wall = solid(f, V(len, 1.6, step), at(r.X + s * (floor + slopeW / 2), deep + rise / 2, mid) * CFrame.Angles(0, 0, s * angle), CONCRETE, M.Concrete)
				picture(wall, "WallGrime", Enum.NormalId.Top, 41, 41, 0.15)
				solid(f, V(2, 1.2, step), at(r.X + s * (half + 1), -0.2, mid), CONCRETE:Lerp(rgb(200, 196, 188), 0.2), M.Concrete) -- the lip
				for k = 1, 3 do -- tags on the walls, the river's always covered in them
					local along = z + rng01() * step
					local spot = at(r.X + s * (floor + slopeW * 0.55), deep + rise * 0.55, along) * CFrame.Angles(0, 0, s * angle) * CFrame.Angles(-pi / 2, 0, 0) * turn(s > 0 and pi / 2 or -pi / 2)
					pcall(T.scrawl, f, spot, 20, k)
				end
			end
			z += step
		end
		local z2 = r.North
		while z2 < r.South do -- the water: shallow, green, barely moving
			local step = math.min(1000, r.South - z2)
			local water = deco(f, V(12, 0.3, step), at(r.X, deep + 0.2, z2 + step / 2), rgb(58, 84, 70), M.Glass)
			water.Transparency, water.Reflectance = 0.25, 0.15
			z2 += step
		end
	end))
end

-- The border fence, past Fence Row both ways: rusted posts, lights every so often, one gap.
function W.fence()
	local fz, F = W.FENCE.Z, W.FENCE
	return tostring(stage("World_Border", function(f)
		local rust = rgb(116, 72, 48)
		local CURB = 0.6
		for _, span in { { F.West, -381 }, { 472, F.Check[1] }, { F.Check[2], F.Gap[1] }, { F.Gap[2], F.East } } do
			local a, b = span[1], span[2]
			for x = a, b, 2.4 do
				solid(f, V(0.6, 18, 0.6), at(x, CURB + 8.5, fz), rust:Lerp(rgb(84, 60, 46), rng01()), M.CorrodedMetal)
			end
			local x = a
			while x < b do -- rails, in pieces no longer than a part can be
				local stepX = math.min(1500, b - x)
				for _, y in { 0.6, 17.4 } do
					solid(f, V(stepX, 0.8, 1), at(x + stepX / 2, CURB + y - 0.5, fz), rgb(96, 66, 50), M.CorrodedMetal)
				end
				x += stepX
			end
			for lx = a + 60, b - 20, 240 do
				solid(f, V(0.9, 30, 0.9), at(lx, 15, fz - 6), rgb(98, 102, 106), M.Metal)
			end
		end
	end))
end


-- Freeways (docs/MAP.md) -------------------------------------------------------------------
-- Each road is a line of points. The road follows the land: bridges over low ground, the river
-- and the coast, a bank of earth over small dips, cuts with concrete walls through rises and
-- tunnels through the hills. fixed = heights it has to meet: { x, z, y } or { x, z, "R7" }
-- (the height of that road there: where two roads join, they meet at the same height).
-- closed = { start, finish }: a road that stops there gets barriers and a sign.
W.ROADS = {
	{ name = "R7", grade = 0.07, points = { { 420, -350 }, { 420, -1410 } }, fixed = { { 420, -350, 27 }, { 420, -420, 27 }, { 420, -900, 3, 60 } }, closed = { false, true } }, -- flat where D1 joins
	{ name = "D1", points = { { -1440, -900 }, { 420, -900 } }, fixed = { { 420, -900, "R7" } }, closed = { true, false } },
	{ name = "D1 South", points = { { -560, -900 }, { -560, -500 }, { -480, -420 }, { 420, -420 } }, fixed = { { -560, -900, "D1" }, { 420, -420, 27 } } },
	{ name = "P4", points = { { -1190, -900 }, { -1190, -455 }, { -1085, -380 }, { -1085, 280 }, { -420, 280 } }, fixed = { { -1190, -900, "D1" }, { -420, 280, 40 } } },
	{ name = "C3", points = { { 420, -1340 }, { 1050, -1340 }, { 1250, -1180 }, { 1816, -1120 } }, fixed = { { 420, -1340, "R7" } }, closed = { false, true }, cap = 22, open = true }, -- open: a canyon cut through the rocks, never a tunnel
	-- ways on from The Flats: two short ones off Sereno St, and a ramp up to B6 past Kingsdale Ave
	{ name = "B6 Ramp", wide = 18, grade = 0.085, points = { { -380, 236 }, { -690, 236 }, { -760, 254 }, { -800, 280 } }, fixed = { { -380, 236, 0.6 }, { -800, 280, "P4" } }, gate = "W_KingsdaleAve" },
	{ name = "Sereno West", wide = 18, grade = 0.085, points = { { -280, -378 }, { -280, -420 } }, fixed = { { -280, -378, 0.6 }, { -280, -420, "D1 South" } }, gate = "N_SerenoSt" },
	{ name = "Sereno East", wide = 18, grade = 0.085, points = { { -100, -378 }, { -100, -420 } }, fixed = { { -100, -378, 0.6 }, { -100, -420, "D1 South" } }, gate = "N_SerenoSt" },
	-- Desert Hwy 66: two lanes off the end of R7, along the border past La Línea, then out into the desert.
	-- rails = from this x on it has barriers both sides, so nobody drives off it toward the gap in the fence.
	{ name = "Hwy 66", wide = 30, grade = 0.085, open = true, rails = 1335, points = { { 420, 350 }, { 420, 468 }, { 1440, 468 }, { 1440, -40 }, { 1816, -110 } }, fixed = { { 420, 350, 27 } }, closed = { false, true } },
	{ name = "Checkpoint", wide = 30, points = { { 910, 468 }, { 910, 812 } }, fixed = { { 910, 468, "Hwy 66" } }, closed = { false, true } },
}
local CollectionService = game:GetService("CollectionService")
local ghost = T.ghost
local STEP, RADIUS = 8, 210
local ASPHALT, CONC, LINE, YELLOW = rgb(118, 116, 112), rgb(170, 162, 148), rgb(214, 210, 198), rgb(196, 160, 72)

-- How high the land is (without anything built on it), so building the roads twice gives the same roads.
local function land(x, z)
	local h, kind = W.height(x, z)
	if x > KEEP[1] and x < KEEP[2] and z > KEEP[3] and z < KEEP[4] then -- CityBuilder.hills
		local t = smooth((-430 - z) / 260)
		local ridge = 1 - math.abs(math.noise(x / 210, z / 210, 3.3)) * 1.7
		local bumps = math.noise(x / 60, z / 60, 8.1) * 22 + math.noise(x / 24, z / 24, 1.7) * 7
		h = math.max(h, t * (95 + ridge * 110 + bumps) - 6)
	end
	return h + SHOWS, kind
end

local function rounded(points, radius) -- the line with its corners turned into curves, a point every STEP studs
	local RADIUS = radius or RADIUS
	local pts = {}
	for i, p in points do
		pts[i] = Vector2.new(p[1], p[2])
	end
	local line = { pts[1] }
	for i = 2, #pts - 1 do
		local a, b, c = pts[i - 1], pts[i], pts[i + 1]
		local d1, d2 = (b - a).Unit, (c - b).Unit
		local bend = math.acos(math.clamp(d1:Dot(d2), -1, 1))
		if bend < 0.01 then
			table.insert(line, b)
			continue
		end
		local t = math.min(RADIUS * math.tan(bend / 2), (b - a).Magnitude * 0.45, (c - b).Magnitude * 0.45)
		local r = t / math.tan(bend / 2)
		local p1 = b - d1 * t
		local side = (d1.X * d2.Y - d1.Y * d2.X) > 0 and 1 or -1
		local center = p1 + Vector2.new(-d1.Y, d1.X) * side * r
		local a0 = math.atan2(p1.Y - center.Y, p1.X - center.X)
		local n = math.max(2, math.ceil(bend / math.rad(4)))
		for k = 0, n do
			local ang = a0 + side * bend * k / n
			table.insert(line, center + Vector2.new(math.cos(ang), math.sin(ang)) * r)
		end
	end
	table.insert(line, pts[#pts])
	local out, carry = { line[1] }, 0
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		local len = (b - a).Magnitude
		local d = STEP - carry
		while d <= len do
			table.insert(out, a + (b - a) * (d / len))
			d += STEP
		end
		carry = len - (d - STEP)
	end
	if (out[#out] - line[#line]).Magnitude > 1 then
		table.insert(out, line[#line])
	end
	return out
end

-- The back road as a line of points, and how far along it each one is.
local dirtLine
local function dirt()
	if not dirtLine then
		local xz = rounded(W.DIRT.points, 70)
		local near, s, s0, best = {}, {}, 0, math.huge
		local c = Vector2.new(W.DIRT.wash[1], W.DIRT.wash[2])
		for i, p in xz do
			s[i] = (i - 1) * STEP
			if (p - c).Magnitude < best then
				best, s0 = (p - c).Magnitude, s[i]
			end
		end
		for i, p in xz do
			if math.abs(s[i] - s0) < 300 then
				table.insert(near, { p, s[i] - s0 })
			end
		end
		dirtLine = { xz = xz, near = near }
	end
	return dirtLine
end
-- The dry wash: about 22 studs down, 120 long at the bottom, its sides sloping back up the road.
washAt = function(x, z)
	local c = W.DIRT.wash
	if math.abs(x - c[1]) > 340 or math.abs(z - c[2]) > 340 then
		return 0
	end
	local best, along = math.huge, 0
	for _, q in dirt().near do
		local d = (q[1].X - x) ^ 2 + (q[1].Y - z) ^ 2
		if d < best then
			best, along = d, q[2]
		end
	end
	return smooth((290 - math.abs(along)) / 230) * smooth((42 - math.sqrt(best)) / 24)
end
local function nearDirt(x, z, r)
	for _, p in dirt().xz do
		if math.abs(p.X - x) < r and math.abs(p.Y - z) < r then
			return true
		end
	end
	return false
end

local built = {} -- name -> { road, xz, y, real, mode }
local carves = {} -- air over every road, made after all the banks so no earth ends up on one
local function nearest(r, x, z)
	local best, bi = math.huge, 1
	for i, p in r.xz do
		local d = (p.X - x) ^ 2 + (p.Y - z) ^ 2
		if d < best then
			best, bi = d, i
		end
	end
	return bi
end

local function plan(road)
	local xz = rounded(road.points)
	local n, cap, G = #xz, road.cap or 12, (road.grade or 0.06) * STEP
	local real, target = {}, {}
	for i, p in xz do
		local h, kind = land(p.X, p.Y)
		if kind == "river" then
			real[i], target[i] = -14, 0.6
		elseif kind == "flats" then -- the streets
			real[i], target[i] = 0, 0.6
		else
			real[i], target[i] = h, math.clamp(h, 0.5, cap) + 0.4
		end
	end
	local y = {}
	for i = 1, n do -- smoothed over about 200 studs
		local sum, c = 0, 0
		for k = math.max(1, i - 12), math.min(n, i + 12) do
			sum += target[k]
			c += 1
		end
		y[i] = sum / c
	end
	local fixes = {}
	for _, f in road.fixed or {} do
		local h, flat = f[3], f[4] or 0
		if type(h) == "string" then
			local other = built[h]
			h = other.y[nearest(other, f[1], f[2])]
			flat = f[4] or other.wide / 2 + 4 -- level across the other road's deck, so there's no step where they meet
		end
		local best, bi = math.huge, 1
		for i, p in xz do
			local d = (p.X - f[1]) ^ 2 + (p.Y - f[2]) ^ 2
			if d < best then
				best, bi = d, i
			end
		end
		table.insert(fixes, { bi, h, type(f[3]) == "string", flat / STEP }) -- a 4th number: flat that far each way (where another road joins)
	end
	for i = 1, n do
		local lo, hi = -math.huge, math.huge
		for _, f in fixes do
			local away = math.max(0, math.abs(i - f[1]) - f[4])
			lo = math.max(lo, f[2] - G * away)
			hi = math.min(hi, f[2] + G * away)
		end
		y[i] = math.clamp(y[i], lo, hi)
	end
	for i = 2, n do
		y[i] = math.clamp(y[i], y[i - 1] - G, y[i - 1] + G)
	end
	for i = n - 1, 1, -1 do
		y[i] = math.clamp(y[i], y[i + 1] - G, y[i + 1] + G)
	end
	local mode = {}
	for i = 1, n do
		local d = y[i] - real[i]
		mode[i] = d > 11 and "bridge" or d > 1.5 and "bank" or d < -26 and not road.open and "tunnel" or d < -2.5 and "cut" or "grade"
	end
	for i = 2, n - 1 do -- no runs shorter than 3 points
		if mode[i] ~= mode[i - 1] and mode[i] ~= mode[i + 1] then
			mode[i] = mode[i - 1]
		end
	end
	-- where it joins another road, that road decides the barriers
	local ends = {}
	for _, f in fixes do
		if f[3] then
			ends[f[1]] = true
		end
	end
	local box = { math.huge, -math.huge, math.huge, -math.huge }
	for _, p in xz do
		box = { math.min(box[1], p.X - 40), math.max(box[2], p.X + 40), math.min(box[3], p.Y - 40), math.max(box[4], p.Y + 40) }
	end
	local r = { box = box, road = road, xz = xz, y = y, real = real, mode = mode, wide = road.wide or 58, ends = ends }
	built[road.name] = r
	return r
end

local function inside(self, p, y, middle) -- is this spot on another road (at about the same height)?
	for name, r in built do
		if r == self or p.X < r.box[1] or p.X > r.box[2] or p.Y < r.box[3] or p.Y > r.box[4] then
			continue
		end
		local reach = r.wide / 2 + 1.5
		local n = #r.xz
		if middle then -- the wall down the middle opens where a road ends on this one, so you can turn both ways
			for e in r.ends do
				if (r.xz[e] - p).Magnitude < r.wide / 2 + 8 and math.abs(r.y[e] - y) < 5 then
					return true
				end
			end
		end
		for i, q in r.xz do
			local skip = false
			for e in r.ends do
				local other = (e == 1 or e == n) and math.abs(i - e) * STEP < 27
				if other then
					skip = true
				end
			end
			if not skip and math.abs(q.X - p.X) < reach and math.abs(q.Y - p.Y) < reach and (q - p).Magnitude < reach and math.abs(r.y[i] - y) < 5 then
				return true
			end
		end
	end
	return false
end

local function barricade(f, cf, wide) -- the end of the road: concrete blocks, a sign
	local count = math.ceil(wide / 12)
	for i = 0, count - 1 do
		local k = (i - (count - 1) / 2) * 12
		solid(f, V(11.4, 3.6, 2), cf * at(k, 1.8, 0), rgb(176, 172, 164), M.Concrete)
		deco(f, V(11.4, 0.9, 2.1), cf * at(k, 2.6, 0), i % 2 == 0 and rgb(214, 92, 34) or rgb(226, 222, 214), M.SmoothPlastic)
	end
	local s = deco(f, V(9, 4, 0.3), cf * at(0, 6.4, -1), rgb(224, 120, 36), M.Metal)
	T.words(s, "ROAD\nCLOSED", rgb(38, 38, 42), nil, Enum.NormalId.Back)
	for _, x in { -3.5, 3.5 } do
		deco(f, V(0.3, 5, 0.3), cf * at(x, 2.5, -1.2), rgb(90, 90, 94), M.Metal)
	end
end

local function build(f, r)
	local road, xz, y, real, mode, wide = r.road, r.xz, r.y, r.real, r.mode, r.wide
	local n, big = #xz, wide > 30
	local terrain = workspace.Terrain
	local function P(i)
		return V(xz[i].X, y[i], xz[i].Y)
	end
	local function dir(i)
		local a, b = xz[math.max(1, i - 1)], xz[math.min(n, i + 1)]
		return (b - a).Unit
	end
	local s, travelled, nextPier, nextLamp, pieces = 1, 0, 35, 105, 0
	while s < n do
		local e = s + 1
		while e < n and e - s < 16 and mode[e] == mode[s] do
			local d0, d1 = dir(s + 1), dir(e + 1)
			if math.acos(math.clamp(d0:Dot(d1), -1, 1)) > math.rad(4.5) then
				break
			end
			local ok = true
			for k = s + 1, e do -- still a straight line up and down?
				local t = (k - s) / (e + 1 - s)
				if math.abs(y[k] - (y[s] + (y[e + 1] - y[s]) * t)) > 0.2 then
					ok = false
					break
				end
			end
			if not ok then
				break
			end
			e += 1
		end
		local A, B = P(s), P(e)
		local mid, len = (A + B) / 2, (B - A).Magnitude
		local cf = CFrame.lookAt(mid, B)
		local flat = CFrame.lookAt(V(mid.X, mid.Y, mid.Z), V(B.X, mid.Y, B.Z))
		local m = model(f, "Span")
		local kind = mode[s]
		local L = len + 3.2
		local low, high = math.huge, -math.huge
		for k = s, e do
			low, high = math.min(low, real[k]), math.max(high, real[k] - y[k])
		end
		-- the ground under it
		if kind == "cut" or kind == "tunnel" or kind == "grade" then
			local top = kind == "tunnel" and 25 or kind == "cut" and math.min(high + 8, 60) or 10
			-- from under the deck: smooth terrain bulges a stud or two over where it was told to stop
			table.insert(carves, { cf * CFrame.new(0, (top - 3.2) / 2, 0), V(wide + (kind == "grade" and 0 or 6), top + 3.2, L) })
		else
			table.insert(carves, { cf * CFrame.new(0, 3.4, 0), V(wide, 13.2, L) })
		end
		if kind == "bank" then -- the earth stops short of the deck: terrain always comes out a little higher
			local h = math.max(A.Y, B.Y) - 2.5 - (low - 3)
			terrain:FillBlock(cf * CFrame.new(0, -2.5 - h / 2, 0), V(wide + 2, h, L), M.Ground)
			for _, side in { -1, 1 } do
				local w = h * 1.7 + 1
				terrain:FillWedge(cf * CFrame.new(side * (wide / 2 + 1 + w / 2), -2.5 - h / 2, 0) * CFrame.Angles(0, -side * pi / 2, 0), V(L, h, w), M.Ground)
			end
		end
		local deck = solid(m, V(wide, 2, L), cf * at(0, -1, 0), ASPHALT, M.Asphalt)
		deck.Name = "Deck"
		picture(deck, "GroundGrime", Enum.NormalId.Top, 47, 47, 0.2)
		if big then
			for _, x in { -18.4, -9.6, 9.6, 18.4 } do
				deco(m, V(0.35, 0.05, len), cf * at(x, 0.03, 0), LINE, M.Concrete).Transparency = 0.45
			end
			for _, x in { -25, 25 } do
				deco(m, V(0.4, 0.05, len), cf * at(x, 0.03, 0), x < 0 and YELLOW or LINE, M.Concrete).Transparency = 0.35
			end
		else
			deco(m, V(0.35, 0.05, len), cf * at(-0.3, 0.03, 0), YELLOW, M.Concrete).Transparency = 0.35
			deco(m, V(0.35, 0.05, len), cf * at(0.3, 0.03, 0), YELLOW, M.Concrete).Transparency = 0.35
		end
		-- barriers and the middle wall, except where another road joins
		local function run(x, size, color, need)
			if not need then
				return
			end
			local from
			for k = s, e do
				local here = P(k) + cf.RightVector * x
				local open = inside(r, Vector2.new(here.X, here.Z), y[k], x == 0)
				local along = (P(k) - mid):Dot(cf.LookVector)
				if not open and not from then
					from = k == s and -L / 2 or along - STEP / 2
				end
				if (open or k == e) and from then
					local to = (k == e and not open) and L / 2 or along - STEP / 2
					if to - from > 1 then
						local b = solid(m, V(size.X, size.Y, to - from), cf * at(x, size.Y / 2, -(from + to) / 2), color, M.Concrete)
						b.Name = "Side"
					end
					from = nil
				end
			end
		end
		local railed = road.rails and A.X >= road.rails
		if railed and not r.railFrom then
			r.railFrom = CFrame.lookAt(A, B) -- where the first piece with rails starts
		end
		local walled = kind == "bridge" or kind == "bank" or railed
		run(-wide / 2 + 0.6, V(1.2, 3.4), CONC, walled)
		run(wide / 2 - 0.6, V(1.2, 3.4), CONC, walled)
		run(0, V(1.4, 3), CONC, big)
		if kind == "cut" or kind == "tunnel" then
			for _, side in { -1, 1 } do
				local edge = -math.huge -- how much land stands at this side: a wall only where there's something to hold back
				for k = s, e do
					local q = P(k) + cf.RightVector * side * (wide / 2 + 5)
					edge = math.max(edge, land(q.X, q.Z) - y[k])
				end
				local tall = kind == "tunnel" and 27 or math.clamp(edge + 3, 4, 34)
				if kind ~= "tunnel" and edge < 1 then
					continue
				end
				local wall = solid(m, V(3, tall, L), cf * at(side * (wide / 2 + 1.5), tall / 2 - 1, 0), CONC:Lerp(rgb(120, 116, 108), 0.3), M.Concrete)
				picture(wall, "WallGrime", side < 0 and Enum.NormalId.Right or Enum.NormalId.Left, 34, tall, 0)
			end
			if kind == "tunnel" then
				local roof = solid(m, V(wide + 6, 3, L), cf * at(0, 26.5, 0), rgb(92, 88, 82), M.Concrete)
				roof.Name = "Roof"
				for _, x in { -14, 14 } do
					local lamp = deco(m, V(1.4, 0.4, 3), cf * at(x, 24.8, 0), rgb(255, 196, 120), M.Neon)
					local light = Instance.new("PointLight")
					light.Range, light.Brightness, light.Color, light.Shadows, light.Parent = 34, 1.2, rgb(255, 170, 90), false, lamp
				end
				if mode[math.max(1, s - 1)] ~= "tunnel" or mode[math.min(n, e + 1)] ~= "tunnel" then -- the face of the hill around the opening
					local front = mode[math.max(1, s - 1)] ~= "tunnel"
					local face = solid(m, V(wide + 30, 26, 4), cf * at(0, 38, front and -L / 2 or L / 2), CONC:Lerp(rgb(120, 116, 108), 0.4), M.Concrete)
					picture(face, "WallGrime", Enum.NormalId.Front, 34, 26, 0)
					picture(face, "WallGrime", Enum.NormalId.Back, 34, 26, 0)
					T.scrawl(m, cf * at(0, 25.6, front and -L / 2 - 2.1 or L / 2 + 2.1) * (front and turn(0) or turn(pi)), 40, 2)
				end
			end
		end
		-- what holds it up
		if kind == "bridge" then
			local belly = solid(m, V(wide - 5, 3.6, L), cf * at(0, -3.8, 0), rgb(142, 134, 122), M.Concrete)
			picture(belly, "WallGrime", Enum.NormalId.Left, 34, 3.6, 0)
			picture(belly, "WallGrime", Enum.NormalId.Right, 34, 3.6, 0)
		end
		for k = s, e - 1 do
			travelled += STEP
			if travelled >= nextPier then
				nextPier += 70
				if mode[k] == "bridge" and y[k] - real[k] > 9 and not nearDirt(xz[k].X, xz[k].Y, W.DIRT.wide / 2 + 10) then
					local c = flat.Rotation + V(xz[k].X, y[k], xz[k].Y)
					solid(m, V(wide - 7, 4, 6), c * at(0, -7.4, 0), CONC, M.Concrete)
					for _, x in (big and { -18, 18 } or { 0 }) do
						local tall = y[k] - 9.4 - real[k] + 2
						T.cyl(m, tall, big and 5.4 or 3.6, c * at(x, -9.4 - tall / 2, 0) * CFrame.Angles(0, 0, 0), CONC, M.Concrete)
					end
				end
			end
			if travelled >= nextLamp then
				nextLamp += 210
				if big and mode[k] ~= "tunnel" then
					local c = flat.Rotation + V(xz[k].X, y[k], xz[k].Y)
					ghost(T.cyl(m, 20, 0.6, c * at(0, 12, 0), rgb(98, 102, 106), M.Metal))
					deco(m, V(13, 0.35, 0.35), c * at(0, 22, 0), rgb(98, 102, 106), M.Metal)
					for _, x in { -6.6, 6.6 } do
						local head = deco(m, V(2.6, 0.4, 1), c * at(x, 21.8, 0), rgb(214, 206, 186), M.Metal)
						local light = Instance.new("SpotLight")
						light.Face, light.Angle, light.Range, light.Brightness, light.Color, light.Enabled, light.Parent = Enum.NormalId.Bottom, 120, 46, 2, rgb(255, 168, 84), false, head
						if rng01() < 0.7 then
							CollectionService:AddTag(head, "StreetLamp")
						end
					end
				end
			end
		end
		pieces += 1
		s = e
		if pieces % 20 == 0 then
			task.wait()
		end
	end
	for i, closed in road.closed or {} do
		if closed then
			local k = i == 1 and 1 or n
			local c = CFrame.lookAt(P(k), P(k) + V(dir(k).X, 0, dir(k).Y) * (i == 1 and -1 or 1))
			barricade(f, c * at(0, 0, 4), wide)
		end
	end
	return pieces
end

-- Where a way on starts at a street: a gap in the fence along it, and no parked car in the way.
local function gate(road, folder)
	local wide = (road.wide or 58) + 4
	local a, b = road.points[1], road.points[2]
	local box = CFrame.lookAt(V(a[1], 5, a[2]), V(b[1], 5, b[2]))
	local cut = 0
	for _, p in folder:GetDescendants() do
		if not p:IsA("BasePart") or not p.Parent then
			continue
		end
		local loc = box:PointToObjectSpace(p.Position)
		local long = math.max(p.Size.X, p.Size.Y, p.Size.Z)
		if p.Name == "ParkedCar" or (p.Parent and p.Parent.Name == "ParkedCar") then
			if math.abs(loc.X) < wide / 2 + 6 and math.abs(loc.Z) < 30 then
				p:Destroy()
				cut += 1
			end
		elseif long > 20 and math.abs(loc.Z) < 15 and math.abs(loc.Y) < 12 then -- a rail or a panel: split it around the gap
			local axis = p.Size.X == long and p.CFrame.RightVector or p.Size.Y == long and p.CFrame.UpVector or p.CFrame:VectorToWorldSpace(V(0, 0, 1))
			local t0 = (V(a[1], p.Position.Y, a[2]) - p.Position):Dot(axis)
			if math.abs(t0) < long / 2 + wide / 2 then
				local function piece(from, to)
					if to - from < 0.5 then
						return
					end
					local c = p:Clone()
					c:ClearAllChildren()
					local size = p.Size.X == long and V(to - from, p.Size.Y, p.Size.Z) or p.Size.Y == long and V(p.Size.X, to - from, p.Size.Z) or V(p.Size.X, p.Size.Y, to - from)
					c.Size = size
					c.Position = p.Position + axis * (from + to) / 2
					c.Parent = p.Parent
				end
				piece(-long / 2, t0 - wide / 2)
				piece(t0 + wide / 2, long / 2)
				for _, child in p:GetChildren() do -- what hangs off it stays where it is
					child.Parent = p.Parent
				end
				p:Destroy()
				cut += 1
			end
		elseif long <= 20 and math.abs(loc.X) < wide / 2 and math.abs(loc.Z) < 6 and math.abs(loc.Y) < 12 then -- posts and wire in the gap
			p:Destroy()
			cut += 1
		end
	end
	return cut
end

-- Clears the old freeway ends and the far shapes out of the way, then builds every road.
function W.roads()
	local city = workspace.City
	for _, sp in city.RiverFwy:GetChildren() do -- R7 north of Sereno St, and its last bit south of B6: these roads take over
		if sp.Name == "Span" and (sp:GetBoundingBox().Position.Z < -384 or sp:GetBoundingBox().Position.Z > 352) then
			sp:Destroy()
		end
	end
	for _, sp in city.B6_BorderFwy:GetChildren() do -- B6 west of The Flats: it's the start of P4 now
		if sp.Name == "Span" and sp:GetBoundingBox().Position.X < -454 then
			sp:Destroy()
		end
	end
	local gaps = 0
	for _, road in W.ROADS do
		if road.gate and city:FindFirstChild(road.gate) then
			gaps += gate(road, city[road.gate])
		end
	end
	table.clear(built)
	table.clear(carves)
	local plans = {}
	for _, road in W.ROADS do
		table.insert(plans, plan(road))
	end
	local count = {}
	local a = stage("World_Roads", function(f)
		for _, r in plans do
			table.insert(count, r.road.name .. " " .. build(f, r) .. " pieces")
		end
		-- B6 stops over La Línea for now; R7 narrows into Hwy 66
		barricade(f, CFrame.lookAt(V(976, 40, 280), V(990, 40, 280)), 58)
		for _, x in { -1, 1 } do
			solid(f, V(14.2, 3.4, 1.2), at(420 + x * 21.9, 27 + 1.7, 350.6), CONC, M.Concrete).Name = "Side"
		end
		-- where the rails on Hwy 66 start, a wall from them to the border fence: no way round
		local hwy = built["Hwy 66"]
		if hwy and hwy.railFrom then
			local c = hwy.railFrom
			local a, b = (c * CFrame.new(-hwy.wide / 2 + 0.6, 0, 0)).Position, (c * CFrame.new(hwy.wide / 2 - 0.6, 0, 0)).Position
			local e = a.Z > b.Z and a or b
			local len = W.FENCE.Z - e.Z
			solid(f, V(1.2, 3.4, len), at(e.X, 1.7, e.Z + len / 2), CONC, M.Concrete).Name = "Seal"
		end
	end)
	for i, c in carves do
		workspace.Terrain:FillBlock(c[1], c[2], M.Air)
		if i % 40 == 0 then
			task.wait()
		end
	end
	-- far shapes standing where a road goes now
	local sky = city:FindFirstChild("FarCity") and city.FarCity:FindFirstChild("Skyline")
	local gone = 0
	if sky then
		for _, p in sky:GetDescendants() do
			if p:IsA("BasePart") and p.Parent and p.Position.X > KEEP[1] and p.Position.X < KEEP[2] and p.Position.Z > -700 and p.Position.Z < KEEP[4] then
				p:Destroy() -- far towers on the front of the hills behind The Flats: only the ones past the top show
				gone += 1
			elseif p:IsA("BasePart") and p.Parent then
				for _, r in plans do
					local hit = false
					for i = 1, #r.xz, 3 do
						local q = V(r.xz[i].X, r.y[i], r.xz[i].Y)
						local loc = p.CFrame:PointToObjectSpace(q)
						local half = p.Size / 2 + V(r.wide / 2, 0, r.wide / 2)
						if math.abs(loc.X) < half.X and math.abs(loc.Y) < half.Y + 6 and math.abs(loc.Z) < half.Z then
							hit = true
							break
						end
					end
					if hit then
						p:Destroy()
						gone += 1
						break
					end
				end
			end
		end
	end
	return tostring(a) .. " | " .. table.concat(count, ", ") .. " | far shapes moved out of the way: " .. gone .. " | fence and cars cleared at the ways on: " .. gaps
end

-- The edge of the map: the whole map now, not just The Flats.
function W.edges()
	local far = workspace.City.Edge.Far
	for _, p in far:GetChildren() do
		if p.Name == "MapEdge" then
			p:Destroy()
		end
	end
	local e = W.EDGES
	local function wall(a, b, z, alongX)
		local x = a
		while x < b do
			local len = math.min(2000, b - x)
			local p = solid(far, alongX and V(len, 700, 4) or V(4, 700, len), alongX and at(x + len / 2, 300, z) or at(z, 300, x + len / 2), rgb(255, 255, 255))
			p.Transparency, p.CastShadow, p.CanQuery, p.Name = 1, false, false, "MapEdge"
			x += len
		end
	end
	wall(e.West, e.East, e.North, true)
	wall(e.West, e.East, e.South, true)
	wall(e.North, e.South, e.West, false)
	wall(e.North, e.South, e.East, false)
	return "map edge: x " .. e.West .. " to " .. e.East .. ", z " .. e.North .. " to " .. e.South
end

-- The back road: dirt pressed into the ground, cut through the rocks, down the wash under Hwy 66.
-- Terrain only, so run it after W.roads (and again after W.ground).
function W.dirt()
	local terrain = workspace.Terrain
	if not built.C3 then
		for _, road in W.ROADS do
			plan(road)
		end
	end
	local xz, wide = dirt().xz, W.DIRT.wide
	local n = #xz
	local raw, y = {}, {}
	for i, p in xz do
		raw[i] = math.min(land(p.X, p.Y), 5) -- never up onto the rocks: through them
	end
	for i = 1, n do
		local s, c = 0, 0
		for k = math.max(1, i - 6), math.min(n, i + 6) do
			s += raw[k]
			c += 1
		end
		y[i] = s / c
	end
	local c3 = built.C3
	local start = c3.y[nearest(c3, xz[1].X, xz[1].Y)] - 0.1
	local G = 0.1 * STEP
	local edge = math.ceil((c3.wide / 2 + 6) / STEP) + 1 -- the first point off the freeway: it starts at the deck's height
	for i = 1, n do
		local k = math.max(0, i - edge)
		y[i] = i < edge and start - 0.5 or math.clamp(y[i], start - G * k, start + G * k)
	end
	for i = edge + 1, n do
		y[i] = math.clamp(y[i], y[i - 1] - G, y[i - 1] + G)
	end
	for i = n - 1, edge, -1 do
		y[i] = math.clamp(y[i], y[i + 1] - G, y[i + 1] + G)
	end
	for i = 1, n - 1 do
		local A, B = V(xz[i].X, y[i], xz[i].Y), V(xz[i + 1].X, y[i + 1], xz[i + 1].Y)
		local cf = CFrame.lookAt((A + B) / 2, B)
		local len = (B - A).Magnitude + 2
		local side = -math.huge -- the land beside it: through a rock, the cut goes all the way up
		for _, x in { -wide / 2 - 4, wide / 2 + 4 } do
			local q = cf * V(x, 0, 0)
			side = math.max(side, land(q.X, q.Z) - cf.Position.Y)
		end
		local top = math.clamp(side + 8, 14, 70)
		-- (a filled block shows its top where it's told to, unlike written ground)
		terrain:FillBlock(cf * CFrame.new(0, -5, 0), V(wide + 14, 8, len), M.Sand) -- shoulders, where the land drops away
		terrain:FillBlock(cf * CFrame.new(0, -3, 0), V(wide, 6, len), M.Mud)
		terrain:FillBlock(cf * CFrame.new(0, top / 2, 0), V(wide + 8, top, len), M.Air)
		if i % 30 == 0 then
			task.wait()
		end
	end
	terrain:SetMaterialColor(M.Mud, rgb(140, 116, 88))
	-- where it leaves Canyon Fwy: a gap in the wall of the cut
	local roads, opened = workspace.City:FindFirstChild("World_Roads"), 0
	for i = 1, math.min(n, 16) do
		for _, p in workspace:GetPartBoundsInBox(CFrame.new(xz[i].X, y[i] + 6, xz[i].Y), V(wide + 4, 10, wide + 4)) do
			if roads and p.Parent and p:IsDescendantOf(roads) and p.Name ~= "Deck" and p.Size.Y > 3 then
				p:Destroy()
				opened += 1
			end
		end
	end
	return "back road: " .. opened .. " pieces of wall opened, " .. math.floor(n * STEP) .. " studs of dirt, lowest " .. math.floor(math.min(table.unpack(y)))
end

function W.all()
	local out = {}
	table.insert(out, W.ground())
	table.insert(out, W.river())
	table.insert(out, W.fence())
	table.insert(out, W.roads())
	table.insert(out, W.dirt())
	table.insert(out, W.edges())
	return table.concat(out, "\n")
end

return W
