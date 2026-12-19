--[[
	Weather: decides what the sky is doing for everybody in the server, how wet
	the ground is, and when lightning strikes. Players' devices draw it.
	Other systems can ask Weather.raining() or Weather.kind().
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Skies = require(ReplicatedStorage.Shared.Skies)

local Weather = {}

local HOUR = Config.DayLengthMinutes * 60 / 24 -- seconds in a game hour
local rng = Random.new()
local now, left, wet, nextBolt = Config.FirstWeather, 0, 0, 0
local bearing = rng:NextNumber(0, math.pi * 2)

function Weather.kind()
	return now
end

function Weather.raining()
	return Skies[now].Rain > 0
end

local function start(kind)
	now = kind
	left = rng:NextNumber(Skies[kind].Hours[1], Skies[kind].Hours[2]) * HOUR
	nextBolt = rng:NextNumber(15, 30)
	bearing += rng:NextNumber(-0.8, 0.8)
	workspace:SetAttribute("Weather", kind)
end

local function pick()
	local hour = Lighting.ClockTime
	local part = (hour >= 5 and hour < 10) and 1 or (hour >= 10 and hour < 17) and 2 or (hour >= 17 and hour < 21) and 3 or 4
	local total, list = 0, {}
	for kind, sky in Skies do
		if kind ~= now then
			total += sky.Odds[part]
			table.insert(list, { kind, sky.Odds[part] })
		end
	end
	local roll = rng:NextNumber(0, total)
	for _, choice in list do
		roll -= choice[2]
		if roll <= 0 then
			return choice[1]
		end
	end
	return "Smog"
end

-- Finds every piece of road, sidewalk and roof with nothing over it and tags it
-- "Outside". Players' devices only have part of the city, so they can't tell.
local function findOutside()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.City, workspace.Shops }
	local count = 0
	for _, part in workspace.City:GetDescendants() do
		if part:IsA("BasePart") and part.Material == Enum.Material.Glass and part.CanCollide and not part.CanQuery and math.max(part.Size.X, part.Size.Z) > 2 and part.Size.Y > 2 then
			CollectionService:AddTag(part, "Pane") -- rays go through windows, so the camera has to be told (Client.View)
		end
		if part:IsA("Part") and (part.Material == Enum.Material.Asphalt or part.Material == Enum.Material.Concrete) and part.MaterialVariant == "" and part.Transparency < 0.5 then
			local s = part.Size
			local tall = math.abs(part.CFrame.UpVector.Y) > 0.9 and s.Y or math.abs(part.CFrame.RightVector.Y) > 0.9 and s.X or s.Z
			local area = s.X * s.Y * s.Z / tall
			if area > 5 and tall < 8 and (area > 3000 or not workspace:Raycast(part.Position + Vector3.yAxis * (tall / 2 + 0.1), Vector3.yAxis * 120, params)) then
				CollectionService:AddTag(part, "Outside")
			end
			count += 1
			if count % 300 == 0 then
				task.wait()
			end
		end
	end
end

function Weather.init()
	task.spawn(findOutside)
	start(now)
	if RunService:IsStudio() then -- for testing: set this on the server to change the sky
		workspace:GetAttributeChangedSignal("ForceWeather"):Connect(function()
			local kind = workspace:GetAttribute("ForceWeather")
			if Skies[kind] then
				start(kind)
			end
		end)
	end
	task.spawn(function()
		local wind = Skies[now].Wind
		while true do
			task.wait(1)
			left -= 1
			if left <= 0 then
				start(pick())
			end
			local sky = Skies[now]
			-- rain soaks in over about a minute; the sun needs a few to dry it up
			wet = math.clamp(wet + (sky.Rain > 0 and sky.Rain / Config.SoakSeconds or -(sky.Gloom > 0.3 and 0.5 or 1) / Config.DrySeconds), 0, sky.Rain > 0 and math.max(wet, sky.Rain) or 1)
			workspace:SetAttribute("Wet", math.round(wet * 100) / 100)
			wind += (sky.Wind - wind) * 0.04
			local gust = wind * (0.75 + 0.5 * math.noise(os.clock() * 0.11, 3.7))
			workspace.GlobalWind = Vector3.new(math.cos(bearing), 0, math.sin(bearing)) * gust * 24
			if sky.Thunder then
				nextBolt -= 1
				if nextBolt <= 0 then
					nextBolt = rng:NextNumber(Config.BoltEvery[1], Config.BoltEvery[2])
					workspace:SetAttribute("Bolt", rng:NextNumber(0.3, 1)) -- how close it hit
				end
			end
		end
	end)
end

return Weather
