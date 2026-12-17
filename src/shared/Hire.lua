--[[
	Hire: the people you can pay to run your machines. Server.Help runs them.
	Wage = for one in-game day. Seconds = how long one thing takes them, not counting the
	walk. Octane = what they add to everything they harvest. Seed and Calm = how they look.
]]

local Hire = {}

Hire.Most = { Studio = 1, House = 2, Warehouse = 4 } -- how many fit in each kind of place
Hire.LateSeconds = 240 -- how long they wait for their money before they walk
Hire.Offered = 3 -- how many Chuy knows about at a time
Hire.ScareSeconds = 25 -- after somebody breaks in

Hire.People = {
	Nacho = { Name = "Nacho", Seed = 4101, Calm = "him", Wage = 90, Seconds = 6, Octane = 0, About = "Slow, but he shows up." },
	Smiley = { Name = "Smiley", Seed = 5522, Calm = "him", Wage = 120, Seconds = 3, Octane = -3, About = "Fast. Messy." },
	Flaca = { Name = "Flaca", Seed = 6173, Calm = "her", Wage = 150, Seconds = 3.5, Octane = 0, About = "Quick hands. Don't talk much." },
	Ortiz = { Name = "Mrs. Ortiz", Seed = 7284, Calm = "her", Wage = 170, Seconds = 5, Octane = 3, About = "Had a nursery for twenty years." },
	Rafa = { Name = "Rafa", Seed = 8315, Calm = "him", Wage = 140, Seconds = 4.5, Octane = 1, About = "Used to fix machines at the port." },
	Dre = { Name = "Dre", Seed = 9446, Calm = "him", Wage = 240, Seconds = 2.5, Octane = 3, About = "Worked at a refinery. A real one." },
}
Hire.Order = { "Nacho", "Smiley", "Rafa", "Flaca", "Ortiz", "Dre" }

Hire.Lines = {
	Hello = { "So this is it, huh.", "Where you want me?", "Alright. Let's work." },
	Working = { "I'm on it.", "Almost done with this one.", "Smells like money. And gas.", "My back, man.", "You got any water in here?" },
	Broken = { "Hey, I just work here!", "Take it, man, take it!", "I don't know nothing!" },
	Stranger = { "You looking for somebody?", "I just work here.", "Not my place. Ask them." },
	Fired = { "For real? Alright.", "Cool. You know where to find me.", "Good luck with all this." },
}
-- what they text you when something stops them
Hire.Needs = {
	Shelf = "there's nowhere to put anything. Get a metal shelf in here.",
	Full = "the shelf's full. Come pick this up.",
	Seeds = "we're out of seeds.",
	Soil = "we're out of soil.",
	EmptyCan = "no more empty cans.",
	Nothing = "there's nothing to do here. You got machines coming, or what?",
}

return Hire
