--[[
	Atlas: what the Maps app draws over the satellite picture (DESIGN.md 12b item 6).
	The picture is 16 straight-down Studio shots stitched into six 1024 px tiles (tools/art/sat/stitch.js):
	one pixel = Sat.Scale studs, the top-left corner is Sat.Origin (x, z). Shoot it again after the city changes.
	Places with a Secret key only show to a player who knows them (Server.Atlas decides).
]]

local Atlas = {}

Atlas.Sat = {
	Origin = Vector2.new(-1510, -1423),
	Scale = 1.1,
	Tile = 1024,
	Ids = { -- [column][row], west to east, north to south
		{ "rbxassetid://100287902456824", "rbxassetid://76022284306085" },
		{ "rbxassetid://138411362352203", "rbxassetid://131128654207704" },
		{ "rbxassetid://87466115792895", "rbxassetid://129117790252044" },
	},
}

-- District names, big and faint when zoomed out (the same places the green street signs point to).
Atlas.Districts = {
	{ "THE FLATS", 0, 0 },
	{ "DOWNTOWN", -70, -1120 },
	{ "BARRIO CENIZA", 770, -175 },
	{ "KINGSDALE", -640, -95 },
	{ "JADE ROW", 760, -1100 },
	{ "INDUSTRIAL BELT", -1210, -880 },
	{ "PORT DIABLO", -1230, 250 },
	{ "LA LÍNEA", 910, 210 },
	{ "CRESTA HEIGHTS", -560, -740 },
	{ "THE HILLS", 250, -560 },
	{ "LAS LOMAS OIL FIELD", 905, -640 },
	{ "METRO DIVISION 9", -740, -1310 },
	{ "ARROYO FIELD", -820, -1060 },
	{ "POLICE IMPOUND", -640, -1060 },
	{ "RAMOS SALVAGE", 1135, -50 },
	{ "SELF STORAGE", 1130, -260 },
	{ "TRUCK YARD", 1125, -1100 },
	{ "DESERT", 1500, -300 },
}

-- Street names: { name, x1, z1, x2, z2 } (straight lines). The same names the addresses use.
Atlas.Streets = {
	-- north and south
	{ "Kingsdale Ave", -350, -1330, -350, 345 }, { "Rust St", -210, -1330, -210, 345 }, { "Flats Ave", -70, -1330, -70, 345 },
	{ "Diablo Ave", 70, -1330, 70, 345 }, { "Palmera Blvd", 210, -1330, 210, 345 }, { "Ledger St", -490, -1330, -490, -929 },
	{ "Riverside Dr", 350, -1330, 350, -929 },
	{ "Zanja St", -910, -400, -910, 240 }, { "Polvo St", -770, -400, -770, 505 }, { "Cerco Ave", -630, -400, -630, 505 }, { "Alambre St", -490, -400, -490, 505 },
	{ "Mesquite Ave", 490, -400, 490, 480 }, { "Agave St", 630, -400, 630, 480 }, { "Ocotillo St", 770, -400, 770, 480 }, { "Yucca Ave", 910, -400, 910, 480 },
	{ "Sotol St", 1050, -400, 1050, 480 }, { "Creosote Ave", 1190, 40, 1190, 480 }, { "Nopal St", 1330, 40, 1330, 480 },
	{ "Lotus St", 490, -1340, 490, -890 }, { "Pearl Ave", 630, -1340, 630, -890 }, { "Bamboo St", 770, -1340, 770, -890 }, { "Orchid Ave", 910, -1340, 910, -890 },
	{ "Ginger St", 1050, -1340, 1050, -890 },
	{ "Seawall Rd", -1330, -1375, -1330, -392 }, { "Foundry Ave", -1190, -1375, -1190, -392 }, { "Channel Rd", -1058, -1375, -1058, -392 },
	-- east and west
	{ "Sereno St", -930, -354, 480, -354 }, { "Calle Ceniza", -930, -210, 1070, -210 }, { "Ash St", -930, -70, 480, -70 },
	{ "Calle San Miguel", 470, -70, 1070, -70 }, { "7th St", -930, 70, 480, 70 }, { "Mission Rd", -930, 210, 480, 210 },
	{ "Frontera St", -930, 350, 1360, 350 }, { "Dos Rios Rd", 470, 70, 1360, 70 }, { "Garita St", 470, 210, 1360, 210 }, { "Hwy 66", 470, 468, 1360, 468 },
	{ "Jade Row", 440, -1190, 1070, -1190 }, { "Lantern St", 440, -1050, 1070, -1050 }, { "Hill St", 440, -910, 1070, -910 },
	{ "Summit St", -509, -1330, 369, -1330 }, { "Mercantile St", -509, -1190, 369, -1190 }, { "Civic Blvd", -509, -1050, 369, -1050 },
	{ "Smelter St", -1372, -1330, -1047, -1330 }, { "Boxcar St", -1372, -1190, -1047, -1190 }, { "Tallow St", -1372, -1050, -1047, -1050 },
	{ "Rivet St", -1372, -770, -1047, -770 }, { "Cinder St", -1372, -630, -1047, -630 }, { "Gantry St", -1372, -490, -1047, -490 },
	-- freeways
	{ "Mirador Dr", -480, -693, -850, -682 }, { "Encanto Dr", -850, -790, -520, -798 }, { "Cresta Rd", -440, -694, 250, -742 }, { "Lomas Rd", 1050, -880, 1050, -380 }, { "Depot St", -540, -1190, -900, -1190 },
	{ "R7 River Fwy", 420, -900, 420, 330 }, { "B6 Border Fwy", -380, 280, 470, 280 }, { "D1 Diablo Fwy", -1040, -910, 380, -910 },
}

