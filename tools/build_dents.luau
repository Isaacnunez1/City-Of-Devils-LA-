--[[
	DentArt: crashed versions of every car body. Takes the car's own shape, cuts
	the big flat panels up and pushes them in: the front end crumpled worst on one
	side, the hood buckled up, the doors caved in, the back corner crushed. The
	paint stays where it was.
	It only runs in Studio. Dents.make(name) returns the bent mesh to look at;
	Dents.build(names) uploads it and puts "<name>Dent" in ServerStorage.CityAssets.
	Server.Cars swaps the body for it when a car's been through enough.
]]

local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")

local Dents = {}
local V = Vector3.new

-- where it got hit: { x, y, z from -1 to 1 across the car, how wide in studs, how deep, which way it goes }
local HITS = {
	{ -1, -0.15, -0.1, 2.6, 0.95, V(1, 0, 0.1) },
	{ -1, 0.05, 0.42, 1.8, 0.6, V(1, -0.1, 0) },
	{ 1, -0.2, 0.22, 2.3, 0.85, V(-1, 0, 0) },
	{ 1, -0.05, -0.5, 1.7, 0.7, V(-1, 0, 0.3) },
	{ 0.75, -0.2, 1, 2.8, 1.5, V(-0.3, 0.15, -1) },
}

local function crumple(p, seed) -- folds, not bumps
	local n = math.noise(p.X * 0.8, p.Y * 1, p.Z * 0.8 + seed)
	local m = math.noise(p.X * 1.9 + 7, p.Y * 2.1, p.Z * 1.9 + seed)
	return (1 - math.abs(n) * 3.2) * 0.8 + m * 0.7
end

-- wheels = { where they are, how big }: some bodies have theirs built in, and those stay round
local function bend(p, half, wheels)
	local move, keep = Vector3.zero, 1
	for _, spot in wheels or {} do
		if p.X * spot[1].X > 0 and math.abs(p.X) > half.X * 0.45 then
			local away = ((p - spot[1]) * V(0, 1, 1)).Magnitude / spot[2]
			keep = math.min(keep, math.clamp((away - 1.12) / 0.4, 0, 1))
		end
	end
	-- the nose: pushed back, worse on the right, and everything in it folds up
	local reach = half.Z * 0.55
	local deep = math.clamp((-p.Z - (half.Z - reach)) / reach, 0, 1)
	if deep > 0 then
		local side = 0.5 + 0.5 * math.clamp(p.X / half.X, -1, 1)
		local fold = crumple(p, 3)
		local level = math.clamp(1.3 - math.abs(p.Y + half.Y * 0.25) / half.Y, 0.4, 1)
		move += V(0, 0, deep ^ 1.4 * (0.45 + 0.75 * side) * level * (1.55 + fold * 0.6))
		move += V(0, (p.Y > -half.Y * 0.15 and deep * (1 - deep) * 4 or 0) * (0.28 + 0.75 * side) + fold * deep * 0.3 - deep * side * 0.25, 0)
		move += V(-math.sign(p.X) * deep * side * 0.3 + fold * deep * 0.22, 0, 0)
	end
	for i, hit in HITS do
		local at = V(hit[1] * half.X, hit[2] * half.Y, hit[3] * half.Z)
		local away = ((p - at) * V(0.6, 1, 1)).Magnitude / hit[4]
		if away < 1 then
			move += hit[6] * ((1 - away * away) ^ 1.6 * hit[5] * (0.8 + crumple(p, i * 11) * 0.5))
		end
	end
	return p + move * keep
end

local LONGEST = 0.85 -- studs: anything longer gets cut in half
local function cut(tris) -- the same edge is cut the same way on both sides, so it never opens up
	local out, changed = {}, false
	local function mid(a, b)
		return { (a[1] + b[1]) / 2, (a[2] + b[2]) / 2 }
	end
	for _, t in tris do
		local best, long = nil, LONGEST
		for i = 1, 3 do
			local a, b = t[i], t[i % 3 + 1]
			local length = (a[1] - b[1]).Magnitude
			if length > long then
				best, long = i, length
			end
		end
		if best then
			changed = true
			local a, b, c = t[best], t[best % 3 + 1], t[(best + 1) % 3 + 1]
			local m = mid(a, b)
			table.insert(out, { a, m, c })
			table.insert(out, { m, b, c })
		else
			table.insert(out, t)
		end
	end
	return out, changed
