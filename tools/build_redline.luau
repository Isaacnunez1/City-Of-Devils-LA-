--[[
	RedlineArt: the Redline containers, made to match docs/art/redline-containers.png.
	The can and the drum are exact round shapes wrapped in the owner's artwork
	(unwrapped by tools/art/wrap.js); the jerry can is a generated shape painted
	with the sheet's front and side. Glow maps make the hot parts glow in the dark.
	It only runs in Studio: RedlineArt.build() uploads meshes to your account and
	puts the finished parts in ServerStorage.CityAssets.
	Copy of ServerStorage.RedlineArt in the place.
]]

local AssetService = game:GetService("AssetService")

local Art = {}
Art.IMAGES = {
	Can = "rbxassetid://87219175892783", CanGlow = "rbxassetid://113552576026884",
	Drum = "rbxassetid://120713529215408", DrumGlow = "rbxassetid://96949404189184",
	Jerry = "rbxassetid://108257333141523",
	Logo = "rbxassetid://137370082367664", LogoLight = "rbxassetid://105141692483502",
}
Art.JERRY_SHAPE = "rbxassetid://111487419590338"

local V, V2 = Vector3.new, Vector2.new

local function builder()
	local mesh = AssetService:CreateEditableMesh()
	local out = { mesh = mesh }
	-- one triangle; each corner is { position, normal, uv }. Turned over if it faces the wrong way.
	function out.tri(a, b, c)
		local face = (b[1] - a[1]):Cross(c[1] - a[1])
		if face.Magnitude < 1e-10 then
			return
		end
		if face:Dot(a[2] + b[2] + c[2]) < 0 then
			b, c = c, b
		end
		local ids, normals, uvs = {}, {}, {}
		for i, q in { a, b, c } do
			q.id = q.id or mesh:AddVertex(q[1])
			q.n = q.n or mesh:AddNormal(q[2].Unit)
			q.uv = q.uv or mesh:AddUV(q[3])
			ids[i], normals[i], uvs[i] = q.id, q.n, q.uv
		end
		local f = mesh:AddTriangle(ids[1], ids[2], ids[3])
		mesh:SetFaceNormals(f, normals)
		mesh:SetFaceUVs(f, uvs)
	end
	return out
end

-- path = { { radius, height, v } } from the top down; the artwork goes once around, starting at `start` degrees
local function lathe(b, path, sides, start, middle)
	middle = middle or Vector3.zero
	local rows = {}
	for i, p in path do
		local before, after = path[i - 1] or p, path[i + 1] or p
		local slope = V2(after[1] - before[1], after[2] - before[2])
		local row = {}
		for s = 0, sides do
			local a = math.rad(start + s / sides * 360)
			local out = V(-math.sin(a), 0, -math.cos(a))
			local normal = out * -slope.Y + V(0, slope.X, 0)
			row[s] = { middle + out * p[1] + V(0, p[2], 0), normal.Magnitude > 1e-6 and normal or Vector3.yAxis, V2(s / sides, p[3]) }
		end
		rows[i] = row
	end
	for i = 2, #path do
		for s = 1, sides do
			local a, c, d, e = rows[i - 1][s - 1], rows[i - 1][s], rows[i][s], rows[i][s - 1]
			b.tri(a, c, d)
			b.tri(a, d, e)
		end
	end
end

-- a flat round lid showing one square of the artwork
local function disc(b, y, radius, up, box, sides, middle)
	middle = middle or Vector3.zero
	local n = V(0, up, 0)
	local center = { middle + V(0, y, 0), n, V2(box[1] + box[3] / 2, box[2] + box[3] / 2) }
	local last
	for s = 0, sides do
		local a = s / sides * math.pi * 2
		local q = { middle + V(math.cos(a) * radius, y, math.sin(a) * radius), n,
			V2(box[1] + box[3] * (0.5 + math.cos(a) * 0.48), box[2] + box[3] * (0.5 + math.sin(a) * 0.48)) }
		if last then
			b.tri(center, last, q)
		end
		last = q
	end
end

function Art.can()
	local b, k, path = builder(), 0.84 / 1126, {}
	for _, p in {
		{ 0, 42, 47 }, { 80, 42, 47 }, { 92, 50, 54 }, { 98, 60, 62 }, { 98, 128 }, { 95, 133 }, { 100, 138 }, { 101, 144 }, { 101, 166 }, { 94, 172 },
		{ 94, 182 }, { 122, 188 }, { 146, 204 }, { 152, 214 }, { 152, 242 }, { 148, 248 }, { 148, 1098 }, { 152, 1104 }, { 153, 1146 }, { 148, 1160, 1150 }, { 138, 1168, 1150 }, { 0, 1168, 1150 },
	} do
		table.insert(path, { p[1] * k, (1168 - p[2]) * k - 0.42, ((p[3] or p[2]) - 42) / 1126 })
	end
	lathe(b, path, 24, -85)
	return b.mesh
