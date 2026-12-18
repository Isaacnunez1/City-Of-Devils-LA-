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
	{ Id = "Driver", Name = "Driver", Does = "Waits outside behind the wheel. Counts if they're in the driver's seat close by when the safe opens." },
	{ Id = "Lookout", Name = "Lookout", Does = "Stays outside. Gets a text when the cops are on the way and how far out they are." },
	{ Id = "Muscle", Name = "Muscle", Does = "Works the drill. It goes half again as fast with them standing by it." },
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
	Radio = "Somebody cracked the payroll safe at %s. Police are asking around.",
}

return Heists
