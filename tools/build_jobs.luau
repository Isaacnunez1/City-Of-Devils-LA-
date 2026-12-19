--[[
	JobsBuilder (Round 99): the places for the legit side jobs (Server.Jobs, Shared.Work).
	  require(ServerStorage.JobsBuilder).all()   -- stage "Jobs" in workspace.City
	Every place you work at is a few parts tagged "JobSpot" (attributes Job, Spot, Id) where
	the prompts go, and one tagged "JobBoss" (attribute Job) where the boss stands, facing
	the way the part faces. The Taco Spot's boss is the shop's owner, so it only has spots.
]]

local CollectionService = game:GetService("CollectionService")

local B = require(script.Parent.CityBuilder)
local T = B.tools
local solid, deco, at, turn, prop, stage = T.solid, T.deco, T.at, T.turn, T.prop, T.stage
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi

local J = {}

local count = 0
local function spot(f, job, name, cf, size)
	count += 1
	local p = Instance.new("Part")
	p.Name = "JobSpot"
	p.Size = size or V(2, 2, 2)
	p.CFrame = cf
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p:SetAttribute("Job", job)
	p:SetAttribute("Spot", name)
	p:SetAttribute("Id", job .. name .. count)
	CollectionService:AddTag(p, "JobSpot")
	p.Parent = f
	return p
end

local function boss(f, job, cf)
	local p = Instance.new("Part")
	p.Name = "JobBoss"
	p.Size = V(2, 1, 2)
	p.CFrame = cf
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p:SetAttribute("Job", job)
	CollectionService:AddTag(p, "JobBoss")
	p.Parent = f
	return p
end

local function pallet(f, cf)
	for k = -1, 1 do
		solid(f, V(4, 0.12, 0.9), cf * at(0, 0.52, k * 1.5), rgb(150, 122, 88), M.WoodPlanks)
		deco(f, V(0.6, 0.45, 0.6), cf * at(-1.6, 0.22, k * 1.5), rgb(130, 104, 74), M.WoodPlanks)
		deco(f, V(0.6, 0.45, 0.6), cf * at(1.6, 0.22, k * 1.5), rgb(130, 104, 74), M.WoodPlanks)
	end
end

-- Terminal 4: unload the crates out of the back of a container onto pallets by the fence. Marisol runs it.
local function dock(f)
	local Y = 0.5
	local stack = at(-1243, Y, 305) * turn(pi / 2) -- the crates, by the open end of the stack
	for i = 0, 5 do
		prop(f, "MachineCrate", stack * at((i % 3 - 1) * 2.8, (i >= 3 and 2.2 or 0), 0) * turn(i * 0.07), 1.2, true)
	end
	prop(f, "Boxes", stack * at(4.6, 0, 1.6) * turn(0.4), 1, true)
	spot(f, "Dock", "Container", stack * at(0, 2, -3))
	for k, z in { 296, 304, 312 } do
		local cf = at(-1212, Y, z) * turn(pi / 2)
		pallet(f, cf)
		if k ~= 2 then
			prop(f, "MachineCrate", cf * at(0, 0.6, 0) * turn(0.1), 1.1, true)
		end
		spot(f, "Dock", "Pallet", cf * at(0, 2, 0) * at(0, 0, -2.6))
	end
	-- the foreman's table: a clipboard and a cooler
	local desk = at(-1228, Y, 322)
	solid(f, V(4, 0.2, 2), desk * at(0, 2.6, 0), rgb(120, 120, 116), M.Metal)
	for _, c in { { -1.8, -0.8 }, { 1.8, -0.8 }, { -1.8, 0.8 }, { 1.8, 0.8 } } do
		deco(f, V(0.15, 2.5, 0.15), desk * at(c[1], 1.25, c[2]), rgb(70, 70, 70), M.Metal)
	end
	deco(f, V(0.9, 0.05, 1.2), desk * at(-0.8, 2.73, 0) * turn(0.2), rgb(220, 214, 196), M.SmoothPlastic)
	solid(f, V(2, 1.5, 1.4), desk * at(3, 0.75, 0.6), rgb(40, 90, 150), M.SmoothPlastic)
	boss(f, "Dock", desk * at(0, 0, -2.4) * turn(pi))
end

-- The Taco Spot: a flat-top grill on the back wall, orders go out over the counter.
local function taco(f)
	local floor = 1.2
	local grill = at(324, floor, 41) * turn(pi) -- against the back wall, facing the counter
	solid(f, V(6, 3, 2.4), grill * at(0, 1.5, 0), rgb(150, 150, 152), M.DiamondPlate)
	local top = deco(f, V(5.6, 0.12, 2), grill * at(0, 3.06, 0), rgb(40, 38, 36), M.Metal)
	top.Name = "FlatTop"
	deco(f, V(6, 2.4, 0.2), grill * at(0, 4.2, 1.1), rgb(170, 170, 172), M.Metal) -- the splash guard
	for k = -1, 1 do
		deco(f, V(0.8, 0.3, 0.8), grill * at(k * 1.6, 3.25, 0.2), rgb(120, 70, 40), M.SmoothPlastic) -- meat on the grill
	end
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(rgb(210, 206, 200))
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 1) })
	smoke.Size = NumberSequence.new(1.2, 3)
	smoke.Lifetime, smoke.Rate, smoke.Speed = NumberRange.new(1.5, 2.5), 4, NumberRange.new(1, 2)
	smoke.Parent = top
	spot(f, "Taco", "Grill", grill * at(0, 2.5, -2.2))
	spot(f, "Taco", "Window", at(325, floor + 2.5, 34)) -- behind the counter, where the plates go out
end

-- Rust St Llantas on Tire Row: a car in the south bay under the engine hoist, parts in the tool
-- chest at the back. Lalo, Ray's cousin, runs it. (The middle bay is for players' cars, the north one for customers: Server.Mechanic. Keep both empty.)
local function garage(f)
	local Y = 0.6
	local cf = at(-257, Y, -158.8) * turn(pi / 2)
	local car = prop(f, "Beater2", cf, nil, true)
	car.Name = "WorkCar"
	spot(f, "Garage", "Car", cf * at(0, 3, 0))
	spot(f, "Garage", "Parts", at(-266, Y + 2, -165))
	local door = V(-250, Y, -131)
	boss(f, "Garage", CFrame.lookAt(door, door + V(-1, 0, 0.3)))
end

function J.all()
	return stage("Jobs", function(f)
		count = 0
		dock(f)
		taco(f)
		garage(f)
	end)
end

return J
