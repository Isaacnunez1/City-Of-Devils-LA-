--[[
	Gigs: one-off jobs crews post for people outside the crew (DESIGN.md section 7, Associates).
	Data only; Server.Gigs runs them. A Crew Chief or higher posts one from the Crew app and puts the
	pay up front (from their cash, or the Street Fund if they're running things and it's on). Anybody
	who isn't in that crew, or at war with it, sees it on Night Shift, a site in the phone's
	Underground browser, and takes it. Done: they get the pay in dirty cash. Never taken: the money
	goes back. Taken and failed: the crew keeps nothing back, that's the risk of hiring strangers.
]]

local Gigs = {}

Gigs.Rank = 4 -- Crew Chief and up post them
Gigs.Most = 3 -- open at once, per crew, in one server
Gigs.Pay = { 150, 300, 600 } -- what you can offer
Gigs.Open = 1200 -- seconds a gig stays up before the money goes back
Gigs.Every = 30 -- seconds between posts, per person

Gigs.Kinds = {
	Watch = {
		Name = "Watch a corner",
		Does = "Stand on one of our blocks and keep your eyes open. You text us who comes through.",
		Seconds = 240, -- time on the block it takes, in all
		Within = 900, -- to get it done after taking it
	},
	Hold = {
		Name = "Hold a package",
		Does = "Keep a package on you. Don't lose it, don't get caught with it, don't open it.",
		Seconds = 600, -- how long you hold it
		Weight = 2,
	},
	Drive = {
		Name = "Drive a car to the port",
		Does = "Pick up a car and leave it at the workshop at the south end of Terminal 4. No scratches, no stops.",
		Within = 600, -- to get it there
		Kind = "Sedan",
		Drop = 40, -- how close to the workshop door counts (Config.Port.Buyer)
	},
}
Gigs.Order = { "Watch", "Hold", "Drive" }

Gigs.Lines = {
	Posted = "Posted on Night Shift: %s, %s.",
	Taken = "Somebody took your gig: %s.",
	Done = "Your gig's done: %s.",
	Failed = "Your gig fell through: %s.",
	Back = "Nobody took your gig. %s back in the Vault.",
	BackCash = "Nobody took your gig. %s back to you.",
	-- for the one doing it
	Watch = "Get to %s and stay on the block. %d minutes, all told.",
	Watching = "%d of %d minutes on the block.",
	Seen = "%s's people just came through %s.",
	Hold = "Package is in your pockets. Hold it %d minutes. Don't lose it.",
	Lost = "You lost the package. The gig's off.",
	Drive = "The car's on your map. Take it to the workshop at Terminal 4.",
	Wrecked = "The car's gone. The gig's off.",
	Late = "Took too long. The gig's off.",
	Paid = "Gig done. %s.",
	Busy = "Finish the gig you've got first.",
	Gone = "That one's gone.",
	Theirs = "That's your own crew's gig.",
	War = "You're at war with them.",
}

return Gigs
