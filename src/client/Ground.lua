--[[
	Ground: what rain does to the street. Roads, sidewalks and roofs go dark, then
	puddles form in the low spots and throw the street lights back at you. Floors
	with a roof over them stay dry. How wet it is comes from the server.
]]

local RunService = game:GetService("RunService")

local ENDS = { [0] = "", "Damp", "Wet" }
local SHADE = { [0] = 1, 0.72, 0.6 } -- how dark each one's picture already is
local NAMES = { [Enum.Material.Asphalt] = "CityAsphalt", [Enum.Material.Concrete] = "CityConcrete" }

local open = {} -- parts with nothing over them: { part, name }
local big = {} -- the road and the blocks, which darken little by little: { part, color }
local stage = 0

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace:WaitForChild("City"), workspace:WaitForChild("Shops") }

local function find()
	local count = 0
	for _, part in workspace.City:GetDescendants() do
		local name = part:IsA("Part") and NAMES[part.Material]
		if name and part.MaterialVariant == "" and part.Transparency < 0.5 then
			local s, up = part.Size, part.CFrame.UpVector
			local tall = math.abs(up.Y) > 0.9 and s.Y or math.abs(part.CFrame.RightVector.Y) > 0.9 and s.X or s.Z
			local area = s.X * s.Y * s.Z / tall
			if area > 5 and tall < 8 then
				if area > 3000 then
					table.insert(open, { part, name })
					table.insert(big, { part, part.Color })
				else
					local top = part.Position + Vector3.yAxis * (tall / 2 + 0.1)
					if not workspace:Raycast(top, Vector3.yAxis * 120, params) then
						table.insert(open, { part, name })
					end
				end
				count += 1
				if count % 150 == 0 then
					task.wait()
				end
			end
		end
	end
end

local busy = false
local function soak(to)
	busy, stage = true, to
	local eye = workspace.CurrentCamera.CFrame.Position
	table.sort(open, function(a, b) -- close to you first
		return (a[1].Position - eye).Magnitude < (b[1].Position - eye).Magnitude
	end)
	for i, it in open do
		it[1].MaterialVariant = to > 0 and it[2] .. ENDS[to] or ""
		it[1]:SetAttribute("Wet", to > 0 or nil)
		if i % 120 == 0 then
			task.wait()
		end
	end
	busy = false
end

local function shade(wet)
	local dark = 1 - 0.4 * math.min(wet / 0.5, 1)
	for _, it in big do
		local by = math.min(dark / SHADE[stage], 1.12)
		it[1].Color = Color3.new(it[2].R * by, it[2].G * by, it[2].B * by)
	end
end

task.spawn(function()
	find()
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
