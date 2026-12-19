--[[
	Config: every number you might want to tweak, in one place.
	Shared by the server and the players' devices (nothing secret goes here).
]]

return {
	-- Food and water (how much each thing gives you is in Items)
	FoodMinutes = 75, -- from full to nothing
	WaterMinutes = 60,
	NeedLow = 25, -- below this you can't catch your breath
	LowBreath = 0.65, -- the most stamina you can have then, and when one of them is empty
	EmptyBreath = 0.35,
	NeedHurts = 0.6, -- health a second once one of them is empty
	NeedFloor = 12, -- it stops here: it won't kill you by itself

	-- Deliveries (the first job)
	ParcelHand = 3, -- how many Beto gives you at a time
	ParcelNew = 6, -- the first boxes you ever move: close by, to somebody at their front door
	ParcelPay = { 34, 0.11 }, -- for one, and more for every stud it's away
	ParcelSeconds = 330, -- how long they wait for you
	OfferSeconds = 75, -- how long you have to accept
	-- Beto's trust (Server.Deliveries, DESIGN.md 12b): one point a delivery, less for letting him down
	Courier = {
		Regular = 15, -- 5 boxes at a time, a little more pay, he texts you when he has work
		Trusted = 40, -- he lends you his van for runs to other districts
		Hand = { 3, 5, 5 }, -- boxes he gives you: new face, regular, trusted
		Pay = { 1, 1.15, 1.25 }, -- on top of the usual pay
		Lose = 3, -- trust lost when a box goes missing (dead, robbed, dropped)
		Late = 1, -- when they give up waiting
		Ping = { 300, 480 }, -- seconds between his "come through" texts once you're a regular
		Quit = 2, -- of those you don't answer, then he stops until you text him
		Van = {
			Boxes = { 8, 12 }, -- in the back
			Stops = { 3, 4 }, -- places in other districts
			PerBox = 50, -- a box out of town pays this, plus 0.03 a stud from his spot
			Minutes = 22, -- to drop everything and bring it back
			Back = 30, -- studs from his spot that count as brought back
			Repair = 6, -- dollars per point of damage (0 to 100), out of your pay
			Wreck = 5, -- trust lost bringing it back badly hurt (over 60)
			Abandon = 10, -- trust lost not bringing it back at all
			Ban = 7200, -- seconds (real time) before he lends it again after that
			Run = 3, -- trust for a run done right
		},
	},

	WithdrawAmount = 100,
	StashFeel = 4, -- seconds on your knees to find the edge of somebody else's floor stash
	Hideout = { -- stash houses: spots in empty casitas Nestor rents out (Server.Hideouts)
		Rent = 300, -- for Days days, from the bank first, then cash
		Days = 3,
		Ahead = 9, -- most days you can have paid for
		Most = 2, -- spots one person can rent
		Holds = 120, -- pounds, and cash and guns take room too (like a trunk)
		PryTime = 10, -- seconds of loud work for somebody else to get in
	},
	Clean = { -- dirty and clean cash (Server.Fronts)
		Week = 10000, -- dirty cash an account takes in a week (every ATM together); past that it won't
		Fronts = { "Palmera Laundromat", "Suds & Duds Laundry", "Taco Spot" }, -- the owners who'll run your money
		Walk = { Cut = 0.3, Hour = 2000, Minutes = 5 }, -- as a favor: their slice, the most an hour, how long it takes
		Own = { Price = 25000, Cut = 0.1, Cap = 15000, PerMinute = 150 }, -- once you've bought in
		Crew = { Take = 0.1, Cut = 0.18, Hour = 4000 }, -- the crew a front pays protection to: its slice of every dollar washed there (out of the owner's cut, to the Vault), and the rate its own people get
	},
	GunsForSale = { -- what the dealer carries: what you ask for, then what he has
		{ "Something cheap", "Knife", "Deuce", "Pistol" },
		{ "Something that hits hard", "Revolver", "Shotgun", "Sevens" },
		{ "Something heavy", "SMG", "Chopper", "K47" },
	},
	KnifeRange = 26, -- how far away people notice a stabbing (a gunshot is GunshotRange)
	PromptDistance = 10,

	-- Day cycle and the Black Market dealer
	DayLengthMinutes = 10,
	DealerMoveEveryDays = 2,

	-- Weather (each kind is in Shared.Skies)
	FirstWeather = "Smog", -- what a new server starts with
	SoakSeconds = 70, -- hard rain: this long until there's water standing in the street
	DrySeconds = 240,
	BoltEvery = { 14, 45 }, -- seconds between lightning in a storm

	-- The gate on your phone (Server.Phone): how often people may text you out of nowhere
	Quiet = {
		OfferEvery = 270, -- seconds between two offers, from everybody together
		FirstOffer = 120, -- seconds after you join before the first one
		Settle = 25, -- seconds after you finish something before anybody asks for more
		Between = 20, -- seconds between any text and the next one you didn't ask for
		Story = 4, -- the same for the first day's story (Server.Primer)
		Stale = 420, -- a text that's waited this long doesn't matter anymore
		NewsEvery = 120, -- seconds between lines about things happening around you
	},

	-- Buyers who want a lot (Fausto, Ozzie, Teo) only know about you once you make that much
	Wholesale = {
		Cans = 40, -- made in all before Fausto asks for cans
		Drums = 1, -- drums filled before anybody asks for drums
		Truckloads = 150, -- cans made before Nene tells you about the port
		Answer = 240, -- seconds their question stays open
		Miss = 2, -- questions you don't answer before they stop asking (until you text them)
	},

	-- Texting
	TextReplySeconds = 2,
	TextCooldown = 8,
	WaypointArriveDistance = 15,

	-- Death and looting
	RespawnSeconds = 5,
	RespawnProtectSeconds = 3, -- force field after spawning
	BodySeconds = 120, -- how long a body stays lootable
	LootOpenSeconds = 3, -- hold E this long to search a body
	LootRange = 10,
	CombatTagSeconds = 30, -- leaving within this long after a fight = death
	MaxWeapons = 3, -- carry limit

	-- Moving
	WalkSpeed = 13, -- (was 9: every errand felt like wading)
	SprintSpeed = 20,
	AimWalkSpeed = 6,
	CrouchSpeed = 5,
	CrouchDrop = 1.15, -- how much lower you get, in studs
	Grip = 7.5, -- how quickly you get going, stop and turn at a walk (higher = snappier)
	SprintGrip = 3, -- the same at a full run
	LimpBelow = 0.35, -- this much health left and you limp
	LimpSpeed = 0.78,
	-- Hit by a car (Server.Cars): thrown and on the ground this long (more the faster it was going),
	-- then you limp for Limp seconds (character attribute LimpUntil), whatever your health
	CarHit = { Down = { 2.5, 6 }, Fast = 50, Limp = 45, Throw = 0.5 },
	Jump = 32, -- about two and a half studs: a person, not a superhero
	TiredJump = 22,
	JumpBreath = 0.07, -- share of your breath
	ClimbBreath = 0.12,
	ClimbHeight = 4.5, -- the highest thing you can get over
	-- Breath is the same for everybody: players (Client.Movement), people and cops (Server.People)
	StaminaSeconds = 24, -- sprinting flat out (owner, Dec 18: was 14, players got tired too fast)
	StaminaRecoverSeconds = 9,
	Hill = { -- walking on open ground (terrain only: never roads, steps or ramps)
		Slow = 1.5, -- how much a climb slows you (a 45 degree slope = 40% of your speed)
		Down = 0.35, -- and how careful you are going down a steep one
		Tires = 0.35, -- a climb steeper than this (rise over run) costs breath
		Breath = 0.06, -- how much
		Winded = 0.7, -- your speed uphill when you're out of breath
		Slip = 46, -- degrees: steeper than this you can't stand, you slide back down
		NoJump = 36, -- degrees: steeper than this you can't hop your way up
	},
	CatchBreath = 0.25, -- out of breath, you walk until this much is back
	RunsAbove = 13, -- a person moving faster than this is running (Server.People)

	-- Carrying and storing
	CarryLimit = 30, -- total weight you can walk around with: goods, guns and cash
	CashPerPound = 4000, -- street cash in rubber-banded stacks: about $4,000 to the pound
	LoadedSpeed = 0.72, -- carrying more than you can: slower, and no running
	-- Big money rides in a duffel bag in your left hand (Inventory: data.Bag = { C = cash, D = dirty }).
	-- Your pockets hold Pocket. You pick how much rides in the bag (Inventory.split, the slider in Client.Pockets). You can still draw a gun and
	-- shoot, one-handed (Ballistics OneHand). The bag can go in any trunk, stash, safe or compartment.
	Duffel = {
		Pocket = 30000, -- cash that fits in your pockets: past this you need the bag (owner, Dec 19)
		Keep = 1000, -- what stays in your pockets when the rest goes in the bag, until you pick your own number
		Empty = 3, -- pounds, the bag itself
		Slow = 0.007, -- walking speed lost per pound in the bag
		Slowest = 0.62, -- however full it is, you still move at least this fast
		Breath = 30, -- pounds in the bag that make sprinting cost twice the breath
	},
	-- What doesn't fit in your pockets or your backpack comes in a crate you carry in both arms
	-- (Server.Crates, data.Box): no gun, no running. It goes in a trunk, on the floor or straight where you set it up.
	Crate = {
		Pounds = 60, -- how much one crate of small things holds (a machine is a crate of its own)
		Bulky = 12, -- a machine this heavy never goes in pockets or a backpack, only in your arms
	},
	-- Things you drop on the ground (Server.Drops): anybody can pick them up.
	Drops = {
		Seconds = 900, -- then it's gone (somebody swept it up)
		Most = 15, -- piles one player can have lying around at once
		Reach = 8, -- studs to pick one up
	},

	-- Renting (one in-game day = DayLengthMinutes; rent only counts while you're online)
	RentGraceSeconds = 300, -- missed rent: this long to get the money before you're out
	StorageFee = 150, -- what the landlord wants for keeping your stuff after an eviction
	MostHomes = 2, -- apartments and houses one player can rent at once
	MostWarehouses = 1, -- and warehouses, on top of those
	BreakInSeconds = 8,
	WatchedSeconds = 35, -- somebody hanging around outside your door this long and you hear about it
	WatchedRange = 42,
	BrokenDoorSeconds = 120, -- how long a kicked-in door stays open
	LetOutSeconds = 8, -- a door opened from inside by someone leaving shuts after this, once nobody is in the doorway
	Decor = { Most = 20, Wreck = 0.5 }, -- furniture: pieces in one place (keeps phones fast), and the chance a raid that finds something trashes each one
	StreetMachines = 4, -- machines you can leave outside (gone to storage when you leave)

	-- Making Redline
	GrowSeconds = 240, -- seed to harvest, with enough water
	WaterSeconds = 260, -- a full watering lasts this long (one is enough from seed to harvest)
	PodsPerPlant = 4,
	SoilHarvests = 3,
	PressSeconds = 12, -- per resin
	PodsPerResin = 2,
	PressHolds = 24, -- pods
	CanSeconds = 8, -- per can
	BenchHolds = 12, -- resin
	JugCovers = 12, -- raw Redline one jug is good for
	Blends = { { 118, "Hellfire" }, { 108, "Nightrunner" }, { 98, "Burnout" }, { 0, "Street" } }, -- what people call it, by octane
	BaseOctane = 86,
	CareOctane = 10, -- extra octane for a plant that never went dry

	-- The supplier
	SupplierStock = { "Seeds", "Soil", "RichSoil", "EmptyCan", "Pot", "Planter", "HydroRack", "Press", "CanningBench", "BoilerStill", "ColumnRefinery", "Cracker", "MixingDrum", "Additive", "Booster", "Stabilizer", "Shelf", "Stash", "FloorSafe", "Vault", "Filter", "Foam", "Shoes1", "Shoes2", "Shoes3", "Drone", "EmptyDrum", "DrumFiller" },
	BackRoom = { -- who gets into Chuy's warehouse behind Diablo Freight (Server.Supplier)
		Boxes = 1, -- boxes moved for Beto
		Rep = 15, -- or a name on the street ("Heard of")
		Cash = 1000, -- or this much on you
		Seed = 7731, Gone = 60, -- the one behind the door; how long until somebody takes over for them
		Gate = { Seed = 4417, Wide = 13, Out = 13, Open = 6, Clear = 3, Again = 15 }, -- the roll-up gate: who works it, how wide, how far out it notices a car, seconds it stays up at least, seconds of nobody in it before it comes down, seconds before it looks at you again
		Lines = {
			Known = { "It's you. Come in.", "Yeah, I know you. Hurry up.", "Back already? Come on." },
			Beto = { "You're the one running Beto's boxes. Alright, come in.", "Beto said somebody might come by. In. Quick." },
			Name = { "I heard about you. Come in. Hands where I see them.", "Yeah, I know the name. Come in." },
			Money = { "That's real money you're holding. Come in.", "You came to spend? Then come in." },
			Gate = { "I see you. Pull it in.", "Yeah, that's you. Come on, quick.", "Hold up, I'm rolling it. Nice and slow." },
			No = { "Don't know you. Go run some boxes for Beto, then we'll talk.", "Who sent you? Nobody? Then nobody's here.", "Bathroom's broken. Come back when somebody knows your name, or with real money." },
			Hot = { "You got cops on you and you come HERE? Walk.", "Lose them first. I never saw you." },
			Cop = { "It's a storage room, officer. Mops.", "Employees only. Have a nice day." },
		},
	},
	StarterGear = { "Pot", "Soil", "Seeds", "Press", "CanningBench", "EmptyCan", "Planter" }, -- all he shows somebody in their first hour, in the order they need it
	WholesalePrice = 30, -- per can at 90 octane
	-- Bulk: 55-gallon drums on a hand truck (Server.Haul), in the back of a box truck (Server.Cars),
	-- sold to Ozzie at the Terminal 4 workshop (Server.Dock)
	Wild = { -- Diablo Thorn growing wild on The Hills (Server.Wild)
		Pods = { 2, 3 }, -- picked from one bush
		Octane = { 74, 84 }, -- worse than a looked-after plant (BaseOctane 86 and up)
		Regrow = 900, -- seconds until it has pods again
		Hold = 1.5, -- seconds to pick
	},
	Port = {
		Gallons = 55, -- one drum holds this many cans' worth
		Load = 12, -- drums in a box truck. A 14 ft box truck carries about 4,500 lb and a full drum weighs
		-- about 375 lb, so 12 is all it can take (the floor would fit 15: 3 across, 5 deep)
		Share = 0.75, -- Ozzie pays this much of the street price
		Street = 60, -- what one 90 octane can goes for on the street. Better octane pays more (OctaneBonus)
		Buyer = Vector3.new(-1255, 0.5, 349.5), -- where Ozzie stands: the workshop door, south end of Terminal 4
		Near = 34, -- the truck's back has to be this close to him
		Unload = 1.3, -- seconds a drum for his guys to roll it off
		LoadTime = 1.4, -- holding the key to roll a drum up into the truck
		Loose = 1200, -- seconds a drum somebody let go of stays standing there
	},
	-- Drone runs over the border fence (Server.Drones, Shared.Border)
	Drone = {
		Load = 4, -- cans it can carry
		Pay = 120, -- for one 90 octane can at the drop: twice what one goes for in the city (about $60). Any octane, better pays more
		Battery = 110, -- seconds of flying
		Speed = 30, Climb = 14, -- studs a second
		Health = 100, -- a pistol round does about 25
		SpotSeconds = 1.2, -- this long in a light and they've seen it
		Burn = 38, -- damage a second while they're shooting at it
		Grab = 150, -- seconds a downed drone stays to be picked up
	},
	OctaneBonus = 0.03, -- +3% price per octane point above 90

	-- People in your phone, and what you can text them. Group = their tab in Messages: "Customers" (people
	-- you bring things to), "People" (family and friends); everybody else is "Services" (dealers, shops, work).
	Contacts = {
		BlackMarket = { Name = "Lefty", Asks = { "Where you stay at?" } }, -- the Flats dealer (Ramón Arriaga); people call it the Black Market
		Beto = { Name = "Beto", Asks = { "Where you at?", "Anybody need something?" } },
		Chuy = { Name = "Memo (street meets)", Asks = { "Anything tonight?" } }, -- Server.Races. (Chuy is the one with the gear: Supplier)
		Landlord = { Name = "Lenny (landlord)", Asks = { "What do I owe?", "Where's my stuff?", "I'm moving out.", "What are people saying about my place?", "What else you got for rent?" } },
		Friend = { Group = "People", Name = "Somebody Downtown", Asks = { "Anybody looking at me?" } },
		Help = { Group = "People", Name = "Your people", Asks = { "What's on the shelf?", "When do I owe you?" } },
		Supplier = { Name = "Chuy (gear)", Asks = { "Where you at?", "What you paying for cans?" } },
		Ray = { Name = "Ray's Autos", Asks = { "Where's my car?", "Bring me my car.", "Bring me my other one.", "What you got on the lot?" } },
		Nando = { Name = "Nando", Asks = { "What you looking for?", "Where you at?", "Get my people out of County." } },
		Bonds = { Name = "Sal, Bail Bonds", Asks = { "Who of mine is locked up?", "Get them out. It's on me.", "Get them the best lawyer you know.", "I want to send something in." } },
		County = { Group = "People", Name = "County Jail", Asks = { "Who can I visit?", "Book me a visit.", "Accept the call." } },
		Tino = { Name = "Tino", Asks = { "You need anything?" } },
		Marv = { Name = "Big Marv", Asks = { "You need anything?" } },
		Lupe = { Name = "Lupe", Asks = { "You need anything?" } },
		Cass = { Name = "Cass", Asks = { "You need anything?" } },
		Rey = { Name = "Rey", Asks = { "You need anything?" } },
		Dee = { Name = "Dee", Asks = { "You need anything?" } },
		Fausto = { Name = "Fausto (other side)", Asks = { "What you need?", "Where you at?" } }, -- Server.Fausto
		Ozzie = { Name = "Ozzie (Terminal 4)", Asks = { "What are you paying?", "Where do I bring it?" } }, -- Server.Dock
		Hollis = { Name = "Hollis (Sol Seco)", Asks = { "Where you at?", "What you got?" } }, -- Server.GunRun
		Iron = { Group = "Customers", Name = "Somebody who needs a piece", Asks = { "Where you at?" } }, -- Server.GunRun
		Cousin = { Group = "People", Name = "Nene (cousin)", Asks = { "What should I do?", "Where's Beto?" } }, -- Server.Primer
		Teo = { Name = "Teo (Estrella del Sur)", Asks = { "What do you need?", "Where do I bring it?", "When are you there?" } }, -- Server.ShipRun
	},

	-- The corner
	Shoes = { "Shoes1", "Shoes2", "Shoes3" }, -- worst to best
	CornerAwaySeconds = 8, -- you left your corner: this long and the line goes home
	BuyerPatience = 45, -- seconds at the front of the line
	CornerHotSeconds = 75, -- nobody comes for this long after a shooting
	GunshotRange = 95, -- how far people run from a shot
	Lookouts = { -- on a payroll (Server.Lookouts): hired once, paid by themselves every in-game day
		Day = 20, -- each one, for one in-game day
		Back = 240, -- seconds until somebody takes over for one who got dropped
		Awake = 230, -- he has a body while a player is this close
		Quiet = 180, -- seconds between two warnings about the same block
		Hold = 1.3, -- how much longer a watched block takes to take
	},

	-- The neighborhood (who they are is in Server.Lives)
	PeopleBodies = 16, -- how many neighbors can be walking around for real at once
	PeopleNear = 150, -- closer than this and they get a body
	PeopleFar = 185, -- further than this and they're only a dot on the map again
	SeatHeight = 2.97, -- hips above the ground on a bench

	-- Phone orders
	OrderEvery = { 150, 300 }, -- seconds between texts
	OrderSeconds = 420, -- how long they wait
	Customers = { -- Looks = which face they have, always the same one
		Tino = { Looks = 110, Pay = 60, Octane = 0, Hello = "This Tino. Save it." },
		Marv = { Looks = 215, Pay = 64, Octane = 88, Hello = "Marv. I run the shop on Mission. I go through a lot of this." },
		Lupe = { Looks = 341, Pay = 62, Octane = 0, Hello = "Lupe. Don't call, just text." },
		Cass = { Looks = 482, Pay = 72, Octane = 94, Hello = "Cass. I race Thursdays, so don't bring me garbage." },
		Rey = { Looks = 626, Pay = 66, Octane = 90, Hello = "Rey. From the wash." },
		Dee = { Looks = 666, Pay = 60, Octane = 0, Hello = "its dee. u good people" },
	},

	-- Organizations
	OrgRanks = { "Associate", "Lookout", "Soldier", "Crew Chief", "Captain", "Underboss", "Kingpin" },
	OrgTargets = { 1500, 4000, 12000, 40000 }, -- what you bring in before you're up for the next rank (Underboss is the Kingpin's pick)
	OrgPrice = 2500, -- to start one
	OrgMaxMembers = 50,
	OrgTrial = 1500, -- money somebody in no crew makes working for one (gigs, word) before its Kingpin is asked to bring them in
	OrgCut = { 10, 30 }, -- lowest and highest cut, in percent
	OrgBossShare = 0.2, -- of the cut: to whoever runs things here
	OrgFundShare = 0.2, -- of the cut: to this server's Street Fund. The rest goes to the Vault
	OrgMaxBudget = 10000,
	OrgAmounts = { 100, 500, 1000, 5000 }, -- the money buttons
	OrgSaveSeconds = 45,
	War = {
		KosPrice = 10000, -- from the Vault, to put the word out on somebody
		KosWait = 3 * 86400, -- seconds before you can do it again
		Truce = 86400, -- how long a peace deal keeps you off each other's blocks
		PeaceMoney = 5000, -- what "they pay" or "we pay" means
		OfferSeconds = 2 * 86400, -- an offer lasts this long
		HeatSeconds = 900, -- a hit counts as "lately" this long
		HeatKills = 3, -- this many bodies between two crews and it's turning into a war
		SamePair = 300, -- dropping the same person again counts after this long
		ClaimSpeed = 0.75, -- taking a block from somebody you're at war with is faster
		MaxTies = 20,
	},

	-- Territory
	ClaimSeconds = 75, -- holding a block before it's yours (less where they know you)
	TurfGraceSeconds = 300, -- how long it stays yours after the last of you left the server
	TurfBonus = 0.1, -- buyers on your own block pay this much more

	BeatCops = 2, -- always walking the neighborhood (Server.Police)

	-- Things that happen on the street (Server.Happenings)
	EventEvery = { 70, 170 }, -- seconds between them

	-- Shops
	ShopPayDays = 3, -- in-game days between envelopes
	ShopPay = { Family = { 120, 200 }, Chain = { 320, 460 } },
	ShopFixDays = 0.6, -- a broken window gets fixed after this
	OwnerReplaceSeconds = { 90, 150 }, -- a dead owner's replacement: family opens back up (owner, Dec 19: no shop stands empty)
	ShopHelp = { Least = 90, Most = 300, Pace = 13, Stay = 30 }, -- somebody hits a shop you protect: seconds to show up (more when you're far, at Pace studs a second), and how long he stays once you're close
	TradePrices = 0.16, -- how far prices move when a shop is doing great or going under
	TroubleEvery = { 420, 840 }, -- some fool tries a shop you protect

	-- The street
	AskPrice = 40,
	Names = { { 0, "Nobody" }, { 15, "Heard of" }, { 50, "Known" }, { 120, "Feared" }, { 250, "Notorious" }, { 500, "Devil" } },

	-- Saving
	AutosaveSeconds = 60,
	SessionStaleSeconds = 900, -- a save lock older than this is treated as abandoned

	-- Security
	SpeedTolerance = 1.5, -- allowed speed = WalkSpeed x this + slack
	SpeedSlack = 8,
	TeleportDistance = 60, -- studs moved in half a second that count as a teleport
	SuspicionKick = 12, -- suspicion score that gets a player kicked (half for watched accounts)
	SuspicionDecayPerMinute = 4,
	KicksBeforeBan = 3, -- suspicion kicks within KickWindowDays that lead to a ban
	KickWindowDays = 7,
	FirstBanSeconds = 7 * 24 * 60 * 60, -- first ban: 1 week; any later ban: permanent
	MaxEarnPerHour = 60000, -- earning faster than this flags the account for review

	-- Going down before dying (Server.Down, Client.Down, DESIGN.md 13b item 8)
	Down = {
		Pool = 40, -- health while you're down: the blood you have left
		Bleed = 120, -- seconds until you bleed out with nobody shooting you
		HelpUp = 5, -- seconds holding E to get somebody back on their feet
		UpHealth = 25, -- what they get up with
		Crawl = 2.4, -- studs a second, on your belly
		DragLength = 3.2,
		Ambulance = { 45, 70 }, -- somebody called 911: seconds until it gets to you, plus Far for each 100 studs from the hospital
		Far = 4,
		Bill = { 600, 1400 }, -- the ER bill, bank first
		Treated = 60, -- your health walking out of the ER
	},

	-- Feedback
	FeedbackCooldown = 60,
	FeedbackMaxLength = 500,

	-- Districts with their own rules (names from Hoods.DISTRICTS). Heat = how much more a crime counts there
	-- (Server.Wanted), Notice = how much faster the neighbours notice what goes on in a home (Server.Suspicion).
	-- Cresta Heights: rich people call everything in (owner, 2026-12-18).
	Districts = {
		["Cresta Heights"] = { Heat = 1.75, Notice = 2 },
	},

	-- Extra admins / moderators by Roblox user ID (the game's owner is always an admin)
	Admins = {},
}
