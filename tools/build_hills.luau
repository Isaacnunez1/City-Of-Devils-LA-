--[[
	HillsBuilder: The Hills (docs/MAP.md, step 9), the ridge between The Flats and Downtown. Only runs
	in Studio, after CityBuilder (B.hills, B.hillSign) and WorldBuilder (W.roads):
	  require(ServerStorage.HillsBuilder).all()   then CityBuilder.streaming()
	Cresta Rd leaves Sereno St at x 341, goes under D1 South between two piers, climbs the front of the
	hills in switchbacks east of the LOS DIABLOS sign, and runs west along the ridge to Diablo Point, a
	lookout over the whole city. The road follows the ground as closely as its grade allows: where it's
	lower the hill is cut away, where it's higher the ground is filled in under it (terrain only, so
	running H.road() again carves the same cut). The mansions stand on pads off the ridge road,
	their backs to the view, cantilevered over the slope on concrete columns.
	Same rules as CityBuilder: every "cf" is on the ground, fronts face -Z.
]]

local CollectionService = game:GetService("CollectionService")
local B = require(script.Parent.CityBuilder)
local T = B.tools
local solid, deco, cyl, words, at, turn, prop, model, stage, tag = T.solid, T.deco, T.cyl, T.words, T.at, T.turn, T.prop, T.model, T.stage, T.tag
local V, rgb, M, pi = Vector3.new, Color3.fromRGB, Enum.Material, math.pi
local ASPHALT, YELLOW, WHITE, STEEL, DARK = rgb(58, 58, 60), rgb(206, 166, 52), rgb(220, 218, 210), rgb(150, 152, 150), rgb(30, 30, 32)
local rng = Random.new(9090)

