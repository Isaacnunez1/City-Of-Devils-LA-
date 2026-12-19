--[[
	Brawl: fists (DESIGN.md 12b item 10). The numbers are in Shared.Brawl.

	A device only asks: put them up (Remotes.Fists), throw one (Remotes.Punch, which
	kind and which way you're looking), block (Remotes.Block). The server checks you
	can, waits for the fist to get there, and finds who was really in front of you.

	Character attributes everybody's device draws (Client.Bodies):
	  Fists = up, Blocking = guard up, Punch = "Jab:12" (kind and a number, so the same
	  move twice still plays), Flinch = a number that goes up on every hit taken,
	  FlinchWay = which way it came from.
	Player attribute KnockedOut = on the ground from a beating (Stunned is set too, so
	nothing else can be done; Server.Holdup lets people go through their pockets).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Brawl = require(ReplicatedStorage.Shared.Brawl)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Protection = require(script.Parent.Protection)
local Combat = require(script.Parent.Combat)
local People = require(script.Parent.People)

local Server = {}

local rng = Random.new()
local last = {} -- [player] = when their last punch was thrown, and which kind
local daze = setmetatable({}, { __mode = "k" }) -- [character] = { amount, when }
local struck = {} -- [victim player] = { [attacker player] = when } for self-defence
local busy = setmetatable({}, { __mode = "k" }) -- [person] = already answering a punch

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function free(player) -- nothing stopping you from fighting
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid.Health > 0 and not player:GetAttribute("Downed") and not player:GetAttribute("Stunned") and not player:GetAttribute("Cuffed")
		and not player:GetAttribute("HandsUp") and not player:GetAttribute("InCar") and not player:GetAttribute("Hauling") and not player:GetAttribute("CarryingBox") and not player:GetAttribute("Crate")
		and not player:GetAttribute("Flying") and character
end

local function lower(character)
	character:SetAttribute("Fists", nil)
	character:SetAttribute("Blocking", nil)
end

function Server.raise(player, up)
	local character = free(player)
	if not character then
		if player.Character then
			lower(player.Character)
		end
		return
	end
	if up then
		character:FindFirstChildOfClass("Humanoid"):UnequipTools()
		character:SetAttribute("Fists", true)
	else
		lower(character)
	end
end

-- How dazed somebody is right now.
local function dazeOf(model)
	local d = daze[model]
	if not d then
		return 0
	end
	return math.max(d[1] - (os.clock() - d[2]) * Brawl.Fade, 0)
end

-- Out cold: on the ground, and back up hurt.
local function knockOut(model)
	daze[model] = nil
	local player = Players:GetPlayerFromCharacter(model)
	if player then
		if player:GetAttribute("KnockedOut") then
			return
		end
		lower(model)
		model:FindFirstChildOfClass("Humanoid"):UnequipTools()
		player:SetAttribute("KnockedOut", true)
		player:SetAttribute("Stunned", true)
		Server.onOut(player, true)
		task.delay(Brawl.Out, function()
			if player.Parent and player:GetAttribute("KnockedOut") then
				player:SetAttribute("KnockedOut", nil)
				player:SetAttribute("Stunned", nil)
				Server.onOut(player, false)
			end
		end)
		return
	end
	local person = People.each()[model]
	if person then
		model:SetAttribute("Fists", nil)
		person:knock(Brawl.Out)
	end
end
Server.onOut = function() end -- (player, out): Server.Holdup opens their pockets

-- Somebody in front of `from` within reach, with nothing solid in between.
local function target(fromModel, origin, unit, move)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { fromModel }
	local best, bestAway
	local seen = {}
	for _, part in workspace:GetPartBoundsInRadius(origin, move.Reach + 1.5, params) do
		local model = part:FindFirstAncestorOfClass("Model")
		while model and not model:FindFirstChildOfClass("Humanoid") do
			model = model:FindFirstAncestorOfClass("Model")
		end
		if model and not seen[model] then
			seen[model] = true
			local chest = model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			local to = chest and chest.Position - origin
			if to and humanoid.Health > 0 and to.Magnitude <= move.Reach + 0.5 and to.Unit:Dot(unit) > move.Wide and (not best or to.Magnitude < bestAway) then
				local clear = RaycastParams.new()
				clear.FilterType = Enum.RaycastFilterType.Exclude
				clear.FilterDescendantsInstances = { fromModel, model }
				local wall = workspace:Raycast(origin, to, clear)
				if not wall or not wall.Instance.CanCollide then
					best, bestAway = model, to.Magnitude
				end
			end
		end
	end
	return best
end

local flinches = 0
local function flinch(model, from)
	flinches += 1
	model:SetAttribute("Flinch", flinches)
	model:SetAttribute("FlinchWay", from)
end

-- People on the street answer a punch: fight, run or call it in.
local fightBack

local function answer(person, player)
	if person.onStruck then -- somebody with a life of their own (Server.Block, Server.Officers: the jail)
		if not busy[person] and person:alive() then
			person.onStruck(player)
		end
		return
	end
	if busy[person] or person.cop or person.onHit or not person:alive() then
		return
	end
	busy[person] = true
	local roll = rng:NextNumber(0, 100)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if roll < Brawl.Answer.Fight and root then
		person:say(pick(Brawl.Lines.Fight))
		task.spawn(fightBack, person, player)
		return
	end
	if roll < Brawl.Answer.Fight + Brawl.Answer.Run then
		person:say(pick(Brawl.Lines.Run))
		person:flee(root and root.Position or person.root.Position)
	else
		person:say(pick(Brawl.Lines.Call))
		Protection.crime(player, "jumped somebody (they called it in)", "Assault")
		person:flee(root and root.Position or person.root.Position)
	end
end

-- One fist landing. from = the one swinging (a player or a person), model = who it hits.
local function land(fromPlayer, fromModel, model, move)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or model:FindFirstChildOfClass("ForceField") then
		return
	end
	local fromRoot = fromModel:FindFirstChild("HumanoidRootPart")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not fromRoot or not root then
		return
	end
	local victim = Players:GetPlayerFromCharacter(model)
	if victim and (victim:GetAttribute("KnockedOut") or victim:GetAttribute("Downed")) then
		return -- they're already down: fists don't finish anybody
	end
	if victim and Protection.isProtected(victim) then
		if fromPlayer then
			Remotes.notify(fromPlayer, victim.DisplayName .. " is a new player and is protected.")
		end
		return
	end
	local person = not victim and People.each()[model]
	if not victim and (not person or person.safe or humanoid.PlatformStand) then
		return -- (on the ground counts as down)
	end
	-- a guard up, facing the punch, takes most of it
	local damage, dazed = move.Damage, move.Daze
	if fromPlayer then -- the weight pile in the jail yard (Server.Yard)
		damage *= 1 + (fromPlayer:GetAttribute("Strong") or 0)
	end
	local way = (fromRoot.Position - root.Position) * Vector3.new(1, 0, 1)
	local facing = way.Magnitude > 0.1 and root.CFrame.LookVector:Dot(way.Unit) > Brawl.Block.Front
	if model:GetAttribute("Blocking") and facing then
		damage, dazed = damage * Brawl.Block.Take, dazed * Brawl.Block.Daze
		Remotes.WorldSound:FireAllClients("Block", root.Position + Vector3.yAxis * 1.4)
		if victim then
			Remotes.Brace:FireClient(victim, Brawl.Block.Breath)
		end
	else
		Remotes.WorldSound:FireAllClients(move == Brawl.Heavy and "PunchHard" or "Punch", root.Position + Vector3.yAxis * 1.4)
		flinch(model, fromRoot.Position)
	end

	-- is it a crime? Hitting somebody who just hit you isn't.
	if fromPlayer then
		Combat.tag(fromPlayer)
		if victim then
			Combat.tag(victim)
			struck[victim] = struck[victim] or {}
			struck[victim][fromPlayer] = os.clock()
			local theirs = struck[fromPlayer] and struck[fromPlayer][victim]
			if not (theirs and os.clock() - theirs < Brawl.Defend) and not Protection.lawful(fromPlayer, victim) then
				Protection.crime(fromPlayer, "jumped " .. victim.Name, victim:GetAttribute("OnDuty") and "Cop" or "Assault")
			end
		elseif People.isCop(model) then
			Protection.crime(fromPlayer, "hit a cop", "Cop")
		elseif not person.fighting then
			Protection.crime(fromPlayer, "jumped somebody", "Assault")
		end
	end

	-- hurts, never kills
	local floor = math.min(Brawl.Floor, humanoid.Health)
	local after = math.max(humanoid.Health - damage, floor)
	local d = dazeOf(model) + dazed
	daze[model] = { d, os.clock() }
	if person then
		if after > floor then
			People.hit(model, humanoid.Health - after, fromPlayer)
		elseif fromPlayer then
			person.hitBy = fromPlayer
		end
		if fromPlayer then
			task.spawn(answer, person, fromPlayer)
		end
	else
		humanoid.Health = after
	end
	if after <= floor or d >= Brawl.KnockAt then
		knockOut(model)
		if Server.onKnock then -- (Server.Inside: respect in the jail)
			task.spawn(Server.onKnock, fromModel, model)
		end
	end
end

fightBack = function(person, player)
	person.fighting = true
	person:hold(true)
	person.model:SetAttribute("Act", nil)
	person.model:SetAttribute("Fists", true)
	local swings = rng:NextInteger(Brawl.Swings[1], Brawl.Swings[2])
	local count = 0
	for _ = 1, swings do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not person:alive() or person.humanoid.PlatformStand or not root or not person.model:GetAttribute("Fists") then
			break
		end
		if player:GetAttribute("KnockedOut") or player:GetAttribute("Downed") then
			person:say(pick(Brawl.Lines.Won))
			break
		end
		local away = (root.Position - person.root.Position).Magnitude
		if away > 25 then
			break -- they ran
		end
		if away > 3.8 then
			person:hold(false)
			person:go(root.Position + (person.root.Position - root.Position).Unit * 2.8, 14)
			person:hold(true)
		end
		person:face(root.Position)
		count += 1
		local move = rng:NextNumber() < 0.25 and Brawl.Heavy or Brawl.Jab
		person.model:SetAttribute("Punch", (move == Brawl.Heavy and "Heavy" or "Jab") .. ":" .. count)
		Remotes.WorldSound:FireAllClients("Whoosh", person.root.Position + Vector3.yAxis * 1.5)
		task.wait(move.Land + (move == Brawl.Heavy and move.Hold or 0))
		local head = person.model:FindFirstChild("Head")
		local unit = head and (root.Position - head.Position).Unit
		if head and target(person.model, head.Position, unit, move) == character and rng:NextNumber() < 0.7 then
			land(nil, person.model, character, move)
		end
		task.wait(rng:NextNumber(0.6, 1.3))
	end
	if person:alive() then
		person.model:SetAttribute("Fists", nil)
		person:hold(false)
	end
	person.fighting = nil
	busy[person] = nil
end

local function punch(player, kind, aim, id)
	local move = Brawl[kind]
	if (kind ~= "Jab" and kind ~= "Heavy") or aim.Magnitude < 0.5 or id < 0 or id > 1e6 then
		return
	end
	local character = free(player)
	if not character or not character:GetAttribute("Fists") or character:GetAttribute("Blocking") then
		return
	end
	local now = os.clock()
	local before = last[player]
	-- a little slack for the network, never twice as fast
	if before and now - before[1] < Brawl[before[2]].Cool * 0.75 + (kind == "Heavy" and move.Hold * 0.6 or 0) then
		return
	end
	last[player] = { now, kind }
	character:SetAttribute("Punch", kind .. ":" .. math.floor(id))
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	Remotes.WorldSound:FireAllClients("Whoosh", head.Position)
	task.delay(move.Land, function()
		if player.Parent and character.Parent and character:GetAttribute("Fists") then
			local unit = aim.Unit
			local hit = target(character, head.Position, unit, move)
			if hit then
				land(player, character, hit, move)
			end
		end
	end)
end

-- the street fights in Server.Happenings use the same moves
Server.busy = function(person)
	return busy[person] == true
end
Server.land = function(fromModel, model, kind)
	land(nil, fromModel, model, Brawl[kind] or Brawl.Jab)
end

-- A person who gets out of their car swinging (Server.Traffic)
Server.fight = function(person, player)
	if busy[person] or not person:alive() then
		return
	end
	busy[person] = true
	task.spawn(fightBack, person, player)
end

function Server.init()
	Security.on(Remotes.Fists, { rate = 4, burst = 6, types = { "boolean" } }, Server.raise)
	Security.on(Remotes.Punch, { rate = 6, burst = 8, types = { "string", "Vector3", "number" } }, punch)
	Security.on(Remotes.Block, { rate = 6, burst = 8, types = { "boolean" } }, function(player, on)
		local character = free(player)
		if character and character:GetAttribute("Fists") then
			character:SetAttribute("Blocking", on or nil)
		end
	end)
	local function watch(player)
		player.CharacterAdded:Connect(function(character)
			character.ChildAdded:Connect(function(child)
				if child:IsA("Tool") then
					lower(character) -- a gun out puts the fists down
				end
			end)
		end)
		for _, name in { "HandsUp", "Cuffed", "Stunned", "InCar", "Downed" } do
			player:GetAttributeChangedSignal(name):Connect(function()
				if player:GetAttribute(name) and player.Character then
					lower(player.Character)
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		last[player] = nil
		struck[player] = nil
		for _, list in struck do
			list[player] = nil
		end
	end)
end

return Server
