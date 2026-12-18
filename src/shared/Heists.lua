--[[
	Heists: bigger jobs for a crew (DESIGN.md 13b item 7). Planned on the phone (Crew app,
	Heists page), with roles, an alarm and the police coming. Server.Heists runs them; the
	places come from tools/build_heists.luau. Numbers wait for the owner's say.
]]

local Heists = {}

Heists.Need = 2 -- crew members in the server to plan one
Heists.PlanRank = 5 -- Captain and up plan
Heists.Expire = 1800 -- a plan nobody acts on runs out (seconds)
Heists.RoleBonus = 0.1 -- each role filled and in place when it pays adds this much to the take

Heists.Roles = {
	{ Id = "Driver", Name = "Driver", Does = "Waits close by behind the wheel. Counts if they're in the driver's seat near it when it opens." },
	{ Id = "Lookout", Name = "Lookout", Does = "Stays outside. Gets a text when the cops are on the way and how far out they are." },
	{ Id = "Muscle", Name = "Muscle", Does = "Does the heavy work: the drill goes half again as fast with them by it. Counts if they're right there when it opens." },
}

Heists.Jobs = {
	Safe = {
		Order = 1,
		Name = "The payroll safe",
		Where = "Diablo Steel & Iron",
		Hood = "Industrial Belt",
		Pot = { 16000, 24000 }, -- dirty cash in it, split in stacks
		Stacks = 6,
		Lock = 6, -- seconds holding E to cut the office lock
		Set = 2, -- seconds to set the drill
		Drill = 75, -- seconds of drilling
		Muscle = 1.5, -- drill speed with the Muscle next to it
		Near = 14, -- studs: somebody of the crew has to stay by the drill or it stops
		Take = 1.5, -- seconds to grab a stack
		Response = { 45, 70 }, -- seconds from the alarm to the police getting there
		Seen = 90, -- studs from the safe the police take notice of you when they arrive
		Crew = 4 * 3600, -- a crew does this once in so many seconds (saved)
		Reset = 2700, -- the safe is full again after this long (per server)
		Radio = "Somebody cracked the payroll safe at %s. Police are asking around.",
	},
	-- A cash truck on its rounds in The Flats (a Server.Traffic truck that stops at shops). Planning it sends one
	-- out; the crew follows it on the map and hits it when it stands still: at a light, boxed in, or while the
	-- guard is inside on a pickup. The charge blows the back doors open.
	Truck = {
		Order = 2,
		Kind = "Truck",
		Name = "The armored truck",
		Where = "on its rounds in The Flats",
		Hood = "The Flats",
		Brand = "BASTION ARMORED", -- painted on its sides (made up)
		Pot = { 22000, 32000 },
		Stacks = 8,
		Set = 5, -- seconds holding E at the back to set the charge (the truck has to be standing still)
		Fuse = 9, -- seconds until it blows
		Near = 14,
		Take = 1.2,
		Response = { 30, 50 }, -- the guard is on the radio: faster than the safe
		Seen = 90,
		Out = 1500, -- the truck goes back to the depot after this long on the road
		Crew = 4 * 3600,
		Reset = 1800, -- per server: no new truck out before this
		Radio = "An armored truck got hit %s. Police are looking for the crew.",
	},
	-- A box held by customs at Terminal 4 (tools/build_heists.luau H.container). The seal is cut quietly, but it
	-- has a tracker in it: the police come, slower than the others. Inside, crates of electronics (item Crate,
	-- heavy: bring a car) that Nando on Rust St buys for dirty cash. One more crate for each role in place.
	Box = {
		Order = 3,
		Kind = "Box",
		Name = "The port container",
		Where = "the customs hold at Terminal 4",
		Hood = "Port Diablo",
		Stacks = 8, -- crates, plus one for each role in place when it opens (11 in the box at most)
		Lock = 6, -- seconds to cut the seal
		Take = 1.5,
		Near = 14,
		Response = { 70, 100 },
		Seen = 90,
		Fence = 2600, -- what Nando pays a crate (dirty)
		Crew = 4 * 3600,
		Reset = 2700,
		Radio = "Somebody emptied a container in %s. Police are asking around.",
	},
}

-- Lines -------------------------------------------------------------------------------
Heists.Lines = {
	Plan = "Job's on: %s at %s. Pick your role on the phone.",
	Off = "The job's off.",
	Alarm = "Alarm's going. Cops in about %d seconds.",
	Close = "Patrol car coming, %d seconds out.",
	Here = "They're here. Move.",
	Jam = "The drill stopped. Somebody has to stay with it.",
	Open = "It's open. Grab the cash and go.",
	Done = "Clean job.",
	Truck = "The truck's out. It's on your map. Hit it when it stops.",
	Charge = "Charge is set. Get back from the doors.",
	Guard = "The guard's on the radio. Cops in about %d seconds.",
	Gone = "The truck went back to the depot. Job's off.",
	Guards = { "Back off the truck!", "Get away from the truck!", "I'm calling it in. Back off!" },
	Locked = "It's locked from the inside. Steel doors.",
	Tracker = "The seal had a tracker in it. Cops in about %d seconds.",
	Crates = "%d crates. Load them up. Nando on Rust St takes them.",
	Full = "You can't carry another one. Put it in a car.",
	Fence = { "Crates off a ship? I know a guy. $%d a crate.", "Electronics? Sure. $%d each, no questions." },
	Fenced = "Pleasure. Don't bring them here in daylight again.",
}

return Heists
