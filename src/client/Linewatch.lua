--[[
	Linewatch: the border patrol and sheriff's trucks driving their loops (Law.Border.Trucks).
	Where each one is comes from the server's clock, so every device draws them in the same place
	and Server.BorderWatch knows what they can see without anything being sent. Only drawn near you.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Law = require(ReplicatedStorage.Shared.Law)

local V3 = Vector3.new
local SEE = 650 -- drawn this close to the camera
local shelf = ReplicatedStorage:WaitForChild("LineTrucks", 10)
if not shelf then
	return {}
end

local folder = Instance.new("Folder")
folder.Name = "LineTrucks"

-- How high the road is here. Kept only once something was hit (the city streams in).
local heights = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
local function height(x, z)
	local key = math.floor(x / 6) .. "," .. math.floor(z / 6)
	if heights[key] then
		return heights[key]
	end
	local city = workspace:FindFirstChild("City")
	if not city then
		return nil
	end
	params.FilterDescendantsInstances = { city }
	local hit = workspace:Raycast(V3(x, 12, z), V3(0, -30, 0), params) -- from low down: under the signs and lamps
	if hit then
		heights[key] = hit.Position.Y
		return hit.Position.Y
	end
	return nil
end

local trucks = {}
for i, data in Law.Border.Trucks do
	local source = shelf:FindFirstChild(data.Kind == "Agent" and "AgentTruck" or "SheriffCar")
	if source then
		local model = source:Clone()
		local body = model.PrimaryPart
		local lamps = {}
		for _, side in { -1, 1 } do
			local lamp = Instance.new("Attachment")
			lamp.Position = V3(side * body.Size.X * 0.32, -body.Size.Y * 0.1, -body.Size.Z / 2)
			lamp.Parent = body
			local beam = Instance.new("SpotLight")
			beam.Face, beam.Angle, beam.Range, beam.Brightness = Enum.NormalId.Front, 60, 38, 1.4
			beam.Color = Color3.fromRGB(255, 236, 200)
			beam.Parent = lamp
			table.insert(lamps, beam)
		end
		local bar = Instance.new("Attachment") -- the light bar: just the glow, slow, no siren
		bar.Position = V3(0, body.Size.Y / 2, -body.Size.Z * 0.05)
		bar.Parent = body
		local glow = Instance.new("PointLight")
		glow.Range, glow.Brightness = 12, 0
		glow.Parent = bar
		table.insert(trucks, { i = i, model = model, body = body, lamps = lamps, glow = glow, half = body.Size.Y / 2, look = nil })
	end
end

local RED, BLUE = Color3.fromRGB(255, 40, 40), Color3.fromRGB(50, 90, 255)
local wasNight
RunService.Heartbeat:Connect(function(dt)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local t = workspace:GetServerTimeNow()
	local night = Lighting.ClockTime > 18.6 or Lighting.ClockTime < 6.2
	local any = false
	for _, truck in trucks do
		local x, z, way = Law.truckAt(truck.i, t)
		local close = math.abs(x - eye.X) < SEE and math.abs(z - eye.Z) < SEE
		local y = close and height(x, z)
		if y then
			any = true
			local look = truck.look and truck.look:Lerp(way, math.min(1, dt * 2.5)) or way
			if look.Magnitude < 0.05 then
				look = way
			end
			truck.look = look.Unit
			truck.body.CFrame = CFrame.lookAlong(V3(x, y + truck.half - 0.05, z), truck.look)
			if truck.model.Parent ~= folder then
				truck.model.Parent = folder
			end
			if night then
				local flash = math.floor(t * 2.4 + truck.i) % 2 == 0
				truck.glow.Color, truck.glow.Brightness = flash and RED or BLUE, 1.2
			elseif truck.glow.Brightness ~= 0 then
				truck.glow.Brightness = 0
			end
		elseif truck.model.Parent then
			truck.model.Parent = nil
			truck.look = nil
		end
		if night ~= wasNight then
			for _, beam in truck.lamps do
				beam.Enabled = night
			end
		end
	end
	wasNight = night
	if any and not folder.Parent then
		folder.Parent = workspace
	end
end)

return {}
