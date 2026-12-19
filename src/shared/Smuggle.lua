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
Smuggle.Found = { Pockets = 0.85, Trunk = 0.8, Cargo = 0.92 } -- chance each place gets found, if there's something in it (Cargo: drums in a truck)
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

-- Truck runs (Server.TruckRun): Fausto wants whole drums, brought in a box truck to El Pozo, a dry well
-- out in the desert on his side, east of La Línea. Two ways there: through the checkpoint (they open the
-- back, and a drum can't be hidden) or the dirt back road and the gap in the fence (the sensors, the
-- patrol trucks, a long rough drive where a loaded truck can overheat). Same pay either way.
Smuggle.Truck = {
	Meet = Vector3.new(1640, 0, 712), -- where Chato waits by his pickup (DesertBuilder D.pozo)
	Near = 34, -- the truck's back this close to him
	Pay = 2.2, -- a drum pays this many times what Ozzie gives at the port (about $5,400 for 90 octane)
	Want = { 2, 6 }, -- drums he asks for
	Every = { 1800, 3000 }, -- seconds between drum orders
	First = 240, -- after you first fill a drum, before he asks
	Within = 3600, -- seconds you get
	Unload = 1.6, -- seconds a drum for his guys
	-- breakdowns: a truck with drums in it, off the paved roads, past the city
	Rough = 20, -- every this many seconds of driving on dirt or sand
	Chance = 0.12, -- it might overheat
	Cool = 40, -- seconds before it starts again by itself
	Fix = 7, -- holding the key at the hood: back on the road at once
	Pinch = { 1300, -1400, 1820, 500 }, -- the desert (x from, z from, x to, z to) plus everything past the fence
}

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
	Met = "So you make the fuel. Good. I pay better than anybody on that side. Go home, I'll text you.",
	Drone = "Got the drop. That counts. Thank you.",
	-- Truck runs
	TruckHello = "Ozzie says you fill drums now. I'll take whole drums, more than anybody pays. Bring them in a truck to El Pozo, the old well out east on my side. My cousin Chato waits there.",
	TruckOrder = {
		"%d drums. El Pozo, the well out in the desert on my side. Chato has the money.",
		"I need %d drums for the big race. Truck them to El Pozo. Come through the line or come round, your call.",
		"%d drums, El Pozo. Don't let them open the back at the checkpoint.",
	},
	TruckLate = "Chato waited all day. Forget the drums, I'll text you next time.",
	TruckWhere = "El Pozo. Past La Línea, east into the desert on my side, the old well with the windmill. The checkpoint opens the back of every truck. The back road ends at a gap in the fence, if you can find it.",
	Chato = {
		Idle = { "Fausto didn't say nothing about you.", "Keep driving, man.", "You lost?" },
		NoTruck = { "Where's the truck?", "Back the truck up here first." },
		Shut = { "Open the back.", "Doors are shut, güey." },
		Empty = { "It's empty, man.", "There's nothing back there." },
		Start = { "Órale. Roll them off.", "Vámonos, quick, before somebody sees the dust." },
		Paid = { "Fausto says thanks. Don't get stopped going back with all that.", "All there. Go back the way you came.", "Bueno. Now get out of here." },
		Short = "That's it? He said %d. Bring the rest.",
	},
	Overheat = { "The engine's cooked. Let it cool, or get out and fix it.", "Steam's pouring out of the hood." },
	Fixed = "That'll hold. Go.",
	-- Nando's side of it
	Build = { "Give me a few minutes. Nobody's gonna find this.", "Stand back. This is art." },
	Built = "Done. Under the seats, behind the panels, whatever you paid for. Don't tell nobody who did it.",
	Best = "That's as good as it gets. Any more and the car's just a box.",
	Broke = "Come back with the money. Cash only.",
}

-- By sea (Server.ShipRun): Teo, the bosun of the Estrella del Sur, the old freighter at Pier 9 (PortBuilder).
-- He takes drums aboard at night, hidden among the ship's own cargo, and they sail south before sunrise.
Smuggle.Ship = {
	Meet = Vector3.new(-1330, 0.5, 140), -- where Teo waits: the quay at the north end of Pier 9, the ship's bow beside him
	Near = 34, -- the truck's back this close to him
	Pay = 1.6, -- a drum pays this many times what Ozzie gives (more than Ozzie, less than the long desert run)
	Want = { 3, 8 }, -- drums he asks for: a ship takes more than a pickup
	Every = { 2400, 3600 }, -- seconds between orders
	First = 420, -- after you first know Ozzie, before Teo texts
	Within = 3600, -- seconds you get
	Unload = 1.4, -- seconds a drum for his crew
	Night = { 20, 5 }, -- he's on the quay from this hour to this one (game clock); in the day customs walk the quay
	Port = { -1352, -1114, -372, 420 }, -- Terminal 4 (x from / to, z from / to)
	Spotted = 0.2, -- chance a port cop at the gate notes a truck with drums in it coming in
	Lines = {
		Hello = "Ozzie gave me your number. I'm the bosun on the Estrella del Sur, the old freighter at Pier 9. We sail south, and the captain doesn't count every drum that comes aboard. I'll text you.",
		Order = {
			"We sail before sunrise. %d drums, Pier 9, after dark. Back the truck up to the bow.",
			"%d drums tonight. North end of Pier 9, by the bow. Nights only, the day shift has customs on the quay.",
			"The hold has room for %d drums. Come after dark, Pier 9.",
		},
		Late = "We sailed without you. Next time.",
		Where = "Terminal 4, in through the truck gate off Port Fwy. All the way to the water, north end of Pier 9, where the old freighter's bow is. After dark only.",
		When = "After dark. I'm on the quay from 8 at night until 5. In the day customs walk the quay and I'm not there.",
		Status = "%d drums, Pier 9, after dark. %d minutes before we sail.",
		None = "Nothing right now. The hold's full. I'll text you.",
		Gate = "A port cop at the truck gate wrote down your plate.",
		Teo = {
			Met = "Ozzie's friend. Good. When there's room on the ship, I'll text you.",
			Idle = { "I don't know you.", "Keep walking, this is a working ship.", "You lost, friend?" },
			Day = { "Not in daylight. Come back after dark.", "Customs is all over the quay. Tonight." },
			NoTruck = { "Where's the truck?", "Back the truck up to the bow first." },
			Shut = { "Open the back.", "The doors, friend." },
			Empty = { "Your truck's empty.", "Nothing in there." },
			Start = { "Quick, into the sling. Don't look at the bridge.", "Vamos, roll them over. The derrick takes them up." },
			Paid = { "All aboard. The captain will never know. Go.", "That's the lot. Get the truck out of here before the gate changes shift." },
			Short = "That's all? I said %d. Bring the rest before we sail.",
		},
	},
}

return Smuggle
