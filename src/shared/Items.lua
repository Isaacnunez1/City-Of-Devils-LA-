--[[
	Items: definitions of everything a player can carry.
	  Weapon  = saved with its own ammo count
	  Good    = stacks in your pockets (Weight = how much of your carry limit it uses)
	  Machine = carried as a crate, then set up in your place (W x D = floor space)
	Things with an octane rating (pods, resin, cans) only stack with the same octane.
]]

return {
	Pistol = {
		Kind = "Weapon",
		Name = "Unmarked Pistol",
		Price = 250,
		StartAmmo = 12,
		MaxAmmo = 60,
		Damage = 34, -- body
		HeadDamage = 100,
		LimbDamage = 19,
		Range = 400,
		Cooldown = 0.13, -- as fast as you can pull the trigger
		Mag = 12,
		ReloadSeconds = 2,
	},

	-- Supplies
	Seeds = { Kind = "Good", Name = "Thorn seeds", Price = 12, Weight = 0.2, Note = "One planter each" },
	Soil = { Kind = "Good", Name = "Potting soil", Price = 10, Weight = 3, Octane = 0, Note = "Good for 3 harvests" },
	RichSoil = { Kind = "Good", Name = "Black compost", Price = 28, Weight = 3, Octane = 6, Note = "Good for 3 harvests, better octane" },
	EmptyCan = { Kind = "Good", Name = "Empty can", Price = 3, Weight = 0.4, Note = "For the canning bench" },

	-- What you make
	Pods = { Kind = "Good", Name = "Thorn pods", Weight = 0.4 },
	Resin = { Kind = "Good", Name = "Thorn resin", Weight = 0.8 },
	Can = { Kind = "Good", Name = "Redline can", Weight = 1 },

	-- Machines
	Planter = { Kind = "Machine", Name = "Planter box", Price = 120, Weight = 12, W = 4, D = 4, Power = 1, Note = "Grows Diablo Thorn" },
	Press = { Kind = "Machine", Name = "Resin press", Price = 400, Weight = 20, W = 4, D = 3, Power = 2, Note = "Pods in, resin out" },
	CanningBench = { Kind = "Machine", Name = "Canning bench", Price = 350, Weight = 20, W = 6, D = 3, Power = 1, Note = "Resin and empty cans in, Redline out" },
	Shelf = { Kind = "Machine", Name = "Metal shelf", Price = 90, Weight = 12, W = 4, D = 2, Power = 0, Holds = 60, Note = "Storage anybody can see" },
	Stash = { Kind = "Machine", Name = "Floor stash", Price = 600, Weight = 10, W = 3, D = 3, Power = 0, Holds = 40, Hidden = true, Note = "Hidden under the boards. Holds cash too" },
	Boxes = { Kind = "Fixture", Name = "Your boxes", W = 3, D = 3, Power = 0, Holds = 0 },
}
