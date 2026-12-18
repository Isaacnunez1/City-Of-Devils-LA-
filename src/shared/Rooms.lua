--[[
	Rooms: the inside of every place you can rent. Both the server and your
	device use this, so the green/red preview always agrees with the server.
	Coordinates are studs from the middle of the floor. The front door is in the
	-Z wall. Blocks = floor you can't build on: { x, z, width, depth }.
]]

local Rooms = {}

Rooms.Sizes = {
	Studio = {
		Name = "Studio", Width = 24, Depth = 20, Height = 10, Power = 8, Rent = 60, DoorX = -8,
		Blocks = { { -8, -7.5, 5, 5 }, { 6, 8.5, 12, 3 }, { -9, 5.5, 6, 9 } },
	},
	House = {
		Name = "House", Width = 36, Depth = 28, Height = 10.5, Power = 16, Rent = 120, DoorX = -12,
		Blocks = { { -12, -11.5, 5, 5 }, { 11, 12.5, 12, 3 }, { -15, 9, 6, 10 }, { -16, -2, 4, 8 } },
	},
	Villa = { -- a house in Cresta Heights (HeightsBuilder): more room and power, rent to match, and the neighbours notice everything
		Name = "Villa", Width = 34, Depth = 26, Height = 10, Power = 28, Rent = 480, DoorX = 2,
		Blocks = { { 2, -11, 5, 4.4 } },
	},
	Warehouse = { -- a bay at the Rust St Warehouse: lots of floor and power, and everybody knows what it costs
		Name = "Warehouse bay", Width = 60, Depth = 44, Height = 16, Power = 40, Rent = 320, DoorX = -18,
		Blocks = { { -18, -18.5, 14, 7 }, { 24.5, 17, 11, 10 }, { -23.5, 17.5, 13, 9 }, { 28, -14, 4, 12 } },
	},
}

-- Floor space after turning (r = quarter turns).
function Rooms.footprint(def, r)
	if r % 2 == 1 then
		return def.D, def.W
	end
	return def.W, def.D
end

local function overlaps(x, z, w, d, x2, z2, w2, d2)
	return math.abs(x - x2) < (w + w2) / 2 - 0.01 and math.abs(z - z2) < (d + d2) / 2 - 0.01
end

-- others = list of { X, Z, W, D } already standing in the room
function Rooms.fits(size, x, z, w, d, others)
	if math.abs(x) + w / 2 > size.Width / 2 + 0.01 or math.abs(z) + d / 2 > size.Depth / 2 + 0.01 then
		return false
	end
	for _, b in size.Blocks do
		if overlaps(x, z, w, d, b[1], b[2], b[3], b[4]) then
			return false
		end
	end
	for _, o in others do
		if overlaps(x, z, w, d, o.X, o.Z, o.W, o.D) then
			return false
		end
	end
	return true
end

-- Snaps so the edges of a machine always land on whole studs.
function Rooms.snap(value, width)
	local half = width % 2 == 1 and 0.5 or 0
	return math.floor(value - half + 0.5) + half
end

return Rooms
