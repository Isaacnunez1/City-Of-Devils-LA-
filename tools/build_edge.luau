--[[
	EdgeBuilder: the strip along the desert edge, east of Jade Row and Barrio Ceniza (owner's map notes,
	2026-12-18: "give these areas more depth and details ... done with a purpose"). The kind of land at the
	edge of every LA-style city: lots nobody wants, used for storing things and selling them big.
	Only runs in Studio, after WorldBuilder, CityBuilder, JadeBuilder, CenizaBuilder and OilBuilder:
	  require(ServerStorage.EdgeBuilder).all()   then CityBuilder.streaming()
	  - E_Walks: a cracked sidewalk along the districts' east street where a yard opens onto it.
	  - E_Storage: Desert Lock Self Storage, rows of roll-up units behind a fence (east of Barrio Ceniza).
	  - E_Salvage: Ramos Auto Salvage, stacked wrecks, tyre piles, a crusher and a crane (east of Barrio Ceniza).
	  - E_Trucks: truck and trailer parking with a fuel shack (east of Jade Row).
	  - E_Signs: big billboards facing the city.
	  - E_Poles: wooden power poles down the edge, wired.
	Every car and truck here is scenery (props, never CurbCar).
	Same rules as CityBuilder: every "cf" is on the ground, fronts face -Z.
]]

local B = require(script.Parent.CityBuilder)
local T = B.tools
local solid, deco, cyl, words, at, turn, prop, model, stage, tag = T.solid, T.deco, T.cyl, T.words, T.at, T.turn, T.prop, T.model, T.stage, T.tag
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local WHITE, STEEL, DARK, CONCRETE = rgb(210, 206, 196), rgb(140, 142, 140), rgb(30, 30, 32), rgb(150, 146, 138)

local E = {}
E.EDGE = 1068.6 -- where Jade Row's and Barrio Ceniza's east street ends
E.STORAGE = { 1080, 1182, -352, -168 } -- x from / to, z from / to
E.SALVAGE = { 1080, 1190, -146, 40 }
E.TRUCKS = { 1080, 1172, -1186, -1010 }
E.WALKS = { { -1313, -891 }, { -368, 56 } } -- z spans of the districts' east edges
E.GATES = { { -262, -246 }, { -60, -40 }, { -1106, -1086 } } -- driveways across the sidewalk (z)
-- billboards: x, z, the ad (all made up)
E.BOARDS = {
	{ 1196, -950, "INJURED?  CALL RUBÉN SALAS\nABOGADO  ·  1-800-555-0144", rgb(242, 196, 40), rgb(26, 26, 30) },
	{ 1100, -640, "DESERT ROSE MOTEL\nVACANCY  ·  40 MI  ·  POOL", rgb(196, 70, 60), rgb(246, 232, 210) },
	{ 1100, -470, "LOS DIABLOS METRO\nRIDE THE 9  ·  $1.75", rgb(226, 220, 204), rgb(170, 84, 40) },
	{ 1208, -300, "TIO'S TIRES  ·  USED & NEW\nFROM $25  ·  NEXT EXIT", rgb(30, 30, 32), rgb(236, 196, 60) },
	{ 1210, -40, "WE BUY JUNK CARS\nCASH TODAY  ·  RAMOS SALVAGE", rgb(232, 226, 210), rgb(170, 30, 26) },
}

local function slab(f, box, color, mat, top)
	local w, d = box[2] - box[1], box[4] - box[3]
	return solid(f, V(w, 1.2, d), CFrame.new((box[1] + box[2]) / 2, (top or 0.05) - 0.6, (box[3] + box[4]) / 2), color, mat)
end

local function clear(box)
	workspace.Terrain:FillBlock(CFrame.new((box[1] + box[2]) / 2, 31, (box[3] + box[4]) / 2), V(box[2] - box[1] + 6, 60, box[4] - box[3] + 6), M.Air)
	local gone = 0
	for _, name in { "D_Scrub", "D_Buttes" } do
		local folder = workspace.City:FindFirstChild(name)
		for _, c in folder and folder:GetChildren() or {} do
			local p = c:IsA("Model") and c:GetPivot().Position or c:IsA("BasePart") and c.Position
			if p and p.X > box[1] - 8 and p.X < box[2] + 8 and p.Z > box[3] - 8 and p.Z < box[4] + 8 then
				c:Destroy()
				gone += 1
			end
		end
	end
	return gone
end

