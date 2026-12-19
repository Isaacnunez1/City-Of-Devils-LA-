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

-- Our own spray paint and dirt pictures (drawn by CityArt, uploaded once).
local PICS = {
	TagDevils = "140030958194606", TagKasp = "134072810686955", TagFlats = "83783540745427", TagRip = "110379254057449",
	Mess1 = "138934305971150", Mess2 = "139582993492006", ThrowSnoe = "92903800172127", ThrowDvls = "129376119836007",
	ThrowAsh = "120117903520236", ThrowHek = "129588570194314",
	WallGrime = "136563782073624", GroundGrime = "106944805582892", Litter = "98432739440807",
}
local WALL_ART = { "TagDevils", "TagKasp", "TagFlats", "Mess1", "Mess2", "Mess1", "Mess2", "ThrowSnoe", "ThrowDvls", "ThrowAsh", "ThrowHek" }

-- Years of sun and smog: every colour in the city goes through this.
local function dirty(c)
	local g = c.R * 0.3 + c.G * 0.59 + c.B * 0.11
	local f = c:Lerp(Color3.new(g, g * 0.97, g * 0.9), 0.34)
	return Color3.new(f.R * 0.82, f.G * 0.82, f.B * 0.82)
end

-- Basic pieces ------------------------------------------------------------------
local function solid(parent, size, cf, color, mat, class)
	local p = Instance.new(class or "Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = dirty(color)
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
	gui.LightInfluence = glow and 0.35 or 1 -- old signs: faded by day, weakly lit at night
	gui.MaxDistance = 400
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.94, 0.86)
	label.Position = UDim2.fromScale(0.03, 0.07)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = dirty(color or WHITE)
	label.Font = font or Enum.Font.GothamBlack
	label.Parent = gui
	gui.Parent = p
	if glow and math.max(p.Size.X, p.Size.Z) > 5 then
		game:GetService("CollectionService"):AddTag(p, "GlowSign") -- Client.CityLights lights it up at night
	end
	return p
end

local V = Vector3.new
local function at(x, y, z)
	return CFrame.new(x, y, z)
end
local function turn(a)
	return CFrame.Angles(0, a, 0)
end
-- Puts one of our pictures on a side of a part. tile = studs per repeat (nothing = stretch once).
local function picture(p, name, face, tile, tileV, alpha)
	local t = Instance.new(tile and "Texture" or "Decal")
	t.Texture = "rbxassetid://" .. PICS[name]
	t.Face = face
	t.Transparency = alpha or 0
	if tile then
		t.StudsPerTileU, t.StudsPerTileV = tile, tileV or tile
		t.OffsetStudsU = rng:NextNumber(0, tile)
	end
	t.Parent = p
	return p
end

-- Rain streaks and splashed dirt on all four walls of a block.
local function grime(p, alpha)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
		picture(p, "WallGrime", face, 34, p.Size.Y, alpha or 0.1)
	end
	return p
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
	if p.TextureID == "" then
		p.Color = name == "Bush" and rgb(176, 138, 100) or rgb(176, 142, 122) -- dry, dusty leaves
	end
	p.Parent = parent
	return p
end

-- A whole building as one 3D model, stretched to fit its lot.
local function mass(parent, name, cf, size, tint)
	local p = prop(parent, name, cf, nil, true)
	p.Size = size
	p.CFrame = cf * at(0, size.Y / 2, 0)
	p:FindFirstChildOfClass("SurfaceAppearance").Color = tint
	return p
end

-- A caged bulb over a door that comes on at night.
local function wallLamp(parent, c)
	local lamp = deco(parent, V(0.9, 0.5, 0.8), c, DARK, M.Metal)
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Enabled = 20, 0.9, rgb(255, 176, 96), false
	light.Parent = lamp
	tag(lamp, "StreetLamp")
end

-- Dry weeds growing out of the cracks along a wall or fence.
local function weeds(parent, c, len)
	for _ = 1, math.max(1, math.floor(len / 13)) do
		prop(parent, "Bush", c * at(rng:NextNumber(-len / 2, len / 2), -0.1, -0.7) * turn(rng:NextNumber(0, 6)), rng:NextNumber(0.16, 0.36)).CastShadow = false
	end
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
	light.Brightness = 2.8
	light.Color = rgb(255, 158, 70)
	light.Enabled = false
	light.Parent = lamp
	if rng:NextNumber() > 0.22 then -- the rest burned out years ago
		tag(lamp, "StreetLamp")
	end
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
	prop(model(parent, "Hydrant"), "Hydrant", cf, nil, true)
end

local function trashCan(parent, cf)
	prop(model(parent, "TrashCan"), "TrashCan", cf * turn(rng:NextNumber(0, 6)), nil, true)
end

local function bench(parent, cf)
	prop(model(parent, "Bench"), "Bench", cf, 1.15, true)
end

local function dumpster(parent, cf, color)
	local m = model(parent, "Dumpster")
	prop(m, color and "Dumpster2" or "Dumpster", cf, nil, true)
	prop(m, "TrashPile", cf * at(5.6, 0, 0.3) * turn(rng:NextNumber(-0.5, 0.5)))
end

local function busStop(parent, cf)
	prop(model(parent, "BusStop"), "BusStop", cf, 1.1, true)
end

local CARS = { "Beater1", "Beater2", "Pickup1", "Beater3", "Beater4", "Pickup2", "Beater5", "Beater4" }
local lastCar = 0
local function car(parent, cf)
	local m = model(parent, "ParkedCar")
	lastCar = (lastCar + rng:NextInteger(0, 6)) % 8 + 1 -- never the same car twice in a row
	prop(m, CARS[lastCar], cf, nil, true)
end

local function wreck(parent, cf)
	prop(model(parent, "Wreck"), "Wreck", cf, nil, true)
end

local function junk(parent, cf)
	if rng:NextNumber() < 0.35 then -- somebody's whole life in a shopping cart
		prop(model(parent, "Cart"), "Cart", cf * turn(rng:NextNumber(-1, 1)), 1.1, true)
		return
	end
	prop(model(parent, "Junk"), "Junk", cf, nil, true)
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
			bulb.Name = ({ "Red", "Yellow", "Green" })[i] -- Client.Signals changes them
		end
	end
end

local function signals() -- which way each one faces, for Shared.Signals
	for _, m in workspace.City:GetDescendants() do
		local lamp = m.Name == "TrafficLight" and m:FindFirstChild("Red")
		if lamp then
			m:SetAttribute("Way", math.abs(lamp.CFrame.RightVector.Z) > 0.7 and "NS" or "EW")
			game:GetService("CollectionService"):AddTag(m, "TrafficLight")
		end
	end
end
B.signals = signals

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
	local wire = solid(m, V(0.1, height, len), c * at(0, height / 2, 0), color or rgb(150, 154, 158), M.Metal)
	wire.Transparency = 1
	wire.CastShadow = false
	wire.CanQuery = false -- bullets and the camera go through
	local link = game.ServerStorage.CityAssets:FindFirstChild("ChainLink") -- made by GunArt.fence
	if link then
		local count = math.max(1, math.round(len / 8))
		for k = 1, count do
			local piece = link:Clone()
			piece.Size = V(len / count, height, 0.02)
			piece.CFrame = c * at(0, height / 2, -len / 2 + len * (k - 0.5) / count) * turn(pi / 2)
			piece.Parent = wire
		end
	end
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

local function graffiti(parent, cf, w, name)
	local p = deco(parent, V(w, w / 2, 0.05), cf, WHITE, M.SmoothPlastic)
	p.Transparency = 1
	return picture(p, name, Enum.NormalId.Front)
end

