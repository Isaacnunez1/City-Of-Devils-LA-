--[[
	Interiors: builds the inside of a rented place from its size (see
	Shared.Rooms). They sit far under the city, one per address, and only exist
	while somebody lives there.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Rooms = require(ReplicatedStorage.Shared.Rooms)

local Interiors = {}

local V, at, M, rgb = Vector3.new, CFrame.new, Enum.Material, Color3.fromRGB
local pi = math.pi

-- wall paint and floor, picked per address so places don't all look the same
local LOOKS = {
	{ wall = rgb(150, 142, 118), floor = rgb(92, 70, 50), wood = M.WoodPlanks },
	{ wall = rgb(118, 128, 116), floor = rgb(104, 98, 88), wood = M.Concrete },
	{ wall = rgb(146, 124, 108), floor = rgb(78, 58, 44), wood = M.WoodPlanks },
	{ wall = rgb(122, 124, 130), floor = rgb(84, 66, 52), wood = M.WoodPlanks },
}
local GRIME = "rbxassetid://136563782073624"
local DIRT = "rbxassetid://106944805582892"

local function part(parent, size, cf, color, material)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
	p.CanTouch = false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function stain(p, face, picture, tileU, tileV, alpha)
	local t = Instance.new("Texture")
	t.Texture, t.Face, t.Transparency = picture, face, alpha
	t.StudsPerTileU, t.StudsPerTileV = tileU, tileV
	t.OffsetStudsU = math.random(0, 20)
	t.Parent = p
end

local function prop(parent, name, cf, solid)
	local assets = ServerStorage:FindFirstChild("CityAssets")
	local original = assets and assets:FindFirstChild(name)
	if not original then
		return nil
	end
	local p = original:Clone()
	p.CFrame = cf * at(0, p.Size.Y / 2, 0)
	p.CanCollide, p.CanTouch = solid == true, false
	p.Parent = parent
	return p
end

-- A bay in the old warehouse: bare slab, rusty sheet metal, steel beams, and two tube
-- lights that still work.
local function bay(room, size, origin, seed)
	local w, d, h = size.Width, size.Depth, size.Height
	local steel, sheet = rgb(74, 72, 68), rgb(112, 110, 104)
	local floor = part(room, V(w + 2, 1, d + 2), origin * at(0, -0.5, 0), rgb(108, 104, 98), M.Concrete)
	stain(floor, Enum.NormalId.Top, DIRT, 28, 28, 0.05)
	local function thin(sized, spot, color, material)
		local p = part(room, sized, origin * spot, color, material)
		p.CanCollide, p.CanQuery = false, false
		return p
	end
	part(room, V(w + 2, 1, d + 2), origin * at(0, h + 0.5, 0), rgb(70, 68, 66), M.CorrodedMetal)
	for _, info in {
		{ V(w + 2, h, 1), at(0, h / 2, -d / 2 - 0.5), Enum.NormalId.Back },
		{ V(w + 2, h, 1), at(0, h / 2, d / 2 + 0.5), Enum.NormalId.Front },
		{ V(1, h, d), at(-w / 2 - 0.5, h / 2, 0), Enum.NormalId.Right },
		{ V(1, h, d), at(w / 2 + 0.5, h / 2, 0), Enum.NormalId.Left },
	} do
		local wall = part(room, info[1], origin * info[2], sheet, M.CorrodedMetal)
		stain(wall, info[3], GRIME, 30, h, 0.15)
		local long = info[1].X > info[1].Z
		local run = long and w or d
		for x = -run / 2 + 2, run / 2 - 2, 4 do -- ribs in the sheet metal
			thin(long and V(0.35, h - 4, 0.3) or V(0.3, h - 4, 0.35), info[2] * (long and at(x, 2, 0) or at(0, 2, x)) * (long and at(0, 0, info[2].Z < 0 and 0.6 or -0.6) or at(info[2].X < 0 and 0.6 or -0.6, 0, 0)), sheet:Lerp(steel, 0.5), M.Metal)
		end
		-- a block wall up to your chest, where trucks used to back into it
		thin(long and V(w, 3.6, 0.5) or V(0.5, 3.6, d), info[2] * at(0, -h / 2 + 1.8, 0) * (long and at(0, 0, info[2].Z < 0 and 0.6 or -0.6) or at(info[2].X < 0 and 0.6 or -0.6, 0, 0)), rgb(122, 118, 110), M.Concrete)
	end
	for _, z in { -d / 2 + 4, -d / 6, d / 6, d / 2 - 4 } do -- roof beams, and the legs they stand on
		thin(V(w, 0.9, 0.5), at(0, h - 1, z), steel, M.Metal)
		thin(V(w, 0.25, 0.9), at(0, h - 1.5, z), steel, M.Metal)
		for _, side in { -1, 1 } do
			thin(V(0.7, h, 0.7), at(side * (w / 2 - 0.7), h / 2, z), steel, M.Metal)
		end
	end
	-- high dirty windows, with the yard light behind them
	for i, x in { -16, 0, 16 } do
		local glass = thin(V(8, 2.6, 0.2), at(x, h - 4, d / 2 - 0.4), rgb(96, 92, 78), M.Glass)
		glass.Transparency = 0.15
		for bar = -4, 4, 2 do
			thin(V(0.16, 2.7, 0.3), at(x + bar, h - 4, d / 2 - 0.45), steel, M.Metal)
		end
		if i ~= seed % 3 + 1 then
			local glow = Instance.new("SpotLight")
			glow.Face, glow.Angle, glow.Range, glow.Brightness, glow.Color = Enum.NormalId.Front, 100, 26, 0.5, rgb(232, 160, 96)
			glow.Parent = glass
		end
	end
	-- the roll-up door
	local x, z = size.DoorX, -d / 2
	for _, side in { -1, 1 } do
		thin(V(0.6, 12.4, 0.9), at(x + side * 6.3, 6.2, z + 0.5), steel, M.Metal)
	end
	thin(V(13.4, 1.8, 1.8), at(x, 12.6, z + 0.9), steel, M.Metal)
	local door = part(room, V(12, 11.6, 0.5), origin * at(x, 5.8, z + 0.3), rgb(116, 116, 108), M.Metal)
	stain(door, Enum.NormalId.Back, GRIME, 14, 12, 0.1)
	for y = 1.2, 11, 1.2 do
		thin(V(12, 0.16, 0.7), at(x, y, z + 0.4), rgb(104, 100, 94), M.Metal)
	end
	-- tube lights on chains: one of them is dead
	local lights = { { -16, -7 }, { 14, -7 }, { -16, 9 }, { 14, 9 } }
	for i, spot in lights do
		local dead = i == seed % 4 + 1
		for _, side in { -2, 2 } do
			thin(V(0.08, 3, 0.08), at(spot[1] + side, h - 2.4, spot[2]), steel, M.Metal)
		end
		thin(V(5.4, 0.35, 1.1), at(spot[1], h - 3.9, spot[2]), rgb(120, 118, 110), M.Metal)
		local tube = thin(V(5, 0.2, 0.5), at(spot[1], h - 4.15, spot[2]), dead and rgb(90, 90, 84) or rgb(214, 226, 196), dead and M.SmoothPlastic or M.Neon)
		tube.CastShadow = false
		if not dead then
			local light = Instance.new("SurfaceLight")
			light.Face, light.Angle, light.Range, light.Brightness, light.Color, light.Shadows = Enum.NormalId.Bottom, 150, 34, 1.15, rgb(214, 224, 190), true
			light.Parent = tube
			local fill = Instance.new("PointLight") -- just enough to see the walls
			fill.Range, fill.Brightness, fill.Color = 30, 0.45, light.Color
			fill.Parent = tube
		end
	end
	-- what's left of the last tenant, all of it on the blocked floor in Rooms.Sizes
	local function pallet(px, pz, turned, boxes)
		local spot = at(px, 0, pz) * CFrame.Angles(0, turned, 0)
		for slat = -1.8, 1.8, 0.9 do
			part(room, V(0.6, 0.14, 4.4), origin * spot * at(slat, 0.55, 0), rgb(116, 92, 64), M.WoodPlanks)
		end
		for _, foot in { -1.9, 0, 1.9 } do
			part(room, V(4.3, 0.45, 0.35), origin * spot * at(0, 0.24, foot), rgb(98, 78, 54), M.WoodPlanks)
		end
		for _, b in boxes do
			part(room, V(b[4], b[5], b[4]), origin * spot * at(b[1], 0.62 + b[2] + b[5] / 2, b[3]) * CFrame.Angles(0, b[6] or 0, 0), rgb(140, 110, 74), M.Cardboard)
		end
	end
	pallet(26.6, 18.8, 0.06, { { -0.9, 0, -0.9, 2, 1.8, 0.05 }, { 1.1, 0, 0.8, 2.1, 2, -0.1 }, { -0.6, 1.8, -0.5, 1.6, 1.4, 0.5 } })
	pallet(21.8, 19, -0.12, {})
	pallet(21.9, 18.9, 0.05, {})
	prop(room, "Junk", origin * at(26.4, 0, 14) * CFrame.Angles(0, 1, 0), true)
	prop(room, "Couch", origin * at(-27.6, 0, 17) * CFrame.Angles(0, -pi / 2, 0), true)
	prop(room, "Boxes", origin * at(-21, 0, 20) * CFrame.Angles(0, 0.3, 0), true)
	prop(room, "TrashPile", origin * at(-25.5, 0, 20.4), false)
	for i = 0, 1 do -- steel racks by the wall
		local rack = at(28.2, 0, -11 - i * 5.6)
		for _, rx in { -1.1, 1.1 } do
			for _, rz in { -2.5, 2.5 } do
				part(room, V(0.22, 8, 0.22), origin * rack * at(rx, 4, rz), steel, M.CorrodedMetal)
			end
		end
		for _, y in { 0.6, 3, 5.4, 7.8 } do
			part(room, V(2.5, 0.14, 5.2), origin * rack * at(0, y, 0), rgb(96, 92, 86), M.CorrodedMetal)
		end
		part(room, V(1.6, 1.2, 1.7), origin * rack * at(0, 3.68, i * 2 - 1) * CFrame.Angles(0, 0.1, 0), rgb(134, 106, 72), M.Cardboard)
	end
	return door
end

-- Returns the room model and the door you leave through.
function Interiors.build(address, sizeName, origin)
	local size = Rooms.Sizes[sizeName]
	local w, d, h = size.Width, size.Depth, size.Height
	local seed = 0
	for i = 1, #address do
		seed += address:byte(i) * i
	end
	local look = LOOKS[seed % #LOOKS + 1]
	local trim = look.wall:Lerp(rgb(60, 54, 46), 0.55)

	local room = Instance.new("Model")
	room.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- the whole home loads at once
	room.Name = "Inside " .. address
	room:SetAttribute("Origin", origin) -- the placing preview needs to know where the floor is
	room:SetAttribute("Size", sizeName)
	if sizeName == "Warehouse" then
		local door = bay(room, size, origin, seed)
		door.Name = "ExitDoor"
		return room, door
	end

	local floor = part(room, V(w + 2, 1, d + 2), origin * at(0, -0.5, 0), look.floor, look.wood)
	stain(floor, Enum.NormalId.Top, DIRT, 24, 24, 0.15)
	local ceiling = part(room, V(w + 2, 1, d + 2), origin * at(0, h + 0.5, 0), look.wall:Lerp(rgb(130, 124, 110), 0.5), M.Plaster)
	stain(ceiling, Enum.NormalId.Bottom, DIRT, 30, 30, 0.45)
	local walls = {
		{ V(w + 2, h, 1), at(0, h / 2, -d / 2 - 0.5), Enum.NormalId.Back },
		{ V(w + 2, h, 1), at(0, h / 2, d / 2 + 0.5), Enum.NormalId.Front },
		{ V(1, h, d), at(-w / 2 - 0.5, h / 2, 0), Enum.NormalId.Right },
		{ V(1, h, d), at(w / 2 + 0.5, h / 2, 0), Enum.NormalId.Left },
	}
	for _, info in walls do
		local wall = part(room, info[1], origin * info[2], look.wall, M.Plaster)
		stain(wall, info[3], GRIME, 22, h, 0.05)
		-- baseboard
		local long = math.max(info[1].X, info[1].Z) - 2
		local sideways = info[1].X < info[1].Z
		local board = part(room, sideways and V(1.3, 0.6, d) or V(long, 0.6, 1.3), origin * info[2] * at(0, -h / 2 + 0.3, 0), trim, M.Wood)
		board.CanCollide, board.CanQuery = false, false
	end

	-- the way out
	local door = prop(room, "AptDoor", origin * at(size.DoorX, 0, -d / 2 + 0.1) * CFrame.Angles(0, pi, 0), false)
		or part(room, V(4, 7.6, 0.6), origin * at(size.DoorX, 3.8, -d / 2 + 0.1), rgb(84, 62, 44), M.Wood)
	door.Name = "ExitDoor"

	-- one bare bulb per 18 studs, always a bit too dim
	local count = math.max(1, math.floor(w / 17))
	for i = 1, count do
		local x = (i - (count + 1) / 2) * 17
		local cord = part(room, V(0.08, 1.6, 0.08), origin * at(x, h - 0.8, 0), rgb(26, 24, 22), M.Plastic)
		local bulb = part(room, V(0.45, 0.45, 0.45), origin * at(x, h - 1.8, 0), rgb(255, 206, 140), M.Neon)
		bulb.Shape = Enum.PartType.Ball
		for _, p in { cord, bulb } do
			p.CanCollide, p.CanQuery, p.CastShadow = false, false, false
		end
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = rgb(255, 196, 128), 28, 1.1, true
		light.Parent = bulb
	end

	-- a cracked bathroom mirror by the door
	local glass = origin * at(-w / 2 + 0.12, 5.1, -d / 2 + 2.6)
	local back = part(room, V(0.14, 3.5, 2.5), glass, rgb(70, 62, 52), M.Wood)
	local mirror = part(room, V(0.12, 3.2, 2.2), glass * at(0.05, 0, 0), rgb(96, 104, 106), M.Glass)
	mirror.Reflectance = 0.35
	mirror:AddTag("Mirror")
	for k, crack in { { 0.5, 1.4, 35 }, { 0.15, 1.1, -20 }, { 0.75, 0.7, 70 } } do
		local line = part(room, V(0.02, crack[2], 0.025), glass * at(0.12, 1.1 - crack[1], 0.55 - k * 0.16) * CFrame.Angles(math.rad(crack[3]), 0, 0), rgb(40, 42, 44), M.SmoothPlastic)
		line.CanCollide, line.CanQuery = false, false
	end
	for _, p in { back, mirror } do
		p.CanCollide = false
	end

	-- covered window on the back wall, with a little street light leaking in
	local window = prop(room, "BlindWindow", origin * at(-w * 0.1, 3.2, d / 2 - 0.1), false)
	if window then
		local glow = Instance.new("SpotLight")
		glow.Face, glow.Angle, glow.Range, glow.Brightness = Enum.NormalId.Front, 110, 12, 0.7
		glow.Color = rgb(240, 150, 80)
		glow.Parent = window
	end

	-- what the last tenant left behind (sits on the blocked floor in Rooms.Sizes)
	if sizeName == "House" then
		prop(room, "Kitchenette", origin * at(11, 0, d / 2 - 1.45), true)
		prop(room, "Mattress", origin * at(-15, 0, 9), false)
		prop(room, "Couch", origin * at(-16.1, 0, -2) * CFrame.Angles(0, -pi / 2, 0), true)
	else
		prop(room, "Kitchenette", origin * at(6, 0, d / 2 - 1.45), true)
		prop(room, "Mattress", origin * at(-9.2, 0, 5.4), false)
	end

	return room, door
end

return Interiors
