--[[
	Lives: what makes the people of Los Diablos different from each other. Nobody
	is written by hand: Server.Residents rolls a neighborhood out of these lists,
	always the same one, so the woman on the bench today is there tomorrow.
	Add names, jobs, places or lines here and the neighborhood picks them up.
]]

local Lives = {}

Lives.Names = {
	him = { "Rudy", "Big Curtis", "Memo", "Andre", "Hector", "Slim", "Otis", "Junebug", "Ramon", "Deshawn", "Lalo", "Marcus", "Chuck", "Trey", "Efrain", "Leon", "Pops", "Nacho", "Terrell", "Wendell", "Beans", "Cisco" },
	her = { "Loretta", "Marisol", "Tasha", "Ms. Bea", "Xiomara", "Keisha", "Rosario", "Denise" },
}

-- Who they are when they talk. %s is a name.
-- Bold = stands their ground      Warm = how easily they like you     Nosy = sees things and repeats them
Lives.Voices = {
	Warm = {
		Bold = 0.45, Warm = 0.9, Nosy = 0.5,
		hi = { "Hey now.", "How you doing today?", "You have a good one." }, friend = { "There they go! What's good, %s?", "Hey, %s. You eating right?", "%s! Good to see you." },
		what = { "What you need, baby?", "You need something?" }, bump = { "Careful, now.", "Slow down, you'll hurt yourself." },
		gun = { "You don't need that out here. Please.", "Put that away, there's people living here." }, scared = { "Please. I don't want no trouble with you." },
		hurt = { "You're bleeding! Sit down!", "Oh no. Who did that to you?" }, intro = { "I'm %s. You take care of yourself." },
	},
	Hard = {
		Bold = 0.9, Warm = 0.25, Nosy = 0.2,
		hi = { "Sup.", "Keep it moving." }, friend = { "What up, %s.", "%s. You good." },
		what = { "What.", "You lost?", "Make it quick." }, bump = { "Watch where you going.", "Do that again." },
		gun = { "You gonna use that or just show it off?", "Man, put that up." }, scared = { "I know what you did. I ain't got nothing to say." },
		hurt = { "You leaking, homie.", "Somebody got you good." }, intro = { "%s. Don't wear it out." },
	},
	Nervous = {
		Bold = 0.1, Warm = 0.5, Nosy = 0.7,
		hi = { "Oh! Hey.", "Uh, hi." }, friend = { "Hey, %s. Everything okay?", "Oh good, it's you, %s." },
		what = { "Uh, yeah? What is it?", "Am I in your way?" }, bump = { "Sorry! Sorry.", "My bad, my bad." },
		gun = { "Oh no. No no no.", "I didn't see nothing!" }, scared = { "Please just leave me alone.", "I got a family, man." },
		hurt = { "Is that blood?", "You should, uh, go to a hospital." }, intro = { "I'm, uh, %s. Nice to meet you." },
	},
	Loud = {
		Bold = 0.65, Warm = 0.65, Nosy = 0.95,
		hi = { "Ayy, what's the word?", "Look who's out here!" }, friend = { "AYY, %s!", "%s! Come here, let me tell you something." },
		what = { "Talk to me!", "What it do?" }, bump = { "Hey! I'm walking here!", "Damn, say excuse me!" },
		gun = { "Yo yo yo, chill!", "Oh, so we doing that today?" }, scared = { "Nope. Not you. I'm good right here." },
		hurt = { "Yo, you got hit?!", "Man, you look terrible." }, intro = { "They call me %s. Everybody know me." },
	},
}

