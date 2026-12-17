--[[
	CityBuilder: builds The Flats (the first district of Los Diablos).
	It only runs in Studio, never in the live game. Each stage puts its parts in
	Workspace.City and replaces what that stage built before.

	Layout: roads every 140 studs, 36 wide, centred on x or z = -210, -70, 70, 210.
	The 3x3 blocks in the middle are the playable city. The 16 blocks around
	them are big buildings that hide the edge of the map.
	Every "cf" is a spot on the ground; the front of a thing faces -Z.
]]

local CollectionService = game:GetService("CollectionService")

local B = {}
local M = Enum.Material
local rgb = Color3.fromRGB
local rng = Random.new(1187)
local pi = math.pi

local CURB = 0.6 -- height of the sidewalk
local ROADS = { -210, -70, 70, 210 }
local V_NAMES = { "RUST ST", "FLATS AVE", "DIABLO AVE", "PALMERA BLVD" }
local H_NAMES = { "CALLE CENIZA", "ASH ST", "7TH ST", "MISSION RD" }

local GLASS = rgb(30, 35, 41)
local DARK = rgb(38, 38, 42)
local CONCRETE = rgb(163, 160, 154)
local STEEL = rgb(98, 102, 106)
local WOOD = rgb(112, 84, 58)
local WHITE = rgb(232, 230, 224)

-- Basic pieces ------------------------------------------------------------------
local function solid(parent, size, cf, color, mat, class)
	local p = Instance.new(class or "Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Decoration: you can't bump into it, shoot it, and it casts no shadow (cheap).
local function deco(parent, size, cf, color, mat, class)
	local p = solid(parent, size, cf, color, mat, class)
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	return p
end

local function cyl(parent, height, width, cf, color, mat)
	local p = solid(parent, Vector3.new(height, width, width), cf * CFrame.Angles(0, 0, pi / 2), color, mat)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ghost(p)
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	return p
end

local function tag(p, name)
	CollectionService:AddTag(p, name)
	return p
end

local function words(p, text, color, font, face, glow)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = glow and 0 or 1
	gui.MaxDistance = 400
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.94, 0.86)
	label.Position = UDim2.fromScale(0.03, 0.07)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color or WHITE
	label.Font = font or Enum.Font.GothamBlack
	label.Parent = gui
	gui.Parent = p
	return p
end

local V = Vector3.new
local function at(x, y, z)
	return CFrame.new(x, y, z)
end
local function turn(a)
	return CFrame.Angles(0, a, 0)
end
local NORTH, SOUTH, WEST, EAST = turn(0), turn(pi), turn(pi / 2), turn(-pi / 2) -- which way the front faces

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- Places a copy of a 3D model from ServerStorage.CityAssets, standing on the ground at cf.
local function prop(parent, name, cf, scale, block)
	local p = game:GetService("ServerStorage").CityAssets[name]:Clone()
	if scale then
		p.Size *= scale
	end
	local foot = (p:GetAttribute("Foot") or V(0, 0, 0)) * (scale or 1)
	p.CFrame = cf * at(-foot.X, p.Size.Y / 2, -foot.Z)
	p.CanCollide = block == true
	p.CanQuery = block == true
	p.CanTouch = false
	p.Parent = parent
	return p
end

local function cityFolder()
	local city = workspace:FindFirstChild("City")
	if not city then
		city = Instance.new("Folder")
		city.Name = "City"
		city.Parent = workspace
	end
	return city
end

-- Builds a stage outside the game first, then drops it in all at once.
local function stage(name, fn)
	local city = cityFolder()
	local old = city:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	fn(folder)
	folder.Parent = city
	local n = 0
	for _, d in folder:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return name .. ": " .. n .. " parts"
end

-- Street furniture -----------------------------------------------------------------
local function streetLamp(parent, cf) -- the arm reaches toward -Z (the road)
	local m = model(parent, "StreetLamp")
	cyl(m, 1.2, 1.5, cf * at(0, 0.6, 0), DARK, M.Metal)
	cyl(m, 19, 0.55, cf * at(0, 10, 0), DARK, M.Metal)
	ghost(solid(m, V(0.35, 0.35, 6.5), cf * at(0, 19.4, -3) * CFrame.Angles(0.08, 0, 0), DARK, M.Metal))
	deco(m, V(1.5, 0.4, 2.8), cf * at(0, 19.6, -6.6), DARK, M.Metal)
	local lamp = deco(m, V(1.1, 0.25, 2.3), cf * at(0, 19.35, -6.6), rgb(225, 222, 210), M.SmoothPlastic)
	lamp.Name = "Lamp"
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 125
	light.Range = 42
	light.Brightness = 2.6
	light.Color = rgb(255, 206, 140)
	light.Enabled = false
	light.Parent = lamp
	tag(lamp, "StreetLamp")
end

local function palm(parent, cf, height)
	local m = model(parent, "Palm")
	local tall = height > 27
	local scale = rng:NextNumber(0.88, 1.12)
	prop(m, tall and "FanPalmTall" or "FanPalm", cf * turn(rng:NextNumber(0, 6)), scale)
	local stop = cyl(m, 12, 1.5, cf * at(0, 6, 0), WOOD)
	stop.Transparency = 1
	stop.CastShadow = false
end

local function plantedTree(parent, cf, name, scale)
	local m = model(parent, "Tree")
	prop(m, name, cf * turn(rng:NextNumber(0, 6)), scale)
	local stop = cyl(m, 8, name == "FeatherPalm" and 2.2 or 1.3, cf * at(0, 4, 0), WOOD)
	stop.Transparency = 1
	stop.CastShadow = false
end

local function hydrant(parent, cf)
	local m = model(parent, "Hydrant")
	local red = rgb(196, 164, 40)
	cyl(m, 2, 0.9, cf * at(0, 1, 0), red, M.Metal)
	deco(m, V(1.5, 0.45, 0.45), cf * at(0, 1.4, 0), red, M.Metal)
	deco(m, V(0.7, 0.4, 0.7), cf * at(0, 2.15, 0), red, M.Metal)
end

local function trashCan(parent, cf)
	local m = model(parent, "TrashCan")
	cyl(m, 2.8, 1.9, cf * at(0, 1.4, 0), rgb(48, 66, 56), M.Metal)
	ghost(cyl(m, 0.3, 2.1, cf * at(0, 2.9, 0), DARK, M.Metal))
end

local function bench(parent, cf)
	local m = model(parent, "Bench")
	solid(m, V(6, 0.3, 1.6), cf * at(0, 1.6, 0), WOOD, M.WoodPlanks)
	deco(m, V(6, 1.4, 0.3), cf * at(0, 2.7, 0.8) * CFrame.Angles(0.15, 0, 0), WOOD, M.WoodPlanks)
	for _, x in { -2.4, 2.4 } do
		deco(m, V(0.3, 1.5, 1.5), cf * at(x, 0.75, 0), DARK, M.Metal)
	end
end

local function dumpster(parent, cf, color)
	local m = model(parent, "Dumpster")
	prop(m, color and "Dumpster2" or "Dumpster", cf, nil, true)
	prop(m, "TrashPile", cf * at(5.6, 0, 0.3) * turn(rng:NextNumber(-0.5, 0.5)))
end

local function busStop(parent, cf)
	local m = model(parent, "BusStop")
	for _, x in { -5, 5 } do
		solid(m, V(0.3, 8, 0.3), cf * at(x, 4, 1.6), DARK, M.Metal)
		solid(m, V(0.3, 8, 0.3), cf * at(x, 4, -1.4), DARK, M.Metal)
	end
	solid(m, V(11.5, 0.3, 4.6), cf * at(0, 8.1, 0), rgb(150, 52, 44), M.Metal)
	local pane = solid(m, V(9.6, 6, 0.15), cf * at(0, 4.4, 1.6), rgb(170, 200, 210), M.Glass)
	pane.Transparency = 0.6
	bench(m, cf * at(0, 0, 0.5))
	words(deco(m, V(5, 1.1, 0.2), cf * at(0, 7.3, -2.3), rgb(150, 52, 44), M.Metal), "METRO 187", WHITE, nil, nil, true)
end

local lastCar = 0
local function car(parent, cf)
	local m = model(parent, "ParkedCar")
	lastCar = (lastCar + rng:NextInteger(0, 6)) % 8 + 1 -- never the same car twice in a row
	prop(m, "Car" .. lastCar, cf, nil, true)
end

local function trafficLight(parent, cf, go) -- arm reaches toward -Z
	local m = model(parent, "TrafficLight")
	cyl(m, 18, 0.7, cf * at(0, 9, 0), STEEL, M.Metal)
	ghost(solid(m, V(0.4, 0.4, 15), cf * at(0, 17.4, -7.5), STEEL, M.Metal))
	for _, z in { -8, -14 } do
		deco(m, V(1.1, 3.4, 1.2), cf * at(0, 16, z), rgb(30, 30, 32), M.Metal)
		for i, c in { go and rgb(74, 22, 20) or rgb(230, 40, 34), rgb(92, 72, 24), go and rgb(50, 220, 110) or rgb(24, 70, 40) } do
			local bulb = deco(m, V(1.25, 0.75, 0.75), cf * at(0, 18 - i, z), c, i == (go and 3 or 1) and M.Neon or M.Glass)
			bulb.Shape = Enum.PartType.Cylinder
		end
	end
end

local function streetSign(parent, cf, vName, hName)
	local m = model(parent, "StreetSign")
	cyl(m, 10, 0.3, cf * at(0, 5, 0), STEEL, M.Metal)
	local green = rgb(24, 92, 62)
	for i, name in { hName, vName } do
		local c = cf * at(0, 8.6 + i * 1.2, 0) * (i == 1 and turn(0) or turn(pi / 2))
		local p = deco(m, V(6, 1.1, 0.12), c, green, M.Metal)
		words(p, name, WHITE, Enum.Font.GothamBold)
		words(p, name, WHITE, Enum.Font.GothamBold, Enum.NormalId.Back)
	end
end

