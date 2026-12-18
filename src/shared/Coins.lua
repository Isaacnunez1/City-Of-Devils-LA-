--[[
	Coins: the made-up crypto coins the broker sells (Server.Broker) and the Wallet app shows
	(Client.Wallet). No real coin names, no real money: they only ever turn into in-game dollars.

	A coin's price is a pure function of the clock (Coins.price(id, t)), so every server and every
	phone sees the same number without asking anyone: slow drift, quicker wobble, and news. News is
	the city's gossip about a coin (Coins.news): a listing, a rumor, a seizure. It moves the price at
	once and fades over hours. It's a market you read, not a bet: the price has no house edge and
	you choose when to sell (DESIGN.md section 14).
]]

local Coins = {}

Coins.Fee = 0.2 -- the broker keeps this much of the cash you hand him
Coins.Week = 15000 -- cash he'll take from one person in a week (all coins together)
Coins.Least = 200 -- smallest amount he bothers with
Coins.Amounts = { 1000, 2500, 5000 } -- what the dialog offers, plus "all of it"

Coins.LIST = {
	{
		Id = "DIAB", Name = "Diablo Coin", Base = 42, Swing = 0.32, Seed = 11,
		Color = Color3.fromRGB(206, 54, 38),
		About = "The city's own. Everybody on the block's heard of it.",
	},
	{
		Id = "SMOG", Name = "Smogcoin", Base = 3.2, Swing = 0.5, Seed = 23,
		Color = Color3.fromRGB(150, 140, 110),
		About = "Cheap and wild. Doubles or halves before lunch.",
	},
	{
		Id = "PALM", Name = "Palm Token", Base = 180, Swing = 0.16, Seed = 37,
		Color = Color3.fromRGB(70, 150, 110),
		About = "Slow and steady, mostly. The careful money.",
	},
}
Coins.BY = {}
for _, coin in Coins.LIST do
	Coins.BY[coin.Id] = coin
end

-- News: about one hour in Chance has a story about a coin. Good stories push it up, bad ones down.
Coins.Chance = 0.14
Coins.Fade = 5 * 3600 -- seconds for a story's push to shrink to about a third
Coins.Good = {
	"%s listed on a big overseas exchange",
	"Rumor: a crew at the port is buying %s by the truckload",
	"%s team says new wallets are coming",
	"Chop shops on Tire Row now take %s",
	"Somebody downtown just bought a condo in %s",
}
Coins.Bad = {
	"Cops seize servers tied to %s",
	"Rumor: %s founders skipped town",
	"%s wallets hacked overnight",
	"Big holder dumps %s, price slides",
	"Bank warns customers about %s",
}

-- Smooth noise: the same for a seed and a time everywhere.
local function hash(seed, i)
	return Random.new(seed * 1000003 + i):NextNumber() * 2 - 1
end
local function smooth(seed, x)
	local i = math.floor(x)
	local f = x - i
	f = f * f * (3 - 2 * f)
	return hash(seed, i) * (1 - f) + hash(seed, i + 1) * f
end

-- The story (if any) in hour h for a coin: { t = when, push = how much, text = headline }.
local stories = {}
function Coins.story(coin, h)
	local key = coin.Id .. h
	local found = stories[key]
	if found == nil then
		local rng = Random.new(coin.Seed * 7919 + h)
		found = false
		if rng:NextNumber() < Coins.Chance then
			local good = rng:NextNumber() < 0.5
			local list = good and Coins.Good or Coins.Bad
			found = {
				t = h * 3600 + rng:NextInteger(0, 3599),
				push = (good and 1 or -1) * coin.Swing * rng:NextNumber(0.4, 1.1),
				text = list[rng:NextInteger(1, #list)]:format(coin.Name),
				id = coin.Id,
			}
		end
		stories[key] = found
	end
	return found or nil
end

-- What one coin is worth at time t (unix seconds).
function Coins.price(id, t)
	local coin = Coins.BY[id]
	if not coin then
		return 0
	end
	local s, w = coin.Seed, coin.Swing
	local v = smooth(s, t / 21600) * w * 1.1 -- the big slow tide (6 hours)
		+ smooth(s + 1, t / 5400) * w * 0.55 -- the afternoon (1.5 hours)
		+ smooth(s + 2, t / 1200) * w * 0.25 -- the last few minutes
		+ smooth(s + 3, t / 240) * w * 0.08 -- jitter
	local h = math.floor(t / 3600)
	for back = 0, 24 do
		local story = Coins.story(coin, h - back)
		if story and story.t <= t then
			v += story.push * math.exp(-(t - story.t) / Coins.Fade)
		end
	end
	local p = coin.Base * math.exp(v)
	return p >= 10 and math.floor(p * 100 + 0.5) / 100 or math.floor(p * 1000 + 0.5) / 1000
end

-- The news up to time t, newest first: the last `hours` hours of stories.
function Coins.news(t, hours)
	local list = {}
	local h = math.floor(t / 3600)
	for back = 0, hours do
		for _, coin in Coins.LIST do
			local story = Coins.story(coin, h - back)
			if story and story.t <= t then
				table.insert(list, story)
			end
		end
	end
	table.sort(list, function(a, b)
		return a.t > b.t
	end)
	return list
end

return Coins
