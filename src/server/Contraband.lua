--[[
	Contraband: getting things into County, and not getting caught with them (Cellblock.Goods).
	- Officer Vance takes money from your bank and leaves it behind the loose block in your cell a while
	  later. Your crew can do the same from outside through Sal (his fourth answer). Sometimes it's found on the way.
	- What's on its way is jail.Coming = { Key, T }; what's waiting behind the block is jail.Wall (list of keys),
	  handed over when you open the block (Contraband.claim, from Server.Hustle).
	- A phone in your hand (Remotes.PhoneUp says it's out) with a CO looking at you: he comes and takes it.
	  Put it away quick enough and he lets it go.
	Test hooks: Contraband.order(player, key), Contraband.land(player, sure), Contraband.state(player).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local G = require(ReplicatedStorage.Shared.Cellblock).Goods
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Jail = require(script.Parent.Jail)
local Moderation = require(script.Parent.Moderation)
local Officers = require(script.Parent.Officers)
local Orgs = require(script.Parent.Orgs)
local Phone = require(script.Parent.Phone)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)

local L = G.Lines

local Contraband = {}

local rng = Random.new()
local up = {} -- [player] = the phone's in their hand
local seen = {} -- [player] = seconds a CO has been looking at it
local chased = {} -- [player] = true while one's coming for it

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

function Contraband.order(player, key)
	local jail = Jail.inside(player)
	if not jail or jail.Coming or not G.Items[key] then
		return false
	end
	jail.Coming = { Key = key, T = rng:NextInteger(G.Wait[1], G.Wait[2]) }
	return true
end

function Contraband.land(player, sure)
	local jail = Jail.inside(player)
	local coming = jail and jail.Coming
	if not coming then
		return
	end
	jail.Coming = nil
	if not sure and rng:NextNumber() < G.Lost then
		Remotes.notify(player, L.Lost)
		return
	end
	jail.Wall = jail.Wall or {}
	table.insert(jail.Wall, coming.Key)
	Remotes.notify(player, L.Here)
end

-- Opening the block: what was left there goes to you, as far as your pockets allow.
function Contraband.claim(player)
	local jail = Jail.inside(player)
	if not jail or not jail.Wall or #jail.Wall == 0 then
		return
	end
	local got, stays = {}, {}
	for _, key in jail.Wall do
		local item = G.Items[key]
		if not item then
			continue
		elseif item.Phone then
			jail.Phone = true
			Jail.show(player)
			table.insert(got, L.GotPhone)
		elseif item.Weapon then
			local ok = Inventory.addWeapon(player, item.Weapon, 1)
			table.insert(ok and got or stays, ok and L.GotBlade or key)
		else
			local ok = true
			for kind, n in item.Give do
				ok = ok and Inventory.room(player, kind) >= n * 1.5
			end
			if ok then
				for kind, n in item.Give do
					Inventory.addGoods(player, kind, n)
				end
			end
			table.insert(ok and got or stays, ok and item.Name:lower() or key)
		end
	end
	jail.Wall = #stays > 0 and stays or nil
	if #got > 0 then
		Remotes.notify(player, L.Got:format(table.concat(got, ", ")))
	end
	if #stays > 0 then
		Remotes.notify(player, L.Full)
	end
end
Jail.claim = Contraband.claim

local function menu()
	local choices = {}
	for _, key in G.Order do
		table.insert(choices, { key, G.Items[key].Name .. ", $" .. G.Items[key].Price })
	end
	table.insert(choices, { "leave", "Forget it" })
	return choices
end

local function bent(player, one, say, rest) -- the officer
	local jail = Jail.inside(player)
	Dialog.open(player, one.person.root, one.who.Name, L.Offer, {
		{ "yes", "What can you get?" }, { "talk", "Something else" }, { "leave", "I don't know what you mean" },
	}, function(key)
		if key == "talk" then
			rest()
		elseif key == "yes" and Jail.inside(player) == jail then
			if jail.Coming then
				say(L.Busy)
				return
			end
			Dialog.open(player, one.person.root, one.who.Name, L.Pick, menu(), function(what)
				local item = G.Items[what]
				if not item or Jail.inside(player) ~= jail or jail.Coming then
					return
				elseif not Inventory.payBill(player, item.Price, "A favor in County") then
					say(L.Broke)
					return
				end
				Contraband.order(player, what)
				Moderation.log("Jail", "Paid an officer for " .. what, player)
				say(L.Ok)
			end)
		end
	end)
end

-- Sal's fourth answer, from outside.
Jail.sendIn = function(player, other)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local jail = Jail.inside(other)
	if not root or not jail then
		return
	elseif jail.Coming then
		Phone.text(player, "Bonds", L.Busy)
		return
	end
	Dialog.open(player, root, "Sal", L.SendAsk:format(other.DisplayName), menu(), function(what)
		local item = G.Items[what]
		if not item or Jail.inside(other) ~= jail or jail.Coming then
			return
		elseif not Orgs.payFor(player, item.Price, "Something for " .. other.DisplayName) then
			Phone.text(player, "Bonds", L.SendBroke:format(item.Price))
			return
		end
		Contraband.order(other, what)
		Moderation.log("Jail", "Sent " .. what .. " in to " .. other.Name, player)
		Phone.text(player, "Bonds", L.SendOk:format(other.DisplayName))
	end)
end

-- He saw it.
local function seize(player, guard)
	chased[player] = true
	local jail = Jail.inside(player)
	guard.busy = true
	guard.person:hold(false)
	guard.person:say(pick(L.See))
	local ok = Officers.reach(guard, function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		return root and jail and Jail.inside(player) == jail and root.Position or nil
	end, 14, 5, 9)
	if ok and jail.Phone and Jail.inside(player) == jail then
		guard.person:face(player.Character.HumanoidRootPart.Position)
		guard.person:say(pick(L.Give))
		jail.Phone = nil
		Jail.show(player)
		Jail.knock(player, -G.Adds)
		Remotes.notify(player, L.Took)
		Moderation.log("Jail", "Caught with a phone", player)
		task.wait(2)
	elseif jail and Jail.inside(player) == jail then
		Remotes.notify(player, L.Hid)
	end
	guard.busy = nil
	seen[player], chased[player] = nil, nil
end

function Contraband.state(player)
	local jail = Jail.inside(player)
	return jail and { phone = jail.Phone, up = up[player], seen = seen[player], coming = jail.Coming and jail.Coming.Key .. " " .. jail.Coming.T, wall = jail.Wall and table.concat(jail.Wall, ",") }
end

function Contraband.init()
	Jail.hustle[G.By] = bent
	Security.on(Remotes.PhoneUp, { rate = 5, burst = 10, types = { "boolean" } }, function(player, yes)
		up[player] = yes and Jail.inside(player) ~= nil or nil
	end)
	task.spawn(function()
		local second = 0
		while true do
			task.wait(0.35)
			second += 0.35
			local whole = second >= 1
			second = whole and second - 1 or second
			for _, player in Players:GetPlayers() do
				local jail = Jail.inside(player)
				if not jail then
					up[player], seen[player] = nil, nil
					continue
				end
				if whole and jail.Coming then
					jail.Coming.T -= 1
					if jail.Coming.T <= 0 and not Jail.booking(player) and not player:GetAttribute("InHole") and not player:GetAttribute("Transfer") then
						Contraband.land(player)
					end
				end
				local guard = up[player] and jail.Phone and not chased[player] and not Jail.exempt(player) and Jail.watching(player)
				if guard and not guard.busy and not guard.post then
					seen[player] = (seen[player] or 0) + 0.35
					if seen[player] >= G.Seen then
						task.spawn(seize, player, guard)
					end
				else
					seen[player] = nil
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		up[player], seen[player], chased[player] = nil, nil, nil
	end)
end

return Contraband
