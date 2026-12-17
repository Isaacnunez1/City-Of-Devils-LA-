--[[
	Steps: footsteps that sound like what you're walking on, for everybody near
	you. Light when you crouch, hard when you run, and your clothes and whatever
	you're carrying move too.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Audio = require(script.Parent.Audio)

local RANGE = 48 -- past this you wouldn't hear it anyway

-- What each ground adds on top of the thud: { sound, loudness }
local GROUND = {
	Grass = { "StepGrass", 0.9 }, LeafyGrass = { "StepGrass", 1 }, Ground = { "StepGrit", 0.8 }, Mud = { "StepWet", 0.7 }, Sand = { "StepGrit", 0.6 },
	Wood = { "StepWood", 1 }, WoodPlanks = { "StepWood", 1 }, Metal = { "StepMetal", 1 }, DiamondPlate = { "StepMetal", 1 }, CorrodedMetal = { "StepMetal", 1 },
	Asphalt = { "StepGrit", 1 }, Concrete = { "StepGrit", 0.8 }, Pavement = { "StepGrit", 0.8 }, Brick = { "StepGrit", 0.8 }, Pebble = { "StepGrit", 1.3 },
	Fabric = { "Cloth", 0.2 }, Carpet = { "Cloth", 0.2 },
}

local walkers = {} -- [character] = { root, humanoid, gone, foot, air }

local function add(character)
	local root, humanoid = character:WaitForChild("HumanoidRootPart", 10), character:WaitForChild("Humanoid", 10)
	if not (root and humanoid) then
		return
	end
	walkers[character] = { root = root, humanoid = humanoid, gone = 0, air = 0 }
	local function hush(sound) -- the stock plastic footsteps
		if sound.Name == "Running" and (sound:IsA("Sound") or sound:IsA("AudioPlayer")) then
			sound.Volume = 0
		end
	end
	for _, child in root:GetDescendants() do
		hush(child)
	end
	root.DescendantAdded:Connect(hush)
end

local function watch(player)
	player.CharacterAdded:Connect(add)
	if player.Character then
		task.spawn(add, player.Character)
	end
end
for _, player in Players:GetPlayers() do
	watch(player)
end
Players.PlayerAdded:Connect(watch)
for _, npc in CollectionService:GetTagged("Person") do
	task.spawn(add, npc)
end
CollectionService:GetInstanceAddedSignal("Person"):Connect(add)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function step(character, walker, speed, hard)
	params.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(walker.root.Position, Vector3.yAxis * -6, params)
	if not hit then
		return
	end
	local mine = character == Players.LocalPlayer.Character
	local loud = math.clamp(speed / 20, 0.22, 1) * (character:GetAttribute("Crouching") and 0.35 or 1) * (mine and 0.7 or 1) * (hard or 1)
	Audio.play("StepThud", hit.Position, { Vol = loud })
	local extra = hit.Instance:GetAttribute("Wet") and { "StepWet", 0.9 } or GROUND[hit.Material.Name]
	if extra then
		Audio.play(extra[1], hit.Position, { Vol = loud * extra[2] })
	end
	walker.foot = not walker.foot
	if speed > 13 and walker.foot then
		Audio.play("Cloth", walker.root, { Vol = 0.35 * loud })
		local tool = character:FindFirstChildOfClass("Tool")
		if tool and tool:GetAttribute("IsGun") then
			Audio.play("Gear", walker.root, { Vol = 0.5 * loud })
		end
	end
end

RunService.Heartbeat:Connect(function(dt)
	local ear = workspace.CurrentCamera.CFrame.Position
	for character, walker in walkers do
		if not character.Parent then
			walkers[character] = nil
			continue
		end
		if (walker.root.Position - ear).Magnitude > RANGE or walker.humanoid.Health <= 0 then
			continue
		end
		local velocity = walker.root.AssemblyLinearVelocity
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		if math.abs(velocity.Y) > 9 then
			walker.air = math.max(walker.air, -velocity.Y)
			continue
		elseif walker.air > 12 then
			Audio.play("Land", walker.root, { Vol = math.clamp(walker.air / 50, 0.2, 1) })
			step(character, walker, 14, 1.2)
			walker.gone = 0
		end
		walker.air = 0
		if speed > 1.5 then
			walker.gone += speed * dt
			if walker.gone > 2.9 + speed * 0.17 then -- longer strides when you run
				walker.gone = 0
				step(character, walker, speed)
			end
		else
			walker.gone = 2
		end
	end
end)

return {}
