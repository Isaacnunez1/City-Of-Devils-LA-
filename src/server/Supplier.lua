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
local Security = require(script.Parent.Security)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)
local Phone = require(script.Parent.Phone)
local Use = require(script.Parent.Use)
local Orgs = require(script.Parent.Orgs)
local Help = require(script.Parent.Help)

local Supplier = {}

local stand -- the part you walk up to
local selling = {}
for _, kind in Config.SupplierStock do
	selling[kind] = true
end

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

local function open(player)
	local total, count = offer(player)
	Remotes.ShopOpen:FireClient(player, total, count)
end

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
	local shop, help = Use.first(Use.prompt(stand, "See what he's got", "Chuy")), Use.first(Use.prompt(stand, "I need some help", "Chuy", 0, Enum.KeyCode.R))
	shop.MaxActivationDistance, help.MaxActivationDistance = 7.5, 7.5 -- (not through the wall into Diablo Mart)
	Use.on(shop, stand, function(player)
		if player:GetAttribute("OnDuty") then
			Remotes.Say:FireAllClients(npc, "I sell plants, officer. Regular plants.")
			return
		end
		if Phone.add(player, "Supplier") then
			Phone.text(player, "Supplier", "Cash only. You carry it out yourself.")
		end
		open(player)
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

	Security.on(Remotes.ShopBuy, { rate = 5, burst = 10, types = { "string" } }, function(player, kind)
		if not selling[kind] or not ready(player) then
			return
		end
		local def = Items[kind]
		if Inventory.room(player, kind) < 1 then
			Remotes.notify(player, "You can't carry any more.")
			return
		end
		if not Orgs.payFor(player, def.Price, "Bought " .. def.Name) then
			Remotes.notify(player, "$" .. def.Price .. ", cash. You're short.")
			return
		end
		Inventory.addGoods(player, kind, 1) -- (no crime in that: being new ends when you sell what it makes)
	end)

	Security.on(Remotes.ShopSell, { rate = 2, burst = 4, types = {} }, function(player)
		if not ready(player) then
			return
		end
		local total, count = offer(player)
		if count == 0 then
			return
		end
		Inventory.takeGoods(player, "Can", count)
		Inventory.addCash(player, total, "Sold " .. count .. " cans to the supplier", "crime")
		Protection.crime(player, "sold Redline", "Redline")
		require(script.Parent.Primer).did(player, "sold")
		open(player)
	end)

	Phone.onAsk("Supplier", function(player, index)
		if index == 1 then
			Phone.text(player, "Supplier", "Behind the gas station on 7th. Where I always am.")
			Remotes.Waypoint:FireClient(player, stand.Position, "Chuy")
		else
			Phone.text(player, "Supplier", ("$%d a can if it's 90 octane. More if it's better. You want real money, sell it on the street."):format(Config.WholesalePrice))
		end
	end)
end

return Supplier
