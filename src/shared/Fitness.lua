--[[
	Fitness: working out (data only). Server.Muscle runs it, Client.Workouts draws the motion.
	Two numbers, 0 to 100, saved as data.Fit = { S, W, Idle, T }:
	  S strength: punches land up to Most.Strong harder (player attribute Strong, read by Server.Brawl)
	  W wind: you can run up to Most.Wind longer (player attribute Wind, read by Client.Movement)
	Every rep adds a little, less the closer you are to the top. Stop for long enough and it goes,
	slowly: while you play (Fade.After seconds without a set) and over days away.
]]

local Fitness = {}

-- Seconds = one rep. S, W = what a rep adds at the start. Reps = how many before your arms give out: at 0 strength, and how many more at 100.
Fitness.Kinds = {
	PushUp = { Name = "Push-ups", Seconds = 1.7, S = 0.11, W = 0.07, Reps = { 15, 30 } },
	SitUp = { Name = "Sit-ups", Seconds = 1.9, S = 0.05, W = 0.11, Reps = { 18, 30 } },
	Burpee = { Name = "Burpees", Seconds = 3.3, S = 0.1, W = 0.28, Reps = { 8, 16 } },
	Bench = { Name = "Bench press", Seconds = 2.6, S = 0.24, W = 0.02, Reps = { 10, 14 } },
	Bar = { Name = "Pull-ups", Seconds = 2.3, S = 0.19, W = 0.06, Reps = { 8, 16 } },
	Curl = { Name = "Curls", Seconds = 2.4, S = 0.16, W = 0.02, Reps = { 12, 14 } },
}
Fitness.Anywhere = { "PushUp", "SitUp", "Burpee" } -- no equipment: your pockets' Body page

Fitness.Most = { Strong = 0.3, Wind = 0.6 } -- at 100: never enough to drop somebody in one punch
Fitness.Rest = 35 -- seconds till worn-out arms are fresh again
Fitness.Fade = { After = 2400, Every = 180, Day = 4, MostAway = 40 } -- Day = points a day away costs, after the first
Fitness.Levels = { [20] = "You're getting stronger.", [40] = "Your hands are getting heavy.", [60] = "People are starting to notice your arms.", [80] = "You're one of the strongest in here.", [100] = "That's as strong as you get." }
Fitness.Lines = {
	How = "Move to stop.",
	Set = "%d %s.",
	Tired = "Your arms are shot. Give it half a minute.",
	Room = "Not enough room here.",
	Taken = "Somebody's on it.",
	Busy = "Not right now.",
}

return Fitness
