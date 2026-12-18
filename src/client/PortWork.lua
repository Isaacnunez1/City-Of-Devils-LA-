--[[
	PortWork: the ship cranes at Terminal 4 working the Soledad Meridian. Each working crane's trolley
	(a model tagged CraneTrolley, from tools/build_port.luau) runs out over the ship, lowers the
	spreader, picks up a box, carries it back over the truck waiting under the crane, sets it down and
	goes back for the next. Only on this device: it's scenery, so nothing is sent. Every crane keeps
	its own place in the cycle, so they never move together.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local SEE = 900 -- moved only this close to the camera
local UP = 4 -- how far down the ropes hang while it travels
-- the cycle: how long, where the trolley is (ship / truck), the ropes (up / down), carrying a box
local STEPS = {
	{ 7, "ship", "ship", "up", "down", false },
	{ 2, "ship", "ship", "down", "down", false },
	{ 7, "ship", "ship", "down", "up", true },
	{ 12, "ship", "truck", "up", "up", true },
	{ 6, "truck", "truck", "up", "down", true },
	{ 2, "truck", "truck", "down", "down", true },
	{ 6, "truck", "truck", "down", "up", false },
	{ 12, "truck", "ship", "up", "up", false },
	{ 2, "ship", "ship", "up", "up", false },
}
local CYCLE = 0
for _, s in STEPS do
	CYCLE += s[1]
end

local cranes = {} -- [model] = what it needs to move

local function ease(a)
	return a * a * (3 - 2 * a)
end

local function adopt(t)
	if cranes[t] or not t:IsA("Model") then
		return
	end
	local boom, out, drop = t:GetAttribute("Boom"), t:GetAttribute("Out"), t:GetAttribute("Drop")
	if typeof(boom) ~= "CFrame" or not out or not drop then
		return
	end
	local at = boom * CFrame.new(-out, 0, 0)
	local hook = at * CFrame.new(0, -drop - 2.4, 0)
	local c = { boom = boom, ride = {}, rideAt = {}, hang = {}, hangAt = {}, ropes = {}, offset = (boom.Z * 0.37) % CYCLE }
	for _, p in t:GetDescendants() do
		if p:IsA("BasePart") then
			if p.Name == "Rope" then
				table.insert(c.ropes, { p, at:PointToObjectSpace(p.Position).Z })
			elseif p.Name == "Spreader" or p.Name == "Load" then
				table.insert(c.hang, p)
				table.insert(c.hangAt, hook:ToObjectSpace(p.CFrame))
				if p.Name == "Load" then
					c.load = p
				end
			else
				table.insert(c.ride, p)
				table.insert(c.rideAt, at:ToObjectSpace(p.CFrame))
			end
		end
	end
	local high = c.load and c.load.Size.Y or 8.5
	-- ropes long enough that the bottom of the box sits on the ship's stacks or the truck's chassis
	local function ropeFor(y)
		return math.max(UP, boom.Y - 2.4 - 0.7 - high - y)
	end
	c.out = { ship = t:GetAttribute("Ship") or out, truck = t:GetAttribute("Truck") or out }
	c.drop = { up = UP, shipDown = ropeFor(t:GetAttribute("ShipY") or 28), truckDown = ropeFor(t:GetAttribute("TruckY") or 5) }
	cranes[t] = c
end

local function place(c, out, drop, carrying)
	local at = c.boom * CFrame.new(-out, 0, 0)
	local hook = at * CFrame.new(0, -drop - 2.4, 0)
	local parts, frames = {}, {}
	for i, p in c.ride do
		table.insert(parts, p)
		table.insert(frames, at * c.rideAt[i])
	end
	for i, p in c.hang do
		table.insert(parts, p)
		table.insert(frames, hook * c.hangAt[i])
	end
	for _, r in c.ropes do
		r[1].Size = Vector3.new(r[1].Size.X, drop, r[1].Size.Z)
		table.insert(parts, r[1])
		table.insert(frames, at * CFrame.new(0, -drop / 2 - 1.5, r[2]))
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	if c.load then
		c.load.LocalTransparencyModifier = carrying and 0 or 1
	end
end

local function step(c, now)
	local t = (now + c.offset) % CYCLE
	for _, s in STEPS do
		if t <= s[1] then
			local a = ease(t / s[1])
			local where = c.out[s[2]] + (c.out[s[3]] - c.out[s[2]]) * a
			local function ropes(name, at)
				return name == "up" and c.drop.up or c.drop[at .. "Down"]
			end
			local from, to = ropes(s[4], s[2]), ropes(s[5], s[3])
			-- the box is let go at the end of the pause, picked up at the start of the climb
			place(c, where, from + (to - from) * a, s[6])
			return
		end
		t -= s[1]
	end
end

for _, t in CollectionService:GetTagged("CraneTrolley") do
	adopt(t)
end
CollectionService:GetInstanceAddedSignal("CraneTrolley"):Connect(adopt)
CollectionService:GetInstanceRemovedSignal("CraneTrolley"):Connect(function(t)
	cranes[t] = nil
end)

RunService.Heartbeat:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera or not next(cranes) then
		return
	end
	local eye = camera.CFrame.Position
	local now = workspace:GetServerTimeNow()
	for t, c in cranes do
		if not t.Parent then
			cranes[t] = nil
		elseif (c.boom.Position - eye).Magnitude < SEE then
			local ok = pcall(step, c, now)
			if not ok then
				cranes[t] = nil
			end
		end
	end
end)

return {}
