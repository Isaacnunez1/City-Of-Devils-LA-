--[[
	Motors: every vehicle you can own. Data only.
	  Price, Trunk (pounds it holds), Seats
	  Top = studs a second, Pull = how hard it takes off, Stop = how hard it brakes,
	  Back = top speed in reverse, Grip = how well it holds the road, Turn = wheel angle in degrees
	  Body = { mesh in CityAssets, height of its middle }, Wheel = { mesh, radius, half track, front z, back z, size of the mesh if not 1 }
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
		Tints = { rgb(176, 168, 154), rgb(96, 108, 124), rgb(98, 62, 54), rgb(82, 82, 84), rgb(232, 232, 226), rgb(48, 70, 124), rgb(176, 52, 50), rgb(64, 132, 132) }, -- (saved by number: new ones at the end)
	},
	Suv = {
		Name = "Halvorn Ridge", Plain = "SUV", Price = 4200, Trunk = 220, Seats = 4,
		Note = "Heavy. Takes curbs like they're not there.",
		Top = 70, Pull = 21, Stop = 46, Back = 19, Grip = 1.15, Turn = 32, Pitch = 0.94,
		Body = { "MotorSuv", 3.625 }, Wheel = { "MotorSuvWheel", 1.57, 2.95, -4.49, 4.12 },
		Low = { 7.4, 3, 13.8, 2.7, 0 }, Cabin = { 6.6, 3, 9.8, 5.7, 1.2 },
		Hatch = V(0, 3.6, 7.4), Door = V(-3.9, 3.4, -0.8), Lamp = V(2.6, 3.4, -7.1), Tail = V(2.9, 3.6, 7.1), Eye = 8, Far = 22,
		Tints = { rgb(150, 146, 138), rgb(70, 70, 74), rgb(92, 104, 90), rgb(112, 66, 56), rgb(232, 232, 226), rgb(72, 114, 178), rgb(52, 98, 70) },
	},
	Van = {
		Name = "Costera Hauler", Plain = "van", Price = 5200, Trunk = 480, Seats = 2,
		Note = "Nobody looks twice at a van.",
		Top = 60, Pull = 16, Stop = 40, Back = 17, Grip = 1.05, Turn = 33, Pitch = 0.86,
		Body = { "MotorVan", 4.09 }, Wheel = { "MotorVanWheel", 1.395, 3.06, -4.58, 4.19 },
		Low = { 7.6, 3.2, 13.8, 2.7, 0 }, Cabin = { 7, 3, 12, 5.8, 0.9 },
		Hatch = V(0, 3.8, 7.4), Door = V(-4.1, 3.6, -3.4), Lamp = V(2.8, 3, -7.1), Tail = V(3.2, 3.4, 7.1), Eye = 8.4, Far = 23,
		Tints = { rgb(186, 182, 172), rgb(126, 130, 134), rgb(150, 138, 110), rgb(92, 100, 112), rgb(48, 70, 124), rgb(112, 40, 52) },
	},
	Box = {
		Name = "Costera Box 14", Plain = "box truck", Price = 11000, Trunk = 1200, Seats = 2,
		Note = "You could move a whole house in this.",
		Top = 50, Pull = 11, Stop = 32, Back = 14, Grip = 0.98, Turn = 36, Pitch = 0.7, Heavy = true,
		Body = { "MotorBox", 5.75 }, Wheel = { "MotorBoxWheel", 1.5, 3.54, -4.97, 3.76 },
		Low = { 8.4, 3.6, 15.4, 3.1, 0 }, Cabin = { 8.4, 6.4, 11, 8.1, 2.2 },
		Hatch = V(0, 4, 8.2), Door = V(-4.5, 4, -5), Lamp = V(3.2, 3, -7.9), Tail = V(3.6, 2.6, 8), Eye = 12.4, Far = 29,
		-- the cargo box (Server.Cars): inside it, and where each drum stands, back row first. Body "<Body>Open" has no back panel
		Cargo = { Floor = 3.95, Roof = 11.35, Wide = 3.85, Front = -3.3, Back = 7.85, Across = { -2, 0, 2 }, Rows = { 6.85, 4.95, 3.05, 1.15 } },
		Tints = { rgb(182, 178, 168), rgb(140, 136, 124), rgb(112, 122, 134), rgb(152, 120, 92), Armored = rgb(62, 66, 64) }, -- Armored: never picked at random, only the cash truck (Server.Heists)
	},
	-- What everybody around here really drives. Not for sale: you take these (Server.Theft).
	Beater = {
		Name = "Tolva Sentero", Plain = "beater", Price = 900, Trunk = 120, Seats = 4,
		Note = "Older than you.",
		Top = 70, Pull = 21, Stop = 46, Back = 18, Grip = 1.12, Turn = 33, Pitch = 1.12,
		Body = { "Beater1", 2.45 }, Wheel = { "MotorSedanWheel", 1.28, 2.82, -4.2, 4.1, 1.16 },
		Low = { 6.3, 2.2, 13.2, 2.1, 0 }, Cabin = { 5.6, 1.9, 6.8, 3.9, 1 },
		Hatch = V(0, 3, 7), Door = V(-3.5, 2.8, -0.4), Lamp = V(2.4, 2.3, -6.8), Tail = V(2.4, 2.5, 6.8), Eye = 6, Far = 19,
		Tints = { rgb(176, 168, 154), rgb(96, 108, 124), rgb(98, 62, 54), rgb(70, 70, 72), rgb(94, 104, 84) },
	},
	Pickup = {
		Name = "Ranchero Bruto", Plain = "pickup", Price = 1700, Trunk = 260, Seats = 2,
		Note = "Smells like a job site.",
		Top = 68, Pull = 20, Stop = 44, Back = 18, Grip = 1.08, Turn = 32, Pitch = 0.92,
		Body = { "Pickup1", 3.1 }, Wheel = { "MotorSuvWheel", 1.41, 2.95, -4.34, 3.54, 0.9 },
		Low = { 6.6, 2.8, 13, 2.6, 0 }, Cabin = { 6.2, 2.4, 4.2, 5, -0.9 },
		Hatch = V(0, 3.6, 7.1), Door = V(-3.6, 3.2, -1), Lamp = V(2.5, 3.2, -6.8), Tail = V(2.8, 3.2, 6.7), Eye = 7.2, Far = 21,
		Tints = { rgb(188, 180, 166), rgb(104, 84, 68) },
	},
	Cruiser = { -- what the police drive (Server.Patrol)
		Name = "Halvorn Interceptor", Plain = "police car", Price = 3600, Trunk = 140, Seats = 4,
		Note = "Not yours.",
		Top = 88, Pull = 29, Stop = 58, Back = 21, Grip = 1.34, Turn = 34, Pitch = 1.02, Police = true,
		Body = { "Cruiser", 3.05 }, Wheel = { "MotorSedanWheel", 1.2, 2.82, -3.74, 4.15, 1.09 },
		Low = { 6.5, 2.3, 13, 2.2, 0 }, Cabin = { 5.6, 1.9, 6.6, 4.2, 0.6 },
		Hatch = V(0, 3, 6.9), Door = V(-3.6, 2.8, -0.6), Lamp = V(2.3, 2.5, -6.6), Tail = V(2.4, 2.8, 6.6), Eye = 6.4, Far = 19,
		Bar = V(0.95, 5.35, 1.85), -- the lights on the roof: how far out, how high, how far back
		Tints = { rgb(176, 170, 158) },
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
		Alarm = 0.75, PickAlarm = 0.2, Blare = 16, -- odds it goes off when you smash the window, when you pick the lock, and for how long
		PickBreaks = 0.2, -- odds the lockpick snaps in the lock
		Curb = { Wake = 45, Sleep = 130, Quiet = 20, Most = 40 }, -- the cars parked along the curbs: studs from you when one turns into a real car, how far everybody has to be (and for how many seconds) before it goes back to being parked scenery, and how many can be real at once
		Tracker = 150, Ping = 15, -- seconds until the tracker dies, and how often it tells somebody
		Street = 36, Every = 8, Stay = 1500, -- how many strangers' cars are parked around, seconds between new ones, and until one gets driven home
		Kinds = { "Beater", "Pickup", "Sedan", "Suv", "Van", "Box" },
		Mix = { Beater = 0.32, Pickup = 0.19, Sedan = 0.27, Suv = 0.13, Van = 0.07, Box = 0.02 },
		Pay = { Beater = { 110, 170 }, Pickup = { 190, 270 }, Sedan = { 220, 320 }, Suv = { 360, 500 }, Van = { 420, 600 } }, -- what Nando gives you
		Bent = 0.4, -- how much less for a car that's beat up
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
	Traffic = { -- the people driving around (Server.Traffic)
		Drivers = 14, -- how many are out at once
		Report = 24, -- losing this many studs a second against their car is worth calling the police over
		Cruise = { 23, 31 }, Turn = 12.5, Rush = 52, -- studs a second: normal, around a corner, when somebody's shooting
		Jack = { -- grabbing the door of a car somebody's driving (Server.Traffic, Server.Cars). Odds add up to 1.
			Armed = { { "Comply", 0.78 }, { "Floor", 0.14 }, { "Fight", 0.08 } }, -- a gun on them
			Bare = { { "Floor", 0.5 }, { "Lock", 0.22 }, { "Fight", 0.16 }, { "Give", 0.12 } }, -- just your hands
			Call = 0.35, -- odds somebody who gave it up calls it in once you're gone
			Door = 0.55, Hurt = 8, -- odds the door knocks you down when they floor it while you hang on, and how much it hurts
			Window = 5, -- seconds a player behind the wheel has to get out (gun) before they're pulled
			Struggle = 3, -- seconds a player behind the wheel has to drive off or shove you (no gun)
			Beg = { "Okay! Okay! It's yours!", "Please, I got kids!", "Don't shoot, man. Take it.", "Keys are in it! Just go!" },
			Curse = { "You're gonna regret this.", "Take it then. Coward.", "I know your face.", "Hope it breaks down on you." },
			Locked = { "Nope!", "Get away from my car!", "I'm calling the cops!" },
			Fight = { "You picked the wrong car!", "Oh, you want it? Come take it!", "Get your hands off me!" },
			LockedNote = "They locked the doors.",
			Called = "Somebody called it in. They gave the cops your car.",
		},
		Yell = { "Hey! What the hell!", "Alright, alright! Take it!", "Are you crazy?!", "My kid's school stuff is in there!", "Help! Somebody!" },
		Away = { "Get off my car!", "Not today!", "Uh uh. No." },
		Hit = { "My car! Look at my car!", "Are you blind?!", "You got insurance? Of course you don't.", "I just got that fixed!", "Hey! I got your plates!" },
		Gone = { "Where's my car?", "No. No no no. I parked it right here.", "Somebody took my car!" },
		Quit = { "Piece of junk.", "Forget it. I'm walking.", "It died again." },
	},
	Damage = { -- 0 = fine, 100 = it doesn't start (Server.Cars)
		From = 15, Each = 0.85, -- losing this many studs a second in an instant starts to count, and how much every one past it costs
		Bullet = 0.22, -- of what the same bullet does to a person
		Dent = 42, Smoke = 55, Weak = 50, -- when it looks crashed, when it smokes, when it starts losing power
		Hurts = 27, Body = 0.55, -- past this the people inside feel it
		Fire = 0.55, Burns = 95, -- odds it catches fire when it dies, and for how long
		Blow = { 50, 66 }, -- a burning car goes up after this many seconds (owner, Dec 18)
		Blast = { Reach = 26, Most = 95, Down = 0.35, Throw = 42, Cars = 45, Cover = 0.35 }, -- how far it hurts, the most it does right next to it, how close knocks you down, how hard, what it does to cars around it, and what's left behind a wall
		Fix = 0.22, Least = 25, -- of the price, for Ray to fix all of it, and the least he'll get up for
	},
	Patrol = { -- police cars (Server.Patrol)
		Roaming = 2, More = { 0, 1, 2, 3 }, -- always out there, and how many more come at each wanted level
		Chase = { 50, 55, 61, 67 }, Bump = { 4, 6, 8, 10 }, -- by wanted level: studs a second flat out, and how much faster than you when they're right behind you
		Reach = 95, Dark = 68, -- how far they see from the car
		Crew = 2, Away = 34, -- how many get out, and from how close
		Search = 3.5, Stop = 18, -- seconds to go through a trunk, and how close behind you have to be for somebody to pull over
		Dirty = 0.22, -- how many of the people you pull over have something in the trunk
		Pay = { Goods = 8, Gun = 40, Bust = 55 }, -- for what a player cop finds
		Clean = { "I told you. Groceries.", "Can I go now?", "My taxes pay for this.", "You could've just asked." },
		Dirt = { "That's not mine.", "I borrowed the car. I swear.", "Man. I knew it. I knew I should've walked." },
		Yes = { "What did I do?", "Officer. Evening.", "Was I speeding? I wasn't speeding.", "License is in the glovebox. Don't shoot." },
	},
	Mph = 0.78, -- studs a second to what the dash says
	PryTime = 8, -- seconds to get into somebody's trunk
	Hurts = 17, -- hitting somebody faster than this does damage
	Lalo = { -- the mechanic at Rust St Llantas (Server.Mechanic)
		Second = V(-256, 0.65, -121.2), -- the first bay, where the street's customers come and go (Server.Traffic): yours too when it's empty
		Every = { 70, 150 }, Stay = { 24, 45 }, -- seconds between two customers, and how long one's in there (only while somebody's around)
		Customer = { { "It's making that noise again.", "They're all making that noise." }, { "How long?", "Ten minutes. Maybe twenty." }, { "Can you look at the brakes?", "You been driving it like that?" }, { "Light came on.", "Which one? ...All of them. Okay." } },
		Bay = V(-256, 0.65, -140), Stand = V(-250.5, 0.65, -131.2), Front = 25, -- the middle of his bay, where he waits, how far out front of it still counts
		Seconds = 12, HalfPay = 0.5, HalfLeft = 38, -- how long it takes, and "just make it run": what share of the price, how beat up it stays
		Hello = { "Who'd you hit? Don't tell me.", "I've seen worse. Not today, but I have.", "You drive like my cousin. He walks now." },
		Pull = "Kill the engine, get out, come talk to me.",
		None = { "Bring it in. This door right here.", "I fix cars. You need a car for that.", "Pull it into the bay, then we talk." },
		Out = "Everybody out of it first. I'm not lifting you too.",
		Busy = "Let me finish this one.",
		Fire = "It's on fire! Get it away from my shop!",
		Fine = "Nothing wrong with that %s. Save your money.",
		Short = "It's $%d. Come back when you got it.",
		Start = { "Alright. Stand back, watch your eyes.", "Give me a minute. Don't touch the tools.", "Let me see what you did to it." },
		Done = { "There. Like it never happened.", "Good as new. Newer than new.", "All yours. Try the brakes this time." },
		Half = { "It runs. It's still ugly.", "That'll hold. Don't hit anything." },
	},
	Ray = {
		Hello = { "Everything on this lot runs. Today.", "No test drives. Last guy's still test driving.", "You want a warranty? Drive slower." },
		Sold = { "She's yours. Keys are in it.", "No refunds. I mean that.", "Title's clean. Cleaner than the seats." },
		How = "Price is on the board by each one. Cheapest is $%d. Pay right there, clean money, and it's on the street.",
		Short = "Come back when you got the money. All of it.",
		Dirty = "Title goes on paper, so the money's gotta be clean. Bank it first. I don't wanna know.",
		Full = "How many cars you need, man? Sell me one first.",
		First = "It's Ray, from the lot. You lose the car, text me. I find cars for a living.",
	},
}