local function fence(parent, a, b, height, color)
	local len = (b - a).Magnitude
	local c = CFrame.lookAt((a + b) / 2, b)
	local m = model(parent, "Fence")
	local wire = solid(m, V(0.1, height, len), c * at(0, height / 2, 0), color or rgb(150, 154, 158), M.DiamondPlate)
	wire.Transparency = 0.72
	wire.CastShadow = false
	deco(m, V(0.2, 0.2, len), c * at(0, height, 0), STEEL, M.Metal)
	local n = math.max(1, math.floor(len / 9))
	for i = 0, n do
		deco(m, V(0.3, height + 0.3, 0.3), c * at(0, height / 2, -len / 2 + len * i / n), STEEL, M.Metal)
	end
end

local function lowWall(parent, a, b, height, color, mat)
	local len = (b - a).Magnitude
	local c = CFrame.lookAt((a + b) / 2, b)
	solid(parent, V(0.8, height, len), c * at(0, height / 2, 0), color, mat)
	deco(parent, V(1.1, 0.25, len + 0.2), c * at(0, height + 0.12, 0), CONCRETE, M.Concrete)
end

local function powerPole(parent, cf)
	local m = model(parent, "PowerPole")
	cyl(m, 32, 1, cf * at(0, 16, 0), rgb(98, 76, 56), M.Wood)
	deco(m, V(8, 0.5, 0.5), cf * at(0, 29.5, 0), rgb(98, 76, 56), M.Wood)
	deco(m, V(5, 0.4, 0.4), cf * at(0, 26.5, 0), rgb(98, 76, 56), M.Wood)
	ghost(cyl(m, 2.6, 1.6, cf * at(1.4, 24, 0), STEEL, M.Metal))
end

local function wire(parent, a, b)
	local low = (a + b) / 2 - V(0, 2.2, 0)
	for _, pair in { { a, low }, { low, b } } do
		local len = (pair[2] - pair[1]).Magnitude
		deco(parent, V(0.12, 0.12, len), CFrame.lookAt((pair[1] + pair[2]) / 2, pair[2]), rgb(24, 24, 26), M.SmoothPlastic)
	end
	return low
end

local function graffiti(parent, cf, w, h, text, color)
	local p = deco(parent, V(w, h, 0.05), cf, WHITE, M.SmoothPlastic)
	p.Transparency = 1
	words(p, text, color, Enum.Font.PermanentMarker)
end

-- Buildings ----------------------------------------------------------------------
-- The ground-level centre of one side: 1 front, 2 back, 3 left (-X), 4 right (+X).
local function side(cf, w, d, i)
	if i == 1 then
		return cf * at(0, 0, -d / 2), w
	elseif i == 2 then
		return cf * turn(pi) * at(0, 0, -d / 2), w
	elseif i == 3 then
		return cf * turn(pi / 2) * at(0, 0, -w / 2), d
	end
	return cf * turn(-pi / 2) * at(0, 0, -w / 2), d
end

local function window(parent, c, w, h, trim, sill)
	-- a raised surround, with dark glass, a blind and window bars inside it
	for _, x in { -1, 1 } do
		deco(parent, V(0.4, h + 0.8, 0.9), c * at(x * (w / 2 + 0.2), 0, -0.1), trim, M.Concrete)
	end
	deco(parent, V(w + 0.8, 0.4, 0.9), c * at(0, h / 2 + 0.2, -0.1), trim, M.Concrete)
	local g = deco(parent, V(w, h, 0.3), c * at(0, 0, 0), GLASS, M.Glass)
	g.Reflectance = 0.22
	deco(parent, V(w, 0.16, 0.46), c * at(0, h * 0.08, 0), rgb(52, 52, 54), M.Metal)
	deco(parent, V(0.16, h, 0.44), c, rgb(52, 52, 54), M.Metal)
	if rng:NextNumber() < 0.4 then
		local drop = h * rng:NextNumber(0.2, 0.5)
		deco(parent, V(w, drop, 0.34), c * at(0, h / 2 - drop / 2, 0), rgb(186, 178, 160), M.Fabric)
	end
	if rng:NextNumber() < 0.4 then
		tag(g, "NightWindow")
	end
	if sill then
		deco(parent, V(w + 1.4, 0.35, 1.1), c * at(0, -h / 2 - 0.5, -0.25), CONCRETE, M.Concrete)
	end
end

local function door(parent, c, color, w)
	w = w or 3.6
	deco(parent, V(w + 0.8, 8, 0.5), c * at(0, 4, 0), DARK, M.SmoothPlastic)
	deco(parent, V(w, 7.5, 0.6), c * at(0, 3.75, -0.05), color, M.Wood)
	deco(parent, V(0.2, 0.7, 0.3), c * at(w / 2 - 0.5, 3.6, -0.45), rgb(190, 170, 110), M.Metal)
end

