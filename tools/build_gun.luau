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

local BLACK, POLYMER, STEEL, BRASS = rgb(86, 87, 92), rgb(50, 50, 51), rgb(150, 150, 152), rgb(196, 150, 76)
local WORN = rgb(206, 203, 196)

function Art.gun()
	local slide, frame, trigger, mag, dots, barrel = solid(), solid(), solid(), solid(), solid(), solid()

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

	round(barrel, 0, 1.15, 0.74, 15, 17.75, STEEL, 20, 0.12)
	round(barrel, 0, 1.15, 0.46, 17.7, 17.77, rgb(6, 6, 6), 16, 0)
	round(barrel, 0, -0.55, 0.36, 15, 17.15, rgb(60, 60, 62), 12, 0.05)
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

	extrude(mag, { { -1.3, -1.9 }, { 2.7, -1.9 }, { 1.3, -10.9 }, { -3, -10.4 } }, side, -1.02, 1.02, 0.2, rgb(92, 92, 96), WORN)
	extrude(mag, { { -3.7, -10.35 }, { 2.1, -10.95 }, { 2, -11.85 }, { -3.7, -11.15 } }, side, -1.62, 1.62, 0.22, POLYMER)
	round(mag, 0, -1.8, 0.48, -0.8, 1.3, BRASS, 12, 0.08)
	round(mag, 0, -1.8, 0.44, 1.2, 2.3, rgb(150, 92, 62), 12, 0.3)
	return { Slide = slide, Frame = frame, Trigger = trigger, Magazine = mag, Dots = dots, Barrel = barrel }
end

-- Every gun has the same grip in the same place, so one right hand holds them all.
local GRIP = { { -1.5, -1.2 }, { 4.1, -1.2 }, { 3.9, -2.8 }, { 3.35, -4 }, { 1.95, -10.8 }, { -3.5, -10.3 }, { -2.95, -8 }, { -2.2, -5.5 }, { -1.55, -3.2 } }
local GUARD = { { 9.5, -1.8 }, { 9.45, -4.3 }, { 8.7, -5.15 }, { 4.6, -5 }, { 3, -4 }, { 3.6, -3.4 }, { 4.9, -4.5 }, { 8.4, -4.65 }, { 8.95, -4.1 }, { 9, -1.8 } }
local TRIGGER = { { 5.5, -1.7 }, { 6.5, -1.7 }, { 6.05, -2.9 }, { 6.35, -4 }, { 5.95, -4.15 }, { 5.45, -3 } }
local BLUED = rgb(94, 96, 102)

local function tube(s, x, y, r, hole, z0, z1, color, n)
	round(s, x, y, r, z0, z1, color, n or 20, 0.1)
	round(s, x, y, hole, z1 - 0.05, z1 + 0.02, rgb(6, 6, 6), 14, 0)
end

-- Six rounds, old blue steel and a wooden grip.
Art.CRANE = Vector3.new(-1.2, -2, 0) -- what the cylinder swings on (cm)
function Art.revolver()
	local frame, barrel, cylinder, hammer, trigger, grip, loader = solid(), solid(), solid(), solid(), solid(), solid(), solid()
	local cy, cr = 0.15, 1.95
	extrude(frame, { { -1.9, -1.2 }, { 9.7, -1.2 }, { 9.7, -1.95 }, { 4, -2.3 }, { -1.6, -2.3 } }, side, -0.95, 0.95, 0.16, BLUED, WORN)
	extrude(frame, { { -2.1, -2.1 }, { 3.35, -2.1 }, { 3.35, 2.4 }, { 0.6, 2.4 }, { -0.9, 1.2 }, { -2.2, -0.4 } }, side, -0.95, 0.95, 0.2, BLUED, WORN)
	extrude(frame, { { 0.2, 2.15 }, { 9.7, 2.15 }, { 9.7, 2.85 }, { 0.6, 2.85 } }, side, -0.72, 0.72, 0.16, BLUED, WORN)
	extrude(frame, { { 8.55, -1.9 }, { 9.9, -1.9 }, { 9.9, 2.7 }, { 8.55, 2.7 } }, side, -0.95, 0.95, 0.14, BLUED, WORN)
	round(frame, -1.02, -0.4, 0.32, 0.6, 2.4, rgb(70, 70, 72), 10, 0.1) -- cylinder latch
	for _, at in { { 0.3, -1.5 }, { 2.2, 1.4 }, { 8.9, -1.5 } } do -- screws
		for _, x in { -0.99, 0.95 } do
			local ring = {}
			for i = 1, 10 do
				local a = i / 10 * math.pi * 2
				ring[i] = { at[1] + math.cos(a) * 0.26, at[2] + math.sin(a) * 0.26 }
			end
			extrude(frame, ring, side, x, x + 0.04, 0, rgb(96, 94, 90))
		end
	end
	extrude(frame, GUARD, side, -0.5, 0.5, 0.14, BLUED, WORN)
	for _, x in { -0.5, 0.18 } do -- rear notch
		box(frame, x, x + 0.32, 2.8, 3.25, 0.6, 1.5, BLUED, 0.05)
	end
	tube(barrel, 0, cy + 1.22, 0.92, 0.46, 9.7, 20, BLUED)
	extrude(barrel, { { 9.8, -0.4 }, { 18.6, -0.4 }, { 19.4, 0.3 }, { 19.4, 1 }, { 9.8, 1 } }, side, -0.5, 0.5, 0.14, BLUED, WORN) -- under the barrel
	round(barrel, 0, 0.05, 0.28, 10, 17.6, STEEL, 10, 0.08)
	extrude(barrel, { { 9.8, 2.1 }, { 19.6, 2.1 }, { 19.6, 2.5 }, { 9.8, 2.6 } }, side, -0.42, 0.42, 0.1, BLUED, WORN)
	extrude(barrel, { { 16.6, 2.4 }, { 19.3, 2.4 }, { 19.2, 3.22 }, { 18.7, 3.25 } }, side, -0.16, 0.16, 0.05, rgb(150, 52, 34)) -- front sight
	local ring = {}
	for i = 0, 71 do
		local a = i / 72 * math.pi * 2
		local flute = math.max(0, math.cos(a * 6 + math.pi)) ^ 3 * 0.3
		ring[i + 1] = { math.cos(a) * (cr - flute), cy + math.sin(a) * (cr - flute) }
	end
	extrude(cylinder, ring, front, 4.6, 8.45, 0.12, BLUED, WORN)
	round(cylinder, 0, cy, cr, 3.7, 4.65, BLUED, 36, 0.1)
	for i = 0, 5 do
		local a = math.rad(90 + i * 60)
		local x, y = math.cos(a) * 1.22, cy + math.sin(a) * 1.22
		round(cylinder, x, y, 0.5, 3.48, 3.72, BRASS, 14, 0.05)
		round(cylinder, x, y, 0.2, 3.44, 3.5, rgb(190, 180, 160), 10, 0)
		round(cylinder, x, y, 0.42, 8.42, 8.47, rgb(8, 8, 8), 12, 0)
		round(loader, math.cos(a) * 1.22, math.sin(a) * 1.22, 0.46, -2.9, 0, BRASS, 12, 0.08)
		round(loader, math.cos(a) * 1.22, math.sin(a) * 1.22, 0.42, -0.02, 1, rgb(150, 92, 62), 12, 0.3)
	end
	round(loader, 0, 0, 1.9, -3.5, -2.8, rgb(30, 30, 32), 24, 0.12)
	round(loader, 0, 0, 0.7, -4.8, -3.4, rgb(120, 30, 26), 14, 0.15)
	extrude(hammer, { { -0.9, 0.9 }, { 0.5, 0.9 }, { 0.9, 2.3 }, { 0.2, 2.75 }, { -0.5, 3.1 }, { -1.7, 3.35 }, { -1.5, 2.95 }, { -0.75, 2.4 } }, side, -0.34, 0.34, 0.1, STEEL, WORN)
	extrude(trigger, TRIGGER, side, -0.34, 0.34, 0.1, STEEL)
	local wood = rgb(134, 84, 52)
	extrude(grip, { { -1.75, -2.1 }, { 3.2, -2.1 }, { 3.3, -4 }, { 2.5, -7 }, { 2.4, -11.1 }, { -3.7, -10.7 }, { -2.95, -8 }, { -2.2, -5.5 }, { -1.75, -3.2 } }, side, -1.62, 1.62, 0.74, wood, rgb(150, 104, 68))
	for _, x in { -1.68, 1.6 } do
		local screw = {}
		for i = 1, 10 do
			local a = i / 10 * math.pi * 2
			screw[i] = { 0.2 + math.cos(a) * 0.3, -5.6 + math.sin(a) * 0.3 }
		end
		extrude(grip, screw, side, x, x + 0.08, 0, rgb(150, 140, 110))
	end
	return { Frame = frame, Barrel = barrel, Cylinder = cylinder, Hammer = hammer, Trigger = trigger, Grip = grip, Loader = loader }