end

local function key(p)
	return math.round(p.X * 500) .. "," .. math.round(p.Y * 500) .. "," .. math.round(p.Z * 500)
end

function Dents.make(name)
	local source = ServerStorage.CityAssets[name]
	local old = AssetService:CreateEditableMeshAsync(Content.fromUri(source.MeshId))
	local low, high = Vector3.one * 1e9, Vector3.one * -1e9
	for _, id in old:GetVertices() do
		local p = old:GetPosition(id)
		low, high = low:Min(p), high:Max(p)
	end
	local middle, scale, half = (low + high) / 2, source.Size / (high - low), source.Size / 2
	local wheels = {}
	for _, def in require(game.ReplicatedStorage.Shared.Motors).Kinds do
		if def.Body[1] == name then
			local _, radius, track, front, back = table.unpack(def.Wheel)
			for _, x in { -track, track } do
				for _, z in { front, back } do
					table.insert(wheels, { V(x, radius - def.Body[2], z), radius })
				end
			end
		end
	end
	local tris = {}
	for _, f in old:GetFaces() do
		local ids, uvs, t = old:GetFaceVertices(f), old:GetFaceUVs(f), {}
		for i = 1, 3 do
			t[i] = { (old:GetPosition(ids[i]) - middle) * scale, old:GetUV(uvs[i]) }
		end
		table.insert(tris, t)
	end
	old:Destroy()
	for _ = 1, 9 do
		local changed
		tris, changed = cut(tris)
		if not changed or #tris > 15000 then
			break
		end
	end
	-- bend every corner, then work out which way everything faces now
	low, high = Vector3.one * 1e9, Vector3.one * -1e9
	local around = {}
	for _, t in tris do
		for i = 1, 3 do
			local p = bend(t[i][1], half, wheels)
			low, high = low:Min(p), high:Max(p)
			t[i] = { p, t[i][2], key(t[i][1]) }
		end
		local face = (t[2][1] - t[1][1]):Cross(t[3][1] - t[1][1])
		t.face = face
		for i = 1, 3 do
			around[t[i][3]] = around[t[i][3]] or {}
			table.insert(around[t[i][3]], face)
		end
	end
	local off = (low + high) / 2 -- centred for the upload; this is where it belongs on the car
	local mesh, ids = AssetService:CreateEditableMesh(), {}
	for _, t in tris do
		if t.face.Magnitude > 1e-7 then
			local v, n, u = {}, {}, {}
			for i = 1, 3 do
				local c = t[i]
				ids[c[3]] = ids[c[3]] or mesh:AddVertex(c[1] - off)
				v[i] = ids[c[3]]
				local sum = Vector3.zero
				for _, face in around[c[3]] do
					if face.Magnitude > 1e-7 and face.Unit:Dot(t.face.Unit) > 0.72 then
						sum += face
					end
				end
				n[i] = mesh:AddNormal(sum.Unit)
				u[i] = mesh:AddUV(c[2])
			end
			if v[1] ~= v[2] and v[2] ~= v[3] and v[1] ~= v[3] then
				local f = mesh:AddTriangle(v[1], v[2], v[3])
				mesh:SetFaceNormals(f, n)
				mesh:SetFaceUVs(f, u)
			end
		end
	end
	return mesh, off, high - low, source, #tris
end

function Dents.part(name, content, off, size, source)
	local part = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	part.Name = name .. "Dent"
	part.Size = size
	part.Anchored, part.CanTouch, part.CanCollide = true, false, false
	part.Material = Enum.Material.SmoothPlastic
	part.TextureID = source.TextureID
	source:FindFirstChildOfClass("SurfaceAppearance"):Clone().Parent = part
	part:SetAttribute("Off", off)
	return part