-- A day: { hour, what }, and they do that until the next line. Everybody runs a little early or late.
--   home, gone (off the block), bus, bench, court, truck, corner, errand (a shop), walk, yard, boxes, guard
-- N = how many of them   Looks = clothes, by number from Looks.npc   Sex = "him", "her", or nil for either
Lives.Jobs = {
	Loader = { N = 4, Looks = { 5, 8 }, Sex = "him", Day = { { 6, "boxes" }, { 11.5, "truck" }, { 13, "boxes" }, { 17, "bench" }, { 19.5, "corner" }, { 22, "home" } },
		about = { "I move boxes at the freight yard. My back's been done for years.", "They pay by the box. Nobody asks what's in them." } },
	Commuter = { N = 7, Looks = { 8 }, Day = { { 5.5, "home" }, { 7, "bus" }, { 8.5, "gone" }, { 16.5, "walk" }, { 18, "errand" }, { 19.5, "yard" }, { 21, "home" } },
		about = { "Two buses each way, and they still dock me for being late.", "I clean offices downtown. People up there don't know this place exists." } },
	Night = { N = 3, Looks = { 8, 5 }, Day = { { 8, "home" }, { 15, "errand" }, { 17, "bench" }, { 19, "bus" }, { 20.5, "gone" } },
		about = { "I work nights at the hospital laundry. You learn what people bleed on.", "I sleep days. Try it with sirens going." } },
	Guard = { N = 1, Looks = { 5 }, Sex = "him", Day = { { 7, "home" }, { 14, "bench" }, { 16, "truck" }, { 18, "guard" } },
		about = { "I watch the warehouse at night. Twelve an hour to get shot at." } },
	Retired = { N = 5, Looks = { 6 }, Day = { { 6.5, "errand" }, { 9, "bench" }, { 12.5, "truck" }, { 14, "bench" }, { 17, "yard" }, { 20, "home" } },
		about = { "Forty years on this block. It was never good, but it was ours.", "I sit out here so somebody's watching. Nobody else will." } },
	Hooper = { N = 4, Looks = { 2, 1 }, Sex = "him", Day = { { 0, "home" }, { 10, "corner" }, { 13, "truck" }, { 14.5, "court" }, { 19.5, "corner" } },
		about = { "I was gonna go pro. Then my knee said no.", "The court's the only place nobody asks who you run with." } },
	Outside = { N = 6, Looks = { 1, 4, 7, 3 }, Sex = "him", Day = { { 2.5, "home" }, { 10, "errand" }, { 12, "corner" }, { 18, "walk" }, { 20, "corner" } },
		about = { "I'm just outside. Same as yesterday.", "I do a little of this, little of that. Don't worry about it." } },
}

Lives.Weather = {
	Smog = { "Can't even see the hills today.", "Air tastes like a tailpipe." }, Clear = { "You can see the hills. That's how you know something's wrong.", "Nice out. Won't last." },
	Marine = { "This fog gets in your bones.", "Can't see who's coming in this." }, Overcast = { "It's gonna rain. My knee says so." },
	Drizzle = { "I ain't dressed for this." }, Rain = { "Go home, you're getting soaked." }, Storm = { "You hear that thunder? I'm going inside." },
	HotWind = { "That wind makes people crazy. Somebody's gonna get hurt today.", "Wind's been up all day. Everybody's on edge." },
}
Lives.Rain = { "Nah, I'm out of here.", "Aw, come on. Rain?", "Forget this." }

Lives.Friend = {
	him = { "%s is good people. Ask anybody.", "Me and %s go way back.", "If you see %s, tell him call me." },
	her = { "%s is good people. Ask anybody.", "Me and %s go way back.", "If you see %s, tell her call me." },
}
Lives.Rival = { "Don't trust %s. That's all I'm saying.", "%s still owes me money.", "Me and %s don't speak." }
Lives.NoNews = { "Quiet lately. I don't like it when it's quiet.", "Nothing. Which is how I like it.", "Same as always. Bills and sirens." }
Lives.NewsLead = { "You hear?", "Word is,", "Listen.", "You didn't get this from me:" }

