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
	The new houses are shut (nobody rents them yet): attribute Shut on each.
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
	-- whole houses as one model each (CityAssets), for the small gaps: cheapest of all
	Craftsman = { 20.5, 24.5, 12.2, mesh = "Craftsman" },
	Duplex = { 18.5, 16.5, 8.2, mesh = "Duplex" },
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
		said = (c1 + c2 + c3) .. " cars, " .. (t1 + t2 + t3) .. " trees"
	end)
	return tostring(r) .. " | " .. tostring(said)
end

return I
