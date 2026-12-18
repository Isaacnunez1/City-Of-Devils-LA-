--[[
	CityArt: makes our own art in Studio (no free models): palms, trees and the
	surface textures for roads, sidewalks, stucco and brick.
	It only runs in Studio. Each call uploads new assets to your account, so run a
	piece again only when you change how it looks.
	Copy of ServerStorage.CityArt in the place.
]]

local AssetService = game:GetService("AssetService")
local MaterialService = game:GetService("MaterialService")
local ServerStorage = game:GetService("ServerStorage")

local Art = {}
local V = Vector3.new
local rgb = Color3.fromRGB
local pi = math.pi

local function upload(object, kind, name)
	for _ = 1, 6 do
		local ok, result = pcall(AssetService.CreatePlatformContentAsync, AssetService, object, kind, { Name = name })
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

local function assets()
	local folder = ServerStorage:FindFirstChild("CityAssets")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "CityAssets"
		folder.Parent = ServerStorage
	end
	return folder
end

-- Plants --------------------------------------------------------------------------
-- A small helper around EditableMesh: coloured triangles, seen from both sides.
local function sculpt()
	local mesh = AssetService:CreateEditableMesh()
	local colors = {}
	local s = { count = 0, mesh = mesh }
	local function colorId(c)
		local key = c:ToHex()
		colors[key] = colors[key] or mesh:AddColor(c, 1)
		return colors[key]
	end
	local function face(a, b, c, normals, cols)
		local f = mesh:AddTriangle(mesh:AddVertex(a), mesh:AddVertex(b), mesh:AddVertex(c))
		mesh:SetFaceNormals(f, normals)
		mesh:SetFaceColors(f, cols)
		s.count += 1
	end
	-- soft = the direction the light should think this leaf faces
	function s.leaf(a, b, c, soft, ca, cb, cc)
		local n = mesh:AddNormal(soft.Unit)
		local ids = { colorId(ca), colorId(cb or ca), colorId(cc or cb or ca) }
		face(a, b, c, { n, n, n }, ids)
		face(a, c, b, { n, n, n }, { ids[1], ids[3], ids[2] })
	end
	function s.tube(points, radii, sides, color, color2)
		local rings = {}
		for i, p in points do
			local dir = ((points[i + 1] or p) - (points[i - 1] or p)).Unit
			local right = dir:Cross(math.abs(dir.Y) > 0.9 and V(1, 0, 0) or V(0, 1, 0)).Unit
			local up = right:Cross(dir)
			local ring = {}
			for k = 0, sides - 1 do
				local a = k * 2 * pi / sides
				local out = right * math.cos(a) + up * math.sin(a)
				ring[k + 1] = { p + out * radii[i], mesh:AddNormal(out) }
			end
			rings[i] = ring
		end
		for i = 1, #points - 1 do
			local c = colorId((color2 and i % 2 == 0) and color2 or color)
			for k = 1, sides do
				local n = k % sides + 1
				local a, b, c2, d = rings[i][k], rings[i][n], rings[i + 1][n], rings[i + 1][k]
				face(a[1], b[1], c2[1], { a[2], b[2], c2[2] }, { c, c, c })
				face(a[1], c2[1], d[1], { a[2], c2[2], d[2] }, { c, c, c })
			end
		end
	end
	function s.finish(name)
		-- centre it first: otherwise Roblox draws the model away from its own part
		local low, high = V(1, 1, 1) * math.huge, V(1, 1, 1) * -math.huge
		for _, id in mesh:GetVertices() do
			local p = mesh:GetPosition(id)
			low, high = low:Min(p), high:Max(p)
		end
		local middle = (low + high) / 2
		for _, id in mesh:GetVertices() do
			mesh:SetPosition(id, mesh:GetPosition(id) - middle)
		end
		local id = upload(mesh, Enum.AssetType.Mesh, "CityOfDevils_" .. name)
		local part = AssetService:CreateMeshPartAsync(Content.fromUri(id), { CollisionFidelity = Enum.CollisionFidelity.Box })
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.new(1, 1, 1)
		part:SetAttribute("Foot", V(-middle.X, 0, -middle.Z)) -- where the trunk meets the ground
		local old = assets():FindFirstChild(name)
		if old then
			old:Destroy()
		end
		part.Parent = assets()
		return name .. " " .. s.count .. " triangles " .. tostring(part.Size) .. " " .. id
	end
	return s
end

local function shade(rng, r, g, b, spread)
	local k = rng:NextNumber(1 - spread, 1 + spread)
	return Color3.fromRGB(math.clamp(math.floor(r * k / 6) * 6, 0, 255), math.clamp(math.floor(g * k / 6) * 6, 0, 255), math.clamp(math.floor(b * k / 6) * 6, 0, 255))
end

