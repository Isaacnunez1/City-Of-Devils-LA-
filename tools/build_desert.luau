--[[
	DesertBuilder: the few places out in the desert (docs/MAP.md, "Making the desert feel far", and
	step 3): the abandoned gas station and the motel on Hwy 66, the ranch on the back road, and the
	hidden dirt airstrip in the far north-east corner. Only runs in Studio, after WorldBuilder
	(W.ground, W.roads, W.dirt) and CityBuilder:
	  require(ServerStorage.DesertBuilder).all()
	Each place stands on ground it flattens for itself, so run it again after W.ground.
	Same rules as CityBuilder: every "cf" is on the ground, fronts face -Z.
]]

local CollectionService = game:GetService("CollectionService")

local B = require(script.Parent.CityBuilder)
local Kit = require(script.Parent.KitBuilder)
local T = B.tools
local solid, deco, cyl, ghost, words, at, turn, prop, model, stage, tag, weeds = T.solid, T.deco, T.cyl, T.ghost, T.words, T.at, T.turn, T.prop, T.model, T.stage, T.tag, T.weeds
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local NORTH, SOUTH, WEST, EAST = turn(0), turn(pi), turn(pi / 2), turn(-pi / 2) -- which way the front faces
local WOOD, OLDWOOD, RUST, DARK, WHITE = rgb(118, 92, 66), rgb(96, 82, 68), rgb(120, 74, 48), rgb(40, 38, 36), rgb(226, 222, 210)
local DUST = rgb(160, 138, 106)
local rng = Random.new(4466)

local D = {}
-- where each place is: its middle, which way its front faces, and the ground it flattens (w x d)
D.PLACES = {
	Gas = { x = 1500, z = 300, face = WEST, w = 96, d = 70 }, -- on Hwy 66, the last stop before the bend
	Motel = { x = 1590, z = -140, face = SOUTH, w = 104, d = 58 }, -- Hwy 66 on the way out east
	Ranch = { x = 1205, z = -600, face = EAST, w = 124, d = 112 }, -- by the back road's bend
	Strip = { x = 1610, z = -1320, face = NORTH, w = 372, d = 120 }, -- runs east and west, off the canyon road
	Pozo = { x = 1640, z = 712, face = NORTH, w = 84, d = 66 }, -- El Pozo, past the fence: Fausto's drum buyer waits here (Smuggle.Truck.Meet)
}

-- The terrain's height here (roads and buildings don't count).
local function groundAt(x, z)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local hit = workspace:Raycast(V(x, 400, z), V(0, -800, 0), params)
	return hit and hit.Position.Y or 0
end

-- Flattens the ground for a place: level with its middle, dirt on top. Returns the frame on the ground.
local function flatten(spot, material)
	local y = math.floor(groundAt(spot.x, spot.z) * 2 + 0.5) / 2
	local cf = at(spot.x, y, spot.z) * spot.face
	local terrain = workspace.Terrain
	terrain:FillBlock(cf * at(0, 20, 0), V(spot.w + 8, 40, spot.d + 8), M.Air)
	terrain:FillBlock(cf * at(0, -7.3, 0), V(spot.w + 8, 14, spot.d + 8), material or M.Sand)
	-- a soft edge: a lower, wider ring so the pad doesn't stand on a cliff
	for i, grow in { 14, 26 } do
		local top = -0.3 - i * 1.1
		terrain:FillBlock(cf * at(0, top - 7, 0), V(spot.w + 8 + grow, 14, spot.d + 8 + grow), M.Sand)
	end
	terrain:FillBlock(cf * at(0, -7.3, 0), V(spot.w + 8, 14, spot.d + 8), material or M.Sand)
	return cf
end

