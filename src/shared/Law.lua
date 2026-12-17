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
	Assault = { Name = "assault", Heat = 34 },
	Redline = { Name = "dealing Redline", Heat = 30 },
	Corner = { Name = "running a corner", Heat = 12, Every = 60 },
	Robbery = { Name = "armed robbery", Heat = 46, Every = 40 },
	Looting = { Name = "robbing a body", Heat = 26 },
	BreakIn = { Name = "breaking and entering", Heat = 34, Loud = 45 },
	Theft = { Name = "theft", Heat = 24 },
	Bribe = { Name = "bribing an officer", Heat = 20 },
	Running = { Name = "running from the police", Heat = 10 },
	HitRun = { Name = "running somebody over", Heat = 42, Every = 8, Loud = 60 },
	Carjack = { Name = "pulling somebody out of their car", Heat = 46, Every = 20, Loud = 50 },
	CarTheft = { Name = "stealing a car", Heat = 34, Every = 15 },
	PoliceCar = { Name = "stealing a police car", Heat = 95, Every = 30, Loud = 120 },
	Crash = { Name = "hitting somebody's car", Heat = 12, Every = 25, Loud = 45 },
	Stolen = { Name = "driving a stolen car", Heat = 26, Every = 45 },
	Racing = { Name = "running Redline on the street", Heat = 12, Every = 40 },
	Firing = { Name = "firing a gun", Heat = 34 },
	Shooting = { Name = "a shooting", Heat = 58 },
	Stabbing = { Name = "a stabbing", Heat = 46 },
	Cop = { Name = "attacking the police", Heat = 90 },
	Escape = { Name = "breaking out of County", Heat = 120 },
	Smuggling = { Name = "smuggling over the border", Heat = 40, Every = 60 },
	CopDown = { Name = "killing a cop", Heat = 170 },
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

Law.Cool = 0.42 -- heat lost each second while nobody sees you
Law.Forget = 12 -- seconds out of sight before it starts cooling off
Law.Masked = 0.6 -- heat for something a camera saw somebody in a mask do
Law.CameraReach = 75
Law.CameraDays = 2 -- until a broken one is replaced

Law.Fine = { 120, 350, 900, 2200 } -- by level, from your bank and your pockets
Law.Bribe = { 80, 260, 800, 2400 }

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
