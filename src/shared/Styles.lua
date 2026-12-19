--[[
	Styles: the cars you see around the city (owner, Dec 19: about 20 different ones, in different
	colors). Data plus the few lines that put one together, shared by the parked scenery
	(InfillBuilder I.cars) and the real cars (Server.Cars).
	A look is "<style>#<paint>", for example "Coupe#7". Both are saved with a car (record.Look):
	never rename a style, and add paints only at the end.
	  Kind = how it drives (Motors.Kinds), From = the body in CityAssets, Size = stretched by this much,
	  Mid = height of the body's middle when its wheels are separate, Bare = its wheels are part of the body
	  Paints = which of Styles.Paints it comes in, Share = how common, Nice = also in front of rich houses
	  Add = things on top. Places are studs from the ground under its middle, front is -Z, before Size.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Motors = require(ReplicatedStorage.Shared.Motors)

local V, rgb = Vector3.new, Color3.fromRGB

local Styles = {}

Styles.Paints = {
	rgb(232, 232, 226), -- 1 white
	rgb(186, 192, 200), -- 2 silver
	rgb(104, 108, 116), -- 3 gray
	rgb(52, 53, 58), -- 4 black
	rgb(48, 70, 124), -- 5 navy
	rgb(72, 114, 178), -- 6 blue
	rgb(136, 172, 194), -- 7 faded sky blue
	rgb(64, 132, 132), -- 8 teal
	rgb(52, 98, 70), -- 9 forest green
	rgb(116, 126, 80), -- 10 olive
	rgb(112, 40, 52), -- 11 burgundy
	rgb(176, 52, 50), -- 12 red
	rgb(176, 104, 104), -- 13 sunburnt red
	rgb(112, 84, 66), -- 14 brown
	rgb(190, 170, 136), -- 15 tan
	rgb(222, 212, 182), -- 16 cream
	rgb(98, 78, 124), -- 17 purple
	rgb(206, 170, 74), -- 18 cab yellow
	rgb(124, 130, 120), -- 19 gray green
	rgb(150, 152, 160), -- 20 primer
}

local function rack(y, from, to, half) -- a roof rack: two rails and three bars
	return { Rack = { y, from, to, half } }
end

Styles.List = {
	-- old sedans and what people made of them
	Sentero = { Kind = "Beater", From = "Beater1", Paints = { 1, 2, 3, 7, 13, 14, 15, 19 }, Share = 9 },
	Sentwo = { Kind = "Beater", From = "Beater1", Size = V(0.99, 0.98, 0.9), Paints = { 4, 5, 8, 11, 12, 20 }, Share = 6 }, -- the short two-door
	Wagon = { Kind = "Beater", From = "Beater1", Size = V(1, 1.02, 1.04), Paints = { 9, 10, 14, 16 }, Share = 4, Add = rack(4.98, 0.1, 3.2, 1.9) },
	Cab = { Kind = "Sedan", From = "MotorSedan", Mid = 3.02, Paints = { 18 }, Share = 3, Add = { Sign = { 5.5, 0.9 } } },
	Merit = { Kind = "Sedan", From = "MotorSedan", Mid = 3.02, Paints = { 1, 2, 3, 4, 5, 11 }, Share = 6, Nice = true },
	-- rounder, newer ones
	Costa = { Kind = "Sedan", From = "Car1", Bare = true, Paints = { 1, 2, 3, 6, 8, 12 }, Share = 7, Nice = true },
	Hatch = { Kind = "Sedan", From = "Car1", Bare = true, Size = V(0.97, 1.03, 0.86), Paints = { 6, 7, 8, 12, 16, 20 }, Share = 6 },
	Tuner = { Kind = "Sedan", From = "Car1", Bare = true, Size = V(1.02, 0.93, 1), Paints = { 1, 4, 6, 12, 17 }, Share = 3, Add = { Wing = { 4.35, 6, 5 } } },
	-- long hoods
	Coupe = { Kind = "Sedan", From = "Car7", Bare = true, Paints = { 2, 4, 5, 9, 11, 15 }, Share = 5, Nice = true },
	Muscle = { Kind = "Sedan", From = "Car7", Bare = true, Size = V(1.03, 1, 1), Paints = { 4, 5, 10, 12, 18 }, Share = 2, Nice = true, Add = { Scoop = { 3.5, -3.1 }, Wing = { 4.45, 6.1, 5.2 } } },
	Lowrider = { Kind = "Sedan", From = "Car7", Bare = true, Size = V(1.02, 0.9, 1.06), Paints = { 8, 11, 16, 17 }, Share = 2 },
	-- SUVs
	Ridge = { Kind = "Suv", From = "MotorSuv", Mid = 3.625, Paints = { 1, 3, 4, 9, 11 }, Share = 4, Nice = true },
	RidgeRack = { Kind = "Suv", From = "MotorSuv", Mid = 3.625, Paints = { 2, 10, 14, 15 }, Share = 2, Add = rack(7.12, 0.2, 5.2, 2.4) },
	Trail = { Kind = "Suv", From = "Car5", Bare = true, Paints = { 1, 4, 9, 12, 15, 19 }, Share = 4 },
	TrailRack = { Kind = "Suv", From = "Car5", Bare = true, Size = V(1, 1.03, 1.06), Paints = { 3, 5, 10, 16 }, Share = 2, Add = rack(6.85, 0.3, 4.9, 2.2) },
	-- pickups
	Bruto = { Kind = "Pickup", From = "Pickup1", Paints = { 1, 2, 5, 12, 14, 15 }, Share = 6 },
	BrutoWork = { Kind = "Pickup", From = "Pickup1", Paints = { 1, 3, 16, 19 }, Share = 4, Add = { Box = { 4.75, 2.1 } } },
	BrutoShell = { Kind = "Pickup", From = "Pickup1", Paints = { 4, 7, 9, 10, 13 }, Share = 3, Add = { Shell = { 3.7, 6.3, 1.5, 6.5, 5.9 } } },
	BrutoLights = { Kind = "Pickup", From = "Pickup1", Size = V(1.02, 1.04, 1), Paints = { 4, 11, 12, 8 }, Share = 2, Add = { Lights = { 6.4, -0.8 } } },
	-- vans
	Hauler = { Kind = "Van", From = "MotorVan", Mid = 4.09, Paints = { 1, 2, 3, 7, 14, 16 }, Share = 4 },
	HaulerWork = { Kind = "Van", From = "MotorVan", Mid = 4.09, Paints = { 1, 5, 15, 19 }, Share = 3, Add = { Rack = { 7.45, -2.2, 5.6, 2.4 }, Ladder = { 7.62, -1.8, 5.2 } } },
}

local function read(look)
	local name, paint = (look or ""):match("^(%a+)#(%d+)$")
	local style = name and Styles.List[name]
	return style, style and (Styles.Paints[tonumber(paint)] or Styles.Paints[1])
end
Styles.read = read

local names = {} -- in the same order on every server
for name in Styles.List do
	table.insert(names, name)
end
table.sort(names)

-- One to see: of this kind (nil = any), or nil if there's no style of that kind.
function Styles.pick(rng, kind, nice)
	local total = 0
	local function counts(style)
		return (not kind or style.Kind == kind) and (not nice or style.Nice)
	end
	for _, name in names do
		total += counts(Styles.List[name]) and Styles.List[name].Share or 0
	end
	local roll = rng:NextNumber() * total
	for _, name in names do
		local style = Styles.List[name]
		if counts(style) then
			roll -= style.Share
			if roll <= 0 then
				return name .. "#" .. style.Paints[rng:NextInteger(1, #style.Paints)]
			end
		end
	end
	return nil
end

-- The body itself, and where its middle goes from the ground under it.
function Styles.body(assets, look, dented)
	local style, paint = read(look)
	local source = style and (dented and assets:FindFirstChild(style.From .. "Dent") or assets:FindFirstChild(style.From))
	if not source then
		return nil
	end
	local size = style.Size or Vector3.one
	local body = source:Clone()
	body.Name = "Body"
	body.Size *= size
	local skin = body:FindFirstChildOfClass("SurfaceAppearance")
	if skin then
		skin.Color = dented and paint:Lerp(rgb(64, 58, 52), source.Name == style.From and 0.35 or 0.22) or paint
	end
	local mid = style.Mid or assets[style.From].Size.Y / 2
	return body, CFrame.new(V(0, mid * size.Y, 0) + (source:GetAttribute("Off") or Vector3.zero) * size)
end

-- What's on top of it: { { part, its place from the ground } }
function Styles.extras(look)
	local style, paint = read(look)
	local list = {}
	if not style or not style.Add then
		return list
	end
	local size = style.Size or Vector3.one
	local function part(x, y, z, sx, sy, sz, color, material, name)
		local p = Instance.new("Part")
		p.Name = name or "Extra"
		p.Size, p.Color, p.Material = V(sx, sy, sz) * size, color, material or Enum.Material.Metal
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
		table.insert(list, { p, CFrame.new(V(x, y, z) * size) })
		return p
	end
	local add, steel = style.Add, rgb(58, 58, 60)
	if add.Rack then
		local y, from, to, half = table.unpack(add.Rack)
		for _, side in { -1, 1 } do
			part(side * half, y, (from + to) / 2, 0.14, 0.2, to - from, steel)
		end
		for i = 0, 2 do
			part(0, y + 0.12, from + 0.25 + (to - from - 0.5) * i / 2, half * 2, 0.1, 0.16, steel)
		end
	end
	if add.Ladder then
		local y, from, to = table.unpack(add.Ladder)
		for _, x in { -1.5, -0.4 } do
			part(x, y, (from + to) / 2, 0.16, 0.26, to - from, rgb(170, 160, 140))
		end
		for i = 0, 4 do
			part(-0.95, y, from + 0.4 + (to - from - 0.8) * i / 4, 1, 0.12, 0.14, rgb(170, 160, 140))
		end
	end
	if add.Wing then
		local y, z, wide = table.unpack(add.Wing)
		part(0, y + 0.3, z, wide, 0.12, 0.8, paint:Lerp(rgb(30, 30, 32), 0.45), Enum.Material.SmoothPlastic)
		for _, side in { -1, 1 } do
			part(side * wide * 0.36, y, z - 0.1, 0.14, 0.6, 0.4, steel)
		end
	end
	if add.Scoop then
		part(0, add.Scoop[1], add.Scoop[2], 1.7, 0.4, 2, paint:Lerp(rgb(30, 30, 32), 0.45), Enum.Material.SmoothPlastic)
		part(0, add.Scoop[1], add.Scoop[2] - 1, 1.4, 0.24, 0.06, rgb(12, 12, 13), Enum.Material.SmoothPlastic)
	end
	if add.Box then -- a toolbox across the bed
		part(0, add.Box[1], add.Box[2], 5.5, 1.1, 1.2, rgb(134, 136, 138), Enum.Material.DiamondPlate)
		part(0, add.Box[1] + 0.58, add.Box[2], 5.6, 0.1, 1.3, rgb(112, 114, 116), Enum.Material.DiamondPlate)
	end
	if add.Shell then -- a camper shell over the bed
		local low, high, from, to, wide = table.unpack(add.Shell)
		local color = paint:Lerp(rgb(196, 192, 182), 0.35)
		local mid, long = (from + to) / 2, to - from
		part(0, (low + high) / 2, mid, wide, high - low, long, color, Enum.Material.SmoothPlastic)
		part(0, high + 0.05, mid, wide - 0.5, 0.16, long - 0.4, color, Enum.Material.SmoothPlastic)
		for _, side in { -1, 1 } do
			part(side * wide / 2, high - 0.85, mid, 0.06, 0.9, long - 1.2, rgb(18, 20, 22), Enum.Material.SmoothPlastic)
		end
		part(0, high - 0.85, to, wide - 1.1, 1, 0.06, rgb(18, 20, 22), Enum.Material.SmoothPlastic)
	end
	if add.Lights then -- round lights on the roof
		part(0, add.Lights[1], add.Lights[2], 4.4, 0.14, 0.2, steel)
		for i = -1.5, 1.5 do
			local lamp = part(i * 1.2, add.Lights[1] + 0.3, add.Lights[2], 0.3, 0.6, 0.6, rgb(206, 200, 178), Enum.Material.SmoothPlastic)
			lamp.Shape = Enum.PartType.Cylinder
			list[#list][2] *= CFrame.Angles(0, math.pi / 2, 0)
		end
	end
	if add.Sign then -- a cab
		local sign = part(0, add.Sign[1], add.Sign[2], 2.4, 0.6, 0.7, rgb(226, 214, 170), Enum.Material.SmoothPlastic)
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local gui = Instance.new("SurfaceGui")
			gui.Face, gui.PixelsPerStud, gui.MaxDistance, gui.SizingMode = face, 40, 140, Enum.SurfaceGuiSizingMode.PixelsPerStud
			local text = Instance.new("TextLabel")
			text.Size, text.BackgroundTransparency, text.Text = UDim2.fromScale(1, 1), 1, "CAB"
			text.TextScaled, text.Font, text.TextColor3 = true, Enum.Font.Oswald, rgb(30, 28, 24)
			text.Parent, gui.Parent = gui, sign
		end
	end
	return list
end

-- How far apart its wheels sit, front to back, next to the plain car's (1 = the same).
function Styles.stretch(look)
	local style = read(look)
	return style and style.Size and style.Size.Z or 1
end
function Styles.bare(look) -- true = the wheels are part of the body
	local style = read(look)
	return style == nil or style.Bare == true
end

-- A parked one, as scenery. cf = the ground under it. Server.Theft turns it into a real car by its
-- attribute Style and its pivot.
function Styles.prop(assets, look, cf)
	local style = read(look)
	local body, where = Styles.body(assets, look)
	local m = Instance.new("Model")
	m.Name = "CurbCar"
	body.Anchored, body.CanCollide, body.CanQuery, body.CanTouch = true, true, true, false
	body.CFrame = cf * where
	body.Parent = m
	if style.Mid then -- this body has no wheels of its own
		local name, radius, track, front, back, scale = table.unpack(Motors.Kinds[style.Kind].Wheel)
		for i, spot in { V(-track, radius, front), V(track, radius, front), V(-track, radius, back), V(track, radius, back) } do
			local wheel = assets[name]:Clone()
			wheel.Name = "Wheel" .. i
			wheel.Size *= scale or 1
			wheel.Anchored, wheel.CanCollide, wheel.CanQuery, wheel.CanTouch = true, false, false, false
			wheel.CFrame = cf * CFrame.new(spot) * CFrame.Angles(0, i % 2 == 0 and math.pi or 0, 0)
			wheel.Parent = m
		end
	end
	for _, extra in Styles.extras(look) do
		extra[1].Anchored, extra[1].CFrame, extra[1].Parent = true, cf * extra[2], m
	end
	m:SetAttribute("Style", look)
	m.WorldPivot = cf
	return m
end

return Styles
