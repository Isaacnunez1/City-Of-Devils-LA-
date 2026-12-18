--[[
	MuralBuilder: hand-painted murals on the long blank walls (the owner's corner-shops photo in
	docs/art/refs). It looks for flat stretches of wall with no windows or doors that face open
	ground (a street, a lot), outdoors, then paints one of the murals from tools/art/murals.js there, faded and
	tagged at the bottom. Never on homes you rent, the port or anything far away.
	Only runs in Studio, after everything else in the blocks (stage Murals), then the crew tag
	spots (stage Tags):
	  require(ServerStorage.MuralBuilder).all(); require(ServerStorage.MuralBuilder).tags()
]]

local B = require(script.Parent.CityBuilder)
local stage = B.tools.stage
local V = Vector3.new

local M = {}

M.PICS = { -- tools/art/murals.js, 2:1
	sunset = 75073810319185, sunstone = 93008277772902, roses = 88051267411231, desert = 95741156957834, skyline = 85379327897962,
}
local ORDER = { "sunset", "sunstone", "roses", "desert", "skyline" }
-- where to look, and how many murals each place gets at most
M.AREAS = {
	{ "The Flats", -385, 476, -385, 345, 16 },
	{ "Fence Row", -385, 476, 345, 500, 4 },
	{ "Frontera West", -920, -385, 280, 500, 6 },
	{ "La Línea", 470, 1360, 40, 800, 10 },
	{ "Barrio Ceniza", 472, 1070, -370, 40, 14 }, -- the barrio of murals
	{ "Kingsdale", -926, -386, -370, 228, 10 },
	{ "Jade Row", 449, 1069, -1313, -890, 8 },
	{ "Downtown", -509, 369, -1312, -929, 8 },
}
local APART = 70 -- studs between two murals
local SKIP = { Skyline = true, FarCity = true, Curbs = true } -- and anything P_ (the port) or World_

local GREEN = { Tree = true, Palm = true, Bush = true, Laurel = true, FanPalmTall = true, TrashPile = true } -- a mural can stand behind these
local WALLS = { [Enum.Material.Plaster] = true, [Enum.Material.Brick] = true, [Enum.Material.Concrete] = true, [Enum.Material.Sandstone] = true, [Enum.Material.SmoothPlastic] = true }

local function areaOf(p)
	for _, a in M.AREAS do
		if p.X >= a[2] and p.X <= a[3] and p.Z >= a[4] and p.Z <= a[5] then
			return a
		end
	end
	return nil
end