end

-- A stamped-steel box that empties itself in three seconds.
function Art.smg()
	local frame, body, bolt, barrel, trigger, mag, handle = solid(), solid(), solid(), solid(), solid(), solid(), solid()
	local PAINT = rgb(88, 90, 88)
	extrude(body, { { -9, -0.1 }, { 15.4, -0.1 }, { 15.4, 3.7 }, { 15, 4.1 }, { -8.6, 4.1 }, { -9, 3.7 } }, side, -1.9, 1.9, 0.24, PAINT, WORN)
	for _, x in { -1.94, 1.86 } do -- pressed ribs down the side
		for i = 0, 1 do
			box(body, x, x + 0.08, 0.7 + i * 1.5, 1.2 + i * 1.5, -7.6, 1.2, rgb(98, 100, 98), 0.03)
		end
	end
	box(body, 1.86, 1.93, 1, 3.1, 4.2, 9, rgb(12, 12, 12), 0) -- the port
	box(body, -0.28, 0.28, 4.08, 4.12, -3, 12.6, rgb(12, 12, 12), 0) -- the slot on top
	box(body, -0.9, -0.28, 4, 5.35, -8.2, -7.6, PAINT, 0.06) -- rear sight, two ears
	box(body, 0.28, 0.9, 4, 5.35, -8.2, -7.6, PAINT, 0.06)
	box(body, -0.9, 0.9, 4, 4.7, -8.2, -7.6, PAINT, 0.04)
	box(body, -0.16, 0.16, 4, 5.3, 13.6, 14.2, PAINT, 0.04) -- front post
	for _, x in { -0.95, 0.75 } do
		extrude(body, { { 13.2, 4 }, { 14.6, 4 }, { 14.4, 5.5 }, { 13.4, 5.5 } }, side, x, x + 0.2, 0.04, PAINT)
	end
	extrude(frame, { { -8.6, -0.05 }, { 14.6, -0.05 }, { 14.6, -1.2 }, { 9.8, -1.85 }, { -1.8, -1.85 }, { -8.6, -1.1 } }, side, -1.7, 1.7, 0.18, PAINT, WORN)
	extrude(frame, GRIP, side, -1.6, 1.6, 0.6, POLYMER)
	for i = 0, 15 do
		local y = -4 - i * 0.38
		local z = 0.7 + (y + 4) * 0.22
		extrude(frame, { { z - 1.5, y }, { z + 1.5, y - 0.04 }, { z + 1.5, y + 0.16 }, { z - 1.5, y + 0.2 } }, side, -1.66, 1.66, 0.05, rgb(20, 20, 21))
	end
	extrude(frame, GUARD, side, -0.6, 0.6, 0.12, PAINT, WORN)
	box(frame, -1.78, -1.5, -1.5, -0.7, 5.5, 7.4, rgb(60, 60, 60), 0.06)
	for _, x in { -1.62, 1.62 } do -- folded wire stock
		round(frame, x, -1.35, 0.26, -9.6, 5, rgb(58, 58, 60), 10, 0.06)
	end
	box(frame, -1.8, 1.8, -5.6, -1.1, -9.9, -9.4, rgb(58, 58, 60), 0.14)
	box(bolt, 1.2, 1.88, 1.05, 3.05, 3.6, 9.4, rgb(180, 178, 174), 0.08)
	tube(barrel, 0, 1.9, 0.85, 0.46, 15.2, 18.9, rgb(64, 64, 66))
	for i = 0, 8 do -- grip cuts along the top edge
		for _, x in { -1.93, 1.85 } do
			box(body, x, x + 0.08, 3.25, 3.75, -7.4 + i * 0.62, -7.1 + i * 0.62, rgb(56, 57, 57), 0)
		end
	end
	round(body, 0, 2, 1.25, -9.25, -8.95, rgb(70, 71, 71), 22, 0.1) -- cap on the back
	round(body, 0, 2, 0.5, -9.4, -9.2, STEEL, 12, 0.08)
	for i = 0, 5 do -- threads on the end
		round(barrel, 0, 1.9, 0.95, 16 + i * 0.42, 16.22 + i * 0.42, rgb(84, 84, 86), 18, 0.05)
	end
	round(barrel, 0, 1.9, 1.25, 15.2, 15.7, rgb(54, 54, 56), 20, 0.1)
	round(handle, 0, 0, 0.1, 0, 0.1, STEEL, 6, 0)
	extrude(handle, { { 9.6, 4.1 }, { 10.8, 4.1 }, { 10.8, 5 }, { 9.6, 5 } }, side, -0.75, 0.75, 0.2, STEEL, WORN)
	extrude(trigger, TRIGGER, side, -0.36, 0.36, 0.1, rgb(38, 38, 40))
	extrude(mag, { { -1.3, -1.9 }, { 2.5, -1.9 }, { -0.4, -19.2 }, { -4.2, -18.6 } }, side, -1.1, 1.1, 0.2, rgb(92, 92, 96), WORN)
	extrude(mag, { { -4.7, -18.5 }, { 0.1, -19.2 }, { 0, -19.9 }, { -4.7, -19.2 } }, side, -1.4, 1.4, 0.18, POLYMER)
	for i = 0, 2 do
		box(mag, -1.14, 1.14, -13.2 - i * 1.7, -12.9 - i * 1.7, -2.4 - i * 0.28, 0.4 - i * 0.28, rgb(38, 38, 40), 0.03)
	end
	round(mag, 0, -1.8, 0.48, -0.8, 1.3, BRASS, 12, 0.08)
	round(mag, 0, -1.8, 0.44, 1.2, 2.3, rgb(150, 92, 62), 12, 0.3)
	return { Frame = frame, Body = body, Bolt = bolt, Barrel = barrel, Trigger = trigger, Magazine = mag, Handle = handle }
end

