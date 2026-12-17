--[[
	WearArt: clothes we model ourselves, from nothing but maths, when there's no
	good one without somebody's logo on it. Everybody has the same head, so a ski
	mask made from that head fits everybody and never lets hair or skin through.
	It only runs in Studio. WearArt.build() uploads new assets to your account and
	puts them in ServerStorage.Wear (Server.Looks puts them on people).
	Copy of ServerStorage.WearArt in the place.
]]

local AssetService = game:GetService("AssetService")

local Art = {}
Art.HEAD = 1.17 -- how tall the head was when these were made

local ACROSS, DOWN = 84, 58
local V = Vector3.new

-- Seen from the side: how far out the cloth is, from the top of the head down to inside the collar.
local function profile(t)
	local path = {}
	local r, n = 0.622, 4.3
	for i = 0, 40 do
		local a = math.rad(i / 40 * 142)
		local s, c = math.sin(a), math.cos(a)
		local k = (math.abs(s) ^ n + math.abs(c) ^ n) ^ (-1 / n)
		table.insert(path, Vector2.new(r * k * s, r * k * c * (c > 0 and 1.13 or 1))) -- heads are taller than they say they are
	end
	table.insert(path, Vector2.new(0.5, -0.64))
	table.insert(path, Vector2.new(0.52, -0.76))
	table.insert(path, Vector2.new(0.57, -0.86))
	local total = 0
	for i = 2, #path do
		total += (path[i] - path[i - 1]).Magnitude
	end
	local left = t * total
	for i = 2, #path do
		local long = (path[i] - path[i - 1]).Magnitude
		if left <= long or i == #path then
			local p = path[i - 1]:Lerp(path[i], math.clamp(left / long, 0, 1))
			local fold = math.clamp((-0.2 - p.Y) / 0.25, 0, 1) -- it bunches up around the neck
			return p.X + fold * 0.014 * math.sin(p.Y * 58), p.Y
		end
		left -= long
	end
end

