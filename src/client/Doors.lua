--[[
	Doors: swings every door (tag SwingDoor) on its hinge and rolls every gate (tag RollUp)
	up into its drum, when the server sets the model's Open attribute. Server.Doors decides;
	this only moves them, smoothly, on your screen. Doors stream in and out with the city,
	so each one is picked up when it arrives and forgotten when it leaves.
	A door swings away from whoever opened it (attribute Out), waits for anybody standing in its way,
	and is solid again once it stands open in the room, so nobody walks through it.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local SWING = math.rad(96) -- into the room, against the wall
local SWING_TIME, ROLL_TIME, SLIDE_TIME = 0.75, 2.6, 1.5

local doors = {} -- [model] = { kind, base = { [part] = cf }, hinge, at = 0..1, goal = 0 or 1, ... }
local moving = {}
local waiting = {} -- [model] = connection: its slab or curtain hasn't streamed in yet

local function ease(t)
	return t * t * (3 - 2 * t)
end

local function pose(model, d)
	local a = ease(d.at)
	if d.kind == "slide" then -- a cell door (Server.Jail)
		for part, cf in d.base do
			if part.Parent then
				part.CFrame = cf + d.slide * a
			end
		end
	elseif d.kind == "swing" then
		local by = d.hinge * CFrame.Angles(0, SWING * a * d.way, 0) * d.hinge:Inverse()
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
	if not model:FindFirstChild(kind == "swing" and "Slab" or kind == "slide" and "Block" or "Curtain") then -- still arriving: try again when it does
		waiting[model] = model.DescendantAdded:Connect(function()
			waiting[model]:Disconnect()
			waiting[model] = nil
			task.defer(track, model, kind)
		end)
		return
	end
	local d = { kind = kind, base = {}, at = 0, goal = 0, way = 1 }
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			d.base[p] = p.CFrame
		end
	end
	if kind == "slide" then
		d.slide = model:GetAttribute("Slide") or Vector3.new(-4, 0, 0)
	elseif kind == "swing" then
		local slab = model:FindFirstChild("Slab")
		if not slab then
			return
		end
		d.hinge, d.slab = slab.CFrame * slab.PivotOffset, slab
		local edge = d.hinge:PointToObjectSpace(slab.Position) * Vector3.new(2, 0, 2) -- from the hinge to its far edge
		d.reach, d.rest = edge.Magnitude, math.atan2(-edge.Z, edge.X) -- how wide, and which way it points when shut
		d.tallHalf = slab.Size.Y / 2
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
		if d.goal == 1 and d.at == 0 then
			d.way = model:GetAttribute("Out") and -1 or 1
		end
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

for tag, kind in { SwingDoor = "swing", RollUp = "roll", CellDoor = "slide" } do
	for _, m in CollectionService:GetTagged(tag) do
		task.spawn(track, m, kind)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(m)
		task.defer(track, m, kind) -- let its parts arrive first
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(forget)
end

-- Is somebody standing where the door is about to be? (measured around the hinge)
local Folk = game:GetService("Players")
local function blocked(d)
	local now = d.rest + SWING * ease(d.at) * d.way
	local turning = (d.goal > d.at and 1 or -1) * d.way
	local function hits(character)
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local p = root and d.hinge:PointToObjectSpace(root.Position)
		if not p or math.abs(p.Y - d.hinge:PointToObjectSpace(d.slab.Position).Y) > d.tallHalf + 2 then
			return false
		end
		local away = math.sqrt(p.X * p.X + p.Z * p.Z)
		if away > d.reach + 0.9 or away < 0.3 then
			return false
		end
		local ahead = (math.atan2(-p.Z, p.X) - now) * turning
		ahead = (ahead + math.pi) % (2 * math.pi) - math.pi
		local wide = math.asin(math.min(1.15 / away, 1)) -- how much of the swing a body takes up
		return ahead > -wide * 0.4 and ahead < wide
	end
	for _, player in Folk:GetPlayers() do
		if hits(player.Character) then
			return true
		end
	end
	return false
end

local function solid(d, on) -- only on this screen; the server leaves an open door hollow
	if d.slab and d.slab:GetAttribute("Solid") then
		d.slab.CanCollide = on
	end
end

RunService.Heartbeat:Connect(function(dt)
	for model, d in moving do
		if d.kind == "swing" then
			if blocked(d) then
				solid(d, false)
				continue
			end
			solid(d, d.goal == 0 and d.at == 0 or false)
		end
		local step = dt / (d.kind == "swing" and SWING_TIME or d.kind == "slide" and SLIDE_TIME or ROLL_TIME)
		d.at = d.goal > d.at and math.min(d.at + step, 1) or math.max(d.at - step, 0)
		pose(model, d)
		if d.at == d.goal then
			moving[model] = nil
			solid(d, d.goal == 0 or d.way == 1) -- (one that opened outwards could shut off a narrow landing)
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
