--[[
	InfillBuilder: packs the streets (docs/MAP.md, "Packed in"). The owner, Dec 17: LA hoods are
	crowded and bunched up, the houses were too far apart. This finds the bare ground left in a
	block and fills it with small houses from the kit (Cottage, Fourplex), a few steps apart,
	facing the nearest street, with back houses behind them.
	Only runs in Studio, after everything else in the blocks:
	  require(ServerStorage.InfillBuilder).flats()   -- The Flats and Fence Row
	  require(ServerStorage.InfillBuilder).linea()   -- La Línea
	  require(ServerStorage.InfillBuilder).block(cx, cz, hx, hz, folder, rng) -- one block's lots
	It never moves anything: homes you can rent, shops, spots, yards and parking stay as they are.
	The new houses are shut (nobody rents them yet): attribute Shut on each. I.rentable() then
	turns the cottages and fourplexes into homes you can rent (run it after CityBuilder.homes()).
]]

local CollectionService = game:GetService("CollectionService")
local B = require(script.Parent.CityBuilder)
local Kit = require(script.Parent.KitBuilder)
local T = B.tools
local stage = T.stage
local V, M, pi = Vector3.new, Enum.Material, math.pi

local I = {}
local CELL = 2
-- what the new houses need, with a little room round them: wide (along the street) x deep
local SIZES = {
	Cottage = { 21, 32.5, 19.5 }, -- wide, deep (front fence to back wall), how far the house's middle is from the front fence
	Fourplex = { 40, 34, 20 }, -- with the stairs at the side
	-- packed tight: no front yard, the steps come right down to the sidewalk
	CottageTight = { 21, 29, 16.5, kit = "Cottage", skip = { Front = true } },
	FourplexTight = { 40, 29.5, 16, kit = "Fourplex", skip = { Front = true } },
	-- the casita (one room, flat roof) for the small gaps; these were solid whole-house models until Round 65
	Craftsman = { 20.5, 24.5, 12.2, kit = "Casita" },
	Duplex = { 18.5, 16.5, 8.8, kit = "Casita" },
	-- on the street side of a big parking lot: shops below, flats above (the lot behind stays parking)
	ShopRow = { 41, 25.5, 12.5, shop = true },
}
local TRY = { -- what to try at each spot, in order
	Fourplex = { "ShopRow", "Fourplex", "FourplexTight", "Cottage", "CottageTight", "Craftsman", "Duplex" },
	Cottage = { "ShopRow", "Cottage", "CottageTight", "Craftsman", "Duplex" },
	Back = { "Cottage", "CottageTight", "Craftsman", "Duplex" },
}
-- bare ground: it's fine to build on these
-- bare ground, and lawns: the old houses sat on big lawns, the owner wants them packed (Dec 17)
local BARE = { [M.Ground] = true, [M.Sand] = true, [M.Mud] = true, [M.Pebble] = true, [M.Salt] = true, [M.Grass] = true, [M.LeafyGrass] = true }
-- things that keep their space, and some room round them
local KEEP = { "DealerSpots", "SpawnPoints", "Shops", "CarLot", "Homes", "SupplierSpot", "JobPickup", "JobDropoff", "ATM", "SpawnLocation", "ChopShop", "BlackMarket", "ShoeSpots" }

-- Every part's box, sorted into the block it's in, once.
local bins
local function box(p)
	local cf, s = p.CFrame, p.Size / 2
	local r = cf.Rotation
	local e = V(
		math.abs(r.XVector.X) * s.X + math.abs(r.YVector.X) * s.Y + math.abs(r.ZVector.X) * s.Z,
		math.abs(r.XVector.Y) * s.X + math.abs(r.YVector.Y) * s.Y + math.abs(r.ZVector.Y) * s.Z,
		math.abs(r.XVector.Z) * s.X + math.abs(r.YVector.Z) * s.Y + math.abs(r.ZVector.Z) * s.Z
	)
	return cf.Position - e, cf.Position + e
end
local BIN = 70
local function key(i, k)
	return i .. "," .. k
end
local function collect()
	bins = {}
	local function add(lo, hi, hard, clear)
		local entry = { lo, hi, hard, clear }
		for i = math.floor(lo.X / BIN), math.floor(hi.X / BIN) do
			for k = math.floor(lo.Z / BIN), math.floor(hi.Z / BIN) do
				local key = key(i, k)
				bins[key] = bins[key] or {}
				table.insert(bins[key], entry)
			end
		end
	end
	local curbs = workspace.City:FindFirstChild("Curbs")
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and not d:IsA("Terrain") and not d:IsDescendantOf(workspace.City.Skyline) and not (curbs and d:IsDescendantOf(curbs)) then -- street trees lean over the yards, that's fine
			local lo, hi = box(d)
			if (hi - lo).Magnitude < 400 then -- not the ground slabs
				local hard = d.Name == "Room"
				if d.Transparency < 1 or d.CanCollide or hard then
					add(lo, hi, hard and true or d.Material, d.Transparency >= 1)
				end
			end
		end
	end
	for _, name in KEEP do
		local f = workspace:FindFirstChild(name)
		if f then
			for _, d in f:GetDescendants() do
				if d:IsA("BasePart") then
					local lo, hi = box(d)
					add(lo - V(8, 0, 8), hi + V(8, 0, 8), true)
				end
			end
			if f:IsA("BasePart") then
				local lo, hi = box(f)
				add(lo - V(8, 0, 8), hi + V(8, 0, 8), true)
			end
		end
	end
	for _, spot in (workspace:FindFirstChild("Shops") or Instance.new("Folder")):GetChildren() do
		if spot:IsA("BasePart") and spot:GetAttribute("Width") then -- what's in front of a shop stays open: its parking, its sign seen from the street
			local w = spot:GetAttribute("Width") / 2 + 4
			local a = spot.CFrame * CFrame.new(-w, 0, -6)
			local b = spot.CFrame * CFrame.new(w, 0, 44)
			add(V(math.min(a.X, b.X), 0, math.min(a.Z, b.Z)), V(math.max(a.X, b.X), 2, math.max(a.Z, b.Z)), true)
		end
	end
	for _, tagName in { "DronePad", "InspectionBay", "SecurityCamera" } do
		for _, d in CollectionService:GetTagged(tagName) do
			if d:IsA("BasePart") then
				local lo, hi = box(d)
				add(lo - V(10, 0, 10), hi + V(10, 0, 10), true)
			end
		end
	end
