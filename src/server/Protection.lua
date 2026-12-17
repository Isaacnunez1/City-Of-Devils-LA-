--[[
	Protection: new players can't be hurt until they commit their first crime.
	Crimes (for now): shooting at someone, looting someone else's body,
	buying from the Black Market.
]]

local Data = require(script.Parent.Data)
local Remotes = require(script.Parent.Remotes)
local Moderation = require(script.Parent.Moderation)

local Protection = {}


function Protection.isProtected(player)
	local data = Data.get(player)
	return data ~= nil and data.Protected == true
end

-- Called on every spawn. Their own devices draw the blue tag over them (Client.Labels).
function Protection.apply(player)
	player:SetAttribute("Protected", Protection.isProtected(player))
end

-- (player, victim) -> true if they're allowed to shoot them. Server.Badge fills this in.
Protection.lawful = function()
	return false
end

local watchers = {}
function Protection.onCrime(fn) -- fn(player, kind): kind is a name from Shared.Law
	table.insert(watchers, fn)
end

-- The first crime ends protection, for good. kind = what the police would call it (nil = they don't care).
function Protection.crime(player, what, kind)
	if kind then
		for _, fn in watchers do
			task.spawn(fn, player, kind)
		end
	end
	local data = Data.get(player)
	if not data or not data.Protected then
		return
	end
	data.Protected = false
	player:SetAttribute("Protected", false)
	Remotes.big(player, "You've chosen this life.", "Now deal with the consequences...")
	Moderation.log("Crime", "First crime (" .. what .. "): protection ended", player)
end

return Protection
