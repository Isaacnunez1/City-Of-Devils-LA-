--[[
	Reputation: what the street says about you, personally. Dropping people and
	running things gets your name around; getting dropped takes some of it away.
	The bigger your name, the more somebody gets for taking you out.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(script.Parent.Data)
local Remotes = require(script.Parent.Remotes)
local Orgs = require(script.Parent.Orgs)

local Reputation = {}

local paid = {} -- [killer id .. victim id] = when, so friends can't farm each other

function Reputation.of(player)
	local data = Data.get(player)
	return data and data.Rep or 0
end

function Reputation.title(player)
	local title = Config.Names[1][2]
	for _, step in Config.Names do
		if Reputation.of(player) >= step[1] then
			title = step[2]
		end
	end
	return title
end

function Reputation.add(player, by)
	local data = Data.get(player)
	if not data then
		return
	end
	local before = Reputation.title(player)
	data.Rep = math.max((data.Rep or 0) + by, 0)
	local now = Reputation.title(player)
	if now ~= before and by > 0 then
		Remotes.notify(player, "Word's going around about you. " .. now .. ".")
	end
	Orgs.push(player)
end

-- How much it counts (War changes this).
function Reputation.worth(_killer, _victim)
	return 1
end

function Reputation.onDeath(victim, _, killer)
	if not killer or killer == victim or not killer.Parent then
		return
	end
	local pair = killer.UserId .. "|" .. victim.UserId
	if os.clock() < (paid[pair] or 0) or Orgs.same(killer, victim) then
		return
	end
	local worth = Reputation.worth(killer, victim)
	if worth == 0 then
		return
	end
	paid[pair] = os.clock() + 900
	local theirs = Reputation.of(victim)
	if theirs >= Config.Names[4][1] then
		Remotes.notify(killer, "That was " .. victim.DisplayName .. ". " .. Reputation.title(victim) .. ". People will remember that.")
	end
	Reputation.add(killer, math.floor((10 + theirs * 0.15) * worth))
	Reputation.add(victim, -math.floor(theirs * 0.1))
end

function Reputation.init()
	table.insert(Orgs.extras, function(player, view)
		view.street = Reputation.title(player)
	end)
end

return Reputation
