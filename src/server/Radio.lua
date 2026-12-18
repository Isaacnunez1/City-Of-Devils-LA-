--[[
	Radio: what the DJs heard about. Other modules call Radio.news(line) when something happens
	in the city (a raid, a takeover, a street meet, a fire, a block changing hands); the newest
	few stay on the air for Radio.News seconds (Shared.Radio). They go to every device as the
	ReplicatedStorage attribute RadioNews (lines joined by newlines), and Client.Radio has the
	DJ read one out between songs. Lines are our own words with place names in them: never a
	player's or a crew's name, those are typed by players.
	Changing the station is Remotes.Radio, handled in Server.Cars (only the driver can).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = require(ReplicatedStorage.Shared.Radio)

local Radio = {}

local list = {} -- newest first: { at, line }

local function publish()
	local now, lines = os.time(), {}
	for i = #list, 1, -1 do
		if now - list[i][1] > Shared.News then
			table.remove(list, i)
		end
	end
	for _, entry in list do
		table.insert(lines, entry[2])
	end
	ReplicatedStorage:SetAttribute("RadioNews", table.concat(lines, "\n"))
end

function Radio.news(line)
	for _, entry in list do
		if entry[2] == line then
			return -- already on the air
		end
	end
	table.insert(list, 1, { os.time(), line })
	while #list > 5 do
		table.remove(list)
	end
	publish()
end

-- "485 Flats Ave" -> "Flats Ave": the street, never the door.
function Radio.street(address)
	return (tostring(address or ""):gsub("^%s*%d+%s*", ""):gsub("%s*#.*$", ""))
end

task.spawn(function()
	while true do
		task.wait(60)
		publish()
	end
end)

return Radio
