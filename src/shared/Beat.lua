--[[
	Beat: being a cop. What the sergeant says, what dispatch sends you to, and
	what it pays. Data only: Server.Badge runs it.
]]

return {
	Share = 3, -- one player cop for every three people on the server...
	AtLeast = 2, -- ...but always room for this many
	Rounds = 45, -- in the duty pistol
	Vest = 130, -- health on duty
	Suspended = 10 * 60, -- seconds, after you get caught doing something

	Cut = 0.5, -- you get this much of the fine when you bring in a player
	SamePerson = 15 * 60, -- no pay for the same player again this soon
	Seized = { Gun = 25, Goods = 5 }, -- for what you take off a body

	-- Arrests, what they call you, and how much more you make
	Ranks = {
		{ 0, "Officer", 1 },
		{ 8, "Officer II", 1.15 },
		{ 25, "Senior Officer", 1.3 },
		{ 60, "Detective", 1.5 },
		{ 120, "Sergeant", 1.8 },
	},

	Sergeant = { Name = "Sgt. Voss", Seed = 171,
		Hello = { "If you're here about the parking ticket, wrong trailer.", "Make it quick. The AC's broke.", "You lost? Or you looking for work?" },
		Pay = "Nothing for standing around. You get paid per arrest, and half the fine when you bring in somebody real. Move up and it's more.",
		Yes = "Congratulations, you're police. Uniform's on you. Don't embarrass me.",
		Full = "Roster's full. Come back when somebody quits. Somebody always quits.",
		Armed = "Whatever's in your pockets, get it out of my trailer. No guns, no Redline. Then we talk.",
		Wanted = "You've got some nerve walking in here.",
		Suspended = "You're suspended. Go home and think about it.",
		Again = { "What do you need?", "You're supposed to be outside." },
		Signed = "Judge owes me one. Team rolls in a minute. Be there when the door goes.",
		Unsigned = "Judge won't sign another one this soon. Keep an eye on it.",
		Bye = "Leave the pistol. See you tomorrow, or don't.",
	},
	Partner = { "Quiet tonight. I hate quiet.", "You take the north side, I'll take the taco truck.", "Watch your back out here.", "Voss still yelling?" },

	-- What people do out there when they think nobody's looking. Pay for bringing them in.
	CallEvery = { 25, 55 }, -- seconds between calls
	GiveUpAfter = 150, -- then they're gone
	RunSpeed = 15.5,
	Runs = 0.65, -- how many of them run
	Shoves = 0.25, -- how many get loose the first time
	Offers = 0.3, -- how many have money for you
	Calls = {
		{ Name = "vandalism", Says = "somebody tagging a wall", Pay = 40, Act = "Push", Caught = { "It's art, man.", "That was already there." } },
		{ Name = "car burglary", Says = "somebody pulling door handles", Pay = 55, Act = "Push", Caught = { "That's my cousin's car.", "I dropped my keys. In there. Yeah." } },
		{ Name = "purse snatching", Says = "somebody grabbed a purse", Pay = 60, Caught = { "She gave it to me!", "I was giving it back." } },
		{ Name = "stolen phones", Says = "somebody selling stolen phones", Pay = 50, Act = "Phone", Caught = { "These are all mine. I got a lot of friends.", "I got receipts. At home." } },
		{ Name = "vandalizing a meter", Says = "somebody beating on a parking meter", Pay = 35, Act = "Push", Caught = { "It ate my card!", "You ever pay for parking out here? You'd hit it too." } },
		{ Name = "an old warrant", Says = "a man with an old warrant", Pay = 65, Act = "Arms", Caught = { "From 2019? Come on.", "I was gonna take care of that Monday." } },
	},
	Spotted = { "Nope.", "Aw, hell.", "I didn't do nothing!", "Police!" },
	Loose = { "Get off me!", "You gotta be faster than that!" },
	Paid = "I didn't see you either.",
	Taken = "A car's coming for you. Sit tight.",
	Kinds = { -- what dispatch calls the outfits in Server.Looks
		Block = "black puffer, hood up", Tank = "white tank top", Hustler = "grey hoodie, hood up", Drill = "black hoodie, face covered",
		Local = "work jacket", Vet = "older guy, tank top", Crew = "red hoodie", Casual = "jeans, plain shirt", Woman = "woman, dark hair",
	},
}