end

function Art.drum()
	local b, k, path = builder(), 3.115 / 1196, {}
	local deep = 840 / 1024
	for _, p in {
		{ 322, 92, 70 }, { 326, 66, 68 }, { 336, 64, 70 }, { 348, 68 }, { 350, 92 }, { 338, 104 }, { 337, 436 }, { 345, 446 }, { 350, 460 }, { 350, 474 }, { 345, 484 }, { 337, 494 },
		{ 337, 770 }, { 345, 780 }, { 350, 794 }, { 350, 806 }, { 345, 816 }, { 337, 826 }, { 337, 1204 }, { 348, 1216 }, { 350, 1252 }, { 340, 1260, 1250 }, { 326, 1260, 1245 },
	} do
		table.insert(path, { p[1] * k, (1260 - p[2]) * k - 1.5575, ((p[3] or p[2]) - 64) / 1196 * deep })
	end
	lathe(b, path, 32, 0 - 90 + 0)
	local size = 180 / 1024
	disc(b, (1260 - 90) * k - 1.5575, 324 * k, 1, { 2 / 1024, 842 / 1024, size }, 28)
	disc(b, -1.555, 327 * k, -1, { 2 / 1024, 842 / 1024, size }, 20)
	-- the cap it's poured from, and what got spilled around it
	local a = math.rad(18)
	local spot = V(-math.sin(a), 0, -math.cos(a)) * 0.6
	local top = (1260 - 90) * k - 1.5575
	local function ring(r, y, v)
		return { r, y, (842 + v * 180) / 1024 }
	end
	local cap = {}
	for _, p in { ring(0, top + 0.17, 0.05), ring(0.13, top + 0.17, 0.1), ring(0.15, top + 0.15, 0.3), ring(0.15, top, 0.95) } do
		table.insert(cap, p)
	end
	-- the same wrap, squeezed into the cap's square
	local rows = {}
	for i, p in cap do
		rows[i] = {}
		for s = 0, 14 do
			local t = s / 14 * math.pi * 2
			local out = V(math.cos(t), 0, math.sin(t))
			rows[i][s] = { spot + out * p[1] + V(0, p[2], 0), i <= 2 and Vector3.yAxis or out, V2((186 + s / 14 * 180) / 1024, p[3]) }
		end
	end
	for i = 2, #cap do
		for s = 1, 14 do
			b.tri(rows[i - 1][s - 1], rows[i - 1][s], rows[i][s])
			b.tri(rows[i - 1][s - 1], rows[i][s], rows[i][s - 1])
		end
	end
	local center = { spot + V(0, top + 0.015, 0), Vector3.yAxis, V2(460 / 1024, 932 / 1024) }
	local last, first
	for s = 0, 17 do
		local t = s / 18 * math.pi * 2
		local r = 0.21 + 0.035 * math.sin(s * 2.4) + 0.02 * math.sin(s * 5.1)
		local at = spot + V(math.cos(t) * r, top + 0.012, math.sin(t) * r)
		local q = { at, Vector3.yAxis, V2((460 + math.cos(t) * 80) / 1024, (932 + math.sin(t) * 80) / 1024) }
		if last then
			b.tri(center, last, q)
		end
		last, first = q, first or q
	end
	b.tri(center, last, first)
	return b.mesh
end

-- A generated shape, painted from straight ahead and from the side.
function Art.jerry()
	local old = AssetService:CreateEditableMeshAsync(Content.fromUri(Art.JERRY_SHAPE))
	local low, high = Vector3.one * 1e9, Vector3.one * -1e9
	for _, id in old:GetVertices() do
		local p = old:GetPosition(id)
		low, high = low:Min(p), high:Max(p)
	end
	local size = high - low
	local uvs = {}
	local function uv(x, y)
		local key = math.floor(x * 4096) .. "," .. math.floor(y * 4096)
		uvs[key] = uvs[key] or old:AddUV(V2(x, y))
		return uvs[key]
	end
	for _, f in old:GetFaces() do
		local ids = old:GetFaceVertices(f)
		local p = {}
		for i, id in ids do
			p[i] = old:GetPosition(id)
		end
		local n = (p[2] - p[1]):Cross(p[3] - p[1])
		n = n.Magnitude > 1e-12 and n.Unit or Vector3.zAxis
		local side = math.abs(n.X) > 0.8 or math.abs(n.Y) > 0.9
		local set = {}
		for i, q in p do
			local x, y, z = (high.X - q.X) / size.X, (high.Y - q.Y) / size.Y, (q.Z - low.Z) / size.Z
			if math.abs(n.Y) > 0.9 and y > 0.5 then
				set[i] = uv(0.72 + x * 0.26, 0.93 + z * 0.05) -- underneath
			elseif side and n.X > 0 and y < 0.25 then -- the shoulder by the cap: no cap painted on it
				set[i] = uv(0.72 + z * 0.26, 0.22 + y * 0.2)
			elseif side then
				set[i] = uv(0.715 + (0.03 + z * 0.94) * 0.283, math.abs(n.Y) > 0.9 and 0.35 + x * 0.2 or 0.17 + y * 0.82)
			elseif n.Z > 0 then
				set[i] = uv((x * 0.988 + 0.006) * 0.703, y) -- the back: same paint, the label is on both sides
			else
				set[i] = uv((x * 0.988 + 0.006) * 0.703, y)
			end
		end
		old:SetFaceUVs(f, set)
	end
	return old, size
