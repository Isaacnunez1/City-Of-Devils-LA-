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
		for _, z in { -188, -92, -48, 48, 92, 188 } do -- torn chain link along the edges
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

function F.all()
	local said = {}
	for _, name in { "ground", "freeway", "freewayCars", "under", "corner", "mall", "bungalows", "palmera", "street", "homes", "shops", "skyline" } do
		table.insert(said, name .. " > " .. tostring(F[name]()))
		task.wait()
	end
	return table.concat(said, "\n")
end

return F
