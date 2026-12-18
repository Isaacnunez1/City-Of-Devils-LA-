--[[
	Races (client): moves the cars at a street meet on this device (Server.Races sets them up).
	A car with "Donut" spins round the crossing, its back end out and smoking. A car with "Race"
	drives the meet's route (Shared.Street.path) at its "Pace" from "Start" (server time), on the
	road under it. They're scenery: nothing hits them and nothing about them is decided here.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Street = require(ReplicatedStorage.Shared:WaitForChild("Street"))

local Races = {}

local cars = {} -- [model] = { body, path = { points, length } }
local down = RaycastParams.new()
down.FilterType = Enum.RaycastFilterType.Exclude

local function pathFor(model) -- the route this race is on: the meet whose start line it was put on
	local p = model:GetPivot().Position
	local best, far
	for _, meet in Street.Meets do
		local path, length = Street.path(meet.Route)
		local d = (path[1] - p * Vector3.new(1, 0, 1)).Magnitude
		if not far or d < far then
			best, far = { path, length }, d
		end
	end
	return best
end

local function add(model)
	if not model:IsA("Model") then
		return
	end
	local info = { body = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart") }
	if model:GetAttribute("Race") then
		info.path = pathFor(model)
	end
	cars[model] = info
	local smoke = model:FindFirstChild("Smoke", true)
	if smoke then
		smoke.Rate = 26
	end
end

local function ground(position, model)
	down.FilterDescendantsInstances = { model, workspace:FindFirstChild("Meet") }
	local hit = workspace:Raycast(position + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), down)
	return hit and hit.Position.Y or position.Y
end

RunService.RenderStepped:Connect(function()
	local now = workspace:GetServerTimeNow()
	for model, info in cars do
		if not model.Parent or not info.body then
			cars[model] = nil
			continue
		end
		local half = info.body.Size.Y / 2
		local center = model:GetAttribute("Donut")
		if center then
			local r = model:GetAttribute("Radius") or 9
			local a = now * 1.6
			local p = center + Vector3.new(math.cos(a), 0, math.sin(a)) * r
			local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
			-- the nose points in, the back end slides out
			local look = (tangent:Lerp((center - p).Unit, 0.55)).Unit
			local y = ground(p, model)
			info.body.CFrame = CFrame.lookAt(Vector3.new(p.X, y + half, p.Z), Vector3.new(p.X, y + half, p.Z) + look)
		elseif info.path then
			local start, pace = model:GetAttribute("Start") or now, model:GetAttribute("Pace") or 60
			local t = math.max(0, now - start)
			local ramp = math.min(t, 3) -- they take off, they don't teleport to speed
			local distance = pace * (t - 3 + ramp * ramp / 6)
			if t < 3 then
				distance = pace * t * t / 6
			end
			distance = math.min(distance, info.path[2])
			local cf = Street.at(info.path[1], distance, model:GetAttribute("Side") or 0)
			local y = ground(cf.Position, model)
			info.body.CFrame = cf.Rotation + Vector3.new(cf.X, y + half, cf.Z)
			local smoke = model:FindFirstChild("Smoke", true)
			if smoke then
				smoke.Rate = t < 2.5 and 30 or 0
			end
		end
	end
end)

CollectionService:GetInstanceAddedSignal("MeetCar"):Connect(add)
CollectionService:GetInstanceRemovedSignal("MeetCar"):Connect(function(model)
	cars[model] = nil
end)
for _, model in CollectionService:GetTagged("MeetCar") do
	add(model)
end

return Races
