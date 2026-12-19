--[[
	ShopsBuilder: every shopfront on the map is a real shop (owner, Dec 19): somebody behind the
	counter, things to buy, and somebody you can lean on. B.all() does it in order:
	  B.signs()  = signs for places that sell nothing (tax, dentist, for rent) become shops that do
	  KitBuilder Kit.shopInsides() = the three shops under every ShopRow open their doors
	  B.fill()   = counters, shelves and an owner's spot in workspace.Shops for each one
	Run it again whenever a ShopRow or StripMall is added. A shop keeps its name forever (the saves of
	crews and prices are keyed by it): it's kept on the unit as the attribute ShopName.
	Lives in ServerStorage next to KitBuilder and FlatsBuilder.
]]

local ServerStorage = game:GetService("ServerStorage")
local Kit = require(script.Parent.KitBuilder)
local Flats = require(script.Parent.FlatsBuilder)

local B = {}
local V, at, rad = Vector3.new, CFrame.new, math.rad
local rgb, M = Color3.fromRGB, Enum.Material
local UP = 0.6

-- What a sign sells. First match wins; anything else is a market.
local KINDS = {
	{ "Boba", { "BOBA" } },
	{ "Noodles", { "PHO", "THAI", "BANH", "DUMPLING", "TOFU", "TEA" }, { "PHONE" } },
	{ "Tacos", { "TACO", "MARISCOS", "PUPUSERIA" } },
	{ "Kitchen", { "SMOKEHOUSE", "BBQ" } },
	{ "Bread", { "PANADER", "TORTILLER" } },
	{ "Barber", { "PELUQUER", "HAIR", "BARBER", "BRAIDS", "NAILS", "BEAUTY" } },
	{ "Phones", { "CELULAR", "WIRELESS", "PHONE", "ELECTRIC", "REPARACI" } },
	{ "Records", { "RECORDS", "VIDEO", "DISCOS" } },
	{ "Threads", { "TINTORER", "SHOE", "ZAPAT", "ROPA", "FASHION" } },
	{ "Pawn", { "JOYER", "PLATER", "RECUERDOS", "CURIOS", "GIFT", "CAMBIO", "EMPE", "PAWN", "CHECK" } },
	{ "Parts", { "TALLER", "LLANT", "WHEELS", "HERRER", "PARTS", "REFACC" } },
	{ "Furniture", { "MUEBLES", "FURNITURE" } },
	{ "Wash", { "LAVANDER", "LAUNDRO" } },
}
local function kindOf(text)
	text = text:upper()
	for _, k in KINDS do
		local skip = false
		for _, word in k[3] or {} do
			skip = skip or text:find(word, 1, true) ~= nil
		end
		for _, word in k[2] do
			if not skip and text:find(word, 1, true) then
				return k[1]
			end
		end
	end
	return "Market"
end

-- Signs of places that have nothing to sell you
local NEW = {
	["SE RENTA"] = { "MUEBLES USADOS", "ROPA USADA", "DISCOS Y MAS" }, ["TAX SERVICE"] = { "99 CENTS MARKET", "REFACCIONES" },
	["SEGUROS AUTO"] = { "REFACCIONES" }, ["INSURANCE"] = { "AUTO PARTS" }, ["DENTISTA"] = { "FARMACIA", "ROPA USADA" }, ["DENTIST"] = { "PHARMACY", "RECORDS" },
	["OPTICA"] = { "DISCOS Y MAS" }, ["ACUPUNCTURE"] = { "TEA HOUSE" }, ["ENVIOS RAPIDOS"] = { "CELULARES" }, ["ENVÍOS"] = { "CELULARES" },
	["CHECK CASHING"] = { "CASH & PAWN" }, ["CASA DE CAMBIO"] = { "CASA DE EMPEÑO" }, ["CAMBIO $"] = { "JOYERIA" },
}
local function label(sign)
	return sign and sign:FindFirstChildWhichIsA("TextLabel", true)
end

local function rows()
	local list = {}
	for _, m in workspace:GetDescendants() do
		if m:IsA("Model") and m:FindFirstChild("Shops") and m:FindFirstChild("Escape") then
			table.insert(list, m)
		end
	end
	return list
