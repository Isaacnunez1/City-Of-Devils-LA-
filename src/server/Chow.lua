--[[
	Chow: a meal in County (County.Chow is the data; the hall is JailBuilder J.chow).
	- Inmates line up along the counter, get a tray one by one, carry it to their own group's two
	  tables, sit, eat, talk, and stay put till the schedule moves on. Server.Jail's live() hands each
	  of them over with Jail.chow(one).
	- You take a tray anywhere along the counter (parts TrayLine) and eat it sitting down, at any
	  stool. Cutting in front of people gets you yelled at. With a tray in your hands, a click throws it
	  (Remotes.Yard "tray").
	- Somebody else's table: they tell you once, then they stand up, then it's hands, or a blade.
	- A food fight starts now and then, or when you throw a tray at somebody. The COs end it.
	Player attribute Tray = a tray in your hands; character attribute Tray the same, for Client.Yard.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local County = require(ReplicatedStorage.Shared.County)
local Block = require(script.Parent.Block)
local Brawl = require(script.Parent.Brawl)
local Dialog = require(script.Parent.Dialog)
local Jail = require(script.Parent.Jail)
local Needs = require(script.Parent.Needs)
local Remotes = require(script.Parent.Remotes)
local Trouble = require(script.Parent.Trouble)
local Use = require(script.Parent.Use)

local C = County.Chow
local L = C.Lines
local G = County.Inside.Groups

local Chow = {}

local rng = Random.new()
local meal = 0 -- which meal this is
local line = {} -- the inmates waiting, first one first
local nextServe = 0
local trays = {} -- [model] = the tray they're holding, or that's in front of them
local fed = {} -- [player] = the meal they last ate
local eating = {} -- [player] = true
local squatting = {} -- [player] = { table, at, step } sitting where they shouldn't
local fight = 0 -- os.clock() the food fight ends
local fightDue = math.huge -- when one starts by itself this meal

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

-- The tray -----------------------------------------------------------------------------------------
local FOOD = { Color3.fromRGB(150, 106, 62), Color3.fromRGB(206, 192, 152), Color3.fromRGB(104, 124, 62), Color3.fromRGB(196, 148, 70) }

local function piece(tray, size, at, color, round)
	local p = Instance.new("Part")
	p.Size, p.Color, p.Material = size, color, Enum.Material.SmoothPlastic
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	if round then
		p.Shape = Enum.PartType.Cylinder
	end
	p.CFrame = tray.CFrame * at
	p.Name = "Food"
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = tray, p
	weld.Parent = p
	p.Parent = tray
	return p
end

local function newTray()
	local tray = Instance.new("Part")
	tray.Name, tray.Size, tray.Color, tray.Material = "ChowTray", Vector3.new(1.75, 0.1, 1.25), Color3.fromRGB(166, 146, 106), Enum.Material.SmoothPlastic
	tray.CanCollide, tray.CanQuery, tray.CanTouch, tray.Massless = false, false, false, true
	for _, rim in { { 1.75, 0.07, 0, 0.6 }, { 1.75, 0.07, 0, -0.6 }, { 0.07, 1.25, 0.85, 0 }, { 0.07, 1.25, -0.85, 0 } } do
		piece(tray, Vector3.new(rim[1], 0.16, rim[2]), CFrame.new(rim[3], 0.06, rim[4]), Color3.fromRGB(146, 126, 90)).Name = "Rim"
	end
	piece(tray, Vector3.new(0.7, 0.16, 0.5), CFrame.new(-0.42, 0.1, -0.24), FOOD[1])
	piece(tray, Vector3.new(0.62, 0.14, 0.5), CFrame.new(0.36, 0.1, -0.24), FOOD[2])
	piece(tray, Vector3.new(0.5, 0.14, 0.4), CFrame.new(-0.48, 0.1, 0.32), FOOD[3])
	piece(tray, Vector3.new(0.34, 0.2, 0.34), CFrame.new(0.06, 0.12, 0.34), FOOD[4])
	piece(tray, Vector3.new(0.5, 0.34, 0.34), CFrame.new(0.55, 0.28, 0.32) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(196, 200, 196), true) -- a plastic cup
	return tray
end

local function drop(model) -- whatever tray they have is gone
	local tray = trays[model]
	trays[model] = nil
	if tray then
		tray:Destroy()
	end
	local player = Players:GetPlayerFromCharacter(model)
	if player then
		player:SetAttribute("Tray", nil)
	end
	if model.Parent then
		model:SetAttribute("Tray", nil)
		local act = model:GetAttribute("Act")
		if act == "Carry" or act == "Eat" then
			model:SetAttribute("Act", nil)
		end
	end
end

local function hand(model)
	drop(model)
	local torso = model:FindFirstChild("UpperTorso")
	if not torso then
		return
	end
	local tray = newTray()
	tray.CFrame = torso.CFrame * CFrame.new(0, -0.32, -1.55)
	local weld = Instance.new("WeldConstraint")
	weld.Name = "Held"
	weld.Part0, weld.Part1 = torso, tray
	weld.Parent = tray
	tray.Parent = model
	trays[model] = tray
	model:SetAttribute("Act", "Carry")
	model:SetAttribute("Tray", true)
	local player = Players:GetPlayerFromCharacter(model)
	if player then
		player:SetAttribute("Tray", true)
	end
end

local function setDown(model, cf) -- onto the table
	local tray = trays[model]
	if not tray then
		return
	end
	local held = tray:FindFirstChild("Held")
	if held then
		held:Destroy()
	end
	tray.Anchored = true
	tray.CFrame = cf
	model:SetAttribute("Tray", nil)
	model:SetAttribute("Act", "Eat")
	local player = Players:GetPlayerFromCharacter(model)
	if player then
		player:SetAttribute("Tray", nil)
	end
end

local function clean(model) -- nothing left on it
	local tray = trays[model]
	for _, p in tray and tray:GetChildren() or {} do
		if p.Name == "Food" and p.Shape ~= Enum.PartType.Cylinder then
			p.Transparency = 1
		end
	end
end

local function spotOn(s) -- where a tray goes for somebody sitting there
	local look = s.look * Vector3.new(1, 0, 1)
	local at = Vector3.new(s.seat.X, s.pos.Y + 3.2, s.seat.Z) + look.Unit * 1.95
	return CFrame.lookAlong(at, look)
end

-- In line --------------------------------------------------------------------------------------------
local function place(index) -- where the index-th person in line stands
	local path = C.Line
	local left = (index - 1) * C.Gap
	for i = 2, #path do
		local a, b = Vector3.new(path[i - 1][1], 0, 3000 + path[i - 1][2]), Vector3.new(path[i][1], 0, 3000 + path[i][2])
		local long = (b - a).Magnitude
		if left <= long or i == #path then
			return a + (b - a).Unit * left, a
		end
		left -= long
	end
	return Vector3.new(path[1][1], 0, 3000 + path[1][2])
end

local function unline(one)
	local at = table.find(line, one)
	if at then
		table.remove(line, at)
	end
end

local function here() -- it's chow right now
	return Jail.now() == "Chow"
end

local function step(one, goal, speed) -- a few feet: no need to find a way there
	one.person.humanoid.WalkSpeed = speed
	one.person.humanoid:MoveTo(goal)
end

local function seatFor(one) -- a stool at their group's tables, next to their own people first
	local mine = Jail.tableOf(one.who.Key)
	local best, score
	for part, s in Jail.seats("Chow") do
		local t = part:GetAttribute("Table") or 0
		if not s.user and (mine ~= 0 and t == mine or mine == 0 and not Jail.claimed(t)) then
			local v = rng:NextNumber()
			for other, o in Jail.seats("Chow") do
				if other ~= part and o.user and (other.Position - part.Position).Magnitude < 7.5 then
					v += 1
				end
			end
			if not score or v > score then
				best, score = part, v
			end
		end
	end
	return best and Jail.seats("Chow")[best]
end

-- One inmate's whole meal. Returns when the schedule moves on, or somebody pulls them into something.
Jail.chow = function(one)
	local person, mine = one.person, meal
	local model = person.model
	local function on()
		return here() and meal == mine and person:alive() and not one.borrowed
	end
	if one.ate ~= mine then
		one.slow = one.slow ~= nil and one.slow or rng:NextNumber(0, 5)
		local start = os.clock()
		while on() and os.clock() - start < one.slow do
			task.wait(0.5)
		end
		one.slow = nil
		if not on() then
			return
		end
		person:go(Vector3.new(C.Door[1], 0, 3000 + C.Door[2]) + Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)), 11)
		if not on() then
			return
		end
		table.insert(line, one)
		local long = os.clock()
		while on() do
			local at = table.find(line, one)
			if not at then
				break
			end
			local goal, front = place(at)
			local off = ((person.root.Position - goal) * Vector3.new(1, 0, 1)).Magnitude
			if off > 14 then
				person:go(goal, 10)
			elseif off > 0.9 then
				step(one, goal, 7)
			elseif at > 1 then
				person:face(front == goal and goal + Vector3.new(0, 0, -5) or front)
			end
			if at == 1 and off < 2.2 and os.clock() >= nextServe then
				break
			end
			if os.clock() - long > 70 then -- something's blocking them: they go without
				break
			end
			task.wait(0.25)
		end
		unline(one)
		if not on() then
			return
		end
		nextServe = os.clock() + C.Serve
		person:face(person.root.Position + Vector3.new(-5, 0, 0))
		hand(model)
		Remotes.WorldSound:FireAllClients("HitMetal", person.root.Position)
		one.ate = mine
		step(one, Vector3.new(C.Line[1][1], 0, 3000 + C.Line[1][2] - 9), 6) -- slide it down the rail
		task.wait(1.4)
	end
	local s = on() and seatFor(one)
	if not s then
		task.wait(1)
		return
	end
	local me = { there = false, one = one }
	s.user = me
	if trays[model] then
		model:SetAttribute("Act", "Carry")
	end
	local there = person:go(s.pos, 6)
	if on() and not there then -- wedged behind somebody: once more
		there = person:go(s.pos, 6)
	end
	if on() and s.user == me and ((person.root.Position - s.pos) * Vector3.new(1, 0, 1)).Magnitude < 6 then
		me.there = true
		person:sit(CFrame.lookAlong(Vector3.new(s.seat.X, s.pos.Y + Config.SeatHeight, s.seat.Z), s.look))
		one.eats = true -- (Server.Block leaves them at the table)
		local done = os.clock() + rng:NextNumber(C.Eats[1], C.Eats[2])
		if trays[model] then
			setDown(model, spotOn(s))
		end
		while on() and not one.stop and not me.done do
			if os.clock() > done and model:GetAttribute("Act") == "Eat" then
				model:SetAttribute("Act", nil)
				clean(model)
			end
			task.wait(0.5)
		end
		one.eats = nil
	end
	if s.user == me then
		s.user = nil
	end
	drop(model)
	if person:alive() and not one.borrowed then
		person:stand()
	end
	task.wait(rng:NextNumber(0, 2))
