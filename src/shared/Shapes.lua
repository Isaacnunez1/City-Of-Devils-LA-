--[[
	Shapes: simple part-built looks for things that have no model of their own (food, a seed
	packet, a sack of soil, a stack of bills). Client.Icons draws them as pictures and
	Server.Drops lays them on the ground, so a thing looks the same in your pockets as on the street.
	Each shape is { size, how round, and where[, colour] }, ...; the first one gets the item's colour.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Items = require(ReplicatedStorage.Shared.Items)

local Shapes = {}

local V, CF, R = Vector3.new, CFrame.new, math.rad
local TUBE = CFrame.Angles(0, 0, R(90))
local STEEL, PAPER = Color3.fromRGB(150, 152, 154), Color3.fromRGB(205, 200, 188)
Shapes.SHAPES = {
	Bottle = { { V(1.5, 0.75, 0.75), "Cylinder", TUBE }, { V(0.5, 0.36, 0.36), "Cylinder", CF(0, 0.95, 0) * TUBE }, { V(0.2, 0.4, 0.4), "Cylinder", CF(0, 1.25, 0) * TUBE, PAPER } },
	Can = { { V(1.4, 0.8, 0.8), "Cylinder", TUBE }, { V(0.1, 0.7, 0.7), "Cylinder", CF(0, 0.74, 0) * TUBE, STEEL }, { V(0.1, 0.7, 0.7), "Cylinder", CF(0, -0.74, 0) * TUBE, STEEL } },
	Cup = { { V(1.4, 0.95, 0.95), "Cylinder", TUBE }, { V(0.14, 1.06, 1.06), "Cylinder", CF(0, 0.74, 0) * TUBE, PAPER }, { V(1.1, 0.1, 0.1), "Cylinder", CF(0.16, 1.1, 0) * CFrame.Angles(0, 0, R(78)), PAPER } },
	Packet = { { V(0.3, 1.5, 1.1), "Block", CF() }, { V(0.32, 0.14, 1.16), "Block", CF(0, 0.78, 0), STEEL }, { V(0.32, 0.14, 1.16), "Block", CF(0, -0.78, 0), STEEL }, { V(0.34, 0.5, 0.8), "Block", CF(0, 0.05, 0), PAPER } },
	Round = { { V(0.7, 1.3, 1.3), "Ball", CF() } },
	Brush = { { V(0.14, 2.3, 0.24), "Block", CFrame.Angles(0, 0, R(35)) }, { V(0.2, 0.46, 0.22), "Block", CFrame.Angles(0, 0, R(35)) * CF(0.16, 0.9, 0), PAPER } },
	Parcel = { { V(1.5, 1, 1.2), "Block", CF() }, { V(1.52, 1.02, 0.24), "Block", CF(), Color3.fromRGB(186, 170, 138) }, { V(0.03, 0.4, 0.5), "Block", CF(0.76, 0.1, 0.1), PAPER } },
	Roll = { { V(1.7, 0.6, 0.6), "Cylinder", CFrame.Angles(0, R(90), R(28)) }, { V(0.8, 0.68, 0.68), "Cylinder", CFrame.Angles(0, R(90), R(28)) * CF(-0.5, 0, 0), PAPER } },
	-- a plastic jug with a handle and a cap
	Jug = { { V(1.1, 1.5, 0.75), "Block", CF() }, { V(0.36, 0.3, 0.3), "Cylinder", CF(-0.28, 0.88, 0) * TUBE, Color3.fromRGB(40, 40, 42) }, { V(0.16, 0.7, 0.2), "Block", CF(0.32, 0.6, 0), nil }, { V(1.12, 0.5, 0.77), "Block", CF(0, -0.1, 0), PAPER } },
	-- a sack, folded over at the top
	Sack = { { V(1.3, 1.6, 0.7), "Block", CF() }, { V(1.32, 0.3, 0.6), "Block", CF(0, 0.86, -0.05) * CFrame.Angles(R(18), 0, 0) }, { V(0.9, 0.5, 0.72), "Block", CF(0, 0.1, 0), PAPER } },
	-- a glass jar with a lid, for the resin
	Jar = { { V(1.2, 0.9, 0.9), "Cylinder", TUBE }, { V(0.24, 0.98, 0.98), "Cylinder", CF(0, 0.7, 0) * TUBE, STEEL } },
	-- a flashlight lying down
	Torch = { { V(2, 0.42, 0.42), "Cylinder", CF() }, { V(0.5, 0.62, 0.62), "Cylinder", CF(1.1, 0, 0), nil }, { V(0.05, 0.5, 0.5), "Cylinder", CF(1.37, 0, 0), Color3.fromRGB(230, 226, 190) } },
	-- a record in a paper sleeve
	Disc = { { V(1.7, 1.7, 0.08), "Block", CF(), nil }, { V(0.1, 1.6, 1.6), "Cylinder", CF(0.28, 0.12, -0.06) * CFrame.Angles(0, R(90), 0), Color3.fromRGB(22, 22, 24) }, { V(0.11, 0.5, 0.5), "Cylinder", CF(0.28, 0.12, -0.06) * CFrame.Angles(0, R(90), 0), PAPER } },
	-- a folded rug
	Mat = { { V(2.2, 0.5, 1.4), "Block", CF() }, { V(2.22, 0.1, 1.42), "Block", CF(0, 0.08, 0), PAPER } },
	-- a hatch in floorboards
	Hatch = { { V(2, 0.3, 2), "Block", CF() }, { V(1.3, 0.06, 1.3), "Block", CF(0, 0.17, 0), Color3.fromRGB(60, 46, 34) }, { V(0.3, 0.1, 0.1), "Block", CF(0.4, 0.22, 0), STEEL } },
	-- a steel box with a dial
	Safe = { { V(1.6, 1.5, 1.4), "Block", CF() }, { V(0.06, 0.5, 0.5), "Cylinder", CF(0, 0.1, -0.72) * CFrame.Angles(0, R(90), 0), STEEL }, { V(0.5, 0.1, 0.1), "Block", CF(0.45, -0.3, -0.74), STEEL } },
	-- a crate (machines still in the box)
	Crate = { { V(1.8, 1.3, 1.3), "Block", CF() }, { V(1.84, 0.16, 1.34), "Block", CF(0, 0.45, 0), Color3.fromRGB(110, 84, 56) }, { V(1.84, 0.16, 1.34), "Block", CF(0, -0.45, 0), Color3.fromRGB(110, 84, 56) } },
	-- a backpack standing up: the body, a front pocket, the zip and two straps behind
	Pack = {
		{ V(1.2, 1.5, 0.62), "Block", CF() }, { V(1.1, 0.5, 0.6), "Cylinder", CF(0, 0.72, 0) }, { V(0.9, 0.7, 0.2), "Block", CF(0, -0.3, -0.38), Color3.fromRGB(34, 34, 36) },
		{ V(0.8, 0.04, 0.03), "Block", CF(0, 0.02, -0.49), Color3.fromRGB(120, 118, 112) }, { V(1.22, 0.04, 0.64), "Block", CF(0, 0.42, 0), Color3.fromRGB(96, 94, 90) },
		{ V(0.16, 1.2, 0.1), "Block", CF(0.36, 0.02, 0.36), Color3.fromRGB(30, 30, 32) }, { V(0.16, 1.2, 0.1), "Block", CF(-0.36, 0.02, 0.36), Color3.fromRGB(30, 30, 32) },
		{ V(0.36, 0.1, 0.08), "Block", CF(0, 1.04, 0.1), Color3.fromRGB(30, 30, 32) },
	},
	-- a key and its remote on a ring
	Keys = { { V(0.62, 1.1, 0.3), "Block", CF(-0.45, -0.1, 0) }, { V(0.2, 0.2, 0.34), "Block", CF(-0.45, 0.16, 0), Color3.fromRGB(150, 46, 38) }, { V(0.2, 0.2, 0.34), "Block", CF(-0.45, -0.16, 0), STEEL }, { V(0.09, 0.8, 0.8), "Cylinder", CF(0, 0.72, 0) * CFrame.Angles(0, R(90), 0), STEEL }, { V(0.5, 0.45, 0.22), "Block", CF(0.4, 0.1, 0) }, { V(0.2, 1.05, 0.09), "Block", CF(0.4, -0.55, 0), STEEL } },
	-- a stack of bills with a paper band
	Bills = { { V(1.55, 0.5, 0.72), "Block", CF() }, { V(0.34, 0.52, 0.74), "Block", CF(), PAPER } },
}

-- The duffel bag of cash: canvas, webbing, a zip, a pocket. Long side along X, its middle at zero.
-- The handles are apart: up in a fist while it's carried, flopped over when it's put down.
local CANVAS, EDGE, WEB, ZIP = Color3.fromRGB(80, 77, 58), Color3.fromRGB(60, 58, 44), Color3.fromRGB(36, 35, 33), Color3.fromRGB(150, 146, 134)
local function strap(from, to, wide) -- flat webbing from one point to another, its face turned outward (Z)
	local way = to - from
	local across = Vector3.zAxis - way.Unit * way.Unit.Z
	return { V(wide or 0.14, way.Magnitude + 0.03, 0.04), "Block", CFrame.fromMatrix((from + to) / 2, way.Unit:Cross(across.Unit), way.Unit, across.Unit), WEB }
end
Shapes.SHAPES.Duffel = {
	{ V(2.1, 1.06, 1.06), "Cylinder", CF() },
	{ V(2.06, 0.5, 0.98), "Block", CF(0, -0.34, 0) }, -- the weight in it flattens the bottom
	{ V(0.42, 1.02, 1.02), "Ball", CF(1.05, 0, 0), EDGE }, { V(0.42, 1.02, 1.02), "Ball", CF(-1.05, 0, 0), EDGE },
	{ V(0.3, 0.46, 0.9), "Block", CF(0.94, -0.35, 0), EDGE }, { V(0.3, 0.46, 0.9), "Block", CF(-0.94, -0.35, 0), EDGE },
	{ V(0.05, 1.1, 1.1), "Cylinder", CF(1.04, 0, 0), WEB }, { V(0.05, 1.1, 1.1), "Cylinder", CF(-1.04, 0, 0), WEB }, -- piping
	{ V(0.15, 1.09, 1.09), "Cylinder", CF(0.46, 0, 0), WEB }, { V(0.15, 1.09, 1.09), "Cylinder", CF(-0.46, 0, 0), WEB }, -- webbing all the way round
	{ V(0.15, 0.53, 1.01), "Block", CF(0.46, -0.34, 0), WEB }, { V(0.15, 0.53, 1.01), "Block", CF(-0.46, -0.34, 0), WEB },
	{ V(1.96, 0.04, 0.12), "Block", CF(0, 0.525, 0), WEB }, { V(1.9, 0.045, 0.035), "Block", CF(0, 0.535, 0), ZIP }, -- the zip and its pull
	{ V(0.1, 0.05, 0.07), "Block", CF(0.78, 0.55, 0), ZIP }, { V(0.16, 0.02, 0.04), "Block", CF(0.89, 0.55, 0.03) * CFrame.Angles(0, R(-20), 0), ZIP },
	{ V(0.7, 0.5, 0.1), "Block", CF(0, -0.14, 0.5), EDGE }, { V(0.62, 0.035, 0.03), "Block", CF(0, 0.02, 0.555), ZIP }, -- a pocket on one side
	{ V(0.05, 0.3, 0.12), "Block", CF(1.27, 0.05, 0), WEB }, { V(0.05, 0.3, 0.12), "Block", CF(-1.27, 0.05, 0), WEB }, -- a grab loop at each end
}
local GRIP = V(0, 1.12, 0) -- where the fist goes
local UP, DOWN = {}, {}
for _, z in { -1, 1 } do
	for _, x in { -1, 1 } do
		table.insert(UP, strap(V(0.46 * x, 0.3, 0.46 * z), V(0.2 * x, 1.1, 0.05 * z)))
		table.insert(DOWN, strap(V(0.46 * x, 0.36, 0.42 * z), V(0.34 * x, 0.6, 0.2 * z)))
	end
	table.insert(DOWN, { V(0.7, 0.04, 0.14), "Block", CF(0, 0.6, 0.18 * z) * CFrame.Angles(R(16 * z), 0, 0), WEB })
end
table.insert(UP, { V(0.46, 0.17, 0.17), "Cylinder", CF(GRIP), WEB }) -- both handles wrapped together
for _, piece in DOWN do
	table.insert(Shapes.SHAPES.Duffel, piece)
end
local HANDLES = #DOWN

-- Things with no model of their own: which shape and colour (Items.Look works the same way)
local THORN = Color3.fromRGB(120, 34, 30)
Shapes.PICTURE = {
	Additive = { "Jug", Color3.fromRGB(196, 150, 40) }, Booster = { "Jug", Color3.fromRGB(170, 46, 38) }, Stabilizer = { "Jug", Color3.fromRGB(56, 100, 150) },
	Soil = { "Sack", Color3.fromRGB(120, 96, 66) }, RichSoil = { "Sack", Color3.fromRGB(46, 40, 34) }, Seeds = { "Packet", Color3.fromRGB(96, 116, 60) },
	Resin = { "Jar", Color3.fromRGB(150, 70, 30) }, Flashlight = { "Torch", Color3.fromRGB(40, 40, 44) },
	Record1 = { "Disc", Color3.fromRGB(196, 150, 70) }, Record2 = { "Disc", Color3.fromRGB(140, 60, 60) }, Record3 = { "Disc", Color3.fromRGB(70, 96, 120) },
	Record4 = { "Disc", Color3.fromRGB(100, 120, 80) }, Record5 = { "Disc", Color3.fromRGB(120, 90, 130) },
	Rug = { "Mat", Color3.fromRGB(130, 52, 44) }, Stash = { "Hatch", Color3.fromRGB(110, 86, 60) },
	FloorSafe = { "Safe", Color3.fromRGB(70, 74, 78) }, Vault = { "Safe", Color3.fromRGB(56, 60, 62) },
	Pods = { "Round", THORN }, MagShotgun = { "Parcel", Color3.fromRGB(150, 40, 34) },
	Keys = { "Keys", Color3.fromRGB(34, 35, 38) }, Duffel = { "Duffel", CANVAS }, Pack = { "Pack", Color3.fromRGB(44, 44, 47) },
	Cash = { "Bills", Color3.fromRGB(104, 122, 88) },
}
-- Things that look like another thing
Shapes.SAME = { EmptyDrum = "Drum", DrumFiller = "Drum" }

-- On the ground: how big next to a person (the shapes are drawn at picture size), and how it lies.
Shapes.WORLD = {
	Bottle = 0.45, Can = 0.35, Cup = 0.4, Packet = 0.42, Round = 0.45, Brush = 0.35, Parcel = 0.8, Roll = 0.5,
	Jug = 0.6, Sack = 1, Jar = 0.45, Torch = 0.45, Disc = 0.6, Mat = 1, Hatch = 1, Safe = 1, Crate = 1.1, Bills = 0.42, Pack = 0.95,
}
Shapes.LIE = { Packet = CFrame.Angles(0, 0, R(90)), Disc = CFrame.Angles(R(90), 0, 0), Bottle = CFrame.Angles(0, 0, R(90)), Brush = CFrame.Angles(0, 0, R(55)) }

-- A magazine looks like the one in its gun: a copy of that part, or nil.
function Shapes.magazine(kind)
	local gun = Items[kind] and Items[kind].MagFor
	local folder = gun and ReplicatedStorage:WaitForChild("GunModels"):FindFirstChild(gun)
	local part = folder and (folder:FindFirstChild("Magazine") or folder:FindFirstChild("Loader"))
	return part and part:Clone() or nil
end

-- Which shape and colour a kind of thing is drawn with, or nil.
function Shapes.lookOf(kind)
	local look = Items[kind] and Items[kind].Look or Shapes.PICTURE[kind]
	if not look and Items[kind] and Items[kind].Kind == "Machine" then
		look = { "Crate", Color3.fromRGB(150, 118, 80) }
	end
	return look and Shapes.SHAPES[look[1]] and look or nil
end

-- The parts, anchored, around the origin, in `parent`. Returns the shape's name, or nil.
function Shapes.build(kind, parent, carried)
	local look = Shapes.lookOf(kind)
	if not look then
		return nil
	end
	local pieces = Shapes.SHAPES[look[1]]
	if kind == "Duffel" and carried then
		pieces = table.move(UP, 1, #UP, #pieces - HANDLES + 1, table.move(pieces, 1, #pieces - HANDLES, 1, {}))
	end
	for _, piece in pieces do
		local part = Instance.new("Part")
		part.Anchored, part.Size, part.CFrame = true, piece[1], piece[3]
		part.Shape = Enum.PartType.Block
		if piece[2] == "Cylinder" then
			part.Shape = Enum.PartType.Cylinder
		elseif piece[2] == "Ball" then
			Instance.new("SpecialMesh", part).MeshType = Enum.MeshType.Sphere
		end
		part.Color, part.Material = piece[4] or look[2], Enum.Material.SmoothPlastic
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.Parent = parent
	end
	return look[1]
end

-- The same thing at real size, as a Model lying the way it would on the ground (Server.Drops).
function Shapes.ground(kind)
	local model = Instance.new("Model")
	local name = Shapes.build(kind, model)
	if not name then
		model:Destroy()
		return nil
	end
	model.WorldPivot = CFrame.new()
	model:ScaleTo(Shapes.WORLD[name] or 0.6)
	if Shapes.LIE[name] then
		model:PivotTo(Shapes.LIE[name])
		model.WorldPivot = CFrame.new() -- so placing it later keeps the way it lies
	end
	for _, part in model:GetChildren() do
		part.Material = Enum.Material.Plastic
	end
	return model
end

-- The duffel as one welded model. fill = 0 (hardly anything in it) to 1. carried = the handles are up
-- and its middle part, PrimaryPart "Grip", is where the fist goes; otherwise it stands on the ground.
function Shapes.duffel(fill, carried)
	local model = Instance.new("Model")
	Shapes.build("Duffel", model, carried)
	local grip = Instance.new("Part")
	grip.Name, grip.Transparency, grip.Size = "Grip", 1, Vector3.one * 0.1
	grip.Anchored, grip.CFrame = true, CF(carried and GRIP or Vector3.zero)
	grip.Parent = model
	model.PrimaryPart = grip
	model:ScaleTo(0.86 + 0.2 * fill)
	for _, part in model:GetChildren() do
		if part.Color ~= ZIP then
			part.Material = part.Color == WEB and Enum.Material.SmoothPlastic or Enum.Material.Leather
		else
			part.Material = Enum.Material.Metal
		end
		part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
		if part ~= grip then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = grip, part, part
			part.Anchored = false
		end
	end
	return model
end

return Shapes