-- Places you can use. { name, icon, x, z, what it is, secret key or nil }.
-- Shops (workspace.Shops), ATMs (tag ATM) and job bosses (tag JobBoss) are added by Server.Atlas.
Atlas.Places = {
	{ "Ray's Autos", "car", 13, 30, "Cars for sale" },
	{ "Paquetería", "box", 31, 52, "Beto: packages, cash for running them" },
	{ "Nando's Tires", "gear", -107, -118, "Chop shop out back. He buys hot cars" },
	{ "Lalo's Garage", "gear", -240, -140, "Car repair. Drive into the open bay. He's hiring too" },
	{ "Rust St Warehouse", "lock", -181, -95, "Warehouse units for rent" },
	{ "Chuy", "gear", 150, 150, "Gear, in the warehouse behind Diablo Freight. Knock on the steel door, or drive up to the gate on Mission Rd" },
	{ "Police substation", "badge", -153, -175, "Flats substation" },
	{ "First Diablo Bank", "bank", -75, -952, "The bank" },
	{ "County General ER", "heart", 140, -1156, "Emergency room" },
	{ "Cresta Heights gate", "badge", 358, -430, "Halcón Security. Residents and guests only" },
	{ "Diablo Point", "star", -462, -690, "The lookout over the whole city" },
	{ "Check Cashing", "diamond", 273, 38, "Silvio. Coins, bought and sold" },
	{ "Night Market", "food", 700, -1150, "Food stalls" },
	{ "Yard sale", "house", 356, -106, "Furniture for your place" },
	{ "Terminal 4", "box", -1255, 349, "Ozzie buys drums of Redline" },
	{ "Desert Rose Motel", "house", 1590, -140, "Out in the desert" },
	{ "Fausto", "pin", 821, 700, "The alley in La Línea", "Fausto" },
	{ "El Pozo", "pin", 1640, 712, "Chato, for the truck runs", "Chato" },
	{ "Pier 9", "pin", -1330, 140, "Teo, at night", "Teo" },
	{ "Hollis", "gun", 1484, -757, "Cases of iron, out at the camp", "Hollis" },
}

Atlas.Food = { "Donut", "Taco", "Soul Food", "Carnicer", "Panader", "Dumpling", "Boba", "Market", "Mart", "Mercado" }

return Atlas
