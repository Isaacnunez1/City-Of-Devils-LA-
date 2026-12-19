--[[
	Block: what the people inside get up to (County.Block is the data). Server.Jail walks them through
	the day; this is everything in between. Near any player, every few seconds, something happens:
	- two people talking, with their hands; two people from different tables arguing, and sometimes
	  swinging (the COs come: Server.Officers); push-ups; shouting through the bars after lights out.
	- somebody from another table looking you up and down, stepping to you ("Where you from?", answered in
	  the talk box), or jumping you, alone or two at a time. If you're somebody, one might have a blade.
	- war: two tables that are at it right now (Jail.war), a different pair every few minutes. Their fights
	  build the tension that sets off a riot (Server.Trouble).
	- your own people: they see you in a fight, they come (more surely the higher you are in the group),
	  and one can walk with you (Jail.walkWith). The shot-caller sends people (Jail.send).
	Hitting an inmate: he fights back, and his table may join (Jail.onStruck).
	Nobody touches a player who's protected, down, in the hole, at a visit or in booking.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local County = require(ReplicatedStorage.Shared.County)
local Brawl = require(script.Parent.Brawl)
local Dialog = require(script.Parent.Dialog)
local Jail = require(script.Parent.Jail)
local Remotes = require(script.Parent.Remotes)
local Trouble = require(script.Parent.Trouble)

local B = County.Block
local G = County.Inside.Groups

local Block = {}

local rng = Random.new()
local war -- { a, b, till }
local nextPress, nextJump, since = {}, {}, {} -- [player]
local last = {} -- what happened lately, for tests
local KEYS = {}
for gk in G do
	table.insert(KEYS, gk)
end
table.sort(KEYS)

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function upper(text)
	return text:sub(1, 1):upper() .. text:sub(2)
end

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function note(what)
	table.insert(last, 1, what)
	last[25] = nil
end

local function touchable(player)
	return Jail.inside(player) and rootOf(player) and not Jail.exempt(player) and not player:GetAttribute("Protected") and not player:GetAttribute("KnockedOut")
		and not player:GetAttribute("Stunned") and not player:GetAttribute("Sleeping") and not player:GetAttribute("Cuffed")
end

local function free(one) -- nobody's using them, and they aren't in the middle of talking to a player
	return Trouble.free(one) and not (one.until_ and os.clock() < one.until_) and not one.person.model:GetAttribute("Lying")
end

local function people(near, range, test, eaters) -- inmates with a table, nearest first (eaters = the ones sitting at chow too)
	local list = {}
	for _, one in Jail.crowd do
		if free(one) and one.group and (eaters or not one.eats) and math.abs(one.person.root.Position.Y - near.Y) < 7 and (one.person.root.Position - near).Magnitude < range and (not test or test(one)) then
			table.insert(list, one)
		end
	end
	table.sort(list, function(a, b)
		return (a.person.root.Position - near).Magnitude < (b.person.root.Position - near).Magnitude
	end)
	return list
end

local function enemyOf(group) -- who a table's at war with right now
	return war and (war[1] == group and war[2] or war[2] == group and war[1]) or nil
end

local function atWar(a, b)
	return a ~= nil and b ~= nil and enemyOf(a) == b
end
Jail.atWar = atWar
Jail.war = function()
	return war
end

local function declare(a, b) -- a new pair that can't stand each other
	if not a then
		a = pick(KEYS)
		repeat
			b = pick(KEYS)
		until b ~= a
	end
	war = { a, b, os.clock() + rng:NextNumber(B.War[1], B.War[2]) }
	for _, player in Players:GetPlayers() do
		if Jail.inside(player) and not Jail.exempt(player) then
			local enemy = enemyOf(player:GetAttribute("InsideGroup"))
			Remotes.notify(player, enemy and B.WarYours:format(G[enemy].Name) or B.WarNews:format(G[a].Name, G[b].Name))
		end
	end
end

-- Walks them up to somebody, however they move. False if it fell through.
local function approach(one, where, close, speed, seconds)
	local stop = os.clock() + (seconds or 12)
	while os.clock() < stop and one.person:alive() and not one.person.humanoid.PlatformStand and not one.stop do
		local goal = where()
		if not goal then
			return false
		end
		local way = (one.person.root.Position - goal) * Vector3.new(1, 0, 1)
		if way.Magnitude < close and math.abs(one.person.root.Position.Y - goal.Y) < 7 then
			return true
		end
		one.person:hold(false)
		one.person:go(goal + (way.Magnitude > 0.1 and way.Unit or Vector3.xAxis) * (close * 0.65), speed)
		task.wait()
	end
	return false
end

-- Two people face to face, taking turns. False if somebody broke it up.
local function exchange(a, b, lines, talking, listening, gap)
	for i, line in lines do
		local who, other = i % 2 == 1 and a or b, i % 2 == 1 and b or a
		if not who.person:alive() or not other.person:alive() or a.stop or b.stop then
			return false
		end
		who.person:face(other.person.root.Position)
		other.person:face(who.person.root.Position)
		who.person.model:SetAttribute("Act", talking)
		other.person.model:SetAttribute("Act", listening)
		who.person:say(line)
		task.wait(gap + #line * 0.035)
	end
	return true
end

local function together(a, b, close, speed)
	Trouble.hold(a)
	Trouble.hold(b)
	a.stop, b.stop = nil, nil
	b.person:hold(true)
	local ok = approach(a, function()
		return b.person:alive() and b.person.root.Position
	end, close, speed)
	a.person:hold(true)
	return ok
end

local function letGo(a, b)
	for _, one in { a, b } do
		if one.person:alive() then
			one.person.model:SetAttribute("Act", nil)
		end
		Trouble.release(one)
	end
end

-- The things that happen --------------------------------------------------------------------------------
local SCENES = {}

function SCENES.Chat(near)
	local list = people(near, B.Near)
	if #list < 2 then
		return
	end
	local a, b = pick(list), nil
	for _, one in list do
		if one ~= a and one.group == a.group then
			b = one
			break
		end
	end
	if not b then
		return
	end
	note("chat " .. a.who.Name .. "+" .. b.who.Name)
	local lines = pick(B.Chat)
	local enemy = enemyOf(a.group)
	if enemy and rng:NextNumber() < 0.5 then
		lines = table.clone(pick(B.War2))
		lines[1] = lines[1]:format(upper(G[enemy].Name))
	end
	if together(a, b, 4.5, 6) then
		exchange(a, b, lines, "Talk", nil, 1.5)
	end
	letGo(a, b)
end

function SCENES.Argue(near, eaters) -- eaters = people sitting at chow get up for it
	local list = people(near, B.Near, nil, eaters)
	local a, b
	for _ = 1, 8 do
		if #list < 2 or b then
			break
		end
		a = pick(list)
		for _, one in list do
			if atWar(one.group, a.group) then
				b = one
				break
			elseif one.group ~= a.group then
				b = b or one
			end
		end
	end
	if not b then
		return
	end
	note("argue " .. a.who.Name .. "/" .. b.who.Name)
	local said = together(a, b, 4, 8) and exchange(a, b, pick(B.Argue), "Point", "Arms", 1.1)
	if said and rng:NextNumber() < (atWar(a.group, b.group) and 0.85 or 0.5) and not Trouble.busy() and not Jail.locked() then
		note("scrap " .. a.who.Name .. "/" .. b.who.Name)
		a.person.model:SetAttribute("Act", nil)
		b.person.model:SetAttribute("Act", nil)
		Trouble.tense(a.group, b.group, County.Trouble.Riot.Add.Scrap)
		Trouble.scrap(a, b, os.clock() + B.Scrap)
		return
	end
	if said then
		a.person:say(pick(B.Cool))
	end
	letGo(a, b)
end

function SCENES.Pushups(near)
	local list = people(near, B.Near)
	local one = #list > 0 and pick(list)
	if not one then
		return
	end
	note("push-ups " .. one.who.Name)
	Trouble.hold(one)
	one.stop = nil
	local root = one.person.root
	local stand = root.CFrame
	local flat = CFrame.fromMatrix(one.person:feet() + Vector3.new(0, 1.15, 0), -stand.RightVector, stand.LookVector, Vector3.yAxis) -- face down
	one.person:lie(flat, stand)
	one.person.model:SetAttribute("Act", "PushUp")
	local n = rng:NextInteger(10, 18)
	for i = 1, n do
		for k = 1, 12 do
			if not one.person:alive() or one.stop or not one.person.sitting then
				break
			end
			root.CFrame = flat + Vector3.yAxis * (math.sin(k / 12 * math.pi) * 0.85)
			task.wait(0.09)
		end
		if one.stop or not one.person:alive() then
			break
		end
		if i == n - 3 then
			one.person:say(pick(B.Rest))
		end
	end
	one.person:stand()
	one.person.model:SetAttribute("Act", nil)
	Trouble.release(one)
end

-- Somebody from another table can't stop looking at you.
local function stare(player)
	local root = rootOf(player)
	local mine = player:GetAttribute("InsideGroup")
	local one = people(root.Position, 24, function(one)
		return one.group ~= mine
	end)[1]
	if not one then
		return
	end
	note("stare " .. one.who.Name)
	one.until_ = os.clock() + 6
	one.person:hold(true)
	one.person:face(root.Position)
	one.person.model:SetAttribute("Act", "Arms")
	local line = pick(B.Dog)
	one.person:say(line:format(line:find("from") and G[mine].Name or player.DisplayName))
	task.delay(6, function()
		if one.person:alive() and not one.borrowed then
			one.person.model:SetAttribute("Act", nil)
			one.person:hold(false)
		end
	end)
end

-- Your own people -------------------------------------------------------------------------------------------
local walking = {} -- [player] = { the ones walking with them }

-- Somebody's on you: one of yours takes him, or takes his friend.
local function backup(player, attackers)
	local root = rootOf(player)
	local mine = player:GetAttribute("InsideGroup")
	if not root or not mine then
		return
	end
	local rank = player:GetAttribute("InsideRank") or 1
	local helpers = {}
	for _, one in walking[player] or {} do
		if one.person:alive() and not one.fightingFor then
			table.insert(helpers, one)
		end
	end
	local escorts = #helpers
	if escorts == 0 and rng:NextNumber() > B.Back[rank] then
		return
	end
	for _, one in people(root.Position, 55, function(one)
		return one.group == mine
	end, true) do
		table.insert(helpers, one)
	end
	for i = 1, math.min(#helpers, #attackers, math.max(escorts, rank >= 3 and 2 or 1)) do
		local one, at = helpers[i], attackers[#attackers - i + 1]
		one.fightingFor = player
		one.stop = nil
		Trouble.hold(one)
		task.spawn(function()
			one.person:say(pick(B.Help))
			local ok = approach(one, function()
				return at.person:alive() and at.person.root.Position
			end, 4, 16, 8)
			if ok and at.person:alive() and not at.person.humanoid.PlatformStand then
				note("backup " .. one.who.Name)
				at.person.model:SetAttribute("Fists", nil) -- off you, onto him
				at.taken = true
				task.wait(0.6)
				Trouble.scrap(one, at, os.clock() + 12)
				at.taken = nil
			else
				Trouble.release(one)
			end
			one.fightingFor = nil
		end)
	end
end

-- One of them goes after you till it's settled, one way or another.
local function goAt(one, player, before)
	local ok = approach(one, function()
		local root = touchable(player) and rootOf(player)
		return root and root.Position
	end, 5, 13, 9)
	if ok and touchable(player) then
		before()
		Brawl.fight(one.person, player)
		local stop = os.clock() + 22
		while Brawl.busy(one.person) and os.clock() < stop do
			task.wait(0.4)
		end
	end
	while one.taken do -- one of yours has him now
		task.wait(0.5)
	end
	one.stop = nil
	Trouble.release(one)
end

-- They come at you: one, or two from two sides.
local function jump(player, list, line)
	local crew = { list[1], list[2] }
	for _, one in crew do
		Trouble.hold(one)
		one.stop = nil
	end
	note("jump " .. #crew .. " " .. crew[1].who.Name)
	nextJump[player] = os.clock() + rng:NextNumber(B.Jump[1], B.Jump[2])
	for i, one in crew do
		task.spawn(goAt, one, player, function()
			if i == 1 then
				local mine = player:GetAttribute("InsideGroup")
				one.person:say((line or pick(B.Jumps)):format(mine and G[mine].Name or "out there"))
				task.delay(1.2, backup, player, crew)
			end
		end)
	end
end

Block.jump = jump -- (Server.Chow: you wouldn't get up from their table)

-- "Where you from?"
local function press(player)
	local root = rootOf(player)
	local mine = player:GetAttribute("InsideGroup")
	if not root or not mine then
		return
	end
	local list = people(root.Position, 60, function(one)
		return one.group ~= mine and one.who.Key ~= G[one.group].Boss
	end)
	local one = list[1]
	for _, other in list do -- the table yours is at war with goes first
		if atWar(other.group, mine) then
			one = other
			break
		end
	end
	if not one then
		return
	end
	note("press " .. one.who.Name)
	Trouble.hold(one)
	one.stop = nil
	local ok = approach(one, function()
		local r = touchable(player) and rootOf(player)
		return r and r.Position
	end, 5, 7, 14)
	root = rootOf(player)
	if not ok or not root or not touchable(player) or Dialog.talking(player) then
		Trouble.release(one)
		return
	end
	one.person:hold(true)
	one.person:face(root.Position)
	one.person.model:SetAttribute("Act", "Point")
	local myName = G[mine].Name
	local line = pick(B.Step)
	if line:find("^Ey") then
		line = line:format(player.DisplayName)
	elseif line:find("%%s") then
		line = line:format(myName, myName)
	end
	local settled = false
	local function after(how)
		if settled then
			return
		end
		settled = true
		if not one.person:alive() then
			return
		end
		one.person.model:SetAttribute("Act", nil)
		local odds = how == "swing" and 1 or how == "claim" and (atWar(one.group, mine) and 0.65 or 0.4) or how == "walk" and 0.35 or 0.15
		if (player:GetAttribute("Respect") or 0) >= B.Easy and how ~= "swing" then
			odds *= 0.5
		end
		if touchable(player) and rng:NextNumber() < odds then
			jump(player, { one }, pick(B.Swings))
			return
		end
		one.person:say(pick(how == "claim" and B.Backs or B.Weak))
		if how == "claim" then
			Jail.respect(player, 1, "stood up")
		elseif how == "nothing" then
			Jail.respect(player, -1, "backed down")
		end
		Trouble.release(one)
	end
	Dialog.open(player, one.person.root, one.who.Name, line, {
		{ "claim", B.Answers.Claim:format(upper(myName)) },
		{ "nothing", B.Answers.Nothing },
		{ "swing", B.Answers.Swing },
	}, after, function()
		after("walk")
	end)
	task.delay(20, function()
		if not settled then
			Dialog.close(player)
			after("walk")
		end
	end)
end

-- You hit one of them.
local function struck(one, player)
	if not Trouble.free(one) or one.person.model:GetAttribute("Duel") then
		return -- already in it with somebody
	end
	note("struck " .. one.who.Name)
	local mine = player:GetAttribute("InsideGroup")
	local crew = { one }
	if one.group and one.group ~= mine and rng:NextNumber() < B.Join then
		local friend = people(one.person.root.Position, 40, function(other)
			return other.group == one.group and other ~= one
		end, true)[1]
		if friend then
			table.insert(crew, friend)
		end
	end
	for i, who in crew do
		Trouble.hold(who)
		who.stop = nil
		task.spawn(goAt, who, player, function()
			who.person:say(pick(i == 1 and B.Swings or B.Help))
		end)
	end
	if one.group ~= mine then
		task.delay(2, backup, player, crew)
	end
end

-- Somebody walking with you.
Jail.walkWith = function(player, one)
	local W = County.Inside.Walk
	local list = walking[player] or {}
	walking[player] = list
	if table.find(list, one) then
		return
	end
	table.insert(list, one)
	if #list > ((player:GetAttribute("InsideRank") or 1) >= 4 and 2 or 1) then
		list[1].walks = nil
	end
	one.walks = player
	Trouble.hold(one)
	local side = #list % 2 == 0 and -2.6 or 2.6
	task.spawn(function()
		local stop = os.clock() + W.Seconds
		while os.clock() < stop and one.walks == player and one.person:alive() and Jail.inside(player) and not Jail.exempt(player)
			and Jail.now() and County.Phases[Jail.now()].Where ~= "Cell" do
			local root = rootOf(player)
			if root and not one.fightingFor and not one.person.humanoid.PlatformStand then
				one.borrowed, one.until_ = true, os.clock() + 3600
				local spot = (root.CFrame * CFrame.new(side, 0, 3)).Position
				local away = (one.person.root.Position - spot).Magnitude
				if away > W.Near then
					one.person:hold(false)
					task.spawn(one.person.go, one.person, spot, away > 14 and 16 or 10)
				end
			end
			task.wait(0.6)
		end
		one.walks = nil
		local index = table.find(list, one)
		if index then
			table.remove(list, index)
		end
		if not one.fightingFor then
			Trouble.release(one)
		end
	end)
end

-- The shot-caller sends somebody at another table.
Jail.send = function(mine, theirs, one)
	task.spawn(function()
		one.until_ = nil
		local enemy = people(one.person.root.Position, 130, function(other)
			return other.group == theirs
		end)[1]
		if not enemy or not Trouble.free(one) then
			return
		end
		Trouble.tense(mine, theirs, County.Trouble.Riot.Add.Scrap)
		if together(one, enemy, 4, 13) then
			one.person:say(pick(B.Swings))
			Trouble.scrap(one, enemy, os.clock() + B.Scrap)
		else
			letGo(one, enemy)
		end
	end)
end

-- After lights out, through the bars.
local function bang(near)
	local list = {}
	for _, one in Jail.crowd do
		if one.bunk and one.person:alive() and (one.person.root.Position - near).Magnitude < 45 then
			table.insert(list, one)
		end
	end
	if #list > 0 then
		local one = pick(list)
		one.person:say(pick(B.Bang))
		Remotes.WorldSound:FireAllClients("HitMetal", one.person.root.Position)
	end
end

local function trouble(player, root) -- is it somebody's turn to come at this player? True if they did
	local now = os.clock()
	local mine = player:GetAttribute("InsideGroup")
	if not mine or not touchable(player) or Trouble.busy() or Jail.locked() or Dialog.talking(player) then
		return false
	end
	local enemy = enemyOf(mine)
	if now > nextJump[player] and not Jail.watching(player) then
		local list = people(root.Position, 45, function(one)
			return one.group ~= mine and one.who.Key ~= G[one.group].Boss and (not enemy or one.group == enemy)
		end)
		if #list > 0 then
			local crew = { list[1] }
			if rng:NextNumber() < 0.55 then
				for i = 2, #list do
					if list[i].group == list[1].group then
						crew[2] = list[i]
						break
					end
				end
			end
			if (player:GetAttribute("InsideRank") or 1) >= 2 and rng:NextNumber() < B.Knife and Trouble.stab(player, list[1].group) then
				note("knife")
			else
				jump(player, crew)
			end
			nextJump[player] = now + rng:NextNumber(B.Jump[1], B.Jump[2]) * (enemy and B.JumpWar or 1)
			nextPress[player] = math.max(nextPress[player], now + 60)
			return true
		end
	end
	if now > nextPress[player] then
		nextPress[player] = now + rng:NextNumber(B.Press[1], B.Press[2]) * ((player:GetAttribute("Respect") or 0) >= B.Easy and 2 or 1)
		task.spawn(press, player)
		return true
	end
	return false
end

local shutFor = 0
local function tick()
	local phase = Jail.now()
	if not phase then
		war = nil
		return
	end
	local closed = County.Phases[phase].Where == "Cell"
	shutFor = closed and shutFor + 1 or 0
	if not closed and (not war or os.clock() > war[3]) then
		declare()
	end
	for _, one in Jail.crowd do -- bruises heal
		local h = one.person.humanoid
		if not one.guard and h.Health > 0 and h.Health < h.MaxHealth and not one.person.model:GetAttribute("Fists") then
			h.Health = math.min(h.MaxHealth, h.Health + 14)
		end
	end
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if not root or not Jail.inside(player) or Jail.exempt(player) then
			since[player] = nil
			continue
		end
		if closed then
			if rng:NextNumber() < (phase == "Lockdown" and shutFor > 12 and 0.08 or 0.4) then
				bang(root.Position)
			end
			continue
		end
		if not since[player] then
			since[player] = os.clock()
			nextPress[player] = os.clock() + B.First + rng:NextNumber(5, 30)
			nextJump[player] = os.clock() + B.First + rng:NextNumber(60, 140)
		end
		if trouble(player, root) then
			continue
		end
		if phase == "Showers" then -- (Server.Showers has their hour)
			continue
		end
		local roll = rng:NextNumber()
		if phase == "Chow" then -- Server.Chow does the talking; what's left is two tables getting into it
			if roll < 0.14 then
				task.spawn(SCENES.Argue, root.Position, true)
			end
		elseif roll < 0.4 then
			task.spawn(SCENES.Chat, root.Position)
		elseif roll < 0.62 then
			task.spawn(SCENES.Argue, root.Position)
		elseif roll < 0.74 then
			task.spawn(SCENES.Pushups, root.Position)
		elseif roll < 0.9 and player:GetAttribute("InsideGroup") then
			stare(player)
		end
	end
end

-- Test hooks
function Block.force(what, player, a, b)
	if what == "press" then
		task.spawn(press, player)
	elseif what == "jump" then
		nextJump[player] = 0
	elseif what == "war" then
		declare(a, b)
	elseif SCENES[what] and rootOf(player) then
		task.spawn(SCENES[what], rootOf(player).Position)
	end
end
function Block.state()
	return { war = war and war[1] .. "|" .. war[2], last = table.concat(last, "; "), people = #Jail.crowd }
end

function Block.init()
	local before = Jail.onStruck
	Jail.onStruck = function(one, player)
		if one.guard then
			if before then
				before(one, player)
			end
			return
		end
		struck(one, player)
	end
	task.spawn(function()
		while true do
			task.wait(rng:NextNumber(B.Tick[1], B.Tick[2]))
			tick()
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		nextPress[player], nextJump[player], since[player], walking[player] = nil, nil, nil, nil
	end)
end

return Block
