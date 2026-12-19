--[[
	Ways: every road in the city as lines, and the way along them from one place to another.
	Ways.route(from, to, driving) gives a list of points (x, z) that follows the streets; the Maps app
	and the trail on the ground (Client.Guide, Client.Trail) both draw it.
	A new street: add a line to LINES. Two streets that cross are joined by themselves; a freeway only
	joins what its `to` list names (it runs over everything else). tools/check_ways.luau drives every
	line and says where something stands in the way.
]]

local Ways = {}

-- { name, { x, z }, { x, z }, ... }. fwy = a freeway: you don't walk along it, cars like it.
-- high = it runs above the ground, so you can't step onto it from below. to = what it joins.
-- round = its corners are curves this wide (the same as rounded() in tools/build_world.luau).
local LINES = {
	-- The Flats, Kingsdale, Barrio Ceniza, La Línea: north and south
	{ "Zanja St", { -910, -354 }, { -910, 210 } },
	{ "Polvo St", { -770, -354 }, { -770, 350 } },
	{ "Cerco Ave", { -630, -354 }, { -630, 210 } }, -- (the ramp up to B6 cuts it in two)
	{ "Cerco Ave S", { -630, 280 }, { -630, 350 } },
	{ "Alambre St", { -490, -354 }, { -490, 350 } },
	{ "Kingsdale Ave", { -350, -354 }, { -350, 350 } },
	{ "Rust St", { -210, -354 }, { -210, 350 } },
	{ "Flats Ave", { -70, -354 }, { -70, 350 } },
	{ "Diablo Ave", { 70, -354 }, { 70, 350 } },
	{ "Palmera Blvd", { 210, -354 }, { 210, 350 } },
	{ "Mesquite Ave", { 490, -350 }, { 490, 350 } },
	{ "Agave St", { 630, -350 }, { 630, 468 } },
	{ "Ocotillo St", { 770, -350 }, { 770, 468 } },
	{ "Yucca Ave", { 910, -350 }, { 910, 468 } },
	{ "Sotol St", { 1050, -350 }, { 1050, 468 } },
	{ "Creosote Ave", { 1190, 70 }, { 1190, 468 } },
	{ "Nopal St", { 1330, 70 }, { 1330, 350 } },
	-- east and west
	{ "Sereno St", { -910, -354 }, { 350, -354 }, { 490, -350 }, { 1050, -350 } },
	{ "Calle Ceniza", { -910, -210 }, { 1050, -210 } },
	{ "Ash St", { -910, -70 }, { 1050, -70 } },
	{ "7th St", { -910, 70 }, { 1330, 70 } },
	{ "Mission Rd", { -910, 210 }, { 1330, 210 } },
	{ "Frontera St", { -770, 350 }, { 1330, 350 } },
	-- Downtown
	{ "Ledger St", { -490, -1330 }, { -490, -900 } },
	{ "Kingsdale Ave N", { -350, -1330 }, { -350, -900 } },
	{ "Rust St N", { -210, -1330 }, { -210, -900 } },
	{ "Flats Ave N", { -70, -1330 }, { -70, -900 } },
	{ "Diablo Ave N", { 70, -1330 }, { 70, -900 } },
	{ "Palmera Blvd N", { 210, -1330 }, { 210, -900 } },
	{ "Riverside Dr", { 350, -1330 }, { 350, -900 } },
	{ "Summit St", { -490, -1330 }, { 350, -1330 } },
	{ "Mercantile St", { -900, -1190 }, { 1050, -1190 } }, -- Depot St, Downtown, R7, Jade Row
	{ "Civic Blvd", { -490, -1050 }, { 1050, -1050 } }, -- and Lantern St
	-- Jade Row and the road down to Barrio Ceniza
	{ "Hill St", { 490, -910 }, { 1050, -910 } },
	{ "Lotus St", { 490, -1340 }, { 490, -910 } },
	{ "Pearl Ave", { 630, -1340 }, { 630, -910 } },
	{ "Bamboo St", { 770, -1340 }, { 770, -910 } },
	{ "Orchid Ave", { 910, -1340 }, { 910, -910 } },
	{ "Ginger St", { 1050, -1190 }, { 1050, -350 } },
	-- the Industrial Belt
	{ "Seawall Rd", { -1330, -1330 }, { -1330, -490 } },
	{ "Foundry Ave", { -1190, -1330 }, { -1190, -900 } },
	{ "Channel Rd", { -1058, -1330 }, { -1058, -490 } },
	{ "Smelter St", { -1330, -1330 }, { -1058, -1330 } },
	{ "Boxcar St", { -1330, -1190 }, { -1058, -1190 } },
	{ "Tallow St", { -1330, -1050 }, { -1058, -1050 } },
	{ "Rivet St", { -1330, -770 }, { -1058, -770 } },
	{ "Cinder St", { -1330, -630 }, { -1058, -630 } },
	{ "Gantry St", { -1330, -490 }, { -1058, -490 } },
	-- up the hill
	{ "Cresta Rd", { 341, -354 }, { 341, -450 }, { 330, -478 }, { 305, -490 }, { 290, -500 }, { 290, -522 }, { 305, -532 }, { 355, -538 }, { 370, -550 }, { 370, -572 }, { 355, -582 }, { 305, -588 }, { 290, -600 }, { 290, -622 }, { 305, -632 }, { 355, -638 }, { 370, -650 }, { 370, -672 }, { 355, -682 }, { 305, -690 }, { 285, -708 }, { 268, -735 }, { 200, -746 }, { 120, -732 }, { 40, -722 }, { -60, -716 }, { -160, -708 }, { -260, -704 }, { -370, -700 }, { -430, -692 }, { -462, -692 },
		{ -530, -695 }, { -600, -686 }, { -680, -676 }, { -760, -677 }, { -830, -684 }, { -872, -700 }, { -890, -728 }, { -882, -760 }, { -852, -784 }, { -780, -794 }, { -690, -797 }, { -600, -798 }, { -500, -798 }, high = true, to = { "Sereno St" } },
	-- freeways
	{ "D1", { -1440, -900 }, { 420, -900 }, fwy = true, to = { "Seawall Rd", "Foundry Ave", "Channel Rd", "Ledger St", "Kingsdale Ave N", "Rust St N", "Flats Ave N", "Diablo Ave N", "Palmera Blvd N", "Riverside Dr", "P4", "D1 South", "R7 North" } },
	{ "R7 North", { 420, -1340 }, { 420, -900 }, fwy = true, to = { "Mercantile St", "Civic Blvd", "C3", "R7" } },
	{ "R7", { 420, -900 }, { 420, 350 }, fwy = true, high = true, to = { "D1 South", "Hwy 66" } },
	{ "D1 South", { -560, -900 }, { -560, -500 }, { -480, -420 }, { 420, -420 }, round = 210, fwy = true, high = true, to = { "Sereno West", "Sereno East" } },
	{ "Sereno West", { -280, -354 }, { -280, -420 }, to = { "Sereno St" }, high = true },
	{ "Sereno East", { -100, -354 }, { -100, -420 }, to = { "Sereno St" }, high = true },
	{ "P4", { -1190, -900 }, { -1190, -455 }, { -1085, -380 }, { -1085, 280 }, { -420, 280 }, round = 210, fwy = true, high = true, to = { "Rivet St", "Cinder St", "Gantry St", "B6 Ramp", "Terminal 4" } },
	{ "B6 Ramp", { -350, 236 }, { -690, 236 }, { -760, 254 }, { -800, 280 }, high = true, to = { "Kingsdale Ave" } },
	{ "Terminal 4", { -1030, 165 }, { -1327, 180 }, { -1327, 340 } },
	{ "C3", { 420, -1340 }, { 1050, -1340 }, { 1250, -1180 }, { 1816, -1120 }, round = 210, fwy = true, to = { "Lotus St", "Pearl Ave", "Bamboo St", "Orchid Ave", "Back road" } },
	{ "Hwy 66", { 420, 350 }, { 420, 468 }, { 1440, 468 }, { 1440, -40 }, { 1816, -110 }, round = 210, fwy = true, to = { "Agave St", "Ocotillo St", "Yucca Ave", "Sotol St", "Creosote Ave", "Checkpoint" } },
	{ "Checkpoint", { 910, 468 }, { 910, 800 } },
	{ "Back road", { 1500, -1153 }, { 1560, -990 }, { 1720, -880 }, { 1600, -720 }, { 1380, -660 }, { 1300, -520 }, { 1480, -430 }, { 1700, -400 }, { 1640, -260 }, { 1690, -150 }, { 1700, 40 }, { 1600, 160 }, { 1560, 300 }, { 1700, 360 }, { 1700, 470 }, { 1700, 640 }, { 1640, 712 }, round = 70, to = {} },
}
Ways.LINES = LINES

