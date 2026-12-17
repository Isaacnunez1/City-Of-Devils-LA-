--[[
	Rain: water falling around you and splashing on whatever it lands on. The sky
	above you is a grid of squares; each one knows what's under it, so rain stops
	at roofs and awnings and never falls indoors. How hard it rains comes from
	Client.Sky, how much gets drawn from Settings.
]]

local RunService = game:GetService("RunService")

local Settings = require(script.Parent.Settings)
local Sky = require(script.Parent.Sky)

local Rain = {}

local STREAK = "rbxassetid://101787688959104"
local SHEET = "rbxassetid://80927799363522"
local SPLASH = "rbxassetid://102773614794793"

local SIZE = 9 -- studs across one square
local HIGH = 24 -- rain starts this far above your eyes
local FALL = 78 -- studs a second
local SPLASHES = 44

local rng = Random.new()
local camera = workspace.CurrentCamera
local folder = Instance.new("Folder")
folder.Name = "Rain"
folder.Parent = workspace

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace:WaitForChild("City"), workspace:WaitForChild("Shops"), workspace:FindFirstChild("Supplier"), workspace:FindFirstChild("BlackMarket") }

-- The highest thing under this square. The city doesn't move, so ask once,
-- and again if a new piece of it loads in over that square.
local floors = {}
local function arrived(part)
	if next(floors) == nil or not part:IsA("BasePart") or part:IsA("MeshPart") and part.Size.X <= 24 then
		return
	end
	local cf, half = part.CFrame, part.Size / 2
	local x = math.abs(cf.RightVector.X) * half.X + math.abs(cf.UpVector.X) * half.Y + math.abs(cf.LookVector.X) * half.Z
	local z = math.abs(cf.RightVector.Z) * half.X + math.abs(cf.UpVector.Z) * half.Y + math.abs(cf.LookVector.Z) * half.Z
	if math.max(x, z) > SIZE * 12 then
		table.clear(floors)
		return
	elseif math.min(x, z) < 1 then
		return
	end
	for gx = math.floor((cf.X - x) / SIZE), math.ceil((cf.X + x) / SIZE) do
		for gz = math.floor((cf.Z - z) / SIZE), math.ceil((cf.Z + z) / SIZE) do
			floors[gx * 100003 + gz] = nil
		end
	end
end
workspace.City.DescendantAdded:Connect(arrived)
workspace.Shops.DescendantAdded:Connect(arrived)

local function floorAt(gx, gz)
	local key = gx * 100003 + gz
	local y = floors[key]
	if not y then
		y = -4
		for _, off in { Vector3.zero, Vector3.new(0.42, 0, 0.42), Vector3.new(-0.42, 0, 0.42), Vector3.new(0.42, 0, -0.42), Vector3.new(-0.42, 0, -0.42) } do
			local from = Vector3.new((gx + off.X) * SIZE, 220, (gz + off.Z) * SIZE)
			local hit = workspace:Raycast(from, Vector3.yAxis * -230, params)
			if hit and not hit.Instance:IsA("MeshPart") or hit and hit.Instance.Size.X > 24 then -- wires and treetops don't keep you dry
				y = math.max(y, hit.Position.Y)
			elseif hit then
				y = math.max(y, 0)
			end
		end
		floors[key] = y
	end
	return y
end

local cells, size = {}, 0
local function emitter(parent, texture, props)
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Enabled, e.Rate = texture, false, 0
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Speed, e.SpreadAngle = NumberRange.new(FALL * 0.92, FALL * 1.08), Vector2.new(1, 1)
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
	e.Rotation = NumberRange.new(90) -- the pictures stand upright
	e.LightInfluence, e.LightEmission = 1, 0.12
	e.Color = ColorSequence.new(Color3.fromRGB(186, 194, 204))
	for key, value in props do
		e[key] = value
	end
	e.Parent = parent
	return e
end

local function build(radius)
	for _, cell in cells do
		cell.part:Destroy()
	end
	table.clear(cells)
	size = radius * 2 + 1
	for x = 0, size - 1 do
		for z = 0, size - 1 do
			local part = Instance.new("Part")
			part.Anchored, part.Transparency = true, 1
			part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
			part.Size = Vector3.new(SIZE, 0.2, SIZE)
			part.Parent = folder
			cells[x * size + z] = {
				part = part, x = x, z = z,
				near = emitter(part, STREAK, { Size = NumberSequence.new(1.4), Transparency = NumberSequence.new(0.6) }),
				far = emitter(part, SHEET, { Size = NumberSequence.new(8.5), Transparency = NumberSequence.new(0.62) }),
			}
		end
	end
