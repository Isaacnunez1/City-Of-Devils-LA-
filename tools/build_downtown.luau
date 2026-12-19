--[[
	DowntownBuilder: Downtown Los Diablos (docs/MAP.md, step 8), between Diablo Fwy (D1) and the north
	edge, from Ledger St west to River Fwy (R7). Only runs in Studio, after CityBuilder, KitBuilder and
	WorldBuilder (W.ground, W.roads):
	  require(ServerStorage.DowntownBuilder).all()   then InfillBuilder.curbs(), CityBuilder.streaming()
	The grid is The Flats' grid carried north: streets every 140 studs (x -490 to 350, z -1330 to -1050).
	There is no street at z -910: that's D1 itself, along the south side of the last row. The streets
	running north and south keep The Flats' names (Kingsdale Ave, Rust St, Flats Ave, Diablo Ave,
	Palmera Blvd); a gap in D1's north barrier lets each one onto the freeway.
	6 columns x 3 rows = 18 blocks. Same rules as CityBuilder: every "cf" is on the ground, fronts face -Z.
	Towers are cheap on purpose (docs/MAP.md, parts per block): one shaft, one band per floor that
	wraps all four sides, and lit windows at night from a picture (tag SkyWindows, Client.CityLights).
]]

local CollectionService = game:GetService("CollectionService")
local B = require(script.Parent.CityBuilder)
local Kit = require(script.Parent.KitBuilder)
local T = B.tools
local solid, deco, cyl, words, at, turn, prop, picture, model, stage, tag = T.solid, T.deco, T.cyl, T.words, T.at, T.turn, T.prop, T.picture, T.model, T.stage, T.tag
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local NORTH, SOUTH = turn(0), turn(pi)
local CURB = 0.6
local WHITE, YELLOW, GRAVEL, DARK = rgb(232, 230, 224), rgb(206, 166, 52), rgb(128, 122, 112), rgb(34, 36, 40)
local STONE, BRICK, TERRA = rgb(196, 186, 166), rgb(132, 74, 58), rgb(176, 112, 80)
local WINDOWS, LIGHTS = "rbxassetid://121459613550688", "rbxassetid://78328967013213" -- the far skyline's
local rng = Random.new(8890)

local D = {}
D.AREA = { -546, 396, -1418, -929 } -- x from / to, z from / to: R7's deck starts at 396, D1's at -929
D.X = { -490, -350, -210, -70, 70, 210, 350 } -- streets running north and south
D.Z = { -1330, -1190, -1050, -910 } -- east and west; -910 is D1
D.NAMES = {
	X = { "Ledger St", "Kingsdale Ave", "Rust St", "Flats Ave", "Diablo Ave", "Palmera Blvd", "Riverside Dr" },
	Z = { "Summit St", "Mercantile St", "Civic Blvd", "D1" },
}
local HALF = 18.6 -- from the middle of a street to the curb
D.WALK = 8

local function blockOf(i, j)
	local z1 = j == 3 and D.AREA[4] - 2 or D.Z[j + 1] - HALF -- the last row ends at D1's deck
	return D.X[i] + HALF, D.X[i + 1] - HALF, D.Z[j] + HALF, z1
end
D.blockOf = blockOf

-- The middle of a block, on the curb, turned so its front faces the block's main street:
-- row 1 faces Mercantile St (south), rows 2 and 3 face Civic Blvd.
local function middle(i, j)
	local x0, x1, z0, z1 = blockOf(i, j)
	return at((x0 + x1) / 2, CURB, (z0 + z1) / 2) * (j == 3 and NORTH or SOUTH), x1 - x0, z1 - z0
end

-- Pieces --------------------------------------------------------------------------------------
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
	return m
end

local function wedge(f, size, cf, color, mat)
	local w = Instance.new("WedgePart")
	w.Anchored, w.Size, w.CFrame, w.Color, w.Material = true, size, cf, color, mat or M.Asphalt
	w.TopSurface, w.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	w.Parent = f
	return w
end

