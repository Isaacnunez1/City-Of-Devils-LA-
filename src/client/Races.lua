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
local Settings = require(script.Parent.Settings)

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
end

-- What it sounds like: the same recordings as a real car (Client.Drive), just two of them.
local function noise(info)
	local spot = Instance.new("Attachment")
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [14] = 0.7, [60] = 0.2, [170] = 0 })
	emitter.Parent = spot
	local function loop(id, from, to)
		local player = Instance.new("AudioPlayer")
		player.Asset, player.Looping, player.Volume = "rbxassetid://" .. id, true, 0
		if from then
			player.PlaybackRegion, player.LoopRegion = NumberRange.new(from, to), NumberRange.new(from, to)
		end
		local wire = Instance.new("Wire")
		wire.SourceInstance, wire.TargetInstance, wire.Parent = player, emitter, player
		player.Parent = spot
		player:Play()
		return player
	end
	info.engine, info.tires = loop("5257534962"), loop("9113661510", 1.2, 2.6)
	info.spot = spot
	spot.Parent = info.body
end

-- gas and slide, 0 to 1: what you hear and how much smoke there is
local function work(info, gas, slide, dt)
	info.gas = (info.gas or 0) + (gas - (info.gas or 0)) * math.min(dt * 4, 1)
	info.slide = (info.slide or 0) + (slide - (info.slide or 0)) * math.min(dt * 6, 1)
	info.smoke = info.smoke or info.body:FindFirstChild("Smoke", true)
	if info.smoke then
		info.smoke.Rate = info.slide > 0.05 and info.slide * 26 or 0
	end
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - info.body.Position).Magnitude > 190 then
		if info.spot then
			info.spot:Destroy()
			info.spot = nil
		end
		return
	end
	if not info.spot then
		noise(info)
	end
	local loud = Settings.get("Volume")
	info.engine.Volume = (0.07 + info.gas * 0.25) * loud
	info.engine.PlaybackSpeed = 0.62 + info.gas * 0.75
	info.tires.Volume = info.slide * 0.22 * loud
end

local function ground(position, model)
	down.FilterDescendantsInstances = { model, workspace:FindFirstChild("Meet") }
	local hit = workspace:Raycast(position + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), down)
	return hit and hit.Position.Y or position.Y
end

RunService.RenderStepped:Connect(function(dt)
	local now = workspace:GetServerTimeNow()
	for model, info in cars do
		if not model.Parent or not info.body then
			cars[model] = nil
			continue
		end
		local half = info.body.Size.Y / 2
		local center = model:GetAttribute("Donut")
		local leave = model:GetAttribute("Leave")
		if leave then -- the meet's over: pulls out and goes up the street
			local t = now - leave
			if t < 0 then
				work(info, 0.1, 0, dt)
				continue
			end
			info.from = info.from or info.body.CFrame
			local way = model:GetAttribute("Way")
			local turn = math.min(t / 1.4, 1)
			turn = turn * turn * (3 - 2 * turn)
			local p = info.from.Position + way * (t < 4 and 8 * t * t or 128 + 64 * (t - 4))
			local y = ground(p, model)
			info.body.CFrame = info.from.Rotation:Lerp(CFrame.lookAt(Vector3.zero, way), turn) + Vector3.new(p.X, y + half, p.Z)
			work(info, math.clamp(1.1 - t * 0.08, 0.5, 1), t < 1.6 and 1 or 0, dt)
		elseif center then
			local r = model:GetAttribute("Radius") or 9
			local started, last = model:GetAttribute("Spin"), model:GetAttribute("SpinFor") or 10
			local into = started and math.clamp(now - started, 0, last) or 0
			local a = (model:GetAttribute("Angle") or 0) + (started and Street.spun(into, last) or 0)
			local going = started and into < last - 0.8
			work(info, going and 0.8 + math.sin(now * 2.3) * 0.2 or 0.08, going and into > 0.4 and 1 or 0, dt)
			if not started and info.still == a then
				continue -- resting: nothing to move
			end
			info.still = a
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
			work(info, t < 0.1 and 0.5 or 0.95, t < 2.5 and 1 or 0, dt)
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
