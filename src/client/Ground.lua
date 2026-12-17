--[[
	Ground: what rain does to the street. Roads, sidewalks and roofs go dark, then
	puddles form in the low spots and throw the street lights back at you. Floors
	with a roof over them stay dry. How wet it is comes from the server.
]]

local CollectionService = game:GetService("CollectionService")

local ENDS = { [0] = "", "Damp", "Wet" }
local SHADE = { [0] = 1, 0.72, 0.6 } -- how dark each one's picture already is
local NAMES = { [Enum.Material.Asphalt] = "CityAsphalt", [Enum.Material.Concrete] = "CityConcrete" }

local open = {} -- [part with nothing over it] = its own color. The server tags them (Server.Weather).
local big = {} -- the road and the blocks, which darken little by little
local stage = 0

local function wet(part)
	part.MaterialVariant = stage > 0 and NAMES[part.Material] .. ENDS[stage] or ""
	part:SetAttribute("Wet", stage > 0 or nil)
end

local function add(part)
	if not open[part] and NAMES[part.Material] then
		open[part] = part.Color
		big[part] = part.Size.X * part.Size.Y * part.Size.Z / math.min(part.Size.X, part.Size.Y, part.Size.Z) > 3000 or nil
		if stage > 0 then
			wet(part)
		end
	end
end
CollectionService:GetInstanceAddedSignal("Outside"):Connect(add)
for _, part in CollectionService:GetTagged("Outside") do
	add(part)
end
CollectionService:GetInstanceRemovedSignal("Outside"):Connect(function(part) -- too far away now: leave it how it was
	if open[part] then
		part.Color, part.MaterialVariant = open[part], ""
		part:SetAttribute("Wet", nil)
		open[part], big[part] = nil, nil
	end
end)

local busy = false
local function soak(to)
	busy, stage = true, to
	local eye = workspace.CurrentCamera.CFrame.Position
	local order = {}
	for part in open do
		table.insert(order, part)
	end
	table.sort(order, function(a, b) -- close to you first
		return (a.Position - eye).Magnitude < (b.Position - eye).Magnitude
	end)
	for i, part in order do
		if open[part] then
			wet(part)
		end
		if i % 120 == 0 then
			task.wait()
		end
	end
	busy = false
end

local function shade(wet)
	local dark = 1 - 0.4 * math.min(wet / 0.5, 1)
	local by = math.min(dark / SHADE[stage], 1.12)
	for part in big do
		local color = open[part]
		part.Color = Color3.new(color.R * by, color.G * by, color.B * by)
	end
end

task.spawn(function()
	while true do
		local wet = workspace:GetAttribute("Wet") or 0
		local to = stage
		if stage == 0 then
			to = wet > 0.14 and 1 or 0
		elseif stage == 1 then
			to = wet > 0.5 and 2 or wet < 0.06 and 0 or 1
		else
			to = wet < 0.4 and 1 or 2
		end
		if to ~= stage and not busy then
			soak(to)
		end
		shade(wet)
		task.wait(0.5)
	end
end)

return {}
