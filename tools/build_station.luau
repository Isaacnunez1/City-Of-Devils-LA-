--[[
	StationBuilder: the police substation, an old office trailer on blocks in the
	corner of the warehouse lot on Calle Ceniza and Rust St.
	Runs only in Studio: require(ServerStorage.StationBuilder).build()
	Server.Badge finds its spots by name in City.Station.Spots.
]]

local T = require(script.Parent.CityBuilder).tools
local solid, deco, cyl, words, at, turn, prop = T.solid, T.deco, T.cyl, T.words, T.at, T.turn, T.prop
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local rng = Random.new(5)

local W, D, H, UP = 26, 11.4, 8.4, 1.1 -- wide, deep, high, and how far off the ground the floor is
local C = CFrame.new(-158, 0.62, -174)
local SIDING, STRIPE, IN, DARK, STEEL = rgb(176, 172, 158), rgb(48, 62, 84), rgb(150, 144, 124), rgb(40, 42, 44), rgb(110, 114, 116)

local S = {}

local function spot(f, name, cf)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency, p.Anchored = name, V(1, 1, 1), 1, true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CFrame, p.Parent = cf, f
end

-- One piece of wall: siding outside, cheap paneling inside. out = which way is outside.
local function panel(f, cf, w, h)
	solid(f, V(w, h, 0.3), cf * at(0, h / 2, 0), SIDING, M.Metal).CastShadow = true
	for x = 0.65, w - 0.2, 1.3 do
		deco(f, V(0.1, h, 0.07), cf * at(x - w / 2, h / 2, -0.17), rgb(150, 146, 134), M.Metal)
	end
	deco(f, V(w, h, 0.06), cf * at(0, h / 2, 0.19), IN, M.WoodPlanks)
end

local function window(f, cf, w, h)
	deco(f, V(w + 0.5, h + 0.5, 0.4), cf, DARK, M.Metal)
	local glass = deco(f, V(w, h, 0.5), cf, rgb(44, 52, 56), M.Glass)
	glass.Transparency = 0.25
	for k = 0, 5 do
		deco(f, V(0.12, h, 0.12), cf * at(-w / 2 + w * (k + 0.5) / 6, 0, -0.36), rgb(84, 76, 68), M.CorrodedMetal)
	end
end

