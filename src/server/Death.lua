--[[
	Death: spawning, dying and looting bodies.

	  * You respawn at a random spot in the city after a few seconds.
	  * When you die you lose EVERYTHING you carry (cash and weapons). It stays
	    on your body for 2 minutes. Anyone can hold E on the body to search it
	    and take items one by one, or "Take all" (up to their carry limit).
	  * Leaving the game in the middle of a fight counts as dying: your body
	    stays behind with everything you carried.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)
local Combat = require(script.Parent.Combat)
local Moderation = require(script.Parent.Moderation)
local Looks = require(script.Parent.Looks)

local Death = {}

local finishers = {} -- [player] = { character, die }: Death.finish
local living = {} -- [player] = { position, look, description }: kept because a leaving player's character is already gone
local bodies = {} -- [bodyId] = { ownerId, ownerName, model, part, cash, weapons, viewers }

local bodiesFolder = Instance.new("Folder")
bodiesFolder.Name = "Bodies"
bodiesFolder.Parent = workspace

-- Spawning ------------------------------------------------------------------
local function randomSpawn()
	local folder = workspace:FindFirstChild("SpawnPoints")
	if not folder then
		return nil
	end
	local points = {}
	for _, part in folder:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(points, part)
		end
	end
	if #points == 0 then
		return nil
	end
	return points[math.random(1, #points)]
end

Death.ILLEGAL = {} -- Server.Badge fills these two in
Death.seized = function() end -- (cop, guns, goods)
Death.pockets = function() end -- (looter, id, what) somebody who's still standing (Server.Holdup)
Death.first = function() end -- (player) -> CFrame: where somebody brand new starts (Server.Primer)
Death.held = function() end -- (player) -> CFrame: Server.Jail says where they have to be

function Death.spawn(player)
	if not player.Parent then
		return
	end
	local ok, err = pcall(function()
		Looks.spawn(player)
	end)
	if not ok then
		warn("Could not spawn " .. player.Name .. ": " .. tostring(err))
	end
end

-- Bodies ----------------------------------------------------------------------
local function contents(body)
	local weapons = {}
	for _, record in body.weapons do
		local def = Items[record.Kind]
		table.insert(weapons, { Id = record.Id, Kind = record.Kind, Name = def and def.Name or record.Kind, Ammo = record.Ammo })
	end
	local goods = {}
	for _, entry in body.goods do
		table.insert(goods, { Id = Goods.key(entry), Kind = entry.K, Name = Goods.name(entry), Count = entry.N })
	end
	return { Owner = body.ownerName, Cash = body.cash, Weapons = weapons, Goods = goods, Seconds = math.max(0, math.floor(body.expires - os.clock())) }
end

local function sendToViewers(id)
	local body = bodies[id]
	if not body then
		return
	end
	local data = contents(body)
	for viewer in body.viewers do
		if viewer.Parent then
			Remotes.LootOpen:FireClient(viewer, id, data)
		else
			body.viewers[viewer] = nil
		end
	end
end

local function removeBody(id)
	local body = bodies[id]
	if not body then
		return
	end
	bodies[id] = nil
	for viewer in body.viewers do
		if viewer.Parent then
			Remotes.LootClose:FireClient(viewer, id)
		end
	end
	if body.model then
		body.model:Destroy()
	end
end

local function floorBelow(position, ignore)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local result = workspace:Raycast(position, Vector3.new(0, -50, 0), params)
	return result and result.Position.Y or (position.Y - 3)
end

-- Makes a still copy of the character lying on the ground. If the character is
-- already gone (they quit), it's rebuilt from what they were wearing.
local function makeBodyModel(player, character, lastPosition, life)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local position = root and root.Position or lastPosition or Vector3.zero
	local look = root and root.CFrame.LookVector or life and life.look or Vector3.new(0, 0, -1)
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.1 then
		flat = Vector3.new(0, 0, -1)
	end
	local ignore = { bodiesFolder }
	if character then
		table.insert(ignore, character)
	end
	local floorY = floorBelow(position, ignore)
	local ground = Vector3.new(position.X, floorY + 0.7, position.Z)

	local model
	if character then
		character.Archivable = true
		local ok, copy = pcall(function()
			return character:Clone()
		end)
		if ok and copy then
			model = copy
		end
	elseif life and life.description then
		local ok, copy = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(life.description, Enum.HumanoidRigType.R15)
		end)
		if ok and copy then
			model = copy
			Looks.paint(model, Looks.faceOf(player))
		end
	end

	if model then
		for _, item in model:GetDescendants() do
			if item:IsA("Script") or item:IsA("LocalScript") or item:IsA("ModuleScript")
				or item:IsA("Tool") or item:IsA("ForceField") or item:IsA("BillboardGui")
				or item:IsA("Sound") then
				item:Destroy()
			end
		end
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanTouch = false
			end
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		end
		model.Name = player.Name .. "_Body"
		model.Parent = bodiesFolder
		-- lie face down
		model:PivotTo(CFrame.lookAt(ground, ground + flat) * CFrame.Angles(-math.pi / 2, 0, 0))
		Looks.refit(model)
	else
		model = Instance.new("Model")
		model.Name = player.Name .. "_Body"
		local bag = Instance.new("Part")
		bag.Name = "HumanoidRootPart"
		bag.Size = Vector3.new(2, 1, 4)
		bag.Color = Color3.fromRGB(45, 45, 50)
		bag.Anchored = true
		bag.CanCollide = false
		bag.CFrame = CFrame.lookAt(ground, ground + flat)
		bag.Parent = model
		model.PrimaryPart = bag
		model.Parent = bodiesFolder
	end

	local part = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChildWhichIsA("BasePart", true)
	return model, part
end

local function lootRange(player, body)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return root ~= nil and humanoid ~= nil and humanoid.Health > 0 and body.part ~= nil
		and (root.Position - body.part.Position).Magnitude <= Config.LootRange + 4
end

local function createBody(player, character, carried, lastPosition, life)
	local model, part = makeBodyModel(player, character, lastPosition, life)
	if not part then
		model:Destroy()
		return
	end
	local id = HttpService:GenerateGUID(false)
	local body = {
		ownerId = player.UserId,
		ownerName = player.DisplayName,
		model = model,
		part = part,
		cash = carried.Cash or 0,
		dirty = carried.Dirty or 0,
		weapons = carried.Weapons or {},
		goods = carried.Goods or {},
		viewers = {},
		expires = os.clock() + Config.BodySeconds,
	}
	bodies[id] = body

	-- a duffel they had lies on the ground beside them, so anybody walking up can see it
	for _, entry in body.goods do
		local looks = entry.B and ServerStorage:FindFirstChild("CityAssets") and ServerStorage.CityAssets:FindFirstChild("Duffel")
		if looks then
			local lying = looks:Clone()
			lying.Name = "LyingDuffel"
			lying.Anchored, lying.CanCollide, lying.CanTouch, lying.CanQuery = true, false, false, false
			local side = part.CFrame.RightVector * Vector3.new(1, 0, 1)
			side = side.Magnitude > 0.1 and side.Unit or Vector3.new(1, 0, 0)
			local at = part.Position - side * 1.8
			local y = floorBelow(at + Vector3.new(0, 2, 0), { bodiesFolder, model })
			-- on its side, the strap flat on the ground
			local turn = CFrame.Angles(0, math.random() * math.pi * 2, 0) * CFrame.Angles(math.rad(80), 0, 0)
			local up = turn:VectorToObjectSpace(Vector3.yAxis)
			local half = (math.abs(up.X) * lying.Size.X + math.abs(up.Y) * lying.Size.Y + math.abs(up.Z) * lying.Size.Z) / 2
			lying.CFrame = CFrame.new(at.X, y + half - 0.1, at.Z) * turn
			lying.Parent = model
			break
		end
	end

	for _, old in model:GetDescendants() do -- nobody needs cuffing any more
		if old:IsA("ProximityPrompt") then
			old:Destroy()
		end
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Search body"
	prompt.ObjectText = player.DisplayName
	prompt.HoldDuration = Config.LootOpenSeconds
	prompt.MaxActivationDistance = Config.LootRange
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	if body.cash > 0 or #body.weapons > 0 or #body.goods > 0 then
		prompt:AddTag("FirstPrompt") -- a body next to a parked car: searching it wins E over the car's trunk and windows (Client.Prompts)
	end
	body.prompt = prompt
	prompt.Parent = part
	prompt.Triggered:Connect(function(looter)
		if not bodies[id] or not lootRange(looter, body) then
			return
		end
		if looter:GetAttribute("OnDuty") then -- cops take the evidence and leave the rest
			local guns, goods = #body.weapons, 0
			body.weapons = {}
			for _, entry in table.clone(body.goods) do
				if Death.ILLEGAL[entry.K] then
					goods += entry.N
					Goods.take(body.goods, Goods.key(entry), entry.N)
				end
			end
			Death.seized(looter, guns, goods)
			sendToViewers(id)
			return
		end
		body.viewers[looter] = true
		Remotes.LootOpen:FireClient(looter, id, contents(body))
	end)

	if player.Parent and (body.cash > 0 or #body.weapons > 0 or #body.goods > 0) then
		Remotes.Waypoint:FireClient(player, part.Position, "Your body", Config.BodySeconds, "light")
	end
	task.delay(Config.BodySeconds, removeBody, id)
end

local function take(looter, id, what)
	local body = bodies[id]
	if not body then
		Death.pockets(looter, id, what)
		return
	end
	if not lootRange(looter, body) then
		return
	end
	local isOwn = looter.UserId == body.ownerId
	local took = false
	local full = false

	local function takeCash()
		if body.cash > 0 then
			Inventory.addCash(looter, body.cash, "Looted body of " .. body.ownerName, false, not isOwn or body.dirty) -- off somebody else's body it's dirty
			body.cash = 0
			took = true
		end
	end

	local function takeWeapon(index)
		local record = body.weapons[index]
		if not record then
			return false
		end
		if Inventory.weaponCount(looter) >= Config.MaxWeapons then
			full = true
			return false
		end
		if Inventory.addWeapon(looter, record.Kind, record.Ammo, record.Id) then
			table.remove(body.weapons, index)
			took = true
			return true
		end
		return false
	end

	local heavy = false
	local function takeGoods(key)
		local entry = Goods.find(body.goods, key)
		if not entry then
			return
		end
		local kind, octane = entry.K, entry.Q
		if entry.B then -- their duffel bag: into your left hand, if it's free
			if Inventory.holdBag(looter, entry, "Took a duffel bag off " .. body.ownerName) then
				table.remove(body.goods, table.find(body.goods, entry))
				took = true
				local lying = body.model and body.model:FindFirstChild("LyingDuffel")
				if lying then
					lying:Destroy()
				end
			else
				Remotes.notify(looter, "Your left hand's full. Put your own duffel down first.")
			end
			return
		end
		local got = Inventory.addGoods(looter, kind, entry.N, octane)
		if got > 0 then
			Goods.take(body.goods, key, got)
			took = true
		end
		if Goods.find(body.goods, key) then
			heavy = true
		end
	end

	if what == "cash" then
		takeCash()
	elseif what == "all" then
		takeCash()
		while #body.weapons > 0 and takeWeapon(1) do
			-- keep taking until the body is empty or hands are full
		end
		for _, entry in table.clone(body.goods) do
			takeGoods(Goods.key(entry))
		end
	elseif Goods.find(body.goods, what) then
		takeGoods(what)
	else
		for index, record in body.weapons do
			if record.Id == what then
				takeWeapon(index)
				break
			end
		end
	end

	if full then
		Remotes.notify(looter, "You can't carry more than " .. Config.MaxWeapons .. " weapons.")
	end
	if heavy then
		Remotes.notify(looter, "You can't carry any more.")
	end
	if took and not isOwn then
		Protection.crime(looter, "looted " .. body.ownerName .. "'s body", "Looting")
	end
	if took then
		Moderation.log("Loot", looter.Name .. " looted " .. body.ownerName .. "'s body (" .. what .. ")")
	end
	if took and body.cash <= 0 and #body.weapons == 0 and #body.goods == 0 then -- nothing left: the window shuts, and it's just a body now
		for viewer in body.viewers do
			if viewer.Parent then
				Remotes.LootClose:FireClient(viewer, id)
			end
		end
		table.clear(body.viewers)
		if body.prompt then
			body.prompt:Destroy()
			body.prompt = nil
		end
		local owner = Players:GetPlayerByUserId(body.ownerId)
		if owner then
			Remotes.Waypoint:FireClient(owner, nil, "Your body")
		end
		return
	end
	sendToViewers(id)
end

-- Dying ---------------------------------------------------------------------
local deathHooks = {}
function Death.onDeath(fn)
	table.insert(deathHooks, fn)
end

local function onDied(player, character)
	living[player] = nil
	local root = character:FindFirstChild("HumanoidRootPart")
	local lastPosition = root and root.Position
	local carried = Inventory.clearCarried(player, "Died")
	local killer = Combat.lastAttacker(player)
	for _, fn in deathHooks do
		task.spawn(fn, player, lastPosition, killer)
	end
	Moderation.log("Death", killer and (killer.Name .. " killed " .. player.Name) or (player.Name .. " died"))
	if carried.Cash > 0 or #carried.Weapons > 0 or #carried.Goods > 0 then
		Remotes.notify(player, "Everything you had is still on your body.")
	end

	task.delay(1, function()
		createBody(player, character.Parent and character or nil, carried, lastPosition)
		if character.Parent then
			-- hide the original so only the body copy is left
			for _, part in character:GetDescendants() do
				if part:IsA("BasePart") or part:IsA("Decal") then
					part.Transparency = 1
				end
			end
		end
	end)
	task.delay(Config.RespawnSeconds, function()
		if player.Parent and player.Character == character then
			Death.spawn(player)
		end
	end)
end

local function onCharacterAdded(player, character)
	local humanoid = character:WaitForChild("Humanoid")
	humanoid.BreakJointsOnDeath = false
	humanoid.WalkSpeed = Config.WalkSpeed
	player:SetAttribute("CarryingBox", false)
	local held = Death.held(player) -- in jail, you wake up in jail
	if not held then
		player:SetAttribute("Inside", nil)
	end

	local point = randomSpawn()
	local root = character:WaitForChild("HumanoidRootPart", 5)
	if point and root then
		Security.allowTeleport(player, 2)
		task.defer(function()
			if character.Parent then
				local at = held or Death.first(player) or point.CFrame + Vector3.new(0, 4, 0)
				character:PivotTo(at)
				character:SetAttribute("FaceTo", at.LookVector) -- their camera looks where they do (Client.View)
			end
		end)
	end

	humanoid.NameDisplayDistance = 22 -- you only know who someone is up close
	humanoid.HealthDisplayDistance = 0

	local field = Instance.new("ForceField")
	field.Visible = false
	field.Parent = character
	task.delay(Config.RespawnProtectSeconds, function()
		if field.Parent then
			field:Destroy()
		end
	end)

	local backpack = player:WaitForChild("Backpack", 5)
	if backpack then
		Inventory.syncTools(player)
	end
	Inventory.showCrate(player)
	Inventory.showBag(player)
	Protection.apply(player)

	local life = { position = root and root.Position }
	living[player] = life
	task.spawn(function()
		if not player:HasAppearanceLoaded() then
			player.CharacterAppearanceLoaded:Wait()
		end
		if humanoid.Parent then
			life.description = humanoid:GetAppliedDescription()
		end
	end)

	local died = false
	local function die()
		if died then
			return
		end
		died = true
		onDied(player, character)
	end
	humanoid.Died:Connect(die)
	finishers[player] = { character = character, die = die }
end

-- Dead for real, now (Server.Down: finished off or bled out). The humanoid itself never dies on its own,
-- so this doesn't wait for the player's device: the body stays where it is and the usual death runs.
function Death.finish(player)
	local f = finishers[player]
	if not f or f.character ~= player.Character then
		return
	end
	local root = f.character:FindFirstChild("HumanoidRootPart")
	local humanoid = f.character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = 0
		humanoid.WalkSpeed = 0
	end
	if root then
		root.Anchored = true
	end
	f.die()
end

function Death.setup(player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
end

-- Leaving in the middle of a fight = dying.
function Death.onLeaving(player)
	local life = living[player]
	living[player] = nil
	finishers[player] = nil
	if not life or not (Combat.inCombat(player) or player:GetAttribute("Downed")) then -- leaving while you're down is dying too
		return
	end
	local carried = Inventory.clearCarried(player, "Left mid-fight")
	Moderation.log("Death", player.Name .. " left mid-fight and died")
	local character = player.Character
	if character and not character:FindFirstChild("HumanoidRootPart") then
		character = nil
	end
	task.spawn(createBody, player, character, carried, life.position, life)
end

function Death.init()
	task.spawn(function()
		while true do
			for player, life in living do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root then
					life.position, life.look = root.Position, root.CFrame.LookVector
				end
			end
			task.wait(0.25)
		end
	end)
	Security.on(Remotes.LootTake, { rate = 6, burst = 8, types = { "string", "string" } }, take)
	Security.on(Remotes.LootClose, { rate = 4, burst = 6, types = { "string" } }, function(player, id)
		local body = bodies[id]
		if body then
			body.viewers[player] = nil
		else
			Death.pockets(player, id)
		end
	end)
end

return Death
