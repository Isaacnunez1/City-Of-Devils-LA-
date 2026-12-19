--[[
	Data: loading and saving each player's profile.

	Session locking: while you're in a server, your save is marked as "open"
	there. Another server refuses to load it until it's released. This blocks
	the classic duplication trick of joining two servers at once.

	Every money movement is written to a ledger, so stolen or duplicated money
	can be traced.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Data = {}

local Saves = require(script.Parent.Saves)

local store = Saves.store("Players_v2")
local profiles = {} -- [player] = { data = table, saving = bool }

local LEDGER_SIZE = 100

local function defaults()
	return {
		Version = 1,
		Cash = 0, -- carried: lost when you die
		Bank = 0, -- safe
		Dirty = 0, -- how much of Cash is dirty: crime money that hasn't been cleaned (Fronts)
		Hideouts = {}, -- { [spot id] = { Until, S } } rented from Nestor (Hideouts)
		Wallet = {}, -- { [coin id] = how many } from Silvio the broker (Broker, Shared.Coins)
		Ship = {}, -- { Next, Met, Order = { N, Left, Until } } Teo's drum orders by sea (ShipRun)
		Fronts = {}, -- { [shop] = { N = dirty cash being cleaned there, T, Own, D, U } } (Fronts)
		Weapons = {}, -- { { Id, Kind, Ammo } }
		Protected = true, -- new-player protection until the first crime
		Contacts = {},
		Food = 100, -- and water: both run down (Needs)
		Water = 100,
		Courier = { N = 0, Trust = 0 }, -- packages delivered, how much Beto trusts you (Deliveries)
		Work = { N = 0 }, -- the last shift you worked: Job, Last (when), N (rounds ever) (Jobs)
		Customers = {}, -- { [name] = { N = orders you came through on } }
		Clients = {}, -- Beto's clients: { [key] = { N = boxes, Like } } (Clients)
		Cars = {}, -- { { Id, Kind, Tint, Trunk = { Items, Cash, Guns } } } (Cars). CarOut = the one on the street
		Goods = {}, -- { { K, N, Q } }: what's in your pockets
		Impound = { Items = {}, Cash = 0 }, -- your stuff after an eviction
		-- Org = the ID of your organization, if you're in one (OrgStore has the rest)
		-- Trial = { [org id] = money made working for that crew while in none } (Orgs.trial)
		-- Homes = { { Address, Size, Left, Late, Machines, Boxes }, ... } every place you rent (old saves had one data.Home: Property moves it in)
		Ledger = {},
		Settings = {}, -- { Graphics, Shake, Bob, Fov, Volume }: how they like the game to look
		-- Bar = "Fists|Gun:...|Good:Water|...": what's in each slot of the item bar (Preferences)
		Known = {}, -- { [neighbor] = { L, F, M } }: what people think of you (Residents)
		-- Closet = { Own = { [thread] = true }, Wear = { [slot] = thread } }, filled in by Looks
	}
end

local function key(userId)
	return "u_" .. userId
end

local function fillMissing(data)
	for field, value in defaults() do
		if data[field] == nil then
			data[field] = value
		end
	end
	return data
end

-- Returns profile, or nil plus "locked" (open in another server) or "error" (DataStore unavailable).
function Data.load(player)
	for attempt = 1, 4 do
		local locked = false
		local ok, result = pcall(function()
			return store:UpdateAsync(key(player.UserId), function(old)
				old = old or defaults()
				local session = old.Session
				if session and session.JobId ~= game.JobId
					and os.time() - (session.Time or 0) < Config.SessionStaleSeconds then
					locked = true
					return nil -- leave it alone
				end
				old.Session = { JobId = game.JobId, Time = os.time() }
				return old
			end)
		end)
		if not ok then
			warn("Data: could not load " .. player.Name .. ": " .. tostring(result)
				.. " (in Studio, turn on 'Enable Studio Access to API Services'). Progress will NOT save.")
			return nil, "error"
		end
		if not locked and type(result) == "table" then
			local profile = { data = fillMissing(result), saving = true }
			profiles[player] = profile
			return profile
		end
		task.wait(attempt * 2) -- the other server may be releasing it right now
	end
	return nil, "locked"
end

-- A profile that never saves, so the game still works without DataStores (e.g. Studio).
function Data.useTemporary(player)
	local profile = { data = defaults(), saving = false }
	profiles[player] = profile
	return profile
end

-- How much they've ever produced (data.Made), by kind: "Can" or "Drum". n adds to it. Big buyers only
-- write to people who make enough for them (Config.Wholesale).
function Data.made(player, kind, n)
	local data = Data.get(player)
	if not data then
		return 0
	end
	data.Made = data.Made or {}
	data.Made[kind] = math.max(0, (data.Made[kind] or 0) + (n or 0))
	return data.Made[kind]
end

function Data.get(player)
	local profile = profiles[player]
	return profile and profile.data
end

function Data.save(player, release)
	local profile = profiles[player]
	if not profile or not profile.saving then
		return
	end
	local data = profile.data
	local ok, err = pcall(function()
		store:UpdateAsync(key(player.UserId), function(old)
			if old and old.Session and old.Session.JobId ~= game.JobId then
				return nil -- another server owns this save now; never overwrite it
			end
			data.Session = (not release) and { JobId = game.JobId, Time = os.time() } or nil
			return data
		end)
	end)
	if not ok then
		warn("Data: could not save " .. player.Name .. ": " .. tostring(err))
	end
end

function Data.remove(player)
	profiles[player] = nil
end

function Data.ledger(player, amount, reason)
	local data = Data.get(player)
	if not data then
		return
	end
	table.insert(data.Ledger, {
		t = os.time(),
		a = amount,
		r = reason,
		cash = data.Cash + (data.Bag and data.Bag.C or 0),
		bank = data.Bank,
	})
	while #data.Ledger > LEDGER_SIZE do
		table.remove(data.Ledger, 1)
	end
end

function Data.players()
	local list = {}
	for player in profiles do
		table.insert(list, player)
	end
	return list
end

return Data