function S.build()
	return T.stage("Station", function(f)
		local spots = Instance.new("Folder")
		spots.Name, spots.Parent = "Spots", f
		local base = C * at(0, UP, 0)

		-- blocks, floor, roof
		for _, x in { -11.5, -4, 4, 11.5 } do
			for _, z in { -4.4, 4.4 } do
				solid(f, V(1.3, UP - 0.3, 1.3), C * at(x, (UP - 0.3) / 2, z), rgb(120, 118, 112), M.Concrete)
			end
		end
		deco(f, V(W - 0.4, 0.8, 0.1), C * at(0, 0.45, -D / 2 + 0.5), rgb(20, 20, 20), M.Metal)
		solid(f, V(W, 0.3, D), base * at(0, -0.15, 0), rgb(84, 78, 70), M.Concrete)
		local roof = solid(f, V(W + 0.9, 0.5, D + 0.9), base * at(0, H + 0.25, 0), rgb(120, 120, 116), M.Metal)
		roof.Name = "Roof"
		deco(f, V(W - 0.5, 0.05, D - 0.5), base * at(0, H - 0.03, 0), rgb(148, 144, 130), M.Plaster)

		-- walls: the front (-Z) has a door near the west end
		local DOOR = -8.6
		panel(f, base * at(0, 0, D / 2 - 0.15) * turn(pi), W, H)
		panel(f, base * at(-W / 2 + 0.15, 0, 0) * turn(pi / 2), D - 0.6, H)
		panel(f, base * at(W / 2 - 0.15, 0, 0) * turn(-pi / 2), D - 0.6, H)
		local left, right = DOOR - 1.9 + W / 2, W / 2 - DOOR - 1.9
		panel(f, base * at(-W / 2 + left / 2, 0, -D / 2 + 0.15), left, H)
		panel(f, base * at(W / 2 - right / 2, 0, -D / 2 + 0.15), right, H)
		panel(f, base * at(DOOR, 7, -D / 2 + 0.15), 3.8, H - 7)
		for _, x in { DOOR - 1.95, DOOR + 1.95 } do
			deco(f, V(0.2, 7.1, 0.5), base * at(x, 3.5, -D / 2 + 0.1), DARK, M.Metal)
		end
		local door = solid(f, V(3.6, 6.9, 0.18), base * at(DOOR - 1.9, 3.5, -D / 2 - 1.75) * turn(pi / 2 + 0.12), rgb(86, 92, 98), M.Metal) -- propped open
		words(deco(f, V(1.6, 1, 0.04), door.CFrame * at(0, 1.2, 0.12), rgb(168, 160, 140), M.Plastic), "NO FIREARMS INSIDE", rgb(96, 30, 26), Enum.Font.SpecialElite, Enum.NormalId.Back)
		for _, side in { { at(0, 0, -D / 2 - 0.02), W }, { turn(pi) * at(0, 0, -D / 2 - 0.02), W }, { turn(pi / 2) * at(0, 0, -W / 2 - 0.02), D }, { turn(-pi / 2) * at(0, 0, -W / 2 - 0.02), D } } do
			local band = deco(f, V(side[2], 1, 0.06), base * side[1] * at(0, 2.5, 0), STRIPE, M.Metal)
			if side[1] == at(0, 0, -D / 2 - 0.02) then
				band.Size, band.CFrame = V(right, 1, 0.06), base * at(W / 2 - right / 2, 2.5, -D / 2 - 0.02)
			end
			local dirt = deco(f, V(side[2], H, 0.04), base * side[1] * at(0, H / 2, -0.05), IN, M.Plaster)
			if side[2] == W and band.Size.X < W then
				dirt.Size, dirt.CFrame = V(right, H, 0.04), base * at(W / 2 - right / 2, H / 2, -D / 2 - 0.07)
			end
			dirt.Transparency = 1
			T.picture(dirt, "WallGrime", Enum.NormalId.Front, 30, H, 0.05)
		end
		window(f, base * at(0.5, 4.9, -D / 2 + 0.1), 4.4, 2.6)
		window(f, base * at(8.4, 4.9, -D / 2 + 0.1), 4.4, 2.6)
		prop(f, "WindowAC", base * at(W / 2 + 0.5, 4.6, 1) * turn(-pi / 2))

		-- the sign and a light over the door
		words(deco(f, V(13, 1.5, 0.16), base * at(5, 7.35, -D / 2 - 0.12), STRIPE, M.Metal), "LOS DIABLOS POLICE  FLATS SUBSTATION", rgb(206, 202, 186), Enum.Font.Oswald, nil, true)
		T.wallLamp(f, base * at(DOOR, 7.7, -D / 2 - 0.4))
		T.scrawl(f, base * turn(pi) * at(0, -0.6, -D / 2), 20, 2)
		T.graffiti(f, base * at(6.4, 1.9, -D / 2 - 0.16), 6, "TagRip")

		-- steps and a rail
		for k = 0, 2 do
			solid(f, V(4.4, 0.37, 1.1), C * at(DOOR, 0.18 + k * 0.36, -D / 2 - 2.9 + k * 1.0), rgb(116, 92, 66), M.WoodPlanks)
		end
		for _, z in { -3, -0.4 } do
			solid(f, V(0.16, 3.6, 0.16), C * at(DOOR + 2.3, 1.8 + (z > -1 and 0.5 or 0), -D / 2 + z), STEEL, M.Metal)
		end
		deco(f, V(0.16, 0.16, 2.9), C * at(DOOR + 2.3, 3.9, -D / 2 - 1.7) * CFrame.Angles(-0.19, 0, 0), STEEL, M.Metal)

		-- inside: the front desk, with the sergeant behind it
		local desk = base * at(1.4, 0, 0)
		solid(f, V(0.9, 3.1, 7.4), desk * at(0, 1.55, -1.6), rgb(106, 84, 62), M.WoodPlanks)
		solid(f, V(1.6, 0.18, 7.8), desk * at(0, 3.2, -1.5), rgb(66, 60, 54), M.Wood)
		deco(f, V(0.9, 0.06, 1.2), desk * at(-0.1, 3.32, 0.8) * turn(0.2), rgb(206, 202, 188), M.SmoothPlastic)
		deco(f, V(0.8, 0.5, 1.1), desk * at(0.2, 3.54, -4.2) * turn(-0.2), rgb(30, 30, 32), M.SmoothPlastic) -- the radio
		cyl(f, 1.5, 0.05, desk * at(0.2, 4.5, -4.6), rgb(20, 20, 20), M.Metal).CanCollide = false
		cyl(f, 0.45, 0.34, desk * at(0.3, 3.5, 1.6), rgb(176, 172, 160), M.SmoothPlastic).CanCollide = false
		spot(spots, "Desk", desk * at(3, 0, -1.6) * turn(pi / 2))

		-- lockers, a file cabinet and a bench
		for k = 0, 4 do
			local l = base * at(6 + k * 1.5, 0, D / 2 - 1.2)
			solid(f, V(1.44, 6.4, 1.4), l * at(0, 3.2, 0), rgb(82, 92, 96), M.Metal)
			for n = 0, 2 do
				deco(f, V(0.8, 0.07, 0.05), l * at(0, 5.5 - n * 0.22, -0.72), rgb(26, 28, 30), M.Metal)
			end
			deco(f, V(0.1, 0.5, 0.1), l * at(0.5, 3.3, -0.74), rgb(150, 150, 146), M.Metal)
		end
		for k = 0, 1 do
			solid(f, V(1.5, 4.2, 1.8), base * at(W / 2 - 1.2, 2.1, -3.6 + k * 1.9), rgb(104, 100, 84), M.Metal)
		end
		prop(f, "Boxes", base * at(W / 2 - 1.4, 4.2, -2.8) * turn(0.3), 0.5)
		solid(f, V(5, 0.3, 1.3), base * at(-7.4, 1.6, D / 2 - 1.1), rgb(96, 72, 50), M.Wood)
		for _, x in { -9.4, -5.4 } do
			solid(f, V(0.2, 1.5, 1.1), base * at(x, 0.75, D / 2 - 1.1), DARK, M.Metal)
		end

		-- who they're looking for, kept up to date by Server.Badge
		local board = deco(f, V(6.4, 3.8, 0.14), base * at(-7.4, 5, D / 2 - 0.42), rgb(120, 88, 58), M.Cardboard)
		local paper = deco(f, V(4.6, 3.2, 0.05), board.CFrame * at(0.2, 0, -0.1) * CFrame.Angles(0, 0, 0.02), rgb(196, 190, 170), M.SmoothPlastic)
		paper.Name = "WantedBoard"
		words(paper, "NOBODY TODAY", rgb(34, 32, 30), Enum.Font.SpecialElite)
		words(deco(f, V(0.06, 1.3, 3), base * at(-W / 2 + 0.36, 5.2, 0), rgb(176, 170, 150), M.SmoothPlastic), "WE ARE NOT YOUR STORAGE.  NO GUNS ON YOU WHEN YOU SIGN IN.  Sgt. Voss", rgb(40, 40, 40), Enum.Font.SpecialElite, Enum.NormalId.Right)

		for _, x in { -7, 5 } do
			deco(f, V(5, 0.25, 0.9), base * at(x, H - 0.2, -0.6), rgb(90, 92, 92), M.Metal)
			local glow = deco(f, V(4.6, 0.1, 0.5), base * at(x, H - 0.36, -0.6), rgb(228, 236, 220), M.Neon)
			local light = Instance.new("PointLight")
			light.Range, light.Brightness, light.Color = 15, 0.8, rgb(222, 232, 208)
			light.Parent = glow
		end
		local dry = Instance.new("Part") -- the rain stops here
		dry.Name, dry.Anchored, dry.CanCollide, dry.CanTouch, dry.CastShadow = "DryFloor", true, false, false, false
		dry.Material, dry.MaterialVariant, dry.Color = M.Concrete, "CityConcrete", rgb(104, 98, 88)
		dry.Size, dry.CFrame, dry.Parent = V(W - 0.6, 0.04, D - 0.6), base * at(0, 0.01, 0), f
		for _ = 1, 3 do
			local k = rng:NextNumber(3, 6)
			local stain = deco(f, V(k, 0.02, k), base * at(rng:NextNumber(-9, 9), 0.04, rng:NextNumber(-2.5, 2.5)), rgb(90, 88, 80), M.Concrete)
			stain.Transparency = 1
			T.picture(stain, "GroundGrime", Enum.NormalId.Top, nil, nil, 0.3)
		end
		prop(f, "TrashCan", C * at(DOOR - 3.6, 0, -D / 2 - 1.4))
	end)
end

return S
