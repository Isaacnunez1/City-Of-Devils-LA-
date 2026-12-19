--[[
	Rules: what the officers make everybody do (County.Officers: Place, Box, Tower). Server.Officers has
	their beats and how they stop a fight; this is the rest of it.
	- Where you should be: every phase has a place. Wrong place for a few seconds and the nearest CO comes
	  over, tells you where to go and follows you. On your way, he waits. If you don't move he says it one
	  last time, then takes you there by the arm. Make them do that too often (jail.Defied) and it's the
	  taser, the baton and the hole.
	- The hole is for the inmates too: whoever a CO catches fighting can get cuffed and walked through the
	  gate at the back of the block (HoleGate) to a box (Hole.inmates), and walks out again later.
	- The towers (Staff with Post = "Tower"): a fight in the yard gets yelled at, then rubber rounds till
	  it stops. Players and inmates alike.
	Player attribute Escorted = a CO has them by the arm.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local County = require(ReplicatedStorage.Shared.County)
local Dialog = require(script.Parent.Dialog)
local Hole = require(script.Parent.Hole)
local Inventory = require(script.Parent.Inventory)
local Jail = require(script.Parent.Jail)
local Moderation = require(script.Parent.Moderation)
local Officers = require(script.Parent.Officers)
local Police = require(script.Parent.Police)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)

local O = County.Officers
local P = O.Place
local L = O.Lines

local Rules = {}

local rng = Random.new()
local log = {} -- what happened lately, for tests

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function note(text)
	table.insert(log, 1, text)
	log[20] = nil
end

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function at(x, z)
	return Vector3.new(x, 0, 3000 + z)
end

-- By the arm ------------------------------------------------------------------------------------------
-- The CO walks there and the player goes with him. True if they got there.
local function walk(one, player, goal, seconds)
	local jail = Jail.inside(player)
	local root = rootOf(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not jail or not root or not humanoid or not goal then
		return false
	end
	if typeof(goal) == "CFrame" then
		goal = goal.Position
	end
	local character = player.Character
	player:SetAttribute("Escorted", true)
	Jail.quit(player)
	Dialog.close(player)
	humanoid.Sit = false
	character:SetAttribute("Fists", nil)
	character:SetAttribute("Act", "Cuffed")
	root.Anchored = true
	local person = one.person
	person:hold(false)
	local done, ok = false, false
	task.spawn(function()
		ok = person:go(goal, 9)
		done = true
	end)
	local stop = os.clock() + (seconds or 40)
	local tall = (character:GetAttribute("StandHeight") or 3.2) - (person.model:GetAttribute("StandHeight") or 3.2)
	while not done and os.clock() < stop and person:alive() and root.Parent and Jail.inside(player) == jail do
		Security.allowTeleport(player, 1)
		local to = person.root.CFrame * CFrame.new(-1.4, tall, -1.5)
		root.CFrame = root.CFrame:Lerp(CFrame.new(to.Position) * CFrame.Angles(0, select(2, to:ToOrientation()), 0), 0.25)
		RunService.Heartbeat:Wait()
	end
	if not done and person:alive() then
		person:hold(true)
	end
	if root.Parent then
		root.Anchored = false
		character:SetAttribute("Act", nil)
	end
	player:SetAttribute("Escorted", nil)
	return ok
end

-- Where you should be -----------------------------------------------------------------------------------
local function right(player, phase, root)
	local kind = County.Phases[phase].Where
	local p = root.Position - Vector3.new(0, 0, 3000)
	if kind == "Cell" then
		return Jail.inOwnCell(player)
	elseif kind == "Chow" then
		return p.X < -48
	elseif kind == "Showers" then
		return p.X > 38 and p.Z > -2 and p.Z < 40
	elseif kind == "Yard" then -- the yard, or the dayroom floor
		return p.Z > -31 or p.Z > -69.5 and math.abs(p.X) < 50 and p.Y < 8
	end
	return true
end

local function placeOf(player, phase)
	local kind = County.Phases[phase].Where
	if kind == "Cell" then
		local bunk = Jail.cellAt(Jail.cellOf(player))
		return bunk and (bunk * CFrame.new(-1.45, 0, -7)).Position, "Cell"
	end
	return ({ Chow = at(-57, -40), Showers = at(54, 19), Yard = at(0, -18) })[kind], kind
end

local out = {} -- [player] = { since, phase, one }

local function beat(one, player) -- he's had enough
	local root = rootOf(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end
	one.person:say(L.Force)
	Remotes.ShotFx:FireAllClients(one.person.model, "Taser", { { P = root.Position + Vector3.yAxis * 0.5, N = Vector3.yAxis, F = true } })
	Police.stun(player, 5)
	Officers.reach(one, function()
		return root.Parent and root.Position
	end, O.Run, 4, 5)
	for n = 1, 3 do
		if not root.Parent or not one.person:alive() then
			return
		end
		one.person:face(root.Position)
		one.person.model:SetAttribute("Fists", true)
		one.person.model:SetAttribute("Punch", "Heavy:" .. n)
		task.wait(0.3)
		Remotes.WorldSound:FireAllClients("Punch", root.Position)
		humanoid.Health = math.max(humanoid.Health - 8, math.min(humanoid.Health, O.Tower.Floor))
		task.wait(0.5)
	end
	one.person.model:SetAttribute("Fists", nil)
	Moderation.log("Jail", "Wouldn't go where they were told", player)
	Jail.toHole(player, "Refuse")
end

local function chase(one, player, state)
	local jail, phase = Jail.inside(player), state.phase
	local goal, kind = placeOf(player, phase)
	if not goal then
		return
	end
	local cell = kind == "Cell" and Jail.cellName(Jail.cellOf(player)) or ""
	local function over() -- nothing left to say to them
		local root = rootOf(player)
		return not player.Parent or Jail.inside(player) ~= jail or Jail.now() ~= phase or not root or Jail.exempt(player)
			or (kind == "Cell" and Jail.shut()) or not one.person:alive()
	end
	local function there()
		local root = rootOf(player)
		return root and right(player, phase, root)
	end
	local function near(close, speed, seconds)
		return Officers.reach(one, function()
			local root = rootOf(player)
			return not over() and not there() and root and root.Position or nil
		end, close, speed and speed or 9, seconds or 14)
	end
	one.person:hold(true)
	if not Officers.reach(one, function()
		local root = rootOf(player)
		return not over() and not there() and root and root.Position or nil
	end, 12, 8, 16) or over() then
		return
	end
	note("told " .. kind)
	one.person:hold(true)
	one.person:face(rootOf(player).Position)
	one.person:say(pick(L.Place[kind]):format(cell))
	one.person.model:SetAttribute("Act", "Point")
	task.delay(1.8, function()
		if one.person.model:GetAttribute("Act") == "Point" then
			one.person.model:SetAttribute("Act", nil)
		end
	end)
	Remotes.notify(player, L.Go[kind]:format(cell))
	-- behind them all the way; as long as they're getting closer he's patient
	local best = math.huge
	local quick = kind == "Cell" and 0.6 or 1
	for stage, patience in { P.Tell * quick, P.Last * quick } do
		local waited, last = 0, os.clock()
		while waited < patience do
			task.wait(0.4)
			if over() then
				return
			elseif there() then
				one.person:say(pick(L.Good))
				note("went " .. kind)
				return
			end
			local root = rootOf(player)
			local d = ((root.Position - goal) * Vector3.new(1, 0, 1)).Magnitude
			local now = os.clock()
			if d < best - 1.5 then
				best = d
				if waited > 3 and rng:NextNumber() < 0.2 then
					one.person:say(pick(L.Follow))
				end
				waited = math.max(waited - 1, 0)
			else
				waited += now - last
			end
			last = now
			local away = (one.person.root.Position - root.Position).Magnitude
			if away > P.Far then
				waited += 1.2 -- running from him doesn't help
			end
			if away > 7 and not state.going then
				state.going = true
				task.spawn(function()
					one.person:hold(false)
					one.person:go(root.Position + (one.person.root.Position - root.Position).Unit * 4.5, away > 14 and O.Run or 9)
					state.going = nil
				end)
			elseif away <= 7 then
				one.person:face(root.Position)
			end
		end
		if stage == 1 then
			one.person:say(pick(L.Last))
		end
	end
	if Dialog.talking(player) then
		Dialog.close(player)
	end
	jail.Defied = (jail.Defied or 0) + 1
	if jail.Defied >= P.Force and Jail.toHole then
		jail.Defied = 0
		note("force")
		near(9, O.Run, 8)
		if not over() then
			beat(one, player)
		end
		return
	end
	if not near(4, O.Run, 9) then
		if over() or there() then
			return
		end
		local root = rootOf(player) -- can't catch him
		one.person:say(L.Tased)
		Remotes.ShotFx:FireAllClients(one.person.model, "Taser", { { P = root.Position + Vector3.yAxis * 0.5, N = Vector3.yAxis, F = true } })
		Police.stun(player, 4)
		near(4, O.Run, 8)
		task.wait(2)
	end
	if over() or there() or player:GetAttribute("KnockedOut") then
		return
	end
	one.person:say(pick(L.Grab))
	note("grab " .. kind)
	task.wait(0.7)
	walk(one, player, goal, 45)
	if Jail.inside(player) == jail and not over() then
		if not there() then
			if kind == "Cell" then
				Jail.toCell(player)
			else
				Jail.move(player, CFrame.new(goal + Vector3.yAxis * 3.2))
			end
		end
		one.person:say(pick(L.There))
	end
end

local started = 0 -- when this phase began
local was
local function places()
	local phase = Jail.now()
	if phase ~= was then
		was, started = phase, os.clock()
	end
	if not phase then
		return
	end
	local closing = County.Phases[phase].Where == "Cell"
	for _, player in Players:GetPlayers() do
		local root, jail = rootOf(player), Jail.inside(player)
		local state = out[player]
		if not jail or not root or Jail.exempt(player) or Jail.working(player) or player:GetAttribute("KnockedOut") or player:GetAttribute("Stunned")
			or os.clock() - started < (closing and 3 or P.Grace) or os.clock() - (jail.since or 0) < P.New or closing and Jail.shut()
			or right(player, phase, root) then
			if state and not state.one then
				out[player] = nil
			end
			continue
		end
		if not state then
			out[player] = { since = os.clock(), phase = phase }
		elseif not state.one and os.clock() - state.since > (closing and 1 or P.Out) then
			local one = Officers.nearest(root.Position)
			if one then
				state.one, state.phase = one, phase
				one.busy = true
				task.spawn(function()
					local ok, err = pcall(chase, one, player, state)
					if not ok then
						warn(err)
					end
					if one.person:alive() then
						one.person.model:SetAttribute("Act", nil)
						one.person:hold(false)
					end
					one.busy = nil
					out[player] = nil
				end)
			end
		end
	end
end

-- The gate at the back, and the boxes' doors ------------------------------------------------------------
local gate -- { model, block, at, open }
local doors = {} -- [box] = { parts = { part, at }, door, open }
local moving = {} -- [one] = true: they're being walked back there, or out of it

local function slide(move, open)
	task.spawn(function()
		for k = 0.1, 1.01, 0.1 do
			local t = k * k * (3 - 2 * k)
			move(open and t or 1 - t)
			task.wait(0.03)
		end
	end)
end

local function openDoor(i, open)
	local d = doors[i]
	if not d or d.open == open then
		return
	end
	d.open = open
	d.door.CanCollide = not open
	Remotes.WorldSound:FireAllClients(open and "DoorOpen" or "DoorShut", d.door.Position)
	slide(function(t)
		for part, cf in d.parts do
			part.CFrame = cf * CFrame.new(0, 0, 0) + Vector3.new(3.3 * t, 0, 0)
		end
	end, open)
end

local function gates()
	if not gate then
		return
	end
	local open = false
	for one in moving do
		if one.person:alive() and ((one.person.root.Position - gate.at.Position) * Vector3.new(1, 0, 1)).Magnitude < 8 then
			open = true
		end
	end
	if gate.open ~= open then
		gate.open = open
		gate.block.CanCollide = not open
		Remotes.WorldSound:FireAllClients(open and "DoorOpen" or "DoorShut", gate.at.Position)
		slide(function(t)
			gate.model:PivotTo(gate.at + Vector3.new(-3.7 * t, 0, 0))
		end, open)
	end
end

-- Inmates in the hole -------------------------------------------------------------------------------------
local function boxes() -- a free one, and how many they have already
	local n, free = 0, {}
	local taken = {}
	for _, player in Players:GetPlayers() do
		local h = Hole.state(player)
		if h and h.Box then
			taken[h.Box] = true
		end
	end
	for i in Jail.spotsOf("Hole") do
		if Hole.inmates[i] then
			n += 1
		elseif not taken[i] then
			table.insert(free, i)
		end
	end
	return #free > 0 and pick(free) or nil, n
end

local function backOut(one, i) -- time's up
	local person = one.person
	openDoor(i, true)
	moving[one] = true
	task.wait(1)
	if person:alive() then
		person:stand()
		person:go(at(47.5, -74), 7)
	end
	openDoor(i, false)
	Hole.inmates[i] = nil
	if person:alive() then
		person:go(at(40, -62), 7)
		person:say(pick(L.Back))
		note("back " .. one.who.Name)
		for _, other in Jail.crowd do -- his people see him
			if other ~= one and other.group and other.group == one.group and not other.borrowed and other.person:alive()
				and (other.person.root.Position - person.root.Position).Magnitude < 45 then
				task.delay(1.6, function()
					if other.person:alive() and not other.borrowed then
						other.person:face(person.root.Position)
						other.person:say(pick(L.Welcome))
					end
				end)
				break
			end
		end
	end
	moving[one] = nil
	one.haul = nil
	if person:alive() then
		person.model:SetAttribute("Act", nil)
		person:hold(false)
		if Jail.shut() then
			Jail.put(one)
		end
	end
	Jail.giveBack(one)
end

local function haul(guard, one)
	local i = boxes()
	if not i or one.haul then
		return false
	end
	one.haul, guard.hauling, guard.busy = true, true, true
	Hole.inmates[i] = one
	local person = one.person
	local function drop()
		Hole.inmates[i] = nil
		one.haul, moving[one] = nil, nil
		if person:alive() then
			person.model:SetAttribute("Act", nil)
			person:hold(false)
		end
		Jail.giveBack(one)
	end
	task.spawn(function()
		local stop = os.clock() + 12
		while one.borrowed and os.clock() < stop do -- hands on his head till they let go of him
			task.wait(0.2)
		end
		if person:alive() and guard.person:alive() and not person.model:GetAttribute("Duel") then
			one.borrowed, one.until_ = true, os.clock() + 3600
			person:hold(true)
			local ok = Officers.reach(guard, function()
				return person:alive() and person.root.Position
			end, 10, 5, 10)
			if ok then
				guard.person:face(person.root.Position)
				guard.person:say(pick(L.Haul))
				person:stand()
				person.model:SetAttribute("Act", "Cuffed")
				note("haul " .. one.who.Name)
				task.wait(1.4)
				moving[one] = true
				person:hold(false)
				guard.person:hold(false)
				if rng:NextNumber() < 0.6 then
					person:say(pick(L.Hauled))
				end
				local goal = Jail.spotsOf("Hole")[i]
				local walking = true
				task.spawn(function() -- the CO right behind him
					while walking and guard.person:alive() and person:alive() do
						local way = person.root.Position - guard.person.root.Position
						if way.Magnitude > 3.5 then
							guard.person:go(person.root.Position - way.Unit * 2.4, way.Magnitude > 9 and 13 or 8.5)
						end
						task.wait(0.1)
					end
				end)
				person:go(at(47.5, -82), 7)
				openDoor(i, true)
				local inside = person:alive() and person:go(goal.Position, 7)
				walking = false
				if person:alive() then
					if not inside then
						person.trip += 1
						person.root.CFrame = goal * CFrame.new(0, person.model:GetAttribute("StandHeight") or 3, 0)
					end
					person.model:SetAttribute("Act", nil)
					person:hold(true)
					moving[one] = nil
					guard.person:hold(true)
					task.wait(0.8)
					openDoor(i, false)
					moving[guard] = true -- he still has to get back out
					note("boxed " .. one.who.Name)
					guard.person:hold(false)
					guard.person:go(at(47.5, -72), 8)
					moving[guard], guard.hauling, guard.busy = nil, nil, nil
					local done = os.clock() + rng:NextNumber(O.Box.Time[1], O.Box.Time[2])
					while os.clock() < done and person:alive() do
						task.wait(rng:NextNumber(12, 30))
						if person:alive() then
							person:say(pick(L.Boxed))
						end
					end
					backOut(one, i)
					return
				end
			end
		end
		drop()
		guard.hauling, guard.busy = nil, nil
	end)
	return true
end

-- The towers ------------------------------------------------------------------------------------------------
local fights = {} -- { at, warned, shots, next, position }
local function inYard(position)
	return position.Z > 3031 and position.Z < 3140 and math.abs(position.X) < 50
end

local function tower(position) -- the nearest one
	local best, far = nil, math.huge
	for _, one in Jail.crowd do
		if one.who.Post == "Tower" and one.person:alive() then
			local d = (one.person.root.Position - position).Magnitude
			if d < far then
				best, far = one, d
			end
		end
	end
	return best
end

local function arm(one)
	if not one.person.model:FindFirstChildOfClass("Tool") then
		local gun = Inventory.prop("Shotgun")
		if gun then
			gun.Parent = one.person.model
		end
	end
end

local function shoot(one, model, root)
	local T = O.Tower
	one.until_ = os.clock() + 4 -- (he looks where he shoots, not where his post does)
	one.person:face(root.Position)
	one.person.model:SetAttribute("Aiming", true)
	task.delay(3, function()
		if one.person:alive() and os.clock() > (one.until_ or 0) - 1.1 then
			one.person.model:SetAttribute("Aiming", nil)
		end
	end)
	task.wait(0.3)
	if not root.Parent then
		return
	end
	local hit = rng:NextNumber() < T.Hit
	local to = hit and root.Position or root.Position + Vector3.new(rng:NextNumber(-3, 3), -3, rng:NextNumber(-3, 3))
	Remotes.ShotFx:FireAllClients(one.person.model, "Shotgun", { { P = to, N = Vector3.yAxis } })
	if not hit then
		return
	end
	local player = Players:GetPlayerFromCharacter(model)
	if player then
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		model:SetAttribute("Fists", nil)
		if humanoid and humanoid.Health > T.Floor then
			humanoid.Health = math.max(humanoid.Health - T.Damage, T.Floor)
		end
		Police.stun(player, T.Down)
		Remotes.notify(player, L.Rubber)
	else
		for _, other in Jail.crowd do
			if other.person.model == model then
				other.stop = true
				model:SetAttribute("Fists", nil)
				other.person:say(pick(L.Hurt))
				other.person:knock(T.Down)
			end
		end
	end
	note("rubber " .. (player and "player" or "inmate"))
end

local function towers()
	local T = O.Tower
	local now = os.clock()
	for model, root in Officers.swinging(inYard) do
		local f
		for _, fight in fights do
			if (fight.position - root.Position).Magnitude < T.Reach then
				f = fight
			end
		end
		if not f then
			f = { at = now, shots = 0, next = 0, position = root.Position }
			table.insert(fights, f)
			local one = tower(root.Position)
			if one then
				note("tower yells")
				one.until_ = now + 8
				one.person:face(root.Position)
				one.person:say(pick(L.Tower))
				one.person.model:SetAttribute("Aiming", true)
				Remotes.WorldSound:FireAllClients("Radio", one.person.root.Position)
			end
		end
		f.seen, f.position = now, root.Position
		local player = Players:GetPlayerFromCharacter(model)
		if player and not f[player] then
			f[player] = true
			Remotes.notify(player, L.TowerYou)
		end
		if now - f.at > T.Warn and now > f.next and f.shots < T.Shots then
			local one = tower(root.Position)
			if one then
				f.shots += 1
				f.next = now + rng:NextNumber(T.Gap[1], T.Gap[2])
				task.spawn(shoot, one, model, root)
			end
		end
	end
	for i = #fights, 1, -1 do
		if now - (fights[i].seen or fights[i].at) > 8 then
			table.remove(fights, i)
		end
	end
	for _, one in Jail.crowd do
		if one.who.Post == "Tower" and one.person:alive() then
			arm(one)
			if #fights == 0 and one.person.model:GetAttribute("Aiming") and os.clock() > (one.until_ or 0) then
				one.person.model:SetAttribute("Aiming", nil)
			end
		end
	end
end

-- Test hooks
Rules.take = haul -- (guard, one)
function Rules.haul(near) -- the nearest inmate to a position gets walked to the hole
	local one = Jail.borrow(near)
	local guard = one and Officers.nearest(near)
	if guard then
		Jail.giveBack(one)
		return haul(guard, one)
	end
	return false
end
function Rules.state()
	local list = {}
	for i, one in Hole.inmates do
		table.insert(list, i .. "=" .. one.who.Name)
	end
	return table.concat(log, "; ") .. " | boxes " .. table.concat(list, ",")
end

function Rules.init()
	local jail = workspace.City:FindFirstChild("Jail")
	local bars = jail and jail:FindFirstChild("HoleGate", true)
	if bars then
		for _, m in jail:GetDescendants() do
			if m:IsA("Model") and m.Name == "HoleGate" then
				gate = { model = m, block = m:FindFirstChild("Block"), at = m:GetPivot(), open = false }
			end
		end
	end
	local row = jail and jail:FindFirstChild("Hole")
	for _, door in row and row:GetChildren() or {} do
		if door.Name == "HoleDoor" then
			local d = { door = door, open = false, parts = { [door] = door.CFrame } }
			for _, p in row:GetChildren() do -- the slot, the little window and the number ride on it
				if p:IsA("BasePart") and p ~= door and p.Size.X <= 1.6 and math.abs(p.Position.X - door.Position.X) < 1.4 and math.abs(p.Position.Z - door.Position.Z) < 0.45 and p.Position.Y < 7.4 then
					d.parts[p] = p.CFrame
				end
			end
			doors[door:GetAttribute("Cell")] = d
		end
	end
	Hole.walk = walk
	Officers.onBreak = function(guard, caught)
		local _, n = boxes()
		for _, one in caught do
			one.strikes = (one.strikes or 0) + 1
			if not guard.hauling and not one.haul and n < O.Box.Most and (one.strikes > 1 or rng:NextNumber() < O.Box.Chance) then
				haul(guard, one)
				return
			end
		end
	end
	task.spawn(function()
		while true do
			task.wait(0.3)
			places()
			gates()
			towers()
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		out[player] = nil
	end)
end

return Rules
