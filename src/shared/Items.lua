--[[
	Items: definitions of everything a player can carry.
	  Weapon  = saved with its own ammo count (how it looks and moves is in Weapons)
	  Good    = stacks in your pockets (Weight = how much of your carry limit it uses)
	  Machine = carried as a crate, then set up in your place (W x D = floor space)
	Things with an octane rating (pods, resin, cans) only stack with the same octane.
]]

return {
	Pistol = {
		Kind = "Weapon",
		Name = "Unmarked Pistol",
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
	Revolver = {
		Kind = "Weapon",
		Name = "Old Six",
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
	Shotgun = {
		Kind = "Weapon",
		Name = "Short Pump",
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
		Name = "Boxgun",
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
	Seeds = { Kind = "Good", Name = "Thorn seeds", Price = 12, Weight = 0.2, Note = "One planter each" },
	Soil = { Kind = "Good", Name = "Potting soil", Price = 10, Weight = 3, Octane = 0, Note = "Good for 3 harvests" },
	RichSoil = { Kind = "Good", Name = "Black compost", Price = 28, Weight = 3, Octane = 6, Note = "Good for 3 harvests, better octane" },
	EmptyCan = { Kind = "Good", Name = "Empty can", Price = 3, Weight = 0.4, Note = "For the canning bench", Shelf = 60 },

	-- Shoes for the wire. Line = how many people wait, Every = seconds between them,
	-- Pay = for a 90 octane can, Want = cans each, Octane = the least they'll take
	Shoes1 = { Kind = "Good", Name = "Beat-up high-tops", Price = 40, Weight = 1, Note = "Hang them up to open a corner", Shoes = { Line = 2, Every = { 16, 28 }, Pay = 46, Want = { 1, 2 }, Octane = 0 } },
	Shoes2 = { Kind = "Good", Name = "Fresh white lows", Price = 180, Weight = 1, Note = "More people. They want 88 octane", Shoes = { Line = 3, Every = { 11, 20 }, Pay = 54, Want = { 1, 3 }, Octane = 88 } },
	Shoes3 = { Kind = "Good", Name = "Designer high-tops", Price = 650, Weight = 1, Note = "People with money. 94 octane", Shoes = { Line = 4, Every = { 8, 15 }, Pay = 64, Want = { 2, 5 }, Octane = 94 } },

	-- From the shops. Use: Heal = health back over Seconds, Breath = wind back,
	-- Wired = seconds of running without getting tired as fast. Look = what's in your hand
	Water = { Kind = "Good", Name = "Water", Price = 1, Weight = 0.5, Note = "Catch your breath", Use = { Verb = "Drink", Heal = 4, Seconds = 4, Breath = 0.6 }, Look = { "Bottle", Color3.fromRGB(150, 180, 196) } },
	Soda = { Kind = "Good", Name = "Soda", Price = 2, Weight = 0.5, Note = "Cold", Use = { Verb = "Drink", Heal = 6, Seconds = 5, Breath = 0.4 }, Look = { "Can", Color3.fromRGB(52, 92, 120) } },
	EnergyDrink = { Kind = "Good", Name = "Energy drink", Price = 5, Weight = 0.5, Note = "Run longer for two minutes", Use = { Verb = "Drink", Heal = 2, Seconds = 2, Breath = 1, Wired = 120 }, Look = { "Can", Color3.fromRGB(60, 110, 62) } },
	Coffee = { Kind = "Good", Name = "Coffee", Price = 2, Weight = 0.4, Note = "Run longer for a minute", Use = { Verb = "Drink", Heal = 4, Seconds = 4, Breath = 0.5, Wired = 60 }, Look = { "Cup", Color3.fromRGB(214, 206, 190) } },
	Chips = { Kind = "Good", Name = "Chips", Price = 2, Weight = 0.2, Note = "Little bit of health", Use = { Verb = "Eat", Heal = 10, Seconds = 6 }, Look = { "Packet", Color3.fromRGB(176, 92, 40) } },
	Cookies = { Kind = "Good", Name = "Cookies", Price = 3, Weight = 0.2, Note = "Little bit of health", Use = { Verb = "Eat", Heal = 12, Seconds = 6 }, Look = { "Packet", Color3.fromRGB(70, 60, 120) } },
	Donut = { Kind = "Good", Name = "Donut", Price = 2, Weight = 0.2, Note = "Fresh this morning. Maybe", Use = { Verb = "Eat", Heal = 12, Seconds = 5 }, Look = { "Round", Color3.fromRGB(176, 124, 72) } },
	Bolillo = { Kind = "Good", Name = "Bolillo", Price = 1, Weight = 0.2, Note = "Still warm", Use = { Verb = "Eat", Heal = 10, Seconds = 6 }, Look = { "Round", Color3.fromRGB(190, 146, 92) } },
	Concha = { Kind = "Good", Name = "Concha", Price = 3, Weight = 0.2, Note = "Sweet bread", Use = { Verb = "Eat", Heal = 15, Seconds = 6 }, Look = { "Round", Color3.fromRGB(206, 150, 138) } },
	HotDog = { Kind = "Good", Name = "Hot dog", Price = 4, Weight = 0.4, Note = "Real food", Use = { Verb = "Eat", Heal = 22, Seconds = 8 }, Look = { "Roll", Color3.fromRGB(184, 128, 76) } },
	Torta = { Kind = "Good", Name = "Torta", Price = 8, Weight = 0.6, Note = "A whole meal", Use = { Verb = "Eat", Heal = 40, Seconds = 12 }, Look = { "Roll", Color3.fromRGB(196, 150, 94) } },
	Taco = { Kind = "Good", Name = "Taco", Price = 3, Weight = 0.3, Note = "Two tortillas. Salsa's on the counter", Use = { Verb = "Eat", Heal = 18, Seconds = 6 }, Look = { "Round", Color3.fromRGB(206, 166, 96) } },
	Burrito = { Kind = "Good", Name = "Burrito", Price = 9, Weight = 0.7, Note = "Heavy. You won't need dinner", Use = { Verb = "Eat", Heal = 45, Seconds = 12 }, Look = { "Roll", Color3.fromRGB(200, 196, 188) } },
	Horchata = { Kind = "Good", Name = "Horchata", Price = 3, Weight = 0.5, Note = "Cinnamon and ice", Use = { Verb = "Drink", Heal = 8, Seconds = 5, Breath = 0.6 }, Look = { "Cup", Color3.fromRGB(214, 200, 172) } },
	FruitCup = { Kind = "Good", Name = "Fruit cup", Price = 5, Weight = 0.4, Note = "Mango, melon, lime and chile", Use = { Verb = "Eat", Heal = 24, Seconds = 8, Breath = 0.4 }, Look = { "Cup", Color3.fromRGB(206, 128, 60) } },
	Elote = { Kind = "Good", Name = "Elote", Price = 4, Weight = 0.4, Note = "Corn on a stick", Use = { Verb = "Eat", Heal = 20, Seconds = 7 }, Look = { "Roll", Color3.fromRGB(208, 178, 92) } },
	Bandage = { Kind = "Good", Name = "Bandages", Price = 18, Weight = 0.3, Note = "When you're bleeding", Use = { Verb = "Use", Heal = 60, Seconds = 7, Hold = true }, Look = { "Round", Color3.fromRGB(214, 208, 196) } },
	Flashlight = { Kind = "Good", Name = "Flashlight", Price = 15, Weight = 0.5, Note = "On and off from your pockets", Use = { Verb = "Switch", Keep = "Light" } },
	Speaker = { Kind = "Good", Name = "Portable speaker", Price = 120, Weight = 3, Note = "Needs a record to play", Use = { Verb = "Stop", Keep = "Quiet" } },
	Record1 = { Kind = "Good", Name = "Lowrider Bounce", Price = 15, Weight = 0.3, Note = "Plays on a portable speaker", Use = { Verb = "Play", Keep = "Music", Song = 81027425424909 } },
	Record2 = { Kind = "Good", Name = "Sunset Blvd Ride", Price = 15, Weight = 0.3, Note = "Plays on a portable speaker", Use = { Verb = "Play", Keep = "Music", Song = 77180801618767 } },
	Record3 = { Kind = "Good", Name = "Golden Era G-Funk", Price = 18, Weight = 0.3, Note = "Plays on a portable speaker", Use = { Verb = "Play", Keep = "Music", Song = 98844814917524 } },
	Record4 = { Kind = "Good", Name = "Ruthless Rhythms", Price = 12, Weight = 0.3, Note = "Plays on a portable speaker", Use = { Verb = "Play", Keep = "Music", Song = 98570034220582 } },
	Record5 = { Kind = "Good", Name = "Before Strangers", Price = 18, Weight = 0.3, Note = "Plays on a portable speaker", Use = { Verb = "Play", Keep = "Music", Song = 98381931721677 } },

	-- What you make
	Pods = { Kind = "Good", Name = "Thorn pods", Weight = 0.4 },
	Resin = { Kind = "Good", Name = "Thorn resin", Weight = 0.8 },
	Can = { Kind = "Good", Name = "Redline can", Weight = 1 },

	-- Machines
	Planter = { Kind = "Machine", Name = "Planter box", Price = 120, Weight = 12, W = 4, D = 4, Power = 1, Note = "Grows Diablo Thorn" },
	Press = { Kind = "Machine", Name = "Resin press", Price = 400, Weight = 20, W = 4, D = 3, Power = 2, Note = "Pods in, resin out" },
	CanningBench = { Kind = "Machine", Name = "Canning bench", Price = 350, Weight = 20, W = 6, D = 3, Power = 1, Note = "Resin and empty cans in, Redline out" },
	Shelf = { Kind = "Machine", Name = "Metal shelf", Price = 90, Weight = 12, W = 4, D = 2, Power = 0, Holds = 60, Note = "Storage anybody can see" },
	Stash = { Kind = "Machine", Name = "Floor stash", Price = 600, Weight = 10, W = 3, D = 3, Power = 0, Holds = 40, Hidden = true, Note = "Hidden under the boards. Holds cash too" },
	Filter = { Kind = "Machine", Name = "Carbon filter", Price = 450, Weight = 14, W = 2, D = 2, Power = 1, Note = "Eats most of the smell. Neighbors stop asking" },
	Foam = { Kind = "Machine", Name = "Moving blanket", Price = 140, Weight = 10, W = 4, D = 1, Power = 0, Note = "Hang it up and the press gets quiet" },
	Boxes = { Kind = "Fixture", Name = "Your boxes", W = 3, D = 3, Power = 0, Holds = 0 },
}
