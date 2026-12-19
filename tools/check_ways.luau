--[[
	Check Shared.Ways against the city (Studio, Edit; run in the command tool).
	It follows every line the way a car would (both lanes), from the ground it stands on, and lists
	where the road steps up, drops away or has something solid across it.
]]
local Ways = require(game.ReplicatedStorage.Shared.Ways:Clone())
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local out = {}
for _, line in Ways.LINES do
	local wrong = {}
	for _, lane in { -6, 6 } do
		local y
		for i = 2, #line - 1 do
			local a, b = Vector3.new(line[i][1], 0, line[i][2]), Vector3.new(line[i + 1][1], 0, line[i + 1][2])
			local way = (b - a).Unit
			local side = Vector3.new(-way.Z, 0, way.X) * lane
			for s = 0, (b - a).Magnitude, 4 do
				local p = a + way * s + side
				local high = y and y + 5 or (line.high and 200 or 14)
				local hit = workspace:Raycast(Vector3.new(p.X, high, p.Z), Vector3.new(0, -(y and 14 or 300), 0), params)
				if not hit then
					table.insert(wrong, ("hole %d,%d"):format(p.X, p.Z))
					y = nil
				else
					if y and hit.Position.Y - y > 2.2 and hit.Instance.CanCollide then
						table.insert(wrong, ("%s %d,%d +%.1f"):format(hit.Instance.Name, p.X, p.Z, hit.Position.Y - y))
					else
						y = hit.Position.Y
					end
					local box = workspace:GetPartBoundsInBox(CFrame.lookAlong(Vector3.new(p.X, y + 3.5, p.Z), way), Vector3.new(5, 3, 4))
					for _, part in box do
						if part.CanCollide and part ~= hit.Instance and not part:FindFirstAncestorWhichIsA("Model"):GetAttribute("CurbCar") then
							table.insert(wrong, ("%s/%s %d,%d"):format(part.Parent.Name, part.Name, p.X, p.Z))
							break
						end
					end
				end
			end
		end
	end
	if #wrong > 0 then
		local short = table.concat(wrong, " | ")
		table.insert(out, line[1] .. " [" .. #wrong .. "] " .. short:sub(1, 330))
	end
	task.wait()
end
return table.concat(out, "\n")
