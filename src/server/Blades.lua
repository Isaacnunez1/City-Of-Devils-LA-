--[[
	Blades: who's holding in County (Cellblock.Blades).
	- About a third of the inmates have one on them any given day (one.blade), dealt again every night.
	- In a long fight between two of them, one can pull it (Trouble.pull: it goes like a hit in the yard,
	  Rec.stab). Fighting you, somebody with one might too (Blades.onYou, from Server.Block).
	- COs search inmates (Officers.frisk): a blade is the hole for them as well.
	- Knock out somebody who had one and it's yours. Or Vince sells you one, or you grind a toothbrush
	  down in your cell (Server.Hustle).
	Test hooks: Blades.deal(share), Blades.state().
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local B = require(ReplicatedStorage.Shared.Cellblock).Blades
local Goods = require(ReplicatedStorage.Shared.Goods)
local Brawl = require(script.Parent.Brawl)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Jail = require(script.Parent.Jail)
local Officers = require(script.Parent.Officers)
local Rec = require(script.Parent.Rec)
local Remotes = require(script.Parent.Remotes)
local Rules = require(script.Parent.Rules)
local Trouble = require(script.Parent.Trouble)

local L = B.Lines

local Blades = {}

local rng = Random.new()
local lastPull = -math.huge
local log = {}

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function note(text)
	table.insert(log, 1, text)
	log[12] = nil
end

function Blades.deal(share)
	for _, one in Jail.crowd do
		if not one.guard and not one.post then
			one.blade = rng:NextNumber() < (share or B.Carry)
		end
	end
end

-- Two of them have been at it a while: a, b, swings so far. True if a blade came out.
Trouble.pull = function(a, b, n)
	if n < B.After or Trouble.busy() or Jail.locked() or os.clock() - lastPull < B.Every or rng:NextNumber() > B.Pull then
		return false
	end
	local from, to = a, b
	if not from.blade then
		from, to = b, a
	end
	if not from.blade or not from.group or not to.group then
		return false
	end
	lastPull = os.clock()
	from.blade = false
	from.person.model:SetAttribute("Fists", nil)
	to.person.model:SetAttribute("Fists", nil)
	note(from.who.Name .. " cut " .. to.who.Name)
	task.spawn(Rec.stab, from, to, from.group, to.group)
	return true
end

-- Somebody's fighting you: maybe he's done using his hands.
function Blades.onYou(one, player)
	if not one.blade or rng:NextNumber() > B.OnYou then
		return
	end
	task.wait(rng:NextNumber(4, 8))
	if one.person:alive() and Brawl.busy(one.person) and not one.person.humanoid.PlatformStand and not one.stop and Jail.inside(player)
		and not player:GetAttribute("KnockedOut") and not player:GetAttribute("Downed") then
		note(one.who.Name .. " cut a player")
		one.person:say(pick(L.Pull))
		Trouble.stick(one, player)
	end
end
Jail.pulls = Blades.onYou

-- A CO and an inmate against the wall.
Officers.frisk = function(guard, one)
	if one.group == nil or not Trouble.free(one) or one.eats or guard.busy or rng:NextNumber() > B.Frisk then
		return
	end
	guard.busy = true
	Trouble.hold(one)
	guard.person:say(pick(L.Frisk))
	one.person:hold(true)
	one.person.model:SetAttribute("Act", "HandsUp")
	guard.person:go(one.person.root.Position + (guard.person.root.Position - one.person.root.Position).Unit * 2.6, 8)
	if guard.person:alive() and one.person:alive() then
		guard.person:face(one.person.root.Position)
		guard.person.model:SetAttribute("Act", "Push")
		task.wait(3)
		guard.person.model:SetAttribute("Act", nil)
	end
	if one.person:alive() then
		one.person.model:SetAttribute("Act", nil)
	end
	local had = one.blade
	one.blade = false
	guard.busy = nil
	Trouble.release(one)
	note("frisked " .. one.who.Name .. (had and ": blade" or ""))
	guard.person:say(pick(had and L.Found or L.Clean))
	if had then
		Rules.take(guard, one)
	end
end

local function sell(player, one, say, rest)
	Dialog.open(player, one.person.root, one.who.Name, L.Offer, {
		{ "books", "$" .. B.Price .. " off my books" }, { "soups", B.Soups .. " soups" }, { "talk", "Something else" }, { "leave", "I'm good" },
	}, function(key)
		local jail = Jail.inside(player)
		if not jail then
			return
		elseif key == "talk" then
			rest()
			return
		elseif Jail.watching(player) then
			say(L.NotNow)
			return
		elseif key == "soups" and Goods.count(Inventory.goods(player), "Soup") < B.Soups then
			say(L.Soups)
			return
		elseif key == "books" and (jail.Books or 0) < B.Price then
			say(L.Books)
			return
		elseif not Inventory.addWeapon(player, "Shank", 1) then
			say(L.Full)
			return
		end
		if key == "soups" then
			Inventory.takeGoods(player, "Soup", B.Soups)
		else
			Jail.fromBooks(player, B.Price, "something from " .. one.who.Name)
		end
		say(pick(L.Sold))
		Remotes.notify(player, L.Got)
	end)
end

function Blades.state()
	local list = {}
	for _, one in Jail.crowd do
		if one.blade then
			table.insert(list, one.who.Name)
		end
	end
	return table.concat(list, ",") .. " | " .. table.concat(log, "; ")
end

function Blades.init()
	Jail.hustle[B.By] = sell
	local before = Jail.onPhase
	Jail.onPhase = function(now, was)
		if before then
			task.spawn(before, now, was)
		end
		if now == "Lockdown" then
			Blades.deal()
		end
	end
	local knocked = Brawl.onKnock
	Brawl.onKnock = function(fromModel, model)
		if knocked then
			knocked(fromModel, model)
		end
		local player = Players:GetPlayerFromCharacter(fromModel)
		if not player or not Jail.inside(player) then
			return
		end
		for _, one in Jail.crowd do
			if one.blade and one.person.model == model then
				if Inventory.addWeapon(player, "Shank", 1) then
					one.blade = false
					Remotes.notify(player, L.Took)
				end
				return
			end
		end
	end
	task.spawn(function() -- whoever just walked in
		while true do
			task.wait(5)
			for _, one in Jail.crowd do
				if one.blade == nil and not one.guard and not one.post then
					one.blade = rng:NextNumber() < B.Carry
				end
			end
		end
	end)
end

return Blades