local function shopfront(parent, c, w, shop)
	local accent = shop[2]
	deco(parent, V(w - 1.5, 9.6, 0.5), c * at(0, 5.2, 0), DARK, M.Metal)
	for _, x in { -1, 1 } do -- columns between the shops
		deco(parent, V(1.3, 12, 1.3), c * at(x * (w / 2 - 0.65), 6, -0.2), rgb(150, 144, 134), M.Concrete)
		deco(parent, V(1.7, 0.7, 1.7), c * at(x * (w / 2 - 0.65), 12, -0.2), rgb(170, 164, 152), M.Concrete)
	end
	deco(parent, V(w - 7.5, 1.7, 0.9), c * at(-2.2, 0.85, -0.2), accent:Lerp(DARK, 0.55), M.Metal) -- panel under the glass
	deco(parent, V(w - 2.6, 0.22, 0.8), c * at(0, 7.9, -0.15), rgb(96, 98, 100), M.Metal)
	local open = deco(parent, V(2.6, 1.1, 0.1), c * at(-w / 2 + 4, 6.6, -0.45), rgb(20, 20, 24), M.SmoothPlastic)
	words(open, "OPEN", rgb(255, 84, 74), Enum.Font.GothamBold, nil, true)
	for i = 1, 2 do -- posters in the window
		local p = deco(parent, V(1.5, 2.1, 0.06), c * at(-w / 2 + 5.4 + i * 2.1, 3.6, -0.42), accent:Lerp(WHITE, i * 0.3), M.Cardboard)
		words(p, i == 1 and "SALE" or "CASH\nONLY", DARK, Enum.Font.Oswald)
	end
	local glassW = w - 7.5
	local g = deco(parent, V(glassW, 7.4, 0.6), c * at(-2.2, 5.3, -0.06), GLASS, M.Glass)
	g.Reflectance = 0.22
	tag(g, "NightWindow")
	for i = 1, math.floor(glassW / 6) do
		deco(parent, V(0.25, 7.4, 0.7), c * at(-2.2 - glassW / 2 + i * glassW / (math.floor(glassW / 6) + 1), 5.3, -0.1), DARK, M.Metal)
	end
	local doorGlass = deco(parent, V(3.4, 8, 0.6), c * at(w / 2 - 3.1, 4.3, -0.06), rgb(44, 50, 56), M.Glass)
	tag(doorGlass, "NightWindow")
	deco(parent, V(0.25, 2.4, 0.4), c * at(w / 2 - 4.3, 4, -0.4), STEEL, M.Metal)
	if shop[3] ~= "flat" then
		local awning = deco(parent, V(w - 1.5, 1.8, 3.8), c * at(0, 11, -1.9), accent, M.Fabric, "WedgePart")
		awning.CastShadow = true
	end
	local sign = deco(parent, V(w - 2, 2.5, 0.5), c * at(0, 13.4, -0.2), shop[3] == "flat" and accent or DARK, M.Metal)
	local fonts = { Enum.Font.GothamBlack, Enum.Font.Oswald, Enum.Font.Merriweather, Enum.Font.TitilliumWeb }
	words(sign, shop[1], shop[4] or WHITE, shop[5] or fonts[#shop[1] % #fonts + 1], nil, true)
	for _, y in { -1.3, 1.3 } do
		deco(parent, V(w - 1.8, 0.16, 0.8), c * at(0, 13.4 + y, -0.2), rgb(150, 150, 148), M.Metal)
	end
	for _, x in { -0.3, 0.3 } do -- little lamps that shine on the sign
		deco(parent, V(0.12, 0.12, 1.8), c * at(x * w, 15, -1.1), DARK, M.Metal)
		deco(parent, V(0.9, 0.35, 0.6), c * at(x * w, 14.9, -2) * CFrame.Angles(0.5, 0, 0), DARK, M.Metal)
	end
end

local function roofKit(parent, cf, w, d, h)
	for _ = 1, math.max(1, math.floor(w * d / 500)) do
		local c = cf * at(rng:NextNumber(-w / 2 + 5, w / 2 - 5), h, rng:NextNumber(-d / 2 + 5, d / 2 - 5))
		solid(parent, V(5, 3, 4), c * at(0, 1.9, 0), rgb(168, 168, 164), M.Metal)
		ghost(cyl(parent, 0.3, 2.6, c * at(0, 3.5, 0), DARK, M.Metal))
		for y = 1, 2.8, 0.45 do -- vents
			deco(parent, V(4.4, 0.16, 0.2), c * at(0, y, -2.05), rgb(96, 96, 96), M.Metal)
		end
		deco(parent, V(1.2, 1.2, 4), c * at(1, 0.9, 3.6), rgb(150, 150, 148), M.Metal)
		ghost(cyl(parent, 3.4, 0.6, c * at(-4.4, 1.7, 1), rgb(120, 118, 114), M.Metal))
	end
end

local function parapet(parent, cf, w, d, h, color, mat, tall)
	tall = tall or 2.4
	for i = 1, 4 do
		local c, len = side(cf, w, d, i)
		solid(parent, V(len, tall, 1), c * at(0, h + tall / 2, 0.5), color, mat)
		deco(parent, V(len + 0.8, 0.5, 1.6), c * at(0, h + tall, 0.35), CONCRETE, M.Concrete)
	end
end

local function fireEscape(parent, c, floors, gh, fh)
	local iron = rgb(46, 42, 42)
	for f = 1, floors do
		local y = gh + (f - 1) * fh + 1.2
		deco(parent, V(10, 0.25, 4), c * at(0, y, -2.2), iron, M.DiamondPlate).CastShadow = true
		deco(parent, V(10, 0.2, 0.2), c * at(0, y + 3, -4.1), iron, M.Metal)
		deco(parent, V(10, 0.2, 0.2), c * at(0, y + 1.6, -4.1), iron, M.Metal)
		for _, x in { -4.9, 0, 4.9 } do
			deco(parent, V(0.2, 3, 0.2), c * at(x, y + 1.5, -4.1), iron, M.Metal)
		end
		if f < floors then
			deco(parent, V(1.8, 0.2, 14), c * at(0, y + fh / 2, -3) * turn(pi / 2) * CFrame.Angles(1.0, 0, 0), iron, M.DiamondPlate)
		end
	end
end

--[[ st: wall, mat, trim, floors (above the ground floor), shops = { {name, color, "flat"?} },
     sides = which sides get windows, escape = side with a fire escape, entry = text over the door ]]
local function building(parent, cf, w, d, st)
	local m = model(parent, st.name or "Building")
	local gh, fh = st.gh or 15, 11
	local floors = st.floors or 0
	local h = gh + floors * fh
	solid(m, V(w, h, d), cf * at(0, h / 2, 0), st.wall, st.mat)
	deco(m, V(w + 0.5, 1.8, d + 0.5), cf * at(0, 0.9, 0), rgb(110, 106, 102), M.Concrete)
	if floors > 0 then
		deco(m, V(w + 0.9, 0.8, d + 0.9), cf * at(0, gh, 0), st.trim, M.Concrete)
		deco(m, V(w + 0.9, 0.9, d + 0.9), cf * at(0, h - 0.6, 0), st.trim, M.Concrete)
	end
	parapet(m, cf, w, d, h, st.wall, st.mat)
	roofKit(m, cf, w, d, h)
	if floors > 0 then -- a stepped cornice with brackets, corner stones and a drain pipe
		local c = side(cf, w, d, 1)
		deco(m, V(w + 1.6, 0.6, 1.6), c * at(0, h + 1.9, -0.3), st.trim, M.Concrete).CastShadow = true
		for x = -w / 2 + 1.5, w / 2 - 1.4, 2.7 do
			deco(m, V(0.7, 1.2, 1), c * at(x, h + 1, -0.3), st.trim, M.Concrete)
		end
		for _, x in { -1, 1 } do
			for y = gh + 1.6, h - 2, 2.6 do
				deco(m, V(1.7, 1.3, 0.5), c * at(x * (w / 2 - 0.85), y, 0), st.trim, M.Concrete)
			end
		end
		local b = side(cf, w, d, 2)
		ghost(cyl(m, h - 1, 0.5, b * at(w / 2 - 1.4, h / 2, -0.35), rgb(92, 90, 86), M.Metal))
	end

	for _, i in st.sides or { 1, 2, 3, 4 } do
		local c, len = side(cf, w, d, i)
		local front = i == 1
		local n = math.max(1, math.floor((len - 3) / (front and 7.4 or 9.5)))
		for f = 1, floors do
			for k = 1, n do
				local x = (k - (n + 1) / 2) * (len - 3) / n
				window(m, c * at(x, gh + (f - 1) * fh + 5.8, 0), 3.8, 5.6, st.trim, front)
				if front and rng:NextNumber() < 0.12 then
					prop(m, "WindowAC", c * at(x, gh + (f - 1) * fh + 3.1, -0.7))
				end
			end
		end
		if not front and not st.blank then
			for k = 1, math.max(1, math.floor(len / 22)) do
				local x = (k - (math.max(1, math.floor(len / 22)) + 1) / 2) * 20
				deco(m, V(4.4, 8, 0.4), c * at(x, 4, 0), rgb(86, 82, 78), M.Metal)
				local lamp = deco(m, V(1.2, 0.5, 0.9), c * at(x, 9, -0.3), DARK, M.Metal)
				local light = Instance.new("PointLight")
				light.Range, light.Brightness, light.Color, light.Enabled = 18, 0.6, rgb(255, 190, 120), false
				light.Parent = lamp
				tag(lamp, "StreetLamp")
			end
		end
	end

	local c = side(cf, w, d, 1)
	local shops = st.shops or {}
	for k, shop in shops do
		local sw = w / #shops
		shopfront(m, c * at((k - (#shops + 1) / 2) * sw, 0, 0), sw, shop)
	end
	if st.entry then
		door(m, c, st.trim, 5)
		deco(m, V(9, 0.6, 4), c * at(0, 10, -2), st.trim, M.Concrete).CastShadow = true
		words(deco(m, V(8, 1.4, 0.3), c * at(0, 11.1, -0.4), DARK, M.Metal), st.entry, rgb(240, 214, 150), Enum.Font.GothamBold, nil, true)
		local n = math.floor((w - 12) / 2 / 8)
		for k = 1, n do
			for _, s in { -1, 1 } do
				window(m, c * at(s * (k * 8 + 2), 6.5, 0), 4.4, 5.4, st.trim, true)
			end
		end
	end
	if st.escape then
		local e = side(cf, w, d, st.escape)
		fireEscape(m, e, floors, gh, fh)
	end
	return m
end

-- A bigger modern building with glass bands; only the sides you can see get detail.
local function tower(parent, cf, w, d, h, color, sides, glass)
	local m = model(parent, "Tower")
	solid(m, V(w, h, d), cf * at(0, h / 2, 0), color, M.Concrete)
	solid(m, V(w * 0.55, 8, d * 0.5), cf * at(0, h + 4, 0), color:Lerp(DARK, 0.25), M.Concrete)
	for _, i in sides do
		local c, len = side(cf, w, d, i)
		for x = -len / 2 + 2, len / 2 - 1.9, (len - 4) / 6 do -- fins running the full height
			deco(m, V(0.7, h - 15, 1.1), c * at(x, 12 + (h - 15) / 2, -0.2), color:Lerp(WHITE, 0.15), M.Concrete)
		end
		for y = 18, h - 7, 11 do
			deco(m, V(len - 4, 0.5, 0.9), c * at(0, y - 4, -0.1), color:Lerp(DARK, 0.3), M.Concrete)
			local pieces = 4
			for k = 1, pieces do
				local g = deco(m, V((len - 4) / pieces - 0.3, 7.6, 0.5), c * at((k - (pieces + 1) / 2) * (len - 4) / pieces, y, 0), glass or GLASS, M.Glass)
				g.Reflectance = 0.3
				if rng:NextNumber() < 0.45 then
					tag(g, "NightWindow")
				end
			end
		end
		deco(m, V(len + 0.6, 1.2, 1), c * at(0, 12.4, 0), color:Lerp(DARK, 0.4), M.Concrete)
		local lobby = deco(m, V(len - 10, 9, 0.5), c * at(0, 5.5, 0), rgb(48, 58, 66), M.Glass)
		tag(lobby, "NightWindow")
		for k = -2, 2 do
			deco(m, V(1.2, 11.5, 1), c * at(k * (len - 8) / 4, 5.8, -0.2), color, M.Concrete)
		end
	end
end

local function house(parent, cf, wall, roof, accent)
	local m = model(parent, "House")
	local stucco = M.Plaster
	-- yard
	solid(m, V(40, 0.3, 40), cf * at(0, 0.1, 0), rgb(98, 118, 62), M.Grass)
	solid(m, V(10, 0.36, 18), cf * at(12.5, 0.12, -11), rgb(150, 147, 140), M.Concrete)
	solid(m, V(4, 0.36, 10), cf * at(-6, 0.12, -15), rgb(150, 147, 140), M.Concrete)
	-- body
	local b = cf * at(-6, 0, 3)
	solid(m, V(24, 10, 20), b * at(0, 5, 0), wall, stucco)
	deco(m, V(24.4, 1.4, 20.4), b * at(0, 0.7, 0), rgb(120, 112, 104), M.Concrete)
	solid(m, V(26.5, 5, 11.6), b * at(0, 12.5, -5.8), roof, M.RoofShingles, "WedgePart")
	solid(m, V(26.5, 5, 11.6), b * at(0, 12.5, 5.8) * turn(pi), roof, M.RoofShingles, "WedgePart")
	deco(m, V(26.8, 0.5, 0.5), b * at(0, 10.1, -11.6), WHITE, M.SmoothPlastic)
	solid(m, V(2.4, 6, 2.4), b * at(7, 14.5, 4), rgb(240, 220, 210), M.Brick)
	-- garage
	solid(m, V(12, 9, 18), cf * at(12.5, 4.5, 7), wall, stucco)
	solid(m, V(13.4, 0.8, 19.6), cf * at(12.5, 9.4, 7), roof, M.RoofShingles)
	deco(m, V(9.6, 7.4, 0.4), cf * at(12.5, 3.8, -2.1), WHITE, M.Metal)
	for y = 1.8, 6, 1.9 do
		deco(m, V(9.6, 0.15, 0.5), cf * at(12.5, y, -2.15), rgb(170, 168, 162), M.Metal)
	end
	-- porch
	local f = b * at(0, 0, -10)
	solid(m, V(13, 0.9, 5.4), f * at(0, 0.45, -2.7), rgb(140, 134, 126), M.Concrete)
	solid(m, V(6, 0.45, 1.6), f * at(0, 0.3, -6.1), rgb(140, 134, 126), M.Concrete)
	solid(m, V(13.6, 0.6, 6), f * at(0, 9.3, -2.8), roof, M.RoofShingles)
	for _, x in { -6, 6 } do
		solid(m, V(0.8, 8.2, 0.8), f * at(x, 5, -5), WHITE, M.Wood)
	end
	door(m, f * at(0, 0.9, 0), accent)
	local porchLight = deco(m, V(0.6, 0.9, 0.5), f * at(3, 7, -0.4), rgb(232, 222, 190), M.Glass)
	tag(porchLight, "NightNeon")
	window(m, f * at(-8.6, 5.6, 0), 4.2, 4.4, WHITE, true)
	window(m, f * at(8.6, 5.6, 0), 4.2, 4.4, WHITE, true)
	for _, x in { -11.5, -5.9 } do
		deco(m, V(0.9, 4.8, 0.5), f * at(x, 5.6, -0.1), accent, M.Wood)
	end
	local l = side(b, 24, 20, 3)
	window(m, l * at(-4, 5.6, 0), 3.6, 4, WHITE, true)
	window(m, l * at(5, 5.6, 0), 3.6, 4, WHITE, true)
	local back = side(b, 24, 20, 2)
	window(m, back * at(4, 5.6, 0), 4, 4, WHITE, true)
	door(m, back * at(-5, 0, 0), rgb(120, 96, 70))
	-- garden
	for _, x in { -15, -11.5, 1, 4.5 } do
		local s = rng:NextNumber(1.8, 2.8)
		prop(m, "Bush", cf * at(x, 0, -9.6) * turn(s * 9), s / 3)
	end
	local y = cf.Position
	local function p(x, z)
		return (cf * at(x, 0, z)).Position
	end
	lowWall(m, p(-20, -19.6), p(-8.4, -19.6), 2.4, wall, stucco)
	lowWall(m, p(-3.6, -19.6), p(7, -19.6), 2.4, wall, stucco)
	fence(m, p(-20, -19.6), p(-20, 20), 5)
	fence(m, p(-20, 20), p(20, 20), 5)
	local box = model(m, "Mailbox")
	deco(box, V(0.3, 3, 0.3), cf * at(7.6, 1.5, -19.6), WOOD, M.Wood)
	deco(box, V(0.9, 0.9, 1.6), cf * at(7.6, 3.3, -19.6), rgb(52, 56, 64), M.Metal)
	for i, c in { rgb(44, 78, 120), rgb(52, 92, 58) } do
		solid(m, V(1.9, 3.2, 1.9), cf * at(4.6 + i * 2.1 - 2.1, 1.6, -0.5), c, M.Plastic)
	end
	return y
end

local function container(parent, cf, color)
	local m = model(parent, "Container")
	solid(m, V(7.7, 8.5, 19.8), cf * at(0, 4.25, 0), color:Lerp(DARK, 0.25), M.Metal)
	for z = -8.8, 8.8, 1.1 do
		deco(m, V(8, 7.5, 0.6), cf * at(0, 4.25, z), color, M.Metal)
	end
	for _, y in { 0.25, 8.35 } do
		deco(m, V(8.1, 0.5, 20.1), cf * at(0, y, 0), color, M.Metal)
	end
	for _, x in { -1.2, 1.2 } do
		deco(m, V(0.2, 7.8, 0.3), cf * at(x, 4.2, -10.1), STEEL, M.Metal)
	end
end

local function crate(parent, cf, s)
	solid(parent, V(s, s, s), cf * at(0, s / 2, 0), rgb(156, 116, 72), M.WoodPlanks)
	for _, y in { 0.15, s - 0.15 } do
		deco(parent, V(s + 0.2, 0.35, s + 0.2), cf * at(0, y, 0), rgb(116, 84, 50), M.Wood)
	end
end

local function truck(parent, cf, color, text)
	local m = model(parent, "BoxTruck")
	prop(m, "BoxTruck", cf, nil, true)
	for _, x in { -4.6, 4.6 } do
		local s = deco(m, V(10, 3.2, 0.1), cf * at(x, 7.4, 3) * turn(x > 0 and -pi / 2 or pi / 2), WHITE, M.SmoothPlastic)
		s.Transparency = 1
		words(s, text, color, Enum.Font.Oswald)
	end
end

-- Ground, roads and sidewalks -------------------------------------------------------
local function eachBlock(fn)
	for ix = -1, 1 do
		for iz = -1, 1 do
			fn(ix * 140, iz * 140, ix, iz)
		end
	end
end

function B.roads()
	return stage("Roads", function(f)
		solid(f, V(676, 4, 676), at(0, -2, 0), rgb(126, 126, 130), M.Asphalt).Name = "Asphalt"
		solid(f, V(2000, 4, 2000), at(0, -2.3, 0), rgb(142, 122, 92), M.Ground).Name = "Desert"
		local yellow, white = rgb(206, 166, 52), rgb(206, 206, 200)
		local spans = { { -338, -228 }, { -192, -88 }, { -52, 52 }, { 88, 192 }, { 228, 338 } }

		for _, vertical in { true, false } do
			local function put(along, across, long, wide, color)
				if vertical then
					deco(f, V(wide, 0.06, long), at(across, 0.03, along), color, M.Concrete)
				else
					deco(f, V(long, 0.06, wide), at(along, 0.03, across), color, M.Concrete)
				end
			end
			for _, road in ROADS do
				for s, span in spans do
					local mid, len = (span[1] + span[2]) / 2, span[2] - span[1]
					put(mid, road - 0.4, len - 16, 0.35, yellow)
					put(mid, road + 0.4, len - 16, 0.35, yellow)
					for _, e in { -9.2, 9.2 } do -- parking lane
						put(mid, road + e, len - 16, 0.25, white)
					end
					-- crosswalks at both ends (not at the edge of the map)
					for _, edge in { { span[1], 1, s > 1 }, { span[2], -1, s < 5 } } do
						if edge[3] then
							for k = -3, 3 do
								put(edge[1] + edge[2] * 3.2, road + k * 4.8, 5, 2.2, white)
							end
							put(edge[1] + edge[2] * 7.2, road - edge[2] * (vertical and -9 or 9), 0.9, 16, white)
						end
					end
				end
			end
		end
		-- manholes, patched asphalt and oil stains
		for _ = 1, 46 do
			local road = ROADS[rng:NextInteger(2, 3)]
			local a, b = road + rng:NextNumber(-15, 15), rng:NextNumber(-230, 230)
			local x, z = a, b
			if rng:NextNumber() < 0.5 then
				x, z = b, a
			end
			if rng:NextNumber() < 0.35 then
				ghost(cyl(f, 0.04, 2.6, at(x, 0.05, z), rgb(72, 70, 68), M.DiamondPlate))
			else
				deco(f, V(rng:NextNumber(4, 12), 0.03, rng:NextNumber(3, 8)), at(x, 0.018, z), rgb(112, 112, 116), M.Asphalt)
			end
		end
		-- raised blocks with a light curb and joints in the sidewalk
		for ix = -2, 2 do
			for iz = -2, 2 do
				local c = at(ix * 140, 0, iz * 140)
				local inner = math.abs(ix) < 2 and math.abs(iz) < 2
				local m = model(f, "Block")
				solid(m, V(102.8, CURB, 102.8), c * at(0, CURB / 2, 0), rgb(148, 145, 139), M.Concrete)
				for i = 1, 4 do
					local s = c * turn(i * pi / 2)
					solid(m, V(104, CURB + 0.02, 0.9), s * at(0, CURB / 2, -51.6), rgb(178, 175, 168), M.Concrete)
					if inner then
						for k = -5, 5 do
							deco(m, V(0.14, 0.04, 9.2), s * at(k * 8.5, CURB + 0.01, -46.6), rgb(112, 109, 104), M.Concrete)
						end
					end
				end
			end
		end
	end)
end

function B.street()
	return stage("Street", function(f)
		eachBlock(function(bx, bz, ix, iz)
			for i = 1, 4 do
				local s = at(bx, CURB, bz) * turn(i * pi / 2)
				for _, x in { -27, 27 } do
					streetLamp(f, s * at(x, 0, -50))
				end
				for _, x in { -38, 0, 38 } do
					if rng:NextNumber() < 0.62 then
						local c = s * at(x, 0, -49.4)
						deco(f, V(3.4, 0.08, 3.4), c, rgb(94, 74, 54), M.Ground)
						if rng:NextNumber() < (iz == 0 and 0.5 or 0.22) then
							plantedTree(f, c, "StreetTree", rng:NextNumber(0.85, 1.1))
						else
							palm(f, c, rng:NextNumber(22, 34))
						end
					end
				end
				local pick = rng:NextInteger(1, 4)
				if pick == 1 then
					hydrant(f, s * at(12, 0, -49.6))
				elseif pick == 2 then
					trashCan(f, s * at(-12, 0, -49.4))
				elseif pick == 3 then
					bench(f, s * at(-9, 0, -49) * turn(pi))
					trashCan(f, s * at(-14, 0, -49.4))
				end
				-- parked cars
				for _, x in { -33, -10, 12, 34 } do
					if rng:NextNumber() < 0.42 then
						local way = rng:NextNumber() < 0.85 and pi / 2 or -pi / 2
						car(f, at(0, -CURB, 0) * s * at(x + rng:NextNumber(-2, 2), 0, -56.2) * turn(way))
					end
				end
			end
		end)
		busStop(f, at(-60, CURB, 0) * at(-29.5, 0, -8) * turn(-pi / 2))
		busStop(f, at(89.5, CURB, 8) * turn(pi / 2))

		for i, x in ROADS do
			for j, z in ROADS do
				local c = at(x, CURB, z)
				if math.abs(x) < 100 and math.abs(z) < 100 then
					for k = 0, 3 do
						trafficLight(f, c * turn(k * pi / 2) * at(-19.4, 0, 19.4), k % 2 == 1)
					end
				end
				local sx, sz = x < 0 and 1 or -1, z < 0 and 1 or -1
				streetSign(f, c * at(sx * 21.5, 0, sz * 21.5), V_NAMES[i], H_NAMES[j])
			end
		end
	end)
end

-- The nine playable blocks ------------------------------------------------------------
local function ground(f, c, color, mat)
	solid(f, V(84, 0.1, 84), c * at(0, 0.02, 0), color, mat)
end

local BRICKS = { rgb(255, 232, 220), rgb(222, 206, 200), rgb(255, 244, 222), rgb(206, 196, 194) } -- tints over the brick texture

function B.blockNorth() -- brick shops and apartments with the Calle Ceniza alley
	return stage("N_CalleCeniza", function(f)
		local c = at(0, CURB, -140)
		ground(f, c, rgb(142, 140, 138), M.Asphalt)
		building(f, c * at(-28.2, 0, 26) * SOUTH, 27.6, 32, { name = "Pawn", wall = BRICKS[1], mat = M.Brick, trim = rgb(206, 194, 170), floors = 3, escape = 2,
			sides = { 1, 2, 4 }, shops = { { "LUCKY DEVIL PAWN", rgb(146, 38, 38) } } })
		building(f, c * at(0, 0, 26) * SOUTH, 27.6, 32, { name = "Panaderia", wall = rgb(196, 170, 132), mat = M.Plaster, trim = rgb(126, 66, 48), floors = 1,
			sides = { 1, 2 }, shops = { { "PANADERIA SOL", rgb(206, 128, 44) } } })
		building(f, c * at(28.2, 0, 26) * SOUTH, 27.6, 32, { name = "Records", wall = BRICKS[2], mat = M.Brick, trim = rgb(190, 184, 172), floors = 4, escape = 2,
			sides = { 1, 2, 3 }, shops = { { "VINYL SAINTS RECORDS", rgb(62, 44, 106) } } })
		building(f, c * at(-28.2, 0, -26), 27.6, 32, { name = "Barber", wall = rgb(154, 162, 150), mat = M.Plaster, trim = rgb(70, 74, 72), floors = 2,
			sides = { 1, 2, 3 }, shops = { { "FADE KINGS BARBER", rgb(34, 70, 128) } } })
		building(f, c * at(0, 0, -26), 27.6, 32, { name = "Ceniza", wall = BRICKS[3], mat = M.Brick, trim = rgb(214, 202, 178), floors = 4, escape = 2,
			sides = { 1, 2 }, entry = "1187 CALLE CENIZA" })
		building(f, c * at(28.2, 0, -26), 27.6, 32, { name = "Laundry", wall = rgb(176, 120, 96), mat = M.Plaster, trim = rgb(226, 214, 190), floors = 2,
			sides = { 1, 2, 4 }, shops = { { "SUDS & DUDS LAUNDRY", rgb(40, 124, 132) } } })
		dumpster(f, c * at(-22, 0, 6.6))
		dumpster(f, c * at(24, 0, -6.6) * turn(pi), rgb(44, 62, 96))
		crate(f, c * at(13, 0, 7.5) * turn(0.3), 3)
		crate(f, c * at(-6, 0, -7.6) * turn(0.1), 2.6)
		graffiti(f, c * at(-2, 6, 9.7), 13, 5, "DEVILS", rgb(190, 44, 44))
		graffiti(f, c * at(30, 6, 9.7), 11, 4, "no snitchin", rgb(60, 120, 180))
		graffiti(f, c * at(-27, 5, -9.7) * turn(pi), 14, 6, "FLATS 4 LIFE", rgb(220, 170, 50))
		for _, x in { -20, 16 } do
			wire(f, (c * at(x, 24, -10)).Position, (c * at(x + 5, 23, 10)).Position)
		end
	end)
end

function B.blockNorthEast() -- big apartment blocks with Ash Alley between them
	return stage("NE_AshAlley", function(f)
		local c = at(140, CURB, -140)
		ground(f, c, rgb(142, 140, 138), M.Asphalt)
		building(f, c * at(-25.5, 0, 0) * WEST, 84, 33, { name = "DiabloArms", wall = rgb(188, 176, 156), mat = M.Plaster, trim = rgb(106, 60, 48), floors = 4, escape = 2,
			shops = { { "EL GALLO MARKET", rgb(170, 48, 36) }, { "CROWN NAILS", rgb(166, 70, 116) }, { "SMOKEY'S BBQ", rgb(90, 50, 32) }, { "CHECKS CASHED", rgb(40, 110, 62) } } })
		building(f, c * at(25.5, 0, -22) * EAST, 40, 33, { name = "AshTowerA", wall = rgb(150, 146, 140), mat = M.Concrete, trim = rgb(80, 84, 90), floors = 6, entry = "PALMERA COURT" })
		building(f, c * at(25.5, 0, 21) * EAST, 42, 33, { name = "AshTowerB", wall = BRICKS[4], mat = M.Brick, trim = rgb(206, 196, 176), floors = 3, escape = 2, entry = "42 ASH ST" })
		dumpster(f, c * at(-5.6, 0, 12) * turn(pi / 2))
		dumpster(f, c * at(5.8, 0, -24) * turn(-pi / 2), rgb(96, 66, 40))
		crate(f, c * at(6.6, 0, 8), 3)
		crate(f, c * at(6.8, 3, 8) * turn(0.5), 2.2)
		graffiti(f, c * at(-8.7, 6, -18) * turn(-pi / 2), 15, 6, "ASH ALLEY", rgb(150, 70, 190))
		graffiti(f, c * at(8.7, 6, 22) * turn(pi / 2), 12, 5, "RIP TITO", rgb(230, 230, 230))
	end)
end

function B.blockNorthWest() -- the warehouse where the box job starts
	return stage("NW_Warehouse", function(f)
		local c = at(-140, CURB, -140)
		ground(f, c, rgb(158, 154, 148), M.Asphalt)
		local w = c * at(-8, 0, -6) * SOUTH
		local metal = rgb(122, 132, 138)
		solid(f, V(60, 24, 42), w * at(0, 12, 0), metal, M.Metal)
		deco(f, V(60.4, 4, 42.4), w * at(0, 2, 0), rgb(134, 130, 122), M.Concrete)
		for i = 1, 4 do
			local s, len = side(w, 60, 42, i)
			for x = -len / 2 + 1.5, len / 2 - 1, 4 do
				deco(f, V(0.5, 20, 0.4), s * at(x, 14, 0), metal:Lerp(WHITE, 0.12), M.Metal)
			end
			for x = -len / 2 + 8, len / 2 - 7, 10 do
				window(f, s * at(x, 20, 0), 7, 2.6, DARK)
			end
		end
		solid(f, V(62, 5, 22), w * at(0, 26.5, -11), rgb(104, 92, 84), M.Metal, "WedgePart")
		solid(f, V(62, 5, 22), w * at(0, 26.5, 11) * turn(pi), rgb(104, 92, 84), M.Metal, "WedgePart")
		local front = side(w, 60, 42, 1)
		for i, x in { -18, 0, 18 } do
			deco(f, V(13, 12, 0.5), front * at(x, 6.2, -0.1), rgb(60, 62, 66), M.Metal)
			for y = 1.4, 11, 1.6 do
				deco(f, V(12, 0.2, 0.7), front * at(x, y, -0.15), rgb(150, 152, 152), M.Metal)
			end
			deco(f, V(12, 11.4, 0.6), front * at(x, 6, -0.1), rgb(176, 174, 168), M.Metal)
			words(deco(f, V(3, 2.4, 0.2), front * at(x, 14, -0.4), rgb(222, 176, 40), M.Metal), tostring(i), DARK)
		end
		words(deco(f, V(34, 4, 0.4), front * at(0, 17.2, -0.3), rgb(40, 44, 52), M.Metal), "RUST ST WAREHOUSE", rgb(240, 190, 70), Enum.Font.GothamBlack, nil, true)
		truck(f, c * at(-26, 0, 30) * turn(0), rgb(156, 44, 36), "DIABLO FREIGHT")
		container(f, c * at(34, 0, -28), rgb(148, 62, 44))
		container(f, c * at(34, 8.5, -27) * turn(0.04), rgb(46, 92, 122))
		container(f, c * at(34, 0, -4), rgb(186, 146, 50))
		car(f, c * at(0, 0, 33) * turn(pi), rgb(120, 124, 130))
		local function p(x, z)
			return (c * at(x, 0, z)).Position
		end
		fence(f, p(-42, 42), p(8, 42), 8)
		fence(f, p(42, -42), p(42, 12), 8)
		fence(f, p(-20, -42), p(42, -42), 8)
		-- pickup corner: crates on a pallet under a work light
		crate(f, c * at(36, 0, 31) * turn(0.15), 3.6)
		crate(f, c * at(31.5, 0, 34) * turn(-0.2), 3)
		crate(f, c * at(36.2, 3.6, 31) * turn(0.5), 2.6)
		solid(f, V(7, 0.4, 7), c * at(38, 0.2, 38), rgb(130, 98, 62), M.WoodPlanks)
		local sign = model(f, "JobSign")
		for _, x in { -3.6, 3.6 } do
			deco(sign, V(0.4, 8, 0.4), c * at(29, 4, 41) * SOUTH * at(x, 0, 0), WOOD, M.Wood)
		end
		local board = deco(sign, V(8.6, 3.6, 0.3), c * at(29, 6.6, 41.3) * SOUTH, rgb(226, 178, 48), M.Metal)
		words(board, "BOX RUNS\n$50 CASH", DARK)
		words(board, "BOX RUNS\n$50 CASH", DARK, nil, Enum.NormalId.Back)
		dumpster(f, c * at(16, 0, -34) * turn(pi), rgb(86, 88, 92))
		graffiti(f, side(w, 60, 42, 2) * at(12, 8, -0.5), 18, 8, "RUST BOYZ", rgb(210, 90, 40))
	end)
end

local HOUSES = {
	{ rgb(222, 196, 156), rgb(124, 62, 48), rgb(42, 88, 108) },
	{ rgb(158, 186, 180), rgb(82, 78, 78), rgb(140, 52, 44) },
	{ rgb(226, 178, 152), rgb(98, 68, 56), rgb(60, 84, 60) },
	{ rgb(212, 206, 190), rgb(108, 54, 44), rgb(52, 60, 100) },
	{ rgb(230, 206, 128), rgb(90, 84, 80), rgb(120, 62, 40) },
	{ rgb(172, 178, 200), rgb(72, 72, 82), rgb(140, 40, 60) },
	{ rgb(196, 150, 120), rgb(116, 60, 46), rgb(36, 72, 70) },
	{ rgb(186, 202, 160), rgb(86, 70, 60), rgb(110, 48, 40) },
}

local function houses(name, x, first)
	return stage(name, function(f)
		local c = at(x, CURB, 0)
		ground(f, c, rgb(120, 108, 76), M.Ground)
		local i = first
		for _, z in { -21, 21 } do
			for _, s in { -1, 1 } do
				local h = HOUSES[i]
				local spot = c * at(s * 21, 0, z) * (s < 0 and WEST or EAST)
				house(f, spot, h[1], h[2], h[3])
				if i % 2 == 0 then
					car(f, spot * at(12.5, 0.3, -11) * turn(pi))
				end
				i += 1
			end
		end
		-- power lines along the outside street, with shoes on the wire
		local px = x < 0 and -50 or 50
		local poles = {}
		for _, z in { -46, 0, 46 } do
			powerPole(f, c * at(px, 0, z))
			table.insert(poles, c * at(px, 29.8, z))
		end
		for k = 1, 2 do
			for _, o in { -3.5, 0, 3.5 } do
				local low = wire(f, (poles[k] * at(o, 0, 0)).Position, (poles[k + 1] * at(o, 0, 0)).Position)
				if k == 1 and o == 0 then
					for _, dz in { -0.5, 0.5 } do
						deco(f, V(0.08, 2, 0.08), CFrame.new(low + V(0, -1, dz)), WHITE, M.Fabric)
						deco(f, V(0.7, 0.7, 1.6), CFrame.new(low + V(0, -2.2, dz * 1.4)) * CFrame.Angles(0.6, 0, 0), rgb(190, 40, 40), M.Fabric)
					end
				end
			end
		end
	end)
end

function B.blockWest()
	return houses("W_Houses", -140, 1)
end
function B.blockEast()
	return houses("E_Houses", 140, 5)
end

function B.blockCenter() -- strip mall with the ATM in the middle
	return stage("C_FlatsPlaza", function(f)
		local c = at(0, CURB, 0)
		ground(f, c, rgb(136, 136, 138), M.Asphalt)
		building(f, c * at(13, 0, -29) * SOUTH, 58, 26, { name = "PlazaNorth", wall = rgb(214, 190, 152), mat = M.Plaster, trim = rgb(150, 84, 58), blank = true, gh = 17,
			shops = { { "DIABLO LIQUOR", rgb(156, 34, 34), "flat" }, { "TACOS EL REY", rgb(214, 120, 34), "flat" }, { "KWIK PHONES", rgb(34, 96, 148), "flat" } } })
		building(f, c * at(-29, 0, 21) * EAST, 42, 26, { name = "PlazaWest", wall = rgb(214, 190, 152), mat = M.Plaster, trim = rgb(150, 84, 58), blank = true, gh = 17,
			shops = { { "FLATS DONUTS", rgb(196, 88, 128), "flat" }, { "7TH ST SMOGS", rgb(52, 112, 70), "flat" } } })
		-- walkway in front of the shops, and tiled roofs
		solid(f, V(58, 0.4, 5), c * at(13, 0.2, -13.6), rgb(158, 154, 146), M.Concrete)
		solid(f, V(5, 0.4, 42), c * at(-13.6, 0.2, 21), rgb(158, 154, 146), M.Concrete)
		deco(f, V(58.6, 2.4, 4.4), c * at(13, 18.2, -14.1) * SOUTH, rgb(158, 78, 52), M.ClayRoofTiles, "WedgePart").CastShadow = true
		deco(f, V(42.6, 2.4, 4.4), c * at(-14.1, 18.2, 21) * EAST, rgb(158, 78, 52), M.ClayRoofTiles, "WedgePart").CastShadow = true
		-- parking lot
		for i = 0, 5 do
			deco(f, V(0.3, 0.05, 16), c * at(6 + i * 7.4, 0.1, 33), rgb(206, 206, 200), M.Concrete)
		end
		for i = 0, 4 do
			deco(f, V(5, 0.5, 0.8), c * at(9.7 + i * 7.4, 0.3, 40), CONCRETE, M.Concrete)
			if i == 1 or i == 4 then
				car(f, c * at(9.7 + i * 7.4, 0, 32.5) * turn(i == 1 and pi or 0))
			end
		end
		local sign = model(f, "PlazaSign")
		solid(sign, V(1.4, 18, 1.4), c * at(39, 9, 8), rgb(150, 84, 58), M.Metal)
		local board = deco(sign, V(1, 8, 13), c * at(39, 20, 8), rgb(150, 34, 34), M.Metal)
		words(board, "FLATS\nPLAZA", rgb(255, 214, 120), nil, Enum.NormalId.Left, true)
		words(board, "FLATS\nPLAZA", rgb(255, 214, 120), nil, Enum.NormalId.Right, true)
		-- ATM kiosk (the ATM itself is the part named "ATM" in Workspace)
		local k = model(f, "ATMKiosk")
		local lot = c
		c = c * SOUTH -- it faces the parking lot
		solid(k, V(9, 0.3, 8), c * at(0, 0.15, 0), rgb(170, 166, 158), M.Concrete)
		solid(k, V(5, 9.4, 1), c * at(0, 4.7, 1.8), rgb(44, 50, 58), M.Metal)
		solid(k, V(8, 0.5, 7), c * at(0, 9.6, -0.6), rgb(32, 112, 72), M.Metal)
		local strip = deco(k, V(5, 0.15, 1), c * at(0, 9.28, -1.6), rgb(236, 240, 232), M.Glass)
		local light = Instance.new("PointLight")
		light.Range, light.Brightness, light.Color, light.Enabled = 18, 1.4, rgb(220, 255, 232), false
		light.Parent = strip
		tag(strip, "NightNeon")
		for _, r in { 0, pi } do
			words(deco(k, V(7, 1.6, 0.3), c * turn(r) * at(0, 10.7, r == 0 and -3.6 or -2.4), rgb(32, 112, 72), M.Metal), "ATM  24 HR", WHITE, nil, nil, true)
		end
		c = lot
		for _, s in { { -32, -32 }, { 34, -6 } } do
			solid(f, V(5, 1, 5), c * at(s[1], 0.5, s[2]), CONCRETE, M.Concrete)
			plantedTree(f, c * at(s[1], 0.9, s[2]), "FeatherPalm", 0.95)
		end
		bench(f, c * at(-27, 0, -24))
		bench(f, c * at(-36, 0, -24))
		dumpster(f, c * at(-37, 0, -3) * turn(0.05))
	end)
end

function B.blockSouthWest() -- 900 Flats Ave and a motel, with a lot behind them
	return stage("SW_FlatsAve", function(f)
		local c = at(-140, CURB, 140)
		ground(f, c, rgb(144, 142, 140), M.Asphalt)
		building(f, c * at(26, 0, 0) * EAST, 84, 32, { name = "FlatsAve900", wall = rgb(206, 160, 140), mat = M.Plaster, trim = rgb(232, 224, 206), floors = 2, escape = 2, entry = "900 FLATS AVE" })
		-- motel: two floors of doors along a walkway
		local m = model(f, "Motel")
		local b = c * at(-28, 0, 0) * WEST
		local wall = rgb(118, 172, 170)
		solid(m, V(84, 22, 22), b * at(0, 11, 3), wall, M.Plaster)
		parapet(m, b * at(0, 0, 3), 84, 22, 22, wall, M.Plaster, 1.6)
		solid(m, V(84, 0.6, 6), b * at(0, 11, -11), rgb(206, 202, 192), M.Concrete)
		solid(m, V(84, 0.6, 7), b * at(0, 22, -11), rgb(206, 202, 192), M.Concrete)
		deco(m, V(84, 0.25, 0.25), b * at(0, 14.4, -13.8), DARK, M.Metal)
		deco(m, V(84, 0.25, 0.25), b * at(0, 12.9, -13.8), DARK, M.Metal)
		for x = -42, 42, 12 do
			solid(m, V(0.5, 22, 0.5), b * at(x, 11, -13.8), DARK, M.Metal)
		end
		for k = 1, 7 do
			local x = (k - 4) * 12
			for _, y in { 0, 11.3 } do
				door(m, b * at(x - 2.5, y, -8), rgb(196, 92, 52))
				window(m, b * at(x + 3, y + 4.8, -8), 4.2, 4, WHITE)
			end
		end
		local back = b * turn(pi) * at(0, 0, -14)
		for k = 1, 6 do
			for _, y in { 6, 16.5 } do
				window(m, back * at((k - 3.5) * 13, y, 0), 3.4, 3.4, WHITE)
			end
		end
		solid(m, V(1, 22, 1), c * at(-44, 11, 36), STEEL, M.Metal)
		local neon = deco(m, V(1.2, 9, 12), c * at(-44, 25, 36), rgb(34, 34, 60), M.Metal)
		for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
			words(neon, "PALM\nMOTEL", rgb(255, 92, 150), Enum.Font.Bangers, face, true)
		end
		-- the lot behind 900 Flats Ave
		car(f, c * at(-8, 0, -20) * turn(0.06))
		car(f, c * at(-8, 0, 30) * turn(pi))
		dumpster(f, c * at(6, 0, -6) * turn(-pi / 2))
		dumpster(f, c * at(6, 0, 18) * turn(-pi / 2), rgb(44, 62, 96))
		crate(f, c * at(6.5, 0, 26) * turn(0.2), 3)
		graffiti(f, c * at(9.7, 6, -26) * turn(pi / 2), 14, 6, "900 BLOCK", rgb(60, 140, 90))
		graffiti(f, c * at(-13.8, 3, 8) * turn(-pi / 2), 8, 3, "keep out", rgb(200, 50, 50))
	end)
end

function B.blockSouth() -- gas station and a basketball court
	return stage("S_GasAndCourt", function(f)
		local c = at(0, CURB, 140)
		ground(f, c, rgb(104, 102, 98), M.Concrete)
		local g = model(f, "GasStation")
		local red = rgb(190, 44, 38)
		solid(g, V(42, 2.6, 24), c * at(-14, 17, -27), WHITE, M.Metal)
		deco(g, V(42.4, 1, 24.4), c * at(-14, 17, -27), red, M.Metal)
		for _, x in { -28, 0 } do
			solid(g, V(5, 0.7, 14), c * at(x, 0.35, -27), CONCRETE, M.Concrete)
			for _, z in { -32.5, -21.5 } do
				solid(g, V(1.2, 16, 1.2), c * at(x, 8, z), WHITE, M.Metal)
			end
			for _, z in { -29.5, -24.5 } do
				solid(g, V(2, 6, 3), c * at(x, 3.7, z), red, M.Metal)
				for _, s in { -1, 1 } do
					deco(g, V(0.2, 1.8, 2.2), c * at(x + s * 1.02, 5.2, z), rgb(30, 34, 38), M.Glass)
					deco(g, V(0.3, 1.2, 0.5), c * at(x + s * 1.1, 3.4, z), DARK, M.Metal)
				end
			end
			local lamp = deco(g, V(4, 0.2, 12), c * at(x, 15.65, -27), rgb(236, 238, 232), M.Glass)
			local light = Instance.new("SpotLight")
			light.Face, light.Angle, light.Range = Enum.NormalId.Bottom, 140, 30
			light.Brightness, light.Color, light.Enabled = 2, rgb(236, 244, 255), false
			light.Parent = lamp
			tag(lamp, "NightNeon")
		end
		words(deco(g, V(18, 2.2, 0.3), c * at(-14, 17.1, -39.3), red, M.Metal), "EL DIABLO GAS", WHITE, nil, nil, true)
		building(f, c * at(29, 0, -25) * WEST, 34, 22, { name = "GasMart", wall = rgb(226, 222, 212), mat = M.Plaster, trim = red, blank = true,
			shops = { { "DIABLO MART", red, "flat" } } })
		solid(g, V(1, 16, 1), c * at(-39, 8, -39), STEEL, M.Metal)
		local price = deco(g, V(8, 9, 1), c * at(-38, 16, -39) * turn(0.6), rgb(30, 32, 38), M.Metal)
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			words(price, "REG 5.49\nMID 5.79\nDSL 6.19", rgb(255, 190, 70), Enum.Font.RobotoMono, face, true)
		end
		-- basketball court
		local k = c * at(0, 0.1, 19)
		solid(f, V(80, 0.1, 42), k, rgb(58, 92, 78), M.Concrete)
		solid(f, V(66, 0.12, 34), k * at(0, 0.01, 0), rgb(156, 78, 56), M.Concrete)
		local function line(x, z, sx, sz)
			deco(f, V(sx, 0.04, sz), k * at(x, 0.09, z), WHITE, M.SmoothPlastic)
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
			for a = 0, 7 do
				deco(hoop, V(0.75, 0.12, 0.12), h * at(0, 10.4, -4.6) * turn(a * pi / 4) * at(0, 0, -0.85), rgb(220, 92, 34), M.Metal)
			end
		end
		local function p(x, z)
			return (c * at(x, 0, z)).Position
		end
		fence(f, p(-41.5, 41.5), p(41.5, 41.5), 10)
		fence(f, p(-41.5, -1), p(-41.5, 41.5), 10)
		fence(f, p(41.5, -1), p(41.5, 41.5), 10)
		fence(f, p(-41.5, -1), p(-8, -1), 10)
		fence(f, p(8, -1), p(41.5, -1), 10)
		for _, x in { -20, 20 } do
			bench(f, c * at(x, 0, 39) )
		end
	end)
end

function B.blockSouthEast() -- Diablo Freight: where boxes get delivered
	return stage("SE_DiabloFreight", function(f)
		local c = at(140, CURB, 140)
		ground(f, c, rgb(158, 154, 148), M.Asphalt)
		local w = c * at(10, 0, 14)
		local wall = rgb(178, 158, 132)
		solid(f, V(60, 22, 50), w * at(0, 11, 0), wall, M.Concrete)
		parapet(f, w, 60, 50, 22, wall, M.Concrete)
		roofKit(f, w, 60, 50, 22)
		deco(f, V(60.4, 3, 50.4), w * at(0, 18, 0), rgb(150, 44, 36), M.Concrete)
		for i = 2, 4 do
			local s, len = side(w, 60, 50, i)
			for x = -len / 2 + 8, len / 2 - 7, 11 do
				window(f, s * at(x, 13, 0), 6, 3, DARK)
			end
		end
		local front = side(w, 60, 50, 1)
		solid(f, V(60, 3.4, 8), front * at(0, 1.7, -4), rgb(140, 136, 130), M.Concrete)
		deco(f, V(60, 0.7, 0.3), front * at(0, 3, -8.1), rgb(222, 176, 40), M.Metal)
		for i, x in { -18, 0, 18 } do
			deco(f, V(11, 11, 0.5), front * at(x, 8.9, -0.1), rgb(84, 88, 94), M.Metal)
			for y = 4.6, 13.6, 1.6 do
				deco(f, V(11, 0.2, 0.7), front * at(x, y, -0.15), rgb(130, 134, 138), M.Metal)
			end
			for _, e in { -4, 4 } do
				deco(f, V(1, 2, 0.8), front * at(x + e, 2, -8.3), rgb(26, 26, 28), M.Rubber)
			end
			words(deco(f, V(2.4, 2, 0.2), front * at(x, 15.4, -0.4), WHITE, M.Metal), "D" .. i, DARK)
		end
		solid(f, V(60, 0.6, 9), front * at(0, 16.2, -4.5), rgb(150, 44, 36), M.Metal)
		words(deco(f, V(34, 3.6, 0.4), front * at(0, 20, -0.7), rgb(40, 44, 52), M.Metal), "DIABLO FREIGHT", rgb(240, 190, 70), nil, nil, true)
		for i = 0, 4 do -- steps up to the dock
			solid(f, V(5, 3.4 - i * 0.68, 1.4), front * at(-32.6, (3.4 - i * 0.68) / 2, -1 - i * 1.4), CONCRETE, M.Concrete)
		end
		truck(f, c * at(28, 0, -32) * turn(0), rgb(40, 76, 130), "DIABLO FREIGHT")
		-- drop-off corner
		solid(f, V(8, 0.4, 8), c * at(-38, 0.2, -38), rgb(222, 176, 40), M.DiamondPlate)
		crate(f, c * at(-31, 0, -37) * turn(0.2), 3.4)
		crate(f, c * at(-37, 0, -30) * turn(-0.15), 3)
		crate(f, c * at(-31.2, 3.4, -37) * turn(0.6), 2.4)
		local sign = model(f, "DropSign")
		for _, z in { -3.6, 3.6 } do
			deco(sign, V(0.4, 8, 0.4), c * at(-41, 4, -26 + z), WOOD, M.Wood)
		end
		local board = deco(sign, V(0.3, 3.6, 8.6), c * at(-41.3, 6.6, -26), rgb(226, 178, 48), M.Metal)
		for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
			words(board, "DELIVERIES\nHERE", DARK, nil, face)
		end
		-- raised side dock: the dealer sometimes waits under it
		solid(f, V(13, 0.8, 26), c * at(-30, 10, 18), rgb(96, 98, 102), M.DiamondPlate)
		for _, x in { -36, -24 } do
			for _, z in { 6, 18, 30 } do
				solid(f, V(0.8, 10, 0.8), c * at(x, 5, z), STEEL, M.Metal)
			end
		end
		deco(f, V(0.25, 0.25, 26), c * at(-36.4, 13.4, 18), STEEL, M.Metal)
		deco(f, V(0.25, 0.25, 26), c * at(-36.4, 12, 18), STEEL, M.Metal)
		container(f, c * at(-34, 0, 34) * turn(pi / 2) * at(0, 0, 3), rgb(70, 92, 70))
		dumpster(f, c * at(-38, 0, 2))
		graffiti(f, c * at(-20.2, 6, 24) * turn(pi / 2), 14, 6, "EL DIABLO", rgb(190, 44, 44))
	end)
end

-- The blocks around the edge, barriers and the hills -----------------------------------
function B.edge()
	return stage("Edge", function(f)
		local tones = { rgb(168, 160, 148), rgb(140, 146, 152), rgb(186, 168, 140), rgb(120, 116, 116), rgb(150, 108, 88), rgb(104, 116, 128) }
		local function put(bx, bz, facing)
			local c = at(bx, CURB, bz) * facing
			local corner = math.abs(bx) > 200 and math.abs(bz) > 200
			local north = bz < -200
			if corner then
				tower(f, c, 80, 80, rng:NextInteger(90, 130), tones[rng:NextInteger(1, 6)], { 1, 3, 4 })
				return
			end
			local lo, hi = 34, 72
			if not north then
				lo, hi = 40, 100
			end
			for _, x in { -24, 24 } do
				local t = tones[rng:NextInteger(1, 6)]
				tower(f, c * at(x, 0, -8 + rng:NextInteger(0, 5)), 44, 60, rng:NextInteger(lo, hi), t, { 1, x < 0 and 3 or 4 })
			end
		end
		for i = -2, 2 do
			put(i * 140, -280, SOUTH)
			put(i * 140, 280, NORTH)
		end
		for i = -1, 1 do
			put(-280, i * 140, EAST)
			put(280, i * 140, WEST)
		end
		-- closed roads at the edge of the map
		for _, road in ROADS do
			for r = 0, 3 do
				local c = turn(r * pi / 2) * at(road, 0, -334)
				for k = -1, 1 do
					solid(f, V(11.4, 3.6, 2), c * at(k * 12, 1.8, 0), rgb(176, 172, 164), M.Concrete)
					deco(f, V(11.4, 0.9, 2.1), c * at(k * 12, 2.6, 0), k == 0 and WHITE or rgb(214, 92, 34), M.SmoothPlastic)
				end
				local s = deco(f, V(9, 4, 0.3), c * at(0, 6.4, 1) * turn(pi), rgb(224, 120, 36), M.Metal)
				words(s, "ROAD\nCLOSED", DARK)
			end
		end
		-- invisible walls
		for r = 0, 3 do
			local wall = solid(f, V(690, 220, 4), turn(r * pi / 2) * at(0, 108, -340), WHITE)
			wall.Transparency = 1
			wall.CastShadow = false
			wall.CanQuery = false
			wall.Name = "MapEdge"
		end
		-- hazy skyline far away
		for i = 1, 26 do
			local a = rng:NextNumber(-0.2, pi + 0.2)
			local r = rng:NextNumber(430, 620)
			local h = rng:NextNumber(70, 230)
			local p = solid(f, V(rng:NextNumber(36, 64), h, rng:NextNumber(36, 64)), at(math.cos(a) * r, h / 2 - 1, math.sin(a) * r), tones[i % 6 + 1]:Lerp(rgb(120, 136, 156), 0.5), M.Concrete)
			p.CanCollide = false
			p.CastShadow = false
		end
	end)
end

function B.hills()
	local terrain = workspace.Terrain
	terrain:Clear()
	local function height(x, z)
		local t = math.clamp((-430 - z) / 260, 0, 1)
		t = t * t * (3 - 2 * t)
		local ridge = 1 - math.abs(math.noise(x / 210, z / 210, 3.3)) * 1.7
		local bumps = math.noise(x / 60, z / 60, 8.1) * 22 + math.noise(x / 24, z / 24, 1.7) * 7
		return t * (95 + ridge * 110 + bumps) - 6
	end
	-- written in slices so Studio never freezes
	local yCells = 64
	for x0 = -900, 700, 200 do
		local region = Region3.new(V(x0, -8, -860), V(x0 + 200, -8 + yCells * 4, -420))
		local mats, occ = {}, {}
		for xi = 1, 50 do
			mats[xi], occ[xi] = {}, {}
			local tops, slopes = {}, {}
			for zi = 1, 110 do
				local x, z = x0 + xi * 4 - 2, -860 + zi * 4 - 2
				tops[zi] = height(x, z)
				slopes[zi] = math.abs(height(x + 4, z) - tops[zi]) + math.abs(height(x, z + 4) - tops[zi])
			end
			for yi = 1, yCells do
				local m, o = {}, {}
				local y = -8 + (yi - 1) * 4
				for zi = 1, 110 do
					local fill = math.clamp((tops[zi] - y) / 4, 0, 1)
					o[zi] = fill
					m[zi] = fill <= 0 and M.Air or (slopes[zi] > 6.5 and M.Sandstone or (slopes[zi] > 3.6 and M.Ground or M.LeafyGrass))
				end
				mats[xi][yi], occ[xi][yi] = m, o
			end
		end
		terrain:WriteVoxels(region, 4, mats, occ)
		task.wait()
	end
	terrain:SetMaterialColor(M.LeafyGrass, rgb(112, 116, 64))
	terrain:SetMaterialColor(M.Ground, rgb(150, 122, 84))
	terrain:SetMaterialColor(M.Sandstone, rgb(168, 132, 98))

	-- each letter is strokes on a 4 wide x 6 tall grid: x1, y1, x2, y2
	local LETTERS = {
		L = { { 0, 0, 0, 6 }, { 0, 0, 4, 0 } },
		O = { { 0, 0, 0, 6 }, { 4, 0, 4, 6 }, { 0, 0, 4, 0 }, { 0, 6, 4, 6 } },
		S = { { 0, 0, 4, 0 }, { 4, 0, 4, 3 }, { 0, 3, 4, 3 }, { 0, 3, 0, 6 }, { 0, 6, 4, 6 } },
		D = { { 0, 0, 0, 6 }, { 0, 0, 3, 0 }, { 0, 6, 3, 6 }, { 3, 0, 4, 1.2 }, { 3, 6, 4, 4.8 }, { 4, 1.2, 4, 4.8 } },
		I = { { 2, 0, 2, 6 } },
		A = { { 0, 0, 2, 6 }, { 4, 0, 2, 6 }, { 0.8, 2.2, 3.2, 2.2 } },
		B = { { 0, 0, 0, 6 }, { 0, 0, 4, 0 }, { 0, 3, 3.6, 3 }, { 0, 6, 3.6, 6 }, { 4, 0, 4, 3 }, { 3.6, 3, 3.6, 6 } },
	}
	return stage("HillSign", function(f)
		local scale, x = 7, -205
		for letter in string.gmatch("LOS DIABLOS", ".") do
			if letter == " " then
				x += 22
				continue
			end
			local z = -548
			local base = height(x + 14, z - 4) + 5 + rng:NextNumber(-2, 2)
			for _, s in LETTERS[letter] do
				local a = V(x + s[1] * scale, base + s[2] * scale, z)
				local b = V(x + s[3] * scale, base + s[4] * scale, z)
				local stroke = deco(f, V(1.5, 7, (b - a).Magnitude + 6.5), CFrame.lookAt((a + b) / 2, b, V(0, 0, 1)), WHITE, M.SmoothPlastic)
				stroke.Size = V(6.5, 1.5, stroke.Size.Z)
			end
			for _, dx in { 5, 23 } do
				deco(f, V(1.4, 40, 1.4), at(x + dx, base - 2, z - 3), rgb(120, 110, 98), M.Wood)
			end
			x += 40
		end
	end)
end

-- The parts the game scripts use (job, ATM, dealer spots, spawn points) --------------------
function B.gameplay()
	local y = CURB
	local function set(name, size, cf, color, mat)
		local p = workspace[name]
		p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat
		for _, c in p:GetChildren() do
			c:Destroy()
		end
		return p
	end
	local pickup = set("JobPickup", V(4, 4, 4), at(-102, y + 2.4, -102), rgb(170, 126, 78), M.WoodPlanks)
	local drop = set("JobDropoff", V(5, 3.6, 5), at(102, y + 2.2, 102), rgb(70, 96, 128), M.Metal)
	local atm = set("ATM", V(3, 6, 2), at(0, y + 3.3, -0.3) * SOUTH, rgb(40, 130, 82), M.Metal)
	for _, oy in { -1.85, 1.85 } do
		deco(pickup, V(4.2, 0.4, 4.2), pickup.CFrame * at(0, oy, 0), rgb(116, 84, 50), M.Wood)
	end
	words(deco(pickup, V(3, 1.4, 0.1), pickup.CFrame * at(0, 0.3, 2.05) * SOUTH, rgb(230, 224, 206), M.Cardboard), "FRAGILE", rgb(180, 40, 36))
	words(deco(pickup, V(3, 1.4, 0.1), pickup.CFrame * at(2.05, 0.3, 0) * EAST, rgb(230, 224, 206), M.Cardboard), "FRAGILE", rgb(180, 40, 36))
	deco(drop, V(4.4, 0.2, 4.4), drop.CFrame * at(0, 1.78, 0), rgb(26, 28, 32), M.Metal)
	words(deco(drop, V(4, 1.6, 0.1), drop.CFrame * at(0, 0.2, -2.55), rgb(226, 178, 48), M.Metal), "DROP-OFF", DARK)
	words(deco(drop, V(4, 1.6, 0.1), drop.CFrame * at(-2.55, 0.2, 0) * WEST, rgb(226, 178, 48), M.Metal), "DROP-OFF", DARK)
	atm.Transparency = 1 -- the 3D model is what you see; this part is what you bump into
	prop(atm, "ATMMesh", atm.CFrame * at(0, -3, 0))

	local spots = {
		["1187 Calle Ceniza (back alley)"] = { at(8, y, -140) * WEST, V(0, 4, -140), "in an alley off Calle Ceniza, behind the pawn shop" },
		["42 Ash Alley"] = { at(140, y, -152) * SOUTH, V(140, 4, -140), "in Ash Alley, between the big apartment blocks" },
		["Behind 900 Flats Ave"] = { at(-136, y, 146) * NORTH, V(-144, 4, 140), "in the lot behind 900 Flats Ave, by the Palm Motel" },
		["Under the loading dock, 7th & Diablo"] = { at(110, y, 158) * WEST, V(118, 4, 140), "around the loading docks at 7th and Diablo" },
		["Behind the warehouse on Rust St"] = { at(-150, y, -175) * WEST, V(-146, 4, -164), "behind the warehouse on Rust St" },
	}
	for name, s in spots do
		local p = workspace.DealerSpots[name]
		p.CFrame = s[1]
		p:SetAttribute("Area", s[2])
		p:SetAttribute("Hint", s[3])
	end

	local points = { { -94, 18 }, { 18, -94 }, { 94, -20 }, { -20, 94 }, { 94, 22 }, { -94, 120 }, { 18, -186 }, { 186, -18 } }
	local folder = workspace:FindFirstChild("SpawnPoints")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "SpawnPoints"
		folder.Parent = workspace
	end
	for i, s in points do
		local name = string.format("Point%02d", i)
		local p = folder:FindFirstChild(name) or deco(folder, V(4, 0.2, 4), at(0, 0, 0), rgb(0, 200, 255))
		p.Name = name
		p.Transparency = 1
		p.CFrame = at(s[1], y + 0.1, s[2])
	end
	local spawnPad = workspace.SpawnLocation
	spawnPad.Size = V(8, 0.4, 8)
	spawnPad.CFrame = at(14, y + 0.1, 8)
	spawnPad.Transparency = 1
	spawnPad.CanCollide = false
	return "gameplay parts placed"
end

function B.lighting()
	local L = game:GetService("Lighting")
	local function effect(class, props)
		local e = L:FindFirstChildOfClass(class) or Instance.new(class)
		for k, v in props do
			e[k] = v
		end
		e.Parent = L
	end
	L.GlobalShadows = true
	L.Brightness = 3
	L.ClockTime = 16.4
	L.GeographicLatitude = 20
	L.ExposureCompensation = 0.25
	L.EnvironmentDiffuseScale = 0.2
	L.EnvironmentSpecularScale = 0.6
	L.ColorShift_Top = Color3.new()
	L.Ambient = rgb(78, 72, 70)
	L.OutdoorAmbient = rgb(150, 140, 134)
	for name, base in { CityAsphalt = M.Asphalt, CityConcrete = M.Concrete, CityStucco = M.Plaster, CityBrick = M.Brick } do
		game:GetService("MaterialService"):SetBaseMaterialOverride(base, name)
	end
	L.ShadowSoftness = 0.25
	effect("Atmosphere", { Density = 0.3, Offset = 0.3, Color = rgb(232, 206, 178), Decay = rgb(214, 156, 108), Glare = 0.4, Haze = 2.1 })
	effect("BloomEffect", { Intensity = 0.5, Size = 22, Threshold = 1.6 })
	effect("ColorCorrectionEffect", { Brightness = 0, Contrast = 0.12, Saturation = -0.1, TintColor = rgb(255, 242, 226) })
	effect("ColorGradingEffect", { TonemapperPreset = Enum.TonemapperPreset.Default }) -- "Retro" copies the old Roblox look
	effect("SunRaysEffect", { Intensity = 0.06, Spread = 0.7 })
	effect("Sky", { SunAngularSize = 7, MoonAngularSize = 10, StarCount = 1500 })
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover, clouds.Density, clouds.Color = 0.55, 0.25, rgb(255, 232, 210)
	clouds.Parent = workspace.Terrain
	return "lighting set"
end

return B
