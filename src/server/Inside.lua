--[[
	Inside: the people in County and where you stand with them (County.Inside is the data).
	- Groups: three made-up groups by where in the city you're from, each with a shot-caller and a
	  table in the chow hall (Chow spot attribute Table; Server.Jail seats their people there).
	  Talking to a shot-caller: ask to eat at their table (needs Inside.Join respect), do their
	  favor, or their usual business. Sitting at a table that isn't yours gets you told off.
	- Respect (data.Inside.Respect, player attribute Respect, never on screen): Jail.respect from
	  yard games, the tables, jobs, fights (Brawl.onKnock), favors. What you earn in a stay is kept
	  in data.Jail.Earned; part of it goes to your street reputation when you walk out.
	- Numbers (data.Inside.Numbers, player attributes Number<boss>): a favor done gets you a
	  contact outside. Cruz: Ray takes Off off a car (Server.Cars). Tito: Nando pays More
	  (Server.Theft). Moses: Beto's trust (data.Courier.Trust).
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
local Reputation = require(script.Parent.Reputation)

local I = County.Inside
local L = I.Lines

local Inside = {}

local rng = Random.new()
local warned = {} -- [player] = when they were last told off at a table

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

local function show(player)
	local s = mine(player)
	if not s then
		return
	end
	player:SetAttribute("Respect", math.floor(s.Respect))
	player:SetAttribute("InsideGroup", s.Group)
	for boss in I.Favors do
		player:SetAttribute("Number" .. boss, s.Numbers[boss] or nil)
	end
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
end
Jail.onRespect = Inside.add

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

Jail.onTalk = function(player, one, say, plain)
	local gk, g, boss = groupOf(one.who.Key)
	local s = mine(player)
	if not gk or not s then
		return false
	end
	if not boss then -- one of theirs
		if s.Group == gk then
			say(pick(L.Brother))
		elseif s.Respect >= I.Levels[3][1] and rng:NextNumber() < 0.4 then
			say(L.Respected)
		elseif s.Respect >= I.Levels[2][1] and rng:NextNumber() < 0.3 then
			say(L.Known)
		else
			return false
		end
		return true
	end
	local choices = {}
	if s.Group ~= gk then
		table.insert(choices, { "join", "\"" .. L.Ask .. "\"" })
	end
	if I.Favors[one.who.Key] and not s.Numbers[one.who.Key] then
		table.insert(choices, { "favor", "\"" .. L.Need .. "\"" })
	end
	table.insert(choices, { "plain", L.Business })
	table.insert(choices, { "leave", "Walk away" })
	local line = s.Group == gk and pick(L.Brother) or L.Boss:format(g.Name)
	Dialog.open(player, one.person.root, one.who.Name, line, choices, function(key)
		if not Jail.inside(player) then
			return
		end
		if key == "plain" then
			plain()
		elseif key == "favor" then
			favor(player, one, say, one.who.Key)
		elseif key == "join" then
			if s.Group and s.Group ~= gk then
				say(L.Other:format(I.Groups[s.Group].Name))
			elseif s.Respect < I.Join then
				say(L.NotYet)
			else
				s.Group = gk
				show(player)
				say(L.Welcome)
			end
		end
	end)
	return true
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
	if winner and Jail.inside(winner) then
		Inside.add(winner, I.Gain.Fight, "a fight")
	end
	if loser and Jail.inside(loser) then
		Inside.add(loser, -I.Lose.Lost, "a fight")
	end
end

-- Sitting at a table that isn't yours.
local function sat(player, index)
	local s = mine(player)
	if not s or not Jail.inside(player) then
		return
	end
	for gk, g in I.Groups do
		if g.Table == index and s.Group ~= gk then
			if os.clock() - (warned[player] or -math.huge) < I.Warn then
				return
			end
			warned[player] = os.clock()
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local best, far = nil, 40
			for _, one in Jail.crowd do
				local k = one.who.Key
				if root and not one.guard and (g.Boss == k or table.find(g.Members, k)) and one.person:alive() then
					local d = (one.person.root.Position - root.Position).Magnitude
					if d < far then
						best, far = one, d
					end
				end
			end
			if best then
				best.person:say(pick(L.Wrong))
			end
			Remotes.notify(player, "That's " .. g.Name .. "'s table.")
			Inside.add(player, -I.Lose.Table, "a table")
			return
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
							seat:GetPropertyChangedSignal("Occupant"):Connect(function()
								local humanoid = seat.Occupant
								local player = humanoid and Players:GetPlayerFromCharacter(humanoid.Parent)
								if player then
									sat(player, seat:GetAttribute("Table"))
								end
							end)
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
	Players.PlayerRemoving:Connect(function(player)
		warned[player] = nil
	end)
end

return Inside