end

-- A grid of the block: true = taken.
local function survey(cx, cz, hx, hz, ground)
	local nx, nz = math.floor(hx * 2 / CELL), math.floor(hz * 2 / CELL)
	local x0, z0 = cx - hx, cz - hz
	local taken = {}
	for i = 1, nx do
		taken[i] = {}
	end
	local seen = {}
	local list = {}
	for i = math.floor(x0 / BIN), math.floor((x0 + hx * 2) / BIN) do
		for k = math.floor(z0 / BIN), math.floor((z0 + hz * 2) / BIN) do
			for _, b in bins[key(i, k)] or {} do
				if not seen[b] then
					seen[b] = true
					table.insert(list, b)
				end
			end
		end
	end
	for _, b in list do
		local lo, hi, what, see = b[1], b[2], b[3], b[4]
		local area = (hi.X - lo.X) * (hi.Z - lo.Z)
		local blocks
		local lot = false
		if what == true then
			blocks = true
		elseif what == M.Asphalt and area > 2500 and hi.Y < ground + 0.5 and hi.Y > ground - 0.5 then
			blocks, lot = "lot", true
		elseif hi.Y > ground + 1.3 then
			blocks = lo.Y < ground + 31 -- not freeway decks high up (their piers still count): the tallest kit house is 29
		else
			-- flat on the ground: lawns, slabs, parking take their space; bare dirt doesn't, nor the block's own base (the only thing bigger)
			blocks = not see and hi.Y > ground - 0.5 and not BARE[what] and area > 6 and not (area > 9000 and hi.Y < ground + 0.03)
		end
		if blocks then
			local i0, i1 = math.max(1, math.floor((lo.X - x0) / CELL) + 1), math.min(nx, math.ceil((hi.X - x0) / CELL))
			local k0, k1 = math.max(1, math.floor((lo.Z - z0) / CELL) + 1), math.min(nz, math.ceil((hi.Z - z0) / CELL))
			for i = i0, i1 do
				for k = k0, k1 do
					if lot then
						taken[i][k] = taken[i][k] or "lot"
					else
						taken[i][k] = true
					end
				end
			end
		end
	end
	return taken, { nx, nz }, x0, z0
end

local function free(taken, n, x0, z0, a, b) -- is the rectangle from a to b (x, z corners) all free? (and is any of it parking lot)
	local i0, i1 = math.floor((math.min(a.X, b.X) - x0) / CELL) + 1, math.ceil((math.max(a.X, b.X) - x0) / CELL)
	local k0, k1 = math.floor((math.min(a.Y, b.Y) - z0) / CELL) + 1, math.ceil((math.max(a.Y, b.Y) - z0) / CELL)
	if i0 < 1 or k0 < 1 or i1 > n[1] or k1 > n[2] then
		return false
	end
	local lot = false
	for i = i0, i1 do
		for k = k0, k1 do
			local t = taken[i][k]
			if t == "lot" then
				lot = true
			elseif t then
				return false
			end
		end
	end
	return true, lot
end
local function take(taken, n, x0, z0, a, b)
	local i0, i1 = math.max(1, math.floor((math.min(a.X, b.X) - x0) / CELL) + 1), math.min(n[1], math.ceil((math.max(a.X, b.X) - x0) / CELL))
	local k0, k1 = math.max(1, math.floor((math.min(a.Y, b.Y) - z0) / CELL) + 1), math.min(n[2], math.ceil((math.max(a.Y, b.Y) - z0) / CELL))
	for i = i0, i1 do
		for k = k0, k1 do
			taken[i][k] = true
		end
	end
end

