--[[
	JailBuilder: builds Los Diablos County Jail, out past the city where you can't
	see it from the street. A cell block (north) and a yard (south) inside a wall.
	Runs only in Studio: require(ServerStorage.JailBuilder).build()
	Server.Jail finds its spots by name in City.Jail.Spots.
]]

local T = require(script.Parent.CityBuilder).tools
local solid, deco, cyl, ghost, words, at, turn = T.solid, T.deco, T.cyl, T.ghost, T.words, T.at, T.turn
local model, prop, grime = T.model, T.prop, T.grime
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local rng = Random.new(77)

local J = {}
J.ORIGIN = V(0, 0, 3000)
local C = CFrame.new(J.ORIGIN)

local BLOCK, TRIM, BAR, STEEL = rgb(128, 125, 110), rgb(70, 86, 78), rgb(74, 78, 80), rgb(120, 124, 126)
local HALF, NEAR, FAR, TALL = 50, -30, -80, 21 -- the cell block: x from -50 to 50, z from -80 to -30

local function spot(f, name, cf)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency, p.Anchored = name, V(1, 1, 1), 1, true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CFrame = cf
	p.Parent = f
	return p
end

local function wall(f, x1, z1, x2, z2, y1, y2, color, mat, thick) -- along x or along z
	local size = V(math.max(math.abs(x2 - x1), thick or 1), y2 - y1, math.max(math.abs(z2 - z1), thick or 1))
	return solid(f, size, C * at((x1 + x2) / 2, (y1 + y2) / 2, (z1 + z2) / 2), color or BLOCK, mat or M.Concrete)
end

-- Painted half way up, the way every one of these places is.
local function inside(f, x1, z1, x2, z2, side) -- side = which way the room is
	wall(f, x1, z1, x2, z2, 0, TALL)
	local band = deco(f, V(math.max(math.abs(x2 - x1), 0.06), 4.6, math.max(math.abs(z2 - z1), 0.06)), C * at((x1 + x2) / 2 + side.X * 0.52, 2.3, (z1 + z2) / 2 + side.Z * 0.52), TRIM, M.Plaster)
	band.CastShadow = false
end

local function tube(f, x, y, z, long, range, bright)
	deco(f, V(long, 0.3, 1), C * at(x, y, z), rgb(90, 92, 92), M.Metal)
	local glow = deco(f, V(long - 0.4, 0.1, 0.6), C * at(x, y - 0.18, z), rgb(232, 240, 226), M.Neon)
	glow.Name = "Tube"
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Shadows = range or 30, bright or 0.9, rgb(222, 234, 212), false
	light.Parent = glow
end

local function bars(f, x1, x2, z, y, high) -- a run of bars between two points, one solid part to lean on
	local block = solid(f, V(x2 - x1, high, 0.3), C * at((x1 + x2) / 2, y + high / 2, z), BAR, M.Metal)
	block.Transparency, block.CastShadow, block.CanQuery = 1, false, false
	for x = x1, x2 + 0.01, 0.78 do
		deco(f, V(0.16, high, 0.16), C * at(x, y + high / 2, z), BAR, M.Metal)
	end
	for _, up in { 0.1, high * 0.52, high - 0.1 } do
		deco(f, V(x2 - x1, 0.22, 0.26), C * at((x1 + x2) / 2, y + up, z), BAR, M.Metal)
	end
end

local function bunk(f, cf)
	for _, y in { 1.5, 5 } do
		solid(f, V(3, 0.2, 6.8), cf * at(0, y, 0), STEEL, M.Metal)
		local pad = solid(f, V(2.7, 0.5, 6.4), cf * at(0, y + 0.35, 0), rgb(96, 104, 92), M.Fabric)
		pad.CanCollide = y < 3
		deco(f, V(2.2, 0.35, 1.2), cf * at(0, y + 0.72, -2.4), rgb(176, 172, 160), M.Fabric)
	end
	for _, x in { -1.45, 1.45 } do
		for _, z in { -3.3, 3.3 } do
			deco(f, V(0.18, 6, 0.18), cf * at(x, 3, z), STEEL, M.Metal)
		end
	end
end

