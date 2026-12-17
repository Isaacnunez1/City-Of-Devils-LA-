--[[
	Hoods: the neighborhood cut into blocks. One block = one hood you can take.
	The city is a grid of blocks, 140 studs apart: west to east, north to south.
]]

local Hoods = {}

Hoods.SIZE = 140
Hoods.GRID = {
	{ "Rust St", "Calle Ceniza", "Ash Alley" },
	{ "Ash St", "Flats Plaza", "Palmera Blvd" },
	{ "900 Flats Ave", "7th St", "7th & Diablo" },
}

function Hoods.at(position)
	local column = math.clamp(math.floor(position.X / Hoods.SIZE + 0.5) + 2, 1, 3)
	local row = math.clamp(math.floor(position.Z / Hoods.SIZE + 0.5) + 2, 1, 3)
	return Hoods.GRID[row][column]
end

return Hoods
