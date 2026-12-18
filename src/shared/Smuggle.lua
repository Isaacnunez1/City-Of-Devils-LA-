--[[
	Smuggle: running Redline over the border by car and bringing the money back (the owner, Dec 17).
	  * Nando builds a hidden compartment into your car (three sizes). Only you and your crew see it.
	  * Every car and every person through the checkpoint gets searched by hand (Server.Checkpoint).
	    What they find is luck: pockets and trunks almost always, a compartment much less often.
	  * Fausto, on the other side, texts when he wants cans and waits in the alley behind the shops
	    (Server.Fausto). He pays three times what a can gets in the city, in cash, and the cash has
	    to come back through the same checkpoint.
	Everything here is a number to tune.
]]

local Smuggle = {}

-- What Nando can build, smallest first. Holds = pounds (a can is 1), Found = chance a search finds it.
Smuggle.Compartments = {
	{ Name = "Under the seats", Holds = 20, Price = 1800, Found = 0.4 },
	{ Name = "Behind the door panels", Holds = 40, Price = 4500, Found = 0.25 },
	{ Name = "A false floor", Holds = 70, Price = 9500, Found = 0.12 },
}
Smuggle.Build = 6 -- seconds Nando takes

-- The search at the booths.
Smuggle.Found = { Pockets = 0.85, Trunk = 0.8 } -- chance each place gets found, if there's something in it
Smuggle.CashLimit = 1500 -- more cash than this going north (on you, or in one place in the car) gets taken
Smuggle.Seconds = 7 -- how long the search takes
Smuggle.Line = 560 -- the booths (z): north of this is the city, south of it the other side
Smuggle.Box = { 870, 950, 540, 584 } -- x from / to (the whole road), z from / to: stop in here to get searched
Smuggle.Road = { 870, 950 } -- the checkpoint road between its fences (x)
Smuggle.Clear = 14 -- seconds the arm stays up for you

-- Fausto and the alley (L.alley in tools/build_linea.luau).
Smuggle.Alley = Vector3.new(821, 0.9, 700) -- where he waits
Smuggle.Pay = 180 -- for one 90 octane can: three times the city (about $60). Better octane pays more
Smuggle.Want = { 6, 14 } -- cans he asks for
Smuggle.Every = { 1200, 2100 } -- seconds between orders
Smuggle.First = 300 -- seconds after you're in the business before he first texts
Smuggle.Within = 2700 -- seconds you have before he finds somebody else

Smuggle.Lines = {
	Stop = { "Pull up to the line. Engine off.", "Stop there. Window down.", "Right there. Don't move the car." },
	Walk = { "Stop there. Hands where I can see them.", "Right there. Empty your pockets." },
	Look = { "Where you headed?", "What's the trip for?", "Pop the trunk.", "Anything to declare?", "Step out for me." },
	Clean = { "Go ahead.", "You're good. Move along.", "Alright. Drive safe.", "Go." },
	Found = { "Well, well. What's this?", "Out of the car! Hands up!", "Hands! Show me your hands!" },
	Ran = { "Stop that car!", "Runner! Runner!", "They blew the line!" },
	-- Fausto
	Hello = "Una amiga me dio tu número. They say you make the good fuel. I pay better than anybody up there. I'll text you.",
	Order = {
		"I need %d cans. Bring them across, I'm in the alley behind the shops on this side. Cash when I see them.",
		"%d cans. The races are this weekend and my guys are dry. Same alley.",
		"Oye. %d cans, as soon as you can. You know where.",
	},
	Late = "Forget it. I found somebody else. I'll text you next time.",
	Waiting = { "Took you long enough.", "¿Qué onda? You got it?", "Fast. Nobody's watching back here." },
	Paid = { "Ahí está. Count it later. And don't let them take it at the line.", "Good doing business. Hide that money before the line.", "That's three times what they pay you up there. Don't spend it all at once." },
	Short = "That's it? Bring the rest.",
	Nothing = "You came all this way with nothing? Don't waste my time.",
	Idle = { "Not now.", "I'll text you.", "Keep walking." },
	Drone = "Got the drop. That counts. Thank you.",
	-- Nando's side of it
	Build = { "Give me a few minutes. Nobody's gonna find this.", "Stand back. This is art." },
	Built = "Done. Under the seats, behind the panels, whatever you paid for. Don't tell nobody who did it.",
	Best = "That's as good as it gets. Any more and the car's just a box.",
	Broke = "Come back with the money. Cash only.",
}

return Smuggle
