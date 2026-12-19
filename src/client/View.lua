--[[
	View: the camera behind you. It sits over your shoulder, trails a little when
	you take off, catches up when you stop, dips when you land and breathes with
	you. First person is in Guns.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Guns = require(script.Parent.Guns)
local Settings = require(script.Parent.Settings)

local player = Players.LocalPlayer
local stance = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Stance")
local CF, ANG, rad, V3 = CFrame.new, CFrame.Angles, math.rad, Vector3.new

local turn = nil -- just spawned: look where you're facing
local clean = nil -- the camera without our movement on it
local trail = nil -- where the camera thinks you are
local shoulder, stride, pace, wide = 0, 0, 0, 0
local dip, dipSpeed, falling = 0, 0, 0
local ROOM, OPEN = 6.5, 40 -- how far back it may sit inside a home: rooms are small, and it would end up out on the street
local leash = OPEN
local told, toldAt = V3(), 0
local params = RaycastParams.new()
params.RespectCanCollide = true

local function ease(now, goal, rate, dt)
	return now + (goal - now) * (1 - math.exp(-rate * dt))
end

RunService:BindToRenderStep("ViewClean", Enum.RenderPriority.Camera.Value - 2, function()
	if clean then
		workspace.CurrentCamera.CFrame = clean -- or it would pile up
		clean = nil
	end
	local root = turn and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local focus = root.Position + V3(0, 1.5, 0)
		workspace.CurrentCamera.CFrame = CFrame.lookAt(focus - turn * 11 + V3(0, 2.5, 0), focus)
		turn = nil
	end
end)
local facing = false -- the camera is ours for a moment (touch screens)
local function spawned(character)
	local function face()
		local way = character:GetAttribute("FaceTo")
		if not way then
			return
		end
		if not UserInputService.TouchEnabled then
			turn = way
			return
		end
		-- On a touch screen the camera follows you by itself and would swing right back: taking it away for
		-- a moment makes it forget where it was.
		local camera = workspace.CurrentCamera
		if facing then
			turn = way -- asked again before the first turn was over: the last one counts
			return
		end
		if camera.CameraType ~= Enum.CameraType.Custom then
			return
		end
		facing = true
		camera.CameraType = Enum.CameraType.Scriptable
		RunService.Heartbeat:Wait()
		clean, turn = nil, character:GetAttribute("FaceTo") or way
		for _ = 1, 10 do
			RunService.Heartbeat:Wait()
			if not turn then
				break
			end
		end
		camera.CameraType = Enum.CameraType.Custom
		facing = false
	end
	character:GetAttributeChangedSignal("FaceTo"):Connect(face)
	task.spawn(face)
end
player.CharacterAdded:Connect(spawned)
if player.Character then
	spawned(player.Character)
end

-- Windows: rays go through them (people have to see and shoot through glass), so the camera used to slip
-- into shops and look back out at you through the pane: a white, milky screen. Server.Weather tags them.
local CELL = 16
local panes = {} -- ["x,z"] = { [pane] = true }
local function cells(pane, fn)
	local at, reach = pane.Position, math.max(pane.Size.X, pane.Size.Z) / 2
	for x = (at.X - reach) // CELL, (at.X + reach) // CELL do
		for z = (at.Z - reach) // CELL, (at.Z + reach) // CELL do
			fn(x .. "," .. z)
		end
	end
end
local function add(pane)
	cells(pane, function(key)
		panes[key] = panes[key] or {}
		panes[key][pane] = true
	end)
end
CollectionService:GetInstanceAddedSignal("Pane"):Connect(add)
CollectionService:GetInstanceRemovedSignal("Pane"):Connect(function(pane)
	cells(pane, function(key)
		if panes[key] then
			panes[key][pane] = nil
		end
	end)
end)
for _, pane in CollectionService:GetTagged("Pane") do
	add(pane)
end

-- How far along from -> from + out the first pane is (1 = nothing in the way).
local function glassAt(from, out)
	local first = 1
	local to = from + out
	for x = math.min(from.X, to.X) // CELL, math.max(from.X, to.X) // CELL do
		for z = math.min(from.Z, to.Z) // CELL, math.max(from.Z, to.Z) // CELL do
			for pane in panes[x .. "," .. z] or {} do
				local a, d, half = pane.CFrame:PointToObjectSpace(from), pane.CFrame:VectorToObjectSpace(out), pane.Size / 2
				local enter, leave = 0, 1
				for _, axis in { "X", "Y", "Z" } do
					local h = half[axis] + 0.3
					if math.abs(d[axis]) < 1e-5 then
						if math.abs(a[axis]) > h then
							leave = -1
						end
					else
						local t1, t2 = (-h - a[axis]) / d[axis], (h - a[axis]) / d[axis]
						enter, leave = math.max(enter, math.min(t1, t2)), math.min(leave, math.max(t1, t2))
					end
				end
				if enter <= leave and enter > 0 then
					first = math.min(first, enter)
				end
			end
		end
	end
	return first
end

-- Other people see your head turn to what you're looking at.
local function tell(camera, root)
	local now = os.clock()
	local look = root.CFrame:VectorToObjectSpace(camera.LookVector)
	local yaw, pitch = math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
	local value = V3(pitch, yaw, 0)
	if now - toldAt > 0.2 and (value - told).Magnitude > 0.08 then
		told, toldAt = value, now
		stance:FireServer(pitch, 0, false, yaw)
	end
	player.Character:SetAttribute("Pitch", pitch)
	player.Character:SetAttribute("Yaw", yaw)
end

RunService:BindToRenderStep("View", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or Guns.current() or character:GetAttribute("InCar") or camera.CameraType ~= Enum.CameraType.Custom then
		trail = nil
		return
	end
	local cf, focus = camera.CFrame, camera.Focus.Position
	tell(cf, root)
	local away = (cf.Position - focus).Magnitude
	local weight = math.clamp((away - 1.5) / 3, 0, 1)
	if weight == 0 then
		trail = nil
		return
	end
	clean = cf
	local velocity = root.AssemblyLinearVelocity
	local speed = V3(velocity.X, 0, velocity.Z).Magnitude
	local bobs = Settings.get("Bob")

	-- it follows you, it isn't bolted to you
	if not trail or (trail - focus).Magnitude > 12 then
		trail = focus
	end
	trail = V3(ease(trail.X, focus.X, 9, dt), ease(trail.Y, focus.Y, 13, dt), ease(trail.Z, focus.Z, 9, dt))
	local lag = trail - focus
	lag = lag.Magnitude > 1.9 and lag.Unit * 1.9 or lag

	-- landing
	if velocity.Y < -10 then
		falling = math.max(falling, -velocity.Y)
	elseif falling > 0 and humanoid.FloorMaterial ~= Enum.Material.Air then
		dipSpeed -= math.min(falling / 11, 5)
		falling = 0
	end
	dipSpeed += (-dip * 120 - dipSpeed * 15) * math.min(dt, 1 / 30)
	dip += dipSpeed * math.min(dt, 1 / 30)

	shoulder = ease(shoulder, (character:GetAttribute("Sprinting") and 0.85 or 1.25) * weight, 5, dt)
	pace = ease(pace, math.clamp(speed / 20, 0, 1), 7, dt)
	stride += speed * dt * 0.95
	local now = os.clock()
	local tired = character:GetAttribute("Winded") and 2.6 or 1
	local sway = V3(math.noise(now * 0.22, 3) * 0.5, math.noise(now * 0.2, 9) * 0.5, 0) * tired
		+ V3(math.sin(now * 1.5 * tired) * 0.12 * tired, 0, 0)
	local step = V3(math.sin(stride * 0.5) * 0.07, math.abs(math.cos(stride * 0.5)) * 0.1 - 0.05, 0) * pace * bobs

	local goal = cf * CF(shoulder + step.X, 0.2 * weight + step.Y + dip, 0) + lag * weight
	goal *= ANG(rad(sway.X * bobs), rad(sway.Y * bobs), rad(math.sin(stride * 0.5) * 0.35 * pace * bobs))
	-- not through walls
	params.FilterDescendantsInstances = { character }
	local out = goal.Position - focus
	local hit = workspace:Spherecast(focus, 0.35, out, params)
	if hit and not (hit.Instance:FindFirstAncestorOfClass("Model") and hit.Instance:FindFirstAncestorOfClass("Model"):FindFirstChildOfClass("Humanoid")) then
		goal = goal.Rotation + focus + out.Unit * hit.Distance
	end
	leash = player:GetAttribute("Inside") and ease(math.min(leash, math.max(away, ROOM)), ROOM, 7, dt) or ease(leash, OPEN, 2, dt)
	if (goal.Position - focus).Magnitude > leash then
		goal = goal.Rotation + focus + (goal.Position - focus).Unit * leash
	end
	local there = goal.Position - focus
	local glass = glassAt(focus, there)
	if glass < 1 then
		goal = goal.Rotation + focus + there * glass
	end
	camera.CFrame = goal
	wide = ease(wide, character:GetAttribute("Sprinting") and speed > 12 and 7 or 0, 4, dt)
	camera.FieldOfView = 70 + wide
end)

-- Poles, posts and signs between the camera and you (or right in its face) go see-through.
local THIN = 4 -- studs: anything wider than this both ways is a wall, and the camera already stays off those
local posts, look, lookAt = {}, {}, 0 -- [part] = how see-through it is now; what's in the way
local around = OverlapParams.new()
local function thin(part)
	local model = part.Parent
	if not part.Anchored or part.Transparency >= 1 or not model or model:HasTag("SwingDoor") or model:HasTag("RollUp") or model:FindFirstChildOfClass("Humanoid") then
		return false -- (Client.Doors looks after the doors)
	end
	local s = part.Size
	return math.max(math.min(s.X, s.Y), math.min(s.Y, s.Z), math.min(s.X, s.Z)) < THIN
end
RunService:BindToRenderStep("Posts", Enum.RenderPriority.Camera.Value + 4, function(dt)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local now = os.clock()
	if now > lookAt then
		lookAt = now + 0.1
		table.clear(look)
		local eye = workspace.CurrentCamera.CFrame
		if head and (eye.Position - head.Position).Magnitude > 2.5 then
			local way = head.Position - eye.Position
			around.FilterDescendantsInstances = { character }
			local box = CFrame.lookAt(eye.Position + way / 2, head.Position)
			for _, part in workspace:GetPartBoundsInBox(box, V3(2.6, 2.2, way.Magnitude), around) do
				if thin(part) and not part:FindFirstAncestorOfClass("Tool") then
					look[part] = true
				end
			end
		end
	end
	for part in look do
		posts[part] = posts[part] or 0
	end
	for part, seen in posts do
		local goal = look[part] and 0.8 or 0
		seen = ease(seen, goal, 10, dt)
		seen = math.abs(goal - seen) < 0.02 and goal or seen
		part.LocalTransparencyModifier = seen
		posts[part] = (seen > 0 or look[part]) and seen or nil
	end
end)

return {}
