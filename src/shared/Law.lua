--[[
	Law: what the police care about, and what kind of people they are. Data only:
	Server.Wanted keeps track of you, Server.Police runs the cops.
	  Heat = how badly they want you for it (they add up)
	  Every = seconds before doing the same thing again counts as another one (5 if it's not there)
	  Loud = cops this far away come to look, even if nobody saw you
]]

local Law = {}

Law.Crimes = {
	Gun = { Name = "carrying a gun", Heat = 22, Every = 120 }, -- walking around with it is one crime, not one every second
	Camera = { Name = "breaking a camera", Heat = 12 },
	Window = { Name = "breaking a window", Heat = 18, Loud = 70 },
	Wreck = { Name = "wrecking a shop", Heat = 30, Loud = 90 },
	Making = { Name = "making Redline", Heat = 60 },
	Extortion = { Name = "leaning on a shop", Heat = 24 },
	Redline = { Name = "dealing Redline", Heat = 30 },
	Corner = { Name = "hanging around on a corner", Small = true, Heat = 12, Every = 60 },
	Robbery = { Name = "armed robbery", Heat = 46, Every = 40 },
	Looting = { Name = "robbing a body", Heat = 26 },
	BreakIn = { Name = "breaking and entering", Heat = 34, Loud = 45, Prints = "the door" },
	Theft = { Name = "theft", Heat = 24, Prints = "what you touched" },
	Bribe = { Name = "bribing an officer", Heat = 20 },
	Running = { Name = "running from the police", Heat = 10 },
	HitRun = { Name = "running somebody over", Heat = 42, Every = 8, Loud = 60 },
	Carjack = { Name = "pulling somebody out of their car", Heat = 46, Every = 20, Loud = 50 },
	CarTheft = { Name = "stealing a car", Heat = 34, Every = 15, Prints = "the car" },
	PoliceCar = { Name = "stealing a police car", Heat = 95, Every = 30, Loud = 120 },
	Crash = { Name = "hitting somebody's car", Small = true, Heat = 12, Every = 25, Loud = 45 },
	Stolen = { Name = "driving a stolen car", Heat = 26, Every = 45 },
	Racing = { Name = "running Redline on the street", Heat = 12, Every = 40 },
	Firing = { Name = "firing a gun", Heat = 34 },
	Shooting = { Name = "a shooting", Heat = 58 },
	Stabbing = { Name = "a stabbing", Heat = 46 },
	Assault = { Name = "fighting in the street", Small = true, Heat = 14 }, -- starting a fist fight (Server.Brawl)
	Cop = { Name = "attacking the police", Heat = 90 },
	Escape = { Name = "breaking out of County", Heat = 120 },
	Smuggling = { Name = "smuggling over the border", Heat = 40, Every = 60 },
	Docks = { Name = "smuggling through the port", Heat = 40, Every = 60 },
	Fence = { Name = "hanging around the border fence", Small = true, Heat = 14, Every = 90 },
	Arson = { Name = "setting a car on fire", Heat = 52, Every = 20, Loud = 90 },
	Crossing = { Name = "climbing the border fence", Heat = 48, Every = 30 },
	Picking = { Name = "picking wild Diablo Thorn", Small = true, Heat = 20, Every = 30 },
	StreetRace = { Name = "street racing", Heat = 30, Every = 60 },
	Tagging = { Name = "tagging a wall", Small = true, Heat = 8, Every = 60 },
	Heist = { Name = "a heist", Heat = 110, Every = 120 },
	GunSale = { Name = "selling guns", Heat = 45, Every = 60 },
	Takeover = { Name = "a street takeover", Heat = 22, Every = 120 },
	Checkpoint = { Name = "running the border checkpoint", Heat = 70, Every = 30 },
	CopDown = { Name = "killing a cop", Heat = 170, Every = 0.5 },
}

-- How much heat it takes to get there, how many cops come, and what the corner of your screen says.
Law.Levels = {
	{ Heat = 10, Cops = 1, Says = "Police are looking for you" },
	{ Heat = 45, Cops = 2, Says = "Police want you" },
	{ Heat = 100, Cops = 4, Says = "Police want you bad" }, -- from here on they shoot
	{ Heat = 200, Cops = 6, Says = "Every cop in the city wants you" },
}
Law.Most = 320
Law.ShootFrom = 3

-- Losing them (owner, Dec 19: "there needs to be a way to lose the cops"). Break their line of sight and they
-- search around the last place they saw you, with whoever's already there. Stay out of sight and the stars come
-- off one by one until they give up. Getting far from that place is quicker, another neighborhood quicker still.
Law.Search = { -- each list is by level
	Grace = { 3, 4, 5, 6 }, -- seconds out of sight before they've lost you
	Lose = { 25, 45, 75, 110 }, -- seconds from there until it's all gone, if you only hide close by
	Zone = { 110, 150, 200, 250 }, -- studs around the last place they saw you: where they look
	Far = 1.7, Hood = 1.4, Inside = 1.5, -- that much quicker outside the zone, in another district, and at home
	Cameras = 3, -- from this level on cameras give you away; under it nobody's watching the screens
	Notice = { 48, 32 }, -- studs from which a cop who isn't after you yet knows it's you, by day and at night (under level 3)
}
Law.Sight = { 82, 54 } -- how far a cop on foot sees, by day and at night
Law.Breath = { Pace = 0.92, Run = 13, Catch = 0.75 } -- cops: share of their Legs they chase at, seconds they can run, and how much breath they need back before they run again
Law.Winded = { "Hold on... hold on...", "I'm too old for this.", "Somebody cut them off!", "Can't... breathe...", "Radio it in! I'm done running!" }
Law.Forget = 5 -- seconds out of sight before new clothes help
Law.Masked = 0.6 -- heat for something a camera saw somebody in a mask do
-- Fingerprints: no cop saw it and no camera got your face, but you touched something with bare hands.
-- Sometimes they match. Gloves: never. Chance, seconds until they do, and how much of the heat it's worth.
Law.Prints = { Chance = 0.4, Wait = { 50, 110 }, Heat = 0.45 }
Law.CameraReach = 75
Law.CameraDays = 2 -- until a broken one is replaced

-- Small = once isn't a trip to County: they walk up, write you a ticket and that's it (unless you run, pull a gun, or keep doing it).
Law.Ticket = {
	Cost = 60,
	Word = { "Hey. Come here a second.", "You. Hold up.", "Stay right there. I just wanna talk." },
	Pay = { "That's a $%d ticket. Don't let me see it twice.", "$%d. Next time it's cuffs.", "Ticket's $%d. Go home." },
	Broke = { "You can't even pay a ticket? Get out of here.", "Forget the ticket. Just go. Don't do it again." },
}
Law.Fine = { 120, 350, 900, 2200 } -- by level, from your bank and your pockets
Law.Bribe = { 1500, 4000, 10000, 25000 } -- by level: it should hurt

-- Who they are. Greed = how easily money talks, Nerve = how soon they run or shoot, Legs = how fast.
Law.Cops = {
	{ Name = "Officer Reyes", Seed = 11, Greed = 0.15, Nerve = 0.7, Legs = 18.6,
		Idle = { "Keep it moving.", "I grew up two blocks from here. Don't make me regret coming back.", "You see something, you call it in. I know you won't." },
		Stop = { "Hey! Stop right there!", "Don't do it. Don't run." }, Caught = "Hands behind your back. Slow.", No = "You just made it worse.", Yes = "I never saw you. Go. Now." },
	{ Name = "Officer Dunn", Seed = 24, Greed = 0.85, Nerve = 0.45, Legs = 16.8,
		Idle = { "Busy. What.", "Twenty-two years. You know what I got? A bad knee.", "Everybody around here owes somebody." },
		Stop = { "Come here! Don't make me run!", "Police! Stop!" }, Caught = "You made me sweat. So. What are we gonna do about this?", No = "That's it? That's insulting.", Yes = "Pleasure doing business. Get out of my face." },
	{ Name = "Officer Okafor", Seed = 37, Greed = 0.3, Nerve = 0.85, Legs = 19.2,
		Idle = { "Afternoon.", "I'm not your friend. I'm not your enemy either. Yet.", "Nice night. Let's keep it that way." },
		Stop = { "On the ground! Now!", "Stop! I will catch you!" }, Caught = "Told you I'd catch you.", No = "Did you just try to pay me?", Yes = "One time. This is the one time." },
	{ Name = "Officer Pruitt", Seed = 52, Greed = 0.65, Nerve = 0.95, Legs = 17.6,
		Idle = { "Problem?", "You're standing too close to me.", "I know your face from somewhere. I'll figure it out." },
		Stop = { "Get on the ground!", "Give me a reason!" }, Caught = "Go ahead. Twitch.", No = "You think I'm for sale for that?", Yes = "Walk. Before I change my mind." },
	{ Name = "Officer Vega", Seed = 68, Greed = 0.45, Nerve = 0.4, Legs = 18, Her = true,
		Idle = { "You good? Then go be good somewhere else.", "I got a kid at home. Don't be the reason I'm late.", "They don't pay me enough for this block." },
		Stop = { "Police! Stay where you are!", "Stop running! Please just stop!" }, Caught = "Okay. Okay. It's done. Don't fight me.", No = "Don't. Just don't.", Yes = "Damn it. Go. Go!" },
	{ Name = "Officer Kim", Seed = 83, Greed = 0.05, Nerve = 0.6, Legs = 19.4, Her = true,
		Idle = { "Can I help you with something?", "First month on this beat. People keep telling me to quit.", "Have a safe day." },
		Stop = { "Police! Stop running!", "Suspect's running!" }, Caught = "You're under arrest. Don't move.", No = "That's going in the report.", Yes = "..." },
	{ Name = "Officer Salas", Seed = 97, Greed = 0.5, Nerve = 0.75, Legs = 17.4,
		Idle = { "Car's running. Make it short.", "Street's hot today. Go home.", "You live here, or you just stand here?" },
		Stop = { "Police! Don't you move!", "You're not outrunning the radio!" }, Caught = "Easy. It's over. Give me your hands.", No = "That's a second charge. Thanks.", Yes = "Walk that way. Don't look back." },
	{ Name = "Officer Boyd", Seed = 109, Greed = 0.75, Nerve = 0.65, Legs = 16.9,
		Idle = { "Coffee's cold. Day's long.", "I only got out to stretch my legs.", "Whatever it is, tell the other guy." },
		Stop = { "Stop! I'm not built for this!", "Police! Right there!" }, Caught = "See? We could've done this sitting down. So what's it worth to you?", No = "My lunch costs more than that.", Yes = "My camera's been broke all week. Get lost." },
	{ Name = "Officer Tran", Seed = 121, Greed = 0.1, Nerve = 0.8, Legs = 19, Her = true,
		Idle = { "Step back from the car, please.", "I write everything down. Everything.", "Evening. Keep walking." },
		Stop = { "Stop! Police! Stop now!", "They're running! Cut them off!" }, Caught = "You're done. Hands behind you.", No = "Say that again for the recorder.", Yes = "I didn't see this. Neither did you." },
	{ Name = "Officer Haines", Seed = 133, Greed = 0.6, Nerve = 0.9, Legs = 17.9,
		Idle = { "We got a problem here?", "Every plate on this block comes back dirty.", "Move along." },
		Stop = { "On the ground! Do it!", "I swear, if you run!" }, Caught = "Ran out of road, huh?", No = "Keep your money. You'll need it for bail.", Yes = "This never happened." },
}

-- The border (Server.BorderWatch): agents in olive green, county deputies in tan. Same rules as the city
-- cops (seeing, orders, taser, cuffs, money), only they stay down here. Their trucks are Client.Linewatch.
Law.Border = {
	Agents = {
		{ Name = "Agent Whitfield", Seed = 211, Greed = 0.1, Nerve = 0.8, Legs = 18.8,
			Idle = { "Step back from the fence.", "Nothing to see down here. Keep walking.", "You live around here? Then you know the rules." },
			Stop = { "Border patrol! Stop!", "Stop right there!" }, Caught = "On your knees. Hands where I can see them.", No = "That's a federal charge now.", Yes = "I was looking the other way. Go." },
		{ Name = "Agent Morrow", Seed = 223, Greed = 0.55, Nerve = 0.6, Legs = 17.8,
			Idle = { "Hot one today.", "Twelve hours on this fence. Don't make it thirteen.", "Your car's been parked there a long time. Whose is it?" },
			Stop = { "Hey! Get back here!", "Border patrol! Don't run!" }, Caught = "Easy. Desert's no place to run. So. What do we do with you?", No = "Out here that buys you nothing.", Yes = "Get out of my sight. Don't come back to this fence." },
		{ Name = "Agent Delgado", Seed = 239, Greed = 0.3, Nerve = 0.9, Legs = 19.2, Her = true,
			Idle = { "Buenas. Move along.", "I see the same faces at this fence every night. Yours is one of them.", "Whatever you're waiting for, it's not coming." },
			Stop = { "Alto! Stop!", "Stop! Border patrol!" }, Caught = "Hands behind your back. Don't make this worse.", No = "Try that on somebody who needs it.", Yes = "Vete. Now." },
	},
	Deputies = {
		{ Name = "Deputy Harlan", Seed = 251, Greed = 0.7, Nerve = 0.55, Legs = 17,
			Idle = { "County's got this stretch. Not the city. Remember that.", "Heard there's money moving through here. You heard that?", "Slow down. Everybody down here's in a hurry." },
			Stop = { "Sheriff's department! Stop!", "Don't you run from me!" }, Caught = "There we go. Now, you and me can work something out.", No = "That's not working something out.", Yes = "Pleasure. Stay off my road." },
		{ Name = "Deputy Cole", Seed = 263, Greed = 0.2, Nerve = 0.75, Legs = 18.4,
			Idle = { "Evening.", "I patrol from the river to the desert. Long drive. Short temper.", "Seen any drones? Little things with lights?" },
			Stop = { "Sheriff! Stop!", "Stop! You're not getting far!" }, Caught = "Turn around. Hands on your head.", No = "That's going in the report. Every dollar.", Yes = "One time. Don't make it two." },
		{ Name = "Deputy Ochoa", Seed = 277, Greed = 0.45, Nerve = 0.65, Legs = 18, Her = true,
			Idle = { "Everything good here?", "My tía lives on this street. I'm watching it.", "Take your business somewhere else." },
			Stop = { "Sheriff's department! Freeze!", "Stop! Now!" }, Caught = "That's it. It's over. Give me your hands.", No = "Put it away before I count it.", Yes = "I didn't see you. Walk." },
	},
	Agent = 3, Deputy = 2, -- how many are about while somebody's near
	Fence = { Near = 16, Warn = 8, Charge = 22 }, -- studs from the fence, seconds before the warning and the charge
	FenceWarn = { "Step away from the fence!", "Back up! Away from the fence!", "Hey! Off the fence line!", "Move along. Now." },
	Drone = { "Drone on the line! Find the pilot!", "Got a drone! Pilot's close!", "Light it up! Find who's flying it!" },
	-- Their trucks drive loops (x, z): east on the south lane, back on the north one. Where each one is comes
	-- from the server's clock, so every device and the server agree without sending anything.
	Trucks = {
		{ Kind = "Agent", Speed = 30, Start = 0, Points = { { 520, 475 }, { 1330, 475 }, { 1330, 461 }, { 520, 461 } } }, -- Hwy 66 past La Línea
		{ Kind = "Agent", Speed = 30, Start = 0.5, Points = { { 520, 475 }, { 1330, 475 }, { 1330, 461 }, { 520, 461 } } },
		{ Kind = "Deputy", Speed = 26, Start = 0.2, Points = { { -900, 356 }, { 370, 356 }, { 370, 344 }, { -900, 344 } } }, -- Frontera St
	},
	Sees = 75, -- how far a truck sees (at night: two thirds)
}

-- Cresta Heights (owner, 2026-12-18): Halcón Security's guards and the extra city cops up there
-- (Server.HeightsWatch). Guards are police units like the border agents: they see, order, tase, cuff and
-- can be paid, but they keep to the hill. Gate = the booth at the foot of Cresta Rd; the rest walk the streets
-- (the district's Corners in Hoods). Cops = city cops sent up on top while somebody's there.
Law.Heights = {
	Guards = {
		{ Name = "Officer Pruitt", Seed = 307, Greed = 0.35, Nerve = 0.6, Legs = 17.6, Gate = true,
			Idle = { "Residents and guests only past this point.", "Who are you here to see?", "Cars get logged. Faces too. Have a nice day." },
			Stop = { "Halcón Security! Stop!", "Hey! Stop right there!" }, Caught = "Sit down on the curb. Police are on the way.", No = "The HOA pays me more than that.", Yes = "I never saw you. Go back down the hill." },
		{ Name = "Officer Lund", Seed = 331, Greed = 0.2, Nerve = 0.7, Legs = 18.2,
			Idle = { "Evening. You live up here?", "Lot of new faces on Mirador lately. I notice.", "Nice night. Keep it that way." },
			Stop = { "Security! Don't move!", "Stop! You're on camera!" }, Caught = "Hands where I can see them. You picked the wrong street.", No = "Put that away.", Yes = "Fine. You were never on this hill." },
		{ Name = "Officer Baca", Seed = 347, Greed = 0.5, Nerve = 0.55, Legs = 17.8, Her = true,
			Idle = { "Can I help you find something?", "Every house on this street has cameras. Just so you know.", "The Point closes at dark. Unofficially." },
			Stop = { "Halcón! Stop!", "Stop! Security!" }, Caught = "Down. Stay down. Cops are two minutes out.", No = "Not even close.", Yes = "Walk. Now. Before I change my mind." },
	},
	Gate = { Vector3.new(354, 0.7, -412), Vector3.new(354, 0.7, -432), Vector3.new(356, 0.7, -446) },
	Guard = 3, Cop = 2, -- how many of each are up there while somebody's near
	Near = 160, -- how far outside the district a player still counts as near
	Respond = 500, -- a guard this close goes to see about a crime anybody calls in
	Called = { "Got a call from a resident. Checking it out.", "Halcón to base, on my way.", "Somebody's making noise on the hill. Going." },
}

-- Where truck i is at time t: x, z, and which way it faces (a unit Vector3).
function Law.truckAt(i, t)
	local truck = Law.Border.Trucks[i]
	local points = truck.Points
	local total = 0
	for k = 1, #points do
		local a, b = points[k], points[k % #points + 1]
		total += math.abs(b[1] - a[1]) + math.abs(b[2] - a[2])
	end
	local s = (t * truck.Speed + truck.Start * total) % total
	for k = 1, #points do
		local a, b = points[k], points[k % #points + 1]
		local length = math.abs(b[1] - a[1]) + math.abs(b[2] - a[2])
		if s <= length then
			local f = s / length
			local dx, dz = b[1] - a[1], b[2] - a[2]
			return a[1] + dx * f, a[2] + dz * f, Vector3.new(dx, 0, dz).Unit
		end
		s -= length
	end
	return points[1][1], points[1][2], Vector3.zAxis
end

-- What they do about it. Hands up: cuffs. Anything else: the taser. A gun out, or shots fired: they shoot to kill.
Law.Hands = { "Put your hands up!", "Hands up! Put your hands up!", "Put your hands up! Now!", "Hands! Let me see your hands!" }
Law.Stay = { "Don't move.", "Keep 'em up. Right there.", "Slow. Keep those hands up.", "Nobody move." } -- once they're up
Law.Out = { "Turn it off! Get out of the car!", "Out of the car! Now!", "Hands on the wheel! Don't move that car!" } -- when you're driving
Law.Warn = { "Last chance! Hands up!", "I will tase you! Hands up!", "Taser! Taser!" }
Law.GiveUp = 6 -- standing still that long with nothing in your hands counts too
Law.Grace = 3.2 -- from the first "hands up" to the taser
Law.Taser = { Reach = 17, Every = 4.5, Seconds = 3.4 }
Law.Hot = 14 -- shoot at them, and for this long they shoot back even if you put it away
Law.Drop = { "Drop the gun! Put your hands up!", "Drop it! Hands up!", "Gun! Put it down, hands up!" }
Law.Lost = { "Lost 'em.", "Where'd they go?", "Check the alley.", "They can't be far." }
Law.Look = { "Somebody called about shots.", "What happened here?", "Anybody see anything?", "Figures. Nobody saw nothing." }
Law.Down = { "Officer down!", "Officer down! Officer down!" }

function Law.level(heat)
	local level = 0
	for i, step in Law.Levels do
		if heat >= step.Heat then
			level = i
		end
	end
	return level
end

return Law
