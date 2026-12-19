--[[
	KitBuilder: the building kit of The Flats, from docs/art/flats-building-kit.png.
	Runs only in Studio: require(ServerStorage.KitBuilder).build() makes the four models in
	ServerStorage.CityKit. Kit.place(name, parent, cf, look) puts a copy on the map in
	another color of its palette. About 3.5 studs to a meter, every doorway at least 8 high.

	cf = the ground in the middle of the building; the front faces -Z.
	Every place you can rent has a part called "Room" lying on its floor: the clear space,
	for machines. Parts with the attribute Paint change color with the look.
]]

local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local T = require(script.Parent.CityBuilder).tools
local cyl, words, at, turn, prop, picture, tag = T.cyl, T.words, T.at, T.turn, T.prop, T.picture, T.tag
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local FRONT = Enum.NormalId.Front
local rng = Random.new(77)

local Kit = {}

-- The palettes on the sheet: { walls, trim }
local TERRACOTTA, SAGE, TAN, CREAM = rgb(190, 98, 78), rgb(142, 160, 130), rgb(206, 178, 128), rgb(222, 208, 186)
local OCHRE, RED, GREY = rgb(220, 168, 94), rgb(172, 62, 54), rgb(160, 158, 152)
Kit.Looks = {
	Bungalow = { { TERRACOTTA, CREAM }, { SAGE, CREAM }, { TAN, CREAM }, { CREAM, rgb(150, 120, 96) } },
	Apartments = { { rgb(194, 144, 114), RED }, { TERRACOTTA, CREAM }, { OCHRE, RED }, { TAN, rgb(122, 96, 78) }, { CREAM, TERRACOTTA } },
	CornerStore = { { rgb(224, 186, 122), RED }, { CREAM, RED }, { CREAM, GREY } },
	StripMall = { { rgb(214, 174, 124), RED }, { CREAM, TERRACOTTA }, { GREY, RED } },
	Cottage = { { SAGE, CREAM }, { TERRACOTTA, CREAM }, { rgb(176, 186, 196), rgb(224, 216, 202) }, { TAN, rgb(122, 96, 78) }, { rgb(214, 196, 150), RED }, { rgb(160, 120, 140), CREAM }, { CREAM, rgb(90, 110, 96) } },
	ShopRow = { { rgb(206, 184, 150), rgb(150, 140, 128) }, { rgb(180, 196, 186), rgb(120, 126, 118) }, { rgb(222, 196, 120), rgb(160, 80, 60) }, { rgb(196, 120, 96), rgb(140, 132, 120) }, { rgb(200, 200, 196), rgb(70, 90, 120) }, { rgb(214, 170, 160), rgb(130, 120, 110) } },
	Casita = { { rgb(214, 196, 150), rgb(122, 96, 78) }, { rgb(176, 186, 196), CREAM }, { TERRACOTTA, CREAM }, { rgb(200, 196, 184), RED }, { rgb(160, 120, 140), CREAM }, { SAGE, rgb(90, 110, 96) } },
	Fourplex = { { OCHRE, CREAM }, { rgb(194, 144, 114), CREAM }, { rgb(200, 196, 184), RED }, { rgb(150, 170, 160), CREAM }, { TAN, TERRACOTTA } },
}

local IRON, DARK, WHITE = rgb(46, 42, 40), rgb(38, 37, 38), rgb(224, 216, 202)
local SHINGLE, TAR, SLAB = rgb(100, 92, 88), rgb(92, 88, 84), rgb(150, 144, 136)
local WALL = 0.8 -- how thick

-- Basic pieces. Real colors, only a little faded: the sheet is warmer than the rest of the city.
local function box(f, size, cf, color, mat, paint, class)
	local p = Instance.new(class or "Part")
	p.Anchored, p.Size, p.CFrame = true, size, cf
	p.Color, p.Material = color:Lerp(Color3.new(), 0.06), mat or M.Plaster
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if paint then
		p:SetAttribute("Paint", paint)
	end
	p.Parent = f
	return p
end
local function deco(f, size, cf, color, mat, paint, class) -- you can't bump into it
	local p = box(f, size, cf, color, mat, paint, class)
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	return p
end
local function model(f, name)
	local m = Instance.new("Model")
	m.Name, m.Parent = name, f
	return m
end

--[[ A wall with holes in it. c = the ground in the middle of its outside face.
     bands = { { from, to, color, paint } } from the bottom up, holes = { { x, y, w, h } } (middle of each). ]]
