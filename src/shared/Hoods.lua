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

function Hoods.at(position)
	local column = math.clamp(math.floor(position.X / Hoods.SIZE + 0.5) + 1 - Hoods.WEST, 1, #Hoods.GRID[1])
	local row = math.clamp(math.floor(position.Z / Hoods.SIZE + 0.5) + 1 - Hoods.NORTH, 1, #Hoods.GRID)
	return Hoods.GRID[row][column]
end

return Hoods
