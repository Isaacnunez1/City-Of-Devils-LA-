--[[
	County: the jail. How long you get, what it costs to get out, and who's in
	there with you. Data only: Server.Jail runs it. Time only counts while you play.
]]

return {
	Name = "County Jail",
	First = 1 / 3, -- of it, the first time anybody ever sends you here
	Sentence = { 15 * 60, 30 * 60, 60 * 60, 120 * 60 }, -- seconds, by how badly they wanted you
	Bail = { 600, 2500, 9000, 25000 }, -- plus what Cellblock.Court.More says; goes down as you do your time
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
	-- Handball: a rally against the wall, each return faster.
	Yard = {
		Open = { Yard = true, Free = true },
		Hoop = { To = 7, Best = 0.78, Worst = 0.12, Drop = 0.028, Them = 0.45, Leave = 60, Turn = 3 },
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
			Rally = "Rally of %d.",
			Record = "Rally of %d. That's the best on the wall.",
		},
	},

	-- Yard time for the inmates (Server.Rec): sets on the iron pile, a pick-up game, their group's table.
	Rec = {
		Sets = { 2, 4 }, Reps = { 6, 12 }, Rest = { 5, 11 },
		Stay = { 50, 110 }, -- seconds at their table
		Quiet = { 4, 12 }, -- seconds between conversations at a table
		Team = 4, Game = { 60, 140 }, -- on the court, and for how long
		HitOdds = 0.3, HitAfter = { 45, 160 }, -- somebody gets stuck: how often per yard time, and when
		Down = 22, Healing = 200, Bed = 3.1, -- seconds on the ground, then in the infirmary
		Stab = { "That's from %s.", "You knew this was coming.", "Nobody saw nothing." },
		Grunt = { "One more. One more.", "Light weight.", "Whew. That's it, that's it.", "Rack it, rack it.", "You next.", "I'm bigger than when I came in." },
		Made = { "Cash!", "All day.", "Too easy.", "You can't guard me.", "Buckets." },
		Missed = { "Off!", "That rim's crooked.", "Get the board!", "Brick!", "Pass the ball, man!" },
		Talk = { -- one line each, around the table
			{ "My court date got moved again.", "Again? That's three times.", "My lawyer says be patient. He goes home at night.", "Ha. That's cold." },
			{ "You hear about the tier last night?", "I heard the keys. I stayed asleep.", "Smart.", "Nobody saw nothing, right?", "Nobody ever does." },
			{ "First thing I'm doing when I'm out? Tacos.", "From where?", "The truck on Sereno. Six of them. Sitting on the curb.", "Don't do that to me, man. I'm eating bread and beans." },
			{ "My daughter turned five yesterday.", "For real? You call her?", "Ten minutes. She sang to me.", "That's good, man. That's real good." },
			{ "They tossed my cell again.", "They find anything?", "They found my good soup.", "That's a crime right there." },
			{ "Who's got the court?", "Those guys. They been out there an hour.", "None of them can shoot.", "You can't either." },
			{ "Watch that CO by the gate.", "The new one?", "He writes everything down.", "Then don't give him nothing to write." },
			{ "How much time you got left?", "Enough.", "That's not a number.", "That's why I said it like that." },
			{ "My cousin sent pictures of the block.", "It look the same?", "They painted over the mural.", "Nah. That was up since we were kids." },
			{ "You benching today?", "My shoulder's messed up.", "Your shoulder's been messed up since you got here.", "It's a long injury!" },
			{ "Somebody's looking at us.", "Let them look.", "I don't like how he's looking.", "Nobody moves till I say." },
			{ "Judge gave him eight.", "Eight? For that?", "He had the wrong lawyer.", "He had the free one." },
			{ "When I get out, I'm done. No more.", "You said that last time.", "Last time I was lying.", "We'll see you in the spring, then." },
			{ "It's gonna rain.", "How you know?", "My knee knows.", "Your knee said that in August." },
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
	-- The mail that comes to you (Server.Mail). \n\n = a new paragraph.
	Mail = {
		Keep = 12, First = { 45, 100 }, Every = { 150, 280 }, -- seconds
		Likes = 12, Hates = -12, -- what a resident has to think of you to bother writing
		Books = { Chance = 0.3, Pay = 15, Text = "P.S. I put $%d on your books. Get something that isn't gray." },
		Lines = {
			Call = { "Mail call. %s.", "%s. You got mail.", "Letter for %s. Yeah, we read it." },
			Hand = "The CO holds out an envelope, already cut open. It's from %s.",
			Door = "An envelope slides in front of you, already cut open. It's from %s.",
			Later = "You tuck it away. The letter desk in the dayroom keeps your mail.",
		},
		Nene = {
			"It's quiet without you. I don't like it.\n\nYour door's locked, I checked. I didn't look in the fridge. I'm scared of the fridge.\n\nKeep your head down and come home.\n\n- Nene",
			"I drove past the County today and waved. You probably didn't see it. It's a big wall.\n\nDon't sign anything, don't owe anybody, and don't eat the meat.\n\n- Nene",
			"Guess who asked about you? Everybody. I said you're on vacation. Nobody believed me.\n\nWhen you're out, first tacos are on you.\n\n- Nene",
		},
		Miss = {
			"Block's not the same. Nobody to talk to on the corner but the pigeons, and they don't listen either.\n\nHurry up and come home.",
			"I heard what happened. I don't care what they say you did. You were always good to me.\n\nYour spot on the bench is still yours. I chased a guy off it yesterday.",
			"My mom lit a candle for you. A big one, from the ninety-nine cent store. It smells like a car.\n\nWe miss you out here.",
			"Everybody says hi. Well, not everybody. But the ones that matter.\n\nStay up. Come see me the second you're out.",
			"You remember when you helped me out? I do. So whatever you need when you get out, you come knock.\n\nDon't let them change you in there.",
		},
		Mock = {
			"HA. HA. HA.\n\nThat's it. That's the letter.",
			"Heard they gave you the top bunk. Heard it squeaks.\n\nIt's beautiful out here today. Sun's out. Tacos are hot. Just thought you should know.",
			"I was gonna send you a cake with a file in it, but then I remembered I don't like you.\n\nEnjoy the gray meat.",
			"I told everybody you'd end up in there. I had money on it, too. So thanks, I bought shoes.\n\nOrange is not your color.",
			"The whole block's sleeping better. My dog's sleeping better. Take your time.\n\nNo, really. Take your time.",
		},
		Nobody = {
			"We know which cell you're in.\n\nSleep good.",
			"You're gonna want to look at who's smiling at you in there. It ain't 'cause they like you.",
			"Saw you get picked up. You cried a little. It's okay, I filmed it.",
		},
		Crew = {
			"We're holding it down. Nobody's touched your stuff, nobody's going to.\n\nKeep your mouth shut and do your time. There's a seat for you when you're back.",
			"Everybody's here, everybody's good. We say your name when we eat.\n\nAnybody in there gives you a problem, write it down. We'll remember it.",
		},
		War = {
			"Thanks for leaving. We were gonna have to come get you, and gas is expensive.\n\nYour people look lost out here.",
			"We got friends in County too. They said to tell you hello.\n\nHello.",
			"We drove down your street today. Slow. Nobody came out.",
		},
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
		Back = {
			"Got your letter. You write like a doctor.\n\nMom says eat something, even if it's gray. I told her you're fine. Be fine.\n\nI put $%d on your books. Don't make me do this again.\n\n- Nene",
			"I read it twice. Everybody asks about you, even people you owe money.\n\nI put $%d on your books. Get yourself some soups and stay out of trouble in there.\n\nCall me when you're out. I'll come get you.\n\n- Nene",
		},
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
			"Keep your soups hidden and your mouth shut.",
			"You got a crew? Use the phone. They can pay your way out.",
		} },
		{ Key = "Smiley", Name = "Smiley", Seed = 104, Lines = { "Don't let the name fool you.", "Tito's table. You eat there when he says." } },
		{ Key = "Junebug", Name = "Junebug", Seed = 119, Lines = { "I grew up two streets off Kingsdale. Cruz knew my grandpa.", "Our table's the fourth one. Big Ernie runs it." } },
		{ Key = "Pelon", Name = "Pelón", Seed = 301, Lines = { "I cut the line at chow once. Once.", "They moved my bunk three times this month. They think I don't know why.", "You got a soup? I'll get you back Friday." } },
		{ Key = "Huesos", Name = "Huesos", Seed = 318, Lines = { "They call me Huesos 'cause I break 'em. Nah, 'cause I'm skinny.", "I seen two guys go to the box over a remote control.", "Don't sleep on count. Sarge don't forget faces." } },
		{ Key = "Chato", Name = "Lil Chato", Seed = 333, Lines = { "First time? You got that look.", "Everything in here costs a soup. Everything.", "My mom thinks I'm at work." } },
		{ Key = "Cuervo", Name = "Cuervo", Seed = 349, Lines = { "I don't sleep. Somebody's gotta watch the tier.", "Ceniza don't forget. Remember that.", "You owe somebody? 'Cause you walk like you owe somebody." } },
		{ Key = "Nopal", Name = "Nopal", Seed = 362, Lines = { "I grew up by the church. You know the one.", "Eat fast. That's the advice. Eat fast.", "They lost my paperwork. I been here nine extra days." } },
		{ Key = "Anchor", Name = "Anchor", Seed = 377, Lines = { "Twelve years on the docks. One bad container.", "I lift, I eat, I sleep. That's the whole program.", "Harbor looks out for Harbor." } },
		{ Key = "Crane", Name = "Crane", Seed = 391, Lines = { "I can see both tiers from my bunk. I see everything.", "Ship comes in, ship goes out. I'm still here.", "Somebody's gonna get touched today. I can feel it." } },
		{ Key = "Ernie", Name = "Big Ernie", Seed = 406, Lines = { "Kingsdale table. You sit when I say sit." } },
		{ Key = "Domino", Name = "Domino", Seed = 421, Lines = { "You play bones? I don't play for fun.", "I had a whole plan for this year. This wasn't it.", "Watch Cuervo. He don't blink." } },
		{ Key = "Tank", Name = "Tank", Seed = 437, Lines = { "What.", "I'm in here for a misunderstanding. I misunderstood a guy's face.", "Move." } },
		{ Key = "Uncle", Name = "Uncle Wei", Seed = 452, Lines = { "Jade Row eats together. That's the only rule." } },
		{ Key = "Lucky", Name = "Lucky", Seed = 466, Lines = { "They call me Lucky. Look around. You think it's a joke? It's a joke.", "I run the shop on Jade Row. My sister does now.", "Count's coming. I can always tell." } },
		{ Key = "Vince", Name = "Vince", Seed = 483, Lines = { "I don't start things.", "You see who was by the showers? Yeah. Me neither.", "Two more months and I'm eating real noodles." } },
		{ Key = "Ghost", Name = "Ghost", Seed = 497, Lines = { "You didn't hear me walk up. Nobody does.", "Keep your back to a wall. Free advice.", "The COs switch at count. That's all I'm saying." } },
	},

	-- Who sleeps where is worked out by Server.Jail: most of a group downstairs, one or two of each
	-- upstairs on the top bunks. Players get a bottom bunk upstairs (cells 9 to 16, B1 to B8).
	-- Sleeping through lockdown: your time runs Rate times as fast. Doors shut Call seconds after a
	-- count or lockdown is called (Alarm when it's an emergency); whoever isn't in their cell by then
	-- gets walked to it. Out = how long you can be out of your cell once they're shut.
	Cells = {
		Call = 22, Alarm = 14, Out = 12, Rate = 3,
		Lines = {
			Yours = "Your cell's %s, %s. Bottom bunk. Your name's on the door.",
			Up = "up the stairs", Down = "ground floor",
			Walked = "A CO walks you to your cell. %s.",
			Missed = "You weren't in your cell for count. %d more minutes.",
			NotYours = "That's not your bunk. Yours is in %s.",
			Sleep = "You shut your eyes. The night goes faster.",
			Asleep = { "Go to sleep.", "It's the middle of the night, man.", "Shh. Lights are out." },
			Shut = "The doors are locked till it's over. Lie down on your bunk: time goes faster asleep.",
		},
	},

	-- People inside (Server.Inside): a group for every part of the city, made up, no real
	-- gangs, colors or signs. Each has a shot-caller and a table in the chow hall (Chow spot attribute
	-- Table). Respect inside is saved as data.Inside.Respect; part of what you earned on a stay goes to
	-- your street reputation when you walk out. A favor for a shot-caller gets you a number outside.
	Inside = {
		Groups = {
			Flats = { Name = "the Flats", Boss = "Cruz", Members = { "Rooster", "Deacon", "Pelon", "Huesos" }, Table = 1 },
			Ceniza = { Name = "Ceniza", Boss = "Tito", Members = { "Smiley", "Chato", "Cuervo", "Nopal" }, Table = 2 },
			Harbor = { Name = "the Harbor", Boss = "Moses", Members = { "Wires", "Anchor", "Crane" }, Table = 3 },
			Kingsdale = { Name = "Kingsdale", Boss = "Ernie", Members = { "Junebug", "Domino", "Tank" }, Table = 4 },
			Jade = { Name = "Jade Row", Boss = "Uncle", Members = { "Lucky", "Vince", "Ghost" }, Table = 5 },
		},
		Levels = { { 0, "new" }, { 10, "known" }, { 25, "respected" }, { 50, "somebody" } },
		-- Where you're from: the district where your crew holds the most blocks, or else where the first
		-- place you rent is, or else the Flats. Those are your people, from the minute you walk in.
		From = {
			["The Flats"] = "Flats", ["Barrio Ceniza"] = "Ceniza", ["Industrial Belt"] = "Harbor",
			Kingsdale = "Kingsdale", Downtown = "Kingsdale", ["Jade Row"] = "Jade", ["Cresta Heights"] = "Jade",
		},
		-- The ladder: what you are to your own people. Respect and Work (jobs you did for the shot-caller:
		-- putting somebody from another table on the floor) get you up to Right hand. The last step is
		-- fighting him for it, one on one. Saved as data.Inside.Rank and Work.
		Ladder = {
			{ Name = "one of them" },
			{ Name = "a soldier", Respect = 10, Work = 1, Says = "You put in work. You're a soldier now. Somebody swings on you, we're there." },
			{ Name = "the right hand", Respect = 25, Work = 3, Says = "You're my right hand now. Need somebody to walk with you, just say it." },
			{ Name = "the shot-caller", Respect = 40, Work = 3 },
		},
		Work = { Respect = 5, Rivals = 3 }, -- respect for doing it
		Duel = { Seconds = 60, Lost = 4 }, -- losing costs respect, and you wait till the next stay
		Walk = { Seconds = 240, Near = 5 }, -- somebody walking with you
		Dues = { Item = "Soup", Count = 2 }, -- what your people bring you, once a meal
		-- Your name walks in before you do: street reputation (Config.Names steps) -> respect you
		-- start a stay with, at least. A floor, not a gift: it never adds to what you already have.
		Arrive = { { 0, 0 }, { 15, 4 }, { 50, 10 }, { 120, 18 }, { 250, 26 }, { 500, 40 } },
		Rank = { { 5, 6 }, { 7, 12 } }, -- crew rank (Captain and up, Kingpin) adds this to the floor
		-- Rent: somebody from another table tries a new guy with little respect, once a stay, at a free hour.
		Rent = { Pay = "Soup", Price = 2, Below = 10, Chance = 0.5, Wait = { 20, 50 }, Answer = 25 },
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
			-- your own people, the first time you walk onto the tier
			Know = { "I know you from %s. You're rolling with us.", "Hey. You're from %s, right? You're with us now.", "%s, right? I seen you around. You're rolling with us." },
			Rules = { "%s runs our table. The rest of 'em don't like you already, so stay close.", "%s calls it for us. Anybody from another table steps to you, you don't step back.", "Eat with us, walk with us. %s will tell you what you gotta do." },
			Away = "You're with %s in here. %s runs it. Open your pockets (G) and look at Inside.",
			Card = { -- the Inside page of the pockets window
				Title = "You're with %s", Rank = "To them you're %s.", Boss = "Who runs it", You = "You do", People = "Your people",
				Table = "Where you eat", Seat = "Table %d in the chow hall, with %s", Next = "To be %s",
				Respect = "respect %d of %d", Work = "work %d of %d (ask %s for some)", Duel = "take %s's seat, one on one", Soon = "any time now",
				Task = "What you owe them", Floor = "Put %s from %s on the floor", Trouble = "Watch out for", Name = "Your name in here",
			},
			Work = "Put me to work.",
			Tasks = { "%s from %s been running his mouth. Put him on the floor.", "Somebody needs to see %s from %s. That's you.", "%s. He's with %s. Drop him, and don't get caught by a CO." },
			Still = "You still owe me one. %s, from %s.",
			WorkDone = "I heard. Good work.",
			Task = "%s wants %s from %s on the floor. Don't let a CO see it.",
			TaskDone = "Everybody saw that. %s will want to talk to you.",
			Duel = "I want your seat.",
			DuelYes = { "You? Okay. Right here. Nobody jumps in.", "I been waiting for somebody to say that. Let's go." },
			DuelNo = "You had your shot. Maybe next time you're in here.",
			DuelWon = "It's yours. You call it now.",
			Crown = "You call it for %s now. Your people do what you say.",
			DuelLost = "You lost. Everybody saw. He's still the shot-caller.",
			WalkAsk = "Walk with me.",
			WalkYes = { "I got you.", "Right behind you.", "Let's go." },
			DuesAsk = "What you got for me?",
			DuesYes = "Here. From the table.",
			DuesNo = "Nothing till next chow, boss.",
			Send = "Go see somebody from %s.",
			SendYes = "Say less.",
			Peace = "Squash it with everybody.",
			PeaceYes = "I'll pass it down. It's quiet, for now.",
			Boss4 = { "What you need, boss?", "You call it.", "We're waiting on you." },
			Need = "Anything you need?",
			Business = "Something else",
			Have = "Here. %d %s.",
			Missing = "Come back when you got it.",
			Owed = "We're good. I don't forget.",
			Wrong = { "That seat's taken. Don't sit there again.", "You lost? That's not your table.", "Get up. Now." },
			Heard = "People in here already know your name.",
			Crew = "%s from your crew is in here too.",
			War = "%s is in here, and your crews are at war. Nobody's gonna split you up. Watch your back.",
			Rent = {
				Ask = { "You new? Everybody pays rent in here. Two soups.", "I don't care who you eat with. You pay. Two soups.", "Rent's due, new guy. Two soups and nobody bothers you." },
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

	-- Where people stand around in the dayroom and the rec hall: x, z.
	Floor = {
		{ 0, -55 }, { -15, -47 }, { 16, -55 }, { 22, -44 }, { 34, -53 }, { -22, -57 }, { -30, -46 },
		{ -42, -25 }, { -24, -20 }, { 8, -24 }, { 24, -24 }, { 44, -18 }, { 22, -12 }, { 42, 4 }, { -6, 14 }, { 22, 13 },
		{ 44, 13 }, { 24, 25 }, { -8, 22 }, { 6, 26 }, { -26, 24 }, { 36, 24 },
	},
	-- What they do with themselves at the free hours (Server.Daily). Seconds, unless it says otherwise.
	Daily = {
		Sit = { 45, 100 }, Stand = { 20, 50 }, Quiet = { 3, 8 }, -- at their table; between one thing and the next there
		Rounds = { 2, 4 }, -- on the heavy sacks
		Noise = { 2.2, 5 }, -- something to hear, near every player inside
		Rail = { -37, -24, -11, 3, 14 }, -- x, on the rail upstairs
		Shouts = { -- one across the block, the other back, and the last word (%s = a name)
			{ "EY, %s!", "WHAT?", "NOTHING!" },
			{ "YO %s! You still owe me!", "I SAID FRIDAY!" },
			{ "%s! Your lawyer's ugly!", "SO'S YOURS!" },
			{ "Ey %s, what time is it?", "Time for you to be quiet!" },
			{ "%s! Come here!", "YOU come here!", "I'm sitting down!" },
			{ "WHO TOOK MY TOWEL?", "Nobody wants your towel!" },
			{ "YO %s! Tell him what you told me!", "I ain't telling him nothing!" },
			{ "%s, you singing again tonight?", "Every night, baby!", "Please don't!" },
			{ "Forty-one days! FORTY-ONE!", "Nobody asked!" },
			{ "Ey %s, they got your picture on the TV!", "Where? WHERE?", "I'm playing, I'm playing!" },
		},
		Cards = { "Read them and cry.", "Boom.", "That's game.", "Deal, man. Deal.", "You're hiding one. I seen you.", "Who taught you to play?", "Pass.", "Oh, you thought.", "My grandma's faster than you." },
		Bars = { -- made up on the spot, over somebody drumming on the table
			{ "Woke up on steel, same gray wall", "Sarge on the mic with the same old call", "Count me once, count me twice", "Traded my soup for a bowl of rice" },
			{ "Judge said sixty like he's ordering lunch", "I said your honor, that's a whole lot much", "He hit that hammer, I hit that bus", "Now it's two to a cell and it smells like us" },
			{ "Seven-seven Sereno, that's where I'm from", "Sold a whole drum before the race begun", "Now I fold these sheets for a quarter a day", "But the block still hot and my name still say" },
			{ "Mama on the phone, she don't cry no more", "She say keep your head down, keep away from the door", "I say yes ma'am, I'm a brand new man", "Then they served that meat and I lost my plan" },
		},
		Ooh = { "OHHH!", "He said what?!", "Run that back!", "Okay! OKAY!", "That's cold!", "Somebody write that down!" },
		Puff = { "Whew.", "That's the judge right there.", "Who's next?", "I got hands. Ask anybody.", "Ten more.", "That one was for my lawyer." },
		Calls = {
			{ "Mom? Yeah. Yeah, I'm eating.", "No, they don't have that here.", "Because it's JAIL, Mom.", "I love you too. Don't cry. Mom." },
			{ "You sold my WHAT?", "That was my good TV!", "No. No. Put my brother on.", "Hello? Hello?" },
			{ "Is he walking yet? For real?", "Put the phone by him. Let me hear.", "Hey, little man. It's me." },
			{ "I need you to call the lawyer again.", "Tell him I said it's Thursday.", "Because he thinks it's next month!" },
			{ "Who's at the house right now?", "I hear somebody. Who is that?", "That don't sound like no cousin." },
			{ "Fifteen minutes, so listen.", "Water my plants. No, the OTHER plants.", "Don't say it on the phone, man!" },
		},
		HungUp = { "She hung up on me.", "Hello? ...Man.", "This phone's broke!", "Unbelievable." },
		Alone = { "Nine steps up, nine steps back.", "I'm good. I'm good.", "Thursday. It's on Thursday.", "Nobody talk to me right now.", "They're gonna call my name today. I feel it." },
		PongWon = { "Wipe that up!", "Too fast for you.", "Game point, baby.", "Go sit down." },
		PongLost = { "That hit the edge!", "The table's crooked!", "That net's too high.", "I wasn't ready!", "Again. Run it again." },
		PongAsk = { "Who wants this?", "I need somebody to beat.", "Come get this work. Anybody." },
		TV = {
			{ "That's my street! That's MY street!", "You don't have a street." },
			{ "Turn it up!", "Turn it DOWN!" },
			{ "I know that guy.", "You don't know that guy.", "He owes me money. I know him." },
			{ "Look at his hair.", "That's the weatherman.", "That's what I'm saying." },
			{ "They never show who did it.", "'Cause you're sitting in here watching it." },
			{ "Who's got the remote?", "There is no remote. There was never a remote." },
		},
	},

	-- What goes on in there all day (Server.Block). Every few seconds, near a player, something happens:
	-- two people talking, two people arguing (and swinging), somebody doing push-ups, somebody from
	-- another table mad-dogging you or stepping to you. War = two groups that are at it right now; it
	-- changes every few minutes. Press / Jump = seconds between being stepped to / being jumped, per player.
	Block = {
		Tick = { 2.5, 5.5 },
		Near = 75, -- only what a player could see or hear
		War = { 420, 660 },
		Press = { 70, 150 }, Jump = { 170, 330 }, First = 40, -- nobody touches you in the first seconds
		JumpWar = 0.6, -- when your table's the one at war, this share of the wait
		Scrap = 16, -- seconds two of them go at it if no CO gets there
		Join = 0.45, -- chance one of his people jumps in when you hit somebody
		Back = { 0.5, 0.85, 1, 1 }, -- chance one of yours backs you up, by where you are on the ladder
		Knife = 0.12, -- somebody who's a soldier or more gets a blade instead of fists this often
		Easy = 40, -- respect that makes most of them think twice (Press half as often, they back off more)
		Chat = {
			{ "You hear about the new judge?", "Yeah. Forget about it.", "Man said sixty days like it was nothing." },
			{ "My girl ain't picked up in a week.", "Try her mom's house.", "I did. Her mom hung up." },
			{ "Who took my soups?", "Don't look at me.", "I'm looking at everybody." },
			{ "What they serving today?", "Same thing as yesterday.", "What was yesterday?", "Nobody knows." },
			{ "When I get out I'm going straight to the taco truck.", "Which one?", "All of 'em." },
			{ "Keep your eyes open today.", "Why, what happened?", "Nothing yet." },
			{ "Two months, then I'm gone.", "You said that two months ago.", "Shut up." },
			{ "Sarge is in a mood.", "Sarge is always in a mood.", "Today it's a bad one." },
			{ "You see who just walked in?", "I seen him.", "Find out who he's with." },
			{ "They tossed my whole cell.", "They find it?", "Nah. But they broke my radio." },
		},
		War2 = { -- between two people of a group at war
			{ "%s been looking over here all day.", "Let 'em look.", "Nah. Something's gonna happen." },
			{ "Stay close. %s is moving funny.", "I see it.", "Nobody walks alone today." },
		},
		Argue = {
			{ "What you say?", "You heard me.", "Say it again, then." },
			{ "You're standing in my spot.", "Your spot? I don't see your name.", "You're about to see it." },
			{ "Where's my two soups?", "I told you Friday.", "It IS Friday." },
			{ "You bumped me.", "So move.", "Make me move." },
			{ "Tell your people to stay off our table.", "Or what?", "Or this." },
			{ "Why you looking at me?", "'Cause you're ugly.", "Okay. Okay. Come here." },
		},
		Cool = { "You ain't worth it.", "Later. You and me. Later.", "CO's watching. You're lucky.", "Whatever, man." },
		Dog = { "What you looking at?", "Who's that? Oh. Him.", "Keep walking, %s.", "That's one of them from %s.", "You lost, homie?", "I see you." },
		Step = { "Where you from?", "You from %s? We don't like %s in here.", "You're in my way.", "I heard you been talking about us.", "Ey, %s. Yeah, you." },
		Answers = { Claim = "\"%s. What's up?\"", Nothing = "\"I don't want no problems.\"", Swing = "\"Whatever you want.\"" },
		Backs = { "Alright. I see you.", "You got heart. Today.", "Go on, then.", "Not here. Too many COs." },
		Weak = { "That's what I thought.", "Yeah. Walk away.", "Look at the floor when you talk to me." },
		Swings = { "Wrong answer.", "That's it. Let's go.", "Wrong table, homie." },
		Jumps = { "This is for our table!", "Get him!", "You ain't safe in here!", "Nobody from %s walks around like that!" },
		Help = { "I got you!", "Get off him!", "Back up! Back up!", "That's one of ours!" },
		Bang = { "Open the door!", "Ey! CO! Ey!", "I got a headache, turn the light off!", "Lemme make a call!", "Shut up down there!", "Who's kicking?", "CO! Toilet's broke again!" },
		Rest = { "Forty eight... forty nine...", "One more set.", "Ain't nothing else to do." },
		WarNews = "It's tense on the tier: %s and %s are about to go at it.",
		WarYours = "Your table's got problems with %s. Don't walk around by yourself.",
	},

	-- The officers (Server.Officers): each phase has its posts, they walk their own beat, watch, and
	-- run to a fight. Order = seconds to put your fists down before the taser. Warn = how many
	-- warnings before the hole. Pat = seconds between pat-downs of one player.
	Officers = {
		Sees = 62, Hears = 20, React = { 3, 5.5 }, Run = 15, Order = 3.5, Warn = 3,
		Pat = { 170, 340 }, PatRange = 45, PatHold = 3.2,
		Find = { Blade = 0.8, Phone = 0.45, Cutters = 0.55 },
		StruckAdds = 120,
		-- Where you should be (Server.Rules). Grace = seconds after the call before anybody cares, Out =
		-- seconds in the wrong place; a CO tells you, gives you Tell seconds (more while you're on your way),
		-- then Last seconds, then takes you there. Force = how many times they'll do that before it's the hole.
		Place = { Grace = 20, Out = 5, Tell = 10, Last = 8, Far = 24, Force = 3, New = 45 },
		-- Inmates who get caught fighting go to the hole too: the chance of it the first time (always after
		-- that), how long, and how many boxes they can fill at once (the rest are kept for players).
		Box = { Chance = 0.55, Time = { 100, 190 }, Most = 2 },
		Tower = { Warn = 4, Gap = { 1.2, 1.9 }, Shots = 7, Reach = 20, Hit = 0.8, Damage = 6, Floor = 25, Down = 3 },
		Lines = {
			Place = {
				Chow = { "It's chow. Chow hall, let's go.", "Why aren't you at chow? Walk." },
				Yard = { "Yard time. You're not supposed to be in here. Out.", "Hey. Yard. Now." },
				Showers = { "Showers. Everybody. That means you.", "You smell. Showers, let's go." },
				Cell = { "%s. Let's go. Back to your cell.", "You hear that? %s. Move.", "Walk. %s. I'm not asking twice." },
			},
			Go = { -- what it says on your phoneless screen, once
				Chow = "It's chow. The chow hall is through the door at the west end, past the washers.",
				Yard = "It's yard time. Go out the big door under the YARD sign, or stay in the dayroom.",
				Showers = "It's shower time. Go out to the yard: the showers are the door on your left.",
				Cell = "Back to your cell: %s.",
			},
			Follow = { "I'm right behind you. Keep walking.", "That way.", "I got all day." },
			Last = { "Last time I'm saying it. Move, or I move you.", "There's gonna be problems if you don't start walking.", "You got five seconds." },
			Grab = { "Alright, that's it. Hands.", "Okay. We're doing this my way.", "Come here. Walk." },
			There = { "Good. Stay here.", "There. Was that hard?", "Don't make me come get you again." },
			Good = { "That's better.", "Good. Keep it that way.", "See? Easy." },
			Force = "You don't listen. Put him down!",
			Haul = { "Cuff up. You're going to the box.", "That's you. The hole. Walk.", "Hands behind your back. You're done out here." },
			Hauled = { "This is garbage, man!", "He started it! Why me?", "Tell my people I'm alright!", "Man, take the cuffs off!" },
			Boxed = { "Let me out!", "Ey! CO! What time is it?", "I been in worse.", "It stinks in here!" },
			Back = { "I'm back.", "They couldn't keep me.", "What I miss?", "Three days on a slab. My back." },
			Welcome = { "There he is!", "Look who's back.", "You good?" },
			Tower = { "TOWER! ON THE GROUND! NOW!", "BREAK IT UP OR I SHOOT!", "EVERYBODY DOWN!" },
			TowerYou = "The tower's yelling at you. Put your hands down, or they shoot.",
			Rubber = "A rubber round. Stay down.",
			Hurt = { "Agh!", "My leg!", "Okay! Okay!" },
			Break = { "Break it up! Break it up!", "Hey! HEY! On the wall, both of you!", "That's enough! Hands on your head!" },
			Radio = { "Fight, %s. Need one more.", "Ten-ten, %s. Moving.", "Got two going at it, %s." },
			Where = { Tier = "on the tier", Hall = "in the rec hall", Yard = "in the yard", Chow = "in the chow hall", Wash = "in the showers" },
			Off = { "Aight, aight. I'm good.", "He started it!", "We're just playing, CO.", "I'm done. I'm done." },
			Order = { "Fists down! Now!", "Put your hands down or you're getting tased!", "You! Step back! Hands down!" },
			Warned = { "That's one. I'm writing it down.", "That's two. One more and you go to the box.", "I'm not telling you again." },
			Tased = "Taser! Taser!",
			Struck = { "Officer down on the tier!", "He hit a CO! Get him on the ground!" },
			Pat = { "You. Hands up, face the wall. Pat-down.", "Random search. Hands up.", "Hold it right there. Arms out." },
			Clean = { "You're good. Keep moving.", "Alright. Go on.", "Clean. Surprised." },
			Found = "And what's this?",
			Ran = "Did I say you could walk away? I'm writing that down.",
			Took = "They took %s off you.",
			Watch = { "%s. Hands where I can see them.", "%s. I'm watching you today.", "Move along, %s. No standing around in groups.", "%s, tuck that shirt in.", "Whatever you're planning, %s, don't." },
			Answer = { "Yeah, yeah.", "I ain't doing nothing.", "Yes, sir.", "Man...", "You always on me." },
			Night = { "Quiet down.", "Eyes shut.", "I hear talking." },
			Quiet = { "Too quiet today.", "Keep an eye on the tables.", "Tier's clear.", "You seeing this, Sarge?" },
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
			Add = { Knock = 2, Hit = 4, Scrap = 1.5 },
			Rest = 540, -- seconds between riots, at least
			Seconds = 30,
			Cool = 60, -- seconds for tension to drop by one
		},
		Lock = { Seconds = 120, Walk = 20, Range = 8 },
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
		Time = { Blade = 240, Fight = 150, Riot = 200, Escape = 300, Refuse = 150 }, -- seconds in the box, by why
		Respect = 4, -- for doing your time in it
		Walk = 15, -- seconds you're walked toward the back before it goes dark
		Leash = 5, -- studs from the middle of your box before you're put back (you can't really leave)
		Voice = { 50, 110 }, -- seconds between voices through the vent
		Lines = {
			Cuff = { "Cuff up. You're going to the box.", "Turn around. Hands behind your back.", "That's it. You're done out here. The hole." },
			Sent = {
				Blade = "They found the blade. Strip search, paper gown, and the hole for %s.",
				Fight = "A CO saw you put him down. The hole for %s.",
				Riot = "You were in it when it went off. The hole for %s.",
				Escape = "You tried to walk out of County. The hole for %s.",
				Refuse = "You wouldn't go where they told you. The hole for %s.",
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
			Hours = { 13.5, 19 },
			Stay = 75, -- seconds at the dock
			Hold = 3, -- seconds to climb in
			Search = 0.6, -- chance they find you at the gate
			Trustee = 0.35, -- a trustee's carts don't get looked at as hard
			Fixed = 0.08, -- the driver's been paid
			Ride = 14,
			Adds = 600, -- seconds added when they catch you
			Price = 3000, -- what Nando wants
			Lines = {
				Here = "The laundry truck's at the dock, by the carts at the north end of the tier. It stays about a minute.", -- only for people who know what it's good for
				NoTruck = "Dirty sheets, and deep enough to lie down in. The laundry truck takes this cart out of here in the afternoon and again at night. You'll hear it back up.",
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
		{ Name = "Officer Bell", Seed = 251 },
		{ Name = "Officer Tran", Seed = 266 },
		{ Name = "Officer Maddox", Seed = 281 },
		{ Name = "Officer Reese", Seed = 296 },
		{ Name = "Cpl. Dillard", Seed = 311 },
		{ Key = "Vance", Name = "Officer Vance", Seed = 326 },
		{ Name = "Officer Quiroz", Seed = 341 },
		{ Name = "Officer Boone", Seed = 356 },
	},
	GuardLines = {
		"Keep moving.", "Back to your side.", "You got somewhere to be? No? Then be here.", "Board's on the wall. Read it.",
		"I don't care what you did out there. In here you do what the schedule says.", "You want something, put a request in. Then wait.",
	},
	Caught = { "Hey! Get away from that drain!", "Step away from the grate! Hands!" },

	-- The day, by the city's clock (Lighting.ClockTime). From = the hour it starts; Where = where
	-- the people inside go (spots in the jail). A count is checked when it ends: be at a cell.
	-- A whole day is ten real minutes (Config.DayLengthMinutes) and the clock runs unevenly (CLOCK in
	-- Server.World): few long blocks, so there's time to do each thing. Chow is about 100 real seconds,
	-- the yard 145, showers 55, the dayroom 80.
	Schedule = {
		{ From = 0, Is = "Lockdown" },
		{ From = 5, Is = "Count" },
		{ From = 6.25, Is = "Chow" },
		{ From = 11.5, Is = "Yard" },
		{ From = 17, Is = "Showers" },
		{ From = 18, Is = "Free" },
		{ From = 20.5, Is = "Count" },
		{ From = 21.5, Is = "Lockdown" },
	},
	Phases = {
		Lockdown = { Name = "Lockdown", Where = "Cell", Dim = true, Call = { "Lights out! Lockdown! On your bunks!", "Lockdown. I don't want to hear a voice on this tier.", "That's lights out, gentlemen." } },
		Count = { Name = "Count", Where = "Cell", Call = { "Count time! On your doors!", "Count! Stand by your cell and stay there!", "Count's up! Nobody moves till it clears!" } },
		Chow = { Name = "Chow", Where = "Chow", Call = { "Chow! Line up, single file.", "Chow time. Move it.", "Chow's up. You snooze, you don't eat." } },
		Yard = { Name = "Yard", Where = "Yard", Call = { "Yard's open!", "Yard time. Out you go.", "Yard. One hour, no nonsense." } },
		Showers = { Name = "Showers", Where = "Showers", Call = { "Showers! Grab your towel, let's go!", "Shower time. Five minutes. Nobody wants to smell you.", "Showers. Single file, no horseplay." } },
		Free = { Name = "Dayroom", Where = "Stand", Call = { "Dayroom's open. Keep it down.", "Free time. Phones are on the wall, don't fight over them." } },
		-- not on the clock: Server.Trouble puts the place on lockdown after a stabbing or a riot (Jail.lock)
		Locked = { Name = "Lockdown", Where = "Cell", Call = { "Lockdown! Lockdown! Everybody on your bunk, NOW!", "Get down and get in your cells! Facility's locked down!", "Lockdown! Hands where I can see them, back to your cells!" } },
	},
	-- Booking and release (the wing on the east end, JailBuilder J.wing)
	Staff = {
		{ Key = "Pruitt", Name = "Officer Pruitt", Seed = 171, Post = "BookOfficer", Lines = { "Line's on the floor. Stand on it.", "Smile. Or don't. Nobody looks at these.", "I've booked your cousin. I'll book your kids." } },
		{ Key = "Dunbar", Name = "Ms. Dunbar", Seed = 188, Post = "BookClerk", Her = true, Lines = { "Clothes and keys, you get back. What was in your pockets is gone. Don't ask me.", "I don't make the rules, baby. I just sign the forms.", "Next." } },
		{ Key = "Lou", Name = "Big Lou", Seed = 203, Post = "Cook", Kind = "Inmate", Lines = { "Line moves when it moves.", "Six years on this spoon. I know what you want before you do.", "Extra scoop costs a soup. Don't look at me like that." } },
		{ Key = "Reyes", Name = "Ms. Reyes", Seed = 214, Post = "Commissary", Her = true, Lines = { "Window's open. Books only, no IOUs.", "You want soups, you need money on your books.", "I count every soup. Don't test me." } },
		{ Key = "Ochoa", Name = "Officer Ochoa", Seed = 226, Post = "VisitCO", Lines = { "ID and the name of who you're seeing.", "No touching the glass. No passing anything. Nothing.", "Sit where I tell you." } },
		{ Key = "Paz", Name = "Nurse Paz", Seed = 238, Post = "Nurse", Kind = "Nurse", Her = true, Lines = { "Sick call's at the counter. Not here.", "Twenty years of stitching up grown men who should know better.", "If it's not bleeding, it can wait." } },
		-- the towers (Server.Rules): a shotgun with rubber rounds, for anybody fighting in the yard
		{ Key = "Tower1", Name = "Tower 1", Seed = 371, Post = "Tower", N = 1, Lines = { "Step away from the tower." } },
		{ Key = "Tower2", Name = "Tower 2", Seed = 386, Post = "Tower", N = 2, Lines = { "Step away from the tower." } },
		{ Key = "Tower3", Name = "Tower 3", Seed = 401, Post = "Tower", N = 3, Lines = { "Step away from the tower." } },
		{ Key = "Tower4", Name = "Tower 4", Seed = 416, Post = "Tower", N = 4, Lines = { "Step away from the tower." } },
	},
	-- Your books: a jail account (data.Jail.Books). Laundry pays into it, people outside put money on it
	-- from the Bank app (Remotes.Books), you can put your own cash on it at the window. What's left comes
	-- back as cash when you walk out. Least/Most = what one send from the phone can be.
	Books = { Least = 5, Most = 500 },
	-- The commissary window in the kitchen wall (part Commissary, Ms. Reyes). Paid from your books.
	-- Soups and stamps are what people trade inside (paying for favors comes in a later step).
	Commissary = {
		FromBank = { 50, 200 }, -- what you can move from your bank account at the window (clean money)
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
		Seconds = 9, -- to eat it
		Door = { -53.5, -40 }, -- x, z: just inside
		Line = { { -72.9, -50 }, { -72.9, -35.6 }, { -54, -35.6 } }, -- where people line up: the trays, then back toward the door
		Gap = 2.1, Serve = 1.1, -- studs between people in line, seconds for each tray
		Eats = { 30, 55 }, -- how long an inmate takes over a tray
		Seat = { 8, 6, Blade = 0.25 }, -- somebody else's table: seconds after the first word, seconds once they stand up, odds of a blade
		Fight = { Chance = 0.22, Start = 0.7, Seconds = 16, Lock = 0.35 }, -- a food fight: odds each meal, odds your tray starts one, how long, odds it ends in lockdown
		Lines = {
			Sit = "Sit down at a table to eat. F throws it.",
			Cut = { "Ey! Back of the line!", "You see all of us standing here?", "No cuts, homie. Back of the line.", "Oh, he's special. He don't wait." },
			Talk = {
				{ "You gonna eat that?", "Yes.", "All of it?", "Man, eat your own." },
				{ "Trade you the bread for the cup.", "What's in the cup?", "Nobody knows, that's why I'm trading." },
				{ "This ain't chicken.", "They said chicken.", "They say a lot of things." },
				{ "Two soups says he don't finish.", "Look at him. He's finishing." },
				{ "My lawyer called.", "And?", "He called to say he's not my lawyer." },
				{ "Look who just sat down.", "I see him.", "Don't look at him, look at me." },
				{ "You ever look at that laundry cart?", "What about it?", "The truck comes twice a day, and that cart leaves with it. That's all I'm saying." },
				{ "I dreamed about tacos.", "Don't.", "Al pastor. With the pineapple.", "I said don't." },
				{ "Eat slow. You eat fast, you're hungry by count.", "I'm hungry right now." },
			},
			FoodFight = { "FOOD FIGHT!", "I ain't eating this no more! FOOD FIGHT!", "Ey! Catch!" },
			Throw = { "Get him!", "In your face!", "Duck!", "That's for my soups!", "Ha!" },
			Hit = { "You did NOT just do that.", "Oh, you're done. You're done.", "Is this in my hair? Is this in my HAIR?" },
			Order = { "Trays DOWN! Everybody sit down!", "Knock it off! Sit down, all of you!", "Who threw that? WHO THREW THAT?" },
			Done = "That's it! Chow's over! Everybody in your cells!",
			Seat = {
				{ "That seat's taken. This is %s's table. Get up.", "You lost? This table's %s. Move.", "Nah. %s eats here. Not you." },
				{ "I said get up.", "Last time I'm saying it. Up.", "You deaf? Move." },
				{ "Then we'll move you!", "Should've got up!", "Wrong table, homie!" },
			},
			SeatGood = { "That's what I thought.", "Keep walking.", "Smart." },
			SeatNote = "That's %s's table. Get up before it turns into something.",
		},
		Menu = { "Beans, rice, a square of cornbread. Next.", "Chili mac. Don't ask what's in it.", "Bologna sandwich and an orange. Move.", "Pancakes and a carton of milk. Lucky day.", "Turkey loaf and green beans. Turkey's a strong word." },
		Closed = { "Kitchen's closed. Chow's in the morning, right after count.", "Nothing on the line right now. Come back at chow." },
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
	Shower = {
		Wear = { Top = "WhiteTank", Bottom = "BlackJorts", Shoes = "Slides" }, -- nobody undresses: shorts and a tank top
		Seconds = 12, -- yours
		Lines = {
			Talk = {
				{ "Who used all the hot water?", "What hot water?" },
				{ "Stop singing.", "It's the echo, man. I can't help it." },
				{ "That's my soap.", "It said County on it.", "It ALL says County on it." },
				{ "Eyes on your own wall, homie.", "Ain't nobody looking at you." },
				{ "Two minutes, then we're out.", "You been saying two minutes for five." },
			},
			Clean = "Clean. You can breathe around people again.",
			Dry = "The water's only on at shower time.",
		},
	},
	Booking = {
		Line = { "Booked for %s. Stand on the line, hold the board up, look at the camera.", "%s, huh. On the line. Board up. Eyes here." },
		Left = { "Turn to your left.", "Left side. Chin up." },
		Right = { "Now your right.", "Other way. Right side." },
		Prints = { "That's you. Step over to the counter, number two on the wall. Prints.", "Pretty. Now the counter under the two. Fingerprints." },
		Press = { "Right hand flat on the glass.", "Now the left.", "Thumbs, both of them. Roll them.", "Got it. Wipe your hands on your shirt." },
		Bag = { "Property window, number three. She'll get you your oranges.", "Number three, Ms. Dunbar. Everything you got goes in the bag." },
		Oranges = "Put these on. Everything else stays with me.",
		Move = { "Booking's done. Through the gate.", "You don't live here. Block's that way, go on." },
		Steps = { -- stays on your screen till you've done it
			photo = "Stand on the line and look at the camera",
			left = "Turn left",
			right = "Turn right",
			prints = "Go to 2, PRINTS, and press E on the glass",
			press = "Keep your hands on the glass",
			bag = "Go to 3, PROPERTY, and press E to hand over your things",
			block = "Go through the gate to the cell block",
		},
		Took = "They kept %s.",
		Fine = "$%d fine came out of your money.",
		NoFine = "You had nothing to pay the fine with.",
		Easy = "You gave up, so they went easy.",
		Done = { "%s. Block's through that door.", "%s. Through the door, find a bunk, keep your head down." },
		Hurry = "Hey. Don't walk off on me. Fine. Put this on and go.",
		LightsOut = "It's lights out, so you don't get the tour. Come on, I'll walk you to your bunk.",
		Linger = 25, -- seconds you can stand around after, before they walk you in
		Wait = 130, -- seconds before they stop waiting on you and just hand you the uniform
	},
	Release = {
		Call = { "Pack it up, you're going home. Property window.", "You're done. Go get your stuff from the window." },
		Collect = { "Sign here. Clothes and keys. The rest is evidence, and evidence doesn't come back.", "One bag, your clothes, your keys. That's all there is. Don't come back." },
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
