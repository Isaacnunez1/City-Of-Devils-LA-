--[[
	OilBuilder: the bare ground east of The Hills, between Jade Row and Barrio Ceniza (owner, 2026-12-18:
	"give these areas more depth and details ... done with a purpose"). Only runs in Studio, after WorldBuilder
	(W.ground), CityBuilder, JadeBuilder, CenizaBuilder and HillsBuilder:
	  require(ServerStorage.OilBuilder).all()   then CityBuilder.streaming()
	  - Lomas Rd (stage O_Road): two lanes on x 1050 from Ginger St (Jade Row) down to Sotol St (Barrio Ceniza),
	    wooden power poles down its east side.
	  - Las Lomas Oil Field (stage O_Field): fenced dirt west of the road with pump jacks that nod
	    (tag PumpJack, moved by Client.PumpJacks), a tank farm, pipe racks, the field office and its trucks.
	    A few more jacks stand on pads cut into the east end of the hill, the way LA's hills have them.
	  - Lomas substation (stage O_Power): transformers, steel frames and a control house behind a fence,
	    and a line of steel lattice towers carrying the power east across the desert.
	Same rules as CityBuilder: every "cf" is on the ground, fronts face -Z.
]]

local CollectionService = game:GetService("CollectionService")
local B = require(script.Parent.CityBuilder)
local T = B.tools
local solid, deco, cyl, words, at, turn, prop, model, stage, tag = T.solid, T.deco, T.cyl, T.words, T.at, T.turn, T.prop, T.model, T.stage, T.tag
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local ASPHALT, YELLOW, WHITE, STEEL, DARK = rgb(60, 60, 60), rgb(196, 160, 56), rgb(210, 206, 196), rgb(140, 142, 140), rgb(30, 30, 32)
local DIRT, GRAVEL, RUST = rgb(132, 116, 92), rgb(124, 118, 108), rgb(120, 72, 44)

local O = {}
O.ROAD = { x = 1050, z0 = -891.4, z1 = -368.6, wide = 26 } -- meets the Jade Row and Barrio Ceniza slabs
O.FIELD = { 786, 1028, -872, -410 } -- the fence: x from / to, z from / to
O.GATE = -640 -- where the field's gate opens onto Lomas Rd (z)
-- pump jacks on the flat: x, z, which way the beam points (degrees)
O.JACKS = {
	{ 820, -840, 0 }, { 870, -846, 15 }, { 930, -838, -10 }, { 990, -846, 5 },
	{ 816, -770, 20 }, { 872, -760, -5 }, { 998, -770, 10 },
	{ 826, -470, -15 }, { 880, -446, 5 }, { 940, -470, 0 }, { 1000, -444, -20 },
	{ 828, -560, 10 }, { 1002, -540, -5 },
}
O.HILL = { { 520, -560, 30 }, { 590, -610, -20 }, { 668, -575, 10 }, { 548, -690, 0 }, { 640, -705, -25 } } -- on the east end of the hill
O.TANKS = { { 900, -640, 17, 24 }, { 946, -640, 14, 22 }, { 900, -690, 14, 20 }, { 946, -692, 17, 26 } } -- x, z, radius, tall
O.OFFICE = V(1004, 0, -640)
O.SUB = { 1074, 1134, -874, -768 }
O.TOWERS = { V(1104, 0, -720), V(1300, 0, -700), V(1500, 0, -690), V(1700, 0, -690) }

local only = RaycastParams.new()
only.FilterType = Enum.RaycastFilterType.Include
only.FilterDescendantsInstances = { workspace.Terrain }
local function ground(x, z)
	local hit = workspace:Raycast(V(x, 700, z), V(0, -1000, 0), only)
	return hit and hit.Position.Y or 0
end

-- A straight piece from a to b, w thick.
local function bar(f, a, b, w, color, mat, keep)
	local len = (b - a).Magnitude
	local p = (keep and solid or deco)(f, V(w, w, len), CFrame.lookAt((a + b) / 2, b), color, mat or M.Metal)
	return p
end