local function cells(f, spots)
	for tier = 0, 1 do
		local y = tier * 10.4
		for i = 0, 7 do
			local x = -35 + i * 10
			wall(f, x - 5, FAR, x - 5, FAR + 11, y, y + 9.8, BLOCK, nil, 0.6)
			if tier == 0 then
				bars(f, x - 4.7, x + 0.6, FAR + 11, 0, 9.4) -- the other side is the open door
				bars(f, x + 0.6, x + 4.7, FAR + 11, 8, 1.4)
				deco(f, V(0.2, 8, 3.9), C * at(x + 4.5, 4, FAR + 13.2), BAR, M.Metal).Transparency = 0.15
				bunk(f, C * at(x - 2.9, 0, FAR + 4.2))
				-- steel toilet and sink
				solid(f, V(1.5, 1.5, 1.8), C * at(x + 3.6, 0.75, FAR + 1.6), STEEL, M.Metal)
				solid(f, V(1.7, 2, 0.6), C * at(x + 3.6, 2.5, FAR + 0.9), STEEL, M.Metal)
				deco(f, V(1.1, 0.06, 1.2), C * at(x + 3.6, 1.53, FAR + 1.7), rgb(34, 36, 38), M.Metal)
				spot(spots, "Cell", C * at(x + 1.2, 0, FAR + 6) * turn(pi))
			else
				bars(f, x - 4.7, x + 4.7, FAR + 11, y, 9)
			end
			words(deco(f, V(2, 1.1, 0.1), C * at(x - 2.2, y + 9.1, FAR + 11.3) * turn(pi), rgb(60, 66, 64), M.Metal), (tier == 0 and "A" or "B") .. (i + 1), rgb(206, 204, 190), Enum.Font.SpecialElite)
			deco(f, V(2.4, 1.3, 0.1), C * at(x, y + 7.6, FAR + 0.6), rgb(20, 24, 28), M.Glass) -- slit window
		end
		wall(f, 45, FAR, 45, FAR + 11, y, y + 9.8, BLOCK, nil, 0.6)
	end
	-- second tier walkway
	solid(f, V(90, 0.6, 16), C * at(0, 10.1, FAR + 8), rgb(112, 112, 106), M.Concrete)
	for _, up in { 1.2, 2.4, 3.6 } do
		deco(f, V(90, 0.14, 0.14), C * at(0, 10.4 + up, FAR + 15.8), BAR, M.Metal)
	end
	for x = -45, 45, 5 do
		deco(f, V(0.18, 3.7, 0.18), C * at(x, 12.2, FAR + 15.8), BAR, M.Metal)
	end
	for x = -40, 40, 20 do
		solid(f, V(1, 9.8, 1), C * at(x - 5, 4.9, FAR + 15.4), TRIM, M.Concrete)
	end
	for x = -30, 30, 20 do
		tube(f, x, 9.6, FAR + 13.4, 5, 18, 0.6)
	end
end

local function steelTable(f, cf)
	solid(f, V(7, 0.25, 3.4), cf * at(0, 3, 0), STEEL, M.Metal)
	for _, x in { -2.4, 2.4 } do
		cyl(f, 3, 0.5, cf * at(x, 1.5, 0), BAR, M.Metal)
		for _, z in { -3, 3 } do
			cyl(f, 0.25, 1.5, cf * at(x, 1.75, z), STEEL, M.Metal)
			ghost(solid(f, V(0.25, 0.25, 3), cf * at(x, 0.9, z / 2), BAR, M.Metal))
		end
	end
end

local function phone(f, cf)
	solid(f, V(1.9, 2.8, 0.6), cf * at(0, 4.7, 0), rgb(46, 50, 54), M.Metal)
	deco(f, V(1.1, 1, 0.1), cf * at(0.25, 4.6, -0.33), rgb(150, 152, 150), M.Metal)
	for i = 0, 11 do
		deco(f, V(0.17, 0.14, 0.06), cf * at(0.5 - i % 3 * 0.25, 4.95 - math.floor(i / 3) * 0.22, -0.4), rgb(34, 34, 36))
	end
	deco(f, V(0.34, 1.5, 0.4), cf * at(0.72, 4.7, -0.5), rgb(22, 22, 24), M.SmoothPlastic)
	deco(f, V(0.08, 1.6, 0.08), cf * at(0.72, 3.2, -0.4) * CFrame.Angles(0, 0, 0.16), rgb(140, 142, 144), M.Metal)
	for _, x in { -1.5, 1.5 } do
		solid(f, V(0.15, 3.2, 1.6), cf * at(x, 4.6, -0.5), STEEL, M.Metal)
	end
end

