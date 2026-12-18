--[[
	Clients: the people Beto's boxes go to (DESIGN.md 12b item 15). Every client is a
	resident of The Flats (Server.Residents: same name, face and home you see on the
	street), with one of these ways of being. Server.Clients picks them and runs the
	hand-offs; Server.Deliveries does the rest of the job.

	In the lines: %s = the address, %d = the pay.
	Where = where they meet you, from their front door (Spots). What's in the boxes:
	stereos, sneakers and car parts, never anything else (DESIGN.md section 14).
]]

local Clients = {}

-- Where the hand-off happens, in the frame of their front door (-Z is out to the street).
Clients.Spots = {
	Door = CFrame.new(1.5, 0, -5.5), -- they come out to the walk
	Crack = CFrame.new(0.6, 0, -2.4), -- the door opens a hand's width
	Porch = CFrame.new(1, 0, -3.6),
	Gate = CFrame.new(7.5, 0, -3), -- the side gate
	Window = CFrame.new(-5, 0, -2.6),
	Garage = CFrame.new(10, 0, -8),
	Car = CFrame.new(2.5, 0, -15), -- in a car out front
}

Clients.Like = { Least = -6, Most = 10, Fast = 1, Slow = 0, Late = -3, Tip = 0.03 } -- how much each kind of delivery moves it, and pay per point
Clients.Fast = 0.5 -- delivered with this share of the time still left counts as fast
Clients.Neighbor = 0.1 -- now and then somebody else takes it in
Clients.Again = 0.25 -- after a good one, they ask for another later
Clients.CopRange = 80 -- a cop this close to their door and they wave you off for a bit
Clients.CopWait = 30
Clients.Evening = { 17.5, 23.9 } -- the night-shift nurse only answers then

