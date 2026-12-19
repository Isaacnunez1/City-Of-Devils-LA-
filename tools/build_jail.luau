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
J.UP = 10.4 -- how high the second tier is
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
		local pad = solid(f, V(2.7, 0.5, 6.4), cf * at(0, y + 0.35, 0), rgb(96, 104, 92), M.SmoothPlastic)
		pad.CanCollide = y < 3
		deco(f, V(2.2, 0.35, 1.2), cf * at(0, y + 0.72, -2.4), rgb(176, 172, 160), M.SmoothPlastic)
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
			if tier == 0 then -- (the doors, the stairs and everything upstairs are J.tiers)
				bars(f, x - 4.7, x + 0.6, FAR + 11, 0, 9.4)
				bars(f, x + 0.6, x + 4.7, FAR + 11, 8, 1.4)
				bunk(f, C * at(x - 2.9, 0, FAR + 4.2))
				-- steel toilet and sink
				solid(f, V(1.5, 1.5, 1.8), C * at(x + 3.6, 0.75, FAR + 1.6), STEEL, M.Metal)
				solid(f, V(1.7, 2, 0.6), C * at(x + 3.6, 2.5, FAR + 0.9), STEEL, M.Metal)
				deco(f, V(1.1, 0.06, 1.2), C * at(x + 3.6, 1.53, FAR + 1.7), rgb(34, 36, 38), M.Metal)
				spot(spots, "Cell", C * at(x + 1.2, 0, FAR + 6) * turn(pi))
			end
			words(deco(f, V(2, 1.1, 0.1), C * at(x - 2.2, y + 9.1, FAR + 11.3) * turn(pi), rgb(60, 66, 64), M.Metal), (tier == 0 and "A" or "B") .. (i + 1), rgb(206, 204, 190), Enum.Font.SpecialElite)
			deco(f, V(2.4, 1.3, 0.1), C * at(x, y + 7.6, FAR + 0.6), rgb(20, 24, 28), M.Glass) -- slit window
		end
		wall(f, 45, FAR, 45, FAR + 11, y, y + 9.8, BLOCK, nil, 0.6)
	end
	-- second tier walkway
	solid(f, V(90, 0.6, 16), C * at(0, 10.1, FAR + 8), rgb(112, 112, 106), M.Concrete)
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
			deco(f, V(1.9, 0.28, 1.5), t * at(rng:NextNumber(-0.3, 0.3), 3.28 + n * 0.28, -2.2) * turn(rng:NextNumber(-0.1, 0.1)), n % 2 == 0 and rgb(196, 190, 176) or rgb(176, 112, 62), M.SmoothPlastic)
		end
		for n = 0, 5 do -- and the pile that isn't
			deco(f, V(rng:NextNumber(1.2, 2), 0.4, rng:NextNumber(1, 1.8)), t * at(rng:NextNumber(-0.6, 0.6), 3.3 + n * 0.16, 1.8 + rng:NextNumber(-0.6, 0.6)) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), rng:NextNumber(-0.3, 0.3)), n % 2 == 0 and rgb(176, 112, 62) or rgb(190, 184, 170), M.SmoothPlastic)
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
		solid(f, V(1.8, 0.5, 6), b * at(0, 1.7, 0), rgb(60, 52, 46), M.SmoothPlastic)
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
	local cork = deco(m, V(7.1, 6.1, 0.12), cf * at(0, 0, -0.1), rgb(132, 104, 72), M.SmoothPlastic)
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
	words(deco(f, V(6, 1.2, 0.1), C * at(HALF - 0.62, 9.2, w.door) * turn(pi / 2), rgb(52, 58, 56), M.Metal), "BOOKING", rgb(200, 198, 184), Enum.Font.SpecialElite).Parent = m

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
	deco(m, V(1.2, 0.1, 1), C * at(70, 3.45, -66.6), rgb(60, 140, 120), M.Glass).Name = "PrintGlass"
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
	words(deco(m, V(6, 1, 0.1), C * at(75.1, 10.2, -55) * turn(pi / 2), rgb(52, 58, 56), M.Metal), "3  PROPERTY", rgb(200, 198, 184), Enum.Font.SpecialElite)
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

	-- which way to go: numbers on the wall and a line on the floor, from the photo to the block
	words(deco(m, V(5, 1, 0.1), C * at(60, 9.6, w.z0 + 0.6) * turn(pi), rgb(52, 58, 56), M.Metal), "1  PHOTO", rgb(200, 198, 184), Enum.Font.SpecialElite)
	words(deco(m, V(5, 1, 0.1), C * at(70, 8, w.z0 + 0.6) * turn(pi), rgb(52, 58, 56), M.Metal), "2  PRINTS", rgb(200, 198, 184), Enum.Font.SpecialElite)
	words(deco(m, V(7, 1, 0.1), C * at(w.x0 + 0.6, 9.2, w.door) * turn(-pi / 2), rgb(52, 58, 56), M.Metal), "4  CELL BLOCK", rgb(200, 198, 184), Enum.Font.SpecialElite)
	local path = { { 62, -67.5 }, { 69.5, -64.2 }, { 72.8, -61 }, { 72.8, -52 }, { 69, -48.5 }, { 51, -48.5 } }
	for i = 2, #path do
		local a, b = V(path[i - 1][1], 0, path[i - 1][2]), V(path[i][1], 0, path[i][2])
		local s = deco(m, V(0.35, 0.03, (b - a).Magnitude + 0.2), C * CFrame.lookAt((a + b) / 2, b) * at(0, 0.08, 0), rgb(186, 158, 62), M.Concrete)
		s.Transparency = 0.2
	end
	-- the gate to the block: bars that slide (Server.Jail). Block is what you can't walk through.
	local gate = model(m, "BookGate")
	local stop = solid(gate, V(0.6, 8, 4.2), C * at(w.x0, 4, w.door), BAR, M.Metal)
	stop.Name, stop.Transparency, stop.CanQuery, stop.CastShadow = "Block", 1, false, false
	for z = -1.8, 1.81, 0.6 do
		deco(gate, V(0.16, 8, 0.16), C * at(w.x0, 4, w.door + z), BAR, M.Metal)
	end
	for _, y in { 0.2, 4, 7.8 } do
		deco(gate, V(0.22, 0.26, 4.1), C * at(w.x0, y, w.door), BAR, M.Metal)
	end
	gate.WorldPivot = C * at(w.x0, 0, w.door)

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
-- A doorway through one of the block's long walls along z (and its painted band), at x. Safe to rerun:
-- the pieces left are shorter than the gap test.
local function opening(f, x, a, b, top)
	for _, p in f:GetChildren() do
		if p:IsA("BasePart") and math.abs(p.Position.X - (J.ORIGIN.X + x)) < 1.2 and p.Size.Z > 40 and p.Size.X < 1.5 then
			local z0, z1 = p.Position.Z - J.ORIGIN.Z - p.Size.Z / 2, p.Position.Z - J.ORIGIN.Z + p.Size.Z / 2
			local y0, y1 = p.Position.Y - p.Size.Y / 2, p.Position.Y + p.Size.Y / 2
			if z0 > a or z1 < b then -- the hole isn't in this one
				continue
			end
			for _, piece in { { z0, a, y0, y1 }, { b, z1, y0, y1 }, { a, b, top, y1 } } do
				if piece[4] > piece[3] and piece[2] > piece[1] then
					local c = p:Clone()
					c.Size = V(p.Size.X, piece[4] - piece[3], piece[2] - piece[1])
					c.CFrame = CFrame.new(p.Position.X, J.ORIGIN.Y + (piece[3] + piece[4]) / 2, J.ORIGIN.Z + (piece[1] + piece[2]) / 2)
					c.Parent = f
				end
			end
			p:Destroy()
		end
	end
end

local function fresh(f, name, tag) -- takes away an old copy and its spots
	local old = f:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local spots = f:FindFirstChild("Spots")
	for _, s in spots:GetChildren() do
		if s:GetAttribute(tag) then
			s:Destroy()
		end
	end
	return model(f, name), spots, function(name2, cf)
		local s = spot(spots, name2, cf)
		s:SetAttribute(tag, true)
		return s
	end
end

