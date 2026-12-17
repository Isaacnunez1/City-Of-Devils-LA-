--[[
	Signals: when the traffic lights change. Everybody works it out from the same
	clock, so nothing has to be sent: Client.Signals colors the lamps and
	Server.Traffic stops for them.
]]

local Signals = {}

local CYCLE = { { "NS", "Green", 13 }, { "NS", "Yellow", 3 }, { "Red", "Red", 1.5 }, { "EW", "Green", 13 }, { "EW", "Yellow", 3 }, { "Red", "Red", 1.5 } }
local LENGTH = 0
for _, part in CYCLE do
	LENGTH += part[3]
end

-- way = "NS" or "EW". Returns "Green", "Yellow" or "Red".
function Signals.look(way)
	local at = workspace:GetServerTimeNow() % LENGTH
	for _, part in CYCLE do
		if at < part[3] then
			return part[1] == way and part[2] or "Red"
		end
		at -= part[3]
	end
	return "Red"
end

return Signals
