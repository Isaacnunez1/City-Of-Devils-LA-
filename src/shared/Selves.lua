--[[
	Selves: what you can look like under the clothes. The faces are our own drawings
	(Art.face in tools/build_art.luau), see-through, so any skin goes under them.
	  Name = what the mirror calls it   Seen = what a witness would say about it
	  Only = not offered to players
]]

local rgb = Color3.fromRGB

local Selves = {
	Faces = {
		Neutral = { Name = "Plain", Image = 103859338760011 },
		Easy = { Name = "Half a smile", Image = 101898025116414 },
		Serious = { Name = "Serious", Image = 106607730410667 },
		Angry = { Name = "Mad", Image = 74674774384113 },
		Squint = { Name = "Squint", Image = 76886933487351 },
		Tired = { Name = "Tired", Image = 115996032455196 },
		Stubble = { Name = "Stubble", Image = 132299156361492, Seen = "stubble" },
		Heavy = { Name = "Heavy brows", Image = 123780863641793, Seen = "thick eyebrows" },
		Moustache = { Name = "Moustache", Image = 91180785065859, Seen = "a moustache" },
		Goatee = { Name = "Goatee", Image = 120241202603477, Seen = "a goatee" },
		ChinStrap = { Name = "Chin strap", Image = 132333815989645, Seen = "a chin strap" },
		Beard = { Name = "Full beard", Image = 108643635258352, Seen = "a full beard" },
		Elder = { Name = "Gray beard", Image = 73221265238148, Seen = "a gray beard" },
		BrowCut = { Name = "Slit in the brow", Image = 84687560151436, Seen = "a slit in the eyebrow" },
		Scar = { Name = "Scar", Image = 123655659493621, Seen = "a scar on the cheek" },
		Bandage = { Name = "Busted nose", Image = 96621714530829, Seen = "a bandage on the nose" },
		TearTattoo = { Name = "Teardrop", Image = 87563142876414, Seen = "a teardrop tattoo" },
		FaceTattoo = { Name = "Cross tattoo", Image = 138523012814453, Seen = "a cross tattooed on the face" },
		OldTear = { Name = "Goatee and teardrop", Image = 104198936417306, Seen = "a goatee and a teardrop tattoo" },
		HerSoft = { Name = "Lashes, plain", Image = 89362527122872 },
		HerCalm = { Name = "Lashes, calm", Image = 118922562344072 },
		HerSmirk = { Name = "Lashes, smirk", Image = 93664292804062 },
		HerHard = { Name = "Lashes, hard", Image = 96108918638302 },
		HerTired = { Name = "Lashes, tired", Image = 88826392272497 },
		HerCut = { Name = "Lashes, slit brow", Image = 84934267515884, Seen = "a slit in the eyebrow" },
		HerTear = { Name = "Lashes, teardrop", Image = 127492351776410, Seen = "a teardrop tattoo" },
		Bruised = { Name = "Black eye", Image = 90915270942321, Seen = "a black eye", Only = true },
	},
	-- the order they're in on the mirror
	FaceOrder = { "Neutral", "Easy", "Serious", "Angry", "Squint", "Tired", "Stubble", "Heavy", "Moustache", "Goatee", "ChinStrap", "Beard", "Elder", "BrowCut", "Scar", "Bandage",
		"TearTattoo", "FaceTattoo", "OldTear", "HerSoft", "HerCalm", "HerSmirk", "HerHard", "HerTired", "HerCut", "HerTear" },

	-- darkest to lightest. Saved by number, so only ever add to the end (SkinOrder is the order you see).
	Skins = {
		rgb(112, 77, 57), rgb(124, 86, 64), rgb(138, 96, 70), rgb(150, 104, 74), rgb(176, 128, 96), rgb(194, 148, 116),
		rgb(162, 114, 80), rgb(206, 162, 128), rgb(218, 178, 146), rgb(228, 192, 164),
	},
	SkinOrder = { 1, 2, 3, 4, 7, 5, 6, 8, 9, 10 },

	Builds = { Broad = "Broad", Lean = "Lean" },
	BuildOrder = { "Broad", "Lean" },

	FreeCut = 300, -- seconds to make up your mind about your first haircut

	-- Ink from County (Server.Hustle): Art.tattoo, on the front of a forearm. Saved as data.Closet.Me.Ink
	-- = { L = key, R = key }.
	Ink = {
		Rose = { Name = "Rose", Image = 140401697940130 },
		Clock = { Name = "Clock", Image = 120577781950441 },
		Star = { Name = "Star", Image = 96666536541061 },
		Mom = { Name = "Mom", Image = 130164234262794 },
		Thorn = { Name = "Thorn vine", Image = 72191859795065 },
	},
	InkOrder = { "Rose", "Clock", "Star", "Mom", "Thorn" },
}

return Selves
