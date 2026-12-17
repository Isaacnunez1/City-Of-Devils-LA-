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

W.EDGES = { West = -1960, East = 2136, North = -2245, South = 827 } -- the whole map (docs/MAP.md)
W.SEA_LEVEL = -3.5
W.RIVER = { X = -980, Wide = 140, North = -1900, South = 640 } -- the concrete channel
W.FENCE = { Z = 500, West = -910, East = 2136, Gap = { 1938, 1962 } } -- the border, and the gap the back road uses
local CHUNK = 128
local KEEP = { -904, 704, -864, -416 } -- CityBuilder.hills: x from / to, z from / to (left as it is)
-- Where there is a town (docs/MAP.md districts, plus room around them): flat ground.
local TOWNS = {
	{ -350, 350, -350, 500 }, { -910, -350, -350, 210 }, { -490, 350, -1050, -490 }, { -630, 350, -1610, -1190 },
	{ 490, 1050, -910, -210 }, { 490, 1050, -210, 70 }, { -1610, -1050, -1330, -490 }, { -1750, -1120, -420, 420 }, { 490, 1330, 70, 490 },
	{ -1050, -350, -490, -350 }, { 350, 490, -1610, 500 },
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
	table.insert(COAST, { -1840, -2245 })
	quad({ -1840, -2245 }, { -1700, -1900 }, { -1790, -1500 })
	quad({ -1790, -1500 }, { -1850, -1200 }, { -1760, -900 })
	quad({ -1760, -900 }, { -1720, -700 }, { -1800, -420 })
	for _, p in { { -1800, 120 }, { -1500, 420 }, { -1230, 560 }, { -1060, 600 } } do
		table.insert(COAST, p)
	end
	quad({ -1060, 600 }, { -980, 700 }, { -1010, 827 })
	table.insert(COAST, { -1010, 960 })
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
	local h = -0.5 + (math.noise(x / 180, z / 180, 1.3) * 3.2 + math.noise(x / 52, z / 52, 4.4) * 0.9) * open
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
	end
	return M.Ground
end

-- Writes rows of chunks first..last (each 128 studs north to south). Rows: 1 to W.ROWS.
W.ROWS = math.ceil((W.EDGES.South + 128 - (W.EDGES.North - 3)) / CHUNK)
function W.ground(first, last)
	local terrain = workspace.Terrain
	local x0, z0 = W.EDGES.West, -2248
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
			local keep = cx < KEEP[2] and cx + CHUNK > KEEP[1] and cz < KEEP[4] and cz + CHUNK > KEEP[3]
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
						elseif y < W.SEA_LEVEL and kinds[i][k] ~= "river" then
							m, o = M.Water, math.clamp((W.SEA_LEVEL - y) / 4, 0, 1)
						end
						if keep and oldO[i][j][k] > 0 and oldM[i][j][k] ~= M.Air then
							m, o = oldM[i][j][k], oldO[i][j][k]
						end
						mats[i][j][k], occ[i][j][k] = m, o
					end
				end
			end
			terrain:WriteVoxels(region, 4, mats, occ)
			task.wait()
		end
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
		for _, span in { { F.West, -381 }, { 472, F.Gap[1] }, { F.Gap[2], F.East } } do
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



function W.all()
	local out = {}
	table.insert(out, W.ground())
	table.insert(out, W.river())
	table.insert(out, W.fence())
	return table.concat(out, "\n")
end

return W