-- What the raid team carries: black, short stock, a curved magazine, sights on posts.
function Art.rifle()
	local frame, body, barrel, guard, trigger, mag, bolt, stock = solid(), solid(), solid(), solid(), solid(), solid(), solid(), solid()
	local ALLOY, DARK = rgb(64, 65, 68), rgb(34, 34, 36)
	-- lower half: the well the magazine goes in, the grip, the guard
	extrude(frame, { { -4.2, 0.9 }, { 15.6, 0.9 }, { 15.6, -3.4 }, { 10.2, -2.9 }, { 9.6, -1.8 }, { -1.6, -1.8 }, { -4.2, -0.6 } }, side, -1.25, 1.25, 0.2, ALLOY, WORN)
	extrude(frame, GRIP, side, -1.6, 1.6, 0.66, POLYMER)
	for i = 0, 14 do
		local y = -4 - i * 0.4
		local z = 0.7 + (y + 4) * 0.22
		extrude(frame, { { z - 1.5, y }, { z + 1.5, y - 0.04 }, { z + 1.5, y + 0.16 }, { z - 1.5, y + 0.2 } }, side, -1.66, 1.66, 0.05, rgb(22, 22, 23))
	end
	extrude(frame, GUARD, side, -0.5, 0.5, 0.12, ALLOY, WORN)
	for _, at in { { -2.6, 0.1 }, { 14.6, 0.1 }, { 2.2, -0.5 } } do -- pins
		for _, x in { -1.3, 1.25 } do
			local pin = {}
			for i = 1, 10 do
				local a = i / 10 * math.pi * 2
				pin[i] = { at[1] + math.cos(a) * 0.32, at[2] + math.sin(a) * 0.32 }
			end
			extrude(frame, pin, side, x, x + 0.05, 0, rgb(98, 96, 92))
		end
	end
	box(frame, 1.2, 1.5, -1, -0.4, 8, 9, rgb(52, 52, 54), 0.08) -- magazine button
	-- upper half, with the rail along the top
	extrude(body, { { -1.5, 0.85 }, { 1.5, 0.85 }, { 1.55, 2.7 }, { 1.05, 3.5 }, { -1.05, 3.5 }, { -1.55, 2.7 } }, front, -4.2, 17.4, 0.16, ALLOY, WORN)
	for i = 0, 17 do
		box(body, -1, 1, 3.45, 3.95, -3.6 + i * 1.16, -2.95 + i * 1.16, DARK, 0.06)
	end
	box(body, 1.5, 1.6, 1.3, 2.7, 4.6, 10.8, rgb(10, 10, 10), 0) -- the port
	extrude(body, { { 3.2, 1.2 }, { 4.3, 1.2 }, { 4.3, 2.6 }, { 3.2, 2.1 } }, side, 1.4, 2.1, 0.12, ALLOY, WORN) -- what throws the brass clear of your face
	for _, x in { -0.95, 0.55 } do -- rear sight, folded up
		box(body, x, x + 0.4, 3.9, 6.3, -1.9, -1.2, DARK, 0.07)
	end
	box(body, -0.95, 0.95, 3.9, 4.7, -2.2, -0.9, DARK, 0.08)
	box(bolt, 1.42, 1.62, 1.4, 2.6, 5, 10.4, rgb(158, 156, 150), 0.04)
	-- handguard: ribs all the way down, holes along the sides
	local ring = {}
	for i = 0, 23 do
		local a = i / 24 * math.pi * 2
		ring[i + 1] = { math.cos(a) * 2.1, 0.45 + math.sin(a) * (a < math.pi and 2.75 or 3.15) }
	end
	extrude(guard, ring, front, 17.4, 36, 0.3, rgb(44, 44, 46), rgb(70, 70, 72))
	for i = 0, 9 do
		local rib = {}
		for k, p in ring do
			rib[k] = { p[1] * 1.04, (p[2] - 0.45) * 1.04 + 0.45 }
		end
		extrude(guard, rib, front, 18.6 + i * 1.7, 19.5 + i * 1.7, 0.14, rgb(36, 36, 38), rgb(60, 60, 62))
	end
	for i = 0, 14 do
		box(guard, -0.95, 0.95, 3.1, 3.95, 18 + i * 1.18, 18.65 + i * 1.18, DARK, 0.06)
	end
	tube(barrel, 0, 1.9, 0.78, 0.36, 36, 47, rgb(58, 58, 60), 20)
	tube(barrel, 0, 1.9, 1.08, 0.52, 46, 51, rgb(40, 40, 42), 20) -- flash hider
	for i = 0, 3 do
		box(barrel, -1.12, 1.12, 1.75, 2.05, 47 + i * 0.95, 47.5 + i * 0.95, rgb(8, 8, 8), 0)
	end
	extrude(barrel, { { 37.2, 1 }, { 39.6, 1 }, { 39, 5.2 }, { 37.8, 5.2 } }, side, -0.5, 0.5, 0.12, DARK, WORN) -- front sight
	box(barrel, -0.13, 0.13, 5.1, 6.15, 38.2, 38.6, DARK, 0.03)
	for _, x in { -0.75, 0.5 } do
		extrude(barrel, { { 37.6, 4.9 }, { 39.2, 4.9 }, { 39, 6.5 }, { 37.8, 6.5 } }, side, x, x + 0.25, 0.05, DARK)
	end
	-- short stock, pushed all the way in
	round(stock, 0, 1.6, 1.05, -9, -4.1, rgb(48, 48, 50), 20, 0.1)
	extrude(stock, { { -5.4, 2.9 }, { -13, 2.9 }, { -13.6, 2.5 }, { -13.6, -5.4 }, { -12.4, -5.6 }, { -10.6, -1.4 }, { -5.4, 0.2 } }, side, -1.3, 1.3, 0.34, POLYMER, rgb(70, 70, 72))
	box(stock, -1.35, 1.35, -5.4, 2.7, -14.3, -13.5, rgb(24, 24, 25), 0.2)
	extrude(trigger, TRIGGER, side, -0.34, 0.34, 0.1, rgb(38, 38, 40))
	extrude(mag, { { 10.2, -1 }, { 15.2, -1 }, { 15.6, -6 }, { 16.8, -10.6 }, { 18.2, -14.4 }, { 13.2, -15.8 }, { 11.5, -11.4 }, { 10.5, -6.4 } }, side, -0.95, 0.95, 0.2, rgb(70, 71, 74), WORN)
	for _, x in { -0.99, 0.95 } do -- ribs pressed into it
		for i = 0, 1 do
			extrude(mag, { { 11.6 + i * 1.8, -3 }, { 12.1 + i * 1.8, -3 }, { 12.6 + i * 1.8, -7.6 }, { 14.6 + i * 1.8, -13.6 }, { 14 + i * 1.8, -13.7 }, { 12 + i * 1.8, -7.6 } }, side, x, x + 0.04, 0, rgb(44, 45, 48))
		end
	end
	round(mag, 0, -0.9, 0.42, 10.6, 13.2, BRASS, 12, 0.08)
	round(mag, 0, -0.9, 0.3, 13.1, 14.7, rgb(150, 92, 62), 12, 0.2)
	return { Frame = frame, Body = body, Barrel = barrel, Guard = guard, Trigger = trigger, Magazine = mag, Bolt = bolt, Stock = stock }
end

-- Two wires and fifty thousand volts. Yellow, so everybody knows it isn't the other one.
function Art.taser()
	local slide, frame, trigger, mag, dots, barrel = solid(), solid(), solid(), solid(), solid(), solid()
	local YELLOW, DARK = rgb(186, 152, 34), rgb(38, 38, 40)
	extrude(slide, { { -1.8, -0.1 }, { 12.8, -0.1 }, { 12.8, 2.9 }, { 11, 3.2 }, { 0.6, 3.2 }, { -1.9, 2.2 } }, side, -1.5, 1.5, 0.34, YELLOW, rgb(206, 180, 90))
	for _, x in { -1.54, 1.5 } do
		for i = 0, 3 do
			box(slide, x, x + 0.04, 0.6, 2.3, 1 + i * 0.8, 1.3 + i * 0.8, DARK, 0)
		end
		box(slide, x, x + 0.04, 0.8, 2.2, 6, 10.4, DARK, 0)
	end
	box(slide, -0.8, 0.8, 3.1, 3.8, 0.4, 1.2, DARK, 0.06)
	box(slide, -0.2, 0.2, 3.1, 3.8, 10.6, 11.2, DARK, 0.04)
	extrude(frame, { { -1.8, 0 }, { 12, 0 }, { 12, -1.4 }, { 9.4, -1.95 }, { 4, -1.95 }, { -1.9, -1.75 } }, side, -1.3, 1.3, 0.2, DARK)
	extrude(frame, GRIP, side, -1.6, 1.6, 0.72, DARK)
	extrude(frame, GUARD, side, -0.6, 0.6, 0.14, DARK)
	extrude(trigger, TRIGGER, side, -0.36, 0.36, 0.1, rgb(140, 110, 30))
	extrude(barrel, { { -1.6, -0.5 }, { 1.6, -0.5 }, { 1.6, 2.9 }, { -1.6, 2.9 } }, front, 12.8, 16.4, 0.3, rgb(52, 52, 54))
	for _, y in { 0.4, 2 } do -- where the two probes sit
		round(barrel, 0, y, 0.5, 16.36, 16.46, rgb(8, 8, 8), 14, 0)
	end
	extrude(mag, { { -3.6, -10.35 }, { 2.1, -10.95 }, { 2, -11.9 }, { -3.6, -11.2 } }, side, -1.5, 1.5, 0.22, YELLOW)
	extrude(mag, { { -1.3, -3 }, { 2.3, -3 }, { 1.3, -10.9 }, { -3, -10.4 } }, side, -0.95, 0.95, 0.2, DARK)
	round(dots, 0, 3.5, 0.13, 10.56, 10.62, rgb(120, 220, 120), 10, 0)
	return { Slide = slide, Frame = frame, Trigger = trigger, Magazine = mag, Dots = dots, Barrel = barrel }