-- Years out here: dust on everything, the lights dead, the glass boarded over.
local function abandon(m)
	for _, d in m:GetDescendants() do
		for _, name in CollectionService:GetTags(d) do
			CollectionService:RemoveTag(d, name)
		end
		if d:IsA("Light") or d:IsA("ParticleEmitter") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			if d.Material == M.Neon then
				d.Material, d.Color = M.SmoothPlastic, rgb(58, 54, 50)
			elseif d.Material == M.Glass or (d.Transparency > 0.2 and d.Transparency < 0.95) then
				d.Material, d.Color, d.Transparency = M.WoodPlanks, OLDWOOD, 0
			else
				d.Color = d.Color:Lerp(DUST, 0.3)
			end
		elseif d:IsA("SurfaceGui") then
			d.LightInfluence = 1
			for _, label in d:GetDescendants() do
				if label:IsA("TextLabel") then
					label.TextTransparency = 0.35
				end
			end
		end
	end
	CollectionService:RemoveTag(m, "GlowSign")
	m:SetAttribute("Vacant", true) -- its doors aren't locked: anybody walks in
end

-- Copies of buildings from The Flats, set down here: models are moved as one group.
local function copy(names, from, cf, f)
	local folder = workspace.City:FindFirstChild(from)
	local list = {}
	local lo, hi
	for _, name in names do
		local m = folder and folder:FindFirstChild(name)
		if not m then
			warn("DesertBuilder: no " .. from .. "/" .. name)
			return {}
		end
		local box, size = m:GetBoundingBox()
		local a, b = box.Position - size / 2, box.Position + size / 2
		lo = lo and lo:Min(a) or a
		hi = hi and hi:Max(b) or b
		table.insert(list, m)
	end
	local old = at((lo.X + hi.X) / 2, lo.Y, (lo.Z + hi.Z) / 2) -- (they all face -Z in The Flats)
	local move = cf * old:Inverse()
	local out = {}
	for _, m in list do
		local c = m:Clone()
		c:PivotTo(move * m:GetPivot())
		c.Parent = f
		table.insert(out, c)
	end
	return out
end

local function tumbleweeds(f, cf, w, d, n)
	for _ = 1, n do
		prop(f, "Bush", cf * at(rng:NextNumber(-w / 2, w / 2), -0.2, rng:NextNumber(-d / 2, d / 2)) * turn(rng:NextNumber(0, 6)), rng:NextNumber(0.2, 0.42)).CastShadow = false
	end
end

local function postFence(f, a, b, height, color) -- a wooden rail fence from a to b (on the ground)
	local length = (b - a).Magnitude
	local dir = CFrame.lookAt(a, b)
	local posts = math.max(1, math.floor(length / 8))
	for i = 0, posts do
		local p = a:Lerp(b, i / posts)
		solid(f, V(0.6, height, 0.6), CFrame.new(p) * dir.Rotation * at(0, height / 2, 0), color, M.Wood)
	end
	for _, y in { height * 0.45, height * 0.85 } do
		solid(f, V(0.3, 0.5, length), dir * at(0, y, -length / 2), color, M.Wood)
	end
end

-- The abandoned gas station -----------------------------------------------------------
function D.gas()
	local spot = D.PLACES.Gas
	return stage("D_Gas", function(f)
		local cf = flatten(spot)
		local lot = solid(f, V(spot.w, 1, spot.d), cf * at(0, -0.5, 0), rgb(122, 116, 106), M.Concrete)
		lot.Name = "Lot"
		for _, m in copy({ "GasStation", "GasMart" }, "S_GasAndCourt", cf * at(0, 0, 4), f) do
			abandon(m)
		end
		-- the road sign by the highway, its letters long gone dark
		local sign = model(f, "DeadSign")
		local base = cf * at(-30, 0, -32)
		cyl(sign, 22, 1, base * at(0, 11, 0), RUST, M.CorrodedMetal)
		local panel = solid(sign, V(10, 6, 0.6), base * at(0, 24, 0) * turn(pi / 4), rgb(168, 150, 120), M.CorrodedMetal)
		words(panel, "GAS  FOOD", rgb(128, 52, 40), Enum.Font.Bangers)
		words(panel, "CLOSED", rgb(96, 88, 78), Enum.Font.SpecialElite, Enum.NormalId.Back)
		-- what's left: two dead cars, trash, a pile of tires, weeds in the cracks
		prop(f, "Wreck", cf * at(30, 0, -20) * turn(2.2), nil, true)
		prop(f, "Pickup1Dent", cf * at(-36, 0, 22) * turn(0.4), nil, true).Color = rgb(124, 96, 70)
		prop(f, "TrashPile", cf * at(18, 0, 24) * turn(1.1), 1.1)
		prop(f, "Junk", cf * at(36, 0, 26) * turn(-0.6), nil, true)
		for i = 1, 5 do
			cyl(f, 1.1, 3, cf * at(-40 + i * 0.4, 0.55 + (i - 1) * 1.1, -6 + i * 0.2) * turn(math.pi / 2) * CFrame.Angles(0, 0, pi / 2), DARK, M.Rubber).Name = "Tire"
		end
		weeds(f, cf * at(0, 0, -spot.d / 2 + 1), spot.w)
		weeds(f, cf * at(0, 0, spot.d / 2 - 1) * SOUTH, spot.w)
		tumbleweeds(f, cf, spot.w + 20, spot.d + 20, 12)
	end)
