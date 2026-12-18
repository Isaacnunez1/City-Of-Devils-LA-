--[[
	Primer: how a new player learns the game without a tutorial (owner's playtest, Dec 18).
	  * Your cousin Nene texts you on your first day (First), and answers "What should I do?"
	    with the next thing for where you are (Next, worked out in Server.Primer).
	  * The Guide app on your phone: short plain pages (Pages). Some are there from the start,
	    the rest open when you reach that part of the game (Open, checked by Server.Primer),
	    and Nene texts you when one does.
	  * One plain line under the prompt of something you've never used (Hints), until you use it.
	    Kinds: by tag on the prompt's part (Tag), by the prompt's object text (Text), or a door for rent.
	Data only. No pop-ups, no arrows, no tracker.
]]

local Primer = {}

Primer.Contact = "Cousin" -- Config.Contacts key

-- First day: { seconds after joining, text, mark Beto on the map }
Primer.First = {
	{ 8, "you out?? its Nene. you in the Flats now, by the plaza" },
	{ 18, "first thing, you broke. go see Beto by the plaza on 7th. he pays cash to run packages", true },
	{ 34, "your phone got everything. Maps if you lost, Bank for your money. I put a Guide in there too" },
	{ 52, "eat and drink something. corner stores everywhere. you go empty you get weak" },
	{ 70, "and watch the cops. do dirt where they or a camera can see and they come for you. a mask helps" },
}

-- "What should I do?": the first of these that fits (Server.Primer checks each Need)
Primer.Next = {
	{ Need = "noBeto", Text = "go see Beto by the plaza on 7th. packages. easy money", Beto = true },
	{ Need = "broke", Text = "run some packages for Beto. when you got $300 or so, get you a place" },
	{ Need = "noHome", Text = "get a place. walk up to any door that says FOR RENT. Lenny takes it out your bank every day" },
	{ Need = "noGear", Text = "Chuy behind the gas station on 7th got the gear for race fuel. a planter to start" },
	{ Need = "noCrew", Text = "you doing good. a crew gets you blocks and backup. check the Crew app, or do gigs on Night Shift" },
	{ Text = "you know more than me now lol. check the Guide" },
}

Primer.Unlocked = "put something in your Guide about %s. read it" -- %s = the page title, lowercase

-- The Guide app. Open = nil: there from the start. Otherwise the thing that opens it (Server.Primer).
Primer.Pages = {
	{ Id = "start", Title = "Getting started", Text = {
		"You start broke in The Flats, by the plaza. Nobody tells you what to do. Your phone and the people around you do.",
		"Beto, by the plaza on 7th St, pays cash to run packages. That's your first money.",
		"Your cousin Nene texts you. Text back \"What should I do?\" any time you're lost.",
	} },
	{ Id = "phone", Title = "Your phone", Text = {
		"P (or the phone in the corner) takes it out.",
		"Messages: people text you work. Tap one of the ready-made answers to text back.",
		"Maps: where you are and anything marked for you. Tap a place to pin it: a faint light shows in the sky over it until you get there. Tap the pin again to take it off.",
		"Bank: what's in the bank. Cash in hand is in your pockets (G).",
	} },
	{ Id = "alive", Title = "Staying alive", Text = {
		"The bars bottom left are health, stamina, water and food. Corner stores and food trucks sell food and water.",
		"If you die you lose everything you carry, and anybody can go through your pockets. Money in the bank stays yours.",
		"At zero health you go down first. Somebody can help you up, or you can crawl to help.",
	} },
	{ Id = "money", Title = "Making money", Text = {
		"Beto's packages: walk them to the door, or drive his van once he trusts you.",
		"Side jobs pay clean money: the docks at Terminal 4, the Taco Spot, Rust St Llantas. The Jobs app says where.",
		"Selling things you make pays a lot more, and it's dirty money. See \"Redline\".",
	} },
	{ Id = "place", Title = "Your own place", Open = "home", Text = {
		"Any door with a FOR RENT sign: walk up and rent it. The first day is paid now, then Lenny takes rent from your bank every day.",
		"Miss rent too long and you lose it, and whatever's inside goes in boxes. Text Lenny to get your stuff back.",
		"Inside your place you can set down machines and storage. Neighbors notice smells and noise, and too much brings a raid.",
	} },
	{ Id = "redline", Title = "Redline", Open = "home", Text = {
		"Redline is race fuel made from Diablo Thorn, a desert plant. Racers, chop shops and the border pay for it.",
		"Chuy, behind the gas station on 7th, sells the gear. Planter grows the pods, press turns pods into resin, canning bench fills cans.",
		"Higher octane sells for more. A refinery and a mixing drum make more of it, and better.",
		"Sell cans to people who text you, or hang shoes on the wire on a corner and buyers line up.",
	} },
	{ Id = "dirty", Title = "Dirty and clean money", Open = "dirty", Text = {
		"Money from crime is dirty. It spends the same in your pocket, but the bank only takes a little of it each week at the ATM.",
		"Rent on a warehouse, a car from the lot and anything on paper need clean money.",
		"A shop that fronts for you washes dirty money into clean, for a cut.",
	} },
	{ Id = "cops", Title = "Cops and jail", Open = "cops", Text = {
		"Cops and cameras see crimes. The stars on your phone are how badly they want you.",
		"Hands up (H) when they tell you to and it goes easier. Run and they tase or shoot.",
		"Caught: a fine, they take what's illegal, and you do time in County. Sal bails people out.",
		"Stay out of sight long enough and they lose interest. A mask keeps your face off cameras.",
	} },
	{ Id = "fair", Title = "Protection", Open = "fair", Quiet = true, Text = { -- (Server.Protection already texts)
		"When you're new, nobody can hurt or rob you. That's the small shield on the end of your health bar.",
		"Your first crime ends it for good: shooting at someone, robbing, stealing a car, anything a cop would call a crime.",
		"From then on other players can fight you, rob you and loot you when you go down. Keep your money in the bank.",
	} },
	{ Id = "guns", Title = "Guns", Open = "guns", Text = {
		"The dealer moves around and texts you where he is. Text him \"Where you stay at?\" to find him.",
		"Three guns at most on you. Right click to aim down the sights.",
		"Carrying is a crime if a cop searches you.",
	} },
	{ Id = "crews", Title = "Crews and blocks", Open = "crew", Text = {
		"A crew is a team across every server: Kingpin down to Associate. The Crew app runs it.",
		"Stand on a block long enough and it's your crew's. Shops on it pay you to be left alone.",
		"Crew Chiefs post gigs on Night Shift (Underground browser). People outside a crew earn their way in doing them.",
	} },
	{ Id = "cars", Title = "Cars", Open = "car", Text = {
		"Ray's Autos sells cars, and brings yours to you when you text him.",
		"Strangers' cars can be broken into and hotwired. Nando at the chop shop pays for them, if you aren't followed.",
		"Your trunk holds what your pockets can't.",
	} },
}

-- One line under a prompt until you've used that kind of thing.
Primer.Hints = {
	ATM = { Tag = "ATM", Text = "Money in the bank stays yours when you die." },
	Rent = { Text = "Rent it: first day now, then every day from your bank." },
	Shop = { Text = "Food and water keep your bars up. G shows your pockets." },
	Beto = { Text = "Beto pays cash to run packages. Talk to him." },
	Chuy = { Text = "Chuy sells the gear to make Redline." },
	Dealer = { Text = "Guns and rounds. He moves around." },
	Ray = { Text = "Cars. He brings yours when you text him." },
	Mirror = { Tag = "Mirror", Text = "Change your face, skin and build." },
}
Primer.ByText = { -- object text on the prompt -> hint kind
	Beto = "Beto", Chuy = "Chuy", Ray = "Ray", ["Black Market"] = "Dealer", Lefty = "Dealer", Mirror = "Mirror",
}

return Primer