end

-- Short pump, taped grip, no stock.
function Art.shotgun()
	local frame, body, barrel, pump, trigger, shell, grip = solid(), solid(), solid(), solid(), solid(), solid(), solid()
	local arch = { { -1.5, -1.2 }, { 1.5, -1.2 }, { 1.5, 1.9 } } -- round on top, flat on the sides
	for i = 1, 9 do
		local a = i / 10 * math.pi
		table.insert(arch, { math.cos(a) * 1.5, 1.95 + math.sin(a) * 1.5 })
	end
	table.insert(arch, { -1.5, 1.9 })
	extrude(body, arch, front, 1.6, 14.2, 0.14, BLUED, WORN)
	extrude(body, { { -3.2, -1.2 }, { 1.8, -1.2 }, { 1.8, 3.2 }, { 0.6, 3.1 }, { -1.6, 1.9 }, { -3.3, 0.5 } }, side, -1.32, 1.32, 0.5, BLUED, WORN)
	box(body, -0.42, 0.42, 3.3, 3.62, 2, 14, BLUED, 0.05) -- rib along the top, cut so it doesn't shine in your eye
	for i = 0, 21 do
		box(body, -0.44, 0.44, 3.6, 3.68, 2.3 + i * 0.53, 2.55 + i * 0.53, rgb(58, 59, 62), 0)
	end
	for i = 0, 1 do -- long lines pressed into the sides
		for _, x in { -1.54, 1.5 } do
			box(body, x, x + 0.04, 1.4 - i * 1.9, 1.5 - i * 1.9, 2.4, 13.4, rgb(50, 51, 54), 0)
		end
	end
	round(body, 1.5, 0.2, 0.34, 4.2, 4.9, STEEL, 12, 0.06)
	box(body, 1.44, 1.53, 0.75, 1.95, 5.4, 11.6, rgb(170, 168, 162), 0.03) -- bolt in the port
	box(body, -0.7, 0.7, -1.26, -1.18, 8.6, 13.6, rgb(10, 10, 10), 0) -- where shells go in
	for _, z in { 1.2, 6.2 } do
		for _, x in { -1.54, 1.5 } do
			local pin = {}
			for i = 1, 10 do
				local a = i / 10 * math.pi * 2
				pin[i] = { z + math.cos(a) * 0.28, -0.4 + math.sin(a) * 0.28 }
			end
			extrude(body, pin, side, x, x + 0.05, 0, rgb(96, 94, 90))
		end
	end
	extrude(frame, { { -2.2, -1.1 }, { 11, -1.1 }, { 10.6, -1.95 }, { -2, -1.95 } }, side, -1.1, 1.1, 0.16, POLYMER)
	extrude(frame, GUARD, side, -0.62, 0.62, 0.14, POLYMER)
	extrude(grip, GRIP, side, -1.62, 1.62, 0.7, rgb(30, 29, 28))
	for i = 0, 5 do -- tape wound around it
		local y = -4.2 - i * 1.02
		local z = 0.6 + (y + 4) * 0.2
		extrude(grip, { { z - 3.15, y + 0.5 }, { z + 2.75, y + 0.06 }, { z + 2.75, y - 0.84 }, { z - 3.15, y - 0.4 } }, side, -1.68, 1.68, 0.5, i % 2 == 0 and rgb(38, 37, 36) or rgb(44, 43, 41))
	end
	tube(barrel, 0, 2.05, 1.12, 0.86, 14, 50, BLUED, 24)
	tube(barrel, 0, -0.45, 1.16, 0.2, 14, 45.5, BLUED, 24)
	round(barrel, 0, -0.45, 1.36, 43.8, 46.4, rgb(46, 47, 50), 24, 0.16) -- tube cap
	extrude(barrel, { { -1.3, 1.4 }, { 1.3, 1.4 }, { 1.45, -0.4 }, { -1.45, -0.4 } }, front, 42, 43.2, 0.1, BLUED, WORN)
	box(barrel, -0.14, 0.14, 3.1, 3.7, 48.1, 49.1, BLUED, 0.04) -- bead, on a post
	round(barrel, 0, 3.95, 0.34, 48.2, 49, rgb(222, 170, 84), 14, 0.1)
	local ring = {}
	for i = 0, 27 do
		local a = i / 28 * math.pi * 2
		ring[i + 1] = { math.cos(a) * 2.15, -0.75 + math.sin(a) * (a < math.pi and 1.35 or 2.05) }
	end
	local wood = rgb(122, 78, 48)
	extrude(pump, ring, front, 20, 33, 0.4, wood, rgb(140, 96, 62))
	for i = 0, 8 do
		local rib = {}
		for k, p in ring do
			rib[k] = { p[1] * 1.035, (p[2] + 0.75) * 1.035 - 0.75 }
		end
		extrude(pump, rib, front, 21.3 + i * 1.2, 21.9 + i * 1.2, 0.12, rgb(78, 46, 27), rgb(130, 88, 56))
	end
	for _, x in { -1.1, 0.95 } do -- action bars
		box(pump, x, x + 0.15, -1.2, -0.5, 12.4, 20.2, rgb(88, 88, 90), 0.03)
	end
	extrude(trigger, TRIGGER, side, -0.36, 0.36, 0.1, rgb(60, 60, 62))
	round(shell, 0, 0, 1, -3.1, -2, BRASS, 18, 0.1)
	round(shell, 0, 0, 0.94, -2, 3, rgb(126, 26, 22), 18, 0.16)
	round(shell, 0, 0, 0.55, 2.98, 3.02, rgb(86, 16, 14), 12, 0)
	return { Frame = frame, Body = body, Barrel = barrel, Pump = pump, Trigger = trigger, Shell = shell, Grip = grip }
end

-- A pocket pistol: nickel worn off at the corners, seven little rounds.
function Art.deuce()
	local slide, frame, trigger, mag, barrel = solid(), solid(), solid(), solid(), solid()
	local NICKEL, DARK = rgb(158, 154, 146), rgb(42, 42, 44)
	extrude(slide, { { -0.95, 0.02 }, { 0.95, 0.02 }, { 0.95, 1.2 }, { 0.6, 1.75 }, { -0.6, 1.75 }, { -0.95, 1.2 } }, front, -1.2, 10, 0.16, NICKEL, rgb(112, 92, 66))
	for i = 0, 5 do
		for _, x in { -0.98, 0.93 } do
			box(slide, x, x + 0.05, 0.25, 1.15, -0.7 + i * 0.42, -0.5 + i * 0.42, rgb(64, 62, 58), 0)
		end
	end
	box(slide, 0.35, 0.97, 0.7, 1.77, 4.6, 6.6, rgb(26, 26, 27), 0.03)
	box(slide, -0.5, -0.16, 1.7, 2.15, -0.5, 0.1, DARK, 0.04)
	box(slide, 0.16, 0.5, 1.7, 2.15, -0.5, 0.1, DARK, 0.04)
	extrude(slide, { { 8.8, 1.7 }, { 9.6, 1.7 }, { 9.5, 2.15 }, { 9.2, 2.15 } }, side, -0.13, 0.13, 0.03, DARK)
	tube(barrel, 0, 0.9, 0.46, 0.27, 8.6, 10.5, STEEL, 16)
	extrude(frame, { { -1.4, -0.04 }, { 9.8, -0.04 }, { 9.8, -1.1 }, { 9, -1.5 }, { 4, -1.8 }, { -1.8, -1.6 }, { -2.2, -0.8 } }, side, -0.95, 0.95, 0.16, NICKEL, rgb(112, 92, 66))
	extrude(frame, { { -1.5, -1.2 }, { 4.1, -1.2 }, { 3.9, -2.8 }, { 3.35, -4 }, { 2.36, -8.8 }, { -3.15, -8.4 }, { -2.95, -8 }, { -2.2, -5.5 }, { -1.55, -3.2 } }, side, -1.05, 1.05, 0.3, NICKEL, rgb(112, 92, 66))
	for _, x in { -1.5, 1 } do -- plastic panels, one of them on with a hardware-store screw
		extrude(frame, { { -1.1, -2.2 }, { 3.2, -2.2 }, { 2.9, -4.4 }, { 2, -8.2 }, { -2.6, -7.8 }, { -1.8, -5 } }, side, x, x + 0.5, 0.16, DARK, rgb(66, 66, 68))
		for i = 0, 8 do
			local y = -3 - i * 0.55
			local z = 0.6 + (y + 4) * 0.22
			extrude(frame, { { z - 1.4, y }, { z + 1.6, y }, { z + 1.6, y + 0.22 }, { z - 1.4, y + 0.22 } }, side, x - 0.04, x + 0.54, 0.03, rgb(24, 24, 25))
		end
	end
	extrude(frame, GUARD, side, -0.42, 0.42, 0.12, NICKEL, rgb(112, 92, 66))
	extrude(trigger, TRIGGER, side, -0.3, 0.3, 0.1, DARK)
	extrude(mag, { { -1, -1.9 }, { 2.4, -1.9 }, { 1.5, -8.7 }, { -2.4, -8.4 } }, side, -0.75, 0.75, 0.14, rgb(84, 84, 86), WORN)
	extrude(mag, { { -3, -8.35 }, { 2.5, -8.8 }, { 3, -9.5 }, { -3, -9.1 } }, side, -1.15, 1.15, 0.2, DARK)
	round(mag, 0, -1.8, 0.32, -0.6, 1, BRASS, 10, 0.06)
	round(mag, 0, -1.8, 0.28, 0.9, 1.7, rgb(120, 116, 110), 10, 0.2)
	return { Slide = slide, Frame = frame, Trigger = trigger, Magazine = mag, Barrel = barrel }