end

-- Around the tables ----------------------------------------------------------------------------------
local function seated(filter)
	local list = {}
	for _, one in Jail.crowd do
		if one.eats and not one.borrowed and one.person:alive() and (not filter or filter(one)) then
			table.insert(list, one)
		end
	end
	return list
end

local talking = {} -- [group] = true
local function tableTalk() -- two at the same table, without getting up
	local near
	for _, player in Players:GetPlayers() do
		local root = Jail.inside(player) and rootOf(player)
		near = near or root and root.Position.X < -50 and root.Position
	end
	if not near then
		return
	end
	local a = seated(function(one)
		return one.group and not talking[one.group]
	end)
	a = #a > 0 and pick(a)
	local b = a and seated(function(one)
		return one ~= a and one.group == a.group
	end)
	b = b and #b > 0 and pick(b)
	if not b then
		return
	end
	talking[a.group] = true
	for i, text in pick(rng:NextNumber() < 0.5 and L.Talk or County.Block.Chat) do
		local who, to = i % 2 == 1 and a or b, i % 2 == 1 and b or a
		if not who.eats or not to.eats then
			break
		end
		local was = who.person.model:GetAttribute("Act")
		who.person.model:SetAttribute("Act", "Talk")
		who.person:say(text)
		task.wait(1.6 + #text * 0.035)
		if who.eats then
			who.person.model:SetAttribute("Act", was)
		end
	end
	talking[a.group] = nil
end

-- A lump of it through the air.
local function lob(from, target, whole)
	local root = target and target:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local goal = root.Position + Vector3.new(rng:NextNumber(-0.7, 0.7), rng:NextNumber(0, 1.6), rng:NextNumber(-0.7, 0.7))
	local t = math.clamp((goal - from).Magnitude / 34, 0.3, 1.1)
	local ball = whole or Instance.new("Part")
	if not whole then
		ball.Shape, ball.Size, ball.Color, ball.Material = Enum.PartType.Ball, Vector3.one * rng:NextNumber(0.35, 0.6), pick(FOOD), Enum.Material.Sand
	end
	ball.Anchored, ball.CanCollide, ball.CanQuery, ball.CanTouch = false, false, false, false
	ball.Position = from
	ball.Parent = workspace
	ball:SetNetworkOwner(nil)
	ball.AssemblyLinearVelocity = (goal - from) / t + Vector3.yAxis * workspace.Gravity * t / 2
	ball.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-9, 9), 0, rng:NextNumber(-9, 9))
	Debris:AddItem(ball, t + 0.02)
	task.delay(t, function()
		if not root.Parent then
			return
		end
		Remotes.WorldSound:FireAllClients("Splat", goal)
		local torso = target:FindFirstChild("UpperTorso")
		if torso then -- it stays on them a while
			local mess = Instance.new("Part")
			mess.Name, mess.Shape, mess.Size = "FoodOnYou", Enum.PartType.Ball, Vector3.one * rng:NextNumber(0.3, 0.55)
			mess.Color, mess.Material = whole and FOOD[1] or ball.Color, Enum.Material.Sand
			mess.CanCollide, mess.CanQuery, mess.CanTouch, mess.Massless = false, false, false, true
			local way = (from - torso.Position) * Vector3.new(1, 0, 1)
			mess.Position = torso.Position + way.Unit * 0.72 + Vector3.new(0, rng:NextNumber(-0.5, 0.6), 0)
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = torso, mess
			weld.Parent = mess
			mess.Parent = target
			Debris:AddItem(mess, 25)
		end
	end)
