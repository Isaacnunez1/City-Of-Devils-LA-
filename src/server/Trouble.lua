--[[
	Trouble: the paranoia inside (County.Trouble is the data).
	- Beef: knocking out a group's people adds to what that group has on you (jail.Beef[group]).
	  Past Beef.Hit they put a hit on you (jail.Hit = group). If you eat with a group of your own,
	  your shot-caller may send word first. Then, at a free hour with no CO looking, two of theirs
	  come at you from two sides: one with a blade (Shank prop, stabs drawn by Remotes.ShotFx),
	  one with his hands. The COs pile in after a few seconds, and the place locks down.
	- Tension: fights between two groups (a knockout, a hit) add to tension[pair]. Past Riot.Tension
	  the dayroom, the yard or the chow hall goes off: every one of those two groups' people squares
	  up with somebody from the other one, the alarm goes, and it ends in lockdown.
	- Lockdown (Jail.lock): everybody to their bunk; whoever isn't there by Lock.Walk gets walked in.
	  The COs wear helmets, and every player's cell gets tossed (Hustle.shake). Workspace attribute
	  JailPhase reads "Lockdown".
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local County = require(ReplicatedStorage.Shared.County)
local Brawl = require(script.Parent.Brawl)
local Hustle = require(script.Parent.Hustle)
local Inventory = require(script.Parent.Inventory)
local Jail = require(script.Parent.Jail)
local Remotes = require(script.Parent.Remotes)

local T = County.Trouble
local L = T.Lines
local G = County.Inside.Groups

local Trouble = {}

local rng = Random.new()
local tension = {} -- ["A|B"] = number, sorted pair of group keys
local riotAt = -math.huge -- when the last one ended
local busy = false -- a hit or a riot is going on
local hits = {} -- [player] = true while one is being carried out

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function groupOf(key)
	for gk, g in G do
		if g.Boss == key or table.find(g.Members, key) then
			return gk, g.Boss == key
		end
	end
	return nil
end

local function pairKey(a, b)
	return a < b and a .. "|" .. b or b .. "|" .. a
end

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function oneOf(model)
	for _, one in Jail.crowd do
		if one.person.model == model then
			return one
		end
	end
	return nil
end

local function free(one) -- somebody who can be pulled into it
	return one and not one.guard and not one.post and not one.borrowed and one.person:alive()
		and not one.person.humanoid.PlatformStand
end

local function hold(one)
	one.borrowed = true
	one.until_ = os.clock() + 3600
	one.person.model:SetAttribute("Act", nil)
	one.person:stand()
end

local function release(one)
	if one.person:alive() then
		one.person.model:SetAttribute("Fists", nil)
		one.person:hold(false)
	end
	Jail.giveBack(one)
end

-- Lockdown -------------------------------------------------------------------------------------
local helmets = {}
local caps = {} -- [part] = its transparency before the helmet went on

local function gear(on)
	for _, part in helmets do
		part:Destroy()
	end
	table.clear(helmets)
	for part, was in caps do
		part.Transparency = was
	end
	table.clear(caps)
	if not on then
		return
	end
	for _, one in Jail.crowd do
		local head = one.guard and not one.post and one.person.model:FindFirstChild("Head")
		if head then
			for _, hat in one.person.model:GetChildren() do -- the cap (and the hair under it) comes off
				local handle = hat:IsA("Accessory") and (hat.AccessoryType == Enum.AccessoryType.Hat or hat.AccessoryType == Enum.AccessoryType.Hair) and hat:FindFirstChild("Handle")
				if handle then
					caps[handle] = handle.Transparency
					handle.Transparency = 1
				end
			end
			local shell = Instance.new("Part")
			local k = head.Size.X / 1.17 -- fitted on the standard head
			shell.Name, shell.Size = "RiotHelmet", Vector3.new(1.34, 1.08, 1.38) * k
			local round = Instance.new("SpecialMesh")
			round.MeshType = Enum.MeshType.Sphere
			round.Parent = shell
			shell.Color, shell.Material = Color3.fromRGB(28, 30, 34), Enum.Material.SmoothPlastic
			shell.CanCollide, shell.CanQuery, shell.CanTouch, shell.Massless = false, false, false, true
			shell.CFrame = head.CFrame * CFrame.new(0, 0.3 * k, 0.06 * k)
			local visor = Instance.new("Part")
			visor.Name, visor.Size = "Visor", Vector3.new(1.18, 0.6, 0.05) * k
			visor.Color, visor.Material, visor.Transparency = Color3.fromRGB(150, 170, 180), Enum.Material.Glass, 0.5
			visor.CanCollide, visor.CanQuery, visor.CanTouch, visor.Massless = false, false, false, true
			visor.CFrame = head.CFrame * CFrame.new(0, 0.02 * k, -0.66 * k) * CFrame.Angles(math.rad(-8), 0, 0)
			for _, part in { shell, visor } do
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1 = head, part
				weld.Parent = part
				part.Parent = one.person.model
				table.insert(helmets, part)
			end
		end
	end
end

local locking = false
local function lockdown()
	if locking then
		Jail.lock(T.Lock.Seconds)
		return
	end
	locking = true
	Jail.lock(T.Lock.Seconds)
	gear(true)
	Remotes.WorldSound:FireAllClients("JailAlarm", Vector3.new(0, 12, 3000))
	local inside = {}
	for _, player in Players:GetPlayers() do
		if Jail.inside(player) and not player:GetAttribute("InHole") and not player:GetAttribute("Transfer") then -- (the box is locked down already)
			table.insert(inside, player)
			Remotes.notify(player, L.Locked)
		end
	end
	task.delay(T.Lock.Walk, function()
		for _, player in inside do
			if player.Parent and Jail.inside(player) and Jail.locked() then
				if not Jail.inCell(player, T.Lock.Range) and not player:GetAttribute("Downed") then
					Jail.toCell(player)
					Remotes.notify(player, L.Walked)
				end
				task.delay(rng:NextNumber(4, 20), function()
					if player.Parent and Jail.inside(player) then
						Hustle.shake(player) -- every cell gets tossed
					end
				end)
			end
		end
	end)
	task.spawn(function()
		while Jail.locked() do
			task.wait(1)
		end
		gear(false)
		locking = false
		for _, player in inside do
			if player.Parent and Jail.inside(player) then
				Remotes.notify(player, L.Over)
			end
		end
	end)
end

-- Tension between groups --------------------------------------------------------------------------
local riot, carryOut

local function tense(a, b, amount)
	if not a or not b or a == b then
		return
	end
	local k = pairKey(a, b)
	tension[k] = (tension[k] or 0) + amount
	if tension[k] >= T.Riot.Tension and os.clock() - riotAt > T.Riot.Rest and not busy and not Jail.locked() and T.Hit.When[Jail.now() or ""] then
		tension[k] = 0
		task.spawn(riot, a, b)
	end
end

-- Two of them square up, swinging till one drops or it's broken up.
local function scrap(a, b, untilAt)
	hold(a)
	hold(b)
	local pa, pb = a.person, b.person
	local n = 0
	a.stop, b.stop = nil, nil -- (Server.Officers sets it when a CO breaks them up)
	while os.clock() < untilAt and pa:alive() and pb:alive() and not a.stop and not b.stop do
		if pa.humanoid.PlatformStand or pb.humanoid.PlatformStand then
			task.wait(1.5) -- down: give them a second to get up
		else
			local away = (pb.root.Position - pa.root.Position).Magnitude
			if away > 3.6 then
				pa:hold(false)
				pa:go(pb.root.Position + (pa.root.Position - pb.root.Position).Unit * 2.6, 12)
			end
			pa:hold(true)
			pb:hold(true)
			pa:face(pb.root.Position)
			pb:face(pa.root.Position)
			pa.model:SetAttribute("Fists", true)
			pb.model:SetAttribute("Fists", true)
			n += 1
			local who, at = n % 2 == 0 and pa or pb, n % 2 == 0 and pb or pa
			local heavy = rng:NextNumber() < 0.25
			who.model:SetAttribute("Punch", (heavy and "Heavy" or "Jab") .. ":" .. n)
			task.wait(0.25)
			if rng:NextNumber() < 0.75 then
				Brawl.land(who.model, at.model, heavy and "Heavy" or "Jab")
			end
			task.wait(rng:NextNumber(0.5, 1.1))
			if Trouble.pull and Trouble.pull(a, b, n) then -- (Server.Blades) one of them had something on him
				return
			end
		end
	end
	if a.stop or b.stop then -- hands on their heads till the CO's done with them
		task.wait(rng:NextNumber(4, 6))
		for _, one in { a, b } do
			one.stop = nil
			if one.person:alive() then
				one.person.model:SetAttribute("Act", nil)
			end
		end
	end
	release(a)
	release(b)
end
Trouble.scrap = scrap
Trouble.tense = tense
Trouble.free = free
Trouble.hold = hold
Trouble.release = release
Trouble.oneOf = oneOf
Trouble.stab = function(player, group) -- (Server.Block) somebody with a blade, out of nowhere
	if not busy and not hits[player] then
		task.spawn(carryOut, player, group)
		return true
	end
	return false
end
function Trouble.busy()
	return busy
end
Jail.calm = function(group) -- a shot-caller squashed it
	for k in tension do
		if k:find(group, 1, true) then
			tension[k] = nil
		end
	end
end

riot = function(a, b)
	busy = true
	local here = Jail.now()
	local sides = { [a] = {}, [b] = {} }
	for _, one in Jail.crowd do
		local gk = free(one) and groupOf(one.who.Key)
		if gk and sides[gk] then
			table.insert(sides[gk], one)
		end
	end
	local places = { Free = "dayroom", Yard = "yard", Chow = "chow hall" }
	for _, player in Players:GetPlayers() do
		if Jail.inside(player) then
			Remotes.notify(player, L.Alarm:format(G[a].Name, G[b].Name, places[here] or "dayroom"))
		end
	end
	Remotes.WorldSound:FireAllClients("JailAlarm", Vector3.new(0, 12, 3000))
	local untilAt = os.clock() + T.Riot.Seconds
	for i = 1, math.max(#sides[a], #sides[b]) do
		local x, y = sides[a][i], sides[b][i]
		if x and y then
			x.person:say(pick(L.Riot):format(G[b].Name))
			task.spawn(scrap, x, y, untilAt)
		end
	end
	-- a player in one of the groups is in it too
	local inIt = {}
	for _, player in Players:GetPlayers() do
		local mine = Jail.inside(player) and player:GetAttribute("InsideGroup")
		local other = mine == a and b or mine == b and a
		if other and not player:GetAttribute("Protected") then
			for _, one in Jail.crowd do
				if free(one) and groupOf(one.who.Key) == other then
					hold(one)
					inIt[player] = true
					one.person:say(pick(L.Riot):format(G[mine].Name))
					Brawl.fight(one.person, player)
					task.delay(T.Riot.Seconds, release, one)
					break
				end
			end
		end
	end
	task.wait(T.Riot.Seconds * 0.6)
	local guard = Jail.nearestGuard(Vector3.new(0, 3, 3000))
	if guard then
		guard.person:say(pick(L.Break))
	end
	task.wait(T.Riot.Seconds * 0.4)
	busy = false
	riotAt = os.clock()
	lockdown()
	for player in inIt do -- (Server.Hole) the ones the COs saw in it go to the box
		if Jail.toHole then
			task.delay(T.Lock.Walk + 3, Jail.toHole, player, "Riot")
		end
	end
end

-- The hit -------------------------------------------------------------------------------------------
local function stab(from, player)
	local S = T.Hit.Stab
	local root = rootOf(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return false
	end
	from.person:face(root.Position)
	if (from.person.root.Position - root.Position).Magnitude > S.Reach then
		return true -- out of reach this time
	end
	local at = root.Position + (from.person.root.Position - root.Position).Unit * 0.6
	Remotes.ShotFx:FireAllClients(from.person.model, "Shank", { { P = at, N = (from.person.root.Position - root.Position).Unit, F = true } })
	local left = humanoid.Health - rng:NextNumber(S.Damage[1], S.Damage[2])
	if left <= S.Floor then -- stuck bad: on your feet, bleeding, limping (County doesn't let you die on the tier)
		humanoid.Health = S.Floor
		player.Character:SetAttribute("LimpUntil", workspace:GetServerTimeNow() + S.Limp)
		return false
	end
	humanoid.Health = left
	return true
end

Trouble.stick = function(one, player) -- (Server.Blades) somebody you're fighting pulls one out
	local blade = Inventory.prop("Shank")
	blade.Parent = one.person.model
	for _ = 1, rng:NextInteger(1, 2) do
		if not stab(one, player) then
			break
		end
		task.wait(0.9)
	end
	blade:Destroy()
end

carryOut = function(player, group)
	local jail = Jail.inside(player)
	local root = rootOf(player)
	if not jail or not root or hits[player] then
		return
	end
	-- two of theirs: members first, then whoever they can lean on
	local crew = {}
	for _, one in Jail.crowd do
		if #crew < 2 and free(one) and groupOf(one.who.Key) == group and not select(2, groupOf(one.who.Key)) then
			table.insert(crew, one)
		end
	end
	for _, one in Jail.crowd do
		if #crew < 2 and free(one) and not groupOf(one.who.Key) and not table.find(crew, one) then
			table.insert(crew, one)
		end
	end
	if #crew == 0 then
		return
	end
	hits[player] = true
	busy = true
	for _, one in crew do
		hold(one)
	end
	local knife = crew[1]
	local blade = Inventory.prop("Shank")
	blade.Parent = knife.person.model
	-- from two sides
	local sides = { CFrame.new(2.4, 0, -1.2), CFrame.new(-2.4, 0, 1.6) }
	local arrived = {}
	for i, one in crew do
		task.spawn(function()
			local r = rootOf(player)
			if r then
				one.person:go((r.CFrame * sides[i]).Position, 12)
			end
			arrived[i] = true
		end)
	end
	local start = os.clock()
	while (not arrived[1] or (crew[2] and not arrived[2])) and os.clock() - start < 14 do
		task.wait(0.2)
	end
	knife.person:say(pick(L.Go):format(G[group].Name))
	if crew[2] then
		Brawl.fight(crew[2].person, player)
	end
	local S = T.Hit.Stab
	local stabs = rng:NextInteger(S.Count[1], S.Count[2])
	local breakAt = os.clock() + T.Hit.Break
	for _ = 1, stabs do
		if os.clock() > breakAt or player:GetAttribute("Downed") or not Jail.inside(player) then
			break
		end
		local r = rootOf(player)
		if r and (knife.person.root.Position - r.Position).Magnitude > S.Reach then
			knife.person:hold(false)
			knife.person:go(r.Position + (knife.person.root.Position - r.Position).Unit * 2, 14)
		end
		knife.person:hold(true)
		if not stab(knife, player) then
			break
		end
		task.wait(rng:NextNumber(S.Gap[1], S.Gap[2]))
	end
	local guard = rootOf(player) and Jail.nearestGuard(rootOf(player).Position)
	if guard then
		guard.person:say(pick(L.Break))
	end
	blade:Destroy()
	for _, one in crew do
		release(one)
	end
	jail.Hit = nil
	jail.Beef = jail.Beef or {}
	jail.Beef[group] = 0
	if player.Parent and Jail.inside(player) then
		Remotes.notify(player, L.Stabbed:format(G[group].Name))
		task.delay(6, function()
			if player.Parent and Jail.inside(player) and not player:GetAttribute("Downed") then
				Remotes.notify(player, L.Survived)
				Jail.respect(player, 3, "stood up to a hit")
			end
		end)
	end
	tense(group, player:GetAttribute("InsideGroup"), T.Riot.Add.Hit)
	hits[player] = nil
	busy = false
	task.delay(2, lockdown)
end

local function waitFor(player, group, jail)
	task.wait(rng:NextNumber(T.Hit.Wait[1], T.Hit.Wait[2]))
	while player.Parent and Jail.inside(player) == jail and jail.Hit == group do
		local r = rootOf(player)
		if r and not busy and not Jail.locked() and T.Hit.When[Jail.now() or ""] and not Jail.watching(player)
			and not player:GetAttribute("Protected") and not player:GetAttribute("Downed") and not player:GetAttribute("KnockedOut") and not player:GetAttribute("InHole") and not player:GetAttribute("Transfer") then
			carryOut(player, group)
			return
		end
		task.wait(2)
	end
end

local function putOn(player, group)
	local jail = Jail.inside(player)
	if not jail or jail.Hit then
		return
	end
	jail.Hit = group
	local mine = player:GetAttribute("InsideGroup")
	if mine and mine ~= group and G[mine] and rng:NextNumber() < T.Hit.Warn then
		task.delay(rng:NextNumber(6, 14), function()
			if player.Parent and Jail.inside(player) == jail and jail.Hit == group then
				Remotes.notify(player, L.Warn:format(G[mine].Boss, G[group].Name))
			end
		end)
	end
	task.spawn(waitFor, player, group, jail)
end

function Trouble.beef(player, group, amount)
	local jail = Jail.inside(player)
	if not jail or not G[group] or player:GetAttribute("InsideGroup") == group then
		return
	end
	jail.Beef = jail.Beef or {}
	jail.Beef[group] = (jail.Beef[group] or 0) + amount
	if jail.Beef[group] >= T.Beef.Hit then
		putOn(player, group)
	end
end

-- test hooks
function Trouble.hit(player, group)
	local jail = Jail.inside(player)
	if jail then
		jail.Hit = group
		task.spawn(carryOut, player, group)
	end
end
function Trouble.riot(a, b)
	task.spawn(riot, a, b)
end
function Trouble.lock()
	lockdown()
end
function Trouble.state()
	return { tension = table.clone(tension), busy = busy, locked = Jail.locked() }
end

function Trouble.init()
	local knocked = Brawl.onKnock
	Brawl.onKnock = function(fromModel, model)
		if knocked then
			knocked(fromModel, model)
		end
		local player = Players:GetPlayerFromCharacter(fromModel)
		local one = oneOf(model)
		local theirs = one and groupOf(one.who.Key)
		if player and theirs and Jail.inside(player) then
			Trouble.beef(player, theirs, T.Beef.Knock)
			tense(player:GetAttribute("InsideGroup"), theirs, T.Riot.Add.Knock)
		end
	end
	task.spawn(function() -- tension cools off
		while true do
			task.wait(T.Riot.Cool)
			for k, v in tension do
				tension[k] = v > 1 and v - 1 or nil
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		hits[player] = nil
	end)
end

return Trouble