end

-- The expensive one: long, two colours, cuts in the slide, twenty in the magazine.
function Art.sevens()
	local slide, frame, trigger, mag, dots, barrel = solid(), solid(), solid(), solid(), solid(), solid()
	local GREY, TAN, DARK = rgb(98, 99, 104), rgb(122, 106, 84), rgb(34, 34, 36)
	extrude(slide, { { -1.3, 0.02 }, { 1.3, 0.02 }, { 1.3, 1.5 }, { 0.85, 2.6 }, { -0.85, 2.6 }, { -1.3, 1.5 } }, front, -1.2, 19.4, 0.2, GREY, WORN)
	box(slide, 0.15, 1.32, 1.25, 2.62, 8, 11, STEEL, 0.04)
	for i = 0, 2 do -- windows over the barrel
		for _, x in { -1.33, 1.27 } do
			extrude(slide, { { 12.2 + i * 2, 0.75 }, { 13.3 + i * 2, 0.75 }, { 13.8 + i * 2, 1.5 }, { 12.7 + i * 2, 1.5 } }, side, x, x + 0.06, 0, rgb(12, 12, 13))
		end
	end
	for i = 0, 6 do
		for _, x in { -1.36, 1.28 } do
			local z = -0.5 + i * 0.6
			extrude(slide, { { z, 0.3 }, { z + 0.26, 0.3 }, { z + 0.66, 1.5 }, { z + 0.4, 1.5 } }, side, x, x + 0.08, 0, rgb(50, 50, 53))
		end
	end
	box(slide, -1, 1, 2.55, 2.85, 0, 1.5, DARK, 0.06)
	box(slide, -1, -0.3, 2.8, 3.35, 0.2, 1.2, DARK, 0.05)
	box(slide, 0.3, 1, 2.8, 3.35, 0.2, 1.2, DARK, 0.05)
	box(slide, -0.19, 0.19, 2.55, 3.35, 17.8, 18.6, DARK, 0.04)
	for _, d in { { -0.64, 3.1, 0.19 }, { 0.64, 3.1, 0.19 }, { 0, 3.1, 17.79 } } do
		round(dots, d[1], d[2], 0.14, d[3] - 0.02, d[3] + 0.04, rgb(226, 120, 60), 10, 0)
	end
	tube(barrel, 0, 1.15, 0.72, 0.4, 16, 20.6, STEEL)
	tube(barrel, 0, 1.15, 1.02, 0.42, 20.2, 22.6, DARK) -- what keeps it from climbing
	for i = 0, 1 do
		box(barrel, -0.5, 0.5, 2, 2.2, 20.7 + i * 0.9, 21.2 + i * 0.9, rgb(8, 8, 8), 0)
	end
	extrude(frame, { { -1.9, -0.04 }, { 18.9, -0.04 }, { 18.9, -1.5 }, { 18.2, -2 }, { 9.4, -2 }, { 4, -1.95 }, { -1.9, -1.75 }, { -2.9, -1.1 }, { -2.7, -0.6 } }, side, -1.25, 1.25, 0.18, TAN, rgb(146, 130, 106))
	for i = 0, 3 do
		box(frame, -1.05, 1.05, -2.4, -1.8, 11 + i * 1.8, 12.1 + i * 1.8, TAN, 0.08)
	end
	extrude(frame, GRIP, side, -1.6, 1.6, 0.7, TAN, rgb(146, 130, 106))
	for i = 0, 8 do
		local y = -4.1 - i * 0.66
		local z = 0.7 + (y + 4) * 0.22
		extrude(frame, { { z - 1.7, y }, { z + 1.7, y - 0.04 }, { z + 1.7, y + 0.34 }, { z - 1.7, y + 0.38 } }, side, -1.67, 1.67, 0.06, rgb(92, 80, 64))
	end
	extrude(frame, GUARD, side, -0.6, 0.6, 0.14, TAN, rgb(146, 130, 106))
	box(frame, -1.5, -1.1, -0.9, -0.3, 2.8, 6.8, DARK, 0.08)
	box(frame, -1.74, -1.2, -2.8, -2, 3, 3.9, DARK, 0.1)
	extrude(trigger, TRIGGER, side, -0.36, 0.36, 0.1, rgb(146, 66, 40))
	extrude(mag, { { -1.3, -1.9 }, { 2.7, -1.9 }, { 1.2, -12.6 }, { -3.2, -12 } }, side, -1.02, 1.02, 0.2, rgb(82, 82, 86), WORN)
	extrude(mag, { { -3.9, -10.5 }, { 2.1, -11.1 }, { 1.7, -13.8 }, { -4.2, -13.2 } }, side, -1.5, 1.5, 0.24, DARK)
	round(mag, 0, -1.8, 0.42, -0.8, 1.5, BRASS, 12, 0.08)
	round(mag, 0, -1.8, 0.28, 1.4, 2.5, rgb(150, 92, 62), 12, 0.2)
	return { Slide = slide, Frame = frame, Trigger = trigger, Magazine = mag, Dots = dots, Barrel = barrel }
end

