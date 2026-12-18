--[[
	BeltBuilder: The Industrial Belt (docs/MAP.md, step 5), the strip between the ocean and the river
	channel north of Port Diablo: warehouses you rent, steel sheds, a rail yard, a junkyard, a scrap
	yard and a truck yard. Only runs in Studio, after WorldBuilder (W.ground, W.roads), KitBuilder and
	FlatsBuilder.farCity:
	  require(ServerStorage.BeltBuilder).all()   then Belt.homes() (after every CityBuilder.homes()),
	  CityBuilder.cameras() and CityBuilder.streaming()
	The grid is The Flats' grid carried west (streets every 140 studs). D1 crosses it at z -900 and P4
	runs down its middle at x -1190 south of D1: Belt.gaps() opens their barriers where a street meets
	them, so run it again after every W.roads().
	Same rules as CityBuilder: every "cf" is on the ground, fronts face -Z.
]]

local B = require(script.Parent.CityBuilder)
local Kit = require(script.Parent.KitBuilder)
local T = B.tools
local solid, deco, cyl, words, at, turn, prop, picture, model, stage = T.solid, T.deco, T.cyl, T.words, T.at, T.turn, T.prop, T.picture, T.model, T.stage
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local SOUTH, EAST, WEST = turn(pi), turn(-pi / 2), turn(pi / 2)
local CURB = 0.6
local STEEL, WHITE, YELLOW, DARK = rgb(98, 102, 106), rgb(232, 230, 224), rgb(206, 166, 52), rgb(28, 28, 30)
local DIRT, RUST = rgb(118, 104, 86), rgb(120, 74, 50)
local rng = Random.new(5150)

