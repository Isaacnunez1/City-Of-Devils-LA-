--[[
	Primer: how a new player learns the game without a tutorial (owner's playtest, Dec 18).
	  * Your cousin Nene walks you through your first day (Story), and answers "What should I do?"
	    with the step you're on. Later she puts you on to the rest, one thing at a time (Later).
	  * The Guide app on your phone: short plain pages (Pages). Some are there from the start,
	    the rest open when you reach that part of the game (Open, checked by Server.Primer),
	    and the app's icon shows how many are new.
	  * One plain line under the prompt of something you've never used (Hints), until you use it.
	    Kinds: by tag on the prompt's part (Tag), by the prompt's object text (Text), or a door for rent.
	Data only. No pop-ups, no arrows, no tracker.
]]

local Primer = {}

Primer.Contact = "Cousin" -- Config.Contacts key

-- The first hour is one story (owner, Dec 19). One step at a time: Nene texts when a step starts
-- (Text), the place it's about has a light over it (Mark, worked out in Server.Primer), and the Guide
-- app and "What should I do?" say the same thing in plain words (Title, Now). Nobody else texts you
-- out of nowhere until it's over (Phone.settled).
-- Rich = { Text, Now }: once you can pay for what's still missing (Server.Primer), the step changes what it says.
Primer.Story = {
	{ Id = "beto", Title = "Find Beto", Text = "yo its Nene. you finally in the Flats lol. first thing, money. thats Beto right in front of you, blue jacket. talk to him, he pays cash to drop off boxes",
		Now = "Beto is on the sidewalk by the plaza on 7th, in a blue jacket. If you walked off, go to the light in the sky. Talk to him and take his boxes." },
	{ Id = "boxes", Title = "Drop off the boxes", -- (Beto writes this one himself)
		Now = "Somebody texts you an address. Take out your phone (P), open the text and tap Accept. Then go to the light (hold Shift to run) and hand the box over." },
	{ Id = "eat", Title = "Eat and drink", Text = "you got paid?? ok. get some water and something to eat before you drop. put a light over the closest store",
		Now = "Go in the store with the light over it. Buy a water and something to eat. They land in the bar at the bottom: press their number to use them. The two bars next to your health are food and water." },
	{ Id = "save", Title = "Save up for a place", Text = "now stack some money. Beto got more boxes. get to $150 and you can get your own room",
		Now = "Go back to Beto and run more boxes. You need $150 to get a room and have a little left over." },
	{ Id = "rent", Title = "Rent a room", Text = "thats enough for your own room. look for a door that says FOR RENT, theres one under the light. first day is $60",
		Now = "Walk up to the door with the light over it and rent it. It comes out of your pocket now. Lenny won't ask for more until you've sold your first cans. After that it's every day." },
	{ Id = "gear", Title = "Get a pot from Chuy", Text = "ok now real money. everybody racing out here needs fuel, and you can make it at home. Chuy got the gear, hes in the back of Diablo Freight on 7th, the big warehouse across from the gas station. go thru the shop, knock on the steel door, they know Beto so they let you in. get a clay pot, soil and a seed. like $60",
		Now = "Go up the steps into the shop at Diablo Freight, the warehouse across from the gas station on 7th, and knock on the steel door in the back. Chuy is in there. Buy a clay pot (or the raised bed: three plants), potting soil, and a seed for every plant." },
	{ Id = "plant", Title = "Plant your first Diablo Thorn", Text = "take it home. open your pockets, tap the pot and hit Set up. soil first, then the seeds, then water it",
		Now = "At your place, open your pockets (G), tap the pot and press Set up. Then use it three times: soil, seeds, water." },
	{ Id = "press", Title = "Get a press and a canning bench", Text = "it takes like 4 minutes to grow. run boxes while you wait. you need a resin press and a canning bench next, both from Chuy, plus a few empty cans",
		Now = "While it grows, run boxes for Beto. You need about $200 in all: a resin press ($100), a canning bench ($80) and a few empty cans ($3 each) from Chuy.",
		Rich = { "you got enough for the rest of the gear. go see Chuy. press, bench, and some empty cans, whatever you dont have yet", "You have the money. Go to Chuy and buy what you're still missing: a resin press, a canning bench, and an empty can for every can you want to make." } },
	{ Id = "cans", Title = "Make your first cans", Text = "almost. cut the pods when the plant's ready, put them in the press, take the resin to the bench. it needs an empty can for each one",
		Now = "Set both machines down at your place. Harvest the plant when it's grown. Pods go in the press, the resin goes in the canning bench with empty cans. Then take the cans out." },
	{ Id = "sell", Title = "Sell your first cans", Text = "look at you. take those cans to Chuy, he pays on the spot. not much, but its yours",
		Now = "Carry the cans to Chuy, in the warehouse behind Diablo Freight, and sell them. Selling Redline is a crime: once you do, people can come for you. Keep away from cops and cameras." },
}
Primer.End = "thats it, thats the game. grow, press, can, sell, then get better gear. you dont need me holding your hand no more. ill hit you up when i hear about something"
-- What to do once the story's over: the first of these you haven't done. The Guide app shows it (Title, Now),
-- and Nene says it (Says) and puts it on your map when you ask. Server.Primer checks them (NEXT).
Primer.Next = {
	{ Id = "bank", Title = "Put your money away", Says = "you walking around with way too much cash. put it in the bank, theres an ATM in the store. i marked it",
		Now = "If you die you lose all the cash on you. There's an ATM inside the stores. It only takes a little dirty money a week, so do this often." },
	{ Id = "bed", Title = "Grow three at once", Says = "get the raised bed off Chuy, its $110. three plants instead of one, same work. and get some more cans",
		Now = "Chuy sells a raised bed for $110: three plants at once. Buy three seeds, soil, and an empty can for every can you want to make. Run boxes for Beto while they grow." },
	{ Id = "corner", Title = "Sell on a corner", Says = "stop giving it all to Chuy. get the beat up high tops off him, $40, and hang them on the wire at a corner. stand there with your cans and people line up",
		Now = "Corners pay more than Chuy. Buy beat-up high-tops from him ($40), go to a spot where the wire crosses the street and hang them. Stay close with cans in your pockets: people walk up and buy. It's a crime, so leave when cops come by.",
		Got = { "you got the shoes, now hang them on the wire at a corner. i marked one. stay close with cans on you", "Go to the corner on your map and hang the shoes. Stay close with cans in your pockets: people walk up and buy. It's a crime, so leave when cops come by." } }, -- (once you have the shoes)
	{ Id = "gun", Title = "Get something to protect yourself", Says = "you selling now, so somebody gonna try you. text Lefty and ask where he at",
		Now = "Text Lefty and ask where he is. He moves around. What he sells isn't legal: keep it put away near cops." },
	{ Id = "still", Title = "Make better fuel", Says = "better octane, better money. save up for the boiler still, Chuy got it for $750. it goes between the press and the bench",
		Now = "A boiler still ($750 from Chuy) turns resin into raw Redline with more octane, and better octane sells for more. Resin goes in, raw comes out and goes in the canning bench." },
	{ Id = "car", Title = "Get a car", Says = "you need a car. go see Ray, or just take one lol",
		Now = "Ray's Autos by the plaza sells cars for clean money. With a trunk you can carry a lot more." },
	{ Id = "crew", Title = "Get with a crew", Says = "you did all this by yourself?? get some people. its all in your phone, the Crew app",
		Now = "Start a crew or join one in the Crew app. Crews hold blocks, and the shops on them pay." },
}
Primer.After = "Grow more, make better fuel, sell it for more. Open the pages below when you want to know how something works."

-- After that the rest of the city opens up, one thing at a time: the first one that fits, at most one
-- every Gap seconds of playing, through the gate (Phone.offer). Contact = whose number she gives you.
-- Nobody she hasn't told you about, and you haven't met, ever texts you.
Primer.Gap = 480
Primer.Later = {
	{ Id = "bank", Text = "dont walk around with all that cash. you die, its gone. theres ATMs inside the stores, put it in the bank" },
	{ Id = "corner", Text = "Chuys cheap. get some shoes off him and throw them on the wire at a corner. people line up and pay way more than he does" },
	{ Id = "gear", Text = "you still on the clay pot? get the raised bed. three plants at once, same work", Need = "smallPot" },
	{ Id = "gun", Text = "you should have something on you, forreal. ask for Lefty. he moves around, i gave you his number", Contact = "BlackMarket" },
	{ Id = "car", Text = "you walking everywhere?? Rays Autos by the plaza. its cheap because its stolen. dont say i said that", Need = "noCar" },
	{ Id = "chop", Text = "if you ever end up with a car that aint yours, Nando on Rust St buys them. no questions. its in your Guide, the chop shop" },
	{ Id = "meets", Text = "they take over streets at night out here and race for money. Memo runs it, i gave him your number", Contact = "Chuy", Need = "hasCar" },
	{ Id = "crew", Text = "you need people behind you. start a crew or get in one, its in your phone. crews hold blocks and the shops pay them", Need = "noCrew" },
	{ Id = "port", Text = "when you making a LOT, theres a guy Ozzie at Terminal 4. he takes whole drums. you need a truck", Contact = "Ozzie", Need = "drums" },
	{ Id = "border", Text = "somebody i know on the other side pays double for cans. Fausto. you gotta get them through the checkpoint tho. careful", Contact = "Fausto", Need = "cans" },
	{ Id = "iron", Text = "theres a guy Hollis way out in Sol Seco. sells iron by the case. dont go out there broke", Contact = "Hollis", Need = "big" },
	{ Id = "coins", Text = "theres a guy Silvio at the check cashing place, he sells coins. like internet money. sounds fake but people getting paid", Need = "big" },
}

-- The Guide app. Open = nil: there from the start. Otherwise the thing that opens it (Server.Primer).
Primer.Pages = {
	{ Id = "start", Title = "Getting started", Text = {
		"You start broke in The Flats, by the plaza.",
		"Beto, by the plaza on 7th St, pays cash to run packages. That's your first money.",
		"Your cousin Nene texts you what to do first. Text back \"What should I do?\" any time you're lost, or look at the top of this app.",
		"A light in the sky stands over the place you're headed. Maps shows the way.",
	} },
	{ Id = "phone", Title = "Your phone", Text = {
		"P (or the phone in the corner) takes it out.",
		"Messages: people text you work. Tap one of the ready-made answers to text back.",
		"Maps (M): where you are and anything marked for you. The place you're headed has a light in the sky over it. Tap a place to pin it and the light moves there. Tap the pin again to take it off.",
		"Bank: what's in the bank. Cash in hand is in your pockets (G).",
	} },
	{ Id = "alive", Title = "Staying alive", Text = {
		"Hold Shift to run.",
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
		"Any door with a FOR RENT sign: walk up and rent it. The first day is paid now, then Lenny takes rent every day: from your bank, or your pockets if that's empty.",
		"Miss rent too long and you lose it, and whatever's inside goes in boxes. Text Lenny to get your stuff back.",
		"Inside your place you can set down machines and storage. Neighbors notice smells and noise, and too much brings a raid.",
	} },
	{ Id = "redline", Title = "Redline", Open = "home", Text = {
		"Redline is race fuel made from Diablo Thorn, a desert plant. Racers, chop shops and the border pay for it.",
		"Chuy sells the gear, in the warehouse behind Diablo Freight on 7th. Knock on the steel door in the shop, or pull your car up to the gate round the back, on Mission, and load your trunk inside. They open for people Beto vouches for, people with a name, or real money, never with cops after you. A pot or a raised bed grows the pods, a press turns pods into resin, a canning bench fills cans.",
		"Higher octane sells for more. A refinery and a mixing drum make more of it, and better.",
		"Sell cans to people who text you, or hang shoes on the wire on a corner and buyers line up.",
	} },
	{ Id = "dirty", Title = "Dirty and clean money", Open = "dirty", Text = {
		"Money from crime is dirty. It spends the same in your pocket, but the bank only takes a little of it each week at the ATM.",
		"Rent on a warehouse, a car from the lot and anything on paper need clean money.",
		"A shop that fronts for you washes dirty money into clean, for a cut.",
	} },
	{ Id = "cops", Title = "Cops and jail", Open = "cops", Text = {
		"Cops and cameras see crimes. The stars over your health bar are how badly they want you, one to four.",
		"Red stars: they see you. Blinking stars: they lost you and they're looking around.",
		"To lose them, get out of sight and keep going. Far away or in another neighborhood they give up sooner.",
		"Cops get tired when they run. Corners, alleys and fences buy you time, and new clothes help.",
		"Hands up (H) when they tell you to and it goes easier. Run and they tase or shoot.",
		"Caught: a fine, they take what's illegal, and you do time in County. Sal bails people out.",
		"With three or four stars cameras give you away too. A mask keeps your face off them.",
		"Bare hands leave prints on cars and doors. Put gloves on first: your pockets (G), Clothes. Clothes shops sell them.",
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
	{ Id = "crews", Title = "Start a crew", Open = "done", Steps = true, Text = {
		"Have $2,500. Open the Crew app, type a name, press Start it.",
		"Bring people in: Crew app, \"Bring somebody in\". They have to be in the city with you.",
		"Everything they earn sends a cut up to the crew. Better people move up in rank.",
		"Now take a street. See \"Take over a street\".",
	} },
	{ Id = "streets", Title = "Take over a street", Open = "done", Steps = true, Text = {
		{ "Buy shoes from Chuy, in the back of Diablo Freight. Beat-up high-tops are $40.", Go = "Chuy", Say = "Take me to Chuy" },
		{ "Go to a corner where a wire crosses the street and hang them.", Go = "Wire", Say = "Show me a corner" },
		"Stay on the block about a minute with your crew's name on you. Anybody from another crew standing there stops the clock.",
		"It's yours. Buyers line up at the shoes: keep cans in your pockets.",
		"Talk to the shop owners on it: \"You need protection around here.\" If they say no, lean harder.",
		"Come back every day for the envelope. The Crew app says which shops are ready.",
	} },
	{ Id = "chop", Title = "The chop shop", Open = "done", Steps = true, Text = {
		"Nando buys stolen cars. $110 for a beater, up to $600 for a van. He pays half more for the kind he's looking for.",
		{ "Get a lockpick from a pawn shop or an auto parts store, $45. It's quieter than smashing the window.", Go = "Parts", Say = "Show me where" },
		"Find a parked car, break in, then hotwire it.",
		{ "Drive it to Nando's Tires on Rust St and park on the pad out back. Lose the cops first.", Go = "Nando", Say = "Take me to Nando" },
		"Get out and talk to him. Be quick: after about 2 minutes cops have the plates and he pays less.",
		"He builds hidden compartments into your own car too.",
	} },
	{ Id = "cars", Title = "Cars", Open = "car", Text = {
		"Ray's Autos sells cars, and brings yours to you when you text him.",
		"Strangers' cars can be broken into and hotwired. Nando at the chop shop pays for them, if you aren't followed.",
		"A beat up car loses power, smokes, then dies. Drive it into the open bay at Lalo's, get out and talk to him. He fixes any car, for cash.",
		{ "If it doesn't start anymore, text Ray. He tows it to you fixed.", Go = "Lalo", Say = "Take me to Lalo's garage" },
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
	Knock = { Text = "Somebody's behind it. Knock and see if they open." },
	Dealer = { Text = "Guns and rounds. He moves around." },
	Ray = { Text = "Cars. He brings yours when you text him." },
	Lalo = { Text = "Fixes cars. Pull into the bay first." },
	Mirror = { Tag = "Mirror", Text = "Change your face, skin and build." },
}
Primer.ByText = { -- object text on the prompt -> hint kind
	Beto = "Beto", Chuy = "Chuy", ["Steel door"] = "Knock", Ray = "Ray", Lalo = "Lalo", ["Black Market"] = "Dealer", Lefty = "Dealer", Mirror = "Mirror",
}

return Primer