end

function Dents.build(names)
	local upload = require(ServerStorage.GunArt).upload
	local done = {}
	for _, name in names do
		local mesh, off, size, source = Dents.make(name)
		local id = upload(mesh, name .. "Dent")
		local old = ServerStorage.CityAssets:FindFirstChild(name .. "Dent")
		if old then
			old:Destroy()
		end
		Dents.part(name, Content.fromUri(id), off, size, source).Parent = ServerStorage.CityAssets
		done[name] = { id, off, size }
	end
	return done
end

-- The same body with a panel cut out, for a box truck with its back doors open: every
-- triangle facing out of the box (hole = { lowest corner, highest corner, which way it faces })
-- goes. Server.Cars swaps to "<name>Open" and lines the box so you see in, not through.
function Dents.open(name, hole)
	local source = ServerStorage.CityAssets[name]
	local old = AssetService:CreateEditableMeshAsync(Content.fromUri(source.MeshId))
	local low, high = Vector3.one * 1e9, Vector3.one * -1e9
	for _, id in old:GetVertices() do
		local p = old:GetPosition(id)
		low, high = low:Min(p), high:Max(p)
	end
	local middle, scale = (low + high) / 2, source.Size / (high - low)
	local mesh, ids, cut = AssetService:CreateEditableMesh(), {}, 0
	low, high = Vector3.one * 1e9, Vector3.one * -1e9
	local tris = {}
	for _, f in old:GetFaces() do
		local v, u, t = old:GetFaceVertices(f), old:GetFaceUVs(f), {}
		for i = 1, 3 do
			t[i] = { (old:GetPosition(v[i]) - middle) * scale, old:GetUV(u[i]), v[i] }
		end
		local centre = (t[1][1] + t[2][1] + t[3][1]) / 3
		local face = (t[2][1] - t[1][1]):Cross(t[3][1] - t[1][1])
		local inside = centre.X > hole[1].X and centre.X < hole[2].X and centre.Y > hole[1].Y and centre.Y < hole[2].Y and centre.Z > hole[1].Z and centre.Z < hole[2].Z
		if inside and face.Magnitude > 0 and face.Unit:Dot(hole[3]) > 0.45 then
			cut += 1
		else
			t.face = face
			table.insert(tris, t)
			for i = 1, 3 do
				low, high = low:Min(t[i][1]), high:Max(t[i][1])
			end
		end
	end
	local off = (low + high) / 2
	local normals = {}
	for _, t in tris do
		local v, n, u = {}, {}, {}
		for i = 1, 3 do
			local c = t[i]
			ids[c[3]] = ids[c[3]] or mesh:AddVertex(c[1] - off)
			v[i] = ids[c[3]]
			normals[c[3]] = normals[c[3]] or mesh:AddNormal(old:GetVertexNormals(c[3])[1] and old:GetNormal(old:GetVertexNormals(c[3])[1]) or t.face.Unit)
			n[i] = normals[c[3]]
			u[i] = mesh:AddUV(c[2])
		end
		if v[1] ~= v[2] and v[2] ~= v[3] and v[1] ~= v[3] then
			local f = mesh:AddTriangle(v[1], v[2], v[3])
			mesh:SetFaceNormals(f, n)
			mesh:SetFaceUVs(f, u)
		end
	end
	old:Destroy()
	return mesh, off, high - low, source, cut
end

function Dents.buildOpen(name, hole)
	local mesh, off, size, source, cut = Dents.open(name, hole)
	local id = require(ServerStorage.GunArt).upload(mesh, name .. "Open")
	local old = ServerStorage.CityAssets:FindFirstChild(name .. "Open")
	if old then
		old:Destroy()
	end
	local part = Dents.part(name, Content.fromUri(id), off, size, source)
	part.Name = name .. "Open"
	part.Parent = ServerStorage.CityAssets
	return id, cut, off, size
end

return Dents
