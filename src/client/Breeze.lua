--[[
	Breeze: what the wind moves. Palms and trees lean and sway, dust and trash
	blow down the street when it picks up.
]]

local RunService = game:GetService("RunService")

local Settings = require(script.Parent.Settings)
local Sky = require(script.Parent.Sky)

local SCRAP = "rbxassetid://94708947730090"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local V3, N = Vector3.new, NumberRange.new

-- Trees
local KINDS = { FanPalm = 1, FanPalmTall = 1.25, FeatherPalm = 0.9, Laurel = 0.4 } -- how bendy
local trees, near = {}, {}
local function add(part)
	if part:IsA("MeshPart") and KINDS[part.Name] and not trees[part] then
		trees[part] = { part = part, rest = part.CFrame, foot = part.CFrame:PointToObjectSpace(part.Position - V3(0, part.Size.Y / 2, 0)), bend = KINDS[part.Name], phase = math.random() * 6 }
	end
end
local city = workspace:WaitForChild("City")
city.DescendantAdded:Connect(add) -- the city loads in pieces
city.DescendantRemoving:Connect(function(part)
	if trees[part] then
		part.CFrame = trees[part].rest
		trees[part].gone = true
		trees[part] = nil
	end
end)
for _, part in city:GetDescendants() do
	add(part)
end

local parts, frames = {}, {}
local function sway()
	local wind = workspace.GlobalWind
	local power = wind.Magnitude / 24
	local t = os.clock()
	local way = power > 0.01 and wind.Unit or Vector3.xAxis
	local side = Vector3.yAxis:Cross(way)
	table.clear(parts)
	table.clear(frames)
	for _, tree in near do
		if tree.gone then
			continue
		end
		local gust = math.noise(t * 0.35 + tree.rest.X * 0.02, tree.rest.Z * 0.02) + 0.5
		local lean = (power * 0.022 * (0.6 + gust) + math.sin(t * 1.5 + tree.phase) * (0.0025 + power * 0.011)) * tree.bend
		local cross = math.sin(t * 1.1 + tree.phase * 2) * (0.002 + power * 0.006) * tree.bend
		local foot = tree.rest * tree.foot
		table.insert(parts, tree.part)
		table.insert(frames, CFrame.new(foot) * CFrame.fromAxisAngle(side, lean) * CFrame.fromAxisAngle(way, cross) * CFrame.new(-foot) * tree.rest)
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Dust and trash
local source = Instance.new("Part")
source.Name = "Breeze"
source.Anchored, source.Transparency, source.Size = true, 1, V3(50, 5, 50)
source.CanCollide, source.CanQuery, source.CanTouch, source.CastShadow = false, false, false, false
source.Parent = workspace
local function blow(props)
	local e = Instance.new("ParticleEmitter")
	e.Rate, e.Speed, e.LightInfluence, e.Rotation = 0, N(0.2, 1), 1, N(0, 360)
	e.WindAffectsDrag, e.Drag = true, 1.6
	for key, value in props do
		e[key] = value
	end
	e.Parent = source
	return e
end
local inOut = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0), NumberSequenceKeypoint.new(0.85, 0), NumberSequenceKeypoint.new(1, 1) })
local trash = {
	{ 3, blow({ Texture = SCRAP, Size = NumberSequence.new(0.22), Lifetime = N(4, 7), Transparency = inOut, RotSpeed = N(-260, 260), Acceleration = V3(0, -0.5, 0), Color = ColorSequence.new(Color3.fromRGB(176, 170, 156)) }) },
	{ 5, blow({ Texture = SCRAP, Size = NumberSequence.new(0.12), Squash = NumberSequence.new(0.7), Lifetime = N(4, 7), Transparency = inOut, RotSpeed = N(-320, 320), Acceleration = V3(0, -0.4, 0), Color = ColorSequence.new(Color3.fromRGB(112, 88, 54)) }) },
	{ 9, blow({ Texture = SMOKE, Size = NumberSequence.new(3, 9), Lifetime = N(2.5, 5), RotSpeed = N(-20, 20), Color = ColorSequence.new(Color3.fromRGB(176, 142, 104)),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.9), NumberSequenceKeypoint.new(1, 1) }) }) },
}

local wait = 0
RunService.RenderStepped:Connect(function(dt)
	local eye = workspace.CurrentCamera.CFrame.Position
	wait -= dt
	if wait <= 0 then
		wait = 1
		local level = Settings.level()
		local keep = {}
		for _, tree in trees do
			if level.Sway > 0 and (tree.rest.Position - eye).Magnitude < level.Sway then
				table.insert(keep, tree)
				tree.moving = true
			elseif tree.moving then
				tree.moving = false
				tree.part.CFrame = tree.rest
			end
		end
		near = keep
		local amount = eye.Y > -15 and (1 - Sky.indoors) * Sky.now.Litter * level.Particles or 0
		for _, it in trash do
			it[2].Rate = it[1] * amount
		end
		local wind = workspace.GlobalWind
		source.CFrame = CFrame.new(eye.X, 2.2, eye.Z) - V3(wind.X, 0, wind.Z) * 0.8 -- upwind, so it blows past you
	end
	sway()
end)

return {}
