--[[
	LandBuilder: the ground of The Hills (Round 161). Only runs in Studio, after HillsBuilder and
	HeightsBuilder (it shapes the land around the roads, pads and sign that are already there, and never
	moves any of them):
	  require(ServerStorage.LandBuilder).land()
	It first pastes ServerStorage.HillsTerrainBackup back (the hills as they were), so running it again
	gives the same hills. How it works, on a grid of 4 studs:
	  1. a mountain: toe at the freeway, a crest just south of the ridge road, peaks along it
	  2. rain: thousands of drops run down it and carve spurs and gullies (droplet erosion)
	  3. every road, pad and the sign's shelf pull the land to their height, with banks and cuts no
	     steeper than CUT and BANK, so nothing overhangs and nothing floats
	  4. freeways, tunnels and other builders' places keep the ground they have (blended in over 44 studs)
	The surface is painted with its own material slots (dry grass, olive grass, dirt, rock): SLOTS.
]]

local M = Enum.Material
local V = Vector3.new
local terrain = workspace.Terrain
local MaterialService = game:GetService("MaterialService")

local L = {}
L.BOX = { -912, 496, -880, -408 } -- x from / to, z from / to (multiples of 4)
L.SLOTS = { -- number -> base material, variant (if it's there), tint
	Grass = { 23, M.LeafyGrass, "HillsGrass", Color3.fromRGB(202, 196, 182), Color3.fromRGB(142, 128, 84) },
	Olive = { 24, M.LeafyGrass, "HillsGrass", Color3.fromRGB(156, 164, 122), Color3.fromRGB(104, 106, 70) },
	Dirt = { 25, M.Ground, "HillsDirt", Color3.fromRGB(232, 204, 162), Color3.fromRGB(142, 120, 92) },
	Path = { 27, M.Ground, "HillsDirt", Color3.fromRGB(255, 236, 204), Color3.fromRGB(176, 154, 124) },
	Rock = { 26, M.Rock, "HillsRock", Color3.fromRGB(164, 172, 174), Color3.fromRGB(150, 132, 106) },
}
local CUT, BANK = 1.2, 1.1 -- how steep a cut above a road gets, and a bank below one
local UNDER = 3.4 -- the land is written this far under a road's surface (terrain shows about 2 higher)
local OURS = { H_Road = true, H_Mansions = true, H_Thorn = true, CH_Villas = true, HillSign = true, H_Wild = true, H_Trails = true, Skyline = true, FarCity = true }

local NX, NZ = (L.BOX[2] - L.BOX[1]) / 4, (L.BOX[4] - L.BOX[3]) / 4
local function xOf(i) return L.BOX[1] + i * 4 - 2 end
local function zOf(k) return L.BOX[3] + k * 4 - 2 end
local function id(i, k) return (k - 1) * NX + i end
local function smooth(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local only = RaycastParams.new()
only.FilterType = Enum.RaycastFilterType.Include
only.FilterDescendantsInstances = { terrain }
local function ground(x, z)
	local r = workspace:Raycast(V(x, 700, z), V(0, -1000, 0), only)
	return r and r.Position.Y or -8
end
L.ground = ground

-- What's built up there: road samples { x, z, y, half width }, boxes { cf, half x, half z, y }.
function L.built()
	local roads, boxes = {}, {}
	local City = workspace.City
	for _, f in { City.H_Road, City.CH_Villas } do
		for _, p in f:GetChildren() do
			if p:IsA("Part") and p.Material == M.Asphalt then
				if p.Shape == Enum.PartType.Cylinder then
					table.insert(roads, { p.Position.X, p.Position.Z, p.Position.Y + 0.6, p.Size.Y / 2 + 3 })
				elseif math.abs(p.Size.X - 20) < 0.1 and math.abs(p.Size.Y - 1.2) < 0.01 then
					local c = p.CFrame * V(0, 0.6, 0)
					table.insert(roads, { c.X, c.Z, c.Y, 14 })
				end
			end
		end
	end
	for _, m in City.CH_Villas:GetChildren() do
		local lot = m:GetAttribute("Lot") -- EstatesBuilder cut the slab for the drive: this is where it was
		if lot then
			table.insert(boxes, { lot * CFrame.new(0, -0.5, 27), 29, 30, lot.Y, lot.Y })
		elseif m.Name == "Villa" then
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") and (p.Size - V(52, 1, 54)).Magnitude < 0.1 then
					table.insert(boxes, { p.CFrame, 29, 30, p.Position.Y + 0.5, p.Position.Y + 0.5 })
				end
			end
		end
	end
	for _, m in City.H_Mansions:GetChildren() do
		local lot = m:GetAttribute("Lot")
		if lot then
			table.insert(boxes, { lot * CFrame.new(0, -0.5, 44), 35, 46, lot.Y, nil })
			table.insert(boxes, { lot * CFrame.new(0, -0.5, 23), 34, 25, lot.Y, lot.Y })
		end
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and (p.Size - V(64, 1, 70)).Magnitude < 0.1 then -- (its -Z is the road)
				local y = p.Position.Y + 0.5
				table.insert(boxes, { p.CFrame * CFrame.new(0, 0, 9), 35, 46, y, nil }) -- nothing above all of it and its deck
				table.insert(boxes, { p.CFrame * CFrame.new(0, 0, -12), 34, 25, y, y }) -- and ground under the front half
			end
		end
	end
	-- the sign's shelf
	table.insert(boxes, { CFrame.new(0, 64, -535), 208, 13, 64 + UNDER - 1.4, 64 + UNDER - 1.4 })
	return roads, boxes
end

local function paste()
	local old = game.ServerStorage:FindFirstChild("HillsTerrainBackup")
	assert(old, "no HillsTerrainBackup")
	local c = old:GetAttribute("Cell")
	terrain:PasteRegion(old, Vector3int16.new(c.X, c.Y, c.Z), true)
end

function L.slots()
	for _, s in L.SLOTS do
		local variant = MaterialService:FindFirstChild(s[3])
		terrain:SetMaterialSlot(s[1], s[2], variant and s[3] or "", variant and s[4] or s[5])
	end
end

-- 1. The mountain. crest[i] = how high the ridge road runs at that x.
local function mountain(roads)
	local crest = table.create(NX, 0)
	for i = 1, NX do
		local x, sum, w = xOf(i), 0, 0
		for _, r in roads do
			if r[2] < -660 and r[2] > -750 then
				local d = math.abs(r[1] - x)
				local k = 1 / (d * d + 900)
				sum += r[3] * k
				w += k
			end
		end
		crest[i] = sum / w
	end
	local h = table.create(NX * NZ, 0)
	for k = 1, NZ do
		for i = 1, NX do
			local x, z = xOf(i), zOf(k)
			local bend = math.noise(x / 170, 3.7, z / 400) * 46 -- the crest wanders, and so does the toe
			local top = crest[i] + 26 + math.noise(x / 120, 9.2, 0.4) * 58 + math.noise(x / 47, 2.2, 5.1) * 22
			local line = -648 + bend
			local s
			if z > line then
				s = math.clamp((-446 - math.noise(x / 60, 8.8, 1.1) * 18 - z) / (-446 - line), 0, 1)
				s = s ^ 1.15
			else
				s = math.clamp((z + 880) / (line + 880), 0, 1) ^ 0.95
			end
			s = s + (smooth(s) - s) * 0.45 -- rounder at the top, softer at the foot
			local rough = math.noise(x / 64, z / 64, 4.4) * 16 + math.noise(x / 27, z / 27, 1.9) * 7 + math.noise(x / 12, z / 12, 6.6) * 2
			-- spurs running down from the crest, hollows between them: strongest half way up
			local warp = math.noise(x / 90, z / 70, 7.7) * 34
			local spur = 1 - 2.4 * math.abs(math.noise((x + warp) / 58, z / 420, 2.6)) - 1.1 * math.abs(math.noise((x - warp) / 23, z / 260, 8.4))
			rough += spur * 30 * math.sin(math.min(1, s) * math.pi)
			h[id(i, k)] = -4 + top * s + rough * math.min(1, s * 4) * (0.4 + 0.6 * (1 - s * s))
		end
	end
	return h
end

-- 2. Rain. The usual droplet erosion: each drop runs downhill, digs when it's fast, drops dirt when it slows.
local function rain(h, drops)
	local r = Random.new(8121)
	for n = 1, drops do
		local x, z = r:NextNumber(2, NX - 2), r:NextNumber(2, NZ - 2)
		local dx, dz, speed, water, load = 0, 0, 1, 1, 0
		for _ = 1, 46 do
			local i, k = math.floor(x), math.floor(z)
			local u, v = x - i, z - k
			local a = id(i, k)
			local h00, h10, h01, h11 = h[a], h[a + 1], h[a + NX], h[a + NX + 1]
			local gx = (h10 - h00) * (1 - v) + (h11 - h01) * v
			local gz = (h01 - h00) * (1 - u) + (h11 - h10) * u
			local here = h00 * (1 - u) * (1 - v) + h10 * u * (1 - v) + h01 * (1 - u) * v + h11 * u * v
			dx, dz = dx * 0.25 - gx * 0.75, dz * 0.25 - gz * 0.75
			local len = math.sqrt(dx * dx + dz * dz)
			if len < 1e-4 then
				break
			end
			dx, dz = dx / len, dz / len
			local nx, nz = x + dx, z + dz
			if nx < 2 or nx >= NX - 1 or nz < 2 or nz >= NZ - 1 then
				break
			end
			local i2, k2 = math.floor(nx), math.floor(nz)
			local u2, v2 = nx - i2, nz - k2
			local b = id(i2, k2)
			local there = h[b] * (1 - u2) * (1 - v2) + h[b + 1] * u2 * (1 - v2) + h[b + NX] * (1 - u2) * v2 + h[b + NX + 1] * u2 * v2
			local drop = there - here
			local can = math.max(-drop, 0.04) * speed * water * 1.6
			local change -- + = dirt put down
			if load > can or drop > 0 then
				change = drop > 0 and math.min(drop, load) or (load - can) * 0.3
			else
				change = -math.min((can - load) * 0.28, math.max(-drop, 0) * 0.8)
			end
			load -= change
			h[a] += change * (1 - u) * (1 - v)
			h[a + 1] += change * u * (1 - v)
			h[a + NX] += change * (1 - u) * v
			h[a + NX + 1] += change * u * v
			speed = math.min(math.sqrt(math.max(speed * speed - drop * 0.6, 0.05)), 6)
			water *= 0.97
			x, z = nx, nz
		end
		if n % 2500 == 0 then
			task.wait()
		end
	end
end

-- 3. How low and how high the land may be at each cell because of what's built there.
L.worn = {} -- cells of the trail: bare dirt
local function bounds(roads, boxes)
	local low, high, fixed = table.create(NX * NZ, -math.huge), table.create(NX * NZ, math.huge), {}
	local REACH = 170
	local function put(i, k, d, lo, hi)
		local a = id(i, k)
		if lo then
			low[a] = math.max(low[a], lo - d * BANK)
		end
		if hi then
			high[a] = math.min(high[a], hi + d * CUT)
		end
		if d <= 0 and lo and hi then
			local f = fixed[a]
			fixed[a] = f and math.min(f, hi) or hi
		end
	end
	local function span(x, z, r)
		return math.max(1, math.floor((x - r - L.BOX[1]) / 4)), math.min(NX, math.ceil((x + r - L.BOX[1]) / 4)), math.max(1, math.floor((z - r - L.BOX[3]) / 4)), math.min(NZ, math.ceil((z + r - L.BOX[3]) / 4))
	end
	for n, p in roads do
		local i0, i1, k0, k1 = span(p[1], p[2], REACH)
		for k = k0, k1 do
			local dz = zOf(k) - p[2]
			for i = i0, i1 do
				local dx = xOf(i) - p[1]
				local d = math.max(0, math.sqrt(dx * dx + dz * dz) - p[4])
				put(i, k, d, p[3] - (p[5] or UNDER), p[3] - (p[5] or UNDER))
				if p[5] and dx * dx + dz * dz < 24 then
					L.worn[id(i, k)] = true
				end
			end
		end
		if n % 60 == 0 then
			task.wait()
		end
	end
	for _, b in boxes do
		local c = b[1].Position
		local i0, i1, k0, k1 = span(c.X, c.Z, REACH + math.max(b[2], b[3]))
		for k = k0, k1 do
			for i = i0, i1 do
				local o = b[1]:PointToObjectSpace(V(xOf(i), c.Y, zOf(k)))
				local dx, dz = math.max(0, math.abs(o.X) - b[2]), math.max(0, math.abs(o.Z) - b[3])
				put(i, k, math.sqrt(dx * dx + dz * dz), b[5] and b[5] - UNDER, b[4] - UNDER)
			end
		end
		task.wait()
	end
	return low, high, fixed
end

-- 4. What other builders made here keeps its ground. keep[cell] = true (don't touch), roof[cell] = the top
-- of a tunnel under the hill (only the ground well above it may change), far = how far the nearest kept cell is.
local function others(old)
	local list = {}
	for _, c in workspace.City:GetChildren() do
		if not OURS[c.Name] then
			table.insert(list, c)
		end
	end
	local o = OverlapParams.new()
	o.FilterType = Enum.RaycastFilterType.Include
	o.FilterDescendantsInstances = list
	local keep, roof, far, near = {}, {}, table.create(NX * NZ, 999), table.create(NX * NZ, 0) -- near = the ground at the nearest kept cell
	for k = 1, NZ do
		for i = 1, NX do
			local a = id(i, k)
			local top
			for _, p in workspace:GetPartBoundsInBox(CFrame.new(xOf(i), 150, zOf(k)), V(22, 330, 22), o) do
				if math.max(p.Size.X, p.Size.Z) < 600 then
					local e = p.ExtentsSize.Y / 2
					top = math.max(top or -99, p.Position.Y + e)
				end
			end
			if top and old[a] > top + 6 then
				roof[a] = top
			elseif top then
				keep[a] = true
				far[a] = 0
			end
			near[a] = old[a]
			if i == 1 or i == NX or k == 1 or k == NZ then
				keep[a] = true
				far[a] = 0
			end
		end
		if k % 6 == 0 then
			task.wait()
		end
	end
	for pass = 1, 2 do -- how far it is to a kept cell
		local from, to, step = 1, NZ, 1
		if pass == 2 then
			from, to, step = NZ, 1, -1
		end
		for k = from, to, step do
			for ii = 1, NX do
				local i = pass == 1 and ii or NX + 1 - ii
				local a = id(i, k)
				local best = far[a]
				for _, n in { { -step, 0, 4 }, { 0, -step, 4 }, { -step, -step, 5.66 }, { step, -step, 5.66 } } do
					local i2, k2 = i + n[1], k + n[2]
					if i2 >= 1 and i2 <= NX and k2 >= 1 and k2 <= NZ then
						local b = id(i2, k2)
						if far[b] + n[3] < best then
							best = far[b] + n[3]
							near[a] = near[b]
						end
					end
				end
				far[a] = best
			end
		end
		task.wait()
	end
	return keep, roof, far, near
end

-- The Sign Trail: on foot from Cresta Rd's second bend to the sign's service track, along under the
-- letters, and on up to Diablo Point. Each leg is { points, height at its start, height at its end }
-- (nil = the height of the nearest road).
L.TRAIL = {
	{ { { 279, -611 }, { 262, -606 }, { 246, -588 }, { 236, -566 }, { 222, -546 }, { 206, -535 } }, nil, 64 },
	{ { { -206, -535 }, { -232, -538 }, { -262, -556 }, { -296, -572 }, { -318, -592 }, { -300, -614 }, { -322, -632 }, { -356, -640 }, { -388, -654 }, { -416, -662 }, { -440, -673 } }, 64, nil },
}
function L.trail(roads) -- points every 3 studs: { x, z, y, half width, how far under }
	local out = {}
	for _, leg in L.TRAIL do
		local pts = leg[1]
		local long = 0
		for i = 2, #pts do
			long += math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2)
		end
		local function road(p)
			local best, y = math.huge, 0
			for _, r in roads do
				local d = (r[1] - p[1]) ^ 2 + (r[2] - p[2]) ^ 2 - (r[4] > 20 and 600 or 0)
				if d < best then
					best, y = d, r[3]
				end
			end
			return y
		end
		local a, b = leg[2] or road(pts[1]), leg[3] or road(pts[#pts])
		local gone = 0
		for i = 2, #pts do
			local p, q = pts[i - 1], pts[i]
			local len = math.sqrt((q[1] - p[1]) ^ 2 + (q[2] - p[2]) ^ 2)
			for d = 0, len - 0.01, 3 do
				local t = d / len
				table.insert(out, { p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t, a + (b - a) * (gone + d) / long, 5.5, 1.8 })
			end
			gone += len
		end
	end
	return out
end

-- What stands along it: posts on the drop side, boards, benches where the view is.
function L.trails()
	local T = require(script.Parent.CityBuilder).tools
	local solid, deco, words, at, turn = T.solid, T.deco, T.words, T.at, T.turn
	local rgb = Color3.fromRGB
	local roads = L.built()
	local line = L.trail(roads)
	local first, last = line[1], line[#line]
	for _, p in workspace.City.H_Road:GetChildren() do -- through the guard rail at the bottom, through the Point's low wall at the top
		if p:IsA("BasePart") then
			local o = p.Position
			if p.Material == M.DiamondPlate and (V(o.X, 0, o.Z) - V(first[1], 0, first[2])).Magnitude < 9 or p.Material == M.Cobblestone and (V(o.X, 0, o.Z) - V(last[1], 0, last[2])).Magnitude < 8 then
				p:Destroy()
			end
		end
	end
	local wood, pale = rgb(98, 78, 58), rgb(206, 190, 150)
	return T.stage("H_Trails", function(f)
		local r = Random.new(61)
		local function board(p, toward, text, w)
			local y = ground(p.X, p.Z)
			local cf = CFrame.lookAt(V(p.X, y, p.Z), V(toward.X, y, toward.Z))
			for _, x in { -w / 2 + 0.4, w / 2 - 0.4 } do
				solid(f, V(0.5, 6.4, 0.5), cf * at(x, 2.6, 0), wood, M.Wood)
			end
			local b = solid(f, V(w, 2.2, 0.3), cf * at(0, 4.6, -0.3), wood, M.WoodPlanks)
			words(b, text, pale, Enum.Font.SpecialElite)
		end
		local here = function(i) return V(line[i][1], 0, line[i][2]) end
		board(here(1) + V(-4, 0, 7), here(1) + V(14, 0, -2), "SIGN TRAIL\nDIABLO POINT", 7)
		board(here(#line) + V(6, 0, 4), here(#line) + V(-16, 0, -14), "SIGN TRAIL", 5)
		board(V(186, 0, -545), V(180, 0, -500), "DO NOT CLIMB THE SIGN", 8)
		for i = 4, #line - 4, 3 do -- leaning posts where the ground falls away
			local a, b = here(i - 1), here(i + 1)
			if (b - a).Magnitude < 12 then
				local side = (b - a).Unit:Cross(Vector3.yAxis)
				for _, s in { -1, 1 } do
					local e, o = here(i) + side * s * 4.2, here(i) + side * s * 12
					local y = ground(e.X, e.Z)
					if ground(o.X, o.Z) < y - 5 and r:NextNumber() < 0.85 then
						solid(f, V(0.45, 3.6, 0.45), CFrame.new(e.X, y + 1.2, e.Z) * CFrame.Angles(r:NextNumber(-0.12, 0.12), r:NextNumber(0, 3), r:NextNumber(-0.12, 0.12)), wood, M.Wood)
						break
					end
				end
			end
		end
		for _, x in { -150, 10, 150 } do -- benches on the track under the letters, over the whole of The Flats
			T.bench(f, CFrame.lookAt(V(x, ground(x, -525), -525), V(x, ground(x, -525), -400)))
		end
		T.trashCan(f, CFrame.new(160, ground(160, -526), -526))
	end)
end

-- The plants and rocks: scrub thick in the hollows and thin on the spurs, oaks where it's gentle, rock
-- breaking out where it's steep. Never on a road, a lot, the trail or under anything.
function L.wild()
	local T = require(script.Parent.CityBuilder).tools
	local assets = game:GetService("ServerStorage").CityAssets
	local roads = L.built()
	local path = L.trail(roads)
	for _, p in path do
		table.insert(roads, { p[1], p[2], p[3], 1 })
	end
	local any = RaycastParams.new()
	any.FilterType = Enum.RaycastFilterType.Exclude
	any.FilterDescendantsInstances = { workspace.City:FindFirstChild("H_Wild"), workspace.City:FindFirstChild("H_Thorn") }
	local o = OverlapParams.new()
	o.FilterType = Enum.RaycastFilterType.Exclude
	o.FilterDescendantsInstances = { terrain, workspace.City:FindFirstChild("H_Wild"), workspace.City:FindFirstChild("H_Thorn") }
	local bins = {}
	for _, p in roads do
		local k = math.floor(p[1] / 40) .. "," .. math.floor(p[2] / 40)
		bins[k] = bins[k] or {}
		table.insert(bins[k], p)
	end
	local function clear(x, z, room)
		local bx, bz = math.floor(x / 40), math.floor(z / 40)
		for i = bx - 1, bx + 1 do
			for k = bz - 1, bz + 1 do
				for _, p in bins[i .. "," .. k] or {} do
					if (p[1] - x) ^ 2 + (p[2] - z) ^ 2 < (p[4] + room) ^ 2 then
						return false
					end
				end
			end
		end
		return true
	end
	local r = Random.new(1961)
	local count = { Scrub = 0, Oak = 0, Rock = 0, Dry = 0 }
	local SHAPES = { -- which model, stretched how
		Scrub = { "Bush", V(1.7, 1.25, 1.7) }, Dry = { "Bush", V(1.1, 1, 1.1) },
		Oak = { "Laurel", V(1.3, 0.62, 1.3) }, Rock = { "Boulders", V(1, 1, 1) },
	}
	local GREENS = { Color3.fromRGB(122, 126, 92), Color3.fromRGB(104, 112, 78), Color3.fromRGB(140, 136, 104), Color3.fromRGB(96, 98, 70) } -- sage, toyon, buckwheat, chamise
	return T.stage("H_Wild", function(f)
		local function put(name, hit, scale, sink, lean)
			local p = assets[SHAPES[name][1]]:Clone()
			p.Size *= SHAPES[name][2] * scale
			local up = Vector3.yAxis:Lerp(hit.Normal, lean).Unit
			local turned = CFrame.Angles(0, r:NextNumber(0, 2 * math.pi), 0)
			local cf = CFrame.fromMatrix(hit.Position, turned.XVector:Cross(up):Cross(up).Unit * -1, up)
			p.CFrame = cf * CFrame.new(0, p.Size.Y / 2 - sink * scale, 0)
			p.Anchored, p.CanTouch = true, false
			p.CanCollide = name == "Rock"
			p.CanQuery = name == "Rock"
			if name == "Scrub" then
				p.Color = GREENS[r:NextInteger(1, #GREENS)]
			elseif name == "Dry" then
				p.Color = Color3.fromRGB(168, 142, 100)
			end
			p.Parent = f
			count[name] += 1
			if name == "Oak" then -- something to walk into and hide behind
				local t = T.ghost(T.solid(f, V(1.8 * scale, 8 * scale, 1.8 * scale), CFrame.new(hit.Position + V(0, 3 * scale, 0)), Color3.fromRGB(90, 74, 60), M.Wood))
				t.Transparency, t.CanCollide, t.CanQuery = 1, true, true
			end
		end
		for gx = L.BOX[1] + 8, L.BOX[2] - 8, 11 do
			for gz = L.BOX[3] + 8, -440, 11 do
				local x, z = gx + r:NextNumber(-5, 5), gz + r:NextNumber(-5, 5)
				local hit = workspace:Raycast(V(x, 500, z), V(0, -700, 0), any)
				if hit and hit.Instance == terrain and hit.Position.Y > 3 and hit.Material ~= M.Water and clear(x, z, 4) then
					local steep = hit.Normal.Y
					-- a hollow: the ground 14 studs around is higher
					local round = 0
					for _, d in { { 14, 0 }, { -14, 0 }, { 0, 14 }, { 0, -14 } } do
						round += ground(x + d[1], z + d[2]) / 4
					end
					local hollow = math.clamp((round - hit.Position.Y) / 3, -1, 1)
					local patch = math.noise(x / 46, z / 46, 4.2)
					local roll = r:NextNumber()
					if #workspace:GetPartBoundsInBox(CFrame.new(hit.Position + V(0, 8, 0)), V(9, 18, 9), o) > 0 then
						-- something's built here
					elseif steep > 0.8 and roll < 0.035 + math.max(0, hollow) * 0.05 + math.max(0, patch) * 0.05 and clear(x, z, 9) then
						put("Oak", hit, r:NextNumber(0.75, 1.3), 0.5, 0)
					elseif steep < 0.78 and steep > 0.45 and roll < 0.09 then
						put("Rock", hit, r:NextNumber(0.6, 1.8), 1.8, 0.7)
					elseif steep > 0.55 and roll < 0.42 + hollow * 0.25 + patch * 0.8 then
						put("Scrub", hit, r:NextNumber(0.6, 1.5), 0.4, 0.8)
					elseif steep > 0.6 and roll > 0.93 then
						put("Dry", hit, r:NextNumber(0.5, 1), 0.3, 0.8)
					end
				end
			end
			task.wait()
		end
	end) .. (" | %d scrub, %d dry bushes, %d oaks, %d rocks"):format(count.Scrub, count.Dry, count.Oak, count.Rock)
end

function L.land(drops)
	local t0 = os.clock()
	paste()
	task.wait(0.5)
	L.slots()
	local old = table.create(NX * NZ, 0)
	for k = 1, NZ do
		for i = 1, NX do
			old[id(i, k)] = ground(xOf(i), zOf(k)) - 2
		end
		if k % 10 == 0 then
			task.wait()
		end
	end
	local roads, boxes = L.built()
	local h = mountain(roads)
	local path = L.trail(roads)
	for _, p in path do
		table.insert(roads, p)
	end
	rain(h, drops or 70000)
	local low, high, fixed = bounds(roads, boxes)
	local keep, roof, far, near = others(old)
	local cover = {}
	for k = 1, NZ do -- nothing lays a tunnel bare from the side
		for i = 1, NX do
			local y = roof[id(i, k)]
			if y then
				for k2 = math.max(1, k - 8), math.min(NZ, k + 8) do
					for i2 = math.max(1, i - 8), math.min(NX, i + 8) do
						local a = id(i2, k2)
						if not keep[a] then
							cover[a] = math.max(cover[a] or -99, y + 10 - math.max(0, math.sqrt((i2 - i) ^ 2 + (k2 - k) ^ 2) * 4 - 8) * 0.9)
						end
					end
				end
			end
		end
		if k % 12 == 0 then
			task.wait()
		end
	end
	local function settle()
		for a = 1, NX * NZ do
			local y = h[a]
			if fixed[a] then
				y = fixed[a]
			elseif low[a] > high[a] then -- between two legs of a switchback: halfway
				y = (low[a] + high[a]) / 2
			else
				y = math.clamp(y, low[a], high[a])
			end
			if not fixed[a] then
				local w = smooth((far[a] - 4) / 44)
				y = keep[a] and old[a] or near[a] + (y - near[a]) * w
				if cover[a] then
					y = math.max(y, cover[a])
				end
			end
			h[a] = y
		end
	end
	settle()
	for _ = 1, 3 do -- wear the creases off, then hold everything to its height again
		local s = table.clone(h)
		for k = 2, NZ - 1 do
			for i = 2, NX - 1 do
				local a = id(i, k)
				if not fixed[a] and not keep[a] then
					local around = (s[a - 1] + s[a + 1] + s[a - NX] + s[a + NX]) / 4
					h[a] = s[a] + (around - s[a]) * 0.35
				end
			end
		end
		settle()
		task.wait()
	end
	L.last = { h = h, keep = keep, fixed = fixed }
	L.write(h, keep, roof)
	return ("land: %d road samples, %d pads, %.0f s"):format(#roads, #boxes, os.clock() - t0)
end

-- What the surface is at a cell: 1 to 4 = Grass, Olive, Dirt, Rock.
local function look(slope, hollow, x, z)
	local n = math.noise(x / 34, z / 34, 5.5) * 0.22 + math.noise(x / 11, z / 11, 2.5) * 0.12
	if slope + n * 0.6 > 1.3 then
		return L.SLOTS.Rock[1]
	elseif slope + n - hollow * 0.06 > 0.95 or n > 0.19 then
		return L.SLOTS.Dirt[1]
	elseif hollow > 0.35 or n < -0.1 then
		return L.SLOTS.Olive[1]
	end
	return L.SLOTS.Grass[1]
end
local function skin(h, i, k)
	local a = id(i, k)
	local l, r = h[id(math.max(1, i - 1), k)], h[id(math.min(NX, i + 1), k)]
	local u, d = h[id(i, math.max(1, k - 1))], h[id(i, math.min(NZ, k + 1))]
	local sx, sz = (r - l) / 8, (d - u) / 8
	local slope = math.sqrt(sx * sx + sz * sz)
	local hollow = (l + r + u + d) / 4 - h[a] -- + = a gully, - = a spur
	return L.worn[a] and L.SLOTS.Path[1] or look(slope, hollow, xOf(i), zOf(k))
end

-- What stands beside the road reaches the ground: rail posts grow down to it, lamps and signs get a footing.
function L.stand()
	local posts, feet = 0, 0
	for _, f in { workspace.City.H_Road, workspace.City.CH_Villas } do
		for _, p in f:GetChildren() do
			if p.Name == "Footing" then
				p:Destroy()
			end
		end
		for _, p in f:GetChildren() do
			if p:IsA("Part") and p.Material == M.Wood and math.abs(p.Size.X - 0.4) < 0.01 and math.abs(p.Size.Z - 0.4) < 0.01 then
				local top, bottom = p.Position.Y + p.Size.Y / 2, p.Position.Y - p.Size.Y / 2
				local y = math.min(bottom, ground(p.Position.X, p.Position.Z) - 0.6)
				if bottom - y > 0.05 and bottom - y < 12 then
					p.Size = V(0.4, top - y, 0.4)
					p.CFrame = CFrame.new(p.Position.X, (top + y) / 2, p.Position.Z)
					posts += 1
				end
			elseif p.Name == "StreetLamp" or p:IsA("Part") and p.Shape == Enum.PartType.Cylinder and p.Material == M.Metal and math.max(p.Size.X, p.Size.Y, p.Size.Z) > 9 then
				local base, low = nil, math.huge
				for _, q in p:IsA("Model") and p:GetDescendants() or { p } do
					if q:IsA("BasePart") and q.Position.Y - q.ExtentsSize.Y / 2 < low then
						base, low = q, q.Position.Y - q.ExtentsSize.Y / 2
					end
				end
				local y = ground(base.Position.X, base.Position.Z) - 0.8
				if low - y > 0.9 and low - y < 14 then
					local c = Instance.new("Part")
					c.Name, c.Anchored, c.Material, c.Color = "Footing", true, M.Concrete, Color3.fromRGB(138, 134, 126)
					c.Size = V(1.8, low - y + 0.05, 1.8)
					c.CFrame = CFrame.new(base.Position.X, (low + y) / 2 + 0.02, base.Position.Z)
					c.Parent = f
					feet += 1
				end
			end
		end
	end
	return posts .. " posts, " .. feet .. " footings"
end

-- The next hill along (the oil field's) keeps its shape and gets the same ground. { x from, x to, z from, z to }
L.EAST = { 496, 720, -880, -404 }
function L.reskin(box)
	box = box or L.EAST
	L.slots()
	local y0, ny, painted = -16, 72, 0
	local plain = { [M.LeafyGrass] = true, [M.Ground] = true, [M.Sandstone] = true, [M.Grass] = true }
	for x0 = box[1], box[2] - 1, 32 do
		local x1 = math.min(x0 + 32, box[2])
		local region = Region3.new(V(x0, y0, box[3]), V(x1, y0 + ny * 4, box[4]))
		local was = terrain:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidMaterialIndex", "SolidOccupancy" })
		local idx, occ, mat = was.SolidMaterialIndex, was.SolidOccupancy, was.SolidMaterial
		for xi = 1, (x1 - x0) / 4 do
			for zi = 1, (box[4] - box[3]) / 4 do
				local x, z = x0 + xi * 4 - 2, box[3] + zi * 4 - 2
				local l, r, u, d = ground(x - 4, z), ground(x + 4, z), ground(x, z - 4), ground(x, z + 4)
				local sx, sz = (r - l) / 8, (d - u) / 8
				local s = look(math.sqrt(sx * sx + sz * sz), (l + r + u + d) / 4 - ground(x, z), x, z)
				for yi = 1, ny do
					if plain[mat[xi][yi][zi]] and occ[xi][yi][zi] > 0 then
						idx[xi][yi][zi] = s
						painted += 1
					end
				end
			end
		end
		terrain:WriteVoxelChannels(region, 4, { SolidMaterialIndex = idx, SolidOccupancy = occ })
		task.wait()
	end
	return painted .. " cells painted"
end

-- Writes it, 48 studs of x at a time. Kept cells only get the new skin on the ground they have.
function L.write(h, keep, roof)
	local y0, ny = -16, 72 -- -16 to 272
	local dirt = L.SLOTS.Dirt[1]
	local plain = { [M.LeafyGrass] = true, [M.Ground] = true, [M.Sandstone] = true, [M.Grass] = true }
	for i0 = 1, NX, 12 do
		local i1 = math.min(NX, i0 + 11)
		local region = Region3.new(V(L.BOX[1] + (i0 - 1) * 4, y0, L.BOX[3]), V(L.BOX[1] + i1 * 4, y0 + ny * 4, L.BOX[4]))
		local was = terrain:ReadVoxelChannels(region, 4, { "SolidMaterial", "SolidMaterialIndex", "SolidOccupancy" })
		local idx, occ, mat = was.SolidMaterialIndex, was.SolidOccupancy, was.SolidMaterial
		for i = i0, i1 do
			local xi = i - i0 + 1
			for k = 1, NZ do
				local a = id(i, k)
				local s = skin(h, i, k)
				for yi = 1, ny do
					local y = y0 + (yi - 1) * 4
					if keep[a] then
						if plain[mat[xi][yi][k]] and occ[xi][yi][k] > 0 then
							idx[xi][yi][k] = s
						end
					elseif not roof[a] or y > roof[a] + 5 then
						local fill = math.clamp((h[a] - y) / 4, 0, 1)
						occ[xi][yi][k] = fill
						idx[xi][yi][k] = fill <= 0 and 0 or (h[a] - y > 14 and dirt or s)
					end
				end
			end
		end
		terrain:WriteVoxelChannels(region, 4, { SolidMaterialIndex = idx, SolidOccupancy = occ })
		task.wait()
	end
end

return L