-- Every flat wall face in the blocks, and a box test for anything in the way (raycasts don't see
-- decoration: CanQuery off). `skip` = stage folders to leave out of the box test; `paint` = old
-- graffiti (see-through parts with a Decal) counts as in the way.
local function survey(skip, paint)
	local city = workspace.City
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { workspace.Terrain, workspace:FindFirstChild("Homes") }
	-- every face of every upright wall part that's long and tall enough (MeshParts are whole buildings: no)
	local faces = {}
	for _, s in city:GetChildren() do
		if SKIP[s.Name] or s.Name:sub(1, 2) == "P_" or s.Name:sub(1, 6) == "World_" then
			continue
		end
		for _, p in s:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency == 0 and WALLS[p.Material] and p.Size.Y >= 4.5 and math.abs(p.CFrame.UpVector.Y) > 0.99 then
				local a = areaOf(p.Position)
				if not a then
					continue
				end
				for _, f in { { "X", "Z" }, { "Z", "X" } } do
					local long, thick = p.Size[f[2]], p.Size[f[1]]
					if long >= 9 and thick < long then -- walls come in pieces: a mural can cover a few that line up
						local normal = f[1] == "X" and p.CFrame.RightVector or p.CFrame.LookVector
						for _, s2 in { 1, -1 } do
							table.insert(faces, { part = p, area = a, normal = normal * s2, along = f[1] == "X" and p.CFrame.LookVector or p.CFrame.RightVector, long = long, center = p.Position + normal * s2 * thick / 2 })
						end
					end
				end
			end
		end
	end
	-- every part in the blocks, by 24-stud cell
	local CELL, cells, painted = 24, {}, {} -- (painted: old graffiti flat on the walls)
	for _, s in city:GetChildren() do
		if SKIP[s.Name] or s.Name:sub(1, 2) == "P_" or s.Name:sub(1, 6) == "World_" or skip[s.Name] then
			continue
		end
		for _, p in s:GetDescendants() do
			local old = paint and p:IsA("BasePart") and p.Transparency == 1 and p:FindFirstChildOfClass("Decal")
			if p:IsA("BasePart") and (p.Transparency < 1 or old) and areaOf(p.Position) and not GREEN[p.Name] and not GREEN[p.Parent.Name] then
				local cx = p.CFrame:VectorToWorldSpace(V(p.Size.X / 2, 0, 0))
				local cy = p.CFrame:VectorToWorldSpace(V(0, p.Size.Y / 2, 0))
				local cz = p.CFrame:VectorToWorldSpace(V(0, 0, p.Size.Z / 2))
				local e = V(math.abs(cx.X) + math.abs(cy.X) + math.abs(cz.X), math.abs(cx.Y) + math.abs(cy.Y) + math.abs(cz.Y), math.abs(cx.Z) + math.abs(cy.Z) + math.abs(cz.Z))
				local box = { p, p.Position - e, p.Position + e }
				local into = old and painted or cells
				for i = math.floor(box[2].X / CELL), math.floor(box[3].X / CELL) do
					for j = math.floor(box[2].Z / CELL), math.floor(box[3].Z / CELL) do
						local k = i .. "," .. j
						into[k] = into[k] or {}
						table.insert(into[k], box)
					end
				end
			end
		end
	end
	local function crowded(lo, hi, wall, list)
		for i = math.floor(lo.X / CELL), math.floor(hi.X / CELL) do
			for j = math.floor(lo.Z / CELL), math.floor(hi.Z / CELL) do
				for _, b in (list or cells)[i .. "," .. j] or {} do
					if b[1] ~= wall and b[2].X < hi.X and b[3].X > lo.X and b[2].Y < hi.Y and b[3].Y > lo.Y and b[2].Z < hi.Z and b[3].Z > lo.Z then
						return true
					end
				end
			end
		end
		return false
	end
	-- the longest walls first
	table.sort(faces, function(a, b)
		return a.long > b.long
	end)

	-- Where the ground meets this face: the lowest a picture can start, or nil (an awning, no ground).
	local function groundOf(f)
		local front = f.center + f.normal * 3
		local g = workspace:Raycast(V(front.X, f.part.Position.Y + f.part.Size.Y / 2, front.Z), V(0, -f.part.Size.Y - 4, 0), params)
		if not g or g.Position.Y > f.part.Position.Y - f.part.Size.Y / 2 + 3 then
			return nil
		end
		return math.max(g.Position.Y + 0.7, f.part.Position.Y - f.part.Size.Y / 2 + 0.3)
	end

	-- Is a w x h picture at mid on this face flat, clear, outdoors and seen from `open` studs away?
	local function clear(f, mid, w, h, open)
		-- flat all over: the same wall face everywhere
		for i = -2, 2 do
			for j = -2, 2 do
				local at = mid + f.along * (i / 2) * (w / 2 - 0.6) + V(0, (j / 2) * (h / 2 - 0.4), 0)
				local hit = workspace:Raycast(at + f.normal * 5, -f.normal * 6, params)
				if not hit or math.abs(hit.Distance - 5) > 0.25 or hit.Instance.Transparency > 0 or hit.Normal:Dot(f.normal) < 0.98 then
					return false
				end
			end
		end
		-- nothing stuck on it either: windows, signs, shutters, pipes, lamps, tags (all decoration)
		-- (flat trim and paint bands under 0.35 studs don't count, nor anything low on the ground)
		local reach = f.along * (w / 2 + 0.3)
		local c1, c2 = mid - reach + f.normal * 0.35 + V(0, -h / 2 + math.min(1.2, h / 4), 0), mid + reach + f.normal * 1.6 + V(0, h / 2 + 0.2, 0)
		if crowded(c1:Min(c2), c1:Max(c2), f.part) then
			return false
		end
		if paint then -- and no old graffiti under it
			local p1, p2 = mid - reach - f.normal * 0.2 + V(0, -h / 2, 0), mid + reach + f.normal * 1.2 + V(0, h / 2, 0)
			if crowded(p1:Min(p2), p1:Max(p2), f.part, painted) then
				return false
			end
		end
		-- outdoors: nothing over the ground in front of it (rooms inside shops are walls too)
		for _, d in { 2, 8 } do
			local p = mid + f.normal * d
			if crowded(p + V(-0.5, h / 2 + 0.5, -0.5), p + V(0.5, h / 2 + 60, 0.5), f.part) then
				return false
			end
		end
		-- and somewhere people can see it from
		for _, i in { -0.35, 0, 0.35 } do
			if workspace:Raycast(mid + f.along * i * w + f.normal * 0.5, f.normal * open, params) then
				return false
			end
		end
		return true
	end
	return faces, groundOf, clear
end

function M.all()
	local city = workspace.City
	local old = city:FindFirstChild("Murals")
	if old then
		old:Destroy()
	end
	local faces, groundOf, clear = survey({ Murals = true, Tags = true })
	local placed, count = {}, {}
	local made = 0
	stage("Murals", function(folder)
		for n, f in faces do
			if n % 400 == 0 then
				task.wait()
			end
			local a = f.area
			if (count[a] or 0) >= a[6] or f.long < 14 then
				continue
			end
			local bottom = groundOf(f)
			if not bottom then
				continue
			end
			local top = bottom + 13 -- (the flat test finds where the wall stops)

			-- does a mural this big fit here, this far along the wall?
			local function fits(h, slide)
				local w = h * 2
				if math.abs(slide) > f.long / 2 then
					return nil
				end
				local mid = V(f.center.X, bottom + h / 2, f.center.Z) + f.along * slide
				for _, q in placed do
					if (q - mid).Magnitude < APART then
						return nil
					end
				end
				if not clear(f, mid, w, h, 30) then
					return nil
				end
				return mid, w
			end
			local mid, w, h
			local most = math.floor(top - bottom)
			for size = most, 4, -1 do -- the biggest that fits, as near the middle as it can (low block walls get small ones)
				for k = 0, 16 do
					local slide = (k % 2 == 0 and 1 or -1) * math.ceil(k / 2) * 3
					mid, w = fits(size, slide)
					if mid then
						h = size
						break
					end
				end
				if mid then
					break
				end
			end
			if not mid then
				continue
			end
			table.insert(placed, mid)
			count[a] = (count[a] or 0) + 1
			made += 1
			local pic = ORDER[(made - 1) % #ORDER + 1]
			local paint = Instance.new("Part")
			paint.Name = "Mural"
			paint.Size = V(w, h, 0.05)
			paint.CFrame = CFrame.lookAt(mid + f.normal * 0.04, mid + f.normal * 2)
			paint.Anchored, paint.CanCollide, paint.CanQuery, paint.CanTouch, paint.CastShadow = true, false, false, false, false
			paint.Transparency = 1
			local d = Instance.new("Decal")
			d.Texture = "rbxassetid://" .. M.PICS[pic]
			d.Face = Enum.NormalId.Front
			d.Color3 = Color3.fromRGB(236, 230, 222) -- a touch dimmer: old paint in the sun
			d.Parent = paint
			paint:SetAttribute("Pic", pic)
			paint.Parent = folder
		end
	end)
	local s = made .. " murals:"
	for _, a in M.AREAS do
		s ..= " " .. a[1] .. " " .. (count[a] or 0)
	end
	return s
end

-- Crew tag spots (Server.Marks): blank patches of wall at arm's height, up to TAGS per block, where
-- the crew holding the block sprays its tag. Run after M.all() (stage Tags): never over a mural.
M.TAGS, M.TAG_APART = 3, 26
M.TAG = V(7, 3.5, 0.05)
local OFF_GRID = { ["Frontera West"] = true, ["La Línea"] = true } -- not blocks a crew can hold
function M.tags()
	local Hoods = require(game:GetService("ReplicatedStorage").Shared.Hoods)
	local city = workspace.City
	local old = city:FindFirstChild("Tags")
	if old then
		old:Destroy()
	end
	local faces, groundOf, clear = survey({ Tags = true }, true)
	local placed, count, made = {}, {}, 0
	stage("Tags", function(folder)
		for n, f in faces do
			if n % 400 == 0 then
				task.wait()
			end
			local bottom = not OFF_GRID[f.area[1]] and groundOf(f)
			if not bottom then
				continue
			end
			local w, h = M.TAG.X, M.TAG.Y
			for k = 0, 8 do
				local slide = (k % 2 == 0 and 1 or -1) * math.ceil(k / 2) * 3
				if math.abs(slide) > f.long / 2 - w / 2 then
					continue
				end
				local mid = V(f.center.X, bottom + 1.1 + h / 2, f.center.Z) + f.along * slide
				local hood = Hoods.at(mid)
				if not hood or (count[hood] or 0) >= M.TAGS then
					break
				end
				local near = false
				for _, q in placed do
					if (q - mid).Magnitude < M.TAG_APART then
						near = true
						break
					end
				end
				if near or not clear(f, mid, w, h, 12) then
					continue
				end
				table.insert(placed, mid)
				count[hood] = (count[hood] or 0) + 1
				made += 1
				local spot = Instance.new("Part")
				spot.Name = "TagSpot"
				spot.Size = M.TAG
				spot.CFrame = CFrame.lookAt(mid + f.normal * 0.05, mid + f.normal * 2)
				spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch, spot.CastShadow = true, false, false, false, false
				spot.Transparency = 1
				spot:SetAttribute("Hood", hood)
				spot:AddTag("TagSpot")
				spot.Parent = folder
				break
			end
		end
	end)
	local blocks = 0
	for _ in count do
		blocks += 1
	end
	return made .. " tag spots on " .. blocks .. " blocks"
end

return M
