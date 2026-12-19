--[[
	Protection: new players can't be hurt until they commit their first crime.
	Crimes (for now): shooting at someone, looting someone else's body,
	buying from the Black Market.
]]

local Data = require(script.Parent.Data)
local Moderation = require(script.Parent.Moderation)

local Protection = {}

local HEARD = { -- the text after your first crime, in their own words
	Beto = {
		"Heard what you did. You're out here for real now. Watch your back.",
		"Word gets around fast. People know your face now, so keep your head up.",
	},
	Cousin = {
		"people talking about you already. you're in it now, anybody can try you. be careful",
		"heard what you did. that's it, no more easy days. watch your back out there",
	},
}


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
	-- No big message (owner, Dec 18): the mark on the health bar cracks (Client.HUD), the phone buzzes (Client.Phone), somebody texts.
	task.delay(math.random(6, 11), function()
		if player.Parent then
			local Phone = require(script.Parent.Phone)
			local who = Phone.has(player, "Beto") and "Beto" or Phone.has(player, "Cousin") and "Cousin"
			local lines = who and HEARD[who]
			if lines then
				Phone.later(player, who, lines[math.random(#lines)], "Heard", true)
			end
		end
	end)
	Moderation.log("Crime", "First crime (" .. what .. "): protection ended", player)
end

return Protection