local function cellBlock(f, spots)
	local floor = solid(f, V(HALF * 2, 0.4, FAR * -1 + NEAR), C * at(0, -0.14, (NEAR + FAR) / 2), rgb(124, 122, 114), M.Concrete)
	floor.MaterialVariant = "CityConcrete"
	solid(f, V(HALF * 2 + 2, 1, 52), C * at(0, TALL + 0.5, (NEAR + FAR) / 2), rgb(104, 104, 100), M.Concrete)
	inside(f, -HALF, FAR, HALF, FAR, V(0, 0, 1))
	inside(f, -HALF, FAR, -HALF, NEAR, V(1, 0, 0))
	inside(f, HALF, FAR, HALF, NEAR, V(-1, 0, 0))
	inside(f, -HALF, NEAR, -6, NEAR, V(0, 0, -1))
	inside(f, 6, NEAR, HALF, NEAR, V(0, 0, -1))
	wall(f, -6, NEAR, 6, NEAR, 11, TALL)
	for x = -38, 38, 19 do -- high windows over the yard side
		if math.abs(x) > 8 then
			for _, z in { -0.56, 0.56 } do
				deco(f, V(9, 3.4, 0.1), C * at(x, 15.5, NEAR + z), rgb(150, 158, 150), M.Glass)
			end
			for k = -4, 4 do
				deco(f, V(0.16, 3.4, 0.16), C * at(x + k, 15.5, NEAR - 0.7), BAR, M.Metal)
			end
		end
	end
	for _, x in { -6, 6 } do
		solid(f, V(0.6, 11, 1.6), C * at(x, 5.5, NEAR), TRIM, M.Metal)
	end
	words(deco(f, V(11, 1.6, 0.1), C * at(0, 12, NEAR - 0.58) * turn(0), rgb(52, 58, 56), M.Metal), "YARD", rgb(200, 198, 184), Enum.Font.SpecialElite)
	for x = -36, 36, 24 do
		for _, z in { -58, -42 } do
			tube(f, x, TALL - 1.2, z, 8, 36, 0.85)
		end
	end
	cells(f, spots)
	for _, p in { { -8, -52 }, { 8, -52 }, { -8, -42 }, { 8, -42 } } do
		steelTable(f, C * at(p[1], 0, p[2]))
	end
	for _, x in { -11, -5, 5, 11 } do
		spot(spots, "Stand", C * at(x, 0, -47))
	end

	-- laundry, in the west end
	for k = 0, 3 do
		prop(f, "Washer", C * at(-HALF + 1.9, 0, -62 + k * 3) * turn(-pi / 2), 1, true)
	end
	words(deco(f, V(8, 1.3, 0.1), C * at(-HALF + 0.6, 6.6, -57.5) * turn(-pi / 2), rgb(52, 58, 56), M.Metal), "LAUNDRY DETAIL", rgb(200, 198, 184), Enum.Font.SpecialElite)
	for k = 0, 1 do
		local t = C * at(-38, 0, -60 + k * 10)
		solid(f, V(3.4, 0.25, 7), t * at(0, 3, 0), STEEL, M.Metal)
		for _, z in { -3, 3 } do
			solid(f, V(3, 3, 0.2), t * at(0, 1.5, z), BAR, M.Metal)
		end
		for n = 0, 4 do -- folded sheets and uniforms
			deco(f, V(1.9, 0.28, 1.5), t * at(rng:NextNumber(-0.3, 0.3), 3.28 + n * 0.28, -2.2) * turn(rng:NextNumber(-0.1, 0.1)), n % 2 == 0 and rgb(196, 190, 176) or rgb(176, 112, 62), M.Fabric)
		end
		for n = 0, 5 do -- and the pile that isn't
			deco(f, V(rng:NextNumber(1.2, 2), 0.4, rng:NextNumber(1, 1.8)), t * at(rng:NextNumber(-0.6, 0.6), 3.3 + n * 0.16, 1.8 + rng:NextNumber(-0.6, 0.6)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)), n % 2 == 0 and rgb(176, 112, 62) or rgb(190, 184, 170), M.Fabric)
		end
		spot(spots, "Laundry", t * at(0, 3.2, 0))
	end

	-- phones and the release window, in the east end
	for k = 0, 2 do
		local p = C * at(HALF - 0.8, 0, -62 + k * 4.4) * turn(pi / 2)
		phone(f, p)
		spot(spots, "Payphone", p * at(0, 4.4, -1))
	end
	words(deco(f, V(10, 1, 0.1), C * at(HALF - 0.6, 7.6, -57.6) * turn(pi / 2), rgb(52, 58, 56), M.Metal), "CALLS ARE RECORDED", rgb(200, 198, 184), Enum.Font.SpecialElite)
	local w = C * at(HALF - 0.5, 0, -40) * turn(pi / 2)
	solid(f, V(10, 3.6, 1.6), w * at(0, 1.8, -0.6), rgb(92, 96, 92), M.Metal)
	solid(f, V(10.4, 0.3, 2.2), w * at(0, 3.7, -0.7), STEEL, M.Metal)
	solid(f, V(9.4, 4, 0.15), w * at(0, 5.8, -0.2), rgb(120, 136, 130), M.Glass).Transparency = 0.45
	for k = -4, 4 do
		deco(f, V(0.14, 4, 0.14), w * at(k * 1.15, 5.8, -0.35), BAR, M.Metal)
	end
	words(deco(f, V(10, 1.2, 0.1), w * at(0, 8.6, -0.1), rgb(52, 58, 56), M.Metal), "PROPERTY & RELEASE", rgb(200, 198, 184), Enum.Font.SpecialElite)
	spot(spots, "Window", w * at(0, 4, -1.6))
	for _ = 1, 12 do -- years of mopping around the stains
		local k = rng:NextNumber(3, 8)
		local stain = deco(f, V(k, 0.02, k), C * at(rng:NextNumber(-44, 44), 0.07, rng:NextNumber(-66, -33)) * turn(rng:NextNumber(0, 6)), rgb(90, 88, 80), M.Concrete)
		stain.Transparency = 1
		T.picture(stain, "GroundGrime", Enum.NormalId.Top, nil, nil, 0.45)
	end
