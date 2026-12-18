--[[
	HeistBuilder: the places crew heists happen (Server.Heists, data in Shared.Heists).
	  H.safe(): the pay office in the back corner of Diablo Steel & Iron (Industrial Belt, the
	    SteelShed from tools/build_belt.luau): block walls round the old desk, a steel door
	    (part OfficeDoor, its hinge on the left), a wall safe (model tagged HeistSafe, attribute
	    Job = "Safe", part SafeDoor with its hinge on the left, Cash stacks inside) and an alarm
	    bell on the wall outside (part AlarmBell). Stage H_Safe.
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

function H.all()
	return H.safe()
end

return H
