--[[
	Items: definitions of everything a player can carry.
	  Weapon  = saved with its own ammo count (how it looks and moves is in Weapons). It weighs something too
	  Good    = stacks in your pockets (Weight = how much of your carry limit it uses)
	  Machine = carried as a crate, then set up in your place (W x D = floor space)
	Things with an octane rating (pods, resin, cans) only stack with the same octane.
]]

local Items = {
	Pistol = {
		Kind = "Weapon",
		Name = "Block 9",
		Duty = "Duty Pistol", -- what it's called on a cop's belt
		Weight = 2,
		Note = "Twelve rounds. Does what it's told",
		Price = 250,
		StartAmmo = 12,
		MaxAmmo = 60,
		AmmoPrice = 30,
		AmmoPerBuy = 12,
		Damage = 34, -- body
		HeadDamage = 100,
		LimbDamage = 19,
		Falloff = { 90, 260, 0.6 }, -- full damage up to here, weakest from there, how weak
		Range = 400,
		Cooldown = 0.13, -- as fast as you can pull the trigger
		Mag = 12,
	},
	Knife = { -- quiet: nobody calls it in unless they saw it
		Kind = "Weapon",
		Name = "Knife",
		Weight = 0.5,
		Note = "Quiet. You have to get close",
		Price = 40,
		StartAmmo = 1,
		MaxAmmo = 1,
		AmmoPrice = 0,
		AmmoPerBuy = 0,
		Melee = true,
		Damage = 35,
		HeadDamage = 35,
		LimbDamage = 35,
		Range = 5, -- studs from your eyes
		Wide = 0.62, -- how far off the middle still counts (1 = dead centre)
		Strike = 0.17, -- seconds into the swing that it lands
		Cooldown = 0.95,
		Mag = 1,
	},
	Shank = { -- a toothbrush ground to a point in a County cell (Server.Hustle); never sold
		Kind = "Weapon",
		Name = "Shank",
		Weight = 0.1,
		Note = "A toothbrush with a point on it. If they find it, that's more time",
		Price = 0,
		StartAmmo = 1,
		MaxAmmo = 1,
		AmmoPrice = 0,
		AmmoPerBuy = 0,
		Melee = true,
		Damage = 24,
		HeadDamage = 24,
		LimbDamage = 24,
		Range = 4.2,
		Wide = 0.62,
		Strike = 0.15,
		Cooldown = 0.8,
		Mag = 1,
	},
	Deuce = {
		Kind = "Weapon",
		Name = "Lil' Deuce",
		Weight = 1,
		Note = "Fits in a sock. Barely counts",
		Price = 120,
		StartAmmo = 7,
		MaxAmmo = 42,
		AmmoPrice = 15,
		AmmoPerBuy = 14,
		Damage = 21,
		HeadDamage = 60,
		LimbDamage = 13,
		Falloff = { 35, 120, 0.45 },
		Range = 220,
		Cooldown = 0.15,
		Mag = 7,
	},
	Sevens = {
		Kind = "Weapon",
		Name = "Sevens",
		Weight = 2.5,
		Note = "Twenty rounds and it hardly moves",
		Price = 2200,
		StartAmmo = 20,
		MaxAmmo = 80,
		AmmoPrice = 60,
		AmmoPerBuy = 20,
		Damage = 37,
		HeadDamage = 112,
		LimbDamage = 21,
		Falloff = { 130, 340, 0.7 },
		Range = 500,
		Cooldown = 0.12,
		Mag = 20,
	},
	Chopper = {
		Kind = "Weapon",
		Name = "Chopper",
		Weight = 7,
		Note = "No stock. Loud enough for everybody",
		Price = 4200,
		StartAmmo = 30,
		MaxAmmo = 90,
		AmmoPrice = 85,
		AmmoPerBuy = 30,
		Damage = 36,
		HeadDamage = 100,
		LimbDamage = 23,
		Falloff = { 60, 200, 0.5 },
		Range = 420,
		Cooldown = 0.1,
		Mag = 30,
	},
	K47 = {
		Kind = "Weapon",
		Name = "K-47",
		Weight = 10,
		Note = "The last one you'll ever need to buy",
		Price = 8500,
		StartAmmo = 30,
		MaxAmmo = 120,
		AmmoPrice = 110,
		AmmoPerBuy = 30,
		Damage = 43,
		HeadDamage = 130,
		LimbDamage = 27,
		Falloff = { 180, 450, 0.72 },
		Range = 650,
		Cooldown = 0.108,
		Mag = 30,
	},
	Revolver = {
		Kind = "Weapon",
		Name = "Six-Shot",
		Weight = 3,
		Note = "Six big ones. Slow, loud, accurate",
		Price = 480,
		StartAmmo = 12,
		MaxAmmo = 36,
		AmmoPrice = 45,
		AmmoPerBuy = 12,
		Damage = 56,
		HeadDamage = 130,
		LimbDamage = 32,
		Falloff = { 110, 300, 0.65 },
		Range = 450,
		Cooldown = 0.36,
		Mag = 6,
	},
	Rifle = { -- nobody sells it: the raid team carries it, so you take it off one of them
		Kind = "Weapon",
		Name = "Patrol Rifle",
		Weight = 9,
		Price = 2600,
		StartAmmo = 30,
		MaxAmmo = 90,
		AmmoPrice = 90,
		AmmoPerBuy = 30,
		Damage = 38,
		HeadDamage = 110,
		LimbDamage = 24,
		Falloff = { 160, 420, 0.7 },
		Range = 600,
		Cooldown = 0.09,
		Mag = 30,
	},
	Taser = { -- police only. It doesn't hurt anybody, it just puts them on the ground
		Kind = "Weapon",
		Name = "Duty Taser",
		Duty = "Duty Taser",
		Weight = 1,
		Price = 0,
		StartAmmo = 4,
		MaxAmmo = 4,
		AmmoPrice = 0,
		AmmoPerBuy = 4,
		Stun = 3.4, -- seconds
		Damage = 0,
		HeadDamage = 0,
		LimbDamage = 0,
		Falloff = { 20, 30, 1 },
		Range = 24,
		Cooldown = 0.6,
		Mag = 1,
	},
	Shotgun = {
		Kind = "Weapon",
		Name = "Pump 12",
		Weight = 8,
		Note = "Clears a hallway. Useless across the street",
		Price = 900,
		StartAmmo = 10,
		MaxAmmo = 30,
		AmmoPrice = 50,
		AmmoPerBuy = 10,
		Pellets = 8,
		Choke = 1.7, -- how far the pellets open up, in degrees
		Damage = 13, -- each pellet
		HeadDamage = 22,
		LimbDamage = 8,
		Falloff = { 30, 110, 0.3 },
		Range = 220,
		Cooldown = 0.78,
		Mag = 5,
	},
	SMG = {
		Kind = "Weapon",
		Name = "Buzzer",
		Weight = 6,
		Note = "Hold it down and hope",
		Price = 1600,
		StartAmmo = 30,
		MaxAmmo = 120,
		AmmoPrice = 70,
		AmmoPerBuy = 30,
		Damage = 19,
		HeadDamage = 42,
		LimbDamage = 11,
		Falloff = { 45, 150, 0.5 },
		Range = 300,
		Cooldown = 0.078,
		Mag = 30,
	},

	-- Supplies
	Seeds = { Kind = "Good", Name = "Thorn seeds", Price = 12, Weight = 0.2, Note = "One plant each" },
	Soil = { Kind = "Good", Name = "Potting soil", Price = 10, Weight = 3, Octane = 0, Note = "Good for 3 harvests" },
	RichSoil = { Kind = "Good", Name = "Black compost", Price = 28, Weight = 3, Octane = 6, Note = "Good for 3 harvests, better octane" },
	EmptyCan = { Kind = "Good", Name = "Empty can", Price = 3, Weight = 0.4, Note = "For the canning bench", Shelf = 60 },
	EmptyDrum = { Kind = "Good", Name = "Empty drum", Price = 40, Weight = 9, Note = "55 gallons. For the drum filler" },

	-- Shoes for the wire. Line = how many people wait, Every = seconds between them,
	-- Pay = for a 90 octane can, Want = cans each, Octane = the least they'll take
	Shoes1 = { Kind = "Good", Name = "Beat-up high-tops", Price = 40, Weight = 1, Note = "Hang them up to open a corner", Shoes = { Line = 2, Every = { 16, 28 }, Pay = 46, Want = { 1, 2 }, Octane = 0 } },
	Shoes2 = { Kind = "Good", Name = "Fresh white lows", Price = 180, Weight = 1, Note = "More people. They want 88 octane", Shoes = { Line = 3, Every = { 11, 20 }, Pay = 54, Want = { 1, 3 }, Octane = 88 } },
	Shoes3 = { Kind = "Good", Name = "Designer high-tops", Price = 650, Weight = 1, Note = "People with money. 94 octane", Shoes = { Line = 4, Every = { 8, 15 }, Pay = 64, Want = { 2, 5 }, Octane = 94 } },

	-- From the shops. Use: Heal = health back over Seconds, Breath = wind back,
	-- Wired = seconds of running without getting tired as fast. Look = what's in your hand
	Water = { Kind = "Good", Name = "Water", Price = 1, Weight = 0.5, Note = "For the thirst", Use = { Verb = "Drink", Water = 80, Heal = 4, Seconds = 4, Breath = 0.6 }, Look = { "Bottle", Color3.fromRGB(150, 180, 196) } },
	Soda = { Kind = "Good", Name = "Soda", Price = 2, Weight = 0.5, Note = "Cold", Use = { Verb = "Drink", Water = 50, Heal = 6, Seconds = 5, Breath = 0.4 }, Look = { "Can", Color3.fromRGB(52, 92, 120) } },
	EnergyDrink = { Kind = "Good", Name = "Energy drink", Price = 5, Weight = 0.5, Note = "Run longer for two minutes", Use = { Verb = "Drink", Water = 40, Heal = 2, Seconds = 2, Breath = 1, Wired = 120 }, Look = { "Can", Color3.fromRGB(60, 110, 62) } },
	Coffee = { Kind = "Good", Name = "Coffee", Price = 2, Weight = 0.4, Note = "Run longer for a minute", Use = { Verb = "Drink", Water = 40, Heal = 4, Seconds = 4, Breath = 0.5, Wired = 60 }, Look = { "Cup", Color3.fromRGB(214, 206, 190) } },
	Soup = { Kind = "Good", Name = "Soup", Price = 1, Weight = 0.15, Note = "Instant noodles. Inside, it's money", Use = { Verb = "Eat", Food = 35, Heal = 8, Seconds = 6 }, Look = { "Packet", Color3.fromRGB(176, 54, 42) } }, -- the commissary (Server.Jail)
	Toothbrush = { Kind = "Good", Name = "Toothbrush", Price = 1, Weight = 0.05, Note = "Hard plastic. Ground down on a cell floor, it's something else", Use = { Verb = "Sharpen", Keep = "Shank", Pockets = true }, Look = { "Brush", Color3.fromRGB(64, 96, 128) } }, -- the commissary; Server.Hustle grinds it into a Shank
	Stamps = { Kind = "Good", Name = "Stamps", Price = 1, Weight = 0.02, Note = "A book of stamps. For letters, and for paying people inside", Look = { "Parcel", Color3.fromRGB(196, 186, 150) } },
	Chips = { Kind = "Good", Name = "Chips", Price = 2, Weight = 0.2, Note = "Little bit of health", Use = { Verb = "Eat", Food = 30, Heal = 10, Seconds = 6 }, Look = { "Packet", Color3.fromRGB(176, 92, 40) } },
	Cookies = { Kind = "Good", Name = "Cookies", Price = 3, Weight = 0.2, Note = "Little bit of health", Use = { Verb = "Eat", Food = 30, Heal = 12, Seconds = 6 }, Look = { "Packet", Color3.fromRGB(70, 60, 120) } },
	Donut = { Kind = "Good", Name = "Donut", Price = 2, Weight = 0.2, Note = "Fresh this morning. Maybe", Use = { Verb = "Eat", Food = 30, Heal = 12, Seconds = 5 }, Look = { "Round", Color3.fromRGB(176, 124, 72) } },
	Bolillo = { Kind = "Good", Name = "Bolillo", Price = 1, Weight = 0.2, Note = "Still warm", Use = { Verb = "Eat", Food = 30, Heal = 10, Seconds = 6 }, Look = { "Round", Color3.fromRGB(190, 146, 92) } },
	Concha = { Kind = "Good", Name = "Concha", Price = 3, Weight = 0.2, Note = "Sweet bread", Use = { Verb = "Eat", Food = 35, Heal = 15, Seconds = 6 }, Look = { "Round", Color3.fromRGB(206, 150, 138) } },
	HotDog = { Kind = "Good", Name = "Hot dog", Price = 4, Weight = 0.4, Note = "Real food", Use = { Verb = "Eat", Food = 55, Heal = 22, Seconds = 8 }, Look = { "Roll", Color3.fromRGB(184, 128, 76) } },
	Torta = { Kind = "Good", Name = "Torta", Price = 8, Weight = 0.6, Note = "A whole meal", Use = { Verb = "Eat", Food = 90, Heal = 40, Seconds = 12 }, Look = { "Roll", Color3.fromRGB(196, 150, 94) } },
	Taco = { Kind = "Good", Name = "Taco", Price = 3, Weight = 0.3, Note = "Two tortillas. Salsa's on the counter", Use = { Verb = "Eat", Food = 45, Heal = 18, Seconds = 6 }, Look = { "Round", Color3.fromRGB(206, 166, 96) } },
	Burrito = { Kind = "Good", Name = "Burrito", Price = 9, Weight = 0.7, Note = "Heavy. You won't need dinner", Use = { Verb = "Eat", Food = 100, Heal = 45, Seconds = 12 }, Look = { "Roll", Color3.fromRGB(200, 196, 188) } },
	Horchata = { Kind = "Good", Name = "Horchata", Price = 3, Weight = 0.5, Note = "Cinnamon and ice", Use = { Verb = "Drink", Food = 12, Water = 60, Heal = 8, Seconds = 5, Breath = 0.6 }, Look = { "Cup", Color3.fromRGB(214, 200, 172) } },
	FruitCup = { Kind = "Good", Name = "Fruit cup", Price = 5, Weight = 0.4, Note = "Mango, melon, lime and chile", Use = { Verb = "Eat", Food = 40, Water = 40, Heal = 24, Seconds = 8, Breath = 0.4 }, Look = { "Cup", Color3.fromRGB(206, 128, 60) } },
	Plate = { Kind = "Good", Name = "Chicken plate", Price = 11, Weight = 0.8, Note = "Fried chicken, greens, mac and cheese, cornbread", Use = { Verb = "Eat", Food = 100, Heal = 50, Seconds = 14 }, Look = { "Parcel", Color3.fromRGB(232, 228, 218) } },
	BoxDeuce = { Kind = "Good", Name = "Lil' Deuce, boxed", Price = 0, Weight = 1.5, Gun = "Deuce", Note = "New in the box, no papers. Somebody in the city wants it", Use = { Verb = "Unbox", Keep = "Gun", Pockets = true }, Look = { "Parcel", Color3.fromRGB(46, 46, 44) } }, -- from Hollis (Server.GunRun)
	BoxPistol = { Kind = "Good", Name = "Block 9, boxed", Price = 0, Weight = 2.5, Gun = "Pistol", Note = "New in the box, no papers. Somebody in the city wants it", Use = { Verb = "Unbox", Keep = "Gun", Pockets = true }, Look = { "Parcel", Color3.fromRGB(46, 46, 44) } }, -- from Hollis (Server.GunRun)
	BoxRevolver = { Kind = "Good", Name = "Six-Shot, boxed", Price = 0, Weight = 3.5, Gun = "Revolver", Note = "New in the box, no papers. Somebody in the city wants it", Use = { Verb = "Unbox", Keep = "Gun", Pockets = true }, Look = { "Parcel", Color3.fromRGB(46, 46, 44) } }, -- from Hollis (Server.GunRun)
	BoxShotgun = { Kind = "Good", Name = "Pump 12, boxed", Price = 0, Weight = 8, Gun = "Shotgun", Note = "New in the box, no papers. Somebody in the city wants it", Use = { Verb = "Unbox", Keep = "Gun", Pockets = true }, Look = { "Parcel", Color3.fromRGB(46, 46, 44) } }, -- from Hollis (Server.GunRun)
	Package = { Kind = "Good", Name = "Taped-up package", Price = 0, Weight = 2, Note = "Not yours. Don't open it. Don't lose it", Look = { "Parcel", Color3.fromRGB(122, 100, 72) } }, -- a gig (Server.Gigs)
	Crate = { Kind = "Good", Name = "Crate of electronics", Price = 0, Weight = 10, Note = "Off a ship, no papers. Nando on Rust St moves these", Look = { "Parcel", Color3.fromRGB(150, 118, 78) } }, -- from the port container (Server.Heists)
	Wings = { Kind = "Good", Name = "Wings", Price = 7, Weight = 0.5, Note = "Six, lemon pepper", Use = { Verb = "Eat", Food = 65, Heal = 26, Seconds = 9 }, Look = { "Parcel", Color3.fromRGB(196, 132, 70) } },
	SweetTea = { Kind = "Good", Name = "Sweet tea", Price = 2, Weight = 0.5, Note = "More sugar than tea", Use = { Verb = "Drink", Food = 8, Water = 60, Heal = 6, Seconds = 5, Breath = 0.6 }, Look = { "Cup", Color3.fromRGB(150, 86, 40) } },
	Dumplings = { Kind = "Good", Name = "Dumplings", Price = 6, Weight = 0.4, Note = "Eight, pan-fried, chili oil on the side", Use = { Verb = "Eat", Food = 60, Heal = 24, Seconds = 8 }, Look = { "Parcel", Color3.fromRGB(226, 214, 186) } },
	Skewers = { Kind = "Good", Name = "Skewers", Price = 5, Weight = 0.3, Note = "Grilled, three on a stick", Use = { Verb = "Eat", Food = 50, Heal = 20, Seconds = 7 }, Look = { "Roll", Color3.fromRGB(150, 76, 44) } },
	Pho = { Kind = "Good", Name = "Pho", Price = 8, Weight = 0.9, Note = "A big bowl of beef noodle soup", Use = { Verb = "Eat", Food = 90, Water = 40, Heal = 38, Seconds = 12 }, Look = { "Cup", Color3.fromRGB(214, 200, 170) } },
	ThaiTea = { Kind = "Good", Name = "Thai tea", Price = 4, Weight = 0.5, Note = "Orange, sweet, lots of ice", Use = { Verb = "Drink", Food = 12, Water = 60, Heal = 6, Seconds = 5, Breath = 0.6 }, Look = { "Cup", Color3.fromRGB(214, 130, 60) } },
	Mochi = { Kind = "Good", Name = "Mochi", Price = 3, Weight = 0.2, Note = "Three, ice cream inside", Use = { Verb = "Eat", Food = 30, Heal = 10, Seconds = 5 }, Look = { "Round", Color3.fromRGB(236, 196, 206) } },
	MilkTea = { Kind = "Good", Name = "Milk tea", Price = 4, Weight = 0.5, Note = "Boba at the bottom", Use = { Verb = "Drink", Food = 16, Water = 55, Heal = 6, Seconds = 5, Breath = 0.6 }, Look = { "Cup", Color3.fromRGB(196, 164, 126) } },
	Elote = { Kind = "Good", Name = "Elote", Price = 4, Weight = 0.4, Note = "Corn on a stick", Use = { Verb = "Eat", Food = 50, Heal = 20, Seconds = 7 }, Look = { "Roll", Color3.fromRGB(208, 178, 92) } },
	Bandage = { Kind = "Good", Name = "Bandages", Price = 18, Weight = 0.3, Note = "When you're bleeding", Use = { Verb = "Use", Heal = 60, Seconds = 7, Hold = true }, Look = { "Round", Color3.fromRGB(214, 208, 196) } },
	Flashlight = { Kind = "Good", Name = "Flashlight", Price = 15, Weight = 0.5, Note = "On and off from your pockets", Use = { Verb = "Switch", Keep = "Light" } },
	GasCan = { Kind = "Good", Name = "Gas can", Price = 14, Weight = 4, Note = "Pour it over a car that isn't yours and light it. A crime, and people see the smoke", Use = { Verb = "Pour", Keep = "Fire" }, Look = { "Can", Color3.fromRGB(150, 34, 28) } },
	Lockpick = { Kind = "Good", Name = "Lockpick", Price = 45, Weight = 0.1, Note = "Opens a car door without breaking the glass. Snaps sometimes", Look = { "Roll", Color3.fromRGB(150, 150, 156) } },
	Speaker = { Kind = "Good", Name = "Portable speaker", Price = 120, Weight = 3, Note = "Needs a record to play", Use = { Verb = "Stop", Keep = "Quiet" } },
	Record1 = { Kind = "Good", Name = "Lowrider Bounce", Price = 15, Weight = 0.3, Note = "Plays on a portable speaker", Use = { Verb = "Play", Keep = "Music", Song = 81027425424909 } },
	Record2 = { Kind = "Good", Name = "Sunset Blvd Ride", Price = 15, Weight = 0.3, Note = "Plays on a portable speaker", Use = { Verb = "Play", Keep = "Music", Song = 77180801618767 } },
	Record3 = { Kind = "Good", Name = "Golden Era G-Funk", Price = 18, Weight = 0.3, Note = "Plays on a portable speaker", Use = { Verb = "Play", Keep = "Music", Song = 98844814917524 } },
	Record4 = { Kind = "Good", Name = "Ruthless Rhythms", Price = 12, Weight = 0.3, Note = "Plays on a portable speaker", Use = { Verb = "Play", Keep = "Music", Song = 98570034220582 } },
	Record5 = { Kind = "Good", Name = "Before Strangers", Price = 18, Weight = 0.3, Note = "Plays on a portable speaker", Use = { Verb = "Play", Keep = "Music", Song = 98381931721677 } },

	-- What you make
	Pods = { Kind = "Good", Name = "Thorn pods", Weight = 0.4 },
	Resin = { Kind = "Good", Name = "Thorn resin", Weight = 0.8 },
	Raw = { Kind = "Good", Name = "Raw Redline", Weight = 0.8 },
	Blend = { Kind = "Good", Name = "Redline blend", Weight = 0.8 },
	-- A bag of cash. Only ever a stack of its own in storage or on the ground: { K = "Duffel", N = 1, B = id,
	-- C = cash, D = dirty }. The one you carry is data.Bag (Server.Inventory), in your left hand.
	Duffel = { Kind = "Good", Name = "Duffel bag", Weight = 3, Note = "Cash, in stacks. You carry it in your left hand: you can still shoot, one-handed" },
	-- A backpack somebody took off, with everything still in it: { K = "Pack", N = 1, B = id, P = which one
	-- (Threads), Items = {...} }. The one on your back is data.Pack plus Closet.Wear.Carry (Server.Crates).
	Pack = { Kind = "Good", Name = "Backpack", Weight = 2, Note = "Everything you put in it is still in it" },
	Parcel = { Kind = "Good", Name = "Sealed package", Weight = 2.5, Note = "Not yours to open", Look = { "Parcel", Color3.fromRGB(158, 122, 82) } },
	Can = { Kind = "Good", Name = "Redline can", Weight = 1 },
	Drum = { Kind = "Good", Name = "Redline drum", Weight = 400, Note = "55 gallons, sealed. It goes on a hand truck, never in your pockets" }, -- Server.Haul
	Drone = { Kind = "Good", Name = "Drone", Price = 1400, Weight = 6, Note = "Carries 4 cans over the border. Fly it from your yard on Fence Row" },

	-- Jugs for the mixing drum. Boost = octane, one jug covers Config.JugCovers of raw
	Additive = { Kind = "Good", Name = "Fuel additive", Price = 35, Weight = 1.5, Boost = 3, Note = "Mixing drum: +3 octane for 12" },
	Booster = { Kind = "Good", Name = "Octane booster", Price = 95, Weight = 1.5, Boost = 7, Note = "Mixing drum: +7 octane for 12" },
	Stabilizer = { Kind = "Good", Name = "Stabilizer", Price = 55, Weight = 1.5, Boost = 4, Note = "Mixing drum: +4 octane for 12" },

	-- Machines
	Pot = { Kind = "Machine", Name = "Clay pot", Price = 40, Weight = 5, W = 2, D = 2, Power = 0, Grow = { Plants = 1, Speed = 1, Octane = 0, Scale = 0.5 }, Note = "Holds one plant" },
	Planter = { Kind = "Machine", Name = "Raised bed", Price = 110, Weight = 12, W = 6, D = 3, Power = 1, Grow = { Plants = 3, Speed = 1, Octane = 1, Scale = 0.56 }, Note = "Holds three plants" },
	HydroRack = { Kind = "Machine", Name = "Hydro rack", Price = 1450, Weight = 26, W = 8, D = 3, Power = 4, Grow = { Plants = 4, Speed = 1.5, Octane = 4, Auto = true, Scale = 0.52 }, Note = "Four plants. No soil, waters itself, faster" },
	BoilerStill = { Kind = "Machine", Name = "Boiler Still", Price = 750, Weight = 22, W = 4, D = 2, Power = 2, Work = { Seconds = 10, Holds = 12, Octane = 5 }, Note = "Resin in, raw Redline out. +5 octane" },
	ColumnRefinery = { Kind = "Machine", Name = "Column Refinery", Price = 2800, Weight = 26, W = 4, D = 3, Power = 5, Work = { Seconds = 5, Holds = 24, Octane = 10 }, Note = "Twice as fast. +10 octane" },
	Cracker = { Kind = "Machine", Name = "Industrial Cracker", Price = 12500, Weight = 27, W = 12, D = 7, Power = 18, Work = { Seconds = 2, Holds = 60, Octane = 16 }, Note = "Big and loud. Fast. +16 octane" },
	MixingDrum = { Kind = "Machine", Name = "Mixing drum", Price = 900, Weight = 24, W = 6, D = 4, Power = 2, Work = { Seconds = 4, Holds = 24, Octane = 1 }, Note = "Raw and jugs in, a blend out" },
	Press = { Kind = "Machine", Name = "Resin press", Price = 100, Weight = 12, W = 4, D = 3, Power = 2, Note = "Pods in, resin out" },
	DrumFiller = { Kind = "Machine", Name = "Drum filler", Price = 1100, Weight = 22, W = 4, D = 4, Power = 2, Work = { Seconds = 30, Holds = 110 }, Note = "Pumps a blend, raw or cans into 55-gallon drums" },
	CanningBench = { Kind = "Machine", Name = "Canning bench", Price = 80, Weight = 12, W = 6, D = 3, Power = 1, Note = "Fills empty cans with blend, raw or resin" },
	Shelf = { Kind = "Machine", Name = "Metal shelf", Price = 90, Weight = 12, W = 4, D = 2, Power = 0, Holds = 60, Note = "Storage anybody can see" },
	Stash = { Kind = "Machine", Name = "Floor stash", Price = 600, Weight = 10, W = 3, D = 3, Power = 0, Holds = 40, Hidden = true, Note = "Looks just like the floor you set it in. Holds cash too" },
	FloorSafe = { Kind = "Machine", Name = "Floor safe", Price = 2400, Weight = 18, W = 3, D = 3, Power = 0, Holds = 120, Hidden = true, Note = "A steel box under a piece of your own floor. Holds cash too" },
	Vault = { Kind = "Machine", Name = "Hidden vault", Price = 9000, Weight = 30, W = 4, D = 4, Power = 0, Holds = 400, Hidden = true, Note = "A pit under the floor. The lid looks like the floor around it" },
	Filter = { Kind = "Machine", Name = "Carbon filter", Price = 450, Weight = 14, W = 2, D = 2, Power = 1, Note = "Eats most of the smell. Neighbors stop asking" },
	Foam = { Kind = "Machine", Name = "Moving blanket", Price = 140, Weight = 10, W = 4, D = 1, Power = 0, Note = "Hang it up and the press gets quiet" },
	Boxes = { Kind = "Fixture", Name = "Your boxes", W = 3, D = 3, Power = 0, Holds = 0 },

	-- Furniture (Round 98): placed like machines, it stays with the home (Config.Decor). Decor = what it does:
	-- Seats = how many can sit on it, Screen = a TV you turn on, Light = a lamp, Flat = lies on the floor. Take = can be carried off in a break-in
	Sofa = { Kind = "Machine", Name = "Couch", Price = 320, Weight = 20, W = 7, D = 3, Power = 0, Decor = { Seats = 3 }, Note = "Old, soft, somebody else's. Three can sit" },
	Armchair = { Kind = "Machine", Name = "Recliner", Price = 140, Weight = 12, W = 3, D = 3, Power = 0, Decor = { Seats = 1 }, Note = "It doesn't recline anymore" },
	FloorBed = { Kind = "Machine", Name = "Mattress", Price = 110, Weight = 12, W = 5, D = 7, Power = 0, Decor = { Seats = 2, Low = true }, Note = "On the floor, a blanket and a pillow" },
	CoffeeTable = { Kind = "Machine", Name = "Coffee table", Price = 80, Weight = 10, W = 4, D = 2, Power = 0, Decor = {}, Note = "Somewhere to put your feet" },
	TV = { Kind = "Machine", Name = "TV", Price = 450, Weight = 10, W = 5, D = 2, Power = 1, Decor = { Screen = true, Take = true }, Note = "A big screen on a cheap stand. First thing a thief grabs" },
	FloorLamp = { Kind = "Machine", Name = "Floor lamp", Price = 60, Weight = 5, W = 2, D = 2, Power = 1, Decor = { Light = true, Take = true }, Note = "Warm light, yellow shade" },
	Rug = { Kind = "Machine", Name = "Rug", Price = 90, Weight = 6, W = 6, D = 4, Power = 0, Decor = { Flat = true }, Note = "Covers the worst of the floor" },
	-- Round 149: Laptop = opens Client.Laptop (your crew on a big screen, your cameras), Cam = a camera you watch from it
	Laptop = { Kind = "Machine", Name = "Laptop", Price = 380, Weight = 6, W = 3, D = 3, Power = 1, Decor = { Laptop = true, Take = true }, Note = "Somebody's old laptop on a card table. Your crew and your cameras, from home" },
	HomeCam = { Kind = "Machine", Name = "Home camera", Price = 140, Weight = 3, W = 2, D = 2, Power = 1, Decor = { Cam = true, Take = true }, Note = "Points the way you set it. Watch it from your laptop, from anywhere" },
}

