--[[
	DrivewayBuilder: ways in for cars (the owner, Dec 19: "there is no entrance so that you can drive
	through there using your car"). Finds every parking lot in the city, looks for clear places along
	the curb, and puts a real driveway there: the curb comes down to the street, a concrete apron
	crosses the sidewalk, and whatever stood in the way (scenery cars, trash) goes.
	Only runs in Studio, after InfillBuilder's I.curbs() and I.cars():
	  require(ServerStorage.DrivewayBuilder).find() -- just says what it would do
	  require(ServerStorage.DrivewayBuilder).all()  -- builds them (stage Driveways), then CityBuilder.streaming()
	It never touches buildings, lamps, walls or poles: a place with one of those in it isn't used.
]]

local B = require(script.Parent.CityBuilder)
local T = B.tools
local V, M, pi = Vector3.new, Enum.Material, math.pi
local rgb = Color3.fromRGB

local W = {}
W.WIDE = 15 -- how wide the flat part is; the cars are about 7
W.FLARE = 2.5 -- the slope at each side
W.OUT = 3 -- how far the ramp reaches into the street
local CURB = 0.6

-- stages whose asphalt is not somewhere to park
local SKIP = { World_Roads = true, D_Ground = true, J_Ground = true, P_Ground = true, L_Checkpoint = true, L_Alley = true, K_Church = false }
-- lots that aren't asphalt: { name, x, z, wide, deep }
W.EXTRA = { { "S_GasAndCourt", 0, 140, 84, 84 } }
W.NOT = { ["C_FlatsPlaza south"] = true } -- Ray's cars stand there
W.MORE = { { "Lalo's garage", -227.8, -133, 1, 0, 11, 29 }, { "Chuy's warehouse", 159, 192.2, 0, 1, 11, 14 } } -- by hand: { name, x, z at the curb, which way out (x, z), how deep, how wide }
W.MOST = 8 -- a place that would need more cleared than this isn't worth it
-- what may be cleared out of the way, and how much we'd rather not
local LOOSE = { CurbCar = 1, TrashPile = 1, Cart = 1, Bush = 1, Couch = 2, Mattress = 2, Boxes = 1, Tire = 1, Tires = 1, Tree = 3, Palm = 3, TrashCan = 2, ParkedCar = 3, StreetLamp = 4, Litter = 0 }

local down = RaycastParams.new()
down.FilterType = Enum.RaycastFilterType.Exclude
local owner
local function ground(x, z) -- the height and material of the ground here, under anything loose that stands on it
	for _ = 1, 12 do
		local r = workspace:Raycast(V(x, 1.6, z), V(0, -4, 0), down)
		local thing = r and owner(r.Instance)
		if not thing then
			return r and r.Position.Y, r and r.Material
		end
		down:AddToFilter(thing)
	end
	return nil
end

local function extent(p)
	local s = p.CFrame:VectorToWorldSpace(p.Size)
	return V(math.abs(s.X), math.abs(s.Y), math.abs(s.Z))
end

function W.lots()
	local list = {}
	for _, st in workspace.City:GetChildren() do
		if not SKIP[st.Name] then
			for _, p in st:GetDescendants() do
				if p:IsA("BasePart") and p.Material == M.Asphalt then
					local s = extent(p)
					local top = p.Position.Y + s.Y / 2
					if s.X * s.Z > 500 and top > 0.5 and top < 0.8 then
						table.insert(list, { Name = st.Name, X = p.Position.X, Z = p.Position.Z, W = s.X, D = s.Z })
					end
				end
			end
		end
	end
	for _, e in W.EXTRA do
		table.insert(list, { Name = e[1], X = e[2], Z = e[3], W = e[4], D = e[5] })
	end
	table.sort(list, function(a, b)
		return a.Name .. a.X < b.Name .. b.X
	end)
	return list
end

local boxes = OverlapParams.new()
boxes.FilterType = Enum.RaycastFilterType.Include
boxes.FilterDescendantsInstances = { workspace }
boxes.MaxParts = 400

function owner(p) -- the thing this part belongs to, if it's loose
	local at = p
	while at and at ~= workspace do
		if LOOSE[at.Name] then
			return at, LOOSE[at.Name]
		end
		at = at.Parent
	end
	return nil
end

function W.isWall(p) -- a low garden wall (or its cap): a driveway may cut through it
	return p.ClassName == "Part" and p.Shape == Enum.PartType.Block and p.Size.Y < 3.4 and math.min(p.Size.X, p.Size.Z) < 1.3 and math.max(p.Size.X, p.Size.Z) > 5 and p.Position.Y + p.Size.Y / 2 < 4.2
end

-- What stands in a driveway at cf (at the curb, +Z toward the street)? Cost, the loose things, or what blocks it.
local function inTheWay(cf, deep)
	local cost, loose, seen = 0, {}, {}
	local long = deep + 8
	for _, p in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 4.2, 8 - long / 2), V(W.WIDE - 1, 6, long), boxes) do
		if not p:IsA("Terrain") and (p.Transparency < 1 or p.CanCollide) and p.Name ~= "Room" then
			local thing, c = owner(p)
			if thing then
				if not seen[thing] then
					seen[thing] = true
					cost += c
					table.insert(loose, thing)
				end
			elseif W.isWall(p) then
				cost += 3
				table.insert(loose, p)
			else
				return nil, p:GetFullName():gsub("Workspace%.", "") .. string.format(" %.1f,%.1f,%.1f", p.Size.X, p.Size.Y, p.Size.Z)
			end
		end
	end
	return cost, loose
