--[[
	Preferences: remembers how each player likes the game to look and sound
	(graphics, camera shake...). Nothing here changes how anybody plays.
]]

local Data = require(script.Parent.Data)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)

local Preferences = {}

local LIMITS = { Graphics = { 1, 3 }, Shake = { 0, 1 }, Bob = { 0, 1 }, Fov = { 65, 95 }, Volume = { 0, 1 }, Shoulder = { 0, 1 } }

function Preferences.setup(player)
	local data = Data.get(player)
	if data then
		Remotes.Settings:FireClient(player, data.Settings)
		if data.Bar then
			Remotes.Bar:FireClient(player, data.Bar)
		end
	end
end

function Preferences.init()
	-- which item goes in which slot, then what they took off the bar (Client.Hotbar): only words about what it draws, so any short text is fine
	Security.on(Remotes.Bar, { rate = 4, burst = 10, types = { "string" } }, function(player, text)
		local data = Data.get(player)
		local bars = select(2, text:gsub("|", ""))
		if data and #text <= 800 and utf8.len(text) and bars >= 5 and bars <= 18 then
			data.Bar = text
		end
	end)
	Security.on(Remotes.Settings, { rate = 3, burst = 10, types = { "string", "number" } }, function(player, name, value)
		local limit, data = LIMITS[name], Data.get(player)
		if limit and data then
			data.Settings[name] = math.clamp(math.round(value * 100) / 100, limit[1], limit[2])
		end
	end)
end

return Preferences
