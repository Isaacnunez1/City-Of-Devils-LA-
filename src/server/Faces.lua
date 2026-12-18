--[[
	Faces: people from the street who end up in County when you do (County.Faces is the data).

	What a resident thinks of you is saved with you (data.Known[life id] = { L, F }, Server.Residents).
	When you're booked, somebody who hates you (L <= Grudge) or owes you (L >= Friend) may be
	inside too: Jail.bring gives them a body in the county's clothes, with their street name.
	- A grudge waits until no CO is watching at a free hour, walks up and swings. You can squash it
	  first (talk: say sorry, which only works if people inside respect you, or pay soups).
	  Knock him out and he stops looking at you; lose and he's even.
	- A friend gives you something once and tells the rent man you're with him (Jail.vouch).
	Whatever happens changes what they think of you outside too (Residents.feel).
]]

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
local Residents = require(script.Parent.Residents)

local F = County.Faces
local L = F.Lines

local Faces = {}

local rng = Random.new()
local here = {} -- [player] = { one, life, kind = "Grudge"/"Friend", done, jumped, gave, at }
local taken = {} -- [life id] = player (somebody can only be inside once)

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function lifeOf(id)
	for _, life in Residents.list() do
		if life.id == id then
			return life
		end
	end
	return nil
end

-- The resident who feels the most about you, either way (a grudge first: that's the one you remember).
local function choose(player)
	local data = Data.get(player)
	local known = data and data.Known
	if not known then
		return nil
	end
	local worst, best
	for id, m in known do
		local life = not taken[id] and lifeOf(id)
		if life and life.sex == "him" then
			if m.L <= F.Grudge and (not worst or m.L < worst[2]) then
				worst = { life, m.L }
			elseif m.L >= F.Friend and (not best or m.L > best[2]) then
				best = { life, m.L }
			end
		end
	end
	if worst then
		return worst[1], "Grudge"
	elseif best then
		return best[1], "Friend"
	end
	return nil
end

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function finish(player, text, like, fear)
	local f = here[player]
	if not f or f.done then
		return
	end
	f.done = true
	Residents.feel(f.life, player, like or 0, fear or 0)
	if text then
		Remotes.notify(player, text:format(f.life.name))
	end
end

-- He comes at you: walks up while no CO is looking, says it, and swings.
local function jump(player, f)
	local one = f.one
	local person = one.person
	f.jumped = true
	one.borrowed = true
	one.until_ = os.clock() + 3600
	for _ = 1, 3 do
		local root = rootOf(player)
		if not root or not person:alive() or not Jail.inside(player) then
			break
		end
		if (person.root.Position - root.Position).Magnitude < 4.5 then
			break
		end
		person:go(root.Position + (person.root.Position - root.Position).Unit * 2.5, 13)
	end
	local root = rootOf(player)
	if root and person:alive() and Jail.inside(player) and (person.root.Position - root.Position).Magnitude < 8 then
		person:face(root.Position)
		person:say(pick(L.Grudge))
		Dialog.close(player)
		Brawl.fight(person, player)
	end
	task.delay(30, function()
		Jail.giveBack(one)
	end)
end

local function watch(player, f)
	local wait = rng:NextNumber(F.Jump.After[1], F.Jump.After[2])
	local since = os.clock()
	while here[player] == f and not f.done and not f.jumped do
		task.wait(2)
		local root = rootOf(player)
		local person = f.one.person
		if not root or not person:alive() or not Jail.inside(player) then
			return
		end
		if os.clock() - since > wait and F.Jump.When[Jail.now() or ""] and not player:GetAttribute("Protected")
			and not player:GetAttribute("KnockedOut") and not player:GetAttribute("Seated") and not player:GetAttribute("InHole") and not player:GetAttribute("Transfer")
			and (person.root.Position - root.Position).Magnitude < F.Jump.Range and not Jail.watching(player) then
			jump(player, f)
			return
		end
	end
end

local function grudgeTalk(player, f, say)
	local one = f.one
	if f.done then
		say("We're done. Keep walking.")
		return
	end
	Dialog.open(player, one.person.root, f.life.name, L.Talk, {
		{ "sorry", L.Sorry },
		{ "pay", L.Pay },
		{ "fight", L.Square },
		{ "leave", "Walk away" },
	}, function(key)
		if here[player] ~= f or f.done or not Jail.inside(player) then
			return
		end
		if key == "sorry" then
			if (player:GetAttribute("Respect") or 0) >= F.Squash.Respect then
				say(L.SorryYes)
				finish(player, L.Squashed, 20, 10)
			else
				say(L.SorryNo)
				f.jumped = true
				Brawl.fight(one.person, player)
			end
		elseif key == "pay" then
			if Goods.count(Inventory.goods(player), F.Squash.Pay) >= F.Squash.Price then
				Inventory.takeGoods(player, F.Squash.Pay, F.Squash.Price)
				say(L.Paid)
				finish(player, L.Squashed, 30, 0)
			else
				say(L.Broke)
			end
		elseif key == "fight" then
			say(pick(L.Grudge))
			f.jumped = true
			Brawl.fight(one.person, player)
		end
	end)
end

local function friendTalk(player, f, say)
	if f.gave then
		say(f.gave == true and L.Gave or pick(L.Friend))
		f.gave = 1
		return
	end
	Dialog.open(player, f.one.person.root, f.life.name, pick(L.Friend), {
		{ "ask", L.Ask },
		{ "leave", "Walk away" },
	}, function(key)
		if key ~= "ask" or here[player] ~= f or f.gave or not Jail.inside(player) then
			return
		end
		f.gave = true
		local names = {}
		for _, g in F.Gift do
			Inventory.addGoods(player, g[1], g[2])
			table.insert(names, g[2] .. " " .. Items[g[1]].Name:lower())
		end
		say(L.Gift)
		Remotes.notify(player, "Got " .. table.concat(names, " and ") .. ".")
		Residents.feel(f.life, player, 5, 0)
	end)
end

-- Somebody from outside, inside: who they are, a body, a voice.
local function bring(player, life, kind)
	local jail = Jail.inside(player)
	if not jail or here[player] or taken[life.id] then
		return
	end
	local who = {
		Key = "Face" .. life.id, Name = life.name, Seed = life.seed,
		Lines = kind == "Grudge" and { L.Talk } or L.Friend,
	}
	local one = Jail.bring(who)
	if not one then
		return
	end
	local f = { one = one, life = life, kind = kind, at = os.clock() }
	here[player], taken[life.id] = f, player
	jail.Face = life.id
	one.person.model:SetAttribute("Face", life.id)
	Jail.hustle[who.Key] = function(talker, _, say, rest)
		if talker ~= player or here[player] ~= f then
			say(kind == "Grudge" and "Mind your business." or pick(L.Friend))
			return
		end
		if kind == "Grudge" then
			grudgeTalk(player, f, say)
		else
			friendTalk(player, f, say)
		end
	end
	Remotes.notify(player, (kind == "Grudge" and L.SawGrudge or L.SawFriend):format(life.name))
	if kind == "Grudge" then
		task.spawn(watch, player, f)
	end
end

local function leave(player)
	local f = here[player]
	here[player] = nil
	if f then
		taken[f.life.id] = nil
		Jail.hustle["Face" .. f.life.id] = nil
		Jail.drop(f.one)
	end
end

function Faces.meet(player, id, kind) -- test hook: bring this resident in now
	local life = lifeOf(id)
	if life then
		bring(player, life, kind or "Grudge")
	end
end

function Faces.state(player)
	local f = here[player]
	return f and { name = f.life.name, id = f.life.id, kind = f.kind, done = f.done, jumped = f.jumped, gave = f.gave } or nil
end

function Faces.init()
	local entered = Jail.onEnter
	Jail.onEnter = function(player, jail)
		local first = jail and not jail.Met
		if entered then
			entered(player, jail)
		end
		if not first or rng:NextNumber() >= F.Chance then
			return
		end
		local life, kind = choose(player)
		if life then
			task.delay(rng:NextNumber(F.Wait[1], F.Wait[2]), bring, player, life, kind)
		end
	end
	local released = Jail.onRelease
	Jail.onRelease = function(player, jail)
		if released then
			released(player, jail)
		end
		leave(player)
	end
	Jail.vouch = function(player)
		local f = here[player]
		if f and f.kind == "Friend" and f.one.person:alive() then
			Remotes.notify(player, L.Vouched:format(f.life.name))
			return true
		end
		return false
	end
	local knocked = Brawl.onKnock
	Brawl.onKnock = function(fromModel, model)
		if knocked then
			knocked(fromModel, model)
		end
		for player, f in here do
			if f.kind == "Grudge" and not f.done then
				local mine = player.Character
				if mine == fromModel and model == f.one.person.model then
					finish(player, L.Won, 0, 25) -- he's scared of you now
				elseif mine == model and fromModel == f.one.person.model then
					finish(player, L.Lost, 25, 0) -- he got his: even
				end
			end
		end
	end
	Players.PlayerRemoving:Connect(leave)
end

return Faces
