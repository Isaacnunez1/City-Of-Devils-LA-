--[[
	HeistBuilder: the places crew heists happen (Server.Heists, data in Shared.Heists).
	  H.safe(): the pay office in the back corner of Diablo Steel & Iron (Industrial Belt, the
	    SteelShed from tools/build_belt.luau): block walls round the old desk, a steel door
	    (part OfficeDoor, its hinge on the left), a wall safe (model tagged HeistSafe, attribute
	    Job = "Safe", part SafeDoor with its hinge on the left, Cash stacks inside) and an alarm
	    bell on the wall outside (part AlarmBell). Stage H_Safe.
	  H.container(): the customs hold at Terminal 4 (Port Diablo): a fenced pen, one hollow box
	    in it (model tagged HeistBox, Job = "Box", doors DoorL/DoorR on their Hinge, part Seal, Crate parts). Stage H_Container.
	Only runs in Studio:
	  require(ServerStorage.HeistBuilder).all()
]]

local B = require(script.Parent.CityBuilder)
local stage = B.tools.stage
local V = Vector3.new
local rgb = Color3.fromRGB
local M = Enum.Material

local H = {}

-- the office: inside the shed's back left corner, the floor's top at FLOOR
H.OFFICE = { x0 = -1304.2, x1 = -1285, z0 = -698.5, z1 = -684.2, floor = 0.7, high = 9.4 }

