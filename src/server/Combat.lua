--[[
	Combat: guns. The player's device only says where it aimed. The server
	checks the gun is really theirs, the magazine and the fire rate, then does
	the shot itself, and tells everyone else's device to draw it (Gunfire).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Weapons = require(ReplicatedStorage.Shared.Weapons)
local Ballistics = require(ReplicatedStorage.Shared.Ballistics)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)
local People = require(script.Parent.People)

local Combat = {}

local nextShot = {} -- [player] = when the gun can fire again
local heat = {} -- [player] = { shots still settling, when }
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

Combat.tag = tag -- leaving soon after this = dying

local bulletHooks = {}
function Combat.onBullet(fn) -- fn(player, part, position, damage) for every bullet that hits a thing
	table.insert(bulletHooks, fn)
end

Combat.onStun = function() end -- (player, who, seconds): who is a player or a model (Server.Police)

local fireHooks = {}
function Combat.onFire(fn) -- fn(player) for every trigger pull
	table.insert(fireHooks, fn)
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
	if not humanoid or humanoid.Health <= 0 or player:GetAttribute("Stunned") or player:GetAttribute("Cuffed") or player:GetAttribute("InCar") then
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
local function damageFor(def, part, distance)
	if part.Name == "Head" then
		return Ballistics.damage(def, "Head", distance)
	end
	for _, word in LIMBS do
		if part.Name:find(word) then
			return Ballistics.damage(def, "Limb", distance)
		end
	end
	return Ballistics.damage(def, "Body", distance)
end

local function hurt(player, victim, amount, what, kind)
	local humanoid = victim.Character and victim.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end
	if Protection.isProtected(victim) then
		Remotes.notify(player, victim.DisplayName .. " is a new player and is protected.")
		return false
	end
	if not Protection.lawful(player, victim) then
		Protection.crime(player, (what or "shot at ") .. victim.Name, kind or victim:GetAttribute("OnDuty") and "Cop" or "Shooting")
	end
	tag(player)
	tag(victim)
	lastAttacker[victim] = { player = player, time = os.clock() }
	humanoid:TakeDamage(amount) -- does nothing during spawn force field
	return true
end

Combat.hurt = hurt -- what = "ran over ", kind = a name from Shared.Law

local function stopReload(player)
	reloading[player] = nil
	if player.Character then
		player.Character:SetAttribute("Reloading", nil)
	end
end

-- How steady they really are, from what the server can see.
local function spreadOf(player, character, root, look, now)
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local warm = heat[player] or { 0, now }
	local left = math.max(warm[1] - (now - warm[2]) * look.Handling.Spread.Cool, 0)
	heat[player] = { left + 1, now }
	return Ballistics.spread(look.Handling, {
		Aim = character:GetAttribute("Aiming") and speed < Config.AimWalkSpeed + 4 and 1 or 0,
		Speed = speed,
		Air = math.abs(velocity.Y) > 8,
		Crouch = character:GetAttribute("Crouching") == true,
		Heat = left,
	})
end

local function shoot(player, target)
	local record, _, character = held(player)
	local head = character and character:FindFirstChild("Head")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not head or not root then
		return
	end
	local def, look = Items[record.Kind], Weapons[record.Kind]
	if reloading[player] then
		if reloading[player].id == record.Id and (not look.Reload.Each or (record.Mag or 0) <= 0) then
			return
		end
		stopReload(player) -- switched guns, or shooting with half the shells in
	end
	-- shots can arrive bunched up, but never faster than the gun on average
	local now = os.clock()
	local ready = nextShot[player] or 0
	if now < ready - 0.15 then
		return
	end
	nextShot[player] = math.max(ready, now - 0.15) + def.Cooldown * 0.95
	local seed = record.Ammo -- both sides know this, so both draw the same pattern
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

	local hits, hurtPlayers, hurtPeople = {}, {}, {}
	for i, pellet in Ballistics.pellets(def, spreadOf(player, character, root, look, now), seed) do
		local direction = Ballistics.turn(aim.Unit, pellet) * def.Range
		local result, part = cast(origin, direction, character)
		local position = result and result.Position or origin + direction
		local distance = (position - origin).Magnitude
		local model = part and part:FindFirstAncestorOfClass("Model")
		local victim = model and Players:GetPlayerFromCharacter(model)
		local flesh = model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
		if victim then
			hurtPlayers[victim] = (hurtPlayers[victim] or 0) + damageFor(def, part, distance)
		else
			local other, along, isHead = rewind(player, origin, direction, distance)
			if other then
				flesh, position = true, origin + direction.Unit * along
				hurtPlayers[other] = (hurtPlayers[other] or 0) + Ballistics.damage(def, isHead and "Head" or "Body", along)
			elseif flesh then
				hurtPeople[model] = (hurtPeople[model] or 0) + damageFor(def, part, distance)
			end
		end
		if part and not flesh then
			for _, fn in bulletHooks do
				task.spawn(fn, player, part, position, def.Stun and 0 or Ballistics.damage(def, "Body", distance))
			end
		end
		hits[i] = { P = position, N = result and result.Normal or Vector3.yAxis, I = not flesh and part or nil, F = flesh }
	end

	for _, other in Players:GetPlayers() do
		if other ~= player then
			Remotes.ShotFx:FireClient(other, character, record.Kind, hits)
		end
	end
	if def.Stun then
		for who in hurtPlayers do
			Combat.onStun(player, who, def.Stun)
		end
		for who in hurtPeople do
			Combat.onStun(player, who, def.Stun)
		end
		return
	end
	for victim, amount in hurtPlayers do
		hurt(player, victim, amount)
	end
	for model, amount in hurtPeople do
		if People.hit(model, amount, player) then
			Protection.crime(player, "shot somebody", People.isCop(model) and "Cop" or "Shooting")
		end
	end
	for _, fn in fireHooks do
		task.spawn(fn, player)
	end
	People.danger(origin, Config.GunshotRange)
end

-- Follows the same timing as the movement in Weapons. The Reloading attribute tells
-- everybody else's device which part of it you're in.
local function reload(player)
	local record = held(player)
	if not record or reloading[player] then
		return
	end
	local def, steps = Items[record.Kind], Weapons[record.Kind].Reload
	if (record.Mag or def.Mag) >= def.Mag or record.Ammo <= (record.Mag or def.Mag) then
		return
	end
	local turn, id = { id = record.Id }, record.Id
	reloading[player] = turn
	local function still() -- and you still have it out
		local now = reloading[player] == turn and held(player)
		return now and now.Id == id
	end
	local function show(step)
		player.Character:SetAttribute("Reloading", step)
	end
	task.spawn(function()
		if steps.Each then
			show("Start")
			task.wait(steps.Start.Seconds)
			local n = 0
			while still() and record.Mag < def.Mag and record.Ammo > record.Mag do
				n += 1
				show("Each" .. n)
				task.wait(steps.Each.LoadAt)
				if not still() then
					break
				end
				Inventory.reload(player, id, 1)
				task.wait(steps.Each.Seconds - steps.Each.LoadAt)
			end
			if still() then
				show("Finish")
				task.wait(steps.Finish.Seconds * 0.7)
			end
		else
			show("Only")
			task.wait(steps.LoadAt)
			if still() then
				Inventory.reload(player, id)
				task.wait((steps.Seconds - steps.LoadAt) * 0.7)
			end
		end
		if reloading[player] == turn then
			stopReload(player)
		end
	end)
end

function Combat.init()
	Security.on(Remotes.Shoot, { rate = 14, burst = 20, types = { "Vector3" } }, function(player, target)
		if target.X ~= target.X or target.Y ~= target.Y or target.Z ~= target.Z then
			Security.addSuspicion(player, 4, "Broken aim position")
			return
		end
		shoot(player, target)
	end)
	Security.on(Remotes.Reload, { rate = 2, burst = 4, types = {} }, reload)
	Security.on(Remotes.Crouch, { rate = 5, burst = 8, types = { "boolean" } }, function(player, down)
		if player.Character then
			player.Character:SetAttribute("Crouching", down or nil)
		end
	end)

	Security.on(Remotes.Climb, { rate = 2, burst = 4, types = {} }, function(player) -- only for show: other people see your hands go up
		local character = player.Character
		if character then
			character:SetAttribute("Climbing", true)
			task.delay(0.65, character.SetAttribute, character, "Climbing", nil)
		end
	end)

	-- pitch, lean and aiming: only how you look to other people (and which side you lean out)
	Remotes.Stance.OnServerEvent:Connect(function(player, pitch, lean, aiming, yaw)
		local character = player.Character
		if not character or type(pitch) ~= "number" or type(lean) ~= "number" or type(aiming) ~= "boolean" or pitch ~= pitch or lean ~= lean then
			return
		end
		character:SetAttribute("Pitch", math.round(math.clamp(pitch, -1.4, 1.4) * 50) / 50)
		character:SetAttribute("Lean", math.round(math.clamp(lean, -1, 1) * 10) / 10)
		character:SetAttribute("Aiming", aiming)
		yaw = type(yaw) == "number" and yaw == yaw and math.clamp(yaw, -3.2, 3.2) or 0
		character:SetAttribute("Yaw", math.round(yaw * 20) / 20)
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
	nextShot[player] = nil
	heat[player] = nil
	reloading[player] = nil
	tagged[player] = nil
	lastAttacker[player] = nil
	trail[player] = nil
end

return Combat
