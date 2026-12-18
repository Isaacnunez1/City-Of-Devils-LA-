--[[
	CenizaBuilder: Barrio Ceniza (docs/MAP.md, step 4), right across R7 from The Flats: murals,
	bakeries, San Miguel Church, the second hood to fight over. Only runs in Studio, after CityBuilder,
	KitBuilder and FlatsBuilder.farCity:
	  require(ServerStorage.CenizaBuilder).all()   then InfillBuilder.ceniza(), I.curbs(), MuralBuilder.all()
	The grid is The Flats' grid carried east: streets every 140 studs (x 490 to 1050, z -350 to 70;
	z 70 is La Línea's north street). 4 columns x 3 rows = 12 blocks.
	Same rules as CityBuilder: every "cf" is on the ground, fronts face -Z.
]]

local B = require(script.Parent.CityBuilder)
local Kit = require(script.Parent.KitBuilder)
local T = B.tools
local solid, deco, cyl, words, at, turn, prop, picture, model, stage = T.solid, T.deco, T.cyl, T.words, T.at, T.turn, T.prop, T.picture, T.model, T.stage
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local SOUTH, EAST, WEST = turn(pi), turn(-pi / 2), turn(pi / 2)
local CURB = 0.6
local STEEL, WHITE, YELLOW = rgb(98, 102, 106), rgb(232, 230, 224), rgb(206, 166, 52)
local DIRT, GRAVEL = rgb(136, 118, 94), rgb(128, 122, 112)
local PLASTER, TILE = rgb(226, 214, 192), rgb(156, 86, 62)
local rng = Random.new(7720)