end

local function tower(f, x, z)
	local c = CFrame.lookAt((C * at(x, 0, z)).Position, (C * at(0, 0, 25)).Position)
	for _, a in { -2.6, 2.6 } do
		for _, b in { -2.6, 2.6 } do
			solid(f, V(0.6, 24, 0.6), c * at(a, 12, b), BAR, M.Metal)
		end
	end
	solid(f, V(9, 0.6, 9), c * at(0, 24, 0), rgb(110, 108, 100), M.Concrete)
	for _, s in { { 0, -4.3, 9, 0.3 }, { 0, 4.3, 9, 0.3 }, { -4.3, 0, 0.3, 9 }, { 4.3, 0, 0.3, 9 } } do
		solid(f, V(s[3], 3.4, s[4]), c * at(s[1], 26, s[2]), BLOCK, M.Concrete)
		deco(f, V(s[3], 3, s[4] * 0.96), c * at(s[1], 29.2, s[2]), rgb(40, 50, 54), M.Glass).Transparency = 0.3
	end
	solid(f, V(11, 0.5, 11), c * at(0, 31, 0), rgb(84, 80, 74), M.CorrodedMetal)
	local lamp = deco(f, V(1.6, 1.3, 1), c * at(0, 32, -4.6) * CFrame.Angles(-0.5, 0, 0), rgb(225, 222, 210), M.SmoothPlastic)
	lamp.Name = "Lamp"
	local light = Instance.new("SpotLight")
	light.Face, light.Angle, light.Range, light.Brightness, light.Color, light.Enabled = Enum.NormalId.Front, 70, 60, 4, rgb(255, 226, 180), false
	light.Parent = lamp
	T.tag(lamp, "StreetLamp")
end

local function coil(f, a, b, y) -- razor wire: rings along the top
	local len = (b - a).Magnitude
	local c = CFrame.lookAt(a, b)
	for d = 0, len, 2.6 do
		for _, tilt in { 0.5, -0.5 } do
			local ring = c * at(0, y, -d) * turn(tilt)
			for k = 0, 5 do
				deco(f, V(0.07, 1.15, 0.07), ring * CFrame.Angles(0, 0, k * pi / 3) * at(0.95, 0, 0), rgb(150, 154, 156), M.Metal)
			end
		end
	end
end