end

local function part(name, mesh, upload)
	local content
	if upload then
		content = Content.fromUri((string.match(AssetService:CreatePlatformContentAsync(mesh, Enum.AssetType.Mesh, { Name = "CityOfDevils_" .. name }).Uri, "^rbxassetid://%d+")))
	else
		content = Content.fromObject(mesh)
	end
	local p = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Hull })
	p.Name, p.Anchored, p.CanTouch, p.Material = name, true, false, Enum.Material.SmoothPlastic
	return p
end

local function paint(p, color, glow, tint)
	local skin = Instance.new("SurfaceAppearance")
	skin.ColorMap = color
	if glow then
		skin.EmissiveMaskContent = Content.fromUri(glow)
		skin.EmissiveStrength = 2.5
		skin.EmissiveTint = Color3.fromRGB(255, 92, 18)
	end
	skin.Color = tint or Color3.new(1, 1, 1)
	skin.Parent = p
	p.TextureID = color
end
Art.paint = paint

-- Generated machines ------------------------------------------------------------------
-- The shapes came out of the owner's sheets, but with scrambled lettering. The real
-- stickers are painted straight into their pictures here, and the hot parts get a
-- glow map. Boxes are where things are when you look at the machine from the front:
-- { left, top, right, bottom } in the same numbers as a 831 x 619 photo, `zoom` photo dots to a stud.
local STICKER, JUG1, JUG2 = "rbxassetid://95504733204914", "rbxassetid://130194597508855", "rbxassetid://104856430665046"
Art.MACHINES = {
	Press = { paint = 107421556438536, mesh = 73813610726643, image = 94209497387981, size = V(3.2011, 3.5215, 2.2), zoom = 125,
		stickers = { { STICKER, 322, 167, 460, 217 } } },
	CanningBench = { paint = 73665419207543, mesh = 85041261893462, image = 138562447603179, size = V(6, 3.6779, 2.2937), zoom = 128,
		stickers = { { STICKER, 103, 222, 201, 263 }, { STICKER, 324, 363, 484, 404 }, { JUG1, 312, 428, 374, 498 }, { JUG2, 459, 428, 521, 498 } } },
	BoilerStill = { paint = 134610693757759, mesh = 99362051551705, image = 132209074663886, size = V(3.6, 4.129, 1.7441), zoom = 125.5,
		stickers = { { STICKER, 226, 185, 386, 248 }, { STICKER, 432, 198, 592, 250 } } },
	ColumnRefinery = { paint = 72054062340819, glow = 85924677485871, mesh = 139509036750675, image = 130655202383437, size = V(3.7, 6.5934, 2.336), zoom = 84,
		stickers = { { STICKER, 318, 471, 420, 520 } }, hot = { { 412, 212, 468, 354 } } },
	MixingDrum = { paint = 134261319270230, glow = 72691488570041, mesh = 73517599087618, image = 99204451113810, size = V(5.4, 5.7135, 3.8372), zoom = 86,
		stickers = { { STICKER, 260, 247, 440, 310 } }, hot = { { 439, 264, 480, 388 } } },
	Cracker = { paint = 112720179719304, glow = 108429543470225, mesh = 105334107026366, image = 100006538945395, scale = 0.905, size = V(12.5559, 11.6, 7.4242), zoom = 46.6,
		stickers = { { STICKER, 308, 227, 488, 297 } }, hot = { { 500, 325, 556, 472 } } },
}

local function pixels(id)
	local image = AssetService:CreateEditableImageAsync(Content.fromUri(id))
	return image:ReadPixelsBuffer(Vector2.zero, image.Size), image.Size.X, image.Size.Y
end

