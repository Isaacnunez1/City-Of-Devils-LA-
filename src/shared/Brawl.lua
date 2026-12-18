--[[
	Brawl: fighting with your hands (DESIGN.md 12b item 10). Fists are always
	slot 1, they're not an item. They hurt but never kill: enough hits and you're
	knocked out on the ground for a while, and somebody can go through your pockets.
	Server.Brawl decides, Client.Fists is the keys, Client.Bodies draws the moves.

	Seconds and studs. Breath is the stamina bar (1 = full).
]]

local Brawl = {
	-- a quick one, left and right in turn
	Jab = { Damage = 7, Daze = 15, Reach = 4.6, Wide = 0.55, Cool = 0.36, Breath = 0.05, Land = 0.1, Time = 0.32 },
	-- hold the button: wind up, then a big swing
	Heavy = { Damage = 15, Daze = 34, Reach = 5, Wide = 0.5, Cool = 0.9, Breath = 0.14, Land = 0.18, Time = 0.55, Hold = 0.32 },
	Block = {
		Take = 0.25, -- of the hurt that still gets through
		Daze = 0.2, -- of the daze that still gets through
		Breath = 0.07, -- each hit you catch
		Front = 0.2, -- only works on hits from in front of you
	},
	Floor = 12, -- fists never take your health lower than this
	KnockAt = 70, -- this much daze and you're out
	Fade = 9, -- daze you shake off every second
	Out = 10, -- seconds on the ground
	Defend = 20, -- seconds after somebody hits you that hitting back isn't a crime
	Tired = 0.08, -- below this much breath you can't throw anything

	-- People on the street who get hit: out of 100, how many fight back, run, or call it in.
	Answer = { Fight = 45, Run = 35, Call = 20 },
	Swings = { 4, 7 }, -- how many times somebody fighting back swings before they give up
	Lines = {
		Fight = { "Oh, you want it?", "Run it then!", "You swung on me?", "Bet. Come on." },
		Run = { "Yo, chill!", "What's wrong with you?!", "I ain't doing this." },
		Call = { "I'm calling the cops!", "Somebody call 911!", "You're done, I got your face." },
		Won = { "Stay down.", "That's what you get.", "Don't ever try me." },
	},
}

return Brawl
