--[[
	FlatsBuilder: the part of The Flats made from the building kit (docs/MAP.md, step 1).
	Only runs in Studio, after CityBuilder: require(ServerStorage.FlatsBuilder).all()

	The east column: three deep blocks between Palmera Blvd (x 210) and the River Fwy
	(R7, x 420). The corner of Palmera and Ash is docs/art/flats-corner-golden-hour.png.
	Same rules as CityBuilder: every "cf" is on the ground, fronts face -Z.
]]

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local B = require(script.Parent.CityBuilder)
local Kit = require(script.Parent.KitBuilder)
local T = B.tools
local solid, deco, cyl, ghost, words, at, turn, prop, picture, model, stage = T.solid, T.deco, T.cyl, T.ghost, T.words, T.at, T.turn, T.prop, T.picture, T.model, T.stage
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local NORTH, SOUTH, WEST, EAST = turn(0), turn(pi), turn(pi / 2), turn(-pi / 2)
local CURB = 0.6
local STEEL, DARK, WHITE = rgb(98, 102, 106), rgb(38, 38, 42), rgb(232, 230, 224)
local rng = Random.new(1848)

local F = {}

local LOW, HIGH = 228.6, 380 -- how far the east blocks reach, west to east
local MID, LONG = (LOW + HIGH) / 2, HIGH - LOW
local EDGE = 472 -- nobody gets past this until the next district is there

-- Pieces ---------------------------------------------------------------------------------
local function paint(f, size, cf, color, see) -- worn paint on the ground
	local p = deco(f, size, cf, color, M.Concrete)
	p.Transparency = see or rng:NextNumber(0.2, 0.5)
	return p
end

local function litter(f, size, cf)
	local p = deco(f, size, cf, WHITE)
	p.Transparency = 1
	picture(p, "Litter", Enum.NormalId.Top, 14)
end

local function lot(f, wide, deep, cf, color, mat) -- a patch of ground inside a block
	local p = solid(f, V(wide, 0.1, deep), cf * at(0, 0.02, 0), color, mat)
	picture(p, "GroundGrime", Enum.NormalId.Top, 41, 41, 0.15)
	litter(f, V(wide, 0.02, deep), cf * at(0, 0.11, 0))
end

local function shoes(f, low, across) -- a pair over the wire
	for _, d in { -0.5, 0.5 } do
		deco(f, V(0.08, 2, 0.08), CFrame.new(low + V(0, -1, 0) + across * d), WHITE, M.Fabric)
		prop(f, "Shoes" .. rng:NextInteger(1, 3), CFrame.new(low + V(0, -2.9, 0) + across * d * 1.5) * turn(rng:NextNumber(0, 6)), 1.2).CastShadow = false
	end
end

local function poles(f, list, away) -- wooden poles with three wires between them
	local tops = {}
	for _, p in list do
		T.powerPole(f, CFrame.new(p) * away)
		table.insert(tops, CFrame.new(p) * away * at(0, 29.2, 0))
	end
	for i = 1, #tops - 1 do
		for _, x in { -3.4, 0, 3.4 } do
			local low = T.wire(f, (tops[i] * at(x, 0, 0)).Position, (tops[i + 1] * at(x, 0, 0)).Position)
			if x == 0 and i % 2 == 1 then
				shoes(f, low, tops[i].RightVector)
			end
		end
	end
end

local function curbSide(f, c, n) -- trash and lamps along one side of a block. c = middle of the curb, the road is toward -Z
	litter(f, V(n, 0.02, 9), c * at(0, 0.05, 5))
	litter(f, V(n, 0.02, 4), c * at(0, 0.08 - CURB, -2.6))
	for x = -n / 2 + 24, n / 2 - 20, 56 do
		T.streetLamp(f, c * at(x, 0, 1.6))
	end
	if rng:NextNumber() < 0.8 then
		prop(f, "TrashPile", c * at(rng:NextNumber(-n / 3, n / 3), 0, 2.4) * turn(rng:NextNumber(-0.4, 0.4)), rng:NextNumber(0.8, 1.15))
	end
end

local function redCurb(f, c, n)
	deco(f, V(n, CURB * 0.9, 0.96), c * at(0, -CURB / 2 + 0.06, 0.44), rgb(170, 48, 40), M.Concrete).Transparency = 0.15
end

local function ramp(f, c) -- the bumpy yellow mat where the sidewalk meets a crosswalk
	deco(f, V(5.4, 0.07, 3), c * at(0, 0.03, 2.4), rgb(222, 172, 62), M.DiamondPlate)
end

local function stall(f, c) -- one line of a parking space
	paint(f, V(0.35, 0.05, 15), c * at(0, 0.1, 0), WHITE)
end

local function slab(f, z) -- one deep block: sidewalk all around, joints on the street sides
	local m = model(f, "Block")
	local c = at(MID, 0, z)
	picture(solid(m, V(LONG, CURB, 102.8), c * at(0, CURB / 2, 0), rgb(134, 130, 123), M.Concrete), "GroundGrime", Enum.NormalId.Top, 47, 47, 0)
	for _, s in { { c * at(0, 0, -51.6), LONG }, { c * at(0, 0, 51.6), LONG }, { c * at(-LONG / 2 - 0.2, 0, 0) * WEST, 103 }, { c * at(LONG / 2 + 0.2, 0, 0) * WEST, 103 } } do
		solid(m, V(s[2] + 0.8, CURB + 0.02, 0.9), s[1] * at(0, CURB / 2, 0), rgb(178, 175, 168), M.Concrete)
	end
	for _, way in { -1, 1 } do
		for x = LOW + 8, HIGH - 4, 8.5 do
			deco(m, V(0.14, 0.04, 9.2), at(x, CURB + 0.01, z + way * 46.6), rgb(112, 109, 104), M.Concrete)
		end
	end
	for k = -5, 5 do
		deco(m, V(9.2, 0.04, 0.14), at(LOW + 4.8, CURB + 0.01, z + k * 8.5), rgb(112, 109, 104), M.Concrete)
	end
end

-- The ground: deep blocks in place of the old square ones, streets that run on under the freeway,
-- and the old edge of the map moved back.
function F.ground()
	local city = workspace.City
	for _, m in city.Roads:GetChildren() do
		if m.Name == "Block" then
			local p = m:GetBoundingBox().Position
			if p.X > 200 and math.abs(p.Z) < 200 then
				m:Destroy()
			end
		end
	end
	for _, t in city.Edge:GetChildren() do
		if t.Name == "Tower" then
			local p = t:GetBoundingBox().Position
			if p.X > 200 and math.abs(p.Z) < 200 then
				t:Destroy()
			end
		elseif t:IsA("BasePart") and t.Position.X > 325 and t.Position.X < 345 and math.abs(t.Position.Z) < 235 and t.Size.Y < 10 then
			t.CFrame += V(EDGE - 8 - 334, 0, 0) -- ROAD CLOSED
		end
	end
	for _, w in city.Edge:GetDescendants() do
		if w.Name == "MapEdge" then
			if w.Position.X > 300 then
				w.CFrame = turn(-pi / 2) * at(0, 108, -EDGE)
			elseif math.abs(w.Position.Z) > 300 then
				w.Size = V(340 + EDGE + 8, 220, 4)
				w.CFrame = CFrame.new((EDGE - 340) / 2, 108, w.Position.Z) * w.CFrame.Rotation
			end
		end
	end
	return stage("EastGround", function(f)
		local tar = solid(f, V(EDGE - 330, 4, 676), at((EDGE + 338) / 2 + 2, -2.02, 0), rgb(176, 172, 168), M.Asphalt)
		tar.Name = "Asphalt"
		picture(tar, "GroundGrime", Enum.NormalId.Top, 64, 64, 0.3)
		for _, z in { -140, 0, 140 } do
			slab(f, z)
		end
		for _, z in { -210, -70, 70, 210 } do -- the last bit of street paint, up to the freeway
			for _, o in { -0.4, 0.4 } do
				paint(f, V(46, 0.06, 0.35), at(361, 0.03, z + o), rgb(206, 166, 52))
			end
		end
		for _, z in { -275, -140, 0, 140, 275 } do -- dirt and gravel under the freeway
			local w = math.abs(z) == 275 and 90 or 100
			local dirt = solid(f, V(78, 0.36, w), at(421, 0.1, z), rgb(132, 116, 92), M.Ground)
			picture(dirt, "GroundGrime", Enum.NormalId.Top, 44, 44, 0.1)
			litter(f, V(78, 0.02, w), at(421, 0.3, z))
		end
	end)
end

-- The River Fwy ------------------------------------------------------------------------------
local DECK = 27 -- how high you drive
function F.freeway()
	return stage("RiverFwy", function(f)
		local wide, step = 58, 70
		local grey, dark = rgb(170, 162, 148), rgb(142, 134, 122)
		for z = -735, 385, step do
			local far = math.abs(z) > 350
			local m = model(f, "Span")
			local c = at(420, 0, z)
			solid(m, V(wide, 2, step), c * at(0, DECK - 1, 0), rgb(150, 146, 140), M.Asphalt).Name = "Deck"
			local belly = solid(m, V(wide - 5, 3.6, step), c * at(0, DECK - 3.8, 0), dark, M.Concrete)
			picture(belly, "WallGrime", Enum.NormalId.Left, 34, 3.6, 0)
			picture(belly, "WallGrime", Enum.NormalId.Right, 34, 3.6, 0)
			for _, s in { -1, 1 } do
				local side = solid(m, V(1.2, 4.6, step), c * at(s * wide / 2, DECK + 0.9, 0), grey, M.Concrete)
				side.Name = "Side"
				picture(side, "WallGrime", s < 0 and Enum.NormalId.Left or Enum.NormalId.Right, 34, 4.6, 0)
				deco(m, V(0.5, 0.5, step), c * at(s * (wide / 2 + 0.5), DECK - 0.6, 0), dark, M.Concrete)
			end
			solid(m, V(1.4, 3, step), c * at(0, DECK + 1.5, 0), grey, M.Concrete)
			-- what holds it up
			local cap = solid(m, V(wide - 7, 4, 6), c * at(0, DECK - 7.4, 0), grey, M.Concrete)
			picture(cap, "WallGrime", Enum.NormalId.Front, 34, 4, 0)
			picture(cap, "WallGrime", Enum.NormalId.Back, 34, 4, 0)
			for _, x in { -18, 18 } do
				local tall = DECK - 9.4
				cyl(m, tall, 5.4, c * at(x, tall / 2, 0), grey, M.Concrete)
				if not far then
					cyl(m, 1.2, 7, c * at(x, 0.6, 0), dark, M.Concrete)
					for k = 1, 2 do -- everybody's been here
						T.graffiti(m, c * at(x, 5 + rng:NextNumber(0, 2.4), 0) * turn(k * pi + (x > 0 and 0.4 or -0.4)) * at(0, 0, -2.78), 3.4, ({ "Mess1", "Mess2", "TagKasp", "TagDevils", "ThrowHek" })[rng:NextInteger(1, 5)])
					end
				end
			end
			if not far then
				for _, x in { -18.4, -9.6, 9.6, 18.4 } do
					for _, dz in { -step / 4, step / 4 } do
						deco(m, V(0.35, 0.05, step * 0.36), c * at(x, DECK + 0.03, dz), WHITE, M.Concrete).Transparency = 0.3
					end
				end
				-- a bulb in a cage under there. Half of them work
				local lamp = deco(m, V(1.6, 0.5, 1.6), c * at(-18, DECK - 5.9, 20), DARK, M.Metal)
				local light = Instance.new("SpotLight")
				light.Face, light.Angle, light.Range, light.Brightness, light.Color, light.Enabled, light.Parent = Enum.NormalId.Bottom, 130, 34, 1.6, rgb(255, 168, 84), false, lamp
				if rng:NextNumber() < 0.55 then
					CollectionService:AddTag(lamp, "StreetLamp")
				end
			end
			if (z + 735) / step % 2 == 0 then -- lamps in the middle, an arm each way
				ghost(cyl(m, 20, 0.6, c * at(0, DECK + 12, 0), STEEL, M.Metal))
				deco(m, V(13, 0.35, 0.35), c * at(0, DECK + 22, 0), STEEL, M.Metal)
				for _, x in { -6.6, 6.6 } do
					deco(m, V(2.6, 0.4, 1), c * at(x, DECK + 21.8, 0), rgb(214, 206, 186), M.Metal)
				end
			end
		end
		-- green signs over the lanes: where, which way they face (1 = south), what they say
		for _, s in { { -40, 1, "Downtown\nLos Diablos", "Jade Row" }, { -250, 1, "Canyon Fwy\nEAST", "Downtown" }, { 60, -1, "Border Fwy\nLa Linea", "Port Diablo" } } do
			local m = model(f, "Gantry")
			local c = at(420, DECK, s[1])
			for _, x in { -28.2, 28.2 } do
				ghost(solid(m, V(1, 20, 1), c * at(x, 10, 0), STEEL, M.Metal))
			end
			for _, y in { 17, 19.6 } do
				deco(m, V(57, 0.5, 0.5), c * at(0, y, 0), STEEL, M.Metal)
			end
			for k = -6, 6 do
				deco(m, V(0.3, 3.4, 0.3), c * at(k * 4.4, 18.3, 0) * CFrame.Angles(0, 0, k % 2 == 0 and 0.9 or -0.9), STEEL, M.Metal)
			end
			for i, b in { { 8.6, 14.5 }, { 21.6, 10.5 } } do
				local board = deco(m, V(b[2], 7.4, 0.4), c * at(s[2] * b[1], 17.8, s[2] * 0.8), rgb(30, 92, 64), M.Metal)
				words(board, s[2 + i], WHITE, Enum.Font.GothamBold, s[2] > 0 and Enum.NormalId.Back or Enum.NormalId.Front)
			end
		end
	end)
end

-- The cars up there (Client.Freeway drives them on each device; nobody can reach them)
function F.freewayCars()
	local RS = game:GetService("ReplicatedStorage")
	local old = RS:FindFirstChild("FreewayCars")
	if old then
		old:Destroy()
	end
	local shelf = Instance.new("Folder")
	shelf.Name = "FreewayCars"
	for _, name in { "Beater1", "Pickup1", "Beater3", "BoxTruck", "Beater4", "Pickup2", "Beater5" } do
		local car = ServerStorage.CityAssets[name]:Clone()
		car.Anchored, car.CanCollide, car.CanTouch, car.CanQuery, car.CastShadow = true, false, false, false, false
		car.Parent = shelf
	end
	shelf.Parent = RS
	return #shelf:GetChildren() .. " cars"
end

-- What ends up under a freeway -------------------------------------------------------------
local function tent(f, c, color)
	local m = model(f, "Tent")
	for _, s in { -1, 1 } do
		solid(m, V(0.15, 5.6, 8), c * at(s * 1.75, 2.2, 0) * CFrame.Angles(0, 0, s * 0.68), color, M.Fabric)
	end
	deco(m, V(7.6, 0.08, 5), c * at(0.4, 4.5, 1.6) * CFrame.Angles(0.12, 0.2, 0.06), rgb(52, 84, 118), M.Fabric).CastShadow = true
end

function F.under()
	return stage("UnderR7", function(f)
		local g = CURB / 2
		tent(f, at(404, g, 12) * turn(0.5), rgb(108, 112, 96))
		tent(f, at(412, g, 24) * turn(-0.4), rgb(128, 84, 62))
		tent(f, at(428, g, -158) * turn(1.3), rgb(92, 98, 110))
		for _, s in { { "Cart", 407, 3, 1.2 }, { "Mattress", 420, 15, 0.3 }, { "Couch", 399, 24, -1.3 }, { "Junk", 418, 33, 0.4 }, { "TrashPile", 396, 8, 2 }, { "TrashPile", 424, 27, 1 },
			{ "Wreck", 428, 150, 0.3 }, { "Junk", 402, 166, 2 }, { "TrashPile", 440, 120, 0 }, { "Cart", 396, -120, 0.2 }, { "TrashPile", 419, -150, 1.4 }, { "Couch", 438, -168, 2.2 }, { "Boxes", 433, -150, 0.6 } } do
			prop(f, s[1], at(s[2], g, s[3]) * turn(s[4]), nil, true)
		end
		cyl(f, 3.4, 2.4, at(411, g + 1.7, 14), rgb(108, 72, 52), M.CorrodedMetal).Name = "Barrel" -- somebody burns things in it
		for i = 0, 2 do
			deco(f, V(0.5, 0.2, 3.2), at(411, g + 3.3, 14) * turn(i * 1.05), rgb(96, 72, 50), M.Wood)
		end
		for _, z in { -188, -48, 48, 188 } do -- torn chain link along the edges (never across a street)
			T.fence(f, V(382, g, z), V(382, g, z + (z > 0 and -26 or 26)), 7)
		end
	end)
end

-- The corner: La Esquina Market with the courtyard apartments behind it --------------------------
local APARTMENTS = at(322, CURB, -168) * SOUTH
local BUNGALOWS = { { 276, 124.2, NORTH, 1 }, { 336, 124.2, NORTH, 2 }, { 266, 155.8, SOUTH, 3 }, { 326, 155.8, SOUTH, 4 } }
local STORE = at(269, CURB, -122) * SOUTH
local MALL = at(316, CURB, 29) * NORTH

local function shut(m) -- homes: you go in through the rental, so nothing loose stands inside
	local inside = m:FindFirstChild("Inside")
	if inside then
		inside:Destroy()
	end
	return m
end

function F.corner()
	return stage("NE_EsquinaCourts", function(f)
		lot(f, LONG - 22, 82, at(MID, CURB, -140), rgb(172, 168, 162), M.Asphalt)
		Kit.place("CornerStore", f, STORE, 1).Name = "EsquinaMarket"
		shut(Kit.place("Apartments", f, APARTMENTS, 1))
		-- the dirt next to the apartments
		lot(f, 31, 45, at(255, CURB + 0.06, -167), rgb(130, 112, 84), M.Ground)
		T.fence(f, V(240, CURB, -145), V(240, CURB, -190), 6)
		T.fence(f, V(240, CURB, -145), V(258, CURB, -145), 6)
		prop(f, "Wreck", at(249, CURB, -176) * turn(0.5), nil, true)
		T.junk(f, at(262, CURB, -186) * turn(pi))
		T.plantedTree(f, at(262, CURB, -158), "Laurel", 1.1)
		for i = 1, 4 do
			prop(f, "Bush", at(243 + i * 5, CURB, -188 + i % 2 * 30) * turn(i), rng:NextNumber(0.3, 0.6)).CastShadow = false
		end
		-- parking by the store, where the neighbors' cars live
		for i = 0, 5 do
			stall(f, at(306 + i * 10, CURB, -126))
		end
		T.car(f, at(311, CURB, -127) * turn(0.04))
		T.car(f, at(341, CURB, -126) * turn(pi))
		T.car(f, at(351.4, CURB, -127.4) * turn(-0.05))
		T.dumpster(f, at(370, CURB, -137.5) * turn(pi))
		T.lowWall(f, V(312, CURB, -100), V(350, CURB, -100), 2.6, rgb(196, 138, 104), M.Plaster)
		T.lowWall(f, V(364, CURB, -100), V(378, CURB, -100), 2.6, rgb(196, 138, 104), M.Plaster)
		T.graffiti(f, at(330, CURB + 1.4, -99.5) * SOUTH, 5, "TagFlats")
		T.plantedTree(f, at(306, CURB, -101), "FeatherPalm", 0.9)
		prop(f, "Cart", at(298, CURB, -103) * turn(0.7), 1.1, true)
		prop(f, "Couch", at(301, CURB, -93.4) * turn(pi + 0.1), 1.1, true) -- out for pickup since spring
		prop(f, "TrashPile", at(307, CURB, -93) * turn(0.4), 1.1)
		T.trashCan(f, at(296.4, CURB, -93.2))
	end)
