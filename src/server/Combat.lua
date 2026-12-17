--[[
	Combat: guns. The player's device only says where it aimed. The server
	checks the gun is really theirs, the ammo, the fire rate, then does the
	shot itself.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)

local Combat = {}

local lastShot = {} -- [player] = os.clock()
local tagged = {} -- [player] = os.clock() of their last fight
local lastAttacker = {} -- [victim] = { player, time }

local function tag(player)
	tagged[player] = os.clock()
	player:SetAttribute("InCombat", true)
	task.delay(Config.CombatTagSeconds + 0.1, function()
		if tagged[player] and os.clock() - tagged[player] >= Config.CombatTagSeconds then
			if player.Parent then
				player:SetAttribute("InCombat", false)
			end
		end
	end)
end

function Combat.inCombat(player)
	return tagged[player] ~= nil and os.clock() - tagged[player] < Config.CombatTagSeconds
end

function Combat.lastAttacker(victim)
	local entry = lastAttacker[victim]
	if entry and os.clock() - entry.time < Config.CombatTagSeconds and entry.player.Parent then
		return entry.player
	end
	return nil
end

-- The shot itself: a flash and a crack you can hear a few blocks away.
local function gunshot(handle)
	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 190, 110)
	flash.Brightness, flash.Range = 5, 14
	flash.Parent = handle
	Debris:AddItem(flash, 0.05)

	local sound = Instance.new("AudioPlayer")
	sound.Asset = "rbxassetid://92011177452282"
	sound.PlaybackSpeed = 0.95 + math.random() * 0.1
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [40] = 0.7, [150] = 0.25, [450] = 0 })
	emitter.Parent = sound
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = sound, emitter
	wire.Parent = sound
	-- an emitter plays from the part it's in
	emitter.Parent = handle
	sound.Parent = handle
	sound:Play()
	Debris:AddItem(sound, 4)
	Debris:AddItem(emitter, 4)
end

local function drawTracer(from, to)
	local distance = (to - from).Magnitude
	if distance < 0.1 then
		return
	end
	local tracer = Instance.new("Part")
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CanTouch = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = Color3.fromRGB(255, 200, 80)
	tracer.Size = Vector3.new(0.04, 0.04, distance)
	tracer.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2)
	tracer.Parent = workspace
	Debris:AddItem(tracer, 0.06)
end

local function shoot(player, target)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not head or not humanoid or humanoid.Health <= 0 then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	local id = tool and tool:GetAttribute("WeaponId")
	local record = id and Inventory.findWeapon(player, id)
	if not record then
		return -- a gun the server never gave them
	end
	local def = Items[record.Kind]

	local now = os.clock()
	if lastShot[player] and now - lastShot[player] < def.Cooldown then
		return
	end
	lastShot[player] = now

	if record.Ammo <= 0 then
		Remotes.notify(player, "Empty.")
		return
	end
	Inventory.setAmmo(player, id, record.Ammo - 1)

	local origin = head.Position
	local aim = target - origin
	if aim.Magnitude < 0.1 then
		return
	end
	local direction = aim.Unit * def.Range

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = workspace:Raycast(origin, direction, params)
	local hitPosition = result and result.Position or (origin + direction)
	local handle = tool:FindFirstChild("Handle")
	gunshot(handle or head)
	drawTracer(handle and handle.Position or origin, hitPosition)

	if not result then
		return
	end
	local model = result.Instance:FindFirstAncestorOfClass("Model")
	local victimHumanoid = model and model:FindFirstChildOfClass("Humanoid")
	local victim = model and Players:GetPlayerFromCharacter(model)
	-- Only players take damage for now, so nobody can kill the dealer.
	if not victim or not victimHumanoid or victimHumanoid.Health <= 0 then
		return
	end
	if Protection.isProtected(victim) then
		Remotes.notify(player, victim.DisplayName .. " is a new player and is protected.")
		return
	end
	Protection.crime(player, "shot at " .. victim.Name)
	tag(player)
	tag(victim)
	lastAttacker[victim] = { player = player, time = os.clock() }
	victimHumanoid:TakeDamage(def.Damage) -- does nothing during spawn force field
end

function Combat.init()
	Security.on(Remotes.Shoot, { rate = 4, burst = 6, types = { "Vector3" } }, function(player, target)
		if target.X ~= target.X or target.Y ~= target.Y or target.Z ~= target.Z then
			Security.addSuspicion(player, 4, "Broken aim position")
			return
		end
		shoot(player, target)
	end)
end

function Combat.cleanup(player)
	lastShot[player] = nil
	tagged[player] = nil
	lastAttacker[player] = nil
end

return Combat
