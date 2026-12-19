--[[
	Doors: swings every door (tag SwingDoor) on its hinge and rolls every gate (tag RollUp)
	up into its drum, when the server sets the model's Open attribute. Server.Doors decides;
	this only moves them, smoothly, on your screen. Doors stream in and out with the city,
	so each one is picked up when it arrives and forgotten when it leaves.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local SWING = math.rad(96) -- into the room, against the wall
local SWING_TIME, ROLL_TIME = 0.75, 2.6

local doors = {} -- [model] = { kind, base = { [part] = cf }, hinge, at = 0..1, goal = 0 or 1, ... }
local moving = {}
local waiting = {} -- [model] = connection: its slab or curtain hasn't streamed in yet

local function ease(t)
	return t * t * (3 - 2 * t)
end

local function pose(model, d)
	local a = ease(d.at)
	if d.kind == "swing" then
		local by = d.hinge * CFrame.Angles(0, SWING * a, 0) * d.hinge:Inverse()
		for part, cf in d.base do
			if part.Parent then
				part.CFrame = by * cf
			end
		end
	else
		local lift = (d.tall - 0.8) * a
		for part, cf in d.base do
			if part.Parent then
				if part == d.curtain then
					local h = d.tall - lift
					part.Size = Vector3.new(d.size.X, h, d.size.Z)
					part.CFrame = cf * CFrame.new(0, (d.tall - h) / 2, 0)
				else
					part.CFrame = cf + Vector3.new(0, lift, 0)
					part.LocalTransparencyModifier = (cf.Position.Y + lift > d.top - 0.5) and 1 or 0
				end
			end
		end
	end
end

local function track(model, kind)
	if doors[model] or waiting[model] then
		return
	end
	if not model:FindFirstChild(kind == "swing" and "Slab" or "Curtain") then -- still arriving: try again when it does
		waiting[model] = model.DescendantAdded:Connect(function()
			waiting[model]:Disconnect()
			waiting[model] = nil
			task.defer(track, model, kind)
		end)
		return
	end
	local d = { kind = kind, base = {}, at = 0, goal = 0 }
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			d.base[p] = p.CFrame
		end
	end
	if kind == "swing" then
		local slab = model:FindFirstChild("Slab")
		if not slab then
			return
		end
		d.hinge = slab.CFrame * slab.PivotOffset
	else
		local curtain = model:FindFirstChild("Curtain")
		if not curtain then
			return
		end
		d.curtain, d.tall, d.size = curtain, curtain.Size.Y, curtain.Size
		d.top = curtain.Position.Y + curtain.Size.Y / 2
	end
	doors[model] = d
	local function update(instant)
		d.goal = model:GetAttribute("Open") and 1 or 0
		if instant then
			d.at = d.goal
			pose(model, d)
		else
			moving[model] = d
		end
	end
	d.conn = model:GetAttributeChangedSignal("Open"):Connect(function()
		update(false)
	end)
	update(true)
end

local function forget(model)
	if waiting[model] then
		waiting[model]:Disconnect()
		waiting[model] = nil
	end
	local d = doors[model]
	if d then
		d.conn:Disconnect()
		doors[model], moving[model] = nil, nil
	end
end

for tag, kind in { SwingDoor = "swing", RollUp = "roll" } do
	for _, m in CollectionService:GetTagged(tag) do
		task.spawn(track, m, kind)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(m)
		task.defer(track, m, kind) -- let its parts arrive first
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(forget)
end

RunService.Heartbeat:Connect(function(dt)
	for model, d in moving do
		local step = dt / (d.kind == "swing" and SWING_TIME or ROLL_TIME)
		d.at = d.goal > d.at and math.min(d.at + step, 1) or math.max(d.at - step, 0)
		pose(model, d)
		if d.at == d.goal then
			moving[model] = nil
		end
	end
end)

-- An open door standing between the camera and you goes nearly see-through: in a small room it used
-- to fill the whole screen.
local Players = game:GetService("Players")
local faded = {} -- [model] = how far (0 = solid)
RunService:BindToRenderStep("DoorFade", Enum.RenderPriority.Camera.Value + 3, function(dt)
	local character = Players.LocalPlayer.Character
	local head = character and character:FindFirstChild("Head")
	local eye = workspace.CurrentCamera.CFrame.Position
	if not head then
		return
	end
	for model, d in doors do
		if d.kind == "swing" and (d.at > 0 or faded[model]) then
			local slab = model:FindFirstChild("Slab")
			local goal = 0
			if slab and d.at > 0 and (slab.Position - eye).Magnitude < 14 then
				-- does the line from your head to the camera go through the slab (or is the camera right up against it)?
				local a, b, half = slab.CFrame:PointToObjectSpace(head.Position), slab.CFrame:PointToObjectSpace(eye), slab.Size / 2 + Vector3.new(0.5, 0.5, 0.5)
				local enter, leave = 0, 1
				for _, axis in { "X", "Y", "Z" } do
					local from, way = a[axis], b[axis] - a[axis]
					if math.abs(way) < 1e-4 then
						leave = math.abs(from) > half[axis] and -1 or leave
					else
						local t1, t2 = (-half[axis] - from) / way, (half[axis] - from) / way
						enter, leave = math.max(enter, math.min(t1, t2)), math.min(leave, math.max(t1, t2))
					end
				end
				local beside = Vector3.new(math.max(math.abs(b.X) - half.X, 0), math.max(math.abs(b.Y) - half.Y, 0), math.max(math.abs(b.Z) - half.Z, 0)).Magnitude
				goal = (enter <= leave or beside < 2.5) and 0.85 or 0
			end
			local now = faded[model] or 0
			now += (goal - now) * (1 - math.exp(-12 * dt))
			now = math.abs(goal - now) < 0.02 and goal or now
			if now ~= faded[model] then
				for part in d.base do
					part.LocalTransparencyModifier = now
				end
			end
			faded[model] = now > 0 and now or nil
		end
	end
end)

return {}
