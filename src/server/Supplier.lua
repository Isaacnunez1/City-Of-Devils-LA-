--[[
	Supplier: Chuy, behind the gas station on 7th. He sells machine crates, seeds,
	soil and empty cans, and takes finished Redline off your hands at a bad price.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Goods = require(ReplicatedStorage.Shared.Goods)
local County = require(ReplicatedStorage.Shared.County)
local Data = require(script.Parent.Data)
local Remotes = require(script.Parent.Remotes)
local Counter = require(script.Parent.Counter)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)
local Phone = require(script.Parent.Phone)
local Use = require(script.Parent.Use)
local Orgs = require(script.Parent.Orgs)
local Help = require(script.Parent.Help)

local Supplier = {}

local stand -- the part you walk up to

-- What a can is worth: better octane, better money.
function Supplier.canPrice(base, octane)
	return math.max(1, math.floor(base * (1 + (octane - 90) * Config.OctaneBonus) + 0.5))
end

local function offer(player)
	local total = 0
	local data = Data.get(player)
	local base = Config.WholesalePrice * (data and data.Vouched and County.VouchPay or 1) -- somebody in County put in a word
	for _, entry in Inventory.goods(player) do
		if entry.K == "Can" then
			total += Supplier.canPrice(base, entry.Q or 90) * entry.N
		end
	end
	return total, Goods.count(Inventory.goods(player), "Can")
end

-- What Nene has you on, and what it takes: those are marked until you have one.
local NEED = { gear = { "Pot", "Soil", "Seeds" }, plant = { "Pot", "Soil", "Seeds" }, press = { "Press", "CanningBench", "EmptyCan" }, cans = { "EmptyCan" } }
local sellAll -- below
local shop = {
	Title = "Chuy",
	List = function(player)
		local story = player:GetAttribute("Story") -- their first hour (Server.Primer): just the starter gear, what they came for first
		local need = NEED[story or ""] or {}
		local list, rest = {}, {}
		for _, kind in story and Config.StarterGear or Config.SupplierStock do
			local wanted = table.find(need, kind) ~= nil
			table.insert(wanted and list or rest, { K = kind, Price = Items[kind].Price, Need = wanted and Goods.count(Inventory.goods(player), kind) == 0 })
		end
		table.move(rest, 1, #rest, #list + 1, list)
		return list
	end,
	Pay = function(player, price, what)
		return Orgs.payFor(player, price, what)
	end,
	Sell = function(player)
		local total, count = offer(player)
		return count > 0 and ("Sell %d %s  $%d"):format(count, count == 1 and "can" or "cans", total) or nil
	end,
	OnSell = function(player)
		sellAll(player)
	end,
}

local function ready(player)
	return Use.alive(player) and not player:GetAttribute("OnDuty") and stand ~= nil and Use.near(player, stand)
end

function Supplier.init()
	local npc = workspace:WaitForChild("Supplier", 10)
	if not npc then
		return
	end
	stand = npc:FindFirstChild("HumanoidRootPart") or npc.PrimaryPart or npc:FindFirstChildWhichIsA("BasePart", true)
	Use.idle(npc)
	shop.Part = stand
	local look, help = Use.first(Use.prompt(stand, "See what he's got", "Chuy")), Use.first(Use.prompt(stand, "I need some help", "Chuy", 0, Enum.KeyCode.R))
	look.MaxActivationDistance, help.MaxActivationDistance = 7.5, 7.5 -- (not through the wall into Diablo Mart)
	Use.on(look, stand, function(player)
		if player:GetAttribute("OnDuty") then
			Remotes.Say:FireAllClients(npc, "I sell plants, officer. Regular plants.")
			return
		end
		Phone.add(player, "Supplier")
		Counter.show(player, shop)
	end)

	Use.on(help, stand, function(player)
		local function say(line)
			Remotes.Say:FireAllClients(npc, line)
		end
		if player:GetAttribute("OnDuty") then
			say("Help? Call 911. Oh, wait.")
			return
		end
		Help.ask(player, stand, say)
	end)

	sellAll = function(player)
		local total, count = offer(player)
		if count == 0 or not ready(player) then
			return
		end
		Inventory.takeGoods(player, "Can", count)
		Inventory.addCash(player, total, "Sold " .. count .. " cans to the supplier", "crime")
		Protection.crime(player, "sold Redline", "Redline")
		require(script.Parent.Primer).did(player, "sold")
	end

	Phone.onAsk("Supplier", function(player, index)
		if index == 1 then
			Phone.text(player, "Supplier", "Behind the gas station on 7th. Where I always am.")
			Remotes.Waypoint:FireClient(player, stand.Position, "Chuy", nil, "light")
		else
			Phone.text(player, "Supplier", ("$%d a can if it's 90 octane. More if it's better. You want real money, sell it on the street."):format(Config.WholesalePrice))
		end
	end)
end

return Supplier