-- holes = { { x, y, half width, half height, how square } }, in studs around the face
function Art.mask(holes)
	local points = {}
	local function where(x, y) -- inside which hole, and how far from its edge (under 1 = inside)
		local best, how
		for _, h in holes do
			local f = (math.abs((x - h[1]) / h[3]) ^ h[5] + math.abs((y - h[2]) / h[4]) ^ h[5]) ^ (1 / h[5])
			if not how or f < how then
				best, how = h, f
			end
		end
		return best, how
	end
	local function solve(x, y) -- a point in flat space, back onto the cloth
		local out = 0.622
		for _, row in points do
			if row.y <= y then
				out = row.r
				break
			end
		end
		local a = x / 0.622
		return V(math.sin(a) * out, y, -math.cos(a) * out)
	end
	for j = 0, DOWN do
		local r, y = profile(j / DOWN)
		points[j] = { r = r, y = y }
		for i = 0, ACROSS - 1 do
			local a = (i / ACROSS - 0.5) * 2 * math.pi
			points[j][i] = { p = V(math.sin(a) * r, y, -math.cos(a) * r), x = a * 0.622, y = y, front = math.abs(a) < 1.4 and j > 8 and y > -0.5 }
		end
	end
	-- which squares are cloth, then pull the edges of the holes onto a clean curve
	local faces, edge = {}, {}
	for j = 0, DOWN - 1 do
		for i = 0, ACROSS - 1 do
			local a, b = points[j][i], points[j][(i + 1) % ACROSS]
			local c, d = points[j + 1][(i + 1) % ACROSS], points[j + 1][i]
			local hole = false
			if a.front and b.front and c.front and d.front then
				local _, how = where((a.x + b.x) / 2, (a.y + d.y) / 2)
				hole = how < 1
			end
			if hole then
				for _, q in { a, b, c, d } do
					q.hole = true
				end
			else
				table.insert(faces, { a, b, c, d })
				for _, q in { a, b, c, d } do
					q.cloth = true
				end
			end
		end
	end
	for j = 0, DOWN do
		for i = 0, ACROSS - 1 do
			local q = points[j][i]
			if q.hole and q.cloth then
				local h, how = where(q.x, q.y)
				q.x, q.y = h[1] + (q.x - h[1]) / how, h[2] + (q.y - h[2]) / how
				q.p = solve(q.x, q.y) * V(1.012, 1, 1.012)
				q.lip = { p = q.p * V(0.925, 1, 0.925) }
			end
		end
	end
	local tris = {}
	for _, f in faces do
		table.insert(tris, { f[1], f[2], f[3] })
		table.insert(tris, { f[1], f[3], f[4] })
		for k = 1, 4 do
			local a, b = f[k], f[k % 4 + 1]
			if a.lip and b.lip then
				edge[a], edge[b] = edge[a] or {}, edge[b] or {}
				edge[a][b] = (edge[a][b] or 0) + 1
			end
		end
	end
	for a, list in edge do
		for b in list do
			if not (edge[b] and edge[b][a]) then -- only one square has this side: it's the rim
				table.insert(tris, { b, a, a.lip })
				table.insert(tris, { b, a.lip, b.lip })
			end
		end
	end
	local mesh = AssetService:CreateEditableMesh()
	for _, t in tris do
		local n = (t[2].p - t[1].p):Cross(t[3].p - t[1].p)
		for _, q in t do
			q.n = (q.n or Vector3.zero) + n
		end
	end
	-- outwards, whichever way round the squares went
	local flip = tris[#tris // 2]
	local sign = (flip[2].p - flip[1].p):Cross(flip[3].p - flip[1].p):Dot(flip[1].p) < 0 and -1 or 1
	local function vertex(q)
		if not q.id then
			q.id = mesh:AddVertex(q.p)
			q.normal = mesh:AddNormal((q.n * sign).Magnitude > 1e-9 and (q.n * sign).Unit or Vector3.yAxis)
			q.uv = mesh:AddUV(Vector2.new(math.atan2(q.p.X, -q.p.Z) / math.pi * 2, -q.p.Y * 1.2))
		end
		return q.id
	end
	local count = 0
	for _, t in tris do
		local a, b, c = t[1], sign > 0 and t[2] or t[3], sign > 0 and t[3] or t[2]
		if (b.p - a.p):Cross(c.p - a.p).Magnitude > 1e-9 then
			local f = mesh:AddTriangle(vertex(a), vertex(b), vertex(c))
			mesh:SetFaceNormals(f, { a.normal, b.normal, c.normal })
			mesh:SetFaceUVs(f, { a.uv, b.uv, c.uv })
			count += 1
		end
	end
	return mesh, count
end

Art.MASKS = {
	Shiesty = { { 0, 0.15, 0.43, 0.175, 3.2 } }, -- one slot for the eyes
	SkiMask = { { -0.225, 0.11, 0.165, 0.11, 2.2 }, { 0.225, 0.11, 0.165, 0.11, 2.2 }, { 0, -0.27, 0.17, 0.085, 2.2 } },
}

local function middle(mesh)
	local low, high = Vector3.one * 99, Vector3.one * -99
	for _, id in mesh:GetVertices() do
		local p = mesh:GetPosition(id)
		low, high = low:Min(p), high:Max(p)
	end
	return (low + high) / 2
end

function Art.make(name, upload)
	local mesh, count = Art.mask(Art.MASKS[name])
	local offset = middle(mesh)
	local content
	if upload then
		content = Content.fromUri((string.match(AssetService:CreatePlatformContentAsync(mesh, Enum.AssetType.Mesh, { Name = "CityOfDevils_" .. name }).Uri, "^rbxassetid://%d+")))
	else
		content = Content.fromObject(mesh)
	end
	local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	part.Name = name
	part.Color, part.Material = Color3.fromRGB(22, 22, 23), Enum.Material.Rubber -- no shine
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	part:SetAttribute("Offset", offset)
	part:SetAttribute("Triangles", count)
	return part
end

function Art.build()
	local folder = game.ServerStorage:FindFirstChild("Wear") or Instance.new("Folder")
	folder.Name, folder.Parent = "Wear", game.ServerStorage
	for name in Art.MASKS do
		local part = Art.make(name, true)
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		part.Parent = folder
	end
end

return Art