end

local SIDES = { { "south", V(0, 0, 1) }, { "north", V(0, 0, -1) }, { "east", V(1, 0, 0) }, { "west", V(-1, 0, 0) } }

-- Every place along one side of a lot where a driveway fits.
local function along(lot, out)
	local right = V(0, 1, 0):Cross(out)
	local half = (math.abs(out.X) > 0 and lot.W or lot.D) / 2
	local reach = (math.abs(out.X) > 0 and lot.D or lot.W) / 2
	local mid = V(lot.X, 0, lot.Z)
	local good, why = {}, {}
	for d = -reach + W.WIDE / 2 + 2, reach - W.WIDE / 2 - 2, 2 do
		local edge = mid + right * d + out * half
		local curb -- how far the street is from the lot
		for o = 0.5, 17, 0.25 do
			local y, mat = ground(edge.X + out.X * o, edge.Z + out.Z * o)
			if y and y < 0.3 and y > -0.3 and mat == M.Asphalt then
				curb = o
				break
			elseif not y or y > 1 then
				break
			end
		end
		local reason
		if curb then
			local at = edge + out * curb
			local cf = CFrame.lookAt(at, at - out) -- +Z is the street
			-- the street has to be there for the whole width
			local flat = true
			for _, x in { -W.WIDE / 2 - W.FLARE, 0, W.WIDE / 2 + W.FLARE } do
				local a, b = (cf * CFrame.new(x, 0, 4)).Position, (cf * CFrame.new(x, 0, -2)).Position
				local ya, ma = ground(a.X, a.Z)
				local yb = ground(b.X, b.Z)
				if not (ya and ya < 0.3 and ma == M.Asphalt and yb and yb > 0.4 and yb < 0.9) then
					flat = false
				end
			end
			if flat then
				local cost, loose = inTheWay(cf, curb + 13)
				if cost and cost > W.MOST then
					reason = "too much in the way"
				elseif cost then
					table.insert(good, { At = cf, Cost = cost, Loose = loose, Deep = curb, D = d, Reach = reach })
				else
					reason = loose
				end
			else
				reason = "uneven"
			end
		else
			reason = "no street"
		end
		if reason then
			why[reason] = (why[reason] or 0) + 1
		end
	end
	return good, why
end

-- The best ones: up to two on a long side, apart from each other, near the two ends of the lot.
local function choose(good)
	local picked = {}
	local want = good[1] and good[1].Reach > 38 and { -0.5, 0.5 } or { 0 }
	for _, w in want do
		local best, score
		for _, g in good do
			local s = g.Cost * 5 + math.abs(g.D - w * g.Reach)
			local far = true
			for _, p in picked do
				far = far and math.abs(p.D - g.D) > 30
			end
			if far and (not score or s < score) then
				best, score = g, s
			end
		end
		table.insert(picked, best)
	end
	return picked