end

function F.mall()
	return stage("E_PalmeraPlaza", function(f)
		lot(f, LONG - 22, 82, at(MID, CURB, 0), rgb(168, 164, 160), M.Asphalt)
		Kit.place("StripMall", f, MALL, 1).Name = "PalmeraPlaza"
		for i = 0, 8 do
			stall(f, at(266 + i * 12.6, CURB, -3.6))
		end
		T.car(f, at(285, CURB, -5) * turn(0.03))
		T.car(f, at(322.6, CURB, -4.4) * turn(pi))
		T.car(f, at(348, CURB, -5) * turn(-0.04))
		prop(f, "Cart", at(298, CURB, -2) * turn(1), 1.1, true)
		for i = 0, 4 do -- where the engines leak
			deco(f, V(4, 0.03, 5), at(272 + i * 25, CURB + 0.12, -4), rgb(84, 80, 78), M.Asphalt).Transparency = 0.3
		end
		-- a low wall and dead bushes between the lot and the sidewalk, with ways in
		for _, run in { { 262, 290 }, { 306, 338 }, { 354, 374 } } do
			T.lowWall(f, V(run[1], CURB, -39), V(run[2], CURB, -39), 2, rgb(206, 178, 140), M.Plaster)
			for x = run[1] + 3, run[2] - 2, 7 do
				prop(f, "Bush", at(x, CURB, -36.6) * turn(x), rng:NextNumber(0.35, 0.65)).CastShadow = false
			end
		end
		for _, x in { 298, 346 } do
			T.streetLamp(f, at(x, CURB, -20) * turn(x > 300 and pi or 0))
		end
		-- the sign by the street
		local sign = model(f, "PlazaSign")
		local post = at(252, CURB, -34) * turn(pi / 4)
		for _, x in { -4, 4 } do
			solid(sign, V(0.9, 17, 0.9), post * at(x, 8.5, 0), rgb(120, 112, 104), M.Metal)
		end
		for i, row in { { "PALMERA PLAZA", rgb(150, 44, 36), rgb(246, 226, 180) }, { "LAUNDROMAT", rgb(222, 222, 216), rgb(34, 70, 150) }, { "TACOS", rgb(222, 176, 52), rgb(176, 36, 30) }, { "PHONES  CHECKS", rgb(118, 52, 148), rgb(236, 226, 240) } } do
			local board = deco(sign, V(10, 2.7, 1.3), post * at(0, 18.6 - i * 2.9, 0), row[2], M.Metal)
			for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
				words(board, row[1], row[3], Enum.Font.Oswald, face, true)
			end
		end
		-- the taco truck, window toward the lot
		local taco = at(248, CURB, 1) * turn(pi / 2)
		prop(model(f, "TacoTruck"), "TacoTruck", taco, 1.12, true):FindFirstChildOfClass("SurfaceAppearance").Color = rgb(226, 206, 170)
		local counter = deco(f, V(3, 0.3, 0.3), taco * at(0, 9.4, 8.8), rgb(236, 226, 190), M.Glass)
		local glow = Instance.new("PointLight")
		glow.Range, glow.Brightness, glow.Color, glow.Enabled, glow.Parent = 22, 1.3, rgb(255, 214, 150), false, counter
		CollectionService:AddTag(counter, "NightNeon")
		T.trashCan(f, taco * at(6, 0, 11))
		-- behind the mall
		T.dumpster(f, at(290, CURB, 48) * turn(pi))
		T.dumpster(f, at(336, CURB, 48) * turn(pi), rgb(44, 62, 96))
		prop(f, "Boxes", at(313, CURB, 47.4) * turn(0.3), 1.2, true)
		prop(f, "TrashPile", at(354, CURB, 47.4) * turn(2), 1.2)
		T.palm(f, at(253.4, CURB, 24), 30)
		T.palm(f, at(253.4, CURB, 44), 24)
	end)
end

local function houseNumber(i)
	return 1400 + i * 14 + (BUNGALOWS[i][3] == SOUTH and 1 or 0)
end

function F.bungalows()
	return stage("SE_MoralesRow", function(f)
		lot(f, LONG - 20, 83, at(MID, CURB, 140), rgb(128, 110, 80), M.Ground)
		for i, b in BUNGALOWS do
			local cf = at(b[1], CURB, b[2]) * b[3]
			local m = shut(Kit.place("Bungalow", f, cf, b[4]))
			local plate = m.Porch.HouseNumber
			plate:FindFirstChildOfClass("SurfaceGui"):Destroy()
			words(plate, tostring(houseNumber(i)), rgb(226, 206, 160), Enum.Font.Oswald)
			if i ~= 3 then
				T.car(f, cf * at(-28, 0.3, -6) * turn(i == 2 and pi or 0))
			else
				prop(f, "Wreck", cf * at(-28, 0.3, -4) * turn(0.06), nil, true)
			end
			T.junk(f, cf * at(19, 0.3, -17) * turn(i))
			if i % 2 == 0 then
				T.plantedTree(f, cf * at(21, 0, 8), "Laurel", 0.95)
			end
		end
		T.dumpster(f, at(370, CURB, 112) * turn(-pi / 2))
		T.dumpster(f, at(370, CURB, 166) * turn(-pi / 2), rgb(96, 66, 40))
		prop(f, "TrashPile", at(367, CURB, 140), 1.3)
		prop(f, "Mattress", at(372, CURB, 133) * turn(0.2), nil, true)
	end)
end

-- The two bungalows on the near side of the corner, in place of the old houses on Palmera.
-- The lots are narrow, so these are a size smaller and nobody has a driveway.
local SMALL = 0.92
local PALMERA = { { at(157.5, CURB, -21) * EAST, 1, "443" }, { at(157.5, CURB, 21) * EAST, 2, "485" } }
function F.palmera()
	local old = workspace.City.E_Houses
	for _, m in old:GetChildren() do
		if m:IsA("Model") and m.Name ~= "PowerPole" and m:GetBoundingBox().Position.X > 141 then
			m:Destroy()
		end
	end
	return stage("PalmeraBungalows", function(f)
		lot(f, 42, 84, at(161, CURB, 0), rgb(128, 110, 80), M.Ground)
		for i, h in PALMERA do
			local m = shut(Kit.place("Bungalow", f, CFrame.new(), h[2], { Yard = true }))
			m:ScaleTo(SMALL)
			m:PivotTo(h[1])
			local plate = m.Porch.HouseNumber
			plate:FindFirstChildOfClass("SurfaceGui"):Destroy()
			words(plate, h[3], rgb(226, 206, 160), Enum.Font.Oswald)
			local z = h[1].Position.Z
			solid(f, V(9, 0.36, 4.4), at(177, CURB + 0.1, z), rgb(146, 140, 132), M.Concrete)
			T.fence(f, V(181.2, CURB, z - 20.8), V(181.2, CURB, z - 2.4), 4.2)
			T.fence(f, V(181.2, CURB, z + 2.4), V(181.2, CURB, z + 20.8), 4.2)
			for _, s in { { 8, -14 }, { 8, 15 }, { 5, -8 }, { 21, -13 }, { 21, -7 }, { 21, 8 }, { 21, 16 } } do
				prop(f, "Bush", at(158 + s[1], CURB, z + s[2]) * turn(s[2]), rng:NextNumber(0.4, 0.85)).CastShadow = false
			end
			T.junk(f, at(171, CURB, z + (i == 1 and 17 or -17)) * turn(i * 2))
			T.trashCan(f, at(183.4, CURB, z + 6))
		end
		for _, z in { -41.8, 41.8 } do
			T.fence(f, V(140, CURB, z), V(181.2, CURB, z), 4.2)
		end
		T.fence(f, V(167, CURB, 0), V(181.2, CURB, 0), 4.2)
		prop(f, "Couch", at(185.6, CURB, -30) * turn(-pi / 2 + 0.08), 1.1, true) -- free to whoever can carry it
		prop(f, "TrashPile", at(185, CURB, -36) * turn(1), 1)
	end)
end

-- Sidewalks of the whole column, the power lines, and the corner's curbs and ramps
function F.street()
	return stage("EastStreet", function(f)
		for _, z in { -140, 0, 140 } do
			curbSide(f, at(LOW - 0.2, CURB, z) * WEST, 100)
			curbSide(f, at(MID, CURB, z - 51.6) * NORTH, LONG - 4)
			curbSide(f, at(MID, CURB, z + 51.6) * SOUTH, LONG - 4)
		end
		for i, s in { { 231, -176 }, { 231, -20 }, { 231, 32 }, { 231, 116 }, { 231, 178 }, { 290, -91 }, { 356, -91 }, { 330, -49.5 }, { 270, 91 }, { 340, 49.4 } } do
			deco(f, V(3.4, 0.08, 3.4), at(s[1], CURB, s[2]), rgb(94, 74, 54), M.Ground)
			T.palm(f, at(s[1], CURB, s[2]), i % 3 == 0 and 24 or 32)
		end
		poles(f, { V(231.2, CURB, -186), V(231.2, CURB, -100), V(231.2, CURB, -42), V(231.2, CURB, 42), V(231.2, CURB, 98), V(231.2, CURB, 184) }, turn(0))
		poles(f, { V(240, CURB, -90.6), V(306, CURB, -90.6), V(374, CURB, -90.6) }, turn(pi / 2))
		for _, t in workspace.City.Street:GetChildren() do -- one tree stood right in the view of the corner
			local p = t.Name == "Tree" and t:GetBoundingBox().Position or t.Name == "Part" and t.Parent.Name == "Street" and t.Size.X == t.Size.Z and t.Position
			if p and (p * V(1, 0, 1) - V(189.4, 0, -38)).Magnitude < 3 then
				t:Destroy()
			end
		end
		-- the corner of Palmera and Ash
		for _, s in { -1, 1 } do
			local z = -70 + s * 18.4
			local road = s < 0 and SOUTH or NORTH
			redCurb(f, at(246, CURB, z) * road, 22)
			redCurb(f, at(LOW - 0.2, CURB, z + s * 14) * WEST, 13)
			ramp(f, at(233, CURB, z) * road)
			ramp(f, at(187, CURB, z) * road)
			ramp(f, at(LOW - 0.2, CURB, z + s * 5) * WEST)
			ramp(f, at(191.6, CURB, z + s * 5) * EAST)
		end
		T.hydrant(f, at(246, CURB, -91.4))
		T.busStop(f, at(190.4, CURB, -112) * turn(-pi / 2))
		T.trashCan(f, at(190, CURB, -104.6))
		T.bench(f, at(231.5, CURB, 10) * turn(pi / 2))
		for _, s in { { 224, -140, 0 }, { 224, 20, 0 }, { 224, 130, 0 }, { 224, 162, 0 }, { 330, -83.6, 1 }, { 268, -56.4, -1 }, { 354, -56.4, -1 }, { 300, 56.2, 1 }, { 322, 83.8, -1 }, { 280, 196.2, 1 } } do
			T.car(f, at(s[1], 0, s[2]) * turn(s[3] * pi / 2))
		end
	end)
end

-- Rooms you can rent, in the same folder as the others (CityBuilder.homes makes it, so run that first)
local function homeDoor(folder, ground, address, unit, number, size)
	local door = deco(folder, V(4, 7.6, 0.6), ground * at(0, 3.8, -0.2), DARK, M.SmoothPlastic)
	door.Name, door.Transparency = address, 1
	door:SetAttribute("Address", address)
	door:SetAttribute("Size", size)
	door:SetAttribute("Kit", true)
	local plate = deco(door, V(1.3, 0.7, 0.12), ground * at(-3, 5.6, -0.12), rgb(40, 38, 36), M.Metal)
	plate.Name = "Number"
	words(plate, unit and "#" .. unit or tostring(number), rgb(206, 196, 170), Enum.Font.Oswald)
	local sign = deco(door, V(1.8, 1.3, 0.06), ground * at(0, 5.4, -0.42) * CFrame.Angles(0, 0, 0.05), rgb(220, 214, 198), M.Cardboard)
	sign.Name = "ForRent"
	words(sign, "FOR RENT", rgb(176, 44, 36), Enum.Font.Oswald)
end

-- the north row (built by F.north, further down)
local COURTS = at(-140, CURB, -286) * SOUTH -- Ceniza Courts, the kit's apartments a size smaller
local TERRACE = { { 114, -264.2, SOUTH, 2, "1530 Calle Ceniza" }, { 166, -264.2, SOUTH, 3, "1546 Calle Ceniza" }, { 118, -295.8, NORTH, 4, "1531 Sereno St" }, { 162, -295.8, NORTH, 1, "1547 Sereno St" } }

local FRONTERA, BORDER, SOUTH_EDGE = 350, 500, 508
local ROW = {} -- the houses: x, look, number
for k = 0, 11 do
	table.insert(ROW, { -319 + k * 58, k % 4 + 1, 2000 + k * 16 })
end

