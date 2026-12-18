--[[
	Raid: how a home gets noticed, and what happens when the police have had
	enough of it. Data only: Server.Suspicion keeps the score (0 to 100, saved with
	the home), Server.Raids runs the raid.
]]

return {
	-- What people notice, per minute, for each one that's working
	Smell = { Pot = 0.1, Planter = 0.3, HydroRack = 0.4, BoilerStill = 1, ColumnRefinery = 1.4, Cracker = 3.5, MixingDrum = 0.5, CanningBench = 0.8, DrumFiller = 0.7 },
	Noise = { Press = 1, ColumnRefinery = 0.6, Cracker = 3, MixingDrum = 0.9, DrumFiller = 0.5 },
	Filter = 0.4, -- smell that's left with a carbon filter running (two of them: this again)
	Foam = 0.3, -- noise that's left behind a blanket
	MostGear = 2, -- more of either does nothing
	Calm = 0.6, -- what it loses each minute while you work...
	Idle = 1.5, -- ...and while nothing's running

	-- Things that happen
	Visit = { Owner = 0.3, Other = 1.2, Every = 15 }, -- people in and out (counted once per this many seconds)
	Shots = 5, ShotsRange = 80, ShotsEvery = 20,
	Killed = 8, KilledRange = 90,
	Kicked = 5, -- somebody broke in
	Known = 8, -- you got caught with Redline or dealing it

	-- What you see coming
	Stages = { 30, 55, 78 }, -- talk, somebody watching, a warrant getting written
	Talk = { -- Lenny, when you ask what people are saying
		"Nothing. Keep it that way.",
		"Lady next door asked me what the smell is. I said you cook a lot.",
		"There's a car been sitting on that street that isn't anybody's. I'm not telling you how to live.",
		"You need to get whatever you got out of there. I'm serious. Today.",
	},
	Warn = { -- Lenny, the moment it gets there
		"Neighbors are asking about your place. The smell. I said you cook a lot. So cook less.",
		"Some guy's been parked down from your place all day. Leather jacket. Doesn't live there. Just telling you.",
		"A cop came by asking for a copy of your lease. I gave it to him. I got kids.",
	},
	Chuy = "Friend of mine says your street's hot. Get a carbon filter for the smell and hang a blanket by the press. I got both.",

	-- The man in the parked car
	Detective = { Name = "Det. Moss", Seed = 5, Price = 40, -- times a day's rent
		Yes = 0.65, Down = 35, Again = 30 * 60, No = 10,
		Stranger = { "Waiting on my wife. Keep walking.", "Nice night. Go enjoy it somewhere else." },
		Owner = { "Nice place you got there. Lot of fans running for one person.", "You know I can smell it from here? With the windows up." },
		Why = "Parking's free on this street. It's a free country.",
		Took = "Huh. Must be the wrong address. Happens all the time.",
		Refused = "That's going in the folder. It's a thick folder.",
		Again_ = "I already did you a favor. Don't push it.",
	},

	-- A friend downtown: a cop who took your money once
	Friend = { Odds = 0.75, Tip = "It's signed. They're loading the van right now. You didn't hear it from me.",
		Cold = "Nobody's looking at you. Stay boring.", Warm = "Your address came up. Just talk, so far.", Hot = "There's a folder on you. They're asking for a judge.", Wanted = "You're on the board downstairs. Why are you texting me?", None = "You don't even have a place. What do you want?" },

	-- The raid
	Lead = 50, -- seconds from the signature to the van turning the corner
	Between = 8 * 60, -- at least this long between raids in the same city
	Team = 5, Health = 190, Damage = { 9, 15 }, Every = { 0.7, 1.5 },
	Knock = 4, -- seconds to open up
	Hits = 3,
	Sweep = 9, -- seconds with nobody left standing before they start carrying things out
	Longest = 180,
	Sealed = 20 * 60, -- police tape, in seconds you're playing (two in-game days)
	Cool = 30 * 60, -- no new warrant on the same place this soon after
	After = 60, -- suspicion if you fought them off
	CopPay = 140, CopRange = 50,
	Shout = { "POLICE! SEARCH WARRANT!", "POLICE! OPEN THE DOOR!" },
	Enter = { "POLICE! GET DOWN!", "ON THE GROUND! NOW!", "PUT YOUR HANDS UP!" },
	Drop = { "DROP THE GUN! HANDS UP!", "DROP IT! HANDS UP!" },
	Hands = { "PUT YOUR HANDS UP!", "HANDS UP! NOW!", "HANDS UP OR YOU'RE GETTING TASED!" },
	Rifle = 24, -- rounds left in the one you take off them
	Clear = { "Clear!", "Kitchen's clear!", "Room's clear!" },
	Found = { "Look at this setup.", "Take all of it. The machines too.", "Smells like a gas station in here." },
	Empty = "There's nothing here. Who signed this?",
	Runner = { "RUNNER! RUNNER!", "He's out the door!" },

	-- Player cops making a case
	Proof = { Needs = 45, Pay = 25, Adds = 8, Seen = 20, -- how hot a place has to be before there's anything to see
		AskEvery = 60 },
	Neighbor = { -- what people tell a cop. %s = the address
		"You didn't hear it from me. %s. It smells like a gas station at night.",
		"%s. Fans going all night, people in and out. I got a kid, I can't sleep.",
		"I'd look at %s. That's all I'm saying.",
	},
	Silent = { "I don't talk to police.", "I didn't see nothing. Nobody did.", "You're gonna get me hurt. Go away.", "Ask somebody else, officer." },
	Nothing = { "It's quiet on this block. For once.", "Nothing to tell you. Really." },
}