end

function W.plan(hand) -- hand = only the ones by hand
	local all, says = {}, {}
	for _, lot in hand and {} or W.lots() do
		local line = string.format("%s (%d, %d) %dx%d:", lot.Name, lot.X, lot.Z, lot.W, lot.D)
		for _, side in SIDES do
			local good, why = along(lot, side[2])
			local picked = W.NOT[lot.Name .. " " .. side[1]] and {} or choose(good)
			if #picked > 0 then
				local costs = {}
				for _, p in picked do
					p.Lot = lot.Name
					table.insert(all, p)
					table.insert(costs, string.format("%d/%d", p.D, p.Cost))
				end
				line ..= " " .. side[1] .. " " .. table.concat(costs, ",")
			else
				local most, n = "", 0
				for k, c in why do
					if c > n then
						most, n = k, c
					end
				end
				line ..= " [" .. side[1] .. ": " .. most:sub(-60) .. "]"
			end
		end
		table.insert(says, line)
		task.wait()
	end
	for _, e in W.MORE do
		local p = V(e[2], 0, e[3])
		local cf = CFrame.lookAt(p, p - V(e[4], 0, e[5]))
		local normal = W.WIDE
		W.WIDE = e[7] or normal
		local cost, loose = inTheWay(cf, e[6] - 8)
		W.WIDE = normal
		table.insert(all, { At = cf, Wide = e[7], Cost = cost or 0, Loose = cost and loose or {}, Deep = e[6], Lot = e[1] })
		table.insert(says, e[1] .. ": " .. (cost and "by hand, " .. cost or "in the way: " .. tostring(loose)))
	end
	return all, says
end

-- Build one -------------------------------------------------------------------------------
local cut
function cut(p, cf, cap) -- a gap in a low wall, and in the cap on top of it
	if not cap then
		for _, c in p.Parent:GetChildren() do
			if c ~= p and c:IsA("Part") and not c.CanQuery and c.Size.Y < 0.5 and (c.Position - p.Position - V(0, p.Size.Y / 2 + 0.12, 0)).Magnitude < 0.2 then
				cut(c, cf, true)
				break
			end
		end
	end
	local away = math.abs(cf.RightVector:Dot(p.CFrame.RightVector)) > 0.5 and "X" or "Z"
	local axis = away == "X" and p.CFrame.RightVector or p.CFrame.ZVector
	local len = p.Size[away]
	local mid = (p.Position - cf.Position):Dot(cf.RightVector)
	local dir = axis:Dot(cf.RightVector) > 0 and 1 or -1
	local gap = W.WIDE / 2 + 0.6
	for _, s in { { mid - len / 2, math.min(mid + len / 2, -gap) }, { math.max(mid - len / 2, gap), mid + len / 2 } } do
		local n = s[2] - s[1]
		if n > 1 then
			local piece = p:Clone()
			piece.Size = away == "X" and V(n, p.Size.Y, p.Size.Z) or V(p.Size.X, p.Size.Y, n)
			piece.CFrame = p.CFrame + axis * dir * ((s[1] + s[2]) / 2 - mid)
			piece.Parent = p.Parent
		end
	end
	p:Destroy()
end

local function shift(lamp, cf) -- a street lamp steps aside
	local at = cf:PointToObjectSpace(lamp:GetBoundingBox().Position)
	local side = at.X < 0 and -1 or 1
	lamp:PivotTo(lamp:GetPivot() + cf.RightVector * (side * (W.WIDE / 2 + W.FLARE + 1.5) - at.X))
end

