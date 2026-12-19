--[[
	Inside: the people in County and where you stand with them (County.Inside is the data).
	- Groups: five made-up groups, one per part of the city, each with a shot-caller and a table in the
	  chow hall (Chow spot attribute Table; Server.Jail seats their people there). You're with your own
	  from the minute you walk in: where your crew holds the most blocks, or where you rent (homeOf).
	  One of them comes up and says so. Sitting at somebody else's table gets you told off.
	- The ladder (data.Inside.Rank 1 to 4, Work = jobs done; County.Inside.Ladder): the shot-caller
	  gives you somebody to put on the floor (jail.Task), right hands get somebody to walk with them,
	  and you take his seat one on one (duel). As the shot-caller you send people, squash beef and get
	  dues. What fights around you is Server.Block.
	- Respect (data.Inside.Respect, player attribute Respect, never on screen): Jail.respect from
	  yard games, the tables, jobs, fights (Brawl.onKnock), favors. What you earn in a stay is kept
	  in data.Jail.Earned; part of it goes to your street reputation when you walk out.
	- Numbers (data.Inside.Numbers, player attributes Number<boss>): a favor done gets you a
	  contact outside. Cruz: Ray takes Off off a car (Server.Cars). Tito: Nando pays More
	  (Server.Theft). Moses: Beto's trust (data.Courier.Trust).
	- The Inside page of the pockets window (Client.Pockets): player attribute InsideCard, written every
	  few seconds while they're in (card): who your people are, who runs it, what's next, who's after you.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local County = require(ReplicatedStorage.Shared.County)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Items = require(ReplicatedStorage.Shared.Items)
local Brawl = require(script.Parent.Brawl)
local Data = require(script.Parent.Data)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Jail = require(script.Parent.Jail)
local Remotes = require(script.Parent.Remotes)
local Reputation = require(script.Parent.Reputation)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Orgs = require(script.Parent.Orgs)
local Property = require(script.Parent.Property)
local Territory = require(script.Parent.Territory)
local War = require(script.Parent.War)

local I = County.Inside
local L = I.Lines

local Inside = {}

local rng = Random.new()
local collecting = {} -- [player] = { one = the inmate asking for rent }

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function mine(player)
	local data = Data.get(player)
	if not data then
		return nil
	end
	data.Inside = data.Inside or { Respect = 0, Numbers = {} }
	data.Inside.Numbers = data.Inside.Numbers or {}
	return data.Inside, data
end

local function level(respect)
	local name = I.Levels[1][2]
	for _, step in I.Levels do
		if respect >= step[1] then
			name = step[2]
		end
	end
	return name
end

local function groupOf(key) -- the group an inmate belongs to, and whether they run it
	for gk, g in I.Groups do
		if g.Boss == key then
			return gk, g, true
		elseif table.find(g.Members, key) then
			return gk, g, false
		end
	end
	return nil
end

local function oneOf(key)
	for _, one in Jail.crowd do
		if one.who.Key == key and one.person:alive() then
			return one
		end
	end
	return nil
end

local function bossOf(gk)
	return oneOf(I.Groups[gk].Boss)
end

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function show(player)
	local s = mine(player)
	if not s then
		return
	end
	player:SetAttribute("Respect", math.floor(s.Respect))
	player:SetAttribute("InsideGroup", s.Group)
	player:SetAttribute("InsideRank", s.Rank or 1)
	for boss in I.Favors do
		player:SetAttribute("Number" .. boss, s.Numbers[boss] or nil)
	end
end

-- What the Inside page says: { Title, Sub, Rows = { { label, words, warning? } } }
local function card(player)
	local s, jail = mine(player), Jail.inside(player)
	if not s or not jail or not s.Group then
		player:SetAttribute("InsideCard", nil)
		return
	end
	local g, C = I.Groups[s.Group], L.Card
	local boss = bossOf(s.Group)
	local lead = boss and boss.who.Name or g.Boss
	local names = {}
	for _, key in g.Members do
		local one = oneOf(key)
		if one then
			table.insert(names, one.who.Name)
		end
	end
	local rank = s.Rank or 1
	local rows = {}
	local function row(label, words, warn)
		table.insert(rows, { label, words, warn })
	end
	row(C.Boss, rank == 4 and C.You or lead)
	row(C.People, table.concat(names, ", "))
	row(C.Table, C.Seat:format(g.Table, g.Name))
	local step = I.Ladder[rank + 1]
	if step then
		local needs = {}
		if s.Respect < step.Respect then
			table.insert(needs, C.Respect:format(math.floor(s.Respect), step.Respect))
		end
		if (s.Work or 0) < step.Work then
			table.insert(needs, C.Work:format(s.Work or 0, step.Work, lead))
		end
		row(C.Next:format(step.Name), #needs > 0 and table.concat(needs, "  ·  ") or rank == 3 and C.Duel:format(lead) or C.Soon)
	end
	if jail.Task then
		row(C.Task, C.Floor:format(jail.Task.Name, I.Groups[jail.Task.Group].Name))
	end
	local after = {}
	for gk, other in I.Groups do
		if gk ~= s.Group and (Jail.atWar and Jail.atWar(s.Group, gk) or jail.Beef and (jail.Beef[gk] or 0) > 0) then
			table.insert(after, other.Name)
		end
	end
	if #after > 0 then
		table.sort(after)
		row(C.Trouble, table.concat(after, ", "), true)
	end
	row(C.Name, level(s.Respect))
	local words = HttpService:JSONEncode({ Title = C.Title:format(g.Name), Sub = C.Rank:format(I.Ladder[rank].Name), Rows = rows })
	if player:GetAttribute("InsideCard") ~= words then
		player:SetAttribute("InsideCard", words)
	end
end

-- Up the ladder, when there's enough respect and work for the next step (the last one is a fight).
local function climb(player)
	local s = mine(player)
	local jail = Jail.inside(player)
	local rank = s and s.Rank or 1
	local step = I.Ladder[rank + 1]
	if not jail or not s.Group or rank >= 3 or s.Respect < step.Respect or (s.Work or 0) < step.Work then
		return
	end
	s.Rank = rank + 1
	show(player)
	local boss = bossOf(s.Group)
	if boss and boss.person:alive() then
		boss.person:say(step.Says)
	end
	Remotes.notify(player, ("You're %s now."):format(step.Name))
end

function Inside.add(player, amount, why)
	local s = mine(player)
	if not s or not amount or amount == 0 then
		return
	end
	local before = level(s.Respect)
	s.Respect = math.max(0, s.Respect + amount)
	local jail = Jail.inside(player)
	if jail and amount > 0 then
		jail.Earned = (jail.Earned or 0) + amount
	end
	show(player)
	local after = level(s.Respect)
	if after ~= before and amount > 0 then
		Remotes.notify(player, L.Level:format(after))
	end
	climb(player)
end
Jail.onRespect = Inside.add

-- Where a player is from: the district where their crew holds the most blocks, or else the one with the
-- first place they rent, or else the Flats.
local function homeOf(player)
	local org = Orgs.of(player)
	if org then
		local count, best, most = {}, nil, 0
		for _, block in Hoods.all() do
			if Territory.owner(block.name) == org then
				local group = I.From[block.district]
				if group then
					count[group] = (count[group] or 0) + 1
					if count[group] > most then
						best, most = group, count[group]
					end
				end
			end
		end
		if best then
			return best
		end
	end
	for _, place in Property.placesOf(player) do
		local door = place.door
		if typeof(door) == "Instance" and door:IsA("BasePart") then
			local group = I.From[Hoods.district(door.Position)]
			if group then
				return group
			end
		end
	end
	return "Flats"
end
Jail.homeGroup = homeOf

-- A shot-caller's favor: asked once, then done when you come back with it.
local function favor(player, one, say, boss)
	local f = I.Favors[boss]
	local s = mine(player)
	local jail = Jail.inside(player)
	if not f or not s or not jail then
		return
	end
	if s.Numbers[boss] then
		say(L.Owed)
		return
	end
	jail.Asked = jail.Asked or {}
	local have = Goods.count(Inventory.goods(player), f.Item)
	if not jail.Asked[boss] or have < f.Count then
		say(jail.Asked[boss] and L.Missing or f.Ask)
		jail.Asked[boss] = true
		return
	end
	Inventory.takeGoods(player, f.Item, f.Count)
	Remotes.notify(player, L.Have:format(f.Count, Items[f.Item].Name:lower()))
	s.Numbers[boss] = true
	if f.Trust then
		local _, data = mine(player)
		local c = data.Courier
		if c then
			c.Trust = (c.Trust or c.N or 0) + f.Trust
		end
	end
	show(player)
	Inside.add(player, I.Gain.Favor, "a favor")
	say(f.Done)
	task.delay(3, Remotes.notify, player, f.Number)
end

-- Somebody from another table to put on the floor: never their shot-caller.
local function task_(player, boss, say)
	local s, jail = mine(player), Jail.inside(player)
	if jail.Task then
		say(L.Still:format(jail.Task.Name, I.Groups[jail.Task.Group].Name))
		return
	end
	local war = Jail.war and Jail.war()
	local choices = {}
	for gk, g in I.Groups do
		if gk ~= s.Group then
			for _, key in g.Members do
				if oneOf(key) then
					local weight = war and (war[1] == s.Group and war[2] == gk or war[2] == s.Group and war[1] == gk) and 4 or 1
					for _ = 1, weight do
						table.insert(choices, { key, gk })
					end
				end
			end
		end
	end
	if #choices == 0 then
		return
	end
	local who = pick(choices)
	local one = oneOf(who[1])
	jail.Task = { Key = who[1], Group = who[2], Name = one.who.Name }
	say(pick(L.Tasks):format(one.who.Name, I.Groups[who[2]].Name))
	task.delay(2, Remotes.notify, player, L.Task:format(boss.who.Name, one.who.Name, I.Groups[who[2]].Name))
end

-- For the top seat: one on one, and nobody else is in it (model attribute Duel: the COs look away).
local duels = {} -- [player] = the one they're fighting
local function duel(player, one, say)
	local jail = Jail.inside(player)
	if jail.Dueled then
		say(L.DuelNo)
		return
	end
	jail.Dueled = true
	say(pick(L.DuelYes))
	one.borrowed, one.until_ = true, os.clock() + 3600
	duels[player] = one
	one.person.model:SetAttribute("Duel", true)
	local stop = os.clock() + I.Duel.Seconds
	task.wait(1.6)
	while duels[player] == one and os.clock() < stop and one.person:alive() and Jail.inside(player) do
		Brawl.fight(one.person, player)
		task.wait(0.6)
	end
	duels[player] = nil
	if one.person:alive() then
		one.person.model:SetAttribute("Duel", nil)
		one.person.model:SetAttribute("Fists", nil)
		one.person:hold(false)
	end
	Jail.giveBack(one)
end

-- Your own people: what you can ask for goes up with where you stand.
local function ours(player, one, say, plain, boss)
	local s, jail = mine(player), Jail.inside(player)
	local rank = s.Rank or 1
	local key = one.who.Key
	local choices = {}
	if rank == 4 then
		if Jail.walkWith then
			table.insert(choices, { "walk", "\"" .. L.WalkAsk .. "\"" })
		end
		if Jail.send then
			local n = 0
			for gk, g in I.Groups do
				if gk ~= s.Group and n < 2 and (jail.Beef and (jail.Beef[gk] or 0) > 0 or Jail.atWar and Jail.atWar(s.Group, gk)) then
					n += 1
					table.insert(choices, { "send|" .. gk, "\"" .. L.Send:format(g.Name) .. "\"" })
				end
			end
		end
		table.insert(choices, { "peace", "\"" .. L.Peace .. "\"" })
		table.insert(choices, { "dues", "\"" .. L.DuesAsk .. "\"" })
	else
		if boss then
			table.insert(choices, { "work", "\"" .. L.Work .. "\"" })
			if rank == 3 and s.Respect >= I.Ladder[4].Respect then
				table.insert(choices, { "duel", "\"" .. L.Duel .. "\"" })
			end
		end
		if rank == 3 and not boss and Jail.walkWith then
			table.insert(choices, { "walk", "\"" .. L.WalkAsk .. "\"" })
		end
	end
	if I.Favors[key] and not s.Numbers[key] then
		table.insert(choices, { "favor", "\"" .. L.Need .. "\"" })
	end
	if #choices == 0 then
		if rng:NextNumber() < 0.5 then
			return false
		end
		say(pick(L.Brother))
		return true
	end
	table.insert(choices, { "plain", L.Business })
	table.insert(choices, { "leave", "Walk away" })
	Dialog.open(player, one.person.root, one.who.Name, pick(rank == 4 and L.Boss4 or L.Brother), choices, function(picked)
		if Jail.inside(player) ~= jail or not one.person:alive() then
			return
		end
		if picked == "plain" then
			plain()
		elseif picked == "favor" then
			favor(player, one, say, key)
		elseif picked == "work" then
			task_(player, one, say)
		elseif picked == "duel" then
			task.spawn(duel, player, one, say)
		elseif picked == "walk" then
			say(pick(L.WalkYes))
			Jail.walkWith(player, one)
		elseif picked == "peace" then
			say(L.PeaceYes)
			jail.Beef, jail.Hit = nil, nil
			if Jail.calm then
				Jail.calm(s.Group)
			end
		elseif picked == "dues" then
			local phase = Jail.now()
			if jail.Dues == phase then
				say(L.DuesNo)
			else
				jail.Dues = phase
				say(L.DuesYes)
				Inventory.addGoods(player, I.Dues.Item, I.Dues.Count)
				Remotes.notify(player, "Got " .. I.Dues.Count .. " " .. Items[I.Dues.Item].Name:lower() .. ".")
			end
		elseif picked:sub(1, 5) == "send|" and I.Groups[picked:sub(6)] then
			say(L.SendYes)
			Jail.send(s.Group, picked:sub(6), one)
		end
	end)
	return true
end

Jail.onTalk = function(player, one, say, plain)
	local gk, g, boss = groupOf(one.who.Key)
	local s = mine(player)
	if not gk or not s then
		return false
	end
	if s.Group == gk then
		return ours(player, one, say, plain, boss)
	end
	if not boss then -- one of theirs
		if s.Respect >= I.Levels[3][1] and rng:NextNumber() < 0.4 then
			say(L.Respected)
		elseif s.Respect >= I.Levels[2][1] and rng:NextNumber() < 0.3 then
			say(L.Known)
		else
			return false
		end
		return true
	end
	local choices = {}
	if I.Favors[one.who.Key] and not s.Numbers[one.who.Key] then
		table.insert(choices, { "favor", "\"" .. L.Need .. "\"" })
	end
	table.insert(choices, { "plain", L.Business })
	table.insert(choices, { "leave", "Walk away" })
	Dialog.open(player, one.person.root, one.who.Name, L.Boss:format(g.Name), choices, function(key)
		if not Jail.inside(player) then
			return
		end
		if key == "plain" then
			plain()
		elseif key == "favor" then
			favor(player, one, say, one.who.Key)
		end
	end)
	return true
end

-- He walks over and says it. False = he never got there.
local function greet(player, home)
	local g = I.Groups[home]
	local root = rootOf(player)
	local best, far = nil, math.huge
	local met = false
	for _, one in Jail.crowd do
		if root and one.group == home and one.who.Key ~= g.Boss and not one.borrowed and one.person:alive() then
			local off = one.person.root.Position - root.Position
			local d = off.Magnitude + (math.abs(off.Y) > 6 and 60 or 0) -- somebody on your floor first
			if d < far then
				best, far = one, d
			end
		end
	end
	if best then
		best.borrowed, best.until_ = true, os.clock() + 3600
		local person = best.person
		person.model:SetAttribute("Act", nil)
		for _ = 1, 4 do
			root = rootOf(player)
			if not root or not person:alive() or (person.root.Position - root.Position).Magnitude < 6 then
				break
			end
			person:go(root.Position + (person.root.Position - root.Position).Unit * 4, 9)
		end
		root = rootOf(player)
		if root and person:alive() and (person.root.Position - root.Position).Magnitude < 14 then
			met = true
			person:hold(true)
			person:face(root.Position)
			person.model:SetAttribute("Act", "Talk")
			local line = pick(L.Know):format(g.Name)
			person:say(line:sub(1, 1):upper() .. line:sub(2))
			task.wait(4)
			if person:alive() then
				person:say(pick(L.Rules):format((bossOf(home) or best).who.Name))
			end
			task.wait(4)
			if person:alive() then
				person.model:SetAttribute("Act", nil)
				person:hold(false)
			end
		end
		Jail.giveBack(best)
	end
	return met
end

-- One of your own comes up to you: "I know you from Ceniza."
local function welcome(player, home)
	local g = I.Groups[home]
	local jail = Jail.inside(player)
	if not jail or jail.Welcomed then
		return
	end
	local said = false
	local function word() -- on your screen too, once
		if not said and Jail.inside(player) == jail then
			said = true
			local boss = bossOf(home)
			Remotes.notify(player, L.Away:format(g.Name, boss and boss.who.Name or g.Boss))
		end
	end
	local tries = 0
	while not jail.Welcomed and tries < 12 do -- once you're through booking and on the floor with them
		if Jail.inside(player) ~= jail or not player.Parent then
			return
		end
		if not Jail.exempt(player) and rootOf(player) and rootOf(player).Position.X < 50 then
			word() -- first thing, on your screen; then he comes by himself, when the doors are open
			if not Jail.shut() and not player:GetAttribute("OnScreen") then
				tries += 1
				jail.Welcomed = greet(player, home) or nil
			end
		end
		task.wait(jail.Welcomed and 0 or 4)
	end
end

-- Walking in: your name, your neighborhood and your crew get there before you do.
Jail.onEnter = function(player, jail)
	local s = mine(player)
	if not s or not jail then
		return
	elseif jail.Met then -- back in after leaving the game in the middle of it
		if s.Group and not jail.Welcomed then
			task.spawn(welcome, player, s.Group)
		end
		return
	end
	jail.Met = true
	local rep = Reputation.of(player)
	local floor = 0
	for _, step in I.Arrive do
		if rep >= step[1] then
			floor = step[2]
		end
	end
	local rank, extra = Orgs.rankOf(player), 0
	for _, step in I.Rank do
		if rank >= step[1] then
			extra = step[2]
		end
	end
	floor += extra
	local said = 0
	local function tell(text)
		said += 1
		task.delay(said * 4, function()
			if player.Parent and Jail.inside(player) then
				Remotes.notify(player, text)
			end
		end)
	end
	if floor > s.Respect then
		s.Respect = floor -- not Earned: the street already knew this
		tell(L.Heard)
	end
	local home = homeOf(player)
	jail.From = home
	if s.Group ~= home then -- your people are wherever you hold the streets now: you start at the bottom with them
		if s.Group then
			s.Rank, s.Work = 1, 0
		end
		s.Group = home
	end
	show(player)
	task.spawn(welcome, player, home)
	local org = Orgs.of(player)
	if org then
		for _, other in Players:GetPlayers() do
			local theirs = other ~= player and Jail.inside(other) and Orgs.of(other)
			if theirs == org then
				tell(L.Crew:format(other.DisplayName))
				Remotes.notify(other, L.Crew:format(player.DisplayName))
			elseif theirs and War.fighting(org, theirs) then
				tell(L.War:format(other.DisplayName))
				Remotes.notify(other, L.War:format(player.DisplayName))
			end
		end
	end
end

-- Rent: somebody from another table comes to collect from the new guy. Pay, or fight.
local function collector(near, mineIs)
	local best, far = nil, math.huge
	for _, one in Jail.crowd do
		local gk, _, boss = groupOf(one.who.Key)
		if gk and gk ~= mineIs and not boss and not one.guard and not one.post and not one.borrowed and one.person:alive() then
			local d = (one.person.root.Position - near).Magnitude
			if d < far then
				best, far = one, d
			end
		end
	end
	if best then
		best.borrowed = true
		best.until_ = os.clock() + 3600
		best.person.model:SetAttribute("Act", nil)
	end
	return best
end

local function collect(player)
	local jail = Jail.inside(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not jail or jail.Rent or jail.NoRent or collecting[player] or not root or Jail.now() ~= "Free" then
		return
	end
	if player:GetAttribute("Protected") or player:GetAttribute("InHole") or player:GetAttribute("Transfer") then -- (fists can't touch a new player, so nobody asks)
		return
	end
	if Jail.vouch and Jail.vouch(player) then -- (Server.Faces: somebody from outside speaks for you)
		jail.Rent = true
		return
	end
	local one = collector(root.Position, mine(player).Group)
	if not one then
		return
	end
	local R, RL = I.Rent, L.Rent
	collecting[player] = { one = one }
	local person = one.person
	local function done()
		if collecting[player] and collecting[player].one == one then
			collecting[player] = nil
		end
		Jail.giveBack(one)
	end
	for _ = 1, 3 do -- walk up to them, wherever they went
		root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root or not person:alive() or not Jail.inside(player) then
			done()
			return
		end
		if (person.root.Position - root.Position).Magnitude < 5 then
			break
		end
		person:go(root.Position + (person.root.Position - root.Position).Unit * 3, 7)
	end
	root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not person:alive() or not Jail.inside(player) or (person.root.Position - root.Position).Magnitude > 9 then
		done()
		return
	end
	person:face(root.Position)
	local function fight(line)
		person:say(line)
		local c = collecting[player]
		if c then
			c.fighting = true
		end
		Brawl.fight(person, player)
		task.delay(30, done) -- however it went
	end
	local answered = false
	Dialog.open(player, person.root, one.who.Name, pick(RL.Ask), {
		{ "pay", RL.Pay },
		{ "refuse", RL.Refuse },
		{ "broke", RL.Broke },
	}, function(key)
		answered = true
		if not Jail.inside(player) then
			done()
			return
		end
		if key == "pay" then
			if Goods.count(Inventory.goods(player), R.Pay) >= R.Price then
				Inventory.takeGoods(player, R.Pay, R.Price)
				jail.Rent = true
				person:say(pick(RL.Paid))
				done()
			else
				fight(RL.NoSoup)
			end
		else
			fight(pick(RL.Fight))
		end
	end, function()
		if not answered then -- walked off on him
			answered = true
			fight(pick(RL.Fight))
		end
	end)
	task.delay(R.Answer, function()
		if not answered and collecting[player] and collecting[player].one == one then
			answered = true
			Dialog.close(player)
			fight(pick(RL.Fight))
		end
	end)
end
Inside.collect = collect -- (test hook)

local function rentDue(now)
	if now ~= "Free" then
		return
	end
	for _, player in Players:GetPlayers() do
		local jail = Jail.inside(player)
		local s = mine(player)
		if jail and s and jail.Met and not jail.Rent and not jail.NoRent and s.Respect < I.Rent.Below and rng:NextNumber() < I.Rent.Chance then
			task.delay(rng:NextNumber(I.Rent.Wait[1], I.Rent.Wait[2]), collect, player)
		end
	end
end

-- Walking out: the street hears about it.
Jail.onRelease = function(player, jail)
	local earned = jail and jail.Earned or 0
	local rep = math.min(math.floor(earned * I.Carry + 0.5), I.CarryMost)
	if rep > 0 then
		task.delay(8, function()
			if player.Parent then
				Reputation.add(player, rep)
				Remotes.notify(player, L.Carried)
			end
		end)
	end
end

-- Fists: a knockout inside counts.
Brawl.onKnock = function(fromModel, model)
	local winner = Players:GetPlayerFromCharacter(fromModel)
	local loser = Players:GetPlayerFromCharacter(model)
	local fought = winner and duels[winner] or loser and duels[loser]
	if winner and fought and fought.person.model == model then -- the top seat
		duels[winner] = nil
		local s = mine(winner)
		s.Rank = 4
		show(winner)
		task.delay(2, function()
			if fought.person:alive() then
				fought.person:say(L.DuelWon)
			end
			Remotes.notify(winner, L.Crown:format(I.Groups[s.Group].Name))
		end)
	elseif loser and fought and fought.person.model == fromModel then
		duels[loser] = nil
		Inside.add(loser, -I.Duel.Lost)
		task.delay(2, Remotes.notify, loser, L.DuelLost)
	end
	local jail = winner and Jail.inside(winner)
	local job = jail and jail.Task
	local down = job and oneOf(job.Key)
	if down and down.person.model == model then -- what the shot-caller asked for
		jail.Task = nil
		local s = mine(winner)
		s.Work = (s.Work or 0) + 1
		task.delay(2, function()
			local boss = bossOf(s.Group)
			Remotes.notify(winner, L.TaskDone:format(boss and boss.who.Name or "Your shot-caller"))
			Inside.add(winner, I.Work.Respect, "put in work")
		end)
	end
	if winner and Jail.inside(winner) then
		Inside.add(winner, I.Gain.Fight, "a fight")
		local c = collecting[winner]
		if c and c.one.person.model == model then -- put the rent man on the floor
			Jail.inside(winner).NoRent = true
			collecting[winner] = nil
			task.delay(2, Remotes.notify, winner, L.Rent.Won)
		end
	end
	if loser and Jail.inside(loser) then
		Inside.add(loser, -I.Lose.Lost, "a fight")
		local c = collecting[loser]
		if c and c.one.person.model == fromModel then -- he takes it off you
			local have = math.min(Goods.count(Inventory.goods(loser), I.Rent.Pay), I.Rent.Price)
			if have > 0 then
				Inventory.takeGoods(loser, I.Rent.Pay, have)
			end
			Jail.inside(loser).Rent = true
			collecting[loser] = nil
			task.delay(2, Remotes.notify, loser, L.Rent.Took:format(c.one.who.Name))
		end
	end
end

function Inside.setup(player)
	show(player)
end

function Inside.init()
	-- the chow stools: each Seat Objects.seat made, matched to the spot it stands on
	task.spawn(function()
		local jail = workspace.City:WaitForChild("Jail", 10)
		local spots = jail and jail:FindFirstChild("Spots")
		if not spots then
			return
		end
		local chow = {}
		for _, s in spots:GetChildren() do
			if s.Name == "Chow" and s:GetAttribute("Table") then
				table.insert(chow, s)
			end
		end
		local found = 0
		for _ = 1, 20 do
			for _, seat in jail:GetChildren() do
				if seat:IsA("Seat") and seat.Name == "SitHere" and not seat:GetAttribute("Table") then
					for _, s in chow do
						if ((s.Position - seat.Position) * Vector3.new(1, 0, 1)).Magnitude < 1.5 then
							seat:SetAttribute("Table", s:GetAttribute("Table"))
							found += 1
							break
						end
					end
				end
			end
			if found > 0 then
				break
			end
			task.wait(1)
		end
	end)
	local before = Jail.onPhase
	Jail.onPhase = function(now, was)
		if before then
			task.spawn(before, now, was)
		end
		rentDue(now)
	end
	task.spawn(function()
		while task.wait(3) do
			for _, player in Players:GetPlayers() do
				card(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		collecting[player] = nil
		duels[player] = nil
	end)
end
Inside.groupOf = groupOf
Inside.mine = mine -- (player) data.Inside (also a test hook)

return Inside
