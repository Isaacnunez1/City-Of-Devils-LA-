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
local function surface(name, base, studs, bump, pixel)
	local N = 1024
	local color, rough, normal = buffer.create(N * N * 4), buffer.create(N * N * 4), buffer.create(N * N * 4)
	local heights = buffer.create(N * N * 4)
	local function byte(x)
		return math.clamp(math.floor(x * 255 + 0.5), 0, 255)
	end
	for y = 0, N - 1 do
		for x = 0, N - 1 do
			local r, g, b, h, k = pixel(x / N, y / N)
			local i = (y * N + x) * 4
			buffer.writeu32(color, i, byte(r) + byte(g) * 256 + byte(b) * 65536 + 4278190080)
			local q = byte(k)
			buffer.writeu32(rough, i, q + q * 256 + q * 65536 + 4278190080)
			buffer.writef32(heights, i, h)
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
	for kind, pixels in { Color = color, Normal = normal, Roughness = rough } do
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
	variant.Parent = MaterialService
	return name .. " " .. ids.Color .. " " .. ids.Normal .. " " .. ids.Roughness
end

local function smooth(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- The parts are tinted with their own Color, so these stay close to white.
function Art.asphalt()
	local big, mid, grit, fine = layers(11, 3, 3), layers(21, 5, 4), noise(31, 256), noise(32, 512)
	return surface("CityAsphalt", Enum.Material.Asphalt, 18, 2.2, function(u, v)
		local speck = grit(u, v) * 0.55 + fine(u, v) * 0.45
		local crackLine = math.abs(mid(u, v) - 0.5)
		local crack = (1 - smooth(0.002, 0.0065, crackLine)) * smooth(0.5, 0.62, big(v, u))
		local worn = big(u, v)
		local c = 0.72 + (worn - 0.5) * 0.38 + (speck - 0.5) * 0.36 + smooth(0.8, 0.95, speck) * 0.22 - crack * 0.12
		return c, c * 0.995, c * 0.985, speck * 0.5 - crack * 0.3, 0.9 - smooth(0.6, 0.8, worn) * 0.16
	end)
end

function Art.concrete()
	local big, mid, grit, fine = layers(41, 3, 4), layers(51, 4, 5), noise(61, 200), noise(62, 512)
	return surface("CityConcrete", Enum.Material.Concrete, 16, 1.6, function(u, v)
		local stain = smooth(0.52, 0.75, big(u, v))
		local pore = smooth(0.9, 0.98, grit(u, v))
		local crack = (1 - smooth(0.0015, 0.005, math.abs(mid(u, v) - 0.5))) * smooth(0.55, 0.66, big(v, u))
		local c = 0.9 + (mid(v, u) - 0.5) * 0.2 + (fine(u, v) - 0.5) * 0.09 - stain * 0.05 - pore * 0.16 - crack * 0.07
		return c, c * 0.99, c * 0.965, fine(u, v) * 0.22 - pore * 0.6 - crack * 0.2, 0.86 + fine(u, v) * 0.08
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

return Art