function W.build(f, p, rng)
	local cf = p.At
	local normal = W.WIDE
	W.WIDE = p.Wide or normal
	for _, thing in p.Loose do
		if thing.Parent then
			if W.isWall(thing) then
				cut(thing, cf)
			elseif thing.Name == "StreetLamp" then
				shift(thing, cf)
			else
				thing:Destroy()
			end
		end
	end
	local m = T.model(f, "Driveway")
	local top = CURB + 0.09
	local color = rgb(206, 201, 190):Lerp(rgb(182, 177, 168), rng:NextNumber())
	local apron = T.solid(m, V(W.WIDE, 0.3, p.Deep + 0.6), cf * CFrame.new(0, top - 0.15, -(p.Deep + 0.6) / 2), color, M.Concrete)
	T.picture(apron, "GroundGrime", Enum.NormalId.Top, 31, 31, 0.25)
	local ramp = T.solid(m, V(W.WIDE, top, W.OUT), cf * CFrame.new(0, top / 2, W.OUT / 2) * CFrame.Angles(0, pi, 0), color, M.Concrete, "WedgePart")
	ramp.Color = apron.Color
	for _, s in { -1, 1 } do
		-- the corner piece's high point is over its +X, -Z corner
		local c = cf * CFrame.new(s * (W.WIDE + W.FLARE) / 2, top / 2, W.OUT / 2)
		local size = V(W.FLARE, top, W.OUT)
		if s > 0 then
			c *= CFrame.Angles(0, pi / 2, 0)
			size = V(W.OUT, top, W.FLARE)
		end
		local flare = T.solid(m, size, c, color, M.Concrete, "CornerWedgePart")
		flare.Color = apron.Color
		-- the joint between the driveway and the sidewalk
		T.deco(m, V(0.16, 0.04, p.Deep), cf * CFrame.new(s * W.WIDE / 2, top, -p.Deep / 2), rgb(104, 101, 96), M.Concrete)
		-- years of tires
		local mark = T.deco(m, V(1.5, 0.02, p.Deep + 0.4), cf * CFrame.new(s * rng:NextNumber(2.2, 3.4), top + 0.012, -p.Deep / 2), rgb(62, 60, 58), M.Concrete)
		mark.Transparency = rng:NextNumber(0.72, 0.85)
	end
	T.deco(m, V(W.WIDE, 0.04, 0.16), cf * CFrame.new(0, top, -p.Deep * 0.55), rgb(104, 101, 96), M.Concrete)
	W.WIDE = normal
	return m
end

-- Just the ones by hand again (W.MORE), without touching the rest.
function W.byHand()
	local f = workspace.City.Driveways
	for _, e in W.MORE do -- the old one first, or it's in its own way
		for _, m in f:GetChildren() do
			local off = m:GetBoundingBox().Position - V(e[2], 0, e[3])
			if math.abs(off.X) < 16 and math.abs(off.Z) < 16 then
				m:Destroy()
			end
		end
	end
	local all, says = W.plan(true)
	for _, p in all do
		W.build(f, p, Random.new(5757))
	end
	return table.concat(says, "\n")
end

-- Bushes and trash that nothing can touch don't show up in the search above: look for them by hand.
local function sweep(all)
	local n = 0
	for i, d in workspace.City:GetDescendants() do
		if d:IsA("BasePart") and not d.CanQuery and d.Position.Y < 5 and LOOSE[d.Name] and LOOSE[d.Name] > 0 then
			for _, p in all do
				local at = p.At:PointToObjectSpace(d.Position)
				if math.abs(at.X) < W.WIDE / 2 + d.Size.X / 2 and at.Z < 7 and at.Z > -p.Deep - 12 then
					d:Destroy()
					n += 1
					break
				end
			end
		end
		if i % 20000 == 0 then
			task.wait()
		end
	end
	return n
end

function W.all()
	local all, says = W.plan()
	local swept = sweep(all)
	local rng = Random.new(5757)
	local r = T.stage("Driveways", function(f)
		for _, p in all do
			W.build(f, p, rng)
		end
	end)
	return tostring(r) .. " | " .. #all .. " driveways, " .. swept .. " bits of trash\n" .. table.concat(says, "\n")
end

function W.find()
	local all, says = W.plan()
	return #all .. " driveways\n" .. table.concat(says, "\n")
end

return W