end

-- The motel ---------------------------------------------------------------------------
function D.motel()
	local spot = D.PLACES.Motel
	return stage("D_Motel", function(f)
		local cf = flatten(spot)
		local lot = solid(f, V(spot.w, 1, spot.d), cf * at(0, -0.5, 0), rgb(150, 136, 114), M.Pebble)
		lot.Name = "Lot"
		for _, m in copy({ "Motel" }, "SW_FlatsAve", cf * at(0, 0, 10) * turn(pi), f) do -- its walkway faces +Z in The Flats
			m:SetAttribute("Vacant", true)
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") then
					d.Color = d.Color:Lerp(DUST, 0.2)
				end
			end
		end
		-- the pole sign out by the road: lit at night (Client.CityLights), so you see it from far off
		local sign = model(f, "MotelSign")
		local base = cf * at(-40, 0, -26)
		for _, x in { -3.5, 3.5 } do
			cyl(sign, 26, 0.9, base * at(x, 13, 0), RUST, M.Metal)
		end
		words(solid(sign, V(14, 6, 0.8), base * at(0, 26, 0), rgb(46, 52, 58), M.Metal), "DESERT ROSE", rgb(226, 124, 108), Enum.Font.Bangers, nil, true)
		words(solid(sign, V(12, 3.2, 0.8), base * at(0, 20.6, 0), rgb(40, 40, 42), M.Metal), "MOTEL", rgb(232, 210, 160), Enum.Font.Bangers, nil, true)
		words(solid(sign, V(9, 2.4, 0.6), base * at(0, 17.2, 0), rgb(36, 36, 38), M.Metal), "VACANCY", rgb(214, 96, 72), Enum.Font.Oswald, nil, true)
		prop(f, "Wreck", cf * at(30, 0, -18) * turn(-1.4), nil, true)
		prop(f, "Dumpster", cf * at(48, 0, 10) * turn(pi / 2), nil, true)
		prop(f, "TrashCan", cf * at(-24, 0, -6), nil, true)
		weeds(f, cf * at(0, 0, -spot.d / 2 + 1), spot.w)
		tumbleweeds(f, cf, spot.w + 30, spot.d + 30, 10)
	end)
end

-- The ranch ---------------------------------------------------------------------------
local function windmill(f, cf)
	local m = model(f, "Windmill")
	local h = 26
	for _, c in { { -2.4, -2.4 }, { 2.4, -2.4 }, { -2.4, 2.4 }, { 2.4, 2.4 } } do -- four legs leaning in
		local foot = cf * at(c[1], 0, c[2])
		local top = cf * at(c[1] * 0.25, h, c[2] * 0.25)
		local length = (top.Position - foot.Position).Magnitude
		solid(m, V(0.4, length, 0.4), CFrame.lookAt((foot.Position + top.Position) / 2, top.Position) * CFrame.Angles(-pi / 2, 0, 0), RUST, M.CorrodedMetal)
	end
	for i = 1, 4 do -- cross braces
		local y = i * h / 5
		local s = 2.4 * (1 - 0.75 * y / h)
		for _, r in { 0, pi / 2, pi, -pi / 2 } do
			deco(m, V(s * 2, 0.25, 0.25), cf * turn(r) * at(0, y, s), RUST, M.CorrodedMetal)
		end
	end
	local hub = cf * at(0, h + 1, -1.2)
	cyl(m, 2.4, 1, hub * turn(pi / 2), DARK, M.Metal)
	for i = 1, 12 do -- the fan
		local a = i * 2 * pi / 12
		deco(m, V(0.9, 4.6, 0.12), hub * at(0, 0, -1.2) * CFrame.Angles(0, 0, a) * at(0, 3, 0) * CFrame.Angles(0, 0.3, 0), rgb(150, 146, 136), M.CorrodedMetal)
	end
	deco(m, V(0.2, 3.2, 5), hub * at(0, 0.6, 4.6), rgb(150, 146, 136), M.CorrodedMetal) -- the tail
	return m
