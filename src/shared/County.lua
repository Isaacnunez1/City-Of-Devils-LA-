--[[
	County: the jail. How long you get, what it costs to get out, and who's in
	there with you. Data only: Server.Jail runs it. Time only counts while you play.
]]

return {
	Name = "County Jail",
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

	VouchLoads = 6, -- loads folded before the old man puts in a word
	VouchPay = 1.15, -- what that's worth when you sell to Chuy

	Inmates = {
		{ Key = "Deacon", Name = "Deacon", Seed = 9, Lines = {
			"Laundry's on the wall over there. Every load you fold, they knock a little off. That's the only honest thing in here.",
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
	},
	Hello = { "First night's the worst one. Fold some laundry, it goes faster.", "New guy. Phones are on the wall. Bail's at the window.", "Don't take the top bunk in A4. Don't ask." },

	Guards = {
		{ Name = "Deputy Hale", Seed = 112 },
		{ Name = "Deputy Ruiz", Seed = 127 },
		{ Name = "Deputy Stark", Seed = 143 },
	},
	GuardLines = { "Keep moving.", "Back to your side.", "You got somewhere to be? No? Then be here.", "Count's at nine." },
	Caught = { "Hey! Get away from that drain!", "Step away from the grate! Hands!" },
}
