--[[
	Broker: Silvio, behind the glass at the check-cashing place in Palmera Plaza. Hand him cash
	(dirty or not) and he puts it into made-up coins (Shared.Coins) in your Wallet app, keeping
	Coins.Fee. He takes up to Coins.Week from one person a week. Selling happens on the phone:
	whatever the coins are worth at that moment lands in your bank, clean.
	Saved as data.Wallet = { [coin id] = how many } and data.Broke = { W = week, N = taken }.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Coins = require(ReplicatedStorage.Shared.Coins)
local Data = require(script.Parent.Data)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local People = require(script.Parent.People)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Use = require(script.Parent.Use)

local Broker = {}

local V3 = Vector3.new
local SPOT = V3(273, 1.2, 37.6) -- behind the counter, Palmera Plaza unit 4 (CHECK CASHING)
local LOOK = V3(273, 1.2, 20) -- out through the glass at the door
local SEED = 7311
local NEAR = 260
local rng = Random.new()
local person

local L = {
	First = "You need money somewhere the bank don't look. I turn cash into coins. I keep twenty percent. That's the price of quiet.",
	Back = { "You again. What are we doing?", "Talk to me.", "Coins are moving today. You in?" },
	How = "Give me cash, I put it in coins, they sit in your phone. Wallet app. When you sell, it goes to your bank clean. What it's worth when you sell, that's what you get. Could be more, could be less. Watch the news.",
	Full = "That's all I take from one person this week. Too much at once, people notice.",
	Broke = { "Come back with some cash.", "Your pockets are empty, man." },
	Done = { "Done. Check your phone.", "It's in your wallet. Don't stare at it all day.", "There. Now forget you were here." },
	Small = "I don't get out of bed for less than $%d.",
}

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function money(n)
	return "$" .. tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

local function now()
	return os.time()
end

local function priceText(p)
	return p >= 10 and ("$%.2f"):format(p) or ("$%.3f"):format(p)
end

-- How much more cash he'll take from you this week.
function Broker.left(player)
	local data = Data.get(player)
	if not data then
		return 0
	end
	local week = os.date("!%Y-%W")
	if not data.Broke or data.Broke.W ~= week then
		data.Broke = { W = week, N = 0 }
	end
	return math.max(Coins.Week - data.Broke.N, 0)
end

-- What the phone needs: your coins and his room this week.
local function state(player)
	local data = Data.get(player)
	if not data then
		return nil
	end
	return { Wallet = data.Wallet or {}, Left = Broker.left(player), Week = Coins.Week, Fee = Coins.Fee }
end

local function send(player, said)
	local s = state(player)
	if s then
		Remotes.Wallet:FireClient(player, s, said)
	end
end

local function buy(player, amount, id, made)
	local data = Data.get(player)
	local coin = Coins.BY[id]
	if not data or not coin then
		return
	end
	amount = math.min(math.floor(amount), Inventory.cash(player), Broker.left(player))
	if amount < Coins.Least then
		made:say(L.Small:format(Coins.Least))
		return
	end
	local price = Coins.price(id, now())
	if price <= 0 or not Inventory.takeCash(player, amount, "Silvio: into " .. coin.Name) then
		return
	end
	data.Broke.N += amount
	local units = amount * (1 - Coins.Fee) / price
	data.Wallet = data.Wallet or {}
	data.Wallet[id] = (data.Wallet[id] or 0) + units
	made:say(pick(L.Done))
	send(player, ("%s of %s at %s. Silvio kept %s."):format(
		units >= 100 and ("%d"):format(math.floor(units)) or ("%.2f"):format(units), coin.Id, priceText(price), money(amount * Coins.Fee)))
end

local function talk(player, made, root)
	local data = Data.get(player)
	if not data then
		return
	end
	local line = data.MetBroker and pick(L.Back) or L.First
	data.MetBroker = true
	Dialog.open(player, root, "Silvio", line, {
		{ "buy", "Put some cash into coins" },
		{ "how", "How does this work?" },
		{ "leave", "Never mind" },
	}, function(key)
		if key == "how" then
			made:say(L.How)
			return
		end
		local left = math.min(Broker.left(player), Inventory.cash(player))
		if Broker.left(player) <= 0 then
			made:say(L.Full)
			return
		elseif Inventory.cash(player) < Coins.Least then
			made:say(pick(L.Broke))
			return
		end
		local choices = {}
		for _, n in Coins.Amounts do
			if n < left then
				table.insert(choices, { tostring(n), money(n) })
			end
		end
		table.insert(choices, { tostring(left), "All of it (" .. money(left) .. ")" })
		table.insert(choices, { "leave", "Never mind" })
		Dialog.open(player, root, "Silvio", ("How much? I can take %s more from you this week."):format(money(Broker.left(player))), choices, function(amountKey)
			local amount = tonumber(amountKey)
			if not amount then
				return
			end
			local coinChoices = {}
			for _, coin in Coins.LIST do
				table.insert(coinChoices, { coin.Id, ("%s, %s"):format(coin.Name, priceText(Coins.price(coin.Id, now()))) })
			end
			table.insert(coinChoices, { "leave", "Never mind" })
			Dialog.open(player, root, "Silvio", "Which one? Check the news first if you're smart.", coinChoices, function(id)
				buy(player, amount, id, made)
			end)
		end)
	end)
end

local function needed()
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - SPOT).Magnitude < NEAR then
			return true
		end
	end
	return false
end

local function body()
	local want = needed()
	if want and not (person and person:alive() and person.model.Parent) then
		local ok, made = pcall(People.make, SPOT + V3(0, 3, 0), SEED, "him")
		if not ok or not made then
			return
		end
		person = made
		task.delay(1, function()
			if person == made then
				made:face(LOOK)
			end
		end)
		local root = made.root
		local prompt = Use.first(Use.prompt(root, "Talk", "Silvio", 0.3))
		prompt.MaxActivationDistance = 9 -- across the counter
		Use.on(prompt, root, function(player)
			if person ~= made then
				return
			end
			talk(player, made, root)
		end)
	elseif not want and person then
		if person.model.Parent then
			person.model:Destroy()
		end
		person = nil
	end
end

function Broker.init()
	Security.on(Remotes.Wallet, { rate = 3, burst = 6, types = { "string", "string", "number" } }, function(player, what, id, share)
		if what == "get" then
			send(player)
			return
		end
		if what ~= "sell" or player:GetAttribute("NoPhone") then
			return
		end
		local data = Data.get(player)
		local coin = Coins.BY[id]
		if not data or not coin or not data.Wallet or not data.Wallet[id] or share ~= share then
			return
		end
		share = math.clamp(share, 0, 1)
		local units = data.Wallet[id] * share
		local price = Coins.price(id, now())
		local worth = math.floor(units * price)
		if worth < 1 then
			send(player, "Not worth anything yet.")
			return
		end
		data.Wallet[id] -= units
		if data.Wallet[id] * price < 1 then
			data.Wallet[id] = nil -- dust
		end
		Inventory.addBank(player, worth, "Sold " .. coin.Name)
		send(player, ("Sold for %s. It's in your bank."):format(money(worth)))
	end)
	task.spawn(function()
		while true do
			task.wait(2)
			local ok, err = pcall(body)
			if not ok then
				warn("Broker body: " .. tostring(err))
			end
		end
	end)
end

return Broker