function Art.repaint(name)
	local info = Art.MACHINES[name]
	local mesh = AssetService:CreateEditableMeshAsync(Content.fromUri("rbxassetid://" .. string.format("%d", info.mesh)))
	local px, W, H = pixels("rbxassetid://" .. string.format("%d", info.image))
	local glow = info.hot and buffer.create(W * H * 4)
	if glow then
		for i = 0, W * H - 1 do
			buffer.writeu32(glow, i * 4, 0xFF000000)
		end
	end
	local jobs = {}
	for _, s in info.stickers do
		local data, w, h = pixels(s[1])
		table.insert(jobs, { box = { s[2], s[3], s[4], s[5] }, data = data, w = w, h = h })
	end
	for _, b in info.hot or {} do
		table.insert(jobs, { box = b, hot = true })
	end
	for _, j in jobs do -- photo dots to studs around the middle of the machine
		local b = j.box
		j.box = { (b[1] - 415.5) / info.zoom, (309.5 - b[2]) / info.zoom, (b[3] - 415.5) / info.zoom, (309.5 - b[4]) / info.zoom }
	end
	local low, high = Vector3.one * 1e9, Vector3.one * -1e9
	for _, id in mesh:GetVertices() do
		local p = mesh:GetPosition(id)
		low, high = low:Min(p), high:Max(p)
	end
	local middle, scale = (low + high) / 2, info.size / (high - low)
	local painted = 0
	for _, f in mesh:GetFaces() do
		local ids, uvs = mesh:GetFaceVertices(f), mesh:GetFaceUVs(f)
		local p, t = {}, {}
		for i = 1, 3 do
			p[i] = (mesh:GetPosition(ids[i]) - middle) * scale
			t[i] = mesh:GetUV(uvs[i])
		end
		local n = (p[2] - p[1]):Cross(p[3] - p[1])
		if n.Magnitude > 1e-9 and n.Unit.Z < -0.12 then
			local x1, x2 = math.min(-p[1].X, -p[2].X, -p[3].X), math.max(-p[1].X, -p[2].X, -p[3].X)
			local y1, y2 = math.min(p[1].Y, p[2].Y, p[3].Y), math.max(p[1].Y, p[2].Y, p[3].Y)
			for _, j in jobs do
				local b = j.box
				if x2 > b[1] and x1 < b[3] and y2 > b[4] and y1 < b[2] and (j.hot or (p[1].Z + p[2].Z + p[3].Z) / 3 < 0) then
					local ax, ay, bx, by, cx, cy = t[1].X * W, t[1].Y * H, t[2].X * W, t[2].Y * H, t[3].X * W, t[3].Y * H
					local area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
					if math.abs(area) > 1e-6 then
						for y = math.max(0, math.floor(math.min(ay, by, cy)) - 1), math.min(H - 1, math.ceil(math.max(ay, by, cy)) + 1) do
							for x = math.max(0, math.floor(math.min(ax, bx, cx)) - 1), math.min(W - 1, math.ceil(math.max(ax, bx, cx)) + 1) do
								local qx, qy = x + 0.5, y + 0.5
								local w2 = ((qx - ax) * (cy - ay) - (cx - ax) * (qy - ay)) / area
								local w3 = ((bx - ax) * (qy - ay) - (qx - ax) * (by - ay)) / area
								local w1 = 1 - w2 - w3
								if w1 > -0.15 and w2 > -0.15 and w3 > -0.15 then
									local at = p[1] * w1 + p[2] * w2 + p[3] * w3
									local u, v = (-at.X - b[1]) / (b[3] - b[1]), (b[2] - at.Y) / (b[2] - b[4])
									if u > 0 and u < 1 and v > 0 and v < 1 then
										local o = (y * W + x) * 4
										if j.hot then
											local r, g, bl = buffer.readu8(px, o), buffer.readu8(px, o + 1), buffer.readu8(px, o + 2)
											if r > 165 and r - bl > 24 then
												local k = 0.55 + 0.45 * math.noise(at.X * 9, at.Y * 5, 1)
												buffer.writeu8(px, o, 255)
												buffer.writeu8(px, o + 1, 60 + 80 * k * (1 - v * 0.4))
												buffer.writeu8(px, o + 2, 16)
												buffer.writeu32(glow, o, 0xFF000000 + 0x010101 * math.floor(150 + 100 * k))
											end
										else
											local s = (math.min(j.h - 1, math.floor(v * j.h)) * j.w + math.min(j.w - 1, math.floor(u * j.w))) * 4
											local a = buffer.readu8(j.data, s + 3) / 255
											for c = 0, 2 do
												buffer.writeu8(px, o + c, buffer.readu8(px, o + c) * (1 - a) + buffer.readu8(j.data, s + c) * 0.92 * a)
											end
										end
										painted += 1
									end
								end
							end
						end
					end
				end
			end
		end
	end
	local function upload(data, what)
		local image = AssetService:CreateEditableImage({ Size = Vector2.new(W, H) })
		image:WritePixelsBuffer(Vector2.zero, Vector2.new(W, H), data)
		return string.match(AssetService:CreatePlatformContentAsync(image, Enum.AssetType.Image, { Name = "CityOfDevils_" .. name .. what }).Uri, "^rbxassetid://%d+")
	end
	return upload(px, "Paint"), glow and upload(glow, "Glow"), painted, W
end

-- Growing things -----------------------------------------------------------------------
local GROW = "rbxassetid://97856280569703"
local THORN, VEINS = "rbxassetid://116666560686076", "rbxassetid://98971815854631"

