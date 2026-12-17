--[[
	GunArt: models the pistol and the first-person hands, from nothing but maths.
	Everything is in centimetres around the gun: x right, y up, z forward, with
	the bottom of the slide at y = 0. Hands are shaped around that exact grip.
	It only runs in Studio. GunArt.build(true) uploads new assets to your account.
	Copy of ServerStorage.GunArt in the place.
]]

local AssetService = game:GetService("AssetService")

local Art = {}
Art.SCALE = 0.06 -- studs per centimetre in first person (about twice life size, so it never clips the camera)

local rgb = Color3.fromRGB
local function P(x, y, z)
	return Vector3.new(x, y, -z) -- Roblox looks down -Z
end

-- Meshes with crisp edges: outlines pushed out to a thickness, with bevels ------------
local function solid()
	return { tris = {}, colors = {} }
end

local function tri(s, a, b, c, out, color)
	if (b - a):Cross(c - a):Dot(out) < 0 then
		b, c = c, b
	end
	table.insert(s.tris, { a, b, c, (b - a):Cross(c - a).Unit, color })
end

local function area(poly)
	local total = 0
	for i, p in poly do
		local q = poly[i % #poly + 1]
		total += p.X * q.Y - q.X * p.Y
	end
	return total / 2
end

local function cross2(a, b, c)
	return (b.X - a.X) * (c.Y - a.Y) - (b.Y - a.Y) * (c.X - a.X)
end

local function ears(poly)
	local index, out = {}, {}
	for i = 1, #poly do
		index[i] = i
	end
	local guard = 0
	while #index > 3 and guard < 500 do
		guard += 1
		for i = 1, #index do
			local ia, ib, ic = index[(i - 2) % #index + 1], index[i], index[i % #index + 1]
			local a, b, c = poly[ia], poly[ib], poly[ic]
			local good = cross2(a, b, c) > 1e-6
			if good then
				for _, j in index do
					if j ~= ia and j ~= ib and j ~= ic then
						local p = poly[j]
						if cross2(a, b, p) >= 0 and cross2(b, c, p) >= 0 and cross2(c, a, p) >= 0 then
							good = false
							break
						end
					end
				end
			end
			if good then
				table.insert(out, { ia, ib, ic })
				table.remove(index, i)
				break
			end
		end
	end
	table.insert(out, { index[1], index[2], index[3] })
	return out
end

local function inset(poly, by)
	local out = {}
	for i, p in poly do
		local a, b = poly[(i - 2) % #poly + 1], poly[i % #poly + 1]
		local d1, d2 = (p - a).Unit, (b - p).Unit
		local n1, n2 = Vector2.new(-d1.Y, d1.X), Vector2.new(-d2.Y, d2.X)
		local n = n1 + n2
		n = n.Magnitude > 0.05 and n.Unit or n1
		out[i] = p + n * by / math.max(0.45, n:Dot(n1))
	end
	return out
end

-- poly = { {u, v}, ... }, map(u, v, w) = point, w runs from w0 to w1
local function extrude(s, points, map, w0, w1, bevel, color, wear)
	local poly = {}
	for i, p in points do
		poly[i] = Vector2.new(p[1], p[2])
	end
	if area(poly) < 0 then
		local back = {}
		for i = #poly, 1, -1 do
			table.insert(back, poly[i])
		end
		poly = back
	end
	bevel = bevel or 0
	local small = bevel > 0 and inset(poly, bevel) or poly
	local edge = color:Lerp(wear or rgb(120, 118, 114), wear and 0.55 or 0.16)
	local function at(p, w)
		return map(p.X, p.Y, w)
	end
	local axis = map(0, 0, 1) - map(0, 0, 0)
	for _, t in ears(small) do
		tri(s, at(small[t[1]], w1), at(small[t[2]], w1), at(small[t[3]], w1), axis, color)
		tri(s, at(small[t[1]], w0), at(small[t[2]], w0), at(small[t[3]], w0), -axis, color)
	end
	for i, p in poly do
		local j = i % #poly + 1
		local q = poly[j]
		local d = (q - p).Unit
		local out = map(d.Y, -d.X, 0) - map(0, 0, 0)
		local a, b = w0 + bevel, w1 - bevel
		tri(s, at(p, a), at(q, a), at(q, b), out, color)
		tri(s, at(p, a), at(q, b), at(p, b), out, color)
		if bevel > 0 then
			for _, side in { { b, w1, axis }, { a, w0, -axis } } do
				local n = out + side[3]
				tri(s, at(p, side[1]), at(q, side[1]), at(small[j], side[2]), n, edge)
				tri(s, at(p, side[1]), at(small[j], side[2]), at(small[i], side[2]), n, edge)
			end
		end
	end
end

local function side(z, y, x) -- outlines seen from the side, thickness across the gun
	return P(x, y, z)
end
local function front(x, y, z) -- outlines seen from the front, length along the barrel
	return P(x, y, z)
end

local function box(s, x0, x1, y0, y1, z0, z1, color, bevel)
	extrude(s, { { z0, y0 }, { z1, y0 }, { z1, y1 }, { z0, y1 } }, side, x0, x1, bevel or 0.05, color)
end

local function round(s, x, y, r, z0, z1, color, n, bevel)
	local ring = {}
	for i = 1, n or 16 do
		local a = i / (n or 16) * math.pi * 2
		ring[i] = { x + math.cos(a) * r, y + math.sin(a) * r }
	end
	extrude(s, ring, front, z0, z1, bevel or 0.06, color)
end

local BLACK, POLYMER, STEEL, BRASS = rgb(40, 40, 43), rgb(27, 27, 28), rgb(92, 92, 94), rgb(178, 134, 66)
local WORN = rgb(134, 132, 128)

function Art.gun()
	local slide, frame, trigger, mag, dots = solid(), solid(), solid(), solid(), solid()

	extrude(slide, { { -1.25, 0.02 }, { 1.25, 0.02 }, { 1.25, 1.75 }, { 0.98, 2.35 }, { 0.8, 2.52 }, { -0.8, 2.52 }, { -0.98, 2.35 }, { -1.25, 1.75 } },
		front, -0.7, 17.3, 0.22, BLACK, WORN)
	box(slide, 0.12, 1.272, 1.25, 2.545, 8.2, 11, STEEL, 0.04) -- barrel showing in the port
	box(slide, 1.2, 1.3, 1.35, 1.7, 5.9, 8.1, rgb(62, 62, 64), 0.03) -- extractor
	for i = 0, 6 do -- rear grip cuts, then front ones
		for _, x in { -1, 1 } do
			local z = 0 + i * 0.52
			extrude(slide, { { z, 0.3 }, { z + 0.2, 0.3 }, { z + 0.55, 1.72 }, { z + 0.35, 1.72 } }, side, x * 1.2, x * 1.31, 0, rgb(44, 44, 46))
			if i < 5 then
				z += 12.9
				extrude(slide, { { z, 0.3 }, { z + 0.2, 0.3 }, { z + 0.55, 1.72 }, { z + 0.35, 1.72 } }, side, x * 1.2, x * 1.31, 0, rgb(44, 44, 46))
			end
		end
	end
	box(slide, -0.95, 0.95, 2.5, 2.78, 0.2, 1.5, BLACK, 0.06) -- rear sight
	box(slide, -0.95, -0.3, 2.7, 3.2, 0.3, 1.2, BLACK, 0.05)
	box(slide, 0.3, 0.95, 2.7, 3.2, 0.3, 1.2, BLACK, 0.05)
	box(slide, -0.2, 0.2, 2.5, 3.2, 15.7, 16.5, BLACK, 0.04) -- front sight
	for _, d in { { -0.62, 2.98, 0.29 }, { 0.62, 2.98, 0.29 }, { 0, 2.98, 15.69 } } do
		round(dots, d[1], d[2], 0.13, d[3] - 0.02, d[3] + 0.04, rgb(255, 255, 255), 10, 0)
	end

	round(frame, 0, 1.15, 0.74, 15, 17.75, STEEL, 20, 0.12) -- barrel
	round(frame, 0, 1.15, 0.46, 17.7, 17.77, rgb(6, 6, 6), 16, 0)
	round(frame, 0, -0.55, 0.36, 15, 17.15, rgb(60, 60, 62), 12, 0.05)
	extrude(frame, { { -1.5, -0.04 }, { 16.9, -0.04 }, { 16.9, -1.4 }, { 16.5, -1.75 }, { 9.4, -1.95 }, { 4, -1.95 }, { -1.9, -1.75 }, { -2.5, -1.1 }, { -2.3, -0.75 } },
		side, -1.22, 1.22, 0.16, POLYMER)
	for i = 0, 2 do -- rail under the barrel
		box(frame, -1.05, 1.05, -2.2, -1.6, 11.4 + i * 1.6, 12.4 + i * 1.6, POLYMER, 0.08)
	end
	extrude(frame, { { -1.5, -1.2 }, { 4.1, -1.2 }, { 3.9, -2.8 }, { 3.35, -4 }, { 1.95, -10.8 }, { -3.5, -10.3 }, { -2.95, -8 }, { -2.2, -5.5 }, { -1.55, -3.2 } },
		side, -1.6, 1.6, 0.72, POLYMER)
	for i = 0, 15 do -- rough grip panels
		local y = -4 - i * 0.38
		local z = 0.7 + (y + 4) * 0.22
		extrude(frame, { { z - 1.5, y }, { z + 1.5, y - 0.04 }, { z + 1.5, y + 0.16 }, { z - 1.5, y + 0.2 } }, side, -1.66, 1.66, 0.05, rgb(20, 20, 21))
	end
	extrude(frame, { { 9.5, -1.8 }, { 9.45, -4.3 }, { 8.7, -5.15 }, { 4.6, -5 }, { 3, -4 }, { 3.6, -3.4 }, { 4.9, -4.5 }, { 8.4, -4.65 }, { 8.95, -4.1 }, { 9, -1.8 } },
		side, -0.6, 0.6, 0.14, POLYMER)
	box(frame, -1.42, -1.1, -0.85, -0.35, 3.4, 6.6, rgb(46, 46, 48), 0.08) -- slide stop
	box(frame, -1.36, 1.36, -0.95, -0.55, 8.6, 9.3, rgb(46, 46, 48), 0.06) -- takedown
	box(frame, -1.72, -1.2, -2.75, -2.05, 3, 3.8, rgb(40, 40, 42), 0.1) -- magazine button
	extrude(trigger, { { 5.5, -1.7 }, { 6.5, -1.7 }, { 6.05, -2.9 }, { 6.35, -4 }, { 5.95, -4.15 }, { 5.45, -3 } }, side, -0.36, 0.36, 0.1, rgb(38, 38, 40))

	extrude(mag, { { -1.3, -1.9 }, { 2.7, -1.9 }, { 1.3, -10.9 }, { -3, -10.4 } }, side, -1.02, 1.02, 0.2, rgb(40, 40, 42), WORN)
	extrude(mag, { { -3.7, -10.35 }, { 2.1, -10.95 }, { 2, -11.85 }, { -3.7, -11.15 } }, side, -1.62, 1.62, 0.22, POLYMER)
	round(mag, 0, -1.8, 0.48, -0.8, 1.3, BRASS, 12, 0.08)
	round(mag, 0, -1.8, 0.44, 1.2, 2.3, rgb(150, 92, 62), 12, 0.3)
	return { Slide = slide, Frame = frame, Trigger = trigger, Magazine = mag, Dots = dots }
end

-- A spent 9mm case.
function Art.casing()
	local s = solid()
	round(s, 0, 0, 0.49, -0.95, 0.95, BRASS, 12, 0.05)
	round(s, 0, 0, 0.36, 0.94, 0.97, rgb(40, 30, 18), 10, 0)
	return { Casing = s }
end

-- Hands: soft shapes melted together, then skinned ---------------------------------
local function smin(a, b, k)
	local h = math.max(k - math.abs(a - b), 0) / k
	return math.min(a, b) - h * h * k * 0.25
end

local function bone(p, a, b, ra, rb)
	local ab, ap = b - a, p - a
	local t = math.clamp(ap:Dot(ab) / ab:Dot(ab), 0, 1)
	return (ap - ab * t).Magnitude - (ra + (rb - ra) * t)
end

-- chain = { {x, y, z, r}, ... }
local function bones(chain)
	local list = {}
	for i = 1, #chain - 1 do
		local a, b = chain[i], chain[i + 1]
		table.insert(list, { P(a[1], a[2], a[3]), P(b[1], b[2], b[3]), a[4], b[4] })
	end
	return list
end

local function chainDistance(list, p, k)
	local d = math.huge
	for _, b in list do
		d = d == math.huge and bone(p, b[1], b[2], b[3], b[4]) or smin(d, bone(p, b[1], b[2], b[3], b[4]), k)
	end
	return d
end

local CORNERS = { { 0, 0, 0 }, { 1, 0, 0 }, { 0, 1, 0 }, { 1, 1, 0 }, { 0, 0, 1 }, { 1, 0, 1 }, { 0, 1, 1 }, { 1, 1, 1 } }
local EDGES = { { 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 }, { 1, 3 }, { 2, 4 }, { 5, 7 }, { 6, 8 }, { 1, 5 }, { 2, 6 }, { 3, 7 }, { 4, 8 } }

-- Turns a distance function into a smooth mesh. paint(point, normal, shade) = colour.
local function skin(distance, low, high, step, paint)
	local size = high - low
	local nx, ny, nz = math.ceil(size.X / step) + 1, math.ceil(size.Y / step) + 1, math.ceil(size.Z / step) + 1
	local value = table.create(nx * ny * nz, 0)
	local function id(x, y, z)
		return x + y * nx + z * nx * ny + 1
	end
	for z = 0, nz - 1 do
		for y = 0, ny - 1 do
			for x = 0, nx - 1 do
				value[id(x, y, z)] = distance(low + Vector3.new(x, y, z) * step)
			end
		end
		if z % 6 == 0 then
			task.wait()
		end
	end
	local verts, cell = {}, {}
	for z = 0, nz - 2 do
		for y = 0, ny - 2 do
			for x = 0, nx - 2 do
				local v, inside = {}, 0
				for i, c in CORNERS do
					v[i] = value[id(x + c[1], y + c[2], z + c[3])]
					if v[i] < 0 then
						inside += 1
					end
				end
				if inside > 0 and inside < 8 then
					local sum, n = Vector3.zero, 0
					for _, e in EDGES do
						local a, b = v[e[1]], v[e[2]]
						if (a < 0) ~= (b < 0) then
							local ca, cb = CORNERS[e[1]], CORNERS[e[2]]
							local t = a / (a - b)
							sum += Vector3.new(ca[1] + (cb[1] - ca[1]) * t, ca[2] + (cb[2] - ca[2]) * t, ca[3] + (cb[3] - ca[3]) * t)
							n += 1
						end
					end
					local p = low + (Vector3.new(x, y, z) + sum / n) * step
					local e = 0.06
					local normal = Vector3.new(
						distance(p + Vector3.new(e, 0, 0)) - distance(p - Vector3.new(e, 0, 0)),
						distance(p + Vector3.new(0, e, 0)) - distance(p - Vector3.new(0, e, 0)),
						distance(p + Vector3.new(0, 0, e)) - distance(p - Vector3.new(0, 0, e))).Unit
					p -= normal * distance(p)
					local shade = 1 -- creases are darker
					for i = 1, 4 do
						local h = i * 0.35
						shade -= math.max(0, h - distance(p + normal * h)) * 0.42 / i
					end
					table.insert(verts, { p, normal, paint(p, normal, math.clamp(shade, 0.3, 1)) })
					cell[id(x, y, z)] = #verts
				end
			end
		end
		if z % 6 == 0 then
			task.wait()
		end
	end
	local faces = {}
	local function quad(a, b, c, d, flip)
		if a and b and c and d then
			if flip then
				b, d = d, b
			end
			table.insert(faces, { a, b, c })
			table.insert(faces, { a, c, d })
		end
	end
	for z = 1, nz - 2 do
		for y = 1, ny - 2 do
			for x = 1, nx - 2 do
				local here = value[id(x, y, z)] < 0
				if here ~= (value[id(x + 1, y, z)] < 0) then
					quad(cell[id(x, y - 1, z - 1)], cell[id(x, y, z - 1)], cell[id(x, y, z)], cell[id(x, y - 1, z)], not here)
				end
				if here ~= (value[id(x, y + 1, z)] < 0) then
					quad(cell[id(x - 1, y, z - 1)], cell[id(x - 1, y, z)], cell[id(x, y, z)], cell[id(x, y, z - 1)], not here)
				end
				if here ~= (value[id(x, y, z + 1)] < 0) then
					quad(cell[id(x - 1, y - 1, z)], cell[id(x, y - 1, z)], cell[id(x, y, z)], cell[id(x - 1, y, z)], not here)
				end
			end
		end
	end
	return { verts = verts, faces = faces }
end

local function gripFront(y)
	return 3.3 + (y + 4) * 0.2
end

-- Each pose: palm bones, finger chains (last point = fingertip), nail directions, arm.
local POSES = {
	RightGrip = function()
		local fingers = {
			{ { 2.5, -3, -0.6, 1.1 }, { 2.75, -2.9, 1.6, 0.98 }, { 2.85, -2.75, 4.6, 0.86 }, { 2, -3.05, 6.6, 0.76 }, { 0.2, -3.15, 7.05, 0.66 } },
		}
		for _, y in { -5.15, -6.95, -8.6 } do
			local f, r = gripFront(y), y < -8 and 0.82 or 0.93
			table.insert(fingers, { { 2.6, y + 0.3, -0.8, r + 0.2 }, { 2.85, y + 0.1, 1.2, r + 0.08 }, { 2.5, y, f + 0.5, r }, { 0.8, y, f + 1.05, r - 0.04 }, { -1.4, y + 0.05, f + 0.75, r - 0.1 }, { -2.4, y + 0.1, f - 1.2, r - 0.2 } })
		end
		return {
			palm = {
				{ { 1.7, -8.2, -4.3, 1.35 }, { 0.9, -3.4, -3, 1.3 }, { -0.5, -2.35, -2.7, 1.05 } },
				{ { 2.6, -3.6, -1.4, 1.25 }, { 2.5, -8.2, -2.2, 1.2 } },
				{ { 1.7, -3.6, -2.8, 1.2 }, { 2.1, -8, -3.6, 1.3 } },
			},
			fingers = fingers,
			thumb = { { -0.5, -2.4, -2.7, 1.1 }, { -2.3, -2.2, -0.4, 0.98 }, { -2.55, -1.7, 2.3, 0.82 }, { -2.2, -1.25, 4.6, 0.68 } },
			nails = { { 0.1, -3.15, 7.7 } , { -2.45, -0.95, 4.5 } },
			arm = { { 1.9, -6.6, -4.2, 1.7 }, { 2.3, -7.6, -8, 1.95 }, { 3.6, -9.6, -14.5, 2.35 }, { 8, -15, -31, 3.5 } },
		}
	end,
	LeftSupport = function()
		local fingers = {}
		for i, y in { -6, -7.65, -9.25, -10.6 } do
			local f, r = gripFront(y), i == 4 and 0.8 or 0.92
			table.insert(fingers, { { -3.7, y + 0.9, -0.6, r + 0.2 }, { -4, y + 0.4, 1.6, r + 0.08 }, { -3.2, y, f + 1.9, r }, { -0.8, y - 0.05, f + 2.8, r - 0.03 }, { 1.8, y - 0.1, f + 2.4, r - 0.08 }, { 3.5, y - 0.1, f + 0.5, r - 0.2 } })
		end
		return {
			palm = {
				{ { -3.4, -3.8, -1.4, 1.3 }, { -3.5, -8.6, -2, 1.35 } },
				{ { -3.3, -4.2, -2.6, 1.2 }, { -3.7, -8.4, -3.4, 1.4 } },
			},
			fingers = fingers,
			thumb = { { -3.4, -3.8, -1.8, 1.25 }, { -3.5, -3.3, 1.2, 0.98 }, { -3.3, -2.8, 4, 0.84 }, { -2.7, -2.3, 6.4, 0.7 } },
			nails = { { -3.1, -2, 6.4 }, { 4.2, -6.1, 3.2 }, { 4.2, -7.75, 2.9 }, { 4.2, -9.35, 2.5 }, { 4, -10.7, 2.2 } },
			arm = { { -3.7, -7, -3.4, 1.7 }, { -4.8, -8.2, -7, 1.95 }, { -7.6, -10.6, -13, 2.35 }, { -17, -18, -29, 3.5 } },
		}
	end,
	LeftMagazine = function()
		local fingers = {}
		for i, y in { -7.2, -8.9, -10.5, -12 } do
			local f, r = 1.9 + (y + 7) * 0.15, i == 4 and 0.8 or 0.9
			table.insert(fingers, { { -2.4, y - 0.4, -2.6, r + 0.2 }, { -2.7, y - 0.2, -0.4, r + 0.08 }, { -2.2, y, f + 0.5, r }, { -0.3, y, f + 1.1, r - 0.04 }, { 1.7, y, f + 0.4, r - 0.1 }, { 2, y + 0.05, f - 1.5, r - 0.2 } })
		end
		return {
			palm = {
				{ { -2.4, -8, -3, 1.3 }, { -2.6, -12.2, -3.4, 1.35 } },
				{ { -2.4, -9, -4.2, 1.25 }, { -3, -12.6, -4.8, 1.4 } },
			},
			fingers = fingers,
			thumb = { { -2.3, -9, -4.2, 1.2 }, { -1.4, -7.4, -4.4, 0.96 }, { 0.4, -6.2, -4, 0.82 }, { 1.7, -5.6, -3, 0.7 } },
			nails = { { 2.2, -5.5, -3.7 }, { 2.7, -7.2, 0.4 }, { 2.7, -8.9, 0.2 }, { 2.7, -10.5, -0.1 }, { 2.6, -12, -0.3 } },
			arm = { { -2.9, -11.4, -4.8, 1.7 }, { -4.4, -13.4, -8, 1.95 }, { -7.6, -17, -13, 2.35 }, { -17, -27, -27, 3.5 } },
		}
	end,
}

local function bounds(lists)
	local low, high = Vector3.one * 1e6, Vector3.one * -1e6
	for _, list in lists do
		for _, b in list do
			for i = 1, 2 do
				local r = Vector3.one * (b[i + 2] + 1.2)
				low, high = low:Min(b[i] - r), high:Max(b[i] + r)
			end
		end
	end
	return low, high
end

local KNUCKLE, NAIL, SHADOW = rgb(238, 190, 176), rgb(255, 240, 236), rgb(96, 44, 34)

function Art.hand(name)
	local pose = POSES[name]()
	local palm, fingers = {}, {}
	for _, chain in pose.palm do
		table.insert(palm, bones(chain))
	end
	for _, chain in pose.fingers do
		table.insert(fingers, bones(chain))
	end
	table.insert(fingers, bones(pose.thumb))
	local arm = bones(pose.arm)

	local function distance(p)
		local base = math.huge
		for _, chain in palm do
			local d = chainDistance(chain, p, 0.6)
			base = base == math.huge and d or smin(base, d, 1.1)
		end
		base = smin(base, chainDistance(arm, p, 1.2), 1.8)
		local total = base
		for _, chain in fingers do
			local d = chainDistance(chain, p, 0.3)
			if d < 3 then
				total = math.min(smin(total, d, 0.16), smin(base, d, 0.75))
			end
		end
		return total
	end

	local joints, nails = {}, {}
	for _, chain in pose.fingers do
		for i = 2, #chain - 1 do
			table.insert(joints, P(chain[i][1], chain[i][2], chain[i][3]))
		end
	end
	for _, n in pose.nails do
		table.insert(nails, P(n[1], n[2], n[3]))
	end
	local function paint(p, normal, shade)
		local tone = rgb(226, 222, 218):Lerp(rgb(204, 196, 190), 0.5 + math.noise(p.X * 0.5, p.Y * 0.5, p.Z * 0.5) * 0.5)
		for _, j in joints do
			local near = (p - j).Magnitude
			if near < 1.5 then
				tone = tone:Lerp(KNUCKLE, (1.5 - near) * 0.5)
			end
		end
		for _, n in nails do
			local near = (p - n).Magnitude
			if near < 0.56 then
				return NAIL
			elseif near < 0.7 then
				return SHADOW:Lerp(tone, 0.72)
			end
		end
		return SHADOW:Lerp(tone, shade)
	end
	local low, high = bounds({ arm, table.unpack(fingers) })
	for _, chain in palm do
		local a, b = bounds({ chain })
		low, high = low:Min(a), high:Max(b)
	end
	return { [name] = skin(distance, low, high, 0.44, paint) }
end

-- The sleeve that goes with a pose: a cuff and loose folds down the forearm.
function Art.sleeve(name)
	local arm = bones(POSES[name]().arm)
	local a, b = arm[3][1], arm[3][2]
	local along = (b - a).Unit
	local across = along:Cross(Vector3.yAxis).Unit
	local up = across:Cross(along)
	local start = a - along * 2.2
	local length = (b - start).Magnitude
	local function distance(p)
		local rel = p - start
		local t = rel:Dot(along)
		local off = rel - along * t
		local angle = math.atan2(off:Dot(up), off:Dot(across))
		local r = 3.15 + t * 0.085
		if t > 1.6 then -- folds
			r += (math.sin(t * 1.25 + angle * 1.5 + 1.3 * math.sin(angle * 2 + t * 0.35)) * 0.26 + math.noise(t * 0.5, angle * 1.2, 7) * 0.5) * math.min(1, (t - 1.6) / 2.2)
			r += 0.28
		else
			r += 0.12 * math.sin(angle * 14) * 0.15 -- knitted cuff
		end
		local d = off.Magnitude - r
		return -smin(-d, math.min(t, length - t), 0.9) * 0.75 -- rounded cuff edge
	end
	local function paint(p, normal, shade)
		local rel = p - start
		if rel:Dot(along) < 0.2 and (rel - along * rel:Dot(along)).Magnitude < 2.75 then
			return rgb(20, 20, 22) -- dark inside the opening
		end
		return rgb(58, 58, 62):Lerp(Color3.new(1, 1, 1), shade * (0.86 + 0.14 * normal.Y))
	end
	local r = Vector3.one * 5.6
	return { [name .. "Sleeve"] = skin(distance, start:Min(b) - r, start:Max(b) + r, 0.6, paint) }
end

-- Turning it into parts --------------------------------------------------------------
local function editable(shape, scale)
	local mesh = AssetService:CreateEditableMesh()
	if shape.tris then
		for _, t in shape.tris do
			local f = mesh:AddTriangle(mesh:AddVertex(t[1] * scale), mesh:AddVertex(t[2] * scale), mesh:AddVertex(t[3] * scale))
			local n, c = mesh:AddNormal(t[4]), mesh:AddColor(t[5], 1)
			mesh:SetFaceNormals(f, { n, n, n })
			mesh:SetFaceColors(f, { c, c, c })
		end
		return mesh, #shape.tris
	end
	local v, n, c = {}, {}, {}
	for i, vert in shape.verts do
		v[i], n[i], c[i] = mesh:AddVertex(vert[1] * scale), mesh:AddNormal(vert[2]), mesh:AddColor(vert[3], 1)
	end
	for _, f in shape.faces do
		local face = mesh:AddTriangle(v[f[1]], v[f[2]], v[f[3]])
		mesh:SetFaceNormals(face, { n[f[1]], n[f[2]], n[f[3]] })
		mesh:SetFaceColors(face, { c[f[1]], c[f[2]], c[f[3]] })
	end
	return mesh, #shape.faces
end

local function center(shape)
	local low, high = Vector3.one * 1e6, Vector3.one * -1e6
	for _, t in shape.tris or shape.verts do
		for i = 1, shape.tris and 3 or 1 do
			low, high = low:Min(t[i]), high:Max(t[i])
		end
	end
	return (low + high) / 2
end

-- Makes the parts. Each one carries "Offset": where its middle sits from the gun's origin.
function Art.parts(shapes, scale, upload)
	local out = {}
	for name, shape in shapes do
		local middle = center(shape)
		for _, t in shape.tris or shape.verts do
			for i = 1, shape.tris and 3 or 1 do
				t[i] -= middle
			end
		end
		local mesh, count = editable(shape, scale)
		local content = upload and Content.fromUri(upload(mesh, name)) or Content.fromObject(mesh)
		local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
		part.Name = name
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Material = Enum.Material.SmoothPlastic
		part:SetAttribute("Offset", middle * scale)
		part:SetAttribute("Triangles", count)
		out[name] = part
	end
	return out
end

local function upload(mesh, name)
	for _ = 1, 8 do
		local ok, result = pcall(AssetService.CreatePlatformContentAsync, AssetService, mesh, Enum.AssetType.Mesh, { Name = "CityOfDevils_" .. name })
		if ok then
			return (string.match(result.Uri, "^rbxassetid://%d+"))
		end
		if typeof(result) == "table" and result.Code == "RateLimited" then
			task.wait(result.RetryAfter or 30)
		else
			error(typeof(result) == "table" and (result.Code .. ": " .. tostring(result.Message)) or tostring(result))
		end
	end
	error("upload kept getting rate limited: " .. name)
end

Art.upload = upload

-- Uploads everything into ReplicatedStorage.GunModels (players' devices draw it themselves).
function Art.build()
	local folder = game.ReplicatedStorage:FindFirstChild("GunModels") or Instance.new("Folder")
	folder.Name = "GunModels"
	folder.Parent = game.ReplicatedStorage
	local sets = { Art.gun(), Art.casing(), Art.hole() }
	for pose in POSES do
		table.insert(sets, Art.hand(pose))
		table.insert(sets, Art.sleeve(pose))
	end
	for _, shapes in sets do
		for name, part in Art.parts(shapes, Art.SCALE, upload) do
			local old = folder:FindFirstChild(name)
			if old then
				old:Destroy()
			end
			part.Parent = folder
		end
	end
	return folder
end

-- The mark a bullet leaves: a dark hole, a chipped ring lit from one side, and a few cracks.
function Art.hole()
	local s = solid()
	local out = P(0, 0, 1)
	local rng = Random.new(5)
	local N = 14
	local inner, outer = {}, {}
	for i = 1, N do
		local a = (i + rng:NextNumber(-0.3, 0.3)) / N * math.pi * 2
		local r0, r1 = rng:NextNumber(0.55, 0.72), rng:NextNumber(1.1, 2.1)
		inner[i] = { math.cos(a) * r0, math.sin(a) * r0 }
		outer[i] = { math.cos(a) * r1, math.sin(a) * r1 }
	end
	for i = 1, N do
		local j = i % N + 1
		local a, b, c, d = inner[i], inner[j], outer[i], outer[j]
		tri(s, P(0, 0, 0), P(a[1], a[2], 0.05), P(b[1], b[2], 0.05), out, rgb(12, 11, 11))
		local lit = (outer[i][2] - outer[i][1]) * 18
		local function shade(base)
			local v = math.clamp(base - lit, 30, 170)
			return rgb(v, v * 0.96, v * 0.9)
		end
		tri(s, P(a[1], a[2], 0.05), P(c[1], c[2], 0.02), P(d[1], d[2], 0.02), out, shade(112))
		tri(s, P(a[1], a[2], 0.05), P(d[1], d[2], 0.02), P(b[1], b[2], 0.05), out, shade(88))
	end
	for _, at in { 0.5, 1.9, 3.1, 4.7, 5.6 } do -- cracks
		local long = rng:NextNumber(2.4, 3.6)
		local side = 0.09
		local x, y = math.cos(at), math.sin(at)
		local bend = at + rng:NextNumber(-0.2, 0.2)
		tri(s, P(x * 0.9 - y * side, y * 0.9 + x * side, 0.03), P(x * 0.9 + y * side, y * 0.9 - x * side, 0.03),
			P(math.cos(bend) * long, math.sin(bend) * long, 0.01), out, rgb(24, 22, 21))
	end
	return { Hole = s }
end

-- Not a gun, but made the same way: chain-link wire, 8 x 8 studs. Kept in CityAssets.ChainLink.
function Art.fence()
	local s = solid()
	local W, GAP, THICK = 4, 0.5, 0.022
	local grey = rgb(150, 150, 148)
	for dir = -1, 1, 2 do
		for c = -2 * W + GAP / 2, 2 * W, GAP do
			-- the line y = dir * x + c, kept inside the square
			local x0, x1
			if dir == 1 then
				x0, x1 = math.max(-W, -W - c), math.min(W, W - c)
			else
				x0, x1 = math.max(-W, c - W), math.min(W, c + W)
			end
			if x1 - x0 > 0.05 then
				local a, b = Vector3.new(x0, dir * x0 + c, 0), Vector3.new(x1, dir * x1 + c, 0)
				local side = Vector3.new(-dir, 1, 0).Unit * THICK
				for _, out in { Vector3.zAxis, -Vector3.zAxis } do
					local lift = out * 0.01
					tri(s, a - side + lift, b - side + lift, b + side + lift, out, grey)
					tri(s, a - side + lift, b + side + lift, a + side + lift, out, grey)
				end
			end
		end
	end
	return { ChainLink = s }
end

return Art
