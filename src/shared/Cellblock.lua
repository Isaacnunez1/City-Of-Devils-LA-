--[[
	Cellblock: more of County's data (the rest is in County):
	  Blades  who carries one, who sells them (Server.Blades)
	  Cellie  the one on the top bunk, and lights out (Server.Cellie)
	  Court   bail that fits what you did, and three kinds of lawyer (Server.Court)
	  Goods   what gets in past the gate, and what happens if they see a phone (Server.Contraband)
]]

return {
	Blades = {
		Carry = 0.3, -- share of them with one on any day
		Pull = 0.1, -- odds each swing of a fight between two of them, once it's gone on a while
		After = 6, -- swings before that
		Every = 480, -- seconds between two stabbings like that
		OnYou = 0.35, -- odds somebody with one pulls it on you in a fight
		Frisk = 0.08, -- odds a CO searches the inmate he's looking at
		By = "Vince", -- sells them
		Price = 45, Soups = 8,
		Lines = {
			Offer = "You look nervous. Nervous people pay. Forty-five off your books, or eight soups, and you got something with a point on it.",
			NotNow = "Not now. Look who's looking.",
			Soups = "That's not eight soups.",
			Books = "Your books say you're window shopping.",
			Full = "Your hands are full. Come back.",
			Sold = { "You never met me.", "Keep it in the wall, not in your sock." },
			Got = "A shank. In your pockets a pat-down finds it. The loose block in your cell hides it better.",
			Took = "He had a shank on him. It's yours now.",
			Pull = { "You done now!", "Come here!", "I told you!" },
			Frisk = { "You. Hands on the wall.", "Don't move. What's in the waistband?", "Arms out. You know how this goes." },
			Found = { "Look at this. Box. Now.", "That's a blade. Let's go." },
			Clean = { "Alright. Move along.", "Clean. Get out of my face." },
		},
	},

	Cellie = {
		Hello = { -- one of these the first time you stand in the cell together
			{ "You're my new cellie. Top bunk's mine. Don't touch my radio.", "Lights out, you lie down and you stay down. They write you up for standing around." },
			{ "Great. Another one. Bottom bunk's yours.", "I don't snore. If somebody tells you I snore, they're lying." },
			{ "You clean? Good. We keep this cell clean.", "That loose block back there? I never saw it. Neither did you." },
		},
		Night = { -- a line at a time, in the dark
			{ "You awake?", "What'd you do, anyway?", "...Forget it. I don't wanna know." },
			{ "You hear that? That's the pipes.", "First month I thought it was somebody crying.", "Sometimes it is." },
			{ "When I get out I'm eating a whole chicken. By myself. In the car.", "Not sharing. Don't ask." },
			{ "My daughter turns six Saturday.", "I told her I work on a ship.", "Go to sleep." },
			{ "They count us every day. Like we'd go somewhere.", "I mean. Some do." },
			{ "Stay off the court tomorrow. I heard something.", "That's all I heard." },
		},
		Up = { "Lights out. On your bunk.", "I'm not gonna tell you twice. Lie down.", "That's a write-up. Enjoy the extra minute." },
		First = 35, Again = 30, -- seconds on your feet after the doors shut, and between one word and the next
		Adds = 60,
		Written = "Written up for being off your bunk. One more minute.",
	},

	Court = {
		-- On top of County.Bail: dollars for each time they had you for it
		More = { Cop = 4000, Shooting = 3000, Stabbing = 2500, Robbery = 2500, Heist = 10000, Escape = 15000, Arson = 3000, PoliceCar = 4000,
			Carjack = 1500, GunSale = 3000, Making = 4000, HitRun = 1500, Smuggling = 2000, Docks = 2000, Checkpoint = 3000 },
		Most = 75000,
		Never = "CopDown", -- killed a cop: no bail at any price. Only a lawyer can do something
		-- Win = you walk, Deal = a share (Off) of what's left. PerCop = what every dead cop takes off the odds.
		Order = { "Public", "Mid", "Top" },
		Lawyers = {
			Public = { Name = "Public defender", Price = { 0, 0 }, Win = 0.05, Deal = 0.2, Wait = { 300, 480 }, Off = { 0.1, 0.25 },
				Says = "Uh, hi. I have two hundred of you. What was your name again? I'll see what I can do.", Odds = "He almost never wins." },
			Mid = { Name = "Marty Feld", Price = { 8500, 12500 }, Win = 0.35, Deal = 0.4, Wait = { 180, 300 }, Off = { 0.25, 0.45 },
				Says = "Marty Feld, you've seen the bus benches. I know the judge's clerk. That's worth something. Not everything. Something.", Odds = "He wins some. He deals more." },
			Top = { Name = "Vivian Castellane", Price = { 26000, 36000 }, Win = 0.62, Deal = 0.3, Wait = { 120, 200 }, Off = { 0.45, 0.7 },
				Says = "I don't do payment plans and I don't like losing. I can't promise you a judge, though. Nobody can.", Odds = "She wins more than anybody." },
		},
		PerCop = 0.06, Least = 0.35, -- never under this share of the odds
		Again = 420, -- seconds after a hearing that didn't free you before anybody files again
		Lines = {
			Window = "You've got %s left. Bail's $%s. Bank or cash, I don't care which.",
			NoBail = "You've got %s left. No bail, not for killing a cop. Judge's orders. You want out, you need a lawyer.",
			Crew = "%s just called from County. %s. $%s and they walk.",
			CrewNo = "%s just called from County. %s. The judge said no bail. A lawyer's the only way.",
			Pick = "You get one free. The good ones cost. Who do you want?",
			Filed = "%s is on it. You'll hear when the judge gets to you, in a few minutes.",
			Still = "%s already filed. You're waiting on the judge, about %s.",
			Wait = "The judge just saw you. Nobody can file again for %s.",
			Broke = "You don't have $%s in the bank.",
			Win = { "The judge didn't like the arrest report. Neither did I. Charges dropped: you're released today.", "The witness never showed. Case dismissed. Collect your property at the window." },
			Deal = { "The District Attorney took a deal: %s off your time. It isn't freedom, but it's something.", "The judge was in a good mood: %s off what you had left." },
			Lose = { "Denied. I'm sorry. The judge read the report twice and looked at me like I wrote it.", "Motion denied. Your time stands as it is." },
			LosePaid = { "Denied. The fee covers the work, not the judge. We can file again in a while.", "The judge wouldn't move. We can file again in a while. The fee's the fee." },
			Title = "the Superior Court of Los Diablos",
			Out = "Your lawyer got you out.",
			CrewHired = "She's on it. %s gets a hearing in a few minutes. $%s.",
			CrewHas = "%s already had their day with the judge. Nothing I can file right now.",
			CrewBroke = "$%s. Cash on you, or your Street Fund. Lawyers don't do stories.",
		},
	},

	Goods = {
		By = "Vance", -- the officer who takes money
		Order = { "Phone", "Care", "Blade" },
		Items = {
			Phone = { Name = "A phone", Price = 400, Phone = true },
			Care = { Name = "Soups and coffee", Price = 60, Give = { Soup = 10, Coffee = 3 } },
			Blade = { Name = "Something with a point", Price = 150, Weapon = "Shank" },
		},
		Wait = { 80, 160 }, -- seconds till it's in your wall
		Lost = 0.13, -- odds it gets found on the way
		Seen = 1.1, -- seconds a CO has to look at a phone in your hand
		Adds = 120, -- for getting caught with one
		Lines = {
			Offer = "You didn't hear this from me. My wife's birthday's coming up, and I get paid like a crossing guard. You need something from outside?",
			Pick = "Bank, not books. Books leave a trail. What do you need?",
			Busy = "One thing at a time. There's already something moving.",
			Broke = "Come back with money.",
			Ok = "Check the loose block in your cell in a while. Not now. A while.",
			Lost = "Word is they found something in the laundry this morning. It was yours. It's gone.",
			Here = "Somebody left something behind the loose block in your cell.",
			Got = "Behind the block: %s.",
			Full = "There's more in the wall, but you can't carry it.",
			GotPhone = "a phone in a sock (don't let a CO see it)",
			GotBlade = "a shank",
			See = { "Is that a phone? Is that a PHONE?", "Hey! What's in your hand?" },
			Give = { "Give it here.", "That's mine now." },
			Took = "They took the phone. Two more minutes.",
			Hid = "He lost you. Keep it put away around them.",
			SendAsk = "Laundry goes in every night, and I know who drives. What are we sending %s?",
			SendOk = "It's going in with the linen. %s'll find it in the wall.",
			SendBroke = "$%d. Cash on you, or your Street Fund.",
		},
	},
}
