--[[
	Freeway: the cars up on the freeways (River Fwy, Border Fwy). Only for looks: every device drives its own,
	and only while the freeway is close enough to see. Nobody can get up there.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- each one: which way it runs ("Z" = north-south), where its middle is, how high, how much of it there is, how many cars
local ROADS = {
	{ along = "Z", middle = 420, deck = 27, from = -415, to = 340, count = 14 }, -- R7, the River Fwy (north of Sereno St it's a real road now, and south of B6 it narrows into Hwy 66: tools/build_world.luau)
	{ along = "X", middle = 280, deck = 40, from = -415, to = 970, count = 12 }, -- B6, the Border Fwy (west of The Flats it's P4, a real road)
}
-- lanes: how far from the middle, which way they go. On R7 north on the east side; on B6 east on the south side
local LANES = { { 5.2, -1 }, { 14, -1 }, { 23, -1 }, { -5.2, 1 }, { -14, 1 }, { -23, 1 } }
local SEE = 700

local shelf = ReplicatedStorage:WaitForChild("FreewayCars", 10)
if not shelf then
	return {}
end

local folder = Instance.new("Folder")
folder.Name = "FreewayTraffic"
local kinds, cars = shelf:GetChildren(), {}

local function lamp(size, color)
	local p = Instance.new("Part")
	p.Size, p.Color, p.Material = size, color, Enum.Material.Neon
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Parent = folder
	return p
end

for _, road in ROADS do
	for i = 1, road.count do
		local body = kinds[(i * 3 + road.deck) % #kinds + 1]:Clone()
		body.Parent = folder
		local lane = LANES[(i - 1) % #LANES + 1]
		if road.along == "X" then
			lane = { -lane[1], lane[2] }
		end
		local low = body.Size
		table.insert(cars, {
			road = road, body = body, lane = lane, speed = (lane[1] * lane[2] < -20 and 60 or 74) + math.random(-4, 4),
			z = road.from + (road.to - road.from) * ((i - 1) // #LANES + math.random()) / math.ceil(road.count / #LANES),
			front = lamp(Vector3.new(low.X * 0.8, 0.3, 0.1), Color3.fromRGB(255, 236, 200)), back = lamp(Vector3.new(low.X * 0.8, 0.26, 0.1), Color3.fromRGB(190, 24, 18)),
			high = road.deck + low.Y / 2 + 0.05, long = low.Z / 2 + 0.06,
		})
	end
end
local COUNT = #cars

local function near(p) -- can you see any of them from here?
	for _, road in ROADS do
		if math.abs((road.along == "Z" and p.X or p.Z) - road.middle) < SEE then
			return true
		end
	end
	return false
end

local night
RunService.Heartbeat:Connect(function(dt)
	local camera = workspace.CurrentCamera
	local p = camera.CFrame.Position
	if not near(p) or math.abs(p.Y) > 120 or p.Z > 1500 then -- too far, inside somewhere, or in jail
		folder.Parent = nil
		return
	end
	folder.Parent = workspace
	local dark = Lighting.ClockTime > 17.7 or Lighting.ClockTime < 6.3
	if dark ~= night then
		night = dark
		for _, car in cars do
			car.front.Transparency, car.back.Transparency = dark and 0 or 1, dark and 0 or 1
		end
	end
	local parts, frames = table.create(COUNT * 3), table.create(COUNT * 3)
	for _, car in cars do
		local road = car.road
		car.z += car.speed * car.lane[2] * dt
		if car.z > road.to or car.z < road.from then
			car.z = car.lane[2] > 0 and road.from or road.to
		end
		local cf
		if road.along == "Z" then
			cf = CFrame.new(road.middle + car.lane[1], car.high, car.z) * CFrame.Angles(0, car.lane[2] > 0 and math.pi or 0, 0)
		else
			cf = CFrame.new(car.z, car.high, road.middle + car.lane[1]) * CFrame.Angles(0, car.lane[2] > 0 and -math.pi / 2 or math.pi / 2, 0)
		end
		table.insert(parts, car.body)
		table.insert(frames, cf)
		if dark then
			table.insert(parts, car.front)
			table.insert(frames, cf * CFrame.new(0, -0.3, -car.long))
			table.insert(parts, car.back)
			table.insert(frames, cf * CFrame.new(0, -0.1, car.long))
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end)

return {}