end

-- Splashes: little crowns that jump from spot to spot.
local wetSpots = {}
local board = Instance.new("Part")
board.Anchored, board.Transparency, board.Size = true, 1, Vector3.one * 0.05
board.CanCollide, board.CanQuery, board.CanTouch, board.CFrame = false, false, false, CFrame.identity
board.Parent = folder
for i = 1, SPLASHES do
	local spot = Instance.new("Attachment")
	spot.Parent = board
	local e = emitter(spot, SPLASH, {
		Orientation = Enum.ParticleOrientation.FacingCameraWorldUp, Speed = NumberRange.new(0), Rotation = NumberRange.new(0), Lifetime = NumberRange.new(0.13, 0.24),
		Size = NumberSequence.new(0.14, 0.62), LightEmission = 0.2,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 0.5), NumberSequenceKeypoint.new(1, 1) }),
	})
	wetSpots[i] = { spot, e }
end

local turn, owed, on = 0, 0, false
local function splash(many)
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	local middle = eye + Vector3.new(look.X, 0, look.Z) * 14
	for _ = 1, many do
		local a, r = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber()) * 26
		local from = Vector3.new(middle.X + math.cos(a) * r, 220, middle.Z + math.sin(a) * r)
		local hit = workspace:Raycast(from, Vector3.yAxis * -230, params)
		if hit and hit.Normal.Y > 0.6 and hit.Position.Y < eye.Y + 4 then
			turn = turn % SPLASHES + 1
			local it = wetSpots[turn]
			it[1].Position = hit.Position + Vector3.yAxis * 0.16
			it[2]:Emit(1)
		end
	end
end

local function off()
	if on then
		on = false
		for _, cell in cells do
			cell.near.Enabled, cell.far.Enabled = false, false
		end
	end
end

local wait = 0
RunService.RenderStepped:Connect(function(dt)
	camera = workspace.CurrentCamera
	local hard = Sky.now.Rain
	local eye = camera.CFrame.Position
	if hard < 0.04 or eye.Y < -15 then -- homes are under the map
		off()
		return
	end
	local level = Settings.level()
	if size ~= level.Rain * 2 + 1 then
		build(level.Rain)
	end
	owed = math.min(owed + dt * hard * 260 * level.Particles, 12)
	local many = math.floor(owed)
	owed -= many
	splash(many)

	wait -= dt
	if wait > 0 then
		return
	end
	wait, on = 0.12, true
	local wind = workspace.GlobalWind * 0.55
	local way = Vector3.new(wind.X, -FALL, wind.Z).Unit
	local top = eye.Y + HIGH
	local cx, cz = math.round(eye.X / SIZE), math.round(eye.Z / SIZE)
	local half = level.Rain
	for _, cell in cells do
		-- each square stays put until you walk far enough for it to wrap around
		local gx = cx - half + (cell.x - (cx - half)) % size
		local gz = cz - half + (cell.z - (cz - half)) % size
		local floor = floorAt(gx, gz)
		local drop = top - floor
		if drop < 3 then
			cell.near.Enabled, cell.far.Enabled = false, false
			continue
		end
		local away = math.max(math.abs(gx - cx), math.abs(gz - cz))
		local time = drop / FALL
		local at = Vector3.new(gx * SIZE, floor, gz * SIZE) - way * (drop / -way.Y)
		if cell.at ~= at then
			cell.at = at
			cell.part.CFrame = CFrame.fromMatrix(at, way:Cross(Vector3.zAxis).Unit * -1, -way)
		end
		cell.near.Lifetime, cell.far.Lifetime = NumberRange.new(time * 0.97), NumberRange.new(time * 0.9)
		cell.near.Enabled, cell.far.Enabled = away <= 2, away >= 2
		cell.near.Rate, cell.far.Rate = 90 * hard * level.Particles, 13 * hard * level.Particles
	end
end)

return Rain