local C = {}
C.AREA = { 472, 1068.6, -368.6, 56 } -- x from / to, z from / to (La Línea's ground starts at z 56)
C.X = { 490, 630, 770, 910, 1050 } -- streets running north and south
C.Z = { -350, -210, -70, 70 } -- streets running east and west (70 is La Línea's)
local HALF = 18.6 -- from the middle of a street to the curb
C.WALK = 8 -- the sidewalk, curb to the lots
-- what's on each block (column, row): the rest is packed with houses by InfillBuilder.ceniza()
C.CHURCH = { 2, 2 } -- San Miguel, its plaza and the rectory (the far shape was at 700, -140)
C.CALLE = 3 -- the shops: the north side of every block in this row faces Calle San Miguel (z -70)
C.TOWERS = { { 4, 1 }, { 1, 1 } } -- apartments

local function blockOf(i, j)
	return C.X[i] + HALF, C.X[i + 1] - HALF, C.Z[j] + HALF, C.Z[j + 1] - HALF
end
C.blockOf = blockOf

-- Pieces (the same as La Línea's) ----------------------------------------------------------------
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

local function lot(f, wide, deep, cf, color, mat)
	local p = solid(f, V(wide, 0.1, deep), cf * at(0, 0.02, 0), color, mat)
	picture(p, "GroundGrime", Enum.NormalId.Top, 41, 41, 0.15)
	litter(f, V(wide, 0.02, deep), cf * at(0, 0.11, 0))
	return p
end

local function block(f, x0, x1, z0, z1)
	local m = model(f, "Block")
	local cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
	picture(solid(m, V(w, CURB, d), at(cx, CURB / 2, cz), rgb(134, 130, 123), M.Concrete), "GroundGrime", Enum.NormalId.Top, 47, 47, 0)
	for _, s in { { V(w + 0.8, CURB + 0.02, 0.9), at(cx, CURB / 2, z0) }, { V(w + 0.8, CURB + 0.02, 0.9), at(cx, CURB / 2, z1) }, { V(0.9, CURB + 0.02, d), at(x0, CURB / 2, cz) }, { V(0.9, CURB + 0.02, d), at(x1, CURB / 2, cz) } } do
		solid(m, s[1], s[2], rgb(178, 175, 168), M.Concrete)
	end
	for x = x0 + 8, x1 - 4, 8.5 do
		deco(m, V(0.14, 0.04, 9.2), at(x, CURB + 0.01, z0 + 5), rgb(112, 109, 104), M.Concrete)
		deco(m, V(0.14, 0.04, 9.2), at(x, CURB + 0.01, z1 - 5), rgb(112, 109, 104), M.Concrete)
	end
	return m
end

local function shoes(f, low, across)
	for _, d in { -0.5, 0.5 } do
		deco(f, V(0.08, 2, 0.08), CFrame.new(low + V(0, -1, 0) + across * d), WHITE, M.Fabric)
		prop(f, "Shoes" .. rng:NextInteger(1, 3), CFrame.new(low + V(0, -2.9, 0) + across * d * 1.5) * turn(rng:NextNumber(0, 6)), 1.2).CastShadow = false
	end
end

local function poles(f, z, x0, x1)
	local tops = {}
	for x = x0, x1, 70 do
		local c = at(x, CURB, z) * turn(pi / 2)
		T.powerPole(f, c)
		table.insert(tops, c * at(0, 29.2, 0))
	end
	for i = 1, #tops - 1 do
		for _, dx in { -3.4, 0, 3.4 } do
			local low = T.wire(f, (tops[i] * at(dx, 0, 0)).Position, (tops[i + 1] * at(dx, 0, 0)).Position)
			if dx == 0 and i % 2 == 1 and low then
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

-- The ground: asphalt, the blocks, paint, lamps, poles and wires --------------------------------
function C.ground()
	local city = workspace.City
	local a = C.AREA
	local gone = 0
	local sky = city:FindFirstChild("FarCity") and city.FarCity:FindFirstChild("Skyline")
	for _, p in sky and sky:GetDescendants() or {} do -- the far shapes (and the far church) stood in for the barrio until now
		if p:IsA("BasePart") and p.Parent and p.Position.X > a[1] and p.Position.X < a[2] + 20 and p.Position.Z > a[3] - 20 and p.Position.Z < a[4] then
			p:Destroy()
			gone += 1
		end
	end
	return stage("C_Ground", function(f)
		local tar = solid(f, V(a[2] - a[1], 4, a[4] - a[3]), at((a[1] + a[2]) / 2, -2.02, (a[3] + a[4]) / 2), rgb(172, 168, 164), M.Asphalt)
		tar.Name = "Asphalt"
		picture(tar, "GroundGrime", Enum.NormalId.Top, 64, 64, 0.3)
		for i = 1, #C.X - 1 do
			for j = 1, #C.Z - 1 do
				local x0, x1, z0, z1 = blockOf(i, j)
				block(f, x0, x1, z0, z1)
				for x = x0 + 24, x1 - 20, 56 do
					T.streetLamp(f, at(x, CURB, z0 + 1.6))
					T.streetLamp(f, at(x, CURB, z1 - 1.6) * SOUTH)
				end
				if rng:NextNumber() < 0.75 then
					prop(f, "TrashPile", at(rng:NextNumber(x0 + 10, x1 - 10), CURB, z0 + 2.4) * turn(rng:NextNumber(-0.4, 0.4)), rng:NextNumber(0.8, 1.15))
				end
				litter(f, V(x1 - x0, 0.02, 3), at((x0 + x1) / 2, 0.05, z0 - 2.6))
				litter(f, V(3, 0.02, z1 - z0), at(x0 - 2.6, 0.05, (z0 + z1) / 2))
			end
		end
		for _, x in C.X do -- double yellow lines between the corners
			for j = 1, #C.Z - 1 do
				local z0, z1 = C.Z[j] + HALF, C.Z[j + 1] - HALF
				for _, o in { -0.4, 0.4 } do
					paint(f, V(0.35, 0.06, z1 - z0), at(x + o, 0.03, (z0 + z1) / 2), YELLOW)
				end
			end
		end
		for j = 1, #C.Z - 1 do
			local z = C.Z[j]
			for i = 1, #C.X - 1 do
				local x0, x1 = C.X[i] + HALF, C.X[i + 1] - HALF
				for _, o in { -0.4, 0.4 } do
					paint(f, V(x1 - x0, 0.06, 0.35), at((x0 + x1) / 2, 0.03, z + o), YELLOW)
				end
			end
		end
		for _, x in C.X do -- crosswalks at every corner on Calle San Miguel
			for _, s in { -1, 1 } do
				for k = -5, 5 do
					paint(f, V(7, 0.06, 1.4), at(x + s * (HALF + 4), 0.03, C.Z[3] + k * 3), WHITE, 0.35)
				end
			end
		end
		for _, z in { C.Z[1] + HALF + 1, C.Z[2] + HALF + 1, C.Z[3] + HALF + 1 } do
			poles(f, z, C.X[1] + 10, C.X[#C.X] - 10)
		end
	end) .. " | far shapes taken away: " .. gone
end

-- San Miguel: the church everybody knows from far off, its plaza, the rectory ---------------------
local function tower(f, cf, h)
	local m = model(f, "BellTower")
	solid(m, V(12, h, 12), cf * at(0, h / 2, 0), PLASTER, M.Plaster)
	solid(m, V(13, 1.2, 13), cf * at(0, h + 0.6, 0), rgb(206, 194, 170), M.Plaster)
	-- the bell room: four arches open to the sky (posts at the corners)
	for _, c in { { -5, -5 }, { 5, -5 }, { -5, 5 }, { 5, 5 } } do
		solid(m, V(2.4, 9, 2.4), cf * at(c[1], h + 5.7, c[2]), PLASTER, M.Plaster)
	end
	solid(m, V(12.6, 1.4, 12.6), cf * at(0, h + 10.9, 0), rgb(206, 194, 170), M.Plaster)
	local bell = cyl(m, 3.6, 2, cf * at(0, h + 6.2, 0) * CFrame.Angles(0, 0, pi / 2), rgb(120, 96, 52), M.Metal)
	bell.Name = "Bell"
	local dome = solid(m, V(9, 9, 9), cf * at(0, h + 12, 0), TILE, M.Slate)
	dome.Shape = Enum.PartType.Ball
	solid(m, V(0.6, 6, 0.6), cf * at(0, h + 18, 0), rgb(60, 56, 50), M.Metal)
	solid(m, V(3, 0.6, 0.6), cf * at(0, h + 19.4, 0), rgb(60, 56, 50), M.Metal)
	return m
end

function C.church()
	return stage("C_Church", function(f)
		local x0, x1, z0, z1 = blockOf(C.CHURCH[1], C.CHURCH[2])
		local cx = (x0 + x1) / 2
		-- the plaza (atrio) on the south half, the church behind it facing south onto Calle San Miguel
		local plaza = solid(f, V(x1 - x0 - 2, 0.15, 46), at(cx, CURB + 0.05, z1 - 24), rgb(176, 150, 124), M.Pavement)
		plaza.Name = "Plaza"
		picture(plaza, "GroundGrime", Enum.NormalId.Top, 30, 30, 0.2)
		local base = at(cx, CURB, z1 - 72) * SOUTH -- the front door faces south (local -Z after the turn)
		local nave = model(f, "SanMiguel")
		local w, d, h = 34, 64, 30
		solid(nave, V(w, h, d), base * at(0, h / 2, 0), PLASTER, M.Plaster)
		picture(deco(nave, V(w + 0.05, h, d + 0.05), base * at(0, h / 2, 0), PLASTER), "WallGrime", Enum.NormalId.Front, 20, h, 0.25).Transparency = 1
		for _, s in { -1, 1 } do -- the tile roof
			solid(nave, V(w / 2 + 3, 1.4, d + 2), base * at(s * w / 4, h + 4.6, 0) * CFrame.Angles(0, 0, s * -0.5), TILE, M.Slate)
		end
		solid(nave, V(w, 12, 1.2), base * at(0, h + 4, -d / 2 + 0.6), PLASTER, M.Plaster) -- the gable over the door
		-- the doors: tall, dark wood, an arch over them
		solid(nave, V(10, 15, 0.6), base * at(0, 7.5, -d / 2 - 0.2), rgb(70, 46, 30), M.Wood)
		local arch = solid(nave, V(10.4, 10.4, 0.8), base * at(0, 15, -d / 2 - 0.1), rgb(206, 194, 170), M.Plaster)
		arch.Shape = Enum.PartType.Cylinder
		arch.CFrame = base * at(0, 15, -d / 2 - 0.1) * CFrame.Angles(0, pi / 2, 0)
		arch.Size = V(0.8, 10.4, 10.4)
		local round = solid(nave, V(4, 4, 0.4), base * at(0, 25, -d / 2 - 0.3), rgb(120, 60, 50), M.Glass) -- the round window
		round.Shape = Enum.PartType.Cylinder
		round.CFrame = base * at(0, 25, -d / 2 - 0.3) * CFrame.Angles(0, pi / 2, 0)
		round.Size = V(0.4, 5, 5)
		for k = -2, 2 do -- tall windows down the sides
			for _, s in { -1, 1 } do
				deco(nave, V(0.3, 8, 3), base * at(s * (w / 2 + 0.1), 14, k * 11), rgb(52, 60, 76), M.Glass)
			end
		end
		local sign = solid(nave, V(16, 2.2, 0.3), base * at(0, 18.4, -d / 2 - 0.4), rgb(206, 194, 170), M.Plaster)
		words(sign, "SAN MIGUEL ARCÁNGEL", rgb(90, 70, 48), Enum.Font.Garamond)
		for _, s in { -1, 1 } do
			tower(f, base * at(s * (w / 2 + 1), 0, -d / 2 + 6), 40)
		end
		-- the steps down to the plaza
		for k = 1, 3 do
			solid(nave, V(18, 0.5 * k, 2), base * at(0, 0.25 * k, -d / 2 - 1 - (3 - k) * 2), rgb(190, 182, 168), M.Concrete)
		end
		-- the plaza: a fountain, benches, palms, vendors' carts on Sundays
		local fountain = model(f, "Fountain")
		local fc = at(cx, CURB, z1 - 24)
		cyl(fountain, 1.6, 14, fc * at(0, 0.8, 0) * CFrame.Angles(0, 0, pi / 2), rgb(170, 160, 146), M.Concrete)
		cyl(fountain, 0.4, 12.6, fc * at(0, 1.5, 0) * CFrame.Angles(0, 0, pi / 2), rgb(80, 96, 98), M.Slate) -- dry, stained
		cyl(fountain, 5, 2, fc * at(0, 3, 0) * CFrame.Angles(0, 0, pi / 2), rgb(170, 160, 146), M.Concrete)
		cyl(fountain, 1, 5, fc * at(0, 5.8, 0) * CFrame.Angles(0, 0, pi / 2), rgb(170, 160, 146), M.Concrete)
		for _, c in { { -30, -30 }, { 30, -30 }, { -30, -6 }, { 30, -6 } } do
			T.palm(f, at(cx + c[1], CURB, z1 + c[2]), rng:NextNumber(30, 40))
		end
		for _, x in { -18, -10, 10, 18 } do
			prop(f, "Bench", at(cx + x, CURB, z1 - 12) * SOUTH, nil, true)
		end
		prop(f, "FruitCart", at(cx - 34, CURB, z1 - 16) * turn(0.3), nil, true)
		prop(f, "Cart", at(cx + 34, CURB, z1 - 14) * turn(-0.4), nil, true)
		-- a low wall round the plaza, open at the middle
		for _, s in { -1, 1 } do
			solid(f, V((x1 - x0) / 2 - 10, 2.4, 1), at(cx + s * ((x1 - x0) / 4 + 5), CURB + 1.2, z1 - 1.2), PLASTER, M.Plaster)
		end
		-- the rectory and the parish hall behind, a little yard
		local hall = place(f, "Casita", at(x0 + 18, CURB, z0 + 22) * SOUTH)
		hall.Name = "Rectory"
		hall:SetAttribute("Shut", true)
		lot(f, 30, 30, at(x1 - 22, CURB, z0 + 22), DIRT, M.Ground)
		prop(f, "WaterTank", at(x1 - 14, CURB, z0 + 14), 0.8, true)
	end)
end

-- Calle San Miguel: the shops on the north side of the bottom row, facing the church plaza -------
local SHOPS = {
	{ "PANADERÍA LA ESPERANZA", "TORTILLERÍA" },
	{ "CARNICERÍA SAN MIGUEL", "BOTÁNICA" },
	{ "PALETERÍA", "ZAPATERÍA", "BARBERÍA", "DULCERÍA" },
	{ "MERCADO CENIZA", "ENVÍOS" },
}
function C.calle()
	return stage("C_Calle", function(f)
		local j = C.CALLE
		for i = 1, #C.X - 1 do
			local x0, x1, z0, z1 = blockOf(i, j)
			local cx = (x0 + x1) / 2
			if i == 3 then -- a strip mall with its lot in front
				local m = place(f, "StripMall", at(cx, CURB, z0 + 56) * turn(0), 0.88)
				Kit.reSign(m, rng, SHOPS[i])
				lot(f, x1 - x0 - 4, 30, at(cx, CURB, z0 + 17), GRAVEL, M.Concrete).Material = M.Asphalt
				for k = -3, 3 do
					paint(f, V(0.35, 0.05, 14), at(cx + k * 12, CURB + 0.1, z0 + 17), WHITE)
				end
			else
				-- a corner store on the west corner, a two-floor shop row beside it
				local store = place(f, "CornerStore", at(x0 + 31.3, CURB, z0 + 26.5), 1)
				rename(store, { SHOPS[i][1], SHOPS[i][2] })
				local row = place(f, "ShopRow", at(x1 - 24, CURB, z0 + 14.5), 1)
				Kit.reSign(row, rng, { SHOPS[i][2] or "PANADERÍA", "LAVANDERÍA", "CELULARES", "REPARACIÓN" })
			end
			-- awnings and a bench or two along the sidewalk
			for k = 1, 2 do
				prop(f, "Bench", at(x0 + 20 + k * 30, CURB, z0 + 3) * SOUTH, 0.9, true)
			end
		end
		-- the taco truck on the corner, the bakery smell is free
		prop(f, "TacoTruck", at(C.X[3] - 40, 0, C.Z[3] + HALF - 4.5) * WEST, nil, true) -- at the curb by the plaza
	end)
end

-- Apartments: two blocks of them in the top row ----------------------------------------------------
function C.towers()
	return stage("C_Towers", function(f)
		for _, b in C.TOWERS do
			local x0, x1, z0, z1 = blockOf(b[1], b[2])
			local cx = (x0 + x1) / 2
			place(f, "Apartments", at(cx, CURB, z0 + 27.4), 0.95, { Inside = true })
			lot(f, x1 - x0 - 2, 40, at(cx, CURB, z0 + 78), GRAVEL, M.Concrete)
			for k = 0, 4 do
				paint(f, V(0.35, 0.05, 15), at(x0 + 14 + k * 17, CURB + 0.1, z0 + 78), WHITE)
			end
			for k = 0, rng:NextInteger(1, 3) do
				T.car(f, at(x0 + 22 + k * 17, CURB, z0 + 78) * turn(pi + rng:NextNumber(-0.06, 0.06)))
			end
			T.dumpster(f, at(x1 - 8, CURB, z0 + 60) * turn(-pi / 2))
		end
	end)
end

-- The corner stores on Calle San Miguel open for real (Server.Shops): an owner, things to buy,
-- protection to pay. Run after C.calle(); they go in workspace.Shops like The Flats' kit stores.
C.STORES = { -- column = which block in the Calle row, then the shop's name and what's inside
	{ 1, "Panadería La Esperanza", "Panaderia" },
	{ 2, "Carnicería San Miguel", "Market" },
	{ 4, "Mercado Ceniza", "Market" },
}
function C.shops()
	local F = require(script.Parent.FlatsBuilder)
	local calle = workspace.City:FindFirstChild("C_Calle")
	local said = {}
	for _, s in C.STORES do
		local x0, _, z0 = blockOf(s[1], C.CALLE)
		local best, far
		for _, m in calle:GetChildren() do
			if m.Name == "CornerStore" then
				local d = (m:GetPivot().Position - V(x0 + 31.3, CURB, z0 + 26.5)).Magnitude
				if not best or d < far then
					best, far = m, d
				end
			end
		end
		F.emptyKit(best)
		table.insert(said, F.shop(workspace.Shops, best.Store, s[2], best:GetPivot() * at(0, 0, -14), 52.5, { 14, 13, 0 }, s[3]))
	end
	return table.concat(said, "; ")
end

function C.all()
	local out = {}
	for _, step in { C.ground, C.church, C.calle, C.towers, C.shops } do
		local ok, r = pcall(step)
		table.insert(out, tostring(r))
		if not ok then
			break
		end
		task.wait()
	end
	return table.concat(out, "\n")
end

return C
