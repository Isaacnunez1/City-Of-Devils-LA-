--[[
	Trail: the way to where you're headed, painted on the ground in front of you, only for you
	(owner, Dec 19: pins "never give a trail to follow"). Short blue dashes along the streets
	Client.Guide worked out: on the sidewalk when you walk, in your lane when you drive. They stay
	where they are and you move along them; a new pin or a wrong turn lays a new trail at once.
]]

local Players = game:GetService("Players")

local Guide = require(script.Parent.Guide)

local player = Players.LocalPlayer
local COLOR = Color3.fromRGB(58, 128, 255) -- the blue of the route in Maps (amber got lost in the lane paint)
-- step = from one dash to the next; side = how far right of the middle of the street; ahead = how much of it you see
local WALK = { step = 6, side = 14, ahead = 120, size = Vector3.new(0.7, 0.06, 2.6) }
local DRIVE = { step = 15, side = 6, ahead = 300, size = Vector3.new(0.9, 0.06, 6.5) }
local SEE = 0.35 -- how see-through the closest ones are

local dashes = {}
for i = 1, 20 do
	local p = Instance.new("Part")
	p.Name = "TrailDash"
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = COLOR
	dashes[i] = p
end
local holder = Instance.new("Folder")
holder.Name = "Trail"

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

local madeFor, look -- the route this trail was laid for, and WALK or DRIVE
local line, from = {}, {} -- the route moved over to your side of the street; how far each point is from the start
local found = {} -- [dash number] = its CFrame on the ground

local function lay(route, how)
	madeFor, look = route, how
	line, from, found = {}, { 0 }, {}
	for i, p in route do
		local a, b = route[i - 1], route[i + 1]
		if a and b and (p - a).Magnitude > 0.1 and (b - p).Magnitude > 0.1 then
			local u, v = (p - a).Unit, (b - p).Unit
			local n, m = Vector2.new(-u.Y, u.X), Vector2.new(-v.Y, v.X) -- right of each piece
			line[i] = p + (n + m) / math.max(1 + n:Dot(m), 0.5) * how.side
		else
			line[i] = p
		end
	end
	for i = 2, #line do
		from[i] = from[i - 1] + (line[i] - line[i - 1]).Magnitude
	end
end

local function at(s) -- the point s studs along the line, and the way it goes there
	for i = 2, #line do
		if s <= from[i] and from[i] > from[i - 1] then
			local a, b = line[i - 1], line[i]
			return a:Lerp(b, (s - from[i - 1]) / (from[i] - from[i - 1])), (b - a).Unit
		end
	end
	return nil
end

local function refresh()
	local route = Guide.full
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not route or not root or player:GetAttribute("Inside") or player:GetAttribute("Jailed") or player:GetAttribute("Flying") then
		holder.Parent = nil
		return
	end
	local how = Guide.driving() and DRIVE or WALK
	if madeFor ~= route or look ~= how then
		lay(route, how)
	end
	local me = Vector2.new(root.Position.X, root.Position.Z)
	local best, along = math.huge, 0
	for i = math.max(Guide.leg - 1, 1), math.min(Guide.leg + 3, #line - 1) do
		local d = line[i + 1] - line[i]
		if d.Magnitude > 0.1 then
			local t = math.clamp((me - line[i]):Dot(d) / d:Dot(d), 0, 1)
			local far = (line[i] + d * t - me).Magnitude
			if far < best - 0.5 then
				best, along = far, from[i] + d.Magnitude * t
			end
		end
	end
	params.FilterDescendantsInstances = { character, workspace:FindFirstChild("Cars") or character }
	local y = root.Position.Y
	local first = math.ceil((along + 4) / how.step)
	for i, dash in dashes do
		local k = first + i - 1
		local s = k * how.step
		local cf = found[k]
		if not cf and s < from[#from] - 3 then
			local p, way = at(s)
			local hit = p and workspace:Raycast(Vector3.new(p.X, y + 5, p.Y), Vector3.new(0, -24, 0), params)
			if hit and hit.Instance.Anchored and hit.Normal.Y > 0.6 then
				local ahead = Vector3.new(way.X, 0, way.Y)
				ahead = (ahead - hit.Normal * ahead:Dot(hit.Normal)).Unit
				cf = CFrame.lookAlong(hit.Position + hit.Normal * 0.05, ahead, hit.Normal)
				found[k] = cf
			end
		end
		if cf then
			y = math.min(cf.Y + 3, y + 6)
			local far = (cf.Position - root.Position).Magnitude
			dash.Size, dash.CFrame = how.size, cf
			dash.Transparency = SEE + (1 - SEE) * math.clamp(far / how.ahead, 0, 1) ^ 1.5
			dash.Parent = holder
		else
			dash.Parent = nil
		end
	end
	holder.Parent = workspace.CurrentCamera
end

task.spawn(function()
	while true do
		refresh()
		task.wait(0.1)
	end
end)
Guide.changed:Connect(refresh)

return {}
