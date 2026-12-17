--[[
	ClientMain: runs on each player's own device. It only draws screens and
	tells the server what you clicked. It never decides money, health or
	items: the server does that.
]]

local modules = {
	"Intro", "UIKit", "Settings", "Messages", "Prompts", "Audio", "Fx", "Guns", "Bodies", "Climb", "Movement", "View", "Steps", "Hotbar", "Hands", "Phone", "Crew", "Turf", "Dialog", "Loot",
	"Stock", "Pockets", "Placement", "Shop", "Homes",
	"Talk", "FeedbackUI", "AdminUI", "Sky", "Rain", "Ground", "Breeze", "CityLights", "CitySound", "HUD", "Badge", "Drive",
}

for _, name in modules do
	local ok, err = pcall(require, script.Parent:WaitForChild(name))
	if not ok then
		warn("Client module " .. name .. " failed: " .. tostring(err))
	end
end