local function room(m, x0, x1, z0, z1, high, skip) -- floor, roof, painted walls (skip = which side is the block's)
	local floor = solid(m, V(x1 - x0, 0.4, z1 - z0), C * at((x0 + x1) / 2, -0.14, (z0 + z1) / 2), rgb(118, 116, 108), M.Concrete)
	floor.MaterialVariant = "CityConcrete"
	solid(m, V(x1 - x0 + 2, 1, z1 - z0 + 2), C * at((x0 + x1) / 2, high + 0.5, (z0 + z1) / 2), rgb(104, 104, 100), M.Concrete)
	local function side(ax, az, bx, bz, into)
		grime(wall(m, ax, az, bx, bz, 0, high, BLOCK, nil, 1), 0.15)
		deco(m, V(math.max(math.abs(bx - ax), 0.06), 4.6, math.max(math.abs(bz - az), 0.06)), C * at((ax + bx) / 2 + into.X * 0.52, 2.3, (az + bz) / 2 + into.Z * 0.52), TRIM, M.Plaster).CastShadow = false
	end
	side(x0, z0, x1, z0, V(0, 0, 1))
	side(x0, z1, x1, z1, V(0, 0, -1))
	if skip ~= "west" then
		side(x0, z0, x0, z1, V(1, 0, 0))
	end
	if skip ~= "east" then
		side(x1, z0, x1, z1, V(-1, 0, 0))
	end
end

-- The chow hall, off the west end of the cell block: the serving line, the kitchen behind its pass,
-- and steel tables with stools (spots Chow, one per stool, looking at the table). Server.Jail seats
-- people there at chow and hands out trays at the part ChowLine.
J.CHOW = { x0 = -86, x1 = -50, z0 = -114, z1 = -32, high = 14, door = -40 }
function J.chow(f)
	local w = J.CHOW
	local m, _, mark = fresh(f, "Chow", "Chow")
	opening(f, -HALF, w.door - 2.2, w.door + 2.2, 8.5)
	room(m, w.x0, w.x1, w.z0, w.z1, w.high, "east")
	grime(wall(m, w.x1, w.z0, w.x1, -80, 0, w.high, BLOCK, nil, 1), 0.15) -- past the end of the cell block
	deco(m, V(0.06, 4.6, -80 - w.z0), C * at(w.x1 - 0.52, 2.3, (w.z0 - 80) / 2), TRIM, M.Plaster).CastShadow = false
	for z = -106, -42, 16 do
		tube(m, -66, w.high - 0.8, z, 8, 30, 0.85)
		tube(m, -55, w.high - 0.8, z, 6, 26, 0.8)
	end
	tube(m, -78, w.high - 0.8, -96, 8, 30, 0.8)
	-- which way to go, painted on the floor: in along the wall, up the counter
	local function stripe(x0, z0, x1, z1)
		deco(m, V(math.max(math.abs(x1 - x0), 0.3), 0.03, math.max(math.abs(z1 - z0), 0.3)), C * at((x0 + x1) / 2, 0.08, (z0 + z1) / 2), rgb(176, 148, 62), M.Concrete).Transparency = 0.25
	end
	stripe(-52, -37.2, -71.4, -37.2)
	stripe(-71.4, -37.2, -71.4, -70)
	words(deco(m, V(7, 1, 0.1), C * at(-62, 8.2, w.z1 - 0.56), rgb(52, 58, 56), M.Metal), "LINE STARTS HERE", rgb(200, 198, 184), Enum.Font.SpecialElite)
	words(deco(f, V(9, 1.2, 0.1), C * at(-HALF + 0.62, 9.6, w.door) * turn(-pi / 2), rgb(52, 58, 56), M.Metal), "CHOW HALL", rgb(200, 198, 184), Enum.Font.SpecialElite).Parent = m

	-- the kitchen wall, with the pass you see the pots through, and a door for the kitchen crew
	local K = -81
	wall(m, K, w.z0, K, -70, 0, w.high, BLOCK, nil, 0.8)
	wall(m, K, -70, K, -48, 0, 3.6, BLOCK, nil, 0.8)
	wall(m, K, -70, K, -48, 7.4, w.high, BLOCK, nil, 0.8)
	wall(m, K, -48, K, -46, 0, w.high, BLOCK, nil, 0.8)
	wall(m, K, -46, K, -42, 8, w.high, BLOCK, nil, 0.8)
	wall(m, K, -42, K, -38.5, 0, w.high, BLOCK, nil, 0.8)
	wall(m, K, -38.5, K, -34.5, 0, 3.4, BLOCK, nil, 0.8)
	wall(m, K, -38.5, K, -34.5, 6.8, w.high, BLOCK, nil, 0.8)
	wall(m, K, -34.5, K, w.z1, 0, w.high, BLOCK, nil, 0.8)
	-- the commissary window (part Commissary, Ms. Reyes behind it), and the soups stacked on the rack behind her
	local window = solid(m, V(1.8, 0.25, 4.4), C * at(K + 0.3, 3.5, -36.5), STEEL, M.Metal)
	window.Name = "Commissary"
	for z = -38.2, -34.8, 0.68 do
		if math.abs(z + 36.5) > 0.5 then
			deco(m, V(0.14, 3.4, 0.14), C * at(K, 5.1, z), BAR, M.Metal)
		end
	end
	words(deco(m, V(5, 0.9, 0.1), C * at(K + 0.48, 8, -36.5) * turn(-pi / 2), rgb(52, 58, 56), M.Metal), "COMMISSARY", rgb(200, 198, 184), Enum.Font.SpecialElite)
	mark("Commissary", C * at(-83, 0, -36.5) * turn(-pi / 2))
	for row = 0, 2 do
		solid(m, V(1.4, 0.2, 5), C * at(-85.3, 1.6 + row * 1.8, -36.5), rgb(84, 70, 52), M.Wood)
		for n = 0, 6 do
			if rng:NextNumber() < 0.8 then
				deco(m, V(0.9, 0.6, 0.6), C * at(-85.3, 2 + row * 1.8, -38.6 + n * 0.7), n % 3 == 0 and rgb(196, 186, 150) or rgb(176, 54, 42), M.Plastic)
			end
		end
	end
	deco(m, V(0.06, 4.6, 6), C * at(K + 0.45, 2.3, -73), TRIM, M.Plaster).CastShadow = false
	deco(m, V(0.06, 4.6, 3.5), C * at(K + 0.45, 2.3, -40.25), TRIM, M.Plaster).CastShadow = false
	deco(m, V(0.06, 4.6, 2.5), C * at(K + 0.45, 2.3, -33.25), TRIM, M.Plaster).CastShadow = false
	words(deco(m, V(6, 1, 0.1), C * at(K + 0.48, 9.2, -59) * turn(-pi / 2), rgb(52, 58, 56), M.Metal), "NO TALKING IN LINE", rgb(200, 198, 184), Enum.Font.SpecialElite)
	tube(m, -83.5, w.high - 0.8, -59, 6, 22, 0.7)
	for k = 0, 2 do -- the kettles and the stove
		local z = -68 + k * 6
		cyl(m, 4.6, 3.2, C * at(-84, 2.3, z), STEEL, M.Metal)
		cyl(m, 0.3, 3.3, C * at(-84, 4.75, z), rgb(90, 92, 92), M.Metal)
	end
	prop(m, "Shelf", C * at(-85.2, 0, -50) * turn(-pi / 2), 1, true)

	-- the serving line: steel counter, steam pans under the glass, a rail to slide the tray on
	local line = solid(m, V(2.8, 0.25, 22.4), C * at(-76, 3.5, -59), STEEL, M.Metal)
	line.Name = "ChowLine"
	solid(m, V(2, 3.4, 22), C * at(-76, 1.7, -59), rgb(92, 96, 92), M.Metal)
	solid(m, V(0.9, 0.15, 22), C * at(-74.5, 3.05, -59), STEEL, M.Metal)
	for k = 0, 5 do
		deco(m, V(1.8, 0.2, 2.6), C * at(-76.3, 3.63, -68 + k * 3.4), rgb(52, 54, 52), M.Metal)
		deco(m, V(1.5, 0.12, 2.2), C * at(-76.3, 3.7, -68 + k * 3.4), ({ rgb(150, 112, 70), rgb(196, 184, 150), rgb(112, 74, 48), rgb(176, 150, 92) })[k % 4 + 1], M.SmoothPlastic)
	end
	local glass = solid(m, V(0.12, 1.6, 22), C * at(-75.4, 5.1, -59) * CFrame.Angles(0, 0, -0.25), rgb(150, 162, 160), M.Glass)
	glass.Transparency = 0.55
	for k = 0, 7 do
		deco(m, V(1.3, 0.12, 1.7), C * at(-76.1, 3.7 + k * 0.13, -48.6) * turn(rng:NextNumber(-0.05, 0.05)), rgb(176, 160, 120), M.Plastic) -- the trays
	end
	mark("Cook", C * at(-79, 0, -60) * turn(-pi / 2))
	for _, z in { -50, -56, -62, -68 } do -- reach over anywhere along it for a tray (Server.Chow)
		local p = solid(m, V(0.4, 0.4, 0.4), C * at(-74.4, 3.7, z), STEEL, M.Metal)
		p.Name, p.Transparency, p.CanCollide, p.CanQuery = "TrayLine", 1, false, false
	end

	-- the tables, each with four stools bolted to it (far enough from the line that a stool's Sit doesn't take the E key from the tray)
	-- (Table = whose, 1 to 6: both tables in a row are one group's, County.Inside.Groups own 1 to 5 with
	-- their names scratched in the top, and the row by the door, 6, is for anybody)
	for row, z in { -58, -70, -82, -94, -106, -46 } do
		for _, x in { -65.5, -54.5 } do
			steelTable(m, C * at(x, 0, z))
			for _, sx in { -2.4, 2.4 } do
				for _, sz in { -3, 3 } do
					mark("Chow", C * at(x + sx, 0, z + sz) * turn(sz > 0 and 0 or pi)):SetAttribute("Table", row)
				end
			end
			local scratched = ({ "FLATS", "CENIZA", "HARBOR", "KINGSDALE", "JADE ROW" })[row]
			if scratched then
				local p = deco(m, V(2.6, 0.02, 0.9), C * at(x + rng:NextNumber(-1.4, 1.4), 3.14, z + rng:NextNumber(-0.5, 0.5)) * turn(rng:NextNumber(-0.25, 0.25)), rgb(120, 124, 126), M.Metal)
				p.Transparency = 1
				words(p, scratched, rgb(196, 198, 196), Enum.Font.PermanentMarker, Enum.NormalId.Top)
			end
		end
	end
	mark("Guard", C * at(-62, 0, -36))
	for _ = 1, 14 do
		local k = rng:NextNumber(3, 7)
		local stain = deco(m, V(k, 0.02, k), C * at(rng:NextNumber(-72, -52), 0.07, rng:NextNumber(-112, -34)) * turn(rng:NextNumber(0, 6)), rgb(90, 88, 80), M.Concrete)
		stain.Transparency = 1
		T.picture(stain, "GroundGrime", Enum.NormalId.Top, nil, nil, 0.45)
	end
	return m
end

-- The dayroom's TV in its steel cage (part TVScreen, drawn by Server.Jail), plastic chairs in front
-- of it (spots TVSeat).
function J.dayroom(f)
	local m, _, mark = fresh(f, "Dayroom", "Dayroom")
	local tx = -29
	solid(m, V(7, 4.4, 1.2), C * at(tx, 9, -31.1), rgb(40, 42, 44), M.Metal)
	local screen = solid(m, V(6, 3.4, 0.1), C * at(tx, 9, -31.76), rgb(10, 12, 14), M.SmoothPlastic)
	screen.Name = "TVScreen"
	for k = -3, 3 do -- the cage
		deco(m, V(0.12, 4.6, 0.12), C * at(tx + k * 1.1, 9, -32.2), BAR, M.Metal)
	end
	for _, y in { 6.8, 11.2 } do
		deco(m, V(7.2, 0.14, 1.4), C * at(tx, y, -31.5), BAR, M.Metal)
	end
	deco(m, V(1, 4, 0.6), C * at(tx, 13.2, -30.8), rgb(60, 62, 64), M.Metal) -- the bracket
	for row = 0, 1 do
		for k = 0, 3 do
			local c = C * at(tx - 4 + k * 2.7, 0, -37 - row * 3) * turn(pi)
			local blue = rgb(70 + rng:NextInteger(-6, 6), 80, 92)
			solid(m, V(1.8, 0.25, 1.7), c * at(0, 1.8, 0), blue, M.Plastic)
			solid(m, V(1.8, 1.8, 0.2), c * at(0, 2.8, 0.85) * CFrame.Angles(-0.12, 0, 0), blue, M.Plastic)
			for _, lx in { -0.75, 0.75 } do
				for _, lz in { -0.7, 0.7 } do
					deco(m, V(0.14, 1.7, 0.14), c * at(lx, 0.85, lz), rgb(64, 66, 68), M.Metal)
				end
			end
			mark("TVSeat", c)
		end
	end

	return m
end

-- The showers: a tiled room of their own off the east side of the yard, 26 heads (parts ShowerHead
-- with Hole, Spray, Steam and N; spot Shower with the same N is where you stand, facing the wall).
-- Server.Showers runs them.
J.SHOWERS = { x0 = 50, x1 = 88, z0 = 2, z1 = 36, high = 11, door = 19 }
function J.showers(f)
	local w = J.SHOWERS
	local m, _, mark = fresh(f, "Showers", "Showers")
	opening(f, HALF, w.door - 3, w.door + 3, 8.5)
	for _, p in f:GetChildren() do -- the weeds that grew where the door is now
		if p:IsA("BasePart") and p.Size.Y < 4 and math.abs(p.Position.X - 49) < 1.5 and math.abs(p.Position.Z - J.ORIGIN.Z - w.door) < 4 then
			p:Destroy()
		end
	end
	room(m, w.x0, w.x1, w.z0, w.z1, w.high, "west")
	local TILE, WET = rgb(172, 178, 170), rgb(140, 146, 140)
	deco(m, V(w.x1 - w.x0 - 6, 0.06, w.z1 - w.z0 - 1), C * at((w.x0 + 6 + w.x1) / 2, 0.09, (w.z0 + w.z1) / 2), WET, M.CeramicTiles)
	for _, z in { w.z0 + 0.56, w.z1 - 0.56 } do
		deco(m, V(w.x1 - w.x0 - 6, 8, 0.1), C * at((w.x0 + 6 + w.x1) / 2, 4, z), TILE, M.CeramicTiles)
	end
	deco(m, V(0.1, 8, w.z1 - w.z0 - 1), C * at(w.x1 - 0.56, 4, w.door), TILE, M.CeramicTiles)
	solid(m, V(26, 8, 0.8), C * at(72, 4, w.door), TILE, M.CeramicTiles) -- the wall down the middle, heads on both sides
	words(deco(f, V(9, 1.2, 0.1), C * at(HALF - 0.68, 9.6, w.door) * turn(pi / 2), rgb(52, 58, 56), M.Metal), "SHOWERS", rgb(200, 198, 184), Enum.Font.SpecialElite).Parent = m
	for _, x in { 60, 72, 83 } do
		for _, z in { 10, 28 } do
			tube(m, x, w.high - 0.6, z, 6, 22, 0.75)
		end
	end
	for _, z in { 9, 29 } do -- benches and towels by the door
		solid(m, V(1.6, 0.25, 9), C * at(52, 1.7, z), rgb(96, 82, 62), M.Wood)
		for _, k in { -3.6, 3.6 } do
			solid(m, V(1.2, 1.6, 0.3), C * at(52, 0.8, z + k), BAR, M.Metal)
		end
		deco(m, V(0.2, 0.4, 9), C * at(50.7, 6, z), rgb(84, 70, 52), M.Wood)
		for k = 0, 4 do
			if rng:NextNumber() < 0.75 then
				deco(m, V(0.3, 2.4, 1.1), C * at(50.95, 4.7, z - 3.6 + k * 1.8), rgb(176 - k * 6, 172 - k * 5, 158), M.SmoothPlastic)
			end
		end
	end
	local n = 0
	local function head(x, z, way) -- way = which side of the wall you stand on
		n += 1
		deco(m, V(0.2, 3, 0.2), C * at(x, 6.2, z + way * 0.12), STEEL, M.Metal)
		deco(m, V(0.5, 0.5, 0.2), C * at(x, 4, z + way * 0.14), STEEL, M.Metal)
		local p = solid(m, V(0.6, 0.3, 0.6), C * at(x, 7.7, z + way * 0.75), STEEL, M.Metal)
		p.Name, p.CanCollide = "ShowerHead", false
		p:SetAttribute("N", n)
		local hole = Instance.new("Attachment")
		hole.Name, hole.Position = "Hole", V(0, -0.2, 0)
		hole.Orientation = V(way * -16, 0, 0)
		hole.Parent = p
		local spray = Instance.new("ParticleEmitter")
		spray.Name, spray.Enabled = "Spray", false
		spray.EmissionDirection = Enum.NormalId.Bottom
		spray.Rate, spray.Speed, spray.SpreadAngle = 60, NumberRange.new(14, 18), Vector2.new(11, 11)
		spray.Lifetime = NumberRange.new(0.42, 0.5)
		spray.Acceleration = V(0, -20, 0)
		spray.Size = NumberSequence.new(0.07)
		spray.Transparency = NumberSequence.new(0.3)
		spray.Color = ColorSequence.new(rgb(206, 216, 220))
		spray.LightEmission = 0.1
		spray.Parent = hole
		local steam = Instance.new("ParticleEmitter")
		steam.Name, steam.Enabled = "Steam", false
		steam.Rate, steam.Speed, steam.Lifetime = 2, NumberRange.new(0.5, 1), NumberRange.new(3, 5)
		steam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5), NumberSequenceKeypoint.new(1, 6) })
		steam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.88), NumberSequenceKeypoint.new(1, 1) })
		steam.SpreadAngle = Vector2.new(40, 40)
		steam.Parent = hole
		cyl(m, 0.06, 0.9, C * at(x, 0.13, z + way * 2.4), rgb(30, 30, 32), M.Metal)
		mark("Shower", C * at(x, 0, z + way * 2) * turn(way > 0 and 0 or pi)):SetAttribute("N", n)
	end
	for x = 59, 83, 4 do
		head(x, w.z0 + 0.6, 1)
		head(x, w.z1 - 0.6, -1)
	end
	for x = 61, 83, 4.4 do
		head(x, w.door + 0.4, 1)
		head(x, w.door - 0.4, -1)
	end
	mark("Towels", C * at(54, 0, w.door) * turn(-pi / 2))
	for _ = 1, 8 do
		local k = rng:NextNumber(3, 7)
		local stain = deco(m, V(k, 0.02, k), C * at(rng:NextNumber(57, 85), 0.14, rng:NextNumber(6, 32)) * turn(rng:NextNumber(0, 6)), rgb(90, 88, 80), M.Concrete)
		stain.Transparency = 1
		T.picture(stain, "GroundGrime", Enum.NormalId.Top, nil, nil, 0.5)
	end
	return m