end

local function poleBarn(f, cf)
	local m = model(f, "Barn")
	local w, d, h = 30, 24, 12
	for _, x in { -w / 2, 0, w / 2 } do
		for _, z in { -d / 2, d / 2 } do
			solid(m, V(0.9, h, 0.9), cf * at(x, h / 2, z), OLDWOOD, M.Wood)
		end
	end
	-- the roof slopes to the back, corrugated and rusted
	local slope = math.atan2(2.4, d)
	solid(m, V(w + 3, 0.3, d + 3), cf * at(0, h + 1.1, 0) * CFrame.Angles(-slope, 0, 0), RUST, M.CorrodedMetal)
	solid(m, V(w, h, 0.4), cf * at(0, h / 2, d / 2), rgb(128, 94, 66), M.WoodPlanks) -- back wall
	solid(m, V(0.4, h, d), cf * at(w / 2, h / 2, 0), rgb(128, 94, 66), M.WoodPlanks) -- one side
	for i = 1, 7 do -- hay
		local x, z = -w / 2 + 3 + (i % 4) * 4.2, d / 2 - 3 - math.floor(i / 4) * 2.6
		solid(m, V(4, 2.2, 2.4), cf * at(x, 1.1 + (i > 4 and 2.2 or 0), z) * turn(rng:NextNumber(-0.05, 0.05)), rgb(184, 158, 98), M.Fabric)
	end
	prop(m, "ToolChest", cf * at(10, 0, 6) * turn(pi), nil, true)
	prop(m, "JerryCan", cf * at(8, 0, 9))
	return m
end

