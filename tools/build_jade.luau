--[[
	JadeBuilder: Jade Row (docs/MAP.md, step 7), between R7 and the desert, south of Canyon Fwy (C3):
	stacked mini-malls, the night market, the Jade Gate. Only runs in Studio, after CityBuilder,
	KitBuilder and WorldBuilder (W.ground, W.roads):
	  require(ServerStorage.JadeBuilder).all()   then InfillBuilder.jade(), I.curbs(), I.rentable(),
	  Kit.insides(), Kit.numbers(), MuralBuilder.all() and CityBuilder.streaming()
	The grid is The Flats' grid carried north: streets every 140 studs (x 490 to 1050, z -1330 to -910).
	There is no street at z -1330: C3 runs right along the north side of the first row, at the same
	height as the streets. R7 runs past the west end. Jade Row itself is the street at z -1190.
	4 columns x 3 rows = 12 blocks. Same rules as CityBuilder: every "cf" is on the ground, fronts face -Z.
]]

local B = require(script.Parent.CityBuilder)
local Kit = require(script.Parent.KitBuilder)
local T = B.tools
local solid, deco, cyl, words, at, turn, prop, picture, model, stage, tag = T.solid, T.deco, T.cyl, T.words, T.at, T.turn, T.prop, T.picture, T.model, T.stage, T.tag
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local SOUTH = turn(pi)
local CURB = 0.6
local WHITE, YELLOW, GRAVEL = rgb(232, 230, 224), rgb(206, 166, 52), rgb(128, 122, 112)
local RED, JADE, GOLD, STONE = rgb(150, 42, 36), rgb(52, 110, 86), rgb(206, 160, 70), rgb(160, 152, 140)
local rng = Random.new(9930)

local J = {}
J.AREA = { 449, 1068.6, -1313, -891.4 } -- x from / to, z from / to: R7's deck ends at 448, C3's at -1314
J.X = { 490, 630, 770, 910, 1050 } -- streets running north and south
J.Z = { -1330, -1190, -1050, -910 } -- -1330 is C3 itself, -1190 is Jade Row, -1050 Lantern St, -910 Hill St
local HALF = 18.6 -- from the middle of a street to the curb
J.WALK = 8 -- the sidewalk, curb to the lots
J.ROW = 2 -- the street the gate, the lanterns and the shops are on (J.Z[2], Jade Row)
J.MALLS = { { 2, 1, "JADE PLAZA" }, { 4, 1, "PACIFIC SQUARE" }, { 3, 2, "LOTUS CENTER" } } -- stacked mini-malls
J.MARKET = { 2, 2 } -- the night market
J.ROWS = { { 3, 1 }, { 1, 2 }, { 4, 2 } } -- two-floor shop rows along Jade Row
J.TOWERS = { { 1, 1 }, { 1, 3 }, { 4, 3 } } -- apartments

local function blockOf(i, j)
	local z0 = J.Z[j] + HALF
	if j == 1 then
		z0 = J.AREA[3] + 2 -- C3's edge, and a little curb
	end
	return J.X[i] + HALF, J.X[i + 1] - HALF, z0, J.Z[j + 1] - HALF
end
J.blockOf = blockOf

-- Pieces (the same as the barrio's and Kingsdale's) ------------------------------------------------
local function paint(f, size, cf, color, see)
	local p = deco(f, size, cf, color, M.Concrete)
	p.Transparency = see or rng:NextNumber(0.25, 0.5)
	return p
end

local function litter(f, size, cf)
	local p = deco(f, size, cf, WHITE)
	p.Transparency = 1
	picture(p, "Litter", Enum.NormalId.Top, 14)
end

local function lot(f, wide, deep, cf, color, mat)
	local p = solid(f, V(wide, 0.1, deep), cf * at(0, 0.02, 0), color, mat)
	picture(p, "GroundGrime", Enum.NormalId.Top, 41, 41, 0.15)
	litter(f, V(wide, 0.02, deep), cf * at(0, 0.11, 0))
	return p