for _, line in LINES do -- corners into curves
	if line.round then
		local pts = {}
		for i = 2, #line do
			pts[i - 1] = Vector2.new(line[i][1], line[i][2])
		end
		local new = { line[1], line[2] }
		for i = 2, #pts - 1 do
			local a, b, c = pts[i - 1], pts[i], pts[i + 1]
			local d1, d2 = (b - a).Unit, (c - b).Unit
			local bend = math.acos(math.clamp(d1:Dot(d2), -1, 1))
			local t = math.min(line.round * math.tan(bend / 2), (b - a).Magnitude * 0.45, (c - b).Magnitude * 0.45)
			local from, to = b - d1 * t, b + d2 * t
			for k = 0, 6 do -- (a curve through the two ends that leans on the corner)
				local u = k / 6
				local r = math.cos(bend / 2) -- the weight that makes it a true circle
				local w0, w1, w2 = (1 - u) ^ 2, 2 * u * (1 - u) * r, u ^ 2
				local p = (from * w0 + b * w1 + to * w2) / (w0 + w1 + w2)
				table.insert(new, { p.X, p.Y })
			end
		end
		table.insert(new, line[#line])
		table.clear(pts)
		for i = #line, 1, -1 do
			line[i] = nil
		end
		for i, p in new do
			line[i] = p
		end
	end
end

-- The graph: a node at every crossing, corner and end; made once, the first time somebody asks.
local nodes -- { at, links = { { to, len, line } } }
local edges -- { a, b, line }
local function build()
	nodes, edges = {}, {}
	local segs, grid = {}, {}
	local function joined(a, b)
		if not a.to and not b.to then
			return true -- two streets
		end
		return a.to ~= nil and table.find(a.to, b[1]) ~= nil or b.to ~= nil and table.find(b.to, a[1]) ~= nil
	end
	for _, line in LINES do
		for i = 2, #line - 1 do
			local a, b = Vector2.new(line[i][1], line[i][2]), Vector2.new(line[i + 1][1], line[i + 1][2])
			table.insert(segs, { a = a, b = b, line = line, cuts = { { 0, a }, { 1, b } } })
		end
	end
	local function cut(s, t, p)
		if t > 0.001 and t < 0.999 then
			table.insert(s.cuts, { t, p })
		end
	end
	-- where two lines that join meet: they cross, or one ends on the other
	local links = {} -- points that are the same place on two lines
	for i = 1, #segs do
		for j = i + 1, #segs do
			local s, o = segs[i], segs[j]
			if s.line ~= o.line and joined(s.line, o.line) then
				local d, e, w = s.b - s.a, o.b - o.a, o.a - s.a
				local det = d:Cross(e)
				if math.abs(det) > 1 then
					local t, u = w:Cross(e) / det, w:Cross(d) / det
					local padT, padU = 4 / d.Magnitude, 4 / e.Magnitude
					if t > -padT and t < 1 + padT and u > -padU and u < 1 + padU then
						t, u = math.clamp(t, 0, 1), math.clamp(u, 0, 1)
						local p, q = s.a + d * t, o.a + e * u
						cut(s, t, p)
						cut(o, u, q)
						table.insert(links, { s.line, p, o.line, q })
					end
				end
			end
		end
	end
	local function get(line, p) -- (a node belongs to one line: an overpass isn't joined to what's under it)
		local key = line[1] .. math.round(p.X / 4) .. "," .. math.round(p.Y / 4)
		local n = grid[key]
		if not n then
			n = { at = p, links = {} }
			grid[key] = n
			table.insert(nodes, n)
		end
		return n
	end
	local function link(a, b, line)
		local len = (a.at - b.at).Magnitude
		table.insert(a.links, { to = b, len = len, line = line })
		table.insert(b.links, { to = a, len = len, line = line })
	end
	for _, s in segs do
		table.sort(s.cuts, function(x, y)
			return x[1] < y[1]
		end)
		for i = 1, #s.cuts - 1 do
			local a, b = get(s.line, s.cuts[i][2]), get(s.line, s.cuts[i + 1][2])
			if a ~= b then
				link(a, b, s.line)
				table.insert(edges, { a = a, b = b, line = s.line })
			end
		end
	end
	for _, l in links do
		link(get(l[1], l[2]), get(l[3], l[4]), l[1])
	end
end

local function weight(line, driving)
	return line.fwy and (driving and 0.75 or 1.3) or 1
end

-- The closest places to step onto a road from p (its height tells a freeway from the street under it).
local function steps(p, y, driving)
	local best = {}
	for _, e in edges do
		if not (e.line.high and y < 12) and not (not driving and e.line.fwy and y < 12) then
			local d = e.b.at - e.a.at
			local t = math.clamp((p - e.a.at):Dot(d) / d:Dot(d), 0, 1)
			local q = e.a.at + d * t
			table.insert(best, { e = e, at = q, far = (q - p).Magnitude })
		end
	end
	table.sort(best, function(a, b)
		return a.far < b.far
	end)
	local out = {}
	for i = 1, math.min(4, #best) do
		if best[i].far < best[1].far + 60 then
			out[i] = best[i]
		end
	end
	return out
end

-- from, to are Vector3. Returns a list of Vector2 (x, z); a straight line where there are no roads to follow.
function Ways.route(from, to, driving)
	if not nodes then
		build()
	end
	local a, b = Vector2.new(from.X, from.Z), Vector2.new(to.X, to.Z)
	local direct = (a - b).Magnitude
	if direct < 45 then
		return { a, b }
	end
	-- (the height of a pin is only a guess, so a place high up may also be reached from the street)
	local ons, offs = steps(a, from.Y, driving), steps(b, to.Y > 12 and to.Y or 0, driving)
	if to.Y < 12 then -- a pin up in The Hills
		for _, s in steps(b, 1000, true) do
			if s.e.line[1] == "Cresta Rd" and s.far < 60 and (not offs[1] or s.far < offs[1].far) then
				offs = { s }
				break
			end
		end
	end
	if not ons[1] or not offs[1] or ons[1].far + offs[1].far > direct then
		return { a, b }
	end
	local cost, before, done, open = {}, {}, {}, {}
	local START, FINISH = {}, {}
	local function reach(n, value, via)
		if not cost[n] or value < cost[n] then
			cost[n], before[n] = value, via
			open[n] = true
		end
	end
	local ends = {} -- [node] = { { extra, step } }
	for _, s in offs do
		local w = weight(s.e.line, driving)
		for _, n in { s.e.a, s.e.b } do
			ends[n] = ends[n] or {}
			table.insert(ends[n], { (n.at - s.at).Magnitude * w + s.far * 1.5, s })
		end
	end
	cost[START] = 0
	for _, s in ons do
		local w = weight(s.e.line, driving)
		for _, n in { s.e.a, s.e.b } do
			reach(n, s.far * 1.5 + (n.at - s.at).Magnitude * w, { START, s.at })
		end
		for _, o in offs do -- both on the same piece of street
			if o.e == s.e then
				reach(FINISH, (s.far + o.far) * 1.5 + (s.at - o.at).Magnitude * w, { START, s.at, o.at })
			end
		end
	end
	while true do
		local n
		for m in open do
			if not n or cost[m] < cost[n] then
				n = m
			end
		end
		if not n or n == FINISH then
			break
		end
		open[n] = nil
		done[n] = true
		for _, l in n.links do
			if not done[l.to] then
				reach(l.to, cost[n] + l.len * weight(l.line, driving), { n })
			end
		end
		for _, e in ends[n] or {} do
			reach(FINISH, cost[n] + e[1], { n, e[2].at })
		end
	end
	if not cost[FINISH] then
		return { a, b }
	end
	local path, n = { b }, FINISH
	while n and n ~= START do
		local via = before[n]
		for i = #via, 2, -1 do
			table.insert(path, 1, via[i])
		end
		if via[1] ~= START then
			table.insert(path, 1, via[1].at)
		end
		n = via[1]
	end
	table.insert(path, 1, a)
	-- one point per corner: anything in the middle of a straight line goes
	local out = { path[1] }
	for i = 2, #path - 1 do
		local u, v = path[i] - out[#out], path[i + 1] - path[i]
		if u.Magnitude > 1 and (v.Magnitude < 1 or u.Unit:Dot(v.Unit) < 0.9995) then
			table.insert(out, path[i])
		end
	end
	table.insert(out, b)
	return out
end

-- How many studs of road a route is.
function Ways.length(route)
	local total = 0
	for i = 2, #route do
		total += (route[i] - route[i - 1]).Magnitude
	end
	return total
end

return Ways