-- Stamped steel and scuffed wood. long = with the stock and the full barrel.
local function carbine(long)
	local frame, body, barrel, guard, trigger, mag, bolt, stock, grip = solid(), solid(), solid(), solid(), solid(), solid(), solid(), solid(), solid()
	local STAMPED, DARK = rgb(78, 78, 80), rgb(40, 40, 42)
	local WOOD, LIGHT = long and rgb(126, 72, 40) or rgb(74, 50, 36), long and rgb(156, 104, 66) or rgb(112, 84, 62)
	extrude(body, { { -5.4, -0.9 }, { 16, -0.9 }, { 16, 3 }, { -5.4, 3 } }, side, -1.5, 1.5, 0.18, STAMPED, WORN)
	local cover = { { -1.42, 2.8 }, { 1.42, 2.8 } } -- the lid on top
	for i = 0, 10 do
		local a = i / 10 * math.pi
		table.insert(cover, { math.cos(a) * 1.42, 3.2 + math.sin(a) * 1.35 })
	end
	extrude(body, cover, front, -5, 13.6, 0.14, STAMPED, WORN)
	for i = 0, 2 do
		local rib = {}
		for k, p in cover do
			rib[k] = { p[1] * 1.04, (p[2] - 2.8) * 1.04 + 2.8 }
		end
		extrude(body, rib, front, -3.4 + i * 1.5, -2.8 + i * 1.5, 0.06, STAMPED, WORN)
	end
	box(body, 1.38, 1.56, 2.1, 3.6, 5.6, 11.4, rgb(10, 10, 10), 0)
	extrude(body, { { 0.6, 0.3 }, { 1.4, 0.1 }, { 9.8, 1.6 }, { 9.7, 2 }, { 1, 1.1 } }, side, 1.5, 1.66, 0.05, DARK, WORN) -- the long lever
	extrude(body, { { 10.6, 0.1 }, { 14.6, 0.1 }, { 14.6, 1.7 }, { 10.6, 1.7 } }, side, 1.48, 1.53, 0, rgb(58, 58, 60))
	extrude(body, { { 10.6, 0.1 }, { 14.6, 0.1 }, { 14.6, 1.7 }, { 10.6, 1.7 } }, side, -1.53, -1.48, 0, rgb(58, 58, 60))
	for _, at in { { -4.4, 0.4 }, { -3, 2 }, { 2.4, -0.2 }, { 5.4, -0.2 }, { 15.2, 2.2 }, { 15.2, -0.2 } } do -- rivets
		for _, x in { -1.56, 1.48 } do
			local ring = {}
			for i = 1, 10 do
				local a = i / 10 * math.pi * 2
				ring[i] = { at[1] + math.cos(a) * 0.26, at[2] + math.sin(a) * 0.26 }
			end
			extrude(body, ring, side, x, x + 0.08, 0.02, rgb(112, 110, 106))
		end
	end
	extrude(body, { { 13.4, 2.8 }, { 19.4, 2.8 }, { 19.4, 4.4 }, { 18.4, 5 }, { 14.6, 5 }, { 13.4, 4.2 } }, side, -1.1, 1.1, 0.16, DARK, WORN) -- rear sight and its ramp
	extrude(body, { { 13.6, 4.9 }, { 18.2, 4.9 }, { 18.2, 5.15 }, { 13.6, 5.5 } }, side, -0.7, 0.7, 0.06, DARK)
	for _, x in { -0.7, 0.24 } do
		box(body, x, x + 0.46, 5.3, 5.95, 13.5, 14, DARK, 0.05)
	end
	box(body, -1.25, 1.25, -1.7, 2.9, 15.4, 19, DARK, 0.14) -- where the barrel goes in
	extrude(frame, { { -5.2, -0.85 }, { 10.2, -0.85 }, { 10, -1.95 }, { -1.8, -1.95 }, { -5.2, -1.4 } }, side, -1.2, 1.2, 0.16, STAMPED, WORN)
	extrude(frame, GUARD, side, -0.5, 0.5, 0.12, STAMPED, WORN)
	extrude(frame, { { 9.1, -1.6 }, { 9.9, -1.6 }, { 9.6, -4 }, { 9, -4 } }, side, -0.55, 0.55, 0.08, DARK, WORN) -- lets the magazine go
	extrude(grip, GRIP, side, -1.6, 1.6, 0.72, long and WOOD or DARK, long and LIGHT or rgb(70, 70, 72))
	if not long then -- tape
		for i = 0, 5 do
			local y = -4.4 - i * 0.98
			local z = 0.6 + (y + 4) * 0.2
			extrude(grip, { { z - 3.15, y + 0.5 }, { z + 2.75, y + 0.06 }, { z + 2.75, y - 0.8 }, { z - 3.15, y - 0.36 } }, side, -1.67, 1.67, 0.5, i % 2 == 0 and rgb(58, 56, 52) or rgb(48, 46, 43))
		end
	end
	local low, high = {}, { { -1.35, 2.6 }, { 1.35, 2.6 } }
	for i = 0, 23 do
		local a = i / 24 * math.pi * 2
		low[i + 1] = { math.cos(a) * 2, -0.4 + math.sin(a) * (a < math.pi and 1.9 or 2.35) }
	end
	for i = 0, 8 do
		local a = i / 8 * math.pi
		table.insert(high, { math.cos(a) * 1.35, 3.3 + math.sin(a) * 1.25 })
	end
	extrude(guard, low, front, 18.6, 33, 0.4, WOOD, LIGHT)
	extrude(guard, high, front, 19.6, 31.4, 0.3, WOOD, LIGHT)
	for i = 0, 2 do -- the grooves your fingers go in
		for _, x in { -2.03, 1.97 } do
			box(guard, x, x + 0.06, -1.1 + i * 0.55, -0.9 + i * 0.55, 21, 30.6, rgb(48, 30, 20), 0)
		end
	end
	local gas = long and 45 or 36 -- where the gas block is
	extrude(barrel, { { 32.6, -2.3 }, { 34, -2.1 }, { 34, 4.4 }, { 32.6, 4.4 } }, side, -1.5, 1.5, 0.16, DARK, WORN)
	tube(barrel, 0, 3.5, 0.82, 0.3, 31, gas + 1.6, STAMPED, 18)
	extrude(barrel, { { gas - 1.4, 1 }, { gas + 1.4, 1 }, { gas + 2, 4.3 }, { gas - 0.4, 4.4 } }, side, -0.8, 0.8, 0.16, DARK, WORN)
	local tip = long and 56 or 41
	tube(barrel, 0, 1.9, 0.78, 0.38, 30, tip, rgb(64, 64, 66), 20)
	round(barrel, 0, 0.35, 0.24, 33, tip - 2, rgb(84, 84, 86), 10, 0.05)
	local post = long and 51 or 38.8 -- the front sight
	extrude(barrel, { { post - 1.5, 1 }, { post + 1.3, 1 }, { post + 0.8, 4.4 }, { post - 0.8, 4.6 } }, side, -0.62, 0.62, 0.14, DARK, WORN)
	box(barrel, -0.14, 0.14, 4.3, 5.75, post - 0.2, post + 0.2, DARK, 0.03)
	for _, x in { -0.85, 0.6 } do
		extrude(barrel, { { post - 0.8, 4.2 }, { post + 0.8, 4.2 }, { post + 0.6, 6.1 }, { post - 0.6, 6.1 } }, side, x, x + 0.25, 0.05, DARK)
	end
	if long then
		local cut = { { tip - 0.6, 0.7 }, { tip + 4, 0.7 }, { tip + 2.2, 3.1 }, { tip - 0.6, 3.1 } } -- slanted end
		extrude(barrel, cut, side, -1.1, 1.1, 0.4, DARK, WORN)
		round(barrel, 0, 1.9, 0.55, tip + 2, tip + 3.16, rgb(6, 6, 6), 14, 0)
	else
		round(barrel, 0, 1.9, 1.35, tip - 0.6, tip + 4.4, DARK, 22, 0.3) -- a fat can on the end that only makes it louder
		round(barrel, 0, 1.9, 1.62, tip + 4, tip + 5.8, DARK, 22, 0.2)
		round(barrel, 0, 1.9, 1.15, tip + 5.7, tip + 5.84, rgb(6, 6, 6), 18, 0)
	end
	box(bolt, 1.2, 1.5, 2.2, 3.5, 5.8, 11.2, rgb(150, 148, 142), 0.05)
	extrude(bolt, { { 9.6, 2.7 }, { 10.6, 2.7 }, { 10.5, 3.4 }, { 9.7, 3.4 } }, side, 1.4, 3.3, 0.14, rgb(130, 128, 124), WORN)
	extrude(trigger, TRIGGER, side, -0.34, 0.34, 0.1, DARK)
	extrude(mag, { { 10.6, -0.6 }, { 15.4, -0.6 }, { 15.9, -4.6 }, { 17.2, -8.8 }, { 19.4, -12.8 }, { 22.2, -16 }, { 18.6, -18.8 }, { 15.2, -15 }, { 12.6, -10.4 }, { 11.2, -5.6 } },
		side, -1.02, 1.02, 0.22, long and rgb(112, 62, 38) or rgb(66, 66, 69), long and rgb(140, 88, 58) or WORN)
	for _, x in { -1.07, 1.01 } do -- ribs
		for i = 0, 2 do
			local z = i * 1.25
			extrude(mag, { { 11.7 + z, -2.6 }, { 12.2 + z, -2.6 }, { 12.7 + z, -6 }, { 14.1 + z, -10.4 }, { 16.6 + z, -14.4 }, { 16.1 + z, -14.8 }, { 13.6 + z, -10.6 }, { 12.2 + z, -6 } }, side, x, x + 0.06, 0, long and rgb(86, 46, 28) or rgb(42, 42, 45))
		end
	end
	round(mag, 0, -0.5, 0.44, 10.8, 13.4, BRASS, 12, 0.08)
	round(mag, 0, -0.5, 0.32, 13.3, 15, rgb(150, 92, 62), 12, 0.2)
	local out = { Frame = frame, Body = body, Barrel = barrel, Guard = guard, Trigger = trigger, Magazine = mag, Bolt = bolt, Grip = grip }
	if long then
		extrude(stock, { { -5.2, 2.6 }, { -7.6, 2.5 }, { -18, 1.4 }, { -18.8, -6 }, { -17.4, -6.4 }, { -9.4, -2 }, { -5.2, -0.9 } }, side, -1.35, 1.35, 0.5, WOOD, LIGHT)
		extrude(stock, { { -17.9, 1.6 }, { -18.6, 1.6 }, { -19.4, -6.2 }, { -18.7, -6.4 } }, side, -1.4, 1.4, 0.14, DARK, WORN)
		out.Stock = stock
	else
		box(body, -1.3, 1.3, -0.7, 2.8, -6, -5.3, DARK, 0.12) -- a plate where the stock used to be
		round(body, 0, 1, 0.5, -6.6, -5.9, STEEL, 12, 0.08)
	end
	return out
