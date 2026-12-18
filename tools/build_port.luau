--[[
	PortBuilder: Port Diablo (docs/MAP.md, step 6; the owner moved it up on Dec 17: "a detailed port").
	A container terminal on the strip between the ocean and Port Fwy (P4): x -1380 to -1114,
	z -372 to 420. Only runs in Studio, after CityBuilder and WorldBuilder (W.ground, W.roads):
	  require(ServerStorage.PortBuilder).all()
	Stages: P_Water (terrain only: the deep berth and the open sea past the map edge), P_Ground,
	P_Yard, P_Cranes, P_Ships, P_South. Rerunning W.ground undoes P_Water: run P.water() after it.
	Same rules as CityBuilder: every "cf" is on the ground, fronts face -Z.
]]

local CollectionService = game:GetService("CollectionService")

local B = require(script.Parent.CityBuilder)
local T = B.tools
local solid, deco, cyl, ghost, tag, words, at, turn, picture, model, stage = T.solid, T.deco, T.cyl, T.ghost, T.tag, T.words, T.at, T.turn, T.picture, T.model, T.stage
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local STEEL, DARK, WHITE, YELLOW = rgb(98, 102, 106), rgb(38, 38, 42), rgb(232, 230, 224), rgb(206, 166, 52)
local rng = Random.new(4410)

local P = {}
P.QUAY = -1352 -- the face of the quay wall: deep water west of it
P.EAST = -1124 -- the terminal fence, just off Port Fwy (its west edge is x -1114)
P.NORTH, P.SOUTH = -372, 420
P.TOP = 0.5 -- the top of the pavement
P.LANE = -1327 -- the trucks waiting under the ship cranes
P.RAILS = { -1346, -1314 } -- the ship cranes run on these
P.GATE = { 150, 240 } -- z from / to: the truck gate, off Port Fwy
P.YARD = { -1286, -1130, -358, 125 } -- x from / to, z from / to: the stacks
P.BERTH = { -330, -10 } -- z from / to: the container ship
P.PICS = { Side = "129248126495321", Doors = "95982957552461" } -- tools/art/port.js, grey so each box takes a tint

