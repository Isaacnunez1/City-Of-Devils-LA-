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
	room:SetAttribute("Origin", origin) -- the placing preview needs to know where the floor is
	room:SetAttribute("Size", sizeName)
	return room, door
end

return Interiors