end
function Art.chopper()
	return carbine(false)
end
function Art.kay()
	return carbine(true)
end

-- A kitchen-drawer hunting knife: wood handle, three pins, an edge somebody looks after.
function Art.knife()
	local frame, blade = solid(), solid()
	local WOOD = rgb(124, 76, 44)
	extrude(frame, { { -1.5, -0.2 }, { 1.4, -0.2 }, { 1.1, -2 }, { 1.45, -5 }, { 1.1, -8 }, { 1.7, -10.6 }, { 0.9, -11.4 }, { -1.9, -11 }, { -1.5, -8 }, { -1.8, -5 }, { -1.4, -2 } }, side, -0.95, 0.95, 0.5, WOOD, rgb(152, 104, 68))
	for _, y in { -1.8, -5.2, -9.2 } do
		for _, x in { -1, 0.94 } do
			local pin = {}
			for i = 1, 12 do
				local a = i / 12 * math.pi * 2
				pin[i] = { -0.1 + math.cos(a) * 0.3, y + math.sin(a) * 0.3 }
			end
			extrude(frame, pin, side, x, x + 0.06, 0, rgb(170, 160, 136))
		end
	end
	extrude(blade, { { -2, -0.35 }, { 2.3, -0.35 }, { 2.5, 0.15 }, { 2, 0.5 }, { -1.8, 0.5 } }, side, -0.8, 0.8, 0.16, rgb(120, 118, 112), WORN) -- guard
	extrude(blade, { { -1.45, 0.4 }, { 0.75, 0.4 }, { 0.85, 11.5 }, { 0.1, 14.4 }, { -1.1, 17.2 }, { -1.3, 14 }, { -1.5, 11 } }, side, -0.2, 0.2, 0.05, rgb(104, 104, 106), rgb(150, 148, 144))
	extrude(blade, { { 0.6, 1.4 }, { 1.6, 1.4 }, { 1.75, 6 }, { 1.7, 11 }, { 0.9, 14.4 }, { -1.05, 17.6 }, { 0, 14.2 }, { 0.75, 11.4 } }, side, -0.11, 0.11, 0.04, rgb(206, 206, 204), rgb(226, 226, 224))
	return { Frame = frame, Blade = blade }
end

-- A shank: a toothbrush handle ground to a point on a cell floor, tape wrapped round the grip.
function Art.shank()
	local frame, blade = solid(), solid()
	local PLAST, TAPE = rgb(64, 96, 128), rgb(46, 46, 48)
	extrude(frame, { { -0.7, -0.2 }, { 0.7, -0.2 }, { 0.8, -6 }, { 0.75, -10.6 }, { 0.3, -11.2 }, { -0.4, -11.2 }, { -0.8, -10.6 }, { -0.8, -6 } }, side, -0.42, 0.42, 0.18, PLAST, rgb(96, 128, 156))
	extrude(frame, { { -0.98, -1.4 }, { 0.98, -1.2 }, { 1.02, -4.4 }, { 0.96, -7.8 }, { -0.98, -8 }, { -1.04, -4.6 } }, side, -0.62, 0.62, 0.22, TAPE, rgb(70, 70, 72))
	extrude(blade, { { -0.72, -0.1 }, { 0.72, -0.1 }, { 0.62, 4.8 }, { 0.22, 9.4 }, { -0.12, 10.2 }, { -0.5, 6.4 } }, side, -0.36, 0.36, 0.05, PLAST, rgb(178, 190, 198))
	return { Frame = frame, Blade = blade }
end

