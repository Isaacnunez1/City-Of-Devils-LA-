--[[
	ClientMain: runs on each player's own device. It only draws screens and
	tells the server what you clicked. It never decides money, health or
	items: the server does that.
]]

local modules = {
	"Intro", "UIKit", "Settings", "Messages", "Guide", "Prompts", "Audio", "Fx", "Guns", "Bodies", "Climb", "Movement", "View", "Steps", "Hotbar", "Fists", "Hands", "Phone", "Crew", "Turf", "Beacon", "Trail", "Apps", "Wallet", "Dialog", "Loot",
	"Facing", "Stock", "Mirror", "ATM", "Pockets", "Placement", "Crate", "Counter", "Homes",
	"Talk", "FeedbackUI", "AdminUI", "Sky", "Rain", "Ground", "Breeze", "CityLights", "Signals", "Puddles", "CitySound", "HUD", "Labels", "Badge", "Drive", "CarFx", "Doors", "Freeway", "Crossing", "Linewatch", "Drone", "PortWork", "PumpJacks", "Races", "Jobs", "Radio", "Marks", "Heists", "Down", "Gigs", "Primer", "Yard", "Calls", "Laptop", "Mail", "Booking",
}

for _, name in modules do
	local ok, err = pcall(require, script.Parent:WaitForChild(name))
	if not ok then
		warn("Client module " .. name .. " failed: " .. tostring(err))
	end
end
