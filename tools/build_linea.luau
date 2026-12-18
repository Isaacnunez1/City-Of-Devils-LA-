--[[
	LineaBuilder: La Línea, the border town (docs/MAP.md, step 3), on the ground WorldBuilder
	keeps flat for it. Only runs in Studio, after CityBuilder, KitBuilder and WorldBuilder.roads:
	  require(ServerStorage.LineaBuilder).all()
	The grid is The Flats' grid: streets every 140 studs (x 490 to 1330, z 70 to 350), Desert
	Hwy 66 along the south side (z 468), the border fence at z 500, the checkpoint at x 910.
	Same rules as CityBuilder: every "cf" is on the ground, fronts face -Z.
]]

local CollectionService = game:GetService("CollectionService")

local B = require(script.Parent.CityBuilder)
local Kit = require(script.Parent.KitBuilder)
local T = B.tools
local solid, deco, cyl, ghost, words, at, turn, prop, picture, model, stage = T.solid, T.deco, T.cyl, T.ghost, T.words, T.at, T.turn, T.prop, T.picture, T.model, T.stage
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local SOUTH = turn(pi)
local CURB = 0.6
local STEEL, DARK, WHITE, YELLOW = rgb(98, 102, 106), rgb(38, 38, 42), rgb(232, 230, 224), rgb(206, 166, 52)
local DIRT, GRAVEL = rgb(136, 118, 94), rgb(128, 122, 112)
local rng = Random.new(6610)

local L = {}
L.AREA = { 472, 1350, 56, 500 } -- x from / to, z from / to (LINEA in WorldBuilder: no terrain here)
L.X = { 490, 630, 770, 910, 1050, 1190, 1330 } -- streets running north and south
L.Z = { 70, 210, 350 } -- streets running east and west
L.SHOULDER = 451 -- the last row of blocks stops here, short of Hwy 66 (z 468, 30 wide)
L.CHECK = 910 -- the road to the checkpoint
local HALF = 18.6 -- from the middle of a street to the curb

-- Pieces ---------------------------------------------------------------------------------
local function paint(f, size, cf, color, see) -- worn paint on the ground
	local p = deco(f, size, cf, color, M.Concrete)
	p.Transparency = see or rng:NextNumber(0.25, 0.5)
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
	return p
end

local function block(f, x0, x1, z0, z1) -- sidewalk all around, curbs on the street sides
	local m = model(f, "Block")
	local cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
	picture(solid(m, V(w, CURB, d), at(cx, CURB / 2, cz), rgb(134, 130, 123), M.Concrete), "GroundGrime", Enum.NormalId.Top, 47, 47, 0)
	for _, s in { { V(w + 0.8, CURB + 0.02, 0.9), at(cx, CURB / 2, z0) }, { V(w + 0.8, CURB + 0.02, 0.9), at(cx, CURB / 2, z1) }, { V(0.9, CURB + 0.02, d), at(x0, CURB / 2, cz) }, { V(0.9, CURB + 0.02, d), at(x1, CURB / 2, cz) } } do
		solid(m, s[1], s[2], rgb(178, 175, 168), M.Concrete)
	end
	for x = x0 + 8, x1 - 4, 8.5 do -- the joints in the sidewalk
		deco(m, V(0.14, 0.04, 9.2), at(x, CURB + 0.01, z0 + 5), rgb(112, 109, 104), M.Concrete)
		deco(m, V(0.14, 0.04, 9.2), at(x, CURB + 0.01, z1 - 5), rgb(112, 109, 104), M.Concrete)
	end
	return m
end

local function board(f, size, cf, color, text, ink, font) -- a painted sign on two posts. cf = on the ground, the words face -Z
	local m = model(f, "Sign")
	local y = size.Y / 2 + 6
	for _, x in { -size.X / 2 + 1, size.X / 2 - 1 } do
		solid(m, V(0.5, y + size.Y / 2, 0.5), cf * at(x, (y + size.Y / 2) / 2, 0.4), STEEL, M.Metal)
	end
	local p = solid(m, size, cf * at(0, y, 0), color, M.Metal)
	words(p, text, ink, font or Enum.Font.Oswald)
	picture(deco(m, size + V(0.02, 0.02, 0.02), cf * at(0, y, 0), color), "WallGrime", Enum.NormalId.Front, 14, size.Y, 0.3).Transparency = 1
	return m
end

local function greenSign(f, size, cf, text) -- the green highway kind, white letters
	local m = board(f, size, cf, rgb(36, 92, 62), text, rgb(232, 232, 222), Enum.Font.GothamBold)
	deco(m, size + V(0.4, 0.4, -0.1), cf * at(0, size.Y / 2 + 6, 0.05), rgb(220, 220, 214), M.Metal)
	return m
end

local function shoes(f, low, across) -- a pair over the wire
	for _, d in { -0.5, 0.5 } do
		deco(f, V(0.08, 2, 0.08), CFrame.new(low + V(0, -1, 0) + across * d), WHITE, M.Fabric)
		prop(f, "Shoes" .. rng:NextInteger(1, 3), CFrame.new(low + V(0, -2.9, 0) + across * d * 1.5) * turn(rng:NextNumber(0, 6)), 1.2).CastShadow = false
	end
end

local function poles(f, z, x0, x1) -- wooden poles with three wires, along a curb
	local tops = {}
	for x = x0, x1, 70 do
		local c = at(x, CURB, z) * turn(pi / 2) -- the cross arm across the street, the wires along it
		T.powerPole(f, c)
		table.insert(tops, c * at(0, 29.2, 0))
	end
	for i = 1, #tops - 1 do
		for _, dx in { -3.4, 0, 3.4 } do
			local low = T.wire(f, (tops[i] * at(dx, 0, 0)).Position, (tops[i + 1] * at(dx, 0, 0)).Position)
			if dx == 0 and i % 3 == 1 and low then
				shoes(f, low, V(0, 0, 1))
			end
		end
	end
