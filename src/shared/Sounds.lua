--[[
	Sounds: every recording and how it's used. Client.Audio plays them.
	  Ids    = one is picked each time      Vol   = loudness (recordings are evened out here)
	  Reach  = how far away it carries      Speed = { slowest, fastest } playback
	  Cut    = only let sound below this many Hz through
	  Region = { from, to } seconds, to use one piece of a longer recording
	From Roblox's licensed Pro Sound Effects library, plus a few that creators
	here share for free. Nothing from other games.
]]

return {
	-- Shots. Close = right there, Low = the punch under it, Far = blocks away
	PistolShot = { Ids = { 92011177452282 }, Vol = 1.25, Reach = 420, Speed = { 0.97, 1.03 } },
	PistolLow = { Ids = { 9114694481 }, Vol = 0.8, Reach = 200, Speed = { 0.82, 0.88 }, Cut = 1400 },
	RevolverShot = { Ids = { 9114710079 }, Vol = 1.5, Reach = 460, Speed = { 0.97, 1.02 }, Region = { 0, 0.2 } },
	RevolverLow = { Ids = { 9114694481 }, Vol = 1.1, Reach = 220, Speed = { 0.62, 0.68 }, Cut = 1100 },
	SMGShot = { Ids = { 9114693225 }, Vol = 1.7, Reach = 380, Speed = { 1.02, 1.1 }, Region = { 0, 0.15 } },
	SMGLow = { Ids = { 9114694481 }, Vol = 0.55, Reach = 160, Speed = { 0.95, 1.02 }, Cut = 1600 },
	ShotgunShot = { Ids = { 9112912106 }, Vol = 1.9, Reach = 480, Speed = { 0.94, 0.99 }, Region = { 0, 0.2 } },
	ShotgunLow = { Ids = { 9114710079 }, Vol = 1.1, Reach = 260, Speed = { 0.55, 0.6 }, Cut = 900, Region = { 0, 0.2 } },
	RifleShot = { Ids = { 9114710079 }, Vol = 1, Reach = 520, Speed = { 1.2, 1.28 }, Region = { 0, 0.2 } },
	RifleLow = { Ids = { 9114693225 }, Vol = 0.9, Reach = 260, Speed = { 0.7, 0.76 }, Cut = 2600, Region = { 0, 0.15 } },
	TaserPop = { Ids = { 9114694481 }, Vol = 0.35, Reach = 70, Speed = { 1.9, 2.1 } },
	TaserArc = { Ids = { 9114238115 }, Vol = 0.8, Reach = 70, Speed = { 1.1, 1.2 }, Region = { 0, 1.6 } },
	DeuceShot = { Ids = { 92011177452282 }, Vol = 0.8, Reach = 300, Speed = { 1.22, 1.3 } },
	SevensShot = { Ids = { 92011177452282 }, Vol = 1, Reach = 440, Speed = { 1.06, 1.12 } },
	ChopperShot = { Ids = { 9114710079 }, Vol = 1.35, Reach = 620, Speed = { 1.06, 1.12 }, Region = { 0, 0.2 } },
	KShot = { Ids = { 9114710079 }, Vol = 1.3, Reach = 620, Speed = { 0.98, 1.04 }, Region = { 0, 0.2 } },
	KLow = { Ids = { 9114694481 }, Vol = 0.9, Reach = 280, Speed = { 0.58, 0.64 }, Cut = 1300 },
	FarSmall = { Ids = { 105189970219791, 114840719971997 }, Vol = 1.2, Reach = 900, Speed = { 0.96, 1.05 } },
	FarBig = { Ids = { 130108908845542, 88883241859623 }, Vol = 1, Reach = 1100, Speed = { 0.9, 0.98 } },
	TailStreet = { Ids = { 9117401872 }, Vol = 0.8, Reach = 600, Speed = { 0.95, 1.04 } },
	TailRoom = { Ids = { 9114694481 }, Vol = 1.1, Reach = 120, Speed = { 0.42, 0.48 }, Cut = 2200 },
	Whiz = { Ids = { 9118168585, 9118168273, 9118168320, 9118168291 }, Vol = 0.7, Reach = 40, Speed = { 0.94, 1.1 } },
	PassBy = { Ids = { 9114114853, 9114114986, 9114115352, 9114115499, 9114115498, 9114115577 }, Vol = 0.8, Reach = 40, Speed = { 0.95, 1.08 } }, -- zingy pass-bys
	-- a few feet from your head: the high whistle, and the snap of it breaking the air right by your ear
	Whistle = { Ids = { 9113616954, 9113617425, 9113617556 }, Vol = 1.4, Reach = 30, Speed = { 0.9, 1.05 } },
	Snap = { Ids = { 9114710079 }, Vol = 1.1, Reach = 30, Speed = { 2.2, 2.6 }, Region = { 0, 0.12 } },
	Ricochet = { Ids = { 9114114782, 9114114991, 9114115094, 9114115144, 9114115371, 9114115466, 9114115640 }, Vol = 0.85, Reach = 140, Speed = { 0.92, 1.1 } },
	RicochetMetal = { Ids = { 9118168612 }, Vol = 0.8, Reach = 150, Speed = { 0.95, 1.1 } },

	-- Handling
	MagOut = { Ids = { 9117396156 }, Vol = 0.8, Reach = 35 },
	MagIn = { Ids = { 9113104509 }, Vol = 0.8, Reach = 35 },
	Slide = { Ids = { 9117396464 }, Vol = 0.7, Reach = 35 },
	BoltBack = { Ids = { 9116357355 }, Vol = 0.5, Reach = 40 },
	BoltHome = { Ids = { 9116357621 }, Vol = 0.45, Reach = 40 },
	Pump = { Ids = { 9112910245 }, Vol = 1.5, Reach = 50, Region = { 1.5, 2.1 } },
	ShellIn = { Ids = { 9113104176 }, Vol = 0.4, Reach = 30, Region = { 0.28, 0.6 }, Speed = { 0.8, 0.9 } },
	CylinderOpen = { Ids = { 9113104176 }, Vol = 0.45, Reach = 30, Region = { 0.28, 0.6 }, Speed = { 1.1, 1.2 } },
	CylinderShut = { Ids = { 9116357621 }, Vol = 0.5, Reach = 35, Speed = { 1.25, 1.35 } },
	Dry = { Ids = { 9120407587 }, Vol = 0.5, Reach = 25 },
	Draw = { Ids = { 9114701864 }, Vol = 0.45, Reach = 25 },
	Stow = { Ids = { 9114702121 }, Vol = 1.1, Reach = 20, Region = { 0.8, 1.7 } },
	Gear = { Ids = { 9116362330 }, Vol = 0.7, Reach = 18, Region = { 0.2, 0.7 } },
	KnifeDraw = { Ids = { 9113450910, 9113450908, 9113450590 }, Vol = 0.22, Reach = 22, Speed = { 1, 1.15 } },
	KnifeSwing = { Ids = { 9126283592, 9126284289, 9126283275 }, Vol = 0.5, Reach = 26, Speed = { 1, 1.15 }, Cut = 6000 },
	KnifeHit = { Ids = { 9113532211 }, Vol = 2.4, Reach = 36, Speed = { 1.1, 1.3 } },
	KnifeWall = { Ids = { 9113634065, 9113634061 }, Vol = 0.25, Reach = 40, Speed = { 1.2, 1.4 } },
	Cloth = { Ids = { 9119079222, 9114883390 }, Vol = 0.7, Reach = 14, Region = { 0, 0.7 } },

	-- Weather (the loops are in Client.CitySound)
	ThunderCrack = { Ids = { 9114710079 }, Vol = 1.6, Reach = 900, Speed = { 0.26, 0.34 }, Cut = 5000 },

	-- What a bullet lands in
	HitHard = { Ids = { 9114115198 }, Vol = 0.5, Reach = 70 },
	HitDirt = { Ids = { 9113480915, 9118598240, 9118598279 }, Vol = 0.55, Reach = 50, Speed = { 1.5, 1.9 } },
	HitMetal = { Ids = { 9113634065, 9113634061 }, Vol = 0.45, Reach = 90 },
	HitWood = { Ids = { 9120962232, 9120962381, 9120962638 }, Vol = 0.55, Reach = 60, Speed = { 0.8, 0.95 } },
	HitGlass = { Ids = { 9114615970, 9114615986 }, Vol = 0.8, Reach = 80 },
	HitBody = { Ids = { 9113532211 }, Vol = 3, Reach = 50, Speed = { 0.8, 0.95 } },
	Casing = { Ids = { 9113631067, 9113631437, 9113631202 }, Vol = 0.5, Reach = 26 },
	Hull = { Ids = { 9120962638 }, Vol = 0.14, Reach = 22, Speed = { 1.3, 1.5 } },

	-- Feet. Each step is a thud plus whatever the ground does.
	StepThud = { Ids = { 9113532211 }, Vol = 2.6, Reach = 38, Speed = { 0.82, 1 }, Cut = 1500 },
	StepGrit = { Ids = { 9114089746 }, Vol = 2, Reach = 30, Speed = { 0.85, 1.2 } },
	StepWood = { Ids = { 9120880067 }, Vol = 2, Reach = 40, Speed = { 0.95, 1.15 }, Region = { 0, 0.3 } },
	StepMetal = { Ids = { 9125818616 }, Vol = 0.28, Reach = 48, Speed = { 1.1, 1.3 }, Region = { 0, 0.45 } },
	StepGrass = { Ids = { 9114518395 }, Vol = 2.2, Reach = 26, Speed = { 1.05, 1.3 }, Region = { 0.7, 1.05 } },
	StepWet = { Ids = { 9120650064 }, Vol = 3, Reach = 32, Speed = { 0.95, 1.2 }, Region = { 0, 0.4 } },
	Splat = { Ids = { 9120650064 }, Vol = 3, Reach = 55, Speed = { 0.55, 0.75 }, Region = { 0, 0.4 } }, -- a lump of chow landing (Server.Chow)
	Land = { Ids = { 9113480915 }, Vol = 0.5, Reach = 45, Speed = { 1.1, 1.25 }, Cut = 1800 },

	-- Around the neighborhood
	Glass = { Ids = { 9119913393 }, Vol = 1, Reach = 160 },
	Wood = { Ids = { 9120957636 }, Vol = 1, Reach = 160 },
	Hit = { Ids = { 9119330371 }, Vol = 1, Reach = 60 },
	-- fists (Server.Brawl): a knuckle on a face, a big one, a forearm catching it, the swing through the air
	Punch = { Ids = { 9119330371, 9113532211 }, Vol = 1.3, Reach = 45, Speed = { 1.05, 1.3 } },
	PunchHard = { Ids = { 9119330371 }, Vol = 1.8, Reach = 60, Speed = { 0.8, 0.92 } },
	Block = { Ids = { 9113532211 }, Vol = 1.6, Reach = 35, Speed = { 1.25, 1.45 } },
	Whoosh = { Ids = { 9126283272, 9126284094, 9126283906 }, Vol = 0.5, Reach = 18, Speed = { 0.8, 0.95 }, Cut = 2600 }, -- just air moving
	Drink = { Ids = { 9114172109, 9114172114 }, Vol = 0.5, Reach = 25 },
	Pour = { Ids = { 9117864897 }, Vol = 0.7, Reach = 30, Speed = { 0.7, 0.8 } }, -- gas out of a can (Server.Happenings)
	CarBlast = { Ids = { 138533090376585 }, Vol = 1.5, Reach = 900, Speed = { 0.72, 0.84 } }, -- a burning car going up (Client.CarFx)
	Ignite = { Ids = { 103911273184692 }, Vol = 1.2, Reach = 120 }, -- the gas going up
	Rummage = { Ids = { 9113579462, 9113578871 }, Vol = 0.8, Reach = 35, Speed = { 0.8, 1 } },
	PowerCut = { Ids = { 9116357621 }, Vol = 1.6, Reach = 260, Speed = { 0.3, 0.36 }, Cut = 1800 },
	Radio = { Ids = { 9114311190, 9117060062 }, Vol = 0.35, Reach = 22 },
	Shutter = { Ids = { 9113678227 }, Vol = 0.8, Reach = 30 }, -- the booking camera (Server.Jail)
	Pound = { Ids = { 9113481220, 9113481028 }, Vol = 1.6, Reach = 110, Speed = { 1.15, 1.3 }, Region = { 0, 0.5 } },
	Knock = { Ids = { 9113481220, 9113481028 }, Vol = 0.8, Reach = 35, Speed = { 1.45, 1.6 }, Region = { 0, 0.5 } }, -- knuckles on steel (Server.Supplier)
	Buzzer = { Ids = { 9113087540 }, Vol = 0.7, Reach = 45, Region = { 0, 0.8 } }, -- the bell at Chuy's back gate (Server.Supplier)
	Ram = { Ids = { 9113431334 }, Vol = 1.6, Reach = 200, Speed = { 0.82, 0.9 } },
	DoorBreak = { Ids = { 9113647302 }, Vol = 1.8, Reach = 220 },
	-- Doors and gates (Server.Doors)
	DoorOpen = { Ids = { 9114135682 }, Vol = 0.7, Reach = 45, Region = { 0, 1.2 }, Speed = { 0.95, 1.08 } },
	DoorShut = { Ids = { 9114136719 }, Vol = 0.8, Reach = 60, Region = { 1.1, 2.3 }, Speed = { 0.95, 1.05 } },
	DoorLocked = { Ids = { 9114129572 }, Vol = 0.5, Reach = 35, Speed = { 1.05, 1.2 } },
	RollUp = { Ids = { 9119208088 }, Vol = 0.9, Reach = 110, Region = { 0, 3.4 } },
	Siren = { Ids = { 9112871933, 9112871822 }, Vol = 0.7, Reach = 420, Region = { 4, 13 } },
	-- Cars. The three engine loops are Roblox's own (Client.Drive blends them)
	Ignition = { Ids = { 9112969241 }, Vol = 0.7, Reach = 90, Region = { 0, 2 }, Speed = { 0.95, 1.05 } },
	CarDoor = { Ids = { 9112970304, 9112970587 }, Vol = 0.8, Reach = 70 },
	TrunkOpen = { Ids = { 9112981962, 9112982080 }, Vol = 0.8, Reach = 70, Region = { 0, 2.2 } },
	Pry = { Ids = { 9113634065, 9113634061 }, Vol = 0.5, Reach = 70, Speed = { 0.6, 0.75 } },
	Horn = { Ids = { 9113018513, 9113018507 }, Vol = 0.9, Reach = 260 },
	Chirp = { Ids = { 9113018513 }, Vol = 0.35, Reach = 130, Speed = { 1.3, 1.32 }, Region = { 0.02, 0.14 } }, -- your keys (Server.Cars)
	TruckHorn = { Ids = { 9114075424 }, Vol = 0.8, Reach = 360, Region = { 0, 1.6 } },
	CarHit = { Ids = { 9113481220 }, Vol = 1.8, Reach = 140, Speed = { 0.8, 0.95 }, Region = { 0, 0.6 } },
	Crunch = { Ids = { 9116546326, 9116546593, 9116547037 }, Vol = 0.9, Reach = 240, Speed = { 1.05, 1.25 }, Region = { 0, 2.4 } },
	CarAlarm = { Ids = { 9113719335 }, Vol = 0.8, Reach = 300, Region = { 0, 4 } },
	-- County, all day long (Server.Daily)
	ManLaugh = { Ids = { 9116452672, 9116452494, 9116452733 }, Vol = 0.55, Reach = 70, Speed = { 0.92, 1.08 } },
	ManWhistle = { Ids = { 9120675895, 9120675904, 9120676115 }, Vol = 0.35, Reach = 110 },
	Cough = { Ids = { 9113948416, 9113948283, 9113948417 }, Vol = 0.4, Reach = 60, Speed = { 0.9, 1.05 } },
	Whoop = { Ids = { 9114015614, 9114015321 }, Vol = 0.3, Reach = 100, Cut = 5000 },
	CrowdOoh = { Ids = { 9114013034, 9114010229, 9120974378 }, Vol = 0.35, Reach = 110, Cut = 3800 },
	CellSlam = { Ids = { 9114885622, 9117911726, 9117909655 }, Vol = 0.55, Reach = 140 },
	FarDoor = { Ids = { 9116632772, 9116632786, 9114225400 }, Vol = 0.4, Reach = 160, Cut = 1600 },
	COradio = { Ids = { 9118905862, 9118906782, 9118907577, 9118906194, 9118906453 }, Vol = 0.32, Reach = 45 },
	TableSlap = { Ids = { 9114771792, 9114772106, 9114771714, 9114772035 }, Vol = 0.5, Reach = 60, Speed = { 0.8, 0.95 }, Cut = 4500 },
	TableDrum = { Ids = { 9114058322 }, Vol = 0.5, Reach = 60, Region = { 0, 0.35 }, Speed = { 0.95, 1 }, Cut = 2200 },
	Sack = { Ids = { 9117969420, 9117969314, 9117967965, 9117967642 }, Vol = 0.5, Reach = 75 },
	SackHard = { Ids = { 9117968656, 9117968670, 9117969078 }, Vol = 0.75, Reach = 90, Speed = { 0.85, 0.95 } },
	Weights = { Ids = { 9113269991, 9113269783, 9113271308, 9113269973 }, Vol = 0.5, Reach = 70 },
	PongHit = { Ids = { 9117374026, 9117373573, 9117373811, 9117373789 }, Vol = 0.5, Reach = 55 },
	PongTable = { Ids = { 9117374754, 9117374240, 9117374756 }, Vol = 0.4, Reach = 50, Region = { 0, 0.22 } },
	JailAlarm = { Ids = { 9113084891, 9113085006 }, Vol = 0.75, Reach = 260, Region = { 0, 12 } }, -- a riot or a stabbing in County (Server.Trouble)
	Blast = { Ids = { 138533090376585 }, Vol = 1, Reach = 700 }, -- a charge on the armored truck's doors (Server.Heists)
	Heartbeat = { Ids = { 114700932959965 }, Vol = 0.5, Reach = 14 }, -- your own, while you're down (Client.Down)
	Wrench = { Ids = { 9117707273, 9117706213, 9117706848, 9117705811 }, Vol = 0.6, Reach = 90 },
	Backfire = { Ids = { 9114694481 }, Vol = 0.8, Reach = 240, Speed = { 0.6, 0.7 }, Cut = 1500 },
	Scrape = { Ids = { 9113634065, 9113634061 }, Vol = 0.6, Reach = 90, Speed = { 0.7, 0.9 } },

	Coins = { Ids = { 9113631067, 9113631437 }, Vol = 0.5, Reach = 25 },
}
