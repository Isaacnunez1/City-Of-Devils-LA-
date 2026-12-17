--[[
	Combat: guns. The player's device only says where it aimed. The server
	checks the gun is really theirs, the magazine and the fire rate, then does
	the shot itself, and tells everyone else's device to draw it (Gunfire).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)
local People = require(script.Parent.People)

local Combat = {}

local lastShot = {} -- [player] = os.clock()
local reloading = {} -- [player] = { id, done }
local tagged = {} -- [player] = os.clock() of their last fight
local lastAttacker = {} -- [victim] = { player, time }
local trail = {} -- [player] = { { time, head, chest }, ... }: where they've just been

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

-- The gun in their hand, if the server really gave them it.
local function held(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local tool = character:FindFirstChildOfClass("Tool")
	local id = tool and tool:GetAttribute("WeaponId")
	local record = id and Inventory.findWeapon(player, id)
	if not record then
		return nil
	end
	return record, tool, character
end

local function ignoring(character)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	return params
end

-- Goes through glasses, hats and tool parts: only bodies and the world stop a bullet.
local function cast(origin, direction, character)
	local params = ignoring(character)
	for _ = 1, 6 do
		local result = workspace:Raycast(origin, direction, params)
		if not result then
			return nil
		end
		local part = result.Instance
		if part:FindFirstAncestorOfClass("Accessory") and not part.Parent:FindFirstAncestorOfClass("Tool") then
			local model = part:FindFirstAncestorOfClass("Model")
			local head = model and model:FindFirstChild("Head")
			if head and (head.Position - result.Position).Magnitude < 1 then
				return result, head
			end
			params:AddToFilter(part)
		elseif part:FindFirstAncestorOfClass("Tool") or (part:IsA("BasePart") and part.Transparency >= 1 and not part.CanCollide) then
			params:AddToFilter(part)
		else
			return result, part
		end
	end
	return nil
end

-- You shot at where your screen showed them, which is a moment ago. If the bullet
-- went past, check where each person was within the last third of a second.
local function rewind(player, origin, direction, reach)
	local unit = direction.Unit
	local now = os.clock()
	local window = math.clamp(player:GetNetworkPing() * 2 + 0.12, 0.12, 0.35)
	local best, bestDistance, bestHead
	for other, spots in trail do
		if other ~= player and other.Character then
			for _, spot in spots do
				if now - spot[1] <= window then
					for i = 2, 3 do
						local along = (spot[i] - origin):Dot(unit)
						if along > 1 and along < reach and along < (bestDistance or math.huge) then
							local miss = (origin + unit * along - spot[i]).Magnitude
							if miss < (i == 2 and 0.5 or 0.75) then
								best, bestDistance, bestHead = other, along, i == 2
							end
						end
					end
				end
			end
		end
	end
	return best, bestDistance, bestHead
end

local LIMBS = { "Arm", "Hand", "Leg", "Foot" }
local function damageFor(def, part)
	if part.Name == "Head" then
		return def.HeadDamage
	end
	for _, word in LIMBS do
		if part.Name:find(word) then
			return def.LimbDamage
		end
	end
	return def.Damage
end

local function hurt(player, victim, amount)
	local humanoid = victim.Character and victim.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end
	if Protection.isProtected(victim) then
		Remotes.notify(player, victim.DisplayName .. " is a new player and is protected.")
		return false
	end
	Protection.crime(player, "shot at " .. victim.Name)
	tag(player)
	tag(victim)
	lastAttacker[victim] = { player = player, time = os.clock() }
	humanoid:TakeDamage(amount) -- does nothing during spawn force field
	return true
end

local function shoot(player, target)
	local record, _, character = held(player)
	local head = character and character:FindFirstChild("Head")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not head or not root or reloading[player] then
		return
	end
	local def = Items[record.Kind]
	local now = os.clock()
	if lastShot[player] and now - lastShot[player] < def.Cooldown * 0.8 then
		return
	end
	lastShot[player] = now
	if not Inventory.useRound(player, record.Id) then
		return
	end

	local lean = character:GetAttribute("Lean") or 0
	local origin = head.Position
	if lean ~= 0 then
		local shift = root.CFrame.RightVector * lean * 0.9
		if not workspace:Raycast(origin, shift * 1.3, ignoring(character)) then
			origin += shift
		end
	end
	local aim = target - origin
	if aim.Magnitude < 0.1 then
		return
	end
	local direction = aim.Unit * def.Range

	local result, part = cast(origin, direction, character)
	local hitPosition = result and result.Position or origin + direction
	local model = part and part:FindFirstAncestorOfClass("Model")
	local victim = model and Players:GetPlayerFromCharacter(model)
	local flesh = model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
	local amount = victim and damageFor(def, part)
	if not victim then
		local other, along, isHead = rewind(player, origin, direction, result and (result.Position - origin).Magnitude or def.Range)
		if other then
			victim, flesh = other, true
			amount = isHead and def.HeadDamage or def.Damage
			hitPosition = origin + direction.Unit * along
		end
	end

	for _, other in Players:GetPlayers() do
		if other ~= player then
			Remotes.ShotFx:FireClient(other, character, hitPosition, result and result.Normal or Vector3.yAxis, not flesh and part or nil, flesh)
		end
	end
	if victim then
		hurt(player, victim, amount)
	elseif model and flesh and People.hit(model, damageFor(def, part), player) then
		Protection.crime(player, "shot somebody")
	end
	People.danger(origin, Config.GunshotRange)
end

local function reload(player)
	local record = held(player)
	if not record or reloading[player] then
		return
	end
	local def = Items[record.Kind]
	local mag = record.Mag or def.Mag
	if mag >= def.Mag or record.Ammo <= mag then
		return
	end
	local turn = { id = record.Id }
	reloading[player] = turn
	player.Character:SetAttribute("Reloading", true)
	task.delay(def.ReloadSeconds * 0.85, function()
		if reloading[player] ~= turn then
			return
		end
		reloading[player] = nil
		if player.Character then
			player.Character:SetAttribute("Reloading", nil)
		end
		local now = held(player)
		if now and now.Id == turn.id then -- you still have it out
			Inventory.reload(player, turn.id)
		end
	end)
end

function Combat.init()
	Security.on(Remotes.Shoot, { rate = 9, burst = 12, types = { "Vector3" } }, function(player, target)
		if target.X ~= target.X or target.Y ~= target.Y or target.Z ~= target.Z then
			Security.addSuspicion(player, 4, "Broken aim position")
			return
		end
		shoot(player, target)
	end)
	Security.on(Remotes.Reload, { rate = 2, burst = 4, types = {} }, reload)

	-- pitch, lean and aiming: only how you look to other people (and which side you lean out)
	Remotes.Stance.OnServerEvent:Connect(function(player, pitch, lean, aiming)
		local character = player.Character
		if not character or type(pitch) ~= "number" or type(lean) ~= "number" or type(aiming) ~= "boolean" or pitch ~= pitch or lean ~= lean then
			return
		end
		character:SetAttribute("Pitch", math.round(math.clamp(pitch, -1.4, 1.4) * 50) / 50)
		character:SetAttribute("Lean", math.round(math.clamp(lean, -1, 1) * 10) / 10)
		character:SetAttribute("Aiming", aiming)
	end)

	task.spawn(function()
		while true do
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local head, chest = character and character:FindFirstChild("Head"), character and character:FindFirstChild("UpperTorso")
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if head and chest and humanoid and humanoid.Health > 0 then
					local spots = trail[player] or {}
					trail[player] = spots
					table.insert(spots, { now, head.Position, chest.Position })
					while #spots > 8 do
						table.remove(spots, 1)
					end
				else
					trail[player] = nil
				end
			end
			task.wait(0.05)
		end
	end)
end

function Combat.cleanup(player)
	lastShot[player] = nil
	reloading[player] = nil
	tagged[player] = nil
	lastAttacker[player] = nil
	trail[player] = nil
end

return Combat
