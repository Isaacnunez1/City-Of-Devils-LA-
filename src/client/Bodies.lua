--[[
	Bodies: how people carry themselves. Two hands on the gun, pointed where
	they're really looking; low when they aren't aiming; and everybody leans
	into a run and banks through a turn. Also draws other people's gunshots.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GunFx = require(script.Parent.GunFx)

local models = ReplicatedStorage:WaitForChild("GunModels")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local CF, ANG, rad, clamp = CFrame.new, CFrame.Angles, math.rad, math.clamp

local FAR = 160 -- don't bother past this

local people = {} -- [character] = what we know about them

local function ease(now, goal, rate, dt)
	return now + (goal - now) * (1 - math.exp(-rate * dt))
end

local function target(root, name)
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.Parent = root
	return attachment
end

local function reach(humanoid, kind, root, hand, effector, goal, pole, priority)
	local ik = Instance.new("IKControl")
	ik.Type = kind
	ik.ChainRoot, ik.EndEffector = root, effector or hand
	ik.Target, ik.Pole = goal, pole
	ik.SmoothTime = 0
	ik.Weight = 0
	ik.Priority = priority
	ik.Parent = humanoid
	return ik
end

local function rig(person)
	local character, root, humanoid = person.character, person.root, person.humanoid
	local rightHand, leftHand = character:FindFirstChild("RightHand"), character:FindFirstChild("LeftHand")
	local rightArm, leftArm = character:FindFirstChild("RightUpperArm"), character:FindFirstChild("LeftUpperArm")
	local grip = rightHand and rightHand:FindFirstChild("RightGripAttachment")
	if not (grip and leftHand and rightArm and leftArm) then
		return false
	end
	person.rightGoal, person.leftGoal = target(root, "GunRight"), target(root, "GunLeft")
	local rightPole, leftPole = target(root, "GunRightElbow"), target(root, "GunLeftElbow")
	rightPole.Position, leftPole.Position = Vector3.new(2, -3, 0.6), Vector3.new(-2, -3, 0.6)
	person.right = reach(humanoid, Enum.IKControlType.Transform, rightArm, rightHand, grip, person.rightGoal, rightPole, 2)
	person.left = reach(humanoid, Enum.IKControlType.Position, leftArm, leftHand, leftHand:FindFirstChild("LeftWristRigAttachment"), person.leftGoal, leftPole, 1)
	return true
end

-- Roblox hands can't close. While the gun is out, swap them for hands that really hold it.
local GRIPS = { "RightGrip", "LeftSupport", "RightGripSleeve", "LeftSupportSleeve" }
local TOOL_SCALE = 0.55 -- same as the gun in their hand (see Inventory)
local function grips(person, tool)
	local handle = tool:FindFirstChild("Handle")
	if not handle then
		return
	end
	person.grips = { tool = tool }
	local sleeve = person.character:GetAttribute("Sleeve")
	for _, name in GRIPS do
		local cloth = name:find("Sleeve") ~= nil
		if cloth and not sleeve then
			continue
		end
		local part = models[name]:Clone()
		local offset = part:GetAttribute("Offset") - models.Frame:GetAttribute("Offset")
		part.Size *= TOOL_SCALE
		part.Color = cloth and sleeve or person.character.RightHand.Color
		part.Anchored, part.Massless = false, true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CFrame = handle.CFrame * CF(offset * TOOL_SCALE)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = handle, part
		weld.Parent = part
		part.Parent = person.character
		person.grips[name] = part
	end
end

local function letGo(person)
	for name, part in person.grips do
		if name ~= "tool" then
			part:Destroy()
		end
	end
	person.grips = nil
	for _, name in { "RightHand", "LeftHand" } do
		local hand = person.character:FindFirstChild(name)
		if hand then
			hand.LocalTransparencyModifier = 0
		end
	end
end

local function add(character)
	if people[character] then
		return
	end
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local hips = character:WaitForChild("LowerTorso", 10)
	if not (humanoid and root and hips and character.Parent) then
		return
	end
	local person = { character = character, humanoid = humanoid, root = root, hold = 0, raise = 0, lean = 0, bank = 0, look = root.CFrame.LookVector, speed = 0 }
	for _, child in hips:GetChildren() do
		if (child:IsA("AnimationConstraint") or child:IsA("Motor6D")) and child.Name == "Root" then
			person.waist = child
		end
	end
	people[character] = person
	character.AncestryChanged:Connect(function()
		if not character:IsDescendantOf(workspace) then
			people[character] = nil
		end
	end)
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
for _, npc in CollectionService:GetTagged("Person") do -- people who aren't players
	task.spawn(add, npc)
end
CollectionService:GetInstanceAddedSignal("Person"):Connect(add)

RunService.PreSimulation:Connect(function(dt)
	local eye = workspace.CurrentCamera.CFrame.Position
	for character, person in people do
		local root, humanoid = person.root, person.humanoid
		if root.Parent and humanoid.Health > 0 and (root.Position - eye).Magnitude < FAR then
			local tool = character:FindFirstChildOfClass("Tool")
			local armed = tool ~= nil and tool:GetAttribute("IsGun") == true
			if armed and not person.right then
				armed = rig(person)
			end

			-- leaning into it
			local velocity = root.AssemblyLinearVelocity
			local flat = Vector3.new(velocity.X, 0, velocity.Z)
			local speed = flat.Magnitude
			local look = root.CFrame.LookVector
			local turning = clamp(person.look:Cross(look).Y / math.max(dt, 1 / 240), -6, 6)
			local gaining = clamp((speed - person.speed) / math.max(dt, 1 / 240), -40, 40)
			person.look, person.speed = look, ease(person.speed, speed, 12, dt)
			local ahead = clamp(flat:Dot(look) / 20, -1, 1)
			person.lean = ease(person.lean, rad(ahead * 7 + gaining * 0.12), 8, dt)
			person.bank = ease(person.bank, rad(turning * 2.2) * clamp(speed / 12, 0, 1), 7, dt)
			if person.waist then
				local peek = character:GetAttribute("Lean") or 0
				person.waist.Transform *= ANG(-person.lean, 0, person.bank - rad(peek * 12))
			end

			if person.grips and (not armed or person.grips.tool ~= tool) then
				letGo(person)
			end
			if armed and person.right and not person.grips then
				grips(person, tool)
			end
			if person.grips then
				local mine = character == Players.LocalPlayer.Character -- you see your own hands in first person
				local busy = character:GetAttribute("Reloading") == true
				character.RightHand.LocalTransparencyModifier = 1
				character.LeftHand.LocalTransparencyModifier = busy and not mine and 0 or 1
				for name, part in person.grips do
					if name ~= "tool" then
						part.LocalTransparencyModifier = (mine or busy and name:find("Left")) and 1 or 0
					end
				end
			end

			if person.right then
				person.hold = ease(person.hold, armed and 1 or 0, 12, dt)
				local aiming = character:GetAttribute("Aiming") == true
				local reloading = character:GetAttribute("Reloading") == true
				person.raise = ease(person.raise, aiming and 1 or person.shotAt and os.clock() - person.shotAt < 1.2 and 0.9 or 0, 10, dt)
				person.kick = ease(person.kick or 0, 0, 14, dt)
				person.pitch = ease(person.pitch or 0, character:GetAttribute("Pitch") or 0, 14, dt)
				person.right.Weight, person.left.Weight = person.hold, person.hold
				local up = CF(0.12, 1.28, 0) * ANG(person.pitch, 0, 0) * CF(0, -0.02, -1.6 + person.kick * 0.2) * ANG(person.kick * 0.25, 0, 0)
				local low = CF(0.08, -0.42, -1.38) * ANG(rad(-52) + person.pitch * 0.3, rad(6), 0)
				local gunCF = low:Lerp(up, person.raise)
				if reloading then
					gunCF = CF(0.3, 0.75, -1.2) * ANG(rad(15), rad(25), rad(-15))
				end
				person.rightGoal.CFrame = gunCF
				local busy = reloading and (math.sin(os.clock() * 7) * 0.5 + 0.5) or 0
				person.leftGoal.CFrame = gunCF * CF(0, 0.18, 0.03) * CF(-0.3, -0.42 - busy * 0.7, 0.5 + busy * 0.2)
			end
		end
	end
end)

-- Somebody else fired.
remotes:WaitForChild("ShotFx").OnClientEvent:Connect(function(character, position, normal, part, flesh)
	local tool = character and character:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	if handle then
		local person = people[character]
		if person then
			person.shotAt, person.kick = os.clock(), 1
		end
		local slide = tool:FindFirstChild("Slide")
		local muzzle = (slide or handle).CFrame * CF(0, 0, -0.32)
		GunFx.muzzle(muzzle, 0.8)
		GunFx.shotSound(handle)
		GunFx.casing(handle.CFrame * CF(0.1, 0.2, 0), handle.CFrame.RightVector * 7 + Vector3.new(0, 6, 0), 0.6)
	end
	GunFx.impact(position, normal, part, flesh)
end)

return {}