local function place(f, name, cf, scale)
	local m = Kit.place(name, f, CFrame.new(), rng:NextInteger(1, #Kit.Looks[name]))
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	return m
end

-- A scenery car that wakes up into a real one near players (Server.Theft, curbTick), like curb cars.
local LOT_CARS = { "Car1", "Car2", "Car3", "Car4", "Car5", "Car7", "Car8", "Beater2", "Pickup2" }
local function lotCar(f, cf, name)
	local m = Instance.new("Model")
	m.Name = "CurbCar"
	prop(m, name or LOT_CARS[rng:NextInteger(1, #LOT_CARS)], cf, nil, true)
	m.Parent = f
	return m
end

-- Lit windows at night on a big face (Client.CityLights turns the tag on after dark).
local function nightWindows(p, faces)
	for _, face in faces do
		local t = Instance.new("Texture")
		t.Texture, t.Face, t.StudsPerTileU, t.StudsPerTileV, t.Transparency, t.Parent = WINDOWS, face, 24, 48, 0.55, p
		local gui = Instance.new("SurfaceGui")
		gui.Name, gui.Face, gui.LightInfluence, gui.Brightness, gui.MaxDistance, gui.Enabled = "Lights", face, 0, 1.2, 0, false
		gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 2
		local lit = Instance.new("ImageLabel")
		lit.Image, lit.BackgroundTransparency, lit.Size = LIGHTS, 1, UDim2.fromScale(1, 1)
		lit.ScaleType, lit.TileSize, lit.Parent = Enum.ScaleType.Tile, UDim2.fromOffset(48, 96), gui
		gui.Parent = p
		CollectionService:AddTag(gui, "SkyWindows")
	end
end
local SIDES = { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }

-- A ground floor you walk into: a box made hollow by the kit (doors, glass, a FILL inside).
local function groundFloor(m, c, w, d, h, color, mat, holes, fill, name)
	local b = solid(m, V(w, h, d), c * at(0, h / 2, 0), color, mat)
	picture(b, "WallGrime", Enum.NormalId.Front, 24, h, 0.3)
	Kit.hollow(b, { name = name or "Lobby", fill = fill or "office", open = true, beams = false, holes = holes })
end

-- A glass tower: a lobby with a glass front, the shaft, a band every floor, a crown and a red light.
local function glassTower(f, c, w, d, h, name, tone)
	local m = model(f, "Tower")
	local lobby = 16
	groundFloor(m, c, w, d, lobby, rgb(70, 74, 80), M.Concrete, {
		{ "Front", 0, 0.1, 3.6, 7.6, "door" }, { "Front", -w / 4, 0.6, w / 2 - 6, 12, "pane" }, { "Front", w / 4, 0.6, w / 2 - 6, 12, "pane" },
	})
	local shaft = solid(m, V(w, h - lobby, d), c * at(0, lobby + (h - lobby) / 2, 0), tone, M.Glass)
	shaft.Reflectance = 0.08
	nightWindows(shaft, SIDES)
	for y = lobby + 10, h - 4, 10 do -- the floors
		deco(m, V(w + 0.3, 1.6, d + 0.3), c * at(0, y, 0), rgb(150, 152, 150), M.Concrete)
	end
	for _, x in { -1, 1 } do -- the corners
		for _, z in { -1, 1 } do
			deco(m, V(1.4, h - lobby, 1.4), c * at(x * w / 2, lobby + (h - lobby) / 2, z * d / 2), rgb(120, 124, 126), M.Metal)
		end
	end
	solid(m, V(w + 3, 1.2, 6), c * at(0, lobby + 0.6, -d / 2 - 3), rgb(60, 62, 66), M.Metal) -- the canopy over the door
	local sign = deco(m, V(w * 0.6, 2.4, 0.3), c * at(0, lobby - 2.2, -d / 2 - 0.2), rgb(30, 32, 34), M.Metal)
	words(sign, name, rgb(214, 210, 196), Enum.Font.Oswald, Enum.NormalId.Front)
	local crown = solid(m, V(w * 0.7, 16, d * 0.7), c * at(0, h + 8, 0), rgb(110, 114, 118), M.Concrete)
	picture(crown, "WallGrime", Enum.NormalId.Front, 20, 16, 0.4)
	prop(m, "RoofHVAC", c * at(-w * 0.2, h + 16, 0), 1.4)
	cyl(m, 30, 0.8, c * at(0, h + 31, 0), rgb(60, 60, 62), M.Metal)
	local beacon = deco(m, V(1.4, 1.4, 1.4), c * at(0, h + 46.5, 0), rgb(170, 30, 26), M.SmoothPlastic)
	beacon.Shape = Enum.PartType.Ball
	tag(beacon, "NightNeon")
	return m
end

-- An old office or hotel building, 1920s: stone, a dark band of windows every floor with stone piers
-- in front, a cornice, closed-down shops with roll-up shutters on the street.
local function oldBuilding(f, c, w, d, h, name, tone, mat, blade)
	local m = model(f, "OldBuilding")
	local shops = 13
	groundFloor(m, c, w, d, shops, tone, mat, {
		{ "Front", -w / 4 - 1, 0.25, w / 2 - 8, 9.4, "shop", nil, 0 }, { "Front", 0, 0.1, 3.6, 7.6, "door" },
		{ "Front", w / 4 + 1, 0.25, w / 2 - 8, 9.4, "shop", nil, 0 },
	}, "closed", name)
	local body = solid(m, V(w, h - shops, d), c * at(0, shops + (h - shops) / 2, 0), tone, mat)
	picture(body, "WallGrime", Enum.NormalId.Front, 30, 40, 0.2)
	picture(body, "WallGrime", Enum.NormalId.Left, 30, 40, 0.2)
	nightWindows(body, SIDES)
	for y = shops + 5, h - 6, 10 do -- a dark band of windows each floor
		deco(m, V(w + 0.25, 5.2, d + 0.25), c * at(0, y, 0), rgb(46, 48, 50), M.Glass)
	end
	for x = -w / 2 + 4, w / 2 - 3, 7 do -- piers in front of the bands, front and back
		for _, z in { -1, 1 } do
			deco(m, V(1.6, h - shops - 2, 0.6), c * at(x, shops + (h - shops) / 2 - 1, z * (d / 2 + 0.3)), tone, mat)
		end
	end
	for z = -d / 2 + 4, d / 2 - 3, 7 do -- and down both sides
		for _, x in { -1, 1 } do
			deco(m, V(0.6, h - shops - 2, 1.6), c * at(x * (w / 2 + 0.3), shops + (h - shops) / 2 - 1, z), tone, mat)
		end
	end
	solid(m, V(w + 2.4, 2.2, d + 2.4), c * at(0, h + 0.6, 0), tone:Lerp(WHITE, 0.15), M.Concrete) -- the cornice
	solid(m, V(w + 1, 1, d + 1), c * at(0, shops + 0.5, 0), tone:Lerp(DARK, 0.2), M.Concrete) -- over the shops
	prop(m, "WaterTank", c * at(w * 0.25, h + 1.7, d * 0.2), 1.2)
	prop(m, "RoofHVAC", c * at(-w * 0.2, h + 1.7, 0), 1.2)
	local plate = deco(m, V(w * 0.5, 1.8, 0.3), c * at(0, shops + 2.2, -d / 2 - 0.5), tone:Lerp(DARK, 0.4), M.Concrete)
	words(plate, name, rgb(226, 220, 204), Enum.Font.Fondamento, Enum.NormalId.Front)
	if blade then -- an old blade sign down the corner, lit at night
		local s = solid(m, V(1, 26, 5), c * at(w / 2 - 3, shops + 18, -d / 2 - 3), rgb(120, 34, 28), M.Metal)
		words(s, blade, rgb(244, 220, 160), Enum.Font.Oswald, Enum.NormalId.Left)
		words(s, blade, rgb(244, 220, 160), Enum.Font.Oswald, Enum.NormalId.Right)
		tag(s, "GlowSign")
	end
	return m
end

-- A brick loft building: an old warehouse made into flats you can rent. A lobby on the street, the
-- stair hall along the back, four flats a floor on three floors (Kit FILL.tower), big front windows,
-- a fire escape, a banner. D.homes() turns each flat's door into a home to rent.
local LOFT_H, LOFT_FIRST = 50, 14.9
local function lofts(f, c, w, d, name, street)
	local m = model(f, "Lofts")
	local b = solid(m, V(w, LOFT_H, d), c * at(0, LOFT_H / 2, 0), BRICK, M.Brick)
	picture(b, "WallGrime", Enum.NormalId.Front, 30, 40, 0.2)
	local Wi = w - 1.6
	local k = math.max(1, math.floor(Wi / 19))
	local holes = { { "Front", 0, 0, 5.2, 8, "door" }, { "Front", -w / 4, 3, 6, 6, "window" }, { "Front", w / 4, 3, 6, 6, "window" } }
	local y = LOFT_FIRST
	while y + 11 <= LOFT_H - 9 + 0.01 do
		for i = 1, k do
			local cx = -Wi / 2 + (i - 0.5) * Wi / k
			for _, s in { -1, 1 } do
				table.insert(holes, { "Front", cx + s * Wi / k / 4, y + 2.8, 4.4, 5, "pane" })
			end
		end
		y += 11
	end
	Kit.hollow(b, { name = "LoftFlats", fill = "tower", open = true, beams = false, first = LOFT_FIRST, dir = 1, holes = holes })
	m:SetAttribute("Frame", c)
	m:SetAttribute("Width", w)
	m:SetAttribute("Depth", d)
	m:SetAttribute("Street", street)
	m:SetAttribute("Flats", k)
	solid(m, V(w + 2.4, 2.2, d + 2.4), c * at(0, LOFT_H + 0.6, 0), BRICK:Lerp(WHITE, 0.15), M.Concrete) -- the cornice
	prop(m, "WaterTank", c * at(w * 0.25, LOFT_H + 1.7, d * 0.2), 1.2)
	prop(m, "RoofHVAC", c * at(-w * 0.2, LOFT_H + 1.7, 0), 1.2)
	solid(m, V(12, 1, 5), c * at(0, 8.5, -d / 2 - 2.5), rgb(40, 38, 36), M.Metal) -- the canopy over the lobby
	local plate = deco(m, V(w * 0.4, 2.4, 0.3), c * at(0, 11.4, -d / 2 - 0.3), BRICK:Lerp(DARK, 0.5), M.Concrete)
	words(plate, name, rgb(226, 220, 204), Enum.Font.Fondamento, Enum.NormalId.Front)
	local fe = c * at(-w / 2 + 14, 0, -d / 2 - 2.2)
	for y2 = LOFT_FIRST, LOFT_FIRST + 22, 11 do -- the fire escape
		solid(m, V(12, 0.3, 3.6), fe * at(0, y2, 0), rgb(38, 36, 34), M.Metal)
		deco(m, V(12, 2.6, 0.15), fe * at(0, y2 + 1.4, -1.7), rgb(38, 36, 34), M.Metal)
		deco(m, V(0.3, 12.6, 3.2), fe * at(-5.4, y2 - 5, 0) * CFrame.Angles(0.6, 0, 0), rgb(38, 36, 34), M.Metal)
	end
	local banner = deco(m, V(0.2, 22, 8), c * at(w / 2 + 0.6, 30, -d / 2 + 6), rgb(150, 40, 34), M.Fabric) -- down the side
	words(banner, "LOFTS\nNOW\nLEASING", rgb(236, 226, 206), Enum.Font.Oswald, Enum.NormalId.Right)
	return m
end

-- Tents and carts along a sidewalk: the people the city forgot. c = on the sidewalk, facing the street.
local TARPS = { rgb(52, 84, 118), rgb(108, 112, 96), rgb(128, 84, 62), rgb(70, 74, 60), rgb(150, 140, 120) }
local function tent(f, c, color)
	local m = model(f, "Tent")
	for _, s in { -1, 1 } do
		solid(m, V(0.15, 5.6, 8), c * at(s * 1.75, 2.2, 0) * CFrame.Angles(0, 0, s * 0.68), color, M.Fabric)
	end
	deco(m, V(7.6, 0.08, 5), c * at(0.4, 4.5, 1.6) * CFrame.Angles(0.12, 0.2, 0.06), TARPS[rng:NextInteger(1, #TARPS)], M.Fabric).CastShadow = true
end
local function camp(f, c, length)
	for x = -length / 2, length / 2, rng:NextNumber(9, 13) do
		if rng:NextNumber() < 0.75 then
			tent(f, c * at(x, 0, rng:NextNumber(-0.5, 0.5)) * turn(pi / 2 + rng:NextNumber(-0.25, 0.25)), TARPS[rng:NextInteger(1, #TARPS)])
		else
			T.junk(f, c * at(x, 0, 0) * turn(rng:NextNumber(0, 6)))
		end
	end
end

-- A string of little flags over a car lot.
local function pennants(f, a, b)
	local wire = deco(f, V(0.08, 0.08, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), rgb(30, 30, 30), M.Metal)
	wire.Name = "Pennants"
	local n = math.floor((b - a).Magnitude / 2.4)
	local colors = { rgb(176, 40, 34), rgb(214, 190, 60), rgb(40, 80, 150), WHITE }
	for k = 1, n - 1 do
		local p = a:Lerp(b, k / n) - V(0, math.sin(k / n * pi) * 1.2, 0)
		local flag = wedge(f, V(0.05, 1.4, 1.1), CFrame.lookAt(p, p + (b - a)) * at(0, -0.7, 0) * CFrame.Angles(pi / 2, 0, 0), colors[k % 4 + 1], M.Fabric)
		flag.CanCollide, flag.CanQuery, flag.CastShadow = false, false, false
	end
end

-- The ground: what stood in for Downtown goes, then asphalt, the blocks, paint, lamps -----------------
local function clearOld(a)
	local gone = 0
	local city = workspace.City
	for _, name in { "FarCity", "Skyline" } do -- the far shapes, and three old skyline towers left on D1
		local folder = city:FindFirstChild(name)
		for _, p in folder and folder:GetDescendants() or {} do
			if p:IsA("BasePart") and p.Parent and p.Position.X > a[1] - 10 and p.Position.X < a[2] and p.Position.Z > a[3] - 10 and p.Position.Z < a[4] + 40 then
				p:Destroy()
				gone += 1
			end
		end
	end
	return gone
end

-- Gaps in the freeways' barriers where Downtown's streets meet them, so you can drive on and off.
local function gaps()
	local roads = workspace.City:FindFirstChild("World_Roads")
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { roads }
	local cut = 0
	local function open(box, size)
		for _, p in workspace:GetPartBoundsInBox(box, size, params) do
			if p.Name == "Side" and p.Parent then
				local half = p.Size.Z / 2
				local mid = p.CFrame:PointToObjectSpace(box.Position).Z
				for _, piece in { { -half, mid - 16 }, { mid + 16, half } } do
					if piece[2] - piece[1] > 0.5 then
						local q = p:Clone()
						q.Size = V(p.Size.X, p.Size.Y, piece[2] - piece[1])
						q.CFrame = p.CFrame * CFrame.new(0, 0, (piece[1] + piece[2]) / 2)
						q.Parent = p.Parent
					end
				end
				p:Destroy()
				cut += 1
			end
		end
	end
	for k = 2, #D.X - 1 do -- D1's north side
		open(CFrame.new(D.X[k], 4, D.AREA[4]), V(30, 20, 8))
	end
	for k = 1, 3 do -- R7's west side
		open(CFrame.new(D.AREA[2], 4, D.Z[k]), V(8, 20, 30))
	end
	-- and through their middle barriers, so the streets cross over and you can turn both ways (Dec 19)
	for k = 1, #D.X - 1 do
		open(CFrame.new(D.X[k], 4, -900), V(30, 20, 6))
	end
	open(CFrame.new(350, 4, -928.4), V(30, 20, 6)) -- Riverside Dr onto D1
	for k = 2, 3 do -- Mercantile St and Civic Blvd over R7 to Jade Row
		open(CFrame.new(420, 4, D.Z[k]), V(6, 20, 30))
	end
	open(CFrame.new(910, 4, -1311.6), V(30, 20, 6)) -- Orchid Ave onto C3
	return cut
end

function D.ground()
	local a = D.AREA
	local gone = clearOld(a)
	local cut = gaps()
	local terrain = workspace.Terrain
	local size, mid = V(a[2] - a[1], 44, a[4] - a[3]), V((a[1] + a[2]) / 2, 18, (a[3] + a[4]) / 2)
	terrain:FillBlock(CFrame.new(mid), size, M.Air)
	terrain:FillBlock(CFrame.new(mid.X, -5.6, mid.Z), V(size.X, 6.4, size.Z), M.Ground)
	return stage("D_Ground", function(f)
		local tar = solid(f, V(a[2] - a[1], 4, a[4] - a[3]), at((a[1] + a[2]) / 2, -2.02, (a[3] + a[4]) / 2), rgb(168, 165, 160), M.Asphalt)
		tar.Name = "Asphalt"
		picture(tar, "GroundGrime", Enum.NormalId.Top, 64, 64, 0.3)
		-- the freeways' decks sit 0.9 over the street: a short ramp down off each
		wedge(f, V(a[2] - a[1], 0.9, 5), at((a[1] + a[2]) / 2, 0.45, a[4] - 2.5), rgb(150, 148, 144))
		wedge(f, V(a[4] - a[3], 0.9, 5), at(a[2] - 2.5, 0.45, (a[3] + a[4]) / 2) * turn(pi / 2), rgb(150, 148, 144))
		for i = 1, #D.X - 1 do
			for j = 1, #D.Z - 1 do
				local x0, x1, z0, z1 = blockOf(i, j)
				block(f, x0, x1, z0, z1)
				for x = x0 + 24, x1 - 20, 56 do
					T.streetLamp(f, at(x, CURB, z0 + 1.6))
					if j < 3 then
						T.streetLamp(f, at(x, CURB, z1 - 1.6) * SOUTH)
					end
				end
				for z = z0 + 30, z1 - 20, 56 do
					T.streetLamp(f, at(x0 + 1.6, CURB, z) * turn(-pi / 2))
					T.streetLamp(f, at(x1 - 1.6, CURB, z) * turn(pi / 2))
				end
				if rng:NextNumber() < 0.6 then
					prop(f, "TrashPile", at(rng:NextNumber(x0 + 10, x1 - 10), CURB, z0 + 2.4) * turn(rng:NextNumber(-0.4, 0.4)), rng:NextNumber(0.8, 1.15))
				end
				litter(f, V(x1 - x0, 0.02, 3), at((x0 + x1) / 2, 0.05, z0 - 2.6))
				litter(f, V(3, 0.02, z1 - z0), at(x1 + 2.6, 0.05, (z0 + z1) / 2))
			end
		end
		-- the north edge: a sidewalk, then a wall in front of the map's end
		local north = D.Z[1] - HALF
		block(f, D.X[1] - HALF - 36, D.X[#D.X] + HALF, a[3] + 2, north)
		local wall = solid(f, V(D.X[#D.X] - D.X[1] + 74, 12, 1.4), at((D.X[1] + D.X[#D.X]) / 2 - 18, 6.6, a[3] + 4), STONE, M.Concrete)
		picture(wall, "WallGrime", Enum.NormalId.Back, 24, 12, 0.2)
		for x = D.X[1] + 20, D.X[#D.X] - 20, 70 do
			T.scrawl(f, at(x, CURB, a[3] + 4.8) * SOUTH, 30, 2)
		end
		-- the west edge: a sidewalk along Ledger St and a chain-link fence onto the empty lots
		block(f, D.X[1] - HALF - 36, D.X[1] - HALF, north, a[4] - 2)
		T.fence(f, V(D.X[1] - HALF - 34, CURB, north), V(D.X[1] - HALF - 34, CURB, a[4] - 4), 8)
		-- yellow lines
		for _, x in D.X do
			for j = 1, #D.Z - 1 do
				local _, _, z0, z1 = blockOf(1, j)
				for _, o in { -0.4, 0.4 } do
					paint(f, V(0.35, 0.06, z1 - z0), at(x + o, 0.03, (z0 + z1) / 2), YELLOW)
				end
			end
		end
		for j = 1, #D.Z - 1 do
			local z = D.Z[j]
			for i = 1, #D.X - 1 do
				local x0, x1 = D.X[i] + HALF, D.X[i + 1] - HALF
				for _, o in { -0.4, 0.4 } do
					paint(f, V(x1 - x0, 0.06, 0.35), at((x0 + x1) / 2, 0.03, z + o), YELLOW)
				end
			end
			for _, x in D.X do -- crosswalks on every corner: Downtown has people on foot
				for _, s in { -1, 1 } do
					for c = -5, 5 do
						paint(f, V(7, 0.06, 1.4), at(x + s * (HALF + 4), 0.03, z + c * 3), WHITE, 0.35)
						paint(f, V(1.4, 0.06, 7), at(x + c * 3, 0.03, z + s * (HALF + 4)), WHITE, 0.35)
					end
				end
			end
		end
		for _, x in { -280, 140 } do -- bus stops on Civic Blvd
			T.busStop(f, at(x, CURB, D.Z[3] - HALF - 3) * SOUTH)
			T.busStop(f, at(x + 30, CURB, D.Z[3] + HALF + 3))
		end
	end) .. (" | old pieces taken away: %d, barrier pieces cut: %d"):format(gone, cut)
end

-- The towers and the old buildings -------------------------------------------------------------
-- { column, row, kind, height, name, extra }
D.BUILDINGS = {
	{ 1, 1, "old", 92, "LEDGER BUILDING", STONE },
	{ 2, 1, "glass", 170, "CROWN PLAZA", rgb(84, 104, 120) },
	{ 3, 1, "old", 112, "MERCANTILE TRUST", TERRA },
	{ 4, 1, "glass", 262, "DIABLO TOWER", rgb(70, 86, 96) },
	{ 5, 1, "old", 82, "HOTEL SERENO", rgb(170, 160, 140), "HOTEL" },
	{ 2, 2, "old", 72, "KESSLER BUILDING", rgb(150, 140, 126) },
	{ 5, 2, "glass", 204, "ONE PACIFIC", rgb(96, 108, 104) },
	{ 6, 2, "old", 100, "RIVERSIDE BUILDING", rgb(184, 170, 150) },
	{ 4, 3, "old", 62, "ORPHEUS BUILDING", rgb(160, 120, 96), "ORPHEUS" },
}
D.LOFTS = { { 1, 2, "LEDGER LOFTS", "421 Civic Blvd" }, { 1, 3, "ARTISTS LOFTS", "420 Civic Blvd" } }

function D.towers()
	return stage("D_Towers", function(f)
		for _, b in D.BUILDINGS do
			local c, w, d = middle(b[1], b[2])
			local bw, bd = math.min(w - 26, 80), math.min(d - 30, 64)
			local front = c * at(0, 0, -d / 2 + bd / 2 + 12) -- set back from the curb, a plaza in front
			if b[3] == "glass" then
				glassTower(f, front, bw - 10, bd - 6, b[4], b[5], b[6])
			else
				oldBuilding(f, c * at(0, 0, -d / 2 + bd / 2 + 8), bw, bd, b[4], b[5], b[6], M.Concrete, b[7])
			end
			-- a few things on the sidewalk in front
			local walk = c * at(0, 0, -d / 2 + 3)
			T.trashCan(f, walk * at(rng:NextNumber(-20, 20), 0, 0))
			if rng:NextNumber() < 0.5 then
				camp(f, c * at(-w / 2 + 6, 0, 0) * turn(pi / 2), 30)
			end
			-- an alley behind, with a dumpster
			T.dumpster(f, c * at(rng:NextNumber(-20, 20), 0, d / 2 - 5) * SOUTH)
			task.wait()
		end
		for _, l in D.LOFTS do
			local c, w, d = middle(l[1], l[2])
			lofts(f, c * at(0, 0, -d / 2 + 34), w - 16, 52, l[3], l[4])
			T.dumpster(f, c * at(20, 0, d / 2 - 5) * SOUTH)
			lot(f, w - 10, d - 70, c * at(0, 0, d / 2 - (d - 70) / 2 - 3), GRAVEL, M.Asphalt)
		end
	end)
end

-- The Civic Center: City Hall and the plaza across Flats Ave from it ------------------------------
function D.civic()
	return stage("D_Civic", function(f)
		local c, w, d = middle(3, 2)
		local m = model(f, "CityHall")
		local base = c * at(0, 0, 4)
		local bw, bd, bh = 86, 56, 30
		groundFloor(m, base, bw, bd, bh, rgb(206, 198, 180), M.Limestone, {
			{ "Front", -4, 0.1, 3.6, 9, "door" }, { "Front", 4, 0.1, 3.6, 9, "door" },
			{ "Front", -24, 4, 8, 10, "window" }, { "Front", 24, 4, 8, 10, "window" },
		}, "office", "CityHall")
		local front = base * at(0, 0, -bd / 2)
		for k = 0, 2 do -- the steps
			solid(m, V(44 - k * 4, 0.7, 4), front * at(0, 0.35 + k * 0.7, -15 + k * 4), rgb(196, 190, 176), M.Limestone)
		end
		solid(m, V(36, 2, 12), front * at(0, 1, -5), rgb(196, 190, 176), M.Limestone)
		for _, x in { -15, -9, -3, 3, 9, 15 } do
			cyl(m, 22, 2.2, front * at(x, 13, -8), rgb(214, 208, 192), M.Limestone)
		end
		solid(m, V(38, 3, 14), front * at(0, 25.5, -6), rgb(206, 198, 180), M.Limestone)
		local sign = deco(m, V(26, 2.4, 0.3), front * at(0, 25.5, -13.2), rgb(206, 198, 180), M.Limestone)
		words(sign, "CITY OF LOS DIABLOS", rgb(70, 64, 54), Enum.Font.Fondamento, Enum.NormalId.Front)
		-- the tower: stone, narrow windows, stepping in to a point
		local t = base * at(0, bh, 6)
		local body = solid(m, V(30, 110, 30), t * at(0, 55, 0), rgb(214, 206, 188), M.Limestone)
		picture(body, "WallGrime", Enum.NormalId.Front, 30, 40, 0.25)
		nightWindows(body, SIDES)
		for x = -10, 10, 5 do
			for _, z in { -1, 1 } do
				deco(m, V(1.6, 96, 0.4), t * at(x, 54, z * 15.1), rgb(70, 72, 74), M.Glass)
				deco(m, V(0.4, 96, 1.6), t * at(z * 15.1, 54, x), rgb(70, 72, 74), M.Glass)
			end
		end
		local y = 110
		for k, s in { { 24, 14 }, { 19, 12 }, { 14, 10 }, { 9, 8 }, { 4, 8 } } do
			solid(m, V(s[1], s[2], s[1]), t * at(0, y + s[2] / 2, 0), k % 2 == 0 and rgb(196, 188, 170) or rgb(214, 206, 188), M.Limestone)
			y += s[2]
		end
		cyl(m, 14, 0.6, t * at(0, y + 7, 0), rgb(60, 60, 62), M.Metal)
		local beacon = deco(m, V(1.2, 1.2, 1.2), t * at(0, y + 14.4, 0), rgb(170, 30, 26), M.SmoothPlastic)
		beacon.Shape = Enum.PartType.Ball
		tag(beacon, "NightNeon")
		for _, x in { -30, 30 } do -- flagpoles: the city's flag, faded
			cyl(m, 34, 0.5, front * at(x, 17, -18), rgb(180, 180, 176), M.Metal)
			deco(m, V(0.1, 4, 7), front * at(x, 31.5, -21.5), x < 0 and rgb(150, 56, 40) or rgb(200, 180, 120), M.Fabric)
		end
		for _, x in { -36, 36 } do
			T.palm(f, front * at(x, 0, -6), 30)
		end
		camp(f, c * at(w / 2 - 6, 0, 10) * turn(pi / 2), 40) -- along the side of City Hall
		-- the plaza across the street
		local p, pw, pd = middle(4, 2)
		lot(f, pw - 4, pd - 4, p, rgb(176, 170, 160), M.Concrete)
		for _, r in { 8, 7 } do -- the fountain, dry
			cyl(f, 1.4, r * 2, p * at(0, 0.7, 0) * CFrame.Angles(0, 0, 0), rgb(190, 184, 170), M.Concrete)
		end
		deco(f, V(13, 0.1, 13), p * at(0, 1.45, 0), rgb(96, 86, 70), M.Ground).Shape = Enum.PartType.Cylinder
		cyl(f, 6, 2.4, p * at(0, 3, 0), rgb(190, 184, 170), M.Concrete)
		for _, s in { { -30, -24 }, { 30, -24 }, { -30, 24 }, { 30, 24 } } do
			T.palm(f, p * at(s[1], 0, s[2]), 28)
			T.bench(f, p * at(s[1] + (s[1] > 0 and -7 or 7), 0, s[2]) * turn(s[1] > 0 and pi / 2 or -pi / 2))
		end
		for k = 0, 4 do
			tent(f, p * at(-38 + k * 6, 0, 36) * turn(rng:NextNumber(-0.3, 0.3)), TARPS[k % #TARPS + 1])
		end
		T.trashCan(f, p * at(12, 0, -10))
		T.trashCan(f, p * at(-12, 0, 10))
	end)
end

-- First Diablo Bank: the main branch, on Civic Blvd ------------------------------------------------
function D.bank()
	return stage("D_Bank", function(f)
		local c, w, d = middle(3, 3)
		local m = model(f, "Bank")
		local base = c * at(0, 0, -d / 2 + 44)
		local bw, bd, bh = 80, 56, 32
		local tone = rgb(200, 192, 174)
		groundFloor(m, base, bw, bd, bh, tone, M.Limestone, {
			{ "Front", 0, 0.1, 5, 10, "door" }, { "Front", -22, 5, 6, 14, "window" }, { "Front", 22, 5, 6, 14, "window" },
		}, "office", "BankHall")
		local front = base * at(0, 0, -bd / 2)
		for k = 0, 3 do
			solid(m, V(50 - k * 3, 0.7, 3), front * at(0, 0.35 + k * 0.7, -14 + k * 3), rgb(176, 170, 156), M.Limestone)
		end
		solid(m, V(46, 2.8, 6), front * at(0, 1.4, -3), rgb(176, 170, 156), M.Limestone)
		for _, x in { -18, -11, -4, 4, 11, 18 } do
			cyl(m, 24, 2.6, front * at(x, 14.8, -4), rgb(206, 200, 186), M.Limestone)
		end
		solid(m, V(44, 3.6, 10), front * at(0, 28.6, -4), tone, M.Limestone) -- the beam
		local sign = deco(m, V(34, 2.6, 0.3), front * at(0, 28.6, -9.2), tone, M.Limestone)
		words(sign, "FIRST DIABLO BANK", rgb(60, 54, 44), Enum.Font.Fondamento, Enum.NormalId.Front)
		local ped = Instance.new("WedgePart") -- the pediment
		ped.Anchored, ped.Size, ped.Color, ped.Material = true, V(9, 8, 22), tone, M.Limestone
		for _, s in { -1, 1 } do
			local p = ped:Clone()
			p.CFrame = front * at(s * 11, 34.4, -4) * turn(-s * pi / 2)
			p.Parent = m
		end
		ped:Destroy()
		deco(m, V(bw + 2, 2, bd + 2), base * at(0, bh + 1, 0), tone:Lerp(WHITE, 0.15), M.Limestone)
		local clock = deco(m, V(5, 5, 0.4), front * at(-30, 16, -0.4), rgb(230, 226, 210), M.SmoothPlastic)
		clock.Shape = Enum.PartType.Cylinder
		clock.CFrame = front * at(-30, 16, -0.6) * CFrame.Angles(0, pi / 2, 0)
		clock.Size = V(0.4, 5, 5)
		-- the armored truck bay down the side, and a guard booth
		local bay = base * at(bw / 2 + 6, 0, 10)
		lot(f, 12, bd, bay, GRAVEL, M.Asphalt)
		solid(m, V(12, 12, 1), bay * at(0, 6, bd / 2 - 1), rgb(98, 102, 106), M.Metal).Name = "BayDoor"
		solid(m, V(4, 8, 4), bay * at(0, 4, -bd / 2 + 4), rgb(120, 120, 116), M.Concrete)
		for _, x in { -36, 36 } do
			T.palm(f, front * at(x, 0, -12), 26)
		end
	end)
end

-- The parking structure on Riverside Dr -----------------------------------------------------------
function D.parking()
	return stage("D_Parking", function(f)
		local c, w, d = middle(6, 1)
		local m = model(f, "Parking")
		local pw, pd = w - 16, d - 20
		local tone = rgb(160, 156, 148)
		for k = 1, 4 do -- the decks
			local y = k * 10
			local deck = solid(m, V(pw, 1, pd), c * at(0, y, 0), tone, M.Concrete)
			picture(deck, "GroundGrime", Enum.NormalId.Top, 40, 40, 0.3)
			for _, s in { -1, 1 } do
				deco(m, V(pw, 3, 0.6), c * at(0, y + 2, s * pd / 2), tone, M.Concrete)
				deco(m, V(0.6, 3, pd), c * at(s * pw / 2, y + 2, 0), tone, M.Concrete)
			end
			for n = 0, rng:NextInteger(2, 4) do
				local cf = c * at(-pw / 2 + 12 + n * 18 + rng:NextNumber(-2, 2), y + 0.5, -pd / 2 + 10) * turn(rng:NextNumber(-0.05, 0.05))
				prop(m, LOT_CARS[rng:NextInteger(1, #LOT_CARS)], cf, nil, true)
			end
		end
		for x = -pw / 2 + 2, pw / 2 - 2, (pw - 4) / 4 do
			for _, z in { -pd / 2 + 2, 0, pd / 2 - 2 } do
				solid(m, V(1.6, 40, 1.6), c * at(x, 20, z), tone, M.Concrete)
			end
		end
		for k = 0, 3 do -- the ramps, up the back, one floor at a time
			wedge(m, V(14, 10, 30), c * at(pw / 2 - 9 - (k % 2) * 30, k * 10 + 5.5, pd / 2 - 18) * (k % 2 == 0 and NORTH or SOUTH), tone, M.Concrete)
		end
		local sign = solid(m, V(12, 6, 1), c * at(-pw / 2 + 8, 16, -pd / 2 - 1.5), rgb(30, 60, 110), M.Metal)
		words(sign, "PARK\n$12 ALL DAY", WHITE, Enum.Font.Oswald, Enum.NormalId.Front)
		tag(sign, "GlowSign")
		solid(m, V(4, 4, 4), c * at(-pw / 2 + 8, 2, -pd / 2 - 2), rgb(90, 92, 94), M.Metal) -- the pay booth
	end)
end

-- Car lots by the freeways: Diablo Motors (new) and a buy-here-pay-here (old) ------------------------
function D.cars()
	return stage("D_Cars", function(f)
		-- Diablo Motors: a glass showroom with two cars inside, the lot in front
		local c, w, d = middle(5, 3)
		local m = model(f, "Dealership")
		local show = c * at(0, 0, d / 2 - 22)
		groundFloor(m, show, 70, 34, 18, rgb(220, 218, 212), M.SmoothPlastic, {
			{ "Front", -21, 0.6, 22, 14, "pane" }, { "Front", 0, 0.1, 3.6, 7.6, "door" }, { "Front", 21, 0.6, 22, 14, "pane" },
		}, "office", "Showroom")
		local sign = solid(m, V(30, 3, 0.6), show * at(0, 16, -17.4), rgb(176, 30, 30), M.Metal)
		words(sign, "DIABLO MOTORS", WHITE, Enum.Font.Oswald, Enum.NormalId.Front)
		tag(sign, "GlowSign")
		for _, x in { -20, 20 } do
			prop(m, x < 0 and "Car5" or "Car8", show * at(x, 0.2, -4) * turn(0.5 * (x < 0 and 1 or -1)), nil, true)
		end
		lot(f, w - 6, d - 50, c * at(0, 0, -d / 2 + (d - 50) / 2 + 3), rgb(120, 118, 114), M.Asphalt)
		for row = 0, 1 do
			for k = 0, 6 do
				lotCar(f, c * at(-w / 2 + 12 + k * 13.5, 0.05, -d / 2 + 14 + row * 20) * turn(rng:NextNumber(-0.03, 0.03))) -- facing the street
			end
		end
		for _, x in { -w / 2 + 4, w / 2 - 4 } do
			cyl(f, 16, 0.5, c * at(x, 8, -d / 2 + 4), rgb(170, 170, 166), M.Metal)
		end
		pennants(f, (c * at(-w / 2 + 4, 15.6, -d / 2 + 4)).Position, (c * at(w / 2 - 4, 15.6, -d / 2 + 4)).Position)
		pennants(f, (c * at(-w / 2 + 4, 15.6, -d / 2 + 4)).Position, (show * at(-35, 17.6, -17)).Position)
		pennants(f, (c * at(w / 2 - 4, 15.6, -d / 2 + 4)).Position, (show * at(35, 17.6, -17)).Position)
		local pole = c * at(w / 2 - 10, 0, -d / 2 + 4)
		cyl(f, 24, 1.2, pole * at(0, 12, 0), rgb(70, 72, 74), M.Metal)
		local board = solid(f, V(14, 6, 1), pole * at(0, 26, 0), rgb(176, 30, 30), M.Metal)
		words(board, "DIABLO\nMOTORS", WHITE, Enum.Font.Oswald, Enum.NormalId.Front)
		words(board, "DIABLO\nMOTORS", WHITE, Enum.Font.Oswald, Enum.NormalId.Back)
		tag(board, "GlowSign")
		-- next door, by the freeways: the used lot, a trailer for an office and a fence round it
		local u, uw, ud = middle(6, 3)
		lot(f, uw - 4, ud - 4, u, rgb(118, 112, 104), M.Asphalt)
		local office = model(f, "LotOffice")
		groundFloor(office, u * at(uw / 2 - 16, 0, ud / 2 - 10), 22, 10, 9, rgb(214, 206, 184), M.SmoothPlastic, {
			{ "Front", -5, 0.1, 3.4, 7.4, "door" }, { "Front", 4, 3.6, 5, 3, "window" },
		}, "office", "Trailer")
		for row = 0, 2 do
			for k = 0, 5 do
				if rng:NextNumber() < 0.85 then
					lotCar(f, u * at(-uw / 2 + 12 + k * 13, 0.05, -ud / 2 + 12 + row * 22) * turn(rng:NextNumber(-0.05, 0.05)), ({ "Beater1", "Beater2", "Beater3", "Beater4", "Beater5", "Pickup1" })[rng:NextInteger(1, 6)])
				end
			end
		end
		local ub = solid(f, V(16, 4, 0.6), u * at(-uw / 2 + 14, 12, -ud / 2 + 3), rgb(214, 190, 60), M.Wood)
		words(ub, "BUY HERE PAY HERE\nNO CREDIT OK", rgb(150, 30, 26), Enum.Font.PermanentMarker, Enum.NormalId.Front)
		for _, x in { -8, 8 } do
			cyl(f, 10, 0.4, u * at(-uw / 2 + 14 + x, 5, -ud / 2 + 3), rgb(110, 100, 86), M.Wood)
		end
		pennants(f, (u * at(-uw / 2 + 4, 13, -ud / 2 + 4)).Position, (u * at(uw / 2 - 4, 13, -ud / 2 + 4)).Position)
		for _, x in { -uw / 2 + 4, uw / 2 - 4 } do
			cyl(f, 13, 0.4, u * at(x, 6.5, -ud / 2 + 4), rgb(170, 170, 166), M.Metal)
		end
	end)
end

-- The low block on Civic Blvd: shop rows with a camp along the sidewalk ---------------------------
function D.row()
	return stage("D_Row", function(f)
		local c, w, d = middle(2, 3)
		place(f, "StripMall", c * at(0, 0, -d / 2 + 15.75 * 0.88 + 4), 0.88) -- Civic Square (D.shops opens three units)
		camp(f, c * at(-w / 2 + 3, 0, 18) * turn(pi / 2), 30)
		lot(f, w - 6, d - 40, c * at(0, 0, d / 2 - (d - 40) / 2 - 3), GRAVEL, M.Asphalt)
		for k = 0, 3 do
			T.car(f, c * at(-w / 2 + 14 + k * 16, 0, d / 2 - 18) * turn(rng:NextNumber(-0.06, 0.06)))
		end
		T.dumpster(f, c * at(w / 2 - 10, 0, d / 2 - 6) * SOUTH)
	end)
end

-- Civic Square's shops open for real (Server.Shops): an owner, things to buy, protection to pay.
-- Run after D.row(); they go in workspace.Shops like the other districts' stores.
D.STORES = { -- which unit, the shop's name, what's inside (FlatsBuilder F.FILL)
	{ "Unit1", "Civic Donuts", "Donuts" },
	{ "Unit2", "Gold Exchange Pawn", "Pawn" },
	{ "Unit3", "Mercantile Mini Mart", "MiniMarket" },
}
function D.shops()
	local F = require(script.Parent.FlatsBuilder)
	local low = workspace.City.D_Row:FindFirstChild("StripMall")
	assert(low, "run D.row() first")
	local piv = low:GetPivot()
	local said = {}
	for _, s in D.STORES do
		local unit = low[s[1]]
		local box = unit:GetBoundingBox()
		local front = piv * at(piv:PointToObjectSpace(box.Position).X, 0, -15.75 * 0.88)
		for _, p in unit:GetChildren() do -- the kit's furniture goes, ours comes in
			local z = p:IsA("BasePart") and piv:PointToObjectSpace(p.Position).Z
			if z and z > -14 * 0.88 and z < 14.8 * 0.88 and p.Position.Y < piv.Y + 11.4 * 0.88 then
				p:Destroy()
			end
		end
		table.insert(said, F.shop(workspace.Shops, unit, s[2], front, 26 * 0.88, { 2.6 * 0.88, 14.4 * 0.88, -8.2 * 0.88 }, s[3]))
		for _, board in unit:GetDescendants() do
			if board.Name == "ShopSign" then
				local label = board:FindFirstChildWhichIsA("TextLabel", true)
				if label then
					label.Text = s[2]:upper()
				end
			end
		end
	end
	return table.concat(said, "; ")
end

-- Downtown from far away: The Flats is more than a streaming radius from here, so each tall building
-- gets a plain stand-in that is always loaded, a little smaller than the real one (hidden inside it
-- once the real one streams in). The old fake skyline on the hills (FlatsBuilder F.skyline) goes.
-- (Not SLIM, Roblox's distant-model beta: these buildings have doors that move.)
function D.far()
	local old = workspace.City:FindFirstChild("Skyline")
	if old then
		old:Destroy()
	end
	local count = 0
	local r = stage("D_Far", function(f)
		local m = model(f, "DowntownFar")
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		for _, name in { "D_Towers", "D_Civic", "D_Bank" } do
			for _, p in workspace.City[name]:GetDescendants() do
				if p:IsA("BasePart") and p.Size.Y > 40 and p.Size.X > 20 and p.Size.Z > 20 and p.Parent.Name ~= "Lobby" then
					local g = deco(m, p.Size - V(1, 1, 1), p.CFrame, p.Color, M.SmoothPlastic)
					g.Color = p.Color
					nightWindows(g, SIDES)
					count += 1
				end
			end
		end
	end)
	return tostring(r) .. " | " .. count .. " stand-ins"
end

-- The loft flats to rent: a door part in workspace.Homes and a HomeRoom over each flat's floor
-- (Server.Property links them). Run after every CityBuilder.homes(). Floors are 2, 3, 4; flats A to D.
function D.homes()
	local folder = workspace:FindFirstChild("Homes")
	assert(folder, "run CityBuilder.homes() first")
	local n = 0
	for _, m in workspace.City.D_Towers:GetChildren() do
		if m.Name ~= "Lofts" or not m:GetAttribute("Frame") then
			continue
		end
		local F, w, d, k = m:GetAttribute("Frame"), m:GetAttribute("Width"), m:GetAttribute("Depth"), m:GetAttribute("Flats")
		local Wi, Di = w - 1.6, d - 1.6
		local zC = Di / 2 - 14.35
		for _, old in m:GetChildren() do
			if old.Name == "Room" then
				old:Destroy()
			end
		end
		for _, s in m:GetDescendants() do
			if s.Name ~= "Slab" or s.Parent.Name ~= "Door" then
				continue
			end
			local o = F:PointToObjectSpace(s.Position)
			if o.Y < 10 then
				continue
			end
			local y0 = o.Y - 3.8
			local floor = math.floor((y0 - 0.1 - LOFT_FIRST) / 11 + 0.5) + 2
			local i = math.clamp(math.floor((o.X + Wi / 2) / (Wi / k)) + 1, 1, k)
			local name = m:GetAttribute("Street") .. " #" .. floor .. string.char(64 + i)
			local old = folder:FindFirstChild(name)
			if old then
				old:Destroy()
			end
			s.Parent:SetAttribute("Vacant", nil)
			s.Parent:SetAttribute("Locked", nil)
			local door = deco(folder, V(4, 7.6, 0.6), CFrame.new(s.Position) * (s.CFrame - s.Position), DARK, M.SmoothPlastic)
			door.Name, door.Transparency, door.CanCollide = name, 1, false
			door:SetAttribute("Address", name)
			door:SetAttribute("Size", "Studio")
			door:SetAttribute("Out", "Downtown")
			local fw = Wi / k
			local room = deco(m, V(fw - 0.6, 0.2, zC + Di / 2 - 0.6), F * at(o.X, y0 + 0.1, (zC - Di / 2) / 2), DARK, M.SmoothPlastic)
			room.Name, room.Transparency, room.CanCollide = "Room", 1, false
			room:SetAttribute("Address", name)
			CollectionService:AddTag(room, "HomeRoom")
			n += 1
		end
	end
	return n .. " loft flats"
end

-- County General: the tower on Palmera Blvd between Mercantile St and Civic Blvd (block 5, 2) is the
-- hospital. Its emergency room is on the back, on Mercantile St: a canopy, the glass doors, a red
-- EMERGENCY sign, an ambulance, red curb. Parts tagged ERBay (getting there while you're down,
-- Server.Down) and ERWake (where you stand up after). Curb cars in the bay are taken away, so run this
-- after InfillBuilder.curbs(). Stage D_Hospital.
D.HOSPITAL = { x = 140, wall = -1141.6, curb = -1171.4, walk = 0.6 }
function D.hospital()
	local h = D.HOSPITAL
	for _, m in workspace:GetDescendants() do -- no parking in the ambulance bay
		if m.Name == "CurbCar" and m:IsA("Model") then
			local p = m:GetPivot().Position
			if math.abs(p.X - h.x) < 28 and math.abs(p.Z - h.curb) < 10 then
				m:Destroy()
			end
		end
	end
	return stage("D_Hospital", function(f)
		local y, x, w = h.walk, h.x, h.wall
		local m = model(f, "CountyGeneral")
		-- the name high on the back of the tower, and on the front over Civic Blvd's side
		local name = solid(m, V(54, 5, 0.6), at(x, 34, w - 0.4), rgb(214, 210, 198), M.Concrete)
		words(name, "COUNTY GENERAL HOSPITAL", rgb(40, 60, 92), Enum.Font.GothamBold, Enum.NormalId.Front)
		-- the canopy over the drive-up, on four posts
		local roofY, deep, wide = y + 12.5, 17, 44
		solid(m, V(wide, 1.2, deep), at(x, roofY, w - deep / 2), rgb(196, 192, 182), M.Concrete)
		solid(m, V(wide + 0.4, 1.6, 0.6), at(x, roofY - 0.2, w - deep), rgb(176, 36, 32), M.Metal) -- red fascia
		for _, sx in { -1, 1 } do
			solid(m, V(1.2, 12, 1.2), at(x + sx * (wide / 2 - 1.5), y + 6, w - deep + 1.5), rgb(150, 146, 138), M.Concrete)
		end
		for _, sx in { -0.3, 0.3 } do -- lights under it
			local panel = deco(m, V(6, 0.2, 2), at(x + sx * wide, roofY - 0.7, w - deep / 2), rgb(236, 236, 226), M.Neon)
			local light = Instance.new("SpotLight")
			light.Face, light.Range, light.Angle, light.Brightness, light.Color = Enum.NormalId.Bottom, 22, 110, 1.4, rgb(236, 240, 255)
			light.Parent = panel
		end
		local sign = solid(m, V(18, 2.6, 0.4), at(x, roofY + 2.1, w - deep - 0.1), rgb(176, 36, 32), M.Metal)
		words(sign, "EMERGENCY", rgb(250, 246, 240), Enum.Font.GothamBlack, Enum.NormalId.Front, true)
		-- the doors: glass in a steel frame, a sign over them
		local doors = solid(m, V(10, 8.6, 0.3), at(x, y + 4.3, w - 0.3), rgb(150, 170, 176), M.Glass)
		doors.Transparency = 0.35
		solid(m, V(10.8, 0.5, 0.5), at(x, y + 8.8, w - 0.3), rgb(70, 74, 78), M.Metal)
		for _, sx in { -1, 0, 1 } do
			solid(m, V(0.4, 8.6, 0.5), at(x + sx * 5.2, y + 4.3, w - 0.3), rgb(70, 74, 78), M.Metal)
		end
		local lit = deco(m, V(10, 0.2, 3), at(x, y + 9.4, w - 1.6), rgb(240, 240, 230), M.Neon)
		local glow = Instance.new("PointLight")
		glow.Range, glow.Brightness, glow.Color = 14, 0.9, rgb(230, 240, 255)
		glow.Parent = lit
		local over = solid(m, V(10, 1.3, 0.2), at(x, y + 10.4, w - 0.4), rgb(226, 222, 210), M.SmoothPlastic)
		words(over, "AMBULANCE ENTRANCE", rgb(176, 36, 32), Enum.Font.GothamBold, Enum.NormalId.Front)
		-- a bench, an ash-free trash can and a wheelchair left out
		solid(m, V(6, 0.4, 1.6), at(x - 13, y + 1.6, w - 1.6), rgb(120, 110, 96), M.Wood)
		solid(m, V(1.8, 3, 1.8), at(x + 10, y + 1.5, w - 1.4), rgb(60, 64, 60), M.Metal)
		-- red curb: no parking
		deco(m, V(56, 0.62, 0.5), at(x, y - 0.29, h.curb + 0.3), rgb(168, 40, 34), M.Concrete)
		-- the ambulance at the doors: a white box truck with a red stripe and its lights
		local assets = game:GetService("ServerStorage").CityAssets
		local van = model(m, "Ambulance")
		local spot = CFrame.new(x + 12, y, w - 10) * CFrame.Angles(0, 0, 0)
		local body = assets.MotorBox:Clone()
		body.Anchored, body.CanCollide = true, true
		body.CFrame = spot * CFrame.new(0, 5.75, 0) * CFrame.new(body:GetAttribute("Off") or Vector3.zero)
		body.SurfaceAppearance.Color = rgb(232, 230, 222)
		body.Parent = van
		for _, sx in { -1, 1 } do
			for _, z in { -4.97, 3.76 } do
				local wheel = assets.MotorBoxWheel:Clone()
				wheel.Anchored, wheel.CanCollide = true, false
				wheel.CFrame = spot * CFrame.new(sx * 3.54, 1.5, z) * CFrame.Angles(0, sx > 0 and 0 or pi, 0)
				wheel.Parent = van
			end
			deco(van, V(0.1, 0.9, 11.4), spot * at(sx * 4.22, 6.4, 2.2), rgb(176, 36, 32), M.SmoothPlastic)
		end
		local bar = deco(van, V(4.6, 0.5, 0.8), spot * at(0, 11.6, -3.1), rgb(200, 40, 36), M.Neon)
		bar.Name = "LightBar"
		-- where you get help, and where you stand up after
		local bay = T.ghost(solid(f, V(46, 14, 34), at(x, y + 7, w - 15), rgb(255, 0, 0)))
		bay.Name, bay.Transparency = "ERBay", 1
		bay:SetAttribute("Hospital", "County General")
		tag(bay, "ERBay")
		local wake = T.ghost(solid(f, V(2, 1, 2), at(x - 5, y + 0.5, w - 3) * SOUTH, rgb(255, 0, 0)))
		wake.Name, wake.Transparency = "ERWake", 1
		tag(wake, "ERWake")
	end)
end

function D.all()
	local out = {}
	for _, step in { D.ground, D.towers, D.civic, D.bank, D.parking, D.cars, D.row, D.shops, D.hospital, D.far } do
		local ok, r = pcall(step)
		table.insert(out, tostring(r))
		if not ok then
			break
		end
		task.wait()
	end
	return table.concat(out, "\n")
end

return D