local Belt = {}
Belt.AREA = { -1372, -1047, -1375, -392 } -- x from / to, z from / to (the river's west bank, the port's north fence)
Belt.X = { -1330, -1190, -1050 } -- streets running north and south (-1050's lanes sit at -1058, off the river wall)
Belt.Z = { -1330, -1190, -1050, -910, -770, -630, -490 } -- east and west (-910 is D1 itself)
local HALF = 18.6
local RIVER_ROAD = -1058
local D1 = { Z = -900, Half = 29 } -- the freeways' decks are 58 wide
local P4 = { X = -1190, Half = 29, From = -900 } -- down the middle, south of D1
-- street names, for the warehouses' addresses and the Maps app
Belt.NAMES = {
	X = { "Seawall Rd", "Foundry Ave", "Channel Rd" },
	Z = { "Smelter St", "Boxcar St", "Tallow St", "D1", "Rivet St", "Cinder St", "Gantry St" },
}

-- The blocks, (column, row): x from / to, z from / to, after the freeways took their bite.
local function blockOf(i, j)
	local x0, x1 = Belt.X[i] + HALF, Belt.X[i + 1] - HALF
	local z0 = Belt.Z[j] + HALF
	local z1 = j < #Belt.Z and Belt.Z[j + 1] - HALF or Belt.AREA[4]
	if j == 3 then
		z1 = math.min(z1, D1.Z - D1.Half - 3)
	elseif j == 4 then
		z0 = math.max(z0, D1.Z + D1.Half + 3)
	end
	if z0 > P4.From then -- P4 between the columns
		if i == 1 then
			x1 = math.min(x1, P4.X - P4.Half - 3)
		else
			x0 = math.max(x0, P4.X + P4.Half + 3)
		end
	end
	return x0, x1, z0, z1
end
Belt.blockOf = blockOf
local UNDER = { 2, 7 } -- P4 swings east across this one on its way to the port: dirt where it isn't road
local function railBlock(i, j) -- the rail yard: the east column north of D1
	return i == 2 and j <= 3
end

-- Pieces -----------------------------------------------------------------------------------------
local function paint(f, size, cf, color, see)
	local p = deco(f, size, cf, color, M.Concrete)
	p.Transparency = see or rng:NextNumber(0.25, 0.5)
	return p
end

local function litter(f, size, cf)
	local p = deco(f, size, cf, WHITE)
	p.Transparency = 1
	picture(p, "Litter", Enum.NormalId.Top, 14)
end

local function block(f, x0, x1, z0, z1, top, mat)
	local m = model(f, "Block")
	local cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
	picture(solid(m, V(w, CURB, d), at(cx, CURB / 2, cz), top or rgb(126, 122, 116), mat or M.Concrete), "GroundGrime", Enum.NormalId.Top, 47, 47, 0)
	for _, s in { { V(w + 0.8, CURB + 0.02, 0.9), at(cx, CURB / 2, z0) }, { V(w + 0.8, CURB + 0.02, 0.9), at(cx, CURB / 2, z1) }, { V(0.9, CURB + 0.02, d), at(x0, CURB / 2, cz) }, { V(0.9, CURB + 0.02, d), at(x1, CURB / 2, cz) } } do
		solid(m, s[1], s[2], rgb(170, 166, 158), M.Concrete)
	end
	return m
end

-- chain link with a strand of barbed wire on top, from a to b (on the ground)
local function fence(f, a, b, h)
	T.fence(f, a, b, h or 8)
	local top = (h or 8) + 0.6
	deco(f, V(0.12, 0.12, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b) * at(0, top, 0), rgb(70, 70, 72), M.Metal)
end

local function sign(f, cf, w, h, text, back, color) -- a painted board, words facing -Z
	local board = deco(f, V(w, h, 0.3), cf, back, M.Metal)
	picture(board, "WallGrime", Enum.NormalId.Front, w, h, 0.35)
	words(board, text, color or WHITE, Enum.Font.Oswald)
	return board
end

-- a steel shed you can walk into (KitBuilder Kit.hollow): cf = the middle of its front on the ground
local function shed(f, cf, W, D, H, color, o)
	local box = solid(f, V(W, H, D), cf * at(0, H / 2, D / 2), color, o.mat or M.CorrodedMetal)
	o.open = true
	Kit.hollow(box, o)
	return cf * at(0, 0, D / 2)
end

local function scrap(f, cf, n, r) -- a pile of twisted steel
	for k = 1, n do
		local s = V(r:NextNumber(1.5, 6), r:NextNumber(0.3, 2), r:NextNumber(0.4, 3))
		local color = ({ RUST, rgb(86, 80, 74), rgb(140, 96, 64), rgb(64, 62, 60) })[r:NextInteger(1, 4)]
		deco(f, s, cf * at(r:NextNumber(-5, 5), r:NextNumber(0.3, 4.5) * (1 - k / (n + 2)), r:NextNumber(-5, 5)) * CFrame.Angles(r:NextNumber(-0.7, 0.7), r:NextNumber(0, 6), r:NextNumber(-0.7, 0.7)), color, M.CorrodedMetal)
	end
end

local function tires(f, cf, n)
	for k = 0, n - 1 do
		cyl(f, 0.95, 2.7, cf * at(0, 0.5 + k * 0.95, 0) * CFrame.Angles(0, 0, pi / 2), rgb(30, 29, 28), M.SmoothPlastic)
	end
end

-- The ground: asphalt, blocks, paint, lamps, poles; a seawall on the ocean side -------------------
function Belt.ground()
	local city = workspace.City
	local a = Belt.AREA
	local gone = 0
	local sky = city:FindFirstChild("FarCity") and city.FarCity:FindFirstChild("Skyline")
	for _, p in sky and sky:GetDescendants() or {} do -- the far shapes stood in for the belt until now
		if p:IsA("BasePart") and p.Parent and p.Position.X > a[1] - 10 and p.Position.X < a[2] and p.Position.Z > a[3] - 10 and p.Position.Z < a[4] then
			p:Destroy()
			gone += 1
		end
	end
	-- the land under it is flat (WorldBuilder TOWNS), but freeway banks bulge up through the street
	workspace.Terrain:FillBlock(CFrame.new((a[1] + a[2]) / 2, 8, (a[3] + a[4]) / 2), V(a[2] - a[1], 16, a[4] - a[3]), M.Air)
	return stage("B_Ground", function(f)
		local tar = solid(f, V(a[2] - a[1], 4, a[4] - a[3]), at((a[1] + a[2]) / 2, -2.02, (a[3] + a[4]) / 2), rgb(150, 146, 140), M.Asphalt)
		tar.Name = "Asphalt"
		picture(tar, "GroundGrime", Enum.NormalId.Top, 64, 64, 0.45)
		for i = 1, #Belt.X - 1 do
			for j = 1, #Belt.Z do
				local x0, x1, z0, z1 = blockOf(i, j)
				if i == UNDER[1] and j == UNDER[2] then
					continue
				end
				block(f, x0, x1, z0, z1)
				for x = x0 + 20, x1 - 16, 52 do
					if railBlock(i, j) then
						if x > x0 + 20 then
							break
						end
						x = x0 + 3 -- just the one, by the corner, clear of the tracks
					end
					T.streetLamp(f, at(x, CURB, z0 + 1.6))
					T.streetLamp(f, at(x, CURB, z1 - 1.6) * SOUTH)
				end
				if rng:NextNumber() < 0.8 and not railBlock(i, j) then
					prop(f, "TrashPile", at(rng:NextNumber(x0 + 10, x1 - 10), CURB, z0 + 2.4) * turn(rng:NextNumber(-0.4, 0.4)), rng:NextNumber(0.8, 1.2))
				end
				litter(f, V(x1 - x0, 0.02, 3), at((x0 + x1) / 2, 0.05, z0 - 2.6))
			end
		end
		-- yellow lines: down the north-south streets where they're streets (not P4), along the cross streets
		for i, x in Belt.X do
			local lx = i == 3 and RIVER_ROAD or x
			for j = 1, #Belt.Z do
				local _, _, z0, z1 = blockOf(1, j)
				if not (i == 2 and z0 > P4.From) then
					for _, o in { -0.4, 0.4 } do
						paint(f, V(0.35, 0.06, z1 - z0), at(lx + o, 0.03, (z0 + z1) / 2), YELLOW)
					end
				end
			end
		end
		for j, z in Belt.Z do
			if z ~= -910 then
				for i = 1, #Belt.X - 1 do
					local x0, x1 = blockOf(i, math.min(j, #Belt.Z))
					x0, x1 = (i == 1 and Belt.X[1] + HALF or x0), (i == 2 and RIVER_ROAD - 9 or x1)
					for _, o in { -0.4, 0.4 } do
						paint(f, V(x1 - x0, 0.06, 0.35), at((x0 + x1) / 2, 0.03, z + o), YELLOW)
					end
				end
			end
		end
		-- the ocean side: a concrete seawall, rocks at its foot, a fence along the top
		local wall = solid(f, V(3, 9, a[4] - a[3]), at(a[1] - 1.5, -4.2, (a[3] + a[4]) / 2), rgb(146, 140, 130), M.Concrete)
		picture(wall, "WallGrime", Enum.NormalId.Left, 30, 9, 0.4)
		for z = a[3] + 20, a[4] - 20, 90 do
			fence(f, V(a[1] + 1.2, CURB - 0.6, z - 45), V(a[1] + 1.2, CURB - 0.6, z + 45))
		end
		for k = 1, 40 do
			local p = solid(f, V(rng:NextNumber(3, 7), rng:NextNumber(2, 4), rng:NextNumber(3, 7)), at(a[1] - rng:NextNumber(1, 7), -5.5, rng:NextNumber(a[3], a[4])) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6), rng:NextNumber(-0.4, 0.4)), rgb(110, 104, 96), M.Rock)
			p.CanCollide = false
		end
		-- the river side: the channel's own wall is there; a fence along the road
		fence(f, V(a[2] - 0.6, 0, a[3] + 4), V(a[2] - 0.6, 0, D1.Z - D1.Half - 2))
		fence(f, V(a[2] - 0.6, 0, D1.Z + D1.Half + 2), V(a[2] - 0.6, 0, a[4] - 4))
		-- the north end: a fence across, past the last street
		fence(f, V(a[1] + 2, CURB - 0.6, a[3] + 1), V(a[2] - 2, 0, a[3] + 1), 10)
		-- power poles along the cross streets, the wires sagging between
		for j = 1, #Belt.Z do
			local z = Belt.Z[j]
			if z ~= -910 then
				local tops = {}
				for i = 1, #Belt.X - 1 do -- on the sidewalk: by each corner and in the middle (the middle of the rail yard is between the tracks)
					local x0, x1 = blockOf(i, j)
					if z > P4.From and i == 2 then
						table.insert(tops, false) -- P4 runs between: no wire across it
					end
					if not (i == UNDER[1] and j == UNDER[2]) then
						for _, x in { x0 + 4, (x0 + x1) / 2, x1 - 4 } do
							local c = at(x, CURB, z + HALF + 1) * turn(pi / 2)
							T.powerPole(f, c)
							table.insert(tops, c * at(0, 29.2, 0))
						end
					end
				end
				for k = 1, #tops - 1 do
					if tops[k] and tops[k + 1] then
						for _, dx in { -3.4, 0, 3.4 } do
							T.wire(f, (tops[k] * at(dx, 0, 0)).Position, (tops[k + 1] * at(dx, 0, 0)).Position)
						end
					end
				end
			end
		end
	end) .. " | far shapes taken away: " .. gone
end

-- Where a street meets D1 or P4: their barriers open, and a short ramp up onto the deck. --------
-- x, z = where the street's middle meets the freeway's middle; along = the freeway runs along X or Z
Belt.GAPS = {
	{ Belt.X[1], D1.Z, "X" }, { Belt.X[2], D1.Z, "X" }, { RIVER_ROAD, D1.Z, "X" },
	{ P4.X, Belt.Z[5], "Z" }, { P4.X, Belt.Z[6], "Z" }, { P4.X, Belt.Z[7], "Z" },
}
function Belt.gaps()
	local roads = workspace.City:FindFirstChild("World_Roads")
	assert(roads, "run WorldBuilder.roads() first")
	local cut, made = 0, 0
	local old = workspace.City:FindFirstChild("B_Gaps")
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { roads }
	for _, g in Belt.GAPS do
		local runsX = g[3] == "X" -- the freeway runs along X: the street crosses it along Z
		local size = runsX and V(32, 20, D1.Half * 2 + 6) or V(P4.Half * 2 + 6, 20, 32)
		local box = CFrame.new(g[1], 4, g[2])
		for _, p in workspace:GetPartBoundsInBox(box, size, params) do
			if p.Name == "Side" and p.Parent then
				-- split it: keep what's outside the gap, along the part's own length (Z)
				local half = p.Size.Z / 2
				local mid = p.CFrame:PointToObjectSpace(box.Position).Z
				local gapHalf = 16
				for _, piece in { { -half, mid - gapHalf }, { mid + gapHalf, half } } do
					if piece[2] - piece[1] > 0.5 then
						local q = p:Clone()
						q.Size = V(p.Size.X, p.Size.Y, piece[2] - piece[1])
						q.CFrame = p.CFrame * CFrame.new(0, 0, (piece[1] + piece[2]) / 2)
						q.Parent = p.Parent
					end
				end
				p:Destroy()
				cut += 1
			end
		end
	end
	if old then
		old:Destroy()
	end
	local r = stage("B_Gaps", function(f)
		for _, g in Belt.GAPS do
			local runsX = g[3] == "X"
			for _, s in { -1, 1 } do
				local half = runsX and D1.Half or P4.Half
				-- (the street on the P4 side of D1 at Foundry Ave is P4 itself)
				if not (runsX and g[1] == P4.X and s > 0) then
					local toDeck = runsX and V(0, 0, -s) or V(-s, 0, 0)
					local edge = V(g[1], 0, g[2]) - toDeck * half
					local mid = edge - toDeck * 3
					local w = solid(f, V(30, 0.9, 6), CFrame.lookAt(mid + V(0, 0.45, 0), mid + V(0, 0.45, 0) - toDeck), rgb(118, 116, 112), M.Asphalt, "WedgePart")
					w.Name = "Ramp"
					made += 1
				end
			end
		end
	end)
	return ("%d barrier pieces cut, %d ramps | %s"):format(cut, made, tostring(r))
end

-- The warehouses you rent: three roll-up bays each (CityBuilder's B.warehouse), and their doors ------
-- { column, row, which way the gates face, the address before the bay number, the sign }
Belt.WAREHOUSES = {
	{ 1, 1, "south", "Boxcar St Warehouse #", "BOXCAR ST WAREHOUSE" },
	{ 1, 3, "north", "Tallow St Warehouse #", "TALLOW ST WAREHOUSE" },
	{ 2, 4, "south", "Rivet St Warehouse #", "RIVET ST STORAGE" },
	{ 1, 6, "north", "Cinder St Warehouse #", "CINDER ST WAREHOUSE" },
}
local function frameOf(w)
	local x0, x1, z0, z1 = blockOf(w[1], w[2])
	local cx, D = (x0 + x1) / 2, B.WH.D
	if w[3] == "south" then
		return at(cx, CURB, z1 - 15 - D / 2) * SOUTH
	end
	return at(cx, CURB, z0 + 15 + D / 2)
end

function Belt.warehouses()
	return stage("B_Warehouses", function(f)
		for _, w in Belt.WAREHOUSES do
			local frame = frameOf(w)
			local m = model(f, "Warehouse")
			B.warehouse(m, frame, w[5], B.BAYS, w[4])
			-- the yard behind (if there's room before the block ends): containers
			local _, _, z0, z1 = blockOf(w[1], w[2])
			if z1 - z0 - 15 - B.WH.D > 40 then
				T.container(m, frame * at(-18, 0, B.WH.D / 2 + 12) * turn(pi / 2), ({ rgb(148, 62, 44), rgb(46, 92, 122), rgb(186, 146, 50) })[rng:NextInteger(1, 3)])
				T.container(m, frame * at(6, 0, B.WH.D / 2 + 12) * turn(pi / 2), rgb(80, 96, 70))
				if rng:NextNumber() < 0.6 then
					T.container(m, frame * at(6, 8.5, B.WH.D / 2 + 12.4) * turn(pi / 2 + 0.03), rgb(150, 150, 146))
				end
			end
			T.crate(m, frame * at(B.WH.W / 2 + 4, 0, 4) * turn(0.2), 3)
			T.crate(m, frame * at(B.WH.W / 2 + 4.5, 0, 8) * turn(-0.1), 2.6)
			T.dumpster(m, frame * at(-B.WH.W / 2 - 4, 0, 10) * turn(pi / 2))
		end
	end)
end

-- The doors you rent the bays by, in workspace.Homes (like CityBuilder.homes() makes the Rust St ones).
-- CityBuilder.homes() starts the folder over, so run this again after it.
function Belt.homes()
	local folder = workspace:FindFirstChild("Homes")
	assert(folder, "run CityBuilder.homes() first")
	local n = 0
	for _, w in Belt.WAREHOUSES do
		local frame = frameOf(w)
		for i, x in B.BAYS do
			local name = w[4] .. i
			local old = folder:FindFirstChild(name)
			if old then
				old:Destroy()
			end
			local ground = frame * at(x, B.WH.Floor, -B.WH.D / 2 - 0.35)
			local door = deco(folder, V(4, 7.6, 0.6), ground * at(0, 3.8, 0), DARK, M.SmoothPlastic)
			door.Name, door.Transparency = name, 1
			door:SetAttribute("Address", name)
			door:SetAttribute("Size", "Warehouse")
			door:SetAttribute("Out", "Industrial Belt")
			local s = deco(door, V(3.4, 2, 0.08), ground * at(2.6, 6.4, -0.12) * CFrame.Angles(0, 0, -0.04), rgb(206, 198, 176), M.Cardboard)
			s.Name = "ForRent"
			words(s, "FOR RENT", rgb(176, 44, 36), Enum.Font.Oswald)
			n += 1
		end
	end
	return n .. " warehouse bays"
end

-- Sheds: steel buildings you walk into, their yards ----------------------------------------------
function Belt.sheds()
	local r = Random.new(808)
	return stage("B_Sheds", function(f)
		-- Diablo Steel & Iron: a long shed on Rivet St, a crane rail in its yard
		do
			local x0, x1, z0, z1 = blockOf(1, 5)
			local front = at((x0 + x1) / 2, CURB, z0 + 12)
			local back = shed(f, front, 76, 56, 22, rgb(110, 116, 118), {
				name = "SteelShed", fill = "port",
				holes = { { "Front", -20, 0, 16, 15, "gate" }, { "Front", 4, 0, 16, 15, "gate", "Locked. Nobody's working today." }, { "Front", 26, 0, 3.6, 7.6, "door" } },
			})
			sign(f, front * at(0, 19, -0.5), 36, 3.4, "DIABLO STEEL & IRON", rgb(44, 48, 56), rgb(236, 180, 70))
			scrap(f, back * at(-24, 0, 36), 14, r)
			for _, x in { -8, 14 } do
				T.crate(f, back * at(x, 0, 34) * turn(r:NextNumber(-0.3, 0.3)), 3.2)
			end
		end
		-- Canal Machine Works: a smaller shed, its door open, drums out front
		do
			local x0, x1, z0, z1 = blockOf(2, 5)
			local front = at((x0 + x1) / 2 - 8, CURB, z0 + 14)
			shed(f, front, 60, 44, 18, rgb(150, 140, 120), {
				name = "MachineShed", fill = "shed",
				holes = { { "Front", -10, 0, 14, 12, "gate" }, { "Front", 12, 0, 14, 12, "gate", "Locked." }, { "Front", 24, 0, 3.6, 7.6, "door" } },
			})
			sign(f, front * at(0, 15.5, -0.5), 28, 3, "CANAL MACHINE WORKS", rgb(120, 40, 34), WHITE)
			for k = 0, 4 do
				prop(f, "Drum", front * at(-28 + k * 2.4, 0, -4 - (k % 2) * 2.2))
			end
			prop(f, "EngineHoist", front * at(26, 0, -6) * turn(0.6))
			prop(f, "ToolChest", front * at(28, 0, 6) * turn(-pi / 2))
		end
		-- the recycler on Gantry St
		do
			local x0, x1, z0, z1 = blockOf(1, 7)
			local front = at((x0 + x1) / 2 + 6, CURB, z0 + 12)
			shed(f, front, 66, 46, 20, rgb(96, 104, 96), {
				name = "RecyclerShed", fill = "freight", lift = 0,
				holes = { { "Front", -14, 0, 14, 14, "gate" }, { "Front", 10, 0, 14, 14, "gate", "Locked." }, { "Front", 27, 0, 3.6, 7.6, "door" } },
			})
			sign(f, front * at(0, 17, -0.5), 30, 3, "WE BUY SCRAP  CASH", rgb(40, 90, 56), rgb(240, 224, 160))
			for _, z in { 8, 30 } do
				scrap(f, front * at(-44, 0, z), 9, r)
			end
		end
	end)
end

-- The rail yard: four tracks along the east column north of D1, cars standing on them -----------
Belt.TRACKS = { -1158, -1143, -1098, -1083 }
local function boxcar(f, cf, color, tank)
	local m = model(f, tank and "TankCar" or "Boxcar")
	local L = 40
	deco(m, V(8.6, 1, L), cf * at(0, 3.1, 0), rgb(40, 38, 36), M.Metal) -- the frame
	for _, z in { -L / 2 + 6, L / 2 - 6 } do -- the wheel trucks
		for _, dz in { -2.6, 2.6 } do
			for _, x in { -2.35, 2.35 } do
				cyl(m, 0.5, 2.8, cf * at(x, 1.4, z + dz) * CFrame.Angles(0, 0, pi / 2), rgb(46, 44, 42), M.Metal)
			end
		end
		deco(m, V(6.6, 1.2, 8), cf * at(0, 2, z), rgb(52, 50, 48), M.Metal)
	end
	if tank then
		local body = cyl(m, L - 4, 9, cf * at(0, 8.4, 0) * CFrame.Angles(pi / 2, 0, 0), color, M.Metal)
		picture(body, "WallGrime", Enum.NormalId.Top, 20, 9, 0.35)
		cyl(m, 2.4, 3, cf * at(0, 13.4, 0), color, M.Metal)
	else
		local body = solid(m, V(9.4, 11, L), cf * at(0, 9.1, 0), color, M.CorrodedMetal)
		for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
			picture(body, "WallGrime", face, L, 11, 0.3)
		end
		for _, x in { -4.75, 4.75 } do
			deco(m, V(0.3, 9.6, 8), cf * at(x, 8.8, 2), color:Lerp(DARK, 0.3), M.Metal) -- the sliding door
			for z = -L / 2 + 1, L / 2 - 1, 2.4 do
				deco(m, V(0.25, 10.6, 0.3), cf * at(x * 1.02, 9.1, z), color:Lerp(DARK, 0.15), M.Metal)
			end
			T.scrawl(m, cf * at(x * 1.04, 3.8, 0) * turn(x > 0 and -pi / 2 or pi / 2), L - 6, 1)
		end
	end
	return m
end

function Belt.rails()
	local r = Random.new(4404)
	return stage("B_Rails", function(f)
		local a = Belt.AREA
		local zFrom, zTo = a[3] + 2, D1.Z - D1.Half - 4
		-- on the blocks the tracks sit on a gravel bed; across the streets the rails are set flush in the asphalt
		local pieces = {} -- { from, to, on a block }
		local last = zFrom
		for j = 1, 3 do
			local _, _, z0, z1 = blockOf(2, j)
			table.insert(pieces, { last, z0, false })
			table.insert(pieces, { z0, z1, true })
			last = z1
		end
		table.insert(pieces, { last, zTo, false })
		for _, x in Belt.TRACKS do
			for _, p in pieces do
				local mid, len = (p[1] + p[2]) / 2, p[2] - p[1]
				if len > 0.5 then
					local base = p[3] and CURB or 0
					if p[3] then
						solid(f, V(9, 0.5, len), at(x, base + 0.25, mid), rgb(104, 100, 94), M.Slate).Name = "Ballast" -- gravel bed
						for z = p[1] + 1.5, p[2] - 1, 3.2 do
							deco(f, V(8.2, 0.3, 0.9), at(x, base + 0.62, z), rgb(70, 54, 40), M.Wood)
						end
					end
					for _, dx in { -2.35, 2.35 } do
						local rail = deco(f, V(0.35, 0.45, len), at(x + dx, p[3] and base + 0.95 or 0.06, mid), rgb(84, 74, 66), M.Metal)
						rail.Name = "Rail"
					end
				end
			end
		end
		-- cars standing on the tracks
		local colors = { rgb(126, 60, 40), rgb(70, 82, 96), rgb(140, 112, 60), rgb(96, 46, 40), rgb(60, 70, 58) }
		for k, x in Belt.TRACKS do
			local z = zFrom + 30 + (k % 2) * 25
			while z < zTo - 30 do
				-- leave the streets clear: no car parked across a crossing
				local onStreet = false
				for _, sz in Belt.Z do
					if math.abs(z - sz) < HALF + 22 then
						onStreet = true
					end
				end
				if not onStreet and r:NextNumber() < 0.7 then
					boxcar(f, at(x, CURB + 1.2, z), colors[r:NextInteger(1, #colors)], r:NextNumber() < 0.3)
				end
				z += 43
			end
		end
		-- crossings: the crossbucks and lights where the tracks cross a street
		for _, sz in Belt.Z do
			if sz < D1.Z then
				for _, s in { -1, 1 } do
					local x = s < 0 and Belt.TRACKS[1] - 7 or Belt.TRACKS[#Belt.TRACKS] + 7
					local c = at(x, CURB, sz + s * (HALF + 2)) * (s < 0 and turn(0) or SOUTH)
					local m = model(f, "Crossing")
					cyl(m, 12, 0.5, c * at(0, 6, 0), WHITE, M.Metal)
					for _, a2 in { 0.6, -0.6 } do
						local b = deco(m, V(6, 0.9, 0.15), c * at(0, 10.4, -0.3) * CFrame.Angles(0, 0, a2), WHITE, M.SmoothPlastic)
						b.Name = "Crossbuck"
					end
					words(deco(m, V(5, 0.8, 0.1), c * at(0, 10.4, -0.4), WHITE, M.SmoothPlastic), "RAILROAD", DARK, Enum.Font.Oswald)
					for _, dx in { -1, 1 } do
						local lamp = deco(m, V(1.2, 1.2, 0.4), c * at(dx * 1.1, 8, -0.4), rgb(110, 20, 18), M.SmoothPlastic)
						lamp.Name = "CrossingLamp"
					end
				end
			end
		end
		-- the yard office and a loading platform between the two pairs of tracks
		local x0, x1 = Belt.TRACKS[2] + 6, Belt.TRACKS[3] - 6
		local cx = (x0 + x1) / 2
		local _, _, z0, z1 = blockOf(2, 2)
		local dock = solid(f, V(x1 - x0, 3.4, z1 - z0 - 16), at(cx, CURB + 1.7, (z0 + z1) / 2), rgb(134, 128, 118), M.Concrete)
		dock.Name = "Platform"
		for k = 1, 6 do
			T.crate(f, at(cx + r:NextNumber(-8, 8), CURB + 3.4, r:NextNumber(z0 + 14, z1 - 14)) * turn(r:NextNumber(0, 3)), r:NextNumber(2.4, 3.6))
		end
		local _, _, oz0 = blockOf(2, 1)
		shed(f, at(cx, CURB, oz0 + 14), 26, 18, 11, rgb(170, 150, 112), {
			name = "YardOffice", fill = "office", holes = { { "Front", 6, 0, 3.6, 7.6, "door" }, { "Front", -5, 4.1, 4.4, 3, "window" } },
		})
		sign(f, at(cx, CURB + 9, oz0 + 13.5), 18, 2.2, "DIABLO TERMINAL RY.  YARD OFFICE", rgb(46, 52, 60), rgb(228, 208, 140))
	end)
end

-- The junkyard: a fenced lot of dead cars stacked up, an office trailer, tires ------------------
function Belt.junk()
	local r = Random.new(777)
	return stage("B_Junk", function(f)
		local x0, x1, z0, z1 = blockOf(1, 2)
		local cx = (x0 + x1) / 2
		-- corrugated sheets nailed over the chain link, a gate on Seawall Rd
		local function wall(a, b)
			local len = (b - a).Magnitude
			local c = CFrame.lookAt((a + b) / 2, b)
			for d = -len / 2 + 2, len / 2 - 2, 4 do
				local sheet = solid(f, V(0.25, 9, 4.2), c * at(0, 4.5 + r:NextNumber(-0.2, 0.2), d) * CFrame.Angles(0, 0, r:NextNumber(-0.03, 0.03)), ({ rgb(120, 112, 100), RUST, rgb(96, 104, 100) })[r:NextInteger(1, 3)], M.CorrodedMetal)
				sheet.Name = "Sheet"
			end
		end
		local y = CURB
		wall(V(x0 + 3, y, z0 + 3), V(x1 - 3, y, z0 + 3))
		wall(V(x1 - 3, y, z0 + 3), V(x1 - 3, y, z1 - 3))
		wall(V(x1 - 3, y, z1 - 3), V(x0 + 3, y, z1 - 3))
		wall(V(x0 + 3, y, z1 - 3), V(x0 + 3, y, (z0 + z1) / 2 + 10))
		wall(V(x0 + 3, y, (z0 + z1) / 2 - 10), V(x0 + 3, y, z0 + 3))
		sign(f, at(x0 + 2.4, CURB + 11, (z0 + z1) / 2) * WEST, 22, 3, "SEAWALL AUTO PARTS & SALVAGE", rgb(150, 40, 34), rgb(244, 228, 180))
		local lot = solid(f, V(x1 - x0 - 6, 0.1, z1 - z0 - 6), at(cx, CURB + 0.05, (z0 + z1) / 2), DIRT, M.Ground)
		picture(lot, "GroundGrime", Enum.NormalId.Top, 30, 30, 0.2)
		-- rows of wrecks, some stacked two high
		local bodies = { "Wreck", "Beater1Dent", "Pickup1Dent", "MotorSedanDent", "MotorVanDent" }
		for row = 0, 2 do
			for k = 0, 5 do
				local c = at(x0 + 20 + k * 11, CURB + 0.1, z0 + 16 + row * 26) * turn(r:NextNumber(-0.15, 0.15) + (r:NextNumber() < 0.5 and pi or 0))
				local name = bodies[r:NextInteger(1, #bodies)]
				local ok, low = pcall(prop, f, name, c, nil, true)
				if ok and low and row ~= 1 and r:NextNumber() < 0.45 then
					local top = prop(f, bodies[r:NextInteger(1, #bodies)], c * at(0, low.Size.Y - 0.2, 0) * turn(r:NextNumber(-0.3, 0.3)), nil, true)
					top.Name = "Stacked"
				end
			end
		end
		for k = 1, 6 do
			tires(f, at(x1 - 8 - (k % 3) * 3.2, CURB, z1 - 10 - math.floor(k / 3) * 3.2), r:NextInteger(2, 6))
		end
		-- the office: a trailer up on blocks with steps
		local t = at(x1 - 10, CURB, z0 + 22) * WEST
		local trailer = solid(f, V(26, 8, 9), t * at(0, 5, 0), rgb(196, 188, 170), M.Metal)
		picture(trailer, "WallGrime", Enum.NormalId.Back, 26, 8, 0.4)
		for _, x in { -10, 0, 10 } do
			solid(f, V(1.6, 1, 1.6), t * at(x, 0.5, 0), rgb(120, 116, 110), M.Concrete)
		end
		prop(f, "EngineHoist", at(cx, CURB, z1 - 18) * turn(1.2))
		prop(f, "ToolChest", at(cx + 6, CURB, z1 - 16) * turn(-0.4))
	end)
end

-- The scrap yard, the truck yard and the lot under P4 -------------------------------------------
function Belt.yards()
	local r = Random.new(3030)
	return stage("B_Yards", function(f)
		-- Pacific Scrap: mountains of it behind a fence, a magnet crane
		do
			local x0, x1, z0, z1 = blockOf(1, 4)
			local lot = solid(f, V(x1 - x0 - 4, 0.1, z1 - z0 - 4), at((x0 + x1) / 2, CURB + 0.05, (z0 + z1) / 2), rgb(90, 82, 74), M.Ground)
			picture(lot, "GroundGrime", Enum.NormalId.Top, 30, 30, 0.1)
			for k = 1, 4 do
				scrap(f, at(x0 + 14 + (k - 1) * 15, CURB, z0 + 26 + (k % 2) * 18), 22, r)
			end
			fence(f, V(x0 + 2, CURB, z1 - 2), V(x1 - 2, CURB, z1 - 2))
			fence(f, V(x0 + 2, CURB, z0 + 2), V(x0 + 2, CURB, z1 - 2))
			fence(f, V(x1 - 2, CURB, z0 + 2), V(x1 - 2, CURB, z1 - 2))
			-- the crane: a tracked base, a boom, a cable and the magnet
			local c = at(x1 - 18, CURB, (z0 + z1) / 2) * turn(0.8)
			local m = model(f, "MagnetCrane")
			solid(m, V(9, 3, 11), c * at(0, 1.5, 0), rgb(58, 56, 52), M.Metal)
			solid(m, V(8, 6, 8), c * at(0, 6, 0), rgb(214, 160, 40), M.Metal)
			solid(m, V(1.6, 1.6, 34), c * at(0, 18, -14) * CFrame.Angles(0.55, 0, 0), rgb(214, 160, 40), M.Metal)
			deco(m, V(0.2, 18, 0.2), c * at(0, 16, -28.5), DARK, M.Metal)
			cyl(m, 1, 6, c * at(0, 6.5, -28.5), rgb(60, 58, 56), M.Metal)
			sign(f, at((x0 + x1) / 2, CURB + 9, z0 + 1.5), 22, 3, "PACIFIC SCRAP METAL", rgb(30, 70, 110), WHITE)
		end
		-- the truck yard on Cinder St: cabs and trailers in a row, the dispatcher's shack
		do
			local x0, x1, z0, z1 = blockOf(2, 6)
			for k = 0, 4 do
				local c = at(x0 + 12 + k * 15, CURB, (z0 + z1) / 2 + 6)
				if k ~= 2 then
					T.container(f, c * at(0, 4.3, 4), ({ rgb(148, 62, 44), rgb(46, 92, 122), rgb(186, 146, 50), rgb(200, 200, 196) })[r:NextInteger(1, 4)])
					deco(f, V(7, 1, 20), c * at(0, 3.6, 4), rgb(40, 40, 42), M.Metal) -- the chassis under it
					for _, x in { -2.6, 2.6 } do
						cyl(f, 1.2, 3.4, c * at(x, 1.7, 11) * CFrame.Angles(0, 0, pi / 2), rgb(30, 29, 28), M.SmoothPlastic)
					end
				end
				if k % 2 == 0 then
					prop(f, "SemiCab", c * at(0, 0, -16) * turn(pi), nil, true)
				end
			end
			T.truck(f, at(x1 - 10, CURB, z0 + 14) * turn(pi / 2), rgb(40, 90, 140), "CANAL FREIGHT")
			shed(f, at(x0 + 12, CURB, z1 - 22), 18, 14, 10, rgb(186, 170, 130), {
				name = "Dispatch", fill = "office", holes = { { "Front", 4, 0, 3.6, 7.6, "door" }, { "Front", -4, 4.1, 4.4, 3, "window" } },
			})
		end
		-- under P4: dirt, a fence, dead cars nobody came back for
		do
			local x0, x1 = blockOf(2, 6)
			local _, _, z0 = blockOf(2, 7)
			local z1 = Belt.AREA[4]
			local lot = solid(f, V(x1 - x0, 0.2, z1 - z0), at((x0 + x1) / 2, 0.1, (z0 + z1) / 2), DIRT, M.Ground)
			picture(lot, "GroundGrime", Enum.NormalId.Top, 30, 30, 0.2)
			litter(f, V(x1 - x0, 0.02, z1 - z0), at((x0 + x1) / 2, 0.22, (z0 + z1) / 2))
			local roads = OverlapParams.new()
			roads.FilterType = Enum.RaycastFilterType.Include
			roads.FilterDescendantsInstances = { workspace.City:FindFirstChild("World_Roads") }
			local placed = 0
			for _ = 1, 30 do -- dead cars, only where P4 isn't
				local c = at(r:NextNumber(x0 + 8, x1 - 8), 0.2, r:NextNumber(z0 + 8, z1 - 8)) * turn(r:NextNumber(0, 6))
				if placed < 3 and #workspace:GetPartBoundsInBox(c * at(0, 2, 0), V(16, 6, 16), roads) == 0 then
					prop(f, placed == 2 and "Junk" or "Wreck", c, nil, true)
					placed += 1
				end
			end
		end
	end)
end

-- Packing it in: small shops in the space the big lots left (owner: dense like real LA) ----------
-- x = the middle of the front, z = the front wall, W wide, D deep, H high, which way the front looks,
-- the words, the board's color, the letters' color, what's inside, the gates (x along the front, width, locked?)
Belt.SHOPS = {
	-- behind the Boxcar St warehouse, on Smelter St
	{ -1284, -1305, 40, 17, 14, "north", "MARQUEZ WELDING", rgb(36, 40, 46), rgb(236, 190, 70), "shed", { { -8, 12 }, { 12, 12, true } } },
	{ -1236, -1305, 36, 17, 13, "north", "ESTRELLA PALLETS", rgb(120, 46, 36), WHITE, "shed", { { -6, 12, true } } },
	-- the Tallow St yard's back, against D1
	{ -1282, -953, 44, 15, 14, "north", "DIABLO RADIATOR", rgb(30, 64, 104), WHITE, "shed", { { -10, 12 } } },
	{ -1236, -953, 40, 15, 13, "north", "SOTO TRUCK REPAIR", rgb(150, 120, 40), rgb(30, 30, 30), "shed", { { 4, 14, true } } },
	-- along D1 behind Rivet St Storage
	{ -1130, -863, 36, 14, 13, "north", "REEFER & TRAILER", rgb(60, 90, 70), WHITE, "shed", { { -4, 12, true } } },
	{ -1090, -863, 32, 14, 12, "north", "KWAN PLATING", rgb(110, 30, 30), rgb(240, 220, 180), "shed", { { -4, 10 } } },
	-- Cinder St, the north side
	{ -1290, -653, 30, 12, 12, "south", "ANGEL'S UPHOLSTERY", rgb(70, 40, 90), WHITE, "shed", { { -3, 10 } } },
	{ -1248, -653, 34, 12, 12, "south", "BAJA TIRE & WHEEL", rgb(200, 170, 40), rgb(30, 30, 30), "shed", { { 2, 14 } } },
	{ -1128, -653, 40, 30, 16, "south", "HERNANDEZ BODY & PAINT", rgb(40, 44, 50), rgb(230, 80, 60), "freight", { { -8, 14 }, { 10, 14, true } } },
	{ -1088, -653, 28, 30, 14, "south", "R & G MACHINE", rgb(90, 92, 96), WHITE, "office", { { -4, 10, true } } },
	-- Gantry St, the north side
	{ -1282, -518, 40, 14, 13, "south", "SEAWALL PALLET CO", rgb(110, 84, 50), WHITE, "shed", { { -6, 12 } } },
	{ -1238, -518, 30, 14, 13, "south", "ORTEGA ROOFING", rgb(40, 70, 110), WHITE, "shed", { { -2, 10, true } } },
	{ -1106, -518, 46, 14, 14, "south", "COAST REFRIGERATION", rgb(200, 200, 196), rgb(30, 60, 120), "shed", { { -8, 12 }, { 12, 12, true } } },
}
-- containers standing in the corners nobody uses: the middle of the first (x, z), how many side by side
-- (east) and end to end (south), stacked how high, turned across?
Belt.STACKS = {
	{ -1301, -1271, 1, 2, 2 }, -- the Boxcar St yard's west side
	{ -1225, -965, 1, 1, 2, true }, -- the Tallow St yard's east corner
	{ -1078, -733, 1, 2, 2 }, -- by Canal Machine Works
}
local CONTAINERS = { rgb(150, 60, 40), rgb(40, 80, 120), rgb(170, 130, 40), rgb(60, 100, 70), rgb(120, 120, 116), rgb(130, 40, 40) }

function Belt.infill()
	local r = Random.new(4242)
	return stage("B_Infill", function(f)
		for _, s in Belt.SHOPS do
			local x, z, W, D, H, way, title, back, color, fill, gates = table.unpack(s)
			local front = at(x, CURB, z) * (way == "south" and SOUTH or CFrame.identity)
			local holes = {}
			for _, g in gates do
				table.insert(holes, { "Front", g[1], 0, g[2], math.min(g[2], H - 3), "gate", g[3] and "Locked." or nil })
			end
			local last = gates[#gates]
			local door = last[1] + last[2] / 2 + 4
			if door < W / 2 - 2.5 then
				table.insert(holes, { "Front", door, 0, 3.6, 7.6, "door" })
			end
			-- painted block mostly, some brick, now and then a steel one
			local roll = r:NextNumber()
			local mat = roll < 0.6 and M.Concrete or roll < 0.8 and M.Brick or M.CorrodedMetal
			local wall = mat == M.Brick and ({ rgb(128, 84, 66), rgb(112, 92, 80) })[r:NextInteger(1, 2)]
				or mat == M.CorrodedMetal and ({ rgb(112, 118, 120), rgb(126, 128, 124) })[r:NextInteger(1, 2)]
				or ({ rgb(196, 188, 170), rgb(170, 176, 168), rgb(206, 192, 160), rgb(160, 170, 180), rgb(190, 160, 140) })[r:NextInteger(1, 5)]
			local middle = shed(f, front, W, D, H, wall, { name = "BeltShop", fill = fill, holes = holes, mat = mat })
			sign(f, front * at(0, H - 2.2, -0.5), math.min(W - 4, #title * 1.6 + 4), 2.6, title, back, color)
			for k = 3, 4 do -- tags on the blank side walls
				if r:NextNumber() < 0.6 then
					local c, len = T.side(middle, W, D, k)
					T.scrawl(f, c, len, r:NextInteger(1, 2))
				end
			end
			if r:NextNumber() < 0.6 then -- something left out front
				local spot = front * at(r:NextNumber(-W / 2 + 4, W / 2 - 4), 0, -3)
				if r:NextNumber() < 0.5 then
					T.crate(f, spot * turn(r:NextNumber(-0.4, 0.4)), 3)
				else
					prop(f, "Drum", spot)
				end
			end
		end
		for _, s in Belt.STACKS do
			for i = 0, s[3] - 1 do
				for k = 0, s[4] - 1 do
					for level = 0, s[5] - 1 do
						if level == 0 or r:NextNumber() < 0.7 then
							local c = at(s[1] + i * 8.2, CURB + level * 8.5, s[2] + k * 21) * turn((s[6] and pi / 2 or 0) + r:NextNumber(-0.03, 0.03))
							T.container(f, c, CONTAINERS[r:NextInteger(1, #CONTAINERS)])
						end
					end
				end
			end
		end
	end)
end

function Belt.all()
	local out = {}
	for _, step in { Belt.ground, Belt.gaps, Belt.warehouses, Belt.sheds, Belt.rails, Belt.junk, Belt.yards, Belt.infill } do
		local ok, r = pcall(step)
		table.insert(out, tostring(r))
		if not ok then
			break
		end
		task.wait()
	end
	return table.concat(out, "\n")
end

return Belt