-- Two people with nowhere to be. The first one says it, the second one answers.
Lives.Chat = {
	{ "Rent went up again.", "Mine too. For what? The roaches?" }, { "You hear them helicopters last night?", "I don't hear them no more." },
	{ "You still got my drill?", "What drill?" }, { "How's your mother?", "Mean as ever. Thank God." },
	{ "They towed my car again.", "Wasn't even running, was it?" }, { "You working tomorrow?", "If they call." },
	{ "That truck's tacos got smaller.", "Everything got smaller but the price." }, { "I'm about to get out of here for good.", "You said that last year." },
	{ "Somebody took my tires.", "All of them?" }, { "You look tired.", "I been tired since '09." },
	{ "Power went out on my side.", "Pay the bill, then." }, { "You see the game?", "Don't talk to me about that game." },
	{ "He still owe you that money?", "He crosses the street when he sees me." }, { "They closing the laundromat?", "They been closing it since I was a kid." },
	{ "Your cousin out yet?", "Two more months. If he behaves." }, { "That dog was barking all night.", "That wasn't the dog." },
	{ "You find work?", "Work found me. I'm hiding." }, { "Gas went up again.", "That's why I walk." },
	{ "Who's that parked over there?", "Don't look. Just don't look." }, { "Landlord came by.", "I wasn't home. I was on the floor, but I wasn't home." },
	{ "It's hot.", "It's the smog. It holds it in." }, { "You eat today?", "Coffee counts." },
	{ "My nephew got a car.", "Got it, or got it?" }, { "They fixed the light on the corner.", "Give it a week." },
}
-- The people of the other districts (Server.Strollers): names, and what they say about where they live.
-- They use the same voices as everybody else. Nobody has the name of somebody from The Flats.
Lives.Districts = {
	["Barrio Ceniza"] = {
		him = { "Chava", "Don Beto", "Güero", "Nando Jr.", "Tavo", "Primo", "Chepe", "Abel", "Rigo" }, her = { "Doña Lety", "Yoli", "Carmen", "Araceli" },
		about = { "Three generations in this barrio. The freeway came through and took half of it.", "San Miguel's doors are open all night. Go in if you need to.", "The towers got no elevator since spring. Sixth floor. With groceries.", "Best bread in the city is on Panadería Row. Don't argue with me.", "I send half of it home every Friday. The other half goes to rent." },
		chat = { { "You going to Mass Sunday?", "If my knees go, I go." }, { "The panadería raise the price again?", "Fifty cents. For a concha." }, { "My cousin crossed last week.", "He calling you for money yet?" } },
	},
	["Industrial Belt"] = {
		him = { "Dutch", "Big Sal", "Rusty", "Kowalski", "Ignacio", "Stitch", "Earl", "Pelón", "Gus", "Manny" }, her = { "Jo", "Big Trish" },
		about = { "I been at Steel & Iron nineteen years. Nine fingers. Do the math.", "They cut the second shift. Now the first shift does both.", "Trains stop rolling, this whole place stops eating.", "You want work? Stand by a gate at five in the morning with boots on.", "Half these sheds are empty. The other half, don't ask." },
		chat = { { "Crane's down again.", "Crane's been down since it went up." }, { "You get your check?", "I got a check. It bounced." }, { "Smell that?", "I stopped smelling that in the nineties." } },
	},
	Kingsdale = {
		him = { "Reggie", "Deacon Price", "Tone", "Malik", "Uncle Clyde", "Jamal", "Coach Wes", "Quincy", "Cornell" }, her = { "Ms. Odessa", "Monique", "Sister Faye", "Brianna" },
		about = { "Kings Plaza used to have a movie house. Now it's got a guard.", "New Hope feeds people Wednesdays. Nobody asks your name.", "I coach at the Courts. Keeps the young ones busy till dark.", "You come across the avenue? Be polite over here.", "The river floods every time it rains hard. City knows. City don't care." },
		chat = { { "You coming to the cookout?", "Who's on the grill? Then no." }, { "Coach got them kids running again.", "Better running laps than running from something." }, { "The Plaza guard follow you too?", "Brother, I've been shopping there since I was six." } },
	},
	["Jade Row"] = {
		him = { "Uncle Wen", "Kenny", "Old Lau", "Danny Cho", "Mr. Park", "Vinh", "Jae", "Tommy Li", "Bao" }, her = { "Auntie Mei", "Mrs. Tran", "Linda", "Suki" },
		about = { "Night Market's slow till the sun goes down. Then you can't move.", "My family had that corner before they built the gate.", "Try the dumplings at the Plaza. Tell them Auntie sent you. It won't help.", "Orchid Towers. Forty families, two washing machines.", "Tourists take a picture of the gate and go home. Fine by me." },
		chat = { { "You open late tonight?", "I open till my feet say no." }, { "Your son call you?", "He texted. A picture of a sandwich." }, { "Parking's bad again.", "Parking was never good." } },
	},
	Downtown = {
		him = { "Preston", "Walt", "Mr. Ames", "Julian", "Security Mike", "Felix", "Arthur", "Desmond" }, her = { "Claudia", "Nadia", "Ms. Whitlock", "Renee", "Paige" },
		about = { "I work on the thirty-first floor. I've never opened a window.", "Nobody lives downtown. They just haven't left yet.", "City Hall closes at four. The people in it close earlier.", "I park on the roof of the Garage. Walk down in pairs, okay?", "My loft has exposed brick. That means they didn't finish it." },
		chat = { { "Is this meeting about the other meeting?", "It's the one before that one." }, { "They towed me from my own building.", "Which one? Mine too." }, { "Coffee's seven dollars now.", "And you're holding one." } },
	},
	["Cresta Heights"] = {
		him = { "Bradley", "Dr. Moss", "Sterling", "Grant" }, her = { "Vivian", "Celeste", "Mrs. Ashford" },
		about = { "You can see the whole city from here. That's the point. It's down there.", "We pay for our own guards. The police take too long to drive up.", "Are you with one of the crews? The gardening crews, I mean.", "The coyotes took the neighbor's dog. And then the neighbor moved." },
		chat = { { "Did you see what they're building?", "I saw what they're blocking." }, { "The gate code changed again.", "Good." } },
	},
	["Port Diablo"] = {
		him = { "Swede", "Cap", "Marlon", "Teddy", "Big Ivan", "Oso", "Chucho", "Finn", "Rook" }, her = { "Dot" },
		about = { "Ship comes in, we empty it. Ship goes out, we sleep.", "Every box has a number. Some have two.", "You shouldn't be walking around in here without a vest.", "Union says eight hours. The boat says when it's done." },
		chat = { { "What's in the blue ones?", "Not my box, not my business." }, { "Night boat coming?", "There's always a night boat." } },
	},
}
Lives.Agree = { "For real?", "That's messed up.", "On this block? Figures.", "Keep your voice down." }