local function yard(f, spots)
	-- dirt all the way out, and the concrete you actually walk on
	solid(f, V(700, 2, 700), C * at(0, -1.36, 0), rgb(126, 106, 82), M.Ground)
	solid(f, V(100, 0.4, 100), C * at(0, -0.2, 20.5), rgb(132, 128, 118), M.Concrete)
	local X, Z1, Z2, H = 50, NEAR, 70, 17
	for _, side in { -1, 1 } do
		grime(wall(f, side * X, Z1, side * X, Z2, 0, H, BLOCK, nil, 1.2), 0.2)
	end
	grime(wall(f, -X, Z2, X, Z2, 0, H, BLOCK, nil, 1.2), 0.2)
	local corner = function(x, z) return (C * at(x, 0, z)).Position end
	coil(f, corner(-X, Z1 + 2), corner(-X, Z2), H + 0.9)
	coil(f, corner(X, Z1 + 2), corner(X, Z2), H + 0.9)
	coil(f, corner(-X, Z2), corner(X, Z2), H + 0.9)
	tower(f, -57, 77)
	tower(f, 57, 77)
	grime(solid(f, V(102, 6, 0.8), C * at(0, TALL + 3.5, NEAR), BLOCK, M.Concrete), 0.2)
	words(deco(f, V(52, 4, 0.1), C * at(0, TALL + 3.6, NEAR + 0.5) * turn(pi), rgb(70, 72, 68), M.Concrete), "LOS DIABLOS COUNTY JAIL", rgb(190, 186, 172), Enum.Font.SpecialElite)

	-- half a basketball court
	local h = C * at(28, 0, 66) * turn(0)
	local hoop = model(f, "Hoop")
	cyl(hoop, 12, 0.7, h * at(0, 6, 0), STEEL, M.Metal)
	deco(hoop, V(0.4, 0.4, 3.6), h * at(0, 11, -1.6), STEEL, M.Metal)
	solid(hoop, V(6, 4, 0.25), h * at(0, 12, -3.4), rgb(190, 188, 178), M.SmoothPlastic)
	deco(hoop, V(2.2, 1.6, 0.1), h * at(0, 11.6, -3.56), rgb(150, 70, 52), M.SmoothPlastic)
	for a = 0, 7 do
		deco(hoop, V(0.75, 0.12, 0.12), h * at(0, 10.4, -4.6) * turn(a * pi / 4) * at(0, 0, -0.85), rgb(170, 92, 52), M.Metal)
	end
	local function paint(x, z, w, d)
		deco(f, V(w, 0.03, d), C * at(x, 0.02, z), rgb(176, 172, 158), M.Concrete).Transparency = 0.35
	end
	paint(28, 34, 34, 0.35) paint(11, 50, 0.35, 32) paint(45, 50, 0.35, 32) paint(23, 56, 0.35, 18) paint(33, 56, 0.35, 18) paint(28, 47, 10, 0.35)

	-- the weight pile
	for k = 0, 1 do
		local b = C * at(-36, 0, 6 + k * 11) * turn(pi / 2)
		solid(f, V(1.8, 0.5, 6), b * at(0, 1.7, 0), rgb(60, 52, 46), M.Fabric)
		for _, z in { -2.4, 2.4 } do
			solid(f, V(1.4, 1.5, 0.3), b * at(0, 0.75, z), BAR, M.Metal)
		end
		for _, x in { -1.8, 1.8 } do
			solid(f, V(0.25, 4.2, 0.25), b * at(x, 2.1, -2.7), BAR, M.Metal)
		end
		cyl(f, 8, 0.2, b * at(0, 4.2, -2.8) * CFrame.Angles(0, 0, pi / 2), STEEL, M.Metal).CanCollide = false
		for _, x in { -3.4, -3, 3, 3.4 } do
			cyl(f, 0.3, 2.2, b * at(x, 4.2, -2.8) * CFrame.Angles(0, 0, pi / 2), rgb(46, 46, 48), M.Metal)
		end
		spot(spots, "Yard", b * at(0, 0, 5) * turn(0))
	end
	for k = 0, 5 do
		cyl(f, 0.3, 2.1, C * at(-45.5, 1.1, 2 + k * 0.4), rgb(46, 46, 48), M.Metal).CFrame = C * at(-45.5 + k * 0.35, 1.05, 12) * CFrame.Angles(0, 0, 0.2)
	end

	-- bleachers
	for k = 0, 3 do
		solid(f, V(24, 0.35, 1.8), C * at(-12, 1.4 + k * 1.3, 62 + k * 1.9), rgb(140, 138, 128), M.Metal)
	end
	for _, x in { -23, -12, -1 } do
		for k = 0, 3 do
			solid(f, V(0.3, 1.3 + k * 1.3, 0.3), C * at(x, 0.65 + k * 0.65, 62 + k * 1.9), BAR, M.Metal)
		end
	end
	for _, p in { { -18, 57 }, { -8, 56 }, { 20, 44 }, { 32, 40 }, { 4, 10 }, { -20, 14 }, { 14, -10 }, { 38, -14 } } do
		spot(spots, "Yard", C * at(p[1], 0, p[2]))
	end

	-- a handball wall, and what's behind it
	grime(solid(f, V(1.2, 13, 20), C * at(-34, 6.5, 41), BLOCK, M.Concrete), 0.1)
	local grate = model(f, "Drain")
	solid(grate, V(5, 0.3, 5), C * at(-43, 0.06, 42), rgb(96, 94, 88), M.Concrete)
	deco(grate, V(4, 0.1, 4), C * at(-43, 0.2, 42), rgb(8, 8, 9), M.SmoothPlastic)
	for k = -4, 4 do
		deco(grate, V(0.2, 0.14, 4), C * at(-43 + k * 0.45, 0.3, 42), rgb(94, 74, 58), M.CorrodedMetal)
	end
	spot(spots, "Drain", C * at(-43, 1.2, 42))
	spot(spots, "Guard", C * at(-26, 0, 24))
	spot(spots, "Guard", C * at(44, 0, 24))
	spot(spots, "Guard", C * at(-43, 0, 31))
	spot(spots, "Guard", C * at(0, 0, -20))
	spot(spots, "Guard", C * at(26, 0, -38))
	spot(spots, "Guard", C * at(-24, 0, -44))
	for _ = 1, 16 do
		local k = rng:NextNumber(5, 12)
		local stain = deco(f, V(k, 0.02, k), C * at(rng:NextNumber(-42, 42), 0.03, rng:NextNumber(-22, 62)) * turn(rng:NextNumber(0, 6)), rgb(90, 88, 80), M.Concrete)
		stain.Transparency = 1
		T.picture(stain, "GroundGrime", Enum.NormalId.Top, nil, nil, 0.35)
	end
	T.weeds(f, C * at(-49, 0, 20) * turn(-pi / 2), 80)
	T.weeds(f, C * at(49, 0, 20) * turn(pi / 2), 80)
	T.scrawl(f, C * at(-33.3, 5, 41) * turn(-pi / 2), 16, 4)
	for x = -320, 320, 64 do -- scrub outside, for the view over the wall from upstairs
		prop(f, "Bush", C * at(x, -0.5, 110 + rng:NextNumber(0, 60)), rng:NextNumber(0.7, 1.5))
	end
