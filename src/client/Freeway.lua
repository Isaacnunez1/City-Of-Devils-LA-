--[[
	Freeway: the cars up on the River Fwy. Only for looks: every device drives its own,
	and only while the freeway is close enough to see. Nobody can get up there.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local X, DECK = 420, 27 -- the middle of the freeway and how high it is
local FROM, TO = -760, 410 -- how much of it there is
local LANES = { { 5.2, -1 }, { 14, -1 }, { 23, -1 }, { -5.2, 1 }, { -14, 1 }, { -23, 1 } } -- north on the east side, south on the west
local SEE = 700
local COUNT = 18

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

for i = 1, COUNT do
	local body = kinds[(i * 3) % #kinds + 1]:Clone()
	body.Parent = folder
	local lane = LANES[(i - 1) % #LANES + 1]
	local low = body.Size
	cars[i] = {
		body = body, lane = lane, speed = (lane[1] * lane[2] < -20 and 60 or 74) + math.random(-4, 4),
		z = FROM + (TO - FROM) * ((i - 1) // #LANES + math.random()) / math.ceil(COUNT / #LANES),
		front = lamp(Vector3.new(low.X * 0.8, 0.3, 0.1), Color3.fromRGB(255, 236, 200)), back = lamp(Vector3.new(low.X * 0.8, 0.26, 0.1), Color3.fromRGB(190, 24, 18)),
		high = DECK + low.Y / 2 + 0.05, long = low.Z / 2 + 0.06,
	}
end

local night
RunService.Heartbeat:Connect(function(dt)
	local camera = workspace.CurrentCamera
	local p = camera.CFrame.Position
	if math.abs(p.X - X) > SEE or math.abs(p.Y) > 120 or p.Z > 1500 then -- too far, inside somewhere, or in jail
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
		car.z += car.speed * car.lane[2] * dt
		if car.z > TO or car.z < FROM then
			car.z = car.lane[2] > 0 and FROM or TO
		end
		local cf = CFrame.new(X + car.lane[1], car.high, car.z) * CFrame.Angles(0, car.lane[2] > 0 and math.pi or 0, 0)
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