function F.homes()
	local folder = workspace.Homes
	for _, d in folder:GetChildren() do
		if d:GetAttribute("Kit") or d.Name:find("Palmera Blvd", 1, true) then
			d:Destroy()
		end
	end
	for _, h in PALMERA do
		homeDoor(folder, h[1] * at(0, 1.3 * SMALL, -9.625 * SMALL), h[3] .. " Palmera Blvd", nil, h[3], "House")
	end
	for i, b in BUNGALOWS do
		homeDoor(folder, at(b[1], CURB, b[2]) * b[3] * at(0, 1.3, -9.625), houseNumber(i) .. (b[3] == NORTH and " 7th St" or " Mission Rd"), nil, houseNumber(i), "House")
	end
	local n = 0
	for _, y in { 0.5, 12.8 } do -- the doors on the courtyard: four down, four up
		for _, d in { at(17, y, -4), at(-6, y, -4), at(-23, y, -8) * turn(-pi / 2), at(23, y, -8) * turn(pi / 2) } do
			n += 1
			homeDoor(folder, APARTMENTS * d, "1400 Ash St #" .. n, n, 1400, "Studio")
		end
	end
	-- the west column: Las Palmas (the kit's apartments, a size smaller) and Cypress Row
	local palmas, s = at(-286, CURB, 0) * EAST, 0.88
	n = 0
	for _, y in { 0.5, 12.8 } do
		for _, d in { at(17, y, -4), at(-6, y, -4), at(-23, y, -8) * turn(-pi / 2), at(23, y, -8) * turn(pi / 2) } do
			n += 1
			homeDoor(folder, palmas * at(d.X * s, d.Y * s, d.Z * s) * d.Rotation, "455 Rust St #" .. n, n, 455, "Studio")
		end
	end
	for _, h in { { -306, 124.2, NORTH, "2207 7th St" }, { -254, 124.2, NORTH, "2223 7th St" }, { -302, 155.8, SOUTH, "2210 Mission Rd" }, { -258, 155.8, SOUTH, "2226 Mission Rd" } } do
		homeDoor(folder, at(h[1], CURB, h[2]) * h[3] * at(0, 1.3 * SMALL, -9.625 * SMALL), h[4], nil, tonumber(h[4]:match("%d+")), "House")
	end
	-- Fence Row: the yards out back end at the border
	for _, h in ROW do
		homeDoor(folder, at(h[1], CURB, 402.6) * NORTH * at(0, 1.3 * SMALL, -9.625 * SMALL), h[3] .. " Frontera St", nil, h[3], "House")
	end
	-- the north row: Ceniza Courts and Ash Terrace
	n = 0
	for _, y in { 0.5, 12.8 } do
		for _, d in { at(17, y, -4), at(-6, y, -4), at(-23, y, -8) * turn(-pi / 2), at(23, y, -8) * turn(pi / 2) } do
			n += 1
			homeDoor(folder, COURTS * at(d.X * s, d.Y * s, d.Z * s) * d.Rotation, "1310 Calle Ceniza #" .. n, n, 1310, "Studio")
		end
	end
	for _, h in TERRACE do
		homeDoor(folder, at(h[1], CURB, h[2]) * h[3] * at(0, 1.3 * SMALL, -9.625 * SMALL), h[5], nil, tonumber(h[5]:match("%d+")), "House")
	end
	return #folder:GetChildren() .. " homes"
end

-- The stores: the kit's rooms, with an owner's spot and things to buy ----------------------------
local function put(f, c, name, x, z, degrees, size, y, tips)
	local p = ServerStorage.CityAssets[name]:Clone()
	p.Size = size or p.Size
	p.CFrame = c * at(x, (y or 0) + p.Size.Y / 2, z) * turn(math.rad(degrees or 0))
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, true, false, true
	p:SetAttribute("Tips", tips or nil)
	p.Parent = f
end
local function shelf(f, c, key, x, z) -- where you stand to buy it
	local p = deco(f, V(0.6, 0.6, 0.6), c * at(x, 3, z), DARK)
	p.Transparency, p.Name = 1, "Stock"
	p:SetAttribute("Stock", key)
end
local function open(m) -- the glass doors stand open, against the wall
	for _, door in m:GetChildren() do
		if door.Name == "Door" and door.Slab.Material == M.Glass and door.Slab.CanCollide then
			local hinge = door.Slab.CFrame * door.Slab.PivotOffset
			local by = hinge * turn(math.rad(96)) * hinge:Inverse()
			for _, p in door:GetChildren() do
				p.CanCollide, p.CanQuery = false, false
				p.CFrame = by * p.CFrame
			end
		end
	end
end

-- x across (from the street + is on your left), z into the building
local FILL = {
	Market = function(f, c, spot)
		put(f, c, "Counter", -16.5, 15, 0, V(9, 3.4, 2.2))
		put(f, c, "Register", -18.6, 15, 180, V(1.35, 1.3, 1.6), 3.4)
		spot:SetAttribute("Home", V(-16.5, 0, 18))
		for k = 0, 6 do
			put(f, c, "Fridge", 23 - k * 3.3, 25.2, 0, V(3.2, 7, 3))
		end
		shelf(f, c, "Fridge", 17, 22.6)
		shelf(f, c, "Fridge", 7, 22.6)
		for _, x in { 17, 9 } do
			for _, z in { 7, 14.6 } do
				put(f, c, "SnackShelf", x - 0.95, z, 90, V(6, 4.6, 1.9), 0, true)
				put(f, c, "SnackShelf", x + 0.95, z, -90, V(6, 4.6, 1.9), 0, true)
			end
			shelf(f, c, "Snacks", x - 2.2, 7)
		end
		put(f, c, "Counter", -21, 24.6, 0, V(8, 3.2, 2))
		put(f, c, "CoffeeMachine", -23, 24.7, 0, V(2, 2, 1.7), 3.2)
		put(f, c, "BakeryCase", -19.6, 24.7, 0, V(3.2, 2.4, 1.6), 3.2)
		shelf(f, c, "Deli", -20, 22.8)
		put(f, c, "Boxes", -23.4, 6, 100)
	end,
	Laundry = function(f, c, spot)
		for k = 0, 6 do
			put(f, c, "Washer", 10.4 - k * 2.8, 28.2, 0, V(2.7, 3.7, 2.5))
		end
		for k = 0, 3 do
			put(f, c, "Washer", 11, 7 + k * 2.8, 90, V(2.7, 3.7, 2.5))
		end
		for k = 0, 2 do
			put(f, c, "Washer", 2.6, 9.6 + k * 2.8, 90, V(2.7, 3.7, 2.5))
			put(f, c, "Washer", 0.1, 9.6 + k * 2.8, -90, V(2.7, 3.7, 2.5))
		end
		put(f, c, "Counter", -9.2, 22, 0, V(5, 3.4, 2.2))
		put(f, c, "Register", -8, 22, 180, V(1.35, 1.3, 1.6), 3.4)
		spot:SetAttribute("Home", V(-9.2, 0, 24.6))
		put(f, c, "ClothesRack", 8, 22.4, 0, V(5.4, 5.4, 2.1), 0, true)
		shelf(f, c, "LostFound", 8, 20.4)
		put(f, c, "Fridge", -11, 13, -90, V(3.2, 7, 3))
		shelf(f, c, "Vending", -8.8, 13)
	end,
	Tacos = function(f, c, spot)
		for k = -1, 1 do
			put(f, c, "Counter", k * 5, 19, 0, V(5, 3.4, 2.2))
		end
		put(f, c, "Register", -4.4, 19, 180, V(1.35, 1.3, 1.6), 3.4)
		spot:SetAttribute("Home", V(-2, 0, 22))
		shelf(f, c, "TacoTruck", 2.6, 16.6)
		put(f, c, "Fridge", 10.4, 27.6, 0, V(3.2, 7, 3))
		put(f, c, "CoffeeMachine", 6.4, 19, 0, V(2, 2, 1.7), 3.4)
		for _, s in { { 7, 5.4 }, { 7, 11 }, { 0.4, 8 } } do
			solid(f, V(3.4, 0.25, 3.4), c * at(s[1], 2.7, s[2]), rgb(150, 52, 44), M.SmoothPlastic)
			deco(f, V(0.4, 2.6, 0.4), c * at(s[1], 1.3, s[2]), STEEL, M.Metal)
			for _, x in { -2.6, 2.6 } do
				solid(f, V(1.5, 1.7, 1.5), c * at(s[1] + x, 0.85, s[2]), rgb(70, 60, 54), M.SmoothPlastic)
			end
		end
		words(deco(f, V(14, 3, 0.1), c * at(0, 9.4, 29.4), rgb(52, 34, 30), M.Wood), "TACOS   BURRITOS   AGUAS FRESCAS", rgb(240, 206, 130), Enum.Font.PermanentMarker)
	end,
	Panaderia = function(f, c, spot) -- a corner bakery: glass cases of pan dulce down a long counter
		put(f, c, "Counter", -16.5, 15, 0, V(9, 3.4, 2.2))
		put(f, c, "Register", -18.6, 15, 180, V(1.35, 1.3, 1.6), 3.4)
		spot:SetAttribute("Home", V(-16.5, 0, 18))
		for k = 0, 2 do
			put(f, c, "Counter", 18 - k * 8, 19, 0, V(8, 3.2, 2))
			for h = -1, 1, 2 do
				put(f, c, "BakeryCase", 18 - k * 8 + h * 2, 19, 0, V(3.2, 2.4, 1.6), 3.2)
			end
		end
		shelf(f, c, "Bread", 14, 16.4)
		shelf(f, c, "Bread", 4, 16.4)
		for k = 0, 2 do
			put(f, c, "Fridge", 24, 6 + k * 3.3, -90, V(3.2, 7, 3))
		end
		shelf(f, c, "Fridge", 21.4, 9.3)
		put(f, c, "Counter", -21, 24.6, 0, V(8, 3.2, 2))
		put(f, c, "CoffeeMachine", -23, 24.7, 0, V(2, 2, 1.7), 3.2)
		shelf(f, c, "Deli", -20, 22.8)
		put(f, c, "Boxes", -23.4, 6, 100)
		put(f, c, "Boxes", 22, 26, 20)
	end,
	SoulFood = function(f, c, spot) -- a counter, the kitchen behind it, a few tables by the window
		for k = -1, 1 do
			put(f, c, "Counter", k * 5 - 8, 19, 0, V(5, 3.4, 2.2))
		end
		put(f, c, "Register", -12.4, 19, 180, V(1.35, 1.3, 1.6), 3.4)
		spot:SetAttribute("Home", V(-10, 0, 22))
		shelf(f, c, "Kitchen", -6, 16.6)
		for k = 0, 2 do
			put(f, c, "Fridge", 24, 8 + k * 3.3, -90, V(3.2, 7, 3))
		end
		shelf(f, c, "Fridge", 21.4, 11.3)
		put(f, c, "CoffeeMachine", -3.6, 19, 0, V(2, 2, 1.7), 3.4)
		for _, s in { { 8, 6 }, { 16, 6 }, { 8, 13 }, { 16, 13 }, { -18, 7 } } do
			solid(f, V(3.6, 0.25, 3.6), c * at(s[1], 2.7, s[2]), rgb(196, 186, 160), M.SmoothPlastic)
			deco(f, V(0.4, 2.6, 0.4), c * at(s[1], 1.3, s[2]), STEEL, M.Metal)
			for _, x in { -2.6, 2.6 } do
				solid(f, V(1.5, 1.7, 1.5), c * at(s[1] + x, 0.85, s[2]), rgb(120, 40, 36), M.SmoothPlastic)
			end
		end
		words(deco(f, V(18, 3, 0.1), c * at(-8, 9.4, 29.4), rgb(36, 32, 30), M.Wood), "CHICKEN PLATE 11   WINGS 7   SWEET TEA 2", rgb(236, 220, 180), Enum.Font.PermanentMarker)
		put(f, c, "Boxes", 22, 26, 20)
	end,
	Barber = function(f, c, spot) -- three chairs down the wall, mirrors over the counter, chairs to wait in
		put(f, c, "Counter", 14, 22, 0, V(5, 3.4, 2.2))
		put(f, c, "Register", 15.4, 22, 180, V(1.35, 1.3, 1.6), 3.4)
		spot:SetAttribute("Home", V(14, 0, 24.6))
		solid(f, V(1.6, 0.3, 20), c * at(-23, 3, 14), rgb(78, 62, 50), M.Wood)
		for k = 0, 2 do
			local z = 7 + k * 7
			put(f, c, "BarberChair", -19, z, 90, V(2.8, 4.4, 4))
			shelf(f, c, "Haircut", -18, z)
			deco(f, V(0.2, 4, 3.4), c * at(-23.7, 6, z), rgb(150, 170, 176), M.Glass)
			for b = 0, 3 do -- clippers, combs, spray
				deco(f, V(0.24, 0.5 + b % 2 * 0.3, 0.24), c * at(-23.1, 3.5, z - 1 + b * 0.55), ({ rgb(40, 40, 44), rgb(120, 130, 134), rgb(96, 40, 36), rgb(50, 66, 84) })[b + 1], M.SmoothPlastic)
			end
		end
		for k = 0, 3 do -- the wait
			solid(f, V(2, 1.7, 2), c * at(20, 0.85, 6 + k * 2.6), rgb(40, 40, 44), M.SmoothPlastic)
			solid(f, V(0.4, 2, 2), c * at(21.2, 2.4, 6 + k * 2.6), rgb(40, 40, 44), M.SmoothPlastic)
		end
		words(deco(f, V(12, 2.6, 0.1), c * at(-2, 9.4, 29.4), rgb(30, 30, 34), M.Wood), "CUTS 15   FADES 20   LINE UPS 10", rgb(220, 220, 214), Enum.Font.Oswald)
	end,
	-- Jade Row's mini-mall units are smaller (the mall is at 0.88): about 20 wide and 26 deep
	Dumplings = function(f, c, spot) -- steamers behind the counter, two tables by the window
		for k = -1, 1 do
			put(f, c, "Counter", 2 + k * 4.6, 14, 0, V(4.6, 3.4, 2.2))
		end
		put(f, c, "Register", -2.4, 14, 180, V(1.35, 1.3, 1.6), 3.4)
		spot:SetAttribute("Home", V(0, 0, 17))
		shelf(f, c, "Noodles", 3, 11.6)
		put(f, c, "Counter", 3, 24.4, 0, V(11, 3.4, 2.2))
		for k = 0, 3 do -- bamboo steamers, stacked
			for h = 0, k % 2 + 1 do
				cyl(f, 0.5, 1.7, c * at(-1 + k * 2, 3.66 + h * 0.52, 24.4), rgb(196, 160, 104), M.Wood)
			end
		end
		put(f, c, "Fridge", -7.6, 24.2, 0, V(3.2, 7, 3))
		for _, x in { -5, 5 } do
			solid(f, V(3.4, 0.25, 3.4), c * at(x, 2.7, 5), rgb(36, 36, 38), M.SmoothPlastic)
			deco(f, V(0.4, 2.6, 0.4), c * at(x, 1.3, 5), STEEL, M.Metal)
			for _, s in { -2.4, 2.4 } do
				solid(f, V(1.4, 1.7, 1.4), c * at(x + s, 0.85, 5), rgb(150, 40, 36), M.SmoothPlastic)
			end
		end
		words(deco(f, V(13, 2.4, 0.1), c * at(2, 7.4, 26.6), rgb(120, 30, 28), M.Wood), "DUMPLINGS 6   PHO 8   MILK TEA 4", rgb(240, 206, 120), Enum.Font.Oswald)
	end,
	Boba = function(f, c, spot) -- a counter of cups and sealers, a bar along the window
		for k = 0, 1 do
			put(f, c, "Counter", -3 + k * 5, 15, 0, V(5, 3.4, 2.2))
		end
		put(f, c, "Register", -4.4, 15, 180, V(1.35, 1.3, 1.6), 3.4)
		spot:SetAttribute("Home", V(-2, 0, 18))
		shelf(f, c, "Boba", 1, 12.6)
		put(f, c, "CoffeeMachine", 1.6, 15, 0, V(2, 2, 1.7), 3.4)
		put(f, c, "Counter", 0, 24.4, 0, V(12, 3.4, 2.2))
		for k = 0, 5 do -- jars of tea and tapioca
			deco(f, V(1, 1.5, 1), c * at(-5 + k * 2, 4.15, 24.4), ({ rgb(120, 70, 36), rgb(210, 140, 70), rgb(40, 30, 26) })[k % 3 + 1], M.Glass).Transparency = 0.25
		end
		for k = 0, 2 do
			put(f, c, "Fridge", 8.2, 13 + k * 3.3, -90, V(3.2, 7, 3))
		end
		solid(f, V(16, 0.25, 1.4), c * at(0, 3.4, 2.4), rgb(214, 206, 190), M.SmoothPlastic) -- the window bar
		for k = 0, 4 do
			solid(f, V(1.3, 2.4, 1.3), c * at(-6 + k * 3, 1.2, 4.2), rgb(46, 120, 110), M.SmoothPlastic)
		end
		words(deco(f, V(12, 2.4, 0.1), c * at(0, 7.4, 26.6), rgb(236, 230, 214), M.Wood), "MILK TEA 4   THAI TEA 4   MOCHI 3", rgb(46, 110, 100), Enum.Font.Oswald)
	end,
	MiniMarket = function(f, c, spot) -- a narrow corner market: fridges at the back, one aisle, the counter by the door
		put(f, c, "Counter", -6.4, 7, 90, V(7, 3.4, 2.2))
		put(f, c, "Register", -6.4, 5.4, 90, V(1.35, 1.3, 1.6), 3.4)
		spot:SetAttribute("Home", V(-8.4, 0, 7))
		shelf(f, c, "Deli", -4.6, 9)
		for k = 0, 4 do
			put(f, c, "Fridge", 7 - k * 3.3, 25, 0, V(3.2, 7, 3))
		end
		shelf(f, c, "Fridge", 0, 22.4)
		for _, z in { 12, 17.6 } do
			put(f, c, "SnackShelf", 2 - 0.95, z, 90, V(5.2, 4.6, 1.9), 0, true)
			put(f, c, "SnackShelf", 2 + 0.95, z, -90, V(5.2, 4.6, 1.9), 0, true)
		end
		shelf(f, c, "Snacks", -0.4, 14.8)
		put(f, c, "Boxes", 8.4, 6, 80)
	end,
	Donuts = function(f, c, spot) -- a glass case of donuts on the counter, coffee behind, a bar along the window
		for k = 0, 1 do
			put(f, c, "Counter", -3 + k * 5, 14, 0, V(5, 3.4, 2.2))
		end
		put(f, c, "Register", -4.4, 14, 180, V(1.35, 1.3, 1.6), 3.4)
		spot:SetAttribute("Home", V(-2, 0, 17))
		local case = solid(f, V(4.4, 1.8, 1.8), c * at(1.6, 4.3, 14), rgb(200, 220, 220), M.Glass)
		case.Transparency = 0.55
		local tones = { rgb(176, 124, 72), rgb(214, 150, 170), rgb(70, 46, 34), rgb(226, 206, 160) }
		for row = 0, 1 do
			for k = 0, 3 do -- the donuts inside, two trays
				local d = deco(f, V(0.35, 0.8, 0.8), c * at(0.3 + k * 0.9, 3.75 + row * 0.8, 14 - 0.3 + row * 0.4) * CFrame.Angles(0, 0, math.pi / 2), tones[(k + row) % 4 + 1], M.SmoothPlastic)
				d.Shape = Enum.PartType.Cylinder
			end
		end
		shelf(f, c, "Donuts", 1, 11.6)
		put(f, c, "Counter", 0, 24.4, 0, V(12, 3.4, 2.2))
		put(f, c, "CoffeeMachine", -2, 24.4, 0, V(2, 2, 1.7), 3.4)
		put(f, c, "CoffeeMachine", 2, 24.4, 0, V(2, 2, 1.7), 3.4)
		put(f, c, "Fridge", 8.2, 22, -90, V(3.2, 7, 3))
		solid(f, V(16, 0.25, 1.4), c * at(0, 3.4, 2.4), rgb(214, 206, 190), M.SmoothPlastic) -- the window bar
		for k = 0, 4 do
			solid(f, V(1.3, 2.4, 1.3), c * at(-6 + k * 3, 1.2, 4.2), rgb(150, 44, 40), M.SmoothPlastic)
		end
		words(deco(f, V(12, 2.4, 0.1), c * at(0, 7.4, 26.6), rgb(236, 226, 206), M.Wood), "DONUTS 2   COFFEE 2", rgb(150, 44, 40), Enum.Font.Oswald)
	end,
	Pawn = function(f, c, spot) -- glass cases of chains across the room, pawned things on the back wall
		for k = -1, 1 do
			put(f, c, "JewelCase", k * 4.8, 14, 0, V(4.6, 3.6, 2.3))
		end
		put(f, c, "Register", -6.6, 14, 180, V(1.35, 1.3, 1.6), 3.6)
		spot:SetAttribute("Home", V(-4, 0, 17))
		shelf(f, c, "Jewelry", 0, 11.8)
		for k = -1, 1 do
			put(f, c, "GadgetWall", k * 6.6, 25.6, 0, V(6, 6, 0.9), 2)
		end
		put(f, c, "GadgetWall", 9.6, 8, 90, V(6, 6, 0.9), 1.4)
		shelf(f, c, "Pawned", 7.6, 8)
		put(f, c, "Boxes", -8.6, 22, 60)
		words(deco(f, V(10, 2, 0.1), c * at(0, 8.6, 26.6), rgb(30, 30, 32), M.Wood), "WE BUY GOLD", rgb(226, 190, 90), Enum.Font.Oswald)
	end,
	Phones = function(f, c, spot)
		for k = -1, 1 do
			put(f, c, "JewelCase", k * 5, 17, 0, V(4.6, 3.6, 2.3))
			put(f, c, "GadgetWall", k * 6.6, 29, 0, V(6, 6, 0.9), 2)
		end
		put(f, c, "Register", -4.4, 17, 180, V(1.35, 1.3, 1.6), 3.6)
		spot:SetAttribute("Home", V(-4.4, 0, 20))
		put(f, c, "GadgetWall", 11.6, 9, 90, V(6, 6, 0.9), 1.4)
		shelf(f, c, "Gadgets", 9.6, 9)
		put(f, c, "Boxes", 10.6, 24, 60)
	end,
}

-- glass = { middle of the window, how wide it is, middle of the door }: the kit's fronts aren't like the old ones
local function shop(folder, where, name, cf, width, glass, fill, chain)
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local spot = deco(folder, V(1, 1, 1), cf, DARK)
	spot.Name, spot.Transparency = name, 1
	for key, value in { Name = name, Width = width, Chain = chain or false, Floor = CURB, Kit = true, Glass = glass[1], GlassWide = glass[2], Door = glass[3] } do
		spot:SetAttribute(key, value)
	end
	local inside = Instance.new("Folder")
	inside.Name, inside.Parent = "Inside", spot
	FILL[fill](inside, cf * at(0, CURB, 0), spot)
	local best, far
	for _, p in where:GetDescendants() do
		if p:IsA("BasePart") and p.Material == M.Glass and p.CanCollide and p.Name ~= "Slab" and math.max(p.Size.X, p.Size.Z) > 10 then
			local away = (p.Position - (cf * at(glass[1], 5.6, 0)).Position).Magnitude
			if not best or away < far then
				best, far = p, away
			end
		end
	end
	best.Name, best.CanQuery = "ShopGlass", false -- Server.Shops breaks it
	open(where)
	return ("%s glass %.1f off"):format(name, far)
end

F.FILL, F.shop, F.emptyKit = FILL, shop, function(store) -- for other districts' kit corner stores
	for _, p in store.Inside:GetDescendants() do
		if p:IsA("MeshPart") then
			p:Destroy()
		end
	end
end

function F.shops()
	local folder, city = workspace.Shops, workspace.City
	local store = city.NE_EsquinaCourts.EsquinaMarket
	for _, p in store.Inside:GetDescendants() do -- the kit's own furniture goes, ours comes in
		if p:IsA("MeshPart") then
			p:Destroy()
		end
	end
	local said = { shop(folder, store.Store, "La Esquina Market", STORE * at(0, 0, -14), 52.5, { 14, 13, 0 }, "Market") }
	local mall = city.E_PalmeraPlaza.PalmeraPlaza
	local function front(i) -- the kit is mirrored
		return MALL * at(48 - 26 * (i - 0.5), 0, -15.75)
	end
	for i, s in { { "Palmera Laundromat", "Laundry" }, { "Taco Spot", "Tacos" }, { "Palmera Phone Repair", "Phones" } } do
		local unit = mall["Unit" .. i]
		for _, p in unit:GetChildren() do
			local z = p:IsA("BasePart") and MALL:PointToObjectSpace(p.Position).Z
			if z and z > -14 and z < 14.8 and p.Position.Y < CURB + 11.4 then
				p:Destroy()
			end
		end
		table.insert(said, shop(folder, unit, s[1], front(i), 26, { 2.6, 14.4, -8.2 }, s[2], i == 3))
	end
	-- the check casher never opened up again
	local unit, c = mall.Unit4, front(4)
	if not unit:FindFirstChild("Gate") then
		solid(unit, V(23.4, 9.6, 0.3), c * at(0, CURB + 4.9, -0.9), rgb(138, 136, 130), M.Metal).Name = "Gate"
		for y = 0.9, 9.2, 0.9 do
			deco(unit, V(23.4, 0.14, 0.44), c * at(0, CURB + y, -0.9), rgb(104, 102, 98), M.Metal)
		end
		T.scrawl(unit, c * at(0, CURB - 0.4, -0.7), 22, 3)
	end
	return table.concat(said, "; ")
end

-- (Retired, Round 89: Downtown is built, and DowntownBuilder D.far() takes this away and draws the real
-- buildings from far off instead. Kept for the record; don't run it again.)
-- Downtown, from far away: shapes in the smog where it's going to be (docs/MAP.md). By day they
-- have rows of dark windows, at night some are lit (tag "SkyWindows", Client.CityLights).
local FAR_WINDOWS, FAR_LIGHTS = "rbxassetid://121459613550688", "rbxassetid://78328967013213"
function F.skyline()
	local edge = workspace.City.Edge
	for _, p in edge:GetDescendants() do -- the first fake skyline stood right behind the freeway
		if p:IsA("BasePart") and (p.Parent == edge or p.Parent == edge:FindFirstChild("Far")) and p.Name ~= "MapEdge" and p.Size.Y > 30 and p.Position.X > 300 then
			p:Destroy()
		end
	end
	return stage("Skyline", function(f)
		local m = model(f, "Far")
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		for i = 1, 22 do
			local x, z = rng:NextNumber(120, 620), -rng:NextNumber(620, 940)
			local h = rng:NextNumber(90, 210) * (i % 5 == 0 and 1.45 or 1)
			local w, d = rng:NextNumber(30, 54), rng:NextNumber(30, 54)
			local tone = ({ rgb(132, 128, 132), rgb(150, 140, 132), rgb(116, 122, 134) })[i % 3 + 1]
			for k, s in { { 1, h }, { 0.7, h * 1.12 }, { 0.16, h * 1.25 } } do
				local p = ghost(solid(m, V(w * s[1], s[2], d * s[1]), at(x, s[2] / 2 - 2, z), tone, M.SmoothPlastic))
				for _, face in k < 3 and { Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } or {} do
					local t = Instance.new("Texture")
					t.Texture, t.Face, t.StudsPerTileU, t.StudsPerTileV, t.Parent = FAR_WINDOWS, face, 32, 64, p
					if k == 1 and face ~= Enum.NormalId.Right then
						local gui = Instance.new("SurfaceGui")
						gui.Name, gui.Face, gui.LightInfluence, gui.Brightness, gui.MaxDistance, gui.Enabled = "Lights", face, 0, 1.4, 0, false
						gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 4
						local lit = Instance.new("ImageLabel")
						lit.Image, lit.BackgroundTransparency, lit.Size = FAR_LIGHTS, 1, UDim2.fromScale(1, 1)
						lit.ScaleType, lit.TileSize, lit.Parent = Enum.ScaleType.Tile, UDim2.fromOffset(128, 256), gui
						gui.Parent = p
						CollectionService:AddTag(gui, "SkyWindows")
					end
				end
			end
		end
	end)
end
-- The west column (Round 33): three of the old square blocks across Rust St, x -332 to -228,
-- and Kingsdale Ave behind them at x -350, the first street of Kingsdale (docs/MAP.md).
local WEST_EDGE = -381 -- nobody gets past this until Kingsdale is there
local DIRT = rgb(128, 110, 80)

local function tire(f, cf, standing, loose) -- one old tire. cf = its middle
	local p = cyl(f, 0.95, 2.7, standing and cf * CFrame.Angles(0, 0, -pi / 2) or cf, rgb(30, 29, 28), M.SmoothPlastic)
	if loose then
		ghost(p)
	end
	return p
end
local function tires(f, cf, n) -- a stack, lying flat. cf = on the ground
	for k = 1, n do
		tire(f, cf * at(rng:NextNumber(-0.15, 0.15), 0.48 + (k - 1) * 0.95, rng:NextNumber(-0.15, 0.15)))
	end
end
local function pile(f, cf, n) -- thrown in a heap
	for _ = 1, n do
		local standing = rng:NextNumber() < 0.4
		tire(f, cf * at(rng:NextNumber(-4, 4), standing and 1.35 or rng:NextNumber(0.48, 1.6), rng:NextNumber(-3, 3)) * turn(rng:NextNumber(0, 6)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), 0, 0), standing, true)
	end
end

-- Rust St Llantas: a block garage with three roll-up doors. c = ground in the middle, the doors face -Z.
local function tireShop(f, c)
	local W, D, H, O = 60, 30, 19, 14 -- O = how high the doors are: a box truck has to fit
	local m = model(f, "TireShop")
	m:SetAttribute("Tall", true)
	local wall, red = rgb(190, 184, 172), rgb(156, 44, 36)
	solid(m, V(W, H, 0.8), c * at(0, H / 2, D / 2 - 0.4), wall, M.Concrete)
	for _, s in { -1, 1 } do
		solid(m, V(0.8, H, D), c * at(s * (W / 2 - 0.4), H / 2, 0), wall, M.Concrete)
		T.scrawl(f, c * at(s * W / 2, 0, 0) * turn(-s * pi / 2), D, 3)
		T.grime(m:GetChildren()[#m:GetChildren()], 0.35)
	end
	T.scrawl(f, c * at(0, 0, D / 2) * turn(pi), W, 4)
	solid(m, V(W, 0.8, D), c * at(0, H + 0.4, 0), rgb(92, 88, 84), M.Concrete)
	solid(m, V(W, H - O, 0.8), c * at(0, (H + O) / 2, -D / 2 + 0.4), wall, M.Concrete)
	deco(m, V(W + 0.4, 0.5, 1.3), c * at(0, H + 0.9, -D / 2 + 0.4), rgb(150, 144, 136), M.Concrete)
	for i = 0, 3 do
		local x = -W / 2 + 1.875 + i * 18.75
		solid(m, V(3.75, O, 0.8), c * at(x, O / 2, -D / 2 + 0.4), wall, M.Concrete)
		deco(m, V(3.85, 2.6, 0.12), c * at(x, 1.3, -D / 2 - 0.03), red, M.Concrete)
	end
	deco(m, V(W - 1.6, 0.05, D - 1.6), c * at(0, 0.03, 0), rgb(62, 58, 54), M.Concrete).Transparency = 0.35 -- oil
	for _, x in { -18.75, 0, 18.75 } do -- three bays, all rolled up: the job's car, players' cars, customers
		deco(m, V(15, 1.4, 1.4), c * at(x, O - 0.2, -D / 2 + 1.3), rgb(120, 116, 110), M.CorrodedMetal)
		T.wallLamp(m, c * at(x, O + 0.8, -D / 2 - 0.5))
	end
	for _, x in { -12, 12 } do -- tubes inside, on by day too
		local tube = deco(m, V(7, 0.3, 0.6), c * at(x, H - 0.6, 0), rgb(226, 232, 222), M.Neon)
		local low = Instance.new("Attachment")
		low.Position, low.Parent = V(0, -3, 0), tube
		local light = Instance.new("PointLight")
		light.Range, light.Brightness, light.Color, light.Parent = 18, 0.6, rgb(236, 240, 226), low
	end
	prop(m, "EngineHoist", c * at(-16.75, 0, 6) * turn(0.5), nil, true)
	prop(m, "ToolChest", c * at(-27, 0, 4) * turn(pi / 2), nil, true)
	prop(m, "ToolChest", c * at(-6, 0, 13.4) * turn(pi), nil, true)
	T.car(f, at(-297, CURB, -130) * turn(0.3)) -- out back in the yard: the bays stay empty (Server.Mechanic, Server.Traffic), the south one has the job's car
	for k = 0, 9 do -- the racks along the back
		tires(f, c * at(-27 + k * 3, 0, D / 2 - 2.2), rng:NextInteger(3, 7))
	end
	for _, x in { -37.7, -34.6, -31.5, 28.4, 31.5 } do -- and out front, at the two ends: never in front of a bay
		tires(f, c * at(x, 0, -D / 2 - 3.5), rng:NextInteger(2, 6))
	end
	-- the sign: painted, by hand, a long time ago
	local board = deco(m, V(34, 3.4, 0.25), c * at(-4, O + 2.4, -D / 2 - 0.15), rgb(164, 42, 34), M.Wood)
	words(board, "LLANTAS   TIRES", rgb(240, 204, 86), Enum.Font.Oswald)
	local small = deco(m, V(15, 2.4, 0.2), c * at(21, O + 2.4, -D / 2 - 0.15), rgb(222, 212, 190), M.Wood)
	words(small, "MECÁNICO  AUTO REPAIR", rgb(150, 40, 32), Enum.Font.Oswald)
	-- a tower of tires by the street, the top one painted
	local tower = c * at(-27, 0, -D / 2 - 12)
	tires(f, tower, 8)
	tire(f, tower * at(0, 8.1, 0)).Color = rgb(214, 172, 50)
	prop(m, "RoofHVAC", c * at(12, H + 0.8, 5), nil, true)
	return m
end

-- The garage that stands there now, made 4 studs taller where it is (Dec 19: a box truck didn't fit).
function F.tallGarage()
	local shop = workspace.City:FindFirstChild("TireShop", true)
	if not shop or shop:GetAttribute("Tall") then
		return "already tall"
	end
	shop:SetAttribute("Tall", true)
	local done = {}
	for _, part in shop:GetDescendants() do
		if part:IsA("BasePart") and not done[part] then
			done[part] = true
			local y = part.Position.Y - CURB
			if part.Parent == shop and part:IsA("Part") and (math.abs(part.Size.Y - 15) < 0.1 or math.abs(part.Size.Y - 10) < 0.1) then
				part.Size += V(0, 4, 0) -- walls and the posts between the doors grow
				part.CFrame += V(0, 2, 0)
			elseif y > 9 then -- everything on top of them goes up
				part.CFrame += V(0, 4, 0)
			end
		end
	end
	return "raised"
end

function F.west()
	local edge = workspace.City.Edge
	for _, t in edge:GetChildren() do -- the office towers that stood here
		if t.Name == "Tower" then
			local p = t:GetBoundingBox().Position
			if p.X < -250 and math.abs(p.Z) < 200 then
				t:Destroy()
			end
		end
	end
	return stage("W_RustWest", function(f)
		-- Tire Row: Rust St Llantas and its yard
		lot(f, 84, 84, at(-280, CURB, -140), rgb(150, 146, 140), M.Asphalt)
		tireShop(f, at(-262, CURB, -140) * EAST)
		for _, s in { { V(-322, CURB, -182), V(-322, CURB, -150) }, { V(-322, CURB, -134), V(-322, CURB, -98) }, { V(-322, CURB, -182), V(-277, CURB, -182) }, { V(-322, CURB, -98), V(-277, CURB, -98) } } do
			T.fence(f, s[1], s[2], 8)
		end
		prop(f, "Wreck", at(-306, CURB, -168) * turn(0.4), nil, true)
		prop(f, "Wreck", at(-292, CURB, -112) * turn(2.9), nil, true)
		T.car(f, at(-310, CURB, -118) * turn(-0.2))
		prop(f, "EngineHoist", at(-298, CURB, -150) * turn(1.2), nil, true)
		pile(f, at(-312, CURB, -142), 14)
		pile(f, at(-288, CURB, -176), 9)
		T.junk(f, at(-316, CURB, -104) * turn(1))
		T.dumpster(f, at(-318, CURB, -176) * turn(pi / 2))
		T.car(f, at(-246, CURB, -103) * turn(pi / 2 + 0.1))
		-- Las Palmas: courtyard apartments with a dirt front yard and parking out back
		lot(f, 26, 84, at(-251, CURB, 0), DIRT, M.Ground)
		local apts = shut(Kit.place("Apartments", f, CFrame.new(), 3))
		apts:ScaleTo(0.88)
		apts:PivotTo(at(-286, CURB, 0) * EAST)
		apts.Name = "LasPalmas"
		T.lowWall(f, V(-239, CURB, -42), V(-239, CURB, -5), 2.6, rgb(206, 178, 140), M.Plaster)
		T.lowWall(f, V(-239, CURB, 5), V(-239, CURB, 42), 2.6, rgb(206, 178, 140), M.Plaster)
		local sign = deco(f, V(13, 2.4, 0.4), at(-238.6, CURB + 4.2, -12) * EAST, rgb(58, 92, 84), M.Wood)
		words(sign, "LAS PALMAS", rgb(232, 214, 168), Enum.Font.Oswald)
		for _, y in { -1, 1 } do
			solid(f, V(0.4, 4, 0.4), at(-238.6, CURB + 2, -12 + y * 6), rgb(70, 66, 62), M.Metal)
		end
		T.palm(f, at(-247, CURB, -30), 34)
		T.palm(f, at(-247, CURB, 27), 27)
		prop(f, "Couch", at(-250, CURB, 14) * turn(-pi / 2 + 0.2), 1.1, true)
		prop(f, "Cart", at(-244, CURB, 34) * turn(2), 1.1, true)
		prop(f, "Mattress", at(-256, CURB, -40) * turn(0.3), nil, true)
		for k = 1, 6 do
			prop(f, "Bush", at(-252 + rng:NextNumber(-8, 8), CURB, -36 + k * 12) * turn(k), rng:NextNumber(0.35, 0.7)).CastShadow = false
		end
		for _, z in { -34, -14, 10, 32 } do
			T.car(f, at(-315, CURB, z) * turn(rng:NextNumber() < 0.5 and 0 or pi))
		end
		T.dumpster(f, at(-318, CURB, 43) * turn(pi / 2), rgb(44, 62, 96))
		-- Cypress Row: four small bungalows, back to back
		lot(f, 84, 84, at(-280, CURB, 140), DIRT, M.Ground)
		for _, h in { { -306, 124.2, NORTH, 2, "2207" }, { -254, 124.2, NORTH, 3, "2223" }, { -302, 155.8, SOUTH, 4, "2210" }, { -258, 155.8, SOUTH, 1, "2226" } } do
			local m = shut(Kit.place("Bungalow", f, CFrame.new(), h[4], { Yard = true }))
			m:ScaleTo(SMALL)
			m:PivotTo(at(h[1], CURB, h[2]) * h[3])
			local plate = m.Porch.HouseNumber
			plate:FindFirstChildOfClass("SurfaceGui"):Destroy()
			words(plate, h[5], rgb(226, 206, 160), Enum.Font.Oswald)
			local front = h[3] == NORTH and 98.6 or 181.4
			T.fence(f, V(h[1] - 22, CURB, front), V(h[1] - 2.4, CURB, front), 4.2)
			T.fence(f, V(h[1] + 2.4, CURB, front), V(h[1] + 22, CURB, front), 4.2)
			T.junk(f, at(h[1] + (h[1] < -280 and -14 or 14), CURB, h[2] + (h[3] == NORTH and -14 or 14)) * turn(h[2]))
			T.trashCan(f, at(h[1] + 6, CURB, front + (h[3] == NORTH and -1.6 or 1.6)))
		end
		T.fence(f, V(-322, CURB, 140), V(-238, CURB, 140), 6)
		T.car(f, at(-280, CURB, 108) * turn(0.03))
		prop(f, "Wreck", at(-280, CURB, 171) * turn(pi + 0.08), nil, true)
		T.plantedTree(f, at(-280, CURB, 130), "Laurel", 0.9)
		prop(f, "Couch", at(-236, CURB, 166) * turn(-pi / 2), 1.1, true)
		-- the sidewalks, the light and the wires
		for _, z in { -140, 0, 140 } do
			curbSide(f, at(-227.8, CURB, z) * EAST, 100)
			curbSide(f, at(-332.2, CURB, z) * WEST, 100)
			curbSide(f, at(-280, CURB, z - 52.2) * NORTH, 100)
			curbSide(f, at(-280, CURB, z + 52.2) * SOUTH, 100)
		end
		poles(f, { V(-231.2, CURB, -186), V(-231.2, CURB, -100), V(-231.2, CURB, -42), V(-231.2, CURB, 42), V(-231.2, CURB, 98), V(-231.2, CURB, 184) }, turn(0))
		for i, z in { -176, -20, 32, 116, 178 } do
			deco(f, V(3.4, 0.08, 3.4), at(-231, CURB, z), rgb(94, 74, 54), M.Ground)
			T.palm(f, at(-231, CURB, z), i % 2 == 0 and 26 or 33)
		end
		for _, z in { -150, -24, 24, 128, 166 } do
			T.car(f, at(-224, 0, z) * turn(pi))
		end
		T.hydrant(f, at(-232, CURB, 62))
		T.busStop(f, at(-230.4, CURB, -40) * turn(pi / 2))
	end)
end

-- Kingsdale Ave: the street behind the west column, with a fence and low far shapes behind it from
-- before Kingsdale was built. KingsdaleBuilder K.ground() takes those away again: run it after this.
function F.kingsdale()
	local edge = workspace.City.Edge
	for _, p in edge:GetDescendants() do
		if p:IsA("BasePart") then
			if p.Name == "MapEdge" then
				if p.Position.X < -300 then
					p.CFrame += V(WEST_EDGE - p.Position.X, 0, 0)
				elseif math.abs(p.Position.Z) > 300 and p.Position.X - p.Size.X / 2 > WEST_EDGE then
					local high = p.Position.X + p.Size.X / 2
					p.Size = V(high - WEST_EDGE, p.Size.Y, p.Size.Z)
					p.CFrame += V((high + WEST_EDGE) / 2 - p.Position.X, 0, 0)
				end
			elseif p.Parent == edge and math.abs(p.Position.X + 333.5) < 1.5 and math.abs(p.Position.Z) < 300 then
				p:Destroy() -- ROAD CLOSED, where the streets now go on to Kingsdale Ave
			end
		end
	end
	return stage("W_KingsdaleAve", function(f)
		local road = workspace.City.Roads.Asphalt:Clone()
		road.Size = V(32, 4, 676)
		road.CFrame = at(-354, -2, 0)
		road.Parent = f
		for _, s in { { -338, -228 }, { -192, -88 }, { -52, 52 }, { 88, 192 }, { 228, 338 } } do
			for _, dx in { -0.45, 0.45 } do
				paint(f, V(0.32, 0.05, s[2] - s[1]), at(-350 + dx, 0.03, (s[1] + s[2]) / 2), rgb(206, 166, 58), 0.25)
			end
		end
		picture(solid(f, V(9, CURB, 676), at(-372.6, CURB / 2, 0), rgb(134, 130, 123), M.Concrete), "GroundGrime", Enum.NormalId.Top, 47, 47, 0)
		solid(f, V(0.9, CURB + 0.02, 676), at(-368.4, CURB / 2, 0), rgb(178, 175, 168), M.Concrete)
		for z = -338, 254, 84.5 do
			T.fence(f, V(-376.6, CURB, z), V(-376.6, CURB, z + 84.5), 9)
		end
		for _, s in { { -300, 70 }, { -150, 90 }, { 10, 60 }, { 150, 80 }, { 280, 50 } } do -- green screen, torn and tagged
			local screen = deco(f, V(0.08, 6.6, s[2]), at(-376.4, CURB + 4.4, s[1]), rgb(52, 70, 58), M.Fabric)
			screen.Transparency = 0.08
			T.scrawl(f, at(-376.3, CURB, s[1]) * EAST, s[2], 2)
		end
		for z = -330, 300, 85 do
			T.weeds(f, at(-376, CURB, z + 40) * EAST, 80)
		end
		for _, z in { -290, -150, -10, 130, 270 } do
			T.streetLamp(f, at(-371, CURB, z) * EAST)
		end
		for _, z in { -250, -110, 34, 166, 300 } do
			T.car(f, at(-363.4, 0, z) * turn(0))
		end
		-- ROAD CLOSED at both ends, the same barriers as the other streets
		for _, p in edge:GetChildren() do
			if p:IsA("BasePart") and p.Position.X > -224 and p.Position.X < -196 and math.abs(math.abs(p.Position.Z) - 333.5) < 1.5 then
				local copy = p:Clone()
				copy.CFrame += V(-140, 0, 0)
				copy.Parent = f
			end
		end
		-- Kingsdale, far off: rooftops, a church and palms in the haze
		local far = model(f, "Far")
		far.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local tones = { rgb(176, 158, 136), rgb(160, 150, 142), rgb(184, 150, 122), rgb(150, 156, 146), rgb(196, 182, 158) }
		for i = 1, 30 do
			local w, d, h = rng:NextNumber(22, 42), rng:NextNumber(20, 36), rng:NextNumber(10, i % 6 == 0 and 34 or 22)
			local x, z = -rng:NextNumber(404, 660), rng:NextNumber(-330, 330)
			local p = ghost(solid(far, V(w, h, d), at(x, h / 2, z) * turn(rng:NextNumber(-0.05, 0.05)), tones[i % #tones + 1], M.Plaster))
			picture(p, "WallGrime", Enum.NormalId.Right, 30, 30, 0.2)
			ghost(solid(far, V(w + 1, 0.8, d + 1), p.CFrame * at(0, h / 2 + 0.4, 0), rgb(96, 90, 86), M.Concrete))
		end
		local church = at(-452, 0, -64)
		ghost(solid(far, V(30, 24, 46), church * at(0, 12, 0), rgb(214, 204, 186), M.Plaster))
		ghost(solid(far, V(10, 46, 10), church * at(0, 23, -28), rgb(214, 204, 186), M.Plaster))
		ghost(solid(far, V(0.8, 7, 0.8), church * at(0, 49.5, -28), rgb(60, 56, 52), M.Metal))
		ghost(solid(far, V(4, 0.8, 0.8), church * at(0, 51, -28), rgb(60, 56, 52), M.Metal))
		for _ = 1, 14 do
			T.palm(far, at(-rng:NextNumber(396, 640), 0, rng:NextNumber(-330, 330)), rng:NextNumber(28, 44))
		end
	end)
end

-- The north row ---------------------------------------------------------------------------
-- Four blocks along the north side of Calle Ceniza, the deep one at Palmera, and Sereno St behind
-- them: the north edge of The Flats until Downtown is built.
local NORTH_EDGE = -381

local function stack(f, c, n) -- wrecks piled up in the yard
	local y = 0
	for _ = 1, n do
		local w = prop(f, "Wreck", c * at(0, y, 0) * turn(rng:NextNumber(-0.25, 0.25)), nil, true)
		y += (w:IsA("Model") and w:GetExtentsSize().Y or w.Size.Y) * 0.9
	end
end

local function board(f, size, cf, color, text, ink, font) -- a painted sign on two posts
	local b = deco(f, size, cf, color, M.Wood)
	words(b, text, ink, font or Enum.Font.Oswald)
	for _, s in { -1, 1 } do
		local thick = size.Y > 8 and 1.4 or 0.4 -- a billboard needs real posts
		solid(f, V(thick, cf.Y - CURB, thick), cf * at(s * (size.X / 2 - 1 - thick), -(cf.Y - CURB) / 2, 0.4 + thick / 2), rgb(70, 66, 62), M.Metal)
	end
	return b
end

function F.north()
	local city = workspace.City
	for _, t in city.Edge:GetChildren() do
		if t.Name == "Tower" then
			local p = t:GetBoundingBox().Position
			if p.Z < -250 and p.X > -350 and p.X < 400 then
				t:Destroy()
			end
		elseif t:IsA("BasePart") and math.abs(t.Position.Z + 333.5) < 1.5 and t.Size.Y < 10 then
			t:Destroy() -- ROAD CLOSED, where the streets now go on to Sereno St
		end
	end
	local kings = city:FindFirstChild("W_KingsdaleAve")
	for _, p in kings and kings:GetChildren() or {} do
		if p:IsA("BasePart") and math.abs(p.Position.Z + 333.5) < 1.5 and p.Size.Y < 10 then
			p:Destroy()
		end
	end
	for _, m in city.Roads:GetChildren() do
		if m.Name == "Block" then
			local p = m:GetBoundingBox().Position
			if p.X > 200 and p.Z < -250 then
				m:Destroy()
			end
		end
	end
	for _, w in city.Edge:GetDescendants() do
		if w.Name == "MapEdge" then
			local p = w.Position
			if p.Z < -300 then
				w.Size = V(EDGE - NORTH_EDGE + 8, 220, 4)
				w.CFrame = CFrame.new((EDGE + NORTH_EDGE) / 2, 108, NORTH_EDGE) * w.CFrame.Rotation
			elseif math.abs(p.Z) < 100 then -- the west and east walls reach up to the new one
				local south = p.Z + w.Size.X / 2
				w.Size = V(south - NORTH_EDGE, 220, 4)
				w.CFrame = CFrame.new(p.X, 108, (south + NORTH_EDGE) / 2) * w.CFrame.Rotation
			end
		end
	end
	local a = stage("N_CenizaNorth", function(f)
		slab(f, -280)
		-- Paloma Yard: auto salvage behind chain-link
		lot(f, 84, 84, at(-280, CURB, -280), rgb(136, 124, 106), M.Ground)
		for _, s in { { -322, -322, -238, -322 }, { -322, -322, -322, -238 }, { -238, -322, -238, -292 }, { -238, -268, -238, -238 }, { -322, -238, -238, -238 } } do
			T.fence(f, V(s[1], CURB, s[2]), V(s[3], CURB, s[4]), 9)
		end
		for i, s in { { -312, -312, 3 }, { -298, -312, 2 }, { -284, -312, 3 }, { -270, -312, 1 }, { -312, -296, 2 }, { -298, -296, 1 }, { -312, -276, 2 }, { -286, -270, 1 }, { -262, -312, 2 } } do
			stack(f, at(s[1], CURB, s[2]) * turn(i % 2 == 0 and pi / 2 or -pi / 2), s[3])
		end
		pile(f, at(-300, CURB, -252), 12)
		pile(f, at(-316, CURB, -258), 7)
		prop(f, "EngineHoist", at(-270, CURB, -286) * turn(0.6), nil, true)
		T.junk(f, at(-290, CURB, -246) * turn(2))
		T.dumpster(f, at(-316, CURB, -244) * turn(pi / 2))
		local shack = model(f, "Office")
		local tin = rgb(124, 118, 108)
		solid(shack, V(16, 9, 11), at(-254, CURB + 4.5, -252), tin, M.Metal)
		solid(shack, V(17.4, 0.5, 12.4), at(-254, CURB + 9.2, -252) * CFrame.Angles(0.05, 0, 0), rgb(92, 86, 80), M.Metal)
		deco(shack, V(3.6, 7, 0.2), at(-249, CURB + 3.5, -246.4), rgb(70, 74, 70), M.Metal)
		deco(shack, V(5, 3, 0.2), at(-257, CURB + 5, -246.4), rgb(30, 34, 38), M.Glass)
		for k = -2, 2 do
			deco(shack, V(0.15, 3.2, 0.15), at(-257 + k, CURB + 5, -246.2), rgb(46, 42, 40), M.Metal)
		end
		picture(deco(shack, V(16.1, 9.1, 11.1), at(-254, CURB + 4.5, -252), tin), "WallGrime", Enum.NormalId.Front, 20, 20, 0.2).Transparency = 1
		T.car(f, at(-256, CURB, -270) * turn(0.1))
		board(f, V(26, 5, 0.4), at(-280, CURB + 10, -237.2) * SOUTH, rgb(196, 184, 156), "PALOMA AUTO SALVAGE", rgb(150, 40, 32))
		local small = deco(f, V(14, 2.6, 0.2), at(-294, CURB + 4, -237.6) * SOUTH, rgb(222, 206, 160), M.Wood)
		words(small, "WE BUY JUNK CARS", rgb(40, 38, 36), Enum.Font.Oswald)
		-- Ceniza Courts: apartments with a dirt front yard on Calle Ceniza and parking out back
		lot(f, 84, 26, at(-140, CURB, -251), DIRT, M.Ground)
		local apts = shut(Kit.place("Apartments", f, CFrame.new(), 1))
		apts:ScaleTo(0.88)
		apts:PivotTo(COURTS)
		apts.Name = "CenizaCourts"
		T.lowWall(f, V(-182, CURB, -239), V(-145, CURB, -239), 2.6, rgb(198, 170, 132), M.Plaster)
		T.lowWall(f, V(-135, CURB, -239), V(-98, CURB, -239), 2.6, rgb(198, 170, 132), M.Plaster)
		local sign = deco(f, V(15, 2.4, 0.4), at(-124, CURB + 4.2, -238.6) * SOUTH, rgb(110, 52, 44), M.Wood)
		words(sign, "CENIZA COURTS", rgb(232, 214, 168), Enum.Font.Oswald)
		for _, x in { -6, 6 } do
			solid(f, V(0.4, 4, 0.4), at(-124 + x, CURB + 2, -238.6), rgb(70, 66, 62), M.Metal)
		end
		T.palm(f, at(-172, CURB, -246), 31)
		T.palm(f, at(-108, CURB, -247), 36)
		prop(f, "Mattress", at(-160, CURB, -244) * turn(1.4), nil, true)
		prop(f, "Cart", at(-116, CURB, -256) * turn(0.6), 1.1, true)
		for k = 1, 6 do
			prop(f, "Bush", at(-176 + k * 12, CURB, -252 + rng:NextNumber(-6, 6)) * turn(k), rng:NextNumber(0.35, 0.7)).CastShadow = false
		end
		for _, x in { -172, -150, -124, -104 } do
			T.car(f, at(x, CURB, -318) * turn(pi / 2 + (rng:NextNumber() < 0.5 and 0 or pi)))
		end
		T.dumpster(f, at(-186, CURB, -320) * turn(0), rgb(44, 62, 96))
		-- Ceniza Strip: four little shops and a parking lot that's mostly cracks
		lot(f, 96, 60, at(0, CURB, -262), rgb(160, 156, 150), M.Asphalt)
		local mall = Kit.place("StripMall", f, CFrame.new(), 3)
		mall:ScaleTo(0.88)
		mall:PivotTo(at(0, CURB, -315.3) * SOUTH)
		mall.Name = "CenizaStrip"
		for i = 0, 6 do
			stall(f, at(-38 + i * 12.6, CURB, -282))
		end
		T.car(f, at(-25.4, CURB, -283) * turn(pi + 0.04))
		T.car(f, at(13.4, CURB, -283) * turn(pi - 0.05))
		T.car(f, at(-6, CURB, -252) * turn(pi / 2 + 0.1))
		prop(f, "Cart", at(28, CURB, -268) * turn(2.2), 1.1, true)
		for i = 0, 3 do
			deco(f, V(4, 0.03, 5), at(-32 + i * 22, CURB + 0.12, -283), rgb(84, 80, 78), M.Asphalt).Transparency = 0.3
		end
		for _, run in { { -48, -14 }, { 14, 48 } } do
			T.lowWall(f, V(run[1], CURB, -239), V(run[2], CURB, -239), 2, rgb(206, 178, 140), M.Plaster)
		end
		T.streetLamp(f, at(-44, CURB, -262) * turn(0))
		-- Ash Terrace: four small bungalows, back to back
		lot(f, 84, 84, at(140, CURB, -280), DIRT, M.Ground)
		for _, h in TERRACE do
			local m = shut(Kit.place("Bungalow", f, CFrame.new(), h[4], { Yard = true }))
			m:ScaleTo(SMALL)
			m:PivotTo(at(h[1], CURB, h[2]) * h[3])
			local plate = m.Porch.HouseNumber
			plate:FindFirstChildOfClass("SurfaceGui"):Destroy()
			words(plate, h[5]:match("%d+"), rgb(226, 206, 160), Enum.Font.Oswald)
			local front = h[3] == SOUTH and -238.6 or -321.4
			T.fence(f, V(h[1] - 22, CURB, front), V(h[1] - 2.4, CURB, front), 4.2)
			T.fence(f, V(h[1] + 2.4, CURB, front), V(h[1] + 22, CURB, front), 4.2)
			T.junk(f, at(h[1] + (h[1] < 140 and -14 or 14), CURB, h[2] + (h[3] == SOUTH and 14 or -14)) * turn(h[2]))
			T.trashCan(f, at(h[1] + 6, CURB, front + (h[3] == SOUTH and 1.6 or -1.6)))
		end
		T.fence(f, V(98, CURB, -280), V(182, CURB, -280), 6)
		T.car(f, at(140, CURB, -250) * turn(pi + 0.03))
		prop(f, "Wreck", at(140, CURB, -312) * turn(0.08), nil, true)
		T.plantedTree(f, at(140, CURB, -270), "Laurel", 0.85)
		prop(f, "Couch", at(184, CURB, -300) * turn(pi / 2), 1.1, true)
		-- Dry Lot: a corner store at Palmera, and an empty lot where people sleep
		local store = Kit.place("CornerStore", f, CFrame.new(), 2)
		store:PivotTo(at(262, CURB, -300) * SOUTH)
		store.Name = "CenizaMarket"
		for i = 0, 2 do
			stall(f, at(244 + i * 12.6, CURB, -266))
		end
		T.car(f, at(250.3, CURB, -267) * turn(pi + 0.05))
		local dirt = solid(f, V(78, 0.3, 96), at(337, CURB + 0.05, -280), DIRT, M.Ground)
		picture(dirt, "GroundGrime", Enum.NormalId.Top, 41, 41, 0.15)
		litter(f, V(78, 0.02, 96), at(337, CURB + 0.25, -280))
		for _, s in { { 298, -233, 376, -233 }, { 376, -233, 376, -327 }, { 298, -327, 376, -327 } } do
			T.fence(f, V(s[1], CURB, s[2]), V(s[3], CURB, s[4]), 7)
		end
		for i, t in { { 312, -246 }, { 328, -250 }, { 346, -244 }, { 362, -258 }, { 318, -300 }, { 350, -306 } } do
			tent(f, at(t[1], CURB, t[2]) * turn(rng:NextNumber(-0.6, 0.6)), ({ rgb(88, 96, 72), rgb(120, 70, 52), rgb(70, 82, 104) })[i % 3 + 1])
		end
		for _, c in { { 322, -262, 1 }, { 356, -270, 2.4 }, { 336, -312, 0.4 } } do
			prop(f, "Cart", at(c[1], CURB, c[2]) * turn(c[3]), 1.1, true)
		end
		prop(f, "Couch", at(338, CURB, -262) * turn(0.3), 1.1, true)
		prop(f, "Mattress", at(306, CURB, -276) * turn(2), nil, true)
		for _, z in { -290, -248 } do
			prop(f, "TrashPile", at(366, CURB, z) * turn(z), 1.1)
		end
		local bill = board(f, V(40, 14, 0.6), at(338, CURB + 26, -322) * SOUTH, rgb(206, 200, 186), "SPACE AVAILABLE\nDIABLO OUTDOOR  555-0142", rgb(52, 50, 48))
		picture(deco(f, V(40.2, 14.2, 0.1), bill.CFrame * at(0, 0, -0.36), WHITE), "WallGrime", Enum.NormalId.Front, 20, 20, 0.1).Transparency = 1
		-- the sidewalks, the light and the wires
		for _, x in { -280, -140, 0, 140 } do
			curbSide(f, at(x, CURB, -227.8) * SOUTH, 100)
			curbSide(f, at(x, CURB, -332.2) * NORTH, 100)
			curbSide(f, at(x - 52.2, CURB, -280) * WEST, 100)
			curbSide(f, at(x + 52.2, CURB, -280) * EAST, 100)
		end
		curbSide(f, at(MID, CURB, -227.8) * SOUTH, LONG - 4)
		curbSide(f, at(MID, CURB, -332.2) * NORTH, LONG - 4)
		curbSide(f, at(LOW - 0.2, CURB, -280) * WEST, 100)
		poles(f, { V(-326, CURB, -231.2), V(-244, CURB, -231.2), V(-186, CURB, -231.2), V(-96, CURB, -231.2), V(-44, CURB, -231.2), V(44, CURB, -231.2), V(96, CURB, -231.2), V(186, CURB, -231.2), V(244, CURB, -231.2), V(330, CURB, -231.2) }, turn(pi / 2))
		for i, x in { -312, -200, -84, 58, 120, 226, 290 } do
			deco(f, V(3.4, 0.08, 3.4), at(x, CURB, -231), rgb(94, 74, 54), M.Ground)
			T.palm(f, at(x, CURB, -231), i % 2 == 0 and 27 or 34)
		end
		for _, x in { -296, -160, -24, 112, 306 } do
			T.car(f, at(x, 0, -224) * turn(pi / 2 + (x > 0 and pi or 0)))
		end
		T.hydrant(f, at(-40, CURB, -232))
		T.busStop(f, at(70 + 30, CURB, -230.4) * turn(0))
	end)
	local b = stage("N_SerenoSt", function(f)
		local road = city.Roads.Asphalt:Clone()
		road.Size = V(EDGE + 370, 4, 32)
		road.CFrame = at((EDGE - 370) / 2, -2, -354)
		road.Parent = f
		for _, s in { { -338, -228 }, { -192, -88 }, { -52, 52 }, { 88, 192 }, { 228, 400 } } do
			for _, dz in { -0.45, 0.45 } do
				paint(f, V(s[2] - s[1], 0.05, 0.32), at((s[1] + s[2]) / 2, 0.03, -350 + dz), rgb(206, 166, 58), 0.25)
			end
		end
		picture(solid(f, V(EDGE + 377, CURB, 9), at((EDGE - 377) / 2, CURB / 2, -372.6), rgb(134, 130, 123), M.Concrete), "GroundGrime", Enum.NormalId.Top, 47, 47, 0)
		solid(f, V(EDGE + 368, CURB + 0.02, 0.9), at((EDGE - 368) / 2, CURB / 2, -368.4), rgb(178, 175, 168), M.Concrete)
		-- (open to the west: Sereno St goes on into Kingsdale)
		for x = -376.6, EDGE - 80, 84.5 do
			T.fence(f, V(x, CURB, -376.6), V(math.min(x + 84.5, EDGE), CURB, -376.6), 9)
		end
		for _, s in { { -300, 70 }, { -130, 90 }, { 20, 60 }, { 160, 80 }, { 330, 70 } } do
			local screen = deco(f, V(s[2], 6.6, 0.08), at(s[1], CURB + 4.4, -376.4), rgb(52, 70, 58), M.Fabric)
			screen.Transparency = 0.08
			T.scrawl(f, at(s[1], CURB, -376.3) * SOUTH, s[2], 2)
		end
		for x = -370, EDGE - 80, 85 do
			T.weeds(f, at(x + 40, CURB, -376) * SOUTH, 80)
		end
		for _, x in { -300, -150, 0, 150, 300, 440 } do
			T.streetLamp(f, at(x, CURB, -371) * SOUTH)
		end
		for _, x in { -260, -96, 40, 176, 330 } do
			T.car(f, at(x, 0, -363.4) * turn(-pi / 2))
		end
		-- past the fence: the yards and the backs of buildings between here and Downtown
		local far = model(f, "Far")
		far.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local tones = { rgb(168, 160, 148), rgb(150, 146, 140), rgb(176, 150, 124), rgb(140, 144, 138), rgb(188, 176, 156) }
		for i = 1, 26 do
			local w, d, h = rng:NextNumber(26, 60), rng:NextNumber(20, 40), rng:NextNumber(12, i % 5 == 0 and 40 or 24)
			local x, z = rng:NextNumber(-370, 460), -rng:NextNumber(408, 480)
			local p = ghost(solid(far, V(w, h, d), at(x, h / 2, z) * turn(rng:NextNumber(-0.04, 0.04)), tones[i % #tones + 1], M.Plaster))
			picture(p, "WallGrime", Enum.NormalId.Back, 30, 30, 0.2)
			ghost(solid(far, V(w + 1, 0.8, d + 1), p.CFrame * at(0, h / 2 + 0.4, 0), rgb(96, 90, 86), M.Concrete))
		end
		local tank = at(-60, 0, -430) -- an old water tower over the rooftops
		for _, o in { V(-5, 0, -5), V(5, 0, -5), V(-5, 0, 5), V(5, 0, 5) } do
			ghost(solid(far, V(0.8, 40, 0.8), tank * CFrame.new(o) * at(0, 20, 0), rgb(70, 64, 58), M.Metal))
		end
		ghost(cyl(far, 14, 13, tank * at(0, 47, 0), rgb(120, 102, 86), M.Metal))
		for _ = 1, 10 do
			T.palm(far, at(rng:NextNumber(-360, 440), 0, -rng:NextNumber(392, 470)), rng:NextNumber(30, 46))
		end
	end)
	return tostring(a) .. " / " .. tostring(b)
end

-- The Black Market dealer's spots (docs/art/dealer-hidden-spots.png) ------------------------
-- CityBuilder says where they are (workspace.DealerSpots); this dresses each one: the wall he leans
-- on, one warm lamp over him, and the mess around it. In each spot's own frame the wall is toward +Z.
local AMBER = rgb(255, 166, 84)

local function hideLamp(f, cf, hang) -- a caged wall light, or hung from a beam. Comes on with the street lights
	local m = model(f, "HideoutLamp")
	if hang then
		deco(m, V(0.12, hang, 0.12), cf * at(0, hang / 2 + 0.6, 0), DARK, M.Metal)
	else
		deco(m, V(0.3, 0.3, 1.6), cf * at(0, 0.5, 0.8), DARK, M.Metal) -- the arm out of the wall
	end
	local shade = deco(m, V(1.6, 0.5, 1.2), cf * at(0, 0.6, 0), rgb(46, 44, 40), M.Metal)
	local bulb = deco(m, V(0.9, 0.35, 0.6), cf * at(0, 0.2, 0), rgb(255, 214, 150), M.Glass)
	bulb.Name = "Bulb"
	for _, x in { -0.45, 0, 0.45 } do
		deco(m, V(0.06, 0.5, 0.7), cf * at(x, 0.1, 0), DARK, M.Metal)
	end
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Enabled, light.Shadows = hang and 32 or 22, hang and 2.6 or 1.7, AMBER, false, true
	light.Parent = bulb -- the bulb is what lights up at night (Client.CityLights), not the whole fixture
	T.tag(bulb, "StreetLamp")
	return m
end

local function meters(f, cf) -- three power meters and the pipes under them
	for k = 0, 2 do
		local box = solid(f, V(1.3, 1.9, 0.6), cf * at(k * 1.7, 0, 0), rgb(120, 122, 118), M.Metal)
		cyl(f, 0.12, 0.5, box.CFrame * at(0, 0.3, -0.33) * CFrame.Angles(pi / 2, 0, 0), rgb(150, 154, 150), M.Glass)
		cyl(f, 3, 0.22, cf * at(k * 1.7, -2.4, 0.05), rgb(96, 98, 96), M.Metal)
	end
	cyl(f, 5.2, 0.3, cf * at(-0.9, 0, 0.1) * CFrame.Angles(0, 0, pi / 2) * at(0, 0, 0), rgb(96, 98, 96), M.Metal).CFrame = cf * at(1.7, -3.8, 0.05) * CFrame.Angles(0, 0, pi / 2)
	cyl(f, 9, 0.3, cf * at(-1.3, 2.6, 0.05), rgb(96, 98, 96), M.Metal)
end

local function bollard(f, cf)
	cyl(f, 3.4, 0.8, cf * at(0, 1.7, 0), rgb(206, 160, 40), M.Metal)
	deco(f, V(0.82, 0.3, 0.82), cf * at(0, 2.6, 0), rgb(40, 38, 36), M.Metal).Shape = Enum.PartType.Cylinder
end

local function pallet(f, cf)
	for _, x in { -1.6, 0, 1.6 } do
		solid(f, V(0.7, 0.5, 4), cf * at(x, 0.25, 0), rgb(138, 104, 68), M.WoodPlanks)
	end
	for z = -1.7, 1.7, 0.85 do
		solid(f, V(4, 0.15, 0.6), cf * at(0, 0.57, z), rgb(150, 114, 76), M.WoodPlanks)
	end
end

local function greenCase(f, cf) -- an old army-green storage case
	solid(f, V(3.2, 1.8, 2), cf * at(0, 0.9, 0), rgb(76, 84, 58), M.Metal)
	deco(f, V(3.3, 0.2, 2.1), cf * at(0, 1.5, 0), rgb(62, 68, 48), M.Metal)
	for _, x in { -1, 1 } do
		deco(f, V(0.5, 0.3, 0.1), cf * at(x, 1.2, -1.02), rgb(40, 40, 36), M.Metal)
	end
end

local function puddle(f, cf, w, d) -- water that runs in under the bridge when it rains
	local p = deco(f, V(w, 0.06, d), cf * at(0, 0.03, 0), rgb(92, 88, 84), M.Asphalt)
	p.Transparency = 0.2
	CollectionService:AddTag(p, "Outside")
end

function F.hideouts()
	local spots = workspace:FindFirstChild("DealerSpots")
	if not spots then
		return "no DealerSpots"
	end
	local function spot(name)
		local p = spots:FindFirstChild(name)
		return p and p.CFrame * at(0, -p.Size.Y / 2, 0)
	end
	return stage("DealerHideouts", function(f)
		local L = spot("1187 Calle Ceniza (back alley)") -- under a lamp by the meters, dumpster down the alley
		if L then
			hideLamp(f, L * at(-0.4, 10.2, 0.2))
			meters(f, L * at(-5.6, 5.2, 1.2))
			T.graffiti(f, L * at(4.2, 4.6, 1.42), 8, "Mess2")
			prop(f, "TrashPile", L * at(4.4, 0, -0.4) * turn(0.4), 1.1)
			bollard(f, L * at(-6, 0, -16))
		end
		L = spot("Terminal 4 container yard") -- his back to the end of a stack of rusty boxes
		if L then
			hideLamp(f, L * at(0, 9.4, 0.65))
			T.graffiti(f, L * at(2.2, 4.4, 1.42), 6, "Mess2")
			prop(f, "TrashPile", L * at(-2.6, 0, 0.2) * turn(0.7), 1)
			for _, p in { { 3, -5, 6, 4 }, { -4, -9, 5, 3 } } do
				puddle(f, L * at(p[1], 0, p[2]) * turn(p[1] * 0.2), p[3], p[4])
			end
		end
		L = spot("Under the Ceniza Overpass") -- his back to a pier, the car beside him
		if L then

			T.graffiti(f, L * at(0, 5.4, 1.06), 5.2, "ThrowSnoe")
			T.graffiti(f, L * at(36, 4.6, 1.06), 5.2, "TagKasp")
			T.graffiti(f, L * at(36, 4.6, 6.54) * turn(pi), 5.2, "Mess1")
			hideLamp(f, L * at(6, 15.2, 3.8), 2.2)
			for _, p in { { 4, -4, 7, 4 }, { 14, -8, 9, 5 }, { -3, -9, 5, 3 }, { 24, -3, 6, 6 } } do
				puddle(f, L * at(p[1], 0, p[2]) * turn(p[1] * 0.1), p[3], p[4])
			end
			prop(f, "TrashPile", L * at(2.8, 0, 0.4) * turn(1), 0.9)
			prop(f, "Cart", L * at(30, 0, -2) * turn(2.4), 1.1, true)
			prop(f, "Mattress", L * at(28, 0, 4) * turn(0.2), nil, true)
		end
		L = spot("Behind the warehouse on Rust St") -- by the loading doors: pallets, cases, a yellow rail
		if L then
			hideLamp(f, L * at(0, 11.4, 0.3))
			pallet(f, L * at(-3.8, 0, -2.6) * turn(0.1))
			pallet(f, L * at(-3.8, 0.72, -2.6) * turn(-0.05))
			pallet(f, L * at(-3.7, 1.44, -2.5) * turn(0.15))
			greenCase(f, L * at(4.6, 0, -0.4) * turn(-0.08))
			greenCase(f, L * at(4.4, 1.8, -0.5) * turn(0.1))
			for _, x in { 7.5, 10.5, 13.5 } do
				cyl(f, 3.6, 0.3, L * at(x, 1.8, -3.4), rgb(210, 166, 40), M.Metal)
			end
			for _, y in { 1.8, 3.5 } do
				solid(f, V(6.3, 0.3, 0.3), L * at(10.5, y, -3.4), rgb(210, 166, 40), M.Metal)
			end
			T.graffiti(f, L * at(-1.2, 5, 1.0), 6, "ThrowAsh")
		end
		L = spot("42 Ash Alley") -- between the apartment blocks
		if L then
			hideLamp(f, L * at(0.4, 10.4, 0.2))
			meters(f, L * at(4.4, 5.2, 1.3))
			T.graffiti(f, L * at(-4.6, 4.8, 1.52), 8, "ThrowDvls")
			prop(f, "TrashPile", L * at(4, 0, -0.8) * turn(2), 1)
			bollard(f, L * at(-8, 0, -1.6))
		end
		L = spot("Behind 900 Flats Ave") -- the motel lot
		if L then
			hideLamp(f, L * at(0, 10.2, 0.2))
			T.graffiti(f, L * at(-3.6, 4.6, 1.32), 7, "TagRip")
			for x = -5, 5, 2.5 do
				cyl(f, 12, 0.24, L * at(x * 0.1 - 6, 6, 1.2), rgb(92, 94, 92), M.Metal)
			end
			prop(f, "TrashPile", L * at(3.6, 0, -0.4) * turn(-1), 1)
		end
	end)
end

-- B6, the Border Fwy (docs/MAP.md) ---------------------------------------------------------
-- East to west along z 280, between The Flats and Fence Row. It's higher than R7 and goes over it
-- (no piers where R7 is). Under it, in The Flats, the old blocks are fenced-off dirt.
local B6, HIGH = 280, 40

function F.border()
	local city = workspace.City
	for _, t in city.Edge:GetChildren() do
		if t.Name == "Tower" then
			local p = t:GetBoundingBox().Position
			if p.Z > 250 and p.X > -350 and p.X < 400 then
				t:Destroy()
			end
		end
	end
	local a = stage("B6_BorderFwy", function(f)
		local wide, step = 58, 70
		local grey, dark = rgb(170, 162, 148), rgb(142, 134, 122)
		for x = -945, 945, step do
			local far = x < -420 or x > 480
			local m = model(f, "Span")
			local c = at(x, 0, B6) * turn(pi / 2) -- its length runs along x
			solid(m, V(wide, 2, step), c * at(0, HIGH - 1, 0), rgb(150, 146, 140), M.Asphalt).Name = "Deck"
			local belly = solid(m, V(wide - 5, 3.6, step), c * at(0, HIGH - 3.8, 0), dark, M.Concrete)
			picture(belly, "WallGrime", Enum.NormalId.Left, 34, 3.6, 0)
			picture(belly, "WallGrime", Enum.NormalId.Right, 34, 3.6, 0)
			for _, s in { -1, 1 } do
				local side = solid(m, V(1.2, 4.6, step), c * at(s * wide / 2, HIGH + 0.9, 0), grey, M.Concrete)
				side.Name = "Side"
				picture(side, "WallGrime", s < 0 and Enum.NormalId.Left or Enum.NormalId.Right, 34, 4.6, 0)
				deco(m, V(0.5, 0.5, step), c * at(s * (wide / 2 + 0.5), HIGH - 0.6, 0), dark, M.Concrete)
			end
			solid(m, V(1.4, 3, step), c * at(0, HIGH + 1.5, 0), grey, M.Concrete)
			local cap = solid(m, V(wide - 7, 4, 6), c * at(0, HIGH - 7.4, 0), grey, M.Concrete)
			picture(cap, "WallGrime", Enum.NormalId.Front, 34, 4, 0)
			picture(cap, "WallGrime", Enum.NormalId.Back, 34, 4, 0)
			for _, side in { -18, 18 } do
				local tall = HIGH - 9.4
				cyl(m, tall, 6, c * at(side, tall / 2, 0), grey, M.Concrete)
				if not far then
					cyl(m, 1.2, 7.6, c * at(side, 0.6, 0), dark, M.Concrete)
					for k = 1, 2 do
						T.graffiti(m, c * at(side, 5 + rng:NextNumber(0, 2.4), 0) * turn(k * pi + (side > 0 and 0.4 or -0.4)) * at(0, 0, -3.08), 3.6, ({ "Mess1", "Mess2", "TagKasp", "TagDevils", "ThrowHek", "ThrowSnoe" })[rng:NextInteger(1, 6)])
					end
				end
			end
			if not far then
				for _, l in { -18.4, -9.6, 9.6, 18.4 } do
					for _, dz in { -step / 4, step / 4 } do
						deco(m, V(0.35, 0.05, step * 0.36), c * at(l, HIGH + 0.03, dz), WHITE, M.Concrete).Transparency = 0.3
					end
				end
				local lamp = deco(m, V(1.6, 0.5, 1.6), c * at(-18, HIGH - 5.9, 20), DARK, M.Metal)
				local light = Instance.new("SpotLight")
				light.Face, light.Angle, light.Range, light.Brightness, light.Color, light.Enabled, light.Parent = Enum.NormalId.Bottom, 130, 46, 1.8, rgb(255, 168, 84), false, lamp
				if rng:NextNumber() < 0.55 then
					CollectionService:AddTag(lamp, "StreetLamp")
				end
			end
			if (x + 945) / step % 2 == 0 then
				ghost(cyl(m, 20, 0.6, c * at(0, HIGH + 12, 0), STEEL, M.Metal))
				deco(m, V(13, 0.35, 0.35), c * at(0, HIGH + 22, 0), STEEL, M.Metal)
				for _, l in { -6.6, 6.6 } do
					deco(m, V(2.6, 0.4, 1), c * at(l, HIGH + 21.8, 0), rgb(214, 206, 186), M.Metal)
				end
			end
		end
		-- green signs: where, which way they face (1 = east), what they say
		for _, s in { { 120, 1, "River Fwy\nNORTH", "La Linea" }, { -260, -1, "Port Diablo", "Kingsdale" }, { 560, -1, "River Fwy\nNORTH", "The Flats" } } do
			local m = model(f, "Gantry")
			local c = at(s[1], HIGH, B6) * turn(pi / 2)
			for _, l in { -28.2, 28.2 } do
				ghost(solid(m, V(1, 20, 1), c * at(l, 10, 0), STEEL, M.Metal))
			end
			for _, y in { 17, 19.6 } do
				deco(m, V(57, 0.5, 0.5), c * at(0, y, 0), STEEL, M.Metal)
			end
			for k = -6, 6 do
				deco(m, V(0.3, 3.4, 0.3), c * at(k * 4.4, 18.3, 0) * CFrame.Angles(0, 0, k % 2 == 0 and 0.9 or -0.9), STEEL, M.Metal)
			end
			for i, b in { { 8.6, 14.5 }, { 21.6, 10.5 } } do
				local board = deco(m, V(b[2], 7.4, 0.4), c * at(-s[2] * b[1], 17.8, -s[2] * 0.8), rgb(30, 92, 64), M.Metal)
				words(board, s[2 + i], WHITE, Enum.Font.GothamBold, s[2] > 0 and Enum.NormalId.Front or Enum.NormalId.Back)
			end
		end
	end)
	-- under it: what's left of the blocks, fenced off and used anyway
	local b = stage("B6_Under", function(f)
		for i, x in { -280, -140, 0, 140 } do
			local dirt = solid(f, V(100, 0.3, 100), at(x, CURB + 0.05, 280), DIRT, M.Ground)
			picture(dirt, "GroundGrime", Enum.NormalId.Top, 41, 41, 0.15)
			litter(f, V(96, 0.02, 96), at(x, CURB + 0.25, 280))
			for _, s in { { -48, -48, 48, -48 }, { -48, 48, 48, 48 }, { -48, -48, -48, -6 }, { 48, 6, 48, 48 } } do
				T.fence(f, V(x + s[1], CURB, 280 + s[2]), V(x + s[3], CURB, 280 + s[4]), 8)
			end
			T.scrawl(f, at(x, CURB, 231.6) * SOUTH, 90, 2)
			T.weeds(f, at(x, CURB, 232.5) * SOUTH, 90)
			if i % 2 == 1 then
				for k = 1, 4 do
					tent(f, at(x + rng:NextNumber(-36, 36), CURB, 280 + rng:NextNumber(-34, 34)) * turn(rng:NextNumber(0, 6)), ({ rgb(88, 96, 72), rgb(120, 70, 52), rgb(70, 82, 104) })[k % 3 + 1])
				end
				prop(f, "Cart", at(x + 20, CURB, 268) * turn(1.1), 1.1, true)
				prop(f, "Couch", at(x - 26, CURB, 296) * turn(0.4), 1.1, true)
			else
				prop(f, "Wreck", at(x - 20, CURB, 270) * turn(0.6), nil, true)
				prop(f, "Wreck", at(x + 22, CURB, 300) * turn(2.2), nil, true)
				pile(f, at(x + 4, CURB, 262), 10)
			end
			prop(f, "TrashPile", at(x + rng:NextNumber(-30, 30), CURB, 248) * turn(i), 1.1)
			prop(f, "Mattress", at(x + rng:NextNumber(-30, 30), CURB, 312) * turn(i * 2), nil, true)
		end
		local deep = solid(f, V(LONG, 0.3, 100), at(MID, CURB + 0.05, 280), DIRT, M.Ground)
		picture(deep, "GroundGrime", Enum.NormalId.Top, 41, 41, 0.15)
		-- (no fence on this side: the streets at x 70 and 210 go on to Frontera St. Owner, Dec 19)
		for k = 1, 3 do
			prop(f, "Wreck", at(LOW + 30 * k, CURB, 290) * turn(k), nil, true)
		end
	end)
	return tostring(a) .. " / " .. tostring(b)
end

-- Fence Row (docs/MAP.md): houses on Frontera St whose back yards end at the border fence -------

function F.fenceRow()
	local city = workspace.City
	for _, t in city.Edge:GetChildren() do
		if t:IsA("BasePart") and math.abs(t.Position.Z - 333.5) < 1.5 and t.Size.Y < 10 then
			t:Destroy() -- ROAD CLOSED, where the streets now go on to Frontera St
		end
	end
	local kings = city:FindFirstChild("W_KingsdaleAve")
	for _, p in kings and kings:GetChildren() or {} do
		if p:IsA("BasePart") and math.abs(p.Position.Z - 333.5) < 1.5 and p.Size.Y < 10 then
			p:Destroy()
		end
	end
	local far = city.Edge:FindFirstChild("Far")
	for _, p in far and far:GetChildren() or {} do -- no city towers in the yards or past the fence
		if p:IsA("BasePart") and p.Name ~= "MapEdge" and p.Position.Z > 340 and p.Position.Z < 800 and p.Position.X > -420 and p.Position.X < 520 then
			p:Destroy()
		end
	end
	for _, w in city.Edge:GetDescendants() do
		if w.Name == "MapEdge" then
			local p = w.Position
			if p.Z > 300 then
				w.Size = V(EDGE - WEST_EDGE + 8, 220, 4)
				w.CFrame = CFrame.new((EDGE + WEST_EDGE) / 2, 108, SOUTH_EDGE) * w.CFrame.Rotation
			elseif math.abs(p.Z) < 150 then -- the west and east walls reach down to the new one
				local north = p.Z - w.Size.X / 2
				w.Size = V(SOUTH_EDGE - north, 220, 4)
				w.CFrame = CFrame.new(p.X, 108, (north + SOUTH_EDGE) / 2) * w.CFrame.Rotation
			end
		end
	end
	local a = stage("S_FenceRow", function(f)
		-- Frontera St
		local road = city.Roads.Asphalt:Clone()
		road.Size = V(EDGE + 370, 4, 36)
		road.CFrame = at((EDGE - 370) / 2, -2, FRONTERA)
		road.Parent = f
		for _, s in { { -338, -228 }, { -192, -88 }, { -52, 52 }, { 88, 192 }, { 228, 400 } } do
			for _, dz in { -0.45, 0.45 } do
				paint(f, V(s[2] - s[1], 0.05, 0.32), at((s[1] + s[2]) / 2, 0.03, FRONTERA + dz), rgb(206, 166, 58), 0.25)
			end
		end
		-- the west end goes on: Frontera West (fronteraWest)
		-- the strip: sidewalk, then dirt yards all the way to the fence
		local wideX = EDGE + 377
		picture(solid(f, V(wideX, CURB, 9), at((EDGE - 377) / 2, CURB / 2, 372.6), rgb(134, 130, 123), M.Concrete), "GroundGrime", Enum.NormalId.Top, 47, 47, 0)
		solid(f, V(wideX, CURB + 0.02, 0.9), at((EDGE - 377) / 2, CURB / 2, 368.4), rgb(178, 175, 168), M.Concrete)
		local yards = solid(f, V(wideX, CURB, BORDER - 377), at((EDGE - 377) / 2, CURB / 2, (377 + BORDER) / 2), DIRT, M.Ground)
		picture(yards, "GroundGrime", Enum.NormalId.Top, 41, 41, 0.12)
		litter(f, V(wideX, 0.02, 9), at((EDGE - 377) / 2, CURB + 0.05, 372.6))
		for _, h in ROW do
			local x = h[1]
			local m = shut(Kit.place("Bungalow", f, CFrame.new(), h[2], { Yard = true }))
			m:ScaleTo(SMALL)
			m:PivotTo(at(x, CURB, 402.6) * NORTH)
			local plate = m.Porch.HouseNumber
			plate:FindFirstChildOfClass("SurfaceGui"):Destroy()
			words(plate, tostring(h[3]), rgb(226, 206, 160), Enum.Font.Oswald)
			T.fence(f, V(x - 27, CURB, 377.4), V(x - 2.4, CURB, 377.4), 4.2)
			T.fence(f, V(x + 2.4, CURB, 377.4), V(x + 27, CURB, 377.4), 4.2)
			T.fence(f, V(x + 29, CURB, 380), V(x + 29, CURB, BORDER - 1), 5.5) -- between the yards
			T.trashCan(f, at(x + 7, CURB, 376))
			-- the back yard: a line for washing, junk, now and then a car that doesn't run
			local back = x + rng:NextNumber(-12, 12)
			for _, z in { 440, 470 } do
				solid(f, V(0.3, 7, 0.3), at(back, CURB + 3.5, z), rgb(90, 86, 80), M.Metal)
			end
			deco(f, V(0.08, 0.08, 30), at(back, CURB + 6.6, 455), rgb(200, 196, 186), M.Fabric)
			for k = 1, rng:NextInteger(1, 4) do
				deco(f, V(1.6, 2.2, 0.1), at(back, CURB + 5.4, 442 + k * 6), ({ rgb(150, 60, 52), rgb(60, 80, 120), rgb(210, 204, 190), rgb(70, 92, 66) })[rng:NextInteger(1, 4)], M.Fabric)
			end
			if rng:NextNumber() < 0.4 then
				prop(f, "Wreck", at(x + rng:NextNumber(-14, 14), CURB, 480) * turn(rng:NextNumber(0, 6)), nil, true)
			elseif rng:NextNumber() < 0.6 then
				pile(f, at(x + rng:NextNumber(-16, 16), CURB, 486), rng:NextInteger(4, 9))
			end
			if rng:NextNumber() < 0.5 then
				prop(f, "Couch", at(x + rng:NextNumber(-14, 14), CURB, 432) * turn(rng:NextNumber(0, 6)), 1.1, true)
			end
			T.junk(f, at(x - 18, CURB, 426) * turn(rng:NextNumber(0, 6)))
		end
		T.fence(f, V(-348, CURB, 380), V(-348, CURB, BORDER - 1), 5.5)
		for _, x in { -300, -150, 0, 150, 300, 440 } do
			T.streetLamp(f, at(x, CURB, 371) * NORTH)
		end
		for _, x in { -332, -190, -40, 86, 236, 410 } do
			T.car(f, at(x, 0, 363.4) * turn(pi / 2))
		end
		poles(f, { V(-340, CURB, 374.2), V(-262, CURB, 374.2), V(-184, CURB, 374.2), V(-106, CURB, 374.2), V(-28, CURB, 374.2), V(50, CURB, 374.2), V(128, CURB, 374.2), V(206, CURB, 374.2), V(284, CURB, 374.2), V(362, CURB, 374.2) }, turn(pi / 2))
		for i, x in { -290, -120, 70, 260 } do
			T.palm(f, at(x, CURB, 373), i % 2 == 0 and 28 or 35)
		end
		-- the border fence: rusted steel posts, close together, lit all night from this side
		local wall = model(f, "BorderFence")
		local rust = rgb(116, 72, 48)
		for x = WEST_EDGE + 1, EDGE, 1.7 do
			solid(wall, V(0.5, 18, 0.5), at(x, CURB + 9, BORDER), rust:Lerp(rgb(84, 60, 46), rng:NextNumber()), M.CorrodedMetal)
		end
		for _, y in { 0.6, 17.6 } do
			solid(wall, V(EDGE - WEST_EDGE, 0.8, 1), at((EDGE + WEST_EDGE) / 2, CURB + y, BORDER), rgb(96, 66, 50), M.CorrodedMetal)
		end
		for x = WEST_EDGE + 40, EDGE - 20, 120 do
			local c = at(x, CURB, BORDER - 6)
			solid(f, V(0.9, 30, 0.9), c * at(0, 15, 0), STEEL, M.Metal)
			local head = deco(f, V(3.4, 1.2, 2), c * at(0, 30, 1.6), DARK, M.Metal)
			local light = Instance.new("SpotLight")
			light.Face, light.Angle, light.Range, light.Brightness, light.Color, light.Enabled, light.Parent = Enum.NormalId.Bottom, 120, 60, 2.2, rgb(255, 176, 96), false, head
			CollectionService:AddTag(head, "StreetLamp")
			T.scrawl(f, at(x, CURB, BORDER - 0.4) * NORTH, 30, 1)
		end
		-- the other side: scrub, a dirt track, a few shacks in the haze
		local far = model(f, "Far")
		far.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local track = solid(f, V(EDGE - WEST_EDGE + 200, 0.2, 12), at((EDGE + WEST_EDGE) / 2, 0.1, 548), rgb(150, 126, 94), M.Ground)
		picture(track, "GroundGrime", Enum.NormalId.Top, 41, 41, 0.1)
		for _ = 1, 40 do
			prop(far, "Bush", at(rng:NextNumber(WEST_EDGE, EDGE + 100), 0, rng:NextNumber(510, 700)) * turn(rng:NextNumber(0, 6)), rng:NextNumber(0.4, 0.9)).CastShadow = false
		end
		local tones = { rgb(176, 158, 136), rgb(196, 170, 140), rgb(150, 138, 124), rgb(184, 120, 92) }
		for i = 1, 16 do
			local w, d, h = rng:NextNumber(14, 30), rng:NextNumber(12, 22), rng:NextNumber(8, 14)
			local p = ghost(solid(far, V(w, h, d), at(rng:NextNumber(WEST_EDGE, EDGE + 200), h / 2, rng:NextNumber(600, 760)) * turn(rng:NextNumber(-0.1, 0.1)), tones[i % #tones + 1], M.Plaster))
			picture(p, "WallGrime", Enum.NormalId.Front, 30, 30, 0.2)
		end
	end)
	return tostring(a)
end

-- Frontera West: the LA side of the border west of Fence Row (the owner, Dec 17: "even make it so
-- the border area on the Los Angeles side is populated"). Frontera St goes on west to the river,
-- three short streets run from it into the fence, shop rows stand under P4 and on two corners,
-- and InfillBuilder.fronteraWest() packs the rest with houses. Run it after border() and fenceRow().
F.WEST_STREETS = { -770, -630, -490 } -- the short streets down to the fence
F.WEST_BLOCKS = { { -905, -793, "homes" }, { -747, -653, "shops" }, { -607, -513, "homes" }, { -467, -381, "shops" } }
F.RIVER_SIDE = -915
local RIVER_SIDE = F.RIVER_SIDE
function F.fronteraWest()
	local city = workspace.City
	-- Fence Row's west end was closed off: open it
	local row = city:FindFirstChild("S_FenceRow")
	for _, p in row and row:GetChildren() or {} do
		local x = p:IsA("BasePart") and p.Position.X or (p:IsA("Model") and p:GetPivot().Position.X)
		if x and x < -366 and x > -380 and p.Name ~= "BorderFence" then
			p:Destroy()
		end
	end
	-- the ground under it is flat: TOWNS in WorldBuilder has it (W.ground)
	return stage("S_FronteraWest", function(f)
		local walk, ground = rgb(134, 130, 123), rgb(178, 175, 168)
		local function sidewalk(x0, x1, z0, z1)
			picture(solid(f, V(x1 - x0, CURB, z1 - z0), at((x0 + x1) / 2, CURB / 2, (z0 + z1) / 2), walk, M.Concrete), "GroundGrime", Enum.NormalId.Top, 47, 47, 0)
		end
		local function edge(a, b) -- the curb line
			local d = b - a
			solid(f, V(math.abs(d.X) + 0.9, CURB + 0.02, math.abs(d.Z) + 0.9), CFrame.new((a + b) / 2 + V(0, CURB / 2, 0)), ground, M.Concrete)
		end
		-- Frontera St, from Fence Row to the river
		local road = city.Roads.Asphalt:Clone()
		road.Size = V(-370 - RIVER_SIDE, 4, 36)
		road.CFrame = at((RIVER_SIDE - 370) / 2, -2, FRONTERA)
		road.Parent = f
		for _, s in { { RIVER_SIDE + 4, -785 }, { -755, -645 }, { -615, -505 }, { -475, -385 } } do
			for _, dz in { -0.45, 0.45 } do
				paint(f, V(s[2] - s[1], 0.05, 0.32), at((s[1] + s[2]) / 2, 0.03, FRONTERA + dz), rgb(206, 166, 58), 0.25)
			end
		end
		-- the north side, under P4: a sidewalk, then the shop rows' lot
		sidewalk(RIVER_SIDE, -381, 323.4, 332)
		edge(V(RIVER_SIDE, 0, 331.6), V(-381, 0, 331.6))
		local cuts = { RIVER_SIDE, -700, -540, -381 } -- in pieces: one long part reads as ground, not parking, to InfillBuilder
		for i = 1, #cuts - 1 do
			local lot = solid(f, V(cuts[i + 1] - cuts[i], CURB, 30), at((cuts[i] + cuts[i + 1]) / 2, CURB / 2, 308.4), rgb(70, 70, 72), M.Asphalt)
			picture(lot, "GroundGrime", Enum.NormalId.Top, 41, 41, 0.1)
		end
		for x = RIVER_SIDE + 6, -386, 9 do
			if rng:NextNumber() < 0.5 then
				stall(f, at(x, CURB, 302) * NORTH)
			end
		end
		T.fence(f, V(RIVER_SIDE, CURB, 293.6), V(-381, CURB, 293.6), 8) -- chain-link along the freeway's feet
		-- the south side: a sidewalk along Frontera, the short streets down to the fence, the blocks
		for _, b in F.WEST_BLOCKS do
			local x0, x1 = b[1], b[2]
			sidewalk(x0 - 8, x1 + 8, 368, 377.2)
			edge(V(x0 - 8, 0, 368.4), V(x1 + 8, 0, 368.4))
			-- the block itself: bare dirt (houses go on it), or a lot in front for a shop row
			local z0, z1 = 377.2, BORDER - 3
			if b[3] == "shops" then
				local front = solid(f, V(x1 - x0, CURB, 42), at((x0 + x1) / 2, CURB / 2, z0 + 21), rgb(70, 70, 72), M.Asphalt)
				picture(front, "GroundGrime", Enum.NormalId.Top, 41, 41, 0.1)
				z0 += 42
			end
			local dirt = solid(f, V(x1 - x0, CURB, z1 - z0), at((x0 + x1) / 2, CURB / 2, (z0 + z1) / 2), DIRT, M.Ground)
			picture(dirt, "GroundGrime", Enum.NormalId.Top, 41, 41, 0.12)
			-- sidewalks down both sides
			for _, s in { { x0 - 8, x0 }, { x1, x1 + 8 } } do
				sidewalk(s[1], s[2], 377.2, BORDER - 3)
			end
			litter(f, V(x1 - x0, 0.02, 9), at((x0 + x1) / 2, CURB + 0.05, 372.6))
			for x = x0 + 14, x1 - 10, 52 do
				T.streetLamp(f, at(x, CURB, 371) * NORTH)
			end
		end
		edge(V(RIVER_SIDE - 0.5, 0, 368.4), V(RIVER_SIDE - 0.5, 0, BORDER - 3))
		for _, x in F.WEST_STREETS do
			local side = city.Roads.Asphalt:Clone()
			side.Size = V(30, 4, BORDER - 3 - 368)
			side.CFrame = at(x, -2, (368 + BORDER - 3) / 2)
			side.Parent = f
			for _, s in { -1, 1 } do
				edge(V(x + s * 15.4, 0, 368.4), V(x + s * 15.4, 0, BORDER - 3))
			end
			for z = 384, BORDER - 20, 26 do
				paint(f, V(0.32, 0.05, 12), at(x, 0.03, z), rgb(206, 166, 58), 0.3)
			end
			-- the dead end at the fence
			local sign = solid(f, V(5, 3.4, 0.3), at(x, CURB + 6, BORDER - 8), rgb(226, 214, 64), M.SmoothPlastic)
			words(sign, "DEAD END", rgb(30, 28, 26), Enum.Font.Oswald)
			solid(f, V(0.3, 6, 0.3), at(x, CURB + 3, BORDER - 8.2), STEEL, M.Metal)
			for k = -3, 3 do
				T.trashCan(f, at(x + k * 4, 0, BORDER - 6))
			end
			T.streetLamp(f, at(x + 17.4, CURB, 430) * WEST)
		end
		-- the lamps on the north side, the poles and their wires, shoes on them
		for x = RIVER_SIDE + 30, -400, 62 do
			T.streetLamp(f, at(x, CURB, 329) * SOUTH)
		end
		local list = {}
		for x = RIVER_SIDE + 10, -380, 76 do
			table.insert(list, V(x, CURB, 374.2))
		end
		poles(f, list, turn(pi / 2))
		-- the riverside: the channel's railing goes on, a few people's things against it
		T.fence(f, V(RIVER_SIDE - 6, CURB, 296), V(RIVER_SIDE - 6, CURB, BORDER - 2), 8)
		for _ = 1, 3 do
			T.junk(f, at(RIVER_SIDE + rng:NextNumber(2, 8), CURB, rng:NextNumber(390, 480)) * turn(rng:NextNumber(0, 6)))
		end
		sidewalk(RIVER_SIDE - 8, RIVER_SIDE + 0, 368, BORDER - 3)
		-- walls to tag: the dead ends
		for _, x in F.WEST_STREETS do
			T.scrawl(f, at(x, CURB, BORDER - 1.2) * NORTH, 26, 2)
		end
	end)
end

-- The rest of Los Diablos, far away (docs/MAP.md: "far away is cheap") ----------------------
-- Plain shapes, always loaded, nothing to touch. When a district is really built, its shapes go.
local FAR = {
	-- name, x from / to, z from / to, what's there
	-- (map version 2, Dec 17: a smaller city, everything closer)
	-- (the Industrial Belt, Kingsdale, Jade Row and Downtown are built now: tools/build_belt.luau,
	-- tools/build_kingsdale.luau, tools/build_jade.luau, tools/build_downtown.luau)
}
F.FAR = FAR

function F.farCity()
	local city = workspace.City
	local old = city.Edge:FindFirstChild("Far")
	for _, p in old and old:GetChildren() or {} do -- the old office towers where Kingsdale goes
		if p:IsA("BasePart") and p.Name ~= "MapEdge" and p.Position.X < -381 then
			p:Destroy()
		end
	end
	local rr = Random.new(2245)
	return tostring(stage("FarCity", function(f)
		local m = model(f, "Skyline")
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local function box(size, cf, color, mat, shape)
			local p = Instance.new("Part")
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat or M.Concrete
			if shape then
				p.Shape = shape
			end
			p.Parent = m
			return p
		end
		local function lump(x, z, w, h, d, color) -- a hill: half of a stretched ball
			local p = box(V(w, h * 2, d), at(x, -2, z), color, M.Ground)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
			return p
		end
		local function palm(x, z, h)
			T.palm(m, at(x, 0, z), h)
		end
		-- (the ground under it is WorldBuilder's terrain)
		local STUCCO = { rgb(176, 158, 136), rgb(160, 140, 118), rgb(188, 170, 146), rgb(150, 128, 108), rgb(170, 122, 96), rgb(140, 146, 132), rgb(196, 186, 164) }
		local TOWER = { rgb(92, 96, 102), rgb(120, 116, 108), rgb(70, 78, 88), rgb(140, 132, 120), rgb(60, 66, 74), rgb(104, 110, 116) }
		for _, d in FAR do
			local x0, x1, z0, z1, kind = d[2], d[3], d[4], d[5], d[6]
			for ix = math.ceil((x0 + 70) / 140), math.floor((x1 - 70) / 140) do
				for iz = math.ceil((z0 + 70) / 140), math.floor((z1 - 70) / 140) do
					local cx, cz = ix * 140, iz * 140
					if kind == "towers" then
						local heart = 1 - math.min(1, (V(cx, 0, cz) - V(-70, 0, -1190)).Magnitude / 520)
						for _ = 1, rr:NextInteger(2, 3) do
							local w, dd = rr:NextNumber(24, 46), rr:NextNumber(24, 46)
							local h = rr:NextNumber(50, 100) + heart * rr:NextNumber(60, 190)
							local px, pz = cx + rr:NextNumber(-50 + w / 2, 50 - w / 2), cz + rr:NextNumber(-50 + dd / 2, 50 - dd / 2)
							local glass = rr:NextNumber() < 0.45
							local t = box(V(w, h, dd), at(px, h / 2, pz), TOWER[rr:NextInteger(1, #TOWER)], glass and M.Glass or M.Concrete)
							t.Reflectance = glass and 0.04 or 0
							if h > 110 then -- a narrower top, machinery on the roof
								local th = rr:NextNumber(10, 30)
								box(V(w * 0.7, th, dd * 0.7), at(px, h + th / 2, pz), t.Color:Lerp(rgb(40, 42, 46), 0.25), M.Concrete)
								if h > 190 then
									box(V(0.8, 30, 0.8), at(px, h + th + 15, pz), rgb(60, 60, 62), M.Metal)
									box(V(1.4, 1.4, 1.4), at(px, h + th + 30.5, pz), rgb(255, 40, 30), M.Neon)
								end
							else
								box(V(w * 0.3, 5, dd * 0.3), at(px + w * 0.2, h + 2.5, pz), rgb(80, 80, 82), M.Metal)
							end
						end
					elseif kind == "mid" then
						for _ = 1, rr:NextInteger(3, 4) do
							local w, dd, h = rr:NextNumber(22, 44), rr:NextNumber(20, 36), rr:NextNumber(24, 64)
							local px, pz = cx + rr:NextNumber(-50 + w / 2, 50 - w / 2), cz + rr:NextNumber(-50 + dd / 2, 50 - dd / 2)
							box(V(w, h, dd), at(px, h / 2, pz), STUCCO[rr:NextInteger(1, #STUCCO)]:Lerp(rgb(70, 74, 80), 0.3), M.Concrete)
							if rr:NextNumber() < 0.4 then -- a sign along the top
								box(V(w * 0.8, 4, 0.6), at(px, h + 2, pz - dd / 2), ({ rgb(150, 40, 36), rgb(46, 100, 70), rgb(170, 130, 50) })[rr:NextInteger(1, 3)], M.Metal)
							end
						end
					elseif kind == "low" and cx == 700 and cz == -140 then
						-- the church's block (below)
					elseif kind == "low" then
						-- houses and two-storey buildings around the edge of the block, a yard in the middle
						for k = 1, rr:NextInteger(7, 10) do
							local side = k % 4
							local along = rr:NextNumber(-44, 44)
							local w, dd = rr:NextNumber(14, 26), rr:NextNumber(14, 22)
							local h = rr:NextNumber() < 0.25 and rr:NextNumber(20, 30) or rr:NextNumber(9, 14)
							local px, pz
							if side == 0 then px, pz = cx + along, cz - 40
							elseif side == 1 then px, pz = cx + along, cz + 40
							elseif side == 2 then px, pz = cx - 40, cz + along
							else px, pz = cx + 40, cz + along end
							box(V(w, h, dd), at(px, h / 2, pz), STUCCO[rr:NextInteger(1, #STUCCO)], M.Plaster)
						end
						if rr:NextNumber() < 0.45 then
							palm(cx + rr:NextNumber(-60, 60), cz + rr:NextNumber(-60, 60), rr:NextNumber(26, 40))
						end
					elseif kind == "sheds" then
						for _ = 1, 2 do
							local w, dd, h = rr:NextNumber(40, 90), rr:NextNumber(30, 44), rr:NextNumber(18, 30)
							local px, pz = cx + rr:NextNumber(-50 + w / 2, 50 - w / 2), cz + rr:NextNumber(-50 + dd / 2, 50 - dd / 2)
							box(V(w, h, dd), at(px, h / 2, pz), ({ rgb(126, 122, 114), rgb(104, 100, 96), rgb(140, 120, 96) })[rr:NextInteger(1, 3)], M.Metal)
						end
						if d[1] == "Industrial Belt" and rr:NextNumber() < 0.3 then -- a smokestack
							local h = rr:NextNumber(50, 90)
							box(V(h, 6, 6), at(cx + rr:NextNumber(-40, 40), h / 2, cz + rr:NextNumber(-40, 40)) * CFrame.Angles(0, 0, pi / 2), rgb(140, 124, 110), M.Brick, Enum.PartType.Cylinder)
						end
					end
				end
			end
		end
		-- (Barrio Ceniza and San Miguel are built now: tools/build_ceniza.luau)
		-- (La Línea is built now: tools/build_linea.luau)
		-- (Port Diablo is built now: tools/build_port.luau)
		-- The Hills behind Downtown, and the observatory on top
		-- each hill is a few lumps run together, so the line on the sky is broken, not a row of domes; behind the
		-- Industrial Belt (the closest anyone gets) they stand further back (their own dice)
		local rh = Random.new(1939)
		for k = 0, 15 do
			local x = -1500 + k * 220 + rh:NextNumber(-60, 60)
			local z = rh:NextNumber(-1800, -1620) - (x < -950 and 170 or 0)
			local w, h, d = rh:NextNumber(380, 640), rh:NextNumber(140, 300), rh:NextNumber(300, 420)
			local color = rgb(98, 92, 70):Lerp(rgb(120, 104, 78), rh:NextNumber())
			lump(x, z, w, h, d, color)
			for _ = 1, 3 do -- shoulders and spurs
				local s = rh:NextNumber(0.35, 0.65)
				lump(x + rh:NextNumber(-0.55, 0.55) * w, z - rh:NextNumber(0, 0.4) * d, w * rh:NextNumber(0.4, 0.7), h * s, d * rh:NextNumber(0.5, 0.8), color:Lerp(rgb(84, 80, 64), rh:NextNumber(0, 0.5)))
			end
		end
		lump(-300, -1700, 520, 260, 380, rgb(104, 96, 72))
		box(V(30, 14, 18), at(-300, 263, -1700), rgb(226, 222, 212), M.Plaster)
		box(V(16, 16, 16), at(-300, 270, -1700), rgb(150, 156, 150), M.Metal, Enum.PartType.Ball)
		for _, x in { -312, -288 } do
			box(V(8, 8, 8), at(x, 270, -1700), rgb(150, 156, 150), M.Metal, Enum.PartType.Ball)
		end
		-- the desert to the east and the mountains past the border
		for k = 0, 9 do
			lump(rr:NextNumber(2050, 2350), -1600 + k * 270, rr:NextNumber(260, 420), rr:NextNumber(50, 110), rr:NextNumber(600, 900), rgb(150, 118, 86):Lerp(rgb(124, 100, 80), rr:NextNumber()))
		end
		for k = 0, 7 do
			lump(-900 + k * 380 + rr:NextNumber(-80, 80), rr:NextNumber(900, 1050), rr:NextNumber(700, 1000), rr:NextNumber(50, 100), 260, rgb(140, 112, 86))
		end
	end))
end

-- Drone runs: a pad in every Fence Row yard, the patrol's towers and the drops on the other side --
function F.droneRuns()
	local Border = require(game:GetService("ReplicatedStorage").Shared.Border)
	return tostring(stage("S_DroneRuns", function(f)
		local WOOD = rgb(122, 96, 66)
		for _, h in ROW do
			local c = at(h[1] + 20, CURB, 452)
			for k = -1, 1 do -- a pallet
				solid(f, V(4.2, 0.2, 1.1), c * at(0, 0.5, k * 1.5), WOOD:Lerp(rgb(90, 80, 70), rng:NextNumber() * 0.4), M.WoodPlanks)
			end
			for _, x in { -1.8, 0, 1.8 } do
				solid(f, V(0.6, 0.4, 4.2), c * at(x, 0.2, 0), WOOD, M.Wood)
			end
			local pad = deco(f, V(3.6, 0.1, 3.6), c * at(0, 0.65, 0), WHITE)
			pad.Transparency = 1
			pad.Name = "DronePad"
			pad:SetAttribute("Address", h[3] .. " Frontera St")
			CollectionService:AddTag(pad, "DronePad")
			solid(f, V(1.6, 1, 1.1), c * at(2.6, 0.5, 1.6) * turn(0.3), rgb(40, 40, 44), M.Plastic) -- the case it came in
		end
		-- the towers: steel legs, a booth, a light that sweeps the dirt
		for i in Border.LIGHTS do
			local top = Border.head(i)
			local c = at(top.X, 0, top.Z)
			local legs = top.Y - 3
			for _, x in { -3, 3 } do
				for _, z in { -3, 3 } do
					solid(f, V(0.6, legs, 0.6), c * at(x, legs / 2, z), rgb(84, 86, 82), M.Metal)
				end
			end
			for y = 6, legs - 2, 7 do
				solid(f, V(6.6, 0.3, 0.3), c * at(0, y, -3), rgb(84, 86, 82), M.Metal)
				solid(f, V(0.3, 0.3, 6.6), c * at(-3, y, 0), rgb(84, 86, 82), M.Metal)
			end
			solid(f, V(8, 0.6, 8), c * at(0, legs, 0), rgb(70, 72, 70), M.DiamondPlate)
			solid(f, V(6, 5, 6), c * at(0, legs + 3, 1.4), rgb(176, 170, 150), M.Metal)
			deco(f, V(5, 1.6, 0.2), c * at(0, legs + 3.6, -1.65), rgb(30, 36, 40), M.Glass)
			local head = deco(f, V(2, 1.6, 2.6), CFrame.lookAt(top, Border.aim(i, 0)), rgb(36, 36, 38), M.Metal)
			head.Name = "Head"
			head:SetAttribute("Index", i)
			CollectionService:AddTag(head, "BorderLight")
			deco(f, V(1.7, 1.3, 0.1), head.CFrame * at(0, 0, -1.32), rgb(255, 240, 210), M.Neon)
			local light = Instance.new("SpotLight")
			light.Face, light.Angle, light.Range, light.Brightness, light.Color = Enum.NormalId.Front, 24, 60, 4, rgb(255, 236, 200)
			light.Parent = head
			solid(f, V(0.4, 8, 0.4), c * at(3.4, legs + 4, 3.4), rgb(60, 60, 60), M.Metal) -- the sensor mast
			deco(f, V(1.2, 0.8, 0.8), c * at(3.4, legs + 8.4, 3.4), rgb(220, 220, 214), M.Plastic)
		end
		-- the drops: a truck that doesn't look like it's waiting for anything, a red light on the ground
		for _, d in Border.DROPS do
			local c = at(d.X, 0, d.Z)
			prop(f, "Wreck", c * at(9, 0, 0) * turn(rng:NextNumber(0, 6)), nil, true)
			local mark = deco(f, V(0.5, 0.5, 0.5), c * at(0, 0.6, 0), rgb(255, 40, 30), M.Neon)
			mark.Name = "DropPoint"
			local glow = Instance.new("PointLight")
			glow.Color, glow.Range, glow.Brightness = rgb(255, 50, 40), 14, 2.4
			glow.Parent = mark
			solid(f, V(3, 1.4, 2.4), c * at(-3, 0.7, 2) * turn(0.4), rgb(96, 82, 60), M.Fabric) -- tarp over something
		end
	end))
end

-- Muebles (Round 98): used furniture sold out of the lot by La Esquina, everything out on the
-- asphalt with a hand-painted sign. The folding table sells it (tag StockStall, Stock "Furniture").
function F.yardSale()
	return stage("S_YardSale", function(f)
		local C = at(352, 0.7, -111) -- fronts face the street (+Z)
		local back = turn(pi)
		prop(f, "Sofa", C * at(-9, 0, -1) * back * turn(0.05), nil, true)
		prop(f, "FloorBed", C * at(-19, 0, -1) * turn(pi / 2 + 0.1), nil, true)
		prop(f, "Armchair", C * at(-1, 0, -2) * back * turn(-0.3), nil, true)
		prop(f, "CoffeeTable", C * at(-9, 0, 3.2) * back, nil, true)
		prop(f, "TV", C * at(6, 0, -3) * back * turn(0.12), nil, true)
		prop(f, "FloorLamp", C * at(11, 0, -3.5) * back, nil, true)
		prop(f, "FloorLamp", C * at(12.6, 0, -2.6) * back * turn(1), 0.95, true)
		local rug = deco(f, V(6, 0.06, 4), C * at(-9, 0.05, 3.2) * turn(0.04), rgb(104, 46, 40), M.Fabric)
		rug.Name = "Rug"
		-- the folding table the owner sits behind, with the price list taped to it
		local t = C * at(4, 0, 5) * back
		local top = solid(f, V(6, 0.25, 2.6), t * at(0, 2.6, 0), rgb(196, 190, 176), M.SmoothPlastic)
		top.Name = "Counter"
		top:SetAttribute("Stock", "Furniture")
		T.tag(top, "StockStall") -- Server.Stores sells from it
		for _, c in { { -2.7, -1.1 }, { 2.7, -1.1 }, { -2.7, 1.1 }, { 2.7, 1.1 } } do
			deco(f, V(0.15, 2.5, 0.15), t * at(c[1], 1.25, c[2]), rgb(80, 80, 82), M.Metal)
		end
		prop(f, "Boxes", C * at(15, 0, 3) * turn(0.5), 0.8, true)
		board(f, V(9, 3, 0.3), C * at(15, 5.5, 7) * back, rgb(214, 204, 180), "MUEBLES\nUSED FURNITURE  CHEAP", rgb(150, 30, 28), Enum.Font.PermanentMarker)
	end)
end

function F.all()
	local said = {}
	for _, name in { "ground", "freeway", "freewayCars", "under", "corner", "mall", "bungalows", "palmera", "street", "homes", "shops", "skyline", "west", "kingsdale", "north", "hideouts", "border", "fenceRow", "fronteraWest", "farCity", "droneRuns", "yardSale" } do
		table.insert(said, name .. " > " .. tostring(F[name]()))
		task.wait()
	end
	return table.concat(said, "\n")
end

return F