function D.ranch()
	local spot = D.PLACES.Ranch
	return stage("D_Ranch", function(f)
		local cf = flatten(spot, M.Ground)
		-- the house: a casita that's seen better days, nobody home
		local house = Kit.place("Casita", f, cf * at(-8, 0, -30), rng:NextInteger(1, #Kit.Looks.Casita))
		house.Name = "Ranch"
		house:SetAttribute("Vacant", true)
		solid(f, V(14, 0.4, 10), cf * at(-8, 0.2, -44), rgb(122, 114, 102), M.Concrete) -- the slab out front
		poleBarn(f, cf * at(36, 0, 20) * turn(pi / 2))
		windmill(f, cf * at(-40, 0, 28))
		prop(f, "WaterTank", cf * at(-30, 0, 34), 1.2, true)
		solid(f, V(10, 2, 3), cf * at(-28, 1, 22), rgb(110, 112, 110), M.CorrodedMetal) -- the trough
		-- the corral
		local corner = cf * at(-4, 0, 6)
		local pts = { V(0, 0, 0), V(36, 0, 0), V(36, 0, 34), V(0, 0, 34) }
		for i = 1, 4 do
			local a, b = corner * pts[i], corner * pts[i % 4 + 1]
			if i == 4 then -- the gate gap
				a = a:Lerp(b, 0.3)
			end
			postFence(f, a, b, 4.6, OLDWOOD)
		end
		prop(f, "Pickup2", cf * at(44, 0, -32) * turn(0.9), nil, true).Color = rgb(150, 112, 80)
		prop(f, "Wreck", cf * at(-50, 0, -6) * turn(2.6), nil, true)
		prop(f, "Junk", cf * at(52, 0, -4) * turn(1.2), nil, true)
		-- the drive down to the back road
		for i = 0, 5 do
			deco(f, V(10, 0.12, 12), cf * at(spot.w / 2 - 2 - i * 0.5, 0.05, -26 - i * 0.3) * turn(0.1), rgb(132, 112, 88), M.Ground)
		end
		local mailbox = cf * at(spot.w / 2 + 4, 0, -30)
		solid(f, V(0.4, 3.6, 0.4), mailbox * at(0, 1.8, 0), OLDWOOD, M.Wood)
		solid(f, V(1, 1, 1.8), mailbox * at(0, 4, 0), rgb(92, 96, 98), M.CorrodedMetal)
		tumbleweeds(f, cf, spot.w + 30, spot.d + 30, 14)
	end)
end

-- The airstrip ------------------------------------------------------------------------
local function hangar(f, cf) -- open to -Z (the strip)
	local m = model(f, "Hangar")
	local w, d, h = 36, 30, 14
	local sheet = rgb(132, 128, 120)
	solid(m, V(w, h, 0.4), cf * at(0, h / 2, d / 2), sheet, M.CorrodedMetal)
	for _, x in { -w / 2, w / 2 } do
		solid(m, V(0.4, h, d), cf * at(x, h / 2, 0), sheet, M.CorrodedMetal)
	end
	local slope = math.atan2(3, w / 2)
	for _, side in { -1, 1 } do
		solid(m, V(w / 2 + 1.4, 0.3, d + 2), cf * at(side * w / 4, h + 1.5, 0) * CFrame.Angles(0, 0, -side * slope), RUST, M.CorrodedMetal)
	end
	solid(m, V(w, 0.4, d), cf * at(0, 0.2, 0), rgb(112, 108, 100), M.Concrete)
	for i = 1, 4 do
		prop(m, "Drum", cf * at(-w / 2 + 3 + i * 2.6, 0.4, d / 2 - 3), nil, true).Color = rgb(96 + i * 8, 70, 52)
	end
	prop(m, "EngineHoist", cf * at(8, 0.4, 4) * turn(0.5), nil, true)
	prop(m, "ToolChest", cf * at(w / 2 - 3, 0.4, 8) * turn(-pi / 2), nil, true)
	prop(m, "JerryCan", cf * at(w / 2 - 4, 0.4, 2))
	local lamp = deco(m, V(1, 0.6, 1), cf * at(0, h - 1, -d / 2 + 0.6), DARK, M.Metal)
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Enabled = 26, 0.8, rgb(255, 176, 96), false
	light.Parent = lamp
	tag(lamp, "StreetLamp")
	return m
end

local function windsock(f, cf)
	local m = model(f, "Windsock")
	cyl(m, 16, 0.5, cf * at(0, 8, 0), rgb(200, 196, 186), M.Metal)
	local sock = cf * at(0, 15.4, 0) * turn(0.7) * CFrame.Angles(-0.25, 0, 0)
	for i = 0, 3 do -- faded orange and white bands, getting thinner
		local part = deco(m, V(1.6 - i * 0.25, 1.6 - i * 0.25, 1.6), sock * at(0, 0, -1 - i * 1.6), i % 2 == 0 and rgb(206, 112, 60) or rgb(220, 214, 200), M.Fabric, "Part")
		part.Shape = Enum.PartType.Cylinder
		part.CFrame = sock * at(0, 0, -1 - i * 1.6) * CFrame.Angles(0, pi / 2, 0)
		part.Size = V(1.6, 1.6 - i * 0.25, 1.6 - i * 0.25)
	end
	return m
end

function D.strip()
	local spot = D.PLACES.Strip
	return stage("D_Strip", function(f)
		local cf = flatten(spot, M.Ground)
		-- the strip itself: packed dirt with old tires painted white along both edges
		local length, wide = spot.w - 20, 28
		local dirt = deco(f, V(wide, 0.1, length), cf * turn(pi / 2) * at(0, 0.02, 0), rgb(146, 126, 98), M.Ground)
		dirt.Transparency = 0.35
		for i = 0, 10 do
			for _, side in { -1, 1 } do
				local x = -length / 2 + i * length / 10
				local p = cyl(f, 0.9, 2.6, cf * at(x, 0.45, side * (wide / 2 + 1)) * turn(pi / 2) * CFrame.Angles(0, 0, pi / 2), rgb(214, 210, 198), M.Rubber)
				p.Name = "Marker"
			end
		end
		hangar(f, cf * at(-spot.w / 2 + 40, 0, 39))
		windsock(f, cf * at(40, 0, -26))
		-- a shack for whoever waits out here, and the junk around it
		local shack = Kit.place("Casita", f, cf * at(-spot.w / 2 + 78, 0, 35), rng:NextInteger(1, #Kit.Looks.Casita))
		shack.Name = "StripShack"
		shack:SetAttribute("Vacant", true)
		prop(f, "Wreck", cf * at(-spot.w / 2 + 12, 0, -20) * turn(1.3), nil, true)
		for i = 1, 3 do
			prop(f, "Drum", cf * at(-spot.w / 2 + 64 + i * 2.4, 0, 18), nil, true).Color = rgb(88, 78, 66)
		end
		tumbleweeds(f, cf, spot.w, spot.d + 40, 18)
	end)
end

-- El Pozo: a dry well on the other side, where Chato buys drums out of the back of your truck ------
local function well(f, cf)
	local m = model(f, "Well")
	for i = 0, 11 do -- a ring of old stones
		local a = i * 2 * pi / 12
		solid(m, V(2.4, 3, 1.4), cf * CFrame.Angles(0, a, 0) * at(0, 1.5, 3.2) * turn(rng:NextNumber(-0.06, 0.06)), rgb(132 + rng:NextInteger(-12, 12), 120, 104), M.Slate)
	end
	deco(m, V(6, 0.1, 6), cf * at(0, 0.9, 0), DARK, M.SmoothPlastic) -- the dark inside
	for _, x in { -3.6, 3.6 } do
		solid(m, V(0.6, 7, 0.6), cf * at(x, 3.5, 0), OLDWOOD, M.Wood)
	end
	solid(m, V(8, 0.6, 0.6), cf * at(0, 7, 0), OLDWOOD, M.Wood)
	cyl(m, 3, 0.25, cf * at(0, 4, 0), rgb(96, 84, 70), M.Fabric) -- the rope, hanging down into it
	prop(m, "JerryCan", cf * at(2.4, 0, 4.4))
	return m
end

function D.pozo()
	local spot = D.PLACES.Pozo
	return stage("D_Pozo", function(f)
		local cf = flatten(spot, M.Ground)
		well(f, cf * at(-16, 0, 10))
		windmill(f, cf * at(-26, 0, 20))
		prop(f, "WaterTank", cf * at(-34, 0, 8), 1, true)
		-- a cinder-block lean-to with a tarp and an old couch: where they wait out the heat
		local shed = model(f, "LeanTo")
		local base = cf * at(24, 0, 20)
		solid(shed, V(18, 8, 1), base * at(0, 4, 6), rgb(148, 142, 132), M.Concrete)
		for _, x in { -9, 9 } do
			solid(shed, V(1, 8, 12), base * at(x, 4, 0), rgb(148, 142, 132), M.Concrete)
		end
		deco(shed, V(20, 0.15, 14), base * at(0, 8.4, -0.6) * CFrame.Angles(0.1, 0, 0), rgb(68, 92, 104), M.Fabric) -- tarp
		prop(shed, "Couch", base * at(-1, 0, 2.5), nil, true)
		prop(shed, "Boxes", base * at(6, 0, 3))
		for i = 1, 5 do -- empties waiting to go back
			prop(f, "Drum", cf * at(34 + (i % 2) * 2.6, 0, 2 - i * 2.6), nil, true).Color = rgb(70 + i * 9, 74, 62)
		end
		prop(f, "Pickup1", cf * at(10, 0, 8) * turn(0.3), nil, true).Color = rgb(64, 70, 76) -- Chato's
		-- the tracks trucks leave, coming in from the north
		for i = 0, 6 do
			deco(f, V(9, 0.1, 14), cf * at(-2 + math.sin(i) * 2, 0.04, -spot.d / 2 - 6 + i * 6), rgb(124, 104, 80), M.Ground)
		end
		tumbleweeds(f, cf, spot.w + 30, spot.d + 30, 12)
	end)
end

function D.all()
	local out = {}
	for _, fn in { D.gas, D.motel, D.ranch, D.strip, D.pozo } do
		table.insert(out, fn())
		task.wait()
	end
	return table.concat(out, " | ")
end

return D
