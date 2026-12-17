--[[
	View: the camera behind you. It sits over your shoulder, trails a little when
	you take off, catches up when you stop, dips when you land and breathes with
	you. First person is in Guns.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Guns = require(script.Parent.Guns)
local Settings = require(script.Parent.Settings)

local player = Players.LocalPlayer
local stance = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Stance")
local CF, ANG, rad, V3 = CFrame.new, CFrame.Angles, math.rad, Vector3.new

local clean = nil -- the camera without our movement on it
local trail = nil -- where the camera thinks you are
local shoulder, stride, pace, wide = 0, 0, 0, 0
local dip, dipSpeed, falling = 0, 0, 0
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
end)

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
	camera.CFrame = goal
	wide = ease(wide, character:GetAttribute("Sprinting") and speed > 12 and 7 or 0, 4, dt)
	camera.FieldOfView = 70 + wide
end)

return {}
