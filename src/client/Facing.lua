--[[
	Facing: turns the camera around so you can see yourself, for the mirror and for
	trying things on in a shop. You end up in the open part of the screen, next to
	the window. Walk off and it's over.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local Facing = {}

local view = nil -- { frame, near(), done(), from = where you stood, facing, turn, goal, zoom, cf, lamp }
local params = RaycastParams.new()
params.RespectCanCollide = true

local function parts()
	local character = player.Character
	local root, humanoid = character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 then
		return character, root, humanoid
	end
	return nil
end

function Facing.can()
	local character = parts()
	return character ~= nil and not character:GetAttribute("InCar") and not player:GetAttribute("Cuffed") and not player:GetAttribute("HandsUp") and not player:GetAttribute("Stunned")
end

function Facing.stop()
	if not view then
		return
	end
	local done = view.done
	view.lamp:Destroy()
	view.humanoid.AutoRotate = true
	view = nil
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = 70
	if done then
		done()
	end
end

function Facing.turn(way) -- -1 or 1
	if view then
		view.goal += way * math.pi / 4
	end
end

-- frame = the window next to you. near() = true for a close-up of your head. done() = when it ends.
function Facing.start(frame, near, done)
	local character, root, humanoid = parts()
	if not Facing.can() then
		return
	end
	if view then
		view.done = nil
		Facing.stop()
	end
	humanoid:UnequipTools()
	-- turn to wherever there's room to look at you from
	params.FilterDescendantsInstances = { character }
	local best, far = root.CFrame.LookVector, 0
	for _, turn in { 0, 45, -45, 90, -90, 135, -135, 180 } do
		local way = CFrame.Angles(0, math.rad(turn), 0) * root.CFrame.LookVector
		way = (way * Vector3.new(1, 0, 1)).Unit
		local distance = 11
		for _, aside in { 0, 4 } do -- straight at you, and where the camera really sits
			local hit = workspace:Spherecast(root.Position + Vector3.yAxis, 0.4, way * 11 + Vector3.yAxis:Cross(way) * aside, params)
			distance = hit and math.min(distance, hit.Distance) or distance
		end
		if distance > far + 0.5 then
			best, far = way, distance
		end
	end
	root.CFrame = CFrame.lookAlong(root.Position, best)
	character:SetAttribute("Pitch", 0) -- look straight ahead, for everybody
	character:SetAttribute("Yaw", 0)
	ReplicatedStorage.Remotes.Stance:FireServer(0, 0, false, 0)
	local lamp = UIKit.make("Attachment", { Name = "FacingLamp" }, root) -- enough to see yourself by at night
	UIKit.make("PointLight", { Range = 9, Brightness = 0.2, Color = Color3.fromRGB(255, 232, 208), Shadows = false }, lamp)
	humanoid.AutoRotate = false -- or a gun you just put away keeps turning you around
	view = { frame = frame, humanoid = humanoid, near = near, done = done, lamp = lamp, from = root.Position, facing = best, turn = 0, goal = 0, zoom = near() and 0 or 1 }
	workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
end

RunService:BindToRenderStep("Facing", Enum.RenderPriority.Camera.Value + 2, function(dt)
	if not view then
		return
	end
	local character, root = parts()
	if not character or not view.frame.Visible or not Facing.can() or (root.Position - view.from).Magnitude > 2 then
		Facing.stop()
		return
	end
	local camera = workspace.CurrentCamera
	local head = character:FindFirstChild("Head")
	for _, thing in character:GetDescendants() do -- first person hides you, and new clothes show up hidden
		if (thing:IsA("BasePart") or thing:IsA("Decal")) and thing.LocalTransparencyModifier > 0 then
			thing.LocalTransparencyModifier = 0
		end
	end
	if root.CFrame.LookVector:Dot(view.facing) < 0.995 then
		root.CFrame = CFrame.lookAlong(root.Position, view.facing)
	end
	view.turn += (view.goal - view.turn) * (1 - math.exp(-8 * dt))
	view.zoom += ((view.near() and 0 or 1) - view.zoom) * (1 - math.exp(-7 * dt))
	local middle = (head and head.Position or root.Position + Vector3.yAxis * 2) + Vector3.yAxis * (0.05 - view.zoom * 2.1)
	local out = CFrame.Angles(0, view.turn, 0) * view.facing
	local away = 4.6 + view.zoom * 6
	params.FilterDescendantsInstances = { character }
	local hit = workspace:Spherecast(middle, 0.3, out * away, params)
	away = hit and math.max(hit.Distance - 0.1, 2.2) or away
	-- less room means a wider lens, so the whole of you still fits
	local wide = math.clamp(math.deg(2 * math.atan((4.6 + view.zoom * 6) / away * math.tan(math.rad(21)))), 42, 78)
	camera.FieldOfView = wide
	local size = camera.ViewportSize
	local covered = math.clamp(view.frame.AbsoluteSize.X / math.max(size.X, 1), 0, 0.6)
	local across = 2 * away * math.tan(math.rad(wide / 2)) * size.X / math.max(size.Y, 1)
	local eye = CFrame.lookAt(middle + out * away + Vector3.yAxis * (0.1 + view.zoom * 0.5), middle) * CFrame.new(across * covered / 2, 0, 0)
	local path = eye.Position - middle
	local post = workspace:Spherecast(middle, 0.3, path, params)
	if post then
		eye = eye.Rotation + middle + path.Unit * math.max(post.Distance - 0.1, 1.6)
	end
	view.cf = view.cf and view.cf:Lerp(eye, 1 - math.exp(-9 * dt)) or eye
	camera.CFrame = view.cf
	view.lamp.Position = root.CFrame:PointToObjectSpace(middle + out * 3 + Vector3.yAxis * 1.4)
end)
player.CharacterRemoving:Connect(Facing.stop)

return Facing
