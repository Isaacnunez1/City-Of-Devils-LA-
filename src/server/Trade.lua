--[[
	Trade: how every shop is doing. Business goes up and down by itself, but it also
	listens: neighbors coming in, what players buy, broken windows. A shop having a
	good week has full shelves and fair prices. One that's going under has neither.
	How each shop is doing is saved for the whole city, so it carries over between servers.
]]

local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Trade = {}

local rng = Random.new()
local shops = {} -- [name] = { luck, trend, left = { [item] = n }, came, spent, hurt, saved }
local store, loaded = nil, false

local WORDS = {
	good = { "Can't keep the shelves full this week.", "Business is good. Knock on wood.", "Busy all day. What you need?" },
	slow = { "You're the third person in here all day.", "Slow week. Everybody's broke.", "Distributor wants cash up front now. That's why it looks like this." },
	bad = { "I don't know how much longer I can keep this place open.", "Two months behind on the rent. Buy something.", "My kids tell me to sell it. Who's gonna buy it?" },
}

function Trade.add(name)
	local luck = rng:NextNumber(-0.5, 0.5)
	shops[name] = { luck = luck, saved = luck, trend = rng:NextNumber(-1, 1), left = {}, came = 0, spent = 0, hurt = 0 }
end

-- -1 = about to close, 1 = best week of the year. Vendors without a shop are always fine.
function Trade.luck(name)
	local shop = shops[name]
	return shop and shop.luck or 0
end

function Trade.price(name, base)
	local price = base * (1 - Trade.luck(name) * Config.TradePrices)
	local step = base >= 60 and 5 or 1
	return math.max(1, math.round(price / step) * step)
end

-- How many are on the shelf today, or nil if they never run out.
function Trade.left(name, item, base, usual)
	local shop = shops[name]
	if not shop then
		return nil
	end
	local left = shop.left[item]
	if not left then
		usual = usual or base <= 5 and 16 or base <= 25 and 9 or base <= 120 and 4 or 2
		left = math.max(math.round(usual * (0.75 + shop.luck * 0.55) * rng:NextNumber(0.7, 1.25)), 0)
		if rng:NextNumber() < 0.04 - shop.luck * 0.28 then
			left = 0
		end
		shop.left[item] = left
	end
	return left
end

function Trade.sold(name, item, price)
	local shop = shops[name]
	if shop then
		shop.spent += price
		if shop.left[item] then
			shop.left[item] = math.max(shop.left[item] - 1, 0)
		end
	end
end

-- A neighbor came in and bought something.
function Trade.visit(name)
	local shop = shops[name]
	if not shop then
		return
	end
	shop.came += 1
	for item, left in shop.left do
		if left > 3 and rng:NextNumber() < 0.5 then
			shop.left[item] = left - 1
			break
		end
	end
end

-- Broken glass, a wrecked store. amount = how much of their luck it costs them.
function Trade.hurt(name, amount)
	if shops[name] then
		shops[name].hurt += amount
	end
end

-- What the owner says about it, or nil when it's just another week.
function Trade.word(name)
	local luck = Trade.luck(name)
	local list = luck > 0.4 and WORDS.good or luck < -0.65 and WORDS.bad or luck < -0.25 and WORDS.slow
	return list and list[rng:NextInteger(1, #list)] or nil
end

local function morning(day) -- the truck comes, and yesterday gets added up
	for _, shop in shops do
		if day % 7 == 1 then
			shop.trend = rng:NextNumber(-1, 1) -- a new week
		end
		local change = rng:NextNumber(-0.08, 0.08) + shop.trend * 0.07 - shop.luck * 0.06
			+ math.min(shop.came, 8) * 0.008 + math.min(shop.spent / 800, 0.12) - math.min(shop.hurt, 0.6)
		shop.luck = math.clamp(shop.luck + change, -1, 1)
		shop.came, shop.spent, shop.hurt = 0, 0, 0
		table.clear(shop.left)
	end
end

-- Other servers have their own shoppers, so add what changed here instead of writing over theirs.
local function save()
	if not loaded then
		return
	end
	local moved, any = {}, false
	for name, shop in shops do
		moved[name] = shop.luck - shop.saved
		any = any or math.abs(moved[name]) > 0.001
	end
	if not any then
		return
	end
	local ok, now = pcall(store.UpdateAsync, store, "Trade", function(old)
		old = old or {}
		for name, by in moved do
			old[name] = math.clamp((old[name] or shops[name].saved) + by, -1, 1)
		end
		return old
	end)
	if ok and now then
		for name, shop in shops do
			shop.luck = now[name] or shop.luck
			shop.saved = shop.luck
		end
	end
end

function Trade.init()
	workspace:GetAttributeChangedSignal("Day"):Connect(function()
		morning(workspace:GetAttribute("Day"))
		save()
	end)
	game:BindToClose(save)
	task.spawn(function()
		local ok, old = pcall(function()
			store = DataStoreService:GetDataStore("City_v1")
			return store:GetAsync("Trade")
		end)
		loaded = ok -- if we couldn't read it, never write over it
		for name, shop in shops do
			if ok and old and old[name] then
				shop.luck, shop.saved = old[name], old[name]
				table.clear(shop.left)
			end
		end
	end)
end

return Trade
