--[[
	PumpJacks: the oil field's pump jacks nod on your own device (tag PumpJack, built by tools/build_oilfield.luau).
	Each one: the model named Beam rocks about the attribute Pivot, the model named Crank turns about CrankAt
	(both in the jack's own frame, its WorldPivot), the Pitman arms join the crank to the back of the beam and
	the Rod rides up and down with the horse head. Only jacks near the camera move, about 30 times a second.
	The city streams in and out, so jacks come and go by tag.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local NEAR = 420 -- studs from the camera
local STROKE = 0.2 -- how far the beam tips, radians
local THROW = 1.9 -- crank pin from the crank's centre
local STEP = 1 / 30

local jacks = {}

local function add(m)
	if jacks[m] or not m:IsA("Model") then
		return
	end
	local frame = m.WorldPivot
	local P, K = m:GetAttribute("Pivot"), m:GetAttribute("CrankAt")
	local beam, crank = m:FindFirstChild("Beam"), m:FindFirstChild("Crank")
	if not (P and K and beam and crank) then
		return
	end
	local j = {
		model = m,
		frame = frame,
		pivot = frame * CFrame.new(P),
		crankAt = frame * CFrame.new(K),
		P = P,
		K = K,
		speed = m:GetAttribute("Speed") or 1,
		phase = m:GetAttribute("Phase") or 0,
		beam = {},
		crank = {},
		arms = {},
	}
	for _, p in beam:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(j.beam, { p, p.CFrame })
		end
	end
	for _, p in crank:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(j.crank, { p, p.CFrame })
		end
	end
	for _, p in m:GetChildren() do
		if p.Name == "Pitman" and p:IsA("BasePart") then
			table.insert(j.arms, { p, p:GetAttribute("Side") or 0 })
		elseif p.Name == "Rod" and p:IsA("BasePart") then
			j.rod = { p, p.CFrame }
		end
	end
	jacks[m] = j
end

local function drop(m)
	jacks[m] = nil
end

CollectionService:GetInstanceAddedSignal("PumpJack"):Connect(function(m)
	task.defer(add, m)
end)
CollectionService:GetInstanceRemovedSignal("PumpJack"):Connect(drop)
for _, m in CollectionService:GetTagged("PumpJack") do
	add(m)
end

local parts, frames = {}, {}
local function move(j, t)
	local a = t * j.speed + j.phase -- the crank's turn
	local tip = -STROKE * math.cos(a) -- crank pin up = the back of the beam up = the head down
	local swing = j.pivot * CFrame.Angles(0, 0, tip) * j.pivot:Inverse()
	for _, e in j.beam do
		table.insert(parts, e[1])
		table.insert(frames, swing * e[2])
	end
	local spin = j.crankAt * CFrame.Angles(0, 0, a) * j.crankAt:Inverse()
	for _, e in j.crank do
		table.insert(parts, e[1])
		table.insert(frames, spin * e[2])
	end
	local P = j.P
	for _, e in j.arms do
		local pin = (j.crankAt * CFrame.Angles(0, 0, a) * CFrame.new(0, THROW, e[2])).Position
		local back = (swing * j.frame * CFrame.new(-10, P.Y + 0.3, e[2])).Position
		table.insert(parts, e[1])
		table.insert(frames, CFrame.lookAt((pin + back) / 2, back))
	end
	if j.rod then
		local rest = j.frame * CFrame.new(14.9, P.Y - 3.1, 0)
		local dy = (swing * rest).Position.Y - rest.Position.Y
		table.insert(parts, j.rod[1])
		table.insert(frames, j.rod[2] + Vector3.new(0, dy, 0))
	end
end

local since = 0
RunService.Heartbeat:Connect(function(dt)
	since += dt
	if since < STEP then
		return
	end
	since = 0
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local eye = cam.CFrame.Position
	local t = workspace:GetServerTimeNow()
	table.clear(parts)
	table.clear(frames)
	for m, j in jacks do
		if not m.Parent then
			jacks[m] = nil
		elseif (j.frame.Position - eye).Magnitude < NEAR then
			move(j, t)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

return {}
