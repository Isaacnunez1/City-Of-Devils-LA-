--[[
	KingsdaleBuilder: Kingsdale (docs/MAP.md, step 7), right across Kingsdale Ave from The Flats: soul
	food, barbershops, churches, basketball courts. Only runs in Studio, after CityBuilder, KitBuilder,
	FlatsBuilder and WorldBuilder (W.ground, W.roads):
	  require(ServerStorage.KingsdaleBuilder).all()   then InfillBuilder.kingsdale(), I.curbs(),
	  MuralBuilder.all() and CityBuilder.streaming()
	The grid is The Flats' grid carried west: streets every 140 studs (x -910 to -350, z -350 to 210).
	x -350 is Kingsdale Ave (FlatsBuilder.kingsdale), x -910 runs along the river channel, and the
	B6 ramp runs along the south side of Mission Rd (z 210). 4 columns x 4 rows = 16 blocks.
	Same rules as CityBuilder: every "cf" is on the ground, fronts face -Z.
	FlatsBuilder.kingsdale() puts back the old fence and the far shapes: run K.ground() after it.
]]

local B = require(script.Parent.CityBuilder)
local Kit = require(script.Parent.KitBuilder)
local T = B.tools
local solid, deco, cyl, words, at, turn, prop, picture, model, stage = T.solid, T.deco, T.cyl, T.words, T.at, T.turn, T.prop, T.picture, T.model, T.stage
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local SOUTH = turn(pi)
local CURB = 0.6
local STEEL, WHITE, YELLOW = rgb(98, 102, 106), rgb(232, 230, 224), rgb(206, 166, 52)
local GRAVEL, BRICK, TRIM = rgb(128, 122, 112), rgb(128, 72, 58), rgb(226, 222, 210)
local GRASS, DIRT = rgb(116, 118, 78), rgb(136, 118, 94)
local rng = Random.new(8820)

local K = {}
K.AREA = { -926, -370, -368.6, 228.6 } -- x from / to, z from / to (the river bank starts at -926, the B6 ramp at 228)
K.X = { -910, -770, -630, -490, -350 } -- streets running north and south (-350 is Kingsdale Ave)
K.Z = { -350, -210, -70, 70, 210 } -- streets running east and west: Sereno St, Calle Ceniza, Ash St, 7th St, Mission Rd
local HALF = 18.6 -- from the middle of a street to the curb
K.WALK = 8 -- the sidewalk, curb to the lots
-- what's on each block (column, row): the rest is packed with houses by InfillBuilder.kingsdale()
K.CHURCH = { 2, 2 } -- Greater New Hope, facing Ash St
K.PARK = { 3, 2 } -- Kingsdale Park: two basketball courts
K.STRIP = 3 -- the shops: the north side of every block in this row faces Ash St (z -70)
K.TOWERS = { { 1, 1 }, { 4, 1 } } -- apartments
K.RAMP = { -590, -772 } -- where the B6 ramp climbs off the ground beside Mission Rd: a retaining wall

local function blockOf(i, j)
	return K.X[i] + HALF, K.X[i + 1] - HALF, K.Z[j] + HALF, K.Z[j + 1] - HALF
end
K.blockOf = blockOf

