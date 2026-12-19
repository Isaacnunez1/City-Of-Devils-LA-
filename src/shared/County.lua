--[[
	County: the jail. How long you get, what it costs to get out, and who's in
	there with you. Data only: Server.Jail runs it. Time only counts while you play.
]]

return {
	Name = "County Jail",
	First = 1 / 3, -- of it, the first time anybody ever sends you here
	Sentence = { 15 * 60, 30 * 60, 60 * 60, 120 * 60 }, -- seconds, by how badly they wanted you
	Bail = { 600, 1800, 5000, 12000 }, -- goes down as you do your time
	LeastBail = 0.25, -- but never under this share of it

	-- One load: how long it takes, seconds off your time, dollars. Most = the biggest share of a
	-- sentence that laundry can ever take off (after that it's just the money).
	Fold = { Hold = 8, Off = 10, Pay = 3, Most = 1 / 3 },

	Phone = 120, -- a smuggled one
	Cutters = 250,
	DrainHold = 10, -- seconds to get the grate open
	GuardSees = 46,
	CaughtAdds = 5 * 60,

	GuardPrice = 3000, -- to lose some of your paperwork, once
	GuardOdds = 0.6,
	GuardOff = 0.2, -- share of what's left
	GuardAdds = 60, -- if you asked the wrong one

	-- Jail jobs (Server.Jail): pots in the kitchen (part PotSink), the mop (MopBucket, then wet spots
	-- MopSpot one by one), the book cart (BookCart, then a request slip on a cell's bars), the clippers
	-- (BarberChair: somebody sits down, you cut). Pay goes on your books, time off counts against
	-- the same share of a sentence as laundry. Stops = how many spots one round is.
	-- Trustee: after this many jobs (laundry loads count), better pay, a bigger share of time off and
	-- the trustee shirt.
	Jobs = {
		Pots = { Hold = 8, Pay = 4, Off = 10 },
		Mop = { Stops = 4, Hold = 3, Pay = 6, Off = 18 },
		Cart = { Stops = 4, Hold = 1.5, Pay = 6, Off = 18 },
		Barber = { Hold = 6, Pay = 4, Off = 10, Wait = 8 },
		Shut = { Lockdown = true, Count = true, Locked = true },
		Trustee = { After = 12, Pay = 1.5, Most = 0.45 },
		Lines = {
			Pots = { "Scrape 'em, don't just wet 'em.", "Rinse is free. Soap ain't.", "Lou sees a dirty pot, you hear about it." },
			Mop = "Mop's yours. Wet floor over by %s. Then the next one.",
			Cart = "Cart's yours. Slips on the bars mean somebody wants a book.",
			Done = "That's the round. $%d on your books%s.",
			Shut = "Not now. Everybody's on their door.",
			Busy = "You're already on a job.",
			Theirs = "That's somebody else's.",
			Empty = "Nobody in the chair. Stand by it, somebody'll sit down.",
			Thanks = { "Clean. Appreciate you.", "Line it up the same next time.", "Not bad. Not bad at all.", "Finally. Somebody in here can cut." },
			Trustee = "Okafor says you're a trustee now. Better pay, more time off. Don't make him regret it.",
		},
	},

	-- The yard (Server.Yard, places from JailBuilder J.games): no stakes, bragging rights only.
	-- Hoop: one ball, shoot from where you stand (Remotes.Yard "shoot"); odds fall off with distance.
	-- A game to To against an inmate, by ones, possession changes every shot, chalked on the wall.
	-- Lift: a set of curls or pull-ups; every Every sets adds Step to your punches, up to Most (saved
	-- as data.Lift, player attribute Strong). Handball: a rally against the wall, each return faster.
	Yard = {
		Open = { Yard = true, Free = true },
		Hoop = { To = 7, Best = 0.78, Worst = 0.12, Drop = 0.028, Them = 0.45, Leave = 60, Turn = 3 },
		Lift = { Hold = 6, Every = 10, Step = 0.02, Most = 0.2 },
		Handball = { Out = 0.5, Back = 0.55, Window = 1.3, Faster = 0.04, Least = 0.55 },
		Lines = {
			Shut = "Yard's closed.",
			Taken = "Somebody's got the ball.",
			Challenge = { "You want to run one? To seven, by ones.", "Check ball. Let's see it." },
			TheyScore = { "Cash.", "Get that weak stuff outta here.", "Count it." },
			TheyMiss = { "Rim's crooked, man.", "That's a foul. That was a foul.", "Rattled out." },
			YouScore = { "Lucky.", "Okay, okay.", "Do that again." },
			Won = { "Good game. Don't tell nobody.", "Run it back tomorrow." },
			Lost = { "Seven. Go sit down.", "Come back when you got a jumper." },
			Quit = "Ball don't lie. You walked off.",
			Set = "Set done. %d so far.",
			Stronger = "You're getting stronger. Hands hit harder now.",
			Strongest = "That's about as strong as you'll get in here.",
			Rally = "Rally of %d.",
			Record = "Rally of %d. That's the best on the wall.",
		},
	},

	-- The dayroom tables, the library shelf and the letter desk (Server.Tables, JailBuilder J.tables).
	-- No stakes, ever: dominoes and chess are for bragging rights (saved as data.Tables).
	Tables = {
		Open = { Free = true, Yard = true }, -- when the dayroom's yours
		Hand = 7, -- dominoes each
		Most = 4, -- tiles offered in the talk box at once (it holds 5 choices)
		Think = { 1.2, 2.4 }, -- how long the other side takes, seconds
		-- chess: three stretches of the game, you pick how to play each. Attack beats Trade, Trade beats
		-- Hold, Hold beats Attack. Every player across the table leans one way (Lean), and says so.
		Styles = { Attack = "Trade", Trade = "Hold", Hold = "Attack" }, -- [style] = what it beats
		Lean = 0.6, -- how often they play their way
		Book = 0.15, -- reading the chess book: the even games go your way this much more often
		Players = {
			{ Lean = "Hold", Tell = "Word is %s never comes at you. He waits." },
			{ Lean = "Attack", Tell = "Word is %s goes for your king from move one." },
			{ Lean = "Trade", Tell = "Word is %s trades everything off. Hates a messy board." },
		},
		Lines = {
			Shut = "Tables are for free time.",
			Taken = "Somebody's already on that table.",
			Dom = { "Shuffle 'em up. Seven each.", "You know how to play? Match the ends. Don't hold up the game.", "Sit down. I'll take it easy on you. I won't." },
			Chess = { "Sit. White goes first, that's you.", "You play? Let's see.", "Set 'em up. No touch-move complaints." },
			Slap = { "Bam.", "Play.", "Your go.", "Mm-hm.", "Domino's about to happen." },
			Draws = { "Boneyard.", "Gimme one.", "Nothing. I'm drawing." },
			Knock = { "I knock.", "Can't go. Your go." },
			DomWon = { "Out. That's game.", "Domino. Count 'em." },
			DomLost = { "Aight, you got me.", "Lucky hand. Run it back sometime." },
			Blocked = "Nobody can go. Lowest hand takes it.",
			Phases = { "The opening.", "The middle game.", "The end of it." },
			Moves = {
				Attack = { "You push a pawn up and bring the queen out early.", "You throw your knights at his side of the board." },
				Trade = { "You swap pieces off, one for one.", "You trade queens and clean up the board." },
				Hold = { "You castle and sit tight.", "You keep your pawns in a wall and wait." },
			},
			YouAhead = { "That worked. He's looking at the board a long time.", "You came out of that a piece up." },
			TheyAhead = { "He saw it coming. You're down a piece.", "That went his way." },
			Even = { "Nothing in it. Even.", "Back and forth. Still even." },
			Checkmate = "Checkmate. He knocks his king over.",
			Mated = "He says \"mate\" quiet. That's the game.",
			Draw = "Neither of you can win it. Draw.",
			Wins = "That's %d win%s at the tables.",
			Quit = "You get up from the table.",
		},
	},
	Library = {
		Open = { Free = true, Yard = true },
		Hold = 8, -- seconds a chapter takes
		-- Learn = what finishing a book gives you (player attribute Read<Key>): Locks makes picks snap
		-- less (Server.Theft), Chess helps your even games, Money lets you wash a bit more a week (ATMs).
		Books = {
			{ Key = "Locks", Name = "Locks and How They Fail", Chapters = {
				"Pin tumblers: five little pins, and every one has to sit right at the same time.",
				"Tension's the whole thing. Too much and the pins bind. Too little and they drop.",
				"Cheap locks have sloppy pins. You can feel them set if you go slow. Your picks will snap less now.",
			} },
			{ Key = "Chess", Name = "The Endgame, Simply", Chapters = {
				"A king in the endgame is a fighting piece. Walk him to the middle.",
				"Two rooks on the same rank do more than a queen on her own.",
				"When it's even, the player with a plan wins. You'll win more of the close ones now.",
			} },
			{ Key = "Money", Name = "Bookkeeping for Small Business", Chapters = {
				"Every dollar in has to come from somewhere on paper.",
				"Steady deposits look like a business. Big ones look like a question.",
				"A clean ledger is a quiet ledger. You can put a little more through the bank each week now.",
			} },
		},
		Lines = {
			Shut = "The shelf's for free time.",
			Pick = "A shelf of beat-up paperbacks. Somebody wrote names in all of them.",
			Chapter = "Chapter %d of %d. %s",
			Done = "You've read that one cover to cover.",
		},
		Money = 1.15, -- how much more the bank lets through a week once you've read the money book
	},
	Letters = {
		Stamps = 1, -- what a letter costs
		Nene = { Wait = 90, Books = 10 }, -- she writes back once a stay, with a little on your books
		To = {
			{ Key = "Nene", Name = "Write to Nene", Says = "You write Nene a page about the food and the noise." },
			{ Key = "Crew", Name = "Write to your crew", Says = "You write the crew a page. Keep it short. They read the mail in here." },
		},
		Crew = { -- what your crew gets (Orgs.tellId), pick one
			{ Key = "Books", Name = "\"Put something on my books\"", Text = "A letter from %s in County: \"Put something on my books. Bank app, jail books.\"" },
			{ Key = "Hold", Name = "\"Hold it down\"", Text = "A letter from %s in County: \"Hold it down out there. I'll be back.\"" },
			{ Key = "Good", Name = "\"I'm good in here\"", Text = "A letter from %s in County: \"I'm good in here. Don't worry about me.\"" },
		},
		Back = { "A letter from Nene: \"Mom says eat something. I put $%d on your books. Don't make me do this again.\"", "A letter from Nene: \"Everybody asks about you. I put $%d on your books. Stay out of trouble in there.\"" },
		NoStamps = "You need stamps. The commissary window has them.",
		NoCrew = "You're not in a crew.",
		Sent = "Sealed and in the mail slot.",
	},

	VouchLoads = 6, -- loads folded before the old man puts in a word
	VouchPay = 1.15, -- what that's worth when you sell to Chuy

	Inmates = {
		{ Key = "Deacon", Name = "Deacon", Seed = 9, Lines = {
			"Laundry's on the wall over there. Every load you fold, they knock a little off. That's the only honest thing in here.",
			"Want work? Pots in the kitchen, the mop by the chow hall door, the book cart by the release window, or the clippers if you're any good. Work enough, they make you a trustee.",
			"Bail window's next to the phones. It gets cheaper the longer you sit.",
			"Guards walk the same way every time. Took me a year to notice.",
			"Nobody in here did it. Ask anybody.",
		} },
		{ Key = "Wires", Name = "Wires", Seed = 31, Lines = { "Want to call somebody without them listening?" } },
		{ Key = "Tito", Name = "Big Tito", Seed = 47, Lines = { "You looking at something? Or you looking FOR something?" } },
		{ Key = "Cruz", Name = "Old Man Cruz", Seed = 58, Lines = { "Sit down. You're blocking my sun." } },
		{ Key = "Rooster", Name = "Lil Rooster", Seed = 73, Lines = {
			"My cousin said he'd bail me out Tuesday. He didn't say which Tuesday.",
			"I got four months left. Four! For a car that wasn't even nice.",
			"There's a drain behind the handball wall. I'm just saying there's a drain.",
		} },
		{ Key = "Moses", Name = "Moses", Seed = 90, Lines = {
			"Fifty a day. Push-ups, not dollars.",
			"Keep your cash in your sock and your mouth shut.",
			"You got a crew? Use the phone. They can pay your way out.",
		} },
		{ Key = "Smiley", Name = "Smiley", Seed = 104, Lines = { "Don't let the name fool you.", "Tito's table. You eat there when he says." } },
		{ Key = "Junebug", Name = "Junebug", Seed = 119, Lines = { "I grew up two streets off Kingsdale. Cruz knew my grandpa.", "Flats table's the one by the wall. Ask Cruz, not me." } },
	},

	-- People inside (Server.Inside): three groups by where in the city you're from, made up, no real
	-- gangs, colors or signs. Each has a shot-caller and a table in the chow hall (Chow spot attribute
	-- Table). Respect inside is saved as data.Inside.Respect; part of what you earned on a stay goes to
	-- your street reputation when you walk out. A favor for a shot-caller gets you a number outside.
	Inside = {
		Groups = {
			Flats = { Name = "the Flats", Boss = "Cruz", Members = { "Rooster", "Junebug" }, Table = 1 },
			Ceniza = { Name = "Ceniza", Boss = "Tito", Members = { "Smiley" }, Table = 2 },
			Harbor = { Name = "the Harbor", Boss = "Moses", Members = { "Wires" }, Table = 3 },
		},
		Levels = { { 0, "new" }, { 10, "known" }, { 25, "respected" }, { 50, "somebody" } },
		Join = 10, -- respect before your own neighborhood's shot-caller lets you sit with them
		JoinOther = 25, -- and before a group from somewhere else does
		-- Where you're from: the district of the first place you rent. No place = nobody's.
		From = {
			["The Flats"] = "Flats", Kingsdale = "Flats",
			["Barrio Ceniza"] = "Ceniza", ["Jade Row"] = "Ceniza", ["Cresta Heights"] = "Ceniza",
			["Industrial Belt"] = "Harbor", Downtown = "Harbor",
		},
		-- Your name walks in before you do: street reputation (Config.Names steps) -> respect you
		-- start a stay with, at least. A floor, not a gift: it never adds to what you already have.
		Arrive = { { 0, 0 }, { 15, 4 }, { 50, 10 }, { 120, 18 }, { 250, 26 }, { 500, 40 } },
		Rank = { { 5, 6 }, { 7, 12 } }, -- crew rank (Captain and up, Kingpin) adds this to the floor
		Kite = 15, -- street reputation before your own shot-caller sends for you
		-- Rent: somebody with no group and little respect gets asked to pay, once a stay, at a free hour.
		Rent = { Pay = "Soup", Price = 2, Below = 10, Chance = 0.7, Wait = { 6, 20 }, Answer = 25 },
		Gain = { Hoops = 2, Tables = 1, Fight = 3, Favor = 4, Job = 0.25 }, -- what each is worth
		Lose = { Table = 2, Lost = 1 }, -- sitting at a table that isn't yours, getting knocked out
		Carry = 0.5, -- of what you earned in a stay, how much the street hears about when you walk out
		CarryMost = 25, -- street reputation from one stay, at most
		Warn = 60, -- seconds between being told off for sitting at somebody's table
		Favors = { -- [boss] = what they want, once a stay, and the number you get
			Cruz = { Item = "Soup", Count = 3, Ask = "My knees don't do the commissary line no more. Three soups and I'll owe you.", Done = "Good. You know Ray, at the car lot? He's my sister's boy. Tell him Cruz sent you. He takes ten off.", Number = "Ray at the car lot takes 10% off for you.", Off = 0.1 },
			Tito = { Item = "Coffee", Count = 2, Ask = "Two coffees. Don't ask me what for.", Done = "Nando at the yard owes me. I'll let him know you're good. He'll pay you right for what you bring him.", Number = "Nando pays you 15% more for cars you bring him.", More = 0.15 },
			Moses = { Item = "Stamps", Count = 3, Ask = "Three books of stamps. I write my daughter every week.", Done = "Beto's my cousin's kid. I'll tell him you're solid. He'll give you better work.", Number = "Beto trusts you more now.", Trust = 10 },
		},
		Lines = {
			Hello = { "Where you from?", "You new? Everybody's new once.", "Watch where you sit at chow." },
			Known = "I heard about you.",
			Respected = "People talk about you in here. Good things, mostly.",
			Boss = "Where you from? This table's %s.",
			Brother = { "We good.", "Sit with us at chow.", "Anybody gives you trouble, you tell me." },
			Ask = "Can I eat at your table?",
			Need = "Anything you need?",
			Business = "Something else",
			Welcome = "Sit with us. Anybody bothers you, they bother me.",
			NotYet = "Nobody knows you yet. Do something first.",
			Other = "You already eat with %s. Stay there.",
			Have = "Here. %d %s.",
			Missing = "Come back when you got it.",
			Owed = "We're good. I don't forget.",
			Wrong = { "That seat's taken. Don't sit there again.", "You lost? That's not your table.", "Get up. Now." },
			Heard = "People in here already know your name.",
			Kite = "A kite comes down the tier, folded small. From %s: \"Heard you landed. You eat with %s. Nobody touches you.\"",
			Homies = "There's %s people in here. Their shot-caller is %s.",
			Crew = "%s from your crew is in here too.",
			War = "%s is in here, and your crews are at war. Nobody's gonna split you up. Watch your back.",
			Rent = {
				Ask = { "You new? Everybody pays rent in here. Two soups.", "Nobody vouched for you. That means you pay. Two soups.", "Rent's due, new guy. Two soups and nobody bothers you." },
				Pay = "Pay two soups",
				Refuse = "\"I don't pay nobody.\"",
				Broke = "\"I got nothing.\"",
				Paid = { "Smart. You're good for now.", "See? Easy. Nobody touches you." },
				NoSoup = "You don't got two soups. Then you got hands. Let's see 'em.",
				Fight = { "Then let's see.", "Wrong answer.", "Okay. We do it the other way." },
				Took = "%s took what you had.",
				Won = "Nobody's asking you for rent again.",
			},
			Level = "People inside see you as %s now.",
			Carried = "Word from County got out before you did.",
		},
	},

	-- Trouble (Server.Trouble): beef with a group builds up (knocking out their people); past Hit
	-- they put a hit on you: two of them, one with a blade, at a free hour when no CO is looking.
	-- Fights between groups build tension; past Riot the dayroom or the yard goes off, and either one
	-- puts the whole place on lockdown: everybody on their bunk, COs in helmets, every cell tossed.
	Trouble = {
		Beef = { Knock = 2, Hit = 4 }, -- per group, per stay: a knockout of one of theirs adds Knock
		Hit = {
			Wait = { 25, 70 }, -- seconds after it's put on you before they move
			When = { Free = true, Yard = true, Chow = true },
			Warn = 0.6, -- if you're with a group, chance your own people send word first
			-- Floor: a stab never takes you under this; you limp for Limp seconds instead of dying
			Stab = { Damage = { 18, 26 }, Gap = { 0.8, 1.3 }, Count = { 3, 5 }, Reach = 4, Floor = 6, Limp = 120 },
			Break = 7, -- seconds before the COs pile in
		},
		Riot = {
			Tension = 6, -- between two groups: past this, it goes off
			Add = { Knock = 2, Hit = 4 },
			Seconds = 30,
			Cool = 60, -- seconds for tension to drop by one
		},
		Lock = { Seconds = 150, Walk = 20, Range = 8 },
		Lines = {
			Warn = "A kite from %s, folded small: \"Word is %s put something on you. Stay where the COs can see you.\"",
			Go = { "Now!", "Get him!", "This is for %s." },
			Break = { "Break it up! Break it up!", "Get on the ground! Everybody down!", "Drop it! Drop it now!" },
			Stabbed = "You got stuck. Somebody from %s.",
			Survived = "You're still standing. People saw that.",
			Riot = { "It's going down!", "Ey! %s! Let's go!", "They want it? Let's go!" },
			Alarm = "The alarm's going: %s and %s are at it in the %s.",
			Locked = "Lockdown. Get on your bunk before they put you there.",
			Walked = "Two COs walk you to your cell. Hard.",
			Over = "Lockdown's over. The tier opens back up.",
			Done = "They're done with you. For now.",
		},
	},

	-- The hole (Server.Hole): the disciplinary block behind the cell block (JailBuilder J.hole, spots
	-- Hole, one per cell). Two COs cuff you and walk you there for a blade found at a shakedown, a
	-- knockout a CO saw, or being in a riot. Your sentence keeps running; the hole time doesn't add
	-- to it. No phone (they strip you on the way in), no yard, no jobs, no table: a tray through the
	-- slot at chow and voices through the vent. Doing it quiet earns a little respect.
	Hole = {
		Time = { Blade = 240, Fight = 150, Riot = 200, Escape = 300 }, -- seconds in the box, by why
		Respect = 4, -- for doing your time in it
		Walk = 2.5, -- seconds of "cuff up" before they move you
		Leash = 5, -- studs from the middle of your box before you're put back (you can't really leave)
		Voice = { 50, 110 }, -- seconds between voices through the vent
		Lines = {
			Cuff = { "Cuff up. You're going to the box.", "Turn around. Hands behind your back.", "That's it. You're done out here. The hole." },
			Sent = {
				Blade = "They found the blade. Strip search, paper gown, and the hole for %s.",
				Fight = "A CO saw you put him down. The hole for %s.",
				Riot = "You were in it when it went off. The hole for %s.",
				Escape = "You tried to walk out of County. The hole for %s.",
			},
			Phone = "They found the phone on the strip search.",
			Tray = { "The slot drops open. A tray slides in: cold, but it's food.", "Tray through the slot. The CO doesn't look at you.", "The slot bangs. Chow, if you can call it that." },
			Vent = {
				'Through the vent: "Ey, new guy. What they got you for?"',
				'Through the vent: "Keep your head right in here. It messes with you."',
				'Through the vent: "Anybody got the time? ... Nobody? Cool."',
				"Somebody down the row is kicking his door. A CO yells. It stops.",
				"Through the vent: \"Do push-ups. Count 'em. It's the only thing that keeps you sane.\"",
				"Through the vent, somebody's rapping to himself, slow. You can't make out the words.",
				'Through the vent: "They say you got a long time in here, homie? Me too."',
				"The light buzzes. The ventilation hums. That's it. That's the whole day.",
			},
			Out = "The door racks open. \"Let's go. Back to your house.\" You did your time in the box.",
		},
	},

	-- Calls and visits (Server.Visits). Calls: collect, from the payphones by the release window, to
	-- your crew, your friends, or anybody who visited you. It rings on their phone (contact County);
	-- they pay to accept, and then the two of you talk in a private chat line while you hold the
	-- receiver. Visits: anybody outside can book one through the same contact (nobody with a
	-- warrant). The County 9 bus drops them at the visitor door; they check in at the window,
	-- and the CO brings you to the other side of the glass. No contact: you talk through the phone.
	Calls = {
		Cost = 2, -- what accepting costs the one outside
		Seconds = 90, -- how long a call lasts
		Ring = 45, -- seconds they have to accept
		Reach = 7, -- studs from the payphone the cord lets you go
		Lines = {
			Pick = "Collect calls only. Who are you calling?",
			Nobody = "There's nobody to call. Your crew, your friends and anybody who came to see you would be on the list.",
			Busy = "Somebody's already on a call with them.",
			Ring = "Collect call from an inmate at Los Diablos County Jail: %s. This call may be monitored and recorded. To accept the charges ($%d), text back \"Accept the call.\"",
			Waiting = "It rings. A recording tells them who's calling.",
			NoAnswer = "Nobody accepted. The line clicks dead.",
			Start = "You're on the line with %s. Talk in the chat; only the two of you hear it. %d seconds.",
			Warn = "\"You have thirty seconds remaining.\"",
			Over = "\"This call has ended.\" The line goes dead.",
			Cord = "You let go of the receiver. The call drops.",
			Broke = "You need $%d to accept the charges.",
			Stale = "There's no call waiting for you.",
		},
	},
	Visit = {
		Seconds = 150, -- the visit, once you're both at the glass
		Window = 300, -- seconds to check in after booking
		Ride = 12, -- the bus ride out
		Lines = {
			Who = "Inmates you can see today: %s.",
			NoOne = "Nobody's in County right now. Check back.",
			Booked = "Visit booked with %s. The County 9 bus will drop you at the visitor door. Check in at the window inside within five minutes.",
			Warrant = "You have an active warrant. Visiting is denied. (Don't come here.)",
			Hole = "%s is in discipline. No visits right now.",
			Already = "You already have a visit booked.",
			Ride = "The County 9 bus. A long ride out past the city.",
			Gone = "%s isn't here anymore. Visit cancelled.",
			Check = "Name? ... Booth %d. Have a seat. They'll bring him out.",
			NotBooked = "You're not on the list today. Book through the County number.",
			Late = "Your visit window closed. Book again.",
			Called = "Visit! %s, you got a visitor. Let's go.",
			Start = "Booth %d. Pick up the phone: talk in the chat, only the two of you hear it. %d seconds.",
			Over = "Time. Visit's over.",
			Left = "They walked away from the glass. Visit's over.",
			Home = "The County 9 stops out front if you need a ride back.",
		},
	},

	-- Breaking out (Server.Breakout). The laundry truck backs up to the dock in the block's north
	-- wall a few times a day (Hours, by the jail clock) and waits there. Climb in the canvas cart
	-- by the door while no CO is looking and you go out under the sheets. The gate searches the
	-- load: they find most people, a trustee less, and almost nobody if somebody outside paid the
	-- driver (Nando, $Price, for somebody in their crew or a friend). Caught: time added and the
	-- hole. Out: dropped in the city with every cop looking (crime Escape).
	Breakout = {
		Laundry = {
			Hours = { 10, 15, 19.5 },
			Stay = 75, -- seconds at the dock
			Hold = 3, -- seconds to climb in
			Search = 0.6, -- chance they find you at the gate
			Trustee = 0.35, -- a trustee's carts don't get looked at as hard
			Fixed = 0.08, -- the driver's been paid
			Ride = 14,
			Adds = 600, -- seconds added when they catch you
			Price = 3000, -- what Nando wants
			Lines = {
				Here = "The laundry truck's backing up to the dock. Beep. Beep. Beep.",
				Gone = "The laundry truck pulls out.",
				NoTruck = "Just dirty sheets. No truck at the dock.",
				Seen = "A CO's looking right at you. \"Out of the cart. Now.\"",
				In = "You're under the sheets. It stinks. Somebody pushes the cart.",
				Gate = "The truck stops at the gate. Voices. Somebody's poking the load with a stick.",
				Found = "\"Got one!\" The sheets come off. A flashlight in your face.",
				Caught = { "Out of the cart! Hands where I can see them!", "You think you're the first one to try that?" },
				Out = "The truck rolls. A long time. When the doors open, it's an alley in the city.",
				Escaped = "You're out. They know it. Every cop in the city has your face.",
				Kite = "A kite, folded small: \"The laundry man's been taken care of. Get in the cart when the truck's at the dock.\"",
				Ask = "Who you getting out?",
				Nobody = "Nobody of yours is in County. Ask me when somebody is.",
				Done = "Done. The laundry driver owes me. %s gets in the cart when the truck's at the dock. That's on him.",
				Short = "$%d. Cash. The driver don't take promises.",
				Already = "That one's already set up. Tell him to move.",
			},
		},
	},

	-- The infirmary (Server.Infirmary, JailBuilder J.infirmary, off the yard's west wall). Sick call at
	-- the counter: Nurse Paz patches up anybody under Hurt of their health. Under Bad (a stabbing, a
	-- bad beating), or going down anywhere inside, is a transfer: a dark van ride to County General in
	-- the city, cuffed, with one deputy at the curtain for Stay seconds. Walk more than Leash studs
	-- while he's watching and he takes you down; get Gone studs away while he isn't (his break, or
	-- somebody from outside put him down) and you're out (crime Escape). Your crew hears where you are.
	Infirmary = {
		Hurt = 0.75, -- under this share of your health, she treats you
		Bad = 0.35, -- under this, or limping from a blade, she writes you out to the hospital
		Treat = 6, -- seconds at the counter
		Again = 90, -- seconds between sick calls
		Ride = 8, -- each way, in the van
		Stay = 150, -- seconds at County General
		Break = { 35, 80 }, -- when the deputy steps away, seconds after you get there
		Away = 20, -- how long he's gone
		Leash = 8,
		Gone = 70,
		Adds = 600, -- seconds added when they catch you running
		Seed = 412, -- the deputy's face
		Lines = {
			Fine = "You look fine to me. Drink some water. Next.",
			Again = "I just saw you. Come back if it gets worse.",
			Closed = "Sick call's closed during lockdown.",
			Patch = "Sit still. This is gonna sting.",
			Done = "There. Keep it clean and keep your hands to yourself.",
			Walked = "You walked off before she was done.",
			Send = "That's not a band-aid thing. I'm writing you out to County General. Deputy'll take you.",
			Carried = "Everything goes grey. Somebody's yelling \"Man down!\" Hands under your arms.",
			Ride = "Cuffed to a bench in the back of a sheriff's van. Nobody talks.",
			There = "County General. They cuff you to the gurney rail and a deputy takes the curtain.",
			Watch = { "Don't even think about it.", "Sit tight. Doc's coming.", "I can run faster than you on your best day." },
			Break = "The deputy's radio crackles. He steps out to take it.",
			Back = "The deputy's back at the curtain.",
			Grab = { "Hey! HEY! Get on the ground!", "Where you think you're going?" },
			Caught = "Tackled before the doors. They add time, and the hole when you get back.",
			Escaped = "Out the side door of County General in a jail shirt. They know by now.",
			Patched = "Stitched, taped and back in the van. Back to County.",
			Heard = "%s got taken from County to County General. One deputy on him.",
		},
	},

	-- Faces from outside (Server.Faces): somebody from the street who remembers you (data.Known,
	-- L = how much they like you) got picked up too. A grudge comes at you when no CO is looking;
	-- a friend looks out for you. One per stay at most, never a woman (this is the men's block).
	Faces = {
		Grudge = -25, -- like at or under this: they want you
		Friend = 30, -- at or over this: they owe you
		Chance = 0.65, -- that somebody you know is inside when you are
		Wait = { 15, 40 }, -- seconds after booking before you see them
		Jump = { After = { 40, 110 }, Range = 30, When = { Free = true, Yard = true, Chow = true } },
		Squash = { Pay = "Soup", Price = 3, Respect = 25 }, -- what ends it without a fight
		Gift = { { "Soup", 2 }, { "Coffee", 1 } },
		Lines = {
			SawGrudge = "A face from the street: %s. He's already looking at you.",
			SawFriend = "A face from the street: %s. He nods at you like family.",
			Grudge = { "You remember me? 'Cause I remember you.", "Not so tough without your people, huh?", "I been waiting on this since the day you ran up on me." },
			Talk = "You got some nerve walking up on me.",
			Sorry = "\"My bad. It was business.\"",
			Pay = "Give him three soups",
			Square = "\"Then let's handle it.\"",
			SorryNo = "Business. Yeah. Here's mine.",
			SorryYes = "Everybody in here knows your name. Fine. We're done. Don't let me see you twice.",
			Paid = "Three soups. That's what I'm worth to you? Fine. We're even.",
			Broke = "You ain't even got it. Figures.",
			Squashed = "It's squashed with %s.",
			Won = "%s won't look at you anymore.",
			Lost = "%s got his back. He's done with you now.",
			Friend = { "You looked out for me outside. In here, I look out for you.", "Anybody gives you problems, you tell me.", "I don't forget who was good to me." },
			Ask = "\"You good? Need anything?\"",
			Gift = "Here. Don't say I never gave you nothing.",
			Gave = "We're good. I'm watching your back, that's what I got.",
			Vouched = "%s told the rent man you're with him. He walked off.",
		},
	},

	-- Hustles (Server.Hustle). Ink and haircuts are paid in soups (goods), so they cost what the
	-- commissary does. Tattoos stay on you outside (data.Closet.Me.Ink, drawn by Looks). A shank is a
	-- toothbrush ground down on your cell floor: carrying one is fine until somebody finds it. Your
	-- stash is the loose block in your cell's back wall (data.Jail.Stash, a Machines.trunk). At a
	-- count the COs sometimes toss one cell: what they find goes, and a blade adds time.
	Hustle = {
		Ink = {
			By = "Smiley", Pay = "Soup", Price = 5, Seconds = 9,
			Arms = { L = "Left forearm", R = "Right forearm" },
			Offer = "You want ink? Five soups. Guitar string, a motor out of a tape player, and steady hands. Mine.",
			Pick = "What do you want? Pick it, I don't do faces.",
			Where = "Which arm?",
			Work = { "Hold still.", "Don't look at it. Look at the wall.", "Breathe. Almost there." },
			Done = { "That's gonna heal nice. Keep it out the shower a day.", "Clean lines. You're welcome." },
			Broke = "Five soups. I don't work for stamps.",
			Full = "Both arms are done. Come back when you grow a third one.",
			Got = "Fresh ink: %s, %s. It stays when you get out.",
		},
		Cut = {
			By = "Junebug", Pay = "Soup", Price = 2, Seconds = 7,
			Hair = { "Bald", "Buzz", "Waves", "Cornrows", "FadeDreads" },
			Offer = "Need a cut? Two soups. Clippers from the barber chair, don't tell nobody.",
			Pick = "How you want it?",
			Work = { "Sit still or you get a bald spot.", "Who cut it last time? Don't tell me." },
			Done = { "Clean. Look at you.", "Now you look like somebody." },
			Broke = "Two soups, then we talk.",
			Same = "That's what you got now.",
		},
		Blade = {
			Item = "Toothbrush", Makes = "Shank",
			Seconds = 10, -- grinding it on the floor of your cell
			Cell = 7, -- studs from your bunk
			CaughtAdds = 120, -- seconds, caught making one
			FoundAdds = 240, -- seconds, found on you or in your stash
			Lines = {
				Where = "Not out here. In your cell, on the floor.",
				Start = "You grind the handle on the concrete.",
				Done = "It's got a point now.",
				Caught = "Hey! What's that? Give it here.",
			},
		},
		Stash = {
			Holds = 12, -- pounds, like a trunk; cash and a shank take room too
			Name = "Loose block",
			NotYours = "That's somebody else's cell.",
			Out = "You take what's in the wall with you.",
		},
		Shake = {
			Chance = 0.45, -- at the start of each count, one cell with a player in it
			Wait = 9, -- seconds of tossing before they say what they found
			Find = { Pocket = 0.9, Stash = 0.35, Phone = 0.3, Cutters = 0.6 },
			Call = "Shakedown! %s, on the wall. Hands where I can see them.",
			Clean = { "Clean. For now.", "Nothing. Must be your lucky day." },
			Found = "Look what we got.",
			Took = "They tossed your cell and took %s.",
			Adds = "A blade. That's %d more minutes.",
		},
	},
	Hello = { "First night's the worst one. Fold some laundry, it goes faster.", "New guy. Phones are on the wall. Bail's at the window.", "Don't take the top bunk in A4. Don't ask." },

	-- Correctional officers, not police (DESIGN.md 12b item 14): County Corrections, khaki and green,
	-- keys and a radio, no guns inside. The sergeant runs the count.
	Guards = {
		{ Name = "Officer Hale", Seed = 112 },
		{ Name = "Officer Ruiz", Seed = 127 },
		{ Name = "Officer Stark", Seed = 143 },
		{ Name = "Sgt. Okafor", Seed = 158, Sergeant = true },
	},
	GuardLines = {
		"Keep moving.", "Back to your side.", "You got somewhere to be? No? Then be here.", "Board's on the wall. Read it.",
		"I don't care what you did out there. In here you do what the schedule says.", "You want something, put a request in. Then wait.",
	},
	Caught = { "Hey! Get away from that drain!", "Step away from the grate! Hands!" },

	-- The day, by the city's clock (Lighting.ClockTime). From = the hour it starts; Where = where
	-- the people inside go (spots in the jail). A count is checked when it ends: be at a cell.
	Schedule = {
		{ From = 0, Is = "Lockdown" },
		{ From = 5.5, Is = "Count" },
		{ From = 7, Is = "Chow" },
		{ From = 8.5, Is = "Yard" },
		{ From = 11.5, Is = "Count" },
		{ From = 13, Is = "Free" },
		{ From = 16, Is = "Chow" },
		{ From = 17.5, Is = "Yard" },
		{ From = 20, Is = "Count" },
		{ From = 21.5, Is = "Lockdown" },
	},
	Phases = {
		Lockdown = { Name = "Lockdown", Where = "Cell", Dim = true, Call = { "Lights out! Lockdown! On your bunks!", "Lockdown. I don't want to hear a voice on this tier.", "That's lights out, gentlemen." } },
		Count = { Name = "Count", Where = "Cell", Call = { "Count time! On your doors!", "Count! Stand by your cell and stay there!", "Count's up! Nobody moves till it clears!" } },
		Chow = { Name = "Chow", Where = "Chow", Call = { "Chow! Line up, single file.", "Chow time. Move it.", "Chow's up. You snooze, you don't eat." } },
		Yard = { Name = "Yard", Where = "Yard", Call = { "Yard's open!", "Yard time. Out you go.", "Yard. One hour, no nonsense." } },
		Free = { Name = "Dayroom", Where = "Stand", Call = { "Dayroom's open. Keep it down.", "Free time. Phones are on the wall, don't fight over them." } },
		-- not on the clock: Server.Trouble puts the place on lockdown after a stabbing or a riot (Jail.lock)
		Locked = { Name = "Lockdown", Where = "Cell", Call = { "Lockdown! Lockdown! Everybody on your bunk, NOW!", "Get down and get in your cells! Facility's locked down!", "Lockdown! Hands where I can see them, back to your cells!" } },
	},
	-- Booking and release (the wing on the east end, JailBuilder J.wing)
	Staff = {
		{ Key = "Pruitt", Name = "Officer Pruitt", Seed = 171, Post = "BookOfficer", Lines = { "Line's on the floor. Stand on it.", "Smile. Or don't. Nobody looks at these.", "I've booked your cousin. I'll book your kids." } },
		{ Key = "Dunbar", Name = "Ms. Dunbar", Seed = 188, Post = "BookClerk", Her = true, Lines = { "Your things stay in the bag till you leave. Don't ask me for them before then.", "I don't make the rules, baby. I just sign the forms.", "Next." } },
		{ Key = "Lou", Name = "Big Lou", Seed = 203, Post = "Cook", Kind = "Inmate", Lines = { "Line moves when it moves.", "Six years on this spoon. I know what you want before you do.", "Extra scoop costs a soup. Don't look at me like that." } },
		{ Key = "Reyes", Name = "Ms. Reyes", Seed = 214, Post = "Commissary", Her = true, Lines = { "Window's open. Books only, no IOUs.", "You want soups, you need money on your books.", "I count every soup. Don't test me." } },
		{ Key = "Ochoa", Name = "Officer Ochoa", Seed = 226, Post = "VisitCO", Lines = { "ID and the name of who you're seeing.", "No touching the glass. No passing anything. Nothing.", "Sit where I tell you." } },
		{ Key = "Paz", Name = "Nurse Paz", Seed = 238, Post = "Nurse", Kind = "Nurse", Her = true, Lines = { "Sick call's at the counter. Not here.", "Twenty years of stitching up grown men who should know better.", "If it's not bleeding, it can wait." } },
	},
	-- Your books: a jail account (data.Jail.Books). Laundry pays into it, people outside put money on it
	-- from the Bank app (Remotes.Books), you can put your own cash on it at the window. What's left comes
	-- back as cash when you walk out. Least/Most = what one send from the phone can be.
	Books = { Least = 5, Most = 500 },
	-- The commissary window in the kitchen wall (part Commissary, Ms. Reyes). Paid from your books.
	-- Soups and stamps are what people trade inside (paying for favors comes in a later step).
	Commissary = {
		Items = { -- Front = on the first page of the window's menu
			{ Id = "Soup", Price = 1, Front = true },
			{ Id = "Chips", Price = 2 },
			{ Id = "Cookies", Price = 3 },
			{ Id = "Coffee", Price = 2 },
			{ Id = "Stamps", Price = 1, Front = true },
			{ Id = "Toothbrush", Price = 1 },
		},
		Hello = "You've got $%d on your books. What do you need?",
		Shut = { "Window's closed during count.", "Lights out. Window's shut till morning." },
		Broke = { "Not enough on your books, baby.", "Your books say no." },
		Put = "Okay. $%d on your books. Don't lose your slip.",
		Sold = { "Here.", "There you go.", "Next." },
	},
	-- The chow hall (JailBuilder J.chow): a tray at the serving line, once a meal, fills you up (Server.Needs)
	Chow = {
		Food = 45,
		Water = 30,
		Menu = { "Beans, rice, a square of cornbread. Next.", "Chili mac. Don't ask what's in it.", "Bologna sandwich and an orange. Move.", "Pancakes and a carton of milk. Lucky day.", "Turkey loaf and green beans. Turkey's a strong word." },
		Closed = { "Kitchen's closed. Chow's at seven and four.", "Nothing on the line right now. Come back at chow." },
		Again = { "You already ate. Out my line.", "One tray. That's the rule, not mine." },
	},
	-- The dayroom TV (part TVScreen): the city news the radio has, between these
	TV = {
		Channel = "KDLA 6",
		Every = 10, -- seconds a story stays up
		Filler = {
			"Smog advisory for the basin through Thursday. Keep the kids inside.",
			"R7 closed overnight between Sereno St and the river for repaving.",
			"Water main break floods a stretch of Flats Ave.",
			"Heat wave: cooling centers open at the rec centers until 9.",
			"Port talks drag into a third week at Terminal 4.",
			"Coyote sightings up in The Hills, neighbors say.",
			"Council votes again on bus lanes Downtown.",
			"Clear skies and 94 tomorrow. No rain in sight.",
			"Taco truck permits: the city backs down after a packed meeting.",
		},
	},
	Shower = { Seconds = 9 },
	Booking = {
		Line = { "Booked for %s. Stand on the line. Look at the camera.", "%s, huh. On the line. Eyes here." },
		Turn = { "Turn to your right.", "Profile. Right side." },
		Prints = { "Prints. The counter by the wall. Hand on the glass.", "Now your prints. Counter, over there." },
		Bag = { "Property window. Everything goes in the bag.", "Go see Ms. Dunbar. Empty your pockets." },
		Took = "They kept %s.",
		Fine = "$%d fine came out of your money.",
		NoFine = "You had nothing to pay the fine with.",
		Easy = "You gave up, so they went easy.",
		Done = { "%s. Block's through that door.", "%s. Through the door, find a bunk, keep your head down." },
		Hurry = "Hey. Don't walk off on me. Fine. Put this on and go.",
		LightsOut = "It's lights out, so you don't get the tour. Come on, I'll walk you to your bunk.",
		Wait = 75, -- seconds before they stop waiting on you and just hand you the uniform
	},
	Release = {
		Call = { "Pack it up, you're going home. Property window.", "You're done. Go get your stuff from the window." },
		Collect = { "Sign here. Your stuff. Count it in front of me.", "One bag, your clothes. Don't come back." },
		Bus = "Bus stops out front. County 9 runs to the city.",
		Caught = { "Where do you think you're going? Back inside.", "Nice try. That door's not for you." },
		Off = "County 9 let you off in the city.",
	},
	Bus = { Come = 7, Stop = 3, Reach = 14 }, -- seconds coming up the road, seconds stopped, who's close enough to get on

	CountNear = 9, -- studs from a cell door that counts as "on your door"
	CountAdds = 90, -- seconds, for missing count
	CountMissed = { "You missed count. That's on your time.", "Where were you at count? Ninety more seconds.", "Count doesn't wait for you. Now neither does your release date." },
	CountClear = { "Count clears.", "Count's good. Carry on.", "Count clears. Don't make me do it twice." },
}
