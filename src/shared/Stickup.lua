--[[
	Stickup: holding somebody up, and handing things over. Data only: Server.Holdup
	runs it. The police version (what they yell, the taser) is in Shared.Law.
]]

return {
	Reach = 11, -- how close the gun has to be
	Straight = 0.93, -- how straight at them you have to point it (1 = dead on)
	Forget = 1.1, -- seconds after you stop pointing it before they're not being held up
	HandReach = 8, -- how close you have to be to go through their pockets, or hand something over
	Walk = 5, -- how fast you can walk with your hands up

	-- Neighbors
	Think = 0.45, -- how long it takes to sink in
	Runs = { 0.12, 0.4 }, -- chance they just run: the timid ones, the bold ones
	Wait = 14, -- how long they stand there
	Cash = { 14, 58 }, -- what people around here have on them
	Calls = 0.55, -- chance they call it in once you're gone
	CallAfter = { 6, 13 },
	Comply = {
		"Okay! Okay! Don't shoot.", "Take it. Whatever you want. Just take it.", "Please. I got kids.", "Alright, alright. My hands are up.",
		"You don't gotta do this, man.", "Not again. Not this week.",
	},
	Run = { "Nah, nah, nah!", "Somebody help!", "You're crazy!" },
	Gave = { "That's all I got. I swear.", "That was my rent.", "Can I go? Please?", "That's it. That's everything." },
	Broke = { "Somebody already got me today. I got nothing.", "Look at me. You think I got money?" },
	Bored = { "I'm gonna walk away now. Okay?", "You gonna do something or not?" },

	-- Handing money to another player
	Bills = { 20, 100, 500 },
}