local function wall(f, c, len, bands, holes, inside)
	local cuts = { -len / 2, len / 2 }
	for _, o in holes do
		table.insert(cuts, o[1] - o[3] / 2)
		table.insert(cuts, o[1] + o[3] / 2)
	end
	table.sort(cuts)
	local top = bands[#bands][2]
	local function run(from, to, color, paint, thick, z, mat)
		for i = 1, #cuts - 1 do
			local a, b = cuts[i], cuts[i + 1]
			if b - a > 0.02 then
				local mid, solids = (a + b) / 2, { { from, to } }
				for _, o in holes do
					if math.abs(mid - o[1]) < o[3] / 2 then
						local low, high, left = o[2] - o[4] / 2, o[2] + o[4] / 2, {}
						for _, s in solids do
							if low > s[1] then
								table.insert(left, { s[1], math.min(s[2], low) })
							end
							if high < s[2] then
								table.insert(left, { math.max(s[1], high), s[2] })
							end
						end
						solids = left
					end
				end
				for _, s in solids do
					if s[2] - s[1] > 0.02 then
						local p = (thick > 0.3 and box or deco)(f, V(b - a, s[2] - s[1], thick), c * at(mid, (s[1] + s[2]) / 2, z), color, mat, paint)
						if thick > 0.3 then -- rain streaks run down the whole wall, not each piece
							local t = picture(p, "WallGrime", FRONT, 34, top, 0.25):FindFirstChildOfClass("Texture")
							t.OffsetStudsU, t.OffsetStudsV = len / 2 - b, top - s[2]
						end
					end
				end
			end
		end
	end
	for _, b in bands do
		run(b[1], b[2], b[3], b[4], WALL, WALL / 2, M.Plaster)
	end
	if inside then
		run(inside[1], inside[2], inside[3], nil, 0.1, WALL + 0.05, M.Plaster)
	end
end

local function cracks(f, c, len, h, n) -- bare patches and stains where the stucco gave up
	for _ = 1, n do
		local w = rng:NextNumber(1.5, 4)
		local p = deco(f, V(w, w * rng:NextNumber(0.3, 0.7), 0.05), c * at(rng:NextNumber(-len / 2 + 2, len / 2 - 2), rng:NextNumber(0.6, h * 0.3), -0.02) * CFrame.Angles(0, 0, rng:NextNumber(-0.3, 0.3)), rgb(150, 138, 122), M.Concrete)
		p.Transparency = 0.45
	end
end

-- A window in a hole: frame, glass, a blind that glows at night. c = its middle, on the outside face.
local function window(f, c, w, h, o)
	o = o or {}
	local trim = o.trim or WHITE
	if o.cheap then -- 3 parts, for the packed-in houses nobody goes near: sill, glass, a blind or the dark
		deco(f, V(w + 1, 0.35, 0.8), c * at(0, -h / 2 - 0.1, -0.05), trim, M.Concrete, o.paint)
		local glass = deco(f, V(w, h, 0.1), c * at(0, 0, 0.3), rgb(56, 64, 70), M.Glass)
		glass.Transparency, glass.Reflectance, glass.CanCollide = 0.5, 0.08, true
		if rng:NextNumber() < 0.55 then
			local blind = deco(f, V(w, h * rng:NextNumber(0.4, 1), 0.08), c * at(0, 0, 0.5), rgb(196, 178, 140), M.Fabric)
			blind.CFrame = c * at(0, (h - blind.Size.Y) / 2, 0.5)
			if rng:NextNumber() < 0.6 then
				tag(blind, "NightWindow")
			end
		end
		if o.bars then
			for i = 0, 4 do
				deco(f, V(0.14, h + 0.6, 0.14), c * at(-w / 2 + w * i / 4, 0, -0.5), IRON, M.Metal)
			end
			deco(f, V(w + 0.3, 0.16, 0.16), c * at(0, 0, -0.5), IRON, M.Metal)
		end
		if o.ac then
			prop(f, "WindowAC", c * at(w * 0.2, -h / 2, -0.5))
		end
		return
	end
	for _, x in { -1, 1 } do
		deco(f, V(0.35, h + 0.7, 0.5), c * at(x * (w / 2 + 0.05), 0, 0.05), trim, M.Wood, o.paint)
	end
	deco(f, V(w + 0.8, 0.35, 0.5), c * at(0, h / 2 + 0.1, 0.05), trim, M.Wood, o.paint)
	deco(f, V(w + 1.2, 0.35, 0.9), c * at(0, -h / 2 - 0.1, -0.1), trim, M.Concrete, o.paint)
	local glass = deco(f, V(w, h, 0.1), c * at(0, 0, 0.3), rgb(70, 82, 88), M.Glass)
	glass.Transparency, glass.Reflectance = 0.72, 0.06
	glass.CanCollide = true
	for i = 1, math.max(1, math.round(w / 4)) - (w < 5 and 0 or 1) do
		local n = math.max(1, math.round(w / 4)) - (w < 5 and 0 or 1)
		deco(f, V(0.18, h, 0.26), c * at(-w / 2 + w * i / (n + 1), 0, 0.26), trim, M.Wood, o.paint)
	end
	if not o.bare then
		local shut = o.open and h * 0.45 or h
		local blind = deco(f, V(w, shut, 0.08), c * at(0, (h - shut) / 2, 0.55), rgb(196, 178, 140), M.Fabric)
		if rng:NextNumber() < 0.65 then
			tag(blind, "NightWindow")
		end
	end
	if o.bars then -- security bars, standing off the wall
		local n = math.max(3, math.floor(w / 0.75))
		for i = 0, n do
			deco(f, V(0.12, h + 0.7, 0.12), c * at(-w / 2 + w * i / n, 0, -0.55), IRON, M.Metal)
		end
		for _, y in { -0.5, 0, 0.5 } do
			deco(f, V(w + 0.3, 0.14, 0.14), c * at(0, y * (h + 0.2), -0.55), IRON, M.Metal)
		end
	end
	if o.ac then
		prop(f, "WindowAC", c * at(w * 0.2, -h / 2, -0.5))
	end
end

-- A door in its hole, hinged on the left. c = the middle of the doorstep, on the outside face.
local function door(f, c, w, h, color, gate)
	local d = model(f, "Door")
	for _, x in { -1, 1 } do
		deco(f, V(0.35, h + 0.3, 1), c * at(x * (w / 2 + 0.1), h / 2, 0.35), WHITE, M.Wood)
	end
	deco(f, V(w + 0.55, 0.35, 1), c * at(0, h + 0.15, 0.35), WHITE, M.Wood)
	local slab = box(d, V(w, h, 0.25), c * at(0, h / 2, 0.45), color, M.Wood)
	slab.Name = "Slab"
	slab.PivotOffset = at(-w / 2, -h / 2, 0)
	for _, y in { 0.27, 0.7 } do -- two pressed panels
		deco(d, V(w * 0.66, h * 0.3, 0.08), c * at(0, h * y, 0.3), color:Lerp(DARK, 0.18), M.Wood)
	end
	deco(d, V(0.25, 0.5, 0.35), c * at(w / 2 - 0.45, h * 0.45, 0.25), rgb(176, 150, 92), M.Metal)
	if gate then -- the iron security door in front of it
		for i = 0, 7 do
			deco(d, V(0.1, h - 0.3, 0.1), c * at(-w / 2 + 0.2 + (w - 0.4) * i / 7, h / 2, -0.05), IRON, M.Metal)
		end
		for i = 0, 5 do
			deco(d, V(w - 0.2, i % 5 == 0 and 0.28 or 0.12, 0.12), c * at(0, 0.3 + (h - 0.6) * i / 5, -0.05), IRON, M.Metal)
		end
	end
	return d
end

local function lantern(f, c) -- the yellow lamp by a door, on after dark
	deco(f, V(0.3, 0.7, 0.3), c * at(0, 0.4, -0.15), IRON, M.Metal)
	local lamp = deco(f, V(0.55, 0.8, 0.55), c * at(0, 0, -0.5), rgb(214, 178, 116), M.Glass)
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Enabled, light.Parent = 17, 1.1, rgb(255, 176, 96), false, lamp
	tag(lamp, "StreetLamp")
end

local function pipes(f, c, h, n) -- power meters and the pipes up to the roof
	for i = 1, n do
		local x = (i - (n + 1) / 2) * 1.7
		deco(f, V(1.1, 1.7, 0.6), c * at(x, 4.4, -0.3), rgb(118, 118, 114), M.Metal)
		local dial = deco(f, V(0.2, 0.8, 0.8), c * at(x, 4.6, -0.62) * turn(pi / 2), rgb(160, 164, 160), M.Glass)
		dial.Shape = Enum.PartType.Cylinder
		deco(f, V(0.22, i == 1 and h - 5 or 1.4, 0.22), c * at(x, i == 1 and (h + 5) / 2 or 5.9, -0.2), rgb(112, 110, 106), M.Metal)
		deco(f, V(0.2, 3.6, 0.2), c * at(x, 1.8, -0.2), rgb(112, 110, 106), M.Metal)
	end
end

local function graffiti(f, c, w, name)
	T.graffiti(f, c, w, name)
end

local function plants(f, c, len, n) -- dry bushes along a wall
	for i = 1, n do
		prop(f, "Bush", c * at(-len / 2 + len * (i - 0.5) / n + rng:NextNumber(-1, 1), -0.1, rng:NextNumber(-0.6, 0.6)) * turn(rng:NextNumber(0, 6)), rng:NextNumber(0.35, 0.8))
	end
end

local function roofUnit(f, c)
	prop(f, "RoofHVAC", c, rng:NextNumber(0.8, 1))
end

-- A roof with two slopes. c = middle of the house at the height of the eaves; the ridge runs along Z.
local function gable(f, c, w, long, rise, over, color, mat, ends, trim)
	local a = math.atan(rise / (w / 2))
	local reach = w / 2 + over
	for _, s in { -1, 1 } do
		local y = rise - reach / 2 * math.tan(a) + 0.3
		box(f, V(reach / math.cos(a) + 0.15, 0.5, long + over * 2), c * at(s * reach / 2, y, 0) * CFrame.Angles(0, 0, -s * a), color, mat)
		for _, z in { -1, 1 } do -- white boards along the edge
			deco(f, V(reach / math.cos(a) + 0.1, 0.75, 0.25), c * at(s * reach / 2, y - 0.25, z * (long / 2 + over)) * CFrame.Angles(0, 0, -s * a), WHITE, M.Wood, trim)
		end
		deco(f, V(0.25, 0.6, long + over * 2), c * at(s * reach, rise - reach * math.tan(a) + 0.1, 0), WHITE, M.Wood, trim)
	end
	deco(f, V(0.9, 0.3, long + over * 2), c * at(0, rise + 0.45, 0), color:Lerp(DARK, 0.2), mat)
	for _, z in ends do -- the stucco triangle at each end
		for _, s in { -1, 1 } do
			box(f, V(WALL, rise, w / 2), c * at(s * w / 4, rise / 2, z) * turn(-s * pi / 2), TAN, M.Plaster, "Main", "WedgePart")
		end
	end
end

-- The clear floor in a place you can rent.
local function room(f, c, w, d, kind)
	local p = box(f, V(w, 0.05, d), c * at(0, 0.03, 0), rgb(120, 104, 84), M.WoodPlanks)
	p.Name = "Room"
	p.Transparency, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = 1, false, false, false, false
	p:SetAttribute("Kind", kind)
end
local function bulb(f, c, color, range, power)
	local p = deco(f, V(0.9, 0.35, 0.9), c, rgb(226, 214, 186), M.Glass)
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color = (range or 26) * 0.85, power or 0.9, color or rgb(255, 206, 146)
	local low = Instance.new("Attachment") -- hung low, or it shines through onto the roof
	low.Position = V(0, -4, 0)
	low.Parent = p
	light.Parent = low
	return p
end

-- A long mirror leaning on the wall (Server.Mirror: change how you look). c = the floor where it stands, facing the room.
local function standMirror(f, c)
	local lean = c * CFrame.Angles(-0.1, 0, 0)
	deco(f, V(2.5, 5.2, 0.2), lean * at(0, 2.6, 0.1), rgb(66, 50, 38), M.Wood)
	local glass = deco(f, V(2.1, 4.8, 0.1), lean * at(0, 2.6, -0.02), rgb(96, 104, 106), M.Glass)
	glass.Reflectance, glass.CanQuery = 0.35, true
	glass.Name = "Mirror"
	glass:AddTag("Mirror")
	return glass
end

-- 1. The bungalow: 12 x 5.5 x 4.2 m ---------------------------------------------------
local function bungalow(f)
	local W, D, UP, EAVE = 42, 19.25, 1.3, 11
	local shell = model(f, "House")
	local main, trim = TERRACOTTA, CREAM
	local bands = { { 0, EAVE, main, "Main" } }
	local inner = rgb(196, 182, 156)
	box(shell, V(W - 0.4, UP, D - 0.4), at(0, UP / 2, 0), SLAB, M.Concrete) -- what it stands on
	box(shell, V(W - 1.6, 0.1, D - 1.6), at(0, UP + 0.05, 0), rgb(132, 104, 76), M.WoodPlanks).Name = "Floor"
	local front, back = at(0, 0, -D / 2), turn(pi) * at(0, 0, -D / 2)
	local left, right = turn(pi / 2) * at(0, 0, -W / 2), turn(-pi / 2) * at(0, 0, -W / 2)
	local inside = { UP, EAVE, inner }
	wall(shell, front, W, bands, { { -12.5, 6.2, 8, 5.4 }, { 0, UP + 4.1, 4.2, 8.2 }, { 14, 6.4, 6, 4.8 } }, inside)
	wall(shell, back, W, bands, { { -13, 6.6, 4.4, 4.4 }, { 0, 7.4, 3.4, 2.8 }, { 13, 6.6, 4.4, 4.4 } }, inside)
	wall(shell, left, D - WALL * 2, bands, { { 1, 6.6, 6.4, 4.6 } }, inside)
	wall(shell, right, D - WALL * 2, bands, { { 0, 6.6, 4.4, 4.6 } }, inside)
	for _, c in { left, right, back } do
		cracks(shell, c, D, 10, 3)
	end
	local opts = { paint = "Trim", trim = trim, bars = true }
	window(shell, front * at(-12.5, 6.2, 0), 8, 5.4, opts)
	window(shell, front * at(14, 6.4, 0), 6, 4.8, opts)
	window(shell, back * at(-13, 6.6, 0), 4.4, 4.4, { paint = "Trim", trim = trim })
	window(shell, back * at(0, 7.4, 0), 3.4, 2.8, { paint = "Trim", trim = trim })
	window(shell, back * at(13, 6.6, 0), 4.4, 4.4, { paint = "Trim", trim = trim, open = true })
	window(shell, left * at(1, 6.6, 0), 6.4, 4.6, { paint = "Trim", trim = trim, bars = true, ac = true })
	window(shell, right * at(0, 6.6, 0), 4.4, 4.6, { paint = "Trim", trim = trim, bars = true })
	door(shell, front * at(0, UP, 0), 4.2, 8.2, rgb(92, 66, 50), true)
	for _, x in { -6, 5 } do -- crawlspace vents
		deco(shell, V(1.8, 0.8, 0.15), left * at(x, 0.9, -0.05), rgb(96, 92, 86), M.Metal)
	end
	pipes(shell, right * at(6, 0, 0), EAVE, 1)

	-- roofs: the big gable, the lower one over the bedroom, and the porch
	gable(shell, at(-6, EAVE, 0), 30, D, 4, 1.3, SHINGLE, M.RoofShingles, { -D / 2 + 0.4, D / 2 - 0.4 }, "Trim")
	gable(shell, at(14.6, EAVE, 0) * turn(pi / 2), D, 12.8, 2.6, 1.1, SHINGLE, M.RoofShingles, { 6 }, "Trim")
	deco(shell, V(2, 1.2, 0.2), at(-6, EAVE + 1.7, -D / 2 - 0.05), rgb(112, 104, 94), M.Wood)
	local porch = model(f, "Porch")
	local pz = -D / 2 - 2.7
	box(porch, V(13.4, UP, 5.4), at(0, UP / 2, pz), SLAB, M.Concrete)
	for i = 1, 2 do
		box(porch, V(5.4, UP * (3 - i) / 3, 1.3), at(0, UP * (3 - i) / 6, pz - 2.7 - i * 1.2 + 0.55), SLAB, M.Concrete)
	end
	gable(porch, at(0, EAVE - 1, pz - 0.6), 13.4, 5, 2.7, 0.9, SHINGLE, M.RoofShingles, { -2.4 }, "Trim")
	deco(porch, V(1.6, 0.9, 0.2), at(0, EAVE + 0.2, pz - 3.05), rgb(112, 104, 94), M.Wood)
	box(porch, V(13.4, 0.9, 0.9), at(0, EAVE - 1.4, pz - 2.4), CREAM, M.Wood, "Trim")
	for _, x in { -5.8, 5.8 } do
		box(porch, V(2.2, 3.4, 2.2), at(x, UP + 1.7, pz - 1.8), TERRACOTTA, M.Plaster, "Main")
		box(porch, V(2.6, 0.35, 2.6), at(x, UP + 3.5, pz - 1.8), CREAM, M.Concrete, "Trim")
		box(porch, V(1.5, EAVE - 2 - UP - 3.5, 1.5), at(x, (EAVE - 2 + UP + 3.6) / 2, pz - 1.8), CREAM, M.Plaster, "Trim")
	end
	lantern(porch, front * at(4, 7.7, 0))
	local number = deco(porch, V(2.2, 0.9, 0.12), front * at(4, 6, -0.08), rgb(70, 60, 50), M.Wood)
	number.Name = "HouseNumber"
	words(number, "1427", rgb(226, 206, 160), Enum.Font.Oswald)
	deco(porch, V(1.1, 1.5, 0.5), front * at(4, 4.8, -0.25), rgb(150, 148, 142), M.Metal)

	-- on the roof: chimney pipe and a dish
	box(shell, V(2, 2.6, 2), at(-1.5, EAVE + 4, 3), rgb(124, 112, 104), M.Brick)
	deco(shell, V(2.5, 0.3, 2.5), at(-1.5, EAVE + 5.4, 3), DARK, M.Metal)
	deco(shell, V(0.2, 2.6, 0.2), at(7, EAVE + 2.6, -4), rgb(140, 140, 138), M.Metal)
	local dish = deco(shell, V(0.25, 3, 3), at(7.2, EAVE + 4.2, -4.4) * CFrame.Angles(0.4, 0.9, 0.3), rgb(182, 178, 170), M.Metal)
	dish.Shape = Enum.PartType.Cylinder

	-- inside: one big clear room, and a small bedroom behind a wall
	local home = model(f, "Inside")
	deco(home, V(W - 1.6, 0.1, D - 1.6), at(0, EAVE - 0.05, 0), rgb(186, 176, 156), M.Plaster)
	box(home, V(0.5, EAVE - UP, 10), at(9.5, (EAVE + UP) / 2, 3.8), inner, M.Plaster)
	box(home, V(0.5, EAVE - UP - 8.2, 7.2), at(9.5, EAVE - (EAVE - UP - 8.2) / 2, -4.9), inner, M.Plaster)
	box(home, V(0.5, EAVE - UP, 2.6), at(9.5, (EAVE + UP) / 2, -7.5), inner, M.Plaster)
	prop(home, "Kitchenette", at(-13, UP + 0.1, 7), nil, true)
	prop(home, "Mattress", at(16.5, UP + 0.1, 4.4) * turn(pi / 2), nil, true)
	prop(home, "Boxes", at(18.5, UP + 0.1, -6), nil, true)
	prop(home, "Couch", at(-17.6, UP + 0.1, -1) * turn(-pi / 2), nil, true)
	bulb(home, at(-5, EAVE - 0.4, 0))
	bulb(home, at(15, EAVE - 0.4, 0), nil, 16, 0.6)
	room(home, at(-3, UP + 0.1, -1.4), 23, 14, "Bungalow")
	standMirror(home, at(-18.4, UP + 0.1, -7.2) * turn(-pi / 4))

	-- the yard: dead grass, cracked concrete, chain link
	local yard = model(f, "Yard")
	local lawn = box(yard, V(60, 0.3, 40), at(5, 0.05, -4), rgb(126, 110, 78), M.Grass)
	picture(lawn, "GroundGrime", Enum.NormalId.Top, 31, 31, 0.1)
	box(yard, V(11, 0.36, 38), at(28, 0.1, -5), rgb(146, 140, 132), M.Concrete)
	box(yard, V(4.6, 0.36, 9), at(0, 0.1, -20), rgb(146, 140, 132), M.Concrete)
	local z = -23.8
	for _, run in { { -25, -2.6 }, { 2.6, 22 } } do
		T.fence(yard, V(run[1], 0.1, z), V(run[2], 0.1, z), 4.2)
	end
	T.fence(yard, V(-25, 0.1, z), V(-25, 0.1, 16), 4.2)
	T.fence(yard, V(34.6, 0.1, z), V(34.6, 0.1, 16), 4.2)
	plants(yard, at(-13, 0.2, -12), 14, 4)
	plants(yard, at(14, 0.2, -12), 10, 3)
	plants(yard, at(-13, 0.2, -23), 20, 5)
	plants(yard, at(12, 0.2, -23), 16, 4)
	prop(yard, "TrashCan", at(9, 0.2, -13.5), 1.1, true)
end

-- 2. Courtyard apartments: 28 x 12 x 7.5 m --------------------------------------------
local function apartments(f)
	local W, D, STORY, UP, TOP = 98, 42, 12.3, 0.5, 25.2
	local WING = 26 -- how wide each side of the U is
	local IN = W / 2 - WING -- where the courtyard starts
	local FACE, WALK = -4, -12 -- the middle's front wall, and the edge of the walkway
	local shell = model(f, "Building")
	local body, inner = rgb(206, 138, 100), rgb(190, 176, 150)
	local bands = { { 0, TOP, body, "Main" } }
	local floors = { UP, STORY + UP }
	local trim = { paint = "Trim", trim = CREAM }
	box(shell, V(W, UP, D), at(0, UP / 2, 0), SLAB, M.Concrete)

	local function holes(list) -- the same holes on both floors
		local out = {}
		for _, y in floors do
			for _, o in list do
				table.insert(out, { o[1], y + o[2], o[3], o[4] })
			end
		end
		return out
	end
	local function panes(c, list, odds)
		for i, y in floors do
			for k, o in list do
				window(shell, c * at(o[1], y + o[2], 0), o[3], o[4], { paint = "Trim", trim = CREAM, bars = i == 1, ac = (i + k) % 3 == odds, open = (i * k) % 4 == 3 })
			end
		end
	end
	local pane = { 0, 6, 5.4, 5 }
	for _, s in { -1, 1 } do
		local wing = at(s * (W / 2 - WING / 2), 0, 0)
		local front, back = wing * at(0, 0, -D / 2), wing * turn(pi) * at(0, 0, -D / 2)
		wall(shell, front, WING, bands, holes({ pane }))
		panes(front, { pane }, 0)
		wall(shell, back, WING, bands, holes({ { -6, 6.4, 4, 4 }, { 6, 6.4, 4, 4 } }))
		panes(back, { { -6, 6.4, 4, 4 }, { 6, 6.4, 4, 4 } }, 1)
		local out = at(s * W / 2, 0, 0) * turn(-s * pi / 2)
		local two = { { -10, 6, 5, 4.8 }, { 10, 6, 5, 4.8 } }
		wall(shell, out, D - WALL * 2, bands, holes(two))
		panes(out, two, 2)
		cracks(shell, out, D, 10, 5)
		cracks(shell, front, WING, 10, 3)
		pipes(shell, out * at(s * 17, 0, 0), TOP, 2)
		-- the side that looks into the courtyard, with a door on each floor
		local yardSide = at(s * IN, 0, 0) * turn(s * pi / 2)
		local doorX = -s * ((WALK + FACE) / 2) -- beside the walkway
		wall(shell, yardSide, D - WALL * 2, bands, holes({ { doorX, 4.1, 4.2, 8.2 } }))
		for _, y in floors do
			door(shell, yardSide * at(doorX, y, 0), 4.2, 8.2, rgb(104, 70, 52), y == UP)
		end
		gable(shell, wing * at(0, TOP, 0), WING, D, 1.7, 0.9, TAR, M.Concrete, { -D / 2 + 0.4, D / 2 - 0.4 }, "Trim")
		roofUnit(shell, wing * at(-s * 6, TOP + 0.9, 6))
	end

	local mid = IN * 2
	local deep = D / 2 - FACE
	local front = at(0, 0, FACE)
	local doors, glass = { { -17, 4.1, 4.2, 8.2 }, { 6, 4.1, 4.2, 8.2 } }, { { -8, 6, 6, 4.8 }, { 15, 6, 6, 4.8 } }
	wall(shell, front, mid, bands, holes({ doors[1], doors[2], glass[1], glass[2] }))
	panes(front, glass, 1)
	for _, y in floors do
		for _, o in doors do
			door(shell, front * at(o[1], y, 0), 4.2, 8.2, rgb(104, 70, 52), y == UP)
			lantern(shell, front * at(o[1] + 3.5, y + 8, 0))
		end
	end
	local back = turn(pi) * at(0, 0, -D / 2)
	local rear = { { -16, 6.4, 4, 4 }, { -7, 6.4, 4, 4 }, { 7, 6.4, 4, 4 }, { 16, 6.4, 4, 4 } }
	wall(shell, back, mid, bands, holes(rear))
	panes(back, rear, 0)
	box(shell, V(mid, 0.7, deep + 9.4), at(0, TOP + 0.2, (D / 2 + WALK) / 2 - 0.6), TAR, M.Concrete) -- the flat roof reaches over the walkway
	deco(shell, V(mid, 1.1, 0.4), at(0, TOP + 0.3, WALK - 1), RED, M.Metal, "Trim")
	roofUnit(shell, at(8, TOP + 0.5, 8))

	-- the upstairs walkway, its railing and the stairs
	local steel = model(f, "Walkway")
	local deck = STORY + UP
	box(steel, V(mid, 0.6, FACE - WALK), at(0, deck - 0.3, (FACE + WALK) / 2), rgb(142, 132, 122), M.Concrete)
	local function rail(a, b)
		local len = (b - a).Magnitude
		local c = CFrame.lookAt((a + b) / 2, b)
		for _, y in { 0.4, 3.4 } do
			deco(steel, V(0.2, 0.2, len), c * at(0, y, 0), IRON, M.Metal)
		end
		for i = 0, math.floor(len / 0.85) do
			deco(steel, V(0.1, 3, 0.1), CFrame.new(a:Lerp(b, i / math.floor(len / 0.85))) * at(0, 1.9, 0), IRON, M.Metal)
		end
		local stop = box(steel, V(0.2, 4, len), c * at(0, 2, 0), IRON, M.Metal)
		stop.Transparency, stop.CastShadow, stop.CanQuery = 1, false, false
	end
	local RUN, LOW, HIGH = 18, -5, 13 -- the stairs go from x = LOW on the ground to x = HIGH
	rail(V(-mid / 2, deck, WALK + 0.2), V(HIGH, deck, WALK + 0.2))
	rail(V(HIGH + 4.4, deck, WALK + 0.2), V(mid / 2, deck, WALK + 0.2))
	box(steel, V(4.4, 0.4, 4.4), at(HIGH + 2.2, deck - 0.2, WALK - 2.2), IRON, M.DiamondPlate)
	rail(V(HIGH + 4.3, deck, WALK - 4.3), V(HIGH + 4.3, deck, WALK))
	rail(V(HIGH, deck, WALK - 4.3), V(HIGH + 4.3, deck, WALK - 4.3))
	local steps = 16
	for i = 1, steps do
		deco(steel, V(RUN / steps + 0.15, 0.2, 3.8), at(LOW + RUN * (i - 0.5) / steps, deck * i / steps - 0.1, WALK - 2.2), IRON, M.DiamondPlate).CastShadow = true
	end
	local slope = math.atan((deck - UP) / RUN)
	local long = RUN / math.cos(slope)
	local ramp = box(steel, V(long, 0.2, 3.8), at(LOW + RUN / 2, (deck + UP) / 2 - 0.1, WALK - 2.2) * CFrame.Angles(0, 0, slope), IRON, M.Metal)
	ramp.Transparency, ramp.CastShadow = 1, false -- you walk on this, so the steps don't trip you
	for _, z in { -4.2, -0.2 } do
		local c = at(LOW + RUN / 2, (deck + UP) / 2, WALK + z) * CFrame.Angles(0, 0, slope)
		deco(steel, V(long, 0.9, 0.2), c * at(0, -0.3, 0), IRON, M.Metal)
		deco(steel, V(long, 0.2, 0.2), c * at(0, 3, 0), IRON, M.Metal)
		for i = 1, 15 do
			deco(steel, V(0.1, 3, 0.1), at(LOW + RUN * i / 16, UP + (deck - UP) * i / 16 + 1.5, WALK + z), IRON, M.Metal)
		end
	end
	for _, x in { -14, 0, HIGH + 4.2 } do
		box(steel, V(0.5, deck, 0.5), at(x, deck / 2, WALK + 0.3), IRON, M.Metal)
		deco(steel, V(0.5, TOP - deck, 0.5), at(x, (TOP + deck) / 2, WALK + 0.3), IRON, M.Metal)
	end
	-- somebody's laundry over the railing
	for i, color in { rgb(196, 190, 178), rgb(58, 58, 62), rgb(150, 46, 42), rgb(58, 66, 84), rgb(186, 180, 168) } do
		deco(steel, V(1.7, rng:NextNumber(1.8, 2.8), 0.14), at(-12 + i * 2.1, deck + 2.3, WALK + 0.05), color, M.Fabric)
	end

	-- eight homes: floors, ceilings, walls between them
	local home = model(f, "Inside")
	for _, y in floors do
		for _, u in {
			{ x = -(W / 2 - WING / 2), z = 0, w = WING, d = D }, { x = W / 2 - WING / 2, z = 0, w = WING, d = D },
			{ x = -IN / 2, z = (FACE + D / 2) / 2, w = IN, d = deep }, { x = IN / 2, z = (FACE + D / 2) / 2, w = IN, d = deep },
		} do
			local c = at(u.x, y, u.z)
			local w, d = u.w - WALL * 2, u.d - WALL * 2
			if y > UP then
				box(home, V(u.w - 0.2, 0.6, u.d - 0.2), c * at(0, -0.32, 0), rgb(150, 142, 130), M.Concrete)
			end
			deco(home, V(w, 0.08, d), c * at(0, 0.02, 0), y > UP and rgb(126, 98, 72) or rgb(138, 132, 120), y > UP and M.WoodPlanks or M.Concrete)
			deco(home, V(w, 0.1, d), c * at(0, STORY - 0.75, 0), rgb(186, 178, 160), M.Plaster)
			bulb(home, c * at(0, STORY - 1, -d * 0.2))
			prop(home, "Kitchenette", c * at(w / 2 - 5.2, 0, d / 2 - 1.5), nil, true)
			-- the bathroom in the back corner
			box(home, V(0.4, STORY - 0.8, 7), c * at(-w / 2 + 7.4, (STORY - 0.8) / 2, d / 2 - 3.5), inner, M.Plaster)
			box(home, V(3, STORY - 0.8, 0.4), c * at(-w / 2 + 1.5, (STORY - 0.8) / 2, d / 2 - 7), inner, M.Plaster)
			prop(home, "Mattress", c * at(-w / 2 + 2.6, 0, d / 2 - 11.5), nil, true)
			room(home, c * at(1, 0.05, -2.6), w - 4, d - 13, u.d == D and "ApartmentBig" or "Apartment")
		end
	end
	for _, y in floors do
		box(home, V(0.6, STORY - 0.6, deep - WALL * 2), at(0, y + (STORY - 0.6) / 2, (FACE + D / 2) / 2), inner, M.Plaster)
	end

	-- the courtyard and the fence out front
	local yard = model(f, "Yard")
	local court = box(yard, V(mid, 0.4, FACE + D / 2 + 6), at(0, 0.2, (FACE - D / 2 - 6) / 2), rgb(146, 138, 128), M.Concrete)
	picture(court, "GroundGrime", Enum.NormalId.Top, 26, 26, 0)
	for _, s in { -1, 1 } do
		box(yard, V(2.6, 6.2, 2.6), at(s * 8, 3.1, -D / 2 - 5.5), body, M.Plaster, "Main")
		box(yard, V(3.1, 0.5, 3.1), at(s * 8, 6.4, -D / 2 - 5.5), CREAM, M.Concrete, "Trim")
		T.fence(yard, V(s * 9.3, 0.1, -D / 2 - 5.5), V(s * W / 2, 0.1, -D / 2 - 5.5), 5)
		T.fence(yard, V(s * W / 2, 0.1, -D / 2 - 5.5), V(s * W / 2, 0.1, -D / 2), 5)
		box(yard, V(WING, 0.3, 6), at(s * (W / 2 - WING / 2), 0.1, -D / 2 - 3), rgb(126, 110, 78), M.Grass)
		plants(yard, at(s * (W / 2 - WING / 2), 0.2, -D / 2 - 2.6), WING - 4, 4)
	end
	graffiti(yard, at(W / 2 - 9, 5.4, -D / 2 - 0.08), 11, "ThrowSnoe")
	prop(yard, "Dumpster", at(W / 2 - 6, 0.2, -D / 2 - 2.6), nil, true)
	prop(yard, "Dumpster2", at(W / 2 - 13.4, 0.2, -D / 2 - 2.6), nil, true)
end

-- Shop pieces ------------------------------------------------------------------------
local function shopGlass(f, c, w, h, frame)
	local pane = deco(f, V(w, h, 0.12), c * at(0, 0, 0.35), rgb(120, 138, 144), M.Glass)
	pane.Transparency, pane.Reflectance, pane.CanCollide = 0.78, 0.05, true
	for _, x in { -1, 1 } do
		deco(f, V(0.3, h, 0.45), c * at(x * (w / 2 - 0.15), 0, 0.35), frame, M.Metal)
	end
	for _, y in { -1, 1 } do
		deco(f, V(w, 0.3, 0.45), c * at(0, y * (h / 2 - 0.15), 0.35), frame, M.Metal)
	end
	local n = math.max(0, math.round(w / 4.5) - 1)
	for i = 1, n do
		deco(f, V(0.2, h, 0.35), c * at(-w / 2 + w * i / (n + 1), 0, 0.35), frame, M.Metal)
	end
end
local function bars(f, c, w, h)
	local n = math.floor(w / 0.9)
	for i = 0, n do
		deco(f, V(0.12, h + 0.4, 0.12), c * at(-w / 2 + w * i / n, 0, -0.4), IRON, M.Metal)
	end
	for _, y in { -0.48, -0.16, 0.16, 0.48 } do
		deco(f, V(w + 0.3, 0.14, 0.14), c * at(0, y * h, -0.4), IRON, M.Metal)
	end
end
local function glassDoor(f, c, w, h)
	local d = model(f, "Door")
	local pane = box(d, V(w, h, 0.14), c * at(0, h / 2, 0.35), rgb(120, 138, 144), M.Glass)
	pane.Name, pane.Transparency, pane.CastShadow = "Slab", 0.75, false
	pane.PivotOffset = at(-w / 2, -h / 2, 0)
	for _, x in { -1, 1 } do
		deco(d, V(0.35, h, 0.3), c * at(x * (w / 2 - 0.17), h / 2, 0.35), DARK, M.Metal)
	end
	for _, y in { 0.17, h * 0.45, h - 0.17 } do
		deco(d, V(w, 0.34, 0.3), c * at(0, y, 0.35), DARK, M.Metal)
	end
	deco(d, V(0.14, 1.8, 0.3), c * at(w / 2 - 0.6, h * 0.5, 0), rgb(170, 168, 160), M.Metal)
	return d
end
local function tube(f, c, w) -- a bare fluorescent tube under a tin cover
	deco(f, V(w + 0.6, 0.3, 0.7), c * at(0, 0.35, -0.4), rgb(176, 172, 164), M.Metal)
	local p = deco(f, V(w, 0.3, 0.3), c * at(0, 0, -0.45), rgb(206, 208, 200), M.SmoothPlastic)
	local light = Instance.new("SpotLight")
	light.Face, light.Angle, light.Range, light.Brightness, light.Color, light.Enabled, light.Parent = Enum.NormalId.Bottom, 150, 18, 2, rgb(255, 238, 220), false, p
	tag(p, "NightNeon")
end
local function poster(f, c, text, color)
	words(deco(f, V(1.7, 2.6, 0.06), c * at(0, 0, -0.04), color, M.Cardboard), text, DARK, Enum.Font.Oswald)
end
local function bollard(f, c)
	local p = cyl(f, 3.4, 0.7, c * at(0, 1.7, 0), rgb(214, 160, 52), M.Metal)
	p.Color = rgb(196, 148, 52)
end

-- 3. The corner store: 15 x 8 x 4.8 m -------------------------------------------------
local function cornerStore(f)
	local W, D, H, UP = 52.5, 28, 16.8, 0.6
	local shell = model(f, "Store")
	local top = rgb(224, 186, 122)
	local bands = { { 0, 9.6, RED, "Trim" }, { 9.6, H, top, "Main" } }
	local inner = { UP, 12.4, rgb(186, 178, 156) }
	local pad = box(shell, V(W + 4, UP, D + 12), at(0, UP / 2, -4), SLAB, M.Concrete)
	picture(pad, "GroundGrime", Enum.NormalId.Top, 26, 26, 0)
	local front, back = at(0, 0, -D / 2), turn(pi) * at(0, 0, -D / 2)
	local left, right = turn(pi / 2) * at(0, 0, -W / 2), turn(-pi / 2) * at(0, 0, -W / 2)
	wall(shell, front, W, bands, { { -14, 5.6, 13, 6 }, { 0, UP + 4.2, 5.6, 8.4 }, { 14, 5.6, 13, 6 } }, inner)
	wall(shell, back, W, bands, { { 18, UP + 4.1, 4.4, 8.2 } }, inner)
	wall(shell, left, D - WALL * 2, bands, {}, inner)
	wall(shell, right, D - WALL * 2, bands, {}, inner)
	for _, c in { left, right, back } do
		cracks(shell, c, D, 12, 5)
	end
	for _, x in { -14, 14 } do
		shopGlass(shell, front * at(x, 5.6, 0), 13, 6, DARK)
		bars(shell, front * at(x, 5.6, 0), 13, 6)
		tube(shell, front * at(x, 10, 0), 9.5)
	end
	glassDoor(shell, front * at(0, UP, 0), 5.6, 8.4)
	door(shell, back * at(18, UP, 0), 4.4, 8.2, rgb(96, 92, 88))
	local awning = deco(shell, V(9.6, 1.5, 3.6), front * at(0, 10.1, -1.8), RED, M.Metal, "Trim", "WedgePart")
	awning.CastShadow = true
	for x = -4.4, 4.5, 0.8 do -- ribs
		deco(shell, V(0.1, 0.12, 3.9), front * at(x, 10.2, -1.8) * CFrame.Angles(-math.atan(1.5 / 3.6), 0, 0), RED:Lerp(DARK, 0.3), M.Metal)
	end

	-- the painted name: red and blue brush letters, two strokes under them
	local board = deco(shell, V(40, 5.2, 0.06), front * at(0, 13.5, -0.05), top, M.Plaster, "Main")
	board.Name = "Name"
	board.Transparency = 1
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.MaxDistance = FRONT, Enum.SurfaceGuiSizingMode.PixelsPerStud, 24, 1, 500
	gui.Parent = board
	for i, piece in { { "La Esquina", rgb(158, 44, 38), 0.02, 0.56 }, { "Market", rgb(44, 58, 88), 0.6, 0.38 } } do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency, label.TextScaled = 1, true
		label.FontFace = Font.new("rbxasset://fonts/families/Kalam.json", Enum.FontWeight.Bold, Enum.FontStyle.Italic)
		local thick = Instance.new("UIStroke") -- a loaded brush
		thick.Thickness, thick.Color, thick.Parent = 3, piece[2], label
		label.Text, label.TextColor3, label.Rotation = piece[1], piece[2], -2
		label.Position, label.Size, label.Parent = UDim2.fromScale(piece[3], -0.06), UDim2.fromScale(piece[4], 1.12), gui
		local line = Instance.new("Frame")
		line.BackgroundColor3, line.BorderSizePixel, line.Rotation = rgb(158, 44, 38), 0, -2
		line.Position, line.Size, line.Parent = UDim2.fromScale(piece[3] + 0.04, 0.86 - i * 0.02), UDim2.new(piece[4] - 0.08, 0, 0, 7), gui
	end

	-- flat roof behind a low wall
	box(shell, V(W - 1.6, 0.6, D - 1.6), at(0, 14.6, 0), TAR, M.Concrete).Name = "Roof"
	for _, side in { { front, W }, { back, W }, { left, D }, { right, D } } do
		deco(shell, V(side[2] + 0.6, 0.5, 1.4), side[1] * at(0, H + 0.2, 0.4), CREAM, M.Concrete)
	end
	roofUnit(shell, at(-13, 14.9, 2))
	roofUnit(shell, at(12, 14.9, 3) * turn(0.3))

	-- out front and on the sides
	local street = model(f, "Outside")
	local function booth(c) -- the pay phone
		box(street, V(2.6, 4.4, 1.3), c * at(0, 5, -0.65), rgb(120, 118, 120), M.Metal)
		deco(street, V(2, 3.2, 0.2), c * at(0, 4.8, -1.3), rgb(44, 44, 48), M.Metal)
		deco(street, V(0.9, 1.2, 0.2), c * at(0.4, 5, -1.45), rgb(150, 150, 150), M.Metal)
		deco(street, V(0.35, 1.7, 0.4), c * at(-0.6, 5, -1.55), rgb(22, 22, 24), M.SmoothPlastic)
		local sign = deco(street, V(2.7, 0.8, 1.4), c * at(0, 7.6, -0.65), rgb(96, 62, 128), M.Metal)
		words(sign, "PHONE", WHITE, Enum.Font.GothamBold, nil, true)
		tag(sign, "GlowSign")
	end
	booth(front * at(-23.4, 0, 0))
	local ice = front * at(-16.5, UP, -2.2)
	box(street, V(6.4, 4.2, 3.4), ice * at(0, 2.1, 0), rgb(196, 198, 196), M.Metal)
	box(street, V(6.4, 1.5, 3.4), ice * at(0, 4.95, 0), rgb(196, 198, 196), M.Metal, nil, "WedgePart")
	words(deco(street, V(3.6, 1.7, 0.06), ice * at(0, 2, -1.74), rgb(196, 198, 196), M.Metal), "ICE", rgb(52, 88, 138), Enum.Font.GothamBlack)
	for _, x in { -1.6, 1.6 } do
		deco(street, V(2.9, 1.2, 0.1), ice * at(x, 4.95, -0.1) * CFrame.Angles(math.atan(3.4 / 1.5) - pi, 0, 0) * at(0, 0, 0.12), rgb(150, 164, 170), M.Glass)
	end
	for _, x in { 11, 17 } do
		bollard(street, front * at(x, UP, -5))
	end
	poster(street, front * at(-5.2, 5, 0), "CALL\nHOME\n2¢ MIN", rgb(214, 182, 92))
	poster(street, front * at(5.2, 5.2, 0), "MONEY\nORDERS", rgb(196, 178, 150))
	poster(street, front * at(23, 6.4, 0), "FRESH\nPAN DULCE", rgb(206, 128, 84))
	poster(street, front * at(23, 3.4, 0), "NO\nCREDIT", rgb(190, 184, 166))
	graffiti(street, left * at(-3, 5.4, -0.08), 13, "ThrowDvls")
	graffiti(street, right * at(2, 5, -0.08), 13, "ThrowHek")
	prop(street, "Dumpster", right * at(-7, 0.1, -3), nil, true)
	pipes(street, right * at(10.5, 0, 0), H, 2)
	plants(street, left * at(0, 0, -1), D, 3)
	T.weeds(street, right, D)

	-- inside: shelves, fridges along the back, the counter by the door
	local shop = model(f, "Inside")
	deco(shop, V(W - 1.8, 0.06, D - 1.8), at(0, UP + 0.03, 0), rgb(160, 152, 136), M.Concrete).Name = "DryFloor"
	deco(shop, V(W - 1.8, 0.1, D - 1.8), at(0, 12.4, 0), rgb(190, 186, 172), M.Plaster)
	for i = 0, 5 do
		prop(shop, "Fridge", at(-22 + i * 2.7, UP, D / 2 - 2.4), 1.15, true)
	end
	for _, x in { -18, -10, 6 } do
		for _, z in { -3.4, 3.4 } do
			prop(shop, "SnackShelf", at(x, UP, z) * turn(pi / 2), 1.5, true)
		end
	end
	prop(shop, "Counter", at(17, UP, -4) * turn(pi / 2), 1.6, true)
	prop(shop, "Register", at(17, UP + 2.7, -4) * turn(pi / 2))
	for _, x in { -14, 0, 14 } do
		bulb(shop, at(x, 12.2, 0), rgb(255, 226, 176), 26, 1)
	end
end

-- 4. The strip mall: 32 x 9 x 5 m ------------------------------------------------------
Kit.Units = { -- name on the sign, board, letters, font, the light inside
	{ "LAUNDROMAT", rgb(226, 226, 222), rgb(34, 70, 150), rgb(150, 196, 255), "Laundry" },
	{ "TACO SPOT", rgb(222, 176, 52), rgb(176, 36, 30), rgb(255, 132, 96), "Food" },
	{ "PHONE REPAIR", rgb(118, 52, 148), rgb(236, 226, 240), rgb(186, 110, 255), "Phones" },
	{ "CHECK CASHING", rgb(222, 206, 62), rgb(34, 70, 40), rgb(214, 255, 110), "Cash" },
}
local FILL = {
	Laundry = function(f, c, w, d)
		for i = 0, 6 do
			prop(f, "Washer", c * at(-w / 2 + 3.2 + i * 2.9, 0, d / 2 - 1.7), 1.15, true)
		end
		for i = 0, 2 do
			prop(f, "Washer", c * at(-w / 2 + 1.7, 0, d / 2 - 8 - i * 2.9) * turn(-pi / 2), 1.15, true)
		end
		prop(f, "Bench", c * at(2, 0, -2), 1, true)
	end,
	Food = function(f, c, w, d)
		for i = -1, 1 do
			prop(f, "Counter", c * at(i * 4.6, 0, 3), 1.4, true)
		end
		for _, x in { -7, 0, 7 } do
			box(f, V(3.4, 0.25, 3.4), c * at(x, 2.7, -6), rgb(150, 52, 44), M.SmoothPlastic)
			box(f, V(0.4, 2.6, 0.4), c * at(x, 1.3, -6), rgb(98, 102, 106), M.Metal)
		end
		words(deco(f, V(14, 3, 0.1), c * at(0, 9, d / 2 - 0.2), rgb(52, 34, 30), M.Wood), "TACOS  3 x $5     BURRITO  $8     AGUA  $2", rgb(240, 206, 130), Enum.Font.PermanentMarker)
	end,
	Phones = function(f, c, w, d)
		for i = -1, 1 do
			prop(f, "GadgetWall", c * at(i * 7, 2, d / 2 - 0.6), 1.2)
			prop(f, "JewelCase", c * at(i * 5.6, 0, 1), 1.25, true)
		end
	end,
	Cash = function(f, c, w, d)
		box(f, V(w, 3.6, 1.2), c * at(0, 1.8, 2), rgb(112, 92, 66), M.Wood)
		local glass = box(f, V(w, 6, 0.2), c * at(0, 6.6, 2), rgb(150, 168, 160), M.Glass)
		glass.Transparency = 0.7
		for i = -1, 1 do
			deco(f, V(0.4, 6, 0.4), c * at(i * w / 3, 6.6, 2), DARK, M.Metal)
		end
		words(deco(f, V(12, 1.6, 0.1), c * at(0, 10.4, 1.8), rgb(38, 60, 42), M.Metal), "NO CHECKS OVER $500", rgb(220, 206, 130), Enum.Font.GothamBold)
	end,
}

local function stripMall(f)
	local W, D, H, UP, ROOF = 112, 31.5, 17.5, 0.6, 14
	local SERVICE = 8 -- the bay with the back-room door, on the left
	local shell = model(f, "Mall")
	local body = rgb(214, 174, 124)
	local bands = { { 0, H - 0.6, body, "Main" } }
	local inner = { UP, 13, rgb(184, 178, 164) }
	local pad = box(shell, V(W + 2, UP, D + 8), at(0, UP / 2, -3), SLAB, M.Concrete)
	picture(pad, "GroundGrime", Enum.NormalId.Top, 26, 26, 0)
	local front, back = at(0, 0, -D / 2), turn(pi) * at(0, 0, -D / 2)
	local left, right = turn(pi / 2) * at(0, 0, -W / 2), turn(-pi / 2) * at(0, 0, -W / 2)
	local each = (W - SERVICE) / #Kit.Units
	local holes = { { -W / 2 + SERVICE / 2, UP + 4.1, 4.2, 8.2 } }
	local rear = {}
	for i = 1, #Kit.Units do
		local x = -W / 2 + SERVICE + each * (i - 0.5)
		table.insert(holes, { x - 2.6, UP + 5, 14.4, 9 })
		table.insert(holes, { x + 8.2, UP + 4.5, 5, 9 })
		table.insert(rear, { -x, UP + 4.1, 4.2, 8.2 })
	end
	wall(shell, front, W, bands, holes, inner)
	wall(shell, back, W, bands, rear, inner)
	wall(shell, left, D - WALL * 2, bands, {}, inner)
	wall(shell, right, D - WALL * 2, bands, {}, inner)
	for _, c in { left, right } do
		cracks(shell, c, D, 13, 6)
	end
	door(shell, front * at(-W / 2 + SERVICE / 2, UP, 0), 4.2, 8.2, rgb(92, 80, 72))
	lantern(shell, front * at(-W / 2 + SERVICE / 2, 11, 0))

	-- the red front that hangs over the sidewalk, with the signs on it
	box(shell, V(W + 1.2, 4.6, 3.4), front * at(0, 13.4, -1.7), RED, M.Plaster, "Trim")
	box(shell, V(W + 1.2, 1.8, 4.2), front * at(0, 16.6, -1.3), RED, M.Metal, "Trim", "WedgePart")
	deco(shell, V(W + 1.4, 0.35, 3.7), front * at(0, 11, -1.8), CREAM, M.Wood)
	picture(deco(shell, V(W + 1.2, 4.6, 0.05), front * at(0, 13.4, -3.43), RED, M.Plaster, "Trim"), "WallGrime", FRONT, 34, 4.6, 0)

	local shop = model(f, "Inside")
	deco(shop, V(W - 1.8, 0.06, D - 1.8), at(0, UP + 0.03, 0), rgb(156, 150, 138), M.Concrete).Name = "DryFloor"
	deco(shop, V(W - 1.8, 0.1, D - 1.8), at(0, 13, 0), rgb(190, 186, 176), M.Plaster)
	for i, unit in Kit.Units do
		local x = -W / 2 + SERVICE + each * (i - 0.5)
		local u = model(f, "Unit" .. i)
		shopGlass(u, front * at(x - 2.6, UP + 5, 0), 14.4, 9, DARK)
		bars(u, front * at(x - 2.6, UP + 5, 0.75), 14.4, 8.6)
		glassDoor(u, front * at(x + 8.2, UP, 0), 5, 9)
		door(u, back * at(-x, UP, 0), 4.2, 8.2, rgb(96, 92, 88))
		local sign = deco(u, V(20, 3.4, 0.5), front * at(x, 13.5, -3.6), unit[2], M.SmoothPlastic)
		sign.Name = "Sign"
		words(sign, unit[1], unit[3], Enum.Font.Oswald, nil, true)
		sign:FindFirstChildOfClass("SurfaceGui").TextLabel.TextColor3 = unit[3]
		tag(sign, "GlowSign")
		for _, y in { -1.75, 1.75 } do
			deco(u, V(20.4, 0.2, 0.7), front * at(x, 13.5 + y, -3.6), rgb(170, 164, 154), M.Metal)
		end
		poster(u, front * at(x - 11.3, 5.6, 0), i % 2 == 1 and "RESTROOM\nCUSTOMERS\nONLY" or "LOST\nDOG", rgb(204, 196, 172))
		if i < #Kit.Units then
			box(shop, V(0.5, 13 - UP, D - 1.6), at(x + each / 2, (13 + UP) / 2, 0), rgb(176, 170, 156), M.Plaster)
		end
		local c = at(x, UP + 0.05, 0)
		FILL[unit[5]](u, c, each - 1, D - 1.8)
		bulb(u, c * at(-5, 12, -5), unit[4], 26, 1.6)
		bulb(u, c * at(5, 12, 5), unit[4], 26, 1.2)
		if i % 2 == 0 then
			lantern(u, front * at(x - 12.6, 9.8, 0))
		end
	end
	box(shop, V(0.5, 13 - UP, D - 1.6), at(-W / 2 + SERVICE, (13 + UP) / 2, 0), rgb(176, 170, 156), M.Plaster)

	box(shell, V(W - 1.6, 0.6, D - 1.6), at(0, ROOF, 0), TAR, M.Concrete).Name = "Roof"
	for _, side in { { back, W }, { left, D }, { right, D } } do
		deco(shell, V(side[2] + 0.6, 0.5, 1.4), side[1] * at(0, H - 0.4, 0.4), RED, M.Metal, "Trim")
	end
	for _, x in { -36, -12, 18, 40 } do
		roofUnit(shell, at(x, ROOF + 0.3, rng:NextNumber(0, 8)))
	end
	pipes(shell, right * at(9, 0, 0), H, 4)
	graffiti(shell, left * at(2, 5.4, -0.08), 13, "ThrowAsh")
	local lot = model(f, "Outside")
	for i = 0, 7 do
		box(lot, V(6, 0.6, 0.8), front * at(-W / 2 + 12 + i * 12.6, 0.3, -9), rgb(204, 156, 56), M.Concrete)
	end
	for _, x in { -30, -4, 22, 48 } do
		bollard(lot, front * at(x, UP, -5.2))
	end
end

-- -------------------------------------------------------------------------------------
-- 5. The cottage: a narrow old house squeezed onto half a lot, 5.7 x 7 m. Shut: nobody rents it (yet).
-- Cheap on purpose (the streets get packed with them): about 110 parts.
local function cottage(f)
	local W, D, UP, EAVE = 20, 24, 1.3, 10
	local shell = model(f, "House")
	local bands = { { 0, EAVE, SAGE, "Main" } }
	box(shell, V(W - 0.4, UP, D - 0.4), at(0, UP / 2, 0), SLAB, M.Concrete)
	box(shell, V(W - 1.6, EAVE - 1, D - 1.6), at(0, (EAVE - 1) / 2 + UP, 0), rgb(40, 36, 34), M.Plaster).Name = "Dark" -- what you see through the glass
	local front, back = at(0, 0, -D / 2), turn(pi) * at(0, 0, -D / 2)
	local left, right = turn(pi / 2) * at(0, 0, -W / 2), turn(-pi / 2) * at(0, 0, -W / 2)
	wall(shell, front, W, bands, { { -4.6, UP + 4.1, 4, 8.2 }, { 4.4, 6.2, 5.6, 4.4 } })
	wall(shell, back, W, bands, { { 3.5, 6.4, 3.6, 3.4 } })
	wall(shell, left, D - WALL * 2, bands, { { -3, 6.4, 5, 4.2 } })
	wall(shell, right, D - WALL * 2, bands, { { 4, 6.6, 3.6, 3.4 } })
	cracks(shell, front, W, EAVE, 2)
	cracks(shell, left, D, EAVE, 2)
	local opts = { paint = "Trim", trim = CREAM, cheap = true, bars = true }
	window(shell, front * at(4.4, 6.2, 0), 5.6, 4.4, opts)
	window(shell, back * at(3.5, 6.4, 0), 3.6, 3.4, { paint = "Trim", trim = CREAM, cheap = true, bare = true })
	window(shell, left * at(-3, 6.4, 0), 5, 4.2, { paint = "Trim", trim = CREAM, cheap = true, bars = true, ac = rng:NextNumber() < 0.6 })
	window(shell, right * at(4, 6.6, 0), 3.6, 3.4, { paint = "Trim", trim = CREAM, cheap = true, bare = true })
	door(shell, front * at(-4.6, UP, 0), 4, 8.2, rgb(84, 62, 48), true)
	pipes(shell, right * at(-5, 0, 0), EAVE, 1)
	gable(shell, at(0, EAVE, 0), W, D, 3.6, 1.2, SHINGLE, M.RoofShingles, { -D / 2 + 0.4, D / 2 - 0.4 }, "Trim")
	-- inside (only where somebody can rent it: Kit.insides() takes the Dark out and puts this in)
	local home = model(f, "Inside")
	deco(home, V(W - 1.6, 0.08, D - 1.6), at(0, UP + 0.04, 0), rgb(122, 96, 70), M.WoodPlanks)
	deco(home, V(W - 1.6, 0.1, D - 1.6), at(0, EAVE - 0.05, 0), rgb(186, 176, 156), M.Plaster)
	prop(home, "Kitchenette", at(4.4, UP + 0.1, 9.7), nil, true)
	prop(home, "Mattress", at(-6.6, UP + 0.1, 7.5), nil, true)
	bulb(home, at(0, EAVE - 0.4, -1))
	standMirror(home, at(8.6, UP + 0.1, -10.4) * turn(pi * 0.8))
	room(home, at(-0.4, UP + 0.1, -3.7), 16.4, 14.4, "Cottage")
	local yard = model(f, "Yard")
	local pz = -D / 2 - 1.6
	box(yard, V(6, UP, 3.2), at(-4.6, UP / 2, pz), SLAB, M.Concrete)
	box(yard, V(4.6, UP / 2, 1.2), at(-4.6, UP / 4, pz - 2.2), SLAB, M.Concrete)
	box(yard, V(7, 0.5, 4.2), at(-4.6, EAVE - 1.6, pz - 0.3), rgb(96, 92, 88), M.Metal) -- a tin awning
	lantern(yard, front * at(-1.6, 7.6, 0))
	local number = deco(yard, V(1.8, 0.8, 0.12), front * at(-1.6, 6, -0.08), rgb(70, 60, 50), M.Wood)
	number.Name = "HouseNumber"
	words(number, tostring(rng:NextInteger(1100, 1990)), rgb(226, 206, 160), Enum.Font.Oswald)
	local lot = model(f, "Front") -- the little front yard: left off where the houses are packed tight
	local lawn = box(lot, V(W, 0.3, 6.6), at(0, 0.05, -D / 2 - 3.3), rgb(118, 104, 76), M.Ground)
	picture(lawn, "GroundGrime", Enum.NormalId.Top, 23, 23, 0.1)
	local z = -D / 2 - 6.4
	T.fence(lot, V(-W / 2, 0.1, z), V(-7.2, 0.1, z), 4)
	T.fence(lot, V(-2, 0.1, z), V(W / 2, 0.1, z), 4)
	prop(yard, "TrashCan", at(W / 2 - 1.6, 0.2, -D / 2 - 2), 1, true)
end

-- 5b. The casita: one room in a stucco box with a flat roof, 4.6 x 4 m, for the gaps too tight for a
-- cottage (owner, Dec 17: every building you can walk into). Built shut, like the cottage.
local function casita(f)
	local W, D, UP, EAVE = 16, 14, 0.8, 9.6
	local shell = model(f, "House")
	local bands = { { 0, EAVE, SAGE, "Main" } }
	box(shell, V(W - 0.4, UP, D - 0.4), at(0, UP / 2, 0), SLAB, M.Concrete)
	box(shell, V(W - 1.6, EAVE - 1, D - 1.6), at(0, (EAVE - 1) / 2 + UP, 0), rgb(40, 36, 34), M.Plaster).Name = "Dark"
	local front, back = at(0, 0, -D / 2), turn(pi) * at(0, 0, -D / 2)
	local left, right = turn(pi / 2) * at(0, 0, -W / 2), turn(-pi / 2) * at(0, 0, -W / 2)
	wall(shell, front, W, bands, { { -4, UP + 4.1, 4, 8.2 }, { 3.4, 5.8, 4.4, 3.8 } })
	wall(shell, back, W, bands, { { 3, 6, 3.4, 3 } })
	wall(shell, left, D - WALL * 2, bands, { { 0, 6, 3.6, 3.4 } })
	wall(shell, right, D - WALL * 2, bands, {})
	cracks(shell, front, W, EAVE, 2)
	cracks(shell, right, D, EAVE, 2)
	window(shell, front * at(3.4, 5.8, 0), 4.4, 3.8, { paint = "Trim", trim = CREAM, cheap = true, bars = true, ac = rng:NextNumber() < 0.5 })
	window(shell, back * at(3, 6, 0), 3.4, 3, { paint = "Trim", trim = CREAM, cheap = true, bare = true })
	window(shell, left * at(0, 6, 0), 3.6, 3.4, { paint = "Trim", trim = CREAM, cheap = true, bars = true })
	door(shell, front * at(-4, UP, 0), 4, 8.2, rgb(96, 70, 52), true)
	pipes(shell, right * at(3, 0, 0), EAVE, 1)
	T.scrawl(shell, right, D - 2, 1)
	-- the flat roof behind a low wall, a cooler on it
	box(shell, V(W, 0.5, D), at(0, EAVE + 0.25, 0), TAR, M.Concrete)
	for _, s in { { V(W + 0.3, 1.4, 0.6), at(0, EAVE + 0.7, -D / 2 + 0.3) }, { V(W + 0.3, 1.4, 0.6), at(0, EAVE + 0.7, D / 2 - 0.3) }, { V(0.6, 1.4, D), at(-W / 2 + 0.3, EAVE + 0.7, 0) }, { V(0.6, 1.4, D), at(W / 2 - 0.3, EAVE + 0.7, 0) } } do
		box(shell, s[1], s[2], SAGE, M.Plaster, "Main")
	end
	deco(shell, V(W + 0.7, 0.3, 0.9), at(0, EAVE + 1.45, -D / 2 + 0.3), rgb(120, 112, 104), M.Concrete)
	roofUnit(shell, at(3, EAVE + 0.5, 2))
	-- inside (Kit.openAll / Kit.insides take the Dark out and put this in)
	local home = model(f, "Inside")
	deco(home, V(W - 1.6, 0.08, D - 1.6), at(0, UP + 0.04, 0), rgb(122, 96, 70), M.WoodPlanks)
	deco(home, V(W - 1.6, 0.1, D - 1.6), at(0, EAVE - 0.05, 0), rgb(186, 176, 156), M.Plaster)
	prop(home, "Kitchenette", at(2.4, UP + 0.1, D / 2 - 2.2), nil, true)
	prop(home, "Mattress", at(-4.9, UP + 0.1, 1.6), nil, true)
	bulb(home, at(0, EAVE - 0.4, 0), nil, 20, 0.8)
	room(home, at(2.6, UP + 0.1, -1.6), 8, 6.4, "Casita")
	local yard = model(f, "Yard")
	box(yard, V(5.4, UP, 1.6), at(-4, UP / 2, -D / 2 - 0.8), SLAB, M.Concrete) -- one step down to the sidewalk
	box(yard, V(6, 0.4, 3), at(-4, EAVE - 1.4, -D / 2 - 1.3), rgb(96, 92, 88), M.Metal) -- a tin awning
	lantern(yard, front * at(-1.3, 7.2, 0))
	local number = deco(yard, V(1.8, 0.8, 0.12), front * at(-1.3, 5.6, -0.08), rgb(70, 60, 50), M.Wood)
	number.Name = "HouseNumber"
	words(number, tostring(rng:NextInteger(1100, 1990)), rgb(226, 206, 160), Enum.Font.Oswald)
	prop(yard, "TrashCan", at(W / 2 - 1.2, 0.2, -D / 2 - 1.2), 1, true)
end

-- 6. The fourplex: two floors, four small flats, the stairs outside. 8.5 x 7.5 m, about 150 parts. Shut.
local function fourplex(f)
	local W, D, UP, MID, TOP = 30, 26, 1, 10.5, 20.5
	local shell = model(f, "House")
	local bands = { { 0, TOP, OCHRE, "Main" } }
	box(shell, V(W - 0.4, UP, D - 0.4), at(0, UP / 2, 0), SLAB, M.Concrete)
	box(shell, V(W - 1.6, TOP - 1.4, D - 1.6), at(0, (TOP - 1.4) / 2 + UP, 0), rgb(40, 36, 34), M.Plaster).Name = "Dark"
	local front, back = at(0, 0, -D / 2), turn(pi) * at(0, 0, -D / 2)
	local left, right = turn(pi / 2) * at(0, 0, -W / 2), turn(-pi / 2) * at(0, 0, -W / 2)
	wall(shell, front, W, bands, {
		{ -9.5, UP + 4.1, 4, 8.2 }, { -3.5, 5.6, 4.4, 4 }, { 3.5, 5.6, 4.4, 4 }, { 9.5, UP + 4.1, 4, 8.2 },
		{ -9.5, MID + 4.8, 4.4, 4 }, { -3.5, MID + 4.8, 4.4, 4 }, { 3.5, MID + 4.8, 4.4, 4 }, { 9.5, MID + 4.8, 4.4, 4 },
	})
	wall(shell, back, W, bands, { { -8, 5.6, 4, 3.6 }, { 8, 5.6, 4, 3.6 }, { -8, MID + 5, 4, 3.6 }, { 8, MID + 5, 4, 3.6 } })
	wall(shell, left, D - WALL * 2, bands, { { 0, 5.6, 4, 3.6 }, { 0, MID + 5, 4, 3.6 } })
	wall(shell, right, D - WALL * 2, bands, { { -6, MID + 4.1 + 0.5, 4, 8.2 } })
	cracks(shell, front, W, TOP, 3)
	cracks(shell, left, D, TOP, 2)
	deco(shell, V(W + 0.4, 0.6, D + 0.4), at(0, MID, 0), CREAM, M.Concrete, "Trim") -- the line between the floors
	local opts = { paint = "Trim", trim = CREAM, cheap = true, bars = true }
	for _, x in { -3.5, 3.5 } do
		window(shell, front * at(x, 5.6, 0), 4.4, 4, opts)
	end
	for _, x in { -9.5, -3.5, 3.5, 9.5 } do
		window(shell, front * at(x, MID + 4.8, 0), 4.4, 4, { paint = "Trim", trim = CREAM, cheap = true, ac = rng:NextNumber() < 0.4 })
	end
	for _, x in { -8, 8 } do
		window(shell, back * at(x, 5.6, 0), 4, 3.6, { paint = "Trim", trim = CREAM, cheap = true, bare = true })
		window(shell, back * at(x, MID + 5, 0), 4, 3.6, { paint = "Trim", trim = CREAM, cheap = true, bare = true })
	end
	window(shell, left * at(0, 5.6, 0), 4, 3.6, opts)
	window(shell, left * at(0, MID + 5, 0), 4, 3.6, { paint = "Trim", trim = CREAM, cheap = true })
	for _, x in { -9.5, 9.5 } do
		door(shell, front * at(x, UP, 0), 4, 8.2, rgb(70, 74, 78), true)
	end
	door(shell, right * at(-6, MID + 0.5, 0), 4, 8.2, rgb(70, 74, 78), true)
	pipes(shell, back * at(0, 0, 0), TOP, 2)
	-- inside: two flats downstairs with a wall between them, one upstairs (Kit.insides() swaps the Dark for this)
	local home = model(f, "Inside")
	local inner = rgb(190, 178, 152)
	box(home, V(W - 1.6, 0.5, D - 1.6), at(0, MID + 0.25, 0), rgb(150, 142, 130), M.Concrete) -- the floor upstairs
	box(home, V(0.5, MID - UP, D - 1.6), at(0, (MID + UP) / 2, 0), inner, M.Plaster)
	deco(home, V(W - 1.6, 0.1, D - 1.6), at(0, TOP - 0.05, 0), rgb(186, 176, 156), M.Plaster)
	for _, s in { -1, 1 } do
		deco(home, V(W / 2 - 1.1, 0.08, D - 1.6), at(s * (W / 4 + 0.15), UP + 0.04, 0), rgb(138, 132, 120), M.Concrete)
		prop(home, "Kitchenette", at(s * 7.2, UP + 0.1, 10.7), nil, true)
		prop(home, "Mattress", at(s * 12, UP + 0.1, 3.5), nil, true)
		bulb(home, at(s * 7.2, MID - 0.4, -2))
		standMirror(home, at(s * 0.9, UP + 0.1, -11.3) * turn(s > 0 and -pi * 0.8 or pi * 0.8))
		room(home, at(s * 7.8, UP + 0.1, -6), 12.4, 11.4, "Fourplex")
	end
	deco(home, V(W - 1.6, 0.08, D - 1.6), at(0, MID + 0.54, 0), rgb(122, 96, 70), M.WoodPlanks)
	prop(home, "Kitchenette", at(-8, MID + 0.6, 10.7), nil, true)
	prop(home, "Mattress", at(10, MID + 0.6, 8.5), nil, true)
	bulb(home, at(0, TOP - 0.4, 0))
	room(home, at(-1, MID + 0.6, -4), 24, 14, "Upstairs")
	-- flat roof with a low wall round it, and junk on top
	box(shell, V(W, 0.6, D), at(0, TOP + 0.3, 0), TAR, M.Concrete)
	for _, s in { { V(W, 1.6, 0.6), at(0, TOP + 1.4, -D / 2 + 0.3) }, { V(W, 1.6, 0.6), at(0, TOP + 1.4, D / 2 - 0.3) }, { V(0.6, 1.6, D), at(-W / 2 + 0.3, TOP + 1.4, 0) }, { V(0.6, 1.6, D), at(W / 2 - 0.3, TOP + 1.4, 0) } } do
		box(shell, s[1], s[2], OCHRE, M.Plaster, "Main")
	end
	roofUnit(shell, at(-6, TOP + 0.6, 4))
	local dish = deco(shell, V(0.25, 3, 3), at(8, TOP + 2.6, -6) * CFrame.Angles(0.4, 0.9, 0.3), rgb(182, 178, 170), M.Metal)
	dish.Shape = Enum.PartType.Cylinder
	-- the stairs up the right side, and the landing
	local stairs = model(f, "Stairs")
	local sx = W / 2 + 2.2
	box(stairs, V(4.4, 0.6, 6), at(sx, MID + 0.2, -6), rgb(120, 116, 110), M.Concrete)
	for i = 0, 15 do
		local y = 0.5 + i * (MID - 0.2) / 16
		box(stairs, V(4, 0.5, 1.2), at(sx, y, 6 - i * 0.75 + 5) , rgb(128, 124, 118), M.Concrete)
	end
	for _, z in { -9, -3 } do
		box(stairs, V(0.5, MID, 0.5), at(sx + 2, MID / 2, z), IRON, M.Metal)
	end
	deco(stairs, V(0.2, 0.2, 18), at(sx + 2, MID + 3.2, 1) , IRON, M.Metal)
	deco(stairs, V(0.2, 0.2, 6), at(sx + 2, MID + 3.2, -6), IRON, M.Metal)
	lantern(stairs, right * at(-2.6, MID + 7.8, 0))
	-- the front: bare dirt, a slab to the doors, a fence
	local yard = model(f, "Yard")
	local lot = model(f, "Front")
	local lawn = box(lot, V(W, 0.3, 6), at(0, 0.05, -D / 2 - 3), rgb(124, 108, 82), M.Ground)
	picture(lawn, "GroundGrime", Enum.NormalId.Top, 23, 23, 0.1)
	for _, x in { -9.5, 9.5 } do
		box(yard, V(5, UP, 2.6), at(x, UP / 2, -D / 2 - 1.3), SLAB, M.Concrete)
	end
	local z = -D / 2 - 6
	T.fence(lot, V(-W / 2, 0.1, z), V(-2.4, 0.1, z), 4)
	T.fence(lot, V(2.4, 0.1, z), V(W / 2, 0.1, z), 4)
	prop(yard, "TrashCan", at(0, 0.2, -D / 2 - 1.4), 1, true)
	prop(yard, "TrashCan", at(1.6, 0.2, -D / 2 - 1.6), 0.95, true)
end

-- 7. The shop row: two floors, three small shops below with roll-up shutters, flats above,
-- a fire escape on the side. 10 x 7 m. Shut: nobody goes in (docs/art/refs/corner-shops.jpg, for the feel).
local SIGNS = {
	"BOTANICA LUZ", "LLANTAS USADAS", "PUPUSERIA LETY", "ENVIOS RAPIDOS", "JOYERIA ORO FINO", "TINTORERIA",
	"99 CENT PLUS", "CELULARES", "ZAPATERIA MARY", "MARISCOS GUERO", "FASHION KIDS", "TALLER ELECTRICO",
	"MUEBLES BARATOS", "DULCERIA", "SEGUROS AUTO", "CARNICERIA", "PELUQUERIA ANA", "TAX SERVICE",
	"ROPA USADA", "CUSTOM WHEELS", "LAVANDERIA", "VIDEO + GAMES", "NAILS", "PANADERIA",
}
local SIGN_COLORS = { rgb(170, 52, 44), rgb(40, 74, 120), rgb(214, 172, 52), rgb(36, 96, 66), rgb(226, 220, 204), rgb(120, 46, 96), rgb(28, 28, 30) }
local function shutter(f, c, w, h, color, up) -- a roll-up shutter in a shop's hole: rolled down, or part way
	local down = h * (1 - (up or 0))
	if down > 0.3 then
		box(f, V(w, down, 0.2), c * at(0, h / 2 - down / 2, 0.15), color, M.Metal)
		for y = h / 2 - 0.7, h / 2 - down + 0.5, -1.1 do -- the slats
			deco(f, V(w - 0.2, 0.12, 0.08), c * at(0, y, 0.02), color:Lerp(DARK, 0.3), M.Metal)
		end
		deco(f, V(w, 0.35, 0.3), c * at(0, h / 2 - down + 0.1, 0.1), color:Lerp(DARK, 0.35), M.Metal) -- the bottom bar
		if down > h * 0.8 then
			deco(f, V(1.2, 0.5, 0.25), c * at(0, -h / 2 + 0.35, 0.05), IRON, M.Metal) -- the padlock hasp
		end
	end
	deco(f, V(w + 0.6, 1.1, 1), c * at(0, h / 2 + 0.55, -0.15), rgb(110, 108, 104), M.Metal) -- the roll box
	for _, x in { -1, 1 } do
		deco(f, V(0.3, h, 0.4), c * at(x * (w / 2 - 0.15), 0, 0.1), rgb(96, 94, 90), M.Metal) -- the guides
	end
end
local function shopRow(f)
	local W, D, UP, MID, TOP = 36, 24, 0.6, 13, 23
	local shell = model(f, "Shops")
	local main = rgb(206, 184, 150)
	local bands = { { 0, MID, rgb(150, 140, 128), "Trim" }, { MID, TOP, main, "Main" } }
	box(shell, V(W - 0.4, UP, D - 0.4), at(0, UP / 2, 0), SLAB, M.Concrete)
	box(shell, V(W - 1.6, TOP - 1.4, D - 1.6), at(0, (TOP - 1.4) / 2 + UP, 0), rgb(36, 34, 32), M.Plaster).Name = "Dark"
	local front, back = at(0, 0, -D / 2), turn(pi) * at(0, 0, -D / 2)
	local left, right = turn(pi / 2) * at(0, 0, -W / 2), turn(-pi / 2) * at(0, 0, -W / 2)
	local bays = { -12, 0, 12 }
	local holes = {}
	for _, x in bays do
		table.insert(holes, { x, UP + 4.2, 9.4, 8.4 })
	end
	for _, x in { -13.5, -4.5, 4.5, 13.5 } do
		table.insert(holes, { x, MID + 4.8, 4.2, 4 })
	end
	wall(shell, front, W, bands, holes)
	wall(shell, back, W, bands, { { -12, UP + 4.1, 4, 8.2 }, { 10, 6, 4, 3 }, { -8, MID + 5, 4, 3.6 }, { 8, MID + 5, 4, 3.6 } })
	wall(shell, left, D - WALL * 2, bands, { { 0, MID + 5, 4, 3.6 } })
	wall(shell, right, D - WALL * 2, bands, { { -4, MID + 4.6, 4, 8.2 } })
	cracks(shell, front, W, TOP, 3)
	cracks(shell, left, D, TOP, 2)
	deco(shell, V(W + 0.5, 0.7, D + 0.5), at(0, MID, 0), rgb(120, 112, 104), M.Concrete) -- the ledge between the floors
	-- the shops: each its own sign, and its shutter down, half up, or open
	local names = table.clone(SIGNS)
	for _, x in bays do
		local c = front * at(x, UP + 4.2, 0)
		local roll = rng:NextNumber()
		local steel = ({ rgb(142, 144, 140), rgb(96, 110, 100), rgb(120, 118, 112), rgb(150, 130, 96) })[rng:NextInteger(1, 4)]
		if roll < 0.55 then
			shutter(shell, c, 9.4, 8.4, steel)
		elseif roll < 0.8 then
			shopGlass(shell, c, 9.4, 8.4, DARK)
			shutter(shell, c, 9.4, 8.4, steel, rng:NextNumber(0.45, 0.7))
		else
			shopGlass(shell, c, 9.4, 8.4, DARK)
			shutter(shell, c, 9.4, 8.4, steel, 1)
			local inside = bulb(shell, front * at(x, MID - 2, 3), rgb(255, 236, 206), 20, 0.7)
			tag(inside, "NightNeon")
		end
		local name = table.remove(names, rng:NextInteger(1, #names))
		local color = SIGN_COLORS[rng:NextInteger(1, #SIGN_COLORS)]
		local board = deco(shell, V(10.6, 2.2, 0.3), front * at(x, MID - 1.55, -0.3), color, M.SmoothPlastic)
		board.Name = "ShopSign"
		local ink = (color.R + color.G + color.B) > 1.6 and rgb(40, 34, 30) or rgb(236, 226, 200)
		words(board, name, ink, Enum.Font.Oswald, nil, roll >= 0.55 and rng:NextNumber() < 0.7) -- open shops light their sign at night
	end
	-- the flats upstairs: barred windows, a box AC here and there
	for _, x in { -13.5, -4.5, 4.5, 13.5 } do
		window(shell, front * at(x, MID + 4.8, 0), 4.2, 4, { paint = "Trim", trim = CREAM, cheap = true, bars = rng:NextNumber() < 0.5, ac = rng:NextNumber() < 0.45 })
	end
	for _, x in { -8, 8 } do
		window(shell, back * at(x, MID + 5, 0), 4, 3.6, { paint = "Trim", trim = CREAM, cheap = true, bare = true })
	end
	window(shell, back * at(10, 6, 0), 4, 3, { paint = "Trim", trim = CREAM, cheap = true, bare = true, bars = true })
	window(shell, left * at(0, MID + 5, 0), 4, 3.6, { paint = "Trim", trim = CREAM, cheap = true, bars = true })
	door(shell, back * at(-12, UP, 0), 4, 8.2, rgb(70, 74, 78), true)
	door(shell, right * at(-4, MID + 0.5, 0), 4, 8.2, rgb(84, 62, 48), true)
	pipes(shell, back * at(2, 0, 0), TOP, 3)
	-- the tags on the roller doors and the side wall
	T.scrawl(shell, front, W - 4, 2)
	T.scrawl(shell, left, D - 2, 2)
	T.scrawl(shell, back, W - 6, 2)
	-- a flat roof with a stepped false front, junk on top
	box(shell, V(W, 0.6, D), at(0, TOP + 0.3, 0), TAR, M.Concrete)
	box(shell, V(W + 0.4, 4, 0.8), at(0, TOP + 2, -D / 2 + 0.4), main, M.Plaster, "Main")
	box(shell, V(W * 0.4, 2, 0.8), at(0, TOP + 5, -D / 2 + 0.4), main, M.Plaster, "Main")
	deco(shell, V(W + 0.8, 0.5, 1.2), at(0, TOP + 4.1, -D / 2 + 0.4), rgb(120, 112, 104), M.Concrete)
	for _, s in { { V(W, 1.6, 0.6), at(0, TOP + 1.4, D / 2 - 0.3) }, { V(0.6, 1.6, D), at(-W / 2 + 0.3, TOP + 1.4, 0) }, { V(0.6, 1.6, D), at(W / 2 - 0.3, TOP + 1.4, 0) } } do
		box(shell, s[1], s[2], main, M.Plaster, "Main")
	end
	roofUnit(shell, at(-8, TOP + 0.6, 5))
	roofUnit(shell, at(9, TOP + 0.6, 3))
	-- the fire escape down the right side: a landing at the flats' door, a ladder that stops short
	local esc = model(f, "Escape")
	local ex = W / 2 + 2
	box(esc, V(4, 0.3, 9), at(ex, MID + 0.35, -4), IRON, M.DiamondPlate)
	for _, z in { -8.4, 0.4 } do
		deco(esc, V(4, 0.15, 0.15), at(ex, MID + 3.6, z), IRON, M.Metal)
	end
	deco(esc, V(0.15, 0.15, 9), at(ex + 1.9, MID + 3.6, -4), IRON, M.Metal)
	for i = 0, 6 do
		deco(esc, V(0.1, 3.3, 0.1), at(ex + 1.9, MID + 1.95, -8.4 + i * 1.47), IRON, M.Metal)
	end
	for _, z in { -8.6, 0.6 } do
		deco(esc, V(0.2, 0.2, 0.2), at(ex - 1.9, MID, z), IRON, M.Metal)
		deco(esc, V(4, 0.2, 0.2), at(ex, MID + 0.1, z), IRON, M.Metal)
	end
	for _, x in { -0.8, 0.8 } do
		deco(esc, V(0.15, MID - 4, 0.15), at(ex + x, MID / 2 + 2, 0.9), IRON, M.Metal)
	end
	for i = 0, 10 do
		deco(esc, V(1.6, 0.12, 0.12), at(ex, 4.2 + i * (MID - 4.5) / 10, 0.9), IRON, M.Metal)
	end
	lantern(esc, right * at(-1.4, MID + 7.8, 0))
	local yard = model(f, "Yard")
	prop(yard, "TrashCan", at(-6, 0.2, D / 2 + 1.4), 1, true)
	prop(yard, "TrashCan", at(-4.4, 0.2, D / 2 + 1.6), 0.95, true)
end

local BUILD = { Casita = casita, Bungalow = bungalow, Apartments = apartments, CornerStore = cornerStore, StripMall = stripMall, Cottage = cottage, Fourplex = fourplex, ShopRow = shopRow }

-- The front faces -Z, so the sheet's left is our +X: flip everything once, at the end.
local function mirror(m)
	local function flip(v)
		return V(-v.X, v.Y, v.Z)
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			local c, o = p.CFrame, p.PivotOffset
			p.CFrame = CFrame.fromMatrix(flip(c.Position), -flip(c.XVector), flip(c.YVector), flip(c.ZVector))
			p.PivotOffset = at(-o.X, o.Y, o.Z)
		end
	end
end

function Kit.paint(m, colors)
	for _, p in m:GetDescendants() do
		local which = p:IsA("BasePart") and p:GetAttribute("Paint")
		if which then
			p.Color = (which == "Main" and colors[1] or colors[2]):Lerp(Color3.new(), 0.06)
		end
	end
end

function Kit.build(only) -- only = one name: build just that one
	local shelf = ServerStorage:FindFirstChild("CityKit")
	if not shelf then
		shelf = Instance.new("Folder")
		shelf.Name, shelf.Parent = "CityKit", ServerStorage
	end
	local said = {}
	for name, make in BUILD do
		if only and name ~= only then
			continue
		end
		local old = shelf:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		rng = Random.new(77)
		local m = Instance.new("Model")
		m.Name = name
		make(m)
		mirror(m)
		Kit.paint(m, Kit.Looks[name][1])
		m.WorldPivot = CFrame.new()
		m.Parent = shelf
		local n = 0
		for _, d in m:GetDescendants() do
			n += d:IsA("BasePart") and 1 or 0
		end
		table.insert(said, name .. " " .. n .. " parts")
	end
	return table.concat(said, ", ")
end

-- A copy on the map. look = a number from Kit.Looks, or nothing for a random one. skip = pieces to leave out ({ Yard = true }).
function Kit.place(name, parent, cf, look, skip)
	local m = ServerStorage.CityKit[name]:Clone()
	local looks = Kit.Looks[name]
	Kit.paint(m, looks[look or math.random(#looks)])
	for piece in skip or {} do
		local p = m:FindFirstChild(piece)
		if p then
			p:Destroy()
		end
	end
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

-- A shop row's own signs: the kit's copy has one set, so every copy on the map gets new names
-- (from names, or Kit.SIGNS) and colors. r = a Random.
Kit.SIGNS = SIGNS
function Kit.reSign(m, r, names)
	local left = table.clone(names or SIGNS)
	for _, board in m:GetDescendants() do
		if board.Name == "ShopSign" and board:IsA("BasePart") and #left > 0 then
			local label = board:FindFirstChildWhichIsA("TextLabel", true)
			local color = SIGN_COLORS[r:NextInteger(1, #SIGN_COLORS)]
			board.Color = color
			if label then
				label.Text = table.remove(left, r:NextInteger(1, #left))
				label.TextColor3 = (color.R + color.G + color.B) > 1.6 and rgb(40, 34, 30) or rgb(236, 226, 200)
			end
		end
	end
	return m
end

-- The dealer's car (docs/art/black-market-dealer.png): the front of our sedan joined to an open,
-- loaded trunk. Both meshes are cut to fit, uploaded, and kept as CityAssets.DealerCar.
function Kit.dealerCar()
	local AssetService = game:GetService("AssetService")
	local V, assets = Vector3.new, ServerStorage.CityAssets
	local model = Instance.new("Model")
	model.Name = "DealerCar"
	local function cut(name, mesh, drop, move)
		local m = AssetService:CreateEditableMeshAsync(Content.fromUri(mesh))
		local gone = {}
		for _, f in m:GetFaces() do
			local ids = m:GetFaceVertices(f)
			local a, b, c = m:GetPosition(ids[1]), m:GetPosition(ids[2]), m:GetPosition(ids[3])
			local n = (b - a):Cross(c - a)
			if drop((a + b + c) / 3, n.Magnitude > 0 and n.Unit or Vector3.yAxis) then
				table.insert(gone, f)
			end
		end
		for _, f in gone do
			m:RemoveFace(f)
		end
		m:RemoveUnused()
		local low, high = Vector3.one * 1e9, Vector3.one * -1e9
		for _, v in m:GetVertices() do
			local q = move(m:GetPosition(v))
			m:SetPosition(v, q)
			low, high = low:Min(q), high:Max(q)
		end
		for _, v in m:GetVertices() do
			m:SetPosition(v, m:GetPosition(v) - (low + high) / 2)
		end
		local uri = string.match(AssetService:CreatePlatformContentAsync(m, Enum.AssetType.Mesh, { Name = "CityOfDevils_" .. name }).Uri, "^rbxassetid://%d+")
		local p = AssetService:CreateMeshPartAsync(Content.fromUri(uri), { CollisionFidelity = Enum.CollisionFidelity.Box })
		p.Name, p.Anchored, p.CanTouch, p.CFrame = name, true, false, CFrame.new((low + high) / 2)
		p.Parent = model
		return p
	end
	local body = cut("Body", assets.MotorSedan.MeshId, function(c, n)
		return c.Z > 3.7 and (n.Y > 0.45 or n.Z > 0.5) and math.abs(c.X) < 2.95 or c.Z > 5.8 or (c.Z > 5.1 and c.Y < -0.7)
	end, function(q)
		return q
	end)
	local paint = assets.MotorSedan.SurfaceAppearance:Clone()
	paint.Color = Color3.fromRGB(96, 94, 90)
	paint.Parent = body
	local trunk = cut("Trunk", "rbxassetid://126448558173808", function(c)
		return c.Z > 0.9
	end, function(q)
		return V(-q.X * 0.845, q.Y * 0.76 + 0.3, -q.Z * 0.9 + 3.8)
	end)
	trunk.TextureID = "rbxassetid://116329780363317"
	trunk.CanCollide = false
	for _, x in { -2.69, 2.69 } do
		for _, z in { -4.22, 4.32 } do
			local wheel = assets.MotorSedanWheel:Clone()
			wheel.Name, wheel.Anchored, wheel.CanCollide = "Wheel", true, false
			wheel.CFrame = CFrame.new(x, -1.92, z) * CFrame.Angles(0, x < 0 and 0 or math.pi, 0)
			wheel.Parent = model
		end
	end
	local spot = Instance.new("Attachment") -- the little bulb inside the lid
	spot.Parent = trunk
	spot.WorldPosition = V(0, 2.1, 5.6)
	local bulb = Instance.new("PointLight")
	bulb.Color, bulb.Range, bulb.Brightness, bulb.Shadows = Color3.fromRGB(255, 190, 120), 11, 1.4, true
	bulb.Parent = spot
	model.WorldPivot = CFrame.new(0, -3.02, 0)
	local old = assets:FindFirstChild("DealerCar")
	if old then
		old:Destroy()
	end
	model.Parent = assets
	return body.MeshId .. " " .. trunk.MeshId
end

-- The battery lantern he sets on the ground: the one warm light at each of his spots.
function Kit.lantern()
	local model = Instance.new("Model")
	model.Name = "Lantern"
	local function piece(size, y, color, material, shape)
		local p = Instance.new("Part")
		p.Shape, p.Size = shape or Enum.PartType.Cylinder, size
		p.CFrame = CFrame.new(0, y, 0) * (shape and CFrame.identity or CFrame.Angles(0, 0, math.pi / 2))
		p.Color, p.Material = color, material
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local shell, plastic = Color3.fromRGB(52, 58, 46), Enum.Material.SmoothPlastic
	piece(V(0.22, 0.62, 0.62), 0.11, shell, plastic)
	local lamp = piece(V(0.5, 0.4, 0.4), 0.47, Color3.fromRGB(255, 206, 140), Enum.Material.Neon)
	piece(V(0.16, 0.6, 0.6), 0.8, shell, plastic)
	for i = 0, 3 do
		local a = i * math.pi / 2
		local rod = piece(V(0.06, 0.6, 0.06), 0.46, Color3.fromRGB(30, 30, 28), Enum.Material.Metal, Enum.PartType.Block)
		rod.CFrame += V(math.cos(a) * 0.26, 0, math.sin(a) * 0.26)
	end
	for _, x in { -0.22, 0.22 } do
		piece(V(0.05, 0.32, 0.05), 1.02, Color3.fromRGB(30, 30, 28), Enum.Material.Metal, Enum.PartType.Block).CFrame += V(x, 0, 0)
	end
	piece(V(0.49, 0.05, 0.05), 1.18, Color3.fromRGB(30, 30, 28), Enum.Material.Metal, Enum.PartType.Block)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 180, 104), 17, 2.4, true
	light.Parent = lamp
	model.WorldPivot = CFrame.identity
	local old = ServerStorage.CityAssets:FindFirstChild("Lantern")
	if old then
		old:Destroy()
	end
	model.Parent = ServerStorage.CityAssets
end

-- Homes you rent are walked into (owner, Dec 17): puts the kit's insides back into every building
-- with a door in workspace.Homes, takes the Dark block out, and writes the address on each Room
-- (tag HomeRoom) so Server.Property finds the real room. Run after CityBuilder.homes() and I.rentable().
local function kindOf(m)
	if m:FindFirstChild("Porch") then
		return "Bungalow"
	elseif m:FindFirstChild("Building") then
		return "Apartments"
	elseif (m:FindFirstChild("Stairs") or m.Name == "Fourplex") and m:FindFirstChild("House") then
		return "Fourplex"
	elseif m.Name == "Cottage" and m:FindFirstChild("House") then
		return "Cottage"
	elseif m.Name == "Casita" and m:FindFirstChild("House") then
		return "Casita"
	end
	return nil
end

function Kit.insides()
	local doors = {}
	for _, d in workspace.Homes:GetChildren() do
		if d:IsA("BasePart") and d:GetAttribute("Address") then
			table.insert(doors, d)
		end
	end
	local used, made, rooms = {}, 0, 0
	for _, m in workspace:GetDescendants() do
		local kind = m:IsA("Model") and kindOf(m)
		local kit = kind and ServerStorage.CityKit[kind]:FindFirstChild("Inside")
		if kit then
			local cf, size = m:GetBoundingBox()
			local mine = {}
			for _, d in doors do
				local p = cf:PointToObjectSpace(d.Position)
				if math.abs(p.X) < size.X / 2 + 3 and math.abs(p.Z) < size.Z / 2 + 3 and math.abs(p.Y) < size.Y / 2 + 3 then
					table.insert(mine, d)
				end
			end
			if #mine > 0 then
				local old = m:FindFirstChild("Inside")
				if old then
					old:Destroy()
				end
				local dark = m:FindFirstChild("Dark", true)
				if dark then
					dark:Destroy()
				end
				local inside = kit:Clone()
				local move = m:GetPivot() * ServerStorage.CityKit[kind]:GetPivot():Inverse()
				for _, p in inside:GetDescendants() do
					if p:IsA("BasePart") then
						p.CFrame = move * p.CFrame
					end
				end
				inside.WorldPivot = m:GetPivot()
				inside:ScaleTo(m:GetScale()) -- a house squeezed into a gap (InfillBuilder I.solids) is a little smaller
				inside.Parent = m
				made += 1
				local pairs, taken = {}, {} -- every room with every door on its floor, closest first
				for _, r in inside:GetDescendants() do
					if r.Name == "Room" then
						r:SetAttribute("Address", nil)
						for _, d in mine do
							local floor = d.Position.Y - d.Size.Y / 2
							if math.abs(floor - r.Position.Y) < 3.2 then
								table.insert(pairs, { r = r, d = d, far = ((d.Position - r.Position) * V(1, 0, 1)).Magnitude })
							end
						end
					end
				end
				table.sort(pairs, function(x, y)
					return x.far < y.far
				end)
				for _, p in pairs do
					if not used[p.d] and not taken[p.r] then
						used[p.d], taken[p.r] = true, true
						p.r:SetAttribute("Address", p.d:GetAttribute("Address"))
						CollectionService:AddTag(p.r, "HomeRoom")
						rooms += 1
					end
				end
			end
		end
	end
	local left = {}
	for _, d in doors do
		if not used[d] then
			table.insert(left, d.Name)
		end
	end
	return ("%d buildings, %d rooms; no room yet: %s"):format(made, rooms, table.concat(left, ", "))
end

-- Every other house opens too (owner, Dec 17): the packed cottages and fourplexes nobody rents
-- get the kit's insides (no HomeRoom, nobody's address), and the Dark block comes out. About a
-- third stand empty (attribute Vacant: Server.Doors leaves their doors unlocked), the rest are
-- lived in and locked. Same answer every run: the dice come from where the house stands.
function Kit.openAll()
	local made, empty = 0, 0
	for _, m in workspace:GetDescendants() do
		local kind = m:IsA("Model") and kindOf(m)
		local kit = kind and ServerStorage.CityKit[kind]:FindFirstChild("Inside")
		if kit and (not m:FindFirstChild("Inside") or m:FindFirstChild("Dark", true)) then -- (a placed casita comes with its inside, and the Dark block)
			local old = m:FindFirstChild("Inside")
			if old then
				old:Destroy()
			end
			local dark = m:FindFirstChild("Dark", true)
			if dark then
				dark:Destroy()
			end
			local inside = kit:Clone()
			local move = m:GetPivot() * ServerStorage.CityKit[kind]:GetPivot():Inverse()
			for _, p in inside:GetDescendants() do
				if p.Name == "Room" then
					p:Destroy()
				elseif p:IsA("BasePart") then
					p.CFrame = move * p.CFrame
				end
			end
			inside.WorldPivot = m:GetPivot()
			inside:ScaleTo(m:GetScale())
			inside.Parent = m
			made += 1
			local at = m:GetPivot().Position
			local vacant = Random.new(math.floor(at.X * 7 + at.Z * 13)):NextNumber() < 0.35
			m:SetAttribute("Vacant", vacant or nil)
			if vacant then
				empty += 1
			end
		end
	end
	return ("%d houses opened, %d of them empty"):format(made, empty)
end

-- The shop rows open up (owner, Dec 17): every placed ShopRow gets real rooms. Downstairs, three
-- shops, each its own: shutter down (a dusty stockroom), half up (closed, the shop seen through the
-- glass) or open (a glass door you push, the lights on). The bay with the back door holds the stairs
-- up to the flat over the shops. A third of the flats stand empty: their two doors (the back door and
-- the one off the fire escape) carry Vacant and open for anyone; the rest are lived in and locked.
-- Built in each row's own frame (the kit copy was mirrored, so the stairs are on its -X side).
-- Dice from where the row stands: the same every run, and every row a little different.
local SHOP_FILL = {
	Snacks = function(f, L, x0, x1)
		for _, z in { -5, 0, 5 } do
			prop(f, "SnackShelf", L * at(x0 + 0.8, 0.6, z) * turn(-pi / 2), 1, true)
		end
		prop(f, "Fridge", L * at(x1 - 1.5, 0.6, 9.6), 1, true)
		prop(f, "Fridge", L * at(x1 - 4.2, 0.6, 9.6), 1, true)
		local counter = prop(f, "Counter", L * at(x1 - 2, 0.6, -6) * turn(pi / 2), 1.2, true)
		prop(f, "Register", counter.CFrame * at(0, counter.Size.Y / 2, 0), 1, true)
	end,
	Phones = function(f, L, x0, x1)
		local cx = (x0 + x1) / 2
		prop(f, "GadgetWall", L * at(cx, 2.6, 10.6), 1.1)
		local case = prop(f, "JewelCase", L * at(cx, 0.6, 4), 1.2, true)
		prop(f, "Register", case.CFrame * at(1.2, case.Size.Y / 2, 0), 1, true)
		prop(f, "PawnShelf", L * at(x0 + 1, 0.6, -2) * turn(-pi / 2), 1, true)
	end,
	Threads = function(f, L, x0, x1)
		local cx = (x0 + x1) / 2
		prop(f, "ClothesRack", L * at(cx, 0.6, -3), 1, true)
		prop(f, "ClothesRack", L * at(cx, 0.6, 3), 1, true)
		prop(f, "SneakerWall", L * at(x1 - 0.7, 3.2, 0) * turn(pi / 2), 1.2)
		prop(f, "SneakerWall", L * at(x1 - 0.7, 3.2, 4) * turn(pi / 2), 1.2)
		local counter = prop(f, "Counter", L * at(cx, 0.6, 9.4) * turn(pi), 1.2, true)
		prop(f, "Register", counter.CFrame * at(0, counter.Size.Y / 2, 0), 1, true)
	end,
	Barber = function(f, L, x0, x1)
		for _, z in { -4, 1, 6 } do
			prop(f, "BarberChair", L * at(x1 - 2.6, 0.6, z) * turn(pi / 2), 1, true)
			local glass = deco(f, V(0.1, 3.4, 3), L * at(x1 - 0.4, 5.6, z), rgb(110, 118, 120), M.Glass)
			glass.Reflectance = 0.3
		end
		prop(f, "Bench", L * at(x0 + 1.2, 0.6, 0) * turn(-pi / 2), 1, true)
		poster(f, L * at(x0 + 0.85, 6, 6) * turn(-pi / 2), "FADES\n$15", rgb(214, 206, 186))
	end,
	Pawn = function(f, L, x0, x1)
		for _, x in { x0 + 2.2, x1 - 2.2 } do
			prop(f, "PawnShelf", L * at(x, 0.6, 10.2), 1, true)
		end
		local case = prop(f, "JewelCase", L * at((x0 + x1) / 2, 0.6, 1), 1.2, true)
		prop(f, "Register", case.CFrame * at(-1.2, case.Size.Y / 2, 0), 1, true)
	end,
}
SHOP_FILL.Office = function(f, L, x0, x1)
	local cx = (x0 + x1) / 2
	for _, x in { cx - 1.8, cx + 1.8 } do
		prop(f, "Counter", L * at(x, 0.6, 3), 1.1, true)
	end
	local glass = box(f, V(x1 - x0, 5, 0.2), L * at(cx, 5.2, 4.2), rgb(150, 168, 160), M.Glass)
	glass.Transparency = 0.7
	prop(f, "Register", L * at(cx, 2.4, 3), 1, true)
	prop(f, "Bench", L * at(x0 + 1.2, 0.6, -4) * turn(-pi / 2), 1, true)
	prop(f, "Boxes", L * at(x1 - 1.6, 0.6, 9.6), 1, true)
end
SHOP_FILL.Wash = function(f, L, x0, x1)
	for x = x0 + 1.6, x1 - 1.4, 2.7 do
		prop(f, "Washer", L * at(x, 0.6, 10), 1.1, true)
	end
	for _, z in { 0, 2.8, 5.6 } do
		prop(f, "Washer", L * at(x0 + 1.4, 0.6, z) * turn(-pi / 2), 1.1, true)
	end
	prop(f, "Bench", L * at(x1 - 1.4, 0.6, -2) * turn(pi / 2), 1, true)
end
SHOP_FILL.Garage = function(f, L, x0, x1)
	prop(f, "ToolChest", L * at(x1 - 1.4, 0.6, 9.6), 1, true)
	prop(f, "EngineHoist", L * at((x0 + x1) / 2, 0.6, 3), 1, true)
	prop(f, "Shelf", L * at(x0 + 1, 0.6, 4) * turn(-pi / 2), 1, true)
	prop(f, "Junk", L * at(x0 + 2.4, 0.6, -5), 0.7)
end
SHOP_FILL.Furniture = function(f, L, x0, x1)
	local cx = (x0 + x1) / 2
	prop(f, "Couch", L * at(cx, 0.6, -3), 1, true)
	prop(f, "Couch", L * at(cx, 0.6, 3.5) * turn(pi), 1, true)
	prop(f, "Mattress", L * at(x1 - 2.6, 0.6, 8) * turn(pi / 2), 1, true)
end
SHOP_FILL.Empty = function(f, L, x0, x1)
	prop(f, "TrashPile", L * at((x0 + x1) / 2, 0.6, 2), 0.9)
	prop(f, "Boxes", L * at(x1 - 1.6, 0.6, 9.4) * turn(0.5), 1, true)
end
-- what a shop sells, from the words on its sign
local SHOP_WORDS = {
	{ "Barber", { "PELUQUERIA", "NAILS", "BARBER" } },
	{ "Phones", { "CELULAR", "VIDEO", "ELECTRIC" } },
	{ "Office", { "ENVIOS", "SEGUROS", "TAX", "SE RENTA" } },
	{ "Pawn", { "JOYERIA", "BOTANICA", "EMPENO" } },
	{ "Threads", { "ZAPATERIA", "FASHION", "ROPA", "TINTORERIA" } },
	{ "Wash", { "LAVANDERIA", "LAUNDRY" } },
	{ "Garage", { "LLANTA", "WHEELS", "TALLER", "HERRERIA", "BODEGA" } },
	{ "Furniture", { "MUEBLES" } },
}
local function shopKind(text)
	text = string.upper(text or "")
	for _, k in SHOP_WORDS do
		for _, w in k[2] do
			if string.find(text, w, 1, true) then
				return k[1]
			end
		end
	end
	return "Snacks" -- markets, bakeries, food, 99 cents
end
local STEEL = { rgb(142, 144, 140), rgb(96, 110, 100), rgb(120, 118, 112), rgb(150, 130, 96) }

local function stockroom(f, L, x0, x1, r)
	prop(f, "Shelf", L * at(x1 - 1, 0.6, 4) * turn(pi / 2), 1, true)
	prop(f, "Boxes", L * at(x0 + 1.6, 0.6, 9.6) * turn(r:NextNumber(-0.3, 0.3)), 1, true)
	prop(f, "Boxes", L * at(x0 + 1.8, 0.6, 6.8) * turn(r:NextNumber(-0.3, 0.3)), 0.9, true)
	if r:NextNumber() < 0.6 then
		prop(f, "TrashPile", L * at((x0 + x1) / 2, 0.6, -2), 0.8)
	end
end

function Kit.shopInsides()
	local W, D, UP, MID, TOP = 36, 24, 0.6, 13, 23
	local FLOOR = MID + 0.5 -- the flat's floor: the fire escape door's sill
	local rows, opened, empty = 0, 0, 0
	for _, m in workspace:GetDescendants() do
		local shops = m:IsA("Model") and m:FindFirstChild("Shops")
		if shops and m:FindFirstChild("Escape") then
			rows += 1
			local L = m:GetPivot()
			local here = L.Position
			local r = Random.new(math.floor(here.X * 7 + here.Z * 13) + 5)
			for _, old in m:GetChildren() do
				if old.Name == "Inside" or old.Name == "ShopBay" then
					old:Destroy()
				end
			end
			local dark = shops:FindFirstChild("Dark")
			if dark then
				dark:Destroy()
			end
			local back, side -- the back door (into the stair bay) and the flat's door off the fire escape
			for _, d in shops:GetChildren() do
				local slab = d.Name == "Door" and d:FindFirstChild("Slab")
				if slab then
					local p = L:PointToObjectSpace(slab.Position)
					if p.Y > MID then
						side = d
					else
						back = d
					end
				end
			end
			local stairX = back and (L:PointToObjectSpace(back.Slab.Position).X < 0 and -1 or 1) or -1 -- which end the stairs are
			local inside = model(m, "Inside")
			-- floors, the walls between the shops, the flat's floor with the stair hole
			local ground = deco(inside, V(W - 1.6, 0.06, D - 1.6), L * at(0, UP + 0.03, 0), rgb(122, 116, 106), M.Concrete)
			ground.Name = "DryFloor"
			picture(ground, "GroundGrime", Enum.NormalId.Top, 20, 20, 0.2)
			for _, x in { -6, 6 } do
				local split = box(inside, V(0.5, MID - UP - 0.1, D - 1.6), L * at(x, (MID + UP - 0.1) / 2, 0), rgb(150, 142, 126), M.Plaster)
				for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
					picture(split, "WallGrime", face, 22, 12, 0.3)
				end
			end
			local edge, inner = stairX * 17.2, stairX * 14.4 -- the stairs run between these
			local function slab(xa, xb, za, zb)
				box(inside, V(math.abs(xb - xa), 0.6, zb - za), L * at((xa + xb) / 2, FLOOR - 0.3, (za + zb) / 2), rgb(118, 92, 66), M.WoodPlanks)
				deco(inside, V(math.abs(xb - xa), 0.05, zb - za), L * at((xa + xb) / 2, FLOOR - 0.62, (za + zb) / 2), rgb(186, 178, 160), M.Plaster)
			end
			slab(inner, -edge, -11.2, 11.2)
			slab(edge, inner, -11.2, -2)
			slab(edge, inner, 9, 11.2)
			-- the stairs: wooden treads on an invisible ramp, a rail round the hole upstairs
			local cx, rise, run = (edge + inner) / 2, FLOOR - UP, 18
			for i = 0, 17 do
				deco(inside, V(2.8, 0.25, 1.05), L * at(cx, UP + rise * (i + 1) / 18 - 0.125, -9 + i + 0.5), rgb(96, 72, 52), M.Wood)
				deco(inside, V(2.8, rise / 18, 0.1), L * at(cx, UP + rise * (i + 0.5) / 18, -9 + i + 0.02), rgb(80, 60, 44), M.Wood)
			end
			local ang = math.atan2(rise, run)
			local ramp = box(inside, V(2.8, 0.3, math.sqrt(rise * rise + run * run)), L * at(cx, UP + rise / 2 - 0.15, 0) * CFrame.Angles(-ang, 0, 0), DARK, M.Wood)
			ramp.Transparency, ramp.Name = 1, "Stairs"
			local stringer = deco(inside, V(0.3, 1.2, math.sqrt(rise * rise + run * run)), L * at(inner, UP + rise / 2 - 0.4, 0) * CFrame.Angles(-ang, 0, 0), rgb(80, 60, 44), M.Wood)
			stringer.Name = "Stringer"
			box(inside, V(0.25, 3, 11), L * at(inner, FLOOR + 1.5, 3.5), IRON, M.Metal).Transparency = 0.6
			box(inside, V(2.8, 3, 0.25), L * at(cx, FLOOR + 1.5, -2), IRON, M.Metal).Transparency = 0.6
			for _, z in { -2, 3.5, 9 } do
				deco(inside, V(0.3, 3.2, 0.3), L * at(inner, FLOOR + 1.6, z), IRON, M.Metal)
			end
			deco(inside, V(0.35, 0.25, 11.2), L * at(inner, FLOOR + 3.1, 3.5), IRON, M.Metal)
			-- the shops
			for i, bx in { -12, 0, 12 } do
				local x0, x1 = bx - 5.75, bx + 5.75
				if bx == -12 then
					x0 = -17.2
				elseif bx == 12 then
					x1 = 17.2
				end
				local stairs = bx == stairX * 12
				if stairs then -- keep clear of the stairs
					if stairX < 0 then
						x0 = -14.2
					else
						x1 = 14.2
					end
				end
				for _, p in shops:GetDescendants() do -- the kit's shutter and glass come out: each row gets its own
					if p:IsA("BasePart") and (p.Material == M.Metal or p.Material == M.Glass) then
						local o = L:PointToObjectSpace(p.Position)
						if math.abs(o.X - bx) < 5.3 and o.Z > -12.9 and o.Z < -10.9 and o.Y > 0.5 and o.Y < 10.4 then
							p:Destroy()
						end
					end
				end
				local bay = model(m, "ShopBay")
				bay:SetAttribute("Bay", i)
				r:NextNumber() -- (the dice that used to close some of them: every shop is open now, ShopsBuilder fills them)
				local state = "Open"
				if stairs then -- a wall, so the shop doesn't run into the stairs
					local split = box(inside, V(0.4, MID - UP - 0.1, D - 1.6), L * at(stairX * 14.4, (MID + UP - 0.1) / 2, 0), rgb(150, 142, 126), M.Plaster)
					for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
						picture(split, "WallGrime", face, 22, 12, 0.3)
					end
				end
				bay:SetAttribute("State", state)
				if state ~= "Down" then -- tags and stains sprayed on the old shutter would hang in the air
					for _, p in shops:GetDescendants() do
						if p:IsA("BasePart") and p.Size.Z < 0.1 and (p.Transparency >= 0.4) then
							local o = L:PointToObjectSpace(p.Position)
							if o.Z < -11.8 and math.abs(o.X - bx) < 4.7 + p.Size.X / 2 and o.Y - p.Size.Y / 2 < UP + 8.4 then
								p:Destroy()
							end
						end
					end
				end
				local c = L * at(bx, UP + 4.2, -D / 2)
				local steel = STEEL[r:NextInteger(1, #STEEL)]
				if state == "Down" then
					shutter(bay, c, 9.4, 8.4, steel)
					stockroom(bay, L, x0, x1, r)
				else
					local words, board = "", nil
					for _, sign in shops:GetChildren() do
						if sign.Name == "ShopSign" and math.abs(L:PointToObjectSpace(sign.Position).X - bx) < 2 then
							board = sign
							local label = sign:FindFirstChildWhichIsA("TextLabel", true)
							words = label and label.Text or ""
						end
					end
					local kind = shopKind(words)
					bay:SetAttribute("Kind", kind)
					if state == "Half" then
						shopGlass(bay, c, 9.4, 8.4, DARK)
						shutter(bay, c, 9.4, 8.4, steel, r:NextNumber(0.45, 0.7))
					else
						shutter(bay, c, 9.4, 8.4, steel, 1)
						shopGlass(bay, c * at(-2, 0, 0), 5.4, 8.4, DARK)
						glassDoor(bay, L * at(bx + 2.7, UP, -D / 2), 4, 8.2)
						deco(bay, V(4, 0.3, 0.45), c * at(2.7, 4.05, 0.35), DARK, M.Metal)
						bulb(bay, L * at(bx, MID - 0.6, -3), rgb(255, 228, 190), 24, 1.3)
						bulb(bay, L * at(bx, MID - 0.6, 6), rgb(255, 228, 190), 24, 1)
						opened += 1
						if board then -- an open shop lights its sign at night
							tag(board, "GlowSign")
						end
					end
					if state ~= "Open" then
						SHOP_FILL[kind](bay, L, x0, x1)
					end
				end
			end
			-- the flat upstairs
			local vacant = r:NextNumber() < 0.35
			for _, d in { back, side } do
				d:SetAttribute("Vacant", vacant or nil)
				d:SetAttribute("Locked", nil)
			end
			local s = -stairX -- the far end, away from the stairs
			if vacant then
				empty += 1
				prop(inside, "Mattress", L * at(s * 12, FLOOR, 4) * turn(0.2), 1, true)
				prop(inside, "TrashPile", L * at(s * 2, FLOOR, -3), 1)
				prop(inside, "Boxes", L * at(s * 6, FLOOR, 9.4) * turn(0.4), 1, true)
				prop(inside, "TrashPile", L * at(-s * 9, FLOOR, -8), 0.8)
			else
				prop(inside, "Kitchenette", L * at(s * 7, FLOOR, 9.8), 1, true)
				prop(inside, "Mattress", L * at(s * 13.6, FLOOR, -5), 1, true)
				prop(inside, "Couch", L * at(0, FLOOR, -9.4) * turn(pi), 1, true)
				prop(inside, "Boxes", L * at(-s * 9, FLOOR, 9.6), 1, true)
				standMirror(inside, L * at(s * 16.6, FLOOR, 6) * turn(-s * pi / 2))
				bulb(inside, L * at(s * 6, TOP - 0.4, 0))
				bulb(inside, L * at(-s * 8, TOP - 0.4, 4), nil, 20, 0.7)
				bulb(inside, L * at(stairX * 15.8, MID - 0.6, 6), nil, 16, 0.6) -- over the stairs
			end
		end
	end
	return ("%d shop rows, %d shops open, %d empty flats"):format(rows, opened, empty)
end

-- The number by each front door: the real address on homes you can rent, its own made-up
-- number on every other house (the kit's copies all said the same one). Run after I.rentable().
function Kit.numbers()
	local doors = {}
	for _, d in workspace.Homes:GetChildren() do
		local n = d:IsA("BasePart") and d.Name:match("^(%d+)")
		if n then
			table.insert(doors, { d = d, n = n })
		end
	end
	local real, made = 0, 0
	for _, plate in workspace:GetDescendants() do
		local label = plate.Name == "HouseNumber" and plate:IsA("BasePart") and plate:FindFirstChildWhichIsA("TextLabel", true)
		if label then
			local best, far = nil, 9
			for _, e in doors do
				local gap = (e.d.Position - plate.Position).Magnitude
				if gap < far then
					best, far = e, gap
				end
			end
			if best then
				label.Text, real = best.n, real + 1
				local twin = best.d:FindFirstChild("Number") -- the door's own little plate says the same thing: one is enough
				local words = twin and twin:FindFirstChildWhichIsA("TextLabel", true)
				if words and words.Text == best.n and (twin.Position - plate.Position).Magnitude < 8 then
					twin:Destroy()
				end
			else
				local p = plate.Position
				label.Text, made = tostring(1100 + (math.floor(p.X * 7 + p.Z * 13) % 890)), made + 1
			end
		end
	end
	return ("%d plates with the real address, %d with their own number"):format(real, made)
end

--[[ Round 66: the solid boxes that stood for warehouses, sheds and an office become shells you
     walk into: walls with real holes, a roof, a floor, roll-up gates (tag RollUp) and doors
     (Slab) for Server.Doors, and something inside. Kit.sheds() finds each box where it stands;
     run it again and it finds nothing left to do. ]]
local STEEL = rgb(128, 136, 138)
local function sides(W, D)
	return {
		Front = { CFrame.new(0, 0, -D / 2 + WALL / 2), W },
		Back = { CFrame.new(0, 0, D / 2 - WALL / 2) * CFrame.Angles(0, pi, 0), W },
		Left = { CFrame.new(-W / 2 + WALL / 2, 0, 0) * CFrame.Angles(0, pi / 2, 0), D - 2 * WALL },
		Right = { CFrame.new(W / 2 - WALL / 2, 0, 0) * CFrame.Angles(0, -pi / 2, 0), D - 2 * WALL },
	}
end
local function skin(p, src, face)
	p.Color, p.Material, p.MaterialVariant = src.Color, src.Material, src.MaterialVariant
	for _, t in src:GetChildren() do
		if t:IsA("Texture") and t.Face == face then
			local c = t:Clone()
			c.Face = face == Enum.NormalId.Top and face or FRONT
			c.Parent = p
		end
	end
end
-- One wall with its holes. c = the bottom of the wall, middle of its thickness, -Z out.
local function holedWall(f, c, len, h, holes, src, face)
	local cuts = { -len / 2, len / 2 }
	for _, o in holes do
		table.insert(cuts, math.clamp(o.fx - o.w / 2, -len / 2, len / 2))
		table.insert(cuts, math.clamp(o.fx + o.w / 2, -len / 2, len / 2))
	end
	table.sort(cuts)
	local function piece(a, b, y0, y1)
		if b - a > 0.05 and y1 - y0 > 0.05 then
			skin(box(f, V(b - a, y1 - y0, WALL), c * at((a + b) / 2, (y0 + y1) / 2, 0), src.Color, src.Material), src, face)
		end
	end
	for i = 1, #cuts - 1 do
		local a, b = cuts[i], cuts[i + 1]
		local over = {} -- the holes in this strip, bottom to top (windows stacked floor over floor)
		for _, o in holes do
			if (a + b) / 2 > o.fx - o.w / 2 and (a + b) / 2 < o.fx + o.w / 2 then
				table.insert(over, o)
			end
		end
		table.sort(over, function(p, q)
			return p.y < q.y
		end)
		local y = 0
		for _, o in over do
			piece(a, b, y, o.y)
			y = o.y + o.h
		end
		piece(a, b, y, h)
	end
end
local function rollGate(f, c, w, h, color, locked, noDrum) -- c = the bottom of the hole, middle of the wall
	local g = model(f, "Gate")
	local curtain = box(g, V(w, h, 0.3), c * at(0, h / 2, 0), color, M.Metal)
	curtain.Name = "Curtain"
	picture(curtain, "WallGrime", Enum.NormalId.Front, 11, h, 0.2)
	for y = h - 0.7, 0.9, -1.1 do -- the slats ride up with it (Client.Doors)
		deco(g, V(w - 0.2, 0.14, 0.1), c * at(0, y, -0.2), color:Lerp(DARK, 0.35), M.Metal)
	end
	deco(g, V(w, 0.4, 0.4), c * at(0, 0.25, -0.05), color:Lerp(DARK, 0.4), M.Metal) -- the bottom bar
	if locked then
		g:SetAttribute("Locked", locked)
	end
	tag(g, "RollUp")
	g.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	if not noDrum then
		deco(f, V(w + 1.4, 2.2, 1.8), c * at(0, h + 1.1, WALL / 2 + 0.9), rgb(84, 86, 90), M.Metal) -- the drum, inside
	end
	for _, s in { -1, 1 } do
		deco(f, V(0.5, h, 0.6), c * at(s * (w / 2 + 0.25), h / 2, -WALL / 2 - 0.25), rgb(60, 62, 66), M.Metal) -- the guide rails
	end
	return g
end
local function hang(f, c) -- a tube light on chains, on day and night: there are no windows to speak of
	local tube = deco(f, V(1.2, 0.4, 7), c, rgb(220, 222, 210), M.Neon)
	for _, z in { -3, 3 } do
		deco(f, V(0.1, 2, 0.1), c * at(0, 1.2, z), DARK, M.Metal)
	end
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color, light.Shadows = 26, 0.7, rgb(236, 240, 214), false
	light.Parent = tube
end
local function pallet(f, c, r)
	deco(f, V(3.6, 0.45, 3.6), c * at(0, 0.23, 0), rgb(132, 104, 70), M.WoodPlanks)
	local up = 0.45
	for _ = 1, r:NextInteger(0, 3) do
		local tall = r:NextNumber(1.2, 2.6)
		local cb = box(f, V(3.2, tall, 3.2), c * at(r:NextNumber(-0.1, 0.1), up + tall / 2, 0) * turn(r:NextNumber(-0.05, 0.05)), rgb(166, 134, 92):Lerp(rgb(120, 100, 80), r:NextNumber()), M.Cardboard)
		cb.CastShadow = false
		up += tall
	end
	if r:NextNumber() < 0.3 then -- shrink wrap
		local wrap = deco(f, V(3.4, up - 0.4, 3.4), c * at(0, 0.45 + (up - 0.45) / 2, 0), rgb(220, 226, 230), M.Glass)
		wrap.Transparency = up > 0.6 and 0.86 or 1
	end
end
local function rack(f, c, len, r) -- pallet racking along local x, 3.8 deep, three levels
	local n = math.max(1, math.round(len / 9))
	local bay = len / n
	for i = 0, n do
		for _, z in { -1.8, 1.8 } do
			box(f, V(0.35, 11, 0.35), c * at(-len / 2 + bay * i, 5.5, z), rgb(44, 70, 130), M.Metal)
		end
	end
	for _, y in { 3.8, 7.6 } do
		for _, z in { -1.8, 1.8 } do
			deco(f, V(len, 0.4, 0.25), c * at(0, y, z), rgb(212, 112, 40), M.Metal)
		end
		deco(f, V(len, 0.1, 3.6), c * at(0, y + 0.15, 0), rgb(130, 130, 126), M.DiamondPlate)
	end
	for i = 0, n - 1 do
		local x = -len / 2 + bay * (i + 0.5)
		for k, y in { 0, 3.95, 7.75 } do
			if r:NextNumber() < (k == 1 and 0.7 or 0.55) then
				local spot = c * at(x, y, 0)
				if k == 1 then
					pallet(f, spot, r)
				else -- up high nothing you can stand on
					deco(f, V(3.6, 0.45, 3.6), spot * at(0, 0.23, 0), rgb(132, 104, 70), M.WoodPlanks)
					deco(f, V(3.2, r:NextNumber(1.4, 2.8), 3.2), spot * at(0, 1.5, 0), rgb(160, 130, 90), M.Cardboard)
				end
			end
		end
	end
end
local function desk(f, c, r) -- a beat-up steel desk with a chair behind it (c = the floor, facing -Z)
	box(f, V(5, 0.3, 2.6), c * at(0, 2.6, 0), rgb(120, 122, 116), M.Metal)
	for _, x in { -2.2, 2.2 } do
		box(f, V(0.6, 2.5, 2.4), c * at(x, 1.25, 0), rgb(96, 98, 94), M.Metal)
	end
	deco(f, V(1.6, 1.1, 0.2), c * at(-0.8, 3.35, 0.6), DARK, M.SmoothPlastic) -- an old screen
	deco(f, V(1.2, 0.08, 0.9), c * at(1.2, 2.8, -0.2), rgb(226, 220, 204), M.SmoothPlastic) -- papers
	box(f, V(1.8, 0.3, 1.8), c * at(0, 1.6, 2) * turn(r:NextNumber(-0.4, 0.4)), rgb(40, 40, 44), M.Fabric)
	box(f, V(1.8, 2, 0.3), c * at(0, 2.7, 2.9), rgb(40, 40, 44), M.Fabric)
end
local function cabinet(f, c)
	box(f, V(1.8, 4.4, 2.2), c * at(0, 2.2, 0), rgb(110, 112, 104), M.Metal)
	for _, y in { 1, 2.1, 3.2, 4.1 } do
		deco(f, V(0.6, 0.12, 0.1), c * at(0, y, -1.12), rgb(170, 168, 160), M.Metal)
	end
end
local function bench(f, c, r) -- a workbench with junk on it
	box(f, V(8, 0.3, 2.6), c * at(0, 3, 0), rgb(110, 86, 60), M.WoodPlanks)
	for _, x in { -3.7, 3.7 } do
		box(f, V(0.4, 3, 2.4), c * at(x, 1.5, 0), rgb(70, 70, 70), M.Metal)
	end
	deco(f, V(8, 4, 0.2), c * at(0, 5.2, 1.2), rgb(150, 126, 90), M.Wood) -- the pegboard
	for i = 1, 6 do
		deco(f, V(r:NextNumber(0.3, 1.4), r:NextNumber(0.2, 0.8), r:NextNumber(0.3, 1)), c * at(r:NextNumber(-3.5, 3.5), 3.4, r:NextNumber(-0.8, 0.8)) * turn(r:NextNumber(0, 3)), rgb(60, 60, 60):Lerp(rgb(170, 60, 40), r:NextNumber() * 0.5), M.Metal)
	end
end
local function tires(f, c, r)
	for i = 1, r:NextInteger(2, 5) do
		local t = cyl(f, 1, 2.8, c * at(r:NextNumber(-0.1, 0.1), 0.5 + (i - 1) * 1, 0), rgb(34, 33, 33), M.Rubber)
		t.CanCollide = i == 1
	end
end
local function drum(f, c, color) -- an old steel oil drum
	local d = cyl(f, 3.6, 2.4, c * at(0, 1.8, 0), color, M.CorrodedMetal)
	d.CanCollide = true
end
local function stains(f, F, W, D, r, n)
	for _ = 1, n do
		local s = deco(f, V(r:NextNumber(3, 7), 0.05, r:NextNumber(2, 5)), F * at(r:NextNumber(-W / 2, W / 2), 0.04, r:NextNumber(-D / 2, D / 2)) * turn(r:NextNumber(0, 3)), rgb(46, 44, 42), M.SmoothPlastic)
		s.Transparency = 0.5
	end
end

-- What goes inside. F = the middle of the floor (the box's turn), W x D the clear floor, H how high to the roof.
local FILL = {}
function FILL.freight(f, F, W, D, H, r)
	rack(f, F * at(-1, 0, D / 2 - 2.4), W - 6, r) -- along the back wall
	rack(f, F * at(-5, 0, 4), W - 22, r)
	for _, x in { -14, 4 } do
		for _, z in { -11, -6 } do
			if r:NextNumber() < 0.7 then
				pallet(f, F * at(x + r:NextNumber(-2, 2), 0, z) * turn(r:NextNumber(-0.2, 0.2)), r)
			end
		end
	end
	-- the dispatch corner: two desks, cabinets, a board
	desk(f, F * at(W / 2 - 5, 0, -D / 2 + 6) * turn(pi / 2), r)
	cabinet(f, F * at(W / 2 - 1.3, 0, -D / 2 + 11) * turn(pi / 2))
	cabinet(f, F * at(W / 2 - 1.3, 0, -D / 2 + 13) * turn(pi / 2))
	poster(f, F * at(W / 2 - 0.05, 6, -D / 2 + 6) * turn(pi / 2), "DISPATCH", rgb(224, 214, 190))
	for _, x in { -18, 0, 18 } do
		for _, z in { -10, 10 } do
			hang(f, F * at(x, H - 2.6, z))
		end
	end
	stains(f, F, W - 4, D - 4, r, 8)
end
function FILL.port(f, F, W, D, H, r)
	for z = -D / 2 + 14, D / 2 - 40, 46 do
		rack(f, F * at(W / 2 - 4, 0, z + 18) * turn(pi / 2), 36, r)
		rack(f, F * at(W / 2 - 15, 0, z + 18) * turn(pi / 2), 36, r)
		for k = 1, 3 do
			if r:NextNumber() < 0.65 then
				pallet(f, F * at(r:NextNumber(-8, -2), 0, z + k * 9) * turn(r:NextNumber(-0.3, 0.3)), r)
			end
		end
	end
	for z = -D / 2 + 16, D / 2 - 10, 36 do
		for _, x in { -8, 8 } do
			hang(f, F * at(x, H - 2.6, z) * turn(pi / 2))
		end
	end
	desk(f, F * at(-W / 2 + 6, 0, D / 2 - 6) * turn(pi), r)
	cabinet(f, F * at(-W / 2 + 2, 0, D / 2 - 1.4))
	stains(f, F, W - 4, D - 4, r, 20)
end
function FILL.shed(f, F, W, D, H, r)
	bench(f, F * at(0, 0, D / 2 - 1.6), r)
	for i = 1, math.floor(W / 9) do
		local x = -W / 2 + 4 + (i - 1) * 9
		if r:NextNumber() < 0.6 then
			pallet(f, F * at(x, 0, -D / 2 + 6 + r:NextNumber(0, D / 3)) * turn(r:NextNumber(-0.4, 0.4)), r)
		end
	end
	tires(f, F * at(-W / 2 + 2.2, 0, D / 2 - 3), r)
	tires(f, F * at(-W / 2 + 2.2, 0, D / 2 - 6.4), r)
	drum(f, F * at(W / 2 - 2, 0, D / 2 - 2.5), rgb(70, 90, 110))
	drum(f, F * at(W / 2 - 4.6, 0, D / 2 - 2.2), rgb(120, 60, 40))
	for x = -W / 2 + W / 4, W / 2 - W / 4 + 0.1, math.max(W / 2, 1) do
		hang(f, F * at(x, H - 2.6, 0))
	end
	stains(f, F, W - 4, D - 4, r, 4)
end
function FILL.office(f, F, W, D, H, r)
	-- a counter across the front half, two desks behind it, cabinets on the back wall
	box(f, V(W - 4, 3.6, 1.4), F * at(-1, 1.8, -D / 2 + 9), rgb(140, 136, 126), M.Plaster)
	deco(f, V(W - 3.6, 0.2, 1.8), F * at(-1, 3.7, -D / 2 + 9), rgb(110, 108, 102), M.Metal)
	desk(f, F * at(-2, 0, 2) * turn(pi), r)
	desk(f, F * at(-2, 0, 8) * turn(pi), r)
	for i = 0, 2 do
		cabinet(f, F * at(-W / 2 + 1.4, 0, 2 + i * 2.2) * turn(-pi / 2))
	end
	poster(f, F * at(0, 5.6, D / 2 - 0.05), "LANE\nLOG", rgb(224, 220, 206))
	poster(f, F * at(2.4, 5.6, D / 2 - 0.05), "WANTED", rgb(236, 228, 200))
	for _, z in { -6, 6 } do
		bulb(f, F * at(0, H - 0.4, z), rgb(236, 240, 220), 22, 0.8)
	end
	stains(f, F, W - 2, D - 2, r, 2)
end

-- A villa in Cresta Heights (HeightsBuilder) waiting for someone to rent it: an oak floor, warm
-- lights in the ceiling, nothing else. Whoever rents it fills it.
function FILL.villa(f, F, W, D, H)
	deco(f, V(W - 0.1, 0.06, D - 0.1), F * at(0, 0.03, 0), rgb(168, 140, 106), M.WoodPlanks)
	for _, x in { -W / 4, W / 4 } do
		for _, z in { -D / 4, D / 4 } do
			bulb(f, F * at(x, H - 0.4, z), rgb(255, 222, 182), 24, 0.75)
		end
	end
end

-- A garage under a house in The Hills (EstatesBuilder): a bare floor for a car or two, shelves at the back.
function FILL.garage(f, F, W, D, H, r)
	for _, y in { 2.2, 4.4, 6.4 } do
		deco(f, V(W - 1, 0.2, 1.3), F * at(0, y, D / 2 - 0.7), rgb(120, 104, 84), M.Wood)
	end
	for _ = 1, 4 do -- paint, boxes
		local s = r:NextNumber(0.8, 1.3)
		deco(f, V(s * 1.3, s, s), F * at(r:NextNumber(-W / 2 + 1.4, W / 2 - 1.4), ({ 2.3, 4.5 })[r:NextInteger(1, 2)] + s / 2, D / 2 - 0.75), rgb(160, 130, 92):Lerp(rgb(110, 116, 122), r:NextNumber()), M.Cardboard)
	end
	bulb(f, F * at(0, H - 0.4, 2), rgb(236, 236, 220), 24, 0.8)
	stains(f, F, W - 3, D - 4, r, 2)
end

-- A shop that closed down: dust, a counter left behind, boxes, a ladder, a sign in the window.
function FILL.closed(f, F, W, D, H, r)
	box(f, V(8, 3.4, 2), F * at(-W / 2 + 6, 1.7, D / 2 - 6), rgb(120, 104, 84), M.Wood)
	deco(f, V(8.4, 0.2, 2.4), F * at(-W / 2 + 6, 3.5, D / 2 - 6), rgb(96, 90, 82), M.Wood)
	for i = 0, 1 do -- empty wall shelves
		box(f, V(0.4, 7, 6), F * at(W / 2 - 1.2, 3.5, -2 + i * 7), rgb(150, 146, 136), M.Metal)
		for _, y in { 1, 3, 5, 6.8 } do
			deco(f, V(1.6, 0.15, 6), F * at(W / 2 - 1.2, y, -2 + i * 7), rgb(170, 166, 156), M.Metal)
		end
	end
	for _ = 1, r:NextInteger(3, 6) do
		local s2 = r:NextNumber(1.2, 2.4)
		box(f, V(s2, s2 * 0.8, s2), F * at(r:NextNumber(-W / 2 + 2, W / 2 - 4), s2 * 0.4, r:NextNumber(-2, D / 2 - 2)) * turn(r:NextNumber(0, 3)), rgb(160, 130, 92), M.Cardboard)
	end
	box(f, V(0.3, 8, 2), F * at(-W / 2 + 1.2, 4, -2) * CFrame.Angles(0, 0, 0.18), rgb(170, 140, 60), M.Metal) -- a ladder against the wall
	for _ = 1, 8 do
		local paper = deco(f, V(0.9, 0.04, 1.2), F * at(r:NextNumber(-W / 2 + 1, W / 2 - 1), 0.04, r:NextNumber(-D / 2 + 2, D / 2 - 1)) * turn(r:NextNumber(0, 3)), rgb(210, 204, 186), M.SmoothPlastic)
		paper.Transparency = 0.1
	end
	poster(f, F * at(-W / 2 + 4, 4.6, -D / 2 + 0.6), "FOR\nLEASE", rgb(230, 70, 50))
	bulb(f, F * at(0, H - 0.4, 0), rgb(255, 220, 170), 24, 0.7)
	stains(f, F, W - 3, D - 3, r, 3)
end

-- The motel: two floors of rooms 12 studs wide, a bathroom at the back of each.
local MOTEL_ROOM = 12
function FILL.motel(f, F, W, D, H, r, holes)
	local up = H / 2 + 0.6 -- the upper floor, level with the balcony
	box(f, V(W, 0.6, D), F * at(0, up - 0.3, 0), rgb(150, 144, 134), M.Concrete) -- between the floors
	local n = math.round(W / MOTEL_ROOM)
	local cream, tile = rgb(206, 194, 168), rgb(186, 190, 184)
	for k = 1, n - 1 do -- the walls between rooms
		local x = -W / 2 + k * W / n
		box(f, V(0.4, up - 0.6, D), F * at(x, (up - 0.6) / 2, 0), cream, M.Plaster)
		box(f, V(0.4, H - up, D), F * at(x, up + (H - up) / 2 - 0.1, 0), cream, M.Plaster)
	end
	for _, y0 in { 0, up } do
		local tall = y0 == 0 and up - 0.6 or H - up
		for k = 0, n - 1 do
			local cx = -W / 2 + (k + 0.5) * W / n
			local R = F * at(cx, y0, 0)
			local vacant
			for _, hole in holes do
				if hole.kind == "door" and hole.d and math.abs(hole.fx - cx) < W / n / 2 and math.abs(hole.y - (y0 + 0.4)) < 3 then
					vacant = hole.d:GetAttribute("Vacant")
				end
			end
			-- the bathroom at the back: a wall with a doorway, a toilet, a sink, a shower curtain
			local bz = D / 2 - 5
			box(f, V(W / n - 4, tall, 0.3), R * at(-2, tall / 2, bz - D / 2 + D / 2), cream, M.Plaster)
			deco(f, V(W / n - 0.4, 0.06, 5), R * at(0, 0.05, D / 2 - 2.5), tile, M.Slate)
			box(f, V(1.4, 1.6, 2), R * at(-3.5, 0.8, D / 2 - 1.2), rgb(222, 220, 212), M.SmoothPlastic)
			box(f, V(2, 0.6, 1.4), R * at(-0.6, 2.6, D / 2 - 0.9), rgb(222, 220, 212), M.SmoothPlastic)
			deco(f, V(0.08, 6, 3.4), R * at(1.4, 3.6, D / 2 - 2.4), rgb(160, 176, 170), M.Fabric)
			-- the room
			if vacant then
				deco(f, V(4.6, 0.8, 6.6), R * at(2.6, 0.4, -1) * turn(r:NextNumber(-0.2, 0.2)), rgb(176, 170, 150), M.Fabric) -- a bare mattress
				for _ = 1, 5 do
					deco(f, V(r:NextNumber(0.4, 1.2), 0.3, r:NextNumber(0.4, 1)), R * at(r:NextNumber(-4, 4), 0.15, r:NextNumber(-8, 2)) * turn(r:NextNumber(0, 3)), rgb(90, 84, 76):Lerp(rgb(200, 190, 170), r:NextNumber()), M.SmoothPlastic)
				end
			else
				box(f, V(5, 1.6, 7), R * at(2.9, 0.8, -1), rgb(110, 84, 64), M.Wood) -- the bed
				deco(f, V(4.8, 0.5, 6.4), R * at(2.9, 1.85, -1.2), rgb(150, 70, 60):Lerp(rgb(70, 90, 120), r:NextNumber()), M.Fabric)
				deco(f, V(3.6, 0.5, 1.2), R * at(2.9, 2.1, 2.1), rgb(230, 226, 214), M.Fabric) -- pillows
				box(f, V(5.2, 3.4, 0.4), R * at(2.9, 1.7, 2.7), rgb(90, 66, 50), M.Wood) -- headboard
				box(f, V(1.6, 2, 1.6), R * at(-0.7, 1, 1.6), rgb(96, 72, 54), M.Wood) -- a nightstand with a lamp
				local lamp = deco(f, V(0.8, 1.2, 0.8), R * at(-0.7, 2.6, 1.6), rgb(236, 216, 170), M.Fabric)
				local glow = Instance.new("PointLight")
				glow.Range, glow.Brightness, glow.Color, glow.Parent = 12, 0.6, rgb(255, 200, 140), lamp
				box(f, V(2, 2.8, 5), R * at(-4.8, 1.4, -1), rgb(96, 72, 54), M.Wood) -- the dresser
				deco(f, V(0.4, 1.8, 2.8), R * at(-4.3, 3.8, -1), rgb(24, 24, 26), M.SmoothPlastic) -- an old TV
				box(f, V(1.8, 0.3, 1.8), R * at(3.4, 1.5, -7.6), rgb(130, 90, 60), M.Fabric) -- a chair by the window
				box(f, V(1.8, 2, 0.3), R * at(3.4, 2.6, -6.8), rgb(130, 90, 60), M.Fabric)
			end
			deco(f, V(W / n - 0.4, 0.06, D - 5.4), R * at(0, 0.04, -2.6), rgb(120, 96, 84):Lerp(rgb(90, 100, 90), r:NextNumber()), M.Carpet)
			bulb(f, R * at(0, tall - 0.4, -2), rgb(255, 214, 160), 22, 0.7)
		end
	end
end

-- Which holes the motel's front has: every room door (Wood) and every glass window still in one piece.
local function motelHoles(b)
	local holes, H, D = {}, b.Size.Y, b.Size.Z
	for _, p in b.Parent:GetDescendants() do
		if p:IsA("BasePart") and p ~= b then
			local o = b.CFrame:PointToObjectSpace(p.Position)
			if math.abs(o.Z + D / 2) < 0.4 then
				if p.Material == M.Wood and math.abs(p.Size.Y - 7.5) < 0.2 then
					table.insert(holes, { "Front", o.X, o.Y - 3.75 + H / 2 + 0.05, 3.8, 7.6, "door", nil, nil, true })
				elseif p.Material == M.SmoothPlastic and p.BrickColor == BrickColor.new("Black") and math.abs(p.Size.X - 4.2) < 0.2 then
					table.insert(holes, { "Front", o.X, o.Y - 2 + H / 2, 4.2, 4, "window" })
				end
			end
		end
	end
	return holes
end

local SHEDS = {
	{ -- Diablo Freight: three dock doors up on the loading dock, a door for people at the end of it
		folder = "SE_DiabloFreight", at = V(150, 11.6, 154), name = "DiabloFreight", lift = 3.4, fill = "freight", open = true,
		holes = {
			{ "Front", -18, 3.4, 11, 11, "gate", "Locked. The dock's closed." },
			{ "Front", 0, 3.4, 11, 11, "gate" },
			{ "Front", 18, 3.4, 11, 11, "gate", "Locked. The dock's closed." },
			{ "Front", -26.5, 3.4, 3.6, 7.6, "door" },
		},
	},
	{ -- the long port shed: eight big doors down its side, two of them standing open
		folder = "P_South", at = V(-1315, 11.5, 278), name = "PortShed", fill = "port", open = true,
		holes = {
			{ "Left", -99.5, 0, 18, 14, "open" }, { "Left", -71.5, 0, 18, 14, "gate" }, { "Left", -43.5, 0, 18, 14, "open" },
			{ "Left", -15.5, 0, 18, 14, "gate" }, { "Left", 12.5, 0, 18, 14, "gate" }, { "Left", 40.5, 0, 18, 14, "gate" },
			{ "Left", 68.5, 0, 18, 14, "gate" }, { "Left", 96.5, 0, 18, 14, "gate" },
		},
	},
	{ -- the two closed-down shops on the plaza: the shutter rolls up, behind it the glass front and its door
		folder = "C_FlatsPlaza", at = V(13, 5.85, -29), name = "PlazaNorthShop", fill = "closed", open = true,
		holes = { { "Front", 0, 0.25, 17.4, 9.4, "shop", nil, 6.6 } },
	},
	{ folder = "C_FlatsPlaza", at = V(-29, 5.85, 31), name = "PlazaWestShop", fill = "closed", open = true, holes = { { "Front", 0.5, 0.25, 18.6, 9.4, "shop", nil, 7.4 } } },
	{ -- the motel on Flats Ave: 14 rooms on two floors, about a third empty and open
		folder = "SW_FlatsAve", at = V(-165, 11.6, 140), name = "MotelRooms", fill = "motel", scan = motelHoles, beams = false,
	},
	{ folder = "P_South", at = V(-1192, 10, 372), name = "PortWorkshop", fill = "shed", open = true, holes = { { "Front", 14, 0, 4, 7.6, "door" } } },
	{ folder = "P_South", at = V(-1262, 9.5, 372), name = "PortStore", fill = "shed", open = true, holes = { { "Front", -10, 0, 14, 12, "gate" }, { "Front", 10, 0, 14, 12, "gate" } } },
	{ -- the checkpoint office: a door and windows on the lanes' side
		folder = "L_Checkpoint", at = V(880, 5.8, 610), name = "CheckpointOffice", fill = "office", open = true,
		holes = { { "Right", -6, 0, 3.6, 7.6, "door" }, { "Right", 0, 4.1, 4.4, 3, "window" }, { "Right", 6.5, 4.1, 4.4, 3, "window" } },
	},
}

function Kit.hollow(b, o)
	local B, S = b.CFrame, b.Size
	local W, H, D = S.X, S.Y, S.Z
	local base = B * at(0, -H / 2, 0)
	local f = model(b.Parent, o.name)
	local r = Random.new(math.floor(B.X * 7 + B.Z * 13))
	local sideOf = sides(W, D)
	local byFace = {}
	for _, h in o.scan and o.scan(b) or o.holes do
		local fc = sideOf[h[1]][1]
		local along = (h[1] == "Front" or h[1] == "Back") and V(h[2], 0, 0) or V(0, 0, h[2])
		local fx = fc:PointToObjectSpace(along).X
		local hole = { face = h[1], fx = fx, y = h[3], w = h[4], h = h[5], kind = h[6], lock = h[7], dx = h[8], maybe = h[9], tight = h[10] }
		byFace[h[1]] = byFace[h[1]] or {}
		table.insert(byFace[h[1]], hole)
	end
	-- the decoration painted over each hole, and anything that was hidden inside the box, goes
	local gone, colors = 0, {}
	-- a stripe wrapped round the whole building was one slab right through it: now four thin strips outside
	for _, p in b.Parent:GetChildren() do
		local o2 = p ~= b and p:IsA("Part") and B:PointToObjectSpace(p.Position)
		if o2 and math.abs(o2.X) < 0.5 and math.abs(o2.Z) < 0.5 and p.Size.X >= W - 0.01 and p.Size.Z >= D - 0.01 and math.abs(o2.Y) < H / 2 then
			local sx, sy, sz = p.Size.X, p.Size.Y, p.Size.Z
			local tx, tz = math.max((sx - W) / 2, 0.1), math.max((sz - D) / 2, 0.1)
			for _, e in { { V(sx, sy, tz), V(0, 0, sz / 2 - tz / 2) }, { V(sx, sy, tz), V(0, 0, -sz / 2 + tz / 2) }, { V(tx, sy, sz - 2 * tz), V(sx / 2 - tx / 2, 0, 0) }, { V(tx, sy, sz - 2 * tz), V(-sx / 2 + tx / 2, 0, 0) } } do
				local strip = p:Clone()
				strip.Size, strip.CFrame = e[1], p.CFrame * CFrame.new(e[2])
				strip.Parent = p.Parent
			end
			p:Destroy()
			gone += 1
		end
	end
	for _, p in b.Parent:GetDescendants() do
		if p:IsA("BasePart") and p ~= b and p.Parent then
			local o2 = B:PointToObjectSpace(p.Position)
			local s = p.Size
			if math.abs(o2.X) + s.X / 2 < W / 2 - 0.9 and math.abs(o2.Z) + s.Z / 2 < D / 2 - 0.9 and math.abs(o2.Y) + s.Y / 2 < H / 2 - 0.9 then
				p:Destroy()
				gone += 1
				continue
			end
			for face, list in byFace do
				local l = (base * sideOf[face][1]):PointToObjectSpace(p.Position)
				for _, hole in list do
					if math.abs(l.Z) < 1.6 and math.abs(l.X - hole.fx) < hole.w / 2 + (hole.tight and -0.1 or 0.3) and l.Y > hole.y - 0.3 and l.Y < hole.y + hole.h + 0.3 and math.max(s.X, s.Z) <= hole.w + 0.65 and math.min(s.X, s.Y, s.Z) < 1.2 then
						if s.Y > hole.h * 0.6 then
							colors[hole] = p.Color
						end
						p:Destroy()
						gone += 1
						break
					end
				end
				if not p.Parent then
					break
				end
			end
		end
	end
	-- a mural painted across a new hole goes too (MuralBuilder only paints walls with nothing in them)
	local murals = workspace.City:FindFirstChild("Murals")
	for _, p in murals and murals:GetChildren() or {} do
		for face, list in byFace do
			local l = (base * sideOf[face][1]):PointToObjectSpace(p.Position)
			for _, hole in list do
				if p.Parent and math.abs(l.Z) < 1.6 and math.abs(l.X - hole.fx) < (hole.w + p.Size.X) / 2 and math.abs(l.Y - (hole.y + hole.h / 2)) < (hole.h + p.Size.Y) / 2 then
					p:Destroy()
					gone += 1
				end
			end
		end
	end
	-- walls, roof, floor
	for face, e in sideOf do
		holedWall(f, base * e[1], e[2], H, byFace[face] or {}, b, Enum.NormalId[face])
	end
	local roof = box(f, V(W, WALL, D), B * at(0, H / 2 - WALL / 2, 0), b.Color, b.Material)
	skin(roof, b, Enum.NormalId.Top)
	local lift = o.lift or 0
	local floor = box(f, V(W - 2 * WALL, lift + 0.2, D - 2 * WALL), base * at(0, (lift + 0.2) / 2 - 0.1, 0), rgb(132, 128, 120), M.Concrete)
	floor.Name = "Floor"
	for z = -D / 2 + 5, o.beams == false and -math.huge or D / 2 - 4, 10 do -- the steel beams under the roof
		deco(f, V(W - 2 * WALL, 1.2, 0.5), B * at(0, H / 2 - WALL - 0.6, z), rgb(70, 68, 64), M.Metal)
	end
	for x = -W / 2 + 6, o.beams == false and -math.huge or W / 2 - 5, 12 do
		deco(f, V(0.4, 0.8, D - 2 * WALL), B * at(x, H / 2 - WALL - 1.6, 0), rgb(84, 80, 74), M.Metal)
	end
	-- the holes: gates, doors, windows
	for face, list in byFace do
		for _, hole in list do
			local c = base * sideOf[face][1] * at(hole.fx, hole.y, 0)
			if hole.kind == "gate" then
				rollGate(f, c, hole.w, hole.h, colors[hole] or STEEL, hole.lock)
			elseif hole.kind == "door" then
				local d = door(f, c * at(0, 0, -WALL / 2), hole.w, hole.h, hole.maybe and rgb(150, 70, 50) or rgb(96, 100, 104), false)
				if hole.lock then
					d:SetAttribute("Locked", hole.lock)
				end
				if hole.maybe and r:NextNumber() < 0.35 then -- an empty room: open to anyone
					d:SetAttribute("Vacant", true)
				end
				hole.d = d
			elseif hole.kind == "shop" then -- a shutter in front, the glass and its door behind it
				local shutter = rollGate(f, c * at(0, 0, -WALL / 2 - 0.35), hole.w - 0.4, hole.h, colors[hole] or STEEL, hole.lock, true)
				local dx, dw, dh = hole.dx or 0, 3.4, math.min(8, hole.h - 0.6)
				local left, right = -hole.w / 2 + 0.3, hole.w / 2 - 0.3
				for _, e in { { left, dx - dw / 2 }, { dx + dw / 2, right } } do
					if e[2] - e[1] > 0.5 then
						shopGlass(f, c * at((e[1] + e[2]) / 2, hole.h / 2, -0.35), e[2] - e[1], hole.h, rgb(60, 62, 64))
					end
				end
				shopGlass(f, c * at(dx, dh + (hole.h - dh) / 2, -0.35), dw, hole.h - dh, rgb(60, 62, 64))
				local behind = Instance.new("ObjectValue") -- Server.Doors: the glass door works once the shutter is up
				behind.Name, behind.Value = "Behind", shutter
				behind.Parent = glassDoor(f, c * at(dx, 0, -0.35), dw, dh)
			elseif hole.kind == "pane" then -- plain glass, high up
				shopGlass(f, c * at(0, hole.h / 2, -WALL / 2), hole.w, hole.h, rgb(70, 66, 60))
			elseif hole.kind == "window" then
				shopGlass(f, c * at(0, hole.h / 2, -WALL / 2), hole.w, hole.h, rgb(70, 72, 74))
				bars(f, c * at(0, hole.h / 2, -WALL / 2), hole.w, hole.h)
			end
		end
	end
	if o.open then
		f:SetAttribute("Vacant", true) -- its doors aren't locked unless the hole says so (Server.Doors)
	end
	FILL[o.fill](f, base * at(0, lift + 0.1, 0), W - 2 * WALL, D - 2 * WALL, H - lift - WALL, r, byFace.Front or {}, o)
	b:Destroy()
	return gone
end

-- Furnish a hollowed building again without touching its walls (after a change to its FILL):
-- everything standing inside the shell goes, then the fill runs again. f = the model Kit.hollow made.
function Kit.refill(f, o)
	local floor, roof = f:FindFirstChild("Floor"), nil
	for _, p in f:GetChildren() do
		if p:IsA("BasePart") and math.abs(p.Size.Y - WALL) < 0.01 and p.Size.X * p.Size.Z > 100 and (not roof or p.Position.Y > roof.Position.Y) then
			roof = p
		end
	end
	local W, D = roof.Size.X, roof.Size.Z
	local base = floor.CFrame * at(0, -(floor.Size.Y / 2 - 0.1), 0)
	local H = base:PointToObjectSpace(roof.Position).Y + WALL / 2
	local gone = 0
	for _, c in f:GetChildren() do
		local p = c:IsA("Model") and c:GetPivot().Position or c:IsA("BasePart") and c.Position
		if p and c ~= floor and c ~= roof then
			local l = base:PointToObjectSpace(p)
			if math.abs(l.X) < W / 2 - WALL - 0.05 and math.abs(l.Z) < D / 2 - WALL - 0.05 and l.Y > 0.12 and l.Y < H - WALL - 0.05 then
				c:Destroy()
				gone += 1
			end
		end
	end
	local r = Random.new(math.floor(base.X * 7 + base.Z * 13))
	FILL[o.fill](f, base * at(0, (o.lift or 0) + 0.1, 0), W - 2 * WALL, D - 2 * WALL, H - (o.lift or 0) - WALL, r, {}, o)
	return gone
end

function Kit.sheds()
	local done = {}
	for _, o in SHEDS do
		local folder = workspace.City:FindFirstChild(o.folder)
		local b
		for _, p in folder and folder:GetDescendants() or {} do
			if p:IsA("Part") and (p.Position - o.at).Magnitude < 1 and p.Size.Y > 8 then
				b = p
			end
		end
		if b then
			table.insert(done, o.name .. " (" .. Kit.hollow(b, o) .. " pieces gone)")
		end
	end
	return #done > 0 and table.concat(done, ", ") or "nothing left to hollow"
end

-- Stairs along local x: x0 = where they start on the floor, g = which way they climb (1 or -1),
-- z = the middle of the lane. Treads you see, a ramp you walk on (the treads don't collide).
local function flight(f, F, x0, y0, z, g, rise, run, width, tread, mat)
	local n = math.max(6, math.round(rise / 0.62))
	for i = 0, n - 1 do
		deco(f, V(run / n + 0.05, 0.25, width), F * at(x0 + g * (i + 0.5) * run / n, y0 + rise * (i + 1) / n - 0.125, z), tread, mat)
	end
	local ang = math.atan2(rise, run)
	local ramp = box(f, V(math.sqrt(rise * rise + run * run), 0.3, width), F * at(x0 + g * run / 2, y0 + rise / 2 - 0.15, z) * CFrame.Angles(0, 0, g * ang), DARK, M.Wood)
	ramp.Transparency, ramp.Name = 1, "Stairs"
	return ramp
end
local function rail(f, a, b, y, color) -- a handrail from a to b (floor points), y high
	local mid, len = (a + b) / 2, (b - a).Magnitude
	local p = box(f, V(0.2, y, len), CFrame.lookAt(mid + V(0, y / 2, 0), mid + V(0, y / 2, 0) + (b - a)), color, M.Metal)
	p.Transparency = 0.75 -- you see the top bar and the posts, not a wall
	deco(f, V(0.25, 0.25, len), CFrame.lookAt(mid + V(0, y, 0), mid + V(0, y, 0) + (b - a)), color, M.Metal)
	for k = 0, math.floor(len / 3) do
		local q = a + (b - a) * math.min(1, k * 3 / len)
		deco(f, V(0.2, y, 0.2), CFrame.new(q + V(0, y / 2, 0)), color, M.Metal)
	end
end

-- Flats over the shops: a floor every 12.5 studs or so, a switchback stair at the back behind
-- a wall, one flat a floor with its own door. o.dir: which end the way in is (-dir * 10.8).
local RUN = 17
function FILL.walkup(f, F, W, D, H, r, holes, o)
	local dir = o.dir or 1
	local n = math.max(1, math.round(H / 12.5))
	local h = H / n
	local laneA, laneB, zP = D / 2 - 2.3, D / 2 - 6.9, D / 2 - 9.35 -- lanes 4.4 wide: our people are broad
	local wallC, slabC = rgb(196, 186, 166), rgb(150, 140, 126)
	local function lane(k)
		return k % 2 == 0 and laneA or laneB, k % 2 == 0 and dir or -dir -- where run k goes, which way it climbs
	end
	for k = 0, n - 1 do
		local y0 = k * h
		local top = (k == n - 1) and H or h - 0.6 -- the room's height
		-- the floor above, with the hole for this floor's stairs
		if k < n - 1 then
			local lz, g = lane(k)
			local hz0, hz1 = lz - 2.3, lz + 2.3
			local yS = (k + 1) * h - 0.3
			local function slab(x0, x1, z0, z1)
				if x1 - x0 > 0.05 and z1 - z0 > 0.05 then
					box(f, V(x1 - x0, 0.6, z1 - z0), F * at((x0 + x1) / 2, yS, (z0 + z1) / 2), slabC, M.Concrete)
				end
			end
			slab(-W / 2, W / 2, -D / 2, hz0)
			slab(-W / 2, W / 2, hz1, D / 2)
			slab(-W / 2, -RUN / 2, hz0, hz1)
			slab(RUN / 2, W / 2, hz0, hz1)
			flight(f, F, -g * RUN / 2, y0, lz, g, h, RUN, 4.4, rgb(110, 92, 72), M.Wood)
			-- rails round the hole upstairs: along the inside edge, and across the far end
			local yT = (k + 1) * h
			local inner = lz == laneA and hz0 or hz1
			rail(f, (F * at(-RUN / 2, yT, inner)).Position, (F * at(RUN / 2 - 1.2, yT, inner)).Position, 3.2, IRON)
			rail(f, (F * at(-g * RUN / 2, yT, hz0)).Position, (F * at(-g * RUN / 2, yT, hz1)).Position, 3.2, IRON)
		end
		-- the wall between the stairs and the flat, with the flat's door at this floor's landing
		local land = (k % 2 == 1) and dir or -dir
		if n == 1 then
			land = nil
		end
		if land then
			local dx, dw = land * 10.8, 3.6
			local x0, x1 = dx - dw / 2, dx + dw / 2
			for _, e in { { -W / 2, x0 }, { x1, W / 2 } } do
				if e[2] - e[1] > 0.05 then
					box(f, V(e[2] - e[1], top, 0.3), F * at((e[1] + e[2]) / 2, y0 + top / 2, zP), wallC, M.Plaster)
				end
			end
			if top > 7.7 then
				box(f, V(dw, top - 7.6, 0.3), F * at(dx, y0 + 7.6 + (top - 7.6) / 2, zP), wallC, M.Plaster)
			end
			local d = door(f, F * at(dx, y0, zP + 0.15) * turn(pi), 3.4, 7.6, rgb(120, 96, 72):Lerp(rgb(80, 96, 110), r:NextNumber()), r:NextNumber() < 0.3)
			local vacant = r:NextNumber() < 0.35
			if vacant then
				d:SetAttribute("Vacant", true)
			else
				d:SetAttribute("Locked", "Locked. Nobody's answering.")
			end
			bulb(f, F * at(land * 9, y0 + top - 0.4, (laneA + laneB) / 2), nil, 16, 0.6) -- over the landing
			-- the flat
			local q = -land -- the far side from its door
			local fz = (-D / 2 + zP) / 2
			if vacant then
				prop(f, "Mattress", F * at(q * 8, y0, fz) * turn(0.3), 1, true)
				prop(f, "TrashPile", F * at(0, y0, fz + 3), 1)
				prop(f, "Boxes", F * at(land * 8, y0, zP - 2) * turn(0.4), 1, true)
			else
				prop(f, "Kitchenette", F * at(q * 6, y0, zP - 1.5), 1, true)
				prop(f, "Mattress", F * at(q * (W / 2 - 3.5), y0, -D / 2 + 5), 1, true)
				prop(f, "Couch", F * at(land * 3, y0, -D / 2 + 2.2) * turn(pi), 1, true)
				prop(f, "Boxes", F * at(land * 9.5, y0, zP - 2), 1, true)
				standMirror(f, F * at(q * (W / 2 - 0.4), y0, fz + 3) * turn(-q * pi / 2))
				bulb(f, F * at(0, y0 + top - 0.4, fz))
			end
			deco(f, V(W - 0.4, 0.06, zP + D / 2 - 0.4), F * at(0, y0 + 0.04, fz), rgb(150, 120, 92):Lerp(rgb(110, 110, 100), r:NextNumber()), M.WoodPlanks)
		else -- one floor only: the door outside opens straight into the flat
			prop(f, "Kitchenette", F * at(6, y0, D / 2 - 1.5), 1, true)
			prop(f, "Mattress", F * at(-8, y0, -D / 2 + 5), 1, true)
			prop(f, "Couch", F * at(3, y0, -D / 2 + 2.2) * turn(pi), 1, true)
			bulb(f, F * at(0, y0 + top - 0.4, 0))
		end
	end
end

-- The way up from the street to the first floor: a steel stair and a landing on the back wall.
local GRATE = rgb(70, 72, 70)
local MOVABLE = { Dumpster = true, Dumpster2 = true, Cart = true, TrashCan = true, Bench = true, TrashPile = true, Junk = true, Boxes = true }
-- S = the bottom of the wall it goes up (its outside face at local z = half, x along the wall),
-- xD = the door, s = which way the stair runs from the landing.
local function fireStair(f, S, half, xD, s, ground)
	local z = half + 2.1
	box(f, V(4.4, 0.4, 4), S * at(xD, -0.1, z), GRATE, M.DiamondPlate)
	local run = ground / 0.72
	flight(f, S, xD + s * (2.2 + run), -ground, z, -s, ground, run, 3.6, GRATE, M.DiamondPlate)
	for _, x in { xD - 2, xD + 2 } do -- posts under the landing
		box(f, V(0.4, ground, 0.4), S * at(x, -ground / 2 - 0.3, z + 1.8), GRATE, M.Metal)
	end
	box(f, V(0.4, ground * 0.5, 0.4), S * at(xD + s * (2.2 + run / 2), -ground * 0.75, z + 1.8), GRATE, M.Metal)
	-- the rails: round the landing and up the open side of the stair
	rail(f, (S * at(xD - s * 2.2, 0.1, z - 2)).Position, (S * at(xD - s * 2.2, 0.1, z + 2)).Position, 3.4, GRATE)
	rail(f, (S * at(xD - s * 2.2, 0.1, z + 2)).Position, (S * at(xD + s * 2.2, 0.1, z + 2)).Position, 3.4, GRATE)
	rail(f, (S * at(xD + s * 2.2, 0.1, z + 1.9)).Position, (S * at(xD + s * (2.2 + run), -ground, z + 1.9)).Position, 3.4, GRATE)
end

-- The upper floors over Calle Ceniza's shops: Kit.walkups() hollows them (they stand on the shops'
-- roofs), cuts the windows into real glass and puts a steel stair up the back of each.
local WALKUPS = { "Laundry", "Barber", "Records", "Pawn", "Panaderia" }
local function windowsOf(b)
	local holes = {}
	local W, H, D = b.Size.X, b.Size.Y, b.Size.Z
	for _, p in b.Parent:GetDescendants() do
		if p:IsA("BasePart") and p ~= b then
			local o = b.CFrame:PointToObjectSpace(p.Position)
			local s = p.Size
			local h, v = math.max(s.X, s.Z), s.Y
			local onFront = math.abs(o.Z + D / 2) < 0.7 and math.abs(o.X) < W / 2 - 2
			local c = p.Color
			if onFront and math.min(s.X, s.Z) < 0.7 and h > 2.4 and h < 6 and v > 3 and v < 8 and (c.R + c.G + c.B) / 3 < 0.25 then
				table.insert(holes, { "Front", o.X, o.Y - v / 2 + H / 2, h, v, "pane" })
			end
		end
	end
	return holes
end
function Kit.walkups()
	local done = {}
	for _, name in WALKUPS do
		local holder = workspace.City.N_CalleCeniza:FindFirstChild(name)
		local b
		for _, p in holder and holder:GetChildren() or {} do
			if p:IsA("Part") and p.Size.Y > 8 and p.Position.Y - p.Size.Y / 2 > 10 then
				b = p
			end
		end
		if b then
			local B, W, H, D = b.CFrame, b.Size.X, b.Size.Y, b.Size.Z
			local down = workspace:Raycast((B * at(0, -H / 2 - 0.5, D / 2 + 6)).Position, V(0, -30, 0))
			local ground = down and (B.Y - H / 2) - down.Position.Y or 10.5
			-- where the stair can go: up the back from either end, or else up a side wall to the
			-- back corner (a dealer's spot behind some of them). Nothing fixed may be in the way.
			local L = B * at(0, -H / 2, 0)
			local tries = {
				{ dir = 1, S = L, half = D / 2, xD = -10.8, s = 1, hole = { "Back", -10.8, 0.1, 3.6, 7.6, "door" } },
				{ dir = -1, S = L, half = D / 2, xD = 10.8, s = -1, hole = { "Back", 10.8, 0.1, 3.6, 7.6, "door" } },
				{ dir = -1, S = L * CFrame.Angles(0, pi / 2, 0), half = W / 2, xD = -(D / 2 - 3.1), s = 1, hole = { "Right", D / 2 - 3.1, 0.1, 3.6, 7.6, "door" } },
				{ dir = 1, S = L * CFrame.Angles(0, -pi / 2, 0), half = W / 2, xD = D / 2 - 3.1, s = -1, hole = { "Left", D / 2 - 3.1, 0.1, 3.6, 7.6, "door" } },
			}
			local pick
			for _, t in tries do
				local run = ground / 0.72
				local x0, x1 = math.min(t.xD - 2.2, t.xD + t.s * (2.2 + run)), math.max(t.xD - 2.2, t.xD + t.s * (2.2 + run), t.xD + 2.2)
				local cf = t.S * at((x0 + x1) / 2, -ground / 2, t.half + 2.1)
				local size = V(x1 - x0, ground - 1, 4)
				local blocked = false
				for _, p in workspace:GetPartBoundsInBox(cf, size) do
					if p.CanCollide and p.Transparency < 0.95 and not p:IsDescendantOf(holder) and not MOVABLE[p.Name] and not MOVABLE[p.Parent.Name] then
						blocked = true
					end
				end
				for _, p in workspace:GetPartBoundsInBox(cf, size + V(2, 0, 2)) do -- and never against a dealer's spot
					if p:IsDescendantOf(workspace.City:FindFirstChild("DealerHideouts") or holder) then
						blocked = true
					end
				end
				if not blocked then
					pick = t
					for _, p in workspace:GetPartBoundsInBox(cf, size) do
						local m = MOVABLE[p.Name] and p or MOVABLE[p.Parent.Name] and p.Parent
						if m then
							m:PivotTo(m:GetPivot() + t.S:VectorToWorldSpace(V(0, 0, 7)))
						end
					end
					break
				end
			end
			if pick then
				local o = {
					name = name .. "Flats", fill = "walkup", open = true, beams = false, dir = pick.dir,
					holes = windowsOf(b),
				}
				table.insert(o.holes, pick.hole)
				Kit.hollow(b, o)
				local made = holder:FindFirstChild(o.name)
				made:SetAttribute("Fill", "walkup")
				made:SetAttribute("Dir", pick.dir)
				fireStair(made, pick.S, pick.half, pick.xD, pick.s, ground)
				table.insert(done, name .. " (" .. #o.holes - 1 .. " windows)")
			else
				table.insert(done, name .. ": no room for a stair, left solid")
			end
		end
	end
	return table.concat(done, ", ")
end


-- Apartment blocks: a stair hall along the back (a switchback, one flight a floor; two with a
-- landing between for a tall ground floor), a corridor in front of it and two to four flats a floor
-- off the corridor. o.first = a lobby that high (no flats on the ground), o.dir = the stairs start at
-- the -dir end.
function FILL.tower(f, F, W, D, H, r, holes, o)
	local dir = o.dir or 1
	local L = { 0 }
	if o.first then
		table.insert(L, o.first)
	end
	while L[#L] + 11 <= H - 9 do
		table.insert(L, L[#L] + 11)
	end
	local laneA, laneB, zP = D / 2 - 2.3, D / 2 - 6.9, D / 2 - 9.35
	local zC = zP - 5 -- the corridor runs between zC and zP
	local wallC, slabC = rgb(190, 182, 166), rgb(150, 140, 126)
	local function wallX(x0, x1, z, y0, h)
		if x1 - x0 > 0.05 and h > 0.05 then
			box(f, V(x1 - x0, h, 0.3), F * at((x0 + x1) / 2, y0 + h / 2, z), wallC, M.Plaster)
		end
	end
	-- the walls between flats stand between two front windows
	local k = math.max(1, math.floor(W / 19))
	local xs = {}
	for _, h in holes do
		if h.y > (o.first or -1) + (o.lift or 0) then
			table.insert(xs, h.fx)
		end
	end
	table.sort(xs)
	local cuts = { -W / 2 }
	for b = 1, k - 1 do
		local want, best = -W / 2 + b * W / k, nil
		for i = 1, #xs - 1 do
			local m = (xs[i] + xs[i + 1]) / 2
			if xs[i + 1] - xs[i] > 0.5 and (not best or math.abs(m - want) < math.abs(best - want)) then
				best = m
			end
		end
		table.insert(cuts, best and math.abs(best - want) < 4 and best or want)
	end
	table.insert(cuts, W / 2)
	-- the stairs, run by run; arrive[i] = the run that reaches level i
	local arrive, j = {}, 0
	for i = 1, #L - 1 do
		local rise = L[i + 1] - L[i]
		local parts = rise > 12.6 and 2 or 1
		for p = 1, parts do
			local g = (j % 2 == 0) and dir or -dir
			local z = (j % 2 == 0) and laneA or laneB
			local y0 = L[i] + rise * (p - 1) / parts
			flight(f, F, -g * RUN / 2, y0, z, g, rise / parts, RUN, 4.4, rgb(110, 92, 72), M.Wood)
			if p < parts then -- a landing halfway, at the far end
				local yM = y0 + rise / parts
				box(f, V(4.4, 0.4, laneA - laneB + 4.4), F * at(g * (RUN / 2 + 2.2), yM - 0.2, (laneA + laneB) / 2), slabC, M.Concrete)
				rail(f, (F * at(g * (RUN / 2 + 4.3), yM, laneB - 2.2)).Position, (F * at(g * (RUN / 2 + 4.3), yM, laneA + 2.2)).Position, 3.2, IRON)
			end
			arrive[i + 1] = { z = z, g = g }
			j += 1
		end
	end
	for i = 1, #L do
		local y0 = L[i]
		local top = (i < #L and L[i + 1] - 0.6 or H) - y0 -- the room's height
		local s = i == 1 and -dir or arrive[i].g -- the end where you get on and off the stairs here
		if i > 1 then -- this floor, with the hole the stairs come up through
			local a = arrive[i]
			local hz0, hz1 = a.z - 2.3, a.z + 2.3
			local function slab(x0, x1, z0, z1)
				if x1 - x0 > 0.05 and z1 - z0 > 0.05 then
					box(f, V(x1 - x0, 0.6, z1 - z0), F * at((x0 + x1) / 2, y0 - 0.3, (z0 + z1) / 2), slabC, M.Concrete)
				end
			end
			slab(-W / 2, W / 2, -D / 2, hz0)
			slab(-W / 2, W / 2, hz1, D / 2)
			slab(-W / 2, -RUN / 2, hz0, hz1)
			slab(RUN / 2, W / 2, hz0, hz1)
			local inner = a.z == laneA and hz0 or hz1
			rail(f, (F * at(-a.g * RUN / 2, y0, inner)).Position, (F * at(a.g * (RUN / 2 - 1.2), y0, inner)).Position, 3.2, IRON)
			rail(f, (F * at(-a.g * RUN / 2, y0, hz0)).Position, (F * at(-a.g * RUN / 2, y0, hz1)).Position, 3.2, IRON)
		end
		-- the wall between the stair hall and the rest, open at the landing
		local ox = s * (RUN / 2 + 2.6)
		wallX(-W / 2, ox - 2.2, zP, y0, top)
		wallX(ox + 2.2, W / 2, zP, y0, top)
		if top > 8.2 then
			box(f, V(4.4, top - 8, 0.3), F * at(ox, y0 + 8 + (top - 8) / 2, zP), wallC, M.Plaster)
		end
		bulb(f, F * at(s * (RUN / 2 + 2.2), y0 + top - 0.4, (laneA + laneB) / 2), nil, 18, 0.6)
		if i == 1 and o.first then -- the lobby: mailboxes, a light, what people leave behind
			local mz = (zP - D / 2) / 2
			deco(f, V(0.5, 3.2, 6.4), F * at(-W / 2 + 0.25, y0 + 4.2, mz), rgb(120, 118, 110), M.Metal)
			for a = 0, 3 do
				for b = 0, 5 do
					deco(f, V(0.1, 0.6, 0.9), F * at(-W / 2 + 0.55, y0 + 3 + a * 0.78, mz - 2.6 + b * 1.04), rgb(150, 146, 136), M.Metal)
				end
			end
			bulb(f, F * at(0, y0 + top - 0.4, mz), nil, 30, 0.8)
			prop(f, "TrashPile", F * at(W / 2 - 4, y0, zP - 3) * turn(r:NextNumber(0, 6)), 1)
			deco(f, V(W - 0.4, 0.06, zP + D / 2 - 0.4), F * at(0, y0 + 0.04, mz), rgb(122, 112, 98), M.Slate)
			continue
		end
		-- the corridor and the flats off it
		local doors = {}
		for b = 1, k do
			table.insert(doors, (cuts[b] + cuts[b + 1]) / 2)
		end
		local x = -W / 2
		for _, dx in doors do
			wallX(x, dx - 1.8, zC, y0, top)
			x = dx + 1.8
		end
		wallX(x, W / 2, zC, y0, top)
		for b = 2, k do
			box(f, V(0.3, top, zC + D / 2), F * at(cuts[b], y0 + top / 2, (zC - D / 2) / 2), wallC, M.Plaster)
		end
		deco(f, V(W - 0.4, 0.06, zP - zC - 0.3), F * at(0, y0 + 0.04, (zC + zP) / 2), rgb(96, 84, 74), M.Fabric) -- worn carpet
		local fz, fd = (-D / 2 + zC) / 2, zC + D / 2
		for b, cx in doors do
			local fw = cuts[b + 1] - cuts[b]
			if top > 7.7 then
				box(f, V(3.6, top - 7.6, 0.3), F * at(cx, y0 + 7.6 + (top - 7.6) / 2, zC), wallC, M.Plaster)
			end
			local d = door(f, F * at(cx, y0, zC + 0.15) * turn(pi), 3.4, 7.6, rgb(120, 96, 72):Lerp(rgb(80, 96, 110), r:NextNumber()), r:NextNumber() < 0.3)
			local vacant = r:NextNumber() < 0.3
			if vacant then
				d:SetAttribute("Vacant", true)
			else
				d:SetAttribute("Locked", "Locked. Nobody's answering.")
			end
			if b % 2 == 1 then
				bulb(f, F * at(cx, y0 + top - 0.4, (zC + zP) / 2), nil, 18, 0.5)
			end
			local q = r:NextNumber() < 0.5 and 1 or -1
			if vacant then
				prop(f, "Mattress", F * at(cx + q * (fw / 2 - 4), y0, fz) * turn(0.3), 1, true)
				prop(f, "TrashPile", F * at(cx, y0, fz + 2), 1)
				prop(f, "Boxes", F * at(cx - q * (fw / 2 - 3), y0, zC - 2.5) * turn(0.4), 1, true)
			else
				prop(f, "Kitchenette", F * at(cx + q * (fw / 2 - 4), y0, zC - 1.5), 1, true)
				prop(f, "Mattress", F * at(cx - q * (fw / 2 - 3.5), y0, -D / 2 + 5), 1, true)
				prop(f, "Couch", F * at(cx + q * 2, y0, -D / 2 + 2.2) * turn(pi), 1, true)
				prop(f, "Boxes", F * at(cx - q * (fw / 2 - 2), y0, zC - 2), 1, true)
				standMirror(f, F * at(cx + q * (fw / 2 - 0.4), y0, fz - 2) * turn(-q * pi / 2))
				bulb(f, F * at(cx, y0 + top - 0.4, fz))
			end
			deco(f, V(fw - 0.5, 0.06, fd - 0.4), F * at(cx, y0 + 0.04, fz), rgb(150, 120, 92):Lerp(rgb(110, 110, 100), r:NextNumber()), M.WoodPlanks)
		end
	end
end

-- Every glass window on all four sides (the building() windows in CityBuilder): real holes.
local function panesOf(b)
	local holes = {}
	local W, H, D = b.Size.X, b.Size.Y, b.Size.Z
	for _, p in b.Parent:GetDescendants() do
		if p:IsA("BasePart") and p ~= b and p.Material == M.SmoothPlastic then
			local o = b.CFrame:PointToObjectSpace(p.Position)
			local s = p.Size
			local h, v = math.max(s.X, s.Z), s.Y
			local c = p.Color
			if math.min(s.X, s.Z) < 0.7 and h > 2.4 and h < 6 and v > 3 and v < 8 and (c.R + c.G + c.B) / 3 < 0.25 and o.Y - v / 2 + H / 2 > 0.5 then
				local y = o.Y - v / 2 + H / 2
				if math.abs(math.abs(o.Z) - D / 2) < 0.7 and math.abs(o.X) < W / 2 - 2 then
					table.insert(holes, { o.Z < 0 and "Front" or "Back", o.X, y, h, v, "pane", nil, nil, nil, true })
				elseif math.abs(math.abs(o.X) - W / 2) < 0.7 and math.abs(o.Z) < D / 2 - 2 then
					table.insert(holes, { o.X < 0 and "Left" or "Right", o.Z, y, h, v, "pane", nil, nil, nil, true })
				end
			end
		end
	end
	return holes
end

-- Ash Alley's two apartment blocks. Ash Tower: in through the lobby door under its sign.
-- Diablo Arms (its flats over the shops): a steel stair up the alley side to the first floor.
local TOWERS = {
	{ folder = "NE_AshAlley", name = "AshTowerA", first = 14.9, dir = 1, door = { "Front", 0, 0, 5.2, 8, "door" } },
	{ folder = "NE_AshAlley", name = "DiabloArms", lift = 3.9 },
}
function Kit.towers()
	local done = {}
	for _, t in TOWERS do
		local holder = workspace.City[t.folder]:FindFirstChild(t.name)
		local b
		for _, p in holder and holder:GetChildren() or {} do
			if p:IsA("Part") and p.Size.Y > 40 and (not b or p.Size.Y > b.Size.Y) then
				b = p
			end
		end
		if b then
			local o = { name = t.name .. "Flats", fill = "tower", open = true, beams = false, first = t.first, lift = t.lift, dir = t.dir, holes = panesOf(b) }
			local panes = #o.holes
			local stair
			if t.door then
				table.insert(o.holes, t.door)
			else -- the fire stair: up the back from either end, nothing fixed in the way
				local B, H, D = b.CFrame, b.Size.Y, b.Size.Z
				local S = B * at(0, -H / 2 + t.lift + 0.1, 0)
				local ray = RaycastParams.new()
				ray.FilterDescendantsInstances = { holder }
				ray.FilterType = Enum.RaycastFilterType.Exclude
				for _, xD in { -11.1, 11.1 } do
					local s = xD < 0 and -1 or 1
					local down = workspace:Raycast((S * at(xD, 0, D / 2 + 3)).Position, V(0, -40, 0), ray)
					while down and (MOVABLE[down.Instance.Name] or MOVABLE[down.Instance.Parent.Name]) do -- the ground, not a dumpster lid
						ray:AddToFilter(down.Instance)
						down = workspace:Raycast((S * at(xD, 0, D / 2 + 3)).Position, V(0, -40, 0), ray)
					end
					local ground = down and S.Y - down.Position.Y or 14.4
					local run = ground / 0.72
					local x0, x1 = math.min(xD - 2.2, xD + s * (2.2 + run)), math.max(xD + 2.2, xD + s * (2.2 + run))
					local cf = S * at((x0 + x1) / 2, -ground / 2, D / 2 + 2.1)
					local size = V(x1 - x0, ground - 1, 4)
					local blocked = false
					for _, p in workspace:GetPartBoundsInBox(cf, size) do
						if p.CanCollide and p.Transparency < 0.95 and not p:IsDescendantOf(holder) and not MOVABLE[p.Name] and not MOVABLE[p.Parent.Name] then
							blocked = true
						end
						if p:IsDescendantOf(workspace.City:FindFirstChild("DealerHideouts") or holder) then
							blocked = true
						end
					end
					if not blocked then
						for _, p in workspace:GetPartBoundsInBox(cf, size) do
							local m = MOVABLE[p.Name] and p or MOVABLE[p.Parent.Name] and p.Parent
							if m then
								m:PivotTo(m:GetPivot() + S:VectorToWorldSpace(V(0, 0, 6)))
							end
						end
						stair = { S = S, half = D / 2, xD = xD, s = s, ground = ground }
						o.dir = -s -- the stairs inside start from this end
						table.insert(o.holes, { "Back", xD, t.lift + 0.1, 3.6, 7.6, "door" })
						break
					end
				end
				if not stair then
					table.insert(done, t.name .. ": no room for a stair, left solid")
					continue
				end
			end
			Kit.hollow(b, o)
			local made = holder:FindFirstChild(o.name)
			made:SetAttribute("Fill", "tower")
			made:SetAttribute("Dir", o.dir)
			if stair then
				fireStair(made, stair.S, stair.half, stair.xD, stair.s, stair.ground)
			end
			table.insert(done, t.name .. " (" .. panes .. " windows)")
		end
	end
	return #done > 0 and table.concat(done, ", ") or "nothing left to hollow"
end

-- The pieces other builders use too (CityBuilder B.supplier)
Kit.T = { shopGlass = shopGlass, glassDoor = glassDoor, rollGate = rollGate, rack = rack, pallet = pallet, hang = hang }

return Kit