-- What they say about things that happen in front of them (Server.Objects, Server.Happenings)
Lives.Trash = { "That's nasty.", "You lose something?", "Ain't nothing in there. I checked.", "Times is hard, huh." }
Lives.Fight = {
	start = { "Say it again. Say it to my face.", "You owe me money.", "You been talking about my mama?", "Keep my name out your mouth.", "I told you don't come around here." },
	back = { "Or what?", "I ain't scared of you.", "Man, get out my face.", "Do something, then." },
	crowd = { "Ohhh!", "He hit him!", "Break it up! Break it up!", "Somebody get this on video!", "Get him off him!", "That's enough!" },
	over = { "Stay down.", "That's what I thought.", "Don't come back around here." },
}
Lives.Fire = { "Whose car is that?", "Get back, it's gonna blow!", "Somebody call somebody!", "That's the second one this month.", "Insurance job. Watch." }
Lives.Dark = { "There go the lights.", "Not again.", "Every time it gets hot, I swear.", "Who didn't pay the bill?" }
Lives.Arson = { -- somebody lit a car (Server.Happenings)
	run = { "Go, go!", "Burn.", "That's for you, homie.", "Told him." },
	saw = { "Yo! He just lit that car!", "Somebody call it in, he set it on fire!", "You see that? He poured gas on it!", "Hey! HEY!" },
}
Lives.Vendor = { "Elotes! Fruta fresca!", "Mango, sandia, pina!", "Fruit cups, five dollars!", "Elotes, elotes!" }

return Lives
