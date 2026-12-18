--[[
	Events: big things that happen to the whole city for a few minutes (DESIGN.md section 13, "City
	events"). Data only; Server.Events runs them as Happenings (in a Studio test, set the workspace
	attribute ForceEvent to Crackdown or Shipment). Blackouts already exist: the PowerCut happening.
	  * Crackdown: the police sweep one district. Extra officers stand on its corners, crimes there
	    count for more heat, and the radio says where. Workspace attribute Crackdown = the district.
	  * Shipment: a ship's in at Terminal 4. Ozzie pays more for drums while it's docked, and a pallet
	    of crates sits on the quay for anybody bold enough (they go to Nando, like the heist crates).
	    Workspace attribute Shipment = true.
]]

local Events = {}

Events.Crackdown = {
	Odds = 0.9, -- against the other happenings (a fight is 4)
	Seconds = { 420, 720 },
	Heat = 1.5, -- crimes in that district count this much more
	Cops = 3, -- extra officers on its corners
	Start = {
		"Scanner's lit up. Task force rolling into %s right now. Plates, pockets, everybody.",
		"LDPD's running a sweep through %s tonight. If you don't need to be out there, don't be.",
	},
	End = {
		"Sweep in %s is done. Back to normal, whatever normal is.",
		"Task force pulled out of %s. Breathe.",
	},
	Heard = "Cops all over %s. It's a sweep. Lay low.",
	Gone = "The sweep in %s is over.",
}

Events.Shipment = {
	Odds = 0.9,
	Hours = { 6, 22 }, -- in-game hours it can start
	Seconds = { 480, 720 },
	Pay = 1.35, -- what Ozzie pays for a drum while it's docked, times the usual
	Crates = 6, -- on the pallet
	Take = 2.5, -- seconds to drag one off
	Pallet = Vector3.new(-1310, 0.5, -240), -- on the quay between the ship cranes
	Start = {
		"Big ship just tied up at Terminal 4. Dock's gonna be busy for a while.",
		"Container ship in at Terminal 4. Half the port's working overtime.",
	},
	Ozzie = "Ship's in and it's leaving full. %s a drum till it sails. Bring what you got.",
	End = "Ship's out of Terminal 4. Quiet on the water again.",
	OzzieEnd = "Ship sailed. Back to the usual price.",
	Took = "Crate of electronics. Nando on Rust St moves these.",
	Full = "Your hands are full. That's heavy.",
}

return Events