-- One leaf: a folded blade that leaves the middle at `lift` degrees and bends over as it goes out.
local function leaf(b, random, turn, lift, long, wide, droop, spikes)
	local steps = 7
	local out = V(math.cos(turn), 0, math.sin(turn))
	local across = V(-math.sin(turn), 0, math.cos(turn))
	local at, angle = out * wide * 0.16, math.rad(lift)
	local rows = {}
	local twist = random:NextNumber(-0.25, 0.25)
	for i = 0, steps do
		local t = i / steps
		local forward = out * math.cos(angle) + Vector3.yAxis * math.sin(angle)
		local up = Vector3.yAxis * math.cos(angle) - out * math.sin(angle)
		local w = wide * 0.5 * (t < 0.3 and 0.62 + 0.38 * math.sin(t / 0.3 * math.pi / 2) or math.max(0, math.cos((t - 0.3) / 0.7 * math.pi / 2)) ^ 0.85)
		local side = (across + up * twist * t).Unit
		local fold = w * 0.55
		local v = math.clamp(1 - t * 0.97, 0.01, 0.975)
		local nl, nr = (up + side * 0.5).Unit, (up - side * 0.5).Unit
		rows[i] = {
			l = { at - side * w + up * fold, nl, V2(0.015, v) }, r = { at + side * w + up * fold, nr, V2(0.485, v) },
			m1 = { at, nl, V2(0.25, v) }, m2 = { at, nr, V2(0.25, v) }, w = w, side = side, forward = forward, up = up,
		}
		at += forward * (long / steps)
		angle -= math.rad(droop) / steps * (0.5 + t)
	end
	for i = 1, steps do
		local p, q = rows[i - 1], rows[i]
		b.tri(p.l, p.m1, q.m1)
		b.tri(p.l, q.m1, q.l)
		b.tri(p.m2, p.r, q.r)
		b.tri(p.m2, q.r, q.m2)
		if spikes and i > 1 then -- hooked thorns along both edges
			for _, e in { { p.l, q.l, -1 }, { p.r, q.r, 1 } } do
				local a, c = e[1][1]:Lerp(e[2][1], 0.25), e[1][1]:Lerp(e[2][1], 0.62)
				local size = long * random:NextNumber(0.055, 0.1)
				local tip = a:Lerp(c, 0.8) + q.side * e[3] * size + q.forward * size * 0.6 + q.up * size * 0.5
				local n = q.up
				b.tri({ a, n, V2(0.02, 0.5) }, { c, n, V2(0.03, 0.45) }, { tip, n, V2(0.01, 0.4) })
			end
		end
	end
end

local function rosette(b, random, rings, scale)
	for _, ring in rings do
		local count, lift, long, wide, droop = table.unpack(ring)
		local off = random:NextNumber(0, 6.28)
		for i = 1, count do
			leaf(b, random, off + (i + random:NextNumber(-0.18, 0.18)) / count * math.pi * 2, lift + random:NextNumber(-6, 6),
				long * scale * random:NextNumber(0.88, 1.1), wide * scale * random:NextNumber(0.9, 1.1), droop + random:NextNumber(-10, 10), ring[6])
		end
	end
end

-- The seed pod: a ribbed ball with a crown of thorns. `frame` is where its foot is and which way it points.
local PROFILE = { { 0, 25 }, { 14, 60 }, { 34, 100 }, { 62, 180 }, { 112, 215 }, { 172, 250 }, { 232, 300 }, { 275, 350 }, { 314, 450 }, { 322, 560 }, { 308, 650 }, { 245, 750 }, { 168, 830 }, { 112, 885 }, { 88, 935 }, { 92, 984 } }
local function pod(b, frame, tall, sides)
	local k = tall / 960
	local rows = {}
	for i, p in PROFILE do
		local before, after = PROFILE[i - 1] or p, PROFILE[i + 1] or p
		local slope = V2(after[1] - before[1], before[2] - after[2])
		rows[i] = {}
		for s = 0, sides do
			local a = s / sides * math.pi * 2
			local out = V(-math.sin(a), 0, -math.cos(a))
			local rib = 1 + 0.035 * math.cos(a * 8) * math.clamp((p[2] - 180) / 200, 0, 1)
			local normal = out * -slope.Y + V(0, slope.X, 0)
			rows[i][s] = { frame * (out * p[1] * rib * k + V(0, (985 - p[2]) * k, 0)), frame:VectorToWorldSpace(normal.Magnitude > 0.01 and normal or Vector3.yAxis),
				V2(0.5 + s / sides * 0.5, math.clamp((p[2] - 25) / 960, 0.004, 0.996) * 0.6836) }
		end
	end
	for i = 2, #rows do
		for s = 1, sides do
			b.tri(rows[i - 1][s - 1], rows[i - 1][s], rows[i][s])
			b.tri(rows[i - 1][s - 1], rows[i][s], rows[i][s - 1])
		end
	end
	for s = 1, 8 do -- the crown
		local a = (s + 0.5) / 8 * math.pi * 2
		local out, across = V(-math.sin(a), 0, -math.cos(a)), V(math.cos(a), 0, -math.sin(a))
		local foot, tip = out * 140 * k + V(0, 760 * k, 0), out * 205 * k + V(0, 880 * k, 0)
		local n = frame:VectorToWorldSpace(out)
		b.tri({ frame * (foot - across * 42 * k), n, V2(0.6, 0.72) }, { frame * (foot + across * 42 * k), n, V2(0.64, 0.72) }, { frame * tip, n, V2(0.62, 0.9) })
	end