-- Ten ways of being. Each one texts in their own voice.
Clients.Kinds = {
	Impatient = {
		Where = "Door",
		Intro = { "beto gave me ur number. %s. $%d. how long" },
		Ask = { "%s. $%d. how long", "u free? %s $%d", "need one at %s. $%d. fast" },
		Ok = { "k", "ok hurry" },
		Nag = { "??", "u close?", "bro" },
		Door = { "Finally.", "Took you long enough." },
		Thanks = { "Bet.", "Aight. Go." },
		Late = { "forget it. found somebody else" },
		Reply = { "u got one or not" },
	},
	Paranoid = {
		Where = "Gate",
		Intro = { "Beto said I could trust you. Side gate at %s. Don't knock. Don't park out front. $%d.", "This is Beto's friend. %s, side gate, no knocking. $%d." },
		Ask = { "Side gate. %s. Nobody follows you. $%d.", "Same as before. Gate at %s. $%d. Don't knock." },
		Ok = { "Text when you're on the block. Not before.", "Side gate. Remember." },
		Door = { "Anybody see you?", "Quick. Quick." },
		Thanks = { "Go. Don't walk straight home.", "We never met." },
		Late = { "Not happening anymore. Lose my number." },
		Cop = { "There's a cop car on my street. Keep walking. Circle the block.", "Cops. Go around. Come back in a minute." },
		Reply = { "Don't text me unless it's business." },
	},
	Grandma = {
		Where = "Porch",
		Intro = { "Hola mijo, Beto me dio tu número. I need one box at %s, I pay $%d. Thank you mijo 🙏", "Hello this is Beto's tia friend. One box please to %s. $%d. God bless" },
		Ask = { "Mijo can you bring me one more 🙏 %s, $%d", "Hello mijo, %s. $%d. Come hungry 😊" },
		Ok = { "Ay gracias mijo 🙏", "Ok I am waiting on the porch" },
		Door = { "Ay, look at you. Come, come.", "There you are. Did you eat today?" },
		Thanks = { "Take this, you're too skinny.", "Here, for the walk. Don't say no." },
		Late = { "Mijo I waited all day. Ok. Maybe next time." },
		Gift = { "Horchata", "FruitCup", "SweetTea" },
		Reply = { "Are you eating mijo?" },
	},
	Tipper = {
		Where = "Door",
		Intro = { "Yo! Beto says you're the guy. %s. $%d, more if you're quick 💸", "Beto put me on. %s. $%d plus something for you." },
		Ask = { "My guy!! %s. $%d + tip 💸", "Need another one at %s. $%d. You know I take care of you" },
		Ok = { "That's what I'm talking about", "🙌" },
		Door = { "My guy!", "Look at this guy. Always on time." },
		Thanks = { "Keep the change. All of it.", "Extra in there for you." },
		Late = { "Damn, I needed that. It's cool. Next time." },
		Pay = 1.4,
		Reply = { "You good? Need anything?" },
	},
	Cheap = {
		Where = "Door",
		Intro = { "beto said u charge fair. %s. $%d. thats already a lot", "%s. i can do $%d. beto gave me ur number" },
		Ask = { "%s. $%d and thats being generous", "%s, $%d. dont be late i aint paying for late" },
		Ok = { "ok", "fine" },
		Door = { "That's it? It's small.", "Box got a dent. Hm." },
		Offer = { "All I got on me is $%d. Take it or leave it.", "I'm a little short. $%d." },
		Thanks = { "Yeah yeah.", "Alright, alright." },
		Gave = { "Fine. Here. Happy?", "Man. Fine." },
		Kept = { "That's what I got. Take it.", "Nope. That's it." },
		Late = { "late. not paying for late. forget it" },
		Reply = { "how much u charging now" },
	},
	Gamer = {
		Where = "Door",
		Intro = { "yo beto said u deliver. %s $%d. my lil bro will get the door im in a match", "%s. $%d. ill send my brother i cant pause" },
		Ask = { "%s $%d. brother gets the door", "need another. %s $%d. in ranked rn" },
		Ok = { "bet", "ok send it" },
		Door = { "My brother said give you this.", "He's playing. He said here." },
		Thanks = { "He says thanks.", "Bye." },
		Late = { "my brother waited 20 min bro. forget it" },
		Brother = true, -- somebody else opens up
		Reply = { "cant talk in a match" },
	},
	Mechanic = {
		Where = "Garage",
		Intro = { "Beto's courier? Good. Bring it to the garage at %s, back of the house. $%d.", "Beto sends me parts through you now. %s, garage side. $%d." },
		Ask = { "Need a part. Garage at %s. $%d.", "Another one for the garage, %s. $%d. Door's up." },
		Ok = { "Garage is open. Come around the side.", "I'm under a car, just come in." },
		Door = { "Set it there. Hands are greasy.", "That the one? Good." },
		Thanks = { "That'll get her running.", "Perfect. Tell Beto I'll need more." },
		Late = { "Customer left. Don't need it now." },
		Reply = { "You know anybody selling rims?" },
	},
	Checker = {
		Where = "Door",
		Intro = { "Hi, this is from Beto. One box to %s please. $%d. I check everything before I pay, ok?", "Beto gave me your number. %s. $%d. Bring it sealed." },
		Ask = { "%s. $%d. Sealed please.", "One more at %s. $%d. I'll check it." },
		Ok = { "Ok. Sealed.", "Ok thank you." },
		Door = { "Let me look at it first.", "Hold on. Let me see." },
		Check = { "Seal's good... corners good...", "Hm. Ok. Ok." },
		Thanks = { "It's all there. Here.", "Good. Thank you." },
		Late = { "I'm not home anymore. Sorry." },
		Reply = { "Was it sealed when you got it?" },
	},
	NotHome = {
		Where = "Porch",
		Intro = { "beto gave me ur # . %s . $%d . i might be a few min late tho lol", "Hey!! %s, $%d. Text me when ur there I might be out" },
		Ask = { "%s, $%d. might not be home right away lol", "Hey!! %s again. $%d" },
		Ok = { "ok!! 😅", "omw home too" },
		Wait = { "sorry sorry not home yet 😩 one min wait there", "2 min!! dont leave" },
		Door = { "Sorry sorry! Traffic.", "I'm here I'm here!" },
		Thanks = { "Thank you for waiting!!", "You're the best, sorry again." },
		Late = { "omg i forgot. sorry. next time" },
		Reply = { "Sorry I'm never home lol" },
	},
	Nurse = {
		Where = "Window",
		Intro = { "Hi. Beto gave me this number. I work nights, so evenings only. %s, $%d. Knock on the window on the left.", "Evening deliveries only please. %s. $%d. Window on the left." },
		Ask = { "Before my shift: %s, $%d. Window.", "%s, $%d. I leave at 11." },
		Ok = { "Thank you. I'm by the window.", "Ok. I have to leave soon." },
		Door = { "Hi. Through here.", "Thanks for coming before my shift." },
		Thanks = { "Have a good night. Be safe out there.", "Thank you. Got to go." },
		Late = { "Had to leave for my shift. Another time." },
		Evening = true,
		Reply = { "On shift. Text later." },
	},
}
Clients.Order = { "Impatient", "Paranoid", "Grandma", "Tipper", "Cheap", "Gamer", "Mechanic", "Checker", "NotHome", "Nurse" }

-- Somebody else at the door.
Clients.NeighborLines = { "They're not home. I'll give it to them.", "She asked me to grab it. Here." }
Clients.AgainLines = { "Can you bring another one tomorrow? Same thing.", "I'll need another one soon. I'll text you." }
Clients.Complain = "%s says you never showed. Don't make me look bad." -- Beto

return Clients