-- A pipe from a to b (a round one).
local function pipe(f, a, b, w, color)
	local len = (b - a).Magnitude
	local p = deco(f, V(len, w, w), CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, pi / 2, 0), color, M.Metal)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function sign(f, cf, w, h, text, color, ink)
	for _, x in { -w / 2 + 0.4, w / 2 - 0.4 } do
		deco(f, V(0.3, h + 3, 0.3), cf * at(x, (h + 3) / 2, 0.1), STEEL, M.Metal)
	end
	local s = deco(f, V(w, h, 0.15), cf * at(0, 3 + h / 2 - 0.5, 0), color, M.SmoothPlastic)
	words(s, text, ink, Enum.Font.GothamBold, Enum.NormalId.Front)
	return s
end

-- A pump jack. cf = on the ground, the beam along +X with the horse head at +X over the well. Client.PumpJacks
-- rocks the model named Beam about Pivot, turns Crank about CrankAt, and moves Pitman and Rod to match.
local JACK_COLORS = { rgb(96, 104, 70), rgb(70, 84, 96), rgb(150, 120, 52), rgb(110, 68, 50), rgb(84, 84, 80) }
local function jack(f, cf, r)
	local m = model(f, "PumpJack")
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m.WorldPivot = cf -- Client.PumpJacks works in this frame
	local paint = JACK_COLORS[r:NextInteger(1, #JACK_COLORS)]
	local worn = paint:Lerp(rgb(70, 60, 50), 0.3)
	local P, K = V(0, 13, 0), V(-8, 4.4, 0)
	m:SetAttribute("Pivot", P)
	m:SetAttribute("CrankAt", K)
	m:SetAttribute("Speed", r:NextNumber(0.9, 1.5))
	m:SetAttribute("Phase", r:NextNumber(0, 2 * pi))
	deco(m, V(30, 0.25, 12), cf * at(0, 0.12, 0), GRAVEL, M.Pebble)
	solid(m, V(24, 1.2, 4.6), cf * at(-1, 0.6, 0), rgb(150, 146, 138), M.Concrete)
	for _, z in { -1.9, 1.9 } do
		deco(m, V(23, 0.5, 0.5), cf * at(-1, 1.45, z), worn, M.Metal)
	end
	-- the samson post: an A on each side up to the bearing
	for _, z in { -1.8, 1.8 } do
		bar(m, (cf * at(-3.4, 1.2, z)).Position, (cf * at(0, P.Y - 0.6, z * 0.35)).Position, 0.6, worn, M.Metal, true)
		bar(m, (cf * at(3.4, 1.2, z)).Position, (cf * at(0, P.Y - 0.6, z * 0.35)).Position, 0.6, worn, M.Metal, true)
	end
	deco(m, V(1.4, 1, 1.6), cf * at(0, P.Y - 0.6, 0), DARK, M.Metal) -- the bearing
	-- the walking beam and the horse head
	local beam = model(m, "Beam")
	solid(beam, V(22, 1.4, 1), cf * at(0.5, P.Y + 0.3, 0), paint, M.Metal)
	solid(beam, V(2.6, 5, 1.5), cf * at(11.4, P.Y - 0.6, 0), paint, M.Metal)
	local head = Instance.new("Part")
	head.Shape = Enum.PartType.Cylinder
	head.Anchored, head.CanCollide, head.CastShadow = true, false, true
	head.Size = V(1.5, 5, 5)
	head.CFrame = cf * at(12.5, P.Y - 0.6, 0) * CFrame.Angles(0, pi / 2, 0)
	head.Color, head.Material = paint, M.Metal
	head.Parent = beam
	solid(beam, V(1.2, 1, 4.8), cf * at(-10, P.Y + 0.3, 0), worn, M.Metal) -- the equalizer
	deco(beam, V(0.3, 0.3, 1.2), cf * at(14.9, P.Y - 3.1, 0), DARK, M.Metal) -- the bridle's hanger
	-- the gearbox, the crank and its counterweights
	solid(m, V(3.4, 3.4, 3), cf * at(K.X, 2.9, 0), worn, M.Metal)
	solid(m, V(3, 1.6, 2.4), cf * at(-13.2, 2, 0), DARK, M.Metal) -- the motor
	deco(m, V(4, 0.6, 0.3), cf * at(-10.8, 2.6, 1.1), DARK, M.Rubber) -- the belt
	local crank = model(m, "Crank")
	for _, z in { -2.4, 2.4 } do
		solid(crank, V(1.2, 4.6, 0.5), cf * at(K.X, K.Y - 0.2, z), DARK, M.Metal)
		solid(crank, V(5, 2.8, 0.7), cf * at(K.X, K.Y - 2.4, z * 1.05), worn, M.Metal)
	end
	for _, z in { -2.4, 2.4 } do -- the pitman arms (Client.PumpJacks puts them between the crank pin and the equalizer)
		local a, b = (cf * at(K.X, K.Y + 1.9, z)).Position, (cf * at(-10, P.Y + 0.3, z)).Position
		local arm = bar(m, a, b, 0.45, paint, M.Metal)
		arm.Name = "Pitman"
		arm:SetAttribute("Side", z)
	end
	-- the polished rod down into the well, and the wellhead
	local rod = bar(m, (cf * at(14.9, P.Y - 3.2, 0)).Position, (cf * at(14.9, 2.2, 0)).Position, 0.22, rgb(190, 190, 186), M.Metal)
	rod.Name = "Rod"
	cyl(m, 2, 1.1, cf * at(14.9, 1, 0), DARK, M.Metal)
	deco(m, V(1.6, 0.5, 1.6), cf * at(14.9, 2.1, 0), RUST, M.Metal)
	pipe(m, (cf * at(14.9, 1.4, 0)).Position, (cf * at(14.9, 1.4, 5)).Position, 0.5, RUST)
	tag(m, "PumpJack")
	return m
end

-- A storage tank: steel shell, a ladder up the side, a rail round the top, its number.
local function tank(f, cf, radius, tall, n, r)
	local m = model(f, "Tank")
	local tone = rgb(196, 186, 160):Lerp(rgb(150, 136, 110), r:NextNumber())
	local shell = Instance.new("Part")
	shell.Shape = Enum.PartType.Cylinder
	shell.Anchored = true
	shell.Size = V(tall, radius * 2, radius * 2)
	shell.CFrame = cf * at(0, tall / 2, 0) * CFrame.Angles(0, 0, pi / 2)
	shell.Color, shell.Material = tone, M.Metal
	shell.Parent = m
	local roof = Instance.new("Part")
	roof.Shape = Enum.PartType.Cylinder
	roof.Anchored = true
	roof.Size = V(1, radius * 2 + 0.6, radius * 2 + 0.6)
	roof.CFrame = cf * at(0, tall + 0.3, 0) * CFrame.Angles(0, 0, pi / 2)
	roof.Color, roof.Material = tone:Lerp(DARK, 0.2), M.Metal
	roof.Parent = m
	for k = 0, 15 do -- the rail on the roof
		local a = k / 16 * 2 * pi
		deco(m, V(0.25, 3.4, 0.25), cf * at(math.cos(a) * (radius - 0.5), tall + 2.2, math.sin(a) * (radius - 0.5)), STEEL, M.Metal)
	end
	-- the stair climbing round the front
	local steps = math.floor(tall / 1.2)
	for k = 0, steps do
		local a = -pi / 2 + k / steps * 1.4
		local p = cf * at(math.cos(a) * (radius + 1.4), k * 1.2 + 0.6, math.sin(a) * (radius + 1.4))
		deco(m, V(2.6, 0.3, 1.2), CFrame.lookAt(p.Position, (cf * at(0, k * 1.2 + 0.6, 0)).Position), STEEL, M.Metal)
	end
	local plate = deco(m, V(8, 3, 0.2), cf * at(0, tall * 0.6, -radius - 0.15), tone, M.Metal)
	words(plate, "LL-" .. n, rgb(60, 54, 46), Enum.Font.Oswald, Enum.NormalId.Front)
	return m
end

-- A steel lattice tower for the big lines. cf = on the ground, the arms along X.
local function tower(f, cf, tall)
	local m = model(f, "Tower")
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local base, top = 9, 2.6
	local function corner(sx, sz, y)
		local w = base + (top - base) * (y / tall)
		return (cf * at(sx * w, y, sz * w)).Position
	end
	local G = rgb(150, 152, 150)
	for _, s in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		bar(m, corner(s[1], s[2], 0), corner(s[1], s[2], tall), 0.7, G, M.Metal, true)
		deco(m, V(2.4, 1.6, 2.4), CFrame.new(corner(s[1], s[2], 0)) * at(0, 0.8, 0), rgb(150, 146, 138), M.Concrete)
	end
	for y = 0, tall - 8, 8 do -- an X on each face every 8 studs
		for k, s in { { { -1, -1 }, { 1, -1 } }, { { 1, -1 }, { 1, 1 } }, { { 1, 1 }, { -1, 1 } }, { { -1, 1 }, { -1, -1 } } } do
			bar(m, corner(s[1][1], s[1][2], y), corner(s[2][1], s[2][2], y + 8), 0.25, G)
			bar(m, corner(s[2][1], s[2][2], y), corner(s[1][1], s[1][2], y + 8), 0.25, G)
			if k <= 4 then
				bar(m, corner(s[1][1], s[1][2], y + 8), corner(s[2][1], s[2][2], y + 8), 0.3, G)
			end
		end
	end
	local ends = {}
	for _, h in { tall - 10, tall - 2 } do -- two cross arms, the lower one wider
		local reach = h < tall - 5 and 16 or 11
		bar(m, (cf * at(-reach, h, 0)).Position, (cf * at(reach, h, 0)).Position, 0.8, G)
		for _, x in { -reach + 1, reach - 1 } do
			bar(m, (cf * at(x, h, 0)).Position, (cf * at(x * 0.25, h + 4, 0)).Position, 0.3, G)
			local ins = deco(m, V(0.9, 4, 0.9), cf * at(x, h - 2.2, 0), rgb(120, 140, 130), M.Glass)
			ins.Transparency = 0.1
			table.insert(ends, (cf * at(x, h - 4.4, 0)).Position)
		end
	end
	return m, ends
end

-- A sagging cable from a to b.
local function cable(f, a, b, sag)
	local prev = a
	for k = 1, 6 do
		local t = k / 6
		local p = a:Lerp(b, t) - V(0, sag * 4 * t * (1 - t), 0)
		deco(f, V(0.18, 0.18, (p - prev).Magnitude), CFrame.lookAt((prev + p) / 2, p), DARK, M.SmoothPlastic)
		prev = p
	end
end

-- Clear the desert dressing (WorldBuilder/DesertBuilder scrub and boulders) off a box: x0, x1, z0, z1.
local function clearScrub(box)
	local gone = 0
	for _, name in { "D_Scrub", "D_Buttes" } do
		local folder = workspace.City:FindFirstChild(name)
		for _, c in folder and folder:GetChildren() or {} do
			local p = c:IsA("Model") and c:GetPivot().Position or c:IsA("BasePart") and c.Position
			if p and p.X > box[1] and p.X < box[2] and p.Z > box[3] and p.Z < box[4] then
				c:Destroy()
				gone += 1
			end
		end
	end
	return gone
end

function O.road()
	local R = O.ROAD
	local terrain = workspace.Terrain
	local len = R.z1 - R.z0
	local mid = (R.z0 + R.z1) / 2
	terrain:FillBlock(CFrame.new(R.x, 33, mid), V(R.wide + 14, 60, len), M.Air) -- leave the ground, take away bumps above it
	clearScrub({ R.x - 20, R.x + 20, R.z0 - 5, R.z1 + 5 })
	return stage("O_Road", function(f)
		local c = CFrame.new(R.x, 0, mid)
		solid(f, V(R.wide, 1.2, len), c * at(0, -0.6, 0), ASPHALT, M.Asphalt)
		for _, x in { -R.wide / 2 + 0.8, R.wide / 2 - 0.8 } do
			deco(f, V(0.3, 0.05, len), c * at(x, 0.02, 0), WHITE, M.SmoothPlastic)
		end
		for z = -len / 2 + 6, len / 2 - 6, 14 do
			deco(f, V(0.3, 0.05, 7), c * at(0, 0.02, z), YELLOW, M.SmoothPlastic)
		end
		local r = Random.new(31)
		for _ = 1, 22 do -- patched cracks, oil stains
			local z = r:NextNumber(-len / 2 + 4, len / 2 - 4)
			deco(f, V(r:NextNumber(3, 9), 0.04, r:NextNumber(2, 7)), c * at(r:NextNumber(-8, 8), 0.01, z) * turn(r:NextNumber(0, 3)), rgb(40, 40, 42), M.Asphalt)
		end
		for _, x in { -R.wide / 2 - 4, R.wide / 2 + 4 } do -- dirt shoulders
			deco(f, V(8, 0.1, len), c * at(x, 0.02, 0), DIRT, M.Ground)
		end
		-- the wooden poles down the east side, wires between them
		local last
		for z = R.z0 + 20, R.z1 - 10, 72 do
			local pcf = CFrame.new(R.x + R.wide / 2 + 6, 0, z)
			T.powerPole(f, pcf)
			local top = pcf.Position + V(0, 29.7, 0)
			if last then
				for _, dx in { -3.6, 0, 3.6 } do
					cable(f, last + V(dx, 0, 0), top + V(dx, 0, 0), 2.4)
				end
			end
			last = top
		end
		for z = R.z0 + 60, R.z1 - 30, 130 do
			T.streetLamp(f, CFrame.lookAt(V(R.x - R.wide / 2 - 2.5, 0, z), V(R.x, 0, z)))
		end
		local s = sign(f, CFrame.lookAt(V(R.x + R.wide / 2 + 3, 0, R.z1 - 16), V(R.x + R.wide / 2 + 3, 0, R.z1 - 30)), 6, 1.2, "LOMAS RD", rgb(30, 90, 60), WHITE)
		words(s, "LOMAS RD", WHITE, Enum.Font.Oswald, Enum.NormalId.Back)
	end)
end

-- The hill used to stop in a sheer wall at x 710 (the flat land east of it was cut level). Bank it down
-- to the field instead: each 4-stud column east of the wall gets ground up to a smooth slope.
O.FOOT = { 706, 806, -612, -436 } -- x from / to (the wall is at x from), z from / to
function O.foot()
	local A = O.FOOT
	local terrain = workspace.Terrain
	local filled = 0
	for z = A[3], A[4], 4 do
		local top = ground(A[1] - 8, z)
		for x = A[1], A[2], 4 do
			local t = (x - A[1]) / (A[2] - A[1])
			local want = top * (1 - t) ^ 2 * (1 + 2 * t) -- eases out to the flat
			local now = ground(x, z)
			if want > now + 1 then
				terrain:FillBlock(CFrame.new(x, (want + now) / 2 - 2, z), Vector3.new(4.2, want - now + 4, 4.2), M.Ground)
				filled += 1
			end
		end
	end
	return filled
end

function O.field()
	local F = O.FIELD
	local terrain = workspace.Terrain
	local gone = clearScrub({ F[1] - 4, F[2] + 4, F[3] - 4, F[4] + 4 })
	local banked = O.foot()
	-- level dirt inside the fence
	terrain:FillBlock(CFrame.new((F[1] + F[2]) / 2, 33, (F[3] + F[4]) / 2), V(F[2] - F[1], 60, F[4] - F[3]), M.Air)
	-- the pads on the hill
	for _, h in O.HILL do
		local y = ground(h[1], h[2])
		local cf = CFrame.new(h[1], y, h[2]) * CFrame.Angles(0, math.rad(h[3]), 0)
		terrain:FillBlock(cf * at(0, 20, 0), V(36, 40, 16), M.Air)
		terrain:FillBlock(cf * at(0, -6, 0), V(38, 10, 18), M.Ground)
		for k = 1, 4 do
			terrain:FillBlock(cf * at(0, -6 - k * 4, 0), V(38 + k * 8, 4, 18 + k * 8), M.Ground)
		end
	end
	local thorn = 0
	for _, t in CollectionService:GetTagged("WildThorn") do
		for _, h in O.HILL do
			if t:IsA("BasePart") and t.Parent and (V(t.Position.X, 0, t.Position.Z) - V(h[1], 0, h[2])).Magnitude < 26 then
				t:Destroy()
				thorn += 1
			end
		end
	end
	local result = stage("O_Field", function(f)
		local r = Random.new(4040)
		-- the fence round it, a gate on Lomas Rd
		local corners = { V(F[1], 0.4, F[3]), V(F[2], 0.4, F[3]), V(F[2], 0.4, F[4]), V(F[1], 0.4, F[4]) }
		for k = 1, 4 do
			local a, b = corners[k], corners[k % 4 + 1]
			if k == 2 then -- the road side: leave the gate
				T.fence(f, a, V(F[2], 0.4, O.GATE - 12), 9)
				T.fence(f, V(F[2], 0.4, O.GATE + 12), b, 9)
			else
				T.fence(f, a, b, 9)
			end
		end
		deco(f, V(24, 0.12, 30), CFrame.new(F[2] + 5, 0.55, O.GATE), GRAVEL, M.Pebble) -- the drive in
		sign(f, CFrame.lookAt(V(F[2] + 1, 0.4, O.GATE - 16), V(F[2] + 10, 0.4, O.GATE - 16)), 8, 2.6, "LAS LOMAS OIL FIELD\nAUTHORIZED VEHICLES ONLY", rgb(232, 226, 210), rgb(40, 40, 42))
		sign(f, CFrame.lookAt(V(F[2] + 1, 0.4, O.GATE + 16), V(F[2] + 10, 0.4, O.GATE + 16)), 5, 2.4, "DANGER\nH2S GAS", rgb(226, 190, 40), rgb(30, 30, 30))
		for z = F[3] + 60, F[4] - 40, 120 do -- the same on the other fences
			sign(f, CFrame.lookAt(V(F[1] - 0.4, 0.4, z), V(F[1] - 10, 0.4, z)), 5, 1.6, "NO TRESPASSING", rgb(232, 226, 210), rgb(150, 30, 26))
		end
		-- the jacks
		for _, j in O.JACKS do
			jack(f, CFrame.new(j[1], ground(j[1], j[2]) + 0.1, j[2]) * CFrame.Angles(0, math.rad(j[3]), 0), r)
		end
		for _, h in O.HILL do
			local y = ground(h[1], h[2])
			jack(f, CFrame.new(h[1], y + 0.1, h[2]) * CFrame.Angles(0, math.rad(h[3]), 0), r)
		end
		-- the tank farm: four tanks in a concrete berm
		local x0, x1, z0, z1 = 872, 976, -668, -612
		for _, e in { { V(x0, 0.4, z0 - 48), V(x1, 0.4, z0 - 48) }, { V(x1, 0.4, z0 - 48), V(x1, 0.4, z1) }, { V(x1, 0.4, z1), V(x0, 0.4, z1) }, { V(x0, 0.4, z1), V(x0, 0.4, z0 - 48) } } do
			T.lowWall(f, e[1], e[2], 3, rgb(150, 146, 138), M.Concrete)
		end
		for n, t in O.TANKS do
			tank(f, CFrame.new(t[1], ground(t[1], t[2]), t[2]), t[3], t[4], n, r)
		end
		-- pipe racks from the tanks out along the rows of jacks, and back to the road
		local function rack(a, b)
			local dir = (b - a)
			local len = dir.Magnitude
			for k = 0, math.floor(len / 18) do
				local p = a + dir.Unit * math.min(k * 18, len)
				local c = CFrame.lookAt(p, p + dir)
				for _, x in { -2, 2 } do
					deco(f, V(0.5, 5, 0.5), c * at(x, 2.5, 0), STEEL, M.Metal)
				end
				deco(f, V(4.6, 0.5, 0.6), c * at(0, 5, 0), STEEL, M.Metal)
			end
			for k, x in { -1.4, 0, 1.4 } do
				local c = CFrame.lookAt(a, b)
				pipe(f, (c * at(x, 5.6, 0)).Position, (c * at(x, 5.6, -len)).Position, k == 2 and 1 or 0.7, k == 2 and rgb(70, 66, 60) or RUST)
			end
		end
		rack(V(924, 0.4, -720), V(924, 0.4, -840))
		rack(V(924, 0.4, -590), V(924, 0.4, -470))
		rack(V(800, 0.4, -804), V(1010, 0.4, -804))
		rack(V(800, 0.4, -506), V(1010, 0.4, -506))
		-- the field office: a trailer on blocks, steps, its trucks
		local oc = CFrame.lookAt(O.OFFICE + V(0, 0.4, 0), O.OFFICE + V(1, 0.4, 0))
		solid(f, V(40, 10, 13), oc * at(0, 6.4, 0), rgb(214, 208, 192), M.Metal)
		deco(f, V(40.4, 0.6, 13.4), oc * at(0, 11.6, 0), rgb(150, 144, 130), M.Metal)
		for x = -18, 18, 6 do
			deco(f, V(1.4, 1.4, 12), oc * at(x, 0.7, 0), rgb(130, 126, 120), M.Concrete)
		end
		deco(f, V(3.6, 7.2, 0.2), oc * at(8, 5.2, -6.6), rgb(120, 110, 96), M.Metal)
		for k = 0, 2 do
			deco(f, V(4, 0.4, 1.4), oc * at(8, 0.6 + k * 0.6, -7.6 - k * 1.2), STEEL, M.DiamondPlate)
		end
		for _, x in { -12, 2, 15 } do
			local w = deco(f, V(4.4, 3, 0.2), oc * at(x, 7, -6.6), rgb(50, 56, 60), M.Glass)
			w.Transparency = 0.3
			tag(deco(f, V(4, 2.6, 0.1), oc * at(x, 7, -6.4), rgb(36, 36, 38), M.SmoothPlastic), "NightWindow")
		end
		local plate = deco(f, V(14, 2, 0.2), oc * at(-6, 10, -6.65), rgb(232, 226, 210), M.SmoothPlastic)
		words(plate, "LAS LOMAS FIELD OFFICE", rgb(40, 40, 42), Enum.Font.GothamBold, Enum.NormalId.Front)
		T.wallLamp(f, oc * at(8, 9.2, -6.9))
		for k, x in { -14, -4, 8 } do
			local car = Instance.new("Model")
			car.Name = "CurbCar"
			prop(car, k == 2 and "Pickup2" or "Pickup1", oc * at(x, 0, -16) * turn(pi / 2 + r:NextNumber(-0.1, 0.1)), nil, true)
			car.Parent = f
		end
		-- junk: drums, pipe stacks, a dumpster, oily dirt
		for _ = 1, 10 do
			local p = V(r:NextNumber(F[1] + 10, F[2] - 10), 0.4, r:NextNumber(F[3] + 10, F[4] - 10))
			deco(f, V(r:NextNumber(6, 16), 0.05, r:NextNumber(5, 12)), CFrame.new(p) * turn(r:NextNumber(0, 3)), rgb(46, 42, 38), M.Ground)
		end
		for k = 0, 5 do
			prop(f, "Drum", CFrame.new(1018, 0.4, -606 + k * 2.4) * turn(r:NextNumber(0, 6)), nil, true)
		end
		for k = 0, 4 do
			pipe(f, V(1010, 0.9 + (k % 2) * 0.8, -680 + k * 1.1), V(1010 + 26, 0.9 + (k % 2) * 0.8, -680 + k * 1.1), 1, RUST)
		end
		T.dumpster(f, CFrame.lookAt(V(984, 0.4, -606), V(984, 0.4, -620)))
	end)
	return result .. (" | %d jacks, %d scrub and %d thorn cleared, %d columns banked"):format(#O.JACKS + #O.HILL, gone, thorn, banked)
end

function O.power()
	local S = O.SUB
	local terrain = workspace.Terrain
	terrain:FillBlock(CFrame.new((S[1] + S[2]) / 2, 33, (S[3] + S[4]) / 2), V(S[2] - S[1], 60, S[4] - S[3]), M.Air)
	clearScrub({ S[1] - 4, S[2] + 4, S[3] - 4, S[4] + 4 })
	local towerBoxes = 0
	for _, p in O.TOWERS do
		towerBoxes += clearScrub({ p.X - 14, p.X + 14, p.Z - 14, p.Z + 14 })
	end
	return stage("O_Power", function(f)
		local mid = V((S[1] + S[2]) / 2, 0.4, (S[3] + S[4]) / 2)
		deco(f, V(S[2] - S[1], 0.12, S[4] - S[3]), CFrame.new(mid + V(0, 0.06, 0)), GRAVEL, M.Pebble)
		local corners = { V(S[1], 0.4, S[3]), V(S[2], 0.4, S[3]), V(S[2], 0.4, S[4]), V(S[1], 0.4, S[4]) }
		for k = 1, 4 do
			local a, b = corners[k], corners[k % 4 + 1]
			if k == 4 then -- the gate on Lomas Rd
				T.fence(f, a, V(S[1], 0.4, -820 + 8), 10)
				T.fence(f, V(S[1], 0.4, -820 - 8), b, 10)
			else
				T.fence(f, a, b, 10)
			end
			-- barbed wire on top
			for _, h in { 10.6, 11.2 } do
				deco(f, V(0.08, 0.08, (b - a).Magnitude), CFrame.lookAt((a + b) / 2 + V(0, h, 0), b + V(0, h, 0)), STEEL, M.Metal)
			end
		end
		sign(f, CFrame.lookAt(V(S[1] - 0.4, 0.4, -834), V(S[1] - 10, 0.4, -834)), 6, 2.6, "DANGER\nHIGH VOLTAGE\nKEEP OUT", rgb(232, 226, 210), rgb(170, 30, 26))
		local plate = sign(f, CFrame.lookAt(V(S[1] - 0.4, 0.4, -806), V(S[1] - 10, 0.4, -806)), 7, 1.6, "LOMAS SUBSTATION", rgb(40, 60, 90), WHITE)
		-- three transformers, each with its fins, bushings and a steel frame over it
		for _, z in { -856, -830, -804 } do
			local c = CFrame.new(1110, 0.4, z)
			solid(f, V(12, 1, 10), c * at(0, 0.5, 0), rgb(150, 146, 138), M.Concrete)
			solid(f, V(8, 7, 6), c * at(0, 4.5, 0), rgb(110, 118, 112), M.Metal)
			for x = -3.5, 3.5, 1 do
				deco(f, V(0.2, 5.6, 1.6), c * at(x, 4.4, 3.8), rgb(100, 108, 102), M.Metal)
				deco(f, V(0.2, 5.6, 1.6), c * at(x, 4.4, -3.8), rgb(100, 108, 102), M.Metal)
			end
			for _, x in { -2.5, 0, 2.5 } do
				cyl(f, 4, 0.8, c * at(x, 10, 0), rgb(150, 110, 80), M.Glass)
				bar(f, (c * at(x, 12, 0)).Position, (c * at(x, 20, -6)).Position, 0.3, rgb(160, 160, 156))
			end
			for _, x in { -6, 6 } do -- the frame
				bar(f, (c * at(x, 0, -6)).Position, (c * at(x, 22, -6)).Position, 0.8, STEEL, M.Metal, true)
			end
			bar(f, (c * at(-6, 22, -6)).Position, (c * at(6, 22, -6)).Position, 0.8, STEEL)
			local w = deco(f, V(1.6, 0.6, 1), c * at(4, 7.8, -3.4), rgb(40, 40, 42), M.Metal)
			w.Name = "Gauge"
		end
		-- the control house
		local hc = CFrame.lookAt(V(1088, 0.4, -790), V(1088, 0.4, -800))
		solid(f, V(14, 10, 12), hc * at(0, 5, 0), rgb(176, 168, 152), M.Brick)
		solid(f, V(15, 0.6, 13), hc * at(0, 10.3, 0), rgb(80, 78, 74), M.Concrete)
		deco(f, V(3.6, 7.4, 0.2), hc * at(3, 3.7, -6.05), rgb(96, 100, 104), M.Metal)
		T.wallLamp(f, hc * at(3, 8.6, -6.3))
		-- busbars along the frames
		for _, x in { -2.5, 0, 2.5 } do
			pipe(f, V(1110 + x, 21, -868), V(1110 + x, 21, -790), 0.5, rgb(170, 170, 166))
		end
		-- the big line: lattice towers east across the desert from the substation
		local last
		for k, p in O.TOWERS do
			local y = ground(p.X, p.Z)
			local a, b = O.TOWERS[math.max(1, k - 1)], O.TOWERS[math.min(#O.TOWERS, k + 1)]
			local cf = CFrame.lookAt(V(p.X, y, p.Z), V(p.X, y, p.Z) + V(b.X - a.X, 0, b.Z - a.Z).Unit) -- arms across the line
			local _, ends = tower(f, cf, 64)
			if last then
				for i = 1, math.min(#ends, #last) do
					cable(f, last[i], ends[i], 9)
				end
			end
			last = ends
		end
		-- from the first tower into the yard
		local first = last and O.TOWERS[1]
		if first then
			for _, x in { -2.5, 0, 2.5 } do
				cable(f, V(1110 + x, 21, -790), V(first.X + x * 3, 52, first.Z), 3)
			end
		end
		plate.Name = "SubstationSign"
	end) .. " | towers " .. #O.TOWERS
end

function O.all()
	local out = {}
	for _, step in { O.road, O.field, O.power } do
		local ok, r = pcall(step)
		table.insert(out, tostring(r))
		if not ok then
			break
		end
		task.wait()
	end
	return table.concat(out, "\n")
end

return O