end

local function stalk(b, from, to, bend, r)
	local last
	for i = 0, 5 do
		local t = i / 5
		local at = from:Lerp(to, t) + bend * math.sin(t * math.pi)
		local ring = {}
		for s = 0, 5 do
			local a = s / 5 * math.pi * 2
			local out = V(math.cos(a), 0, math.sin(a))
			ring[s] = { at + out * r * (1 - t * 0.35), out, V2(0.52 + s / 5 * 0.2, 0.72 + t * 0.26) }
		end
		if last then
			for s = 1, 5 do
				b.tri(last[s - 1], last[s], ring[s])
				b.tri(last[s - 1], ring[s], ring[s - 1])
			end
		end
		last = ring
	end
end

-- The four ages. Rings = { leaves, how steep, how long, how wide, how far they bend, thorns }
local MATURE = { { 7, 14, 1.75, 0.6, 40, true }, { 7, 38, 2, 0.74, 62, true }, { 6, 60, 2, 0.76, 48, true }, { 4, 78, 1.8, 0.6, 22, true } }
Art.AGES = {
	Thorn1 = { seed = 4, scale = 0.42, rings = { { 5, 24, 1.5, 0.6, 30 }, { 4, 58, 1.5, 0.6, 24 } } },
	Thorn2 = { seed = 7, scale = 0.72, rings = { { 5, 18, 1.6, 0.62, 40, true }, { 5, 46, 1.8, 0.7, 50, true }, { 4, 70, 1.7, 0.66, 24, true } } },
	Thorn3 = { seed = 11, scale = 1, rings = MATURE },
	Thorn4 = { seed = 11, scale = 1, rings = MATURE, pods = true },
}

function Art.thorn(name)
	local age = Art.AGES[name]
	local b, random = builder(), Random.new(age.seed)
	rosette(b, random, age.rings, age.scale)
	if age.pods then
		for _, p in { { 0, 0.05, 2.5, 0 }, { -0.62, 0.1, 2.05, 24 }, { 0.6, -0.16, 2.12, -22 } } do
			local top = V(p[1], p[3], p[2])
			stalk(b, V(p[1] * 0.1, 0.1, p[2] * 0.1), top, V(p[1] * 0.1, 0, 0), 0.075)
			pod(b, CFrame.new(top - V(0, 0.04, 0)) * CFrame.Angles(0, p[4], 0) * CFrame.Angles(0, 0, math.rad(p[4] * 0.8)), 0.86, 20)
		end
	end
	return b.mesh
end

function Art.pod()
	local b = builder()
	pod(b, CFrame.new(0, -0.35, 0), 0.7, 24)
	return b.mesh
end

-- A box with its own piece of artwork on every side. art = { front, side, top } = { x, y, w, h } in picture dots, turned = quarter turn
local function box(b, cf, size, art)
	local h = size / 2
	local function face(n, right, up, w, t, a)
		if not a then
			return
		end
		local function corner(x, y)
			local u, v = x, y
			if a[5] then
				u, v = y, x
			end
			return { cf * (n * Vector3.new(math.abs(h.X), math.abs(h.Y), math.abs(h.Z)) + right * (x - 0.5) * w + up * (0.5 - y) * t), cf:VectorToWorldSpace(n),
				V2((a[1] + u * a[3]) / 1024, (a[2] + v * a[4]) / 1024) }
		end
		local p, q, r, s = corner(0, 0), corner(1, 0), corner(1, 1), corner(0, 1)
		b.tri(p, q, r)
		b.tri(p, r, s)
	end
	local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
	face(-Z, -X, Y, size.X, size.Y, art.front)
	face(Z, X, Y, size.X, size.Y, art.back or art.front)
	face(X, -Z, Y, size.Z, size.Y, art.side)
	face(-X, Z, Y, size.Z, size.Y, art.side)
	face(Y, -X, Z, size.X, size.Z, art.top)
	face(-Y, X, Z, size.X, size.Z, art.bottom)
end

local PLANK, STEEL = { 90, 266, 850, 76 }, { 6, 866, 112, 150 }
local STEEL_LONG = { 6, 866, 112, 150, true }