local function sign(f, cf, w, h, text, color, ink, legs)
	for _, x in { -w / 2 + 0.5, w / 2 - 0.5 } do
		deco(f, V(0.35, (legs or 3) + h, 0.35), cf * at(x, ((legs or 3) + h) / 2, 0.12), STEEL, M.Metal)
	end
	local s = deco(f, V(w, h, 0.18), cf * at(0, (legs or 3) + h / 2, 0), color, M.SmoothPlastic)
	words(s, text, ink, Enum.Font.GothamBold, Enum.NormalId.Front)
	return s
end

-- Chain-link round a box with gaps on the west side: gaps = { { z from, z to } }.
local function fenceBox(f, box, height, gaps, solidWest)
	T.fence(f, V(box[1], 0, box[3]), V(box[2], 0, box[3]), height)
	T.fence(f, V(box[2], 0, box[3]), V(box[2], 0, box[4]), height)
	T.fence(f, V(box[2], 0, box[4]), V(box[1], 0, box[4]), height)
	local from = box[3]
	local function piece(z0, z1)
		if z1 - z0 < 1 then
			return
		end
		if solidWest then -- corrugated sheet metal, sprayed on
			local len = z1 - z0
			local c = CFrame.new(box[1], 0, (z0 + z1) / 2)
			solid(f, V(0.4, height, len), c * at(0, height / 2, 0), rgb(124, 112, 96), M.CorrodedMetal)
			for z = -len / 2 + 2, len / 2 - 2, 4 do
				deco(f, V(0.5, height, 0.3), c * at(-0.1, height / 2, z), rgb(110, 98, 84), M.Metal)
			end
			T.scrawl(f, CFrame.new(box[1] - 0.25, 0, (z0 + z1) / 2) * turn(pi / 2), len - 4, math.max(1, math.floor(len / 30)))
		else
			T.fence(f, V(box[1], 0, z0), V(box[1], 0, z1), height)
		end
	end
	for _, g in gaps do
		piece(from, g[1])
		from = g[2]
	end
	piece(from, box[4])
end

local function lightPole(f, cf, tall)
	cyl(f, tall, 0.9, cf * at(0, tall / 2, 0), STEEL, M.Metal)
	deco(f, V(0.4, 0.4, 4), cf * at(0, tall, -2), STEEL, M.Metal)
	local lamp = deco(f, V(1.6, 0.7, 2.2), cf * at(0, tall - 0.4, -4), rgb(220, 200, 150), M.Neon)
	local light = Instance.new("SpotLight")
	light.Range, light.Brightness, light.Angle, light.Face = 50, 2, 80, Enum.NormalId.Bottom
	light.Color, light.Enabled = rgb(255, 184, 100), false
	light.Parent = lamp
	tag(lamp, "StreetLamp")
end

function E.walks()
	return stage("E_Walks", function(f)
		for _, w in E.WALKS do
			local cuts = {}
			for _, g in E.GATES do
				if g[1] > w[1] and g[2] < w[2] then
					table.insert(cuts, g)
				end
			end
			table.sort(cuts, function(a, b)
				return a[1] < b[1]
			end)
			local from = w[1]
			local function walk(z0, z1)
				if z1 - z0 > 1 then
					solid(f, V(6, 0.7, z1 - z0), CFrame.new(E.EDGE + 3, 0.25, (z0 + z1) / 2), CONCRETE, M.Concrete)
					deco(f, V(0.6, 0.72, z1 - z0), CFrame.new(E.EDGE + 0.3, 0.26, (z0 + z1) / 2), rgb(170, 166, 158), M.Concrete) -- kerb
				end
			end
			for _, g in cuts do
				walk(from, g[1])
				solid(f, V(6, 0.3, g[2] - g[1]), CFrame.new(E.EDGE + 3, 0.05, (g[1] + g[2]) / 2), rgb(84, 84, 82), M.Asphalt) -- driveway
				from = g[2]
			end
			walk(from, w[2])
			local r = Random.new(-w[1])
			for z = w[1] + 10, w[2] - 10, 34 do
				if r:NextNumber() < 0.45 then
					T.weeds(f, CFrame.new(E.EDGE + 5.8, 0.6, z) * turn(pi / 2), 12)
				end
			end
		end
	end)
end

