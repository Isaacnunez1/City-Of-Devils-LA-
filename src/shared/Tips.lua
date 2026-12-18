--[[
	Tips: selling what you know about a crew to another crew (DESIGN.md section 7, Associates).
	Data only; Server.Tips runs it. You learn things two ways:
	  * asking around on a block somebody runs (Server.Street): their shoes, who pays them and when
	    the envelope gets picked up, where one of them stays, who calls it;
	  * your nose: standing outside a place where one of them grows or runs machines, long enough to
	    be sure (filters and foam in there make it harder, the same smell Server.Suspicion uses).
	Then you offer it on Night Shift to another crew that's in the server. Their Crew Chiefs and up see
	what it's about and the price, never what it says, until somebody pays. You get dirty cash; they
	get the words and a mark on the map. Nobody learns who sold it.
]]

local Tips = {}

Tips.Rank = 4 -- Crew Chief and up buy word for the crew
Tips.Fresh = 900 -- seconds what you know is worth anything
Tips.Open = 300 -- seconds an offer waits for an answer
Tips.Most = 8 -- things you can keep in your head at once (the oldest goes)
Tips.Offers = 3 -- offers you can have out at once
Tips.Nose = 22 -- studs from a door you can smell what's going on inside
Tips.Sniff = 6 -- seconds standing there before you're sure
Tips.Smell = 0.3 -- least smell that gives it away (Shared.Raid Smell, after filters)

Tips.Kinds = {
	Shoes = { Name = "Where their shoes are", Price = 150 },
	Pickup = { Name = "When they pick up", Price = 200 },
	Home = { Name = "Where one of them stays", Price = 250 },
	Boss = { Name = "Who calls it", Price = 300 },
	Grow = { Name = "A place they grow", Price = 450 },
}
Tips.Order = { "Grow", "Boss", "Home", "Pickup", "Shoes" }

Tips.Lines = {
	First = "That's worth something to somebody. Night Shift, in the Underground.",
	Smelled = "You can smell it from the street. Somebody's growing in %s.",
	Offer = "Somebody's selling word on %s: %s. %s.",
	Offered = "Put it out to %s. They have %d minutes.",
	Bought = "Word on %s: %s",
	Paid = "They paid for it. %s.",
	Passed = "They passed on what you know.",
	NoAnswer = "Nobody answered about what you know.",
	Stale = "What you knew is old news now.",
	Gone = "That's gone.",
	Short = "%s, cash. You're short.",
	Rank = "A Crew Chief or higher buys word.",
	Many = "You've got enough out there already.",
	Already = "You already sold them that.",
	Nobody = "Nobody from that crew is around to buy.",
}

return Tips
