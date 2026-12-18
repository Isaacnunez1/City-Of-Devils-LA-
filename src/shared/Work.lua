--[[
	Work: the legit side jobs (DESIGN.md 13b, part 4). Server.Jobs runs them, the places come
	from tools/build_jobs.luau (parts tagged JobSpot and JobBoss). Clean pay, a little at a time,
	and something to tell a cop who stops you.
	  Steps = what one round of the job is, in order. Each step happens at a spot of that name
	          (one picked at random when there are several). Hold = seconds holding E, Carry =
	          what you hold in your hands on the way to the next step.
	  Pay   = clean money for one round. Tip = sometimes a little more.
	  Shift = rounds before the boss sends you home (come back for another).
]]

local Work = {}

Work.Jobs = {
	Dock = {
		Title = "dockworker", Place = "Terminal 4", Boss = "Marisol", Seed = 7713, Her = true,
		Pay = 16, Shift = 15,
		Steps = {
			{ Spot = "Container", Verb = "Grab a crate", Hold = 1.2, Carry = "Crate" },
			{ Spot = "Pallet", Verb = "Stack it", Hold = 0.8 },
		},
		Lines = {
			Hello = "You here to work or to look at boats? I need crates off that container onto the pallets.",
			Start = "Crates by the container, pallets by the fence. Sixteen a crate. Don't drop one.",
			Done = "That's the shift. Money's in your account. Same time tomorrow if you want it.",
			Quit = "Leaving already? Fine. You got paid for what you moved.",
			Busy = "You're on the clock. Keep moving.",
		},
	},
	Taco = {
		Title = "cook", Place = "the Taco Spot", Shop = "Taco Spot", -- the shop's owner is the boss
		Pay = 11, Tip = { 0.3, 4, 9 }, Shift = 20,
		Steps = {
			{ Spot = "Grill", Verb = "Cook the order", Hold = 3 },
			{ Spot = "Window", Verb = "Hand it over", Hold = 0.4, Carry = "Plate" },
		},
		Orders = { "Three asada, everything on it.", "Two al pastor, no onion.", "Burrito, extra salsa.", "Four carnitas to go.", "Quesadilla for the kid.", "Two buche, one lengua." },
		Lines = {
			Hello = "You can cook? I'm short tonight.",
			Start = "Apron's on the hook. Tickets come up, you cook, you pass it over the counter. Eleven a plate, tips are yours.",
			Done = "Good night's work. It's in your account. Go home, you smell like onions.",
			Quit = "Okay, okay. I'll finish up.",
		},
	},
	Garage = {
		Title = "mechanic", Place = "Rust St Llantas", Boss = "Lalo", Seed = 5530,
		Pay = 24, Shift = 10,
		Steps = {
			{ Spot = "Parts", Verb = "Get the parts", Hold = 1, Carry = "Parts" },
			{ Spot = "Car", Verb = "Fix it", Hold = 6 },
		},
		Lines = {
			Hello = "Ray says you know cars. Do you? Brakes, belts, plugs. Nothing fancy.",
			Start = "Parts are in the chest in the back, the car's under the hoist. Twenty-four a job.",
			Done = "That's enough for today. I put it in your account. Don't tell Ray what I pay you.",
			Quit = "Go on, I'll close it up.",
			Busy = "That car's not gonna fix itself.",
		},
	},
}

Work.Far = 90 -- walk further than this from where you work and the shift's over
Work.Recent = 1200 -- seconds after a shift that "I work at ..." still holds up with a cop
Work.Cover = { 0.6, 0.3 } -- the chance a cop lets you go with it, at wanted level 1 and 2 (none higher)

return Work