function Art.pot() -- 1.5 wide, 1.12 tall, open on top
	local b, k, path = builder(), 1.12 / 542, {}
	for _, p in { { 300, 120 }, { 326, 20 }, { 334, 2 }, { 350, 0 }, { 358, 12 }, { 356, 126 }, { 346, 134 }, { 320, 140 }, { 240, 502 }, { 240, 540 } } do
		table.insert(path, { p[1] * k, (542 - p[2]) * k - 0.56, math.clamp(p[2] / 542, 0.01, 0.99) * 0.246 })
	end
	lathe(b, path, 24, -90)
	return b.mesh
end

function Art.bed() -- 5.4 x 1.4 x 2.4
	local b = builder()
	local front, side = { 2, 258, 1020, 254 }, { 704, 320, 320, 190 }
	local w, t, d = 5.4, 1.4, 2.4
	box(b, CFrame.new(0, 0, -d / 2 + 0.11), V(w, t, 0.22), { front = front, side = PLANK, top = PLANK, bottom = PLANK })
	box(b, CFrame.new(0, 0, d / 2 - 0.11), V(w, t, 0.22), { front = front, side = PLANK, top = PLANK, bottom = PLANK })
	for _, x in { -1, 1 } do
		box(b, CFrame.new(x * (w / 2 - 0.13), -0.03, 0), V(0.2, t - 0.06, d - 0.44), { side = { 90, 258, 500, 254 }, top = PLANK, front = PLANK })
		for _, z in { -1, 1 } do
			box(b, CFrame.new(x * (w / 2 - 0.16), 0.03, z * (d / 2 - 0.16)), V(0.42, t + 0.1, 0.42), { front = { 2, 258, 74, 254 }, side = { 2, 258, 74, 254 }, top = { 10, 400, 60, 60 } })
		end
	end
	_ = side
	return b.mesh
end

function Art.crate() -- 3.6 x 1.95 x 1.9
	local b = builder()
	local front, side = { 2, 518, 696, 340 }, { 706, 518, 316, 340 }
	box(b, CFrame.new(), V(3.6, 1.85, 1.9), { front = front, side = side, top = { 118, 620, 480, 120 }, bottom = PLANK })
	local strip = { 120, 560, 60, 18 }
	for _, z in { -1, 1 } do -- battens around the lid and the feet
		box(b, CFrame.new(0, 0.86, z * 0.95), V(3.66, 0.17, 0.1), { front = { 140, 518, 440, 20 }, top = { 140, 518, 440, 20 }, side = strip, bottom = strip })
		box(b, CFrame.new(0, -0.93, z * 0.7), V(3.3, 0.1, 0.3), { front = PLANK, side = PLANK, top = PLANK, bottom = PLANK })
	end
	for _, x in { -1, 1 } do
		box(b, CFrame.new(x * 1.3, 0.005, 0), V(0.16, 1.88, 1.94), { front = { 82, 518, 30, 338 }, side = STEEL, top = { 82, 600, 30, 80 } })
	end
	return b.mesh
end

-- The hydro rack: 7 x 5.6 x 2.4, two shelves, a water tank gets stood next to it. Plants stand at Art.RACK heights.
Art.RACK = { width = 5, shelves = { 0.62, 3.05 } }
function Art.rack()
	local b = builder()
	local w, d, t = 5.3, 2.2, 5.6
	local base = -t / 2
	local steel = { front = STEEL, side = STEEL, top = STEEL, bottom = STEEL }
	local long = { front = STEEL_LONG, side = STEEL_LONG, top = STEEL_LONG, bottom = STEEL_LONG }
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			box(b, CFrame.new(x * (w / 2 - 0.13), 0, z * (d / 2 - 0.13)), V(0.26, t, 0.26), steel)
			box(b, CFrame.new(x * (w / 2 - 0.13), base + 0.06, z * (d / 2 - 0.13)), V(0.46, 0.12, 0.46), steel)
			for _, y in { 0.5, 2.95, 5.3 } do -- bolted joints
				box(b, CFrame.new(x * (w / 2 - 0.13), base + y, z * (d / 2 - 0.13)), V(0.34, 0.34, 0.34), steel)
			end
		end
		box(b, CFrame.new(x * (w / 2 - 0.13), base + 5.3, 0), V(0.18, 0.2, d - 0.3), steel)
	end
	local plate = { 130, 862, 508, 160 }
	for _, y in Art.RACK.shelves do
		for _, z in { -1, 1 } do
			box(b, CFrame.new(0, base + y - 0.12, z * (d / 2 - 0.08)), V(w - 0.5, 0.52, 0.1), { front = plate, back = plate, top = STEEL_LONG, bottom = STEEL_LONG })
		end
		for _, x in { -1, 1 } do
			box(b, CFrame.new(x * (w / 2 - 0.2), base + y - 0.12, 0), V(0.1, 0.5, d - 0.3), { side = PLANK, top = PLANK })
		end
		box(b, CFrame.new(0, base + y - 0.28, 0), V(w - 0.4, 0.12, d - 0.2), { front = PLANK, side = PLANK, top = PLANK, bottom = PLANK })
	end
	for _, y in { 2.62, 5.3 } do -- what the lights hang from
		for _, z in { -1, 1 } do
			box(b, CFrame.new(0, base + y, z * (d / 2 - 0.13)), V(w - 0.4, 0.16, 0.16), long)
		end
		box(b, CFrame.new(0, base + y + 0.02, 0), V(w - 0.6, 0.06, 0.9), long)
	end
	box(b, CFrame.new(0, base + 5.55, 0), V(w + 0.5, 0.14, 0.14), long) -- the water pipe along the top and down to the tank
	box(b, CFrame.new(-(w / 2 + 0.25), base + 4, 0), V(0.14, 3.1, 0.14), steel)
	box(b, CFrame.new(-(w / 2 + 0.55), base + 2.45, 0), V(0.7, 0.14, 0.14), long)
	return b.mesh