-- One row of storage units: a long block with roll-up doors down both sides.
local DOORS = { rgb(176, 96, 54), rgb(70, 96, 120), rgb(176, 96, 54), rgb(150, 140, 120) }
local function units(f, c, len, r)
	solid(f, V(14, 10, len), c * at(0, 5, 0), rgb(196, 188, 170), M.Concrete)
	deco(f, V(15, 0.8, len + 1), c * at(0, 10.4, 0), rgb(120, 116, 108), M.Metal)
	for _, s in { -1, 1 } do
		for z = -len / 2 + 5, len / 2 - 5, 9 do
			local tone = DOORS[r:NextInteger(1, #DOORS)]
			local door = deco(f, V(0.2, 7.6, 7.2), c * at(s * 7.05, 3.8, z), tone, M.CorrodedMetal)
			for y = 0.6, 7.2, 0.9 do
				deco(f, V(0.25, 0.08, 7.2), c * at(s * 7.1, y, z), tone:Lerp(DARK, 0.3), M.Metal)
			end
			deco(f, V(0.3, 0.5, 0.4), c * at(s * 7.2, 0.6, z + 2.8), rgb(60, 60, 58), M.Metal) -- the lock hasp
			door.Name = "UnitDoor"
		end
		for z = -len / 2 + 20, len / 2 - 20, 40 do
			T.wallLamp(f, c * at(s * 7.4, 9.2, z) * turn(s * pi / 2))
		end
	end
end

function E.storage()
	local A = E.STORAGE
	local gone = clear(A)
	return stage("E_Storage", function(f)
		local r = Random.new(8)
		slab(f, A, rgb(96, 94, 90), M.Asphalt)
		fenceBox(f, A, 9, { E.GATES[1] })
		deco(f, V(A[1] - E.EDGE - 6, 0.3, 16), CFrame.new((E.EDGE + 6 + A[1]) / 2, 0.05, (E.GATES[1][1] + E.GATES[1][2]) / 2), rgb(84, 84, 82), M.Asphalt)
		for _, x in { 1104, 1130, 1156 } do
			units(f, CFrame.new(x, 0.05, -260), 150, r)
		end
		-- the office and the keypad at the gate
		local o = CFrame.lookAt(V(1092, 0.05, -228), V(1080, 0.05, -228))
		solid(f, V(14, 10, 10), o * at(0, 5, 0), rgb(214, 200, 176), M.Plaster)
		deco(f, V(15, 0.8, 11), o * at(0, 10.4, 0), rgb(150, 80, 60), M.Slate)
		local w = deco(f, V(7, 3.6, 0.2), o * at(-2, 5.4, -5.05), rgb(50, 56, 60), M.Glass)
		w.Transparency = 0.25
		tag(deco(f, V(6.6, 3.2, 0.1), o * at(-2, 5.4, -4.9), rgb(36, 36, 38), M.SmoothPlastic), "NightWindow")
		deco(f, V(3.4, 7.2, 0.2), o * at(4, 3.6, -5.05), rgb(120, 110, 96), M.Metal)
		T.wallLamp(f, o * at(4, 8.4, -5.4))
		solid(f, V(0.8, 4, 0.8), CFrame.new(1088, 2, -244), rgb(110, 112, 114), M.Metal)
		deco(f, V(0.9, 1.2, 0.9), CFrame.new(1088, 4.4, -244), DARK, M.Metal)
		sign(f, CFrame.lookAt(V(1076, 0.6, -270), V(1060, 0.6, -270)), 12, 4, "DESERT LOCK\nSELF STORAGE", rgb(232, 220, 196), rgb(176, 76, 40), 8)
		sign(f, CFrame.lookAt(V(1076, 0.6, -286), V(1060, 0.6, -286)), 8, 2.2, "UNITS AVAILABLE\nMONTH TO MONTH", rgb(176, 76, 40), rgb(240, 232, 214), 4)
		for _, z in { -340, -180 } do
			lightPole(f, CFrame.lookAt(V(1117, 0.05, z), V(1117, 0.05, -260)), 22)
		end
		T.dumpster(f, CFrame.lookAt(V(1172, 0.05, -175), V(1160, 0.05, -175)))
	end) .. (" | %d scrub cleared"):format(gone)
end

-- A pile of junk cars: some on their wheels, some on top of others, tilted.
local WRECKS = { "Wreck", "Beater1", "Beater2", "Beater3", "Beater4", "Beater5", "Car1", "Car3", "Car5", "Pickup1" }
local function pile(f, c, r, n)
	for k = 1, n do
		local base = c * at(r:NextNumber(-10, 10), 0, (k - (n + 1) / 2) * 8.5) * turn(pi / 2 + r:NextNumber(-0.2, 0.2))
		local car = prop(f, WRECKS[r:NextInteger(1, #WRECKS)], base, nil, true)
		car.Name = "Junked"
		car.Color = car.Color:Lerp(rgb(110, 84, 60), 0.4)
		if r:NextNumber() < 0.55 then
			local top = prop(f, WRECKS[r:NextInteger(1, #WRECKS)], base * at(r:NextNumber(-1, 1), car.Size.Y * 0.82, r:NextNumber(-1, 1)) * CFrame.Angles(r:NextNumber(-0.12, 0.12), r:NextNumber(-0.4, 0.4), r:NextNumber(-0.18, 0.18)), nil, true)
			top.Name = "Junked"
			top.Color = top.Color:Lerp(rgb(110, 84, 60), 0.5)
		end
	end
end

local function tyres(f, c, r)
	for k = 1, r:NextInteger(4, 9) do
		local p = c * at(r:NextNumber(-3, 3), 0, r:NextNumber(-3, 3))
		cyl(f, 0.9, 2.6, p * at(0, 0.45 + (k % 3) * 0.9, 0), rgb(28, 28, 30), M.Rubber) -- lying flat, stacked
	end
end

function E.salvage()
	local A = E.SALVAGE
	local gone = clear(A)
	return stage("E_Salvage", function(f)
		local r = Random.new(404)
		slab(f, A, rgb(118, 104, 84), M.Ground)
		fenceBox(f, A, 10, { E.GATES[2] }, true)
		deco(f, V(A[1] - E.EDGE - 6, 0.3, 20), CFrame.new((E.EDGE + 6 + A[1]) / 2, 0.05, (E.GATES[2][1] + E.GATES[2][2]) / 2), rgb(100, 90, 74), M.Ground)
		-- rows of wrecks
		for _, x in { 1104, 1134, 1164 } do
			pile(f, CFrame.new(x, 0.05, -100), r, 7)
			pile(f, CFrame.new(x, 0.05, 12), r, 3)
		end
		for _ = 1, 9 do
			tyres(f, CFrame.new(r:NextNumber(A[1] + 6, A[2] - 6), 0.05, r:NextNumber(-30, -18)), r)
		end
		-- the crusher: a heavy steel box with a lid, a cube of crushed cars beside it
		local cr = CFrame.new(1176, 0.05, -26) * turn(pi / 2)
		solid(f, V(10, 7, 22), cr * at(0, 3.5, 0), rgb(176, 140, 40), M.Metal)
		solid(f, V(10.4, 1.2, 22.4), cr * at(0, 8.2, 0) * CFrame.Angles(0, 0, 0.12), rgb(150, 116, 34), M.Metal)
		deco(f, V(10.2, 0.8, 22.2), cr * at(0, 1, 0), rgb(40, 34, 30), M.Metal)
		for k = 0, 2 do
			local cube = solid(f, V(4, 3, 7), cr * at(-9, 1.5 + k * 3, 6 - k * 0.4) * turn(r:NextNumber(-0.2, 0.2)), rgb(96, 76, 62), M.CorrodedMetal)
			cube.Name = "Crushed"
		end
		-- the crane: an old truck crane with its boom up
		local tc = CFrame.new(1150, 0.05, -40) * turn(0.6)
		prop(f, "Pickup1", tc, 1.3, true)
		local base = (tc * at(0, 6.6, 4)).Position
		local tip = (tc * at(0, 30, 24)).Position
		local boom = solid(f, V(1.4, 1.4, (tip - base).Magnitude), CFrame.lookAt((base + tip) / 2, tip), rgb(196, 160, 46), M.Metal)
		boom.Name = "Boom"
		deco(f, V(0.12, 18, 0.12), CFrame.new(tip - V(0, 9, 0)), DARK, M.Metal)
		cyl(f, 1.2, 2.6, CFrame.new(tip - V(0, 18.6, 0)), DARK, M.Metal) -- the magnet
		-- the office shack, its sign, a guard dog's house
		local o = CFrame.lookAt(V(1094, 0.05, -18), V(1080, 0.05, -18))
		solid(f, V(12, 9, 16), o * at(0, 4.5, 0), rgb(150, 134, 110), M.CorrodedMetal)
		deco(f, V(13, 0.6, 17), o * at(0, 9.2, 0) * CFrame.Angles(0.06, 0, 0), rgb(110, 100, 86), M.CorrodedMetal)
		deco(f, V(3.4, 7, 0.2), o * at(3, 3.5, -8.05), rgb(96, 84, 70), M.Wood)
		local w = deco(f, V(4, 2.6, 0.2), o * at(-3, 5, -8.05), rgb(50, 56, 60), M.Glass)
		w.Transparency = 0.3
		tag(deco(f, V(3.6, 2.2, 0.1), o * at(-3, 5, -7.9), rgb(36, 36, 38), M.SmoothPlastic), "NightWindow")
		T.wallLamp(f, o * at(3, 7.8, -8.4))
		local dh = CFrame.new(1092, 0.05, -50)
		solid(f, V(3, 2.6, 4), dh * at(0, 1.3, 0), rgb(120, 90, 60), M.WoodPlanks)
		deco(f, V(1.4, 1.6, 0.1), dh * at(0, 1, -2.05), DARK, M.SmoothPlastic)
		sign(f, CFrame.lookAt(V(1076, 0.6, -70), V(1060, 0.6, -70)), 12, 4, "RAMOS AUTO SALVAGE\nU-PULL-IT  ·  WE BUY JUNK", rgb(232, 196, 52), rgb(30, 30, 32), 7)
		sign(f, CFrame.lookAt(V(1079.5, 0.05, -34), V(1060, 0.05, -34)), 5, 1.6, "BEWARE OF DOG", rgb(232, 226, 210), rgb(170, 30, 26), 2)
		for _, z in { -130, 26 } do
			lightPole(f, CFrame.lookAt(V(1130, 0.05, z), V(1130, 0.05, -50)), 24)
		end
	end) .. (" | %d scrub cleared"):format(gone)
end

function E.trucks()
	local A = E.TRUCKS
	local gone = clear(A)
	return stage("E_Trucks", function(f)
		local r = Random.new(616)
		slab(f, A, rgb(104, 100, 92), M.Pebble)
		fenceBox(f, A, 8, { E.GATES[3] })
		deco(f, V(A[1] - E.EDGE - 6, 0.3, 20), CFrame.new((E.EDGE + 6 + A[1]) / 2, 0.05, (E.GATES[3][1] + E.GATES[3][2]) / 2), rgb(84, 84, 82), M.Asphalt)
		-- trailers in a row along the back fence, cabs and box trucks in front of them
		local TINTS = { rgb(150, 54, 44), rgb(60, 90, 120), rgb(176, 170, 156), rgb(88, 110, 70), rgb(196, 140, 52) }
		for z = A[3] + 14, A[4] - 14, 13 do
			if r:NextNumber() < 0.85 then
				local c = CFrame.new(A[2] - 18, 1.4, z) * turn(pi / 2)
				T.container(f, c, TINTS[r:NextInteger(1, #TINTS)])
				for _, x in { -2.6, 2.6 } do
					for _, zz in { 6.5, 8.6 } do
						local wheel = deco(f, V(1, 2.8, 2.8), c * at(x, -0.1, zz), DARK, M.Rubber)
						wheel.Shape = Enum.PartType.Cylinder
					end
					solid(f, V(0.4, 1.4, 0.4), c * at(x, -0.7, -6), STEEL, M.Metal) -- landing legs
				end
			end
		end
		for z = A[3] + 20, A[4] - 20, 15 do
			local k = r:NextNumber()
			if k < 0.35 then
				prop(f, "SemiCab", CFrame.new(1118, 0.05, z) * turn(pi / 2 + r:NextNumber(-0.05, 0.05)), nil, true)
			elseif k < 0.6 then
				prop(f, "BoxTruck", CFrame.new(1118, 0.05, z) * turn(-pi / 2 + r:NextNumber(-0.05, 0.05)), nil, true)
			end
		end
		-- the fuel shack by the gate
		local o = CFrame.lookAt(V(1092, 0.05, -1130), V(1080, 0.05, -1130))
		solid(f, V(10, 9, 12), o * at(0, 4.5, 0), rgb(186, 176, 156), M.Concrete)
		deco(f, V(11, 0.6, 13), o * at(0, 9.3, 0), rgb(90, 86, 80), M.Metal)
		deco(f, V(3.2, 7, 0.2), o * at(2.6, 3.5, -6.05), rgb(96, 100, 104), M.Metal)
		T.wallLamp(f, o * at(2.6, 7.8, -6.4))
		prop(f, "WaterTank", CFrame.new(1094, 0.05, -1160), 0.7, true)
		sign(f, CFrame.lookAt(V(1076, 0.6, -1070), V(1060, 0.6, -1070)), 11, 3.2, "TRUCK & TRAILER PARKING\nBY THE WEEK  ·  24 HR", rgb(30, 60, 96), rgb(236, 230, 214), 6)
		for _, z in { A[3] + 6, A[4] - 6 } do
			lightPole(f, CFrame.lookAt(V(1100, 0.05, z), V(1100, 0.05, (A[3] + A[4]) / 2)), 24)
		end
	end) .. (" | %d scrub cleared"):format(gone)
end

-- A billboard: two steel legs, a catwalk, the board, two lamps on arms. cf faces the readers (-Z).
local function billboard(f, cf, text, color, ink)
	local m = model(f, "Billboard")
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local H, W, D = 28, 44, 14
	for _, x in { -12, 12 } do
		solid(m, V(1.6, H, 1.6), cf * at(x, H / 2, 1), rgb(96, 98, 98), M.Metal)
		deco(m, V(3, 1.2, 3), cf * at(x, 0.6, 1), CONCRETE, M.Concrete)
	end
	solid(m, V(W + 1, D + 1, 0.8), cf * at(0, H + D / 2, 0.6), rgb(84, 86, 86), M.Metal)
	local board = deco(m, V(W, D, 0.2), cf * at(0, H + D / 2, 0.1), color, M.SmoothPlastic)
	words(board, text, ink, Enum.Font.GothamBlack, Enum.NormalId.Front)
	board:FindFirstChildOfClass("SurfaceGui").MaxDistance = 900
	-- peeling corners and a sun-faded strip
	deco(m, V(W, 2.4, 0.22), cf * at(0, H + 1.2, 0.08), color:Lerp(WHITE, 0.35), M.SmoothPlastic)
	deco(m, V(W + 2, 0.3, 2.6), cf * at(0, H - 0.2, -0.6), STEEL, M.DiamondPlate) -- the catwalk
	for x = -W / 2, W / 2, 4.4 do
		deco(m, V(0.12, 2.4, 0.12), cf * at(x, H + 1, -1.8), STEEL, M.Metal)
	end
	for _, x in { -14, 0, 14 } do
		deco(m, V(0.3, 0.3, 4), cf * at(x, H - 0.4, -2.4), STEEL, M.Metal)
		local lamp = deco(m, V(1.6, 0.6, 1), cf * at(x, H - 0.2, -4.4) * CFrame.Angles(0.9, 0, 0), rgb(220, 214, 190), M.Neon)
		local light = Instance.new("SpotLight")
		light.Range, light.Brightness, light.Angle, light.Face = 24, 1.6, 70, Enum.NormalId.Back
		light.Color, light.Enabled = rgb(255, 230, 190), false
		light.Parent = lamp
		tag(lamp, "StreetLamp")
	end
	return m
end

function E.signs()
	for _, b in E.BOARDS do
		clear({ b[1] - 14, b[1] + 14, b[2] - 4, b[2] + 4 })
	end
	return stage("E_Signs", function(f)
		for _, b in E.BOARDS do
			local y = 0
			local hit = workspace:Raycast(V(b[1], 300, b[2]), V(0, -400, 0))
			if hit then
				y = hit.Position.Y
			end
			billboard(f, CFrame.lookAt(V(b[1], y, b[2]), V(b[1] - 10, y, b[2])), b[3], b[4], b[5])
		end
	end)
end

function E.poles()
	return stage("E_Poles", function(f)
		for _, w in E.WALKS do
			local last
			for z = w[1] + 16, w[2] - 8, 70 do
				local cf = CFrame.new(E.EDGE + 8.4, 0, z) * CFrame.Angles(0, 0, (z % 3 - 1) * 0.02) -- cross arms across the line
				T.powerPole(f, cf)
				local top = (cf * at(0, 29.7, 0)).Position
				if last then
					for _, dx in { -3.6, 0, 3.6 } do
						T.wire(f, last + V(dx, 0, 0), top + V(dx, 0, 0))
					end
				end
				last = top
			end
		end
	end)
end

function E.all()
	local out = {}
	for _, step in { E.walks, E.storage, E.salvage, E.trucks, E.signs, E.poles } do
		local ok, r = pcall(step)
		table.insert(out, tostring(r))
		if not ok then
			break
		end
		task.wait()
	end
	return table.concat(out, "\n")
end

return E