-- Faded box colours: rust red, navy, mustard, green, grey, orange, maroon, white, charcoal, teal.
local BOXES = {
	rgb(140, 52, 40), rgb(40, 78, 112), rgb(176, 128, 46), rgb(62, 98, 70), rgb(150, 150, 146),
	rgb(196, 98, 40), rgb(110, 40, 52), rgb(206, 200, 186), rgb(60, 64, 70), rgb(30, 96, 104), rgb(140, 52, 40), rgb(40, 78, 112),
}
local LONG, SHORT, HIGH, WIDE = 39.6, 19.8, 8.5, 7.7 -- a 40 foot and a 20 foot box (the city's scale)
local CRANE, BOOM = rgb(168, 64, 46), rgb(214, 208, 196)

-- Pieces ---------------------------------------------------------------------------------
local function paint(f, size, cf, color, see) -- worn paint on the ground
	local p = deco(f, size, cf, color, M.Concrete)
	p.Transparency = see or rng:NextNumber(0.25, 0.5)
	return p
end

local function skin(p, id, face, u, v, offset)
	local t = Instance.new("Texture")
	t.Texture = "rbxassetid://" .. id
	t.Face = face
	t.StudsPerTileU, t.StudsPerTileV = u, v
	t.OffsetStudsU = offset or 0
	t.Color3 = p.Color
	t.Parent = p
end

-- Corrugated sheet walls (the container picture, stretched to the wall's height) on all four sides.
local function ribbed(p)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		skin(p, P.PICS.Side, face, LONG, p.Size.Y, rng:NextNumber(0, LONG))
	end
end

-- One shipping container: a single part, its sides and doors painted on. cf = middle of its floor, long way along Z.
local function box(f, cf, long, color)
	local p = solid(f, V(WIDE, HIGH, long), cf * at(0, HIGH / 2, 0), color or BOXES[rng:NextInteger(1, #BOXES)], M.Metal)
	p.Name = "Container"
	local offset = long < 30 and rng:NextInteger(0, 1) * SHORT or rng:NextNumber(-0.4, 0.4)
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		skin(p, P.PICS.Side, face, LONG, HIGH, offset)
	end
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		skin(p, P.PICS.Doors, face, WIDE, HIGH)
	end
	return p
end

local function stack(f, cf, n, long)
	for k = 0, n - 1 do
		box(f, cf * at(rng:NextNumber(-0.12, 0.12), k * (HIGH + 0.02), rng:NextNumber(-0.3, 0.3)) * turn(rng:NextNumber(-0.006, 0.006)), long or LONG)
	end
end

-- A chassis: the bare trailer a box rides on. cf = on the ground, the front (where the truck hooks on) at -Z.
local function chassis(f, cf, loaded)
	local m = model(f, "Chassis")
	for _, x in { -1.6, 1.6 } do
		solid(m, V(0.7, 1.1, 40), cf * at(x, 3.9, 0), rgb(46, 46, 48), M.Metal)
	end
	for z = -18, 18, 6 do
		deco(m, V(7.6, 0.6, 0.6), cf * at(0, 4.1, z), rgb(52, 50, 48), M.Metal)
	end
	for _, z in { 12.4, 16.8 } do -- two axles at the back, two tyres a side on each
		deco(m, V(8.2, 0.5, 0.5), cf * at(0, 1.7, z), DARK, M.Metal)
		for _, x in { -3.3, -2.1, 2.1, 3.3 } do
			cyl(m, 1.1, 3.4, cf * at(x, 1.7, z) * CFrame.Angles(0, 0, pi / 2), rgb(30, 30, 32), M.Rubber)
		end
	end
	for _, x in { -2.4, 2.4 } do -- the legs it stands on without a truck
		deco(m, V(0.5, 3.4, 0.5), cf * at(x, 1.9, -11), STEEL, M.Metal)
		deco(m, V(1.2, 0.3, 1.2), cf * at(x, 0.15, -11), STEEL, M.Metal)
	end
	if loaded then
		box(m, cf * at(0, 4.45, 0), LONG)
	end
	return m
end

local function semi(f, cf, loaded) -- a tractor on the front of a chassis. cf = on the ground, the truck's nose toward -Z
	local m = model(f, "Semi")
	local p = game.ServerStorage.CityAssets.SemiCab:Clone()
	p.CFrame = cf * at(0, p.Size.Y / 2, 0)
	p.CanCollide, p.CanQuery, p.CanTouch = true, true, false
	p.Parent = m
	chassis(m, cf * at(0, 0, 22.5), loaded)
	return m
end

-- A tall light over the yard: a ring of floodlights 44 studs up.
local function mast(f, cf)
	local m = model(f, "LightMast")
	cyl(m, 2, 3.2, cf * at(0, 1, 0), rgb(130, 128, 122), M.Concrete)
	cyl(m, 44, 1.3, cf * at(0, 22, 0), rgb(120, 122, 124), M.Metal)
	deco(m, V(7, 0.5, 7), cf * at(0, 44, 0), STEEL, M.Metal)
	for k = 0, 5 do
		local a = k * pi / 3
		local lamp = deco(m, V(2.2, 1, 1.4), cf * turn(a) * at(0, 43.6, -3.4) * CFrame.Angles(-0.35, 0, 0), rgb(220, 216, 200), M.SmoothPlastic)
		lamp.Name = "Lamp"
		if k % 2 == 0 then
			if k == 0 then
				local light = Instance.new("SpotLight")
				light.Face, light.Angle, light.Range, light.Brightness = Enum.NormalId.Bottom, 140, 50, 3
				light.Color, light.Enabled = rgb(255, 158, 70), false
				light.Parent = lamp
			end
			tag(lamp, "StreetLamp")
		end
	end
	for y = 6, 40, 4 do -- the climbing rungs
		deco(m, V(0.9, 0.12, 0.12), cf * at(0, y, -0.75), STEEL, M.Metal)
	end
end

local function cone(f, cf)
	local p = deco(f, V(0.9, 1.4, 0.9), cf * at(0, 0.7, 0), rgb(214, 96, 36), M.SmoothPlastic)
	deco(f, V(1.3, 0.12, 1.3), cf * at(0, 0.06, 0), rgb(40, 40, 40), M.Rubber)
	return p
end

local function sign(f, size, cf, text, color, ink) -- a sheet metal sign on two posts, words on -Z
	local y = size.Y / 2 + 6
	for _, x in { -size.X / 2 + 0.8, size.X / 2 - 0.8 } do
		solid(f, V(0.4, y + size.Y / 2, 0.4), cf * at(x, (y + size.Y / 2) / 2, 0.3), STEEL, M.Metal)
	end
	local p = solid(f, size, cf * at(0, y, 0), color or WHITE, M.Metal)
	words(p, text, ink or rgb(30, 30, 30), Enum.Font.Oswald)
	return p
end

-- The sea --------------------------------------------------------------------------------
function P.water()
	local t = workspace.Terrain
	local function fill(x0, x1, z0, z1, y0, y1, mat)
		t:FillBlock(CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), V(x1 - x0, y1 - y0, z1 - z0), mat)
	end
	-- the berth along the quay, dug deep, right in under the wall (cleared first: water doesn't replace sand)
	fill(-1700, P.QUAY + 4, P.NORTH - 40, P.SOUTH + 50, -30, 40, M.Air)
	fill(-1700, P.QUAY + 4, P.NORTH - 40, P.SOUTH + 50, -40, -30, M.Sand)
	fill(-1700, P.QUAY + 4, P.NORTH - 40, P.SOUTH + 50, -30, -3.5, M.Water)
	-- the open sea past the edge of the map, so the horizon is water and not nothing
	fill(-2900, -1460, -1700, 1100, -40, -30, M.Sand)
	fill(-2900, -1460, -1700, 1100, -30, -3.5, M.Water)
	return "P_Water: terrain"
end

-- The ground: concrete apron by the water, asphalt behind, the quay wall ------------------
function P.ground()
	return stage("P_Ground", function(f)
		local x0, x1, z0, z1 = P.QUAY, P.EAST + 10, P.NORTH, P.SOUTH
		-- the apron (concrete) and the yard (asphalt)
		local apron = solid(f, V(-1290 - x0, 2, z1 - z0), at((x0 - 1290) / 2, P.TOP - 1, (z0 + z1) / 2), rgb(150, 146, 136), M.Concrete)
		picture(apron, "GroundGrime", Enum.NormalId.Top, 44, 44, 0.05)
		local yard = solid(f, V(x1 + 1290, 2, z1 - z0), at((x1 - 1290) / 2, P.TOP - 1, (z0 + z1) / 2), rgb(76, 76, 78), M.Asphalt)
		picture(yard, "GroundGrime", Enum.NormalId.Top, 36, 36, 0.05)
		-- the way in from Port Fwy, through the gate
		local road = paint(f, V(10, 0.04, P.GATE[2] - P.GATE[1]), at(-1119, P.TOP + 0.02, (P.GATE[1] + P.GATE[2]) / 2), rgb(40, 40, 42), 0.3) -- darker where the trucks turn in
		road.Material = M.Asphalt
		-- out to Port Fwy, which bends away east here (it runs under its deck, which is higher)
		local spur = solid(f, V(80, 2, P.GATE[2] - P.GATE[1] + 30), at(-1074, P.TOP - 1.05, (P.GATE[1] + P.GATE[2]) / 2), rgb(70, 70, 72), M.Asphalt)
		picture(spur, "GroundGrime", Enum.NormalId.Top, 30, 30, 0.1)
		for x = -1110, -1040, 10 do
			paint(f, V(5, 0.04, 0.4), at(x, P.TOP - 0.03, (P.GATE[1] + P.GATE[2]) / 2), WHITE, 0.4)
		end
		-- the quay wall: a cap of pale concrete, the face down into the water, black rubber fenders
		solid(f, V(4, 34, z1 - z0), at(x0 + 2, P.TOP - 17, (z0 + z1) / 2), rgb(96, 94, 88), M.Concrete)
		solid(f, V(2.4, 1.2, z1 - z0), at(x0 + 1.2, P.TOP + 0.2, (z0 + z1) / 2), rgb(176, 172, 162), M.Concrete)
		deco(f, V(0.3, 5, z1 - z0), at(x0 - 0.1, -4.5, (z0 + z1) / 2), rgb(52, 62, 50), M.Slate) -- weed and slime at the waterline
		for z = z0 + 10, z1 - 10, 22 do
			solid(f, V(2, 7, 4), at(x0 - 1, -2.6, z), rgb(26, 26, 28), M.Rubber)
		end
		for z = z0 + 14, z1 - 14, 28 do -- bollards to tie the ships to
			local c = at(x0 + 3.4, P.TOP, z)
			cyl(f, 2.6, 2.1, c * at(0, 1.3, 0), rgb(40, 40, 42), M.Metal)
			deco(f, V(2.8, 0.5, 2.8), c * at(0, 2.7, 0), rgb(40, 40, 42), M.Metal)
		end
		-- the crane rails, as far as the cranes go
		for _, x in P.RAILS do
			deco(f, V(1.2, 0.1, 520), at(x, P.TOP + 0.03, -120), rgb(70, 66, 62), M.Metal)
			deco(f, V(0.4, 0.14, 520), at(x, P.TOP + 0.06, -120), rgb(150, 146, 140), M.Metal)
		end
		-- painted lines: the safe walk along the edge, the truck lanes under the cranes, the yard lanes
		paint(f, V(0.6, 0.04, z1 - z0), at(x0 + 7, P.TOP + 0.02, (z0 + z1) / 2), YELLOW, 0.3)
		paint(f, V(0.4, 0.04, 500), at(-1330, P.TOP + 0.02, -120), WHITE, 0.4)
		paint(f, V(0.4, 0.04, 500), at(-1302, P.TOP + 0.02, -120), WHITE, 0.4)
		for z = -350, 120, 12 do -- dashes down the middle of the lane under the cranes
			paint(f, V(0.4, 0.04, 6), at(-1316, P.TOP + 0.02, z), WHITE, 0.4)
		end
		for _, x in { -1229, -1166 } do
			for z = -356, 124, 14 do
				paint(f, V(0.4, 0.04, 7), at(x, P.TOP + 0.02, z), YELLOW, 0.45)
			end
		end
		-- oil stains and patches
		for _ = 1, 70 do
			local s = rng:NextNumber(3, 10)
			local p = deco(f, V(s, 0.03, s * rng:NextNumber(0.6, 1.4)), at(rng:NextNumber(x0 + 8, -1130), P.TOP + 0.015, rng:NextNumber(z0, z1)) * turn(rng:NextNumber(0, 6)), rgb(28, 28, 30), M.SmoothPlastic)
			p.Transparency = rng:NextNumber(0.55, 0.8)
		end
		for _ = 1, 16 do
			local p = deco(f, V(rng:NextNumber(10, 30), 0.03, rng:NextNumber(8, 24)), at(rng:NextNumber(-1280, -1140), P.TOP + 0.016, rng:NextNumber(z0, z1)), rgb(56, 56, 58), M.Asphalt)
			p.Transparency = 0.2
		end
		-- the fence round the terminal: chain-link, three strands of barbed wire on top
		local function line(a, b)
			T.fence(f, a, b, 10, rgb(150, 154, 158))
			local len = (b - a).Magnitude
			local c = CFrame.lookAt((a + b) / 2, b)
			for k = 0, 2 do
				deco(f, V(0.08, 0.08, len), c * at(0.35 + k * 0.4, 10.4 + k * 0.4, 0), rgb(70, 70, 72), M.Metal)
			end
		end
		local y = P.TOP
		line(V(P.EAST, y, P.NORTH), V(P.EAST, y, P.GATE[1]))
		line(V(P.EAST, y, P.GATE[2]), V(P.EAST, y, P.SOUTH))
		line(V(P.QUAY + 8, y, P.NORTH), V(P.EAST, y, P.NORTH))
		line(V(P.QUAY + 8, y, P.SOUTH), V(P.EAST, y, P.SOUTH))
		-- the gate: a canopy over four lanes, a booth between each, arms, the signs
		local g0, g1 = P.GATE[1], P.GATE[2]
		local gx = -1148
		for _, z in { g0 + 4, g1 - 4, (g0 + g1) / 2 - 22, (g0 + g1) / 2 + 22 } do
			solid(f, V(1.4, 17, 1.4), at(gx - 10, y + 8.5, z), rgb(150, 150, 146), M.Metal)
			solid(f, V(1.4, 17, 1.4), at(gx + 10, y + 8.5, z), rgb(150, 150, 146), M.Metal)
		end
		local roof = solid(f, V(24, 1.6, g1 - g0), at(gx, y + 17.8, (g0 + g1) / 2), rgb(196, 192, 182), M.Metal)
		picture(roof, "WallGrime", Enum.NormalId.Right, 30, 1.6, 0.1)
		local face = deco(f, V(0.4, 3.4, g1 - g0 - 8), at(gx + 12.2, y + 18, (g0 + g1) / 2), rgb(28, 60, 96), M.Metal)
		words(face, "PORT DIABLO  ·  TERMINAL 4  ·  TRUCK GATE", WHITE, Enum.Font.GothamBold, Enum.NormalId.Right)
		local lanes = (g1 - g0) / 4
		for k = 0, 4 do
			local z = g0 + k * lanes
			if k > 0 and k < 4 then -- the booths
				local b = solid(f, V(8, 8, 4.4), at(gx, y + 4.6, z), rgb(186, 182, 170), M.Concrete)
				b.Name = "Booth"
				solid(f, V(9, 1, 5.4), at(gx, y + 0.5, z), rgb(170, 160, 60), M.Concrete) -- the island, yellow nose
				for _, s in { -1, 1 } do
					local w = deco(f, V(5, 3, 0.1), at(gx, y + 5.8, z + s * 2.25), rgb(50, 62, 70), M.Glass)
					w.Transparency = 0.3
				end
				cyl(f, 3.2, 0.7, at(gx - 4.5, y + 1.6, z), YELLOW, M.Metal) -- a post to keep trucks off the booth
			end
			if k < 4 then -- an arm across each lane, red and white
				local arm = deco(f, V(0.5, 0.5, lanes - 3), at(gx - 5, y + 3.6, z + lanes / 2), WHITE, M.SmoothPlastic)
				for s = -1, 1, 2 do
					deco(f, V(0.55, 0.55, (lanes - 3) / 4), arm.CFrame * at(0, 0, s * (lanes - 3) / 4), rgb(190, 40, 36), M.SmoothPlastic)
				end
				for _, d in { -6, 0, 6 } do -- tyre-shredder stripes painted on the ground
					paint(f, V(1, 0.04, lanes - 2), at(gx + 14 + d, y + 0.02, z + lanes / 2), WHITE, 0.4)
				end
			end
		end
		sign(f, V(14, 6, 0.3), at(-1118, y, g0 - 6) * turn(-pi / 2), "TRUCKS ONLY\nSHOW YOUR BADGE AT THE BOOTH", rgb(220, 214, 196))
		sign(f, V(14, 4, 0.3), at(-1118, y, g1 + 6) * turn(-pi / 2), "NO PEDESTRIANS\nBEYOND THIS POINT", rgb(220, 214, 196), rgb(150, 30, 26))
		-- where the street side meets the fence: weeds, trash blown up against it
		for _ = 1, 30 do
			local z = rng:NextNumber(P.NORTH, P.SOUTH)
			if z < g0 - 4 or z > g1 + 4 then
				T.prop(f, rng:NextNumber() < 0.6 and "Bush" or "TrashPile", at(P.EAST + 2, y, z) * turn(rng:NextNumber(0, 6)), rng:NextNumber(0.25, 0.5))
			end
		end
	end)
end

-- The stacks ----------------------------------------------------------------------------
function P.yard()
	return stage("P_Yard", function(f)
		local y = P.TOP
		-- blocks of boxes, six wide, laid along Z. Lanes between them for the trucks and the yard cranes.
		local blocks = { { -1284, 6 }, { -1222, 6 }, { -1159, 3 } } -- x of the first row, rows
		local runs = { { -358, 5 }, { -137, 5 }, { 84, 1 } } -- z of the first bay, bays
		for bi, b in blocks do
			for _, r in runs do
				for bay = 0, r[2] - 1 do
					for row = 0, b[2] - 1 do
						local x, z = b[1] + row * 8.1 + WIDE / 2, r[1] + bay * 41 + LONG / 2
						local roll = rng:NextNumber()
						local n = roll < 0.08 and 0 or roll < 0.2 and 1 or roll < 0.45 and 2 or roll < 0.8 and 3 or 4
						if bi == 1 and r[1] == -137 and bay < 2 then -- the crane is working here: lower
							n = math.min(n, 2)
						end
						if rng:NextNumber() < 0.15 then -- two short boxes in one slot
							stack(f, at(x, y, z - SHORT / 2), n, SHORT)
							stack(f, at(x, y, z + SHORT / 2), math.max(0, n - rng:NextInteger(0, 1)), SHORT)
						else
							stack(f, at(x, y, z), n)
						end
					end
				end
				-- the painted slots on the ground at each end of the block
				paint(f, V(b[2] * 8.1, 0.04, 0.4), at(b[1] + b[2] * 4.05, y + 0.02, r[1] - 0.6), WHITE, 0.45)
				paint(f, V(b[2] * 8.1, 0.04, 0.4), at(b[1] + b[2] * 4.05, y + 0.02, r[1] + r[2] * 41 - 0.4), WHITE, 0.45)
			end
		end
		-- the yard cranes: on tyres, straddling a block
		local function rtg(cf) -- cf = middle of the block on the ground, legs either side along X
			local m = model(f, "YardCrane")
			local yellow = rgb(196, 160, 54)
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					solid(m, V(1.6, 40, 1.6), cf * at(sx * 27, 20.5, sz * 10), yellow, M.Metal)
					for _, dz in { -1.3, 1.3 } do
						cyl(m, 1.6, 3.2, cf * at(sx * 27, 1.6, sz * 10 + dz) * CFrame.Angles(0, 0, pi / 2), rgb(30, 30, 32), M.Rubber)
					end
				end
				solid(m, V(2, 2.2, 24), cf * at(sx * 27, 3.6, 0), yellow, M.Metal) -- the sill beam
				solid(m, V(2, 2.6, 24), cf * at(sx * 27, 40, 0), yellow, M.Metal)
				deco(m, V(0.4, 0.4, 25), cf * at(sx * 27, 20, 0) * CFrame.Angles(math.atan2(36, 20), 0, 0), yellow, M.Metal) -- a brace
			end
			for _, sz in { -1, 1 } do
				solid(m, V(58, 3, 2), cf * at(0, 42.6, sz * 8), yellow, M.Metal)
			end
			solid(m, V(7, 3, 18), cf * at(rng:NextNumber(-14, 14), 45, 0), rgb(200, 196, 186), M.Metal) -- the trolley
			local cab = solid(m, V(4, 4, 4), cf * at(18, 37, -9), rgb(200, 196, 186), M.Metal)
			deco(m, V(4.1, 2, 3.4), cab.CFrame * at(0, 0.5, -0.4), rgb(52, 64, 72), M.Glass).Transparency = 0.3
			solid(m, V(10, 5, 8), cf * at(-26, 46, 0), rgb(200, 196, 186), M.Metal) -- the engine house on top
			local beacon = deco(m, V(0.8, 0.8, 0.8), cf * at(-26, 49, 0), rgb(255, 140, 20), M.Neon)
			beacon.Name = "Beacon"
		end
		rtg(at(-1284 + 24.3, y, -137 + 41))
		rtg(at(-1222 + 24.3, y, -358 + 123))
		-- trucks waiting in the lanes, and bare chassis parked at the ends of the blocks
		for _, t in { { -1229, -300, true }, { -1229, -40, false }, { -1166, -200, true }, { -1166, 60, true }, { -1229, 100, false } } do
			semi(f, at(t[1], y, t[2]), t[3])
		end
		for k = 0, 5 do
			chassis(f, at(-1290 + k * 9, y, 140) * turn(pi), rng:NextNumber() < 0.4)
		end
		-- the lights over the yard
		for _, p in { { -1229, -330 }, { -1229, -190 }, { -1229, -50 }, { -1229, 90 }, { -1166, -260 }, { -1166, -20 }, { -1300, -230 }, { -1300, 30 } } do
			mast(f, at(p[1], y, p[2]))
		end
	end)
end

-- The ship cranes on the quay ----------------------------------------------------------------
-- cf = between the rails, on the ground; the boom reaches over the water (-X). up = parked, boom raised.
local function shipCrane(f, cf, up, reach)
	local m = model(f, "ShipCrane")
	local gauge, half, top = 32, 13, 66
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			solid(m, V(2.6, top, 2.6), cf * at(sx * gauge / 2, top / 2, sz * half), CRANE, M.Metal)
		end
		solid(m, V(3.6, 3, half * 2 + 6), cf * at(sx * gauge / 2, 2.2, 0), CRANE, M.Metal) -- the bogies
		for z = -half - 1, half + 1, 3.4 do
			cyl(m, 1.4, 2, cf * at(sx * gauge / 2, 1, z) * CFrame.Angles(0, 0, pi / 2), DARK, M.Metal)
		end
		-- the braces between the legs along the rail
		local len = math.sqrt((half * 2) ^ 2 + 30 ^ 2)
		deco(m, V(1, 1, len), cf * at(sx * gauge / 2, 20, 0) * CFrame.Angles(math.atan2(30, half * 2), 0, 0), CRANE, M.Metal)
		deco(m, V(1.2, 1.2, half * 2), cf * at(sx * gauge / 2, 36, 0), CRANE, M.Metal)
	end
	for _, sz in { -1, 1 } do -- the portal beams across, low and high
		solid(m, V(gauge + 2.6, 3, 2.6), cf * at(0, 36, sz * half), CRANE, M.Metal)
		solid(m, V(gauge + 2.6, 3.6, 2.6), cf * at(0, top - 1.8, sz * half), CRANE, M.Metal)
	end
	-- the girders: back over the land, and the boom over the water
	local back = 34
	for _, sz in { -5, 5 } do
		solid(m, V(back + gauge / 2, 4, 2), cf * at((back + gauge / 2) / 2 - gauge / 2 + 0, top + 2, sz), BOOM, M.Metal)
		for x = -gauge / 2, back, 6 do
			deco(m, V(0.6, 4.2, 0.6), cf * at(x, top + 2, sz), rgb(150, 146, 140), M.Metal)
		end
	end
	local hinge = cf * at(-gauge / 2, top + 2, 0)
	local boom = hinge * CFrame.Angles(0, 0, up and -1.2 or 0)
	for _, sz in { -5, 5 } do
		solid(m, V(reach, 4, 2), boom * at(-reach / 2, 0, sz), BOOM, M.Metal)
		for x = 0, reach - 6, 7 do
			deco(m, V(0.6, 4.2, 0.6), boom * at(-x - 3, 0, sz), rgb(150, 146, 140), M.Metal)
			deco(m, V(0.5, 0.5, 10.5), boom * at(-x - 3, -2, 0), rgb(150, 146, 140), M.Metal)
		end
	end
	-- the A-frame on top, and its stays out to the boom
	for _, sz in { -5, 5 } do
		for _, x in { -gauge / 2, gauge / 2 - 4 } do
			local a, b = cf * at(x, top + 4, sz), cf * at(-4, top + 34, sz)
			local len = (b.Position - a.Position).Magnitude
			solid(m, V(1.8, 1.8, len), CFrame.lookAt((a.Position + b.Position) / 2, b.Position), CRANE, M.Metal)
		end
		local apex = (cf * at(-4, top + 34, sz)).Position
		for _, frac in { 0.45, 0.98 } do
			local tip = (boom * at(-reach * frac, 1, sz)).Position
			deco(m, V(0.35, 0.35, (tip - apex).Magnitude), CFrame.lookAt((apex + tip) / 2, tip), rgb(60, 60, 60), M.Metal)
		end
		local tail = (cf * at(back, top + 4, sz)).Position
		deco(m, V(0.4, 0.4, (tail - apex).Magnitude), CFrame.lookAt((apex + tail) / 2, tail), rgb(60, 60, 60), M.Metal)
	end
	deco(m, V(2, 1.6, 12), cf * at(-4, top + 34.5, 0), CRANE, M.Metal)
	local warn = deco(m, V(0.8, 0.8, 0.8), cf * at(-4, top + 35.8, 0), rgb(200, 20, 16), M.Neon) -- for low planes
	warn.Name = "Beacon"
	-- the machinery house at the back, the stair up one leg
	local house = solid(m, V(18, 9, 14), cf * at(back - 8, top + 8.5, 0), rgb(220, 216, 206), M.Metal)
	picture(house, "WallGrime", Enum.NormalId.Front, 18, 9, 0.2)
	for y = 6, top - 4, 6 do
		deco(m, V(3, 0.3, 2), cf * at(gauge / 2 + 2.4, y, half + (y % 12 == 0 and 1.4 or -1.4)), STEEL, M.Metal)
	end
	-- the trolley, the driver's cab under it and the spreader on its ropes. They're their own model
	-- (tag CraneTrolley): Client.PortWork runs it between the ship and the trucks under the crane.
	-- Boom = the line the trolley runs along, Out = how far out it is now, Drop = how far down the ropes go
	if not up then
		local t = model(m, "Trolley")
		local out = rng:NextNumber(0.25, 0.62) * reach
		local trolley = boom * at(-out, -3, 0)
		solid(t, V(10, 3, 12), trolley, rgb(200, 196, 186), M.Metal)
		local cab = solid(t, V(5.5, 5, 5.5), trolley * at(3, -4.5, 0), rgb(220, 216, 206), M.Metal)
		local glass = deco(t, V(5.6, 3.2, 4.8), cab.CFrame * at(-0.2, -0.5, 0), rgb(50, 64, 74), M.Glass)
		glass.Transparency = 0.25
		local drop = rng:NextNumber(18, 42)
		for _, dz in { -3, 3 } do
			deco(t, V(0.25, drop, 0.25), trolley * at(0, -drop / 2 - 1.5, dz), rgb(40, 40, 40), M.Metal).Name = "Rope"
		end
		local spreader = trolley * at(0, -drop - 2.4, 0)
		solid(t, V(8.4, 1.4, LONG + 0.6), spreader, rgb(196, 160, 54), M.Metal).Name = "Spreader"
		box(t, spreader * at(0, -0.7 - HIGH, 0), LONG).Name = "Load"
		t:SetAttribute("Boom", boom * at(0, -3, 0))
		t:SetAttribute("Out", out)
		t:SetAttribute("Drop", drop)
		t:SetAttribute("Reach", reach)
		local hinge = cf.X - gauge / 2 -- Out is measured from here, toward the water
		t:SetAttribute("Ship", hinge - (P.QUAY - 2 - 25)) -- over the middle of the ship (P.ships)
		t:SetAttribute("Truck", hinge - P.LANE) -- over the truck waiting under the crane (P.cranes)
		t:SetAttribute("ShipY", -3.5 + 22 + 1.2 + HIGH) -- a box down from the deck
		t:SetAttribute("TruckY", P.TOP + 4.45) -- the chassis' bed
		t.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		tag(t, "CraneTrolley")
		local lamp = deco(t, V(2, 0.8, 2), trolley * at(0, -1.8, -7), rgb(220, 216, 200), M.SmoothPlastic)
		local light = Instance.new("SpotLight")
		light.Face, light.Angle, light.Range, light.Brightness = Enum.NormalId.Bottom, 120, 50, 3
		light.Color, light.Enabled = rgb(255, 170, 90), false
		light.Parent = lamp
		tag(lamp, "StreetLamp")
	end
	return m
end

function P.cranes()
	return stage("P_Cranes", function(f)
		local x = (P.RAILS[1] + P.RAILS[2]) / 2
		shipCrane(f, at(x, P.TOP, -290), false, 96)
		shipCrane(f, at(x, P.TOP, -190), false, 96)
		shipCrane(f, at(x, P.TOP, -80), false, 96)
		shipCrane(f, at(x, P.TOP, 60), true, 96) -- nobody on it: boom up
		-- under the working cranes: trucks waiting for a box, hatch covers stacked on the apron
		for _, z in { -290, -190, -80 } do
			semi(f, at(P.LANE, P.TOP, z - 24), false) -- empty: the crane brings the box
			for k = 0, 2 do
				cone(f, at(-1336, P.TOP, z + 18 + k * 3))
			end
		end
		for _, z in { -265, -140 } do
			for k = 0, 2 do
				local hc = solid(f, V(20, 1.6, 38), at(-1296, P.TOP + 0.8 + k * 1.65, z) * turn(rng:NextNumber(-0.03, 0.03)), rgb(70, 84, 96), M.DiamondPlate)
				picture(hc, "WallGrime", Enum.NormalId.Top, 20, 20, 0.2)
			end
		end
		-- lashing cages: bars and twistlocks taken off the boxes
		for _, z in { -215, -100, 10 } do
			local cage = model(f, "LashingCage")
			solid(cage, V(6, 4, 6), at(-1294, P.TOP + 2, z), rgb(196, 160, 54), M.DiamondPlate).Transparency = 0.6
			for k = 0, 8 do
				deco(cage, V(0.25, 0.25, 7), at(-1296 + k * 0.5, P.TOP + 4.2, z) * CFrame.Angles(0.1, 0, 0), STEEL, M.Metal)
			end
		end
	end)
end

-- Ships ---------------------------------------------------------------------------------------
-- cf = middle of the ship at the waterline (y = sea level), bow toward -Z.
local function hull(m, cf, len, beam, high, deep, color, bottom)
	local body = len - beam * 0.9
	solid(m, V(beam, high + deep, body), cf * at(0, (high - deep) / 2, beam * 0.45), color, M.Metal)
	-- the bow: two wedges meeting in a point
	for _, s in { -1, 1 } do
		local w = Instance.new("WedgePart")
		w.Anchored = true
		w.Size = V(high + deep, beam / 2, beam * 0.9)
		w.CFrame = cf * at(s * beam / 4, (high - deep) / 2, -len / 2 + beam * 0.45) * CFrame.Angles(0, 0, -s * pi / 2) -- the flat side on the middle line, the point forward
		w.Color, w.Material = color, M.Metal
		w.Parent = m
	end
	-- the red below the waterline, the bands of rust, the anchor
	deco(m, V(beam + 0.2, 2.6, body + 0.2), cf * at(0, -0.6, beam * 0.45), bottom, M.Metal)
	for _ = 1, math.floor(len / 14) do
		local z = rng:NextNumber(-len / 2 + beam, len / 2 - 4)
		for _, s in { -1, 1 } do
			local streak = deco(m, V(0.1, rng:NextNumber(3, high - 2), rng:NextNumber(0.6, 2)), cf * at(s * (beam / 2 + 0.06), high - rng:NextNumber(2, 6), z), rgb(120, 64, 40), M.SmoothPlastic)
			streak.Transparency = rng:NextNumber(0.3, 0.6)
		end
	end
	for _, s in { -1, 1 } do
		deco(m, V(0.4, 3.4, 2.2), cf * at(s * (beam / 4 + 0.8), high - 4, -len / 2 + beam * 0.5), DARK, M.Metal)
	end
	local deck = solid(m, V(beam - 1, 0.5, body), cf * at(0, high + 0.1, beam * 0.45), rgb(92, 104, 96), M.Metal)
	picture(deck, "GroundGrime", Enum.NormalId.Top, 24, 24, 0.1)
	-- the rails round the deck
	for _, s in { -1, 1 } do
		deco(m, V(0.2, 0.2, body), cf * at(s * (beam / 2 - 0.4), high + 3.4, beam * 0.45), WHITE, M.Metal)
	end
	return body
end

local function house(m, cf, w, d, floors, color) -- the bridge and the cabins, windows all round
	local h = floors * 4.5
	local b = solid(m, V(w, h, d), cf * at(0, h / 2, 0), color, M.Metal)
	picture(b, "WallGrime", Enum.NormalId.Front, w, h, 0.15)
	for k = 0, floors - 1 do
		for i = 0, math.floor(w / 5) - 1 do
			local x = -w / 2 + 2.5 + i * 5
			local win = deco(m, V(2.4, 1.6, 0.2), cf * at(x, 2.6 + k * 4.5, -d / 2 - 0.1), rgb(40, 48, 56), M.Glass)
			if rng:NextNumber() < 0.35 then
				tag(win, "NightWindow")
			end
		end
	end
	-- the wheelhouse on top: wider, glass all along the front
	solid(m, V(w + 10, 4.6, 8), cf * at(0, h + 2.3, -d / 2 + 4), color, M.Metal)
	deco(m, V(w + 9.6, 2.2, 0.2), cf * at(0, h + 2.8, -d / 2 - 0.05), rgb(36, 44, 52), M.Glass)
	deco(m, V(1, 9, 1), cf * at(0, h + 9, 0), WHITE, M.Metal) -- the mast with the radar
	deco(m, V(8, 0.4, 1), cf * at(0, h + 12, 0), DARK, M.Metal)
	return h
end

local function containerShip(f, cf)
	local m = model(f, "ContainerShip")
	local len, beam, high, deep = 300, 50, 22, 12
	local body = hull(m, cf, len, beam, high, deep, rgb(34, 46, 62), rgb(120, 40, 34))
	-- the name on the stern and the bow (made up)
	local stern = deco(m, V(beam - 6, 3, 0.2), cf * at(0, high - 4, len / 2 + 0.15), rgb(34, 46, 62), M.Metal)
	words(stern, "SOLEDAD MERIDIAN\nPANAMA", WHITE, Enum.Font.GothamBold, Enum.NormalId.Back)
	for _, s in { -1, 1 } do
		local bow = deco(m, V(0.2, 2.6, 34), cf * at(s * (beam / 2 + 0.1), high - 3.5, -len / 2 + 60), rgb(34, 46, 62), M.Metal)
		words(bow, "SOLEDAD MERIDIAN", WHITE, Enum.Font.GothamBold, s > 0 and Enum.NormalId.Right or Enum.NormalId.Left)
	end
	-- the forecastle at the bow
	solid(m, V(beam - 2, 4, 26), cf * at(0, high + 2, -len / 2 + beam * 0.9 + 13), rgb(34, 46, 62), M.Metal)
	-- the bridge house and funnel at the back
	local hz = len / 2 - 26
	house(m, cf * at(0, high, hz), 32, 18, 6, rgb(222, 218, 208))
	local funnel = solid(m, V(10, 16, 10), cf * at(0, high + 8, hz + 14), rgb(196, 192, 182), M.Metal)
	deco(m, V(10.2, 3, 10.2), funnel.CFrame * at(0, 4, 0), rgb(150, 44, 36), M.Metal)
	deco(m, V(9, 0.6, 9), funnel.CFrame * at(0, 8.2, 0), rgb(30, 30, 30), M.Metal)
	-- boxes on deck: rows across, tiers up, some bays already worked lower
	local first, last = -len / 2 + beam * 0.9 + 30, hz - 14 - LONG / 2
	local rows = math.floor((beam - 4) / 8)
	local z = first
	local bay = 0
	while z + LONG / 2 <= last do
		local worked = bay == 1 or bay == 3
		deco(m, V(beam - 3, 1.2, LONG + 1.6), cf * at(0, high + 0.6, z), rgb(70, 82, 74), M.Metal) -- the hatch cover
		for r = 0, rows - 1 do
			local x = -rows * 4 + 4 + r * 8
			local n = worked and rng:NextInteger(0, 2) or rng:NextInteger(3, 5)
			stack(m, cf * at(x, high + 1.2, z), n)
		end
		-- the lashing bridge between bays
		deco(m, V(beam - 2, 0.4, 1.4), cf * at(0, high + 10, z + LONG / 2 + 1.2), rgb(196, 160, 54), M.Metal)
		z += LONG + 3
		bay += 1
	end
	-- ropes to the bollards on the quay
	local quay = cf.Position.X + beam / 2 + 2 + 3.4
	for _, dz in { -len / 2 + 20, -len / 2 + 50, len / 2 - 50, len / 2 - 16 } do
		local a = (cf * at(beam / 2 - 1, high, dz)).Position
		local b = V(quay, P.TOP + 2.4, cf.Position.Z + dz + (dz < 0 and -26 or 26))
		local mid = (a + b) / 2 - V(0, 3, 0)
		for _, pair in { { a, mid }, { mid, b } } do
			deco(m, V(0.35, 0.35, (pair[2] - pair[1]).Magnitude), CFrame.lookAt((pair[1] + pair[2]) / 2, pair[2]), rgb(196, 186, 150), M.Fabric)
		end
	end
	-- the gangway down to the quay
	local top = (cf * at(beam / 2 - 1, high + 0.3, len / 2 - 60)).Position
	local foot = V(cf.Position.X + beam / 2 + 8, P.TOP, top.Z + 18)
	local g = solid(m, V(3, 0.4, (foot - top).Magnitude), CFrame.lookAt((top + foot) / 2, foot), rgb(170, 170, 166), M.DiamondPlate)
	g.Name = "Gangway"
	return m
end

local function freighter(f, cf) -- an old general cargo ship with its own cranes
	local m = model(f, "Freighter")
	local len, beam, high, deep = 190, 36, 16, 9
	hull(m, cf, len, beam, high, deep, rgb(44, 40, 38), rgb(110, 46, 36))
	local stern = deco(m, V(beam - 6, 2.6, 0.2), cf * at(0, high - 3.5, len / 2 + 0.15), rgb(44, 40, 38), M.Metal)
	words(stern, "ESTRELLA DEL SUR\nSAN LORENZO", rgb(210, 206, 196), Enum.Font.GothamBold, Enum.NormalId.Back)
	solid(m, V(beam - 2, 3, 20), cf * at(0, high + 1.5, -len / 2 + beam * 0.9 + 10), rgb(44, 40, 38), M.Metal)
	local hz = len / 2 - 18
	house(m, cf * at(0, high, hz), 24, 14, 4, rgb(206, 196, 170))
	local funnel = solid(m, V(7, 11, 8), cf * at(0, high + 5.5, hz + 10), rgb(40, 40, 40), M.Metal)
	deco(m, V(7.2, 2.4, 8.2), funnel.CFrame * at(0, 2.5, 0), rgb(196, 140, 40), M.Metal)
	-- three hatches, each with a deck crane beside it
	for k = 0, 2 do
		local z = -len / 2 + beam * 0.9 + 30 + k * 36
		local hatch = solid(m, V(beam - 10, 3, 24), cf * at(0, high + 1.5, z), rgb(60, 80, 72), M.Metal)
		picture(hatch, "WallGrime", Enum.NormalId.Top, 12, 12, 0.3)
		local post = cf * at(0, high, z + 15)
		solid(m, V(3, 16, 3), post * at(0, 8, 0), rgb(196, 160, 54), M.Metal)
		solid(m, V(4.4, 3.4, 4.4), post * at(0, 16.5, 0), rgb(196, 160, 54), M.Metal)
		local jib = post * at(0, 16, 0) * turn(rng:NextNumber(-0.8, 0.8) + (k == 1 and pi / 2 or 0)) * CFrame.Angles(0.5, 0, 0)
		solid(m, V(1.2, 1.2, 26), jib * at(0, 0, -13), rgb(196, 160, 54), M.Metal)
		local tip = (jib * at(0, 0, -26)).Position
		deco(m, V(0.2, tip.Y - (cf.Position.Y + high + 4), 0.2), CFrame.new(tip.X, (tip.Y + cf.Position.Y + high + 4) / 2, tip.Z), DARK, M.Metal)
	end
	-- a few boxes and crates on deck, tarps over them
	box(m, cf * at(-8, high, -len / 2 + beam * 0.9 + 100), SHORT, rgb(150, 150, 146))
	deco(m, V(10, 3, 8), cf * at(6, high + 1.5, -len / 2 + beam * 0.9 + 98), rgb(60, 78, 64), M.Fabric)
	return m
end

local function tug(f, cf)
	local m = model(f, "Tug")
	hull(m, cf, 36, 13, 6, 4, rgb(30, 30, 32), rgb(150, 42, 34))
	house(m, cf * at(0, 6, 3), 8, 8, 1, rgb(196, 54, 40))
	solid(m, V(3, 6, 3), cf * at(0, 9, 10), rgb(30, 30, 32), M.Metal)
	for z = -12, 14, 4.4 do -- old tyres hung round it
		for _, s in { -1, 1 } do
			cyl(m, 1, 2.6, cf * at(s * 6.9, 3, z) * CFrame.Angles(0, 0, pi / 2), rgb(26, 26, 26), M.Rubber)
		end
	end
	return m
end

function P.ships()
	return stage("P_Ships", function(f)
		local sea = -3.5
		containerShip(f, at(P.QUAY - 2 - 25, sea, (P.BERTH[1] + P.BERTH[2]) / 2))
		freighter(f, at(P.QUAY - 2 - 18, sea, 270))
		tug(f, at(P.QUAY - 2 - 7, sea, 395))
		tug(f, at(P.QUAY - 2 - 22, sea, 402))
	end)
end

-- The south end: Pier 9's shed, the truck lot, the terminal office, the workshop -------------
function P.south()
	return stage("P_South", function(f)
		local y = P.TOP
		-- Pier 9: a long corrugated shed along the quay, roll-up doors to the water
		local sx0, sx1, sz0, sz1 = -1338, -1292, 165, 392
		local w, d, h = sx1 - sx0, sz1 - sz0, 22
		local c = at((sx0 + sx1) / 2, y, (sz0 + sz1) / 2)
		local shed = solid(f, V(w, h, d), c * at(0, h / 2, 0), rgb(150, 142, 124), M.Metal)
		ribbed(shed)
		T.grime(shed, 0.05)
		for _, s in { -1, 1 } do -- the low pitched roof
			local roof = solid(f, V(w / 2 + 1.5, 1, d + 2), c * at(s * w / 4, h + 2.2, 0) * CFrame.Angles(0, 0, -s * 0.18), rgb(120, 112, 100), M.CorrodedMetal)
			roof.Name = "Roof"
		end
		for _, s in { -1, 1 } do -- the gable ends
			local gable = Instance.new("WedgePart")
			gable.Anchored, gable.Size, gable.Color, gable.Material = true, V(1, 4.4, w / 2), rgb(150, 142, 124), M.Metal
			gable.CFrame = c * at(-w / 4, h + 2.2, s * (d / 2 - 0.5)) * turn(pi / 2) -- tall at the ridge, nothing at the eaves
			gable.Parent = f
			local g2 = gable:Clone()
			g2.CFrame = c * at(w / 4, h + 2.2, s * (d / 2 - 0.5)) * turn(-pi / 2)
			g2.Parent = f
		end
		local gableEnd = deco(f, V(30, 7, 0.2), c * at(0, h - 6, -d / 2 - 0.15), rgb(150, 142, 124), M.SmoothPlastic)
		gableEnd.Transparency = 1
		words(gableEnd, "PIER 9", rgb(232, 226, 210), Enum.Font.Oswald)
		for z = sz0 + 14, sz1 - 14, 28 do -- roll-up doors on the water side, a couple open (dark inside)
			local open = rng:NextNumber() < 0.25
			local door = deco(f, V(0.2, 14, 18), at(sx0 - 0.1, y + 7, z), open and rgb(18, 18, 20) or rgb(120, 116, 104), open and M.SmoothPlastic or M.Metal)
			if not open then
				skin(door, P.PICS.Doors, Enum.NormalId.Left, 9, 14)
			end
			deco(f, V(0.6, 1, 19), at(sx0 - 0.3, y + 14.6, z), STEEL, M.Metal)
			T.wallLamp(f, at(sx0 - 0.6, y + 16, z + 10))
		end
		for z = sz0 + 6, sz1 - 6, 9 do -- the high windows, filthy
			deco(f, V(0.2, 2.6, 6), at(sx1 + 0.1, y + 18, z), rgb(80, 86, 82), M.Glass).Transparency = 0.2
		end
		T.scrawl(f, at(sx1, y, (sz0 + sz1) / 2) * turn(-pi / 2), d - 10, 5)
		-- the truck lot: chassis and trucks in painted stalls
		for k = 0, 9 do
			local x = -1278 + k * 11
			paint(f, V(0.4, 0.04, 66), at(x - 5.5, y + 0.02, 195), WHITE, 0.45)
			if rng:NextNumber() < 0.75 then
				if rng:NextNumber() < 0.5 then
					semi(f, at(x, y, 172) * turn(0), rng:NextNumber() < 0.6)
				else
					chassis(f, at(x, y, 200), rng:NextNumber() < 0.5)
				end
			end
		end
		for k = 0, 9 do
			local x = -1278 + k * 11
			if rng:NextNumber() < 0.6 then
				chassis(f, at(x, y, 262) * turn(pi), rng:NextNumber() < 0.6)
			end
		end
		-- empty boxes stacked high by the south fence, rusty
		for k = 0, 5 do
			stack(f, at(-1285 + k * 8.2, y, 306) * turn(0), rng:NextInteger(2, 4), LONG)
		end
		-- the terminal office: two floors of grimy panels, stairs outside, a few cars
		local oc = at(-1192, y, 372)
		local ow, od = 52, 30
		local office = solid(f, V(ow, 19, od), oc * at(0, 9.5, 0), rgb(196, 190, 172), M.Concrete)
		T.grime(office, 0.08)
		deco(f, V(ow + 1, 1, od + 1), oc * at(0, 19.5, 0), rgb(150, 146, 136), M.Concrete)
		for k = 0, 1 do
			for i = 0, 7 do
				local win = deco(f, V(4, 3.4, 0.2), oc * at(-ow / 2 + 4 + i * 6.2, 5.5 + k * 9, -od / 2 - 0.1), rgb(46, 54, 60), M.Glass)
				if rng:NextNumber() < 0.5 then
					tag(win, "NightWindow")
				end
				deco(f, V(4.4, 0.4, 0.6), win.CFrame * at(0, -1.9, -0.2), rgb(150, 146, 136), M.Concrete)
			end
		end
		local name = deco(f, V(24, 3, 0.2), oc * at(0, 17.2, -od / 2 - 0.15), rgb(28, 60, 96), M.Metal)
		words(name, "TERMINAL 4  ·  OFFICE", WHITE, Enum.Font.GothamBold)
		local door = deco(f, V(4, 7, 0.2), oc * at(14, 3.5, -od / 2 - 0.12), rgb(70, 74, 78), M.Metal)
		door.Name = "Door"
		T.wallLamp(f, oc * at(14, 8, -od / 2 - 0.5))
		for k = 0, 3 do -- the stair up the side
			deco(f, V(4, 0.4, 3), oc * at(ow / 2 + 2.2, 1 + k * 2.4, -10 + k * 3), STEEL, M.Metal)
		end
		solid(f, V(4.4, 0.5, 8), oc * at(ow / 2 + 2.2, 9.4, 4), STEEL, M.Metal)
		for _, x in { -14, 4 } do -- air conditioners on the roof
			solid(f, V(6, 3, 5), oc * at(x, 21.5, 4), rgb(170, 168, 160), M.Metal)
		end
		for k = 0, 3 do
			T.car(f, oc * at(-20 + k * 10, 0, -od / 2 - 14) * turn(pi))
		end
		for _, x in { -ow / 2 - 3, ow / 2 + 6 } do
			T.palm(f, oc * at(x, 0, -od / 2 - 4), 30)
		end
		-- the workshop: one big shed, doors up, a forklift's worth of junk outside
		local wc = at(-1262, y, 372)
		local wshop = solid(f, V(40, 18, 34), wc * at(0, 9, 0), rgb(128, 120, 104), M.Metal)
		ribbed(wshop)
		T.grime(wshop, 0.06)
		for _, x in { -10, 10 } do
			deco(f, V(14, 12, 0.2), wc * at(x, 6, -17.1), rgb(20, 20, 22), M.SmoothPlastic)
		end
		T.scrawl(f, wc * turn(pi / 2) * at(0, 0, -20.1), 30, 3)
		for _ = 1, 4 do
			T.junk(f, wc * at(rng:NextNumber(-18, 18), 0, -24 - rng:NextNumber(0, 6)))
		end
		for k = 0, 5 do -- old tyres in a pile, pallets
			cyl(f, 1.4, 3.6, wc * at(24, 0.7 + k * 1.4, -10), rgb(26, 26, 26), M.Rubber)
		end
		for k = 0, 3 do
			solid(f, V(4, 0.5, 4), wc * at(24, 0.25 + k * 0.5, 4), rgb(150, 116, 76), M.WoodPlanks)
		end
		-- the lights down here
		for _, p in { { -1250, 230 }, { -1180, 300 }, { -1310, 140 } } do
			mast(f, at(p[1], y, p[2]))
		end
	end)
end

function P.all()
	local out = { P.water(), P.ground(), P.yard(), P.cranes(), P.ships(), P.south() }
	return table.concat(out, "\n")
end

return P