end
local function malls()
	local list = {}
	for _, m in workspace:GetDescendants() do
		if m:IsA("Model") and m:FindFirstChild("Unit1") and m:FindFirstChild("Unit4") and m:FindFirstChild("Mall") then
			table.insert(list, m)
		end
	end
	return list
end

function B.signs()
	local n = 0
	local function change(sign)
		local words = label(sign)
		local to = words and NEW[words.Text]
		if to then
			words.Text = to[math.floor(math.abs(sign.Position.X * 3 + sign.Position.Z)) % #to + 1]
			n += 1
		end
	end
	for _, m in rows() do
		for _, sign in m.Shops:GetChildren() do
			if sign.Name == "ShopSign" then
				change(sign)
			end
		end
	end
	for _, m in malls() do
		for i = 1, 4 do
			change(m["Unit" .. i]:FindFirstChild("Sign"))
		end
	end
	return n .. " signs changed"
end

-- Names ---------------------------------------------------------------------------------------
local SPANISH = { "Ortiz", "Ramos", "Salcedo", "Montoya", "Cárdenas", "Zamora", "Peralta", "Rentería", "Quiroz", "Beltrán", "Olvera", "Ibarra", "Cisneros", "Macías", "Trejo", "Aceves", "Barragán", "Lozano", "Gallardo", "Tovar", "Zepeda", "Arce", "Villa", "Navarro" }
local ENGLISH = { "Dixon", "Monroe", "Walker", "Banks", "Freeman", "Tate", "Coleman", "Booker", "Whitaker", "Ellison", "Grady", "Pruitt" }
local ASIAN = { "Kim", "Tran", "Lee", "Pham", "Chen", "Wong", "Nguyen", "Park", "Lim", "Huang", "Vu", "Sato" }
local LOWER = { ["Á"] = "á", ["É"] = "é", ["Í"] = "í", ["Ó"] = "ó", ["Ú"] = "ú", ["Ñ"] = "ñ", ["Ü"] = "ü" }
local SMALL = { de = true, y = true, del = true }
local function title(text) -- LAVANDERÍA 24 HRS -> Lavandería 24 Hrs
	for up, low in LOWER do
		text = text:gsub(up, low)
	end
	text = text:gsub("·", "y")
	local words = {}
	for word in text:gmatch("%S+") do
		word = word:lower()
		table.insert(words, (#words > 0 and SMALL[word]) and word or word:sub(1, 1):upper() .. word:sub(2))
	end
	return table.concat(words, " ")
end
local SPEAKS = { "TALLER", "LLANT", "HERRER", "CELULAR", "LAVANDER", "TORTILLER", "PANADER", "MARISCOS", "TACOS", "JOYER", "PLATER", "CURIOS", "RECUERDOS", "ROPA", "MUEBLES", "DISCOS", "FARMACIA", "REFACC", "ABARROTES", "BODEGA", "BOTICA", "BOT", "CARNICER", "PELUQUER", "TINTORER", "REPARACI", "EMPE", "PUPUSER" }
local function nameFor(text, position, taken)
	local base, spanish = title(text), false
	for _, word in SPEAKS do
		spanish = spanish or text:upper():find(word, 1, true) == 1
	end
	local asian = position.Z < -1050 and position.X > 450
	local people = spanish and SPANISH or asian and ASIAN or position.X > -300 and position.X < 450 and SPANISH or ENGLISH
	local start = math.floor(math.abs(position.X * 5 + position.Z * 3))
	for i = 0, #people - 1 do
		local who = people[(start + i) % #people + 1]
		local name = spanish and base .. " " .. who or who .. "'s " .. base
		if not taken[name] then
			return name
		end
	end
	local n = 2
	while taken[base .. " " .. n] do
		n += 1
	end
	return base .. " " .. n
end

-- Things ---------------------------------------------------------------------------------------
local function put(f, c, name, x, z, degrees, size, y, tips)
	local p = ServerStorage.CityAssets[name]:Clone()
	p.Size = size or p.Size
	p.CFrame = c * at(x, (y or 0) + p.Size.Y / 2, z) * CFrame.Angles(0, rad(degrees or 0), 0)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, true, false, true
	p:SetAttribute("Tips", tips or nil)
	p.Parent = f
end
local function solid(f, size, cf, color, material, through)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, not through, false, not through
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, material
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = f
	return p
end
local function shelf(f, c, key, x, z) -- where you stand to buy it
	local p = solid(f, V(0.6, 0.6, 0.6), c * at(x, 3, z), rgb(40, 40, 40), M.SmoothPlastic, true)
	p.Transparency, p.Name = 1, "Stock"
	p:SetAttribute("Stock", key)
end
local function board(f, c, text, x, y, z, w, back, front)
	local p = solid(f, V(w, 2, 0.1), c * at(x, y, z), back, M.Wood, true)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40, 1
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency, t.TextScaled = UDim2.fromScale(1, 1), 1, true
	t.Text, t.TextColor3, t.Font, t.Parent = text, front, Enum.Font.PermanentMarker, gui
	gui.Parent = p
end
-- a counter across the left of the room with the owner behind it. Returns its middle.
local function counter(f, c, spot, a, b, asset, main)
	local wide = math.min(5, b - a - 3.4)
	local x = a + wide / 2
	local tall = asset == "JewelCase" and 3.5 or 3.3
	put(f, c, asset or "Counter", x, 14.5, 0, V(wide, tall, 2.2))
	put(f, c, "Register", a + 0.9, 14.5, 180, V(1.25, 1.2, 1.5), tall)
	spot:SetAttribute("Home", V(x, 0, 17.3))
	if main then
		shelf(f, c, main, x + 0.5, 12.2)
	end
	return x, tall
end
local function fridge(f, c, b, z) -- against the wall on the door's side, past the counter
	put(f, c, "Fridge", b - 1.5, z, 90, V(3, 6.6, 2.7))
	shelf(f, c, "Fridge", b - 3.9, z)
end

-- The shop rows: rooms 8 to 11 wide and 23 deep. a, b = the left and right wall, door near b.
local FILL = {
	Market = function(f, c, spot, a, b)
		local x, tall = counter(f, c, spot, a, b, "Counter", "Deli")
		put(f, c, "CoffeeMachine", x + 0.9, 14.5, 0, V(1.2, 1.7, 1.6), tall)
		put(f, c, "SnackShelf", b - 0.75, 6.6, 90, V(5, 4.6, 1.5), 0, true)
		put(f, c, "SnackShelf", b - 0.75, 11.8, 90, V(5, 4.6, 1.5), 0, true)
		shelf(f, c, "Snacks", b - 2.6, 9)
		fridge(f, c, b, 17)
		fridge(f, c, b, 20.1)
		put(f, c, "Boxes", a + 1.6, 21.4, 12)
	end,
	Bread = function(f, c, spot, a, b)
		local x, tall = counter(f, c, spot, a, b, "Counter", nil)
		put(f, c, "BakeryCase", x + 0.8, 14.5, 0, V(2.6, 2, 1.6), tall)
		shelf(f, c, "Bread", x + 0.5, 12.2)
		put(f, c, "SnackShelf", b - 0.75, 8, 90, V(5, 4.6, 1.5), 0, true)
		shelf(f, c, "Snacks", b - 2.6, 8)
		fridge(f, c, b, 17)
		put(f, c, "Shelf", a + 2.4, 21.8, 0, V(3.8, 6, 1.6))
	end,
	Phones = function(f, c, spot, a, b)
		counter(f, c, spot, a, b, "JewelCase", nil)
		put(f, c, "GadgetWall", b - 0.5, 9, 90, V(6, 6, 0.8), 1.4)
		shelf(f, c, "Gadgets", b - 2.4, 9)
		put(f, c, "GadgetWall", a + 2.8, 22.6, 0, V(5, 5, 0.8), 2)
		put(f, c, "Boxes", b - 1.8, 20.6, 60)
	end,
	Records = function(f, c, spot, a, b)
		counter(f, c, spot, a, b, "Counter", nil)
		for k = 0, 2 do
			put(f, c, "RecordBin", b - 1.2, 5.6 + k * 3.9, 90, V(3.7, 2.5, 2.2), 0, true)
		end
		shelf(f, c, "Records", b - 3, 9.5)
		put(f, c, "PawnShelf", a + 2, 22, 0)
	end,
	Threads = function(f, c, spot, a, b)
		counter(f, c, spot, a, b, "Counter", "Hats")
		put(f, c, "ClothesRack", b - 1.1, 5.6, 90, V(4.4, 5, 1.8), 0, true)
		shelf(f, c, "Shirts", b - 2.9, 5.6)
		put(f, c, "ClothesRack", b - 1.1, 11, 90, V(4.4, 5, 1.8), 0, true)
		shelf(f, c, "Pants", b - 2.9, 11)
		put(f, c, "SneakerWall", b - 0.7, 17.6, 90, V(4.4, 4, 1.2), 2)
		shelf(f, c, "Kicks", b - 2.6, 17.6)
	end,
	Barber = function(f, c, spot, a, b)
		counter(f, c, spot, a, b, "Counter", nil)
		for k = 0, 2 do
			local z = 5.6 + k * 5.4
			put(f, c, "BarberChair", b - 2.8, z, -90, V(2.5, 3.9, 3.6))
			shelf(f, c, "Haircut", b - 4.3, z)
			solid(f, V(0.15, 3.6, 3), c * at(b - 0.3, 6, z), rgb(150, 168, 174), M.Glass, true).Reflectance = 0.25
		end
		board(f, c, "CUTS 15  FADES 20", a + 2.6, 8.6, 23, 5, rgb(30, 30, 34), rgb(220, 220, 214))
	end,
	Pawn = function(f, c, spot, a, b)
		counter(f, c, spot, a, b, "JewelCase", "Jewelry")
		put(f, c, "PawnShelf", b - 0.9, 9, 90, V(4.6, 5, 1.6), 0, true)
		shelf(f, c, "Pawned", b - 2.9, 9)
		put(f, c, "GadgetWall", a + 2.8, 22.6, 0, V(5, 5, 0.8), 2)
	end,
	Parts = function(f, c, spot, a, b)
		counter(f, c, spot, a, b, "Counter", nil)
		put(f, c, "Shelf", b - 1, 6, 90, V(4.4, 6.2, 1.7), 0, true)
		put(f, c, "ToolChest", b - 1.1, 11.4, 90, V(4, 3.7, 2))
		shelf(f, c, "Parts", b - 3, 8.6)
		for k = 0, 2 do -- tires, stacked
			local tire = solid(f, V(0.85, 2.7, 2.7), c * at(a + 1.8, 0.45 + k * 0.88, 21) * CFrame.Angles(0, 0, rad(90)), rgb(30, 30, 31), M.Rubber)
			tire.Shape = Enum.PartType.Cylinder
		end
		fridge(f, c, b, 17.6)
	end,
	Furniture = function(f, c, spot, a, b)
		counter(f, c, spot, a, b, "Counter", nil)
		put(f, c, "Couch", b - 1.8, 8.4, 90, V(6.6, 3.1, 3.2))
		shelf(f, c, "Furniture", b - 4.6, 10.4)
		put(f, c, "Mattress", b - 1.2, 18.4, 90, V(4.2, 1.4, 6.4), 0)
		put(f, c, "Boxes", a + 1.8, 21.2, 30)
	end,
	Wash = function(f, c, spot, a, b)
		counter(f, c, spot, a, b, "Counter", nil)
		for k = 0, 3 do
			put(f, c, "Washer", b - 1.3, 5 + k * 2.6, 90, V(2.5, 3.6, 2.3))
		end
		put(f, c, "Fridge", b - 1.5, 16.4, 90, V(3, 6.6, 2.7))
		shelf(f, c, "Vending", b - 3.9, 16.4)
		put(f, c, "ClothesRack", b - 2.8, 22, 0, V(4.2, 5, 1.8), 0, true)
		shelf(f, c, "LostFound", b - 2.8, 20.2)
	end,
}
-- food over a counter: the menu on the wall, one table by the window
local function diner(stock, words, back, front)
	return function(f, c, spot, a, b)
		local x, tall = counter(f, c, spot, a, b, "Counter", stock)
		put(f, c, "CoffeeMachine", x + 1.1, 14.5, 0, V(1.2, 1.7, 1.6), tall)
		board(f, c, words, (a + b) / 2, 8.4, 23, b - a - 1, back, front)
		put(f, c, "Counter", a + 2.4, 21.8, 0, V(4.4, 3.2, 2))
		fridge(f, c, b, 19)
		solid(f, V(2, 0.2, 5), c * at(b - 1.2, 2.8, 9.4), rgb(150, 52, 44), M.SmoothPlastic)
		for _, z in { 8.2, 10.8 } do
			local stool = solid(f, V(1.9, 1.2, 1.2), c * at(b - 2.9, 0.95, z) * CFrame.Angles(0, 0, rad(90)), rgb(70, 60, 54), M.SmoothPlastic)
			stool.Shape = Enum.PartType.Cylinder
		end
	end
end
FILL.Tacos = diner("TacoTruck", "TACOS  BURRITOS  AGUAS", rgb(52, 34, 30), rgb(240, 206, 130))
FILL.Kitchen = diner("Kitchen", "PLATES  WINGS  SWEET TEA", rgb(36, 32, 30), rgb(236, 220, 180))
FILL.Noodles = diner("Noodles", "DUMPLINGS  PHO  MILK TEA", rgb(120, 30, 28), rgb(240, 206, 120))
FILL.Boba = diner("Boba", "MILK TEA  THAI TEA  MOCHI", rgb(236, 230, 214), rgb(46, 110, 100))

-- The malls: FlatsBuilder's rooms. [kind] = { its fill, how wide a unit it was drawn for }
local MALL = {
	Wash = { "Laundry", 26 }, Tacos = { "Tacos", 26 }, Phones = { "Phones", 26 }, Pawn = { "Pawn", 22.9 }, Market = { "MiniMarket", 22.9 },
	Noodles = { "Dumplings", 22.9 }, Boba = { "Boba", 22.9 },
}

-- One shop ---------------------------------------------------------------------------------------
local function make(unit, text, cf, scale, look, fill)
	local folder = workspace.Shops
	local name = unit:GetAttribute("ShopName")
	if not name then
		local taken = {}
		for _, s in folder:GetChildren() do
			taken[s.Name] = true
		end
		name = nameFor(text, cf.Position, taken)
		unit:SetAttribute("ShopName", name)
	end
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local spot = solid(folder, V(1, 1, 1), cf, rgb(40, 40, 40), M.SmoothPlastic, true)
	spot.Name, spot.Transparency = name, 1
	for key, value in { Name = name, Width = look.Width, Chain = false, Floor = look.Floor, Kit = true, Glass = look.Glass, GlassWide = look.GlassWide, Door = look.Door, Small = true } do
		spot:SetAttribute(key, value)
	end
	local inside = Instance.new("Model")
	inside.Name, inside.Parent = "Inside", spot
	local c = cf * at(0, look.Floor, 0)
	inside.WorldPivot = c
	fill(inside, c, spot)
	if math.abs(scale - 1) > 0.01 then
		inside:ScaleTo(scale)
		spot:SetAttribute("Home", spot:GetAttribute("Home") * scale)
	end
	local best, far -- the window (Server.Shops breaks it)
	for _, p in unit:GetDescendants() do
		if p:IsA("BasePart") and p.Material == M.Glass and p.CanCollide and p.Name ~= "Slab" and math.max(p.Size.X, p.Size.Z) > 3.5 then
			local away = (p.Position - (cf * at(look.Glass, 5, 0)).Position).Magnitude
			if not best or away < far then
				best, far = p, away
			end
		end
	end
	if best and far < 4 then
		best.Name, best.CanQuery = "ShopGlass", false
	end
	for _, door in unit:GetChildren() do -- open for business: the door stands open against the wall
		if door.Name == "Door" and door:FindFirstChild("Slab") and door.Slab.Material == M.Glass and door.Slab.CanCollide then
			local hinge = door.Slab.CFrame * door.Slab.PivotOffset
			local by = hinge * CFrame.Angles(0, rad(96), 0) * hinge:Inverse()
			for _, p in door:GetChildren() do
				if p:IsA("BasePart") then
					p.CanCollide, p.CanQuery = false, false
					p.CFrame = by * p.CFrame
				end
			end
		end
	end
	return best ~= nil and far < 4
end

function B.fill()
	local made, blind, told = 0, 0, {}
	local function count(glass, kind)
		made += 1
		blind += glass and 0 or 1
		told[kind] = (told[kind] or 0) + 1
	end
	local list = rows()
	table.sort(list, function(p, q)
		local u, w = p:GetPivot().Position, q:GetPivot().Position
		return u.X == w.X and u.Z < w.Z or u.X < w.X
	end)
	for _, m in list do
		local L = m:GetPivot()
		for _, bay in m:GetChildren() do
			local i = bay.Name == "ShopBay" and bay:GetAttribute("Bay")
			if i and bay:GetAttribute("State") == "Open" then
				local bx, text, sign = (i - 2) * 12, "", nil
				for _, s in m.Shops:GetChildren() do
					if s.Name == "ShopSign" and math.abs(L:PointToObjectSpace(s.Position).X - bx) < 2 then
						sign = s
					end
				end
				text = label(sign) and label(sign).Text or "MARKET"
				if sign and m:GetAttribute("ShopName" .. i) then -- the bays are rebuilt by the kit; the row remembers
					bay:SetAttribute("ShopName", m:GetAttribute("ShopName" .. i))
				end
				local kind = kindOf(text)
				-- the stairs are on the row's -X side (bay 1)
				local a, b = -5.7, 5.7
				if i == 1 then
					a = -2.1
				elseif i == 3 then
					b = 5.1
				end
				count(make(bay, text, L * at(bx, 0, -12), 1, { Width = 12, Floor = UP, Glass = -2, GlassWide = 5.4, Door = 2.7 }, function(f, c, spot)
					FILL[kind](f, c, spot, a, b)
				end), kind)
				m:SetAttribute("ShopName" .. i, bay:GetAttribute("ShopName"))
			end
		end
		task.wait()
	end
	list = malls()
	table.sort(list, function(p, q)
		local u, w = p:GetPivot().Position, q:GetPivot().Position
		return u.X == w.X and (u.Z == w.Z and u.Y < w.Y or u.Z < w.Z) or u.X < w.X
	end)
	for _, m in list do
		local L, s = m:GetPivot(), m:GetScale()
		for i = 1, 4 do
			local unit = m["Unit" .. i]
			local cf = L * at((48 - 26 * (i - 0.5)) * s, 0, -15.75 * s)
			local theirs = false -- one of the hand-made shops is in here already
			for _, spot in workspace.Shops:GetChildren() do
				theirs = theirs or (spot.Position - cf.Position).Magnitude < 6 and spot.Name ~= unit:GetAttribute("ShopName")
			end
			if not theirs then
				for _, p in unit:GetChildren() do -- the kit's furniture goes, and the gate on the ones that were shut
					local o = p:IsA("BasePart") and cf:PointToObjectSpace(p.Position)
					if o and o.Y < 11.2 * s and (o.Z > 1.5 and o.Z < 30.4 * s or p.Name == "Gate" or p.Size.Y < 0.2 and p.Size.X > 23 and o.Z < 0) then
						p:Destroy()
					end
				end
				local text = label(unit:FindFirstChild("Sign")) and label(unit.Sign).Text or "MARKET"
				local kind = kindOf(text)
				local how = MALL[kind] or MALL.Market
				count(make(unit, text, cf, 26 * s / how[2], { Width = 26 * s, Floor = UP * s, Glass = 2.6 * s, GlassWide = 14.4 * s, Door = -8.2 * s }, function(f, c, spot)
					Flats.FILL[how[1]](f, c, spot)
				end), kind)
			end
		end
		task.wait()
	end
	local words = {}
	for kind, n in told do
		table.insert(words, kind .. " " .. n)
	end
	return ("%d shops, %d without a window: %s"):format(made, blind, table.concat(words, ", "))
end

-- The tubes were strong colors while the units were only a glow from the street. Inside you want plain old fluorescent light.
local TUBE = Color3.fromRGB(255, 240, 218)
function B.lights()
	local n = 0
	for _, m in malls() do
		if m:FindFirstAncestor("E_PalmeraPlaza") then
			continue -- (The Flats stay as they are)
		end
		for i = 1, 4 do
			for _, light in m["Unit" .. i]:GetDescendants() do
				if light:IsA("PointLight") and not light:GetAttribute("Calm") then
					light:SetAttribute("Calm", true)
					light.Color = light.Color:Lerp(TUBE, 0.75)
					light.Brightness *= 0.6
					n += 1
				end
			end
		end
	end
	return n .. " lights calmed"
end

function B.all()
	return table.concat({ B.signs(), Kit.shopInsides(), B.fill(), B.lights() }, "\n")
end

return B