end

-- The hall: as big as the cell block again, between the block and the yard. Two wide ways through from
-- the block, the weights indoors at the west end, heavy punching sacks, table tennis, a second TV, more
-- phones, and a steel table for each group (spots TableSeat and Hang with Group; Sack; Pong; Pace).
-- Server.Daily is what people do in here. Safe to run again.
J.HALL = { z1 = 31, ways = { { -48, -34 }, { 17, 34 } } }
J.TABLES = { -- whose table it is: x, z
	Flats = { -16, 7 }, Ceniza = { -16, 25 }, Harbor = { 14, 5 }, Kingsdale = { 31, 5 }, Jade = { 12, -13 },
}
function J.hall(f)
	local Z1 = J.HALL.z1
	-- two ways through the old outside wall
	for _, way in J.HALL.ways do
		for _, p in f:GetChildren() do
			if p:IsA("BasePart") and math.abs(p.Position.Z - J.ORIGIN.Z - NEAR) < 0.7 and p.Size.X > 10 and p.Size.Z < 1.1 and p.Position.Y < 13 and p.Position.Y - p.Size.Y / 2 < 0.2 then
				local x0, x1 = p.Position.X - p.Size.X / 2, p.Position.X + p.Size.X / 2
				local y1 = p.Position.Y + p.Size.Y / 2
				if x0 < way[1] and x1 > way[2] then
					for _, piece in { { x0, way[1], 0, y1 }, { way[2], x1, 0, y1 }, { way[1], way[2], 12, y1 } } do
						if piece[4] > piece[3] then
							local c = p:Clone()
							c.Size = V(piece[2] - piece[1], piece[4] - piece[3], p.Size.Z)
							c.CFrame = CFrame.new((piece[1] + piece[2]) / 2, (piece[3] + piece[4]) / 2, p.Position.Z)
							c.Parent = f
						end
					end
					p:Destroy()
				end
			end
		end
	end
	local function within(p, x, z0, z1) -- near the side walls, in this stretch
		local a = p - J.ORIGIN
		return math.abs(math.abs(a.X) - x) < 2.4 and a.Z > z0 and a.Z < z1
	end
	for _, p in f:GetChildren() do
		if p.Name == "Bush" then
			if within(p:GetPivot().Position, 49, NEAR, Z1) then
				p:Destroy()
			end
		elseif p:IsA("BasePart") then
			local a = p.Position - J.ORIGIN
			if a.Y > 16.8 and a.Y < 19.2 and p.Size.Y < 1.3 and p.Size.X < 1.3 and p.Size.Z < 1.3 and within(p.Position, 50, NEAR, Z1 + 0.5) then
				p:Destroy() -- the razor wire that was over the yard here
			elseif math.abs(a.Y - 24.5) < 1 and a.Z < NEAR + 1 and a.Z > NEAR - 1 and p.Size.X > 40 then
				p.CFrame += V(0, 0, Z1 - NEAR) -- the name on the front
			end
		end
	end
	local m, spots, mark = fresh(f, "Hall", "Hall")
	for _, p in spots:GetChildren() do -- nobody stands around "outside" in here any more
		local z = p.Position.Z - J.ORIGIN.Z
		if p.Name == "Yard" and z < Z1 + 1 then
			p:Destroy()
		elseif p.Name == "Guard" and math.abs(p.Position.X + 43) < 0.5 and z > 30 and z < 32 then
			p.CFrame += V(0, 0, 5)
		end
	end
	for _, p in { { -10, 42 }, { 6, 37 }, { -14, 52 }, { 4, 56 }, { 22, 40 }, { 36, 37 } } do
		mark("Yard", C * at(p[1], 0, p[2]))
	end
	local floor = solid(m, V(HALF * 2, 0.4, Z1 - NEAR - 0.5), C * at(0, -0.14, (NEAR + 0.5 + Z1) / 2), rgb(120, 118, 110), M.Concrete)
	floor.MaterialVariant = "CityConcrete"
	-- the roof: two halves and a long barred skylight
	local ROOF = rgb(104, 104, 100)
	solid(m, V(HALF * 2 + 2, 1, 23), C * at(0, TALL + 0.5, NEAR + 12.5), ROOF, M.Concrete)
	solid(m, V(HALF * 2 + 2, 1, Z1 + 1 - 3), C * at(0, TALL + 0.5, (Z1 + 1 + 3) / 2), ROOF, M.Concrete)
	solid(m, V(HALF * 2 + 2, 0.3, 8), C * at(0, TALL + 0.8, -1), rgb(176, 186, 180), M.Glass).Transparency = 0.45
	for _, z in { -5, 3 } do
		solid(m, V(HALF * 2, 1.6, 0.5), C * at(0, TALL - 0.6, z), rgb(84, 90, 88), M.Metal)
	end
	for x = -48, 48, 6 do
		deco(m, V(0.4, 0.5, 8), C * at(x, TALL + 0.3, -1), BAR, M.Metal)
	end
	-- walls: the yard's, taller, painted half way up
	for _, side in { -1, 1 } do
		grime(wall(m, side * HALF, NEAR, side * HALF, Z1 + 0.5, 17, TALL + 1, BLOCK, nil, 1.2), 0.2)
		local gap = side < 0 and { -20.5, -15.5 } or { 15.6, 22.4 } -- the infirmary, the showers
		for _, s in { { NEAR + 0.5, gap[1] }, { gap[2], Z1 - 0.5 } } do
			deco(m, V(0.06, 4.6, s[2] - s[1]), C * at(side * (HALF - 0.63), 2.3, (s[1] + s[2]) / 2), TRIM, M.Plaster).CastShadow = false
		end
	end
	for _, side in { -1, 1 } do
		grime(wall(m, side * 6, Z1, side * HALF, Z1, 0, TALL, BLOCK), 0.15)
		for _, z in { -1, 1 } do -- painted in here and out there
			deco(m, V(HALF - 6, 4.6, 0.06), C * at(side * (HALF + 6) / 2, 2.3, Z1 + z * 0.52), TRIM, M.Plaster).CastShadow = false
		end
		deco(m, V(HALF - 6, 4.6, 0.06), C * at(side * (HALF + 6) / 2, 2.3, NEAR + 0.53), TRIM, M.Plaster).Name = "OldWall"
		solid(m, V(0.6, 11, 1.6), C * at(side * 6, 5.5, Z1), TRIM, M.Metal)
	end
	for _, p in m:GetChildren() do -- (the paint on the block's side stops where the ways through are)
		if p.Name == "OldWall" then
			for _, way in J.HALL.ways do
				if (way[1] + way[2]) * (p.Position.X - J.ORIGIN.X) > 0 then
					local s = way[1] < 0 and -1 or 1
					local a, b = math.min(math.abs(way[1]), math.abs(way[2])), math.max(math.abs(way[1]), math.abs(way[2]))
					for _, piece in { { 6, a }, { b, HALF } } do
						deco(m, V(piece[2] - piece[1], 4.6, 0.06), C * at(s * (piece[1] + piece[2]) / 2, 2.3, NEAR + 0.53), TRIM, M.Plaster).CastShadow = false
					end
				end
			end
			p:Destroy()
		end
	end
	wall(m, -6, Z1, 6, Z1, 11, TALL)
	words(deco(m, V(11, 1.6, 0.1), C * at(0, 12, Z1 - 0.58), rgb(52, 58, 56), M.Metal), "YARD", rgb(200, 198, 184), Enum.Font.SpecialElite)
	for _, way in J.HALL.ways do
		for _, x in way do
			solid(m, V(0.5, 12, 1.5), C * at(x, 6, NEAR), TRIM, M.Metal)
		end
		solid(m, V(way[2] - way[1], 0.5, 1.5), C * at((way[1] + way[2]) / 2, 12, NEAR), TRIM, M.Metal)
		words(deco(m, V(8, 1.3, 0.1), C * at((way[1] + way[2]) / 2, 13.2, NEAR - 0.62), rgb(52, 58, 56), M.Metal), "REC HALL", rgb(200, 198, 184), Enum.Font.SpecialElite)
		words(deco(m, V(8, 1.3, 0.1), C * at((way[1] + way[2]) / 2, 13.2, NEAR + 0.62) * turn(pi), rgb(52, 58, 56), M.Metal), "CELLS", rgb(200, 198, 184), Enum.Font.SpecialElite)
	end
	for x = -38, 38, 19 do -- high windows over the yard
		if math.abs(x) > 8 then
			for _, z in { -0.56, 0.56 } do
				deco(m, V(9, 3.4, 0.1), C * at(x, 15.5, Z1 + z), rgb(150, 158, 150), M.Glass)
			end
			for k = -4, 4 do
				deco(m, V(0.16, 3.4, 0.16), C * at(x + k, 15.5, Z1 - 0.7), BAR, M.Metal)
			end
		end
	end
	for x = -36, 36, 24 do
		for _, z in { -20, 9, 23 } do
			tube(m, x, TALL - 1.2, z, 8, 36, 0.8)
		end
	end
	for _, x in { -25, 25 } do -- what holds the roof up
		for _, z in { -6, 14 } do
			solid(m, V(1.6, TALL, 1.6), C * at(x, TALL / 2, z), BLOCK, M.Concrete)
			deco(m, V(1.66, 4.6, 1.66), C * at(x, 2.3, z), TRIM, M.Plaster)
		end
	end

	-- a table for each group, their name scratched into it, and floor around it to stand on
	for group, t in J.TABLES do
		local c = C * at(t[1], 0, t[2])
		steelTable(m, c)
		local name = deco(m, V(1.1, 0.02, 3), c * at(0, 3.14, 0) * turn(pi / 2), STEEL, M.Metal)
		name.Transparency = 1
		words(name, group == "Jade" and "JADE ROW" or group:upper(), rgb(46, 46, 46), Enum.Font.PermanentMarker, Enum.NormalId.Top)
		for _, x in { -2.4, 2.4 } do
			mark("TableSeat", c * at(x, 0, 3)):SetAttribute("Group", group)
			mark("TableSeat", c * at(x, 0, -3) * turn(pi)):SetAttribute("Group", group)
		end
		for i, k in { { 5.6, 0.8, 1 }, { -5.6, -0.6, -1 }, { 5.2, -3.4, 1 } } do
			local s = mark("DayHang", c * at(k[1], 0, k[2]) * turn(k[3] * pi / 2))
			s:SetAttribute("Group", group)
			s:SetAttribute("N", i)
		end
	end
	for _, t in { { 40, -24 }, { -14, -25 } } do -- and two that are nobody's
		steelTable(m, C * at(t[1], 0, t[2]))
	end

	-- the weights' corner: rubber on the floor and a sign
	local mat = solid(m, V(23, 0.06, 29), C * at(-38, 0.08, 16), rgb(58, 57, 55), M.Rubber)
	mat.CanCollide = false
	words(deco(m, V(0.1, 1.5, 9), C * at(-HALF + 0.68, 9, 8), rgb(52, 58, 56), M.Metal), "WEIGHTS", rgb(200, 198, 184), Enum.Font.SpecialElite, Enum.NormalId.Right)

	-- three heavy sacks on chains, off a steel beam
	solid(m, V(22, 0.7, 0.7), C * at(-37, 10.6, -8), BAR, M.Metal)
	for _, x in { -48, -26 } do
		solid(m, V(0.7, 10.6, 0.7), C * at(x, 5.3, -8), BAR, M.Metal)
	end
	for n, x in { -44, -37, -30 } do
		local sack = model(m, "HeavySack")
		local body = cyl(sack, 4.4, 1.7, C * at(x, 4.6, -8), n == 2 and rgb(58, 40, 34) or rgb(44, 44, 46), M.Leather)
		body.Name = "Body"
		for _, y in { 3.6, 5.6 } do -- tape, where everybody hits it
			cyl(sack, 0.5, 1.74, C * at(x, y, -8), rgb(150, 146, 134), M.Fabric).CanCollide = false
		end
		deco(sack, V(0.1, 3.6, 0.1), C * at(x, 8.6, -8), STEEL, M.Metal).Name = "Chain"
		sack.PrimaryPart = body
		sack:SetAttribute("N", n)
		mark("Sack", C * at(x, 0, -11) * turn(pi)):SetAttribute("N", n)
	end

	-- table tennis, the net held up with tape
	local p = C * at(-14, 0, -9)
	solid(m, V(9, 0.25, 5), p * at(0, 2.9, 0), rgb(44, 74, 62), M.Wood)
	for _, z in { -2.45, 2.45 } do
		deco(m, V(9, 0.02, 0.1), p * at(0, 3.04, z), rgb(200, 198, 188), M.SmoothPlastic)
	end
	deco(m, V(9, 0.02, 0.06), p * at(0, 3.04, 0), rgb(200, 198, 188), M.SmoothPlastic)
	deco(m, V(0.06, 0.5, 5.4), p * at(0, 3.3, 0), rgb(196, 194, 182), M.Fabric).Transparency = 0.25
	for _, x in { -3.6, 3.6 } do
		for _, z in { -1.9, 1.9 } do
			solid(m, V(0.25, 2.8, 0.25), p * at(x, 1.4, z), BAR, M.Metal)
		end
	end
	mark("Pong", p * at(6.2, 0, 0) * turn(pi / 2)):SetAttribute("N", 1)
	mark("Pong", p * at(-6.2, 0, 0) * turn(-pi / 2)):SetAttribute("N", 2)

	-- the other TV, on the east wall, and chairs
	local tv = C * at(HALF - 1.2, 9, -8) * turn(pi / 2)
	solid(m, V(7, 4.4, 1.2), tv, rgb(40, 42, 44), M.Metal)
	local screen = solid(m, V(6, 3.4, 0.1), tv * at(0, 0, -0.66), rgb(10, 12, 14), M.SmoothPlastic)
	screen.Name = "TVScreen"
	for k = -3, 3 do
		deco(m, V(0.12, 4.6, 0.12), tv * at(k * 1.1, 0, -1.1), BAR, M.Metal)
	end
	for row = 0, 1 do
		for k = 0, 3 do
			local c = C * at(42 - row * 3.2, 0, -12 + k * 2.7) * turn(-pi / 2)
			local blue = rgb(96, 84 + rng:NextInteger(-6, 6), 70)
			solid(m, V(1.8, 0.25, 1.7), c * at(0, 1.8, 0), blue, M.Plastic)
			solid(m, V(1.8, 1.8, 0.2), c * at(0, 2.8, 0.85) * CFrame.Angles(-0.12, 0, 0), blue, M.Plastic)
			for _, lx in { -0.75, 0.75 } do
				for _, lz in { -0.7, 0.7 } do
					deco(m, V(0.14, 1.7, 0.14), c * at(lx, 0.85, lz), rgb(64, 66, 68), M.Metal)
				end
			end
			mark("TVSeat", c)
		end
	end

	-- three more phones, and benches along the wall by the yard door
	for k = 0, 2 do
		local c = C * at(12 + k * 4.4, 0, Z1 - 0.8) * turn(0)
		phone(m, c)
		mark("Payphone", c * at(0, 4.4, -1))
	end
	for _, x in { 33, 43 } do
		solid(m, V(8, 0.3, 1.8), C * at(x, 1.8, Z1 - 1.8), rgb(96, 82, 62), M.Wood)
		for _, k in { -3.2, 3.2 } do
			solid(m, V(0.3, 1.7, 1.4), C * at(x + k, 0.85, Z1 - 1.8), BAR, M.Metal)
		end
		for _, k in { -2, 2 } do
			mark("BenchSeat", C * at(x + k, 0, Z1 - 1.8))
		end
	end
	for _, way in { { -44, -23, -10, -23 }, { 36, 11, 8, 11 }, { 9, 22, 46, 24 }, { -8, -58, 30, -58 }, { -23, -2, -23, 28 } } do -- up and down, up and down
		local s = mark("Pace", C * at(way[1], 0, way[2]))
		s:SetAttribute("X", way[3])
		s:SetAttribute("Z", J.ORIGIN.Z + way[4])
	end
	for _ = 1, 16 do
		local k = rng:NextNumber(3, 8)
		local stain = deco(m, V(k, 0.02, k), C * at(rng:NextNumber(-44, 44), 0.07, rng:NextNumber(NEAR + 4, Z1 - 4)) * turn(rng:NextNumber(0, 6)), rgb(90, 88, 80), M.Concrete)
		stain.Transparency = 1
		T.picture(stain, "GroundGrime", Enum.NormalId.Top, nil, nil, 0.45)
	end
	return m
end

-- Jail jobs (Server.Jail): the pot sink in the kitchen (PotSink), the mop bucket by the chow hall door
-- (MopBucket; spots MopSpot with Near = where it is, in words), the book cart by the release window
-- (BookCart; spots BookSlip on the cell bars) and the barber chair (BarberChair; spot Barber to sit in).
function J.jobs(f)
	local m, _, mark = fresh(f, "Jobs", "Jobs")
	-- pots: a deep steel sink against the kitchen's back wall, and the pots waiting for it
	local sink = solid(m, V(2.4, 0.3, 3.4), C * at(-84.7, 3, -44), STEEL, M.Metal)
	sink.Name = "PotSink"
	solid(m, V(2.2, 2.85, 3.2), C * at(-84.7, 1.42, -44), rgb(96, 100, 98), M.Metal)
	deco(m, V(1.8, 0.1, 2.8), C * at(-84.7, 3.13, -44), rgb(40, 42, 44), M.Metal)
	deco(m, V(0.2, 1.4, 0.2), C * at(-85.7, 3.8, -44), STEEL, M.Metal)
	deco(m, V(0.8, 0.16, 0.16), C * at(-85.35, 4.45, -44), STEEL, M.Metal)
	for k = 0, 2 do
		cyl(m, 1.1 - k * 0.15, 1.8 - k * 0.3, C * at(-84.6, 0.55 + k * 1.05, -46.6), k == 1 and rgb(70, 72, 72) or STEEL, M.Metal)
	end
	-- the mop and its bucket
	local bucket = cyl(m, 1.4, 1.6, C * at(-47.4, 0.7, -33.6), rgb(176, 150, 52), M.Plastic)
	bucket.Name = "MopBucket"
	deco(m, V(1.3, 0.06, 1.3), C * at(-47.4, 1.3, -33.6), rgb(76, 72, 58), M.Glass).Transparency = 0.3
	deco(m, V(0.14, 5.2, 0.14), C * at(-47.9, 2.6, -32.9) * CFrame.Angles(0.2, 0, 0.12), rgb(150, 120, 80), M.Wood)
	deco(m, V(1, 0.5, 0.6), C * at(-47.6, 0.3, -33.5) * CFrame.Angles(0.2, 0, 0.12), rgb(196, 190, 170), M.SmoothPlastic)
	for _, s in {
		-- (each more than 5 studs from any stool or chair, or its Sit prompt takes the E key)
		{ -72, -38, "the chow hall door" }, { -72, -60, "the chow line" }, { -55, -35, "the chow hall" },
		{ -14, -44, "the TV" }, { 0, -36, "the yard door" }, { -25, -64, "the cells" }, { 5, -62, "the cells" },
		{ 38, -58, "the phones" }, { -30, -55, "the laundry" }, { 20, -47, "the steel tables" },
	} do
		mark("MopSpot", C * at(s[1], 0, s[2])):SetAttribute("Near", s[3])
	end
	-- the book cart: paperbacks with the covers torn off
	local cart = solid(m, V(2.2, 0.2, 3.6), C * at(43, 2.8, -48), rgb(70, 74, 76), M.Metal)
	cart.Name = "BookCart"
	solid(m, V(2.2, 0.2, 3.6), C * at(43, 1, -48), rgb(70, 74, 76), M.Metal)
	for _, x in { -1, 1 } do
		for _, z in { -1.7, 1.7 } do
			deco(m, V(0.12, 2.6, 0.12), C * at(43 + x, 1.6, -48 + z), STEEL, M.Metal)
			cyl(m, 0.25, 0.5, C * at(43 + x, 0.25, -48 + z) * CFrame.Angles(0, 0, pi / 2), rgb(30, 30, 32), M.Rubber)
		end
	end
	for row = 0, 1 do
		for n = 0, 8 do
			local tone = ({ rgb(140, 60, 50), rgb(60, 80, 110), rgb(190, 176, 130), rgb(70, 100, 70) })[rng:NextInteger(1, 4)]
			deco(m, V(1.5, rng:NextNumber(0.8, 1.2), 0.32), C * at(43, (row == 0 and 1.6 or 3.4), -49.5 + n * 0.36) * CFrame.Angles(rng:NextNumber(-0.12, 0.12), 0, 0), tone, M.Plastic)
		end
	end
	for i = 0, 7 do
		mark("BookSlip", C * at(-35 + i * 10 - 2.5, 4.5, -68.72) * turn(pi))
	end
	-- the barber chair: a plastic chair, a scrap of mirror, a towel
	local c = C * at(38, 0, -35)
	local seat = solid(m, V(1.9, 0.25, 1.8), c * at(0, 1.8, 0), rgb(120, 60, 46), M.Plastic)
	seat.Name = "BarberChair"
	solid(m, V(1.9, 2.2, 0.2), c * at(0, 3, 0.9) * CFrame.Angles(0.12, 0, 0), rgb(120, 60, 46), M.Plastic)
	for _, lx in { -0.8, 0.8 } do
		for _, lz in { -0.75, 0.75 } do
			deco(m, V(0.14, 1.7, 0.14), c * at(lx, 0.85, lz), rgb(64, 66, 68), M.Metal)
		end
	end
	deco(m, V(1.6, 0.1, 0.5), c * at(0, 4.1, 0.95), rgb(206, 200, 186), M.SmoothPlastic)
	deco(m, V(2.4, 3, 0.08), C * at(38, 5.6, -30.6), rgb(150, 160, 162), M.Glass).Reflectance = 0.35
	words(deco(m, V(2.6, 0.8, 0.06), C * at(38, 7.7, -30.66), rgb(196, 190, 170), M.SmoothPlastic), "CUTS", rgb(40, 40, 44), Enum.Font.PermanentMarker)
	mark("Barber", c * turn(0))
	return m
end

-- The yard's games (Server.Yard): the rim's middle (Rim) and where the ball lives (BallHome) on the
-- half court, the chalk wall behind the hoop (ScoreWall), a dumbbell rack (Dumbbells), a pull-up
-- bar (PullUpBar), and the handball spot and chalk (HandballSpot, HandballBoard).
function J.games(f)
	local old = f:FindFirstChild("Games")
	if old then
		old:Destroy()
	end
	local m = model(f, "Games")
	local function mark(name, cf, size)
		local p = spot(m, name, cf)
		if size then
			p.Size = size
		end
		return p
	end
	mark("Rim", C * at(28, 10.4, 61.4))
	mark("BallHome", C * at(36, 0.58, 46))
	local slate = solid(m, V(8, 4, 0.1), C * at(40, 6.5, 69.32), rgb(46, 50, 48), M.Slate)
	slate.Name = "ScoreWall"
	for _ = 1, 5 do -- old scores wiped with a hand
		deco(m, V(rng:NextNumber(1, 2.5), rng:NextNumber(0.4, 0.9), 0.02), C * at(40 + rng:NextNumber(-3, 3), 6.5 + rng:NextNumber(-1.4, 1.4), 69.26), rgb(98, 100, 96), M.Slate).Transparency = 0.6
	end
	-- the dumbbell rack against the west wall
	local r = C * at(-47.6, 0, 24)
	solid(m, V(1.6, 0.2, 5), r * at(0, 1.2, 0), STEEL, M.Metal)
	solid(m, V(1.6, 0.2, 5), r * at(0, 2.4, 0), STEEL, M.Metal)
	for _, z in { -2.3, 2.3 } do
		solid(m, V(1.4, 2.5, 0.2), r * at(0, 1.25, z), BAR, M.Metal)
	end
	for shelf = 0, 1 do
		for n = 0, 3 do
			local d = r * at(0, 1.5 + shelf * 1.2, -1.7 + n * 1.15)
			cyl(m, 1.1, 0.16, d * CFrame.Angles(0, 0, pi / 2), STEEL, M.Metal)
			for _, x in { -0.45, 0.45 } do
				cyl(m, 0.22, 0.55, d * at(x, 0, 0) * CFrame.Angles(0, 0, pi / 2), rgb(46, 46, 48), M.Metal)
			end
		end
	end
	mark("Dumbbells", C * at(-46, 2.6, 24), V(1, 1, 4))
	-- the pull-up bar
	for _, z in { -1.6, 1.6 } do
		solid(m, V(0.35, 6.3, 0.35), C * at(-28, 3.15, 28 + z), BAR, M.Metal)
	end
	local bar = solid(m, V(0.2, 0.2, 3.6), C * at(-28, 6.1, 28), STEEL, M.Metal)
	bar.Name = "PullUpBar"
	-- handball: a service line, and the chalk on the wall
	deco(m, V(0.35, 0.03, 18), C * at(-26, 0.02, 41), rgb(176, 172, 158), M.Concrete).Transparency = 0.35
	mark("HandballSpot", C * at(-25, 2.5, 41))
	local chalkBoard = deco(m, V(6, 2.4, 0.06), C * at(-33.36, 10, 41) * turn(-pi / 2), rgb(46, 50, 48), M.Slate)
	chalkBoard.Name = "HandballBoard"
	return m
end

-- The dayroom tables, the library shelf and the letter desk (Server.Tables). On the two front tables:
-- dominoes (part DominoTable, where the tiles go down) and a chess board (part ChessBoard, 8 x 8,
-- square 0 at its -X -Z corner); stools to sit on (spots Stool, attribute Table = "Dom" or "Chess",
-- looking at the table). Against the wall by the yard door: the shelf (BookShelf), the desk
-- (LetterDesk) and the chalk slate for the table kings (TableBoard).
function J.tables(f)
	local m = select(1, fresh(f, "Tables", "Tables"))
	local function mark(name, cf, size)
		local p = spot(m, name, cf)
		if size then
			p.Size = size
		end
		return p
	end
	for _, t in { { "Dom", -8 }, { "Chess", 8 } } do
		local c = C * at(t[2], 0, -42)
		for _, x in { -2.4, 2.4 } do
			mark("Stool", c * at(x, 0, 3)):SetAttribute("Table", t[1])
			mark("Stool", c * at(x, 0, -3) * turn(pi)):SetAttribute("Table", t[1])
		end
	end
	mark("DominoTable", C * at(-8, 3.16, -42), V(6, 0.1, 3))
	local board = solid(m, V(2.88, 0.06, 2.88), C * at(8, 3.155, -42), rgb(40, 34, 28), M.Wood)
	board.Name = "ChessBoard"
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.PixelsPerStud, gui.LightInfluence = Enum.NormalId.Top, 40, 1
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	for i = 0, 63 do
		local sq = Instance.new("Frame")
		sq.BorderSizePixel = 0
		sq.Size = UDim2.fromScale(1 / 8, 1 / 8)
		sq.Position = UDim2.fromScale(i % 8 / 8, i // 8 / 8)
		sq.BackgroundColor3 = (i % 8 + i // 8) % 2 == 0 and rgb(158, 148, 122) or rgb(74, 58, 46)
		sq.Parent = gui
	end
	gui.Parent = board
	-- the library: a steel shelf of paperbacks
	local s = C * at(9.4, 0, -31.2)
	for _, y in { 0.3, 2, 3.7, 5.4 } do
		solid(m, V(4.4, 0.12, 1.2), s * at(0, y, 0), STEEL, M.Metal)
	end
	for _, x in { -2.15, 2.15 } do
		solid(m, V(0.12, 5.8, 1.2), s * at(x, 2.9, 0), BAR, M.Metal)
	end
	for _, y in { 0.36, 2.06, 3.76 } do
		local x = -2
		while x < 1.9 do
			local w = rng:NextNumber(0.18, 0.34)
			local h = rng:NextNumber(1, 1.4)
			local tone = ({ rgb(140, 60, 50), rgb(60, 80, 110), rgb(190, 176, 130), rgb(70, 100, 70), rgb(150, 140, 120) })[rng:NextInteger(1, 5)]
			deco(m, V(w, h, 0.9), s * at(x + w / 2, y + h / 2 + 0.06, 0.05) * CFrame.Angles(0, 0, rng:NextNumber(-0.05, 0.05)), tone, M.Plastic)
			x += w + 0.02
		end
	end
	local shelf = mark("BookShelf", s * at(0, 3, -0.4), V(4.2, 5, 1))
	shelf.Name = "BookShelf"
	words(deco(m, V(3.4, 0.7, 0.06), C * at(9.4, 6.6, -30.66), rgb(196, 190, 170), M.SmoothPlastic), "LIBRARY", rgb(40, 40, 44), Enum.Font.PermanentMarker)
	-- the letter desk
	local d = C * at(13.6, 0, -31.6)
	solid(m, V(2.6, 0.16, 1.6), d * at(0, 2.9, 0), rgb(110, 98, 80), M.Wood)
	for _, lx in { -1.15, 1.15 } do
		for _, lz in { -0.65, 0.65 } do
			deco(m, V(0.14, 2.8, 0.14), d * at(lx, 1.4, lz), STEEL, M.Metal)
		end
	end
	deco(m, V(0.9, 0.02, 1.1), d * at(-0.3, 2.99, 0) * CFrame.Angles(0, 0.15, 0), rgb(226, 222, 206), M.SmoothPlastic)
	deco(m, V(0.05, 0.05, 0.5), d * at(0.4, 3.01, 0.1) * CFrame.Angles(0, -0.5, 0), rgb(30, 50, 110), M.SmoothPlastic)
	local desk = mark("LetterDesk", d * at(0, 3.3, -0.6), V(2.4, 1, 1))
	desk.Name = "LetterDesk"
	local slot = deco(m, V(1.4, 0.5, 0.08), C * at(15.4, 4.2, -30.64), rgb(70, 74, 76), M.Metal)
	words(slot, "MAIL", rgb(200, 198, 184), Enum.Font.SpecialElite)
	-- the chalk slate for the table kings
	local slate = solid(m, V(6, 2.6, 0.1), C * at(11.4, 9.4, -30.66), rgb(46, 50, 48), M.Slate)
	slate.Name = "TableBoard"
	return m
end

-- A loose block low in each ground-floor cell's back wall, between the bunk and the toilet: your
-- stash (Server.Hustle). Cell = 1 to 8 from west to east, the same order Server.Jail gives cells.
function J.stash(f)
	local m = select(1, fresh(f, "Stash", "Stash"))
	for i = 0, 15 do -- 1 to 8 downstairs, 9 to 16 upstairs
		local x, y = -35 + i % 8 * 10, i > 7 and J.UP or 0
		local b = solid(m, V(1.3, 0.62, 0.3), C * at(x - 0.4, y + 0.62, FAR + 0.18), rgb(118, 115, 101), M.Concrete)
		b.Name = "StashBlock"
		b:SetAttribute("Cell", i + 1)
		b.CanCollide = false
		deco(m, V(1.42, 0.05, 0.31), C * at(x - 0.4, y + 0.95, FAR + 0.18), rgb(60, 58, 52), M.Concrete) -- the crack round it
		deco(m, V(1.42, 0.05, 0.31), C * at(x - 0.4, y + 0.29, FAR + 0.18), rgb(60, 58, 52), M.Concrete)
	end
	return m
end

-- Both tiers for real (Round 159): the stairs up, the landing, rails you can't walk through, the eight
-- cells upstairs with their bunks, and a barred door that slides on every one of the sixteen (model
-- CellDoor: attributes Cell, Open, Slide; its part Block is what stops you). Cell 1 to 8 are A1 to A8,
-- 9 to 16 are B1 to B8. CellCard is the strip by the door with a name on it. Safe to rerun.
J.STAIRS = { x0 = 17, x1 = 33, z0 = -63.8, z1 = -59.2, land = 38 }
function J.tiers(f)
	local m, _, mark = fresh(f, "Tiers", "Tiers")
	local front, edge, up, s = FAR + 11, FAR + 15.8, J.UP, J.STAIRS
	for _, p in f:GetChildren() do -- what used to be there: painted-on doors, sealed cells, a rail you fell through
		if p:IsA("BasePart") and p.Material == M.Metal then
			local at0 = p.Position - J.ORIGIN
			local sealed = math.abs(at0.Z - front) < 0.2 and at0.Y > up and at0.Y < TALL - 1 and p.Size.Y ~= 1.1
			local rail = math.abs(at0.Z - edge) < 0.2 and at0.Y > up
			local fake = math.abs(p.Size.Z - 3.9) < 0.05 and math.abs(p.Size.Y - 8) < 0.05 and math.abs(at0.Z - front - 2.2) < 0.2
			if sealed or rail or fake then
				p:Destroy()
			end
		end
	end
	for i = 0, 15 do
		local x, y = -35 + i % 8 * 10, i > 7 and up or 0
		if i > 7 then
			bars(m, x - 4.7, x + 0.6, front, y, 9.2)
			bars(m, x + 0.6, x + 4.7, front, y + 8, 1.2)
			bunk(m, C * at(x - 2.9, y, FAR + 4.2))
			solid(m, V(1.5, 1.5, 1.8), C * at(x + 3.6, y + 0.75, FAR + 1.6), STEEL, M.Metal)
			solid(m, V(1.7, 2, 0.6), C * at(x + 3.6, y + 2.5, FAR + 0.9), STEEL, M.Metal)
			deco(m, V(1.1, 0.06, 1.2), C * at(x + 3.6, y + 1.53, FAR + 1.7), rgb(34, 36, 38), M.Metal)
			mark("Cell", C * at(x + 1.2, y, FAR + 6) * turn(pi))
		end
		local door = model(m, "CellDoor")
		door:SetAttribute("Cell", i + 1)
		door:SetAttribute("Slide", V(-4.2, 0, 0))
		door:SetAttribute("Open", true)
		T.tag(door, "CellDoor")
		local z = front + 0.42
		local block = solid(door, V(4.3, 7.9, 0.3), C * at(x + 2.65, y + 4, z), BAR, M.Metal)
		block.Name, block.Transparency, block.CastShadow, block.CanQuery, block.CanCollide = "Block", 1, false, false, false
		for k = 0, 5 do
			deco(door, V(0.16, 7.8, 0.16), C * at(x + 0.7 + k * 0.78, y + 4, z), BAR, M.Metal)
		end
		for _, h in { 0.15, 3.5, 4.5, 7.85 } do
			deco(door, V(4.3, 0.24, 0.24), C * at(x + 2.65, y + h, z), BAR, M.Metal)
		end
		deco(door, V(0.7, 1.1, 0.34), C * at(x + 4.3, y + 4, z), rgb(96, 92, 74), M.Metal) -- the lock box
		deco(m, V(8.8, 0.24, 0.34), C * at(x + 0.4, y + 8.1, z), rgb(60, 64, 64), M.Metal) -- the track it hangs on
		local card = deco(m, V(2.5, 0.7, 0.06), C * at(x - 2.2, y + 8.1, z + 0.22) * turn(pi), rgb(188, 182, 160), M.SmoothPlastic)
		card.Name = "CellCard"
		card:SetAttribute("Cell", i + 1)
		words(card, "", rgb(36, 36, 40), Enum.Font.PermanentMarker)
	end
	-- a rail: three pipes, posts, and something solid you can lean on
	local function rail(a, b)
		local long = (b - a).Magnitude
		local cf = C * CFrame.lookAt((a + b) / 2, b)
		for _, h in { 1.2, 2.4, 3.6 } do
			deco(m, V(0.14, 0.14, long), cf * at(0, h, 0), BAR, M.Metal)
		end
		local stop = solid(m, V(0.2, 4, long), cf * at(0, 2, 0), BAR, M.Metal)
		stop.Transparency, stop.CastShadow, stop.CanQuery = 1, false, false
		local n = math.max(1, math.floor(long / 5 + 0.5))
		for k = 0, n do
			local p = a:Lerp(b, k / n)
			deco(m, V(0.18, 3.7, 0.18), C * at(p.X, p.Y + 1.85, p.Z), BAR, M.Metal)
		end
	end
	rail(V(-45, up, edge), V(s.x1, up, edge))
	rail(V(s.land, up, edge), V(45, up, edge))
	rail(V(-44.9, up, front), V(-44.9, up, edge))
	rail(V(44.9, up, front), V(44.9, up, edge))
	-- the landing
	local mid, wide = (s.z0 + s.z1) / 2, s.z1 - s.z0
	solid(m, V(s.land - s.x1, 0.5, wide + 0.3), C * at((s.x1 + s.land) / 2, up - 0.25, mid - 0.15), rgb(92, 96, 94), M.DiamondPlate)
	rail(V(s.x1, up, s.z1), V(s.land, up, s.z1))
	rail(V(s.land, up, s.z0), V(s.land, up, s.z1))
	for _, z in { s.z0 + 0.3, s.z1 - 0.3 } do
		solid(m, V(0.5, up - 0.5, 0.5), C * at(s.land - 0.4, (up - 0.5) / 2, z), TRIM, M.Metal)
	end
	-- the stairs: steel treads you see, a ramp you walk on
	local run, n = s.x1 - s.x0, 13
	for k = 1, n do
		deco(m, V(run / n + 0.25, 0.16, wide - 0.3), C * at(s.x0 + (k - 0.5) * run / n, k * up / n - 0.08, mid), rgb(98, 102, 100), M.DiamondPlate)
	end
	local slope = math.atan2(up, run)
	local long = math.sqrt(up * up + run * run)
	local frame = C * at((s.x0 + s.x1) / 2, up / 2, mid) * CFrame.Angles(0, 0, slope)
	local ramp = solid(m, V(long + 0.3, 0.4, wide), frame * at(0, -0.14, 0), BAR, M.Metal)
	ramp.Name, ramp.Transparency, ramp.CastShadow = "Ramp", 1, false
	for _, z in { -wide / 2, wide / 2 } do
		solid(m, V(long, 0.9, 0.2), frame * at(0, -0.3, z), TRIM, M.Metal)
	end
	rail(V(s.x0, 0, s.z0), V(s.x1, up, s.z0))
	rail(V(s.x0, 0, s.z1), V(s.x1, up, s.z1))
	for _, x in { -30, -10, 10, 30 } do
		tube(m, x, 19.6, FAR + 13.4, 5, 18, 0.6)
	end
	return m
end

-- The hole: the discipline row behind the cell block, where nobody walks by. Four boxes with solid
-- steel doors (a food slot and a slit of glass in each), a concrete slab to sleep on, a steel
-- toilet, one dim tube; a corridor along the front for the COs. Server.Hole puts people in the
-- spots Hole (one per box, looking at the door) and slides trays through the slot.
J.HOLE = { x0 = -18, x1 = 18, z0 = -98, z1 = -84, front = -88, high = 10 }
function J.hole(f)
	local h = J.HOLE
	local m, _, mark = fresh(f, "Hole", "Hole")
	room(m, h.x0, h.x1, h.z0, h.z1, h.high)
	local width = (h.x1 - h.x0) / 4
	for i = 0, 3 do
		local x0 = h.x0 + i * width
		local cx = x0 + width / 2
		if i > 0 then
			grime(wall(m, x0, h.z0, x0, h.front, 0, h.high, BLOCK, nil, 0.8), 0.25)
		end
		-- the front: block wall either side of a steel door
		grime(wall(m, x0, h.front, cx - 1.6, h.front, 0, h.high, BLOCK, nil, 0.8), 0.2)
		grime(wall(m, cx + 1.6, h.front, x0 + width, h.front, 0, h.high, BLOCK, nil, 0.8), 0.2)
		wall(m, cx - 1.6, h.front, cx + 1.6, h.front, 7.6, h.high, BLOCK, nil, 0.8)
		local door = solid(m, V(3.2, 7.6, 0.35), C * at(cx, 3.8, h.front), rgb(86, 92, 90), M.DiamondPlate)
		door.Name = "HoleDoor"
		door:SetAttribute("Cell", i + 1)
		grime(door, 0.3)
		for _, side in { -1, 1 } do -- frame
			deco(m, V(0.22, 7.6, 0.5), C * at(cx + side * 1.7, 3.8, h.front), rgb(62, 66, 66), M.Metal)
		end
		local slot = deco(m, V(1.5, 0.42, 0.08), C * at(cx, 3.5, h.front + 0.22), rgb(48, 50, 50), M.Metal)
		slot.Name = "FoodSlot"
		deco(m, V(1.5, 0.42, 0.08), C * at(cx, 3.5, h.front - 0.22), rgb(48, 50, 50), M.Metal)
		for _, z in { 0.2, -0.2 } do
			local glass = deco(m, V(0.45, 1.6, 0.05), C * at(cx + 0.6, 5.9, h.front + z), rgb(24, 28, 30), M.Glass)
			glass.Transparency = 0.35
		end
		words(deco(m, V(1.5, 0.8, 0.08), C * at(cx - 0.6, 6.4, h.front + 0.24) * turn(pi), rgb(150, 146, 120), M.Metal), "D" .. (i + 1), rgb(36, 36, 34), Enum.Font.SpecialElite)
		-- inside: a slab bunk, a steel toilet, one tube that never goes all the way off
		solid(m, V(2.8, 1.7, 6.8), C * at(x0 + 1.9, 0.85, h.z0 + 4.2), rgb(120, 118, 110), M.Concrete)
		deco(m, V(2.4, 0.3, 6.2), C * at(x0 + 1.9, 1.85, h.z0 + 4.2), rgb(150, 150, 142), M.SmoothPlastic) -- the thin mat
		solid(m, V(1.5, 1.5, 1.8), C * at(x0 + width - 1.3, 0.75, h.z0 + 1.6), STEEL, M.Metal)
		solid(m, V(1.7, 2, 0.6), C * at(x0 + width - 1.3, 2.5, h.z0 + 0.9), STEEL, M.Metal)
		deco(m, V(1.1, 0.06, 1.2), C * at(x0 + width - 1.3, 1.53, h.z0 + 1.7), rgb(34, 36, 38), M.Metal)
		deco(m, V(1.6, 0.3, 0.06), C * at(cx, h.high - 0.8, h.z0 + 0.55), rgb(40, 42, 42), M.Metal) -- the vent
		tube(m, cx, h.high - 0.2, (h.z0 + h.front) / 2, 3, 12, 0.32)
		mark("Hole", C * at(cx + 0.6, 0, (h.z0 + h.front) / 2 + 1) * turn(pi))
	end
	-- the corridor
	for x = -12, 12, 12 do
		tube(m, x, h.high - 0.2, (h.front + h.z1) / 2, 4, 16, 0.55)
	end
	words(deco(m, V(10, 1.4, 0.08), C * at(0, 8.2, h.z1 - 0.56), rgb(120, 118, 106), M.Concrete), "DISCIPLINE", rgb(52, 50, 44), Enum.Font.SpecialElite)
	local back = solid(m, V(0.3, 7.6, 3.4), C * at(h.x1 - 0.5, 3.8, (h.front + h.z1) / 2), rgb(76, 82, 80), M.DiamondPlate)
	back.Name = "HoleEntry"
	mark("HoleCO", C * at(h.x1 - 3, 0, (h.front + h.z1) / 2) * turn(-pi / 2))
	return m
end

-- Visiting, a low block outside the yard's east wall: the visitor side (east, a door off the road
-- and the check-in window, part VisitDesk) and the inmate side (west, closed, the COs bring you)
-- with thick glass between, four booths with a phone on each side. Spots VisitIn / VisitOut (Booth
-- = 1 to 4, looking at the glass), VisitDrop (where the bus lets visitors off), VisitCO.
J.VISIT = { x0 = 56, x1 = 92, z0 = -26, z1 = -6, glass = 72, high = 10, door = -16 }
function J.visits(f)
	local v = J.VISIT
	local m, _, mark = fresh(f, "Visiting", "Visiting")
	local floor = solid(m, V(v.x1 - v.x0, 0.4, v.z1 - v.z0), C * at((v.x0 + v.x1) / 2, -0.14, (v.z0 + v.z1) / 2), rgb(118, 116, 108), M.Concrete)
	floor.MaterialVariant = "CityConcrete"
	solid(m, V(v.x1 - v.x0 + 2, 1, v.z1 - v.z0 + 2), C * at((v.x0 + v.x1) / 2, v.high + 0.5, (v.z0 + v.z1) / 2), rgb(104, 104, 100), M.Concrete)
	local function side(ax, az, bx, bz, into, y1)
		grime(wall(m, ax, az, bx, bz, y1 or 0, v.high, BLOCK, nil, 1), 0.15)
		if not y1 then
			deco(m, V(math.max(math.abs(bx - ax), 0.06), 4.6, math.max(math.abs(bz - az), 0.06)), C * at((ax + bx) / 2 + into.X * 0.52, 2.3, (az + bz) / 2 + into.Z * 0.52), TRIM, M.Plaster).CastShadow = false
		end
	end
	side(v.x0, v.z0, v.x1, v.z0, V(0, 0, 1))
	side(v.x0, v.z1, v.x1, v.z1, V(0, 0, -1))
	side(v.x0, v.z0, v.x0, v.z1, V(1, 0, 0))
	side(v.x1, v.z0, v.x1, v.door - 2, V(-1, 0, 0))
	side(v.x1, v.door + 2, v.x1, v.z1, V(-1, 0, 0))
	side(v.x1, v.door - 2, v.x1, v.door + 2, nil, 7.6)
	-- the glass: a counter, thick panes, block above, a divider between booths on both sides
	local g = v.glass
	solid(m, V(1.4, 3.2, v.z1 - v.z0), C * at(g, 1.6, (v.z0 + v.z1) / 2), rgb(96, 100, 96), M.Concrete)
	solid(m, V(3.4, 0.2, v.z1 - v.z0), C * at(g, 3.3, (v.z0 + v.z1) / 2), STEEL, M.Metal)
	local pane = solid(m, V(0.4, 4.2, v.z1 - v.z0), C * at(g, 5.5, (v.z0 + v.z1) / 2), rgb(150, 166, 162), M.Glass)
	pane.Transparency = 0.6
	grime(wall(m, g, v.z0, g, v.z1, 7.6, v.high, BLOCK, nil, 1), 0.15)
	local width = (v.z1 - v.z0) / 4
	for i = 0, 3 do
		local z0 = v.z0 + i * width
		local cz = z0 + width / 2
		if i > 0 then
			for _, sx in { -1, 1 } do
				solid(m, V(2.4, 6.2, 0.2), C * at(g + sx * 1.9, 3.8, z0), rgb(92, 96, 92), M.Metal)
			end
		end
		for _, sx in { -1, 1 } do -- the phone on each side, and a stool bolted down
			local box = deco(m, V(0.2, 0.9, 0.6), C * at(g + sx * 0.75, 5.1, cz + 1.4), rgb(36, 38, 40), M.Metal)
			deco(m, V(0.3, 1.1, 0.3), C * at(g + sx * 0.82, 4.4, cz + 1.75) * CFrame.Angles(0.25, 0, 0), rgb(22, 22, 24), M.SmoothPlastic)
			box.CastShadow = false
			cyl(m, 1.7, 0.3, C * at(g + sx * 2.6, 0.85, cz), BAR, M.Metal)
			cyl(m, 0.24, 1.5, C * at(g + sx * 2.6, 1.8, cz), rgb(70, 74, 72), M.Metal)
		end
		words(deco(m, V(1, 0.7, 0.08), C * at(g + 0.62, 7.95, cz) * turn(-pi / 2), rgb(52, 58, 56), M.Metal), tostring(i + 1), rgb(200, 198, 184), Enum.Font.SpecialElite)
		mark("VisitIn", C * at(g - 2.6, 0, cz) * turn(-pi / 2)):SetAttribute("Booth", i + 1)
		mark("VisitOut", C * at(g + 2.6, 0, cz) * turn(pi / 2)):SetAttribute("Booth", i + 1)
	end
	for _, z in { -21, -11 } do
		tube(m, (v.x0 + g) / 2, v.high - 0.2, z, 4, 14, 0.55)
		tube(m, (g + v.x1) / 2, v.high - 0.2, z, 4, 18, 0.8)
	end
	deco(m, V(0.3, 7.4, 3.2), C * at(v.x0 + 0.6, 3.7, -16), rgb(78, 84, 82), M.DiamondPlate) -- where they bring you in
	words(deco(m, V(8, 1, 0.08), C * at(g + 0.62, 9.15, -16) * turn(-pi / 2), rgb(52, 58, 56), M.Metal), "NO CONTACT VISITS", rgb(200, 198, 184), Enum.Font.SpecialElite)
	-- the visitor window
	local desk = solid(m, V(2, 3.6, 6), C * at(v.x1 - 4, 1.8, v.z0 + 4), rgb(92, 96, 92), M.Metal)
	desk.Name = "VisitDesk"
	solid(m, V(0.2, 3.4, 6), C * at(v.x1 - 4.6, 5.3, v.z0 + 4), rgb(150, 166, 162), M.Glass).Transparency = 0.55
	words(deco(m, V(5, 0.8, 0.08), C * at(v.x1 - 4.6, 7.6, v.z0 + 4) * turn(pi / 2), rgb(52, 58, 56), M.Metal), "VISITOR CHECK-IN", rgb(200, 198, 184), Enum.Font.SpecialElite)
	mark("VisitCO", C * at(v.x1 - 2.2, 0, v.z0 + 4) * turn(pi / 2))
	solid(m, V(8, 0.4, 1.6), C * at(v.x1 - 2, 1.7, v.z1 - 1.3), rgb(92, 96, 92), M.Metal) -- a bench to wait on
	-- outside: the walk from the road, the sign
	solid(m, V(J.WING.road - 7 - v.x1, 0.4, 5), C * at((v.x1 + J.WING.road - 7) / 2, -0.1, v.door), rgb(132, 128, 118), M.Concrete)
	words(deco(m, V(7, 1.4, 0.1), C * at(v.x1 + 0.6, 8.6, v.door) * turn(-pi / 2), rgb(52, 58, 56), M.Metal), "VISITING", rgb(200, 198, 184), Enum.Font.SpecialElite)
	mark("VisitDrop", C * at(J.WING.road - 9, 0, v.door) * turn(pi / 2))
	return m
end

-- The laundry dock, in the block's north wall by the laundry: a shutter that stays down (the truck
-- backs up to it outside, spot TruckDock), and a canvas cart by it on the inside (part CartBin,
-- where Server.Breakout's "Climb in" prompt goes).
J.DOCK = { x = -45, wide = 8 }
function J.laundry(f)
	local d = J.DOCK
	local m, _, mark = fresh(f, "LaundryDock", "Dock")
	for _, side in { 1, -1 } do -- the shutter, both faces of the wall
		local z = FAR + side * 0.56
		deco(m, V(d.wide, 9, 0.1), C * at(d.x, 4.5, z), rgb(96, 100, 98), M.CorrodedMetal)
		for k = 0, 13 do
			deco(m, V(d.wide, 0.08, 0.14), C * at(d.x, 0.4 + k * 0.62, z + side * 0.05), rgb(70, 74, 72), M.Metal)
		end
		for _, sx in { -1, 1 } do
			deco(m, V(0.3, 9.4, 0.3), C * at(d.x + sx * (d.wide / 2 + 0.15), 4.7, z), rgb(150, 140, 60), M.Metal) -- yellow guides
		end
	end
	words(deco(m, V(6, 1, 0.08), C * at(d.x, 10.2, FAR + 0.58) * turn(pi), rgb(52, 58, 56), M.Metal), "LAUNDRY DOCK", rgb(200, 198, 184), Enum.Font.SpecialElite)
	-- outside: the concrete apron and the dirt track the truck comes up
	solid(m, V(14, 0.3, 12), C * at(d.x, -0.1, FAR - 7), rgb(126, 122, 112), M.Concrete)
	for _, sx in { -1, 1 } do
		deco(m, V(1.2, 1.6, 0.5), C * at(d.x + sx * 5, 0.8, FAR - 0.9), rgb(30, 30, 30), M.Rubber) -- bumpers
	end
	mark("TruckDock", C * at(d.x, 0, FAR - 9))
	-- the cart: a canvas bin on a steel frame, full of sheets
	local cf = C * at(d.x + 1, 0, FAR + 4) * turn(0.15)
	local cart = model(m, "LaundryCart")
	for _, x in { -1.4, 1.4 } do
		for _, z in { -2.4, 2.4 } do
			cyl(cart, 0.3, 0.5, cf * at(x, 0.3, z) * CFrame.Angles(0, 0, pi / 2), rgb(30, 30, 32), M.Rubber)
			deco(cart, V(0.12, 3, 0.12), cf * at(x, 1.9, z), STEEL, M.Metal)
		end
	end
	local bin = solid(cart, V(3, 2.6, 5), cf * at(0, 2, 0), rgb(92, 104, 116), M.SmoothPlastic)
	bin.Name = "CartBin"
	for k = 0, 4 do
		deco(cart, V(rng:NextNumber(1.6, 2.6), 0.5, rng:NextNumber(1.2, 2)), cf * at(rng:NextNumber(-0.5, 0.5), 3.35, -1.8 + k * 0.9) * CFrame.Angles(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, 6), 0), k % 2 == 0 and rgb(196, 190, 176) or rgb(176, 112, 62), M.SmoothPlastic)
	end
	words(deco(cart, V(2, 0.6, 0.05), cf * at(0, 2.4, -2.53), rgb(92, 104, 116), M.SmoothPlastic), "COUNTY LINEN", rgb(210, 206, 190), Enum.Font.SpecialElite)
	return m
end

-- The infirmary, a low block against the yard's west wall (Server.Infirmary): a doorway cut in the
-- wall from the yard, the sick-call counter behind plexiglass (part SickCall, Nurse Paz at spot
-- Nurse), three beds behind curtains (spots SickBed, at the edge where you sit), a med cabinet.
J.INFIRMARY = { x0 = -82, x1 = -50, z0 = -28, z1 = -8, high = 10, door = -18 }
function J.infirmary(f)
	local v = J.INFIRMARY
	local m, _, mark = fresh(f, "Infirmary", "Infirmary")
	-- the doorway through the yard's west wall (the long one, z -30 to 70); its leftovers are shorter
	for _, p in f:GetChildren() do
		if p:IsA("BasePart") and math.abs(p.Position.X - (J.ORIGIN.X + v.x1)) < 1.2 and p.Size.Z > 90 and p.Size.X < 1.5 then
			local z0, z1 = p.Position.Z - J.ORIGIN.Z - p.Size.Z / 2, p.Position.Z - J.ORIGIN.Z + p.Size.Z / 2
			local y0, y1 = p.Position.Y - p.Size.Y / 2, p.Position.Y + p.Size.Y / 2
			for _, piece in { { z0, v.door - 2, y0, y1 }, { v.door + 2, z1, y0, y1 }, { v.door - 2, v.door + 2, 7.6, y1 } } do
				local c = p:Clone()
				c.Size = V(p.Size.X, piece[4] - piece[3], piece[2] - piece[1])
				c.CFrame = CFrame.new(p.Position.X, J.ORIGIN.Y + (piece[3] + piece[4]) / 2, J.ORIGIN.Z + (piece[1] + piece[2]) / 2)
				c.Parent = f
			end
			p:Destroy()
		end
	end
	local floor = solid(m, V(v.x1 - v.x0, 0.4, v.z1 - v.z0), C * at((v.x0 + v.x1) / 2, -0.14, (v.z0 + v.z1) / 2), rgb(150, 150, 140), M.Concrete)
	floor.MaterialVariant = "CityConcrete"
	solid(m, V(v.x1 - v.x0 + 1, 1, v.z1 - v.z0 + 2), C * at((v.x0 + v.x1) / 2 - 0.5, v.high + 0.5, (v.z0 + v.z1) / 2), rgb(104, 104, 100), M.Concrete)
	local function side(ax, az, bx, bz, into)
		grime(wall(m, ax, az, bx, bz, 0, v.high, BLOCK, nil, 1), 0.15)
		deco(m, V(math.max(math.abs(bx - ax), 0.06), 4.6, math.max(math.abs(bz - az), 0.06)), C * at((ax + bx) / 2 + into.X * 0.52, 2.3, (az + bz) / 2 + into.Z * 0.52), rgb(176, 186, 180), M.Plaster).CastShadow = false
	end
	side(v.x0, v.z0, v.x1, v.z0, V(0, 0, 1))
	side(v.x0, v.z1, v.x1, v.z1, V(0, 0, -1))
	side(v.x0, v.z0, v.x0, v.z1, V(1, 0, 0))
	-- the counter: you stand on the yard side of it, she sits behind the plexi
	local cx = v.x1 - 9
	local counter = solid(m, V(1.4, 3.4, 7), C * at(cx, 1.7, v.door - 5.5), rgb(96, 100, 96), M.Metal)
	counter.Name = "SickCall"
	solid(m, V(2.2, 0.2, 7), C * at(cx, 3.5, v.door - 5.5), STEEL, M.Metal)
	solid(m, V(0.2, 3.6, 7), C * at(cx, 5.4, v.door - 5.5), rgb(160, 172, 168), M.Glass).Transparency = 0.6
	-- the wall between the halves: the counter in it, and a doorway at the far end the nurse uses
	for _, piece in { { v.z0, v.door - 9, 0 }, { v.door - 2, v.door + 4, 0 }, { v.door + 7, v.z1, 0 }, { v.door - 9, v.door - 2, 7.2 }, { v.door + 4, v.door + 7, 7.6 } } do
		grime(wall(m, cx, piece[1], cx, piece[2], piece[3], v.high, BLOCK, nil, 0.6), 0.1)
	end
	deco(m, V(0.8, 0.5, 0.3), C * at(cx + 0.4, 3.85, v.door - 4) * turn(0.3), rgb(200, 200, 196), M.SmoothPlastic) -- the sign-in sheet
	words(deco(m, V(6, 1, 0.08), C * at(cx + 0.36, 8, v.door - 5.5) * turn(-pi / 2), rgb(40, 66, 92), M.Metal), "SICK CALL", rgb(226, 230, 232), Enum.Font.GothamBold)
	mark("Nurse", C * at(cx - 2.6, 0, v.door - 5.5) * turn(-pi / 2))
	local stool = cyl(m, 2, 0.3, C * at(cx - 4, 1, v.door - 3.5), BAR, M.Metal)
	stool.CanCollide = false
	cyl(m, 0.24, 1.4, C * at(cx - 4, 2, v.door - 3.5), rgb(60, 62, 64), M.SmoothPlastic).CanCollide = false
	-- the waiting bench on the yard side
	solid(m, V(1.6, 0.4, 6), C * at(v.x1 - 1.4, 1.7, v.z1 - 4.5), rgb(92, 96, 92), M.Metal)
	-- the beds, behind her, along the back wall: steel frame, thin mattress, a curtain rail
	for k = 0, 2 do
		local z = v.z0 + 3.5 + k * 6.5
		local b = C * at(v.x0 + 4, 0, z)
		solid(m, V(7, 0.3, 3.2), b * at(0, 2, 0), STEEL, M.Metal)
		solid(m, V(6.8, 0.5, 3), b * at(0, 2.4, 0), rgb(110, 124, 132), M.SmoothPlastic)
		deco(m, V(1.4, 0.35, 2.2), b * at(-2.6, 2.8, 0), rgb(214, 214, 206), M.SmoothPlastic) -- pillow
		for _, x in { -3.3, 3.3 } do
			for _, zz in { -1.4, 1.4 } do
				deco(m, V(0.15, 2, 0.15), b * at(x, 1, zz), STEEL, M.Metal)
			end
		end
		deco(m, V(0.15, 1.4, 3), b * at(-3.4, 3.1, 0), STEEL, M.Metal) -- head rail
		deco(m, V(0.1, 0.1, 6), b * at(3.9, v.high - 1.5, 0), STEEL, M.Metal)
		if k < 2 then
			local curtain = deco(m, V(8, 6.5, 0.08), b * at(0.5, v.high - 4.8, 3.25), rgb(150, 170, 166), M.SmoothPlastic)
			curtain.Transparency = 0.1
		end
		mark("SickBed", b * at(3, 0, 0) * turn(-pi / 2))
	end
	-- the med cabinet, locked, and a cart with a blood pressure cuff
	solid(m, V(4, 7, 1.4), C * at(cx - 6, 3.5, v.z1 - 0.9), rgb(190, 192, 186), M.Metal)
	deco(m, V(0.4, 0.4, 0.1), C * at(cx - 4.6, 3.6, v.z1 - 1.65), rgb(60, 60, 60), M.Metal)
	solid(m, V(2, 2.6, 1.4), C * at(cx - 3, 1.3, v.z0 + 1.2), rgb(70, 92, 110), M.Metal)
	deco(m, V(0.6, 0.4, 0.5), C * at(cx - 3, 2.8, v.z0 + 1.2), rgb(40, 40, 44), M.SmoothPlastic)
	for _, z in { v.z0 + 5, v.z1 - 5 } do
		tube(m, (v.x0 + cx) / 2, v.high - 0.2, z, 5, 18, 1)
	end
	tube(m, (cx + v.x1) / 2, v.high - 0.2, v.door, 4, 14, 0.8)
	-- out in the yard: the sign over the doorway
	words(deco(m, V(7, 1.2, 0.1), C * at(v.x1 + 0.66, 8.8, v.door) * turn(-pi / 2), rgb(52, 58, 56), M.Metal), "INFIRMARY", rgb(200, 198, 184), Enum.Font.SpecialElite)
	return m
end

-- The yard's south half (stage model YardSouth): the old end wall comes down except the stretch behind
-- the basketball court, and the walls go on to z 140, with a tower at every corner. In it: the weight pit
-- under a tin roof, a second court, five steel tables where the groups hang out, concrete to work out
-- on. Marks: Tower (one per tower, looking in), Hang (attribute Group), and for Server.Muscle
-- WorkSpot (attribute Kind = Bench, Bar, Curl, Floor; the spot is where your feet go, looking the way
-- you face; a Bench has its own model with the bar, Barbell).
J.SOUTH = { z0 = 70, z1 = 140 }
function J.yardSouth(f)
	local s = J.SOUTH
	local X, H = 50, 17
	for _, p in f:GetChildren() do -- the end wall, its razor wire, and scrub where the yard is now
		if p:IsA("BasePart") then
			local a = p.Position - J.ORIGIN
			if math.abs(a.Z - s.z0) < 1.4 and math.abs(a.X) < 48 and (p.Size.X > 90 or a.Y > H - 0.5) then
				p:Destroy()
			end
		elseif p:IsA("Model") and p.Name == "Bush" then
			local a = p:GetPivot().Position - J.ORIGIN
			if math.abs(a.X) < 62 and a.Z < s.z1 + 12 then
				p:Destroy()
			end
		end
	end
	local m, spots, mark = fresh(f, "YardSouth", "South")
	for _, p in spots:GetChildren() do -- (the towers' own spots, below)
		if p.Name == "Tower" then
			p:Destroy()
		end
	end
	solid(m, V(100, 0.4, s.z1 - s.z0), C * at(0, -0.2, (s.z0 + s.z1) / 2 + 0.5), rgb(132, 128, 118), M.Concrete)
	for _, side in { -1, 1 } do
		grime(wall(m, side * X, s.z0, side * X, s.z1, 0, H, BLOCK, nil, 1.2), 0.2)
		coil(m, (C * at(side * X, 0, s.z0)).Position, (C * at(side * X, 0, s.z1)).Position, H + 0.9)
	end
	grime(wall(m, -X, s.z1, X, s.z1, 0, H, BLOCK, nil, 1.2), 0.2)
	coil(m, (C * at(-X, 0, s.z1)).Position, (C * at(X, 0, s.z1)).Position, H + 0.9)
	grime(wall(m, 12, s.z0, 46, s.z0, 0, 14, BLOCK, nil, 1.2), 0.2) -- behind the court
	tower(m, -57, 147)
	tower(m, 57, 147)
	for _, p in { { -57, 77 }, { 57, 77 }, { -57, 147 }, { 57, 147 } } do
		local c = CFrame.lookAt((C * at(p[1], 0, p[2])).Position, (C * at(0, 0, p[2] > 100 and 95 or 25)).Position)
		mark("Tower", c * at(0, 24.3, -2.2))
	end

	-- the weight pit
	local px, pz = -30, 108
	local pit = solid(m, V(36, 0.1, 44), C * at(px, 0.03, pz), rgb(70, 68, 64), M.Rubber)
	pit.MaterialVariant = ""
	for _, x in { -17, 17 } do
		for _, z in { -21, 0, 21 } do
			solid(m, V(0.7, 12, 0.7), C * at(px + x, 6, pz + z), BAR, M.Metal)
		end
	end
	for k = -5, 5 do
		grime(solid(m, V(38, 0.25, 4.4), C * at(px, 12.2 + (k % 2) * 0.12, pz + k * 4.2), rgb(104, 98, 88), M.CorrodedMetal), 0.3)
	end
	for _, z in { -14, 0, 14 } do
		tube(m, px, 11.9, pz + z, 8, 26, 0.7)
	end
	words(deco(m, V(16, 2, 0.12), C * at(px, 10.9, pz - 21.5), rgb(52, 58, 56), M.Metal), "IRON PILE", rgb(200, 198, 184), Enum.Font.SpecialElite)
	local function plate(parent, cf, size) -- (turned on its side: cf's X is the bar)
		return cyl(parent, 0.28, size, cf * CFrame.Angles(0, 0, pi / 2), rgb(42, 42, 44), M.Metal)
	end
	for i = 0, 5 do -- two rows of benches, heads to the middle
		local row = i % 2
		local b = C * at(px + (row == 0 and -7 or 7), 0, pz - 14 + (i // 2) * 9) * turn(row == 0 and -pi / 2 or pi / 2)
		local bench = model(m, "Bench")
		local pad = solid(bench, V(1.5, 0.4, 5.4), b * at(0, 1.55, 0.6), rgb(64, 54, 48), M.SmoothPlastic)
		pad.Name = "Pad"
		for _, z in { -1.6, 2.8 } do
			solid(bench, V(1.3, 1.35, 0.3), b * at(0, 0.68, z), BAR, M.Metal)
		end
		for _, x in { -1.75, 1.75 } do
			solid(bench, V(0.25, 4.3, 0.3), b * at(x, 2.15, -2.4), BAR, M.Metal)
			deco(bench, V(0.3, 0.3, 0.7), b * at(x, 4.1, -2.65), BAR, M.Metal)
		end
		local barbell = model(bench, "Barbell")
		local rod = cyl(barbell, 7.6, 0.17, b * at(0, 4.35, -2.65) * CFrame.Angles(0, 0, pi / 2), STEEL, M.Metal)
		rod.CanCollide = false
		for _, x in { -3.3, -2.95, 2.95, 3.3 } do
			plate(barbell, b * at(x, 4.35, -2.65), 2).CanCollide = false
		end
		barbell.PrimaryPart = rod
		barbell.WorldPivot = b * at(0, 4.35, -2.65) -- the middle of the bar, +X along it
		local w = mark("WorkSpot", b * at(2.6, 0, 1.4) * turn(pi / 2))
		w:SetAttribute("Kind", "Bench")
		w:SetAttribute("N", i + 1)
		bench:SetAttribute("N", i + 1)
		bench.WorldPivot = b * at(0, 1.75, 0) -- top of the pad, the head end is -Z
	end
	for i = 0, 2 do -- pull-up bars along the south edge
		local c = C * at(px - 11 + i * 11, 0, pz + 17)
		for _, x in { -1.9, 1.9 } do
			solid(m, V(0.32, 7.4, 0.32), c * at(x, 3.7, 0), BAR, M.Metal)
		end
		local rod = cyl(m, 4, 0.2, c * at(0, 7.3, 0) * CFrame.Angles(0, 0, pi / 2), STEEL, M.Metal)
		rod.Name = "HighBar"
		local w = mark("WorkSpot", c)
		w:SetAttribute("Kind", "Bar")
		w:SetAttribute("High", 7.3)
	end
	local rack = C * at(px - 16.4, 0, pz - 2) -- dumbbells on the west side
	for shelf = 0, 1 do
		solid(m, V(1.5, 0.2, 12), rack * at(0, 1.2 + shelf * 1.2, 0), STEEL, M.Metal)
		for n = 0, 8 do
			local d = rack * at(0, 1.55 + shelf * 1.2, -5.2 + n * 1.3)
			cyl(m, 1.1, 0.16, d * CFrame.Angles(0, 0, pi / 2), STEEL, M.Metal).CanCollide = false
			plate(m, d * at(-0.45, 0, 0), 0.6)
			plate(m, d * at(0.45, 0, 0), 0.6)
		end
	end
	for _, z in { -5.8, 5.8 } do
		solid(m, V(1.3, 2.6, 0.2), rack * at(0, 1.3, z), BAR, M.Metal)
	end
	for i = 0, 2 do
		local w = mark("WorkSpot", rack * at(3, 0, -4 + i * 4) * turn(-pi / 2))
		w:SetAttribute("Kind", "Curl")
	end
	for i = 0, 7 do -- open floor: push-ups and burpees
		local w = mark("WorkSpot", C * at(-6 + (i % 4) * 4.5, 0, 92 + (i // 4) * 8) * turn(pi))
		w:SetAttribute("Kind", "Floor")
	end

	-- the second court
	local h = C * at(28, 0, 136)
	local hoop = model(m, "Hoop")
	cyl(hoop, 12, 0.7, h * at(0, 6, 0), STEEL, M.Metal)
	deco(hoop, V(0.4, 0.4, 3.6), h * at(0, 11, -1.6), STEEL, M.Metal)
	solid(hoop, V(6, 4, 0.25), h * at(0, 12, -3.4), rgb(190, 188, 178), M.SmoothPlastic)
	deco(hoop, V(2.2, 1.6, 0.1), h * at(0, 11.6, -3.56), rgb(150, 70, 52), M.SmoothPlastic)
	for a = 0, 7 do
		deco(hoop, V(0.75, 0.12, 0.12), h * at(0, 10.4, -4.6) * turn(a * pi / 4) * at(0, 0, -0.85), rgb(170, 92, 52), M.Metal)
	end
	mark("Rim2", h * at(0, 10.4, -4.6))
	local function paint(x, z, w, d)
		deco(m, V(w, 0.03, d), C * at(x, 0.02, z), rgb(176, 172, 158), M.Concrete).Transparency = 0.35
	end
	paint(28, 104, 34, 0.35) paint(11, 120, 0.35, 32) paint(45, 120, 0.35, 32) paint(23, 126, 0.35, 18) paint(33, 126, 0.35, 18) paint(28, 117, 10, 0.35)

	-- where each group stands: a steel table and the ground around it
	for _, g in { { "Flats", -12, 78 }, { "Ceniza", -36, 76 }, { "Harbor", 38, 84 }, { "Kingsdale", 4, 112 }, { "Jade", 16, 82 } } do
		local c = C * at(g[2], 0, g[3]) * turn(g[2] % 3 * 0.4)
		steelTable(m, c)
		for k = 0, 4 do
			local a = -0.5 + k * 1.25
			local w = mark("Hang", CFrame.lookAt((c * at(math.cos(a) * 5.4, 0, math.sin(a) * 4)).Position, c.Position))
			w:SetAttribute("Group", g[1])
		end
	end
	for _ = 1, 16 do
		local k = rng:NextNumber(5, 12)
		local stain = deco(m, V(k, 0.02, k), C * at(rng:NextNumber(-42, 42), 0.03, rng:NextNumber(74, 134)) * turn(rng:NextNumber(0, 6)), rgb(90, 88, 80), M.Concrete)
		stain.Transparency = 1
		T.picture(stain, "GroundGrime", Enum.NormalId.Top, nil, nil, 0.35)
	end
	T.weeds(m, C * at(-49, 0, 106) * turn(-pi / 2), 64)
	T.weeds(m, C * at(49, 0, 106) * turn(pi / 2), 64)
	T.scrawl(m, C * at(-49.3, 5, 92) * turn(-pi / 2), 18, 4)
	return m
end

-- The way to the hole: a gate in the block's back wall, past the last cell, and a hallway to the
-- discipline row (model HoleWay: HoleGate slides, WorldPivot = shut; spot HoleGate = in front of it).
J.HOLEWAY = { x0 = 45.6, x1 = 49.4 }
function J.holeWay(f)
	local h, w = J.HOLE, J.HOLEWAY
	local hole = f:FindFirstChild("Hole")
	for _, p in hole:GetChildren() do -- through the row's end wall
		local a = p:IsA("BasePart") and p.Position - J.ORIGIN
		if a and (p.Name == "HoleEntry" or math.abs(a.X - h.x1) < 1.2 and p.Size.Z > 10 and p.Size.X < 1.5) then
			p:Destroy()
		end
	end
	for _, p in f:GetChildren() do -- and through the back wall of the block
		local a = p:IsA("BasePart") and p.Position - J.ORIGIN
		local x0, x1 = a and a.X - p.Size.X / 2, a and a.X + p.Size.X / 2
		if a and math.abs(a.Z - FAR) < 1.2 and p.Size.Z < 1.5 and p.Size.X > 40 and x0 < w.x0 and x1 > w.x1 then
			local y0, y1 = a.Y - p.Size.Y / 2, a.Y + p.Size.Y / 2
			for _, piece in { { x0, w.x0, y0, y1 }, { w.x1, x1, y0, y1 }, { w.x0, w.x1, 8, y1 } } do
				if piece[4] > piece[3] and piece[2] > piece[1] then
					local c = p:Clone()
					c.Size = V(piece[2] - piece[1], piece[4] - piece[3], p.Size.Z)
					c.Position = J.ORIGIN + V((piece[1] + piece[2]) / 2, (piece[3] + piece[4]) / 2, a.Z)
					c.Parent = f
				end
			end
			p:Destroy()
		end
	end
	local m, _, mark = fresh(f, "HoleWay", "HoleWay")
	local high = 9
	local function side(x0, z0, x1, z1, y0)
		grime(wall(m, x0, z0, x1, z1, y0 or 0, high, BLOCK, nil, 0.8), 0.2)
	end
	side(h.x1, h.z0, h.x1, h.front + 0.3) -- the row's end wall again, with a doorway
	side(h.x1, h.front + 0.3, h.x1, h.z1 - 0.3, 8)
	side(h.x1, h.front, 50, h.front)
	side(h.x1, h.z1, 45, h.z1)
	side(45, h.z1, 45, FAR - 0.6)
	side(50, h.front, 50, FAR - 0.6)
	for _, y in { -0.14, high + 0.4 } do
		solid(m, V(50 - h.x1, 0.4, h.z1 - h.front), C * at((h.x1 + 50) / 2, y, (h.front + h.z1) / 2), rgb(112, 110, 102), M.Concrete)
		solid(m, V(5, 0.4, FAR - h.z1 + 0.6), C * at(47.5, y, (h.z1 + FAR) / 2 + 0.2), rgb(112, 110, 102), M.Concrete)
	end
	for x = 24, 46, 11 do
		tube(m, x, high - 0.1, (h.front + h.z1) / 2, 4, 15, 0.5)
	end
	local gate = model(m, "HoleGate")
	local block = solid(gate, V(w.x1 - w.x0, 8, 0.6), C * at(47.5, 4, FAR), BAR, M.Metal)
	block.Name, block.Transparency, block.CanQuery, block.CastShadow = "Block", 1, false, false
	local pass = Instance.new("PathfindingModifier") -- they plan their way through it: it opens for them
	pass.PassThrough = true
	pass.Parent = block
	for x = w.x0 + 0.2, w.x1, 0.58 do
		deco(gate, V(0.16, 8, 0.16), C * at(x, 4, FAR), BAR, M.Metal)
	end
	for _, y in { 0.2, 4, 7.8 } do
		deco(gate, V(w.x1 - w.x0, 0.26, 0.22), C * at(47.5, y, FAR), BAR, M.Metal)
	end
	gate.WorldPivot = C * at(47.5, 0, FAR)
	words(deco(m, V(4, 0.8, 0.1), C * at(47.5, 8.7, FAR + 0.6) * turn(pi), rgb(52, 58, 56), M.Metal), "DISCIPLINE", rgb(200, 198, 184), Enum.Font.SpecialElite)
	mark("HoleGate", C * at(47.5, 0, FAR + 5))
	for _, door in hole:GetChildren() do
		if door.Name == "HoleDoor" and not door:FindFirstChildOfClass("PathfindingModifier") then
			pass:Clone().Parent = door
		end
	end
	return m
end

-- Painted lines on the floor, one colour for each place, from the middle of the block to its door,
-- and a board over the yard door that says which is which (the way real jails and hospitals do it).
J.LINES = {
	{ "CHOW HALL", rgb(176, 122, 20), { -1.5, -62 }, { -1.5, -47.2 }, { -20, -47.2 }, { -20, -45.2 }, { -45, -45.2 }, { -45, -40 }, { -49.2, -40 } },
	{ "INFIRMARY", rgb(30, 78, 128), { -0.9, -62 }, { -0.9, -18 }, { -49.2, -18 } },
	{ "SHOWERS", rgb(24, 106, 74), { 0.9, -62 }, { 0.9, 19 }, { 49.2, 19 } },
	{ "PHONES & BOOKING", rgb(236, 232, 218), { 1.5, -62 }, { 1.5, -47.2 }, { 46, -47.2 }, { 46, -48.5 }, { 49.2, -48.5 } },
	{ "DISCIPLINE", rgb(138, 32, 24), { 2.1, -62 }, { 2.1, -56.6 }, { 43.4, -56.6 }, { 43.4, -67.6 }, { 47.5, -67.6 }, { 47.5, -79.4 } },
}
function J.lines(f)
	local old = f:FindFirstChild("Lines")
	if old then
		old:Destroy()
	end
	local m = model(f, "Lines")
	local worn = Random.new(160)
	local function paint(size, cf, color)
		local p = deco(m, size, cf, color, M.SmoothPlastic)
		p.CastShadow = false
		return p
	end
	for n, line in J.LINES do
		local text, color = line[1], line[2]
		for i = 3, #line - 1 do
			local a, b = V(line[i][1], 0, line[i][2]), V(line[i + 1][1], 0, line[i + 1][2])
			local long, way = (b - a).Magnitude, (b - a).Unit
			local d = 0
			while d < long - 0.01 do -- in pieces, some more walked on than others
				local piece = math.min(worn:NextNumber(2.5, 6), long - d)
				local mid = a + way * (d + piece / 2)
				-- (each colour at its own height, so two that cross never flicker)
				local y = (mid.Z < J.HALL.z1 and 0.09 or 0.03) + n * 0.004 -- (the floor inside is a little higher)
				local p = paint(V(0.34, 0.04, piece + (d + piece >= long - 0.01 and 0.17 or 0)), C * CFrame.lookAt(V(mid.X, y, mid.Z), V(mid.X, y, mid.Z) + way), color)
				p.Transparency = worn:NextNumber(0.05, 0.35)
				d += piece
			end
			if long > 25 and math.abs(way.X) > 0.5 then -- its name beside it, read while walking that way
				for _, k in long > 40 and { 0.42, 0.82 } or { 0.6 } do
					local at0 = a + way * long * k
					local tag = paint(V(1.1, 0.02, #text * 0.62), C * CFrame.new(at0.X, at0.Z < J.HALL.z1 and 0.1 or 0.04, at0.Z - 0.95) * turn(pi / 2), color) -- (a top face writes along Z)
					tag.Transparency = 1
					words(tag, text, color, Enum.Font.SpecialElite, Enum.NormalId.Top)
				end
			end
		end
	end
	local board = C * at(0, 16.2, NEAR - 0.62)
	paint(V(13, 6, 0.12), board, rgb(52, 58, 56))
	for n, line in J.LINES do
		local y = 2.3 - (n - 1) * 1.15
		paint(V(2, 0.5, 0.06), board * at(4.9, y, -0.08), line[2])
		words(paint(V(8.6, 0.9, 0.04), board * at(-1, y, -0.07), rgb(52, 58, 56)), line[1], rgb(200, 198, 184), Enum.Font.SpecialElite)
	end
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
		J.chow(f)
		J.dayroom(f)
		J.jobs(f)
		J.games(f)
		J.tables(f)
		J.stash(f)
		J.tiers(f)
		J.hole(f)
		J.holeWay(f)
		J.yardSouth(f)
		J.visits(f)
		J.laundry(f)
		J.infirmary(f)
		J.showers(f)
		J.hall(f)
		J.lines(f)
	end)
end

return J
