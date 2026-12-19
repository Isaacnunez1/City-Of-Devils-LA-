--[[
	Climb: jump at something low enough (a wall, a car, a dumpster) and you go over
	it or up on it with your hands. Where you end up is worked out before you leave
	the ground, so you never get stuck halfway.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Audio = require(script.Parent.Audio)

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Climb")

local Climb = { busy = false, climbed = 0 } -- climbed goes up by one each time, so Movement can charge you breath
local UP = Vector3.yAxis

local function params(character)
	local p = RaycastParams.new()
	p.FilterDescendantsInstances = { character }
	p.RespectCanCollide = true
	p.CollisionGroup = character.HumanoidRootPart.CollisionGroup
	return p
end

-- Returns the way over: start, the top, and the end. nil if there isn't one.
local function plan(character, root, humanoid)
	local p = params(character)
	local tall = humanoid.HipHeight + root.Size.Y / 2
	local feet = root.Position - UP * tall
	local way = humanoid.MoveDirection.Magnitude > 0.2 and humanoid.MoveDirection.Unit or root.CFrame.LookVector * Vector3.new(1, 0, 1)
	way = way.Unit
	local reach = 2.4 + root.AssemblyLinearVelocity.Magnitude * 0.08
	local wall
	for _, height in { 1.2, 2.4 } do
		wall = wall or workspace:Raycast(feet + UP * height, way * reach, p)
	end
	if not wall or wall.Normal:Dot(-way) < 0.45 then
		return nil
	end
	if wall.Instance == workspace.Terrain and wall.Normal.Y > 0.3 then
		return nil -- a hillside, not a ledge
	end
	local model = wall.Instance:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		return nil -- people aren't furniture
	end
	local edge = Vector3.new(wall.Position.X, feet.Y, wall.Position.Z)
	local top = workspace:Raycast(edge + way * 0.35 + UP * (Config.ClimbHeight + 1), UP * -(Config.ClimbHeight + 1), p)
	local height = top and top.Position.Y - feet.Y
	if not height or height < 1.3 or height > Config.ClimbHeight then
		return nil
	end
	if top.Instance == workspace.Terrain and top.Normal.Y < 0.75 then
		return nil -- nothing up there to stand on
	end
	-- room to go through, above it
	local over = Vector3.new(root.Position.X, feet.Y + height + 1.6, root.Position.Z)
	if workspace:Raycast(root.Position, UP * (over.Y - root.Position.Y + 1.2), p) or workspace:Spherecast(over, 0.7, way * ((edge - feet).Magnitude + 2.2), p) then
		return nil
	end
	local beyond = edge + way * 2
	local floor = workspace:Raycast(beyond + UP * (height + 1), UP * -(height + 12), p)
	if not floor then
		return nil
	end
	local crest = edge + way * 0.3 + UP * (height + 1.75)
	local finish = Vector3.new(beyond.X, math.max(floor.Position.Y, feet.Y) + tall + 0.15, beyond.Z)
	return root.Position, crest, finish, way, height, wall
end

local function go()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if Climb.busy or not root or not humanoid or humanoid.Health <= 0 or humanoid.Sit or root.Anchored or humanoid.FloorMaterial == Enum.Material.Air
		or character:GetAttribute("Winded") then
		return false
	end
	local from, crest, finish, way, height, wall = plan(character, root, humanoid)
	if not from then
		return false
	end
	Climb.busy = true
	Climb.climbed += 1
	character:SetAttribute("Climbing", true)
	remote:FireServer()
	Audio.play("Cloth", root)
	Audio.play("StepThud", wall.Position, { Vol = 0.8 })
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	local facing = CFrame.lookAt(Vector3.zero, way).Rotation
	local seconds = 0.34 + height * 0.085
	local t = 0
	while t < 1 and root.Parent and humanoid.Health > 0 do
		local dt = RunService.PreSimulation:Wait()
		t = math.min(t + dt / seconds, 1)
		-- up with the hands, then the weight goes over
		local spot
		if t < 0.55 then
			local s = t / 0.55
			local rise = 1 - (1 - s) ^ 2
			spot = Vector3.new(from.X, 0, from.Z):Lerp(Vector3.new(crest.X, 0, crest.Z), s ^ 1.8) + UP * (from.Y + (crest.Y - from.Y) * rise)
		else
			local s = (t - 0.55) / 0.45
			spot = Vector3.new(crest.X, 0, crest.Z):Lerp(Vector3.new(finish.X, 0, finish.Z), s) + UP * (crest.Y + (math.max(finish.Y, crest.Y - 1.2) - crest.Y) * s ^ 2)
		end
		local away = (spot - root.Position) / math.max(dt, 1 / 240)
		root.AssemblyLinearVelocity = away.Magnitude > 42 and away.Unit * 42 or away
		root.AssemblyAngularVelocity = Vector3.zero
		root.CFrame = CFrame.new(root.Position) * root.CFrame.Rotation:Lerp(facing, math.min(dt * 22, 1))
	end
	if root.Parent then
		root.AssemblyLinearVelocity = way * 8
		if humanoid.Health > 0 then
			humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
		end
		character:SetAttribute("Climbing", nil)
	end
	Climb.busy = false
	return true
end

-- Called before a jump. Returns true if you climbed instead.
local gotUp = 0
UserInputService.JumpRequest:Connect(function()
	local character = game:GetService("Players").LocalPlayer.Character
	if character and character:GetAttribute("Seated") then
		gotUp = os.clock()
	end
	if os.clock() - gotUp < 0.7 then -- getting up off a bench, not over it
		return
	end
	task.spawn(go)
end)

return Climb
