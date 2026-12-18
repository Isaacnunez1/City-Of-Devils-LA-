--[[
	HeightsBuilder: Cresta Heights, the rich end of The Hills (owner, 2026-12-18: "a high end neighborhood,
	its own territory, a lot more houses"). Only runs in Studio, after HillsBuilder (H_Road) and after every
	CityBuilder.homes() (its villas' doors live in workspace.Homes):
	  require(ServerStorage.HeightsBuilder).all()   then CityBuilder.streaming()
	Mirador Dr leaves Diablo Point (the end of Cresta Rd) and runs west along the ridge; at the west end it
	turns down the north slope and comes back east as Encanto Dr, ending in a round cul-de-sac. Villas stand
	on graded pads both sides wherever the road is straight and level enough: walls and hedges on the street,
	cypress and palms, a car in the drive, glass to the view, a pool out back, cameras and an armed-response
	sign. Every third one is empty and for rent (Rooms.Sizes.Villa, attribute Out = "Cresta Heights").
	Same rules as CityBuilder: every "cf" is on the ground, fronts face -Z.
]]

local CollectionService = game:GetService("CollectionService")
local B = require(script.Parent.CityBuilder)
local HB = require(script.Parent.HillsBuilder)
local Kit = require(script.Parent.KitBuilder)
local T = B.tools
local solid, deco, cyl, words, at, turn, prop, model, stage, tag = T.solid, T.deco, T.cyl, T.words, T.at, T.turn, T.prop, T.model, T.stage, T.tag
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local ASPHALT, YELLOW, WHITE, STEEL, DARK = rgb(56, 56, 58), rgb(206, 166, 52), rgb(220, 218, 210), rgb(150, 152, 150), rgb(30, 30, 32)
local CURB = rgb(176, 172, 164)

local C = {}
C.NAME = "Cresta Heights"
C.WIDE = 20
-- Mirador Dr from the middle of Diablo Point west along the ridge, round the west end, and back east
-- along the north slope as Encanto Dr (x, z). Rounded off by HillsBuilder's H.line().
C.ROUTE = {
	{ -462, -692 }, { -530, -695 }, { -600, -686 }, { -680, -676 }, { -760, -677 }, { -830, -684 },
	{ -872, -700 }, { -890, -728 }, { -882, -760 }, { -852, -784 }, -- the bend: Mirador Dr becomes Encanto Dr
	{ -780, -794 }, { -690, -797 }, { -600, -798 }, { -520, -798 },
}
C.END = V(-500, 0, -798) -- the cul-de-sac
C.ENCANTO = -760 -- north of this z it's Encanto Dr
C.LOT = 52 -- a lot: 52 along the street, 54 deep
C.EDGE = { -904, -876 } -- no lot west of this x or north of this z (the river, D1)

local function streetOf(p)
	return p.Z < C.ENCANTO and "Encanto Dr" or "Mirador Dr"
end

-- A security camera on a wall (Server.Wanted sees through it; tag SecurityCamera, part Lens).
local function camera(f, base, look, place)
	local m = model(f, "SecurityCamera")
	m:SetAttribute("Place", place)
	local spot = (base * at(0, 0, -1.5)).Position
	local face = CFrame.lookAt(spot, look)
	deco(m, V(0.5, 0.5, 0.12), base * at(0, -0.5, -0.06), STEEL, M.Metal)
	deco(m, V(0.16, 0.16, 1.5), base * at(0, -0.5, -0.75), STEEL, M.Metal)
	local body = prop(m, "SecurityCamera", CFrame.new(), 0.85)
	body.CFrame = face
	body.CanQuery = true -- a bullet can find it
	local lens = deco(m, V(0.09, 0.09, 0.05), face * at(0.2, -0.02, -0.74), rgb(190, 30, 24), M.Neon)
	lens.Name = "Lens"
	local light = Instance.new("PointLight")
	light.Name, light.Color, light.Range, light.Brightness = "Light", rgb(255, 40, 30), 2, 0.15
	light.Parent = lens
	m.PrimaryPart = body
	m.WorldPivot = base * at(0, -0.62, -1.5)
	CollectionService:AddTag(m, "SecurityCamera")
	return m
end

-- A tall Italian cypress: the hills' tree. cf = on the ground.
local function cypress(f, cf, tall, r)
	local m = model(f, "Cypress")
	local w = r:NextNumber(2.6, 3.4)
	local green = rgb(46, 62, 38):Lerp(rgb(66, 78, 48), r:NextNumber())
	cyl(m, tall * 0.8, w, cf * at(0, tall * 0.4 + 0.5, 0), green, M.Grass)
	local top = deco(m, V(w * 0.9, tall * 0.34, w * 0.9), cf * at(0, tall * 0.8 + 0.3, 0), green, M.Grass)
	top.Shape = Enum.PartType.Ball
	local foot = deco(m, V(w * 1.05, 2, w * 1.05), cf * at(0, 1, 0), green:Lerp(DARK, 0.2), M.Grass)
	foot.Shape = Enum.PartType.Ball
	return m
end

-- A little sign on a post in the yard. cf = on the ground, facing the street.
local function yardSign(f, cf, text, color, ink)
	deco(f, V(0.18, 3.2, 0.18), cf * at(0, 1.6, 0), DARK, M.Metal)
	local s = deco(f, V(2.2, 1.5, 0.1), cf * at(0, 3.1, 0), color, M.SmoothPlastic)
	words(s, text, ink, Enum.Font.GothamBold, Enum.NormalId.Front)
	words(s, text, ink, Enum.Font.GothamBold, Enum.NormalId.Back)
	return s
end

-- Glass with a lit room behind it (NightWindow), on the face of a box. c = middle of the glass, -Z out.
local function pane(f, c, w, h)
	local glass = deco(f, V(w, h, 0.25), c, rgb(44, 54, 62), M.Glass)
	glass.Transparency = 0.2
	local lit = deco(f, V(w - 0.6, h - 0.6, 0.2), c * at(0, 0, 0.4), rgb(36, 36, 38), M.SmoothPlastic)
	tag(lit, "NightWindow")
	deco(f, V(w + 0.5, 0.35, 0.45), c * at(0, -h / 2, -0.05), DARK, M.Metal)
	deco(f, V(w + 0.5, 0.35, 0.45), c * at(0, h / 2, -0.05), DARK, M.Metal)
	for x = -w / 2, w / 2 + 0.01, w / math.max(1, math.round(w / 5)) do
		deco(f, V(0.3, h, 0.45), c * at(x, 0, -0.05), DARK, M.Metal)
	end
end

local STYLES = {
	{ name = "Modern", walls = { rgb(232, 230, 224), rgb(222, 220, 214), rgb(212, 210, 204) }, mat = M.Plaster, roof = "flat", trim = rgb(34, 34, 36) },
	{ name = "Spanish", walls = { rgb(232, 214, 186), rgb(226, 202, 172), rgb(238, 224, 200) }, mat = M.Plaster, roof = "tile", trim = rgb(78, 54, 38) },
	{ name = "Ranch", walls = { rgb(190, 182, 166), rgb(178, 172, 162), rgb(168, 160, 146) }, mat = M.Limestone, roof = "wide", trim = rgb(64, 58, 52) },
}

-- the roof on a box: flat with a parapet cap, red tile gables, or a wide flat overhang
local function roof(f, box, style, wood)
	local s, cf = box.Size, box.CFrame * at(0, box.Size.Y / 2, 0)
	if style.roof == "tile" then
		local h = math.min(5, s.Z * 0.22)
		for _, k in { -1, 1 } do
			local w = solid(f, V(s.X + 1.6, h, s.Z / 2 + 0.8), cf * at(0, h / 2, k * (s.Z / 4 + 0.4)) * turn(k == 1 and pi or 0), rgb(150, 72, 48), M.ClayRoofTiles, "WedgePart")
			w.CastShadow = true
		end
	elseif style.roof == "wide" then
		solid(f, V(s.X + 7, 0.7, s.Z + 7), cf * at(0, 0.35, 0), rgb(70, 66, 62), M.Concrete)
		deco(f, V(s.X + 7.2, 0.9, s.Z + 7.2), cf * at(0, 0.25, 0), wood, M.Wood)
	else
		solid(f, V(s.X + 1.2, 0.9, s.Z + 1.2), cf * at(0, 0.45, 0), style.trim, M.Concrete)
	end
end

local function villa(f, L, r, o)
	local m = model(f, "Villa")
	local style = STYLES[r:NextInteger(1, #STYLES)]
	local tone = style.walls[r:NextInteger(1, #style.walls)]
	local wood = rgb(120, 88, 60):Lerp(rgb(150, 112, 76), r:NextNumber())
	m:SetAttribute("Style", style.name)
	-- the lot: pad, lawn, the drive, the walk
	solid(m, V(C.LOT, 1, 54), L * at(0, -0.5, 27), rgb(166, 162, 154), M.Concrete)
	deco(m, V(38, 0.1, 11), L * at(-7, 0.05, 6), rgb(88, 102, 58), M.Grass)
	deco(m, V(12, 0.1, 12), L * at(18.75, 0.06, 6), rgb(188, 184, 176), M.Concrete)
	deco(m, V(3.4, 0.12, 12), L * at(-4, 0.07, 6), rgb(150, 140, 124), M.Slate)
	-- the wall and hedge on the street, pillars at the drive and the walk, lamps, the number
	for _, e in { { -26, -6 }, { -2, 12.4 } } do
		local len, mid = e[2] - e[1], (e[1] + e[2]) / 2
		solid(m, V(len, 3.2, 1), L * at(mid, 1.6, 0.6), tone, style.mat)
		deco(m, V(len + 0.2, 0.3, 1.3), L * at(mid, 3.35, 0.6), style.trim, M.Concrete)
		deco(m, V(len - 1, 4.4, 2.2), L * at(mid, 2.2, 2.3), rgb(54, 70, 42), M.Grass)
	end
	solid(m, V(1, 3.2, 54), L * at(-25.6, 1.6, 27), tone, style.mat) -- the side walls
	solid(m, V(1, 3.2, 40), L * at(25.6, 1.6, 34), tone, style.mat)
	for _, x in { -6, -2, 12.4, 25.2 } do
		solid(m, V(1.6, 4.6, 1.6), L * at(x, 2.3, 0.6), tone, style.mat)
		deco(m, V(1.9, 0.3, 1.9), L * at(x, 4.75, 0.6), style.trim, M.Concrete)
	end
	for _, x in { -6, -2 } do
		T.wallLamp(m, L * at(x, 5.2, 0.6))
	end
	local plate = deco(m, V(1.5, 0.8, 0.1), L * at(-2, 3.3, -0.25), rgb(40, 40, 42), M.Metal)
	words(plate, tostring(o.number), rgb(214, 196, 150), Enum.Font.Fondamento, Enum.NormalId.Front)
	-- the house: a long box, the garage beside it, a second floor on top
	local box = solid(m, V(36, 11, 28), L * at(-6, 5.5, 26), tone, style.mat)
	local garage = solid(m, V(12.6, 10, 24), L * at(18.8, 5, 24), tone, style.mat)
	roof(m, garage, style, wood)
	local gd = deco(m, V(10, 8, 0.25), L * at(18.8, 4, 11.9), rgb(140, 138, 132), M.Metal)
	for y = 1, 7 do
		deco(m, V(10, 0.08, 0.3), L * at(18.8, y, 11.85), rgb(110, 108, 104), M.Metal)
	end
	gd.Name = "GarageDoor"
	local ux = r:NextNumber(-12, 0)
	local up = solid(m, V(24, 9.5, 22), L * at(ux, 11 + 4.75, 27), tone, style.mat)
	roof(m, up, style, wood)
	pane(m, L * at(ux, 15.9, 15.85), 20, 6)
	pane(m, L * at(ux, 15.9, 38.15) * turn(pi), 20, 6)
	if style.name ~= "Spanish" then -- a band of wood slats beside the door
		for k = 0, 5 do
			deco(m, V(0.5, 10, 0.35), L * at(-12.4 + k * 0.9, 5.2, 11.85), wood, M.Wood)
		end
	end
	if o.rent then
		-- a real house you can walk into: the shell from KitBuilder, an oak floor, empty
		local holes = {
			{ "Front", 2, 0, 3.8, 7.6, "door" },
			{ "Front", 11, 2.2, 8, 5.6, "pane" },
			{ "Front", -11, 2.2, 8, 5.6, "pane" },
			{ "Back", -8, 1, 14, 7.6, "pane" },
			{ "Back", 9, 1, 12, 7.6, "pane" },
			{ "Left", 0, 2.4, 10, 5, "pane" },
		}
		Kit.hollow(box, { name = "Shell", fill = "villa", holes = holes, beams = false })
		local shell = m:FindFirstChild("Shell")
		roof(shell, { Size = V(36, 11, 28), CFrame = L * at(-6, 5.5, 26) }, { roof = "flat", trim = style.trim }, wood)
		yardSign(m, L * at(-20, 0, -2.6) * turn(pi), "FOR LEASE\nCRESTA REALTY", rgb(236, 232, 222), rgb(120, 40, 34))
	else
		roof(m, box, { roof = "flat", trim = style.trim }, wood)
		local door = deco(m, V(3.8, 7.6, 0.3), L * at(-4, 3.8, 11.9), wood, M.Wood)
		door.Name = "FrontDoor"
		pane(m, L * at(5, 4.6, 11.85), 8, 5.6)
		pane(m, L * at(-17, 4.6, 11.85), 8, 5.6)
		pane(m, L * at(-14, 4.8, 40.15) * turn(pi), 14, 7.6)
		pane(m, L * at(3, 4.8, 40.15) * turn(pi), 12, 7.6)
	end
	-- the back: a deck to the edge, the pool, glass rail
	solid(m, V(C.LOT, 1, 12), L * at(0, -0.4, 47), rgb(138, 110, 84), M.WoodPlanks)
	deco(m, V(23.4, 0.5, 9.4), L * at(-6, 0.15, 47), rgb(222, 220, 214), M.Concrete)
	local water = deco(m, V(22, 0.5, 8), L * at(-6, 0.2, 47), rgb(64, 146, 168), M.Glass)
	water.Transparency = 0.2
	deco(m, V(C.LOT, 3.4, 0.2), L * at(0, 1.7, 53.9), rgb(170, 190, 196), M.Glass).Transparency = 0.6
	-- trees: cypress along the front, a palm or two
	for _, x in { -24, 24 } do
		cypress(m, L * at(x, 0, 3), r:NextNumber(18, 26), r)
	end
	for x = -22, 22, 7.3 do
		if r:NextNumber() < 0.5 and math.abs(x - 6) > 8 then
			cypress(m, L * at(x, 0, 52), r:NextNumber(14, 22), r)
		end
	end
	T.palm(m, L * at(r:NextNumber() < 0.5 and -14 or 8, 0, 8), r:NextNumber(26, 36))
	-- the car in the drive (scenery that wakes up like any curb car)
	local car = Instance.new("Model")
	car.Name = "CurbCar"
	prop(car, r:NextNumber() < 0.5 and "Car7" or "Car8", L * at(18.75, 0, 6.5) * turn(pi), nil, true)
	car.Parent = m
	-- security: an armed-response sign most of them, a camera on the garage watching the street
	if not o.rent and r:NextNumber() < 0.75 then
		yardSign(m, L * at(-20, 0, -2.6) * turn(pi), "HALCÓN SECURITY\nARMED RESPONSE", rgb(26, 52, 104), rgb(232, 232, 226))
	end
	if r:NextNumber() < 0.7 then
		camera(m, L * at(24.4, 8.8, 11.7), (L * at(4, 1, -14)).Position, "a house on " .. o.street)
	end
	return m
end

-- ---------------------------------------------------------------------------------------------------------
local only = RaycastParams.new()
only.FilterType = Enum.RaycastFilterType.Include
only.FilterDescendantsInstances = { workspace.Terrain }
local function ground(x, z)
	local hit = workspace:Raycast(V(x, 700, z), V(0, -1000, 0), only)
	return hit and hit.Position.Y or 0
end

local function pointLot()
	for _, p in workspace.City.H_Road:GetChildren() do
		if p:IsA("Part") and p.Shape == Enum.PartType.Cylinder and math.abs(p.Size.Y - 50) < 0.1 then
			return p
		end
	end
	error("run HillsBuilder.road() first: no Diablo Point")
end

-- Where the villas go: both sides, every lot that's off the road, straight, level enough and clear.
local function lots(line)
	local found = {}
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { workspace.Terrain, workspace:FindFirstChild("Cars"), workspace:FindFirstChild("People") }
	local function frame(i, s)
		local fr = HB.frameAt(line, i)
		local gate = fr * at(s * (C.WIDE / 2 + 5), 0, 0)
		local look = (fr.Position - gate.Position) * V(1, 0, 1)
		return CFrame.lookAt(gate.Position + V(0, 0.3, 0), gate.Position + V(0, 0.3, 0) + look.Unit)
	end
	local function clear(L)
		for x = -28, 28, 7 do
			for z = -1, 55, 7 do
				local p = L * V(x, 0, z)
				if p.X < C.EDGE[1] or p.Z < C.EDGE[2] or (p * V(1, 0, 1) - HB.POINT * V(1, 0, 1)).Magnitude < 44 then
					return false
				end
				for _, q in line do
					if (V(p.X - q.X, 0, p.Z - q.Z)).Magnitude < 12.5 then
						return false
					end
				end
				for _, other in found do
					local o = other.cf:PointToObjectSpace(p)
					if math.abs(o.X) < 28 and o.Z > -2 and o.Z < 57 then
						return false
					end
				end
			end
		end
		for _, p in workspace:GetPartBoundsInBox(L * at(0, 16, 27), V(56, 30, 56), overlap) do
			if p.CanCollide and p.Transparency < 0.95 then
				return false
			end
		end
		return true
	end
	for _, s in { 1, -1 } do -- going west, +X is north: 1 = the north side
		local i = 10
		while i <= #line - 8 do
			local a, b = line[i - 6], line[i + 6]
			local da = (line[i] - a) * V(1, 0, 1)
			local db = (b - line[i]) * V(1, 0, 1)
			local straight = da.Unit:Dot(db.Unit) > 0.94
			local level = math.abs(b.Y - a.Y) < 8.2 -- a hill street: the lots step down with it
			local L = frame(i, s)
			if straight and level and clear(L) then
				table.insert(found, { cf = L, i = i, side = s })
				i += 13
			else
				i += 2
			end
		end
	end
	return found
end

-- The pad: air above it, ground under it stepping out like a graded bank, a retaining wall where the hill
-- stands behind it. Returns the parts it needs (walls, columns) to build after.
local function grade(L)
	local terrain = workspace.Terrain
	local back, sides = -math.huge, -math.huge
	for x = -26, 26, 13 do
		local p = L * V(x, 0, 56)
		back = math.max(back, ground(p.X, p.Z) - L.Y)
	end
	for _, x in { -27, 27 } do
		for z = 0, 54, 9 do
			local p = L * V(x, 0, z)
			sides = math.max(sides, ground(p.X, p.Z) - L.Y)
		end
	end
	terrain:FillBlock(L * at(0, 40, 27.5), V(C.LOT + 4, 86, 57), M.Air)
	for k = 0, 8 do
		local top = -3 - k * 5
		local lowest = math.huge
		for _, c in { V(-1, 0, 0), V(1, 0, 0), V(0, 0, 1), V(-1, 0, 1), V(1, 0, 1) } do
			local p = L * V(c.X * (C.LOT / 2 + k * 4), 0, 27 + c.Z * (27 + k * 4))
			lowest = math.min(lowest, ground(p.X, p.Z) - L.Y)
		end
		terrain:FillBlock(L * at(0, top - 2.5, 27 + k * 2), V(C.LOT + k * 8, 5, 54 + k * 4), M.Ground)
		if top < lowest - 6 then
			break
		end
	end
	return back, sides
end

local function pave(f, line, lotList)
	local W = C.WIDE
	local function nearLot(p, pad)
		for _, l in lotList do
			local o = l.cf:PointToObjectSpace(p)
			if math.abs(o.X) < 26 + pad and o.Z > -pad - 1 and o.Z < 56 + pad then
				return true
			end
		end
		return false
	end
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		local mid, len = (a + b) / 2, (b - a).Magnitude
		local c = CFrame.lookAt(mid, b)
		solid(f, V(W, 1.2, len + 3), c * at(0, -0.6, 0), ASPHALT, M.Asphalt)
		if i > 6 then
			for _, x in { -0.25, 0.25 } do
				deco(f, V(0.22, 0.05, len + 0.3), c * at(x, 0.02, 0), YELLOW, M.SmoothPlastic)
			end
		end
		for _, x in { -W / 2 - 0.4, W / 2 + 0.4 } do -- a proper curb up here
			deco(f, V(0.8, 0.5, len + 0.8), c * at(x, 0.15, 0), CURB, M.Concrete)
		end
	end
	local lamps, side = 0, 1
	for i = 7, #line - 2, 2 do
		local fr = HB.frameAt(line, i)
		for _, s in { -1, 1 } do -- a rail where the ground drops away and there's no lot
			local e = fr * at(s * (W / 2 + 1.2), 0, 0)
			local below = ground((fr * at(s * (W / 2 + 7), 0, 0)).X, (fr * at(s * (W / 2 + 7), 0, 0)).Z)
			if below < fr.Y - 5 and not nearLot(e.Position, 3) then
				local n = HB.frameAt(line, i + 2) * at(s * (W / 2 + 1.2), 0, 0)
				HB.railing(f, e.Position, n.Position, 2.2)
			end
		end
		lamps += 8
		if lamps > 84 then
			local spot = fr * at(side * (W / 2 + 2.5), 0, 0)
			if not nearLot(spot.Position, 1) then
				lamps, side = 0, -side
				T.streetLamp(f, CFrame.lookAt(spot.Position, fr.Position * V(1, 0, 1) + V(0, spot.Y, 0)))
			end
		end
	end
	-- the cul-de-sac at the end of Encanto Dr
	local e = line[#line]
	local disc = solid(f, V(1.2, 48, 48), CFrame.new(C.END.X, e.Y - 0.6, C.END.Z) * CFrame.Angles(0, 0, pi / 2), ASPHALT, M.Asphalt)
	disc.Shape = Enum.PartType.Cylinder
	for k = 0, 23 do
		local t = k / 24 * 2 * pi
		local d = V(math.cos(t), 0, math.sin(t))
		if d.X > -0.75 then -- open toward the road (west)
			deco(f, V(0.8, 0.5, 6.6), CFrame.lookAt(V(C.END.X, e.Y + 0.15, C.END.Z) + d * 24.4, V(C.END.X, e.Y + 0.15, C.END.Z) + d * 24.4 + d:Cross(Vector3.yAxis)), CURB, M.Concrete)
		end
	end
	-- the street signs: where Mirador Dr leaves the Point, where it becomes Encanto Dr
	local function sign(i, s, text)
		local foot = HB.frameAt(line, i) * at(s * (W / 2 + 2.5), 0, 0)
		cyl(f, 10, 0.3, foot * at(0, 5, 0), STEEL, M.Metal)
		local plate = deco(f, V(7.5, 1.4, 0.15), foot * at(0, 9.6, 0) * turn(pi / 2), rgb(30, 90, 60), M.SmoothPlastic)
		words(plate, text, WHITE, Enum.Font.Oswald, Enum.NormalId.Front)
		words(plate, text, WHITE, Enum.Font.Oswald, Enum.NormalId.Back)
	end
	sign(9, -1, "MIRADOR DR")
	for i, p in line do
		if p.Z < C.ENCANTO then
			sign(i + 3, 1, "ENCANTO DR")
			break
		end
	end
end

-- The way in: a stone wall with the name at the foot of Cresta Rd, by Sereno St.
local function entrance(f)
	local cf = CFrame.lookAt(V(362, 0.2, -402), V(340, 0.2, -402))
	local stone = rgb(150, 140, 122)
	solid(f, V(26, 5.5, 2), cf * at(0, 2.75, 0), stone, M.Cobblestone)
	deco(f, V(26.4, 0.5, 2.4), cf * at(0, 5.75, 0), rgb(120, 112, 98), M.Concrete)
	local face = deco(f, V(22, 2.4, 0.2), cf * at(0, 3.2, -1.1), rgb(150, 140, 122), M.Cobblestone)
	words(face, "CRESTA HEIGHTS", rgb(206, 184, 120), Enum.Font.Fondamento, Enum.NormalId.Front)
	for _, x in { -14, 14 } do
		solid(f, V(2.6, 7, 2.6), cf * at(x, 3.5, 0), stone, M.Cobblestone)
		T.wallLamp(f, cf * at(x, 7.4, 0))
	end
	local r = Random.new(77)
	for _, x in { -10, -3, 4, 11 } do
		deco(f, V(4.4, 2.6, 2.6), cf * at(x, 1.3, -2.6), rgb(54, 70, 42), M.Grass).Shape = Enum.PartType.Ball
	end
	cypress(f, cf * at(-18, 0, 1), 22, r)
	cypress(f, cf * at(18, 0, 1), 24, r)
	-- the guard booth (Law.Heights.Gate, Server.HeightsWatch): a window on the road, the arm up
	local g = CFrame.lookAt(V(362, 0.2, -432), V(340, 0.2, -432))
	local wall, navy = rgb(214, 210, 200), rgb(30, 40, 66)
	solid(f, V(8, 0.6, 8), g * at(0, 0.3, 2), rgb(150, 146, 138), M.Concrete)
	solid(f, V(7, 8, 0.6), g * at(0, 4.6, 5.4), wall, M.Plaster)
	solid(f, V(0.6, 8, 7), g * at(-3.2, 4.6, 2), wall, M.Plaster)
	solid(f, V(7, 3, 0.6), g * at(0, 2.1, -1.4), wall, M.Plaster)
	local glass = deco(f, V(6.4, 4.4, 0.2), g * at(0, 5.8, -1.4), rgb(60, 72, 80), M.Glass)
	glass.Transparency = 0.4
	solid(f, V(9, 0.6, 9), g * at(0, 8.9, 2), navy, M.Concrete)
	local plate = deco(f, V(6.4, 1.1, 0.2), g * at(0, 9.8, -2.4), navy, M.SmoothPlastic)
	words(plate, "HALCÓN SECURITY", rgb(232, 232, 226), Enum.Font.GothamBold, Enum.NormalId.Front)
	T.wallLamp(f, g * at(2.4, 8.2, -1.8))
	solid(f, V(0.9, 3.4, 0.9), g * at(-5.5, 1.7, -4), rgb(206, 166, 52), M.Metal)
	for k = 0, 3 do -- the arm, raised
		deco(f, V(0.45, 3.6, 0.45), g * at(-5.5, 5.2 + k * 3.6, -4), k % 2 == 0 and rgb(230, 228, 222) or rgb(196, 44, 40), M.SmoothPlastic)
	end
end

function C.build()
	local lot = pointLot()
	local old = workspace.City:FindFirstChild("CH_Villas") -- its own houses would be in the way of its lots
	if old then
		old:Destroy()
	end
	local y0 = lot.Position.Y + 0.6
	-- open Diablo Point's low wall where Mirador Dr leaves it
	for _, p in workspace.City.H_Road:GetChildren() do
		if p:IsA("Part") and p.Material == M.Cobblestone and (V(p.Position.X, 0, p.Position.Z) - V(-487, 0, -694)).Magnitude < 13 then
			p:Destroy()
		end
	end
	local line = HB.line(C.ROUTE, { y0 = y0, level = 6 })
	C.last = line
	HB.shape(line, 6)
	-- the cul-de-sac's ground
	local e = line[#line]
	workspace.Terrain:FillBlock(CFrame.new(C.END.X, e.Y + 26, C.END.Z), V(52, 58, 52), M.Air)
	workspace.Terrain:FillBlock(CFrame.new(C.END.X, e.Y - 8, C.END.Z), V(56, 10, 56), M.Ground)
	local list = lots(line)
	for _, l in list do
		l.back, l.sides = grade(l.cf)
		task.wait()
	end
	-- the homes folder: villas for rent have their doors there
	local homes = workspace:FindFirstChild("Homes")
	assert(homes, "run CityBuilder.homes() first")
	for _, d in homes:GetChildren() do
		if d:GetAttribute("Out") == C.NAME then
			d:Destroy()
		end
	end
	local rentals = 0
	local result = stage("CH_Villas", function(f)
		pave(f, line, list)
		entrance(f)
		local r = Random.new(5150)
		local numbers = {}
		table.sort(list, function(a, b)
			return a.i < b.i or (a.i == b.i and a.side < b.side)
		end)
		for n, l in list do
			local street = streetOf(l.cf.Position)
			numbers[street] = (numbers[street] or 0) + 1
			local number = (street == "Mirador Dr" and 2000 or 1400) + numbers[street] * 12 + (l.side == 1 and 1 or 0)
			local rent = n % 3 == 1
			local m = villa(f, l.cf, r, { number = number, street = street, rent = rent })
			m:SetAttribute("Address", number .. " " .. street)
			-- a stone retaining wall where the hill stands behind or beside the pad
			if l.back > 3 then
				local h = math.min(l.back + 1, 26)
				solid(m, V(C.LOT + 4, h, 1.6), l.cf * at(0, h / 2 - 1, 56.2), rgb(132, 122, 106), M.Cobblestone)
			end
			if l.sides > 3 then
				local h = math.min(l.sides + 1, 26)
				for _, x in { -1, 1 } do
					solid(m, V(1.6, h, 56), l.cf * at(x * (C.LOT / 2 + 1.4), h / 2 - 1, 27.5), rgb(132, 122, 106), M.Cobblestone)
				end
			end
			-- columns under the deck where the ground falls away
			for _, x in { -24, 0, 24 } do
				for _, z in { 42, 52 } do
					local p = l.cf * at(x, 0, z)
					local gy = ground(p.X, p.Z)
					local h = p.Y - gy + 3
					if h > 3 then
						solid(m, V(1.8, h, 1.8), CFrame.new(p.X, p.Y - 0.9 - h / 2, p.Z), rgb(150, 146, 138), M.Concrete)
					end
				end
			end
			if rent then
				local address = number .. " " .. street
				for _, s in m:GetDescendants() do
					if s.Name == "Slab" and s.Parent.Name == "Door" then
						local door = deco(homes, V(4, 7.6, 0.6), CFrame.new(s.Position) * (s.CFrame - s.Position), DARK, M.SmoothPlastic)
						door.Name, door.Transparency, door.CanCollide = address, 1, false
						door:SetAttribute("Address", address)
						door:SetAttribute("Size", "Villa")
						door:SetAttribute("Out", C.NAME)
						s.Color = rgb(96, 70, 48)
						local room = deco(m.Shell, V(36 - 2.2, 0.2, 28 - 2.2), l.cf * at(-6, 0.2, 26), DARK, M.SmoothPlastic)
						room.Name, room.Transparency, room.CanCollide = "Room", 1, false
						room:SetAttribute("Address", address)
						CollectionService:AddTag(room, "HomeRoom")
						rentals += 1
						break
					end
				end
			end
			task.wait()
		end
	end)
	-- no wild thorn on a lawn or the road
	local gone = 0
	for _, t in CollectionService:GetTagged("WildThorn") do
		if t:IsA("BasePart") then
			local p = t.Position
			local hit = false
			for _, q in line do
				if V(p.X - q.X, 0, p.Z - q.Z).Magnitude < 16 then
					hit = true
					break
				end
			end
			for _, l in list do
				local o = l.cf:PointToObjectSpace(p)
				if math.abs(o.X) < 32 and o.Z > -4 and o.Z < 62 then
					hit = true
				end
			end
			if hit then
				t:Destroy()
				gone += 1
			end
		end
	end
	return result .. (" | %d villas, %d for rent, %d thorn taken away"):format(#list, rentals, gone)
end

function C.all()
	return C.build()
end

return C
