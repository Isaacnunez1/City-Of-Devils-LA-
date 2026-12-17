--[[
	Border: the numbers for drone runs over the fence (Server.Drones, Client.Drone).
	The patrol lights sweep by the clock, so every device draws the same sweep the server checks.
]]

local Border = {}

Border.FENCE = 500 -- the fence, z
Border.TOWER_Z, Border.HEIGHT = 604, 27 -- the patrol towers on the other side, and how high their lights are
Border.LIGHTS = { { -250, 0 }, { 22, 1.7 }, { 292, 3.1 } } -- x, and where in the sweep each one starts
Border.CONE = math.rad(9) -- how wide a beam is
Border.REACH = 260
Border.DROPS = { -- where the people on the other side wait for the cans
	Vector3.new(-236, 0.3, 690), Vector3.new(48, 0.3, 726), Vector3.new(306, 0.3, 664),
}
-- Where a drone can go: Fence Row's yards and the other side, never back over the freeway.
Border.BOX = { West = -376, East = 468, North = 380, South = 790, Ceiling = 72 }
-- How hard the wind pushes, in studs a second, for each kind of weather (Shared.Skies).
Border.WIND = { Clear = 2, Smog = 1.5, HotWind = 9, Overcast = 3, Storm = 12, Rain = 6, Marine = 4, Drizzle = 3 }

-- Where light i is pointing at time t (workspace:GetServerTimeNow()).
function Border.aim(i, t)
	local l = Border.LIGHTS[i]
	return Vector3.new(l[1] + 88 * math.sin(t * 0.42 + l[2]), 0, 580 + 60 * math.sin(t * 0.29 + l[2] * 1.9))
end

function Border.head(i)
	return Vector3.new(Border.LIGHTS[i][1], Border.HEIGHT, Border.TOWER_Z)
end

-- Is something at p inside a beam right now?
function Border.lit(p, t)
	if p.Z < Border.FENCE - 12 then -- they watch the fence and their side of it, not people's yards
		return false
	end
	local edge = math.cos(Border.CONE)
	for i in Border.LIGHTS do
		local o = Border.head(i)
		local to = p - o
		if to.Magnitude < Border.REACH and to.Magnitude > 1 and (Border.aim(i, t) - o).Unit:Dot(to.Unit) > edge then
			return true
		end
	end
	return false
end

function Border.wind(t, weather)
	local strength = Border.WIND[weather] or 3
	local angle = t * 0.035 + math.noise(t * 0.02, 3.1) * 2.5
	local gust = 0.55 + 0.45 * math.noise(t * 0.35, 7.7) + 0.45
	return Vector3.new(math.cos(angle), 0, math.sin(angle)) * strength * gust
end

-- The drone itself: a cheap four-rotor one with a soft bag under it. Body is the part that flies.
function Border.drone(cf)
	local m = Instance.new("Model")
	m.Name = "Drone"
	local DARK, GREY = Color3.fromRGB(32, 33, 36), Color3.fromRGB(70, 72, 76)
	local function part(size, at, color, material, shape)
		local p = Instance.new("Part")
		p.Size, p.Color, p.Material = size, color, material or Enum.Material.SmoothPlastic
		p.CanCollide, p.CanTouch, p.Massless = false, false, true
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if shape then
			p.Shape = shape
		end
		p.CFrame = cf * at
		p.Parent = m
		return p
	end
	local body = part(Vector3.new(1.8, 0.5, 1.8), CFrame.new(), DARK)
	body.Name, body.CanCollide, body.Massless = "Body", true, false
	part(Vector3.new(1.2, 0.2, 1.3), CFrame.new(0, 0.32, 0.1), GREY)
	for _, a in { 45, 135, 225, 315 } do
		local turn = CFrame.Angles(0, math.rad(a), 0)
		part(Vector3.new(0.24, 0.16, 2.4), turn * CFrame.new(0, 0.05, -1.4), DARK)
		local tip = turn * CFrame.new(0, 0, -2.55)
		part(Vector3.new(0.42, 0.38, 0.38), tip * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.pi / 2), GREY, Enum.Material.Metal, Enum.PartType.Cylinder)
		local rotor = part(Vector3.new(0.05, 2, 2), tip * CFrame.new(0, 0.36, 0) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(90, 92, 96), nil, Enum.PartType.Cylinder)
		rotor.Name, rotor.Transparency = "Rotor", 0.6
		part(Vector3.new(0.12, 0.6, 0.12), tip * CFrame.new(0, -0.3, 0), DARK)
	end
	local front = part(Vector3.new(0.3, 0.12, 0.1), CFrame.new(0, 0, -0.92), Color3.fromRGB(255, 60, 40), Enum.Material.Neon)
	front.Name = "Led"
	part(Vector3.new(0.3, 0.12, 0.1), CFrame.new(0, 0, 0.92), Color3.fromRGB(80, 255, 110), Enum.Material.Neon).Name = "Led"
	local bag = part(Vector3.new(1.4, 0.9, 1.2), CFrame.new(0, -0.72, 0), Color3.fromRGB(58, 56, 50), Enum.Material.Fabric)
	bag.Name = "Cargo"
	for _, p in m:GetChildren() do
		if p ~= body then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = body, p, p
		end
	end
	m.PrimaryPart = body
	return m, body
end

return Border
