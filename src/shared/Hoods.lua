--[[
	Hoods: the neighborhood cut into blocks. One block = one hood you can take.
	The city is a grid of blocks, 140 studs apart: west to east, north to south.
]]

local Hoods = {}

Hoods.SIZE = 140
Hoods.WEST, Hoods.NORTH = -2, -2 -- which block the first column and the first row are (0, 0 = the ATM)
Hoods.GRID = {
	{ "Paloma Yard", "Ceniza Courts", "Ceniza Strip", "Ash Terrace", "Dry Lot" },
	{ "Tire Row", "Rust St", "Calle Ceniza", "Ash Alley", "Esquina Courts" },
	{ "Las Palmas", "Ash St", "Flats Plaza", "Palmera Blvd", "Palmera Plaza" },
	{ "Cypress Row", "900 Flats Ave", "7th St", "7th & Diablo", "Morales Row" },
	{ "Kingsdale Lot", "Mission Rd", "Under the B6", "Mission Lots", "R7 Underpass" },
	{ "Frontera West", "Fence Row", "Frontera St", "Las Lomas", "Frontera East" },
}
-- How far the streets go that you can drive and park on, out from the ATM.
Hoods.REACH = { West = -326, East = 368, North = -366, South = 366 }
-- The blocks by the freeway are deeper than the rest: this is how far east their sidewalks go.
Hoods.DEEP = { Column = 2, East = 375 }

-- Other districts on the same grid, with blocks you can take (CenizaBuilder in tools/build_ceniza.luau).
-- West / North = which block the first column / row is; Box = x from, x to, z from, z to.
Hoods.DISTRICTS = {
	{
		Name = "Barrio Ceniza", West = 4, North = -2, Box = { 490, 1050, -420, 70 },
		Grid = {
			{ "Torres Oeste", "Cerro Row", "Molino Yard", "Torres Este" },
			{ "Agave Lots", "San Miguel", "Quemado Row", "Cobre St" },
			{ "Panadería Row", "Calle San Miguel", "Mercado Ceniza", "Envíos Corner" },
		},
	},
	{
		-- tools/build_belt.luau: between the sea and the river, D1 across row 4's north edge, P4 down the middle below it
		Name = "Industrial Belt", West = -9, North = -9, Box = { -1372, -1047, -1375, -392 },
		Grid = {
			{ "Boxcar Yard", "North Rails" },
			{ "Seawall Salvage", "Rail Yard" },
			{ "Tallow Lots", "Switchyard" },
			{ "Pacific Scrap", "Rivet Row" },
			{ "Steel & Iron", "Machine Works" },
			{ "Cinder Row", "Truck Yard" },
			{ "Gantry Row", "Under P4" },
		},
	},
	{
		-- tools/build_kingsdale.luau: across Kingsdale Ave from The Flats, west to the river; the B6 ramp along its south edge
		Name = "Kingsdale", West = -6, North = -2, Box = { -926, -351, -420, 230 },
		Grid = {
			{ "Riverside Courts", "Sereno Lots", "Zanja Row", "Kingsdale Towers" },
			{ "Canal Row", "New Hope", "The Courts", "Crown Row" },
			{ "Odessa's Corner", "Uptown Row", "Kings Plaza", "Ash & Kingsdale" },
			{ "Zanja Bottoms", "Polvo Row", "Cerco Lots", "Under the Ramp" },
		},
	},
	{
		-- tools/build_jade.luau: south of Canyon Fwy, east of R7, the hills behind it
		Name = "Jade Row", West = 4, North = -9, Box = { 449, 1069, -1313, -890 },
		Grid = {
			{ "Jade Towers", "Jade Plaza", "Golden Row", "Pacific Square" },
			{ "Lotus & Jade", "Night Market", "Lotus Center", "Ginger Row" },
			{ "Hillside Courts", "Lantern Row", "Bamboo Lots", "Orchid Towers" },
		},
	},
	{
		-- tools/build_downtown.luau: north of Diablo Fwy (D1), west of River Fwy (R7)
		Name = "Downtown", West = -3, North = -9, Box = { -509, 369, -1312, -929 },
		Grid = {
			{ "Ledger Row", "Crown Plaza", "Mercantile", "Diablo Tower", "Hotel Row", "The Garage" },
			{ "Ledger Lofts", "Kessler Block", "City Hall", "Civic Plaza", "One Pacific", "Riverside" },
			{ "Artists Lofts", "The Row", "Bank Block", "Orpheus", "Diablo Motors", "Car Row" },
		},
	},
}

local function inside(d, position)
	local b = d.Box
	return position.X >= b[1] and position.X <= b[2] and position.Z >= b[3] and position.Z <= b[4]
end

-- Which district a position is in: "The Flats" or one of DISTRICTS.
function Hoods.district(position)
	for _, d in Hoods.DISTRICTS do
		if inside(d, position) then
			return d.Name
		end
	end
	return "The Flats"
end

-- Every block you can take, with its middle (x, z): The Flats first, then each district.
function Hoods.all()
	local list = {}
	for row, names in Hoods.GRID do
		for column, name in names do
			table.insert(list, { name = name, middle = Vector2.new((column - 1 + Hoods.WEST) * Hoods.SIZE, (row - 1 + Hoods.NORTH) * Hoods.SIZE), district = "The Flats" })
		end
	end
	for _, d in Hoods.DISTRICTS do
		for row, names in d.Grid do
			for column, name in names do
				table.insert(list, { name = name, middle = Vector2.new((column - 1 + d.West) * Hoods.SIZE, (row - 1 + d.North) * Hoods.SIZE), district = d.Name })
			end
		end
	end
	return list
end

function Hoods.at(position)
	for _, d in Hoods.DISTRICTS do
		if inside(d, position) then
			local column = math.clamp(math.floor(position.X / Hoods.SIZE + 0.5) + 1 - d.West, 1, #d.Grid[1])
			local row = math.clamp(math.floor(position.Z / Hoods.SIZE + 0.5) + 1 - d.North, 1, #d.Grid)
			return d.Grid[row][column]
		end
	end
	local column = math.clamp(math.floor(position.X / Hoods.SIZE + 0.5) + 1 - Hoods.WEST, 1, #Hoods.GRID[1])
	local row = math.clamp(math.floor(position.Z / Hoods.SIZE + 0.5) + 1 - Hoods.NORTH, 1, #Hoods.GRID)
	return Hoods.GRID[row][column]
end

return Hoods