end

local function foodFight(by)
	if os.clock() < fight or not here() or Trouble.busy() or Jail.locked() then
		return
	end
	local crew = seated()
	if #crew < 4 then
		return
	end
	fight = os.clock() + C.Fight.Seconds
	fightDue = math.huge
	local first = by or pick(crew)
	first.person:say(pick(L.FoodFight))
	for _, one in crew do
		task.spawn(function()
			task.wait(rng:NextNumber(0.4, 2.2))
			if one.borrowed or not one.person:alive() then
				return
			end
			Trouble.hold(one) -- on their feet
			drop(one.person.model)
			one.stop = nil
			while os.clock() < fight and one.person:alive() and not one.stop and one.person.model:GetAttribute("Act") ~= "HandsUp" do
				local at, far = nil, 30
				local list = {}
				for _, other in Jail.crowd do
					if other ~= one and not other.post and other.person:alive() and (other.group ~= one.group or rng:NextNumber() < 0.1)
						and (other.person.root.Position - one.person.root.Position).Magnitude < far then
						table.insert(list, other.person.model)
					end
				end
				for _, player in Players:GetPlayers() do
					local root = rootOf(player)
					if root and Jail.inside(player) and not Jail.exempt(player) and (root.Position - one.person.root.Position).Magnitude < far then
						table.insert(list, player.Character)
					end
				end
				at = #list > 0 and pick(list)
				if at then
					one.person:face(at:GetPivot().Position)
					one.person.model:SetAttribute("Act", "Swing")
					task.wait(0.25)
					if one.person:alive() then
						lob(one.person.root.Position + Vector3.new(0, 1.2, 0) + one.person.root.CFrame.LookVector, at)
					end
					if rng:NextNumber() < 0.12 then
						one.person:say(pick(L.Throw))
					end
				end
				task.wait(0.3)
				if one.person.model:GetAttribute("Act") == "Swing" then
					one.person.model:SetAttribute("Act", nil)
				end
				task.wait(rng:NextNumber(0.5, 1.7))
			end
			if one.person:alive() and one.person.model:GetAttribute("Act") ~= "HandsUp" then
				one.person.model:SetAttribute("Act", nil)
			end
			Trouble.release(one)
		end)
	end
	task.delay(4, function()
		local guard = Jail.nearestGuard(Vector3.new(-62, 3, 2940))
		if guard then
			Remotes.WorldSound:FireAllClients("JailAlarm", guard.person.root.Position)
			guard.person:say(pick(L.Order))
		end
	end)
	task.delay(C.Fight.Seconds + 1, function()
		if rng:NextNumber() < C.Fight.Lock and here() and not Jail.locked() then
			local guard = Jail.nearestGuard(Vector3.new(-62, 3, 2940))
			if guard then
				guard.person:say(L.Done)
			end
			Trouble.lock()
		end
	end)