end

-- Uploads every shape and puts the finished parts in ServerStorage.CityAssets. Returns
-- lines for MODELS in tools/build_models.luau (which rebuilds them without uploading).
function Art.build()
	local assets, lines = game.ServerStorage.CityAssets, {}
	local function keep(p, name, mesh, image, glow, strength, box)
		local old = assets:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		p.Name, p.Anchored, p.CanTouch, p.Material = name, true, false, Enum.Material.SmoothPlastic
		p.DoubleSided = string.find(name, "Thorn") ~= nil
		paint(p, image, glow)
		if glow then
			p.SurfaceAppearance.EmissiveStrength = strength or 2.5
		end
		p.Parent = assets
		table.insert(lines, string.format('\t{ "%s", %s, %s, V(%.4g, %.4g, %.4g), WHITE, %s, %s, %s },', name, mesh:match("%d+"), image:match("%d+"), p.Size.X, p.Size.Y, p.Size.Z, tostring(box or false), glow and glow:match("%d+") or "nil", tostring(strength or 2.5)))
	end
	local function made(name, mesh, image, glow, strength, size, fidelity)
		local low, high = Vector3.one * 1e9, Vector3.one * -1e9 -- the middle has to be the middle, or it stands crooked
		for _, id in mesh:GetVertices() do
			local p = mesh:GetPosition(id)
			low, high = low:Min(p), high:Max(p)
		end
		for _, id in mesh:GetVertices() do
			mesh:SetPosition(id, mesh:GetPosition(id) - (low + high) / 2)
		end
		local uri = string.match(AssetService:CreatePlatformContentAsync(mesh, Enum.AssetType.Mesh, { Name = "CityOfDevils_" .. name }).Uri, "^rbxassetid://%d+")
		local p = AssetService:CreateMeshPartAsync(Content.fromUri(uri), { CollisionFidelity = fidelity or Enum.CollisionFidelity.Box })
		p.Size = size or p.Size
		keep(p, name, uri, image, glow, strength)
	end
	local I = Art.IMAGES
	made("Can", Art.can(), I.Can, I.CanGlow)
	made("Drum", Art.drum(), I.Drum, I.DrumGlow, nil, nil, Enum.CollisionFidelity.Hull)
	local shape, size = Art.jerry()
	made("JerryCan", shape, I.Jerry, nil, nil, size * (1.61 / size.Y))
	for name in Art.AGES do
		made(name, Art.thorn(name), THORN, VEINS, 4)
	end
	made("Pod", Art.pod(), THORN, VEINS, 4)
	made("Pot", Art.pot(), GROW)
	made("Planter", Art.bed(), GROW)
	made("HydroRack", Art.rack(), GROW)
	made("AgCrate", Art.crate(), GROW)
	for name, info in Art.MACHINES do
		local uri = "rbxassetid://" .. string.format("%d", info.mesh)
		local p = AssetService:CreateMeshPartAsync(Content.fromUri(uri), { CollisionFidelity = Enum.CollisionFidelity.Default })
		p.Size = info.size * (info.scale or 1)
		keep(p, name, uri, "rbxassetid://" .. string.format("%d", info.paint), info.glow and "rbxassetid://" .. string.format("%d", info.glow))
	end
	for name, info in { WaterTank = { 82280880500549, 138428136739973, V(1.5, 2.2066, 1.4887) }, AdditiveShelf = { 87473362381771, 80762425782727, V(3.715, 4.4, 2.318) } } do
		local uri = "rbxassetid://" .. string.format("%d", info[1])
		local p = AssetService:CreateMeshPartAsync(Content.fromUri(uri), { CollisionFidelity = Enum.CollisionFidelity.Box })
		p.Size = info[3]
		keep(p, name, uri, "rbxassetid://" .. string.format("%d", info[2]))
	end
	return table.concat(lines, "\n")
end

return Art
