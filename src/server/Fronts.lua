--[[
	Fronts: making dirty cash clean. Crime pays in dirty cash (Inventory keeps how much of
	your pocket money is dirty). Things that leave a paper trail, like a car's title or a lease,
	only take clean money, and the bank flags a big dirty deposit.

	The owner of a front business (Config.Clean.Fronts) runs your cash through the books:
	  * as a favor: a slice off the top, a little at a time, ready a few minutes later;
	  * once you've bought into the place: a smaller slice, more at once, paid out as it moves.
	It only moves while you're in the game (no offline production). Saved as data.Fronts.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(script.Parent.Data)
local Inventory = require(script.Parent.Inventory)
local Phone = require(script.Parent.Phone)
local Shops = require(script.Parent.Shops)

local Fronts = {}

local C = Config.Clean
local TICK = 10
local IS = {}
for _, name in C.Fronts do
	IS[name] = true
end

local function money(n)
	return "$" .. tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

local function hour()
	return math.floor(os.time() / 3600)
end

local function recordOf(player, name, make)
	local data = Data.get(player)
	if not data then
		return nil
	end
	data.Fronts = data.Fronts or {}
	if make and not data.Fronts[name] then
		data.Fronts[name] = { N = 0 }
	end
	return data.Fronts[name]
end

-- What the owner says and offers. Returns the line and the choices, or nil (not a front).
local function offer(shop, player)
	if not IS[shop.name] then
		return nil
	end
	local f = recordOf(player, shop.name) or { N = 0 }
	local dirty = Inventory.dirty(player)
	local choices, line = {}, nil
	if f.Own then
		if f.N > 0 then
			line = money(f.N) .. " still going through. It moves when it moves."
		else
			line = "Partner. Books are open."
		end
		if dirty > 0 and f.N < C.Own.Cap then
			table.insert(choices, { "run", "Run some cash through the books" })
		end
	else
		if f.N > 0 then
			line = "I'm still counting yours. Give it a few minutes."
		elseif dirty > 0 then
			line = "Pockets look heavy. Something you need cleaned?"
			table.insert(choices, { "wash", "Can you wash some money for me?" })
		end
		table.insert(choices, { "buy", "I want to buy into this place" })
	end
	return line, choices
end

local function answer(shop, player, key)
	local person = shop.person
	if not IS[shop.name] or not person or not person:alive() then
		return
	end
	local f = recordOf(player, shop.name, true)
	if not f then
		return
	end
	local dirty = Inventory.dirty(player)
	if key == "wash" and not f.Own and f.N == 0 then
		if f.H ~= hour() then
			f.H, f.U = hour(), 0
		end
		local amount = math.min(dirty, C.Walk.Hour - (f.U or 0))
		if amount <= 0 then
			person:say("Not now. Too much going through at once already. Come back later.")
			return
		end
		Inventory.takeCash(player, amount, "Left with " .. shop.owner .. " at " .. shop.name)
		f.N, f.T, f.U = amount, C.Walk.Minutes * 60, (f.U or 0) + amount
		person:say(("%s. I keep %d percent. Give me %d minutes, it'll be in your account."):format(money(amount), math.round(C.Walk.Cut * 100), C.Walk.Minutes))
	elseif key == "buy" and not f.Own then
		if Inventory.clean(player) < C.Own.Price then
			person:say(("A piece of this place is %s. Clean money, it goes on paper. You don't have that."):format(money(C.Own.Price)))
			return
		end
		Inventory.payClean(player, C.Own.Price, "Bought into " .. shop.name)
		f.Own = true
		person:say(("Welcome aboard, partner. Bring it to me and I run it through the books. I keep %d percent."):format(math.round(C.Own.Cut * 100)))
	elseif key == "run" and f.Own then
		local amount = math.min(dirty, C.Own.Cap - f.N)
		if amount <= 0 then
			person:say("Books are full. Let this go through first.")
			return
		end
		Inventory.takeCash(player, amount, "Into the books at " .. shop.name)
		f.N += amount
		person:say(money(amount) .. ". It'll come through clean, a little at a time.")
	end
end

-- Every few seconds, for everybody in the game: the money moves.
local function tick()
	for _, player in Players:GetPlayers() do
		local data = Data.get(player)
		for name, f in data and data.Fronts or {} do
			if (f.N or 0) <= 0 then
				continue
			end
			local who = (Shops.ownerOf and Shops.ownerOf(name) or "The owner") .. " (" .. name .. ")"
			if f.Own then
				local step = math.min(f.N, C.Own.PerMinute * TICK / 60)
				f.N -= step
				f.P = (f.P or 0) + step * (1 - C.Own.Cut)
				if f.P >= 100 or f.N <= 0 then
					local pay = math.floor(f.P)
					f.P -= pay
					Inventory.addBank(player, pay, "Payroll from " .. name)
				end
				if f.N <= 0 then
					f.N, f.P = 0, nil
					Phone.text(player, who, "Books are square. All of it went through.")
				end
			else
				f.T = (f.T or 0) - TICK
				if f.T <= 0 then
					local pay = math.floor(f.N * (1 - C.Walk.Cut))
					Inventory.addBank(player, pay, "Deposit from " .. name)
					f.N, f.T = 0, nil
					Phone.text(player, who, "It's done. " .. money(pay) .. ", clean, in your account. Don't make it a habit.")
				end
			end
		end
	end
end

function Fronts.init()
	Shops.extra(offer, answer)
	task.spawn(function()
		while true do
			task.wait(TICK)
			tick()
		end
	end)
end

return Fronts