end

-- You --------------------------------------------------------------------------------------------------
local function take(player, part)
	local say = Jail.speaker("Lou", player)
	if not here() then
		say(pick(C.Closed))
	elseif fed[player] == meal or player:GetAttribute("Tray") then
		say(pick(C.Again))
	else
		fed[player] = meal
		local character = player.Character
		character:SetAttribute("Fists", nil)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		humanoid:UnequipTools()
		hand(character)
		Remotes.WorldSound:FireAllClients("HitMetal", part.Position)
		say(pick(C.Menu))
		if #line >= 3 then -- you walked right past all of them
			local one = line[math.min(2, #line)]
			one.person:face(character:GetPivot().Position)
			one.person:say(pick(L.Cut))
		end
		Remotes.notify(player, L.Sit)
	end
end

local function eat(player, seat)
	local s
	for part, entry in Jail.seats("Chow") do
		if ((part.Position - seat.Position) * Vector3.new(1, 0, 1)).Magnitude < 1.5 then
			s = entry
		end
	end
	if not s then
		return
	end
	eating[player] = true
	local character = player.Character
	setDown(character, spotOn(s))
	local start = os.clock()
	while os.clock() - start < C.Seconds and seat.Occupant and seat.Occupant.Parent == character do
		task.wait(0.25)
	end
	local share = math.clamp((os.clock() - start) / C.Seconds, 0, 1)
	eating[player] = nil
	if player.Parent and Jail.inside(player) then
		Needs.feed(player, math.floor(C.Food * share), math.floor(C.Water * share))
	end
	clean(character)
	if character.Parent and character:GetAttribute("Act") == "Eat" then
		character:SetAttribute("Act", nil)
	end
	local tray = trays[character]
	task.delay(12, function()
		if trays[character] == tray then
			drop(character)
		end
	end)
end

-- You throw it: at whoever you're facing.
local function throw(player)
	local character = player.Character
	local root = rootOf(player)
	local tray = character and trays[character]
	if not root or not tray or not player:GetAttribute("Tray") then
		return
	end
	local best, score = nil, 0.8
	for _, one in Jail.crowd do
		local way = (one.person.root.Position - root.Position) * Vector3.new(1, 0, 1)
		local dot = way.Magnitude < 32 and way.Magnitude > 0.5 and way.Unit:Dot(root.CFrame.LookVector) or 0
		if one.person:alive() and dot > score then
			best, score = one, dot
		end
	end
	trays[character] = nil
	drop(character)
	local from = root.Position + Vector3.new(0, 1.2, 0) + root.CFrame.LookVector * 1.4
	Remotes.WorldSound:FireAllClients("Whoosh", from)
	tray.Parent = nil
	if tray:FindFirstChild("Held") then
		tray.Held:Destroy()
	end
	if not best then
		tray.Anchored, tray.CanCollide = false, true
		tray.CFrame = CFrame.new(from)
		tray.Parent = workspace
		tray.AssemblyLinearVelocity = root.CFrame.LookVector * 34 + Vector3.yAxis * 18
		Debris:AddItem(tray, 12)
		return
	end
	lob(from, best.person.model, tray)
	task.wait(1)
	if not best.person:alive() then
		return
	end
	if best.guard then
		Jail.onStruck(best, player)
	elseif here() and not best.post and rng:NextNumber() < C.Fight.Start and best.eats then
		foodFight(best)
	elseif best.post then
		best.person:say(pick(L.Hit))
	else
		best.person:say(pick(L.Hit))
		Jail.onStruck(best, player)
	end
end
Chow.throw = throw

-- Somebody else's table. They say it, they stand up, and then it isn't words.
local function wrongTable(player, index)
	local gk
	for key, g in G do
		if g.Table == index then
			gk = key
		end
	end
	if not gk or gk == player:GetAttribute("InsideGroup") then
		return
	end
	local q = { table = index, group = gk }
	squatting[player] = q
	local function still()
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local seat = humanoid and humanoid.SeatPart
		return squatting[player] == q and player.Parent and Jail.inside(player) and seat and seat:GetAttribute("Table") == index
			and not player:GetAttribute("Protected") and not Trouble.busy() and not Jail.locked()
	end
	task.wait(1.5)
	local function theirs()
		local root = rootOf(player)
		local list = {}
		for _, one in Jail.crowd do
			if one.group == gk and Trouble.free(one) and root and (one.person.root.Position - root.Position).Magnitude < 60 then
				table.insert(list, one)
			end
		end
		table.sort(list, function(a, b)
			return (a.person.root.Position - root.Position).Magnitude < (b.person.root.Position - root.Position).Magnitude
		end)
		return list
	end
	local list = theirs()
	if not still() or #list == 0 then
		return
	end
	list[1].person:say(pick(L.Seat[1]):format(G[gk].Name))
	Jail.respect(player, -County.Inside.Lose.Table, "a table")
	Remotes.notify(player, L.SeatNote:format(G[gk].Name))
	task.wait(C.Seat[1])
	if not still() then
		list[1].person:say(pick(L.SeatGood))
		return
	end
	list = theirs()
	local crew = { list[1], list[2] }
	for i, one in crew do -- on their feet, one on each side of you
		Trouble.hold(one)
		drop(one.person.model)
		one.stop = nil
		task.spawn(function()
			local root = rootOf(player)
			if root then
				one.person:go((root.CFrame * CFrame.new(i == 1 and 2.6 or -2.6, 0, 2.2)).Position, 9)
				one.person:face(root.Position)
				one.person.model:SetAttribute("Act", "Point")
			end
		end)
	end
	task.wait(1.6)
	if crew[1] then
		crew[1].person:say(pick(L.Seat[2]))
	end
	task.wait(C.Seat[2])
	local stays = still()
	for _, one in crew do
		one.person.model:SetAttribute("Act", nil)
		Trouble.release(one)
	end
	if not stays then
		if crew[1] then
			crew[1].person:say(pick(L.SeatGood))
		end
		return
	end
	local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
	humanoid.Sit = false
	drop(player.Character)
	Dialog.close(player)
	if rng:NextNumber() < C.Seat.Blade and Trouble.stab(player, gk) then
		return
	end
	if #crew > 0 then
		Block.jump(player, crew, pick(L.Seat[3]))
	end
end

-- -------------------------------------------------------------------------------------------------------
function Chow.state()
	local n = { line = #line, seated = #seated(), trays = 0, meal = meal, fight = fight > os.clock() }
	for _ in trays do
		n.trays += 1
	end
	return n
end
Chow.foodFight = function() -- test hook
	foodFight()
end

function Chow.init()
	local jail = workspace.City:WaitForChild("Jail", 10)
	local hall = jail and jail:FindFirstChild("Chow")
	if not hall then
		return
	end
	for _, part in hall:GetDescendants() do
		if part.Name == "TrayLine" then
			local prompt = Use.prompt(part, "Take a tray", "Chow")
			prompt.MaxActivationDistance = 6
			Use.on(prompt, part, function(player)
				if Jail.inside(player) then
					take(player, part)
				end
			end)
		end
	end
	local before = Jail.onPhase
	Jail.onPhase = function(now, was)
		if before then
			task.spawn(before, now, was)
		end
		table.clear(line)
		if now == "Chow" then
			meal += 1
			fightDue = rng:NextNumber() < C.Fight.Chance and os.clock() + rng:NextNumber(45, 80) or math.huge
		else
			fight = 0
			for model in table.clone(trays) do
				drop(model)
			end
		end
	end
	task.spawn(function()
		local talkAt = 0
		while true do
			task.wait(0.3)
			for model in trays do
				if not model.Parent then
					drop(model)
				end
			end
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				local seat = humanoid and humanoid.SeatPart
				local index = seat and seat.Name == "SitHere" and seat:GetAttribute("Table")
				if player:GetAttribute("Tray") and (not Jail.inside(player) or player:GetAttribute("Downed") or player:GetAttribute("KnockedOut") or player:GetAttribute("InHole")) then
					drop(character)
				elseif player:GetAttribute("Tray") and index and not eating[player] then
					task.spawn(eat, player, seat)
				end
				if index and here() and Jail.inside(player) then
					if not squatting[player] then
						squatting[player] = {}
						task.spawn(wrongTable, player, index)
					end
				else
					squatting[player] = nil
				end
			end
			if here() then
				if os.clock() > talkAt then
					talkAt = os.clock() + rng:NextNumber(2.5, 5)
					task.spawn(tableTalk)
				end
				if os.clock() > fightDue then
					fightDue = math.huge
					foodFight()
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		fed[player], eating[player], squatting[player] = nil, nil, nil
	end)
end

return Chow