local function part(parent, name, size, cf, color, mat, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in props or {} do
		p[k] = v
	end
	p.Parent = parent
	return p
end

local BLOCK = rgb(138, 130, 114)
local STEEL = rgb(64, 70, 72)

function H.safe()
	local o = H.OFFICE
	return stage("H_Safe", function(f)
		local m = Instance.new("Model")
		m.Name = "PayOffice"
		m.Parent = f
		local y0, hi = o.floor, o.high
		local mid = y0 + hi / 2
		local wide, deep = o.x1 - o.x0, o.z1 - o.z0
		-- the front wall (facing the shed floor, -Z), a door gap near its east end, a barred window
		local doorX, doorW, doorH = o.x1 - 3.4, 3.8, 7.6
		local winX, winW, winY, winH = o.x0 + 6, 5, y0 + 3.4, 3
		local function front(xa, xb, ya, yb)
			if xb - xa > 0.05 and yb - ya > 0.05 then
				local w = part(m, "Wall", V(xb - xa, yb - ya, 0.8), CFrame.new((xa + xb) / 2, (ya + yb) / 2, o.z0), BLOCK, M.Concrete)
				w:SetAttribute("Solid", true)
			end
		end
		front(o.x0, winX - winW / 2, y0, y0 + hi)
		front(winX - winW / 2, winX + winW / 2, y0, winY)
		front(winX - winW / 2, winX + winW / 2, winY + winH, y0 + hi)
		front(winX + winW / 2, doorX - doorW / 2, y0, y0 + hi)
		front(doorX - doorW / 2, doorX + doorW / 2, y0 + doorH, y0 + hi)
		front(doorX + doorW / 2, o.x1, y0, y0 + hi)
		part(m, "Glass", V(winW, winH, 0.15), CFrame.new(winX, winY + winH / 2, o.z0), rgb(140, 150, 150), M.Glass, { Transparency = 0.55 })
		for k = 0, 5 do
			part(m, "Bar", V(0.14, winH, 0.14), CFrame.new(winX - winW / 2 + 0.45 + k * (winW - 0.9) / 5, winY + winH / 2, o.z0 - 0.5), rgb(40, 40, 40), M.Metal)
		end
		-- the east wall
		part(m, "Wall", V(0.8, hi, deep), CFrame.new(o.x1, mid, (o.z0 + o.z1) / 2), BLOCK, M.Concrete)
		-- a drop ceiling, so it reads as a room
		part(m, "Ceiling", V(wide + 0.8, 0.4, deep + 0.4), CFrame.new((o.x0 + o.x1) / 2, y0 + hi + 0.2, (o.z0 + o.z1) / 2), rgb(196, 192, 182), M.Plaster)
		part(m, "Light", V(4, 0.15, 1.2), CFrame.new((o.x0 + o.x1) / 2, y0 + hi - 0.08, (o.z0 + o.z1) / 2), rgb(230, 230, 214), M.Neon)
		local lamp = Instance.new("PointLight")
		lamp.Range, lamp.Brightness, lamp.Color = 16, 0.8, rgb(255, 236, 200)
		lamp.Parent = m:FindFirstChild("Light")
		-- a sign on the door: PAYROLL
		local plate = part(m, "Plate", V(2.4, 0.6, 0.05), CFrame.new(doorX, y0 + 6.6, o.z0 - 0.45), rgb(220, 214, 196), M.SmoothPlastic, { CanCollide = false })
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.CanvasSize = Vector2.new(240, 60)
		gui.Parent = plate
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = "PAYROLL"
		t.TextColor3 = rgb(40, 38, 36)
		t.TextScaled = true
		t.Font = Enum.Font.GothamBold
		t.Parent = gui
		-- the steel door, its hinge on the west edge
		local door = part(m, "OfficeDoor", V(doorW - 0.2, doorH - 0.1, 0.3), CFrame.new(doorX, y0 + doorH / 2, o.z0), STEEL, M.DiamondPlate)
		door:SetAttribute("Hinge", door.CFrame * CFrame.new(-(doorW - 0.2) / 2, 0, 0))
		part(m, "Knob", V(0.3, 0.3, 0.5), CFrame.new(doorX + doorW / 2 - 0.6, y0 + 3.4, o.z0 - 0.3), rgb(150, 146, 134), M.Metal, { CanCollide = false })
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = door, m.Knob
		weld.Parent = door
		m.Knob.Anchored = false
		-- the safe, against the back wall, facing the door
		local s = Instance.new("Model")
		s.Name = "WallSafe"
		s.Parent = m
		local sx, sz, W, Ht, D = o.x0 + 10, o.z1 - 1.7, 3.4, 4.6, 3
		local base = CFrame.new(sx, y0 + Ht / 2, sz) -- front is -Z
		local body = rgb(52, 62, 56)
		part(s, "Back", V(W, Ht, 0.3), base * CFrame.new(0, 0, D / 2 - 0.15), body, M.Metal)
		part(s, "Top", V(W, 0.35, D), base * CFrame.new(0, Ht / 2 - 0.175, 0), body, M.Metal)
		part(s, "Bottom", V(W, 0.35, D), base * CFrame.new(0, -Ht / 2 + 0.175, 0), body, M.Metal)
		for _, x in { -1, 1 } do
			part(s, "Side", V(0.35, Ht, D), base * CFrame.new(x * (W / 2 - 0.175), 0, 0), body, M.Metal)
		end
		part(s, "Shelf", V(W - 0.7, 0.12, D - 0.6), base * CFrame.new(0, 0.2, 0.1), rgb(70, 74, 72), M.Metal)
		-- the cash inside (shown only once it's open)
		for k = 0, 5 do
			local c = part(s, "Cash", V(0.9, 0.45, 0.5), base * CFrame.new(-0.95 + (k % 3) * 0.95, -1.75 + 0.47 * (k // 3) + (k >= 3 and 0 or 0), 0.2), rgb(96, 130, 88), M.Fabric, { CanCollide = false })
			if k >= 3 then
				c.CFrame = base * CFrame.new(-0.95 + (k % 3) * 0.95, 0.52, 0.2)
			end
		end
		local sdoor = part(s, "SafeDoor", V(W - 0.1, Ht - 0.1, 0.35), base * CFrame.new(0, 0, -D / 2 - 0.1), rgb(58, 70, 62), M.Metal)
		sdoor:SetAttribute("Hinge", sdoor.CFrame * CFrame.new(-(W - 0.1) / 2, 0, 0))
		local function stuck(name, size, cf, color, mat, shape)
			local p = part(s, name, size, cf, color, mat, { CanCollide = false, Anchored = false })
			if shape then
				p.Shape = shape
			end
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = sdoor, p
			w.Parent = p
			return p
		end
		stuck("Dial", V(0.25, 0.9, 0.9), sdoor.CFrame * CFrame.new(0, 0.6, -0.25) * CFrame.Angles(0, math.pi / 2, 0), rgb(168, 162, 148), M.Metal, Enum.PartType.Cylinder)
		stuck("Handle", V(1.2, 0.16, 0.16), sdoor.CFrame * CFrame.new(0, -0.5, -0.4), rgb(160, 156, 144), M.Metal)
		stuck("Stem", V(0.18, 0.18, 0.4), sdoor.CFrame * CFrame.new(0, -0.5, -0.25), rgb(160, 156, 144), M.Metal)
		stuck("Badge", V(1.4, 0.3, 0.05), sdoor.CFrame * CFrame.new(0, 1.6, -0.2), rgb(180, 150, 70), M.Metal)
		s.PrimaryPart = sdoor
		s:SetAttribute("Job", "Safe")
		s:AddTag("HeistSafe")
		-- the alarm bell, outside, over the door
		local bell = part(m, "AlarmBell", V(0.4, 1.3, 1.3), CFrame.new(doorX - 3.2, y0 + hi - 1.4, o.z0 - 0.6) * CFrame.Angles(0, math.pi / 2, 0), rgb(150, 40, 34), M.Metal, { Shape = Enum.PartType.Cylinder, CanCollide = false })
		bell.Name = "AlarmBell"
		part(m, "AlarmBox", V(0.8, 0.8, 0.4), CFrame.new(doorX - 3.2, y0 + hi - 2.5, o.z0 - 0.55), rgb(130, 34, 30), M.Metal, { CanCollide = false })
	end)
end

-- The customs hold at Terminal 4 (Port Diablo, tools/build_port.luau): a fenced pen on the open
-- asphalt by the truck gate, one 40 foot box in it on blocks, its doors facing the pen's gate (-Z).
-- The box is hollow: floor, roof, walls, two door leaves that swing on their Hinge (the right one
-- has Way = -1), a yellow seal on the locking bars (part Seal, where the prompts go) and crates
-- inside (parts Crate). Model tagged HeistBox, attribute Job = "Box". Stage H_Container.
H.BOX = { x = -1150, z = 300, ground = 0.5 } -- the middle of the box on the ground
local SIDE, DOORS = "129248126495321", "95982957552461" -- the port's container pictures (tools/art/port.js)

local function skin(p, id, face, u, v, offset)
	local t = Instance.new("Texture")
	t.Texture = "rbxassetid://" .. id
	t.Face = face
	t.StudsPerTileU, t.StudsPerTileV = u, v
	t.OffsetStudsU = offset or 0
	t.Color3 = p.Color
	t.Parent = p
end

function H.container()
	local o = H.BOX
	local T = B.tools
	return stage("H_Container", function(f)
		local WIDE, HIGH, LONG, T0 = 7.7, 8.5, 39.6, 0.2
		local paint = rgb(46, 84, 88) -- faded teal
		local y0 = o.ground + 0.6 -- on blocks
		local base = CFrame.new(o.x, y0, o.z) -- the middle of its floor; doors at -Z
		local m = Instance.new("Model")
		m.Name = "HoldBox"
		m.Parent = f
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part(m, "Block", V(1.6, 0.6, 1.6), base * CFrame.new(sx * (WIDE / 2 - 0.9), -0.3, sz * (LONG / 2 - 1.5)), rgb(150, 146, 138), M.Concrete)
			end
		end
		part(m, "Floor", V(WIDE, T0, LONG), base * CFrame.new(0, T0 / 2, 0), rgb(92, 70, 52), M.WoodPlanks)
		local roof = part(m, "Roof", V(WIDE, T0, LONG), base * CFrame.new(0, HIGH - T0 / 2, 0), paint, M.Metal)
		for _, sx in { -1, 1 } do
			local wall = part(m, "Wall", V(T0, HIGH, LONG), base * CFrame.new(sx * (WIDE / 2 - T0 / 2), HIGH / 2, 0), paint, M.Metal)
			skin(wall, SIDE, sx > 0 and Enum.NormalId.Right or Enum.NormalId.Left, LONG, HIGH, 3)
			wall:SetAttribute("Solid", true)
		end
		local back = part(m, "Wall", V(WIDE, HIGH, T0), base * CFrame.new(0, HIGH / 2, LONG / 2 - T0 / 2), paint, M.Metal)
		skin(back, DOORS, Enum.NormalId.Back, WIDE, HIGH)
		local lamp = Instance.new("PointLight") -- a work light somebody left hanging inside
		lamp.Range, lamp.Brightness, lamp.Color = 12, 0.35, rgb(255, 220, 170)
		lamp.Parent = roof
		-- the doors
		local leaf = WIDE / 2 - 0.02
		local front = base * CFrame.new(0, HIGH / 2, -LONG / 2 + 0.12)
		for _, sx in { -1, 1 } do
			local d = part(m, sx < 0 and "DoorL" or "DoorR", V(leaf, HIGH - 0.1, 0.2), front * CFrame.new(sx * leaf / 2, 0, 0), paint, M.Metal)
			skin(d, DOORS, Enum.NormalId.Front, WIDE, HIGH, sx < 0 and 0 or WIDE / 2)
			d:SetAttribute("Hinge", d.CFrame * CFrame.new(sx * leaf / 2, 0, 0))
			d:SetAttribute("Way", sx < 0 and 1 or -1)
			for _, x in { 0.9, 2.4 } do -- the locking bars
				local bar = part(m, "Bar", V(0.16, HIGH - 0.6, 0.16), d.CFrame * CFrame.new(-sx * (leaf / 2 - x), 0, -0.2), rgb(120, 122, 120), M.Metal, { CanCollide = false, Anchored = false })
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = d, bar, bar
			end
		end
		-- the seal: a yellow tag through the handles in the middle, and a hold notice
		local seal = part(m, "Seal", V(0.5, 0.9, 0.2), front * CFrame.new(0.15, -0.6, -0.35), rgb(214, 170, 40), M.SmoothPlastic, { CanCollide = false })
		local notice = part(m, "Notice", V(2.6, 1.6, 0.05), front * CFrame.new(-1.9, 0.9, -0.12), rgb(226, 220, 200), M.SmoothPlastic, { CanCollide = false, Anchored = false })
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = m.DoorL, notice, notice
		T.words(notice, "HOLD\nCUSTOMS", rgb(150, 36, 30), Enum.Font.GothamBold, Enum.NormalId.Front)
		-- the crates inside, near the doors: two rows of four, three more behind
		local wood = rgb(150, 118, 78)
		local k = 0
		for _, spot in { { -1.9, 0, -16 }, { 1.9, 0, -16 }, { -1.9, 2.5, -16 }, { 1.9, 2.5, -16 }, { -1.9, 0, -13.4 }, { 1.9, 0, -13.4 }, { -1.9, 2.5, -13.4 }, { 1.9, 2.5, -13.4 }, { -1.9, 0, -10.8 }, { 1.9, 0, -10.8 }, { 0, 0, -8.2 } } do
			k += 1
			local c = part(m, "Crate", V(3.3, 2.4, 2.4), base * CFrame.new(spot[1], T0 + 1.2 + spot[2], spot[3]) * CFrame.Angles(0, (k % 3 - 1) * 0.04, 0), wood:Lerp(rgb(110, 90, 64), (k % 4) / 6), M.WoodPlanks)
			c:SetAttribute("Order", k)
		end
		m:SetAttribute("Job", "Box")
		m:AddTag("HeistBox")
		-- the pen: chain-link round it, a gap at the front
		local pen = Instance.new("Model")
		pen.Name = "HoldPen"
		pen.Parent = f
		local x0, x1, z0, z1 = o.x - 11, o.x + 11, o.z - 30, o.z + 24
		local g = o.ground
		T.fence(pen, V(x0, g, z0), V(o.x - 4, g, z0), 9)
		T.fence(pen, V(o.x + 4, g, z0), V(x1, g, z0), 9)
		T.fence(pen, V(x1, g, z0), V(x1, g, z1), 9)
		T.fence(pen, V(x1, g, z1), V(x0, g, z1), 9)
		T.fence(pen, V(x0, g, z1), V(x0, g, z0), 9)
		local sign = part(pen, "Sign", V(6, 2.2, 0.1), CFrame.new(o.x - 7.5, g + 5.5, z0 - 0.15), rgb(214, 208, 190), M.Metal, { CanCollide = false })
		T.words(sign, "CUSTOMS HOLD - NO ENTRY", rgb(40, 40, 44), Enum.Font.GothamBold, Enum.NormalId.Front)
		pen:SetAttribute("Bounds", Vector3.new(x1 - x0, 12, z1 - z0))
	end)
end

function H.all()
	H.safe()
	return H.container()
end

return H