end

local function place(f, name, cf, scale, skip)
	local m = Kit.place(name, f, CFrame.new(), rng:NextInteger(1, #Kit.Looks[name]), skip)
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	return m
end

local function rename(m, texts) -- new words on a building's signs, in the order the kit made them
	local k = 0
	for _, d in m:GetDescendants() do
		if d:IsA("TextLabel") and d.Parent.Parent and (d.Parent.Parent.Name == "Name" or d.Parent.Parent.Name == "Sign") then
			k += 1
			if texts[k] then
				d.Text = texts[k]
			end
		end
	end
end

local function stall(f, cf, color) -- a swap meet stall: four poles, a tarp, a table of stuff
	local m = model(f, "Stall")
	for _, c in { { -5, -4 }, { 5, -4 }, { -5, 4 }, { 5, 4 } } do
		ghost(solid(m, V(0.3, 7.4, 0.3), cf * at(c[1], 3.7, c[2]), STEEL, M.Metal))
	end
	local tarp = deco(m, V(11, 0.15, 9), cf * at(0, 7.5, 0) * CFrame.Angles(0.06, 0, 0), color, M.Fabric)
	tarp.CastShadow = true
	solid(m, V(8, 0.3, 3), cf * at(0, 2.6, -1.5), rgb(120, 96, 70), M.Wood)
	for _, x in { -3.6, 3.6 } do
		solid(m, V(0.3, 2.6, 2.6), cf * at(x, 1.3, -1.5), rgb(90, 90, 92), M.Metal)
	end
	for k = 1, rng:NextInteger(4, 8) do -- whatever they're selling: boxes, rolled blankets, tools
		local s = V(rng:NextNumber(0.6, 1.6), rng:NextNumber(0.3, 1.2), rng:NextNumber(0.6, 1.4))
		deco(m, s, cf * at(rng:NextNumber(-3.4, 3.4), 2.75 + s.Y / 2, -1.5 + rng:NextNumber(-0.8, 0.8)) * turn(rng:NextNumber(0, 3)), ({ rgb(150, 60, 50), rgb(60, 90, 130), rgb(200, 180, 130), rgb(80, 110, 70), rgb(40, 40, 44), rgb(190, 120, 60) })[rng:NextInteger(1, 6)], M.Fabric)
	end
	if rng:NextNumber() < 0.6 then
		prop(m, "Bench", cf * at(0, 0, 2.5), 0.8, true)
	end
end

local function cone(f, cf)
	local c = deco(f, V(1.1, 0.12, 1.1), cf * at(0, 0.06, 0), rgb(214, 92, 34), M.SmoothPlastic)
	for k, r in { 0.84, 0.64, 0.44 } do -- a stack of narrowing rings, a white band in the middle
		T.cyl(f, 0.66, r, cf * at(0, 0.12 + (k - 0.5) * 0.66, 0), k == 2 and WHITE or rgb(226, 104, 40), M.SmoothPlastic)
	end
	return c
end

-- The ground: one sheet of asphalt, blocks of sidewalk on it, paint, lamps and wires -------------
function L.ground()
	local city = workspace.City
	local a = L.AREA
	local gone = 0
	local sky = city:FindFirstChild("FarCity") and city.FarCity:FindFirstChild("Skyline")
	for _, p in sky and sky:GetDescendants() or {} do -- the far shapes stood in for the town until now
		if p:IsA("BasePart") and p.Parent and p.Position.X > a[1] - 30 and p.Position.X < a[2] + 30 and p.Position.Z > a[3] and p.Position.Z < a[4] then
			p:Destroy()
			gone += 1
		end
	end
	return stage("L_Ground", function(f)
		local tar = solid(f, V(a[2] - a[1], 4, a[4] - a[3]), at((a[1] + a[2]) / 2, -2.02, (a[3] + a[4]) / 2), rgb(176, 172, 168), M.Asphalt)
		tar.Name = "Asphalt"
		picture(tar, "GroundGrime", Enum.NormalId.Top, 64, 64, 0.3)
		-- dirt between the highway and the border fence
		local strip = solid(f, V(a[2] - a[1], 0.3, 15), at((a[1] + a[2]) / 2, 0.1, 492), DIRT, M.Ground)
		picture(strip, "GroundGrime", Enum.NormalId.Top, 44, 44, 0.1)
		litter(f, V(a[2] - a[1], 0.02, 15), at((a[1] + a[2]) / 2, 0.3, 492))
		for i = 1, #L.X - 1 do
			for j = 1, #L.Z do
				local x0, x1 = L.X[i] + HALF, L.X[i + 1] - HALF
				local z0, z1 = L.Z[j] + HALF, j < #L.Z and L.Z[j + 1] - HALF or L.SHOULDER
				block(f, x0, x1, z0, z1)
				for x = x0 + 24, x1 - 20, 56 do -- lamps on the north and south curbs, the arm over the street
					T.streetLamp(f, at(x, CURB, z0 + 1.6))
					T.streetLamp(f, at(x, CURB, z1 - 1.6) * SOUTH)
				end
				if rng:NextNumber() < 0.7 then
					prop(f, "TrashPile", at(rng:NextNumber(x0 + 10, x1 - 10), CURB, z0 + 2.4) * turn(rng:NextNumber(-0.4, 0.4)), rng:NextNumber(0.8, 1.15))
				end
				litter(f, V(x1 - x0, 0.02, 3), at((x0 + x1) / 2, 0.05, z0 - 2.6))
			end
		end
		-- the double yellow line down every street, between the corners
		for _, x in L.X do
			for j = 1, #L.Z do
				local z0, z1 = L.Z[j] + HALF, j < #L.Z and L.Z[j + 1] - HALF or L.SHOULDER
				for _, o in { -0.4, 0.4 } do
					paint(f, V(0.35, 0.06, z1 - z0), at(x + o, 0.03, (z0 + z1) / 2), YELLOW)
				end
			end
		end
		for _, z in L.Z do
			for i = 1, #L.X - 1 do
				local x0, x1 = L.X[i] + HALF, L.X[i + 1] - HALF
				for _, o in { -0.4, 0.4 } do
					paint(f, V(x1 - x0, 0.06, 0.35), at((x0 + x1) / 2, 0.03, z + o), YELLOW)
				end
			end
		end
		-- stop lines and crosswalks where the checkpoint road meets the highway
		for k = -6, 6 do
			paint(f, V(1.4, 0.06, 7), at(L.CHECK + k * 2.4, 0.03, L.SHOULDER - 4), WHITE, 0.3)
		end
		for _, z in { L.Z[1] + HALF + 1, L.Z[2] + HALF + 1 } do
			poles(f, z, L.X[1] + 10, L.X[#L.X] - 10)
		end
	end) .. " | far shapes taken away: " .. gone
end

-- Homes: the north row is bare dirt here, packed with small houses by InfillBuilder.linea() (the owner
-- wants it crowded: Dec 17). Apartments in the middle row east of B6. -------------------------------
function L.homes()
	return stage("L_Homes", function(f)
		for i = 1, #L.X - 1 do
			local x0, x1 = L.X[i] + HALF, L.X[i + 1] - HALF
			local z0, z1 = L.Z[1] + HALF, L.Z[2] - HALF
			lot(f, x1 - x0 - 16, z1 - z0 - 16, at((x0 + x1) / 2, CURB, (z0 + z1) / 2), DIRT, M.Ground)
		end
		for i = 5, 6 do -- apartments facing north, parking behind
			local x0, x1 = L.X[i] + HALF, L.X[i + 1] - HALF
			local z0, z1 = L.Z[2] + HALF, L.Z[3] - HALF
			place(f, "Apartments", at((x0 + x1) / 2, CURB, z0 + 27.4), 0.95, { Inside = true })
			lot(f, x1 - x0 - 2, 44, at((x0 + x1) / 2, CURB, z1 - 23), GRAVEL, M.Concrete)
			for k = 0, 4 do
				paint(f, V(0.35, 0.05, 15), at(x0 + 14 + k * 17, CURB + 0.1, z1 - 12), WHITE)
			end
			for k = 0, rng:NextInteger(1, 3) do
				T.car(f, at(x0 + 22 + k * 17, CURB, z1 - 12) * turn(pi + rng:NextNumber(-0.06, 0.06)))
			end
			T.dumpster(f, at(x1 - 8, CURB, z1 - 36) * turn(-pi / 2))
		end
	end)
end

-- The strip along Hwy 66: what a border town sells to people on their way across --------------------
function L.strip()
	return stage("L_Strip", function(f)
		local z0, z1 = L.Z[3] + HALF, L.SHOULDER
		local function back(x0, x1, depth) -- the lot behind, on the north side of the block
			lot(f, x1 - x0 - 2, depth, at((x0 + x1) / 2, CURB, z0 + depth / 2 + 1), DIRT, M.Ground)
		end
		for i = 1, #L.X - 1 do
			local x0, x1 = L.X[i] + HALF, L.X[i + 1] - HALF
			local cx = (x0 + x1) / 2
			if i == 2 or i == 3 then -- strip malls, the fronts to the highway
				local m = place(f, "StripMall", at(cx, CURB, 427.8) * SOUTH, 0.88)
				rename(m, i == 2 and { "LAVANDERÍA", "TACOS EL GÜERO", "CELULARES", "CASA DE CAMBIO" } or { "LAVANDERÍA 24 HRS", "MARISCOS", "ENVÍOS · CELULARES", "SEGUROS AUTO" })
				back(x0, x1, 40)
			elseif i == 6 then -- apartments over the highway
				place(f, "Apartments", at(cx, CURB, 423.6) * SOUTH, 0.95, { Inside = true })
				back(x0, x1, 26)
			else -- a corner store at the west end of the block, a lot beside it
				local names = ({ [1] = { "Mini Super", "La Línea" }, [4] = { "Agente", "Aduanal" }, [5] = { "Curiosidades", "Recuerdos" } })[i]
				local m = place(f, "CornerStore", at(x0 + 31.3, CURB, 426) * SOUTH, 1)
				rename(m, names)
				back(x0, x1, 30)
				local yard = lot(f, x1 - x0 - 66, 46, at(x1 - (x1 - x0 - 66) / 2 - 1, CURB, 426), i == 4 and GRAVEL or DIRT, i == 4 and M.Concrete or M.Ground)
				yard.Name = "Yard"
				if i == 4 then -- the customs broker's yard: trucks waiting for their papers
					for k = 0, 1 do
						T.car(f, at(x0 + 72 + k * 15, CURB, 430) * turn(rng:NextNumber(-0.05, 0.05)))
					end
					board(f, V(16, 3.4, 0.4), at(x0 + 80, CURB, 449) * SOUTH, rgb(220, 206, 160), "PAPELES · PERMISOS · FIANZAS", rgb(40, 50, 90))
				elseif i == 1 then
					T.palm(f, at(x1 - 10, CURB, 444), 36)
					T.palm(f, at(x1 - 22, CURB, 446), 28)
				else
					for k = 1, 3 do
						T.junk(f, at(x1 - 8 - k * 9, CURB, 420) * turn(rng:NextNumber(0, 6)))
					end
				end
			end
		end
	end)
end

-- Under B6: the swap meet, truck parking, the water tower -----------------------------------------
function L.under()
	return stage("L_Under", function(f)
		local z0, z1 = L.Z[2] + HALF, L.Z[3] - HALF
		local colors = { rgb(46, 84, 130), rgb(150, 50, 42), rgb(170, 140, 60), rgb(60, 110, 80), rgb(200, 196, 186), rgb(120, 60, 110) }
		for i = 1, 4 do
			local x0, x1 = L.X[i] + HALF, L.X[i + 1] - HALF
			local cx = (x0 + x1) / 2
			lot(f, x1 - x0 - 2, z1 - z0 - 2, at(cx, CURB, (z0 + z1) / 2), i == 2 and DIRT or GRAVEL, i == 2 and M.Ground or M.Concrete)
			if i == 2 then -- the swap meet, two rows of stalls clear of the freeway's columns
				for k = 0, 6 do
					stall(f, at(x0 + 9 + k * 14.2, CURB, z0 + 10), colors[rng:NextInteger(1, #colors)])
					stall(f, at(x0 + 9 + k * 14.2, CURB, z1 - 10) * SOUTH, colors[rng:NextInteger(1, #colors)])
				end
				board(f, V(22, 4, 0.4), at(cx, CURB, z0 + 1.2), rgb(214, 196, 150), "SWAP MEET · SÁB Y DOM", rgb(150, 40, 32), Enum.Font.PermanentMarker)
			elseif i == 1 or i == 3 then -- truck parking behind chain-link
				for _, s in { { x0 + 2, z0 + 2, x1 - 2, z0 + 2 }, { x0 + 2, z1 - 2, x1 - 2, z1 - 2 }, { x0 + 2, z0 + 2, x0 + 2, z1 - 2 } } do
					T.fence(f, V(s[1], CURB, s[2]), V(s[3], CURB, s[4]), 8)
				end
				for k = 0, 2 do
					T.car(f, at(x0 + 24 + k * 26, CURB, z0 + 16) * turn(pi / 2 + rng:NextNumber(-0.1, 0.1)))
				end
				for k = 1, 4 do
					prop(f, "TrashPile", at(rng:NextNumber(x0 + 10, x1 - 10), CURB, rng:NextNumber(z0 + 34, z1 - 10)) * turn(rng:NextNumber(0, 6)), rng:NextNumber(0.8, 1.2))
				end
				board(f, V(14, 3, 0.4), at(x1 - 12, CURB, z1 - 1) * SOUTH, rgb(222, 206, 160), "TRUCK PARKING  $10", rgb(40, 38, 36))
			else -- the water tower, past the end of B6
				local tw = at(1004, CURB, 300)
				for _, c in { { -7, -7 }, { 7, -7 }, { -7, 7 }, { 7, 7 } } do
					solid(f, V(1.2, 50, 1.2), tw * at(c[1] * 0.8, 25, c[2] * 0.8) * CFrame.Angles(c[2] * 0.004, 0, -c[1] * 0.004), rgb(90, 86, 80), M.Metal)
				end
				for _, y in { 14, 30 } do
					for _, s in { { 0, -5.6, 11.2, 0.4 }, { 0, 5.6, 11.2, 0.4 }, { -5.6, 0, 0.4, 11.2 }, { 5.6, 0, 0.4, 11.2 } } do
						deco(f, V(s[3], 0.4, s[4]), tw * at(s[1], y, s[2]), rgb(84, 80, 76), M.Metal)
					end
				end
				local tank = solid(f, V(20, 22, 22), tw * at(0, 61, 0) * CFrame.Angles(0, 0, pi / 2), rgb(178, 168, 146), M.CorrodedMetal)
				tank.Shape = Enum.PartType.Cylinder
				local cap = solid(f, V(4, 23, 23), tw * at(0, 73, 0) * CFrame.Angles(0, 0, pi / 2), rgb(150, 142, 124), M.CorrodedMetal)
				cap.Shape = Enum.PartType.Cylinder
				for _, r in { 0, pi } do -- the town's name, faded, and tags over it
					local band = deco(f, V(14, 5, 0.2), tw * turn(r) * at(0, 61, -11.05), rgb(178, 168, 146), M.Metal)
					band.Transparency = 1
					words(band, "LA LÍNEA", rgb(70, 66, 60), Enum.Font.Oswald)
				end
				T.scrawl(f, tw * at(0, 52, -11.2), 12, 1)
				for k = 0, 2 do
					T.car(f, at(x0 + 50 + k * 16, CURB, z1 - 14) * turn(pi))
				end
			end
		end
	end)
end

-- The checkpoint: inspection booths under a canopy, a bay where trucks get searched, a fenced lane ---
function L.checkpoint()
	local x = L.CHECK
	local roads = workspace.City:FindFirstChild("World_Roads")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { roads }
	local hit = roads and workspace:Raycast(V(x + 6, 60, 560), V(0, -120, 0), params)
	local y = hit and hit.Position.Y or 0.9
	return stage("L_Checkpoint", function(f)
		local plaza = solid(f, V(78, 1, 124), at(x, y - 0.52, 563), rgb(150, 146, 140), M.Asphalt)
		picture(plaza, "GroundGrime", Enum.NormalId.Top, 47, 47, 0.25)
		-- islands with a booth on each, one for each way
		for _, side in { -1, 1 } do
			local ix = x + side * 18.5
			solid(f, V(5, 0.7, 34), at(ix, y + 0.35, 560), rgb(196, 190, 176), M.Concrete)
			for _, z in { 543.4, 576.6 } do -- yellow bumpers on the ends
				solid(f, V(1.4, 3.4, 1.4), at(ix, y + 1.7, z), rgb(222, 180, 40), M.Metal)
			end
			local booth = model(f, "Booth")
			local bc = at(ix, y + 0.7, 556)
			solid(booth, V(4.6, 0.3, 6.6), bc * at(0, 0.15, 0), rgb(120, 116, 110), M.Concrete)
			for _, c in { { -2.1, -3.1 }, { 2.1, -3.1 }, { -2.1, 3.1 }, { 2.1, 3.1 } } do
				solid(booth, V(0.4, 8, 0.4), bc * at(c[1], 4, c[2]), rgb(200, 198, 190), M.Metal)
			end
			solid(booth, V(4.6, 3, 6.6), bc * at(0, 1.5, 0), rgb(200, 198, 190), M.Metal)
			local glass = solid(booth, V(4.2, 4.8, 6.2), bc * at(0, 5.4, 0), rgb(150, 170, 168), M.Glass)
			glass.Transparency = 0.6
			solid(booth, V(5.6, 0.5, 7.6), bc * at(0, 8.2, 0), rgb(176, 172, 164), M.Metal)
			local bulb = deco(booth, V(1.6, 0.2, 1.6), bc * at(0, 7.85, 0), rgb(255, 244, 220), M.Neon)
			local light = Instance.new("PointLight")
			light.Range, light.Brightness, light.Color, light.Shadows, light.Parent = 10, 0.8, rgb(255, 236, 200), false, bulb
			local stop = deco(booth, V(3.4, 1.2, 0.2), bc * at(0, 2.2, side > 0 and 3.35 or -3.35), rgb(170, 36, 30), M.Metal)
			words(stop, "STOP", WHITE, Enum.Font.GothamBlack, side > 0 and Enum.NormalId.Back or Enum.NormalId.Front)
			-- the arm across the lane, past the booth (down; the truck runs will work it)
			local lane = x + side * 7.5
			local post = solid(f, V(1.2, 3.6, 1.2), at(ix - side * 3, y + 1.8, side < 0 and 580 or 540), rgb(210, 206, 196), M.Metal)
			post.Name = "ArmPost"
			local arm = model(f, "Arm")
			for k = 0, 5 do
				local piece = deco(arm, V(2.2, 0.45, 0.45), at(ix - side * 3 - side * (1.6 + k * 2.2), y + 3.2, side < 0 and 580 or 540), k % 2 == 0 and rgb(196, 40, 34) or rgb(232, 230, 224), M.SmoothPlastic)
				piece.Name = "Arm"
			end
			arm:SetAttribute("Lane", lane)
		end
		-- the canopy over both lanes
		local roofY = y + 17
		for _, cx in { -36, 36 } do
			for _, cz in { 549, 571 } do
				T.cyl(f, roofY - y, 1.4, at(x + cx, y + (roofY - y) / 2, cz), rgb(196, 192, 184), M.Concrete)
			end
		end
		local roof = solid(f, V(80, 2, 32), at(x, roofY + 1, 560), rgb(204, 200, 192), M.Metal)
		picture(roof, "WallGrime", Enum.NormalId.Front, 34, 2, 0)
		for _, s in { { 544, "BORDER INSPECTION  ·  ALL VEHICLES STOP" }, { 576, "INSPECCIÓN  ·  ALTO" } } do
			local fascia = solid(f, V(80, 3.4, 0.6), at(x, roofY + 1, s[1]), rgb(36, 60, 92), M.Metal)
			words(fascia, s[2], rgb(232, 232, 222), Enum.Font.GothamBold, s[1] < 560 and Enum.NormalId.Front or Enum.NormalId.Back)
		end
		for k = -3, 3 do -- bright white lights under it, always on
			local tube = deco(f, V(6, 0.25, 0.8), at(x + k * 11, roofY - 0.1, 560), rgb(240, 244, 248), M.Neon)
			if k % 2 == 0 then
				local light = Instance.new("SpotLight")
				light.Face, light.Angle, light.Range, light.Brightness, light.Color, light.Shadows, light.Parent = Enum.NormalId.Bottom, 120, 30, 1.6, rgb(236, 242, 255), false, tube
			end
		end
		-- the bay to the side, where a truck gets pulled in and searched
		local bay = deco(f, V(16, 0.06, 34), at(x + 28, y + 0.02, 604), rgb(206, 166, 52), M.Concrete)
		bay.Transparency, bay.Name = 0.75, "InspectionBay"
		CollectionService:AddTag(bay, "InspectionBay")
		for _, bx in { -8, 8 } do
			paint(f, V(0.4, 0.06, 34), at(x + 28 + bx, y + 0.04, 604), YELLOW, 0.2)
		end
		local bayWords = deco(f, V(14, 0.06, 4), at(x + 28, y + 0.05, 589), WHITE)
		bayWords.Transparency = 1
		words(bayWords, "INSPECTION", rgb(224, 220, 206), Enum.Font.GothamBlack, Enum.NormalId.Top)
		for k = 0, 4 do
			cone(f, at(x + 19.5, y, 590 + k * 7))
		end
		for _, cz in { 590, 618 } do
			T.cyl(f, 14, 0.8, at(x + 37, y + 7, cz), STEEL, M.Metal)
		end
		solid(f, V(14, 0.8, 34), at(x + 30, y + 14.4, 604), rgb(176, 172, 164), M.Metal)
		-- the office, on the west side
		local office = model(f, "Office")
		local oc = at(x - 30, y, 610)
		solid(office, V(14, 10, 24), oc * at(0, 5, 0), rgb(196, 188, 170), M.Concrete)
		solid(office, V(15, 0.6, 25), oc * at(0, 10.3, 0), rgb(120, 116, 110), M.Concrete)
		deco(office, V(0.2, 7, 3.4), oc * at(7.05, 3.5, -6), rgb(70, 80, 90), M.Metal)
		for _, z in { 0, 6.5 } do
			local w = deco(office, V(0.2, 3, 4.4), oc * at(7.05, 5.6, z), rgb(30, 36, 40), M.Glass)
			w.Transparency = 0.2
		end
		picture(deco(office, V(14.1, 10.1, 24.1), oc * at(0, 5, 0), WHITE), "WallGrime", Enum.NormalId.Right, 20, 10, 0.2).Transparency = 1
		words(deco(office, V(0.2, 1.4, 6), oc * at(7.1, 8.4, -6), rgb(36, 60, 92), M.Metal), "OFFICE", WHITE, Enum.Font.GothamBold, Enum.NormalId.Front)
		-- the fenced lane to the other side: nobody walks round
		for _, fx in { -40, 40 } do
			T.fence(f, V(x + fx, 0, 502), V(x + fx, 0, 825), 12)
		end
		for z = 520, 800, 70 do
			T.streetLamp(f, CFrame.lookAt(V(x - 37, y, z), V(x - 36, y, z)))
			T.streetLamp(f, CFrame.lookAt(V(x + 37, y, z + 35), V(x + 36, y, z + 35)))
		end
		-- signs on the way in
		board(f, V(13, 4.4, 0.4), at(x - 22, 0, 488), rgb(36, 60, 92), "ALL TRUCKS\nMUST STOP", WHITE, Enum.Font.GothamBold)
		greenSign(f, V(16, 5, 0.4), CFrame.lookAt(V(848, 0, 491), V(847, 0, 491)), "BORDER CROSSING\nNEXT RIGHT  →")
		greenSign(f, V(16, 5, 0.4), CFrame.lookAt(V(972, CURB, 446), V(973, CURB, 446)), "←  BORDER CROSSING\nNEXT LEFT")
		greenSign(f, V(16, 5, 0.4), CFrame.lookAt(V(600, 0, 491), V(599, 0, 491)), "LA LÍNEA\nPOP. 8,410")
		greenSign(f, V(14, 4, 0.4), CFrame.lookAt(V(1250, CURB, 446), V(1251, CURB, 446)), "LA LÍNEA")
	end)
end

-- Life round the checkpoint (the owner, Dec 17: "way too empty and isolated"). The walkway for people
-- on foot outside the east fence, the pedestrian crossing on the fence line, and the other side's
-- shops facing the line of cars. The cars and the people are Client.Crossing and Server.Crossing.
L.WALK = { x = 959, top = 1.2, north = 516, south = 812 } -- Server.Crossing walks people along this
local OTHER_SIDE = { "CASA DE CAMBIO", "FARMACIA", "CURIOS", "SEGUROS AUTO", "DENTISTA", "TACOS EL GÜERO", "ARTESANIAS", "ABARROTES", "OPTICA", "CAMBIO $", "BOTICA", "RECUERDOS", "MARISCOS", "TORTILLERIA", "CELULARES", "PLATERIA" }
function L.crossing()
	local x = L.CHECK
	local Kit = require(script.Parent.KitBuilder)
	local r = Random.new(9191)
	return stage("L_Crossing", function(f)
		local w = L.WALK
		-- the walkway: raised concrete, its own fence on the outside, a roof over the last stretch
		local walk = solid(f, V(12, w.top + 1, w.south - w.north + 8), at(w.x, (w.top - 1) / 2, (w.north + w.south) / 2), rgb(170, 164, 152), M.Concrete)
		picture(walk, "GroundGrime", Enum.NormalId.Top, 30, 30, 0.1)
		T.fence(f, V(w.x + 6.4, w.top, w.north + 2), V(w.x + 6.4, w.top, w.south + 4), 10)
		for z = w.north + 30, w.south, 60 do
			T.streetLamp(f, CFrame.lookAt(V(w.x + 5.6, w.top, z), V(w.x - 1, w.top, z)))
		end
		for z = w.north + 4, w.north + 120, 12 do -- the covered stretch, where the line forms at rush hour
			for _, dx in { -5.6, 5.6 } do
				solid(f, V(0.5, 10, 0.5), at(w.x + dx, w.top + 5, z), rgb(120, 122, 124), M.Metal)
			end
		end
		local roof = solid(f, V(13, 0.5, 120), at(w.x, w.top + 10.2, w.north + 62), rgb(150, 154, 156), M.Metal)
		picture(roof, "WallGrime", Enum.NormalId.Top, 20, 20, 0.3)
		for z = w.north + 20, w.north + 110, 30 do -- the rails people queue between
			deco(f, V(0.2, 0.2, 26), at(w.x, w.top + 3, z), rgb(160, 162, 164), M.Metal)
		end
		-- the pedestrian crossing: a low hall on the fence line, doors at both ends
		local hall = model(f, "PedestrianCrossing")
		local hc = at(w.x + 4, 0, 501)
		local tone = rgb(196, 188, 172)
		for _, s in { { V(26, 14, 1), at(0, 7, -15) }, { V(26, 14, 1), at(0, 7, 15) }, { V(1, 14, 30), at(-13, 7, 0) }, { V(1, 14, 30), at(13, 7, 0) } } do
			local wall = solid(hall, s[1], hc * s[2], tone, M.Concrete)
			picture(wall, "WallGrime", Enum.NormalId.Front, 20, 14, 0.2)
		end
		solid(hall, V(28, 1, 32), hc * at(0, 14.5, 0), rgb(120, 116, 110), M.Concrete)
		solid(hall, V(26, w.top, 30), hc * at(0, w.top / 2, 0), rgb(150, 146, 140), M.Concrete)
		for _, z in { -15.6, 15.6 } do -- dark glass doors: you can't get through, they're the other country's
			local door = solid(hall, V(8, 9, 0.3), hc * at(-4, w.top + 4.5, z), rgb(30, 36, 40), M.Glass)
			door.Transparency = 0.15
			local sign = deco(hall, V(16, 2.4, 0.3), hc * at(0, 12, z + (z > 0 and 0.4 or -0.4)), rgb(36, 60, 92), M.Metal)
			words(sign, z < 0 and "PEDESTRIANS  ·  PEATONES" or "MÉXICO  ·  PEATONES", rgb(232, 232, 222), Enum.Font.GothamBold, z < 0 and Enum.NormalId.Front or Enum.NormalId.Back)
			local tube = deco(hall, V(6, 0.25, 0.6), hc * at(-4, 10, z + (z > 0 and 0.6 or -0.6)), rgb(240, 244, 248), M.Neon)
			local light = Instance.new("SpotLight")
			light.Face, light.Angle, light.Range, light.Brightness, light.Shadows, light.Parent = Enum.NormalId.Bottom, 120, 18, 1.2, false, tube
		end
		-- the other side: shop rows on both sides of the line, facing it, their signs in Spanish
		for _, side in { -1, 1 } do
			local face = side < 0 and x - 55 or x + 72 -- the middle of each row (east of the walkway on that side)
			local pad = solid(f, V(34, 1.6, 270), at(face, -0.2, 680), rgb(150, 144, 136), M.Concrete)
			picture(pad, "GroundGrime", Enum.NormalId.Top, 41, 41, 0.1)
			for z = 565, 800, 43 do
				local m = Kit.place("ShopRow", f, CFrame.lookAt(V(face + side * 3, 0.6, z), V(face + side * 3 - side, 0.6, z)), r:NextInteger(1, #Kit.Looks.ShopRow))
				Kit.reSign(m, r, OTHER_SIDE)
				m:SetAttribute("Shut", true)
			end
			for z = 560, 800, 48 do
				T.streetLamp(f, CFrame.lookAt(V(face - side * 15, 0.6, z), V(face - side * 20, 0.6, z)))
			end
		end
	end)
end

-- Fausto's alley (Server.Fausto, Shared.Smuggle.Alley): the checkpoint road's west fence opens at its
-- south end onto a short street, and the street onto an alley between the backs of the shop rows and
-- another row of backs. Dumpsters, a burnt-out car, tags, one bulb. Run after L.crossing.
L.ALLEY = { x0 = 778, x1 = 830, z0 = 556, z1 = 796, street = 822 }
function L.alley()
	local a = L.ALLEY
	local r = Random.new(5150)
	local Kit = require(script.Parent.KitBuilder)
	-- the gap in the road's west fence
	local check = workspace.City:FindFirstChild("L_Checkpoint")
	for _, m in check and check:GetChildren() or {} do
		if m.Name == "Fence" and math.abs(m:GetPivot().Position.X - 870) < 2 then
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					local z0, z1 = p.Position.Z - p.Size.Z / 2, p.Position.Z + p.Size.Z / 2
					if p.Size.Z > 40 and z1 > a.z1 - 2 then -- the long pieces: cut short
						local keep = a.z1 - 2 - z0
						p.Size = V(p.Size.X, p.Size.Y, keep)
						p.CFrame = CFrame.new(p.Position.X, p.Position.Y, z0 + keep / 2)
					elseif p.Position.Z > a.z1 - 2 then
						p:Destroy()
					end
				end
			end
		end
	end
	return stage("L_Alley", function(f)
		local top = 0.9
		-- the street and the alley floor
		local street = solid(f, V(896 - a.x0, 1.6, a.street - a.z1), at((896 + a.x0) / 2, top - 0.8, (a.z1 + a.street) / 2), rgb(58, 58, 60), M.Asphalt) -- to the checkpoint road
		picture(street, "GroundGrime", Enum.NormalId.Top, 30, 30, 0.1)
		litter(f, V(896 - a.x0, 0.02, a.street - a.z1), at((896 + a.x0) / 2, top + 0.01, (a.z1 + a.street) / 2))
		local floor = solid(f, V(a.x1 - a.x0 + 2, 1.6, a.z1 - a.z0), at((a.x0 + a.x1) / 2 + 1, top - 0.8, (a.z0 + a.z1) / 2), rgb(118, 112, 104), M.Concrete)
		picture(floor, "GroundGrime", Enum.NormalId.Top, 24, 24, 0.05)
		litter(f, V(22, 0.02, a.z1 - a.z0), at(818, top + 0.01, (a.z0 + a.z1) / 2))
		for _ = 1, 9 do -- stains, oil, old water
			paint(f, V(r:NextNumber(3, 8), 0.04, r:NextNumber(3, 10)), at(r:NextNumber(810, 827), top + 0.02, r:NextNumber(a.z0 + 10, a.z1 - 4)), rgb(40, 38, 36), r:NextNumber(0.35, 0.6))
		end
		-- the backs on the west side: two-storey shop rows turned round, their back doors and stairs on the alley
		local z = a.z0 + 22
		while z < a.z1 - 16 do
			local m = Kit.place("ShopRow", f, CFrame.lookAt(V(794, top, z), V(793, top, z)), r:NextInteger(1, #Kit.Looks.ShopRow))
			Kit.reSign(m, r, { "TALLER", "LLANTERA", "BODEGA", "SE RENTA", "HERRERIA", "ABARROTES" })
			m:SetAttribute("Shut", true)
			z += 40
		end
		for wz = a.z0 + 40, a.z1 - 20, 40 do -- cinder block between them, wire on top
			solid(f, V(1, 10, 4.4), at(806, top + 5, wz), rgb(150, 142, 132), M.Concrete)
		end
		-- the dead end
		local wall = solid(f, V(a.x1 - a.x0, 11, 1), at((a.x0 + a.x1) / 2, top + 5.5, a.z0), rgb(160, 150, 136), M.Concrete)
		picture(wall, "WallGrime", Enum.NormalId.Back, 16, 11, 0.2)
		T.scrawl(f, CFrame.lookAt(V((a.x0 + a.x1) / 2, top, a.z0 + 0.5), V((a.x0 + a.x1) / 2, top, a.z0 - 1)) * SOUTH, a.x1 - a.x0 - 2, 4)
		for x = a.x0 + 1, a.x1 - 1, 1.6 do -- razor wire
			deco(f, V(1.4, 0.8, 0.8), at(x, top + 11.4, a.z0) * CFrame.Angles(r:NextNumber(0, 3), 0, 0), rgb(120, 116, 110), M.DiamondPlate)
		end
		-- what's back here
		for _, d in { { 826, 612, false }, { 826, 668, true }, { 811, 742, false } } do
			T.dumpster(f, CFrame.lookAt(V(d[1], top, d[2]), V(d[1] + (d[1] > 820 and -1 or 1), top, d[2])), d[3])
		end
		for _ = 1, 6 do
			T.trashCan(f, at(r:NextNumber(808, 828), top, r:NextNumber(a.z0 + 8, a.z1 - 10)))
		end
		for _ = 1, 4 do
			T.junk(f, at(r:NextNumber(808, 828), top, r:NextNumber(a.z0 + 8, a.z1 - 10)))
		end
		for _, c in { { 812, 640 }, { 828, 724 }, { 813, 690 } } do -- pallets and crates
			local cf = at(c[1], top, c[2]) * turn(r:NextNumber(-0.4, 0.4))
			solid(f, V(4, 0.5, 4), cf * at(0, 0.25, 0), rgb(122, 96, 66), M.WoodPlanks)
			solid(f, V(2.4, 2.2, 2.4), cf * at(0.4, 1.6, 0.3), rgb(140, 112, 76), M.Wood)
		end
		local mattress = deco(f, V(4.4, 0.7, 6.4), at(809.5, top + 2.6, 600) * CFrame.Angles(0, 0.2, 1.1), rgb(176, 164, 140), M.Fabric)
		mattress.CanCollide = false
		local burnt = model(f, "CurbCar") -- somebody's car that didn't make it back
		T.prop(burnt, "Beater3", CFrame.lookAt(V(814, top - 0.8, 668), V(814, top - 0.8, 660)) * CFrame.Angles(0, 0, 0.03), nil, true)
		for _, p in burnt:GetDescendants() do
			if p:IsA("BasePart") then
				p.Color = rgb(44, 40, 38)
				if p:IsA("MeshPart") then
					p.TextureID = ""
				end
				p.Material = M.CorrodedMetal
			end
		end
		-- wires overhead, one bulb, a lamp at the mouth
		for wz = a.z0 + 30, a.z1, 34 do
			T.wire(f, V(806, top + 18, wz), V(831, top + 17, wz + r:NextNumber(-8, 8)))
		end
		T.wallLamp(f, at(806.6, top + 9, 700) * turn(-pi / 2))
		T.wallLamp(f, at(829.6, top + 8, 640) * turn(pi / 2))
		T.streetLamp(f, CFrame.lookAt(V(a.x1 + 4, top, a.z1 + 4), V(a.x1 + 4, top, a.z1 - 4)))
		T.streetLamp(f, CFrame.lookAt(V(850, top, a.street - 1), V(850, top, a.street - 9)))
		-- tags on the backs of the shop rows (east side)
		for wz = a.z0 + 30, a.z1 - 30, 43 do
			T.graffiti(f, CFrame.lookAt(V(830.4, top + 5, wz + 8), V(829, top + 5, wz + 8)), r:NextNumber(8, 13), ({ "ThrowSnoe", "ThrowDvls", "ThrowHek", "ThrowAsh" })[r:NextInteger(1, 4)])
		end
		local spot = deco(f, V(2, 0.1, 2), at(L.ALLEY_SPOT.X, top + 0.01, L.ALLEY_SPOT.Z), WHITE)
		spot.Name, spot.Transparency = "FaustoSpot", 1
	end)
end
L.ALLEY_SPOT = V(821, 0.9, 700) -- Shared.Smuggle.Alley

function L.all()
	local out = {}
	for _, step in { L.ground, L.homes, L.strip, L.under, L.checkpoint, L.crossing, L.alley } do
		local ok, r = pcall(step)
		table.insert(out, tostring(r))
		if not ok then
			break
		end
		task.wait()
	end
	return table.concat(out, "\n")
end

return L