-- Magazines (owner, Dec 19): every gun takes its own, loaded, as things in your pockets. They're stacks with
-- Q = the rounds in each one, so full ones stack and a half-empty one is its own. A shotgun loads shell by
-- shell out of a box, the revolver from a speedloader. Swapping is Inventory.reload.
local WORDS = { Shotgun = { "shells", "A box of shells for the Pump 12. They go in one at a time" }, Revolver = { "loader", "A speedloader: six at once for the Six-Shot" } }
local magazines = {}
for kind, def in Items do
	if def.Kind == "Weapon" and not def.Melee and def.AmmoPrice > 0 then
		local words = WORDS[kind]
		local rounds = kind == "Shotgun" and def.AmmoPerBuy or def.Mag
		magazines["Mag" .. kind] = {
			Kind = "Good", Name = def.Name .. " " .. (words and words[1] or "mag"), Price = math.ceil(def.AmmoPrice * rounds / def.AmmoPerBuy),
			Weight = math.floor((0.25 + rounds * 0.035) * 10 + 0.5) / 10, MagFor = kind, Rounds = rounds,
			Note = words and words[2] or "Loaded, " .. rounds .. " rounds. Only fits the " .. def.Name,
		}
	end
end
for id, def in magazines do
	Items[id] = def
end

return Items