-- Pieces (the same as Barrio Ceniza's) -----------------------------------------------------------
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

-- The ground: what stood in for Kingsdale goes, then asphalt, the blocks, paint, lamps, poles ----
local function clearOld(a)
	local city = workspace.City
	local gone = 0
	local sky = city:FindFirstChild("FarCity") and city.FarCity:FindFirstChild("Skyline")
	for _, p in sky and sky:GetDescendants() or {} do
		if p:IsA("BasePart") and p.Parent and p.Position.X > a[1] - 20 and p.Position.X < a[2] and p.Position.Z > a[3] - 20 and p.Position.Z < a[4] then
			p:Destroy()
			gone += 1
		end
	end
	local ave = city:FindFirstChild("W_KingsdaleAve")
	for _, c in ave and ave:GetChildren() or {} do -- the fence, the green screen and the weeds behind Kingsdale Ave
		local x = c:IsA("Model") and c:GetPivot().Position.X or (c:IsA("BasePart") and c.Position.X)
		if c.Name == "Far" or (x and x < -366 and c.Name ~= "StreetLamp") then
			c:Destroy()
			gone += 1
		end
	end
	return gone
end

local function ramp(x, z) -- how high the B6 ramp's deck is here (nil: no deck)
	local roads = workspace.City:FindFirstChild("World_Roads")
	if not roads then
		return nil
	end
	local o = RaycastParams.new()
	o.FilterType = Enum.RaycastFilterType.Include
	o.FilterDescendantsInstances = { roads }
	local r = workspace:Raycast(V(x, 80, z), V(0, -100, 0), o)
	return r and r.Position.Y
end

function K.ground()
	local a = K.AREA
	local gone = clearOld(a)
	-- the land under the asphalt: flat, a little under it (WorldBuilder keeps TOWNS flat, but the
	-- bank of the B6 ramp spreads onto Mission Rd where the ramp climbs)
	local terrain = workspace.Terrain
	local top = 224.4
	local size, mid = V(a[2] - a[1], 44, top - a[3]), V((a[1] + a[2]) / 2, 18, (a[3] + top) / 2)
	terrain:FillBlock(CFrame.new(mid), size, M.Air)
	terrain:FillBlock(CFrame.new(mid.X, -5.6, mid.Z), V(size.X, 6.4, size.Z), M.Ground)
	return stage("K_Ground", function(f)
		local tar = solid(f, V(a[2] - a[1], 4, a[4] - a[3]), at((a[1] + a[2]) / 2, -2.02, (a[3] + a[4]) / 2), rgb(172, 168, 164), M.Asphalt)
		tar.Name = "Asphalt"
		picture(tar, "GroundGrime", Enum.NormalId.Top, 64, 64, 0.3)
		for i = 1, #K.X - 1 do
			for j = 1, #K.Z - 1 do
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
		for k = 1, #K.X - 1 do -- double yellow lines between the corners (Kingsdale Ave has its own)
			local x = K.X[k]
			for j = 1, #K.Z - 1 do
				local z0, z1 = K.Z[j] + HALF, K.Z[j + 1] - HALF
				for _, o in { -0.4, 0.4 } do
					paint(f, V(0.35, 0.06, z1 - z0), at(x + o, 0.03, (z0 + z1) / 2), YELLOW)
				end
			end
		end
		for _, z in K.Z do
			for i = 1, #K.X - 1 do
				local x0, x1 = K.X[i] + HALF, K.X[i + 1] - HALF
				for _, o in { -0.4, 0.4 } do
					paint(f, V(x1 - x0, 0.06, 0.35), at((x0 + x1) / 2, 0.03, z + o), YELLOW)
				end
			end
		end
		for k = 2, #K.X do -- crosswalks on Ash St, the strip
			for _, s in { -1, 1 } do
				for c = -5, 5 do
					paint(f, V(7, 0.06, 1.4), at(K.X[k] + s * (HALF + 4), 0.03, K.Z[3] + c * 3), WHITE, 0.35)
				end
			end
		end
		for j = 1, #K.Z - 1 do
			poles(f, K.Z[j] + HALF + 1, K.X[1] + 10, K.X[#K.X] - 30)
		end
		-- along the river: a low curb and a chain-link fence on the bank, tagged and cut through
		solid(f, V(1.6, 1.2, a[4] - a[3]), at(a[1] + 0.8, 0.6, (a[3] + a[4]) / 2), rgb(150, 146, 138), M.Concrete)
		local z = a[3]
		while z < a[4] - 2 do
			local len = math.min(rng:NextNumber(30, 60), a[4] - z)
			if rng:NextNumber() < 0.85 then -- a gap here and there where somebody cut it
				T.fence(f, V(a[1] + 0.8, 1.2, z), V(a[1] + 0.8, 1.2, z + len), 8)
			end
			if rng:NextNumber() < 0.5 then
				T.scrawl(f, at(a[1] + 0.4, 1.2, z + len / 2) * turn(-pi / 2), math.min(len, 24), 1)
			end
			z += len
		end
		-- the retaining wall where the B6 ramp climbs off Mission Rd
		for x = K.RAMP[2], K.RAMP[1], 12 do
			local h = ramp(x + 6, 236)
			if h and h > 1.5 then
				local wall = solid(f, V(12, h + 4, 1.6), at(x + 6, (h + 4) / 2 - 0.5, 225.4), rgb(164, 158, 146), M.Concrete)
				picture(wall, "WallGrime", Enum.NormalId.Front, 12, 12, 0.2)
				if rng:NextNumber() < 0.6 then
					T.scrawl(f, at(x + 6, 0, 225.05), 12, h > 5 and 2 or 1)
				end
			end
		end
		-- bus stops on the strip
		for _, x in { -725, -445 } do
			T.busStop(f, at(x, CURB, K.Z[3] + HALF + 3))
		end
	end) .. " | old pieces taken away: " .. gone
end

-- Greater New Hope: the brick church with the white steeple everybody knows ----------------------
function K.church()
	return stage("K_Church", function(f)
		local x0, x1, z0, z1 = blockOf(K.CHURCH[1], K.CHURCH[2])
		local cx = (x0 + x1) / 2 + 12
		local w, d, h = 38, 58, 24
		local base = at(cx, CURB, z1 - 14 - d / 2) * SOUTH -- the front faces south, onto Ash St
		local m = model(f, "GreaterNewHope")
		local body = solid(m, V(w, h, d), base * at(0, h / 2, 0), BRICK, M.Brick)
		picture(body, "WallGrime", Enum.NormalId.Back, 20, h, 0.3)
		for _, s in { -1, 1 } do -- the roof, dark shingle
			solid(m, V(w / 2 + 3, 1.2, d + 2), base * at(s * w / 4, h + 5.2, 0) * CFrame.Angles(0, 0, s * -0.52), rgb(64, 60, 58), M.Slate)
		end
		for _, z in { -d / 2 + 0.6, d / 2 - 0.6 } do -- gables
			local g = Instance.new("WedgePart")
			g.Anchored, g.Size, g.Color, g.Material = true, V(1.2, 10.6, w / 2), BRICK, M.Brick
			for _, s in { -1, 1 } do
				local c = g:Clone()
				c.CFrame = base * at(s * w / 4, h + 5.3, z) * turn(-s * pi / 2)
				c.Parent = m
			end
			g:Destroy()
		end
		-- the portico: white columns, a pediment, steps
		local front = base * at(0, 0, -d / 2)
		solid(m, V(22, 1.4, 9), front * at(0, 0.7, -4.5), rgb(190, 184, 172), M.Concrete)
		solid(m, V(18, 0.7, 3), front * at(0, 0.35, -10.4), rgb(190, 184, 172), M.Concrete)
		for _, x in { -9, -3, 3, 9 } do
			cyl(m, 13, 1.6, front * at(x, 7.9, -7.6), TRIM, M.Plaster)
		end
		solid(m, V(22, 1.6, 9.6), front * at(0, 15.2, -4.6), TRIM, M.Plaster)
		local ped = Instance.new("WedgePart")
		ped.Anchored, ped.Size, ped.Color, ped.Material = true, V(1, 4.6, 11), TRIM, M.Plaster
		for _, s in { -1, 1 } do
			local c = ped:Clone()
			c.CFrame = front * at(s * 5.5, 18.3, -8.9) * turn(-s * pi / 2)
			c.Parent = m
		end
		ped:Destroy()
		for _, s in { -1, 1 } do -- the doors, painted white, worn at the handles
			solid(m, V(3.6, 10, 0.4), front * at(s * 1.9, 6.4, -0.2), rgb(214, 208, 196), M.Wood)
		end
		deco(m, V(8, 2.4, 0.3), front * at(0, 13, -0.2), rgb(140, 64, 70), M.Glass) -- the transom
		-- the steeple over the front
		local st = front * at(0, 0, 6)
		solid(m, V(10, 16, 10), st * at(0, h + 8, 0), TRIM, M.Plaster)
		solid(m, V(11, 1, 11), st * at(0, h + 16.5, 0), rgb(200, 196, 186), M.Plaster)
		solid(m, V(7.4, 9, 7.4), st * at(0, h + 21.5, 0), TRIM, M.Plaster)
		for _, s in { -1, 1 } do
			deco(m, V(0.2, 5, 3), st * at(s * 3.75, h + 22, 0), rgb(40, 40, 42), M.SmoothPlastic) -- the louvers
			deco(m, V(3, 5, 0.2), st * at(0, h + 22, s * 3.75), rgb(40, 40, 42), M.SmoothPlastic)
		end
		for k = 0, 4 do -- the spire, in steps getting narrower
			local s = 6.2 - k * 1.25
			solid(m, V(s, 4, s), st * at(0, h + 28 + k * 4, 0), TRIM, M.Plaster)
		end
		solid(m, V(0.5, 6, 0.5), st * at(0, h + 50, 0), rgb(196, 168, 92), M.Metal)
		solid(m, V(3, 0.5, 0.5), st * at(0, h + 51.4, 0), rgb(196, 168, 92), M.Metal)
		-- stained glass down the sides
		for k = -2, 2 do
			for _, s in { -1, 1 } do
				deco(m, V(0.3, 9, 3.4), base * at(s * (w / 2 + 0.1), 11, k * 10), ({ rgb(120, 50, 60), rgb(60, 80, 120), rgb(150, 120, 50) })[(k + 3) % 3 + 1], M.Glass)
				deco(m, V(0.4, 0.6, 4.2), base * at(s * (w / 2 + 0.15), 6.2, k * 10), TRIM, M.Plaster)
			end
		end
		-- the lawn out front: the letter board, a low wall, a palm on each side
		local lawn = solid(f, V(x1 - x0 - 2, 0.12, 12), at((x0 + x1) / 2, CURB + 0.04, z1 - 7), GRASS, M.Grass)
		lawn.Name = "Lawn"
		local board = model(f, "LetterBoard")
		local bc = at(x0 + 24, CURB, z1 - 6) * SOUTH
		solid(board, V(14, 1.6, 2), bc * at(0, 0.8, 0), BRICK, M.Brick)
		local face = solid(board, V(13, 5, 0.6), bc * at(0, 4.2, 0), rgb(26, 26, 28), M.SmoothPlastic)
		words(face, "GREATER NEW HOPE\nMISSIONARY BAPTIST CHURCH\nSUNDAY WORSHIP 11 AM\nALL ARE WELCOME", WHITE, Enum.Font.Arimo, Enum.NormalId.Front)
		words(face, "WEDNESDAY BIBLE STUDY 7 PM\nFOOD PANTRY SAT 9 AM\nPASTOR R. L. DAVIS", WHITE, Enum.Font.Arimo, Enum.NormalId.Back)
		solid(board, V(14, 0.8, 1.2), bc * at(0, 7.1, 0), BRICK, M.Brick)
		for _, x in { x0 + 6, x1 - 6 } do
			T.palm(f, at(x, CURB, z1 - 8), rng:NextNumber(32, 42))
		end
		for _, s in { { x0 + 2, cx - 14 }, { cx + 14, x1 - 2 } } do
			solid(f, V(s[2] - s[1], 2, 0.9), at((s[1] + s[2]) / 2, CURB + 1, z1 - 1.2), rgb(150, 92, 74), M.Brick)
		end
		-- the lot behind and beside it, the church van, the fellowship hall
		local lx = x0 + 22
		lot(f, 40, z1 - z0 - 18, at(lx, CURB, (z0 + z1 - 14) / 2), GRAVEL, M.Concrete).Material = M.Asphalt
		for k = 0, 4 do
			paint(f, V(14, 0.05, 0.35), at(lx, CURB + 0.1, z0 + 8 + k * 14), WHITE)
		end
		T.car(f, at(lx - 4, CURB, z0 + 15) * turn(pi / 2))
		T.car(f, at(lx + 4, CURB, z0 + 43) * turn(-pi / 2))
		local hall = place(f, "Casita", at(x1 - 18, CURB, z0 + 18) * turn(pi / 2))
		hall.Name = "FellowshipHall"
		hall:SetAttribute("Shut", true)
		T.fence(f, V(x0 + 1, CURB, z0 + 1), V(x0 + 1, CURB, z1 - 16), 7)
		T.fence(f, V(x0 + 1, CURB, z0 + 1), V(x1 - 38, CURB, z0 + 1), 7)
	end)
end

-- Kingsdale Park: two courts behind chain-link, a lawn going brown, benches, the restrooms -------
local function court(f, k)
	picture(solid(f, V(80, 0.1, 42), k, rgb(78, 92, 84), M.Concrete), "GroundGrime", Enum.NormalId.Top, 40, 40, 0)
	picture(solid(f, V(66, 0.12, 34), k * at(0, 0.01, 0), rgb(126, 82, 68), M.Concrete), "GroundGrime", Enum.NormalId.Top, 37, 37, 0)
	local function line(x, z, sx, sz)
		deco(f, V(sx, 0.04, sz), k * at(x, 0.09, z), WHITE, M.SmoothPlastic).Transparency = 0.45
	end
	line(0, 0, 0.4, 34)
	line(0, 17, 66, 0.4)
	line(0, -17, 66, 0.4)
	for _, s in { -1, 1 } do
		line(s * 33, 0, 0.4, 34)
		line(s * 20, 0, 0.4, 12)
		line(s * 26.5, 6, 13, 0.4)
		line(s * 26.5, -6, 13, 0.4)
		local h = k * at(s * 34.5, 0, 0) * turn(s * pi / 2)
		local hoop = model(f, "Hoop")
		cyl(hoop, 12, 0.7, h * at(0, 6, 0), STEEL, M.Metal)
		deco(hoop, V(0.4, 0.4, 3.6), h * at(0, 11, -1.6), STEEL, M.Metal)
		solid(hoop, V(6, 4, 0.25), h * at(0, 12, -3.4), WHITE, M.SmoothPlastic)
		deco(hoop, V(2.2, 1.6, 0.1), h * at(0, 11.6, -3.56), rgb(200, 60, 40), M.SmoothPlastic)
		for a = 0, 7 do -- a chain net, half of it gone
			if a % 3 ~= 1 then
				deco(hoop, V(0.75, 0.12, 0.12), h * at(0, 10.4, -4.6) * turn(a * pi / 4) * at(0, 0, -0.85), rgb(150, 150, 148), M.Metal)
			end
		end
	end
	local function p(x, z)
		return (k * at(x, 0, z)).Position
	end
	T.fence(f, p(-41, -21.5), p(41, -21.5), 12)
	T.fence(f, p(-41, -21.5), p(-41, 21.5), 12)
	T.fence(f, p(41, -21.5), p(41, 21.5), 12)
	T.fence(f, p(-41, 21.5), p(-6, 21.5), 12)
	T.fence(f, p(6, 21.5), p(41, 21.5), 12)
end

function K.park()
	return stage("K_Park", function(f)
		local x0, x1, z0, z1 = blockOf(K.PARK[1], K.PARK[2])
		local cx = (x0 + x1) / 2
		local lawn = solid(f, V(x1 - x0 - 2, 0.12, z1 - z0 - 2), at(cx, CURB + 0.02, (z0 + z1) / 2), GRASS, M.Grass)
		lawn.Name = "Lawn"
		picture(lawn, "GroundGrime", Enum.NormalId.Top, 30, 30, 0.35)
		for _, c in { { 12, 30 }, { -14, 40 }, { 30, 70 }, { -30, 86 } } do -- dirt where everybody cuts across
			lot(f, c[2], 6, at(cx + c[1], CURB + 0.03, z1 - 46 + c[1] * 0.2) * turn(c[1] * 0.02), DIRT, M.Ground)
		end
		court(f, at(cx, CURB + 0.05, z1 - 26) * SOUTH) -- the gate opens toward Ash St
		court(f, at(cx, CURB + 0.05, z0 + 32))
		local sign = model(f, "ParkSign")
		local sc = at(x1 - 14, CURB, z1 - 3) * SOUTH
		solid(sign, V(12, 1.4, 1.6), sc * at(0, 0.7, 0), rgb(110, 96, 78), M.Brick)
		local s = solid(sign, V(11, 3.2, 0.5), sc * at(0, 3.2, 0), rgb(70, 82, 64), M.Wood)
		words(s, "KINGSDALE PARK\nLOS DIABLOS RECREATION & PARKS", rgb(230, 220, 190), Enum.Font.Arimo, Enum.NormalId.Front)
		-- the restrooms, locked since forever
		local wc = at(x0 + 10, CURB, z1 - 52)
		local box = solid(f, V(12, 10, 16), wc * at(0, 5, 0), rgb(176, 150, 120), M.Brick)
		picture(box, "WallGrime", Enum.NormalId.Right, 12, 10, 0.3)
		solid(f, V(14, 0.8, 18), wc * at(0, 10.4, 0), rgb(90, 86, 80), M.Concrete)
		for _, z in { -4, 4 } do
			deco(f, V(0.2, 7, 3), wc * at(6.05, 3.5, z), rgb(70, 74, 78), M.Metal)
		end
		T.scrawl(f, wc * at(5.6, 0, 0) * turn(-pi / 2), 14, 3)
		-- benches and the old men's table by the lower court
		for _, z in { z1 - 50, z1 - 46 } do
			T.bench(f, at(x1 - 12, CURB, z) * turn(pi / 2))
		end
		for _, x in { x0 + 26, cx, x1 - 26 } do
			T.bench(f, at(x, CURB, z1 - 50) * SOUTH)
		end
		for _, c in { { x0 + 4, z1 - 6 }, { x0 + 4, z0 + 6 }, { x1 - 4, z0 + 6 }, { x1 - 4, z1 - 40 } } do
			T.palm(f, at(c[1], CURB, c[2]), rng:NextNumber(34, 46))
		end
		T.trashCan(f, at(x1 - 16, CURB, z1 - 48))
		T.trashCan(f, at(x0 + 20, CURB, z1 - 48))
		T.streetLamp(f, at(cx, CURB, z1 - 49) * turn(pi / 2))
	end)
end

-- Ash St: the shops on the north side of the third row ---------------------------------------------
local SHOPS = {
	{ "MISS ODESSA'S SOUL FOOD", "FISH & CHICKEN", row = { "SHARP LINE BARBERS", "BEAUTY SUPPLY", "TAX SERVICE", "WIRELESS" } },
	{ "UPTOWN CUTS", "BARBER", row = { "HOLY LIGHT TABERNACLE", "BRAIDS & WEAVES", "SHOE REPAIR", "INSURANCE" } },
	{ "KINGS WINGS", "LAUNDROMAT", "DONUTS", "CHECKS CASHED" },
	{ "KINGSDALE MARKET", "GROCERY", row = { "RECORDS", "SMOKEHOUSE BBQ", "PHONES", "BAIL BONDS" } },
}
function K.strip()
	return stage("K_Strip", function(f)
		local j = K.STRIP
		for i = 1, #K.X - 1 do
			local x0, x1, z0 = blockOf(i, j)
			local cx = (x0 + x1) / 2
			if i == 3 then -- a strip mall with its lot in front
				local m = place(f, "StripMall", at(cx, CURB, z0 + 56) * turn(0), 0.88)
				Kit.reSign(m, rng, SHOPS[i])
				lot(f, x1 - x0 - 4, 30, at(cx, CURB, z0 + 17), GRAVEL, M.Concrete).Material = M.Asphalt
				for k = -3, 3 do
					paint(f, V(0.35, 0.05, 14), at(cx + k * 12, CURB + 0.1, z0 + 17), WHITE)
				end
			else
				local store = place(f, "CornerStore", at(x0 + 31.3, CURB, z0 + 26.5), 1)
				rename(store, { SHOPS[i][1], SHOPS[i][2] })
				local row = place(f, "ShopRow", at(x1 - 24, CURB, z0 + 14.5), 1)
				Kit.reSign(row, rng, SHOPS[i].row)
			end
			for k = 1, 2 do
				prop(f, "Bench", at(x0 + 20 + k * 30, CURB, z0 + 3) * SOUTH, 0.9, true)
			end
		end
		-- the barbecue smoker out on the sidewalk by the market, and the old men's folding chairs
		prop(f, "Cart", at(K.X[4] + HALF + 40, CURB, K.Z[3] + HALF + 4) * turn(0.2), nil, true)
		prop(f, "TacoTruck", at(K.X[2] + 40, 0, K.Z[3] - HALF + 4.5) * turn(-pi / 2), nil, true) -- the food truck by the church
	end)
end

-- Apartments: two blocks of them in the top row ----------------------------------------------------
function K.towers()
	return stage("K_Towers", function(f)
		for _, b in K.TOWERS do
			local x0, x1, z0 = blockOf(b[1], b[2])
			local cx = (x0 + x1) / 2
			place(f, "Apartments", at(cx, CURB, z0 + 27.4), 0.95, { Inside = true })
			lot(f, x1 - x0 - 2, 40, at(cx, CURB, z0 + 78), GRAVEL, M.Concrete)
			for k = 0, 4 do
				paint(f, V(0.35, 0.05, 15), at(x0 + 14 + k * 17, CURB + 0.1, z0 + 78), WHITE)
			end
			for k = 0, rng:NextInteger(1, 2) do
				T.car(f, at(x0 + 22 + k * 17, CURB, z0 + 78) * turn(pi + rng:NextNumber(-0.06, 0.06)))
			end
			T.dumpster(f, at(x1 - 8, CURB, z0 + 60) * turn(-pi / 2))
		end
	end)
end

-- The corner stores on Ash St open for real (Server.Shops): an owner, things to buy, protection to
-- pay. Run after K.strip(); they go in workspace.Shops like The Flats' kit stores.
K.STORES = { -- column = which block on the strip, then the shop's name and what's inside
	{ 1, "Miss Odessa's Soul Food", "SoulFood" },
	{ 2, "Uptown Cuts", "Barber" },
	{ 4, "Kingsdale Market", "Market" },
}
function K.shops()
	local F = require(script.Parent.FlatsBuilder)
	local strip = workspace.City:FindFirstChild("K_Strip")
	local said = {}
	for _, s in K.STORES do
		local x0, _, z0 = blockOf(s[1], K.STRIP)
		local best, far
		for _, m in strip:GetChildren() do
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

function K.all()
	local out = {}
	for _, step in { K.ground, K.church, K.park, K.strip, K.towers, K.shops } do
		local ok, r = pcall(step)
		table.insert(out, tostring(r))
		if not ok then
			break
		end
		task.wait()
	end
	return table.concat(out, "\n")
end

return K
