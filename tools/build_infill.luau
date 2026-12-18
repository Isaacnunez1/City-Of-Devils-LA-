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
}
local TRY = { -- what to try at each spot, in order
	Fourplex = { "Fourplex", "FourplexTight", "Cottage", "CottageTight" },
	Cottage = { "Cottage", "CottageTight" },
}
-- bare ground: it's fine to build on these
local BARE = { [M.Ground] = true, [M.Sand] = true, [M.Mud] = true, [M.Pebble] = true, [M.Salt] = true }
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
	local function add(lo, hi, hard)
		local entry = { lo, hi, hard }
		for i = math.floor(lo.X / BIN), math.floor(hi.X / BIN) do
			for k = math.floor(lo.Z / BIN), math.floor(hi.Z / BIN) do
				local key = key(i, k)
				bins[key] = bins[key] or {}
				table.insert(bins[key], entry)
			end
		end
	end
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") and not d:IsA("Terrain") and not d:IsDescendantOf(workspace.City.Skyline) then
			local lo, hi = box(d)
			if (hi - lo).Magnitude < 400 then -- not the ground slabs
				local hard = d.Name == "Room"
				if d.Transparency < 1 or d.CanCollide or hard then
					add(lo, hi, hard and true or d.Material)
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
		local lo, hi, what = b[1], b[2], b[3]
		local area = (hi.X - lo.X) * (hi.Z - lo.Z)
		local blocks
		if what == true then
			blocks = true
		elseif hi.Y > ground + 1.3 then
			blocks = lo.Y < ground + 40 -- not freeway decks high up (their piers still count)
		else
			-- flat on the ground: lawns, slabs, parking take their space; bare dirt doesn't, nor the block's own base
			blocks = hi.Y > ground - 0.5 and not BARE[what] and area > 2 and area < 4000
		end
		if blocks then
			local i0, i1 = math.max(1, math.floor((lo.X - x0) / CELL) + 1), math.min(nx, math.ceil((hi.X - x0) / CELL))
			local k0, k1 = math.max(1, math.floor((lo.Z - z0) / CELL) + 1), math.min(nz, math.ceil((hi.Z - z0) / CELL))
			for i = i0, i1 do
				for k = k0, k1 do
					taken[i][k] = true
				end
			end
		end
	end
	return taken, { nx, nz }, x0, z0
end

local function free(taken, n, x0, z0, a, b) -- is the rectangle from a to b (x, z corners) all free?
	local i0, i1 = math.floor((math.min(a.X, b.X) - x0) / CELL) + 1, math.ceil((math.max(a.X, b.X) - x0) / CELL)
	local k0, k1 = math.floor((math.min(a.Y, b.Y) - z0) / CELL) + 1, math.ceil((math.max(a.Y, b.Y) - z0) / CELL)
	if i0 < 1 or k0 < 1 or i1 > n[1] or k1 > n[2] then
		return false
	end
	for i = i0, i1 do
		for k = k0, k1 do
			if taken[i][k] then
				return false
			end
		end
	end
	return true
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
function I.block(cx, cz, hx, hz, folder, rng, ground)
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
	local function try(kind, side, edge, s)
		local size = SIZES[kind]
		local w, d = size[1], size[2]
		local front = V(cx, 0, cz) + side.out * edge + side.along * s
		local back = front - side.out * d
		local a = front - side.along * (w / 2)
		local b = back + side.along * (w / 2)
		local A, Bp = Vector2.new(a.X, a.Z), Vector2.new(b.X, b.Z)
		if not free(taken, n, x0, z0, A, Bp) then
			return false
		end
		take(taken, n, x0, z0, A, Bp)
		local middle = front - side.out * size[3]
		local cf = CFrame.lookAt(V(middle.X, ground, middle.Z), V(middle.X, ground, middle.Z) + side.out)
		local name = size.kit or kind
		local m = Kit.place(name, folder, cf, rng:NextInteger(1, #Kit.Looks[name]), size.skip)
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
				if try("Cottage", side, edge, s + SIZES.Cottage[1] / 2) or try("CottageTight", side, edge, s + SIZES.Cottage[1] / 2) then
					s += SIZES.Cottage[1] + 1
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
			for row = -2, 3 do
				total += I.block(col * 140, row * 140, I.HALF, I.HALF, f, rng)
				task.wait()
			end
		end
	end)
	return tostring(r) .. " | " .. total .. " houses"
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

return I