-- One block: cx, cz its middle, hx and hz = from the middle to the back of the sidewalk.
function I.block(cx, cz, hx, hz, folder, rng, ground, only)
	ground = ground or 0.6
	if not bins then
		collect()
	end
	local taken, n, x0, z0 = survey(cx, cz, hx, hz, ground)
	local count = 0
	-- the four sides: which way the front faces (out to the street), how to walk along it, how far each is
	local sides = {
		{ out = V(0, 0, -1), along = V(1, 0, 0), edge = hz, run = hx },
		{ out = V(0, 0, 1), along = V(-1, 0, 0), edge = hz, run = hx },
		{ out = V(-1, 0, 0), along = V(0, 0, -1), edge = hx, run = hz },
		{ out = V(1, 0, 0), along = V(0, 0, 1), edge = hx, run = hz },
	}
	if only then -- only these sides face a street (1 north, 2 south, 3 west, 4 east)
		local kept = {}
		for _, i in only do
			table.insert(kept, sides[i])
		end
		sides = kept
	end
	local function try(kind, side, edge, s)
		local size = SIZES[kind]
		local w, d = size[1], size[2]
		local front = V(cx, 0, cz) + side.out * edge + side.along * s
		local back = front - side.out * d
		local a = front - side.along * (w / 2)
		local b = back + side.along * (w / 2)
		local A, Bp = Vector2.new(a.X, a.Z), Vector2.new(b.X, b.Z)
		local ok, lot = free(taken, n, x0, z0, A, Bp)
		if not ok or (lot and not size.shop) or (size.shop and not lot) then
			return false -- houses never on parking, shop rows only on it
		end
		if size.shop and side.run * 2 >= w * 2 + 18 and math.abs(s) < w / 2 + 9 then
			return false -- the middle of each side stays open: the way in to the lot
		end
		take(taken, n, x0, z0, A, Bp)
		local middle = front - side.out * size[3]
		local cf = CFrame.lookAt(V(middle.X, ground, middle.Z), V(middle.X, ground, middle.Z) + side.out)
		local m
		if size.mesh then
			m = Instance.new("Model")
			m.Name = size.mesh
			T.prop(m, size.mesh, cf, nil, true)
			m.Parent = folder
		else
			local name = size.kit or kind
			m = Kit.place(name, folder, cf, rng:NextInteger(1, #Kit.Looks[name]), size.skip)
			if size.shop then
				Kit.reSign(m, rng)
			end
		end
		m:SetAttribute("Shut", true)
		count += 1
		return true
	end
	-- the front row along each street, right at the sidewalk
	for _, side in sides do
		local edge = side.edge - 0.5
		local s = -side.run
		while s < side.run do
			local placed = false
			for _, kind in TRY[rng:NextNumber() < 0.3 and "Fourplex" or "Cottage"] do
				if try(kind, side, edge, s + SIZES[kind][1] / 2) then
					s += SIZES[kind][1] + rng:NextNumber(0, 1.5)
					placed = true
					break
				end
			end
			if not placed then
				s += CELL
			end
		end
	end
	-- then back houses wherever there's still room, facing the nearest street
	for back = 4, 60, 4 do
		for _, side in sides do
			local edge = side.edge - 0.5 - back
			local s = -side.run
			while edge > 14 and s < side.run do
				local placed
				for _, kind in TRY.Back do
					if try(kind, side, edge, s + SIZES[kind][1] / 2) then
						placed = kind
						break
					end
				end
				if placed then
					s += SIZES[placed][1] + 1
				else
					s += CELL * 2
				end
			end
		end
	end
	return count
end

-- Where the sidewalk ends: the lots inside are 88 x 88 in The Flats.
I.HALF = 44.5

function I.flats()
	bins = nil
	local rng = Random.new(1717)
	local total = 0
	local r = stage("Infill_Flats", function(f)
		for col = -2, 2 do
			for row = -2, 2 do -- not row 3: Fence Row's back yards (drone pads) belong to the homes there
				total += I.block(col * 140, row * 140, I.HALF, I.HALF, f, rng)
				task.wait()
			end
		end
	end)
	return tostring(r) .. " | " .. total .. " houses"
end

-- Frontera West (FlatsBuilder.fronteraWest): the blocks between the short streets, and the shop rows under P4
function I.fronteraWest()
	bins = nil
	local F = require(script.Parent.FlatsBuilder)
	local rng = Random.new(5050)
	local total = 0
	local r = stage("Infill_FronteraWest", function(f)
		for _, b in F.WEST_BLOCKS do -- the fence is behind them: no fronts that way
			total += I.block((b[1] + b[2]) / 2, (377.2 + 497) / 2, (b[2] - b[1]) / 2, (497 - 377.2) / 2, f, rng, 0.6, { 1, 3, 4 })
			task.wait()
		end
		local cuts = { F.RIVER_SIDE }
		for _, x in F.WEST_STREETS do
			table.insert(cuts, x)
		end
		table.insert(cuts, -381)
		for i = 1, #cuts - 1 do -- under the freeway: shop rows facing Frontera St
			local x0, x1 = cuts[i] + (i > 1 and 15 or 0), cuts[i + 1] - (i < #cuts - 1 and 15 or 0)
			total += I.block((x0 + x1) / 2, 308.4, (x1 - x0) / 2, 15, f, rng, 0.6, { 2 })
			task.wait()
		end
	end)
	return tostring(r) .. " | " .. total .. " buildings"
end

function I.linea()
	bins = nil
	local rng = Random.new(6606)
	local total = 0
	local L = require(script.Parent.LineaBuilder)
	local r = stage("Infill_Linea", function(f)
		local walk = 8 -- the sidewalk, curb to the lots
		for i = 1, #L.X - 1 do
			for j = 1, #L.Z do
				local x0, x1 = L.X[i] + 18.6 + walk, L.X[i + 1] - 18.6 - walk
				local z0, z1 = L.Z[j] + 18.6 + walk, (j < #L.Z and L.Z[j + 1] - 18.6 or L.SHOULDER) - walk
				total += I.block((x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2, f, rng)
				task.wait()
			end
		end
	end)
	return tostring(r) .. " | " .. total .. " houses"
end

-- Barrio Ceniza (CenizaBuilder): every block but the church, packed like The Flats
function I.ceniza()
	bins = nil
	local rng = Random.new(7740)
	local total = 0
	local Cz = require(script.Parent.CenizaBuilder)
	local r = stage("Infill_Ceniza", function(f)
		for i = 1, #Cz.X - 1 do
			for j = 1, #Cz.Z - 1 do
				if not (i == Cz.CHURCH[1] and j == Cz.CHURCH[2]) then
					local x0, x1, z0, z1 = Cz.blockOf(i, j)
					x0, x1, z0, z1 = x0 + Cz.WALK, x1 - Cz.WALK, z0 + Cz.WALK, z1 - Cz.WALK
					total += I.block((x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2, f, rng)
					task.wait()
				end
			end
		end
	end)
	return tostring(r) .. " | " .. total .. " houses"
end

-- Kingsdale (KingsdaleBuilder): every block but the church and the park, packed like The Flats
function I.kingsdale()
	bins = nil
	local rng = Random.new(8840)
	local total = 0
	local Kd = require(script.Parent.KingsdaleBuilder)
	local r = stage("Infill_Kingsdale", function(f)
		for i = 1, #Kd.X - 1 do
			for j = 1, #Kd.Z - 1 do
				local skip = (i == Kd.CHURCH[1] and j == Kd.CHURCH[2]) or (i == Kd.PARK[1] and j == Kd.PARK[2])
				if not skip then
					local x0, x1, z0, z1 = Kd.blockOf(i, j)
					x0, x1, z0, z1 = x0 + Kd.WALK, x1 - Kd.WALK, z0 + Kd.WALK, z1 - Kd.WALK
					total += I.block((x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2, f, rng)
					task.wait()
				end
			end
		end
	end)
	return tostring(r) .. " | " .. total .. " houses"
end

-- Jade Row (JadeBuilder): every block but the night market, packed like The Flats
function I.jade()
	bins = nil
	local rng = Random.new(9940)
	local total = 0
	local Jd = require(script.Parent.JadeBuilder)
	local r = stage("Infill_Jade", function(f)
		for i = 1, #Jd.X - 1 do
			for j = 1, #Jd.Z - 1 do
				if not (i == Jd.MARKET[1] and j == Jd.MARKET[2]) then
					local x0, x1, z0, z1 = Jd.blockOf(i, j)
					x0, x1, z0, z1 = x0 + Jd.WALK, x1 - Jd.WALK, z0 + Jd.WALK, z1 - Jd.WALK
					total += I.block((x0 + x1) / 2, (z0 + z1) / 2, (x1 - x0) / 2, (z1 - z0) / 2, f, rng)
					task.wait()
				end
			end
		end
	end)
	return tostring(r) .. " | " .. total .. " houses"
end

-- Cars along every curb and trees along the sidewalks (the owner's photos in docs/art/refs).
-- The cars are scenery (CurbCar), not ParkedCar: those turn into real cars at the start, and
-- hundreds of real cars would be too much for the server. Gaps are left for drivers to pull in.
local CARS = { "Beater1", "Beater2", "Pickup1", "Beater3", "Beater4", "Pickup2", "Beater5", "Car1", "Car2", "Car3", "Car4", "Car5", "Car6", "Car7", "Car8" }
local function road(p) -- the street surface right here?
	local r = workspace:Raycast(p + V(0, 30, 0), V(0, -40, 0))
	return r and r.Position.Y < 0.35 and r.Position.Y > -0.6 and r.Instance.Material == M.Asphalt, r
end
local function clear(cf, size)
	local o = OverlapParams.new()
	o.FilterType = Enum.RaycastFilterType.Exclude
	o.FilterDescendantsInstances = { workspace.Terrain }
	for _, p in workspace:GetPartBoundsInBox(cf, size, o) do
		if p.Transparency < 1 and p.Size.Y > 0.6 then
			return false
		end
	end
	return true
end
-- one street: a, b = its two ends on the middle line; stops = where it crosses other streets
function I.street(f, a, b, stops, rng, opts)
	opts = opts or {}
	local along = (b - a).Unit
	local across = along:Cross(V(0, 1, 0))
	local cars, trees = 0, 0
	for _, s in { 1, -1 } do
		local side = across * s
		local face = s > 0 and -along or along -- they park facing the way their lane goes
		local d = 0
		local length = (b - a).Magnitude
		while d < length do
			local near = false
			for _, stop in stops do
				if math.abs((a + along * d - stop):Dot(along)) < 30 then
					near = true
				end
			end
			local step = 4
			if not near then
				local mid = a + along * d
				-- where the curb is
				local curb
				for off = 9, 26, 0.5 do
					if not road(mid + side * off) then
						curb = off
						break
					end
				end
				if curb and curb > 11 then
					if rng:NextNumber() < (opts.cars or 0.72) then
						local at = mid + side * (curb - 3.2)
						local cf = CFrame.lookAt(V(at.X, 0.1, at.Z), V(at.X, 0.1, at.Z) + face) * CFrame.Angles(0, rng:NextNumber(-0.04, 0.04), 0)
						if road(at) and road(at + face * 7) and road(at - face * 7) and clear(cf * CFrame.new(0, 3.5, 0), V(6.5, 5, 15)) then
							local m = Instance.new("Model")
							m.Name = "CurbCar"
							T.prop(m, CARS[rng:NextInteger(1, #CARS)], cf, nil, true)
							m.Parent = f
							cars += 1
							step = 15.5 + rng:NextNumber(0, 2.5)
						end
					else
						step = 15
					end
					-- a tree or a palm on the sidewalk, every few cars
					local t = mid + side * (curb + 1.9)
					if (math.floor(d / 31) + (s > 0 and 0 or 1)) % 2 == 0 and rng:NextNumber() < (opts.trees or 0.55) and clear(CFrame.new(t.X, 4, t.Z), V(5, 6, 5)) then
						local g = workspace:Raycast(t + V(0, 20, 0), V(0, -30, 0))
						if g and g.Position.Y > 0.3 and g.Position.Y < 1.5 then
							if opts.palms ~= false and rng:NextNumber() < 0.6 then
								T.palm(f, CFrame.new(t.X, g.Position.Y, t.Z), rng:NextNumber(24, 40))
							else
								local m = Instance.new("Model")
								m.Name = "Tree"
								T.prop(m, "Laurel", CFrame.new(t.X, g.Position.Y, t.Z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), rng:NextNumber(0.8, 1.15))
								m.Parent = f
							end
							trees += 1
						end
					end
				end
			end
			d += step
		end
	end
	return cars, trees
end

local function grid(f, rng, xs, zs, x0, x1, z0, z1, opts)
	local cars, trees = 0, 0
	local crossZ, crossX = {}, {}
	for _, z in zs do
		table.insert(crossZ, V(0, 0, z))
	end
	for _, x in xs do
		table.insert(crossX, V(x, 0, 0))
	end
	for _, x in xs do
		local stops = {}
		for _, z in zs do
			table.insert(stops, V(x, 0, z))
		end
		local c, t = I.street(f, V(x, 0, z0), V(x, 0, z1), stops, rng, opts)
		cars, trees = cars + c, trees + t
		task.wait()
	end
	for _, z in zs do
		local stops = {}
		for _, x in xs do
			table.insert(stops, V(x, 0, z))
		end
		local c, t = I.street(f, V(x0, 0, z), V(x1, 0, z), stops, rng, opts)
		cars, trees = cars + c, trees + t
		task.wait()
	end
	return cars, trees
end

function I.curbs()
	local rng = Random.new(3131)
	local said
	local r = stage("Curbs", function(f)
		local c1, t1 = grid(f, rng, { -350, -210, -70, 70, 210 }, { -350, -210, -70, 70, 210, 350 }, -360, 372, -362, 362)
		local L = require(script.Parent.LineaBuilder)
		local c2, t2 = grid(f, rng, L.X, L.Z, L.X[1], L.X[#L.X], L.Z[1], L.SHOULDER, { palms = true })
		local F = require(script.Parent.FlatsBuilder) -- Frontera West
		local c3, t3 = grid(f, rng, F.WEST_STREETS, { 350 }, F.RIVER_SIDE + 4, -372, 350, 496)
		local Cz = require(script.Parent.CenizaBuilder) -- Barrio Ceniza (last, so the others stay as they were)
		local c4, t4 = grid(f, rng, Cz.X, { -350, -210, -70 }, Cz.X[1], Cz.X[#Cz.X], -362, 52, { palms = true })
		local Kd = require(script.Parent.KingsdaleBuilder) -- Kingsdale (after Ceniza, for the same reason)
		local c5, t5 = grid(f, rng, { -910, -770, -630, -490 }, Kd.Z, -922, -372, -362, 222, { palms = true })
		local Jd = require(script.Parent.JadeBuilder) -- Jade Row (after Kingsdale)
		local c6, t6 = grid(f, rng, Jd.X, { -1190, -1050, -910 }, Jd.AREA[1] + 2, Jd.AREA[2] - 2, Jd.AREA[3] + 2, -894)
		local Dt = require(script.Parent.DowntownBuilder) -- Downtown (after Jade Row)
		local c7, t7 = grid(f, rng, Dt.X, { -1330, -1190, -1050 }, Dt.X[1] - 18, Dt.X[#Dt.X] + 20, -1348, -931, { palms = true })
		said = (c1 + c2 + c3 + c4 + c5 + c6 + c7) .. " cars, " .. (t1 + t2 + t3 + t4 + t5 + t6 + t7) .. " trees"
	end)
	return tostring(r) .. " | " .. tostring(said)
end

-- The parked cars in about twenty styles and real colors (Shared.Styles), a third fewer of them
-- (owner, Dec 19). Run it after I.curbs(), or after anything that puts CurbCar props down: cars that
-- already have a style are left alone.
function I.cars()
	local source = game:GetService("ReplicatedStorage").Shared
	local Styles = require(source.Styles)
	local assets = game:GetService("ServerStorage").CityAssets
	local rng = Random.new(1912)
	local old = {}
	for _, m in workspace.City:GetDescendants() do
		if m:IsA("Model") and m.Name == "CurbCar" and not m:GetAttribute("Style") and not m:FindFirstAncestor("L_Alley") then
			table.insert(old, m)
		end
	end
	local kept, gone = 0, 0
	for i, m in old do
		local body = m:FindFirstChildWhichIsA("MeshPart", true)
		local curb = m:FindFirstAncestor("Curbs") ~= nil
		if body and curb and rng:NextNumber() < 0.34 then
			m:Destroy()
			gone += 1
		elseif body then
			local rich = m:FindFirstAncestor("CH_Villas") or m:FindFirstAncestor("H_Mansions")
			local new = Styles.prop(assets, Styles.pick(rng, nil, rich ~= nil), body.CFrame * CFrame.new(0, -body.Size.Y / 2, 0))
			new.ModelStreamingMode = m.ModelStreamingMode
			new.Parent = m.Parent
			m:Destroy()
			kept += 1
		end
		if i % 60 == 0 then
			task.wait()
		end
	end
	return kept .. " restyled, " .. gone .. " gone, " .. I.parked() .. " parked cars gone"
end

-- The cars that become real ones when the server starts (ParkedCar) on the busiest streets: a third
-- fewer too. The ones that stay are marked Kept, so running it again never thins them twice.
-- Cars standing at somebody's job are left alone.
function I.parked()
	local rng, gone = Random.new(1913), 0
	local jobs = game:GetService("CollectionService"):GetTagged("JobSpot")
	for _, stage in { "Street", "EastStreet", "W_RustWest", "N_CenizaNorth" } do
		local folder = workspace.City:FindFirstChild(stage)
		for _, m in folder and folder:GetDescendants() or {} do
			if m:IsA("Model") and m.Name == "ParkedCar" and not m:GetAttribute("Kept") then
				local at, needed = m:GetPivot().Position, false
				for _, spot in jobs do
					needed = needed or spot:IsA("BasePart") and (spot.Position - at).Magnitude < 25
				end
				if needed or rng:NextNumber() > 0.34 then
					m:SetAttribute("Kept", true)
				else
					m:Destroy()
					gone += 1
				end
			end
		end
	end
	return gone
end

-- Homes you can rent in the packed houses (the owner, Dec 17: more homes in the packed-in streets).
-- Every cottage is a small house (Rooms "House"), every fourplex two flats downstairs (Rooms "Studio").
-- The address comes from the street the door faces and where it stands on it, so a rerun gives
-- the same addresses as long as the houses stay put: the saves are keyed by address. A house
-- behind another on the same number is "1/2", the way LA does it.
-- Doors outside The Flats get the attribute Out (the district): Residents, Traffic, Deliveries
-- and Orders keep to The Flats.
local ACROSS = { -- streets running north and south: x, name, z from, z to
	{ -350, "Kingsdale Ave", -400, 345 }, { -210, "Rust St", -400, 345 }, { -70, "Flats Ave", -400, 345 },
	{ 70, "Diablo Ave", -400, 345 }, { 210, "Palmera Blvd", -400, 345 },
	{ -770, "Polvo St", 280, 505 }, { -630, "Cerco Ave", 280, 505 }, { -490, "Alambre St", 280, 505 },
	{ 490, "Mesquite Ave", 40, 480 }, { 630, "Agave St", 40, 480 }, { 770, "Ocotillo St", 40, 480 }, { 910, "Yucca Ave", 40, 480 },
	{ 1050, "Sotol St", 40, 480 }, { 1190, "Creosote Ave", 40, 480 }, { 1330, "Nopal St", 40, 480 },
	-- Barrio Ceniza: La Línea's streets carry on north across Dos Rios Rd
	{ 490, "Mesquite Ave", -400, 40 }, { 630, "Agave St", -400, 40 }, { 770, "Ocotillo St", -400, 40 }, { 910, "Yucca Ave", -400, 40 },
	{ 1050, "Sotol St", -400, 40 },
	-- Kingsdale: Frontera West's streets carry on north past the B6 ramp, and Zanja St runs along the river
	{ -910, "Zanja St", -400, 240 }, { -770, "Polvo St", -400, 240 }, { -630, "Cerco Ave", -400, 240 }, { -490, "Alambre St", -400, 240 },
	-- Jade Row, south of Canyon Fwy
	{ 490, "Lotus St", -1340, -890 }, { 630, "Pearl Ave", -1340, -890 }, { 770, "Bamboo St", -1340, -890 }, { 910, "Orchid Ave", -1340, -890 },
	{ 1050, "Ginger St", -1340, -890 },
}
local ALONG = { -- streets running east and west: z, name, x from, x to
	{ -354, "Sereno St", -930, 480 }, { -210, "Calle Ceniza", -930, 480 }, { -70, "Ash St", -930, 480 }, -- on west through Kingsdale
	{ 70, "7th St", -930, 480 }, { 210, "Mission Rd", -930, 480 }, { 350, "Frontera St", -930, 480 },
	{ -350, "Sereno St", 470, 1070 }, { -210, "Calle Ceniza", 470, 1070 }, { -70, "Calle San Miguel", 470, 1070 },
	{ -1190, "Jade Row", 440, 1070 }, { -1050, "Lantern St", 440, 1070 }, { -910, "Hill St", 440, 1070 },
	{ 70, "Dos Rios Rd", 470, 1360 }, { 210, "Garita St", 470, 1360 }, { 350, "Frontera St", 470, 1360 }, { 468, "Hwy 66", 470, 1360 },
}
local function streetOf(p, out)
	local list, k, along = ACROSS, "X", p.Z
	if math.abs(out.Z) > math.abs(out.X) then
		list, k, along = ALONG, "Z", p.X
	end
	local dir = k == "X" and math.sign(out.X) or math.sign(out.Z)
	local best, far
	for _, s in list do
		local d = (s[1] - p[k]) * dir
		if along >= s[3] and along <= s[4] and d > 0 and d < 170 and (not far or d < far) then
			best, far = s, d
		end
	end
	if not best then
		return nil
	end
	-- even numbers on one side, odd on the other; one number every 6 studs along the street
	local number = (k == "X" and 1000 or 100) + math.floor((along + 1500) / 6) * 2 + (dir > 0 and 1 or 0)
	return best[2], number
end

local function district(p)
	if p.X > 440 and p.Z < -880 then
		return "Jade Row"
	elseif p.X > 470 and p.Z < 56 then
		return "Barrio Ceniza"
	elseif p.X > 470 then
		return "La Línea"
	elseif p.X < -381 and p.Z < 240 then
		return "Kingsdale"
	elseif p.X < -381 then
		return "Frontera West"
	end
	return nil
end

function I.rentable()
	local homes = workspace:FindFirstChild("Homes")
	assert(homes, "run CityBuilder.homes() first")
	for _, d in homes:GetChildren() do -- a rerun replaces its own doors
		if d:GetAttribute("Packed") then
			d:Destroy()
		end
	end
	local taken = {}
	for _, d in homes:GetChildren() do
		taken[d.Name] = true
	end
	local made, skipped = 0, 0
	local function housesIn(names)
		local houses = {}
		for _, name in names do
			local stageFolder = workspace.City:FindFirstChild(name)
			for _, m in stageFolder and stageFolder:GetDescendants() or {} do
				if m:IsA("Model") and (m.Name == "Cottage" or m.Name == "Fourplex") and (m:GetAttribute("Shut") or m:GetAttribute("Rentable")) then
					table.insert(houses, m)
				end
			end
		end
		table.sort(houses, function(a, b) -- a fixed order, so the "1/2" goes to the same house each time
			local p, q = a:GetPivot().Position, b:GetPivot().Position
			if math.abs(p.X - q.X) > 0.01 then
				return p.X < q.X
			end
			return p.Z < q.Z
		end)
		return houses
	end
	-- each newer district comes after the ones before it, so their addresses never move
	local houses = housesIn({ "Infill_Flats", "Infill_FronteraWest", "Infill_Linea" })
	for _, m in housesIn({ "Infill_Ceniza" }) do
		table.insert(houses, m)
	end
	for _, m in housesIn({ "Infill_Kingsdale" }) do
		table.insert(houses, m)
	end
	for _, m in housesIn({ "Infill_Jade" }) do
		table.insert(houses, m)
	end
	for _, m in houses do
		local pivot = m:GetPivot()
		local out = pivot.LookVector
		local doors = {}
		for _, d in m:GetDescendants() do
			local slab = d.Name == "Door" and d:FindFirstChild("Slab")
			if slab and slab.Position.Y - slab.Size.Y / 2 < pivot.Y + 3 and slab.CFrame.LookVector:Dot(out) > 0.9 then
				table.insert(doors, slab)
			end
		end
		local street, number = streetOf(pivot.Position, out)
		if not street or #doors == 0 then
			skipped += 1
			continue
		end
		table.sort(doors, function(a, b)
			return pivot:PointToObjectSpace(a.Position).X < pivot:PointToObjectSpace(b.Position).X
		end)
		local function free(b)
			return not taken[b] and not taken[b .. " #1"]
		end
		local building = number .. " " .. street
		while not free(building) do
			if free(number .. " 1/2 " .. street) then
				building = number .. " 1/2 " .. street
			else
				number += 2
				building = number .. " " .. street
			end
		end
		taken[building] = true
		local size = m.Name == "Cottage" and "House" or "Studio"
		for i, slab in doors do
			local address = #doors > 1 and (building .. " #" .. i) or building
			taken[address] = true
			local cf = slab.CFrame * CFrame.new(0, 0, -0.65)
			local door = T.deco(homes, V(slab.Size.X, slab.Size.Y, 0.6), cf, Color3.fromRGB(38, 38, 42), M.SmoothPlastic)
			door.Name, door.Transparency = address, 1
			door:SetAttribute("Address", address)
			door:SetAttribute("Size", size)
			door:SetAttribute("Packed", true)
			door:SetAttribute("Out", district(cf.Position))
			local plate = T.deco(door, V(1.6, 0.7, 0.12), cf * CFrame.new(-slab.Size.X / 2 - 1.2, 1.6, 0.5), Color3.fromRGB(40, 38, 36), M.Metal)
			plate.Name = "Number"
			T.words(plate, #doors > 1 and "#" .. i or building:sub(1, #building - #street - 1), Color3.fromRGB(206, 196, 170), Enum.Font.Oswald)
			local sign = T.deco(door, V(1.8, 1.3, 0.06), cf * CFrame.new(0, 1.4, -0.05) * CFrame.Angles(0, 0, 0.05), Color3.fromRGB(220, 214, 198), M.Cardboard)
			sign.Name = "ForRent"
			T.words(sign, "FOR RENT", Color3.fromRGB(176, 44, 36), Enum.Font.Oswald)
			made += 1
		end
		m:SetAttribute("Shut", nil)
		m:SetAttribute("Rentable", true)
	end
	return made .. " homes, " .. skipped .. " houses left shut"
end

-- The old solid houses (owner, Dec 17: every building you can walk into). The first blocks of The Flats
-- had homes for rent inside whole-house 3D models (Bungalow, Craftsman, Duplex, Dingbat, BrickWalkup)
-- that can't be hollowed out. Each one with rentable doors becomes a kit building in the same spot,
-- with its front on the same line: one door, a Cottage; two, a Fourplex. The doors in workspace.Homes
-- move onto the kit's front doors and keep their address (the saves are keyed by it). Tags and lamps
-- that hung on the old walls go with them. Ones nobody rents become a Casita (Round 65). Run after
-- CityBuilder.homes() and I.rentable(), then Kit.insides(), Kit.openAll() and Kit.numbers().
local SOLID = { Bungalow = true, Craftsman = true, Duplex = true, Dingbat = true, BrickWalkup = true }
local KIT_HALF = { Cottage = 13.5, Fourplex = 14 } -- from the middle to the front wall
function I.solids()
	local homes = workspace:FindFirstChild("Homes")
	assert(homes, "run CityBuilder.homes() first")
	local doors = {}
	for _, d in homes:GetChildren() do
		if d:IsA("BasePart") and d:GetAttribute("Address") then
			table.insert(doors, d)
		end
	end
	local made, moved, n, small = 0, 0, 0, 0
	for _, mesh in workspace.City:GetDescendants() do
		if not (mesh:IsA("MeshPart") and SOLID[mesh.Name]) then
			continue
		end
		local mine = {}
		for _, d in doors do
			local o = mesh.CFrame:PointToObjectSpace(d.Position)
			if math.abs(o.X) < mesh.Size.X / 2 + 4 and math.abs(o.Z) < mesh.Size.Z / 2 + 4 then
				table.insert(mine, d)
			end
		end
		if #mine == 0 then -- scenery in the packed streets: a casita, shut (Kit.openAll gives it its inside)
			local f = mesh.CFrame.LookVector
			f = math.abs(f.X) > math.abs(f.Z) and V(math.sign(f.X), 0, 0) or V(0, 0, math.sign(f.Z))
			local ground = mesh.Position.Y - mesh.Size.Y / 2
			local mid = V(mesh.Position.X, ground, mesh.Position.Z) - f * 0.5
			local holder = mesh.Parent
			local folder = #holder:GetChildren() == 1 and holder.Parent or holder
			mesh:Destroy()
			if holder ~= folder then
				holder:Destroy()
			end
			n += 1
			local m = Kit.place("Casita", folder, CFrame.lookAt(mid, mid + f), (n % #Kit.Looks.Casita) + 1)
			m:SetAttribute("Shut", true)
			m:SetAttribute("Rebuilt", true)
			small += 1
			continue
		end
		-- which way it faces: where its doors look, or where the model looks if they disagree
		local f = mine[1].CFrame.LookVector
		for _, d in mine do
			if d.CFrame.LookVector:Dot(f) < 0.5 then
				f = mesh.CFrame.LookVector
			end
		end
		f = math.abs(f.X) > math.abs(f.Z) and V(math.sign(f.X), 0, 0) or V(0, 0, math.sign(f.Z))
		local half = (math.abs(mesh.CFrame.RightVector:Dot(f)) * mesh.Size.X + math.abs(mesh.CFrame.LookVector:Dot(f)) * mesh.Size.Z) / 2
		local wide = math.abs(mesh.CFrame.RightVector:Dot(f)) * mesh.Size.Z + math.abs(mesh.CFrame.LookVector:Dot(f)) * mesh.Size.X
		local kind = #mine == 1 and "Cottage" or "Fourplex"
		local ground = mesh.Position.Y - mesh.Size.Y / 2
		local mid = V(mesh.Position.X, ground, mesh.Position.Z) + f * (half - KIT_HALF[kind])
		local lot = mesh.Parent
		-- what hung on the old walls: graffiti, lamps, signs
		local inflate = mesh.Size + V(2.4, 0, 2.4)
		for _, p in lot:GetChildren() do
			if p:IsA("BasePart") and p ~= mesh then
				local o = mesh.CFrame:PointToObjectSpace(p.Position)
				if math.abs(o.X) < inflate.X / 2 and math.abs(o.Z) < inflate.Z / 2 and p.Position.Y > ground + 2 then
					p:Destroy()
				end
			end
		end
		mesh:Destroy()
		n += 1
		local look = (n % #Kit.Looks[kind]) + 1
		local m = Kit.place(kind, lot, CFrame.lookAt(mid, mid + f), look, { Front = true })
		local near = OverlapParams.new()
		near.FilterType, near.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { lot, homes }
		local function clash()
			local cf, size = m.House:GetBoundingBox()
			for _, h in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 2, 0), size - V(1, 4, 1), near) do
				if h.CanCollide then
					return true
				end
			end
			return false
		end
		if clash() then -- squeezed between other buildings: no outside stairs, and a little smaller to fit the gap
			m:Destroy()
			m = Kit.place(kind, lot, CFrame.lookAt(mid, mid + f), look, { Front = true, Stairs = true })
			local _, size = m.House:GetBoundingBox()
			local s = math.min(1, (wide - 0.6) / size.X)
			m:ScaleTo(s)
			m:PivotTo(m:GetPivot() + f * KIT_HALF[kind] * (1 - s)) -- keep the front on the street line
		end
		m:SetAttribute("Rebuilt", true)
		-- the old yard where the new walls stand: trees, fences, bushes, junk
		local cf, size = m.House:GetBoundingBox()
		for _, c in lot:GetChildren() do
			if c ~= m and (c.Name == "Tree" or c.Name == "Fence" or c.Name == "Bush" or c.Name == "Junk" or c.Name == "TrashPile" or c.Name == "Mailbox") then
				local at = cf:PointToObjectSpace(c:GetPivot().Position)
				if math.abs(at.X) < size.X / 2 + 1 and math.abs(at.Z) < size.Z / 2 + 1 then
					c:Destroy()
				end
			end
		end
		made += 1
		local slabs = {}
		for _, d in m:GetDescendants() do
			local slab = d.Name == "Door" and d:FindFirstChild("Slab")
			if slab and slab.Position.Y - slab.Size.Y / 2 < ground + 3 and slab.CFrame.LookVector:Dot(f) > 0.9 then
				table.insert(slabs, slab)
			end
		end
		local pivot = m:GetPivot()
		table.sort(slabs, function(a, b)
			return pivot:PointToObjectSpace(a.Position).X < pivot:PointToObjectSpace(b.Position).X
		end)
		table.sort(mine, function(a, b)
			return a:GetAttribute("Address") < b:GetAttribute("Address")
		end)
		for i, d in mine do
			local slab = slabs[i]
			if slab then
				local cf = slab.CFrame * CFrame.new(0, 0, -0.65)
				local shift = cf * d.CFrame:Inverse()
				for _, p in d:GetDescendants() do
					if p:IsA("BasePart") then
						p.CFrame = shift * p.CFrame
					end
				end
				d.CFrame = cf
				d.Size = V(slab.Size.X, slab.Size.Y, 0.6)
				for _, old in d:GetChildren() do -- the painted door and number plate of the old house: the kit has real ones
					if old.Name == "Looks" or old.Name == "Number" then
						old:Destroy()
					end
				end
				moved += 1
			end
		end
	end
	return ("%d old houses rebuilt from the kit, %d doors moved onto them, %d casitas"):format(made, moved, small)
end

return I