-- Covers a wall with random pieces, some sprayed over older ones. c = ground centre of the wall.
local function scrawl(parent, c, len, n)
	for k = 1, n do
		local w = math.min(len - 1, rng:NextNumber() < 0.5 and rng:NextNumber(12, 18) or rng:NextNumber(6, 10))
		local x = rng:NextNumber(-(len - w) / 2, (len - w) / 2)
		local tilt = CFrame.Angles(0, 0, rng:NextNumber(-0.05, 0.05))
		graffiti(parent, c * at(x, w / 4 + rng:NextNumber(0.8, 3.4), -0.48 - k * 0.03) * tilt, w, WALL_ART[rng:NextInteger(1, #WALL_ART)])
	end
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
	local low = c.Position.Y < 9
	if rng:NextNumber() < (low and 0.14 or 0.09) then -- boarded up
		local board = deco(parent, V(w + 0.9, h + 0.8, 0.7), c * CFrame.Angles(0, 0, rng:NextNumber(-0.03, 0.03)), rgb(168, 136, 96), M.WoodPlanks)
		picture(board, "WallGrime", Enum.NormalId.Front, 20, h * 1.6, 0.15)
		if low then
			graffiti(parent, c * at(0, 0, -0.42), w + 0.6, WALL_ART[rng:NextInteger(1, 5)])
		end
		return
	end
	if low and w < 6 then -- security bars
		for k = -2, 2 do
			deco(parent, V(0.14, h + 0.4, 0.14), c * at(k * w / 4.4, 0, -0.75), rgb(44, 42, 42), M.Metal)
		end
		for _, y in { -0.36, 0.36 } do
			deco(parent, V(w + 0.5, 0.16, 0.16), c * at(0, y * h, -0.75), rgb(44, 42, 42), M.Metal)
		end
	end
	-- a raised surround, with dark glass, a blind and window bars inside it
	for _, x in { -1, 1 } do
		deco(parent, V(0.4, h + 0.8, 0.9), c * at(x * (w / 2 + 0.2), 0, -0.1), trim, M.Concrete)
	end
	deco(parent, V(w + 0.8, 0.4, 0.9), c * at(0, h / 2 + 0.2, -0.1), trim, M.Concrete)
	local g = deco(parent, V(w, h, 0.3), c * at(0, 0, 0), rgb(50, 54, 58), M.SmoothPlastic)
	g.Reflectance = 0.03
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
	local g = deco(parent, V(glassW, 7.4, 0.6), c * at(-2.2, 5.3, -0.06), rgb(50, 54, 58), M.SmoothPlastic)
	g.Reflectance = 0.03
	if rng:NextNumber() < 0.4 then -- closed: the roll-down gate is shut and covered in paint
		local gate = deco(parent, V(w - 2.8, 9.4, 0.3), c * at(0, 4.9, -0.95), rgb(138, 136, 130), M.Metal)
		for y = 0.9, 9.2, 0.9 do
			deco(parent, V(w - 2.8, 0.14, 0.44), c * at(0, y, -0.95), rgb(104, 102, 98), M.Metal)
		end
		picture(gate, "WallGrime", Enum.NormalId.Front, 24, 9.4, 0.1)
		scrawl(parent, c * at(0, -0.4, -0.75), w - 3.5, 2)
	elseif rng:NextNumber() < 0.6 then
		graffiti(parent, c * at(-2.2, 2.6, -0.72), 6, WALL_ART[rng:NextInteger(1, 5)])
	end
	tag(g, "NightWindow")
	for i = 1, math.floor(glassW / 6) do
		deco(parent, V(0.25, 7.4, 0.7), c * at(-2.2 - glassW / 2 + i * glassW / (math.floor(glassW / 6) + 1), 5.3, -0.1), DARK, M.Metal)
	end
	local doorGlass = deco(parent, V(3.4, 8, 0.6), c * at(w / 2 - 3.1, 4.3, -0.06), rgb(44, 50, 56), M.SmoothPlastic)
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
	grime(solid(m, V(w, h, d), cf * at(0, h / 2, 0), st.wall, st.mat))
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
		if not front then
			scrawl(m, c, len, math.max(1, math.floor(len / 13)))
			weeds(m, c, len)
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
	grime(solid(m, V(w, h, d), cf * at(0, h / 2, 0), color, M.Concrete))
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
				local g = deco(m, V((len - 4) / pieces - 0.3, 7.6, 0.5), c * at((k - (pieces + 1) / 2) * (len - 4) / pieces, y, 0), glass or rgb(58, 64, 70), M.SmoothPlastic)
				g.Reflectance = 0.06
				if rng:NextNumber() < 0.45 then
					tag(g, "NightWindow")
				end
			end
		end
		deco(m, V(len + 0.6, 1.2, 1), c * at(0, 12.4, 0), color:Lerp(DARK, 0.4), M.Concrete)
		local lobby = deco(m, V(len - 10, 9, 0.5), c * at(0, 5.5, 0), rgb(48, 54, 60), M.SmoothPlastic)
		tag(lobby, "NightWindow")
		for k = -2, 2 do
			deco(m, V(1.2, 11.5, 1), c * at(k * (len - 8) / 4, 5.8, -0.2), color, M.Concrete)
		end
	end
end

-- An old brick walk-up with a fire escape. The address is painted on a board over the shutter.
local function walkup(parent, cf, size, tint, address)
	local m = model(parent, "Walkup")
	mass(m, "BrickWalkup", cf, size, tint)
	local front = cf * at(0, 0, -size.Z / 2)
	if address then
		words(deco(m, V(9, 1.4, 0.3), front * at(0, size.Y * 0.325, -0.5), rgb(58, 54, 50), M.Wood), address, rgb(196, 184, 156))
	end
	graffiti(m, front * at(rng:NextNumber(-3, 3), 5, 0.1), 11, WALL_ART[rng:NextInteger(1, #WALL_ART)])
	return m
end

-- kind = which house model; tint = the color of its faded paint
local HOUSE_MODELS = {
	Bungalow = { size = V(26.4, 14.6, 25.5), z = 3.4 },
	Craftsman = { size = V(22.4, 17.4, 24.5), z = 3 },
	Duplex = { size = V(24, 14.2, 20), z = 1 },
}

local function house(parent, cf, kind, tint, wall)
	local m = model(parent, "House")
	local stucco = M.Plaster
	local lot = HOUSE_MODELS[kind]
	-- yard: dead lawn, a cracked driveway down the side and a path to the door
	local lawn = solid(m, V(40, 0.3, 40), cf * at(0, 0.1, 0), rgb(124, 108, 76), M.Grass)
	picture(lawn, "GroundGrime", Enum.NormalId.Top, 31, 31, 0.1)
	local drive = solid(m, V(10, 0.36, 39), cf * at(13.5, 0.12, -0.4), rgb(140, 136, 128), M.Concrete)
	picture(drive, "GroundGrime", Enum.NormalId.Top, 26, 26, 0)
	solid(m, V(4, 0.36, 11), cf * at(-6, 0.12, -14.4), rgb(140, 136, 128), M.Concrete)
	local b = cf * at(-6, 0.2, lot.z)
	mass(m, kind, b, lot.size, tint)
	wallLamp(m, b * at(2.6, 8.4, -lot.size.Z / 2 + 3.4))
	-- sides and back get written on
	for _, s in { -1, 1 } do
		if rng:NextNumber() < 0.4 then
			graffiti(m, b * at(s * (lot.size.X / 2 - 0.4), 3.8, 5) * turn(-s * pi / 2), 8, WALL_ART[rng:NextInteger(1, #WALL_ART)])
		end
	end
	weeds(m, b * at(0, 0, -lot.size.Z / 2 + 0.4), lot.size.X)
	weeds(m, cf * at(8, 0.2, 4), 10)
	if rng:NextNumber() < 0.6 then
		plantedTree(m, cf * at(rng:NextNumber(-15, -10), 0, 17.4), "Laurel", rng:NextNumber(0.8, 1.15))
	end
	for _, x in { -17.5, 3.5 } do
		local s = rng:NextNumber(0.5, 0.9)
		prop(m, "Bush", cf * at(x, 0, -13.4) * turn(s * 9), s)
	end
	local function p(x, z)
		return (cf * at(x, 0, z)).Position
	end
	-- half the block has low stucco walls, the other half chain link
	if rng:NextNumber() < 0.5 then
		lowWall(m, p(-20, -19.6), p(-8.4, -19.6), 2.4, wall, stucco)
		lowWall(m, p(-3.6, -19.6), p(8, -19.6), 2.4, wall, stucco)
		graffiti(m, cf * at(rng:NextNumber(-17, -12), 1.2, -20.06), 4.4, WALL_ART[rng:NextInteger(1, 5)])
	else
		fence(m, p(-20, -19.6), p(-8.4, -19.6), 4)
		fence(m, p(-3.6, -19.6), p(8, -19.6), 4)
	end
	weeds(m, cf * at(0, 0.2, -19.4), 38)
	if rng:NextNumber() < 0.6 then
		junk(m, cf * at(-15, 0.2, -16) * turn(rng:NextNumber(-0.5, 0.5)))
	end
	if rng:NextNumber() < 0.5 then
		prop(m, "TrashPile", cf * at(13.5, 0.3, 16) * turn(rng:NextNumber(0, 6)), 1.3)
	end
	fence(m, p(-20, -19.6), p(-20, 20), 5)
	fence(m, p(-20, 20), p(20, 20), 5)
	local box = model(m, "Mailbox")
	deco(box, V(0.3, 3, 0.3), cf * at(8.2, 1.5, -19.6), WOOD, M.Wood)
	deco(box, V(0.9, 0.9, 1.6), cf * at(8.2, 3.3, -19.6), rgb(52, 56, 64), M.Metal)
	for i, c in { rgb(44, 66, 92), rgb(56, 76, 56) } do
		solid(m, V(1.7, 3, 1.7), cf * at(8.4, 1.5, -7 + i * 2.2) * turn(rng:NextNumber(-0.2, 0.2)), c, M.Plastic)
	end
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
	for i = 3, 4 do
		scrawl(m, side(cf, 7.7, 19.8, i), 19, 1)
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
		local tar = solid(f, V(676, 4, 676), at(0, -2, 0), rgb(176, 172, 168), M.Asphalt) -- sun-bleached grey, not new tar
		tar.Name = "Asphalt"
		picture(tar, "GroundGrime", Enum.NormalId.Top, 64, 64, 0.3)
		solid(f, V(2000, 4, 2000), at(0, -2.3, 0), rgb(142, 122, 92), M.Ground).Name = "Desert"
		local yellow, white = rgb(206, 166, 52), rgb(206, 206, 200)
		local spans = { { -338, -228 }, { -192, -88 }, { -52, 52 }, { 88, 192 }, { 228, 338 } }

		for _, vertical in { true, false } do
			local function put(along, across, long, wide, color)
				if vertical then
					deco(f, V(wide, 0.06, long), at(across, 0.03, along), color, M.Concrete).Transparency = rng:NextNumber(0.35, 0.7) -- worn paint
				else
					deco(f, V(long, 0.06, wide), at(along, 0.03, across), color, M.Concrete).Transparency = rng:NextNumber(0.35, 0.7)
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
				ghost(cyl(f, 0.04, 2.6, at(x, 0.05, z), rgb(112, 108, 104), M.DiamondPlate))
			else
				deco(f, V(rng:NextNumber(4, 12), 0.03, rng:NextNumber(3, 8)), at(x, 0.018, z), rgb(128, 126, 126), M.Asphalt)
			end
		end
		-- raised blocks with a light curb and joints in the sidewalk
		for ix = -2, 2 do
			for iz = -2, 2 do
				local c = at(ix * 140, 0, iz * 140)
				local inner = math.abs(ix) < 2 and math.abs(iz) < 2
				local m = model(f, "Block")
				picture(solid(m, V(102.8, CURB, 102.8), c * at(0, CURB / 2, 0), rgb(134, 130, 123), M.Concrete), "GroundGrime", Enum.NormalId.Top, 47, 47, 0)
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
				-- trash blown along the sidewalk and the gutter
				local walk = deco(f, V(101, 0.02, 9), s * at(0, 0.05, -46.8), WHITE)
				local gutter = deco(f, V(101, 0.02, 4), s * at(0, 0.08 - CURB, -54.2), WHITE)
				walk.Transparency, gutter.Transparency = 1, 1
				picture(walk, "Litter", Enum.NormalId.Top, 12)
				picture(gutter, "Litter", Enum.NormalId.Top, 10)
				if rng:NextNumber() < 0.55 then
					prop(f, "TrashPile", s * at(rng:NextNumber(-24, 24), 0, -49) * turn(rng:NextNumber(-0.4, 0.4)), rng:NextNumber(0.8, 1.15))
				end
				if rng:NextNumber() < 0.3 then
					junk(f, s * at(rng:NextInteger(0, 1) * 64 - 32, 0, -48.6) * turn(rng:NextNumber(-0.3, 0.3)))
				end
				for _, x in { -27, 27 } do
					streetLamp(f, s * at(x, 0, -50))
				end
				for _, x in { -38, 0, 38 } do
					if rng:NextNumber() < 0.46 then
						local c = s * at(x, 0, -49.4)
						deco(f, V(3.4, 0.08, 3.4), c, rgb(94, 74, 54), M.Ground)
						if rng:NextNumber() < (iz == 0 and 0.5 or 0.22) then
							plantedTree(f, c, "Laurel", rng:NextNumber(0.9, 1.2))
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
					for _, pile in f:GetChildren() do -- nobody sits in the trash
						local off = pile.Name == "TrashPile" and (s * at(-9, 0, -49)):PointToObjectSpace(pile:GetPivot().Position)
						if off and math.abs(off.X) < 6 and math.abs(off.Z) < 4 then
							pile:PivotTo(s * at(9, 0, 0) * s:Inverse() * pile:GetPivot())
						end
					end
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
	local g = solid(f, V(84, 0.1, 84), c * at(0, 0.02, 0), mat == M.Asphalt and color:Lerp(WHITE, 0.4) or color, mat)
	picture(g, "GroundGrime", Enum.NormalId.Top, 53, 53, 0.2)
	local trash = deco(f, V(84, 0.02, 84), c * at(0, 0.11, 0), WHITE)
	trash.Transparency = 1
	picture(trash, "Litter", Enum.NormalId.Top, 17)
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
		walkup(f, c * at(0, 0, -26), V(27.6, 46, 32), rgb(255, 250, 242), "1187 CALLE CENIZA")
		building(f, c * at(28.2, 0, -26), 27.6, 32, { name = "Laundry", wall = rgb(176, 120, 96), mat = M.Plaster, trim = rgb(226, 214, 190), floors = 2,
			sides = { 1, 2, 4 }, shops = { { "SUDS & DUDS LAUNDRY", rgb(40, 124, 132) } } })
		dumpster(f, c * at(-22, 0, 6.6))
		dumpster(f, c * at(24, 0, -6.6) * turn(pi), rgb(44, 62, 96))
		crate(f, c * at(13, 0, 7.5) * turn(0.3), 3)
		crate(f, c * at(-6, 0, -7.6) * turn(0.1), 2.6)
		junk(f, c * at(-12, 0, 7.4) * turn(pi))
		prop(f, "TrashPile", c * at(34, 0, 7.8))
		prop(f, "TrashPile", c * at(3, 0, -8) * turn(pi), 1.2)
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
			shops = { { "EL GALLO MARKET", rgb(170, 48, 36) }, { "CROWN THREADS", rgb(166, 70, 116) }, { "SMOKEY'S BBQ", rgb(90, 50, 32) }, { "CHECKS CASHED", rgb(40, 110, 62) } } })
		building(f, c * at(25.5, 0, -22) * EAST, 40, 33, { name = "AshTowerA", wall = rgb(150, 146, 140), mat = M.Concrete, trim = rgb(80, 84, 90), floors = 6, entry = "PALMERA COURT" })
		walkup(f, c * at(25.5, 0, 21) * EAST, V(41, 45, 33), rgb(250, 246, 244), "42 ASH ST")
		dumpster(f, c * at(-5.6, 0, 12) * turn(pi / 2))
		dumpster(f, c * at(5.8, 0, -24) * turn(-pi / 2), rgb(96, 66, 40))
		crate(f, c * at(6.6, 0, 8), 3)
		crate(f, c * at(6.8, 3, 8) * turn(0.5), 2.2)
		graffiti(f, c * at(8.35, 5.4, 22) * turn(pi / 2), 12, "TagRip")
		junk(f, c * at(-6.4, 0, -10) * turn(-pi / 2))
		prop(f, "TrashPile", c * at(6.6, 0, 30) * turn(pi / 2), 1.2)
	end)
end

-- The Rust St Warehouse: three bays you rent, each behind its own roll-up gate (Server.Doors lifts it,
-- Server.Property opens it for the renter). Hollow, at street level: you drive the box truck in.
-- WAREHOUSE is the frame (front = -Z, out to the yard); BAYS are the bay centres along X, #1 first.
local WAREHOUSE = at(-151.5, CURB, -147.5) * SOUTH
local WH = { W = 58, D = 40, H = 20, Wall = 0.8, GateW = 11, GateH = 14, Floor = 0.14 }
local BAYS = { -18.87, 0, 18.87 }
B.WAREHOUSE, B.WH, B.BAYS = WAREHOUSE, WH, BAYS

-- One warehouse with roll-up bays you rent. w = the frame (front = -Z), bays = bay centres along X,
-- prefix = the address before the bay number. Also for other districts (BeltBuilder): B.warehouse.
local function warehouse(f, w, title, bays, prefix)
	local W, D, H, T = WH.W, WH.D, WH.H, WH.Wall
	local metal = rgb(122, 132, 138)
	local inner = metal:Lerp(rgb(70, 66, 60), 0.35)
	local function wall(size, cf) -- corrugated steel, grimy outside, dark rust inside
		local p = solid(f, size, cf, metal, M.CorrodedMetal)
		grime(p, 0.12)
		return p
	end
	-- the floor: one cracked slab, flush with the yard so a truck rolls straight in
	local slab = solid(f, V(W, 0.2, D), w * at(0, WH.Floor - 0.1, 0), rgb(122, 118, 112), M.Concrete)
	picture(slab, "GroundGrime", Enum.NormalId.Top, 23, 23, 0.05)
	-- side and back walls, the two walls between the bays
	wall(V(T, H, D), w * at(-W / 2 + T / 2, H / 2, 0))
	wall(V(T, H, D), w * at(W / 2 - T / 2, H / 2, 0))
	wall(V(W, H, T), w * at(0, H / 2, D / 2 - T / 2))
	local between = (bays[2] + bays[1]) / 2
	for _, x in { between, -between } do
		solid(f, V(T, H, D - 2 * T), w * at(x, H / 2, 0), inner, M.CorrodedMetal)
	end
	-- the front: posts between the gates and a deep header over them
	local edges = { -W / 2 }
	for _, x in bays do
		table.insert(edges, x - WH.GateW / 2)
		table.insert(edges, x + WH.GateW / 2)
	end
	table.insert(edges, W / 2)
	for k = 1, #edges, 2 do
		local a, b = edges[k], edges[k + 1]
		wall(V(b - a, WH.GateH, T), w * at((a + b) / 2, WH.GateH / 2, -D / 2 + T / 2))
	end
	wall(V(W, H - WH.GateH, T), w * at(0, (H + WH.GateH) / 2, -D / 2 + T / 2))
	-- the roof: flat tar deck with a low pitch on top, a lip all round
	solid(f, V(W + 0.6, 0.6, D + 0.6), w * at(0, H + 0.3, 0), rgb(70, 66, 64), M.Concrete)
	solid(f, V(W + 2, 3, D / 2 + 0.6), w * at(0, H + 2.1, -D / 4), rgb(104, 92, 84), M.Metal, "WedgePart")
	solid(f, V(W + 2, 3, D / 2 + 0.6), w * at(0, H + 2.1, D / 4) * turn(pi), rgb(104, 92, 84), M.Metal, "WedgePart")
	deco(f, V(W, 0.4, D), w * at(0, H - 0.2, 0), rgb(54, 52, 50), M.Metal) -- the underside you see from inside
	-- outside: ribs, high windows, tags and weeds on the long walls
	for i = 1, 4 do
		local s, len = side(w, W, D, i)
		for x = -len / 2 + 1.5, len / 2 - 1, 4 do
			if i ~= 1 then
				deco(f, V(0.5, H - 2, 0.4), s * at(x, H / 2 + 1, -0.1), metal:Lerp(WHITE, 0.12), M.Metal)
			end
		end
		if i ~= 1 then
			for x = -len / 2 + 8, len / 2 - 7, 10 do
				window(f, s * at(x, H - 4, 0), 7, 2.6, DARK)
			end
			scrawl(f, s, len, i == 2 and 3 or 2)
			weeds(f, s, len)
		end
	end
	local front = side(w, W, D, 1)
	for x = -W / 2 + 1, W / 2 - 1, 3.4 do
		deco(f, V(0.4, H - WH.GateH - 0.6, 0.4), front * at(x, (H + WH.GateH) / 2, -0.1), metal:Lerp(WHITE, 0.12), M.Metal)
	end
	words(deco(f, V(30, 3.4, 0.4), front * at(0, H - 2.2, -0.35), rgb(40, 44, 52), M.Metal), title, rgb(240, 190, 70), Enum.Font.GothamBlack, nil, true)
	for i, x in bays do
		-- the gate: a steel curtain that rolls up into the drum box over it (tag RollUp: Server.Doors)
		local gate = model(f, "Gate")
		local steel = rgb(128, 136, 138)
		local face = w * at(x, WH.Floor, -D / 2 + T / 2)
		local curtain = solid(gate, V(WH.GateW, WH.GateH, 0.3), face * at(0, WH.GateH / 2, 0), steel, M.Metal)
		curtain.Name = "Curtain"
		picture(curtain, "WallGrime", Enum.NormalId.Back, 11, WH.GateH, 0.2)
		for y = WH.GateH - 0.7, 0.9, -1.1 do -- the slats ride up with it (Client.Doors)
			deco(gate, V(WH.GateW - 0.2, 0.14, 0.1), face * at(0, y, -0.18), steel:Lerp(DARK, 0.35), M.Metal)
		end
		deco(gate, V(WH.GateW, 0.4, 0.4), face * at(0, 0.25, -0.1), steel:Lerp(DARK, 0.4), M.Metal) -- the bottom bar
		tag(gate, "RollUp")
		gate.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- the curtain and its slats arrive together
		deco(f, V(WH.GateW + 1.4, 2.2, 1.8), w * at(x, WH.GateH + 1.1, -D / 2 + T + 0.9), rgb(84, 86, 90), M.Metal) -- the drum, inside
		for _, s in { -1, 1 } do
			deco(f, V(0.5, WH.GateH, 0.6), w * at(x + s * (WH.GateW / 2 + 0.25), WH.Floor + WH.GateH / 2, -D / 2 - 0.25), rgb(60, 62, 66), M.Metal) -- the guide rails
			solid(f, V(0.9, 3.2, 0.9), w * at(x + s * (WH.GateW / 2 + 1.1), 1.6, -D / 2 - 0.7), rgb(206, 166, 40), M.Metal) -- bollards
		end
		words(deco(f, V(3, 2.4, 0.2), front * at(x, WH.GateH + 2.2, -0.4), rgb(222, 176, 40), M.Metal), tostring(i), DARK)
		wallLamp(f, front * at(x + WH.GateW / 2 + 2.2, WH.GateH + 1.2, -0.5))
		-- inside the bay: two tube lights, oil stains, a drain, the floor you rent (Room: Server.Property)
		for _, z in { -6, 9 } do
			local tube = deco(f, V(1.2, 0.4, 7), w * at(x, H - 2.6, z), rgb(220, 222, 210), M.Neon)
			deco(f, V(0.1, 2, 0.1), w * at(x, H - 1.4, z - 3), DARK, M.Metal)
			deco(f, V(0.1, 2, 0.1), w * at(x, H - 1.4, z + 3), DARK, M.Metal)
			local light = Instance.new("PointLight")
			light.Range, light.Brightness, light.Color, light.Shadows = 26, 0.75, rgb(236, 240, 214), true
			light.Parent = tube
		end
		for k = 1, 3 do
			local stain = deco(f, V(rng:NextNumber(3, 6), 0.05, rng:NextNumber(2, 5)), w * at(x + rng:NextNumber(-4, 4), WH.Floor + 0.03, rng:NextNumber(-10, 12)) * turn(rng:NextNumber(0, 3)), rgb(46, 44, 42), M.SmoothPlastic)
			stain.Transparency = 0.45
		end
		deco(f, V(1.6, 0.06, 1.6), w * at(x, WH.Floor + 0.03, 4), rgb(40, 40, 42), M.DiamondPlate)
		local room = deco(f, V(bays[2] - bays[1] - T, 0.2, D - 2 * T), w * at(x, WH.Floor + 0.1, 0), DARK)
		room.Name, room.Transparency = "Room", 1
		room:SetAttribute("Kind", "Warehouse")
		room:SetAttribute("Address", prefix .. i)
		tag(room, "HomeRoom")
	end
end
B.warehouse = warehouse

function B.blockNorthWest() -- the warehouse where the box job starts
	return stage("NW_Warehouse", function(f)
		local c = at(-140, CURB, -140)
		ground(f, c, rgb(158, 154, 148), M.Asphalt)
		warehouse(f, WAREHOUSE, "RUST ST WAREHOUSE", BAYS, "Rust St Warehouse #")
		-- the yard: the box job's corner, containers, the old freight truck parked along the fence
		truck(f, c * at(-28, 0, 37) * turn(-pi / 2), rgb(156, 44, 36), "DIABLO FREIGHT")
		container(f, c * at(34, 0, -28), rgb(148, 62, 44))
		container(f, c * at(34, 8.5, -27) * turn(0.04), rgb(46, 92, 122))
		container(f, c * at(34, 0, -4), rgb(186, 146, 50))
		local function p(x, z)
			return (c * at(x, 0, z)).Position
		end
		fence(f, p(-42, 42), p(-38, 42), 8) -- the yard's open to Rust St, so trucks can swing in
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
		junk(f, c * at(-39, 0, 31) * turn(pi / 2))
	end)
end

local HOUSES = {
	{ "Bungalow", rgb(186, 190, 176), rgb(150, 100, 88) },
	{ "Craftsman", rgb(196, 188, 176), rgb(112, 116, 104) },
	{ "Duplex", rgb(176, 166, 148), rgb(160, 150, 132) },
	{ "Bungalow", rgb(130, 196, 206), rgb(116, 104, 96) },
	{ "Craftsman", rgb(236, 190, 160), rgb(138, 116, 94) },
	{ "Duplex", rgb(138, 152, 148), rgb(122, 132, 128) },
	{ "Craftsman", rgb(150, 146, 150), rgb(98, 96, 96) },
	{ "Bungalow", rgb(160, 148, 140), rgb(128, 84, 74) },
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
				if i % 4 == 2 then
					wreck(f, spot * at(12.5, 0.3, -11) * turn(pi))
				elseif i % 2 == 0 then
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
			shops = { { "LA ESQUINA MINI MART", rgb(156, 34, 34), "flat" }, { "TACOS EL REY", rgb(214, 120, 34), "flat" }, { "KWIK PHONES", rgb(34, 96, 148), "flat" } } })
		building(f, c * at(-29, 0, 21) * EAST, 42, 26, { name = "PlazaWest", wall = rgb(214, 190, 152), mat = M.Plaster, trim = rgb(150, 84, 58), blank = true, gh = 17,
			shops = { { "FLATS DONUTS", rgb(196, 88, 128), "flat" }, { "7TH ST SMOGS", rgb(52, 112, 70), "flat" } } })
		-- walkway in front of the shops, and tiled roofs
		solid(f, V(58, 0.4, 5), c * at(13, 0.2, -13.6), rgb(158, 154, 146), M.Concrete)
		solid(f, V(5, 0.4, 42), c * at(-13.6, 0.2, 21), rgb(158, 154, 146), M.Concrete)
		deco(f, V(58.6, 2.4, 4.4), c * at(13, 18.2, -14.1) * SOUTH, rgb(158, 78, 52), M.ClayRoofTiles, "WedgePart").CastShadow = true
		deco(f, V(42.6, 2.4, 4.4), c * at(-14.1, 18.2, 21) * EAST, rgb(158, 78, 52), M.ClayRoofTiles, "WedgePart").CastShadow = true
		-- parking lot
		for _, s in { { -6, 44, 0 }, { 40, 24, pi / 2 }, { 12, -12.5, pi } } do
			streetLamp(f, c * at(s[1], 0, s[2]) * turn(s[3]))
		end
		for i = 0, 5 do
			deco(f, V(0.3, 0.05, 16), c * at(6 + i * 7.4, 0.1, 33), rgb(206, 206, 200), M.Concrete)
		end
		for i = 0, 4 do
			deco(f, V(5, 0.5, 0.8), c * at(9.7 + i * 7.4, 0.3, 40), CONCRETE, M.Concrete)

		end
		local sign = model(f, "PlazaSign")
		solid(sign, V(1.4, 18, 1.4), c * at(39, 9, 8), rgb(150, 84, 58), M.Metal)
		local board = deco(sign, V(1, 8, 13), c * at(39, 20, 8), rgb(150, 34, 34), M.Metal)
		words(board, "FLATS\nPLAZA", rgb(255, 214, 120), nil, Enum.NormalId.Left, true)
		words(board, "FLATS\nPLAZA", rgb(255, 214, 120), nil, Enum.NormalId.Right, true)
		-- taco truck, with the window facing the lot
		local taco = c * at(27, 0, 4) * turn(-pi / 2)
		prop(model(f, "TacoTruck"), "TacoTruck", taco, 1.12, true):FindFirstChildOfClass("SurfaceAppearance").Color = rgb(196, 186, 168)
		local counter = deco(f, V(3, 0.3, 0.3), taco * at(0, 9.4, 8.8), rgb(236, 226, 190), M.Glass)
		local glow = Instance.new("PointLight")
		glow.Range, glow.Brightness, glow.Color, glow.Enabled = 22, 1.3, rgb(255, 214, 150), false
		glow.Parent = counter
		tag(counter, "NightNeon")
		trashCan(f, taco * at(5.5, 0, 11))
		bench(f, taco * at(-7, 0, 15) * turn(-pi / 2))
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
		junk(f, c * at(-24, 0, -3) * turn(0.2))
		graffiti(f, at(0, CURB + 4, -2.38), 4.6, "Mess2") -- back of the ATM
	end)
end

function B.blockSouthWest() -- 900 Flats Ave and a motel, with a lot behind them
	return stage("SW_FlatsAve", function(f)
		local c = at(-140, CURB, 140)
		ground(f, c, rgb(144, 142, 140), M.Asphalt)
		-- 900 Flats Ave: two worn-out apartment blocks with a gap between them
		for i, z in { -22, 22 } do
			local b = c * at(26, 0, z) * EAST
			local m = model(f, "FlatsAve900")
			mass(m, "Dingbat", b, V(38, 31, 32), i == 1 and rgb(186, 172, 152) or rgb(150, 160, 152))
			graffiti(m, b * at(8, 5, -16.3), 12, i == 1 and "TagFlats" or "ThrowHek")
			scrawl(m, b * turn(pi) * at(0, 0, -16), 36, 3)
			wallLamp(m, b * at(-12, 11, -14))
			if i == 1 then
				words(deco(m, V(10, 1.5, 0.3), b * at(8, 12.4, -16.2), rgb(58, 54, 50), M.Wood), "900 FLATS AVE", rgb(196, 184, 156))
			end
		end
		trashCan(f, c * at(38, 0, 0))
		junk(f, c * at(30, 0, 1.5) * turn(0.4))
		-- motel: two floors of doors along a walkway
		local m = model(f, "Motel")
		local b = c * at(-28, 0, 0) * WEST
		local wall = rgb(118, 172, 170)
		grime(solid(m, V(84, 22, 22), b * at(0, 11, 3), wall, M.Plaster), 0)
		scrawl(m, b * turn(pi) * at(0, 0, -14), 84, 6)
		for _, s in { -1, 1 } do
			scrawl(m, b * at(s * 42, 0, 3) * turn(-s * pi / 2), 21, 2)
		end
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
		wreck(f, c * at(-8, 0, 2) * turn(-0.1))
		junk(f, c * at(6.6, 0, -24) * turn(pi / 2))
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
		grime(solid(f, V(60, 22, 50), w * at(0, 11, 0), wall, M.Concrete), 0)
		for i = 2, 4 do
			local s, len = side(w, 60, 50, i)
			scrawl(f, s, len, 4)
			weeds(f, s, len)
		end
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
		junk(f, c * at(-24, 0, -6) * turn(0.2))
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
		-- closed roads at the edge of the map (none: every side has a district behind it now, so all four streets go on. Owner, Dec 19)
		for _, road in ROADS do
			for r = 0, -1 do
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
			local r = rng:NextNumber(500, 680)
			local h = rng:NextNumber(40, 110)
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
	terrain:SetMaterialColor(M.LeafyGrass, rgb(96, 90, 66))
	terrain:SetMaterialColor(M.Ground, rgb(108, 96, 78))
	terrain:SetMaterialColor(M.Sandstone, rgb(112, 98, 84))
	return B.hillSign()
end

-- The sign on the hill, the way the big one in LA stands: tall square white letters in one straight
-- line, every letter on the same level on a graded shelf cut into the slope, a steel frame behind each.
-- Only the letters and the shelf: B.hillSign() can be rerun on its own (then CityBuilder.streaming()).
B.SIGN = { z = -532, base = 64, tall = 44, wide = 30, stroke = 8, gap = 9, space = 26 }
-- each letter is boxes on its own grid (0..1 across, 0..1 up): { x0, y0, x1, y1 }, or a slanted
-- bar { "/", x0, y0, x1, y1 } from one point to the other. Thickness is SIGN.stroke.
local LETTERS = {
	L = { { 0, 0, 0.3, 1 }, { 0, 0, 1, 0.19 } },
	O = { { 0, 0, 0.29, 1 }, { 0.71, 0, 1, 1 }, { 0, 0, 1, 0.19 }, { 0, 0.81, 1, 1 } },
	S = { { 0, 0.81, 1, 1 }, { 0, 0.5, 0.29, 1 }, { 0, 0.41, 1, 0.59 }, { 0.71, 0, 1, 0.5 }, { 0, 0, 1, 0.19 } },
	D = { { 0, 0, 0.29, 1 }, { 0, 0.81, 0.8, 1 }, { 0, 0, 0.8, 0.19 }, { 0.71, 0.12, 1, 0.88 } },
	I = { { 0, 0, 1, 1 } },
	A = { { "/", 0.14, 0.05, 0.47, 0.9 }, { "/", 0.86, 0.05, 0.53, 0.9 }, { 0.2, 0.3, 0.8, 0.46 }, { 0.32, 0.82, 0.68, 1 } },
	B = { { 0, 0, 0.29, 1 }, { 0, 0.81, 0.76, 1 }, { 0, 0.41, 0.8, 0.59 }, { 0, 0, 0.82, 0.19 }, { 0.66, 0.56, 0.93, 0.89 }, { 0.71, 0.11, 1, 0.47 } },
}
function B.hillSign()
	local S = B.SIGN
	local terrain = workspace.Terrain
	local only = RaycastParams.new()
	only.FilterType = Enum.RaycastFilterType.Include
	only.FilterDescendantsInstances = { terrain }
	local function ground(x, z)
		local r = workspace:Raycast(V(x, 500, z), V(0, -700, 0), only)
		return r and r.Position.Y or 0
	end
	-- how wide the whole name is, so it sits in the middle
	local text = "LOS DIABLOS"
	local width = 0
	for letter in string.gmatch(text, ".") do
		width += letter == " " and S.space or ((letter == "I" and S.stroke + 3 or S.wide) + S.gap)
	end
	width -= S.gap
	local x0 = -width / 2
	-- the shelf: level dirt under the whole line, sloping down in front where the hill is lower
	for x = x0 - 12, x0 + width + 12, 4 do
		for dz = -14, 40, 4 do
			local z = S.z + dz
			local top = S.base - math.max(0, dz - 6) * 0.9 -- level for 20 studs, then down the slope
			local g = ground(x, z)
			if top > g + 0.5 then
				terrain:FillBlock(CFrame.new(x, (g - 4 + top) / 2, z), V(4.2, top - g + 4, 4.2), M.Ground)
			end
		end
	end
	return stage("HillSign", function(f)
		local paint = { rgb(234, 231, 222), rgb(228, 226, 218), rgb(236, 232, 220), rgb(226, 223, 214) }
		local steel = rgb(68, 66, 62)
		local x, n = x0, 0
		for letter in string.gmatch(text, ".") do
			if letter == " " then
				x += S.space
				continue
			end
			n += 1
			local w = letter == "I" and S.stroke + 3 or S.wide
			local face = paint[n % #paint + 1]
			local function point(u, v)
				return V(x + u * w, S.base + v * S.tall, S.z)
			end
			-- the sheet-metal letter, 2 studs deep, standing straight up
			for _, b in LETTERS[letter] do
				if b[1] == "/" then
					local a, c = point(b[2], b[3]), point(b[4], b[5])
					local bar = deco(f, V(S.stroke, (c - a).Magnitude, 2), CFrame.new(), face, M.SmoothPlastic)
					bar.CFrame = CFrame.fromMatrix((a + c) / 2, (c - a).Unit:Cross(V(0, 0, 1)), (c - a).Unit)
				else
					local a, c = point(b[1], b[2]), point(b[3], b[4])
					deco(f, V(c.X - a.X, c.Y - a.Y, 2), CFrame.new((a + c) / 2), face, M.SmoothPlastic)
				end
			end
			-- grime: a darker band where the rain runs off the bottom
			deco(f, V(w, 2.4, 2.06), CFrame.new(x + w / 2, S.base + 1.2, S.z), face:Lerp(rgb(120, 108, 92), 0.35), M.SmoothPlastic).Transparency = 0.5
			-- the frame behind it: legs into the hill, rails across, a brace
			local back = S.z - 4
			local legs = letter == "I" and { 0.5 } or { 0.2, 0.8 }
			for _, u in legs do
				local lx = x + u * w
				local g = ground(lx, back)
				local top = S.base + S.tall - 3
				deco(f, V(1.2, top - g + 3, 1.2), CFrame.new(lx, (top + g - 3) / 2, back), steel, M.Metal)
				deco(f, V(1, 1, 3.2), CFrame.new(lx, top - 2, S.z - 2.4), steel, M.Metal) -- arm to the letter
				deco(f, V(1, 1, 3.2), CFrame.new(lx, S.base + 6, S.z - 2.4), steel, M.Metal)
			end
			for _, v in { 0.3, 0.75 } do
				deco(f, V(w * 0.75, 0.8, 0.8), CFrame.new(x + w / 2, S.base + v * S.tall, back), steel, M.Metal)
			end
			if #legs == 2 then
				local a, c = V(x + 0.2 * w, S.base + 0.3 * S.tall, back), V(x + 0.8 * w, S.base + 0.75 * S.tall, back)
				local brace = deco(f, V(0.7, (c - a).Magnitude, 0.7), CFrame.new(), steel, M.Metal)
				brace.CFrame = CFrame.fromMatrix((a + c) / 2, (c - a).Unit:Cross(V(0, 0, 1)), (c - a).Unit)
			end
			x += w + S.gap
		end
		-- a dirt service track along the shelf, in front of the letters
		deco(f, V(width + 20, 0.2, 6), CFrame.new(0, S.base + 0.1, S.z + 5), rgb(120, 104, 84), M.Ground)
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

	-- the dealer: a real person in a hoodie (the game moves him between spots)
	local dealer = game:GetService("ServerStorage").CityAssets.Dealer:Clone()
	dealer.Name = "BlackMarket"
	local old = workspace:FindFirstChild("BlackMarket")
	if old then
		old:Destroy()
	end
	dealer:PivotTo(at(16.5, y + dealer:GetAttribute("StandHeight"), -148.5) * SOUTH)
	dealer.Parent = workspace

	-- where he hangs out (docs/art/dealer-hidden-spots.png): back to a wall, one warm lamp over him
	-- (FlatsBuilder.hideouts dresses each one). Car = where his sedan fits, trunk toward him; none in the alleys.
	local spots = {
		["1187 Calle Ceniza (back alley)"] = { at(16.5, y, -148.5) * SOUTH, V(0, 4, -140), "in the alley behind 1187 Calle Ceniza, between the pawn shop and the laundromat" },
		["Under the Ceniza Overpass"] = { at(438, 0.3, -241.2) * SOUTH, V(430, 4, -232), "under the freeway, where Calle Ceniza goes under R7. Look for his car", V(-14, 0, 4), 90 },
		["Behind the warehouse on Rust St"] = { at(-134, y, -169) * NORTH, V(-126, 4, -176), "round the back of the warehouse on Rust St, against the back wall. Keep it down, the police substation is right next door", V(12, 0, -7.5), 270 },
		["42 Ash Alley"] = { at(132.6, y, -158) * EAST, V(140, 4, -150), "in Ash Alley, between the big apartment blocks" },
		["Behind 900 Flats Ave"] = { at(-134.4, y, 150) * WEST, V(-140, 4, 146), "in the lot behind 900 Flats Ave, by the Palm Motel" },
		-- Port Diablo (PortBuilder): his back to the end of the rusty boxes by Terminal 4's south fence
		["Terminal 4 container yard"] = { at(-1238.6, 0.6, 306) * EAST, V(-1232, 4, 306), "at the port. Terminal 4, in through the truck gate off Port Fwy, at the end of the rusty containers by the south fence. Look for his car", V(10.6, 0, -10), 0 },
	}
	for _, p in workspace.DealerSpots:GetChildren() do
		if not spots[p.Name] then
			p:Destroy()
		end
	end
	for name, s in spots do
		local p = workspace.DealerSpots:FindFirstChild(name)
		if not p then
			p = deco(workspace.DealerSpots, V(4, 0.2, 4), s[1], DARK)
			p.Name, p.Transparency = name, 1
		end
		p.CFrame = s[1]
		p:SetAttribute("Area", s[2])
		p:SetAttribute("Hint", s[3])
		p:SetAttribute("Lamp", true) -- the spot has its own light: no lantern
		p:SetAttribute("Car", s[4] and at(s[1].X + s[4].X, 0.67, s[1].Z + s[4].Z) * CFrame.Angles(0, math.rad(s[5]), 0) or nil)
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

-- Every door you can rent: an invisible part in front of the real door, a number
-- plate and a FOR RENT sign (the game hides the sign while somebody lives there).
-- doors = { x along the wall, which wall, add a door model }
local RENTALS = {
	Bungalow = { size = "House", doors = { { 6, NORTH, true } } },
	Craftsman = { size = "House", doors = { { 0, NORTH, false } } },
	Duplex = { size = "Studio", doors = { { 6, NORTH, false }, { -6, NORTH, false } } },
	Dingbat = { size = "Studio", doors = { { 5, WEST, true }, { -5, EAST, true } } },
	BrickWalkup = { size = "Studio", doors = { { 6, SOUTH, true }, { -6, SOUTH, true } } },
}

function B.homes()
	local old = workspace:FindFirstChild("Homes")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Homes"
	local units = {} -- [building address] = how many doors so far
	local buildings = {}
	for _, p in workspace.City:GetDescendants() do
		if p:IsA("MeshPart") and RENTALS[p.Name] then
			table.insert(buildings, p)
		end
	end
	table.sort(buildings, function(a, b)
		return a.Position.X * 1000 + a.Position.Z < b.Position.X * 1000 + b.Position.Z
	end)
	for _, p in buildings do
		local info = RENTALS[p.Name]
		local base = p.CFrame * at(0, -p.Size.Y / 2, 0)
		local street, number
		if p.Name == "Dingbat" then
			street, number = "Flats Ave", 900
		elseif p.Name == "BrickWalkup" then
			street, number = p.Position.X < 80 and "Calle Ceniza" or "Ash St", p.Position.X < 80 and 1187 or 42
		else
			local look = p.CFrame.LookVector.X
			street = p.Position.X < 0 and (look < 0 and "Rust St" or "Flats Ave") or (look < 0 and "Diablo Ave" or "Palmera Blvd")
			number = 400 + math.floor((p.Position.Z + 70) / 2) * 2 + (look > 0 and 1 or 0)
		end
		for _, d in info.doors do
			local building = number .. " " .. street
			units[building] = (units[building] or 0) + 1
			local several = #info.doors > 1
			local address = several and (building .. " #" .. units[building]) or building
			-- find the wall, then the step in front of it
			local out = base * d[2] * at(d[1], 4.4, 0)
			local only = RaycastParams.new()
			only.FilterType = Enum.RaycastFilterType.Include
			only.FilterDescendantsInstances = { p }
			local hit = workspace:Raycast((out * at(0, 0, -40)).Position, out.LookVector * -60, only)
			if not hit then
				warn("no wall for " .. address)
				continue
			end
			local face = CFrame.lookAt(hit.Position, hit.Position + out.LookVector)
			local step = workspace:Raycast((face * at(0, 0, -1.6)).Position, V(0, -8, 0))
			local ground = face * at(0, (step and step.Position.Y or CURB) - hit.Position.Y, 0)
			local door = deco(folder, V(4, 7.6, 0.6), ground * at(0, 3.8, -0.2), DARK, M.SmoothPlastic)
			door.Name = address
			door.Transparency = 1
			door:SetAttribute("Address", address)
			door:SetAttribute("Size", info.size)
			if d[3] then
				local looks = prop(door, "AptDoor", ground * at(0, 0, -0.1))
				looks.Name = "Looks"
			end
			local plate = deco(door, V(1.5, 0.7, 0.12), ground * at(2.9, 5.6, -0.15), rgb(40, 38, 36), M.Metal)
			plate.Name = "Number"
			words(plate, several and ("#" .. units[building]) or tostring(number), rgb(206, 196, 170), Enum.Font.Oswald)
			local sign
			if info.size == "House" then -- a board in the yard, by the path
				local yard = base * at(5.5, 0.3, -p.Size.Z / 2 - 4.5) * turn(0.12)
				sign = deco(door, V(3.4, 2, 0.2), yard * at(0, 2.6, 0), rgb(214, 206, 188), M.Wood)
				for _, x in { -1.3, 1.3 } do
					deco(sign, V(0.22, 3.6, 0.22), yard * at(x, 1.8, 0.16), WOOD, M.Wood)
				end
			else -- a sheet taped to the door
				sign = deco(door, V(1.8, 1.3, 0.06), ground * at(0, 5.4, -0.62) * CFrame.Angles(0, 0, 0.05), rgb(220, 214, 198), M.Cardboard)
			end
			sign.Name = "ForRent"
			words(sign, "FOR RENT", rgb(176, 44, 36), Enum.Font.Oswald)
		end
	end
	-- the three bays at the warehouse: you rent the whole roll-up gate (B.WAREHOUSE, the bay's Room is behind it)
	for i, x in BAYS do
		local ground = WAREHOUSE * at(x, WH.Floor, -WH.D / 2 - 0.35)
		local door = deco(folder, V(4, 7.6, 0.6), ground * at(0, 3.8, 0), DARK, M.SmoothPlastic)
		door.Name, door.Transparency = "Rust St Warehouse #" .. i, 1
		door:SetAttribute("Address", door.Name)
		door:SetAttribute("Size", "Warehouse")
		local sign = deco(door, V(3.4, 2, 0.08), ground * at(2.6, 6.4, -0.12) * CFrame.Angles(0, 0, -0.04), rgb(206, 198, 176), M.Cardboard)
		sign.Name = "ForRent"
		words(sign, "FOR RENT", rgb(176, 44, 36), Enum.Font.Oswald)
	end
	folder.Parent = workspace
	return #folder:GetChildren() .. " homes"
end

-- Ray's used cars: four stalls in front of the plaza. Invisible pads say where the game
-- stands the cars and Ray himself (Server.Cars), and every car has a painted price board.
function B.carLot()
	local old = workspace:FindFirstChild("CarLot")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "CarLot"
	local c = at(0, CURB, 0)
	local function pad(name, cf)
		local p = deco(f, V(2, 0.2, 2), cf * at(0, 0.1, 0), DARK, M.SmoothPlastic)
		p.Name, p.Transparency, p.CanQuery = name, 1, false
	end
	for _, s in { { "Sedan", 10.2, "$1,800", "RUNS GREAT", 0.04 }, { "Suv", 18.6, "$4,200", "4X4  COLD AC", -0.05 }, { "Van", 27.6, "$5,200", "1 OWNER", 0.02 }, { "Box", 37.3, "$11,000", "WORK TRUCK", -0.03 } } do
		pad(s[1], c * at(s[2], 0, 31.5) * turn(pi + s[5]))
		local board = deco(f, V(2.6, 2.7, 0.16), c * at(s[2] + s[5] * 12, 1.5, 41.9) * turn(pi + s[5] * 4) * CFrame.Angles(math.rad(13), 0, 0), rgb(206, 196, 168), M.Wood)
		board.Name = s[1] .. "Price"
		words(board, s[3] .. "\n" .. s[4], s[2] % 2 < 1 and rgb(150, 38, 30) or rgb(34, 44, 66), Enum.Font.PermanentMarker)
		deco(f, V(2.6, 2.7, 0.16), board.CFrame * at(0, 0.02, 0.62) * CFrame.Angles(math.rad(-26), 0, 0), rgb(150, 136, 108), M.Wood)
	end
	pad("Ray", c * at(4, 0, 39.4) * turn(pi + 0.5))
	local sign = model(f, "RaySign")
	for _, x in { 5, 23 } do
		solid(sign, V(0.5, 12.6, 0.5), c * at(x, 6.3, 22.6), WOOD, M.Wood)
	end
	local board = deco(sign, V(19, 4.2, 0.3), c * at(14, 10.4, 22.9) * turn(pi) * CFrame.Angles(0, 0, 0.012), rgb(176, 162, 124), M.WoodPlanks)
	words(board, "RAY'S AUTOS\nCASH CARS   WE BUY JUNK", rgb(140, 34, 28), Enum.Font.PermanentMarker)
	f.Parent = workspace
	return "car lot"
end

-- Nando's corner: the Rust St yard, between bay 1 and the containers. "Pad" is where a car
-- has to stand, "Nando" is where he stands (Server.Theft).
function B.chopShop()
	local old = workspace:FindFirstChild("ChopShop")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "ChopShop"
	local c = at(-116, CURB, -112.5)
	local function pad(name, size, cf)
		local p = deco(f, size, cf, DARK, M.SmoothPlastic)
		p.Name, p.Transparency, p.CanQuery = name, 1, false
		return p
	end
	pad("Pad", V(13, 0.2, 17), c * at(0, 0.1, 0))
	pad("Nando", V(2, 0.2, 2), c * at(8.6, 0.1, -5.6) * EAST) -- out front: between the cars and the job crates, their prompts beat his
	local oil = deco(f, V(12, 0.03, 15), c * at(0, 0.04, 0), rgb(88, 84, 82), M.Asphalt)
	picture(oil, "GroundGrime", Enum.NormalId.Top, 14, 14, 0)
	-- a tarp on four pipes, so nobody sees in from the roofs
	for _, x in { -6.9, 6.9 } do
		for _, z in { -8.6, 8.6 } do
			solid(f, V(0.35, 10.4, 0.35), c * at(x, 5.2, z), rgb(112, 96, 84), M.CorrodedMetal)
		end
		deco(f, V(0.25, 0.25, 17.4), c * at(x, 10.3, 0), rgb(112, 96, 84), M.CorrodedMetal)
	end
	for i, z in { -6.6, -2.2, 2.2, 6.6 } do
		local s = deco(f, V(14.6, 0.08, 4.8), c * at(0, 10.2 + (i % 2) * 0.16, z) * CFrame.Angles(i % 2 == 0 and 0.09 or -0.09, 0, 0), rgb(122, 132, 138), M.Fabric)
		s.Name = "Tarp"
	end
	deco(f, V(0.08, 1.9, 17), c * at(7, 9.25, 0) * CFrame.Angles(0, 0, 0.05), rgb(118, 128, 134), M.Fabric)
	prop(f, "ToolChest", c * at(5.7, 0, -2.4) * WEST, nil, true)
	prop(f, "EngineHoist", c * at(-3.2, 0, -11.4) * turn(0.3), nil, true)
	for i, s in { { 4.6, -10.6, 4 }, { 1.7, -11.8, 2 }, { 5.9, 6.6, 3 } } do -- wheels nobody's asking about
		local high, assets = 0, game:GetService("ServerStorage").CityAssets
		for k = 0, s[3] - 1 do
			local wheel = assets[k % 2 == 0 and "MotorSuvWheel" or "MotorSedanWheel"]:Clone()
			wheel.Name, wheel.Anchored, wheel.CanCollide = "Tire", true, true
			local thick = wheel.Size.X
			wheel.CFrame = c * at(s[1] + (k % 2) * 0.16, high + thick / 2, s[2] - (k % 3) * 0.12) * turn(k * 1.3) * CFrame.Angles(0, 0, pi / 2)
			wheel.Parent = f
			high += thick
		end
	end
	-- doors and a bumper, off somebody else's car
	for i, x in { 2.2, 3.3 } do
		deco(f, V(4.2, 3.2, 0.22), c * at(x, 1.7, -13.6 + i * 0.3) * CFrame.Angles(-0.22, 0.1 * i, 0), i == 1 and rgb(96, 60, 54) or rgb(96, 106, 120), M.Metal)
	end
	-- the work light
	local lamp = deco(f, V(1.8, 0.3, 0.7), c * at(0, 9.6, -1), rgb(236, 226, 196), M.Glass)
	deco(f, V(2.1, 0.22, 1), c * at(0, 9.82, -1), DARK, M.Metal)
	local light = Instance.new("SpotLight")
	light.Face, light.Angle, light.Range = Enum.NormalId.Bottom, 130, 24
	light.Brightness, light.Color, light.Enabled = 2.6, rgb(255, 196, 128), false
	light.Parent = lamp
	tag(lamp, "NightNeon")
	f.Parent = workspace
	return "chop shop"
end

-- Corners you can open: a wire across the street between two poles. The game hangs
-- the shoes at "Wire"; buyers line up along the sidewalk from the pole.
local SHOE_SPOTS = { -- address, which way the street runs, the street, how far along it, side
	{ "Flats Ave, by the 900 building", "V", -70, 144, -1 },
	{ "Flats Ave, across from the plaza", "V", -70, 2, -1 },
	{ "Diablo Ave, by Ash Alley", "V", 70, -136, 1 },
	{ "Diablo Ave, by the plaza", "V", 70, 0, -1 },
	{ "Ash St, by the pawn shop", "H", -70, 10, -1 },
	{ "7th St, by Diablo Freight", "H", 70, 136, 1 },
	{ "7th St, by the gas station", "H", 70, 0, 1 },
	{ "Ash St, by the warehouse", "H", -70, -135, -1 },
	{ "Palmera Blvd, by the market", "V", 210, -152, 1 },
	{ "Palmera Blvd, by the strip mall", "V", 210, 21, 1 },
	{ "7th St, by Morales Row", "H", 70, 306, 1 },
	{ "Rust St, by the tire shop", "V", -210, -116, -1 },
	{ "Rust St, by Las Palmas", "V", -210, 18, -1 },
	{ "7th St, by Cypress Row", "H", 70, -294, 1 },
	{ "Calle Ceniza, by the salvage yard", "H", -210, -262, -1 },
	{ "Calle Ceniza, by Ceniza Courts", "H", -210, -118, -1 },
	{ "Calle Ceniza, by the laundromat", "H", -210, 22, -1 },
	{ "Calle Ceniza, by Ash Terrace", "H", -210, 126, -1 },
	{ "Calle Ceniza, by the corner store", "H", -210, 300, -1 },
	{ "Frontera St, by the 2032 house", "H", 350, -174, 1 },
	{ "Frontera St, by the 2112 house", "H", 350, 120, 1 },
	{ "Frontera St, by the 2160 house", "H", 350, 290, 1 },
	-- Barrio Ceniza (CenizaBuilder): one on every block
	{ "Calle Ceniza, east of Mesquite", "H", -210, 540, -1 },
	{ "Calle Ceniza, across from the rectory", "H", -210, 690, -1 },
	{ "Calle Ceniza, by Ocotillo", "H", -210, 850, -1 },
	{ "Calle Ceniza, by the east towers", "H", -210, 990, -1 },
	{ "Calle San Miguel, west end", "H", -70, 535, -1 },
	{ "Calle San Miguel, by the church", "H", -70, 655, -1 },
	{ "Calle San Miguel, by Ocotillo", "H", -70, 815, -1 },
	{ "Calle San Miguel, by Yucca", "H", -70, 955, -1 },
	{ "Calle San Miguel, by the panadería", "H", -70, 590, 1 },
	{ "Calle San Miguel, by the carnicería", "H", -70, 745, 1 },
	{ "Calle San Miguel, by the strip mall", "H", -70, 885, 1 },
	{ "Calle San Miguel, by the mercado", "H", -70, 1025, 1 },
	-- the Industrial Belt (BeltBuilder)
	{ "Boxcar St, by the warehouse", "H", -1190, -1290, -1 },
	{ "Tallow St, by the loading docks", "H", -1050, -1226, 1 },
	{ "Seawall Rd, by D1", "V", -1330, -985, 1 },
	{ "Rivet St, by Pacific Scrap", "H", -770, -1286, -1 },
	{ "Cinder St, by the truck yard", "H", -630, -1100, 1 },
	{ "Gantry St, by the recycler", "H", -490, -1280, 1 },
	-- Kingsdale (KingsdaleBuilder)
	{ "Ash St, by Miss Odessa's", "H", -70, -855, 1 },
	{ "Ash St, by Uptown Cuts", "H", -70, -680, 1 },
	{ "Ash St, across from Kings Plaza", "H", -70, -575, -1 },
	{ "Calle Ceniza, behind New Hope", "H", -210, -700, -1 },
	{ "7th St, by Zanja St", "H", 70, -850, -1 },
	{ "Cerco Ave, by the courts", "V", -630, -150, 1 },
	{ "Polvo St, by Riverside Courts", "V", -770, -280, -1 },
	-- Jade Row (JadeBuilder)
	{ "Jade Row, by Happy Dumpling", "H", -1190, 700, -1 },
	{ "Jade Row, by the night market", "H", -1190, 640, 1 },
	{ "Jade Row, by Lotus Center", "H", -1190, 940, 1 },
	{ "Lantern St, by the courts", "H", -1050, 600, 1 },
	{ "Hill St, by Orchid Towers", "H", -910, 980, -1 },
	{ "Bamboo St, by Lotus Center", "V", 770, -1120, 1 },
	-- Downtown (DowntownBuilder)
	{ "Civic Blvd, between the lofts", "H", -1050, -420, 1 },
	{ "Rust St, behind Civic Square", "V", -210, -975, -1 },
	{ "Mercantile St, by Rust St", "H", -1190, -150, -1 },
	{ "Summit St, by the parking garage", "H", -1330, 280, 1 },
	{ "Ledger St, behind the lofts", "V", -490, -1120, 1 },
	{ "Kingsdale Ave, by Artists Lofts", "V", -350, -990, -1 },
}
function B.shoeSpots()
	local old = workspace:FindFirstChild("ShoeSpots")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "ShoeSpots"
	for _, s in SHOE_SPOTS do
		local road, along, side = s[3], s[4], s[5]
		local function point(across, y)
			return s[2] == "V" and V(road + across, y, along) or V(along, y, road + across)
		end
		local near, far = point(side * 19.6, CURB), point(-side * 19.6, CURB)
		local spot = deco(folder, V(1.4, 6, 1.4), CFrame.lookAt(near, V(far.X, near.Y, far.Z)) * at(0, 3, 0), DARK)
		spot.Name = s[1]
		spot.Transparency = 1
		spot:SetAttribute("Address", s[1])
		local tops = {}
		for _, foot in { near, far } do
			local pole = model(spot, "WirePole")
			cyl(pole, 21, 0.7, CFrame.new(foot) * at(0, 10.5, 0), rgb(92, 74, 58), M.Wood)
			deco(pole, V(0.5, 0.5, 0.5), CFrame.new(foot) * at(0, 20.6, 0), STEEL, M.Metal)
			table.insert(tops, foot + V(0, 20.4, 0))
		end
		spot:SetAttribute("Wire", wire(spot, tops[1], tops[2]))
	end
	folder.Parent = workspace
	return #SHOE_SPOTS .. " corners"
end

-- Shops: every one is a real room you walk into off the sidewalk. The ground floor
-- of the building gets carved out, the painted-on window becomes glass, the door is
-- open, and the room gets furniture, light and things to buy. The game (Shops) puts
-- the owner behind the counter and sells what's at each "Buy" spot.
-- Coordinates inside: x across (the door is on the + side), z into the building.
local SHOP_DEPTH, SHOP_HEIGHT = 20, 10.5
local TILE, LINO, BOARDS = M.CeramicTiles, M.Concrete, M.WoodPlanks

local function carve(part, spot, lo, hi) -- takes a box out of a solid block
	local turned = spot:ToObjectSpace(part.CFrame)
	local r, half = turned.Position, part.Size / 2
	local e = V(
		math.abs(turned.RightVector.X) * half.X + math.abs(turned.LookVector.X) * half.Z, half.Y,
		math.abs(turned.RightVector.Z) * half.X + math.abs(turned.LookVector.Z) * half.Z)
	local a, b = r - e, r + e
	local function piece(from, to)
		local size = to - from
		if size.X < 0.05 or size.Y < 0.05 or size.Z < 0.05 then
			return
		end
		local p = part:Clone()
		local own = part.CFrame:VectorToObjectSpace(spot:VectorToWorldSpace(size))
		p.Size = V(math.abs(own.X), math.abs(own.Y), math.abs(own.Z))
		p.CFrame = part.CFrame.Rotation + spot:PointToWorldSpace((from + to) / 2)
		for _, t in p:GetChildren() do
			if t:IsA("Texture") then
				t.OffsetStudsV += b.Y - to.Y -- keeps the dirt lined up
			end
		end
		p.Parent = part.Parent
	end
	local top = math.min(hi.Y, b.Y)
	piece(V(a.X, top, a.Z), b)
	piece(a, V(math.min(lo.X, b.X), top, b.Z))
	piece(V(math.max(hi.X, a.X), a.Y, a.Z), V(b.X, top, b.Z))
	piece(V(math.max(lo.X, a.X), a.Y, hi.Z), V(math.min(hi.X, b.X), top, b.Z))
	part:Destroy()
end

local function near(a, b, slack)
	return (a - b).Magnitude < (slack or 0.15)
end

local function openShop(spot, w, floorY, look)
	local city = cityFolder()
	local lo, hi = V(-w / 2 + 1, -0.1, -1), V(w / 2 - 1, SHOP_HEIGHT, SHOP_DEPTH)
	local front = {} -- what's bolted to the front of this shop
	for _, p in city:GetDescendants() do
		if p:IsA("Part") then
			local at0 = spot:PointToObjectSpace(p.Position)
			if math.abs(at0.X) < 80 and at0.Z > -2 and at0.Z < 40 then
				local e = spot:VectorToObjectSpace(p.CFrame:VectorToWorldSpace(p.Size))
				local ex, ez = math.abs(e.X) / 2, math.abs(e.Z) / 2
				if ez > 7 and at0.X - ex < hi.X - 0.5 and at0.X + ex > lo.X + 0.5 and at0.Z - ez < 5 and at0.Z - ez > -1.5 and at0.Z + ez > 10
					and at0.Y - p.Size.Y / 2 < 9 and at0.Y + p.Size.Y / 2 > 0.3 then
					carve(p, spot, lo, hi)
				elseif math.abs(at0.Z) < 1 and math.abs(at0.X) < w / 2 then
					table.insert(front, { p, at0 })
				end
			end
		end
	end
	local glassW = w - 7.5
	for _, f in front do
		local p, r = f[1], f[2]
		if near(r, V(0, 5.2, 0)) or near(r, V(w / 2 - 3.1, 4.3, -0.06)) or near(r, V(w / 2 - 4.3, 4, -0.4)) then
			p:Destroy() -- the wall behind, the painted door and its handle
		elseif near(r, V(-2.2, 5.3, -0.06)) and math.max(p.Size.X, p.Size.Z) > 5 then
			game:GetService("CollectionService"):RemoveTag(p, "NightWindow")
			p.Name = "ShopGlass"
			p.Material, p.Color, p.Transparency, p.Reflectance = M.Glass, rgb(96, 108, 108), 0.87, 0.05
			p.Size = V(glassW, 7.4, 0.12)
			p.CanCollide, p.CanQuery = true, false
		elseif near(r, V(-2.2, 0.85, -0.2)) then
			p.CanCollide, p.CanQuery = true, true
		end
	end

	local f = Instance.new("Folder")
	f.Name = "Inside"
	local c = spot * at(0, floorY, 0)
	local mid = SHOP_DEPTH / 2
	-- floor, walls, ceiling
	picture(solid(f, V(w - 2, 0.5, SHOP_DEPTH + 0.5), c * at(0, -0.19, mid - 0.25), look.floor, look.ground), "GroundGrime", Enum.NormalId.Top, 22, 22, 0.35)
	local h = SHOP_HEIGHT - floorY
	local function wall(size, cf, face)
		local p = deco(f, size, cf, look.wall, M.Plaster)
		picture(p, "WallGrime", face, 20, h, 0.35)
		return p
	end
	wall(V(w - 2, h, 0.12), c * at(0, h / 2, SHOP_DEPTH - 0.06), Enum.NormalId.Front)
	wall(V(0.12, h, SHOP_DEPTH), c * at(-w / 2 + 1.06, h / 2, mid), Enum.NormalId.Right)
	wall(V(0.12, h, SHOP_DEPTH), c * at(w / 2 - 1.06, h / 2, mid), Enum.NormalId.Left)
	deco(f, V(w - 2, 1.2, 0.2), c * at(0, 0.6, SHOP_DEPTH - 0.12), look.trim, M.Wood)
	for _, x in { -1, 1 } do
		deco(f, V(0.2, 1.2, SHOP_DEPTH), c * at(x * (w / 2 - 1.12), 0.6, mid), look.trim, M.Wood)
	end
	deco(f, V(w - 2, 0.1, SHOP_DEPTH), c * at(0, h - 0.06, mid), rgb(156, 152, 140), M.Plaster)
	for z = 4, SHOP_DEPTH - 2, 4 do -- the grid of a cheap dropped ceiling
		deco(f, V(w - 2, 0.06, 0.12), c * at(0, h - 0.13, z), rgb(120, 118, 110), M.Metal)
	end
	for x = -w / 2 + 3, w / 2 - 2, 4 do
		deco(f, V(0.12, 0.06, SHOP_DEPTH), c * at(x, h - 0.13, mid), rgb(120, 118, 110), M.Metal)
	end
	-- above the glass and the door, and the frame around the way in
	solid(f, V(w - 2.6, h + floorY - 9, 0.4), spot * at(0, (SHOP_HEIGHT + 9) / 2, 0.1), DARK, M.Metal)
	solid(f, V(0.35, 9, 0.5), spot * at(w / 2 - 5.9, 4.5, 0), DARK, M.Metal)
	-- the door itself, propped open against the wall
	local leaf = spot * at(w / 2 - 1.55, 4.3, 1.9)
	local glass = deco(f, V(0.12, 7.2, 3), leaf, rgb(150, 168, 170), M.Glass)
	glass.Transparency = 0.7
	for _, e in { { V(0.2, 0.5, 3.4), at(0, 3.8, 0) }, { V(0.2, 0.7, 3.4), at(0, -3.7, 0) }, { V(0.2, 8, 0.3), at(0, 0, 1.6) }, { V(0.2, 8, 0.3), at(0, 0, -1.6) }, { V(0.3, 1.6, 0.12), at(-0.16, -0.3, 1.3) } } do
		deco(f, e[1], leaf * e[2], rgb(70, 70, 70), M.Metal)
	end
	-- buzzing tubes
	local n = w > 24 and 2 or 1
	for ix = 1, n do
		for _, z in { 5.5, 14.5 } do
			local x = (ix - (n + 1) / 2) * (w - 4) / n
			deco(f, V(4.6, 0.25, 0.9), c * at(x, h - 0.25, z), rgb(170, 168, 160), M.Metal)
			local tube = deco(f, V(4.2, 0.12, 0.5), c * at(x, h - 0.42, z), look.light or rgb(226, 232, 210), M.Neon)
			local light = Instance.new("SurfaceLight")
			light.Face, light.Angle, light.Range, light.Brightness = Enum.NormalId.Bottom, 170, 17, 1.15
			light.Color = look.light or rgb(226, 232, 210)
			light.Parent = tube
			local low = Instance.new("Attachment") -- what bounces back up to the ceiling
			low.Position = V(0, -4.5, 0)
			low.Parent = tube
			local glow = Instance.new("PointLight")
			glow.Range, glow.Brightness, glow.Color = 16, 0.55, light.Color
			glow.Parent = low
		end
	end
	return f, c
end
B.openShop = openShop

local SHOPS
function B.shops(only)
	local folder = workspace:FindFirstChild("Shops") or Instance.new("Folder")
	folder.Name = "Shops"
	for _, s in SHOPS do
		if not only or s[1] == only then
			local old = folder:FindFirstChild(s[1])
			if old then
				old:Destroy()
			end
			local spot = deco(folder, V(1, 1, 1), CFrame.new(s[2]) * turn(math.rad(s[3])), DARK)
			spot.Name = s[1]
			spot.Transparency = 1
			spot:SetAttribute("Name", s[1])
			spot:SetAttribute("Width", s[4])
			spot:SetAttribute("Chain", s[5] or false)
			spot:SetAttribute("Floor", s[6] or 0)
			local inside, c = openShop(spot.CFrame, s[4], s[6] or 0, s[7])
			inside.Parent = spot
			if s[8] then
				s[8](inside, c, s[4], spot)
			end
		end
	end
	folder.Parent = workspace
	return #SHOPS .. " shops"
end

-- What's in the rooms. Props stand with their front to the street unless turned.
local LEFT_WALL, RIGHT_WALL = -90, 90 -- facing into the room from that side

local function put(f, c, name, x, z, degrees, size, y, tips)
	local p = game:GetService("ServerStorage").CityAssets[name]:Clone()
	p.Size = size or p.Size
	p.CFrame = c * at(x, (y or 0) + p.Size.Y / 2, z) * turn(math.rad(degrees or 0))
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, true, false, true
	p:SetAttribute("Tips", tips or nil) -- goes over when somebody wrecks the place
	p.Parent = f
	return p
end

local function stock(f, c, name, x, y, z) -- where you stand to buy it
	local p = deco(f, V(0.6, 0.6, 0.6), c * at(x, y, z), DARK)
	p.Transparency = 1
	p.Name = "Stock"
	p:SetAttribute("Stock", name)
end

local function counter(f, c, spot, x, z, long, name, high)
	put(f, c, name or "Counter", x, z, 0, V(long, high or 3.4, 2.2))
	put(f, c, "Register", x + long / 2 - 1.3, z, 180, V(1.35, 1.3, 1.6), high or 3.4)
	spot:SetAttribute("Home", V(x, 0, z + 2.5))
end

local function mirror(f, c, x, z, w2, degrees)
	local m = c * at(x, 5.2, z) * turn(math.rad(degrees))
	deco(f, V(w2 + 0.3, 4.3, 0.1), m, rgb(60, 52, 44), M.Wood)
	local glass = deco(f, V(w2, 4, 0.12), m * at(0, 0, -0.03), rgb(62, 68, 70), M.Glass)
	glass.Reflectance = 0.35
	return glass
end

local function seats(f, c, x, z, n, degrees) -- a row of cheap chairs
	local m = c * at(x, 0, z) * turn(math.rad(degrees))
	for k = 1, n do
		local s2 = m * at((k - (n + 1) / 2) * 2, 0, 0)
		solid(f, V(1.7, 0.2, 1.6), s2 * at(0, 1.7, 0), rgb(98, 44, 38), M.Leather)
		deco(f, V(1.7, 1.6, 0.2), s2 * at(0, 2.7, 0.75), rgb(98, 44, 38), M.Leather)
		for _, lx in { -0.7, 0.7 } do
			deco(f, V(0.12, 1.7, 1.4), s2 * at(lx, 0.85, 0), rgb(70, 70, 70), M.Metal)
		end
	end
end

local function cooler(f, c, x, z, n, degrees, key)
	local m = turn(math.rad(degrees))
	for k = 1, n do
		local off = m * V((k - (n + 1) / 2) * 3.3, 0, 0)
		put(f, c, "Fridge", x + off.X, z + off.Z, degrees, V(3.2, 7, 3))
	end
	local face = m * V(0, 0, -2)
	stock(f, c, key or "Fridge", x + face.X, 3, z + face.Z)
end

local function mart(f, c, w, spot, coolers) -- coolers = how deep in the middle of them is
	local W = w / 2 - 1.1
	counter(f, c, spot, w / 2 - 7, 14.6, 7)
	cooler(f, c, -W + 1.6, coolers or 8.6, w > 24 and 4 or 3, LEFT_WALL)
	for r = 1, w > 24 and 2 or 1 do
		local x = r == 1 and (w > 24 and -4.4 or -1.4) or 2.6
		put(f, c, "SnackShelf", x - 0.95, 7, RIGHT_WALL, V(6, 4.6, 1.9), 0, true)
		put(f, c, "SnackShelf", x + 0.95, 7, LEFT_WALL, V(6, 4.6, 1.9), 0, true)
		stock(f, c, "Snacks", x + 2, 2.6, 7)
	end
	put(f, c, "Counter", -W + 3.6, 18.5, 0, V(6, 3.2, 2))
	put(f, c, "CoffeeMachine", -W + 2.2, 18.6, 0, V(2, 2, 1.7), 3.2)
	put(f, c, "BakeryCase", -W + 5, 18.6, 0, V(2.6, 2.4, 1.6), 3.2)
	stock(f, c, "Deli", -W + 3.8, 3.4, 17)
	put(f, c, "SnackShelf", w / 2 - 7, 19, 0, V(7, 3.4, 1.4), 4.2)
	put(f, c, "Boxes", W - 1.8, 18.2, 20)
end

local function bakery(key)
	return function(f, c, w, spot)
		local W = w / 2 - 1.1
		counter(f, c, spot, w / 2 - 6, 13.6, 5)
		local n = w > 24 and 3 or 2
		for k = 1, n do
			put(f, c, "BakeryCase", w / 2 - 8.5 - (k - 0.5) * 4.1, 13.6, 0, V(4, 4.2, 2.3))
		end
		stock(f, c, key, w / 2 - 8.5 - n * 2.05, 2.8, 12)
		put(f, c, "CoffeeMachine", w / 2 - 9, 18.7, 0, V(2.2, 2.2, 1.8), 3.2)
		put(f, c, "Counter", w / 2 - 9, 18.6, 0, V(7, 3.2, 2))
		put(f, c, "BakeryCase", -W + 1.2, 6, LEFT_WALL, V(5.4, 5, 2.2), 0, true)
		stock(f, c, key, -W + 2.9, 2.8, 6)
		for k = 0, n - 2 do -- tables by the window
			local t = c * at(-1 + k * 5, 0, 4.4)
			solid(f, V(2.8, 0.2, 2.8), t * at(0, 2.8, 0), rgb(150, 140, 124), M.Wood)
			deco(f, V(0.4, 2.7, 0.4), t * at(0, 1.35, 0), rgb(50, 50, 50), M.Metal)
			seats(f, c, -1 + k * 5, 6.9, 1, 0)
		end
	end
end

local function records(f, c, w, spot)
	local W = w / 2 - 1.1
	counter(f, c, spot, w / 2 - 7, 14.8, 6.5)
	for r = 0, 1 do
		for k = 0, 2 do
			put(f, c, "RecordBin", -W + 3.2 + k * 4.6, 5.4 + r * 5, r * 180, V(4.2, 3, 2.6), 0, true)
		end
	end
	stock(f, c, "Records", -W + 3.2, 3, 8)
	stock(f, c, "Records", -W + 12.4, 3, 8)
	put(f, c, "PawnShelf", -W + 2.6, 18.9, 0, V(4.6, 6, 1.8), 0, true)
	local sleeves = { rgb(120, 44, 36), rgb(38, 52, 74), rgb(150, 112, 44), rgb(52, 70, 50), rgb(92, 60, 88), rgb(170, 160, 138), rgb(30, 30, 32), rgb(140, 74, 40) }
	for k = 0, 11 do -- sleeves pinned to the wall
		local p = deco(f, V(0.06, 1.7, 1.7), c * at(-W + 0.1, 5.2 + (k % 2) * 2, 3 + math.floor(k / 2) * 2.2) * turn(0), sleeves[k % #sleeves + 1], M.SmoothPlastic)
		deco(f, V(0.08, 0.7, 0.7), p.CFrame, sleeves[(k + 3) % #sleeves + 1], M.SmoothPlastic)
	end
end

local function barber(f, c, w, spot)
	local W = w / 2 - 1.1
	counter(f, c, spot, w / 2 - 6.5, 15, 5)
	solid(f, V(1.6, 0.3, 14), c * at(-W + 0.8, 3, 8.6), rgb(78, 62, 50), M.Wood)
	for k = 0, 2 do
		local z = 4 + k * 4.6
		put(f, c, "BarberChair", -W + 4.6, z, LEFT_WALL, V(2.8, 4.4, 4))
		stock(f, c, "Haircut", -W + 5.6, 3, z)
		mirror(f, c, -W + 0.1, z, 3.4, LEFT_WALL)
		for b = 0, 3 do -- clippers, combs, spray
			deco(f, V(0.24, 0.5 + b % 2 * 0.3, 0.24), c * at(-W + 0.7, 3.5, z - 1 + b * 0.55), ({ rgb(40, 40, 44), rgb(120, 130, 134), rgb(96, 40, 36), rgb(50, 66, 84) })[b + 1], M.SmoothPlastic)
		end
	end
	seats(f, c, W - 1, 8.4, 3, RIGHT_WALL)
end

local function laundry(f, c, w, spot)
	local W = w / 2 - 1.1
	counter(f, c, spot, w / 2 - 6.5, 15.4, 5)
	for k = 0, 5 do
		put(f, c, "Washer", -W + 1.3, 3 + k * 2.75, LEFT_WALL, V(2.7, 3.7, 2.5))
	end
	for k = 0, 2 do
		put(f, c, "Washer", -1.6, 4.6 + k * 2.75, RIGHT_WALL, V(2.7, 3.7, 2.5))
		put(f, c, "Washer", 0.9, 4.6 + k * 2.75, LEFT_WALL, V(2.7, 3.7, 2.5))
	end
	put(f, c, "ClothesRack", -W + 5.4, 18.4, 0, V(5.4, 5.4, 2.1), 0, true)
	stock(f, c, "LostFound", -W + 5.4, 3, 16.8)
	cooler(f, c, W - 1.6, 9.6, 1, RIGHT_WALL, "Vending")
end

local function threads(f, c, w, spot)
	local W = w / 2 - 1.1
	counter(f, c, spot, w / 2 - 6, 15, 5)
	local tints = { rgb(176, 170, 160), rgb(112, 114, 130), rgb(128, 110, 92) }
	for k, key in { "Shirts", "Pants", "Jackets" } do
		local x, z = k == 3 and 0.4 or -W + 1.4, k == 3 and 8 or 4.4 + (k - 1) * 5.8
		put(f, c, "ClothesRack", x, z, LEFT_WALL, V(5.2, 5.4, 2.1), 0, true):FindFirstChildOfClass("SurfaceAppearance").Color = tints[k]
		stock(f, c, key, x + 1.5, 3, z)
	end
	for k = 0, 1 do
		put(f, c, "SneakerWall", -W + 2.6 + k * 4.4, 19.2, 0, V(4.3, 4.6, 1.2), 2.2)
	end
	stock(f, c, "Kicks", -W + 4.6, 3.6, 17.6)
	solid(f, V(1.4, 3, 4), c * at(W - 0.8, 1.5, 9.4), rgb(84, 70, 56), M.Wood)
	for k = 0, 4 do -- caps and beanies
		local cap = deco(f, V(0.9, 0.5, 0.9), c * at(W - 0.8, 3.25, 7.9 + k * 0.75), ({ DARK, rgb(60, 60, 64), rgb(30, 36, 50) })[k % 3 + 1], M.Fabric)
		cap.Shape = Enum.PartType.Ball
		cap.Size = V(0.8, 0.8, 0.8)
	end
	stock(f, c, "Hats", W - 2, 3, 9.4)
	mirror(f, c, W - 0.1, 5, 2.6, RIGHT_WALL):AddTag("Mirror") -- look at yourself (Server.Mirror)
end

local function phones(f, c, w, spot)
	local W = w / 2 - 1.1
	counter(f, c, spot, w / 2 - 7, 14.6, 6.5, "JewelCase", 3.6)
	for k = 0, 1 do
		put(f, c, "GadgetWall", -W + 0.5, 6 + k * 6.4, LEFT_WALL, V(6, 6, 0.9), 1.4)
	end
	stock(f, c, "Gadgets", -W + 1.8, 3.6, 9)
	put(f, c, "GadgetWall", w / 2 - 7, 19.5, 0, V(6, 4.6, 0.8), 4)
	put(f, c, "JewelCase", -1, 8, RIGHT_WALL, V(5, 3.2, 2.2))
	put(f, c, "Boxes", -W + 2, 18, -15)
end

local function pawn(f, c, w, spot)
	local W = w / 2 - 1.1
	counter(f, c, spot, w / 2 - 7, 14.6, 7)
	for k = -3, 3 do -- he's been robbed before
		deco(f, V(0.12, 4.4, 0.12), c * at(w / 2 - 8.3 + k * 0.75, 5.8, 14.6), rgb(70, 70, 70), M.Metal)
	end
	deco(f, V(5, 0.14, 0.14), c * at(w / 2 - 8.3, 8, 14.6), rgb(70, 70, 70), M.Metal)
	for k = 0, 2 do
		put(f, c, "PawnShelf", -W + 1, 4 + k * 5.2, LEFT_WALL, V(5, 6.6, 1.9), 0, true)
	end
	stock(f, c, "Pawned", -W + 2.6, 3, 9.2)
	put(f, c, "PawnShelf", -W + 5.4, 19, 0, V(5, 6.6, 1.8), 0, true)
	for k = 0, 1 do
		put(f, c, "JewelCase", -3.4 + k * 4.5, 8, 0, V(4.4, 3.3, 2.3))
	end
	stock(f, c, "Jewelry", -1.2, 3.4, 6.6)
end

local function room(wall, trim, floor, ground, light)
	return { wall = wall, trim = trim, floor = floor, ground = ground, light = light }
end
SHOPS = { -- name, middle of the front, which way it faces (degrees), width, chain, how high the sidewalk is there, colours, what's inside
	{ "Lucky Devil Pawn", V(-28.2, CURB, -98), 180, 27.6, false, 0, room(rgb(142, 132, 104), rgb(72, 58, 44), rgb(96, 84, 70), BOARDS), pawn },
	{ "Panaderia Sol", V(0, CURB, -98), 180, 27.6, false, 0, room(rgb(190, 164, 122), rgb(120, 66, 48), rgb(158, 142, 118), TILE, rgb(244, 226, 190)), bakery("Bread") },
	{ "Vinyl Saints Records", V(28.2, CURB, -98), 180, 27.6, false, 0, room(rgb(116, 104, 100), rgb(52, 44, 42), rgb(84, 66, 52), BOARDS, rgb(240, 214, 176)), records },
	{ "Fade Kings Barber", V(-28.2, CURB, -182), 0, 27.6, false, 0, room(rgb(160, 158, 150), rgb(60, 44, 40), rgb(112, 110, 106), TILE), barber },
	{ "Suds & Duds Laundry", V(28.2, CURB, -182), 0, 27.6, false, 0, room(rgb(146, 160, 158), rgb(84, 96, 98), rgb(142, 144, 138), TILE), laundry },
	{ "El Gallo Market", V(98, CURB, -108.5), 90, 21, false, 0, room(rgb(176, 160, 124), rgb(120, 50, 40), rgb(142, 136, 122), TILE), mart },
	{ "Crown Threads", V(98, CURB, -129.5), 90, 21, false, 0, room(rgb(150, 146, 142), rgb(48, 46, 46), rgb(92, 76, 60), BOARDS, rgb(244, 230, 204)), threads },
	{ "La Esquina Mini Mart", V(32.33, CURB, -16), 180, 19.3, false, 0.4, room(rgb(170, 160, 132), rgb(78, 90, 70), rgb(138, 132, 118), TILE), mart },
	{ "Kwik Phones", V(-6.33, CURB, -16), 180, 19.3, true, 0.4, room(rgb(166, 168, 170), rgb(52, 66, 88), rgb(120, 120, 120), LINO), phones },
	{ "Flats Donuts", V(-16, CURB, 10.5), -90, 21, true, 0.4, room(rgb(184, 166, 146), rgb(130, 78, 74), rgb(152, 142, 128), TILE), bakery("Donuts") },
	{ "Diablo Mart", V(18, CURB, 115), 90, 34, true, 0.07, room(rgb(172, 170, 160), rgb(112, 46, 40), rgb(148, 146, 138), TILE), mart },
}

-- Chuy's place (owner, Dec 19, third list): all of Diablo Freight, across the street from the gas station.
-- Up front, on the dock: a shop that sells tools and cold drinks like any other. Behind the steel door at the
-- back of it, down the steps: his warehouse, with one of every machine on show and room for a car or a box
-- truck, which comes in round the back through the roll-up door on Mission Rd. Server.Supplier is the knock, the
-- eyes at the slot, the bell at the gate and who gets in. Safe to run again; afterwards
-- DrivewayBuilder W.byHand() and B.streaming().
B.CHUY = { X = 150, Z = 129, Up = 4.1, Low = 0.8, Wall = 146.4, Door = 137, Gate = 159, GateW = 13, GateH = 13 } -- the front's middle, the two floors, the wall between
function B.supplier()
	local assets = game:GetService("ServerStorage").CityAssets
	local T = require(script.Parent.KitBuilder).T
	local K = B.CHUY
	for _, name in { "Supplier", "SupplierSpot" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	if workspace.Shops["Diablo Mart"]:FindFirstChild("BackRoom") then
		B.shops("Diablo Mart") -- his old room goes back to being the shop
	end
	local old = workspace.Shops:FindFirstChild("Diablo Freight")
	if old then
		old:Destroy()
	end
	local folder = workspace.City.SE_DiabloFreight
	local shell = folder.DiabloFreight
	local w = at(K.X, 0, K.Z) -- the building: x across the front, z into it, y = the world's
	local function clear(d) -- what stood inside, the back wall, the middle dock gate
		local p = d:IsA("Model") and d:GetPivot().Position or d:IsA("BasePart") and d.Position
		local l = p and w:PointToObjectSpace(p)
		if not l then
			return false
		end
		local roof = d:IsA("BasePart") and l.Y > 20 and d.Size.Magnitude > 4 -- (not the chains the old lights hung on)
		return not roof and math.abs(l.X) < 29.1 and l.Z > 0.95 and l.Z < 50 and not (d:IsA("BasePart") and l.Z < 2 and d.Size.Y < 2.4 and l.Y > 15 and math.abs(l.X) > 9)
			or math.abs(l.X) < 6.5 and l.Z < 1.6 and l.Y > 4 and l.Y < 17
	end
	for _, d in shell:GetChildren() do
		if clear(d) then
			d:Destroy()
		end
	end
	for _, d in folder:GetDescendants() do -- what's painted on the back wall where the gate goes
		local l = d:IsA("BasePart") and not d:IsDescendantOf(shell) and w:PointToObjectSpace(d.Position)
		if l and math.abs(l.X - (K.Gate - K.X)) < K.GateW / 2 + (l.Y > 9.5 and l.X < K.Gate - K.X and 8 or 3.5) and l.Z > 48.5 and l.Z < 53 and l.Y < K.GateH + 3 and l.Y > 0.7 and d.Size.X < 30 then
			d:Destroy()
		end
	end
	for _, d in workspace.City:FindFirstChild("Murals") and workspace.City.Murals:GetChildren() or {} do
		local l = d:IsA("BasePart") and w:PointToObjectSpace(d.Position)
		if l and math.abs(l.Z - 50) < 2 and math.abs(l.X - (K.Gate - K.X)) < (K.GateW + math.max(d.Size.X, d.Size.Z)) / 2 then
			d:Destroy()
		end
	end

	local spot = deco(workspace.Shops, V(1, 1, 1), at(K.X, 0.6, K.Z), DARK)
	spot.Name, spot.Transparency = "Diablo Freight", 1
	for key, value in { Name = "Diablo Freight", Width = 60, Chain = false, Floor = K.Up - 0.6, Glass = -2, GlassWide = 6.6, Door = 3.4, Small = true, Home = V(13, 0, 12.6) } do
		spot:SetAttribute(key, value)
	end
	local f = model(spot, "BackRoom")
	local shop = model(spot, "Inside")
	local PLASTER, STEEL, STONE = rgb(126, 118, 102), rgb(74, 80, 78), rgb(150, 144, 134)
	local wallColor = rgb(178, 158, 132)
	local c = at(K.X, K.Up, K.Z) -- the shop's floor
	local b = at(K.X, K.Low, K.Z) -- the warehouse floor
	local DEEP = K.Wall - K.Z -- how far back the wall between them is
	local r = Random.new(812)

	-- the shell again: the back wall with its hole, two floors, the wall between
	local function wall(size, cf, color, faces)
		local p = solid(f, size, cf, color, M.Concrete)
		for _, face in faces do
			picture(p, "WallGrime", face, 34, size.Y, 0.1)
		end
		return p
	end
	local FB, LR = { Enum.NormalId.Front, Enum.NormalId.Back }, { Enum.NormalId.Left, Enum.NormalId.Right }
	local g0, g1, top = K.Gate - K.GateW / 2, K.Gate + K.GateW / 2, 22.6
	local z = K.Z + 50 - 0.4
	wall(V(g0 - 120, 22, 0.8), at((120 + g0) / 2, 11.6, z), wallColor, FB)
	wall(V(180 - g1, 22, 0.8), at((180 + g1) / 2, 11.6, z), wallColor, FB)
	wall(V(K.GateW, top - 0.6 - K.GateH, 0.8), at(K.Gate, (top + 0.6 + K.GateH) / 2, z), wallColor, FB)
	picture(solid(f, V(58.4, 3.5, DEEP - 0.8), at(150, K.Up - 1.75, K.Z + 0.8 + (DEEP - 0.8) / 2), rgb(120, 116, 108), M.Concrete), "GroundGrime", Enum.NormalId.Top, 26, 26, 0.25)
	picture(solid(f, V(58.4, 0.5, 50 - DEEP - 0.8), at(150, K.Low - 0.25, (K.Wall + K.Z + 49.2) / 2), rgb(128, 125, 118), M.Concrete), "GroundGrime", Enum.NormalId.Top, 30, 30, 0.15)
	local lip = solid(f, V(K.GateW, 0.24, 1.6), at(K.Gate, 0.68, K.Z + 50.7) * turn(pi), rgb(128, 125, 118), M.Concrete, "WedgePart") -- the little ramp in
	lip.CastShadow = false
	local WIDE, TALL = 3.6, 7.8
	local d0, d1, roof = K.Door - WIDE / 2, K.Door + WIDE / 2, 21.8
	wall(V(d0 - 120.8, roof - 0.6, 0.6), at((120.8 + d0) / 2, (roof + 0.6) / 2, K.Wall), PLASTER, FB)
	wall(V(179.2 - d1, roof - 0.6, 0.6), at((179.2 + d1) / 2, (roof + 0.6) / 2, K.Wall), PLASTER, FB)
	wall(V(WIDE, roof - K.Up - TALL, 0.6), at(K.Door, (roof + K.Up + TALL) / 2, K.Wall), PLASTER, FB)

	-- the front: the middle dock door is the shop's window and its way in
	local front = at(K.X, K.Up - 0.1, K.Z + 0.4)
	T.shopGlass(shop, front * at(-2, 5.5, -0.35), 6.9, 11, rgb(60, 62, 64))
	T.shopGlass(shop, front * at(3.45, 9.5, -0.35), 4, 3, rgb(60, 62, 64))
	for _, p in shop:GetChildren() do
		if p.Material == M.Glass and p.Size.X > 6 then
			p.Name = "ShopGlass"
		end
	end
	local leaf = T.glassDoor(shop, front * at(3.45, 0, -0.35), 3.6, 8)
	leaf.Name = "OpenDoor" -- propped open against the wall, like every shop's
	local hinge = leaf.Slab.CFrame * leaf.Slab.PivotOffset
	local by = hinge * turn(math.rad(96)) * hinge:Inverse()
	for _, p in leaf:GetChildren() do
		p.CanCollide, p.CanQuery, p.CFrame = false, false, by * p.CFrame
	end
	words(deco(shop, V(10, 1.7, 0.2), at(K.X, K.Up + 11.9, K.Z - 0.55), rgb(40, 44, 52), M.Metal), "NEW & USED  ·  OPEN", rgb(240, 190, 70), nil, nil, true)

	-- the shop
	local function shelf(name, x, zz) -- where you stand to buy it
		local p = deco(shop, V(0.6, 0.6, 0.6), c * at(x, 3, zz), DARK)
		p.Transparency, p.Name = 1, "Stock"
		p:SetAttribute("Stock", name)
	end
	put(shop, c, "Counter", 13, 10.4, 0, V(8, 3.4, 2.2))
	put(shop, c, "Register", 15.6, 10.4, 180, V(1.35, 1.3, 1.6), 3.4)
	put(shop, c, "PawnShelf", 10.5, 16.1, 0, V(5, 6.6, 1.8), 0, true)
	put(shop, c, "PawnShelf", 15.7, 16.1, 0, V(5, 6.6, 1.8), 0, true)
	for k = 0, 1 do -- two double rows of shelves
		local x = -8.6 - k * 8.4
		put(shop, c, "PawnShelf", x - 1, 6.6, 90, V(6.4, 5.4, 1.9), 0, true)
		put(shop, c, "PawnShelf", x + 1, 6.6, -90, V(6.4, 5.4, 1.9), 0, true)
		shelf("Parts", x + 2.6, 6.6)
	end
	put(shop, c, "Fridge", 23, 15.9, 0, V(3, 6.6, 2.7))
	put(shop, c, "Fridge", 26.2, 15.9, 0, V(3, 6.6, 2.7))
	shelf("Fridge", 24.6, 13.2)
	put(shop, c, "ClothesRack", 24.5, 5, 90, V(5.4, 5.4, 2.1), 0, true)
	shelf("LostFound", 22.4, 5)
	T.pallet(shop, c * at(-26, 0, 13.6), r)
	T.pallet(shop, c * at(-21.6, 0, 14.2) * turn(0.12), r)
	put(shop, c, "Boxes", -26.4, 8.6, 70)
	put(shop, c, "JerryCan", 7.6, 10.5, 24)
	put(shop, c, "JerryCan", 6.2, 10.9, -40)
	for _, x in { -18, 0, 18 } do
		T.hang(shop, c * at(x, 12, 8.4) * turn(pi / 2))
	end
	words(deco(shop, V(9, 1.6, 0.1), c * at(13, 9.4, DEEP - 0.4), rgb(224, 214, 190), M.Cardboard), "NO REFUNDS. DON'T ASK.", rgb(120, 34, 28), Enum.Font.PermanentMarker)

	-- the door: steel, no handle on the shop's side, a slot at eye height
	local d = model(f, "Door")
	local dc = at(K.Door, K.Up, K.Wall) -- its front (-Z) looks into the shop
	for _, x in { -1, 1 } do
		deco(f, V(0.3, TALL + 0.2, 0.55), dc * at(x * (WIDE / 2 + 0.05), TALL / 2, 0), DARK, M.Metal)
	end
	deco(f, V(WIDE + 0.4, 0.3, 0.55), dc * at(0, TALL + 0.1, 0), DARK, M.Metal)
	local slab = solid(d, V(WIDE - 0.2, TALL - 0.1, 0.24), dc * at(0, TALL / 2, 0), STEEL, M.CorrodedMetal)
	slab.Name = "Slab"
	slab.PivotOffset = at(-WIDE / 2 + 0.1, -TALL / 2, 0)
	d:SetAttribute("Locked", "Knock.")
	for _, y in { 0.5, 3, TALL - 0.6 } do
		deco(d, V(WIDE - 0.3, 0.35, 0.34), dc * at(0, y, 0), DARK, M.Metal)
	end
	for _, y in { 0.5, 3, TALL - 0.6 } do -- rivets
		for k = -2, 2 do
			deco(d, V(0.12, 0.12, 0.4), dc * at(k * 0.72, y, 0), rgb(120, 118, 110), M.Metal)
		end
	end
	deco(d, V(0.2, 1.4, 0.5), dc * at(WIDE / 2 - 0.5, 3.9, 0.2), rgb(120, 118, 110), M.Metal) -- the pull, on the inside
	local EYE = 5.45
	local slot = deco(d, V(1.5, 0.46, 0.05), dc * at(0, EYE, -0.13), rgb(8, 8, 9), M.SmoothPlastic)
	slot.Name = "Slot"
	local face = deco(d, V(1.4, 0.44, 0.03), dc * at(0, EYE, -0.15), rgb(150, 104, 74), M.SmoothPlastic) -- what you see of him
	face.Name = "Peep"
	for _, x in { -1, 1 } do
		local function bit(size, cf, color)
			local p = deco(d, size, dc * cf, color, M.SmoothPlastic)
			p.Name = "Peep"
			return p
		end
		bit(V(0.36, 0.15, 0.02), at(x * 0.36, EYE - 0.04, -0.168), rgb(226, 220, 208))
		bit(V(0.14, 0.15, 0.02), at(x * 0.36 + 0.03, EYE - 0.04, -0.176), rgb(46, 30, 20))
		bit(V(0.44, 0.07, 0.03), at(x * 0.36, EYE + 0.13, -0.17) * CFrame.Angles(0, 0, x * 0.12), rgb(26, 20, 18))
		bit(V(0.4, 0.04, 0.03), at(x * 0.36, EYE + 0.045, -0.174), rgb(120, 80, 56)) -- heavy lids
	end
	for _, p in d:GetChildren() do
		if p.Name == "Peep" then
			p.Transparency = 1
		end
	end
	for _, y in { -0.3, 0.3 } do -- the rails the shutter slides in
		deco(d, V(3, 0.09, 0.14), dc * at(0, EYE + y, -0.2), DARK, M.Metal)
	end
	local shutter = deco(d, V(1.64, 0.52, 0.06), dc * at(0, EYE, -0.22), rgb(104, 106, 100), M.Metal)
	shutter.Name = "Shutter"
	shutter:SetAttribute("Slide", 1.0)
	local eye = deco(d, V(0.2, 0.2, 0.2), dc * at(0, EYE - 0.9, -0.6), DARK) -- where his words come out (Client.Talk)
	eye.Name, eye.Transparency = "Eye", 1
	words(deco(f, V(2.2, 0.8, 0.05), dc * at(0, TALL + 1, -0.2), rgb(170, 158, 128), M.Cardboard), "EMPLOYEES ONLY", rgb(90, 30, 26), Enum.Font.Oswald)
	-- where somebody stands on the other side of it
	local guard = deco(f, V(1, 1, 1), c * at(K.Door - K.X + 3.2, 0.5, DEEP + 2.6), DARK)
	guard.Name, guard.Transparency = "Doorman", 1

	-- the landing behind it and the steps down
	local LAND, RUN = 5, 7.2
	local lx, rise = K.Door + 1, K.Up - K.Low
	solid(f, V(8, rise, LAND), at(lx, K.Low + rise / 2, K.Wall + 0.3 + LAND / 2), STONE, M.Concrete)
	local foot = K.Wall + 0.3 + LAND
	for i = 1, 5 do
		deco(f, V(5, rise * (1 - i / 6), RUN / 6 + 0.1), at(lx - 1.5, K.Low + rise * (1 - i / 6) / 2, foot + (i - 0.5) * RUN / 6), STONE, M.Concrete)
	end
	local ramp = solid(f, V(5, rise, RUN), at(lx - 1.5, K.Low + rise / 2, foot + RUN / 2) * turn(pi), STONE, M.Concrete, "WedgePart")
	ramp.Transparency, ramp.Name = 1, "Stairs"
	local function rail(p0, p1)
		local mid, len = (p0 + p1) / 2, (p1 - p0).Magnitude
		deco(f, V(0.16, 0.16, len), CFrame.lookAt(mid + V(0, 3, 0), p1 + V(0, 3, 0)), rgb(206, 166, 40), M.Metal)
		deco(f, V(0.12, 0.12, len), CFrame.lookAt(mid + V(0, 1.6, 0), p1 + V(0, 1.6, 0)), rgb(206, 166, 40), M.Metal)
		for _, p in { p0, p1 } do
			deco(f, V(0.2, 3, 0.2), CFrame.new(p + V(0, 1.5, 0)), rgb(206, 166, 40), M.Metal)
		end
		local block = solid(f, V(0.2, 3, len), CFrame.lookAt(mid + V(0, 1.5, 0), p1 + V(0, 1.5, 0)), DARK)
		block.Transparency, block.CanQuery, block.CastShadow = 1, false, false
	end
	local e0, e1 = K.Wall + 0.5, foot
	rail(V(lx - 3.9, K.Up, e0), V(lx - 3.9, K.Up, e1))
	rail(V(lx + 3.9, K.Up, e0), V(lx + 3.9, K.Up, e1))
	rail(V(lx + 3.9, K.Up, e1 - 0.1), V(lx + 1.1, K.Up, e1 - 0.1))
	rail(V(lx - 3.9, K.Up, e1), V(lx - 3.9, K.Low, e1 + RUN))
	rail(V(lx + 1, K.Up, e1), V(lx + 1, K.Low, e1 + RUN))

	-- Chuy and his counter, next to where the car stands
	local CX, CZ = -5, 41.5
	put(f, b, "Counter", CX, CZ, 180, V(9, 3, 2.2))
	put(f, b, "JerryCan", CX + 3.2, CZ, 24, nil, 3)
	put(f, b, "Can", CX - 2.6, CZ - 0.2, 0, nil, 3)
	put(f, b, "Can", CX - 2.9, CZ + 0.3, 40, nil, 3)
	local npc = (assets:FindFirstChild("Supplier") or assets.Dealer):Clone()
	npc.Name = "Supplier"
	npc:PivotTo(b * at(CX, npc:GetAttribute("StandHeight"), CZ + 2.5))
	npc.Parent = workspace

	-- one of everything he sells, with the price on it (Server.Supplier writes it from Items)
	local function show(name, kind, x, zz, degrees, high)
		local p = put(f, b, name, x, zz, degrees)
		local face2 = b * at(x, 0, zz) * turn(math.rad(degrees)) * at(0, high, -p.Size.Z / 2 - 0.06)
		local card = deco(f, V(1.25, 0.8, 0.04), face2 * CFrame.Angles(0, 0, 0.05), rgb(196, 184, 150), M.Cardboard)
		card.Name = "PriceCard"
		card:SetAttribute("Kind", kind)
		words(card, "", rgb(34, 28, 26), Enum.Font.PermanentMarker)
	end
	show("HydroRack", "HydroRack", -22.4, 22, LEFT_WALL, 2.9)
	show("ColumnRefinery", "ColumnRefinery", -22.4, 27.6, LEFT_WALL, 2)
	show("BoilerStill", "BoilerStill", -22.4, 33, LEFT_WALL, 2)
	show("MixingDrum", "MixingDrum", -22.4, 38, LEFT_WALL, 2)
	show("CanningBench", "CanningBench", -22, 46.6, 0, 2.2)
	show("DrumFiller", "DrumFiller", -15.4, 46.8, 0, 2)
	show("Press", "Press", -10.8, 46.8, 0, 1.6)
	show("Planter", "Planter", -15.6, 38.6, RIGHT_WALL, 0.75)
	put(f, b, "Thorn2", -15.6, 37.7, 30, nil, 1.1)
	put(f, b, "Thorn2", -15.6, 39.6, 110, nil, 1.1)
	for k = 0, 2 do
		put(f, b, "Pot", -6.4, 21, k * 50, nil, 0.28 * k)
	end
	put(f, b, "AgCrate", -6.4, 47.4, 4)
	put(f, b, "AgCrate", -6.3, 47.3, -5, nil, 1.9)
	-- the car's lane: yellow lines, tire marks; racks of crates on the far side
	local lane = K.Gate - K.X
	for _, s in { -1, 1 } do
		local line = deco(f, V(0.35, 0.03, 29), b * at(lane + s * 6.3, 0.02, 34), rgb(206, 166, 40), M.Concrete)
		line.Transparency = 0.25
		local mark = deco(f, V(1.3, 0.02, 27), b * at(lane + s * 2.9, 0.015, 35.5), rgb(52, 50, 48), M.Concrete)
		mark.Transparency = 0.72
		solid(f, V(0.9, 3.2, 0.9), at(K.Gate + s * (K.GateW / 2 + 1), 2.1, K.Z + 51), rgb(206, 166, 40), M.Metal)
	end
	solid(f, V(9, 0.5, 0.8), b * at(lane, 0.25, DEEP + 1.4), rgb(206, 166, 40), M.Concrete) -- where the wheels stop
	T.rack(f, b * at(26.6, 0, 34) * turn(pi / 2), 26, r)
	T.rack(f, b * at(-27.1, 0, 34.4) * turn(pi / 2), 28, r) -- behind the machines
	T.pallet(f, b * at(19, 0, 47), r)
	T.pallet(f, b * at(19.6, 0, 20.6) * turn(0.1), r)
	T.pallet(f, b * at(-2.4, 0, 20.4) * turn(-0.14), r)
	T.pallet(f, b * at(-2, 0, 25) * turn(0.2), r)

	-- the gate, the bell outside it (a driver can reach it) and the button inside
	local gc = at(K.Gate, K.Low - 0.1, K.Z + 49.6) * turn(pi) -- its front looks out at Mission Rd
	T.rollGate(f, gc, K.GateW, K.GateH, rgb(96, 104, 100), "Ring the bell.")
	local function bell(name, cf, color)
		deco(f, V(1, 1.5, 0.3), cf, rgb(60, 62, 60), M.Metal)
		local button = deco(f, V(0.34, 0.34, 0.14), cf * at(0, -0.3, -0.18), color, M.SmoothPlastic)
		button.Name = name
		return button
	end
	local outX = -K.GateW / 2 - 2.3
	bell("GateBell", gc * at(-outX, 4.2, -0.6), rgb(150, 40, 32))
	deco(f, V(0.5, 0.36, 0.1), gc * at(-outX, 4.5, -0.8), rgb(12, 14, 16), M.Glass) -- the little camera in it
	local lamp = deco(f, V(0.22, 0.22, 0.1), gc * at(-outX + 0.3, 4.75, -0.78), rgb(190, 40, 30), M.Neon)
	lamp.Name = "GateLight"
	local eye = deco(f.GateBell, V(0.2, 0.2, 0.2), f.GateBell.CFrame * at(0, 1, -0.5), DARK) -- where his words come out (Client.Talk)
	eye.Name, eye.Transparency = "Eye", 1
	bell("GateButton", gc * at(-outX, 4.2, 0.6) * turn(pi), rgb(52, 120, 62))
	words(deco(f, V(7, 1.5, 0.15), gc * at(0, K.GateH + 1.6, -0.55), rgb(206, 196, 168), M.Metal), "RECEIVING. RING BELL", rgb(60, 44, 36), Enum.Font.Oswald)
	wallLamp(f, gc * at(-outX, K.GateH - 2, -0.8))
	wallLamp(f, gc * at(outX, K.GateH - 2, -0.8))
	local man = deco(f, V(1, 1, 1), at(K.Gate - K.GateW / 2 - 2.4, K.Low + 0.5, K.Z + 46.4), DARK)
	man.Name, man.Transparency = "Gateman", 1

	-- light: a warm one over his counter, tubes over the floor
	deco(f, V(0.06, 10, 0.06), b * at(CX, 15, CZ), DARK, M.Metal)
	deco(f, V(2, 0.4, 2), b * at(CX, 9.9, CZ), rgb(62, 74, 60), M.Metal)
	local bulb = deco(f, V(0.7, 0.3, 0.7), b * at(CX, 9.6, CZ), rgb(255, 214, 150), M.Neon)
	local warm = Instance.new("SpotLight")
	warm.Face, warm.Angle, warm.Range, warm.Brightness, warm.Color, warm.Shadows, warm.Parent = Enum.NormalId.Bottom, 120, 20, 3, rgb(255, 196, 128), true, bulb
	for _, x in { -22, -8, lane, 22 } do
		for _, zz in { 24.5, 39.5 } do
			T.hang(f, b * at(x, 15.4, zz))
		end
	end
	-- what stood on the sidewalk in front of the gate
	for _, place in { workspace.City:FindFirstChild("Curbs"), workspace.City:FindFirstChild("Street") } do
		for _, p in place:GetDescendants() do
			if p:IsA("BasePart") and p.Parent and (p.Name == "TrashCan" or p.Parent.Name == "CurbCar") and math.abs(p.Position.X - K.Gate) < 12 and p.Position.Z > 180 and p.Position.Z < 200 then
				(p.Parent.Name == "CurbCar" and p.Parent or p):Destroy()
			end
		end
	end
	return "Chuy's warehouse"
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
	-- smog, not sunshine: weak sun, grey sky, deep shadows, almost no shine
	L.Brightness = 2.3
	L.ClockTime = 16.4
	L.GeographicLatitude = 20
	L.ExposureCompensation = 0.45
	L.EnvironmentDiffuseScale = 0.6
	L.EnvironmentSpecularScale = 0.15
	L.ColorShift_Top = Color3.new()
	L.Ambient = rgb(84, 80, 77)
	L.OutdoorAmbient = rgb(146, 141, 135)
	for name, base in {
		CityAsphalt = M.Asphalt, CityConcrete = M.Concrete, CityStucco = M.Plaster, CityBrick = M.Brick, CityMetal = M.Metal, CityRust = M.CorrodedMetal,
		CityPlanks = M.WoodPlanks, CityWood = M.Wood, CityDirt = M.Ground, CityGrass = M.Grass,
	} do
		game:GetService("MaterialService"):SetBaseMaterialOverride(base, name)
	end
	L.ShadowSoftness = 0.25
	effect("Atmosphere", { Density = 0.32, Offset = 0.6, Color = rgb(214, 158, 120), Decay = rgb(190, 130, 90), Glare = 0, Haze = 2.6 })
	effect("BloomEffect", { Intensity = 0.3, Size = 18, Threshold = 2 })
	effect("ColorCorrectionEffect", { Brightness = 0, Contrast = 0.08, Saturation = -0.25, TintColor = rgb(252, 242, 226) })
	effect("ColorGradingEffect", { TonemapperPreset = Enum.TonemapperPreset.Default }) -- "Retro" copies the old Roblox look
	effect("SunRaysEffect", { Intensity = 0.01, Spread = 0.4 })
	effect("Sky", { SunAngularSize = 7, MoonAngularSize = 10, StarCount = 1500 })
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover, clouds.Density, clouds.Color = 0.86, 0.6, rgb(150, 145, 138)
	clouds.Parent = workspace.Terrain
	return "lighting set"
end

-- Shops stand on the same slab as the sidewalk, which gets rained on. Give each one its own dry floor.
function B.floors()
	local made = 0
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.City }
	for _, shop in workspace.Shops:GetChildren() do
		local old = shop:FindFirstChild("DryFloor")
		if old then
			old:Destroy()
		end
		local cf = shop:IsA("Model") and shop:GetPivot() or shop.CFrame
		for _, way in { -cf.LookVector, cf.LookVector } do
			local from = cf.Position + way * 9 + Vector3.new(0, 2, 0)
			local roof = workspace:Raycast(from, Vector3.yAxis * 30, params)
			local ground = workspace:Raycast(from, Vector3.yAxis * -6, params)
			if roof and ground then
				local eye = Vector3.new(from.X, roof.Position.Y - 1.2, from.Z) -- over the shelves
				local reach = {}
				for i, d in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
					local hit = workspace:Raycast(eye, d * 60, params)
					reach[i] = hit and hit.Distance or 9 -- the open side is the storefront, 9 studs back
				end
				if math.min(table.unpack(reach)) > 2 then
					local floor = Instance.new("Part")
					floor.Name = "DryFloor"
					floor.Anchored, floor.CanCollide, floor.CanTouch, floor.CastShadow = true, false, false, false
					floor.Material, floor.MaterialVariant, floor.Color = M.Concrete, "CityConcrete", rgb(112, 106, 98)
					floor.Size = Vector3.new(reach[1] + reach[2], 0.04, reach[3] + reach[4])
					floor.Position = Vector3.new(from.X + (reach[1] - reach[2]) / 2, ground.Position.Y - 0.01, from.Z + (reach[3] - reach[4]) / 2)
					floor.Parent = shop
					made += 1
					break
				end
			end
		end
	end
	return made .. " dry floors"
end

-- Plain painted things get grime. Only bigger parts: you'd never see it on a screw.
function B.grime()
	local count = 0
	for _, place in { workspace.City, workspace.Shops } do
		for _, part in place:GetDescendants() do
			if part:IsA("BasePart") and not part:IsA("MeshPart") and part.Material == M.SmoothPlastic and part.MaterialVariant == "" and part.Transparency < 0.1 then
				local s = part.Size
				if math.max(s.X, s.Y, s.Z) > 2 and s.X + s.Y + s.Z - math.max(s.X, s.Y, s.Z) > 0.7 then
					part.MaterialVariant = "CityPaint"
					count += 1
				end
			end
		end
	end
	return count .. " parts dirtied"
end

-- Security cameras: one over the front of every shop, one on a light pole at each
-- intersection. Server.Wanted looks through every part called Lens.
function B.cameras()
	local city = workspace.City
	if city:FindFirstChild("Cameras") then
		city.Cameras:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Cameras"
	local function camera(base, look, place) -- base = where the arm leaves the wall or pole, facing out
		local m = model(f, "SecurityCamera")
		m:SetAttribute("Place", place)
		local spot = (base * at(0, 0, -1.5)).Position
		local face = CFrame.lookAt(spot, look)
		deco(m, V(0.5, 0.5, 0.12), base * at(0, -0.5, -0.06), STEEL, M.Metal)
		deco(m, V(0.16, 0.16, 1.5), base * at(0, -0.5, -0.75), STEEL, M.Metal)
		local body = prop(m, "SecurityCamera", CFrame.new(), 0.85)
		body.CFrame = face
		body.CanQuery = true -- a bullet can find it
		local lens = deco(m, V(0.09, 0.09, 0.05), face * at(0.2, -0.02, -0.74), rgb(190, 30, 24), M.Neon)
		lens.Name = "Lens"
		local light = Instance.new("PointLight")
		light.Name, light.Color, light.Range, light.Brightness = "Light", rgb(255, 40, 30), 2, 0.15
		light.Parent = lens
		m.PrimaryPart = body
		m.WorldPivot = base * at(0, -0.62, -1.5)
		game:GetService("CollectionService"):AddTag(m, "SecurityCamera")
	end
	local count = 0
	for i, spot in workspace.Shops:GetChildren() do
		if spot:IsA("BasePart") then
			local out, half = CFrame.lookAt(spot.Position, spot.Position + spot.CFrame.LookVector), B.frontHalf(spot)
			local hand = i % 2 == 0 and 1 or -1
			local base = out * at(hand * (half - 0.9), 9.7, -0.15)
			camera(base, (out * at(-hand * 4, 1, -16)).Position, spot.Name)
			count += 1
		end
	end
	local done = {}
	for _, light in city:GetDescendants() do
		if light.Name == "TrafficLight" then
			local pole = light:FindFirstChildWhichIsA("BasePart")
			local x, z = pole.Position.X, pole.Position.Z
			local key = (x > 0 and "E" or "W") .. (z > 0 and "S" or "N")
			if not done[key] then
				done[key] = true
				local middle = V(x > 0 and 70 or -70, 0, z > 0 and 70 or -70)
				local base = CFrame.lookAt(V(x, 13.5, z), V(middle.X, 13.5, middle.Z)) * at(0, 0, -0.3)
				camera(base, middle + V(0, 1, 0), "the lights")
				count += 1
			end
		end
	end
	f.Parent = city
	return count .. " cameras"
end

-- How far a shop's front reaches to each side of its middle.
function B.frontHalf(spot)
	local out = CFrame.lookAt(spot.Position, spot.Position + spot.CFrame.LookVector)
	local half = 4
	for side = 4, 16, 0.5 do
		for _, way in { 1, -1 } do
			local from = (out * at(way * side, 12.5, -1.2)).Position
			if not workspace:Raycast(from, -out.LookVector * 1.6) then
				return half
			end
		end
		half = side
	end
	return math.min(half, 13)
end

-- The city loads in pieces around each player. What you see from far away (the shells of
-- the towers, the skyline, the sign in the hills, the map's edge) stays loaded for everybody.
function B.streaming()
	B.signals()
	workspace.StreamingEnabled = true
	workspace.StreamingMinRadius = 64
	workspace.StreamingTargetRadius = 1024
	workspace.StreamingIntegrityMode = Enum.StreamingIntegrityMode.PauseOutsideLoadedArea
	workspace.StreamOutBehavior = Enum.StreamOutBehavior.Opportunistic
	workspace.PredictiveStreamingMode = Enum.PredictiveStreamingMode.Enabled
	local count = 0
	local function keep(parent, parts)
		local far = parent:FindFirstChild("Far")
		if not far then
			far = model(parent, "Far")
			far.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		end
		for _, part in parts do
			part.Parent = far
			count += 1
		end
	end
	local edge, skyline = workspace.City.Edge, {}
	for _, thing in edge:GetChildren() do
		if thing.Name == "Tower" then
			local shell = {}
			for _, part in thing:GetChildren() do
				if part:IsA("BasePart") and math.min(part.Size.X, part.Size.Z) > 15 then
					table.insert(shell, part)
				end
			end
			keep(thing, shell)
		elseif thing:IsA("BasePart") and (thing.Name == "MapEdge" or thing.Size.Y > 30) then
			table.insert(skyline, thing)
		end
	end
	keep(edge, skyline)
	local sign = {}
	for _, part in workspace.City.HillSign:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(sign, part)
		end
	end
	keep(workspace.City.HillSign, sign)
	return count .. " far parts always loaded"
end

-- The same tools, for the builders of other places (JailBuilder).
B.tools = {
	solid = solid, deco = deco, cyl = cyl, ghost = ghost, tag = tag, words = words, at = at, turn = turn, picture = picture, grime = grime,
	palm = palm, plantedTree = plantedTree, hydrant = hydrant, trashCan = trashCan, bench = bench, dumpster = dumpster, busStop = busStop, car = car, junk = junk,
	lowWall = lowWall, powerPole = powerPole, wire = wire,
	model = model, prop = prop, stage = stage, streetLamp = streetLamp, wallLamp = wallLamp, fence = fence, weeds = weeds, scrawl = scrawl, graffiti = graffiti,
	container = container, crate = crate, truck = truck, wreck = wreck, window = window, side = side,
}


-- Cash machines all over the city (Server.World runs every part tagged ATM): one against the front
-- of a shop in every part of town, screen to the street. The plaza's own ATM is the model for them.
local ATM_SHOPS = { "Kwik Phones", "Diablo Mart", "El Gallo Market", "Lucky Devil Pawn", "La Esquina Market", "Palmera Phone Repair", "Fade Kings Barber", "Flats Donuts" }
local ATM_FRONTS = { -- other districts: kit buildings, by roughly where they stand
	{ "L_Alley", V(795, 0, 620) }, -- the strip has no room in front, the checkpoint row is behind its fence
	{ "Infill_FronteraWest", V(-733, 0, 409) }, { "Infill_FronteraWest", V(-395, 0, 398) },
	{ "K_Strip", V(-560, 0, 5) }, -- Kings Plaza on Ash St
	{ "J_Row", V(980, 0, -1275) }, -- Pacific Square on Jade Row
	{ "D_Row", V(-280, 0, -1010) }, -- Civic Square, Downtown
}
-- Tall lit pole signs over the places people need to find (DESIGN.md 12b item 5): seen over the
-- roofs from blocks away, lit at night like the other shop signs. Each stands where its spot is
-- clear (moved a few studs if something is in the way). Safe to run again.
B.LANDMARKS = {
	{ "RAY'S AUTOS", "USED CARS  ·  CASH", rgb(214, 66, 48), 35, 25, 34 },
	{ "PAQUETERÍA", "ENVÍOS  ·  PARCELS", rgb(232, 176, 52), 31, 52, 24 },
	{ "NANDO'S TIRES", "TIRES  ·  BODY  ·  SMOG", rgb(232, 190, 60), -108, -103, 28 },
	{ "LALO'S GARAGE", "AUTO REPAIR  ·  TIRES", rgb(64, 150, 92), -234, -166, 28 },
	{ "RUST ST WAREHOUSE", "UNITS FOR RENT", rgb(60, 150, 200), -182, -96, 34 },
	{ "FIRST DIABLO BANK", "ATM INSIDE", rgb(60, 150, 200), -103, -953, 30 },
	{ "EMERGENCY", "COUNTY GENERAL", rgb(220, 40, 40), 165, -1137, 30 },
	{ "PORT DIABLO", "TERMINAL 4  ·  TRUCKS", rgb(232, 176, 52), -1104, 142, 38 },
}
function B.landmarks()
	return stage("Landmarks", function(f)
		local box = OverlapParams.new()
		box.FilterType = Enum.RaycastFilterType.Exclude
		box.FilterDescendantsInstances = { workspace:FindFirstChild("Cars"), workspace:FindFirstChild("People") }
		local function clear(cf, size)
			for _, p in workspace:GetPartBoundsInBox(cf, size, box) do
				if p.CanCollide and p.Transparency < 0.95 then
					return false
				end
			end
			return true
		end
		for _, e in B.LANDMARKS do
			local text, sub, color, x, z, tall = e[1], e[2], e[3], e[4], e[5], e[6]
			local base
			for r = 0, 10, 2 do -- the spot, or the nearest clear one around it
				for k = 0, r == 0 and 0 or 7 do
					local a = k * pi / 4
					local p = V(x + math.cos(a) * r, 0, z + math.sin(a) * r)
					local down = workspace:Raycast(p + V(0, 200, 0), V(0, -400, 0))
					if down and not base and clear(CFrame.new(down.Position + V(0, 6, 0)), V(2.6, 10, 2.6)) and clear(CFrame.new(down.Position + V(0, tall, 0)), V(16, 8, 3)) then
						base = down.Position
					end
				end
			end
			if base then
				local m = model(f, "Landmark")
				m:SetAttribute("Label", text)
				local cf = CFrame.new(base) * turn(pi / 4) -- corner-on, so it reads from both streets
				solid(m, V(2.6, 1.2, 2.6), cf * at(0, 0.6, 0), rgb(120, 118, 112), M.Concrete)
				for _, sx in { -1.6, 1.6 } do -- two steel legs, rusted
					solid(m, V(0.9, tall - 3, 0.9), cf * at(sx, (tall - 3) / 2 + 1, 0), rgb(70, 64, 58), M.CorrodedMetal)
				end
				deco(m, V(4.2, 0.4, 0.5), cf * at(0, tall * 0.55, 0), rgb(70, 64, 58), M.CorrodedMetal) -- a brace
				deco(m, V(3.6, 0.25, 2.4), cf * at(0, tall - 3.4, 0.9), rgb(60, 58, 54), M.DiamondPlate) -- the catwalk under it
				local board = solid(m, V(15, 5.6, 1.2), cf * at(0, tall, 0), rgb(34, 33, 32), M.Metal)
				board.Name = "Board"
				deco(m, V(15.6, 6.2, 1), cf * at(0, tall, 0), rgb(58, 56, 52), M.Metal) -- the frame
				local front = deco(m, V(14.4, 5, 0.1), cf * at(0, tall, -0.66), color:Lerp(rgb(30, 30, 30), 0.55), M.SmoothPlastic)
				local back = deco(m, V(14.4, 5, 0.1), cf * at(0, tall, 0.66) * turn(pi), color:Lerp(rgb(30, 30, 30), 0.55), M.SmoothPlastic)
				for _, face in { front, back } do
					words(face, text, rgb(246, 240, 226), Enum.Font.GothamBlack, Enum.NormalId.Front, true)
				end
				local strip = deco(m, V(12, 1.8, 0.9), cf * at(0, tall - 4.3, 0), rgb(226, 220, 204), M.SmoothPlastic)
				words(strip, sub, rgb(36, 34, 32), Enum.Font.GothamBold, Enum.NormalId.Front, true)
				words(strip, sub, rgb(36, 34, 32), Enum.Font.GothamBold, Enum.NormalId.Back, true)
				for _, sx in { -5, 0, 5 } do -- the lamps on top, pointing down at the board
					deco(m, V(0.5, 0.5, 1.6), cf * at(sx, tall + 3.3, -1), DARK, M.Metal)
					deco(m, V(0.5, 0.5, 1.6), cf * at(sx, tall + 3.3, 1), DARK, M.Metal)
				end
			end
		end
	end)
end

-- Green signs at the corners pointing the way to the other districts, and big ones at the freeway
-- ramps (DESIGN.md 12b item 5). Safe to run again.
B.TOWNS = {
	{ "THE FLATS", 0, 0 },
	{ "DOWNTOWN", -70, -1120 },
	{ "BARRIO CENIZA", 770, -175 },
	{ "KINGSDALE", -640, -95 },
	{ "JADE ROW", 760, -1100 },
	{ "INDUSTRIAL BELT", -1210, -880 },
	{ "PORT DIABLO", -1230, 250 },
	{ "LA LÍNEA", 910, 210 },
}
local GREEN = rgb(30, 88, 56)
local function blade(m, cf, size, text, sub)
	local b = deco(m, size, cf, GREEN, M.Metal)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		gui.LightInfluence = 1
		gui.MaxDistance = 260
		local edge = Instance.new("Frame") -- the white border
		edge.Size, edge.Position = UDim2.new(1, -10, 1, -10), UDim2.fromOffset(5, 5)
		edge.BackgroundTransparency = 1
		local line = Instance.new("UIStroke")
		line.Color, line.Thickness, line.Transparency = rgb(226, 230, 222), 2.5, 0.15
		line.Parent = edge
		edge.Parent = gui
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size, label.Position = UDim2.new(1, -24, sub and 0.62 or 0.8, 0), UDim2.new(0, 12, sub and 0.06 or 0.1, 0)
		label.TextScaled = true
		label.Font = Enum.Font.GothamBold
		label.TextColor3 = rgb(236, 238, 230)
		label.Text = type(text) == "function" and text(face) or text
		label.Parent = gui
		if sub then
			local small = label:Clone()
			small.Size, small.Position = UDim2.new(1, -24, 0.24, 0), UDim2.new(0, 12, 0.7, 0)
			small.Font = Enum.Font.GothamMedium
			small.Text = sub
			small.Parent = gui
		end
		gui.Parent = b
	end
	picture(b, "WallGrime", Enum.NormalId.Front, 6, 2, 0.55) -- road dirt
	picture(b, "WallGrime", Enum.NormalId.Back, 6, 2, 0.55)
	return b
end

function B.guideSigns()
	local Hoods = require(game:GetService("ReplicatedStorage").Shared.Hoods)
	return stage("GuideSigns", function(f)
		local box = OverlapParams.new()
		box.FilterType = Enum.RaycastFilterType.Exclude
		box.FilterDescendantsInstances = { workspace:FindFirstChild("Cars"), workspace:FindFirstChild("People") }
		local function clear(cf, size)
			for _, p in workspace:GetPartBoundsInBox(cf, size, box) do
				if p.CanCollide and p.Transparency < 0.95 then
					return false
				end
			end
			return true
		end
		local seen, count = {}, 0
		for _, block in Hoods.all() do
			for _, d in { V(-70, 0, -70), V(70, 0, -70), V(-70, 0, 70), V(70, 0, 70) } do
				local c = V(block.middle.X, 0, block.middle.Y) + d
				local ix, iz = math.round((c.X - 70) / 140), math.round((c.Z - 70) / 140)
				local key = ix .. "," .. iz
				local road = workspace:Raycast(c + V(0, 120, 0), V(0, -240, 0))
				if not seen[key] and (ix + iz) % 2 == 0 and road and road.Material == M.Asphalt then
					seen[key] = true
					local here = Hoods.district(c)
					here = here == "The Flats" and "THE FLATS" or here:upper()
					local towns = {}
					for _, t in B.TOWNS do
						if t[1] ~= here then
							table.insert(towns, { name = t[1], to = V(t[2], 0, t[3]) - c })
						end
					end
					table.sort(towns, function(a, b)
						return a.to.Magnitude < b.to.Magnitude
					end)
					for _, s in { V(1, 0, 1), V(-1, 0, 1), V(1, 0, -1), V(-1, 0, -1) } do
						local spot = c + s * 21.5
						local down = workspace:Raycast(spot + V(0, 60, 0), V(0, -120, 0))
						if down and down.Material ~= M.Asphalt and math.abs(down.Position.Y - road.Position.Y) < 2 and clear(CFrame.new(down.Position + V(0, 7, 0)), V(1.6, 12, 1.6)) then
							local m = model(f, "GuideSign")
							local base = down.Position
							cyl(m, 13.5, 0.35, CFrame.new(base + V(0, 6.75, 0)), rgb(120, 122, 118), M.Metal)
							for i = 1, 3 do
								local t = towns[i]
								local along = math.abs(t.to.X) > math.abs(t.to.Z) and V(1, 0, 0) or V(0, 0, 1)
								local out = along * (t.to:Dot(along) >= 0 and 4.6 or -4.6) -- it hangs off the pole on the side it points to
								local cf = CFrame.lookAt(base + out, base + out + along:Cross(V(0, 1, 0))) * at(0, 13.2 - i * 1.25, 0) -- long side along the way to go
								local to = t.to.Unit
								blade(m, cf, V(8.5, 1.1, 0.1), function(face)
									local right = face == Enum.NormalId.Front and -cf.RightVector or cf.RightVector -- how the reader sees it
									return to:Dot(right) >= 0 and t.name .. "  →" or "←  " .. t.name
								end)
							end
							count += 1
							break
						end
					end
				end
			end
		end
	end)
end

-- Freeway signs where a street becomes an on-ramp: which freeway, and where it takes you.
B.RAMPS = {
	{ "B6 Ramp", "P4  PORT FWY  WEST", "PORT DIABLO  ·  INDUSTRIAL BELT" },
	{ "Sereno West", "D1  DIABLO FWY", "DOWNTOWN  ·  INDUSTRIAL BELT" },
	{ "Sereno East", "D1  DIABLO FWY", "DOWNTOWN  ·  JADE ROW" },
}
function B.freewaySigns()
	local roads = {}
	local ok, W = pcall(require, game:GetService("ServerStorage"):FindFirstChild("WorldBuilder"))
	for _, r in ok and W.ROADS or {} do
		roads[r.name] = r
	end
	return stage("FreewaySigns", function(f)
		for _, e in B.RAMPS do
			local r = roads[e[1]]
			if r then
				local a, b = V(r.points[1][1], 0, r.points[1][2]), V(r.points[2][1], 0, r.points[2][2])
				local way = (b - a).Unit -- the way traffic goes onto the ramp
				local side = way:Cross(V(0, 1, 0)) -- to the right of it
				local spot = a - way * 12 + side * ((r.wide or 18) / 2 + 3)
				local down = workspace:Raycast(spot + V(0, 80, 0), V(0, -160, 0))
				if down then
					local m = model(f, "FreewaySign")
					local base = down.Position
					local face = CFrame.lookAt(base, base - way) -- facing the drivers coming
					for _, sx in { -4.5, 4.5 } do
						solid(m, V(0.7, 17, 0.7), face * at(sx, 8.5, 0.6), rgb(120, 122, 118), M.Metal)
					end
					local sign = blade(m, face * at(0, 14.2, 0), V(13, 5.4, 0.25), e[2], e[3])
					sign.CanCollide = false
					deco(m, V(12, 0.25, 1.2), face * at(0, 11.4, 0.3), rgb(70, 70, 68), M.DiamondPlate)
				end
			end
		end
	end)
end

function B.atms()
	local source = workspace:FindFirstChild("ATM")
	tag(source, "ATM")
	local old = workspace.City:FindFirstChild("ATMs")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "ATMs"
	f.Parent = workspace.City
	local fronts = {} -- { cf = the front wall at the ground, middle, -Z out... as LookVector out, width }
	for _, name in ATM_SHOPS do
		local spot = workspace.Shops:FindFirstChild(name)
		if spot then
			table.insert(fronts, { name = name, cf = spot.CFrame - Vector3.yAxis * (spot.Position.Y - (spot:GetAttribute("Floor") or 0.6)), w = spot:GetAttribute("Width") })
		end
	end
	for _, e in ATM_FRONTS do
		local best, far
		for _, m in (workspace.City:FindFirstChild(e[1]) or f):GetDescendants() do
			if m:IsA("Model") and (m.Name == "ShopRow" or m.Name == "StripMall" or m.Name == "CornerStore") then
				local d = (m:GetPivot().Position * V(1, 0, 1) - e[2]).Magnitude
				if not best or d < far then
					best, far = m, d
				end
			end
		end
		if best then
			local cf, size = best:GetBoundingBox()
			local look = best:GetPivot().LookVector
			local front = cf.Position + look * (size.Z / 2)
			table.insert(fronts, { name = best.Name .. " in " .. e[1], cf = CFrame.lookAt(V(front.X, cf.Y - size.Y / 2, front.Z), V(front.X, cf.Y - size.Y / 2, front.Z) + look), w = size.X })
		end
	end
	local made = {}
	for _, e in fronts do
		local placed = false
		for _, x in { -e.w / 2 + 3, e.w / 2 - 3, -e.w / 4, e.w / 4, 0 } do
			local base = e.cf * CFrame.new(x, 0, -1.7) -- out in front of the wall
			local down = workspace:Raycast(base.Position + V(0, 8, 0), V(0, -20, 0))
			if down then
				local at = CFrame.lookAt(down.Position, down.Position + e.cf.LookVector)
				local clear = true
				for _, p in workspace:GetPartBoundsInBox(at * CFrame.new(0, 3.4, 0), V(3.2, 6, 2.6)) do
					if p.CanCollide and p.Transparency < 0.95 then
						clear = false
					end
				end
				if clear then
					local a = source:Clone()
					a:PivotTo(at * CFrame.new(0, 3, 0))
					a.Name = "ATM"
					for _, t in a:GetTags() do
						a:RemoveTag(t)
					end
					tag(a, "ATM")
					tag(a, "Labelled")
					a:SetAttribute("Label", "ATM")
					a.Parent = f
					placed = true
					table.insert(made, e.name)
					break
				end
			end
		end
		if not placed then
			table.insert(made, e.name .. ": no room")
		end
	end
	return table.concat(made, ", ") .. " | " .. B.atmsClear() .. " | " .. B.atmsInside()
end

-- Owner's playtest (Dec 18): ATMs stood in shop doorways. Slide each one along its wall to the nearest
-- stretch of solid wall (or shop window) wide enough for it, so it stands beside the door, never in it.
-- Doors, gates and roll-ups count as openings. Safe to run again.
function B.atmsClear()
	local folder = workspace.City:FindFirstChild("ATMs")
	if not folder then
		return "no ATMs"
	end
	local glass = {} -- shop windows can't be hit by rays: count them as wall for this
	for _, p in workspace:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "ShopGlass" and not p.CanQuery then
			p.CanQuery = true
			table.insert(glass, p)
		end
	end
	local skip = { folder }
	for _, m in workspace:GetDescendants() do
		if m:IsA("Model") and (m.Name == "Door" or m.Name == "Gate" or CollectionService:HasTag(m, "RollUp")) then
			table.insert(skip, m)
		end
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = skip
	local function solid(ground, x)
		for _, y in { 1.5, 5 } do
			if not workspace:Raycast((ground * CFrame.new(x, y, 0)).Position, -ground.LookVector * 3.5, params) then
				return false
			end
		end
		return true
	end
	local report = {}
	for _, a in folder:GetChildren() do
		local ground = a.CFrame * CFrame.new(0, -3, 0)
		local moved = "fine"
		-- standing out on the sidewalk: back to the wall first (doors count as wall here)
		local only = RaycastParams.new()
		only.FilterDescendantsInstances = { folder }
		local wall = workspace:Raycast((ground * CFrame.new(0, 2, 0)).Position, -ground.LookVector * 14, only)
		local back = wall and wall.Distance > 2.6
		if back then
			ground *= CFrame.new(0, 0, wall.Distance - 1.7)
		end
		if back or not solid(ground, 0) or not solid(ground, -2.5) or not solid(ground, 2.5) then
			moved = "no wall near"
			for step = 0, 32 do
				local x = (step % 2 == 0 and 1 or -1) * math.ceil(step / 2) * 0.5
				local ok = true
				for dx = -2.5, 2.5, 0.5 do -- a stud of wall either side, so the doorway stays wide
					if not solid(ground, x + dx) then
						ok = false
						break
					end
				end
				for _, out in { 0, 0.6 } do -- half a stud out where a window sill is in the way
					if not ok then
						break
					end
					local at = ground * CFrame.new(x, 0, -out)
					local down = workspace:Raycast(at.Position + V(0, 6, 0), V(0, -12, 0), params)
					local clear = down ~= nil
					local box = OverlapParams.new()
					box.FilterDescendantsInstances = { folder }
					box.FilterType = Enum.RaycastFilterType.Exclude
					local floorY = down and down.Position.Y or at.Y -- a raised walkway by the wall
					for _, p in workspace:GetPartBoundsInBox(CFrame.new(at.X, floorY, at.Z) * ground.Rotation * CFrame.new(0, 3.4, 0), V(3.2, 5.6, 2.1), box) do
						if p.CanCollide and p.Transparency < 0.95 then
							clear = false
						end
					end
					if clear then
						a.CFrame = CFrame.new(V(at.X, down.Position.Y, at.Z)) * ground.Rotation * CFrame.new(0, 3, 0)
						moved = ("moved %.1f"):format(x)
						break
					end
				end
				if moved ~= "no wall near" then
					break
				end
			end
		end
		table.insert(report, ("(%.0f,%.0f) %s"):format(a.Position.X, a.Position.Z, moved))
	end
	for _, p in glass do
		p.CanQuery = false
	end
	return table.concat(report, ", ")
end

-- Owner (Dec 18, changed his mind): every ATM goes inside its shop. Each one goes through the wall
-- behind it and stands against the inside of that front wall, screen into the shop, beside the
-- door and clear of shelves and counters. One with no room inside (a shop you can't walk into)
-- stays where it is, and the report says so. Safe to run again.
function B.atmsInside()
	local folder = workspace.City:FindFirstChild("ATMs")
	if not folder then
		return "no ATMs"
	end
	local list = folder:GetChildren()
	local plaza = workspace:FindFirstChild("ATM")
	if plaza and plaza:IsA("BasePart") then
		table.insert(list, plaza)
	end
	local glass = {}
	for _, p in workspace:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "ShopGlass" and not p.CanQuery then
			p.CanQuery = true
			table.insert(glass, p)
		end
	end
	local skip = { folder, workspace:FindFirstChild("Cars"), workspace:FindFirstChild("People") }
	if plaza then
		table.insert(skip, plaza)
	end
	local openings = { folder }
	for _, m in workspace:GetDescendants() do
		if m:IsA("Model") and (m.Name == "Door" or m.Name == "Gate" or CollectionService:HasTag(m, "RollUp")) then
			table.insert(openings, m)
		end
	end
	local hard = RaycastParams.new()
	hard.FilterDescendantsInstances = skip
	local soft = RaycastParams.new() -- doors don't count as wall
	soft.FilterDescendantsInstances = openings
	local box = OverlapParams.new()
	box.FilterDescendantsInstances = skip
	box.FilterType = Enum.RaycastFilterType.Exclude
	local function empty(cf, size)
		for _, p in workspace:GetPartBoundsInBox(cf, size, box) do
			if p.CanCollide and p.Transparency < 0.95 then
				return false
			end
		end
		return true
	end
	-- only on a real shop's floor: a shop spot stands at the front, its room runs back from it
	local rooms = {} -- each shop's room, in its spot's frame: its width and 20 deep, grown to hold what's inside it
	for _, s in workspace.Shops:GetChildren() do
		if s:IsA("BasePart") then
			local w = (s:GetAttribute("Width") or 20) / 2 - 1
			local lo, hi = V(-w, 0, -0.5), V(w, 0, 20)
			local inside = s:FindFirstChild("Inside")
			for _, p in (inside and inside:GetDescendants() or {}) do
				if p:IsA("BasePart") then
					local r = s.CFrame:PointToObjectSpace(p.Position)
					lo, hi = lo:Min(V(r.X - 1.5, 0, r.Z - 1.5)), hi:Max(V(r.X + 1.5, 0, r.Z + 1.5))
				end
			end
			rooms[s] = { lo, hi }
		end
	end
	local function inShop(pos)
		for s, room in rooms do
			local r = s.CFrame:PointToObjectSpace(pos)
			if r.X > room[1].X and r.X < room[2].X and r.Z > room[1].Z and r.Z < room[2].Z then
				return s.Name
			end
		end
		return nil
	end
	-- from a point `ground` outside a front wall (out = the way the wall faces), find a spot just inside
	local function spotIn(ground, out)
		local wall = workspace:Raycast(ground.Position + V(0, 3, 0), -out * 6, hard)
		if not wall then
			return nil
		end
		-- from inside the shop, look back at the same wall: where its inner face is
		local best
		for _, deep in { 7, 9, 12, 5 } do
			local from = wall.Position - out * deep
			if empty(CFrame.new(from), V(1, 1, 1)) then
				local inner = workspace:Raycast(from, out * (deep + 0.5), hard)
				local floor = workspace:Raycast(from, V(0, -8, 0), hard)
				local roof = workspace:Raycast(from, V(0, 30, 0), hard)
				if inner and floor and roof and inner.Distance > 2.5 and (inner.Position - wall.Position).Magnitude < 3 then
					best = { face = inner.Position, floorY = math.abs(floor.Position.Y - ground.Position.Y) < 1.6 and floor.Position.Y or ground.Position.Y } -- a box on the floor is not the floor
					break
				end
			end
		end
		if not best then
			return nil
		end
		-- can an ATM stand at `at` (its -Z into the room), its back to a wall in direction `back`?
		local function fits(at, back)
			local down = workspace:Raycast(at.Position + V(0, 3, 0), V(0, -6, 0), hard)
			if not down or math.abs(down.Position.Y - best.floorY) >= 1.2 or not inShop(down.Position) then
				return nil
			end
			for dx = -2, 2, 0.5 do -- wall behind it all the way across, so no doorway is blocked
				for _, y in { 1.5, 4.5 } do
					if not workspace:Raycast((at * CFrame.new(dx, y, 0)).Position, back * 3, soft) then
						return nil
					end
				end
			end
			local stand = CFrame.new(V(at.X, down.Position.Y, at.Z)) * at.Rotation
			if empty(stand * CFrame.new(0, 3.3, -0.6), V(3, 5.4, 1.6)) and empty(stand * CFrame.new(0, 3, -3), V(3, 4, 2.5)) then -- room to stand at it
				return stand
			end
			return nil
		end
		local turn = CFrame.lookAt(V(best.face.X, best.floorY, best.face.Z), V(best.face.X, best.floorY, best.face.Z) - out) -- screen into the shop
		for step = 0, 60 do
			local x = (step % 2 == 0 and 1 or -1) * math.ceil(step / 2) * 0.5
			local stand = fits(turn * CFrame.new(x, 0, -1.25), out)
			if stand then
				return stand, ("inside %s, %.1f along"):format(inShop(stand.Position), x)
			end
		end
		-- no room along the front: against a side wall of the same room, a few steps in
		for d = 4, 14 do
			for _, side in { 1, -1 } do
				local p = (turn * CFrame.new(0, 0, -d)).Position + V(0, 3, 0)
				local dir = turn.RightVector * side
				local hit = workspace:Raycast(p, dir * 14, hard)
				if hit and math.abs(hit.Normal:Dot(dir)) > 0.95 then
					local face = V(hit.Position.X, best.floorY, hit.Position.Z)
					local stand = fits(CFrame.lookAt(face, face - dir) * CFrame.new(0, 0, -1.25), dir)
					if stand then
						return stand, ("inside %s, side wall %d in"):format(inShop(stand.Position), d)
					end
				end
			end
		end
		return nil
	end
	local taken = {} -- shops that already have one
	for _, a in list do
		if a:GetAttribute("Indoors") then
			taken[inShop(a.Position) or ""] = true
		end
	end
	local function move(a, stand)
		local kids = {} -- the 3D model is a separate anchored part: it moves along
		for _, k in a:GetDescendants() do
			if k:IsA("BasePart") then
				kids[k] = a.CFrame:ToObjectSpace(k.CFrame)
			end
		end
		a.CFrame = stand * CFrame.new(0, 3, 0)
		for k, rel in kids do
			k.CFrame = a.CFrame * rel
		end
		a:SetAttribute("Indoors", true)
		taken[inShop(stand.Position) or ""] = true
	end
	local said, left = {}, {}
	for _, a in list do -- first each one goes into the shop it stands at
		local ground = a.CFrame * CFrame.new(0, -3, 0)
		if a:GetAttribute("Indoors") then
			said[a] = "already inside"
		elseif a == plaza then
			said[a] = "stays outside (the plaza kiosk is its own booth)"
		else
			local stand, how = spotIn(ground, ground.LookVector)
			if stand then
				move(a, stand)
				said[a] = how
			else
				table.insert(left, a)
			end
		end
	end
	for _, a in left do -- a building with no shop you can walk into: the nearest real shop without one takes it
		said[a] = "stays outside (no room in)"
		local shops = {}
		for _, s in workspace.Shops:GetChildren() do
			if s:IsA("BasePart") and not taken[s.Name] and (s.Position - a.Position).Magnitude < 720 then
				table.insert(shops, s)
			end
		end
		table.sort(shops, function(p, q)
			return (p.Position - a.Position).Magnitude < (q.Position - a.Position).Magnitude
		end)
		for _, s in shops do
			local stand, how
			local w = (s:GetAttribute("Width") or 20) / 2
			for _, x in { 0, -w / 2, w / 2, -w * 0.8, w * 0.8 } do -- along the front, past the door
				local at = s.CFrame * CFrame.new(x, 3, 0)
				local wall = workspace:Raycast(at.Position, -s.CFrame.LookVector * 15, hard) -- the shop front, from its spot
				local front = (wall and V(wall.Position.X, s.Position.Y, wall.Position.Z) or at.Position) + s.CFrame.LookVector * 2.5
				local down = workspace:Raycast(front + V(0, 4, 0), V(0, -10, 0), hard)
				if down and not stand then
					stand, how = spotIn(CFrame.new(down.Position) * s.CFrame.Rotation, s.CFrame.LookVector)
				end
			end
			if stand then
				move(a, stand)
				said[a] = how .. " (its own building has no shop)"
				break
			end
		end
	end
	local report = {}
	for _, a in list do
		table.insert(report, ("(%.0f,%.0f) %s"):format(a.Position.X, a.Position.Z, said[a]))
	end
	for _, p in glass do
		p.CanQuery = false
	end
	-- the 3D model sits on its part the same way the plaza one does (atmsClear moves only the part)
	local model = plaza and plaza:FindFirstChild("ATMMesh")
	if model then
		local rel = plaza.CFrame:ToObjectSpace(model.CFrame)
		for _, a in list do
			local m = a:FindFirstChild("ATMMesh")
			if m then
				m.CFrame = a.CFrame * rel
			end
		end
	end
	return table.concat(report, "\n")
end

return B
