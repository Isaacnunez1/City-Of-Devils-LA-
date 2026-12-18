--[[
	Iron: gun running (DESIGN.md section 7, "Gun running"). Data only; Server.GunRun runs it.
	  * Hollis sells guns by the case out of a folding table at the Sol Seco trailer camp, far out in the
	    north desert (DesertBuilder D.hollis, the part tagged HollisSpot). Cheap and mid guns only:
	    the heavy ones stay with the Black Market dealer.
	  * A case is a few guns still in their boxes (items Box<gun> in Shared.Items). A boxed gun is goods:
	    it weighs, fits a trunk or a stash, and the police take it like Redline (Police.ILLEGAL).
	  * Back in the city, people who need a piece text you while you're carrying boxed guns. They pay
	    close to the dealer's price, one at a time, in dirty cash. Selling one is the crime GunSale.
	  * You can also unbox one for yourself (it becomes a real gun with a magazine in it), or sell boxes
	    to other players by handing them over: players undercut the dealer, in bulk, at their own risk.
]]

local Iron = {}

-- What Hollis sells: a case of N boxed guns for Price (dirty cash is fine out here).
-- Order is how he lists them. Pay is what a buyer in the city gives you for one.
Iron.Cases = {
	{ Gun = "Deuce", Box = "BoxDeuce", N = 5, Price = 330, Pay = { 100, 118 } },
	{ Gun = "Pistol", Box = "BoxPistol", N = 5, Price = 700, Pay = { 210, 245 } },
	{ Gun = "Revolver", Box = "BoxRevolver", N = 4, Price = 1100, Pay = { 400, 470 } },
	{ Gun = "Shotgun", Box = "BoxShotgun", N = 3, Price = 1500, Pay = { 740, 860 } },
}

Iron.First = 300 -- seconds after you start carrying a gun before Hollis gets your number
Iron.Near = 240 -- Hollis has a body while somebody is this close to his table

-- Buyers in the city
Iron.Every = { 150, 300 } -- seconds between texts while you carry boxed guns
Iron.Within = 360 -- how long they wait
Iron.Far = 90 -- they're at least this far from you when they text

Iron.Lines = {
	Hello = "Heard you know your way around iron. I sell by the case, cheaper than anybody in the city. Sol Seco, off the back road past the ranch. Come see me.",
	Where = "Sol Seco. The trailers off the back road, north of the ranch. I'm at the table out front.",
	Prices = "Deuces, 9s, six-shots and pumps. By the case only. Cash.",
	-- at the table
	Greet = { "You came all this way. What are we doing?", "Cash first, then we talk.", "Keep it quick. I don't like company." },
	Pick = "By the case only. Pick one.",
	Broke = { "That ain't enough. Come back with real money.", "Count it again. You're short." },
	Full = { "You can't carry that. Bring a car around.", "Your arms are full. Go put that in the trunk first." },
	Sold = { "There you go. Don't tell nobody where you got it.", "Pleasure. Drive careful, the highway patrol's out.", "Boxes stay closed till you're back in town." },
	Stranger = { "Don't know you. Keep driving.", "Nothing for sale here, friend." },
	Bye = { "Then quit wasting my time.", "Go on, then." },
	Wanted = "Police are all over you. Lose them first, then come see me.",
	-- buyers
	Want = { "Need a %s. $%d. I'm at %s.", "You still got iron? %s, $%d. Come to %s.", "Looking for a %s. Paying $%d. %s, don't take long." },
	Got = { "Good looking out.", "That's what I needed. We're good.", "Appreciate you. Keep my number." },
	Empty = "Where's it at? You came empty?",
	Wrong = "That's not what I asked for. I need a %s.",
	Gave = "Forget it. Somebody else came through.",
	Scared = "They shooting out here. Forget it.",
	Busy = "Nah, I'm good right now.",
	Still = "Still waiting. %s, the %s.",
	-- unboxing
	Unboxed = "Out of the box, one magazine in it.",
	Hands = "You can't carry another gun.",
}

return Iron