end

local function block(f, x0, x1, z0, z1)
	local m = model(f, "Block")
	local cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
	picture(solid(m, V(w, CURB, d), at(cx, CURB / 2, cz), rgb(134, 130, 123), M.Concrete), "GroundGrime", Enum.NormalId.Top, 47, 47, 0)
	for _, s in { { V(w + 0.8, CURB + 0.02, 0.9), at(cx, CURB / 2, z0) }, { V(w + 0.8, CURB + 0.02, 0.9), at(cx, CURB / 2, z1) }, { V(0.9, CURB + 0.02, d), at(x0, CURB / 2, cz) }, { V(0.9, CURB + 0.02, d), at(x1, CURB / 2, cz) } } do
		solid(m, s[1], s[2], rgb(178, 175, 168), M.Concrete)
	end
	for x = x0 + 8, x1 - 4, 8.5 do
		deco(m, V(0.14, 0.04, 9.2), at(x, CURB + 0.01, z0 + 5), rgb(112, 109, 104), M.Concrete)
		deco(m, V(0.14, 0.04, 9.2), at(x, CURB + 0.01, z1 - 5), rgb(112, 109, 104), M.Concrete)
	end
	return m
end

local function place(f, name, cf, scale, skip)
	local m = Kit.place(name, f, CFrame.new(), rng:NextInteger(1, #Kit.Looks[name]), skip)
	if scale and scale ~= 1 then
		m:ScaleTo(scale)
	end
	m:PivotTo(cf)
	return m
end

local function wedge(f, size, cf, color, mat)
	local w = Instance.new("WedgePart")
	w.Anchored, w.Size, w.CFrame, w.Color, w.Material = true, size, cf, color, mat or M.Asphalt
	w.TopSurface, w.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	w.Parent = f
	return w
end

-- A paper lantern: red, a gold band top and bottom. Lit = it carries a light (one in three or so).
local function lantern(f, pos, lit, color)
	local m = model(f, "Lantern")
	local body = deco(m, V(1.5, 1.9, 1.5), CFrame.new(pos), color or RED, M.Fabric)
	body.Shape = Enum.PartType.Ball
	body.Size = V(1.6, 1.6, 1.6)
	deco(m, V(1.1, 0.25, 1.1), CFrame.new(pos + V(0, 0.85, 0)), GOLD, M.Metal)
	deco(m, V(1.1, 0.25, 1.1), CFrame.new(pos - V(0, 0.85, 0)), GOLD, M.Metal)
	deco(m, V(0.12, 0.7, 0.12), CFrame.new(pos - V(0, 1.3, 0)), GOLD, M.Fabric) -- the tassel
	tag(body, "NightNeon")
	if lit then
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Enabled = rgb(255, 110, 70), 16, 1.2, false
		light.Parent = body
	end
	return m
end

-- A string of lanterns between two points, sagging a little.
local function lanterns(f, a, b, n, every)
	local wire = deco(f, V(0.08, 0.08, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), rgb(30, 30, 30), M.Metal)
	wire.Name = "LanternWire"
	for k = 1, n do
		local t = k / (n + 1)
		local p = a:Lerp(b, t) - V(0, math.sin(t * pi) * 1.6 + 1.1, 0)
		lantern(f, p, k % (every or 3) == 0)
	end
end

-- The ground: what stood in for Jade Row goes, then asphalt, the blocks, paint, lamps, poles -------
local function clearOld(a)
	local gone = 0
	local sky = workspace.City:FindFirstChild("FarCity") and workspace.City.FarCity:FindFirstChild("Skyline")
	for _, p in sky and sky:GetDescendants() or {} do
		if p:IsA("BasePart") and p.Parent and p.Position.X > a[1] and p.Position.X < a[2] + 20 and p.Position.Z > a[3] and p.Position.Z < a[4] + 30 then
			p:Destroy()
			gone += 1
		end
	end
	return gone
end

function J.ground()
	local a = J.AREA
	local gone = clearOld(a)
	local terrain = workspace.Terrain
	local size, mid = V(a[2] - a[1], 44, a[4] - a[3]), V((a[1] + a[2]) / 2, 18, (a[3] + a[4]) / 2)
	terrain:FillBlock(CFrame.new(mid), size, M.Air)
	terrain:FillBlock(CFrame.new(mid.X, -5.6, mid.Z), V(size.X, 6.4, size.Z), M.Ground)
	return stage("J_Ground", function(f)
		local tar = solid(f, V(a[2] - a[1], 4, a[4] - a[3]), at((a[1] + a[2]) / 2, -2.02, (a[3] + a[4]) / 2), rgb(172, 168, 164), M.Asphalt)
		tar.Name = "Asphalt"
		picture(tar, "GroundGrime", Enum.NormalId.Top, 64, 64, 0.3)
		-- the freeways' decks sit 0.9 over the street: a short ramp down off each
		wedge(f, V(a[2] - a[1], 0.9, 5), at((a[1] + a[2]) / 2, 0.45, a[3] + 2.5) * SOUTH, rgb(150, 148, 144))
		wedge(f, V(a[4] - a[3], 0.9, 5), at(a[1] + 2.5, 0.45, (a[3] + a[4]) / 2) * turn(-pi / 2), rgb(150, 148, 144))
		for i = 1, #J.X - 1 do
			for j = 1, #J.Z - 1 do
				local x0, x1, z0, z1 = blockOf(i, j)
				block(f, x0, x1, z0, z1)
				for x = x0 + 24, x1 - 20, 56 do
					if j > 1 then
						T.streetLamp(f, at(x, CURB, z0 + 1.6))
					end
					T.streetLamp(f, at(x, CURB, z1 - 1.6) * SOUTH)
				end
				if rng:NextNumber() < 0.7 then
					prop(f, "TrashPile", at(rng:NextNumber(x0 + 10, x1 - 10), CURB, z1 - 2.4) * turn(rng:NextNumber(-0.4, 0.4)), rng:NextNumber(0.8, 1.15))
				end
				litter(f, V(x1 - x0, 0.02, 3), at((x0 + x1) / 2, 0.05, z1 + 2.6))
				litter(f, V(3, 0.02, z1 - z0), at(x0 - 2.6, 0.05, (z0 + z1) / 2))
			end
		end
		for _, x in J.X do -- double yellow lines between the corners
			for j = 1, #J.Z - 1 do
				local z0, z1 = select(3, blockOf(1, j)), J.Z[j + 1] - HALF
				for _, o in { -0.4, 0.4 } do
					paint(f, V(0.35, 0.06, z1 - z0), at(x + o, 0.03, (z0 + z1) / 2), YELLOW)
				end
			end
		end
		for j = 2, #J.Z do
			local z = J.Z[j]
			for i = 1, #J.X - 1 do
				local x0, x1 = J.X[i] + HALF, J.X[i + 1] - HALF
				for _, o in { -0.4, 0.4 } do
					paint(f, V(x1 - x0, 0.06, 0.35), at((x0 + x1) / 2, 0.03, z + o), YELLOW)
				end
			end
			paint(f, V(J.X[1] - HALF - a[1], 0.06, 0.35), at((a[1] + J.X[1] - HALF) / 2, 0.03, z), YELLOW) -- on to R7
		end
		for _, x in J.X do -- crosswalks on Jade Row
			for _, s in { -1, 1 } do
				for c = -5, 5 do
					paint(f, V(7, 0.06, 1.4), at(x + s * (HALF + 4), 0.03, J.Z[J.ROW] + c * 3), WHITE, 0.35)
				end
			end
		end
		for j = 2, #J.Z - 1 do -- power lines along the side streets' back sidewalks
			local z = J.Z[j] + HALF + 1
			local tops = {}
			for x = J.X[1] + 10, J.X[#J.X] - 10, 70 do
				local c = at(x, CURB, z) * turn(pi / 2)
				T.powerPole(f, c)
				table.insert(tops, c * at(0, 29.2, 0))
			end
			for i = 1, #tops - 1 do
				for _, dx in { -3.4, 0, 3.4 } do
					T.wire(f, (tops[i] * at(dx, 0, 0)).Position, (tops[i + 1] * at(dx, 0, 0)).Position)
				end
			end
		end
		-- the south edge: the hill starts here, held back by a low wall
		local wall = solid(f, V(a[2] - a[1], 3, 1.2), at((a[1] + a[2]) / 2, 1.5, a[4] + 0.6), STONE, M.Concrete)
		picture(wall, "WallGrime", Enum.NormalId.Front, 20, 3, 0.25)
		for x = a[1] + 40, a[2] - 40, 90 do
			T.scrawl(f, at(x, 0, a[4] + 0.2), 30, 1)
		end
		-- bus stops on Jade Row
		for _, x in { 600, 880 } do
			T.busStop(f, at(x, CURB, J.Z[J.ROW] + HALF + 3))
		end
	end) .. " | old pieces taken away: " .. gone
end

-- The Jade Gate: over Jade Row where it comes in off R7 --------------------------------------------
function J.gate()
	return stage("J_Gate", function(f)
		local z = J.Z[J.ROW]
		local base = at(J.X[1] + HALF + 14, CURB, z) * turn(pi / 2) -- facing west, down the street toward R7
		local m = model(f, "JadeGate")
		local span = 46 -- post to post, over the street and both curbs
		for _, s in { -1, 1 } do
			local post = base * at(s * span / 2, 0, 0)
			solid(m, V(4.4, 3, 4.4), post * at(0, 1.5, 0), STONE, M.Granite)
			cyl(m, 26, 2.4, post * at(0, 16, 0), RED, M.Wood)
			for _, k in { -1, 1 } do -- the little side roofs
				solid(m, V(7, 0.8, 5), post * at(s * 0.5, 20 + k * 0.2, 0), JADE, M.Slate)
			end
			solid(m, V(2.8, 1.2, 2.8), post * at(0, 0.6 + 3, 0), GOLD, M.Metal)
			prop(m, "Bench", post * at(-s * 4, 0, 3) * turn(pi / 2 * s), 0.9, true) -- a stone lion would sit here
		end
		-- beams, the sign, the roof with its ends turned up
		solid(m, V(span + 6, 2.2, 2.6), base * at(0, 22, 0), RED, M.Wood)
		solid(m, V(span + 2, 1.6, 2.2), base * at(0, 26.4, 0), RED, M.Wood)
		for k = -2, 2 do
			deco(m, V(5.6, 2.6, 2.3), base * at(k * 8.6, 24.2, 0), k % 2 == 0 and JADE or GOLD, M.Wood)
		end
		local sign = solid(m, V(16, 5, 0.6), base * at(0, 24.2, -1.5), rgb(40, 60, 52), M.Wood)
		words(sign, "JADE ROW", GOLD, Enum.Font.Fondamento, Enum.NormalId.Front)
		local back = solid(m, V(16, 5, 0.6), base * at(0, 24.2, 1.5), rgb(40, 60, 52), M.Wood)
		words(back, "JADE ROW", GOLD, Enum.Font.Fondamento, Enum.NormalId.Back)
		solid(m, V(span + 12, 1, 8), base * at(0, 28, 0), JADE, M.Slate)
		solid(m, V(span + 4, 1.4, 5), base * at(0, 29, 0), JADE, M.Slate)
		solid(m, V(span - 2, 0.8, 1.2), base * at(0, 30, 0), GOLD, M.Metal) -- the ridge
		for _, s in { -1, 1 } do
			local tip = wedge(m, V(1, 2.2, 4), base * at(s * (span / 2 + 7), 28.9, 0) * turn(s * pi / 2), JADE, M.Slate)
			tip.CanCollide = false
		end
		for k = -3, 3 do -- lanterns hang under the beam
			lantern(f, (base * at(k * 6, 19.6, 0)).Position, k % 2 == 0)
		end
	end)
end

-- Along Jade Row: two-floor shop rows, the stacked mini-malls ---------------------------------------
local NAMES = {
	"PHO 88", "LUCKY STAR NOODLE", "JADE PALACE SEAFOOD", "KIM'S TOFU HOUSE", "BANH MI SAIGON", "GOLDEN PHOENIX BAKERY",
	"HERBS & TEA", "KARAOKE", "JEWELRY", "BOBA TIME", "THAI EXPRESS", "DIM SUM", "ACUPUNCTURE", "NAILS", "TRAVEL",
	"PHONE REPAIR", "BBQ HOUSE", "HAPPY DUMPLING", "VIDEO & DVD", "TAX & INSURANCE", "HAIR SALON", "DENTIST", "BEAUTY", "GIFT SHOP",
}
local function names(n)
	local out = {}
	for _ = 1, n do
		table.insert(out, NAMES[rng:NextInteger(1, #NAMES)])
	end
	return out
end

-- which way a block's front faces Jade Row: row 1 faces south, row 2 faces north
local function facing(j, x0, x1, z0, z1, back)
	if j == J.ROW - 1 then
		return function(x, d) return at(x, CURB, z1 - d) * SOUTH end
	end
	return function(x, d) return at(x, CURB, z0 + d) end
end

local function mall(f, i, j, title)
	local x0, x1, z0, z1 = blockOf(i, j)
	local cx = (x0 + x1) / 2
	local spot = facing(j, x0, x1, z0, z1)
	local m = model(f, "MiniMall")
	local low = place(m, "StripMall", spot(cx, 66), 0.88)
	Kit.reSign(low, rng, names(4))
	local high = place(m, "StripMall", spot(cx, 66) * at(0, 11.9, 0), 0.88)
	Kit.reSign(high, rng, names(4))
	for _, d in high:GetDescendants() do -- upstairs: no parking-lot light poles or ground clutter on the roof edge
		if d:IsA("BasePart") and d.Position.Y < 12.5 then
			d:Destroy()
		end
	end
	-- the walkway along the upper floor, its railing, the stairs at one end
	local front = spot(cx, 66) * at(0, 0, -22.4)
	solid(m, V(98, 0.6, 5.6), front * at(0, 11.6, -2.8), rgb(150, 146, 138), M.Concrete)
	solid(m, V(92, 0.3, 0.3), front * at(-3, 15, -5.4), rgb(60, 62, 64), M.Metal) -- the railing stops where the stairs come up
	solid(m, V(92, 0.2, 0.2), front * at(-3, 13.4, -5.4), rgb(60, 62, 64), M.Metal)
	for x = -48, 42, 6 do
		solid(m, V(0.3, 3.4, 0.3), front * at(x, 13.3, -5.4), rgb(60, 62, 64), M.Metal)
		if x % 12 == 0 then
			solid(m, V(0.6, 11.6, 0.6), front * at(x, 5.8, -5.2), rgb(150, 146, 138), M.Concrete) -- posts holding it up
		end
	end
	local stairs = front * at(46.5, 0, 0) -- at the east end, coming down off the walkway toward the lot
	for k = 0, 15 do
		solid(m, V(4.6, 0.4, 1.1), stairs * at(0, 0.36 + k * 0.72, -21.3 + k * 1.1), rgb(140, 136, 128), M.Concrete)
	end
	solid(m, V(0.2, 3, 20), stairs * at(2.4, 8, -12) * CFrame.Angles(math.atan(0.72 / 1.1), 0, 0), rgb(60, 62, 64), M.Metal)
	-- the lot in front, and its name on a pole sign
	local lotAt = spot(cx, 16)
	lot(f, x1 - x0 - 4, 28, lotAt, GRAVEL, M.Concrete).Material = M.Asphalt
	for k = -3, 3 do
		paint(f, V(0.35, 0.05, 13), lotAt * at(k * 12, 0.1, 0), WHITE)
	end
	local pole = spot(x0 + 8, 6)
	cyl(m, 18, 1, pole * at(0, 9, 0), rgb(70, 72, 74), M.Metal)
	local board = solid(m, V(14, 5, 1), pole * at(0, 19, 0), rgb(36, 40, 44), M.Metal)
	words(board, title, rgb(240, 214, 150), Enum.Font.Oswald, Enum.NormalId.Front)
	words(board, title, rgb(240, 214, 150), Enum.Font.Oswald, Enum.NormalId.Back)
	tag(board, "GlowSign")
	for k = 0, rng:NextInteger(1, 3) do
		T.car(f, lotAt * at(-30 + k * 24 + rng:NextNumber(-2, 2), 0, rng:NextNumber(-1, 1)) * turn(pi + rng:NextNumber(-0.05, 0.05)))
	end
	return m
end

function J.row()
	return stage("J_Row", function(f)
		for _, b in J.MALLS do
			mall(f, b[1], b[2], b[3])
			task.wait()
		end
		for _, b in J.ROWS do
			local x0, x1, z0, z1 = blockOf(b[1], b[2])
			local spot = facing(b[2], x0, x1, z0, z1)
			for k = 0, 1 do
				local row = place(f, "ShopRow", spot(x0 + 22 + k * 43, 14.5), 1)
				Kit.reSign(row, rng, names(4))
			end
			T.dumpster(f, spot(x1 - 10, 40) * turn(pi / 2))
		end
		-- lanterns across Jade Row, from one side's lamp line to the other, every half block
		local z = J.Z[J.ROW]
		for i = 1, #J.X - 1 do
			for _, x in { J.X[i] + 52, J.X[i] + 88 } do -- between the street lamps
				lanterns(f, V(x, 21, z - HALF - 2), V(x, 21, z + HALF + 2), 7)
				for _, s in { -1, 1 } do
					cyl(f, 21, 0.5, at(x, CURB, z + s * (HALF + 2)) * at(0, 10.2, 0), rgb(40, 40, 42), M.Metal)
				end
			end
		end
	end)
end

-- The night market: a lot full of stalls under strings of lanterns --------------------------------
local TARPS = { rgb(150, 44, 40), rgb(46, 80, 130), rgb(210, 200, 180), rgb(60, 110, 76), rgb(196, 150, 50) }
local WARES = { "Boxes", "Crate", "FruitCart", "ClothesRack", "Cart" }

local function stall(f, cf, food)
	local m = model(f, "Stall")
	local color = TARPS[rng:NextInteger(1, #TARPS)]
	for _, c in { { -3.8, -3.8 }, { 3.8, -3.8 }, { -3.8, 3.8 }, { 3.8, 3.8 } } do
		solid(m, V(0.3, 8, 0.3), cf * at(c[1], 4, c[2]), rgb(180, 180, 176), M.Metal)
	end
	local top = solid(m, V(8.4, 0.2, 8.4), cf * at(0, 8.1, 0), color, M.Fabric)
	top.CanCollide = false
	deco(m, V(8.4, 1.2, 0.1), cf * at(0, 7.4, -4.2), color, M.Fabric) -- the valance
	local table_ = solid(m, V(7, 0.3, 2.6), cf * at(0, 2.9, -2.6), rgb(200, 196, 186), M.SmoothPlastic)
	deco(m, V(7, 2.7, 0.1), cf * at(0, 1.4, -3.9), color:Lerp(WHITE, 0.3), M.Fabric) -- the cloth down the front
	if food then
		table_.Name = "Counter"
		table_:SetAttribute("Stock", food)
		tag(table_, "StockStall") -- Server.Stores sells from it
		solid(m, V(2, 1, 1.6), cf * at(-2, 3.55, -2.6), rgb(150, 150, 152), M.Metal) -- the hot plate
		solid(m, V(1.6, 0.9, 1.6), cf * at(1.6, 3.5, -2.4), rgb(220, 220, 214), M.SmoothPlastic)
		for k = 0, 2 do
			deco(m, V(0.6, 0.5, 0.6), cf * at(-2.6 + k * 0.6, 4.3, -2.6), rgb(150, 150, 150), M.Metal).Transparency = 0.6 -- steam
		end
	else
		for k = 0, 3 do
			deco(m, V(1.4, rng:NextNumber(0.4, 1.2), 1.2), cf * at(-2.4 + k * 1.6, 3.4, -2.6), TARPS[rng:NextInteger(1, #TARPS)], M.SmoothPlastic)
		end
		local ware = WARES[rng:NextInteger(1, #WARES)]
		if game.ServerStorage.CityAssets:FindFirstChild(ware) then
			prop(m, ware, cf * at(0, 0, 1.6) * turn(rng:NextNumber(-0.3, 0.3)), nil, true)
		end
	end
	lantern(m, (cf * at(0, 7.2, -4)).Position, rng:NextNumber() < 0.5) -- above head height at the counter
	return m
end

function J.market()
	return stage("J_Market", function(f)
		local x0, x1, z0, z1 = blockOf(J.MARKET[1], J.MARKET[2])
		local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
		lot(f, x1 - x0 - 2, z1 - z0 - 2, at(cx, CURB, cz), rgb(110, 108, 104), M.Asphalt)
		local sign = model(f, "MarketSign")
		local sc = at(cx, CURB, z0 + 3)
		for _, s in { -1, 1 } do
			cyl(sign, 14, 0.7, sc * at(s * 9, 7, 0), rgb(60, 60, 62), M.Metal)
		end
		local board = solid(sign, V(17, 3, 0.4), sc * at(0, 12.4, 0), RED, M.Wood)
		words(board, "NIGHT MARKET  FRI SAT SUN", GOLD, Enum.Font.Oswald, Enum.NormalId.Front)
		tag(board, "GlowSign")
		-- two lanes, each with a row of stalls on both sides facing in; two of them sell food
		for lane = 0, 1 do
			local z = z0 + 26 + lane * 42
			for k = 0, 5 do
				local x = x0 + 12 + k * 15.5
				local food = lane == 0 and (k == 1 or k == 4) and "NightMarket" or nil
				stall(f, at(x, CURB, z - 8) * SOUTH, food) -- faces the middle of the lane
				stall(f, at(x, CURB, z + 8), nil)
			end
			-- lanterns over the lane, pole to pole
			local poleA, poleB = V(x0 + 3, CURB, z), V(x1 - 3, CURB, z)
			for _, p in { poleA, poleB } do
				cyl(f, 16, 0.6, CFrame.new(p) * at(0, 8, 0), rgb(50, 50, 52), M.Metal)
			end
			lanterns(f, poleA + V(0, 15.8, 0), poleB + V(0, 15.8, 0), 12, 2)
		end
		-- tables and stools at the back where people eat
		for k = 0, 4 do
			local t = at(x0 + 14 + k * 18, CURB, z1 - 10)
			solid(f, V(5, 0.25, 2.6), t * at(0, 2.7, 0), rgb(196, 190, 176), M.SmoothPlastic)
			for _, s in { -1, 1 } do
				solid(f, V(4.6, 0.3, 1), t * at(0, 1.5, s * 2.2), rgb(46, 80, 130), M.SmoothPlastic)
			end
			deco(f, V(0.3, 2.6, 0.3), t * at(0, 1.3, 0), rgb(150, 150, 150), M.Metal)
		end
		T.dumpster(f, at(x1 - 8, CURB, z1 - 6) * turn(-pi / 2))
		T.trashCan(f, at(x0 + 6, CURB, z1 - 18))
	end)
end

-- Apartments: three blocks of them --------------------------------------------------------------
function J.towers()
	return stage("J_Towers", function(f)
		for _, b in J.TOWERS do
			local x0, x1, z0, z1 = blockOf(b[1], b[2])
			local cx = (x0 + x1) / 2
			place(f, "Apartments", at(cx, CURB, z0 + 27.4), 0.95, { Inside = true })
			lot(f, x1 - x0 - 2, 34, at(cx, CURB, z0 + 75), GRAVEL, M.Concrete)
			for k = 0, 4 do
				paint(f, V(0.35, 0.05, 14), at(x0 + 14 + k * 17, CURB + 0.1, z0 + 75), WHITE)
			end
			for k = 0, rng:NextInteger(1, 2) do
				T.car(f, at(x0 + 22 + k * 17, CURB, z0 + 75) * turn(pi + rng:NextNumber(-0.06, 0.06)))
			end
			T.dumpster(f, at(x1 - 8, CURB, z0 + 58) * turn(-pi / 2))
		end
	end)
end

-- Three shops in Jade Plaza open for real (Server.Shops): an owner, things to buy, protection to
-- pay. Run after J.row(); they go in workspace.Shops like The Flats' kit stores. Jade Plaza's
-- ground floor is a StripMall at 0.88, so its units are about 20 wide and 26 deep.
J.STORES = { -- which unit of Jade Plaza's ground floor, the shop's name and what's inside
	{ "Unit1", "Happy Dumpling", "Dumplings" },
	{ "Unit2", "Boba Time", "Boba" },
	{ "Unit3", "Lucky Star Market", "MiniMarket" },
}
function J.shops()
	local F = require(script.Parent.FlatsBuilder)
	local said = {}
	local low
	for _, mm in workspace.City.J_Row:GetChildren() do
		local m = mm.Name == "MiniMall" and mm:FindFirstChild("StripMall")
		if m and m:FindFirstChild("Mall") and m:FindFirstChild("Unit1") and math.abs(m:GetPivot().X - 700) < 2 and m:GetPivot().Y < 2 then
			low = m
		end
	end
	assert(low, "no Jade Plaza")
	local piv = low:GetPivot()
	for _, s in J.STORES do
		local unit = low[s[1]]
		local box = unit:GetBoundingBox()
		local front = piv * at(piv:PointToObjectSpace(box.Position).X, 0, -15.75 * 0.88)
		for _, p in unit:GetChildren() do -- the kit's furniture goes, ours comes in
			local z = p:IsA("BasePart") and piv:PointToObjectSpace(p.Position).Z
			if z and z > -14 * 0.88 and z < 14.8 * 0.88 and p.Position.Y < piv.Y + 11.4 * 0.88 then
				p:Destroy()
			end
		end
		table.insert(said, F.shop(workspace.Shops, unit, s[2], front, 26 * 0.88, { 2.6 * 0.88, 14.4 * 0.88, -8.2 * 0.88 }, s[3]))
		for _, board in unit:GetDescendants() do
			if board.Name == "ShopSign" then
				local label = board:FindFirstChildWhichIsA("TextLabel", true)
				if label then
					label.Text = s[2]:upper()
				end
			end
		end
	end
	return table.concat(said, "; ")
end

function J.all()
	local out = {}
	for _, step in { J.ground, J.gate, J.row, J.market, J.towers, J.shops } do
		local ok, r = pcall(step)
		table.insert(out, tostring(r))
		if not ok then
			break
		end
		task.wait()
	end
	return table.concat(out, "\n")
end

return J