-- One curved trunk; returns the points so the crown can sit on top.
local function trunk(s, height, bend, r0, r1, color, color2)
	local points, radii = {}, {}
	local n = 11
	for i = 0, n do
		local t = i / n
		points[i + 1] = V(bend * t * t, height * t, bend * 0.4 * math.sin(t * 2.4))
		radii[i + 1] = (r0 + (r1 - r0) * t ^ 0.5) * (i == 0 and 1.35 or 1)
	end
	s.tube(points, radii, 8, color, color2)
	return points[#points]
end

-- The tall skinny Los Angeles palm: a ball of spiky fans over a skirt of dead leaves.
function Art.fanPalm(name, height, bend, seed)
	local rng = Random.new(seed)
	local s = sculpt()
	local top = trunk(s, height, bend, 0.85, 0.5, rgb(126, 108, 90), rgb(108, 92, 76))
	local function fan(pitch, yaw, stalk, size, dead)
		local frame = CFrame.new(top) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
		local base = (frame * CFrame.new(0, 0, -stalk)).Position
		local stem = dead and rgb(120, 92, 60) or rgb(112, 122, 62)
		local w = frame.RightVector * 0.07
		s.leaf(top + w, top - w, base, frame.UpVector, stem)
		local blades = 15
		for i = 1, blades do
			local a = ((i - 0.5) / blades - 0.5) * 3.9
			local reach = size * (1 - 0.28 * math.abs(a) / 1.95) * rng:NextNumber(0.9, 1.08)
			local dir = frame.LookVector * math.cos(a) + frame.RightVector * math.sin(a)
			local droop = V(0, -reach * (dead and 0.5 or 0.24) * rng:NextNumber(0.6, 1.3), 0)
			local across = dir:Cross(frame.UpVector).Unit * reach * 0.088
			local mid = base + dir * reach * 0.55 + frame.UpVector * 0.12
			local tip = base + dir * reach + droop
			local dark = dead and shade(rng, 118, 88, 54, 0.12) or shade(rng, 62, 84, 38, 0.14)
			local lite = dead and shade(rng, 160, 126, 82, 0.1) or shade(rng, 118, 138, 66, 0.14)
			local soft = (mid - top).Unit + V(0, dead and 0.1 or 0.75, 0)
			s.leaf(base, mid + across, mid - across, soft, dark, lite, lite)
			s.leaf(mid + across, tip, mid - across, soft, lite, lite, lite)
		end
	end
	local fans = 30
	for i = 1, fans do
		local t = i / fans
		fan(1.35 - t * 2.0 + rng:NextNumber(-0.1, 0.1), i * 2.4, rng:NextNumber(2, 2.9), rng:NextNumber(2.5, 3.2), false)
	end
	for i = 1, 12 do
		fan(-rng:NextNumber(1.05, 1.4), i * 2.4 + 1, rng:NextNumber(1.1, 2.6), rng:NextNumber(1.9, 2.5), true)
	end
	return s.finish(name)
end

-- The fuller feather palm you see in front of motels and malls.
function Art.featherPalm(name, height, seed)
	local rng = Random.new(seed)
	local s = sculpt()
	local top = trunk(s, height, 0.4, 1.25, 0.95, rgb(120, 98, 76), rgb(98, 80, 62))
	local fronds = 30
	for i = 1, fronds do
		local t = i / fronds
		local yaw, pitch = i * 2.4, 1.25 - t * 1.75 + rng:NextNumber(-0.1, 0.1)
		local len = rng:NextNumber(8.4, 10)
		local flat = CFrame.new(top) * CFrame.Angles(0, yaw, 0)
		local function spine(u) -- an arch that droops toward the tip
			local out = len * u * math.cos(pitch * (1 - u * 0.6))
			local up = len * u * math.sin(pitch) - len * 0.5 * u * u * 1.15
			return (flat * CFrame.new(0, up, -out)).Position
		end
		local side = flat.RightVector
		local n = 17
		for k = 0, n - 1 do
			local a, b = spine(k / n), spine((k + 1) / n)
			local along = (b - a).Unit
			local up = side:Cross(along).Unit
			s.leaf(a + side * 0.07, a - side * 0.07, b, up, rgb(126, 126, 66))
			if k > 1 then
				local u = k / n
				local reach = 2.5 * math.sin(math.min(1, u * 1.15 + 0.18) * pi) ^ 0.6 + 0.35
				for _, sd in { -1, 1 } do
					local dir = (side * sd + along * 0.75 - V(0, 0.38, 0) * rng:NextNumber(0.6, 1.4)).Unit
					local tip = a + dir * reach * rng:NextNumber(0.9, 1.1)
					local dark = shade(rng, 52, 78, 34, 0.14)
					local lite = shade(rng, 104, 130, 60, 0.14)
					s.leaf(a - along * 0.14, a + along * 0.2, tip, up + V(0, 0.7, 0), dark, dark, lite)
				end
			end
		end
	end
	return s.finish(name)
end

-- A leafy street tree (or a bush, when there is no trunk).
function Art.tree(name, height, radius, leaves, seed, size)
	local rng = Random.new(seed)
	local s = sculpt()
	local clumps = {}
	local middle = V(0, height > 0 and height + radius * 0.5 or radius * 0.62, 0)
	if height > 0 then
		s.tube({ V(0, 0, 0), V(0.15, height * 0.5, 0.1), V(0, height, 0) }, { 0.75, 0.5, 0.42 }, 7, rgb(104, 88, 74))
	end
	for i = 1, 11 do
		local a = i * 2.4
		local y = 1 - (i - 0.5) / 11 * 1.55
		local r = math.sqrt(math.max(0, 1 - y * y))
		local p = middle + V(math.cos(a) * r, y * 0.62, math.sin(a) * r) * radius * rng:NextNumber(0.5, 0.72)
		clumps[i] = { p, radius * rng:NextNumber(0.42, 0.58) }
		if height > 0 then
			s.tube({ V(0, height * 0.82, 0), p:Lerp(V(0, height, 0), 0.4), p }, { 0.34, 0.2, 0.08 }, 5, rgb(96, 82, 70))
		end
	end
	for i = 1, leaves do
		local c = clumps[i % #clumps + 1]
		local dir = rng:NextUnitVector()
		local p = c[1] + dir * c[2] * rng:NextNumber(0.72, 1.05)
		if height > 0 or p.Y > 0.1 then
			local frame = CFrame.lookAt(p, p + (dir + rng:NextUnitVector() * 0.8).Unit) * CFrame.Angles(0, 0, rng:NextNumber(0, 6.28))
			local w, h = frame.RightVector * size * 0.5, frame.UpVector * size
			local depth = math.clamp(((p - middle).Magnitude / radius), 0, 1)
			local lit = 0.55 + depth * 0.3 + math.clamp(dir.Y, -0.4, 1) * 0.22
			local c1 = shade(rng, 78 * lit + 8, 104 * lit + 8, 46 * lit + 4, 0.12)
			local c2 = shade(rng, 112 * lit + 8, 138 * lit + 8, 62 * lit + 4, 0.12)
			local soft = (p - middle).Unit + V(0, 0.35, 0)
			s.leaf(p - h * 0.5, p + w, p + h * 0.5, soft, c1, c2, c2)
			s.leaf(p - h * 0.5, p + h * 0.5, p - w, soft, c1, c2, c2)
		end
	end
	return s.finish(name)
end

-- Surfaces --------------------------------------------------------------------------
-- Smooth random blobs that repeat perfectly at the edge of the picture.
local function noise(seed, cells)
	local rng = Random.new(seed)
	local grid = table.create(cells * cells)
	for i = 1, cells * cells do
		grid[i] = rng:NextNumber()
	end
	return function(u, v) -- 0..1 in, 0..1 out
		local x, y = u * cells, v * cells
		local x0, y0 = math.floor(x), math.floor(y)
		local fx, fy = x - x0, y - y0
		fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
		local xa, xb = x0 % cells, (x0 + 1) % cells
		local ya, yb = (y0 % cells) * cells, ((y0 + 1) % cells) * cells
		local top = grid[ya + xa + 1] * (1 - fx) + grid[ya + xb + 1] * fx
		local bottom = grid[yb + xa + 1] * (1 - fx) + grid[yb + xb + 1] * fx
		return top * (1 - fy) + bottom * fy
	end
end

local function layers(seed, first, count)
	local list = {}
	for i = 1, count do
		list[i] = noise(seed + i, first * 2 ^ (i - 1))
	end
	return function(u, v)
		local total, weight, sum = 0, 1, 0
		for _, n in list do
			total += n(u, v) * weight
			sum += weight
			weight *= 0.5
		end
		return total / sum
	end
end

-- pixel(u, v) returns red, green, blue (0..1), height (0..1) and roughness (0..1)
local function surface(name, base, studs, bump, pixel, metal, N)
	N = N or 1024
	local color, rough, normal = buffer.create(N * N * 4), buffer.create(N * N * 4), buffer.create(N * N * 4)
	local shine = if metal then buffer.create(N * N * 4) else nil
	local heights = buffer.create(N * N * 4)
	local function byte(x)
		return math.clamp(math.floor(x * 255 + 0.5), 0, 255)
	end
	for y = 0, N - 1 do
		for x = 0, N - 1 do
			local r, g, b, h, k, m = pixel(x / N, y / N)
			local i = (y * N + x) * 4
			buffer.writeu32(color, i, byte(r) + byte(g) * 256 + byte(b) * 65536 + 4278190080)
			local q = byte(k)
			buffer.writeu32(rough, i, q + q * 256 + q * 65536 + 4278190080)
			buffer.writef32(heights, i, h)
			if shine then
				local w = byte(m)
				buffer.writeu32(shine, i, w + w * 256 + w * 65536 + 4278190080)
			end
		end
		if y % 24 == 0 then
			task.wait()
		end
	end
	for y = 0, N - 1 do
		local up, down = ((y - 1) % N) * N, ((y + 1) % N) * N
		for x = 0, N - 1 do
			local dx = buffer.readf32(heights, (y * N + (x - 1) % N) * 4) - buffer.readf32(heights, (y * N + (x + 1) % N) * 4)
			local dy = buffer.readf32(heights, (down + x) * 4) - buffer.readf32(heights, (up + x) * 4)
			local nx, ny = dx * bump, dy * bump
			local len = math.sqrt(nx * nx + ny * ny + 1)
			buffer.writeu32(normal, (y * N + x) * 4, byte(nx / len * 0.5 + 0.5) + byte(ny / len * 0.5 + 0.5) * 256 + byte(0.5 / len + 0.5) * 65536 + 4278190080)
		end
		if y % 48 == 0 then
			task.wait()
		end
	end
	local size = Vector2.new(N, N)
	local ids = {}
	for kind, pixels in { Color = color, Normal = normal, Roughness = rough, Metalness = shine } do
		local image = AssetService:CreateEditableImage({ Size = size })
		image:WritePixelsBuffer(Vector2.zero, size, pixels)
		ids[kind] = upload(image, Enum.AssetType.Image, "CityOfDevils_" .. name .. "_" .. kind)
		image:Destroy()
	end
	local variant = MaterialService:FindFirstChild(name) or Instance.new("MaterialVariant")
	variant.Name = name
	variant.BaseMaterial = base
	variant.StudsPerTile = studs
	variant.ColorMap = ids.Color
	variant.NormalMap = ids.Normal
	variant.RoughnessMap = ids.Roughness
	variant.MetalnessMap = ids.Metalness or ""
	variant.Parent = MaterialService
	return name .. " " .. ids.Color .. " " .. ids.Normal .. " " .. ids.Roughness
end

local function smooth(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- What guns, hands and sleeves are made of. These are small, so every scratch shows up close.
-- lines = { { x, y, angle, length, depth }, ... } scratched into the surface, wrapping at the edges
local function scratches(seed, count, long)
	local N = 512
	local map = buffer.create(N * N)
	local rng = Random.new(seed)
	for _ = 1, count do
		local x, y, a = rng:NextNumber(0, N), rng:NextNumber(0, N), rng:NextNumber(-0.5, 0.5) + (rng:NextNumber() < 0.25 and 1.3 or 0)
		local depth = rng:NextInteger(50, 255)
		local steps = math.floor(rng:NextNumber(0.2, 1) * long * N)
		for i = 1, steps do
			a += rng:NextNumber(-0.012, 0.012)
			x += math.cos(a)
			y += math.sin(a)
			local at = (math.floor(y) % N) * N + math.floor(x) % N
			buffer.writeu8(map, at, math.max(buffer.readu8(map, at), math.floor(depth * math.sin(i / steps * pi))))
		end
	end
	return function(u, v)
		return buffer.readu8(map, (math.floor(v * N) % N) * N + math.floor(u * N) % N) / 255
	end
end

function Art.gunSteel()
	local big, mid, fine = layers(71, 3, 4), layers(72, 9, 3), noise(73, 256)
	local cut, deep = scratches(74, 170, 0.35), scratches(75, 26, 0.7)
	return surface("GunSteel", Enum.Material.Metal, 1.3, 1.1, function(u, v)
		local s = math.max(cut(u, v) * 0.6, deep(u, v))
		local grease = smooth(0.45, 0.75, big(u, v)) -- finger marks and dried oil
		local c = 0.74 + (mid(u, v) - 0.5) * 0.16 + (fine(u, v) - 0.5) * 0.07 + s * 0.26
		return c, c * 0.995, c * 0.985, 0.5 - s * 0.35 + fine(u, v) * 0.05, 0.36 + grease * 0.2 + (mid(u, v) - 0.5) * 0.16 - s * 0.1, 0.72 + s * 0.2 - grease * 0.2
	end, true, 512)
end

function Art.gunPolymer()
	local big, grain, fine = layers(81, 4, 3), noise(82, 200), noise(83, 256)
	local cut = scratches(84, 60, 0.3)
	return surface("GunPolymer", Enum.Material.SmoothPlastic, 1.1, 2.4, function(u, v)
		local s = cut(u, v)
		local g = grain(u, v) * 0.65 + fine(u, v) * 0.35
		local rubbed = smooth(0.55, 0.8, big(u, v)) -- shiny where hands have been
		local c = 0.82 + (g - 0.5) * 0.14 + s * 0.2 - rubbed * 0.04
		return c, c, c, g * (0.5 - rubbed * 0.25) - s * 0.2, 0.74 - rubbed * 0.2 + s * 0.1
	end, false, 512)
end

function Art.gunWood()
	local warp, pores, big = layers(91, 3, 3), noise(92, 256), layers(93, 4, 3)
	local cut = scratches(94, 40, 0.25)
	return surface("GunWood", Enum.Material.SmoothPlastic, 1.6, 1.2, function(u, v)
		local ring = math.sin((v * 9 + warp(u * 0.35, v) * 5) * pi * 2) * 0.5 + 0.5
		local pore = smooth(0.7, 0.95, pores(u * 0.12, v))
		local s = cut(u, v)
		local c = 0.66 + ring * 0.2 - pore * 0.25 + (big(u, v) - 0.5) * 0.25 + s * 0.15
		return c, c * 0.97, c * 0.93, 0.5 - pore * 0.4 - s * 0.3, 0.42 + pore * 0.3 + (big(u, v) - 0.5) * 0.3
	end, false, 512)
end

function Art.skin()
	local big, pores, lines = layers(101, 5, 3), noise(102, 170), layers(103, 26, 2)
	return surface("HandSkin", Enum.Material.SmoothPlastic, 0.8, 0.45, function(u, v)
		local crease = 1 - smooth(0, 0.03, math.abs(lines(u, v) - 0.5))
		local p = pores(u, v)
		local c = 0.93 + (big(u, v) - 0.5) * 0.12 - crease * 0.05 + (p - 0.5) * 0.05
		return c, c * 0.985, c * 0.975, p * 0.35 - crease * 0.4, 0.58 + (big(v, u) - 0.5) * 0.2
	end, false, 512)
end

function Art.cloth()
	local big, fuzz = layers(111, 4, 3), noise(112, 256)
	return surface("SleeveCloth", Enum.Material.SmoothPlastic, 0.9, 2, function(u, v)
		local a, b = math.sin(u * 64 * pi * 2), math.sin(v * 64 * pi * 2)
		local knit = math.max(a * (b > 0 and 1 or 0.3), b * 0.6) * 0.5 + 0.5
		local c = 0.8 + (knit - 0.5) * 0.16 + (big(u, v) - 0.5) * 0.16 + (fuzz(u, v) - 0.5) * 0.12
		return c, c, c, knit * 0.5 + fuzz(u, v) * 0.15, 0.95
	end, false, 512)
end

-- The parts are tinted with their own Color, so these stay close to white.
-- wet: nothing = dry, 1 = damp and dark, 2 = standing water in the low spots
local function soak(wet, low, r, g, b, h, k)
	if not wet then
		return r, g, b, h, k
	end
	local dark = wet == 1 and 0.72 or 0.6
	local pool = wet == 2 and smooth(0.5, 0.57, low) or 0
	local function mix(x, water) -- standing water is a mirror, so it takes the color of the sky
		return x * dark * (1 - pool) + water * pool
	end
	return mix(r, 0.72), mix(g, 0.75), mix(b, 0.78), h * (1 - pool) + 0.25 * pool, (wet == 1 and k * 0.72 or k * 0.5) * (1 - pool) + 0.05 * pool, pool * 0.95
end
local WET = { "Damp", "Wet" }

function Art.asphalt(wet)
	local big, mid, grit, fine = layers(11, 3, 3), layers(21, 5, 4), noise(31, 256), noise(32, 512)
	local low = layers(35, 2, 4)
	return surface("CityAsphalt" .. (WET[wet] or ""), Enum.Material.Asphalt, 18, 2.2, function(u, v)
		local speck = grit(u, v) * 0.55 + fine(u, v) * 0.45
		local crackLine = math.abs(mid(u, v) - 0.5)
		local crack = (1 - smooth(0.002, 0.0065, crackLine)) * smooth(0.5, 0.62, big(v, u))
		local worn = big(u, v)
		local c = 0.72 + (worn - 0.5) * 0.38 + (speck - 0.5) * 0.36 + smooth(0.8, 0.95, speck) * 0.22 - crack * 0.12
		return soak(wet, low(u, v), c, c * 0.995, c * 0.985, speck * 0.5 - crack * 0.3, 0.9 - smooth(0.6, 0.8, worn) * 0.16)
	end, wet == 2)
end

function Art.concrete(wet)
	local big, mid, grit, fine = layers(41, 3, 4), layers(51, 4, 5), noise(61, 200), noise(62, 512)
	local low = layers(65, 2, 4)
	return surface("CityConcrete" .. (WET[wet] or ""), Enum.Material.Concrete, 16, 1.6, function(u, v)
		local stain = smooth(0.52, 0.75, big(u, v))
		local pore = smooth(0.9, 0.98, grit(u, v))
		local crack = (1 - smooth(0.0015, 0.005, math.abs(mid(u, v) - 0.5))) * smooth(0.55, 0.66, big(v, u))
		local c = 0.9 + (mid(v, u) - 0.5) * 0.2 + (fine(u, v) - 0.5) * 0.09 - stain * 0.05 - pore * 0.16 - crack * 0.07
		return soak(wet, low(u, v) - 0.04, c, c * 0.99, c * 0.965, fine(u, v) * 0.22 - pore * 0.6 - crack * 0.2, 0.86 + fine(u, v) * 0.08)
	end, wet == 2)
end

-- Old painted metal: chalky, chipped, rust bleeding down from the chips. rusty = 0..1
local function worn(name, base, rusty, seed)
	local big, mid, fine = layers(seed, 2, 5), layers(seed + 10, 24, 4), noise(seed + 20, 400)
	local run = noise(seed + 30, 60)
	return surface(name, base, 9, 1.5, function(u, v)
		local eaten = mid(u, v) * 0.5 + big(u, v) * 0.5 + rusty * 0.22
		local chip = smooth(0.65, 0.68, eaten)
		local bleed = math.min(smooth(0.5, 0.72, eaten) * (0.2 + run(u, 0.4) * 0.4) + rusty * 0.75, 1) * (1 - chip)
		local c = 0.88 + (big(v, u) - 0.5) * 0.24 + (fine(u, v) - 0.5) * 0.06
		local rust = 0.55 + (mid(v, u) - 0.5) * 0.7 + (fine(u, v) - 0.5) * 0.25
		local r, g, b = c, c * 0.99, c * 0.97
		local t = math.clamp(chip * 0.92 + bleed * 0.6, 0, 1)
		r, g, b = r + (rust * 0.92 - r) * t, g + (rust * 0.6 - g) * t, b + (rust * 0.42 - b) * t
		return r, g, b, 0.5 - chip * 0.3 + chip * fine(u, v) * 0.3, 0.62 + t * 0.32 + (big(u, v) - 0.5) * 0.15
	end)
end
function Art.metal()
	return worn("CityMetal", Enum.Material.Metal, 0.02, 211)
end
function Art.rust()
	return worn("CityRust", Enum.Material.CorrodedMetal, 0.62, 251)
end

-- Plain painted things: signs, trim, plastic, walls nobody washes.
function Art.paint()
	local big, mid, fine = layers(301, 2, 5), layers(311, 14, 3), noise(321, 480)
	local run, cut = noise(331, 70), scratches(341, 60, 0.2)
	return surface("CityPaint", Enum.Material.SmoothPlastic, 12, 0.7, function(u, v)
		local grime = smooth(0.48, 0.78, big(u, v)) * 0.2 + smooth(0.6, 0.95, run(u, 0.3)) * big(v, u) * 0.12
		local c = 0.97 - grime + (mid(u, v) - 0.5) * 0.1 + (fine(u, v) - 0.5) * 0.04 - cut(u, v) * 0.08
		return c, c * 0.985, c * 0.955, mid(u, v) * 0.5 + fine(u, v) * 0.1 - cut(u, v) * 0.15, 0.78 + (big(u, v) - 0.5) * 0.25
	end)
end

-- Sun-bleached boards. boards = how many across one tile (0 = one solid piece)
local function timber(name, base, boards, seed)
	local warp, pores, big, fine = layers(seed, 4, 3), noise(seed + 10, 400), layers(seed + 20, 3, 4), noise(seed + 30, 512)
	local rng = Random.new(seed)
	local tone, shift = {}, {}
	for i = 0, math.max(boards, 1) do
		tone[i], shift[i] = rng:NextNumber(0.76, 1.08), rng:NextNumber()
	end
	return surface(name, base, 8, 2.2, function(u, v)
		local n = math.max(boards, 1)
		local at = u * n
		local board = math.floor(at) % n
		local edge = boards > 0 and math.min(at % 1, 1 - at % 1) or 1
		local gap = 1 - smooth(0.012, 0.035, edge)
		local y = (v + shift[board]) % 1
		local ring = math.sin((u * 26 + warp(u, y * 0.3) * 5) * pi * 2) * 0.5 + 0.5
		local pore = smooth(0.66, 0.95, pores(u, y * 0.06))
		local grey = smooth(0.4, 0.7, big(u, v))
		local c = (0.74 + ring * 0.13 - pore * 0.2 + (fine(u, v) - 0.5) * 0.08) * tone[board] * (1 - gap * 0.75)
		return c, c * (0.95 + grey * 0.03), c * (0.88 + grey * 0.08), 0.6 - pore * 0.4 - gap * 0.6 + ring * 0.1, 0.84 + pore * 0.1
	end)
end
function Art.planks()
	return timber("CityPlanks", Enum.Material.WoodPlanks, 8, 401)
end
function Art.wood()
	return timber("CityWood", Enum.Material.Wood, 0, 441)
end

-- Packed dirt with pebbles, and the dead lawns around here.
function Art.dirt2()
	local big, mid, peb, fine = layers(501, 2, 5), layers(511, 16, 4), noise(521, 90), noise(522, 512)
	return surface("CityDirt", Enum.Material.Ground, 22, 3, function(u, v)
		local stone = smooth(0.82, 0.9, peb(u, v)) * smooth(0.4, 0.6, mid(v, u))
		local c = 0.78 + (big(u, v) - 0.5) * 0.4 + (mid(u, v) - 0.5) * 0.28 + (fine(u, v) - 0.5) * 0.2 + stone * 0.16
		return c, c * (0.95 + stone * 0.03), c * (0.86 + stone * 0.1), mid(u, v) * 0.4 + stone * 0.5 + fine(u, v) * 0.1, 0.95
	end)
end
function Art.lawn()
	local N = 1024
	local blades = buffer.create(N * N)
	local rng = Random.new(601)
	for _ = 1, 52000 do -- short blades, every way
		local x, y, a = rng:NextNumber(0, N), rng:NextNumber(0, N), rng:NextNumber(0, pi * 2)
		local tone = rng:NextInteger(60, 255)
		for i = 1, rng:NextInteger(7, 17) do
			a += rng:NextNumber(-0.12, 0.12)
			x += math.cos(a)
			y += math.sin(a)
			buffer.writeu8(blades, (math.floor(y) % N) * N + math.floor(x) % N, math.floor(tone * (0.55 + i / 34)))
		end
	end
	local big, mid = layers(611, 3, 5), layers(621, 20, 3)
	return surface("CityGrass", Enum.Material.Grass, 13, 2.6, function(u, v)
		local blade = buffer.readu8(blades, math.floor(v * N) * N + math.floor(u * N)) / 255
		local dead = 0.45 + smooth(0.35, 0.7, big(u, v)) * 0.45 -- burnt patches
		local bare = smooth(0.56, 0.72, big(v, u)) * (1 - blade * 0.75) * 0.8
		local c = 0.46 + blade * 0.46 + (mid(u, v) - 0.5) * 0.24
		local r, g, b = c * (0.86 + dead * 0.5), c * (1 + dead * 0.16), c * (0.66 + dead * 0.2)
		local d = 0.62 + (mid(v, u) - 0.5) * 0.3
		return r + (d * 1.02 - r) * bare, g + (d * 0.9 - g) * bare, b + (d * 0.72 - b) * bare, blade * 0.7 * (1 - bare * 0.7), 0.94
	end)
end

function Art.stucco()
	local big, streak, mid, grit, fine = layers(71, 2, 4), noise(81, 48), layers(91, 24, 3), noise(101, 180), noise(102, 420)
	return surface("CityStucco", Enum.Material.Plaster, 14, 0.9, function(u, v)
		local lumps = mid(u, v) * 0.5 + grit(u, v) * 0.35 + fine(u, v) * 0.25
		local drip = smooth(0.62, 0.9, streak(u, 0.31) * 0.6 + big(u, v) * 0.5) * 0.025
		local c = 0.93 + (big(u, v) - 0.5) * 0.13 + (lumps - 0.55) * 0.13 - drip
		return c, c * 0.993, c * 0.975, lumps, 0.93
	end)
end

function Art.brick()
	local COLS, ROWS = 12, 36 -- bricks across and up one tile
	local rng = Random.new(7)
	local tone, hue = {}, {}
	for i = 0, COLS * ROWS do
		tone[i] = rng:NextNumber(0.72, 1.06) * (rng:NextNumber() < 0.09 and 0.66 or 1)
		hue[i] = rng:NextNumber(-1, 1)
	end
	local big, wobble, grit, fine = layers(111, 3, 4), layers(121, 20, 3), noise(131, 220), noise(132, 512)
	return surface("CityBrick", Enum.Material.Brick, 12, 4, function(u, v)
		local row = math.floor(v * ROWS)
		local x = u * COLS + (row % 2) * 0.5
		local col = math.floor(x) % COLS
		local fx, fy = x - math.floor(x), v * ROWS - row
		local w = (wobble(u, v) - 0.5) * 0.05
		local edge = math.min(math.min(fx, 1 - fx) * 2.9, math.min(fy, 1 - fy)) + w
		local face = smooth(0.07, 0.15, edge)
		local grain = grit(u, v) * 0.6 + fine(u, v) * 0.4
		local soot = 1 - smooth(0.5, 0.8, big(u, v)) * 0.24
		local k = row * COLS + col
		local t = tone[k] * (0.86 + grain * 0.26) * soot
		local m = (0.6 + grain * 0.16) * soot
		local r = m + (0.60 * t + hue[k] * 0.02 - m) * face
		local g = m * 0.97 + (0.335 * t + hue[k] * 0.03 - m * 0.97) * face
		local b = m * 0.92 + (0.265 * t + hue[k] * 0.025 - m * 0.92) * face
		return r, g, b, face * 0.75 + grain * 0.22, 0.92 - face * 0.06
	end)
end

-- Street dirt and graffiti ------------------------------------------------------------
-- A see-through picture you can spray paint on.
local function canvas(W, H, seed)
	local rng = Random.new(seed)
	local px = buffer.create(W * H * 4)
	local c = { W = W, H = H, px = px, rng = rng }
	function c.dot(x, y, col, a)
		if x < 0 or y < 0 or x >= W or y >= H or a <= 0.004 then
			return
		end
		local i = (y * W + x) * 4
		local oa = buffer.readu8(px, i + 3) / 255
		local na = a + oa * (1 - a)
		for k = 0, 2 do
			local old = buffer.readu8(px, i + k)
			buffer.writeu8(px, i + k, math.clamp((col[k + 1] * a + old * oa * (1 - a)) / na, 0, 255))
		end
		buffer.writeu8(px, i + 3, math.clamp(na * 255, 0, 255))
	end
	-- a line of paint: soft edge, uneven coverage
	function c.line(x1, y1, r1, x2, y2, r2, col, alpha, patch)
		local r = math.max(r1, r2) * 1.25 + 1
		local dx, dy = x2 - x1, y2 - y1
		local len2 = math.max(dx * dx + dy * dy, 0.001)
		for y = math.floor(math.min(y1, y2) - r), math.ceil(math.max(y1, y2) + r) do
			for x = math.floor(math.min(x1, x2) - r), math.ceil(math.max(x1, x2) + r) do
				local t = math.clamp(((x - x1) * dx + (y - y1) * dy) / len2, 0, 1)
				local ex, ey = x - x1 - dx * t, y - y1 - dy * t
				local d = math.sqrt(ex * ex + ey * ey) / (r1 + (r2 - r1) * t)
				if d < 1.25 then
					local a = math.clamp((1.22 - d) / 0.4, 0, 1) * alpha
					if patch then
						a *= math.clamp(0.62 + math.noise(x / 38, y / 11, seed) * 0.9 + math.noise(x / 5, y / 5, seed) * 0.35, 0.12, 1)
					end
					c.dot(x, y, col, a)
				end
			end
		end
	end
	function c.drip(x, y, r, col, long)
		c.line(x, y, r, x + rng:NextNumber(-1.5, 1.5), y + long, r * 0.55, col, 0.85)
		c.line(x, y + long, r * 0.8, x, y + long + 2, r * 0.9, col, 0.9)
	end
	function c.path(points, r, col, o)
		o = o or {}
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			c.line(a.X, a.Y, r * (o.even and 1 or rng:NextNumber(0.85, 1.12)), b.X, b.Y, r * (o.even and 1 or rng:NextNumber(0.85, 1.12)), col, o.alpha or 0.93, o.patch)
			if not o.clean then
				for _ = 1, math.ceil((b - a).Magnitude / 3) do -- overspray
					local p = a:Lerp(b, rng:NextNumber())
					local ang, far = rng:NextNumber(0, 6.28), r * (1 + rng:NextNumber() ^ 2 * 3)
					c.dot(math.floor(p.X + math.cos(ang) * far), math.floor(p.Y + math.sin(ang) * far), col, rng:NextNumber(0.1, 0.5))
				end
				if rng:NextNumber() < (o.drips or 0.03) then
					c.drip(b.X, b.Y, r * 0.42, col, rng:NextNumber(0.06, 0.3) * H)
				end
			end
		end
	end
	return c
end

-- Letters as hand strokes: x to the right, y up, about 0.65 wide and 1 tall.
local GLYPHS = {
	A = { { 0, 0, 0.32, 1.05, 0.62, -0.05 }, { -0.08, 0.35, 0.75, 0.42 } },
	C = { { 0.6, 0.85, 0.3, 1, 0.04, 0.55, 0.2, 0.03, 0.62, 0.12 } },
	D = { { 0.06, 1, 0.1, 0 }, { -0.1, 0.95, 0.5, 0.85, 0.65, 0.45, 0.4, 0.05, 0, -0.02 } },
	E = { { 0.62, 1, 0.1, 0.92, 0.07, 0.5, 0.08, 0.06, 0.62, 0 }, { 0.05, 0.5, 0.5, 0.55 } },
	F = { { 0.68, 1.02, 0.08, 0.92, 0.1, -0.1 }, { 0.08, 0.5, 0.5, 0.56 } },
	H = { { 0.05, 1, 0.1, 0 }, { 0.55, 1.05, 0.5, -0.1 }, { 0, 0.48, 0.65, 0.55 } },
	I = { { 0.15, 1, 0.12, 0 } },
	K = { { 0.05, 1, 0.08, 0 }, { 0.6, 1, 0.08, 0.45, 0.68, -0.1 } },
	L = { { 0.1, 1, 0.06, 0.05, 0.65, 0 } },
	M = { { 0, 0, 0.1, 1, 0.32, 0.3, 0.55, 1, 0.65, 0 } },
	N = { { 0.05, 0, 0.1, 1, 0.5, 0, 0.58, 1.05 } },
	O = { { 0.35, 1, 0.03, 0.6, 0.15, 0.05, 0.5, 0.02, 0.62, 0.55, 0.35, 1, 0.2, 0.95 } },
	P = { { 0.08, -0.1, 0.1, 1 }, { 0, 0.95, 0.5, 0.95, 0.55, 0.6, 0.1, 0.45 } },
	R = { { 0.08, 0, 0.1, 1 }, { 0, 0.95, 0.5, 0.95, 0.52, 0.62, 0.1, 0.48, 0.7, -0.08 } },
	S = { { 0.62, 0.92, 0.25, 1, 0.08, 0.72, 0.5, 0.42, 0.45, 0.08, -0.02, 0.02 } },
	T = { { -0.05, 0.93, 0.7, 1.02 }, { 0.32, 1, 0.28, -0.1 } },
	U = { { 0.05, 1, 0.08, 0.15, 0.3, -0.02, 0.52, 0.2, 0.55, 1.02 } },
	V = { { 0, 1, 0.28, -0.05, 0.62, 1.08 } },
	Y = { { 0, 1, 0.3, 0.5, 0.62, 1.05 }, { 0.3, 0.5, 0.24, -0.1 } },
	["9"] = { { 0.52, 0.6, 0.15, 0.5, 0.1, 0.9, 0.45, 1, 0.52, 0.6, 0.42, -0.05 } },
	["0"] = { { 0.35, 1, 0.03, 0.6, 0.15, 0.05, 0.5, 0.02, 0.62, 0.55, 0.35, 1 } },
}
local ROUND = { C = true, D = true, O = true, P = true, S = true, U = true, ["9"] = true, ["0"] = true }

-- Bends a stroke into a smooth, slightly shaky curve.
local function curve(points, round, shake, rng)
	local out = {}
	for i = 1, #points - 1 do
		local p0, p1, p2, p3 = points[i - 1] or points[i], points[i], points[i + 1], points[i + 2] or points[i + 1]
		local pull = round and 0.5 or 0.16
		local m1, m2 = (p2 - p0) * pull, (p3 - p1) * pull
		for s = 0, 7 do
			local t = s / 8
			local t2, t3 = t * t, t * t * t
			local p = p1 * (2 * t3 - 3 * t2 + 1) + m1 * (t3 - 2 * t2 + t) + p2 * (3 * t2 - 2 * t3) + m2 * (t3 - t2)
			table.insert(out, p + Vector2.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * shake)
		end
	end
	table.insert(out, points[#points])
	return out
end

-- Calls fn(strokes) for each letter. x, y = left end of the baseline in pixels.
local function write(c, text, x, y, size, o, fn)
	local rng = c.rng
	local climb = o.climb or 0
	for letter in string.gmatch(text, ".") do
		local glyph = GLYPHS[letter]
		if glyph then
			local s = size * rng:NextNumber(0.86, 1.18)
			local lean, drop = (o.lean or 0.16) + rng:NextNumber(-0.07, 0.07), rng:NextNumber(-0.08, 0.08) * size
			local strokes = {}
			for _, raw in glyph do
				local pts = {}
				for i = 1, #raw, 2 do
					local gx = raw[i] + rng:NextNumber(-0.05, 0.05) + raw[i + 1] * lean
					local gy = raw[i + 1] + rng:NextNumber(-0.05, 0.05)
					table.insert(pts, Vector2.new(x + gx * s * (o.wide or 1), y - gy * s + drop))
				end
				table.insert(strokes, curve(pts, ROUND[letter], size * 0.004, rng))
			end
			fn(strokes, letter)
		end
		local step = size * (o.step or 0.72) * (letter == "I" and 0.5 or 1) * (letter == " " and 0.7 or 1)
		x += step
		y -= step * climb
	end
	return x, y
end

-- A one-colour tag, written fast.
local function tagged(c, text, x, y, size, col, o)
	o = o or {}
	local r = size * (o.fat or 0.05)
	local ex, ey = write(c, text, x, y, size, o, function(strokes)
		for _, s in strokes do
			c.path(s, r, col, { drips = o.drips or 0.025, alpha = o.alpha })
		end
	end)
	if o.tail then -- a quick underline that loops back
		local rng = c.rng
		local p = { Vector2.new(ex, ey + size * 0.1), Vector2.new((x + ex) / 2, (y + ey) / 2 + size * 0.28), Vector2.new(x - size * 0.2, y + size * 0.3), Vector2.new(ex + size * 0.15, ey + size * 0.36) }
		c.path(curve(p, true, 0.6, rng), r * 0.85, col, { drips = 0.04, alpha = o.alpha })
	end
end

-- A fat two-colour throw-up: outline first, patchy fill, then a shine.
local function throwup(c, text, x, y, size, fillCol, lineCol)
	local r = size * 0.19
	write(c, text, x, y, size, { step = 0.74, lean = 0.06, wide = 1.02 }, function(strokes)
		for _, s in strokes do
			c.path(s, r * 1.32, lineCol, { even = true, drips = 0.02, alpha = 0.95 })
		end
		for _, s in strokes do
			c.path(s, r, fillCol, { even = true, clean = true, patch = true, alpha = 0.97 })
		end
		local s = strokes[1]
		for i = 2, math.min(5, #s - 1) do
			local o = Vector2.new(-r * 0.42, -r * 0.3)
			c.path({ s[i] + o, s[i + 1] + o }, r * 0.09, { 222, 220, 212 }, { clean = true, alpha = 0.5 })
		end
	end)
end

-- The square of not-quite-matching paint the city rolls over old tags.
local function buff(c, x, y, w, h, col)
	for py = y, y + h do
		for px = x, x + w do
			local e = math.min(px - x, x + w - px, py - y, y + h - py) + math.noise(px / 14, py / 14, 5) * 12 + 4
			c.dot(px, py, col, math.clamp(e / 4, 0, 1) * (0.86 + math.noise(px / 60, py / 7, 2) * 0.3))
		end
	end
end

-- age it: chipped, thinned and dusty paint
local function weather(c, seed, amount)
	for i = 0, c.W * c.H - 1 do
		local a = buffer.readu8(c.px, i * 4 + 3)
		if a > 0 then
			local x, y = i % c.W, i // c.W
			local n = math.noise(x / 46, y / 46, seed) * 0.5 + math.noise(x / 9, y / 9, seed) * 0.4 + math.noise(x / 2.3, y / 2.3, seed) * 0.35
			buffer.writeu8(c.px, i * 4 + 3, math.clamp(a * math.clamp(1.02 - amount + n * 0.9 * amount * 2, 0.1, 0.96), 0, 255))
		end
	end
end

local INK, SILVER, RED, BLUE, GREEN, BONE = { 20, 19, 22 }, { 148, 150, 152 }, { 104, 26, 24 }, { 36, 52, 92 }, { 38, 62, 46 }, { 190, 184, 170 }

local SPRAY = {
	TagDevils = function(c)
		tagged(c, "DEVILS", 120, 340, 210, INK, { climb = 0.06, tail = true, fat = 0.045 })
		tagged(c, "LA", 800, 170, 80, INK, { fat = 0.05 })
	end,
	TagKasp = function(c)
		tagged(c, "KASPO", 140, 330, 220, RED, { climb = 0.05, tail = true, fat = 0.05, drips = 0.06 })
	end,
	TagFlats = function(c)
		tagged(c, "FLATS", 90, 350, 250, INK, { fat = 0.06, drips = 0.07, lean = 0.1 })
		tagged(c, "9OO", 790, 440, 110, INK, { fat = 0.05 })
	end,
	TagRip = function(c)
		tagged(c, "RIP", 150, 220, 150, BONE, { fat = 0.05, drips = 0.05 })
		tagged(c, "TITO", 330, 400, 180, BONE, { fat = 0.05, drips = 0.05, tail = true })
	end,
	Mess1 = function(c)
		tagged(c, "SNOE", 60, 200, 130, SILVER, { fat = 0.07, tail = true })
		tagged(c, "VEK", 470, 230, 190, INK, { climb = 0.1, drips = 0.06 })
		tagged(c, "MUNKY", 120, 420, 120, BLUE, { climb = 0.05, fat = 0.05 })
		tagged(c, "TCK", 660, 440, 110, RED, { fat = 0.06, drips = 0.08 })
		tagged(c, "HEF", 820, 180, 80, INK, { fat = 0.06 })
	end,
	Mess2 = function(c)
		buff(c, 90, 120, 430, 230, { 128, 120, 108 })
		buff(c, 560, 190, 300, 210, { 108, 106, 102 })
		tagged(c, "KASPO", 150, 300, 130, INK, { climb = 0.06, tail = true })
		tagged(c, "DVL", 600, 340, 150, INK, { fat = 0.06, drips = 0.08 })
		tagged(c, "NEK", 420, 460, 90, SILVER, { fat = 0.08 })
	end,
	ThrowSnoe = function(c)
		throwup(c, "SNOE", 130, 390, 270, SILVER, INK)
		tagged(c, "VEK", 760, 130, 80, INK, { fat = 0.05 })
	end,
	ThrowDvls = function(c)
		throwup(c, "DVLS", 130, 390, 270, { 92, 34, 34 }, INK)
		tagged(c, "TCK", 560, 470, 90, SILVER, { fat = 0.06, climb = 0.1 })
	end,
	ThrowAsh = function(c)
		throwup(c, "ASHR", 130, 390, 270, { 158, 152, 138 }, BLUE)
		tagged(c, "MUNKY", 420, 300, 110, INK, { fat = 0.06, climb = 0.12, drips = 0.08 })
	end,
	ThrowHek = function(c)
		throwup(c, "HEKO", 130, 390, 270, GREEN, INK)
		buff(c, 560, 260, 230, 150, { 118, 112, 102 })
	end,
}

-- Crew tags (Shared.Marks): white paint with a dark line, so the game can tint the paint the
-- crew's colour (Decal.Color3). The buff is the patch the old tag gets painted out with.
function Art.crewTag(text, keep)
	local seed = #text * 13 + string.byte(text, 1)
	local c = canvas(1024, 512, seed)
	if text == "Buff" then
		buff(c, 60, 50, 904, 412, { 255, 255, 255 })
	else
		throwup(c, text, 120, 385, 275, { 250, 250, 246 }, INK)
	end
	weather(c, seed * 0.29, text == "Buff" and 0.08 or 0.16)
	local size = Vector2.new(1024, 512)
	local image = AssetService:CreateEditableImage({ Size = size })
	image:WritePixelsBuffer(Vector2.zero, size, c.px)
	if keep then
		local id = upload(image, Enum.AssetType.Image, "CityOfDevils_Tag" .. text)
		image:Destroy()
		return id
	end
	return image
end

-- keep = true uploads them; otherwise you get pictures to look at first.
function Art.graffiti(name, keep)
	local seed = #name * 7 + string.byte(name, -1)
	local c = canvas(1024, 512, seed)
	SPRAY[name](c)
	weather(c, seed * 0.37, 0.22)
	local size = Vector2.new(1024, 512)
	local image = AssetService:CreateEditableImage({ Size = size })
	image:WritePixelsBuffer(Vector2.zero, size, c.px)
	if keep then
		local id = upload(image, Enum.AssetType.Image, "CityOfDevils_" .. name)
		image:Destroy()
		return id
	end
	return image
end

local DIRT = {
	-- rain streaks from the roof down, splashed mud at the bottom (repeats sideways)
	WallGrime = function(c)
		local col, fine, big = noise(201, 40), noise(202, 150), layers(203, 4, 4)
		for y = 0, c.H - 1 do
			local v = y / c.H
			for x = 0, c.W - 1 do
				local u = x / c.W
				local long = smooth(0.35, 0.95, col(u, 0.3)) * 0.75 + 0.08
				local run = (0.35 + fine(u, 0.6) * 0.65) * smooth(0.35, 0.8, col(u, 0.3)) * (1 - smooth(long * 0.4, long, v))
				local low = smooth(0.8 - big(u, v) * 0.16, 1.02, v) * (0.55 + fine(u, v) * 0.45)
				local blotch = smooth(0.52, 0.78, big(u, v)) * 0.34
				local a = math.max(run * 0.62, low * 0.8, blotch)
				c.dot(x, y, { 30, 26, 21 }, a)
			end
		end
	end,
	-- spills, gum, tyre dirt and cracks for sidewalks and roads
	GroundGrime = function(c)
		local big, mid, fine = layers(211, 3, 5), layers(212, 4, 5), noise(213, 220)
		for y = 0, c.H - 1 do
			for x = 0, c.W - 1 do
				local u, v = x / c.W, y / c.H
				local stain = smooth(0.48, 0.74, big(u, v)) * 0.62
				local crack = (1 - smooth(0.0016, 0.0046, math.abs(mid(u, v) - 0.5))) * smooth(0.44, 0.58, big(v, u)) * 0.85
				c.dot(x, y, { 24, 22, 19 }, math.max(stain * (0.6 + fine(u, v) * 0.4), crack))
			end
		end
		local rng = c.rng
		for _ = 1, 110 do -- gum and drips
			local x, y, r = rng:NextInteger(12, c.W - 12), rng:NextInteger(12, c.H - 12), rng:NextNumber(1, 3)
			c.line(x, y, r, x + 1, y, r, { 26, 25, 24 }, rng:NextNumber(0.4, 0.8))
		end
		for _ = 1, 7 do -- oil
			local x, y = rng:NextInteger(90, c.W - 90), rng:NextInteger(90, c.H - 90)
			for _ = 1, 9 do
				local r = rng:NextNumber(8, 26)
				local ox, oy = x + rng:NextNumber(-26, 26), y + rng:NextNumber(-26, 26)
				c.line(ox, oy, r, ox + 4, oy, r, { 12, 11, 11 }, 0.28)
			end
		end
	end,
	-- flattened paper, cups, wrappers and leaves
	Litter = function(c)
		local rng = c.rng
		local tones = { { 142, 137, 124 }, { 118, 113, 102 }, { 96, 78, 56 }, { 74, 62, 46 }, { 84, 86, 88 }, { 92, 58, 50 }, { 66, 72, 84 }, { 62, 52, 40 } }
		local heaps = {}
		for i = 1, 5 do -- the wind piles it up in a few spots
			heaps[i] = Vector2.new(rng:NextInteger(200, c.W - 200), rng:NextInteger(200, c.H - 200))
		end
		for i = 1, 110 do
			local leaf = i > 24
			local x, y = rng:NextInteger(50, c.W - 50), rng:NextInteger(40, c.H - 40)
			if rng:NextNumber() < 0.65 then
				local near = heaps[rng:NextInteger(1, 5)]
				x, y = math.floor(near.X + rng:NextNumber(-1, 1) * 140), math.floor(near.Y + rng:NextNumber(-1, 1) * 140)
			end
			local w, h = leaf and rng:NextNumber(3, 8) or rng:NextNumber(8, 24), leaf and rng:NextNumber(2, 4) or rng:NextNumber(6, 17)
			local ang = rng:NextNumber(0, 3.14)
			local col = leaf and tones[rng:NextInteger(3, 4)] or tones[rng:NextInteger(1, 8)]
			local cs, sn, R = math.cos(ang), math.sin(ang), math.ceil(w + h)
			for py = -R, R do
				for px = -R, R do
					local a, b = (px * cs + py * sn) / w, (py * cs - px * sn) / h
					local edge = 1 + math.noise(px / 6, py / 6, i) * 0.5
					if math.abs(a) < edge and math.abs(b) < edge then
						local k = 0.84 + math.noise(px / 13 + i, py / 13, 3) * 0.45 -- soft creases
						c.dot(x + px, y + py, { col[1] * k, col[2] * k, col[3] * k }, 0.95)
					elseif math.abs(a - 0.12) < edge and math.abs(b - 0.16) < edge then
						c.dot(x + px, y + py, { 12, 12, 12 }, 0.4) -- a thin shadow
					end
				end
			end
		end
	end,
}

function Art.dirt(name, keep)
	local N = 1024
	local c = canvas(N, N, 77)
	DIRT[name](c)
	local size = Vector2.new(N, N)
	local image = AssetService:CreateEditableImage({ Size = size })
	image:WritePixelsBuffer(Vector2.zero, size, c.px)
	if keep then
		local id = upload(image, Enum.AssetType.Image, "CityOfDevils_" .. name)
		image:Destroy()
		return id
	end
	return image
end

-- Weather -------------------------------------------------------------------------------
-- Little see-through pictures for rain, splashes and things blowing down the street.
local WEATHER = {
	RainStreak = function(put)
		for y = 0, 127 do
			local t = y / 127
			for x = -3, 3 do
				put(64 + x, y, 255, math.sin(t * pi) ^ 0.7 * math.exp(-x * x / 1.6) * 0.8)
			end
		end
	end,
	RainSheet = function(put, rng)
		for _ = 1, 46 do
			local x, from, long, power = rng:NextNumber(6, 121), rng:NextNumber(0, 100), rng:NextNumber(12, 34), rng:NextNumber(0.2, 0.75)
			for y = 0, long do
				put(math.floor(x), math.floor(from + y), 255, math.sin(y / long * pi) * power)
			end
		end
	end,
	RainSplash = function(put, rng)
		for i = 1, 16 do -- drops thrown up and out, over a flat ring
			local a = i / 16 * pi
			local reach = rng:NextNumber(26, 52)
			local x, y = 64 + math.cos(a) * reach, 84 - math.sin(a) * reach * 0.9
			local r = rng:NextNumber(1.6, 3.6)
			for dx = -4, 4 do
				for dy = -4, 4 do
					put(math.floor(x + dx), math.floor(y + dy), 255, math.clamp(r - math.sqrt(dx * dx + dy * dy), 0, 1) * 0.9)
				end
			end
		end
		for i = 0, 720 do
			local a = i / 720 * pi * 2
			put(math.floor(64 + math.cos(a) * 44), math.floor(90 + math.sin(a) * 11), 255, 0.5)
		end
	end,
	Scrap = function(put, rng)
		local edge = {}
		for i = 0, 63 do
			edge[i] = rng:NextNumber(0.86, 1)
		end
		for y = 0, 127 do
			for x = 0, 127 do
				local dx, dy = (x - 64) / 50, (y - 64) / 34
				local a = math.atan2(dy, dx)
				local r = math.max(math.abs(dx), math.abs(dy)) / edge[math.floor((a + pi) / (2 * pi) * 63)]
				local fold = math.sin(x * 0.11 + y * 0.07) > 0.2 and 1 or 0.8
				put(x, y, 255 * fold, r < 1 and 1 or 0)
			end
		end
	end,
}

function Art.weather(name)
	local N = 128
	local px = buffer.create(N * N * 4)
	for i = 0, N * N - 1 do
		buffer.writeu32(px, i * 4, 0x00FFFFFF)
	end
	WEATHER[name](function(x, y, tone, alpha)
		if x >= 0 and x < N and y >= 0 and y < N then
			local at = (y * N + x) * 4
			local a = math.max(buffer.readu8(px, at + 3), math.floor(alpha * 255))
			tone = math.floor(tone)
			buffer.writeu32(px, at, tone + tone * 256 + tone * 65536 + a * 16777216)
		end
	end, Random.new(#name * 7))
	local image = AssetService:CreateEditableImage({ Size = Vector2.new(N, N) })
	image:WritePixelsBuffer(Vector2.zero, Vector2.new(N, N), px)
	local id = upload(image, Enum.AssetType.Image, "CityOfDevils_" .. name)
	image:Destroy()
	return id
end

-- Faces -------------------------------------------------------------------------------
-- Painted for the plain blocky head (Looks.HEAD): 512 is the middle, the eyes sit at 505
-- and the mouth at 745. Everything else stays see-through, so any skin tone works.
local INK, SHADE = { 22, 15, 12 }, { 30, 12, 6 }
local FACES = {
	Neutral = { brow = { -78, -74 }, lid = 0.18, tilt = 0.06 },
	Serious = { brow = { -56, -78 }, lid = 0.34, tilt = 0.26 },
	Angry = { brow = { -38, -88 }, lid = 0.42, tilt = 0.5, frown = 13 },
	Squint = { brow = { -50, -62 }, lid = 0.66, tilt = 0.14, under = 0.2 },
	Tired = { brow = { -78, -62 }, lid = 0.5, tilt = -0.12, bags = true, frown = 10 },
	Scar = { brow = { -54, -76 }, lid = 0.34, tilt = 0.24, scar = true },
	FaceTattoo = { brow = { -56, -78 }, lid = 0.36, tilt = 0.26, cross = true, nick = true },
	TearTattoo = { brow = { -46, -84 }, lid = 0.4, tilt = 0.4, tear = true },
	BrowCut = { brow = { -56, -76 }, lid = 0.34, tilt = 0.24, cut = true },
	Bruised = { brow = { -54, -74 }, lid = 0.4, tilt = 0.22, bruise = true, frown = 11 },
	Goatee = { brow = { -58, -72 }, lid = 0.42, tilt = 0.16, goatee = true, bags = true },
	OldTear = { brow = { -50, -78 }, lid = 0.42, tilt = 0.28, goatee = true, tear = true, cut = true },
	-- women: thin arched brows, lashes and lips
	HerCalm = { brow = { -62, -80 }, lid = 0.26, tilt = 0.14, her = true },
	HerHard = { brow = { -48, -86 }, lid = 0.42, tilt = 0.34, her = true, frown = 9 },
	HerTired = { brow = { -66, -70 }, lid = 0.5, tilt = 0.04, her = true, bags = true },
	-- more to choose from in the mirror
	Easy = { brow = { -74, -80 }, lid = 0.3, tilt = 0.02, smirk = 1 },
	Stubble = { brow = { -60, -76 }, lid = 0.32, tilt = 0.18, stubble = true },
	Moustache = { brow = { -62, -74 }, lid = 0.36, tilt = 0.14, stache = true },
	Beard = { brow = { -58, -76 }, lid = 0.36, tilt = 0.2, beard = true, bushy = 1.15 },
	ChinStrap = { brow = { -56, -80 }, lid = 0.34, tilt = 0.26, strap = true },
	Heavy = { brow = { -48, -66 }, lid = 0.44, tilt = 0.18, bushy = 1.45, stubble = true },
	Bandage = { brow = { -50, -80 }, lid = 0.38, tilt = 0.3, plaster = true, nick = true },
	Elder = { brow = { -62, -62 }, lid = 0.52, tilt = -0.04, beard = true, grey = true, bags = true, lines = true },
	HerSmirk = { brow = { -56, -88 }, lid = 0.34, tilt = 0.28, her = true, smirk = -1 },
	HerCut = { brow = { -52, -84 }, lid = 0.38, tilt = 0.3, her = true, cut = true, nick = true },
	HerTear = { brow = { -50, -84 }, lid = 0.4, tilt = 0.32, her = true, tear = true },
	HerSoft = { brow = { -70, -76 }, lid = 0.16, tilt = 0.06, her = true, frown = 3 },
}

function Art.face(name, keep)
	local f, N = FACES[name], 1024
	local c = canvas(N, N, #name * 31)
	local V2 = Vector2.new
	local function cloud(x, y, rx, ry, col, alpha)
		for py = math.floor(y - ry), math.ceil(y + ry) do
			for px = math.floor(x - rx), math.ceil(x + rx) do
				local d = ((px - x) / rx) ^ 2 + ((py - y) / ry) ^ 2
				if d < 1 then
					c.dot(px, py, col, alpha * (1 - d) ^ 1.5)
				end
			end
		end
	end
	local function stroke(points, r0, r1, col, alpha)
		local n = #points - 1
		for i = 1, n do
			local a, b = points[i], points[i + 1]
			c.line(a.X, a.Y, r0 + (r1 - r0) * (i - 1) / n, b.X, b.Y, r0 + (r1 - r0) * i / n, col, alpha)
		end
	end

	for side = -1, 1, 2 do
		local ex, ey = 512 + side * 118, 505
		cloud(ex, ey - 20, 105, 72, SHADE, 0.3) -- under the brow
		if f.bruise and side == 1 then
			cloud(ex + 18, ey + 55, 112, 100, { 74, 22, 74 }, 0.85)
			cloud(ex + 34, ey + 78, 66, 50, { 44, 10, 52 }, 0.7)
		end
		-- the eye, with the lid cutting across the top
		for py = ey - 48, ey + 48 do
			for px = ex - 37, ex + 37 do
				local d = math.sqrt(((px - ex) / 33) ^ 2 + ((py - ey) / 43) ^ 2)
				local lid = ey - 38 + f.lid * 76 - (px - ex) * side * f.tilt
				local low = ey + 38 - (f.under or 0) * 76
				local a = math.clamp((1 - d) * 22, 0, 1) * math.clamp((py - lid) / 2.5, 0, 1) * math.clamp((low - py) / 2.5, 0, 1)
				c.dot(px, py, INK, a)
			end
		end
		local lidY = ey - 38 + f.lid * 76
		stroke({ V2(ex - side * 38, lidY + 38 * f.tilt), V2(ex + side * 38, lidY - 38 * f.tilt) }, 5, 4, INK, 0.9)
		cloud(ex - 9, math.max(ey - 8, lidY + 14), 7, 7, { 235, 225, 215 }, 0.9)
		if f.bags then
			stroke({ V2(ex - 34, ey + 50), V2(ex, ey + 60), V2(ex + 34, ey + 50) }, 4, 3, SHADE, 0.5)
			cloud(ex, ey + 46, 52, 24, SHADE, 0.35)
		end
		if f.her then
			for k = 0, 3 do
				local x, y = ex + side * (14 + k * 8), lidY - (14 + k * 8) * f.tilt
				stroke({ V2(x, y), V2(x + side * (9 + k * 5), y - 9 - k * 1.5), V2(x + side * (15 + k * 8), y - 19 - k) }, 4.5, 1.5, INK, 0.9)
			end
		end
		-- brows
		local inner, outer = V2(512 + side * 50, ey + f.brow[1]), V2(512 + side * 196, ey + f.brow[2])
		local middle = inner:Lerp(outer, 0.55) - V2(0, 13)
		local path = {}
		for k = 0, 12 do
			local t = k / 12
			path[k + 1] = inner:Lerp(middle, t):Lerp(middle:Lerp(outer, t), t)
		end
		for k = 1, 12 do
			if not (f.cut and side == 1 and (k == 8 or k == 10)) then
				local thick = f.her and 0.5 or f.bushy or 1
				c.line(path[k].X, path[k].Y, (19 - k * 0.75) * thick, path[k + 1].X, path[k + 1].Y, (18.3 - k * 0.75) * thick, INK, 0.95)
			end
		end
	end

	-- a hint of a nose, the mouth and the shadow under it
	cloud(512, 640, 58, 22, SHADE, 0.16)
	local drop = f.frown or 7
	if f.her then
		cloud(512, 752, 92, 50, { 112, 44, 42 }, 0.9)
		cloud(512, 770, 70, 34, { 138, 62, 56 }, 0.7)
	end
	local up = f.smirk or 0 -- one corner pulled up
	stroke({ V2(434, 745 + drop - math.max(-up, 0) * 22), V2(472, 745), V2(512, 743), V2(552, 745), V2(590, 745 + drop - math.max(up, 0) * 22) }, 7.5, 7.5, INK, 0.92)
	cloud(512, 778, 62, 16, SHADE, 0.35)

	local rng = c.rng
	local function hairs(count, fn, alpha)
		for _ = 1, count do
			local x, y, dx, dy = fn()
			local col = f.grey and rng:NextNumber() < 0.62 and { 150, 144, 136 } or INK
			c.line(x, y, 2.6, x + dx, y + dy, 1.6, col, alpha or 0.62)
		end
	end
	if f.goatee or f.stache or f.beard then
		hairs(f.goatee and 330 or 480, function() -- moustache
			local t = rng:NextNumber(-1, 1)
			return 512 + t * 92, 712 + t * t * 20 + rng:NextNumber(-11, 11), t * 9, 11
		end)
	end
	if f.beard or f.strap or f.stubble then -- along the jaw, thinner up the cheeks
		local function jaw(t) -- t: -1 = one ear, 1 = the other
			local a = t * math.pi / 2
			return 512 + math.sign(a) * math.abs(math.sin(a)) ^ 0.55 * 262, 600 + math.cos(a) ^ 0.5 * 262
		end
		local thick = f.beard and 128 or f.strap and 26 or 135
		if f.stubble or f.beard then -- the shadow of it, under the hairs
			for k = -14, 14 do
				local x, y = jaw(k / 15)
				cloud(x + (512 - x) * 0.18, y - 42 * math.cos(k / 15 * math.pi / 2), 66, 60, f.grey and { 70, 66, 62 } or SHADE, f.beard and 0.34 or 0.16)
			end
		end
		hairs(f.beard and 3600 or f.strap and 1300 or 2600, function()
			for _ = 1, 20 do
				local t = rng:NextNumber(-1, 1)
				local x, y = jaw(t)
				local deep = rng:NextNumber() ^ (f.beard and 0.9 or 1.1) * thick
				y -= deep * math.cos(t * math.pi / 2) -- inwards from the jaw
				x -= deep * 0.6 * math.sin(t * math.pi / 2)
				if not (math.abs(x - 512) < 96 and y > 722 and y < 782) then -- not over the mouth
					return x, y, -t * 5 + rng:NextNumber(-2, 2), f.stubble and 3 or 13
				end
			end
			return 512, 850, 0, 8
		end, f.stubble and 0.22 or 0.6)
	end
	if f.lines then
		for k = 0, 2 do
			stroke({ V2(400, 362 - k * 34), V2(460, 354 - k * 34), V2(512, 358 - k * 34), V2(566, 354 - k * 34), V2(624, 362 - k * 34) }, 3, 3, SHADE, 0.34)
		end
		for side = -1, 1, 2 do
			stroke({ V2(512 + side * 78, 668), V2(512 + side * 112, 716) }, 4, 3, SHADE, 0.4)
			stroke({ V2(512 + side * 172, 500), V2(512 + side * 204, 486) }, 3, 2, SHADE, 0.4)
			stroke({ V2(512 + side * 172, 512), V2(512 + side * 206, 516) }, 3, 2, SHADE, 0.4)
		end
	end
	if f.plaster then -- across the nose
		for _, at in { { { 120, 84, 60 }, 27 }, { { 198, 160, 122 }, 24 } } do
			stroke({ V2(436, 622), V2(512, 612), V2(588, 622) }, at[2], at[2], at[1], 1)
		end
		for k = -1, 1 do
			c.line(512 + k * 14, 606, 3, 512 + k * 14, 620, 3, { 150, 112, 80 }, 0.7)
		end
	end
	if f.goatee then
		for side = -1, 1, 2 do
			hairs(120, function()
				return 512 + side * rng:NextNumber(84, 102), rng:NextNumber(728, 812), -side * 3, 13
			end)
		end
		hairs(420, function() -- chin
			local t = rng:NextNumber(-1, 1)
			return 512 + t * 88, rng:NextNumber(800, 846 - t * t * 18), -t * 4, 13
		end)
	end
	if f.scar then
		stroke({ V2(268, 560), V2(296, 618), V2(318, 690), V2(352, 742) }, 7, 4, { 92, 30, 24 }, 0.7)
		stroke({ V2(270, 562), V2(298, 619), V2(320, 690) }, 2.5, 2, { 206, 140, 118 }, 0.6)
		stroke({ V2(262, 660), V2(330, 620) }, 4, 3, { 92, 30, 24 }, 0.5)
	end
	if f.nick then
		stroke({ V2(330, 650), V2(352, 700) }, 4, 3, { 92, 30, 24 }, 0.6)
	end
	if f.cross then
		stroke({ V2(742, 592), V2(742, 694) }, 7.5, 7.5, { 20, 22, 30 }, 0.88)
		stroke({ V2(712, 624), V2(772, 624) }, 7.5, 7.5, { 20, 22, 30 }, 0.88)
	end
	if f.tear then
		cloud(672, 586, 15, 17, { 18, 20, 28 }, 1)
		cloud(672, 586, 14, 16, { 18, 20, 28 }, 1)
		stroke({ V2(672, 562), V2(672, 586) }, 2, 9, { 18, 20, 28 }, 0.95)
	end

	local size = Vector2.new(N, N)
	local image = AssetService:CreateEditableImage({ Size = size })
	image:WritePixelsBuffer(Vector2.zero, size, c.px)
	if keep then
		local id = upload(image, Enum.AssetType.Image, "CityOfDevils_Face" .. name)
		image:Destroy()
		return id
	end
	return image
end

-- Jail ink (Selves.Ink): faded blue-black line work for a forearm, drawn tall (0.7 wide, like the
-- front of a lower arm). Hand-poked, so the lines wobble and the shading is dots.
local TATTOO = {}
local TAT_INK = { 34, 40, 56 }

function TATTOO.Rose(c, line, dots)
	local V2 = Vector2.new
	local cx, cy = 179, 190
	local spiral = {}
	for i = 0, 40 do
		local t = i / 40 * 2.6 * math.pi
		local r = 6 + t * 6.5
		table.insert(spiral, V2(cx + math.cos(t) * r, cy + math.sin(t) * r * 0.82))
	end
	line(spiral, 3.2, 3.6)
	for k = 0, 4 do -- the outer petals
		local a0 = k / 5 * math.pi * 2 + 0.3
		local pts = {}
		for i = 0, 12 do
			local a = a0 + i / 12 * 1.7
			local r = 64 + math.sin(i / 12 * math.pi) * 18
			table.insert(pts, V2(cx + math.cos(a) * r, cy + math.sin(a) * r * 0.82))
		end
		line(pts, 3.6, 3.2)
		dots(function()
			local a = a0 + c.rng:NextNumber(0.2, 1.5)
			local r = c.rng:NextNumber(50, 72)
			return cx + math.cos(a) * r, cy + math.sin(a) * r * 0.82
		end, 70)
	end
	local stem = { V2(cx, cy + 70), V2(cx - 10, cy + 130), V2(cx + 6, cy + 190), V2(cx - 6, cy + 250) }
	line(stem, 4.2, 3.4)
	for i, y in { 120, 165, 205, 236 } do
		local s = i % 2 == 0 and 1 or -1
		local x = cx + (i == 1 and -9 or i == 3 and 3 or 0)
		line({ V2(x, cy + y), V2(x + s * 16, cy + y - 12) }, 3, 1)
	end
	for _, leaf in { { -1, 150 }, { 1, 205 } } do
		local s, y = leaf[1], cy + leaf[2]
		local tip = V2(cx + s * 78, y - 26)
		line({ V2(cx, y), V2(cx + s * 34, y - 30), tip }, 3, 2.6)
		line({ V2(cx, y), V2(cx + s * 42, y + 2), tip }, 3, 2.6)
		line({ V2(cx, y), tip }, 1.6, 1.2)
	end
end

function TATTOO.Clock(c, line, dots)
	local V2 = Vector2.new
	local cx, cy = 179, 250
	for _, r in { 108, 94 } do
		local ring = {}
		for i = 0, 48 do
			local a = i / 48 * math.pi * 2
			table.insert(ring, V2(cx + math.cos(a) * r, cy + math.sin(a) * r))
		end
		line(ring, r > 100 and 4.4 or 2.6, r > 100 and 4.4 or 2.6)
	end
	dots(function()
		local a, r = c.rng:NextNumber(0, math.pi * 2), c.rng:NextNumber(95, 107)
		return cx + math.cos(a) * r, cy + math.sin(a) * r
	end, 500)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		local long = i % 3 == 0 and 22 or 11
		line({ V2(cx + math.cos(a) * 88, cy + math.sin(a) * 88), V2(cx + math.cos(a) * (88 - long), cy + math.sin(a) * (88 - long)) }, i % 3 == 0 and 4 or 2.4, 2.4)
	end
	local function hand(a, long, w)
		local tip = V2(cx + math.cos(a) * long, cy + math.sin(a) * long)
		local side = V2(-math.sin(a), math.cos(a)) * w
		local mid = V2(cx + math.cos(a) * long * 0.3, cy + math.sin(a) * long * 0.3)
		line({ V2(cx, cy), mid + side, tip, mid - side, V2(cx, cy) }, 2.4, 2.4)
	end
	hand(-math.pi / 2 - 2 * math.pi / 12 * 1, 52, 8) -- ten past
	hand(-math.pi / 2 + 2 * math.pi / 12 * 2, 76, 6)
	dots(function()
		return cx + c.rng:NextNumber(-6, 6), cy + c.rng:NextNumber(-6, 6)
	end, 120)
end

function TATTOO.Star(c, line, dots)
	local V2 = Vector2.new
	local cx, cy = 179, 250
	local tips, ins = {}, {}
	for i = 0, 4 do
		local a = -math.pi / 2 + i / 5 * math.pi * 2
		tips[i] = V2(cx + math.cos(a) * 128, cy + math.sin(a) * 128)
		local b = a + math.pi / 5
		ins[i] = V2(cx + math.cos(b) * 52, cy + math.sin(b) * 52)
	end
	local C = V2(cx, cy)
	for i = 0, 4 do
		local t, r, l = tips[i], ins[i], ins[(i + 4) % 5]
		line({ l, t, r }, 3.8, 3.8)
		line({ t, C }, 2.2, 2.2)
		-- the dark half: filled with tight dots
		local function inside(p)
			local function s(a, b, q)
				return (b.X - a.X) * (q.Y - a.Y) - (b.Y - a.Y) * (q.X - a.X)
			end
			local d1, d2, d3 = s(t, r, p), s(r, C, p), s(C, t, p)
			return not ((d1 < 0 or d2 < 0 or d3 < 0) and (d1 > 0 or d2 > 0 or d3 > 0))
		end
		local x0, x1 = math.min(t.X, r.X, cx), math.max(t.X, r.X, cx)
		local y0, y1 = math.min(t.Y, r.Y, cy), math.max(t.Y, r.Y, cy)
		for y = math.floor(y0), math.ceil(y1) do
			for x = math.floor(x0), math.ceil(x1) do
				if inside(V2(x, y)) then
					c.dot(x, y, TAT_INK, 0.62 + math.noise(x / 6, y / 6, i) * 0.3)
				end
			end
		end
	end
end

function TATTOO.Mom(c, line, dots, write)
	local V2 = Vector2.new
	local cx, cy = 179, 205
	local heart = {}
	for i = 0, 60 do
		local t = i / 60 * math.pi * 2
		local x = 16 * math.sin(t) ^ 3
		local y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
		table.insert(heart, V2(cx + x * 7.2, cy - y * 7.2))
	end
	line(heart, 4, 4)
	dots(function()
		local t = c.rng:NextNumber(0, math.pi * 2)
		local k = c.rng:NextNumber(0.78, 0.97)
		local x = 16 * math.sin(t) ^ 3
		local y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
		return cx + x * 7.2 * k, cy - y * 7.2 * k
	end, 700)
	-- the banner across it, with folded ends
	local top, low = 238, 302
	line({ V2(56, top), V2(302, top - 6) }, 3.2, 3.2)
	line({ V2(56, low), V2(302, low - 6) }, 3.2, 3.2)
	line({ V2(56, top), V2(56, low) }, 3, 3)
	line({ V2(302, top - 6), V2(302, low - 6) }, 3, 3)
	for _, e in { { 56, -1 }, { 302, 1 } } do
		local x, s = e[1], e[2]
		local y = e[1] == 56 and 0 or -6
		line({ V2(x, top + y + 16), V2(x + s * 40, top + y + 16), V2(x + s * 24, low + y - 16 + 22), V2(x + s * 40, low + y + 22), V2(x, low + y + 22), V2(x, low + y) }, 3, 3)
	end
	write("MOM", 108, 292, 62)
end

function TATTOO.Thorn(c, line, dots)
	local V2 = Vector2.new
	local function at(y)
		return V2(179 + math.sin(y / 46) * 62, y)
	end
	local vine = {}
	for y = 30, 482, 8 do
		table.insert(vine, at(y))
	end
	line(vine, 5, 5)
	local side = 1
	for y = 50, 470, 30 do
		local p, q = at(y), at(y + 4)
		local dir = (q - p).Unit
		local n = V2(-dir.Y, dir.X) * side
		line({ p + n * 3, p + n * 26 - dir * 10 }, 3.4, 0.6)
		side = -side
	end
	for _, y in { 120, 260, 400 } do
		local p = at(y)
		local s = math.cos(y / 46) > 0 and 1 or -1
		local tip = p + V2(s * 64, -30)
		line({ p, p + V2(s * 26, -36), tip }, 2.8, 2.4)
		line({ p, p + V2(s * 40, 4), tip }, 2.8, 2.4)
		dots(function()
			local t = c.rng:NextNumber(0.2, 0.8)
			return p.X + (tip.X - p.X) * t + c.rng:NextNumber(-6, 6), p.Y + (tip.Y - p.Y) * t + c.rng:NextNumber(-6, 6)
		end, 80)
	end
end

function Art.tattoo(name, keep)
	-- drawn on a 358 x 512 sheet, but only the middle is kept, so it fills more of the arm
	local W, H, OX, OY = 320, 457, 19, 27
	local c = canvas(W, H, #name * 17)
	local rng = c.rng
	local dot = c.dot
	function c.dot(x, y, col, a)
		dot(x - OX, y - OY, col, a)
	end
	local function line(points, r0, r1)
		local n = #points - 1
		for i = 1, n do
			local a, b = points[i], points[i + 1]
			local w = rng:NextNumber(0.9, 1.1)
			c.line(a.X, a.Y, (r0 + (r1 - r0) * (i - 1) / n) * w, b.X, b.Y, (r0 + (r1 - r0) * i / n) * w, TAT_INK, 0.86)
		end
	end
	local function dots(where, count)
		for _ = 1, count do
			local x, y = where()
			c.line(x, y, 1.3, x, y, 1.3, TAT_INK, rng:NextNumber(0.3, 0.7))
		end
	end
	local function scribble(text, x, y, size)
		write(c, text, x, y, size, { lean = 0.08, step = 0.78 }, function(strokes)
			for _, s in strokes do
				c.path(s, size * 0.06, TAT_INK, { clean = true, even = true, alpha = 0.86 })
			end
		end)
	end
	TATTOO[name](c, line, dots, scribble)
	weather(c, #name * 0.71, 0.1) -- healed in: a little patchy
	local size = Vector2.new(W, H)
	local image = AssetService:CreateEditableImage({ Size = size })
	image:WritePixelsBuffer(Vector2.zero, size, c.px)
	if keep then
		local id = upload(image, Enum.AssetType.Image, "CityOfDevils_Ink" .. name)
		image:Destroy()
		return id
	end
	return image
end
Art.TATTOOS = { "Rose", "Clock", "Star", "Mom", "Thorn" }

return Art