-- A spent shotgun shell.
function Art.hull()
	local s = solid()
	round(s, 0, 0, 1, -3.1, -2, BRASS, 14, 0.1)
	round(s, 0, 0, 0.94, -2, 3.2, rgb(126, 26, 22), 14, 0.1)
	round(s, 0, 0, 0.8, 3.18, 3.24, rgb(30, 14, 12), 12, 0)
	return { Hull = s }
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
	RightFist = function() -- around something thinner that points up, like a knife
		local fingers = {}
		for i, y in { -3.2, -5.05, -6.85, -8.5 } do
			local r = i == 4 and 0.82 or 0.93
			table.insert(fingers, { { 2.5, y + 0.3, -1.7, r + 0.2 }, { 2.9, y + 0.1, 0.5, r + 0.08 }, { 2, y, 2.35, r }, { 0.1, y, 2.6, r - 0.04 }, { -1.65, y + 0.05, 1.3, r - 0.1 }, { -1.9, y + 0.1, -0.5, r - 0.2 } })
		end
		return {
			palm = {
				{ { 1.8, -8.3, -3.1, 1.35 }, { 1.1, -3.4, -2.7, 1.3 }, { 0, -2.4, -2.5, 1.05 } },
				{ { 2.6, -3.5, -1.8, 1.25 }, { 2.6, -8.2, -2, 1.2 } },
				{ { 1.8, -3.6, -2.8, 1.2 }, { 2.2, -8, -3.2, 1.3 } },
			},
			fingers = fingers,
			thumb = { { 0, -2.5, -2.6, 1.1 }, { -2, -2.4, -1.2, 0.98 }, { -2.9, -2.7, 1, 0.84 }, { -2, -3, 3.1, 0.72 } },
			nails = { { -2.5, -2.5, 3.2 } },
			arm = { { 2, -8, -3.4, 1.7 }, { 2.4, -10.8, -5.2, 1.95 }, { 3.8, -16, -9, 2.35 }, { 8, -30, -19, 3.5 } },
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
	LeftPump = function()
		local fingers = {}
		for i, z in { 28.7, 27, 25.3, 23.7 } do
			local r = i == 4 and 0.8 or 0.92
			table.insert(fingers, { { -0.9, -4.2, z, r + 0.2 }, { 1.2, -4.15, z + 0.2, r + 0.08 }, { 3, -2.9, z + 0.3, r }, { 3.25, -0.9, z + 0.2, r - 0.04 }, { 2.7, 0.55, z, r - 0.16 } })
		end
		return {
			palm = {
				{ { -1.3, -4.1, 28.6, 1.25 }, { -1.5, -4.2, 23.4, 1.35 } },
				{ { -2.5, -3.5, 28, 1.1 }, { -2.7, -3.7, 23, 1.35 } },
			},
			fingers = fingers,
			thumb = { { -2.6, -3.7, 22.8, 1.25 }, { -3.5, -2.3, 24.6, 0.98 }, { -3.4, -0.7, 26.8, 0.84 }, { -2.8, 0.4, 28.6, 0.7 } },
			nails = { { -2.9, 1.05, 28.7 }, { 3, 1.1, 28.7 }, { 3, 1.1, 27 }, { 3, 1.1, 25.3 }, { 3, 1, 23.7 } },
			arm = { { -2.4, -4.3, 21.4, 1.7 }, { -3.3, -5.4, 17.8, 1.95 }, { -5.6, -8, 10.6, 2.35 }, { -13.5, -16.5, -7, 3.5 } },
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

-- step = how fine the mesh is (bigger = fewer triangles)
function Art.hand(name, step)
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
	return { [step and name .. "Far" or name] = skin(distance, low, high, step or 0.44, paint) }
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
-- skins = { [part name] = { Material, MaterialVariant name } }
function Art.parts(shapes, scale, upload, skins)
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
		if skins and skins[name] then
			part.Material, part.MaterialVariant = skins[name][1], skins[name][2]
		end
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

-- What each piece is made of. The surfaces come from CityArt (gunSteel, gunPolymer, ...).
local STEELY = { Enum.Material.Metal, "GunSteel" }
local PLASTIC = { Enum.Material.SmoothPlastic, "GunPolymer" }
local WOODEN = { Enum.Material.SmoothPlastic, "GunWood" }
local SKINS = {
	Pistol = { Slide = STEELY, Barrel = STEELY, Magazine = STEELY, Frame = PLASTIC, Trigger = PLASTIC },
	Revolver = { Frame = STEELY, Barrel = STEELY, Cylinder = STEELY, Hammer = STEELY, Trigger = STEELY, Grip = WOODEN, Loader = PLASTIC },
	SMG = { Frame = STEELY, Body = STEELY, Bolt = STEELY, Barrel = STEELY, Trigger = STEELY, Handle = STEELY, Magazine = STEELY },
	Rifle = { Frame = STEELY, Body = STEELY, Barrel = STEELY, Bolt = STEELY, Trigger = STEELY, Magazine = STEELY, Guard = PLASTIC, Stock = PLASTIC },
	Taser = { Slide = PLASTIC, Frame = PLASTIC, Barrel = PLASTIC, Trigger = PLASTIC, Magazine = PLASTIC },
	Deuce = { Slide = STEELY, Barrel = STEELY, Magazine = STEELY, Frame = STEELY, Trigger = STEELY },
	Sevens = { Slide = STEELY, Barrel = STEELY, Magazine = STEELY, Frame = PLASTIC, Trigger = PLASTIC },
	Chopper = { Frame = STEELY, Body = STEELY, Barrel = STEELY, Bolt = STEELY, Trigger = STEELY, Magazine = STEELY, Guard = WOODEN, Grip = PLASTIC },
	K47 = { Frame = STEELY, Body = STEELY, Barrel = STEELY, Bolt = STEELY, Trigger = STEELY, Magazine = PLASTIC, Guard = WOODEN, Grip = WOODEN, Stock = WOODEN },
	Knife = { Frame = WOODEN, Blade = STEELY },
	Shank = { Frame = PLASTIC, Blade = PLASTIC },
	Shotgun = { Body = STEELY, Barrel = STEELY, Trigger = STEELY, Frame = PLASTIC, Grip = PLASTIC, Pump = WOODEN },
}
local MAKE = { Pistol = Art.gun, Revolver = Art.revolver, SMG = Art.smg, Rifle = Art.rifle, Taser = Art.taser, Shotgun = Art.shotgun,
	Deuce = Art.deuce, Sevens = Art.sevens, Chopper = Art.chopper, K47 = Art.kay, Knife = Art.knife, Shank = Art.shank }
Art.SKINS, Art.MAKE = SKINS, MAKE
Art.POSES = { "RightGrip", "LeftSupport", "LeftMagazine", "LeftPump", "RightFist" }
Art.FAR = 0.85 -- how coarse the hands are on other people

-- Uploads a set into ReplicatedStorage.GunModels (players' devices draw it themselves).
--   GunModels.<gun kind>  the pieces of that gun     GunModels.Hands  hands and sleeves
--   GunModels.Bits        casings and bullet holes
local function store(name, shapes, skins)
	local root = game.ReplicatedStorage:FindFirstChild("GunModels") or Instance.new("Folder")
	root.Name = "GunModels"
	root.Parent = game.ReplicatedStorage
	local folder = root:FindFirstChild(name) or Instance.new("Folder")
	folder.Name = name
	folder.Parent = root
	for piece, part in Art.parts(shapes, Art.SCALE, upload, skins) do
		local old = folder:FindFirstChild(piece)
		if old then
			old:Destroy()
		end
		part.Parent = folder
	end
end

function Art.buildGun(kind)
	store(kind, MAKE[kind](), SKINS[kind])
end

function Art.buildHand(pose)
	local skin, cloth = { Enum.Material.SmoothPlastic, "HandSkin" }, { Enum.Material.SmoothPlastic, "SleeveCloth" }
	store("Hands", Art.hand(pose), { [pose] = skin })
	store("Hands", Art.hand(pose, Art.FAR), { [pose .. "Far"] = skin })
	store("Hands", Art.sleeve(pose), { [pose .. "Sleeve"] = cloth })
end

function Art.buildBits()
	store("Bits", Art.casing(), { Casing = STEELY })
	store("Bits", Art.hull())
	store("Bits", Art.hole())
	store("Bits", Art.marks())
end

function Art.build()
	for kind in MAKE do
		Art.buildGun(kind)
	end
	for _, pose in Art.POSES do
		Art.buildHand(pose)
	end
	Art.buildBits()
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

-- The other marks. Metal dents and shows bright, wood splinters, glass stars.
function Art.marks()
	local out = P(0, 0, 1)
	local function ring(s, rng, n, r0, r1, rough, inside, inner, outer, z)
		local a, b = {}, {}
		for i = 1, n do
			local at = (i + rng:NextNumber(-0.3, 0.3)) / n * math.pi * 2
			local far = rng:NextNumber(r1 * (1 - rough), r1)
			a[i] = { math.cos(at) * r0, math.sin(at) * r0 }
			b[i] = { math.cos(at) * far, math.sin(at) * far }
		end
		for i = 1, n do
			local j = i % n + 1
			tri(s, P(0, 0, z), P(a[i][1], a[i][2], z), P(a[j][1], a[j][2], z), out, inside)
			local lit = math.clamp((a[i][2]) * 0.6 / r0, -0.5, 0.5)
			local shade = inner:Lerp(lit > 0 and rgb(10, 10, 10) or outer, math.abs(lit))
			tri(s, P(a[i][1], a[i][2], z), P(b[i][1], b[i][2], z * 0.4), P(b[j][1], b[j][2], z * 0.4), out, shade)
			tri(s, P(a[i][1], a[i][2], z), P(b[j][1], b[j][2], z * 0.4), P(a[j][1], a[j][2], z), out, shade)
		end
	end
	local function streak(s, at, from, long, wide, color)
		local x, y = math.cos(at), math.sin(at)
		tri(s, P(x * from - y * wide, y * from + x * wide, 0.04), P(x * from + y * wide, y * from - x * wide, 0.04), P(x * long, y * long, 0.02), out, color)
	end
	local metal, wood, glass = solid(), solid(), solid()
	ring(metal, Random.new(11), 16, 0.55, 1.05, 0.12, rgb(8, 8, 8), rgb(150, 148, 144), rgb(214, 210, 202), 0.06)
	ring(wood, Random.new(12), 12, 0.6, 1.1, 0.4, rgb(16, 11, 8), rgb(110, 78, 50), rgb(168, 126, 84), 0.05)
	local rng = Random.new(13)
	for _ = 1, 9 do -- splinters run with the grain
		streak(wood, (rng:NextNumber() < 0.5 and 0 or math.pi) + rng:NextNumber(-0.22, 0.22), 0.5, rng:NextNumber(1.8, 3.4), 0.12, rgb(172, 132, 90))
	end
	ring(glass, Random.new(14), 14, 0.5, 0.95, 0.3, rgb(12, 14, 15), rgb(190, 200, 204), rgb(226, 232, 234), 0.05)
	for i = 1, 15 do
		streak(glass, i / 15 * math.pi * 2 + rng:NextNumber(-0.15, 0.15), 0.7, rng:NextNumber(2.6, 7), 0.07, rgb(205, 214, 218))
	end
	for _, r in { 1.9, 3.2 } do -- rings of cracks between the long ones
		for i = 1, 12 do
			local a, b = i / 12 * math.pi * 2, (i + rng:NextNumber(0.5, 1)) / 12 * math.pi * 2
			local p, q = P(math.cos(a) * r, math.sin(a) * r, 0.03), P(math.cos(b) * r, math.sin(b) * r, 0.03)
			tri(glass, p, q, p:Lerp(q, 0.5) * 1.04, out, rgb(196, 206, 210))
		end
	end
	return { HoleMetal = metal, HoleWood = wood, HoleGlass = glass }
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
