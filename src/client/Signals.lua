--[[
	Signals: the lamps on the traffic lights. They change together on every device
	(Shared.Signals). Dark when the block has no power.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Look = require(ReplicatedStorage.Shared.Signals)

local ON = { Red = Color3.fromRGB(230, 40, 34), Yellow = Color3.fromRGB(236, 170, 44), Green = Color3.fromRGB(50, 220, 110) }
local OFF = { Red = Color3.fromRGB(74, 22, 20), Yellow = Color3.fromRGB(92, 72, 24), Green = Color3.fromRGB(24, 70, 40) }

local shown = {} -- [model] = what it says now
CollectionService:GetInstanceRemovedSignal("TrafficLight"):Connect(function(model)
	shown[model] = nil
end)

task.spawn(function()
	while true do
		for _, model in CollectionService:GetTagged("TrafficLight") do
			local says = workspace:GetAttribute("Blackout") == Hoods.at(model:GetPivot().Position) and "Out" or Look.look(model:GetAttribute("Way"))
			local count = #model:GetChildren() -- pieces can still be loading in
			if shown[model] ~= says .. count then
				shown[model] = says .. count
				for _, lamp in model:GetChildren() do
					if ON[lamp.Name] then
						local lit = lamp.Name == says
						lamp.Color = lit and ON[says] or OFF[lamp.Name]
						lamp.Material = lit and Enum.Material.Neon or Enum.Material.Glass
					end
				end
			end
		end
		task.wait(0.25)
	end
end)

return {}
