--[[
	Counter: buying things from somebody, the same way everywhere (owner, Dec 19: pictures, words, prices,
	and dragging it where you want it): the shelves in the shops (Server.Stores), Chuy (Server.Supplier) and
	Lefty (Server.World). Client.Counter draws it. Clothes and haircuts have their own window (Client.Stock).
	  Counter.show(player, shop): shop = {
	    Title, Part = where you have to stand,
	    List = function(player) -> { { K = item, Price, Left = how many or nil, Need = true } },
	    Pay = function(player, price, what) -> true if they paid,
	    Sold = function(player, kind, price, n) after it, or nil,
	    Sell = function(player) -> text on the sell button, or nil; OnSell = function(player),
	  }
	What you buy goes in your pockets or your bag, then in a crate in your arms (Server.Crates), or on the
	ground in front of you (Server.Drops).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Crates = require(script.Parent.Crates)
local Drops = require(script.Parent.Drops)
local Inventory = require(script.Parent.Inventory)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Use = require(script.Parent.Use)

local Counter = {}
local at = {} -- [player] = the shop they have open

local function view(player, shop)
	local list = {}
	for _, item in shop.List(player) do
		table.insert(list, { K = item.K, Price = item.Price, Left = item.Left, Need = item.Need })
	end
	return { Title = shop.Title, At = shop.Part.Position, List = list, Sell = shop.Sell and shop.Sell(player) or nil }
end

function Counter.show(player, shop)
	at[player] = shop
	Remotes.Counter:FireClient(player, view(player, shop), true)
end

local function refresh(player)
	if at[player] then
		Remotes.Counter:FireClient(player, view(player, at[player]), false)
	end
end

-- Puts n of something in their pockets. Guns are loaded, magazines are full.
local function give(player, kind, n)
	local def = Items[kind]
	if def.Kind == "Weapon" then
		return Inventory.addWeapon(player, kind, def.StartAmmo)
	end
	Crates.deliver(player, kind, n, def.Rounds)
	return true
end

local function buy(player, kind, n, floor)
	local shop, def = at[player], Items[kind]
	local item
	for _, one in shop.List(player) do
		if one.K == kind then
			item = one
		end
	end
	if not item or not def then
		return
	end
	n = math.clamp(math.floor(n), 1, def.Kind == "Weapon" and 1 or 10)
	if item.Left then
		if item.Left < 1 then
			Remotes.notify(player, "They're out of that. Try tomorrow.")
			return
		end
		n = math.min(n, item.Left)
	end
	if floor then
		if not Drops.canLay(player) then
			Remotes.notify(player, "There's no room on the floor here.")
			return
		end
	elseif def.Kind == "Weapon" then
		if Inventory.weaponCount(player) >= Config.MaxWeapons then
			Remotes.notify(player, "You can't carry more than " .. Config.MaxWeapons .. " weapons. Drag it out of the window to set it down.")
			return
		end
	elseif Inventory.room(player, kind) < n and Inventory.box(player) and not Drops.canLay(player) then
		Remotes.notify(player, "Your arms are full. Put that crate somewhere first.")
		return
	end
	local price = item.Price * n
	if not shop.Pay(player, price, "Bought " .. (n > 1 and n .. " x " or "") .. def.Name) then
		Remotes.notify(player, Goods.money(price) .. ", cash. You're short.")
		return
	end
	if floor then
		Drops.lay(player, kind, n, def.Rounds)
	else
		give(player, kind, n)
	end
	if shop.Sold then
		shop.Sold(player, kind, price, n)
	end
end

function Counter.init()
	local function ready(player)
		local shop = at[player]
		return shop ~= nil and Use.alive(player) and not player:GetAttribute("OnDuty") and shop.Part.Parent ~= nil and Use.near(player, shop.Part)
	end
	Security.on(Remotes.CounterBuy, { rate = 5, burst = 10, types = { "string", "number", "boolean" } }, function(player, kind, n, floor)
		if n ~= n or not ready(player) then
			return
		end
		buy(player, kind, n, floor)
		refresh(player)
	end)
	Security.on(Remotes.CounterSell, { rate = 2, burst = 4, types = {} }, function(player)
		local shop = at[player]
		if ready(player) and shop.OnSell then
			shop.OnSell(player)
			refresh(player)
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		at[player] = nil
	end)
end

return Counter