local H = {}
H.WIDE = 20 -- two lanes
H.GRADE = 0.16 -- steepest the road gets (1 up for 6 along): a hills road, steep on purpose
-- Cresta Rd, from Sereno St's north curb up to Diablo Point (x, z). Rounded off by H.line().
H.ROUTE = {
	{ 341, -372 }, { 341, -450 }, { 330, -478 }, { 305, -490 }, -- under D1 South between its piers at x 305 and 377
	-- up the gully east of the peak in five legs (R7's deck starts at x 391, the peak is at x 250)
	{ 290, -500 }, { 290, -522 }, { 305, -532 }, { 355, -538 },
	{ 370, -550 }, { 370, -572 }, { 355, -582 }, { 305, -588 },
	{ 290, -600 }, { 290, -622 }, { 305, -632 }, { 355, -638 },
	{ 370, -650 }, { 370, -672 }, { 355, -682 }, { 305, -690 },
	{ 285, -708 }, { 268, -735 }, -- round the back of the peak
	{ 200, -746 }, { 120, -732 }, { 40, -722 }, { -60, -716 }, { -160, -708 }, { -260, -704 }, { -370, -700 }, { -430, -692 }, -- along the ridge
}
H.POINT = V(-462, 0, -690) -- Diablo Point: the turnaround at the end
H.SIGN = { -210, 210, -600, -480 } -- keep away from the letters: x from / to, z from / to
-- where along the ridge the mansions stand (x) and which side of the road (1 = south; -1 = north). The
-- road runs just behind the crest, so the south side is the hill itself: they all stand on the north side,
-- their glass looking out over Downtown's towers.
H.MANSIONS = { { 150, -1 }, { 60, -1 }, { -30, -1 }, { -130, -1 }, { -220, -1 }, { -320, -1 } }

local only = RaycastParams.new()
only.FilterType = Enum.RaycastFilterType.Include
only.FilterDescendantsInstances = { workspace.Terrain }
local function ground(x, z)
	local r = workspace:Raycast(V(x, 600, z), V(0, -900, 0), only)
	return r and r.Position.Y or 0
end
local function nearSign(cf, size) -- would this box of terrain reach the letters' shelf?
	local s = H.SIGN
	for _, c in { V(-1, 0, -1), V(1, 0, -1), V(-1, 0, 1), V(1, 0, 1) } do
		local p = cf * (size / 2 * c)
		if p.X > s[1] - 6 and p.X < s[2] + 6 and p.Z > s[3] - 6 and p.Z < s[4] + 6 then
			return true
		end
	end
	return false
end

-- The road as points every 4 studs: rounded corners (Chaikin), then the height it runs at. route = any
-- list of { x, z } (Cresta Rd when left out); o.y0 = the height of its first point, o.level = how many points
-- stay at that height (Cresta Rd: level under the freeway; HeightsBuilder: across Diablo Point).
function H.line(route, o)
	o = o or { y0 = 0.6, level = 20 }
	local pts = {}
	for _, p in route or H.ROUTE do
		table.insert(pts, V(p[1], 0, p[2]))
	end
	for _ = 1, 4 do -- round the corners, keep both ends
		local out = { pts[1] }
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			if i > 1 then
				table.insert(out, a:Lerp(b, 0.25))
			end
			if i < #pts - 1 then
				table.insert(out, a:Lerp(b, 0.75))
			end
		end
		table.insert(out, pts[#pts])
		pts = out
	end
	local line, carry = { pts[1] }, 0 -- even steps of 4
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local len = (b - a).Magnitude
		local s = 4 - carry
		while s <= len do
			table.insert(line, a:Lerp(b, s / len))
			s += 4
		end
		carry = len - (s - 4)
	end
	-- heights: as close to the ground as the grade allows, level for the first 80 studs (under the freeway)
	local ys = {}
	for i, p in line do
		ys[i] = ground(p.X, p.Z)
	end
	ys[1] = o.y0 or ys[1]
	local level = o.level or 1
	local step = H.GRADE * 4
	for i = 2, #line do
		ys[i] = i <= level and ys[1] or math.clamp(ys[i], ys[i - 1] - step, ys[i - 1] + step)
	end
	for i = #line - 1, level + 1, -1 do -- and the other way, so no stretch is steeper than the grade
		ys[i] = math.clamp(ys[i], ys[i + 1] - step, ys[i + 1] + step)
	end
	for _ = 1, 3 do -- smooth the bumps out
		local s = table.clone(ys)
		for i = level + 2, #line - 2 do
			s[i] = (ys[i - 2] + ys[i - 1] + ys[i] + ys[i + 1] + ys[i + 2]) / 5
		end
		ys = s
	end
	for i, p in line do
		line[i] = V(p.X, ys[i], p.Z)
	end
	return line
end

-- The frame of the road at point i: on the road's surface, -Z along the road (uphill or down).
local function frameAt(line, i)
	local a, b = line[math.max(1, i - 1)], line[math.min(#line, i + 1)]
	local flat = (b - a) * V(1, 0, 1)
	return CFrame.lookAt(line[i], line[i] + flat.Unit)
end

-- The terrain: a cut where the road is lower than the hill (wider the higher it goes), banks of dirt
-- where it's higher. Terrain shows about SHOWS studs above where it's written (WorldBuilder) and
-- rounds itself off on a slope, so nothing is written closer than 3 studs under the road's surface.
local SHOWS = 2
local function shape(line, from)
	from = from or 18
	local terrain = workspace.Terrain
	local W = H.WIDE
	local grounds = {}
	for i, p in line do -- first the cuts, all of them
		local f = frameAt(line, i)
		local g = ground(p.X, p.Z)
		grounds[i] = g
		if i > from then
			for k = 0, 9 do -- in steps (a V, like a real road cut), from under the road up
				local y = k == 0 and p.Y - SHOWS - 3 or p.Y + k * 6
				if y > g + 8 then
					break
				end
				local tall = k == 0 and SHOWS + 9 or 6
				local box, size = f * at(0, y - p.Y + tall / 2, 0), V(W + 10 + k * 12, tall, 6)
				if nearSign(box, size) then
					break
				end
				terrain:FillBlock(box, size, M.Air)
			end
		end
		if i % 40 == 0 then
			task.wait()
		end
	end
	for i, p in line do -- then the banks, so no cut takes them away again
		local f = frameAt(line, i)
		local g = grounds[i]
		if i > from then
			for k = 0, 8 do -- the bank under it
				local top = p.Y - SHOWS - 3 - k * 5
				if top < g - 6 then
					break
				end
				terrain:FillBlock(f * at(0, top - p.Y - 2.5, 0), V(W + 6 + k * 10, 5, 6), M.Ground)
			end
		end
		if i % 40 == 0 then
			task.wait()
		end
	end
end

local function railing(f, a, b, y)
	local mid, len = (a + b) / 2, (b - a).Magnitude
	local c = CFrame.lookAt(mid, b)
	solid(f, V(0.3, 1.4, len + 0.4), c * at(0, y, 0), STEEL, M.DiamondPlate) -- solid: it keeps cars on the road
	deco(f, V(0.4, y, 0.4), CFrame.new(a) * at(0, y / 2, 0), rgb(120, 100, 80), M.Wood)
end

-- Where each mansion's gate is on the road: the point on the ridge stretch nearest its x.
local function gateAt(line, x)
	local i, far = 2, math.huge
	for k = 2, #line - 1 do -- the ridge stretch only: west of the last hairpin
		local p = line[k]
		if p.Z < -695 and math.abs(p.X - x) < far and k > #line / 2 then
			i, far = k, math.abs(p.X - x)
		end
	end
	return i
end

-- The road's parts: asphalt, the double yellow, the white edges, guard rails, lamps.
local function pave(f, line)
	local W = H.WIDE
	local lamps = 0
	local gates = {} -- no rail across a mansion's drive (going west, +X is north)
	for _, spot in H.MANSIONS do
		gates[gateAt(line, spot[1])] = -spot[2]
	end
	local function atGate(i, s)
		for g, side in gates do
			if side == s and math.abs(i - g) <= 3 then
				return true
			end
		end
		return false
	end
	for i = 1, #line - 1 do -- the asphalt every 4 studs, long enough to close the gaps in the bends
		local a, b = line[i], line[i + 1]
		local mid, len = (a + b) / 2, (b - a).Magnitude
		local c = CFrame.lookAt(mid, b) -- pitched with the road
		solid(f, V(W, 1.2, len + 3), c * at(0, -0.6, 0), ASPHALT, M.Asphalt)
		for _, x in { -0.25, 0.25 } do
			deco(f, V(0.22, 0.05, len + 0.3), c * at(x, 0.02, 0), YELLOW, M.SmoothPlastic)
		end
		for _, x in { -W / 2 + 0.8, W / 2 - 0.8 } do
			deco(f, V(0.3, 0.05, len + 0.6), c * at(x, 0.02, 0), WHITE, M.SmoothPlastic)
		end
	end
	for i = 1, #line - 2, 2 do
		local a, b = line[i], line[i + 2]
		local len = (b - a).Magnitude
		if i > 24 then -- rails on both sides past the freeway
			for _, s in { -1, 1 } do
				if atGate(i, s) or atGate(i + 2, s) then
					continue
				end
				local ea = frameAt(line, i) * at(s * (W / 2 + 1), 0, 0)
				local eb = frameAt(line, i + 2) * at(s * (W / 2 + 1), 0, 0)
				railing(f, ea.Position, eb.Position, 2.2)
			end
		end
		lamps += len
		if lamps > 90 and i > 30 then -- a lamp on the uphill side now and then
			lamps = 0
			local fr = frameAt(line, i)
			local left, right = fr * at(-W / 2 - 3, 0, 0), fr * at(W / 2 + 3, 0, 0)
			local side = ground(left.X, left.Z) > ground(right.X, right.Z) and left or right
			local toRoad = CFrame.lookAt(side.Position, fr.Position * V(1, 0, 1) + V(0, side.Y, 0))
			T.streetLamp(f, toRoad)
		end
	end
	-- the street sign at the bottom
	local foot = frameAt(line, 6) * at(W / 2 + 2, 0, 0)
	cyl(f, 10, 0.3, foot * at(0, 5, 0), STEEL, M.Metal)
	local sign = deco(f, V(7, 1.4, 0.15), foot * at(0, 9.6, 0) * turn(pi / 2), rgb(30, 90, 60), M.SmoothPlastic)
	words(sign, "CRESTA RD", WHITE, Enum.Font.Oswald, Enum.NormalId.Front)
	words(sign, "CRESTA RD", WHITE, Enum.Font.Oswald, Enum.NormalId.Back)
end

-- Sereno St's fence: a gap where Cresta Rd starts.
local function gate()
	local box, size = CFrame.new(341, 5, -377), V(H.WIDE + 4, 14, 10)
	for _, p in workspace:GetPartBoundsInBox(box, size) do
		if p:IsDescendantOf(workspace.City.N_SerenoSt) and p.Parent.Name == "Fence" then
			local o = p.CFrame:PointToObjectSpace(box.Position)
			local long = p.Size.Z >= p.Size.X and "Z" or "X"
			local half, along = p.Size[long] / 2, o[long]
			local g = size.X / 2
			for _, piece in { { -half, along - g }, { along + g, half } } do
				local from, to = piece[1], piece[2]
				if to - from > 0.5 then
					local q = p:Clone()
					local s = q.Size
					q.Size = long == "Z" and V(s.X, s.Y, to - from) or V(to - from, s.Y, s.Z)
					q.CFrame = p.CFrame * (long == "Z" and at(0, 0, (from + to) / 2) or at((from + to) / 2, 0, 0))
					q.Parent = p.Parent
				end
			end
			p:Destroy()
		end
	end
end

function H.road()
	local line = H.line()
	H.last = line
	gate()
	shape(line)
	return stage("H_Road", function(f)
		pave(f, line)
		-- Diablo Point: a round lot at the end, a low wall, benches, the city below
		local e = line[#line]
		local cf = CFrame.new(H.POINT.X, e.Y, H.POINT.Z)
		workspace.Terrain:FillBlock(cf * at(0, -10, 0), V(64, 18, 64), M.Ground)
		workspace.Terrain:FillBlock(cf * at(0, 20, 0), V(64, 40, 64), M.Air)
		local lot = solid(f, V(50, 1.2, 50), cf * at(0, -0.6, 0), ASPHALT, M.Asphalt)
		lot.Shape = Enum.PartType.Cylinder
		lot.Size, lot.CFrame = V(1.2, 50, 50), cf * at(0, -0.6, 0) * CFrame.Angles(0, 0, pi / 2)
		for k = 0, 17 do -- the wall round the edge, open toward the road
			local t = k / 18 * 2 * pi
			local d = V(math.cos(t), 0, math.sin(t))
			if d.X < 0.7 then
				solid(f, V(9, 2.6, 1.2), CFrame.lookAt(cf.Position + d * 25 + V(0, 1.3, 0), cf.Position + V(0, 1.3, 0)), rgb(150, 140, 124), M.Cobblestone)
			end
		end
		for _, t in { 0.7, 1.4, 2.1 } do
			local d = V(-math.cos(t), 0, math.sin(t))
			T.bench(f, CFrame.lookAt(cf.Position + d * 21, cf.Position + d * 30))
		end
		T.trashCan(f, cf * at(-10, 0, 20))
		local plaque = deco(f, V(6, 3, 0.4), cf * at(-6, 1.8, 23.6) * turn(pi), rgb(70, 60, 44), M.Metal)
		words(plaque, "DIABLO POINT", rgb(210, 190, 130), Enum.Font.Fondamento, Enum.NormalId.Front)
	end)
end

-- A house on the hill: glass, white stucco, flat roofs, a pool off the back, a wall and a gate on the
-- road. cf = on the pad at the gate, facing the road (-Z), the view behind (+Z).
local STUCCO = { rgb(226, 222, 212), rgb(206, 198, 184), rgb(188, 184, 178), rgb(214, 204, 190) }
local function mansion(f, cf, r)
	local m = model(f, "Mansion")
	local tone = STUCCO[r:NextInteger(1, #STUCCO)]
	local W, D = 64, 70
	solid(m, V(W, 1, D), cf * at(0, -0.5, D / 2), rgb(170, 166, 158), M.Concrete) -- the pad
	-- the wall along the road and the gate
	for _, s in { -1, 1 } do
		solid(m, V(W / 2 - 8, 7, 1), cf * at(s * (W / 4 + 4), 3.5, 0.5), tone, M.Plaster)
	end
	local g = model(m, "Gate")
	for k = 0, 11 do
		deco(g, V(0.2, 6.6, 0.2), cf * at(-7.3 + k * 1.33, 3.3, 0.5), DARK, M.Metal)
	end
	solid(g, V(16, 0.3, 0.4), cf * at(0, 6.4, 0.5), DARK, M.Metal)
	solid(g, V(16, 6.6, 0.2), cf * at(0, 3.3, 0.5), DARK, M.Metal).Transparency = 1
	-- the house: a long low box, a second floor turned across it, glass at the back
	local low = solid(m, V(W - 10, 11, 26), cf * at(0, 5.5, 30), tone, M.Plaster)
	local up = solid(m, V(30, 10, 34), cf * at(r:NextNumber(-8, 8), 16, 34), tone, M.Plaster)
	for _, b in { low, up } do
		local bs = b.Size
		local back = b.CFrame * at(0, 0, bs.Z / 2 + 0.15)
		local glass = deco(m, V(bs.X - 4, bs.Y - 3, 0.3), back * at(0, 0.5, 0), rgb(40, 50, 58), M.Glass)
		glass.Transparency = 0.15
		local lit = deco(m, V(bs.X - 5, bs.Y - 4, 0.2), back * at(0, 0.5, -0.3), rgb(36, 36, 38), M.SmoothPlastic)
		tag(lit, "NightWindow")
		for x = -bs.X / 2 + 2, bs.X / 2 - 2, 6 do -- the frames
			deco(m, V(0.3, bs.Y - 3, 0.45), back * at(x, 0.5, 0.05), DARK, M.Metal)
		end
		solid(m, V(bs.X + 2, 0.8, bs.Z + 2), b.CFrame * at(0, bs.Y / 2 + 0.4, 0), rgb(60, 60, 62), M.Concrete) -- the roof
	end
	-- the front door, the garage
	deco(m, V(4, 8, 0.3), cf * at(-6, 4, 16.9), rgb(90, 64, 44), M.Wood)
	deco(m, V(14, 8, 0.3), cf * at(14, 4, 16.9), rgb(120, 120, 118), M.Metal)
	deco(m, V(16, 0.08, 16), cf * at(14, 0.04, 8.5), rgb(150, 146, 140), M.Concrete) -- the drive
	-- the deck out back, over the slope, and the pool
	solid(m, V(W, 1, 18), cf * at(0, -0.5, D + 9), rgb(130, 104, 80), M.WoodPlanks)
	local pool = deco(m, V(30, 0.4, 10), cf * at(-6, 0.2, D + 9), rgb(70, 150, 170), M.Glass)
	pool.Transparency = 0.25
	deco(m, V(31, 0.5, 11), cf * at(-6, -0.1, D + 9), rgb(220, 220, 214), M.Concrete)
	for _, x in { -W / 2 + 0.3, W / 2 - 0.3 } do -- glass rail round the deck
		deco(m, V(0.2, 3.4, 18), cf * at(x, 1.7, D + 9), rgb(170, 190, 196), M.Glass).Transparency = 0.6
	end
	deco(m, V(W, 3.4, 0.2), cf * at(0, 1.7, D + 18), rgb(170, 190, 196), M.Glass).Transparency = 0.6
	-- concrete columns down to the ground under the back half
	for _, x in { -W / 2 + 3, 0, W / 2 - 3 } do
		for _, z in { D * 0.6, D, D + 16 } do
			local p = cf * at(x, 0, z)
			local gy = ground(p.X, p.Z)
			local h = p.Y - gy + 4
			if h > 2 then
				solid(m, V(2.4, h, 2.4), CFrame.new(p.X, p.Y - 1 - h / 2 + 1, p.Z), rgb(150, 146, 138), M.Concrete)
			end
		end
	end
	for _, x in { -W / 2 + 4, W / 2 - 4 } do
		T.palm(m, cf * at(x, 0, 6), r:NextNumber(22, 34))
	end
	-- something nice in the drive (scenery)
	local car = Instance.new("Model")
	car.Name = "CurbCar"
	prop(car, r:NextNumber() < 0.5 and "Car7" or "Car8", cf * at(14, 0, 10) * turn(pi), nil, true)
	car.Parent = m
	return m
end

function H.mansions()
	local line = H.last or H.line()
	local r = Random.new(4411)
	return stage("H_Mansions", function(f)
		local n = 0
		for _, spot in H.MANSIONS do
			local fr = frameAt(line, gateAt(line, spot[1]))
			local s = spot[2]
			-- face the road: the gate 4 studs off the curb
			local gatePos = fr * at(-s * (H.WIDE / 2 + 5), 0, 0) -- going west, +X is north
			local look = (fr.Position - gatePos.Position) * V(1, 0, 1)
			local cf = CFrame.lookAt(gatePos.Position + V(0, 0.4, 0), gatePos.Position + V(0, 0.4, 0) + look.Unit)
			-- flatten the front half of the pad, open the air above all of it (as high as the hill goes there)
			workspace.Terrain:FillBlock(cf * at(0, 60, 50), V(70, 120, 100), M.Air)
			workspace.Terrain:FillBlock(cf * at(0, -6, 22), V(68, 12, 44), M.Ground)
			mansion(f, cf, r)
			n += 1
			task.wait()
		end
	end) .. " | " .. #H.MANSIONS .. " mansions"
end

-- Wild Diablo Thorn (Server.Wild): bushes in patches on the open slopes, away from the road, the sign,
-- the mansions and the lookout. Each is an invisible base part tagged WildThorn on the ground; the server
-- puts the bush on it. Picking them is a crime, so they're where people can see you, but not on the road.
H.THORN = { -880, 680, -860, -440 } -- x from / to, z from / to
H.PATCHES = 14
function H.thorn()
	local line = {} -- the road as it was built (H.line() would read the ground as it is now)
	for _, p in workspace.City.H_Road:GetChildren() do
		if p:IsA("BasePart") and p.Material == M.Asphalt then
			table.insert(line, p.Position)
		end
	end
	local r = Random.new(5150)
	local anyHit = RaycastParams.new()
	anyHit.FilterType = Enum.RaycastFilterType.Exclude
	anyHit.FilterDescendantsInstances = {}
	local gates = {}
	for _, name in { "H_Mansions", "CH_Villas" } do
		for _, m in workspace.City:FindFirstChild(name) and workspace.City[name]:GetChildren() or {} do
			if m.Name == "Mansion" or m.Name == "Villa" then
				table.insert(gates, m:GetBoundingBox().Position)
			end
		end
	end
	local function okAt(x, z)
		local s = H.SIGN
		if x > s[1] - 20 and x < s[2] + 20 and z > s[3] - 20 and z < s[4] + 20 then
			return nil
		end
		local here = V(x, 0, z)
		if (here - H.POINT * V(1, 0, 1)).Magnitude < 60 then
			return nil
		end
		for _, g in gates do
			if (here - g * V(1, 0, 1)).Magnitude < 62 then
				return nil
			end
		end
		for i = 1, #line do
			if (here - line[i] * V(1, 0, 1)).Magnitude < 18 then
				return nil
			end
		end
		local hit = workspace:Raycast(V(x, 700, z), V(0, -1000, 0), anyHit)
		if not hit or hit.Instance ~= workspace.Terrain or hit.Normal.Y < 0.75 then
			return nil -- under something, or too steep to stand on
		end
		if hit.Material == Enum.Material.Water or hit.Position.Y < 4 then
			return nil
		end
		return hit
	end
	return stage("H_Thorn", function(f)
		local made, tries = 0, 0
		while made < H.PATCHES * 3 and tries < 4000 do
			tries += 1
			local cx = r:NextNumber(H.THORN[1], H.THORN[2])
			local cz = r:NextNumber(H.THORN[3], H.THORN[4])
			if okAt(cx, cz) then
				local n = r:NextInteger(2, 4)
				for _ = 1, n do
					local a, d = r:NextNumber(0, 2 * pi), r:NextNumber(2, 9)
					local x, z = cx + math.cos(a) * d, cz + math.sin(a) * d
					local hit = okAt(x, z)
					if hit then
						local p = solid(f, V(1.5, 0.4, 1.5), CFrame.new(hit.Position + V(0, 0.2, 0)), DARK, M.Ground)
						p.Name = "WildThorn"
						p.Transparency, p.CanCollide, p.CanTouch = 1, false, false
						p:SetAttribute("Scale", r:NextNumber(0.8, 1.15))
						p:SetAttribute("Turn", r:NextNumber(0, 2 * pi))
						tag(p, "WildThorn")
						made += 1
					end
				end
			end
		end
	end) .. " | wild thorn"
end

-- for HeightsBuilder: the same road work on its own streets
H.frameAt, H.shape, H.ground, H.railing = frameAt, shape, ground, railing

function H.all()
	local out = {}
	for _, step in { H.road, H.mansions, H.thorn } do
		local ok, r = pcall(step)
		table.insert(out, tostring(r))
		if not ok then
			break
		end
		task.wait()
	end
	return table.concat(out, "\n")
end

return H
