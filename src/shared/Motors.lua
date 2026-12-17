--[[
	Motors: every vehicle you can own. Data only.
	  Price, Trunk (pounds it holds), Seats
	  Top = studs a second, Pull = how hard it takes off, Stop = how hard it brakes,
	  Back = top speed in reverse, Grip = how well it holds the road, Turn = wheel angle in degrees
	  Body = { mesh in CityAssets, height of its middle }, Wheel = { mesh, radius, half track, front z, back z }
	  Low and Cabin = the two solid boxes: { width, height, length, middle y, middle z }
	  Places: positions on the car, in studs from the ground under its middle. The front is -Z.
	Names are made up. No real brands.
]]

local V, rgb = Vector3.new, Color3.fromRGB

local Motors = {
	Sedan = {
		Name = "Halvorn Merit", Plain = "sedan", Price = 1800, Trunk = 120, Seats = 4,
		Note = "Runs. Mostly.",
		Top = 78, Pull = 25, Stop = 52, Back = 20, Grip = 1.25, Turn = 33, Pitch = 1.06,
		Body = { "MotorSedan", 3.02 }, Wheel = { "MotorSedanWheel", 1.1, 2.69, -4.22, 4.32 },
		Low = { 6.7, 2.3, 13.2, 2.15, 0 }, Cabin = { 5.8, 1.9, 7.4, 4.2, 0.8 },
		Hatch = V(0, 3, 7), Door = V(-3.6, 2.8, -0.6), Lamp = V(2.3, 2.4, -6.8), Tail = V(2.4, 2.8, 6.8), Eye = 6.2, Far = 19,
		Tints = { rgb(176, 168, 154), rgb(96, 108, 124), rgb(98, 62, 54), rgb(82, 82, 84) },
	},
	Suv = {
		Name = "Halvorn Ridge", Plain = "SUV", Price = 4200, Trunk = 220, Seats = 4,
		Note = "Heavy. Takes curbs like they're not there.",
		Top = 70, Pull = 21, Stop = 46, Back = 19, Grip = 1.15, Turn = 32, Pitch = 0.94,
		Body = { "MotorSuv", 3.625 }, Wheel = { "MotorSuvWheel", 1.57, 2.95, -4.49, 4.12 },
		Low = { 7.4, 3, 13.8, 2.7, 0 }, Cabin = { 6.6, 3, 9.8, 5.7, 1.2 },
		Hatch = V(0, 3.6, 7.4), Door = V(-3.9, 3.4, -0.8), Lamp = V(2.6, 3.4, -7.1), Tail = V(2.9, 3.6, 7.1), Eye = 8, Far = 22,
		Tints = { rgb(150, 146, 138), rgb(70, 70, 74), rgb(92, 104, 90), rgb(112, 66, 56) },
	},
	Van = {
		Name = "Costera Hauler", Plain = "van", Price = 5200, Trunk = 480, Seats = 2,
		Note = "Nobody looks twice at a van.",
		Top = 60, Pull = 16, Stop = 40, Back = 17, Grip = 1.05, Turn = 33, Pitch = 0.86,
		Body = { "MotorVan", 4.09 }, Wheel = { "MotorVanWheel", 1.395, 3.06, -4.58, 4.19 },
		Low = { 7.6, 3.2, 13.8, 2.7, 0 }, Cabin = { 7, 3, 12, 5.8, 0.9 },
		Hatch = V(0, 3.8, 7.4), Door = V(-4.1, 3.6, -3.4), Lamp = V(2.8, 3, -7.1), Tail = V(3.2, 3.4, 7.1), Eye = 8.4, Far = 23,
		Tints = { rgb(186, 182, 172), rgb(126, 130, 134), rgb(150, 138, 110), rgb(92, 100, 112) },
	},
	Box = {
		Name = "Costera Box 14", Plain = "box truck", Price = 11000, Trunk = 1200, Seats = 2,
		Note = "You could move a whole house in this.",
		Top = 50, Pull = 11, Stop = 32, Back = 14, Grip = 0.98, Turn = 36, Pitch = 0.7, Heavy = true,
		Body = { "MotorBox", 5.75 }, Wheel = { "MotorBoxWheel", 1.5, 3.54, -4.97, 3.76 },
		Low = { 8.4, 3.6, 15.4, 3.1, 0 }, Cabin = { 8.4, 6.4, 11, 8.1, 2.2 },
		Hatch = V(0, 4, 8.2), Door = V(-4.5, 4, -5), Lamp = V(3.2, 3, -7.9), Tail = V(3.6, 2.6, 8), Eye = 12.4, Far = 29,
		Tints = { rgb(182, 178, 168), rgb(140, 136, 124), rgb(112, 122, 134), rgb(152, 120, 92) },
	},
}

return {
	Kinds = Motors,
	Order = { "Sedan", "Suv", "Van", "Box" }, -- on the lot
	Most = 4, -- how many you can own
	Tow = 60, -- what Ray wants to bring it to you
	SellBack = 0.5, -- of the price
	Scrap = 0.25, -- of the price, after somebody stripped it
	Rebuild = 0.25, -- of the price, for Ray to put a stripped one back together
	Boost = { Can = 10, Tank = 30, Least = 0.2, Most = 0.42, Pull = 2.2 }, -- seconds a can gives you, how much the tank holds, how much faster (86 to 120 octane), and the push
	Hot = { -- stealing them (Server.Theft)
		Jimmy = 5, Wire = 4, -- seconds to get in, and to start it
		Alarm = 0.45, Blare = 16, -- odds it goes off, and for how long
		Tracker = 150, Ping = 15, -- seconds until the tracker dies, and how often it tells somebody
		Street = 5, Every = 25, Stay = 900, -- how many strangers' cars are parked around, seconds between new ones, and until one gets driven home
		Mix = { Sedan = 0.55, Suv = 0.25, Van = 0.2 },
		Pay = { Sedan = { 220, 320 }, Suv = { 360, 500 }, Van = { 420, 600 } }, -- what Nando gives you
		Cold = 0.65, Order = 1.5, Turf = 1.15, -- once the tracker's dead every cop has the plates / the kind he's looking for / your organization runs his block
		Strip = 11, Shell = 45, -- seconds to take it apart, and until what's left gets hauled away
		Nando = {
			Hello = { "You never saw me. Good. What'd you bring?", "Keep your voice down. Cops sleep two blocks over.", "If it's got wheels, I got a price." },
			None = { "I don't see a car.", "Come back with something. On wheels.", "You want to talk, call your mother. Bring me a car." },
			Own = "That one's yours. I don't do insurance jobs.",
			Busy = "One at a time. Give me a minute.",
			Out = "Get everybody out of it first.",
			Start = { "Alright. Stand back.", "Watch your feet.", "Two minutes and it was never here." },
			Done = { "It was never here. Neither were you.", "Pleasure. Walk, don't run.", "Good parts. Bring me another one." },
			First = "Rust St, by the containers. You find a car that needs a new home, you bring it to me.",
		},
	},
	Mph = 0.78, -- studs a second to what the dash says
	PryTime = 8, -- seconds to get into somebody's trunk
	Hurts = 17, -- hitting somebody faster than this does damage
	Ray = {
		Hello = { "Everything on this lot runs. Today.", "No test drives. Last guy's still test driving.", "You want a warranty? Drive slower." },
		Sold = { "She's yours. Keys are in it.", "No refunds. I mean that.", "Title's clean. Cleaner than the seats." },
		Short = "Come back when you got the money. All of it.",
		Full = "How many cars you need, man? Sell me one first.",
		First = "It's Ray, from the lot. You lose the car, text me. I find cars for a living.",
	},
}