end

-- The day's schedule, pinned on a cork board by the yard door (Server.Jail writes on it).
function J.board(f)
	local old = f:FindFirstChild("ScheduleBoard", true)
	if old then
		old.Parent:Destroy()
	end
	local m = model(f, "Board")
	local cf = C * at(-17, 7.2, NEAR - 0.45) * turn(0)
	solid(m, V(7.6, 6.6, 0.2), cf, rgb(64, 56, 42), M.Wood) -- frame
	local cork = deco(m, V(7.1, 6.1, 0.12), cf * at(0, 0, -0.1), rgb(132, 104, 72), M.Fabric)
	cork.Name = "ScheduleBoard"
	return m
end

-- Booking and release, a wing on the east end of the cell block (Server.Jail). You come in here:
-- photo on the line, prints, everything in a bag, the uniform. You leave through here: your bag
-- back at the property cage, out the steel door, across the lot to the county bus stop.
-- Safe to run again: it takes the old wing away and opens the block's east wall itself.
J.WING = { x0 = 50, x1 = 82, z0 = -72, z1 = -38, high = 12, door = -48.5, exit = -44, road = 105 }
function J.wing(f)
	local w = J.WING
	local old = f:FindFirstChild("Wing")
	if old then
		old:Destroy()
	end
	local spots = f:FindFirstChild("Spots")
	for _, s in spots:GetChildren() do
		if s:GetAttribute("Wing") then
			s:Destroy()
		end
	end
	local m = model(f, "Wing")
	local function mark(name, cf)
		local s = spot(spots, name, cf)
		s:SetAttribute("Wing", true)
		return s
	end

	-- a doorway through the block's east wall (and its painted band), once
	for _, p in f:GetChildren() do
		if p:IsA("BasePart") and math.abs(p.Position.X - (J.ORIGIN.X + HALF)) < 1.2 and math.abs(p.Size.Z - (FAR * -1 + NEAR)) < 0.5 and p.Size.Z > 40 then
			local z0, z1, y0, y1 = FAR, NEAR, p.Position.Y - p.Size.Y / 2, p.Position.Y + p.Size.Y / 2
			local a, b = w.door - 2, w.door + 2
			for _, piece in { { z0, a, y0, y1 }, { b, z1, y0, y1 }, { a, b, 8, y1 } } do
				if piece[4] > piece[3] then
					local c = p:Clone()
					c.Size = V(p.Size.X, piece[4] - piece[3], piece[2] - piece[1])
					c.CFrame = CFrame.new(p.Position.X, J.ORIGIN.Y + (piece[3] + piece[4]) / 2, J.ORIGIN.Z + (piece[1] + piece[2]) / 2)
					c.Parent = f
				end
			end
			p:Destroy()
		end
	end

	-- the room
	local floor = solid(m, V(w.x1 - w.x0, 0.4, w.z1 - w.z0), C * at((w.x0 + w.x1) / 2 + 0.5, -0.14, (w.z0 + w.z1) / 2), rgb(118, 116, 108), M.Concrete)
	floor.MaterialVariant = "CityConcrete"
	solid(m, V(w.x1 - w.x0 + 2, 1, w.z1 - w.z0 + 2), C * at((w.x0 + w.x1) / 2 + 0.5, w.high + 0.5, (w.z0 + w.z1) / 2), rgb(104, 104, 100), M.Concrete)
	local function side(x1, z1, x2, z2, y1, y2, into)
		grime(wall(m, x1, z1, x2, z2, y1, y2, BLOCK, nil, 1), 0.15)
		if into and y1 == 0 then
			deco(m, V(math.max(math.abs(x2 - x1), 0.06), 4.6, math.max(math.abs(z2 - z1), 0.06)), C * at((x1 + x2) / 2 + into.X * 0.52, 2.3, (z1 + z2) / 2 + into.Z * 0.52), TRIM, M.Plaster).CastShadow = false
		end
	end
	side(w.x0, w.z0, w.x1, w.z0, 0, w.high, V(0, 0, 1))
	side(w.x0, w.z1, w.x1, w.z1, 0, w.high, V(0, 0, -1))
	side(w.x1, w.z0, w.x1, w.exit - 2, 0, w.high, V(-1, 0, 0))
	side(w.x1, w.exit + 2, w.x1, w.z1, 0, w.high, V(-1, 0, 0))
	side(w.x1, w.exit - 2, w.x1, w.exit + 2, 8, w.high)
	tube(m, 60, w.high - 0.8, -62, 8, 28, 0.85)
	tube(m, 72, w.high - 0.8, -62, 8, 28, 0.85)
	tube(m, 66, w.high - 0.8, -46, 8, 28, 0.85)
	words(deco(f, V(9, 1.2, 0.1), C * at(HALF - 0.62, 9.2, w.door) * turn(pi / 2), rgb(52, 58, 56), M.Metal), "BOOKING / RELEASE", rgb(200, 198, 184), Enum.Font.SpecialElite).Parent = m

	-- the line you stand on for the photo: a height chart, and the camera across from it
	local chart = deco(m, V(6, 8, 0.08), C * at(60, 4.4, w.z0 + 0.56), rgb(196, 194, 186), M.SmoothPlastic)
	chart.CastShadow = false
	for k = 0, 7 do
		deco(m, V(k % 2 == 0 and 6 or 3, 0.08, 0.05), C * at(60 - (k % 2 == 0 and 0 or 1.5), 0.8 + k, w.z0 + 0.62), rgb(40, 40, 42), M.SmoothPlastic).CastShadow = false
	end
	deco(m, V(3, 0.06, 0.6), C * at(60, 0.07, w.z0 + 2.6), rgb(196, 170, 60), M.SmoothPlastic) -- the line on the floor
	mark("BookIn", C * at(60, 0, w.z0 + 2.6) * turn(pi))
	local cam = model(m, "Camera")
	for k = 0, 2 do
		local a = k * pi * 2 / 3
		deco(cam, V(0.14, 5.2, 0.14), C * at(60 + math.sin(a) * 0.7, 2.5, -62 + math.cos(a) * 0.7) * CFrame.Angles(math.cos(a) * 0.14, 0, -math.sin(a) * 0.14), rgb(30, 30, 32), M.Metal)
	end
	local box = solid(cam, V(1.2, 0.9, 1.4), C * at(60, 5.4, -62), rgb(34, 34, 36), M.SmoothPlastic)
	box.Name = "BookCamera"
	deco(cam, V(0.6, 0.6, 0.4), C * at(60, 5.4, -62.85), rgb(14, 14, 16), M.Glass)
	local flash = Instance.new("PointLight")
	flash.Name, flash.Range, flash.Brightness, flash.Color, flash.Enabled = "Flash", 22, 6, rgb(236, 240, 255), false
	flash.Parent = box
	mark("BookOfficer", C * at(62.5, 0, -60.5) * turn(0.5))

	-- prints: a counter with a glass scanner
	local prints = solid(m, V(4, 3.4, 2), C * at(70, 1.7, -67), rgb(92, 96, 92), M.Metal)
	prints.Name = "PrintsCounter"
	deco(m, V(1.2, 0.1, 1), C * at(70, 3.45, -66.6), rgb(60, 140, 120), M.Glass)
	deco(m, V(1.4, 1.1, 0.2), C * at(71.3, 4.1, -67.6) * CFrame.Angles(-0.3, 0, 0), rgb(28, 30, 32), M.SmoothPlastic) -- the little screen

	-- the property cage: counter, bars, a slot, and the shelf of bags behind it
	solid(m, V(2, 3.6, 12), C * at(76, 1.8, -55), rgb(92, 96, 92), M.Metal)
	local counter = solid(m, V(2.6, 0.3, 12.4), C * at(76, 3.75, -55), STEEL, M.Metal)
	counter.Name = "PropertyCounter"
	for z = -60.6, -49.4, 0.8 do
		if math.abs(z + 55) > 1.6 then
			deco(m, V(0.14, w.high - 3.9, 0.14), C * at(76.9, 3.9 + (w.high - 3.9) / 2, z), BAR, M.Metal)
		end
	end
	solid(m, V(0.3, w.high - 9, 12), C * at(76.9, 9 + (w.high - 9) / 2, -55), BAR, M.Metal).Transparency = 1
	words(deco(m, V(6, 1, 0.1), C * at(75.1, 10.2, -55) * turn(pi / 2), rgb(52, 58, 56), M.Metal), "PROPERTY", rgb(200, 198, 184), Enum.Font.SpecialElite)
	for _, z in { -61.5, -48.5 } do -- the cage's ends, so nobody walks around the counter
		wall(m, 76, z, w.x1, z, 0, w.high, BAR, M.Metal, 0.3).Transparency = 0.6
	end
	for row = 0, 2 do
		solid(m, V(1.6, 0.2, 10), C * at(81, 2 + row * 2.4, -55), rgb(84, 70, 52), M.Wood)
		for n = 0, 5 do
			if rng:NextNumber() < 0.75 then
				deco(m, V(1.1, 1.3, 0.9), C * at(81, 2.75 + row * 2.4, -59.2 + n * 1.65) * turn(rng:NextNumber(-0.2, 0.2)), rgb(112, 106, 88), M.Plastic) -- clear bags gone cloudy
			end
		end
	end
	local bag = deco(m, V(1.2, 1.4, 1), C * at(76, 4.6, -55), rgb(150, 142, 118), M.Plastic)
	bag.Name, bag.Transparency = "CounterBag", 1
	mark("BookClerk", C * at(78.6, 0, -55) * turn(pi / 2))

	-- a bench to wait on, and the steel door out
	solid(m, V(10, 0.4, 1.6), C * at(60, 1.7, w.z1 - 1.3), rgb(92, 96, 92), M.Metal)
	for _, x in { 56, 64 } do
		solid(m, V(0.3, 1.5, 1.2), C * at(x, 0.75, w.z1 - 1.3), BAR, M.Metal)
	end
	local door = solid(m, V(0.4, 8, 4), C * at(w.x1, 4, w.exit), rgb(78, 84, 82), M.DiamondPlate)
	door.Name = "ExitDoor"
	deco(door, V(0.5, 1.4, 0.8), C * at(w.x1, 5.8, w.exit), rgb(40, 50, 54), M.Glass).Parent = m
	words(deco(m, V(4, 0.8, 0.1), C * at(w.x1 - 0.6, 9, w.exit) * turn(-pi / 2), rgb(52, 58, 56), M.Metal), "EXIT", rgb(200, 198, 184), Enum.Font.SpecialElite)

	-- outside: a walk across the lot, the road, and the county bus stop
	solid(m, V(w.road - 7 - w.x1, 0.4, 5), C * at((w.x1 + w.road - 7) / 2, -0.1, w.exit), rgb(132, 128, 118), M.Concrete)
	local road = solid(m, V(14, 0.4, 320), C * at(w.road, -0.12, -40), rgb(58, 58, 60), M.Asphalt)
	road.MaterialVariant = ""
	for z = -190, 110, 12 do
		deco(m, V(0.3, 0.03, 5), C * at(w.road, 0.09, z), rgb(186, 168, 96), M.SmoothPlastic)
	end
	T.busStop(m, C * at(w.road - 9.5, 0, w.exit + 4) * turn(-pi / 2))
	local sign = model(m, "BusSign")
	cyl(sign, 9, 0.25, C * at(w.road - 8, 4.5, w.exit - 3) * CFrame.Angles(0, 0, pi / 2), rgb(120, 124, 126), M.Metal)
	local plate = solid(sign, V(0.15, 2, 1.6), C * at(w.road - 8, 8.2, w.exit - 3), rgb(36, 74, 120), M.Metal)
	plate.Name = "BusPlate"
	words(plate, "COUNTY 9", rgb(226, 224, 214), Enum.Font.GothamBold, Enum.NormalId.Right)
	words(plate, "COUNTY 9", rgb(226, 224, 214), Enum.Font.GothamBold, Enum.NormalId.Left)
	mark("BusStop", C * at(w.road - 8.5, 0, w.exit) * turn(-pi / 2))
	T.streetLamp(m, C * at(w.road - 9, 0, w.exit - 12) * turn(-pi / 2))
	return m
end

function J.build()
	return T.stage("Jail", function(f)
		local spots = Instance.new("Folder")
		spots.Name = "Spots"
		spots.Parent = f
		cellBlock(f, spots)
		yard(f, spots)
		J.board(f)
		J.wing(f)
	end)
end

return J
