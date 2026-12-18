--[[
	Weapons: how each gun looks, moves, handles and sounds. Damage, price and
	rounds are in Items. To add a gun: model it in GunArt, add it to Items, and
	write an entry here. No other code has to change.

	Distances are studs in first person (Motion explains the key lists).
	  Parts     = pieces in GunModels.<kind>         Left = the hand that isn't on the trigger
	  Cycle     = what moves after each shot         Empty = where pieces stay when it's out
	  Reload    = one movement, or Start / Each / Finish for guns you load one by one
	Events are { when, what, ... }:
	  "sound", name   "push", kick, twist   "drop", piece   "eject", how many   "load"
]]

local Motion = require(script.Parent.Motion)

local V, CF, rad = Vector3.new, CFrame.new, math.rad
local function A(x, y, z)
	return CFrame.Angles(rad(x), rad(y), rad(z))
end
local function cm(x, y, z) -- right, up, forward, like the models
	return V(x, y, -z) * 0.06
end
local HOME = CF()

local Weapons = {}

-- Pistol --------------------------------------------------------------------------
local AWAY = CF(-0.5, -1.9, 0.5) * A(-25, 0, 20) -- left hand out of sight
local SLIDE = CF(0, 0, 0.25)
Weapons.Pistol = {
	Class = "Handgun", Driveby = true, -- small enough for the driver, out the side window
	Parts = { "Frame", "Slide", "Barrel", "Trigger", "Magazine", "Dots" },
	Left = "LeftSupport",
	Muzzle = cm(0, 1.15, 18), Port = cm(1.5, 2.6, 6), Shell = "Casing",
	Sight = 0.183, AimAt = 1.3, AimFov = 58,
	Hip = CF(0.36, -0.5, -1.3) * A(1, 2.5, -7),
	Run = CF(0.22, -0.78, -1.15) * A(-34, 34, 10),
	Wall = CF(0.3, -0.62, -0.95) * A(38, 14, -6),
	Low = CF(0.4, -1.9, -1.1) * A(-50, 10, 0),
	Flash = 0.9,
	Sounds = { Shot = { "PistolShot", "PistolLow" }, Far = "FarSmall" },
	Handling = {
		Weight = 1, AimTime = 0.2, DrawTime = 0.42, StowTime = 0.26,
		Kick = { Back = 5.6, Up = 0.9, Side = 0.5, Flip = 4.1, Roll = 1.9, Shake = 0.62, Climb = { 0.75, 1.05 }, Drift = 0.3, Settle = 0.62 },
		Spread = { Hip = 1.5, Aim = 0.1, Move = 0.75, Air = 3, Bloom = 0.32, BloomMax = 1.6, Cool = 4.5 },
	},
	Cycle = {
		Seconds = 0.1,
		Parts = {
			Slide = { { 0, HOME }, { 0.026, SLIDE }, { 0.09, HOME } },
			Dots = { { 0, HOME }, { 0.026, SLIDE }, { 0.09, HOME } },
		},
		Events = { { 0.015, "eject", 1 } },
	},
	Empty = { Slide = SLIDE, Dots = SLIDE },
	Reload = {
		Seconds = 2, Release = 1.62, LoadAt = 1.2,
		Gun = { { 0, HOME }, { 0.3, CF(-0.16, 0.38, -0.05) * A(17, 20, -20) }, { 0.9, CF(-0.15, 0.35, -0.05) * A(21, 24, -17) },
			{ 1.16, CF(-0.14, 0.33, -0.05) * A(16, 20, -21) }, { 1.26, CF(-0.14, 0.43, -0.05) * A(25, 20, -19) }, { 1.58, CF(-0.08, 0.16, 0) * A(9, 9, -7) }, { 2, HOME } },
		Parts = {
			Magazine = { { 0, HOME }, { 0.33, HOME }, { 0.39, CF(0, -0.3, 0.05) }, { 0.46, CF(-0.3, -2.6, 0.55) * A(18, 0, 10) },
				{ 0.9, CF(-0.03, -0.76, 0.14) * A(5, 0, 2) }, { 1.08, CF(0, -0.58, 0.09) }, { 1.19, HOME } },
		},
		Hide = { Magazine = { { 0.39, 0.46 } } },
		Hands = {
			LeftSupport = { { 0, HOME }, { 0.06, HOME }, { 0.36, AWAY }, { 1.46, AWAY }, { 1.86, HOME } },
			LeftMagazine = { { 0.46, CF(-0.3, -2.6, 0.55) * A(18, 0, 10) }, { 0.9, CF(-0.03, -0.76, 0.14) * A(5, 0, 2) }, { 1.08, CF(0, -0.58, 0.09) },
				{ 1.19, HOME }, { 1.28, HOME }, { 1.62, CF(-0.5, -2.4, 0.5) } },
		},
		Show = { LeftSupport = { { 0, 0.36 }, { 1.46, 9 } }, LeftMagazine = { { 0.46, 1.62 } } },
		Events = { { 0.32, "sound", "MagOut" }, { 0.39, "drop", "Magazine" }, { 0.4, "push", V(0, 0.2, 0), V(0.9, 0, 0.7) },
			{ 0.6, "sound", "Cloth" }, { 1.15, "sound", "MagIn" }, { 1.19, "push", V(0, 1.6, 0), V(1.3, 0, -0.9) } },
		WhenEmpty = { { 1.62, "sound", "Slide" }, { 1.62, "push", V(0, 0, -1.8), V(-1.5, 0, 0) } },
	},
	-- how other people see it held
	Body = { Up = CF(0, -0.02, -1.22), Low = CF(0.08, -0.42, -1.38) * A(-52, 6, 0) },
}

-- Revolver --------------------------------------------------------------------------
local CRANE = cm(-1.2, -2, 0)
local OPEN = Motion.about(CRANE, A(0, 0, 96))
local LOADED = cm(-3.35, -0.75, 6.4)
local AXIS = cm(0, 0.15, 0)
local FIST = CF(0, 0.57, 0.22) -- the hand, from whatever it's holding
Weapons.Revolver = {
	Class = "Heavy handgun", Driveby = true,
	Parts = { "Frame", "Barrel", "Cylinder", "Hammer", "Trigger", "Grip", "Loader" },
	Only = { Loader = true }, -- pieces you only see during a reload
	Left = "LeftSupport",
	Muzzle = cm(0, 1.37, 20.2), Port = cm(-3.3, -0.8, 3.4), Shell = "Casing",
	Sight = 0.2, AimAt = 1.34, AimFov = 56,
	Hip = CF(0.37, -0.52, -1.28) * A(1.5, 3, -8),
	Run = CF(0.24, -0.8, -1.1) * A(-38, 30, 12),
	Wall = CF(0.3, -0.64, -0.92) * A(42, 14, -6),
	Low = CF(0.42, -1.95, -1.05) * A(-55, 10, 0),
	Flash = 1.25,
	Sounds = { Shot = { "RevolverShot", "RevolverLow" }, Far = "FarBig" },
	Handling = {
		Weight = 1.35, AimTime = 0.26, DrawTime = 0.5, StowTime = 0.3,
		Kick = { Back = 8.6, Up = 2.2, Side = 0.7, Flip = 9.5, Roll = 3, Shake = 1.15, Climb = { 2, 2.7 }, Drift = 0.5, Settle = 0.72 },
		Spread = { Hip = 1.9, Aim = 0.06, Move = 0.9, Air = 3.4, Bloom = 1.1, BloomMax = 2.4, Cool = 2.6 },
	},
	Cycle = {
		Seconds = 0.3,
		Parts = {
			Hammer = { { 0, Motion.about(cm(0, 1, 0.2), A(0, 0, 0)) }, { 0.14, HOME }, { 0.2, HOME } },
			Cylinder = { { 0, HOME }, { 0.1, HOME }, { 0.26, Motion.about(AXIS, A(0, 0, -60)) } },
		},
		Events = { { 0.24, "sound", "CylinderOpen", 0.35 } },
	},
	Empty = {},
	Reload = {
		Seconds = 2.75, LoadAt = 1.72,
		Gun = { { 0, HOME }, { 0.3, CF(-0.14, 0.34, -0.12) * A(12, 14, 16) }, { 0.62, CF(-0.12, 0.34, 0.06) * A(58, 16, 14) }, { 0.8, CF(-0.12, 0.3, 0.06) * A(62, 16, 14) },
			{ 1.12, CF(-0.16, 0.36, -0.12) * A(-16, 22, 14) }, { 1.58, CF(-0.16, 0.36, -0.12) * A(-18, 22, 14) }, { 1.68, CF(-0.16, 0.3, -0.18) * A(-21, 22, 14) },
			{ 1.98, CF(-0.1, 0.3, -0.1) * A(4, 10, -24) }, { 2.2, CF(-0.04, 0.14, 0) * A(5, 4, -3) }, { 2.75, HOME } },
		Parts = {
			Cylinder = { { 0, HOME }, { 0.3, HOME }, { 0.48, OPEN }, { 1.94, OPEN }, { 2.08, HOME } },
			Loader = { { 0.95, CF(-0.7, -2.3, 0.9) }, { 1.42, CF(LOADED + V(0, 0.02, 0.36)) }, { 1.54, CF(LOADED + V(0, 0, 0.3)) }, { 1.66, CF(LOADED) }, { 1.75, CF(LOADED) }, { 1.8, CF(LOADED) } },
		},
		Hide = { Loader = { { 0, 0.95 }, { 1.76, 9 } } },
		Hands = {
			LeftSupport = { { 0, HOME }, { 0.05, HOME }, { 0.34, AWAY }, { 2.06, AWAY }, { 2.5, HOME } },
			LeftMagazine = { { 0.95, CF(-0.7, -2.3, 0.9) * FIST }, { 1.42, CF(LOADED + V(0, 0.02, 0.36)) * FIST }, { 1.54, CF(LOADED + V(0, 0, 0.3)) * FIST },
				{ 1.66, CF(LOADED) * FIST }, { 1.76, CF(LOADED) * FIST }, { 1.95, CF(LOADED + V(-0.12, 0, 0.1)) * FIST }, { 2.2, CF(-0.7, -2.4, 0.8) } },
		},
		Show = { LeftSupport = { { 0, 0.34 }, { 2.06, 9 } }, LeftMagazine = { { 0.95, 2.2 } } },
		Events = { { 0.36, "sound", "CylinderOpen" }, { 0.66, "eject", 6 }, { 0.66, "push", V(0, 0.5, 1), V(1.6, 0, 0) }, { 0.95, "sound", "Cloth" },
			{ 1.62, "sound", "ShellIn" }, { 1.66, "push", V(0, 0, -1.2), V(-1, 0, 0) }, { 2.05, "sound", "CylinderShut" }, { 2.07, "push", V(0.9, 0, 0), V(0, 0, -2.8) } },
	},
	Body = { Up = CF(0, -0.02, -1.2), Low = CF(0.08, -0.42, -1.38) * A(-52, 6, 0) },
}

-- SMG -------------------------------------------------------------------------------
local BOLT = CF(0, 0, 0.3)
local LONG = CF(0, -0.36, 0.08) -- lower down, where the long magazine ends
Weapons.SMG = {
	Class = "Submachine gun", Auto = true, Driveby = true,
	Parts = { "Frame", "Body", "Bolt", "Barrel", "Trigger", "Magazine", "Handle" },
	Left = "LeftSupport",
	Muzzle = cm(0, 1.9, 19.2), Port = cm(2.2, 2.2, 6.4), Shell = "Casing",
	Sight = 0.312, AimAt = 1.5, AimFov = 62,
	Hip = CF(0.42, -0.66, -1.5) * A(1, 3, -5),
	Run = CF(0.3, -0.72, -1.05) * A(28, 30, 14),
	Wall = CF(0.34, -0.7, -0.85) * A(44, 14, -4),
	Low = CF(0.5, -2.1, -1) * A(-48, 12, 0),
	Flash = 1,
	Sounds = { Shot = { "SMGShot", "SMGLow" }, Far = "FarSmall" },
	Handling = {
		Weight = 1.55, AimTime = 0.27, DrawTime = 0.55, StowTime = 0.34,
		Kick = { Back = 4.2, Up = 0.7, Side = 1.1, Flip = 1.9, Roll = 2.2, Shake = 0.36, Climb = { 0.36, 0.56 }, Drift = 0.34, Settle = 0.45 },
		Spread = { Hip = 2.4, Aim = 0.35, Move = 1, Air = 4, Bloom = 0.16, BloomMax = 2.1, Cool = 9 },
	},
	Cycle = {
		Seconds = 0.07,
		Parts = { Bolt = { { 0, HOME }, { 0.022, BOLT }, { 0.065, HOME } } },
		Events = { { 0.012, "eject", 1 } },
	},
	Empty = { Bolt = BOLT, Handle = BOLT },
	Reload = {
		Seconds = 2.5, Release = 1.98, LoadAt = 1.3,
		Gun = { { 0, HOME }, { 0.32, CF(-0.16, 0.4, 0) * A(14, 22, -24) }, { 0.95, CF(-0.15, 0.38, 0) * A(18, 26, -22) }, { 1.24, CF(-0.15, 0.34, 0) * A(13, 22, -25) },
			{ 1.34, CF(-0.15, 0.44, 0) * A(20, 22, -23) }, { 1.72, CF(-0.1, 0.12, 0.02) * A(2, 14, 16) }, { 1.92, CF(-0.1, 0.1, 0.12) * A(4, 14, 18) }, { 2.5, HOME } },
		Parts = {
			Magazine = { { 0, HOME }, { 0.36, HOME }, { 0.43, CF(0, -0.34, 0.06) }, { 0.5, CF(-0.4, -2.9, 0.7) * A(20, 0, 12) },
				{ 1, CF(-0.04, -0.98, 0.2) * A(5, 0, 3) }, { 1.17, CF(0, -0.8, 0.13) }, { 1.3, HOME } },
			Handle = { { 0, HOME }, { 1.82, HOME }, { 1.94, BOLT }, { 2, HOME } },
		},
		Hide = { Magazine = { { 0.43, 0.5 } } },
		Hands = {
			LeftSupport = { { 0, HOME }, { 0.06, HOME }, { 0.38, AWAY }, { 2.06, AWAY }, { 2.4, HOME } },
			LeftMagazine = { { 0.5, CF(-0.4, -2.9, 0.7) * A(20, 0, 12) * LONG }, { 1, CF(-0.04, -0.98, 0.2) * A(5, 0, 3) * LONG }, { 1.17, CF(0, -0.8, 0.13) * LONG }, { 1.3, LONG },
				{ 1.37, LONG }, { 1.58, CF(-0.75, 0.1, -0.1) }, { 1.8, CF(-0.05, 0.86, -0.62) }, { 1.94, CF(-0.05, 0.86, -0.32) }, { 2.04, CF(-0.4, 0.7, -0.1) }, { 2.26, CF(-1.1, -1.9, 0.5) } },
		},
		Show = { LeftSupport = { { 0, 0.38 }, { 2.1, 9 } }, LeftMagazine = { { 0.5, 2.26 } } },
		Events = { { 0.34, "sound", "MagOut" }, { 0.43, "drop", "Magazine" }, { 0.7, "sound", "Cloth" }, { 1.26, "sound", "MagIn" }, { 1.3, "push", V(0, 1.9, 0), V(1.5, 0, -1) },
			{ 1.86, "sound", "BoltBack" }, { 1.9, "push", V(0, 0, 1.4), V(0.8, 0, 0) }, { 1.99, "sound", "BoltHome" }, { 2, "push", V(0, 0, -1.6), V(-1, 0, 0) } },
	},
	Body = { Up = CF(0, -0.06, -1.16), Low = CF(0.08, -0.42, -1.3) * A(-44, 10, 0) },
}

-- Shotgun ----------------------------------------------------------------------------
local RACK = CF(0, 0, 0.44)
local PORT = cm(0, -1.9, 10.5)
local PALM = CF(0.02, 0.48, 0.12)
local TILT = CF(-0.14, 0.26, 0.06) * A(15, 20, -32)
Weapons.Shotgun = {
	Class = "Shotgun",
	Parts = { "Frame", "Body", "Barrel", "Pump", "Trigger", "Grip", "Shell" },
	Only = { Shell = true },
	Left = "LeftPump", LeftBody = cm(1.3, 2.7, 24.8),
	Muzzle = cm(0, 2.05, 50.3), Port = cm(2, 1.8, 8), Shell = "Hull",
	Sight = 0.246, AimAt = 1.25, AimFov = 62,
	Hip = CF(0.44, -0.58, -1.25) * A(0.5, 2.5, -4),
	Run = CF(0.36, -0.86, -0.9) * A(24, 46, 18),
	Wall = CF(0.36, -0.95, -0.6) * A(58, 16, -4),
	Low = CF(0.55, -2.3, -0.8) * A(-42, 16, 0),
	Flash = 1.7,
	Sounds = { Shot = { "ShotgunShot", "ShotgunLow" }, Far = "FarBig" },
	Handling = {
		Weight = 2.1, AimTime = 0.33, DrawTime = 0.7, StowTime = 0.42,
		Kick = { Back = 12, Up = 2.4, Side = 0.8, Flip = 6.4, Roll = 2.6, Shake = 1.7, Climb = { 2.6, 3.4 }, Drift = 0.7, Settle = 0.8 },
		Spread = { Hip = 1.2, Aim = 0.25, Move = 0.7, Air = 2.6, Bloom = 0.6, BloomMax = 1, Cool = 1.6 },
	},
	Cycle = {
		Seconds = 0.74,
		Gun = { { 0, HOME }, { 0.2, HOME }, { 0.4, CF(0.02, -0.03, 0.07) * A(5, -2, -8) }, { 0.52, CF(0.01, -0.03, -0.03) * A(-2, 1, -5) }, { 0.74, HOME } },
		Parts = { Pump = { { 0, HOME }, { 0.23, HOME }, { 0.38, RACK }, { 0.42, RACK }, { 0.58, HOME } } },
		Hands = { LeftPump = { { 0, HOME }, { 0.23, HOME }, { 0.38, RACK }, { 0.42, RACK }, { 0.58, HOME } } },
		Events = { { 0.22, "sound", "Pump" }, { 0.37, "eject", 1 }, { 0.38, "push", V(0, 0, 1.2), V(0.8, 0, 0) }, { 0.58, "push", V(0, 0, -1.4), V(-0.8, 0, 0) } },
	},
	Empty = {},
	Reload = {
		Start = {
			Seconds = 0.4,
			Gun = { { 0, HOME }, { 0.4, TILT } },
			Hands = { LeftPump = { { 0, HOME }, { 0.06, HOME }, { 0.4, CF(-0.5, -1.7, 1) * A(-10, 0, 20) } } },
			Show = { LeftPump = { { 0, 0.4 } } },
			Events = { { 0.1, "sound", "Cloth" } },
		},
		Each = {
			Seconds = 0.6, LoadAt = 0.4,
			Gun = { { 0, TILT }, { 0.3, TILT }, { 0.42, TILT * CF(0, 0.06, -0.03) * A(1.5, 0, 0) }, { 0.6, TILT } },
			Parts = { Shell = { { 0, CF(-0.5, -1.7, 0.7) }, { 0.24, CF(PORT + V(-0.02, -0.2, 0.24)) * A(22, 0, 0) }, { 0.31, CF(PORT + V(0, -0.07, 0.12)) * A(14, 0, 0) }, { 0.42, CF(PORT + V(0, 0.09, -0.2)) } } },
			Hide = { Shell = { { 0.4, 9 } } },
			Hands = { LeftMagazine = { { 0, CF(-0.5, -1.7, 0.7) * PALM }, { 0.24, CF(PORT + V(-0.02, -0.2, 0.24)) * PALM }, { 0.31, CF(PORT + V(0, -0.07, 0.12)) * PALM },
				{ 0.42, CF(PORT + V(0, 0, -0.1)) * PALM }, { 0.6, CF(-0.5, -1.7, 0.7) * PALM } } },
			Show = { LeftPump = {}, LeftMagazine = { { 0, 9 } } },
			Events = { { 0.28, "sound", "ShellIn" }, { 0.4, "load" }, { 0.4, "push", V(0, 0.5, -0.3), V(0.5, 0, 0) } },
		},
		Finish = {
			Seconds = 0.75,
			Gun = { { 0, TILT }, { 0.34, CF(-0.02, 0.02, 0) * A(3, 3, -4) }, { 0.75, HOME } },
			Hands = { LeftPump = { { 0, CF(-0.5, -1.7, 1) * A(-10, 0, 20) }, { 0.3, HOME }, { 0.34, HOME }, { 0.48, RACK }, { 0.5, RACK }, { 0.64, HOME } } },
			Parts = { Pump = { { 0, HOME }, { 0.34, HOME }, { 0.48, RACK }, { 0.5, RACK }, { 0.64, HOME } } },
			Events = { { 0.33, "sound", "Pump" }, { 0.48, "push", V(0, 0, 1.2), V(0.8, 0, 0) }, { 0.64, "push", V(0, 0, -1.4), V(-0.8, 0, 0) } },
		},
	},
	Body = { Up = CF(0.1, -0.12, -1), Low = CF(0.1, -0.5, -1.05) * A(-34, 32, 0) },
}

-- Rifle ------------------------------------------------------------------------------
local CHARGE = CF(0, 0, 0.3)
local RIFLEMAG = CF(0, -0.2, -0.86) -- where the hand goes: this magazine sits way out front
local RIFLEAWAY = CF(-0.5, -1.8, 0.9) * A(-10, 0, 20)
Weapons.Rifle = {
	Class = "Rifle", Auto = true,
	Parts = { "Frame", "Body", "Barrel", "Guard", "Trigger", "Magazine", "Bolt", "Stock" },
	Left = "LeftPump", LeftBody = cm(1.3, 2.7, 24.8),
	Muzzle = cm(0, 1.9, 51), Port = cm(2, 2, 7.6), Shell = "Casing",
	Sight = 0.363, AimAt = 1.34, AimFov = 54,
	Hip = CF(0.46, -0.66, -1.42) * A(0.5, 2.5, -4),
	Run = CF(0.36, -0.86, -1) * A(22, 44, 18),
	Wall = CF(0.36, -0.95, -0.7) * A(56, 16, -4),
	Low = CF(0.55, -2.3, -0.9) * A(-42, 16, 0),
	Flash = 1.35,
	Sounds = { Shot = { "RifleShot", "RifleLow" }, Far = "FarBig" },
	Handling = {
		Weight = 1.95, AimTime = 0.3, DrawTime = 0.68, StowTime = 0.4,
		Kick = { Back = 6.4, Up = 0.9, Side = 0.8, Flip = 2.2, Roll = 1.9, Shake = 0.6, Climb = { 0.5, 0.74 }, Drift = 0.36, Settle = 0.5 },
		Spread = { Hip = 2.2, Aim = 0.08, Move = 1.1, Air = 4, Bloom = 0.15, BloomMax = 1.5, Cool = 7 },
	},
	Cycle = {
		Seconds = 0.08,
		Parts = { Bolt = { { 0, HOME }, { 0.024, CHARGE }, { 0.07, HOME } } },
		Events = { { 0.014, "eject", 1 } },
	},
	Empty = { Bolt = CHARGE },
	Reload = {
		Seconds = 2.4, Release = 1.86, LoadAt = 1.36,
		Gun = { { 0, HOME }, { 0.3, CF(-0.12, 0.3, 0.04) * A(16, 16, -22) }, { 0.95, CF(-0.12, 0.28, 0.04) * A(19, 20, -20) }, { 1.28, CF(-0.11, 0.26, 0.04) * A(14, 17, -23) },
			{ 1.4, CF(-0.11, 0.34, 0.04) * A(20, 17, -21) }, { 1.82, CF(-0.06, 0.16, 0.04) * A(8, 10, 8) }, { 2.4, HOME } },
		Parts = {
			Magazine = { { 0, HOME }, { 0.36, HOME }, { 0.44, CF(0, -0.34, 0.02) }, { 0.54, CF(-0.4, -2.6, 0.6) * A(20, 0, 12) },
				{ 1.02, CF(-0.04, -0.95, 0.04) * A(8, 0, 3) }, { 1.2, CF(0, -0.6, 0.02) }, { 1.35, HOME } },
		},
		Hide = { Magazine = { { 0.44, 0.54 } } },
		Hands = {
			LeftPump = { { 0, HOME }, { 0.06, HOME }, { 0.38, RIFLEAWAY }, { 1.94, RIFLEAWAY }, { 2.3, HOME } },
			LeftMagazine = { { 0.54, CF(-0.4, -2.6, 0.6) * A(20, 0, 12) * RIFLEMAG }, { 1.02, CF(-0.04, -0.95, 0.04) * A(8, 0, 3) * RIFLEMAG }, { 1.2, CF(0, -0.6, 0.02) * RIFLEMAG }, { 1.35, RIFLEMAG },
				{ 1.44, RIFLEMAG }, { 1.66, CF(-0.4, 0.26, -0.5) }, { 1.84, CF(-0.16, 0.3, -0.5) }, { 2.06, CF(-0.8, -1.9, 0.3) } },
		},
		Show = { LeftPump = { { 0, 0.38 }, { 1.98, 9 } }, LeftMagazine = { { 0.54, 2.06 } } },
		Events = { { 0.34, "sound", "MagOut" }, { 0.44, "drop", "Magazine" }, { 0.7, "sound", "Cloth" }, { 1.3, "sound", "MagIn" }, { 1.35, "push", V(0, 1.7, 0), V(1.4, 0, -0.9) } },
		WhenEmpty = { { 1.84, "sound", "BoltHome" }, { 1.86, "push", V(0, 0, -1.5), V(-1, 0, 0) } },
	},
	Body = { Up = CF(0.08, -0.1, -1.02), Low = CF(0.1, -0.46, -1.1) * A(-36, 28, 0) },
}

-- Taser: a pistol that only has one thing to say ------------------------------------------
Weapons.Taser = table.clone(Weapons.Pistol)
for key, value in {
	Class = "Taser", Muzzle = cm(0, 1.2, 16.5), Sight = 0.216, Flash = 0, Wires = true,
	Sounds = { Shot = { "TaserPop", "TaserArc" }, Far = "TaserPop", Quiet = true },
	Handling = {
		Weight = 0.8, AimTime = 0.2, DrawTime = 0.4, StowTime = 0.26,
		Kick = { Back = 2, Up = 0.2, Side = 0.2, Flip = 1, Roll = 0.6, Shake = 0.2, Climb = { 0.1, 0.2 }, Drift = 0.1, Settle = 0.6 },
		Spread = { Hip = 1.2, Aim = 0.2, Move = 0.6, Air = 3, Bloom = 0, BloomMax = 0, Cool = 4.5 },
	},
	Cycle = { Seconds = 0.1, Parts = {}, Events = {} },
	Empty = {},
} do
	Weapons.Taser[key] = value
end

local function like(base, changes) -- the same gun underneath, with these things different
	local made = table.clone(Weapons[base])
	for key, value in changes do
		made[key] = value
	end
	return made
end

-- Lil' Deuce: tiny, snappy, not much in it --------------------------------------------------
local NIP = CF(0, 0, 0.17)
Weapons.Deuce = like("Pistol", {
	Parts = { "Frame", "Slide", "Barrel", "Trigger", "Magazine" },
	Muzzle = cm(0, 0.9, 10.7), Port = cm(1, 1.4, 5.4),
	Sight = 0.123, AimAt = 1.2, AimFov = 60, Flash = 0.6,
	Hip = CF(0.34, -0.45, -1.2) * A(1, 2.5, -8),
	Sounds = { Shot = { "DeuceShot" }, Far = "FarSmall" },
	Handling = {
		Weight = 0.75, AimTime = 0.16, DrawTime = 0.32, StowTime = 0.2,
		Kick = { Back = 4.4, Up = 0.9, Side = 0.6, Flip = 5, Roll = 2.4, Shake = 0.42, Climb = { 0.5, 0.8 }, Drift = 0.32, Settle = 0.6 },
		Spread = { Hip = 1.8, Aim = 0.42, Move = 0.7, Air = 3, Bloom = 0.42, BloomMax = 2, Cool = 4.5 },
	},
	Cycle = { Seconds = 0.09, Parts = { Slide = { { 0, HOME }, { 0.024, NIP }, { 0.08, HOME } } }, Events = { { 0.014, "eject", 1 } } },
	Empty = { Slide = NIP },
})

-- Sevens: the money pistol. Long, calm, twenty deep --------------------------------------------
Weapons.Sevens = like("Pistol", {
	Muzzle = cm(0, 1.15, 23), Port = cm(1.5, 2.6, 6.4),
	Sight = 0.19, AimAt = 1.34, AimFov = 56, Flash = 1.05,
	Hip = CF(0.36, -0.5, -1.34) * A(1, 2.5, -6),
	Sounds = { Shot = { "SevensShot", "PistolLow" }, Far = "FarSmall" },
	Handling = {
		Weight = 1.08, AimTime = 0.19, DrawTime = 0.42, StowTime = 0.26,
		Kick = { Back = 4.8, Up = 0.6, Side = 0.35, Flip = 2.9, Roll = 1.3, Shake = 0.48, Climb = { 0.5, 0.72 }, Drift = 0.18, Settle = 0.7 },
		Spread = { Hip = 1.25, Aim = 0.05, Move = 0.65, Air = 2.8, Bloom = 0.2, BloomMax = 1.2, Cool = 6 },
	},
})

-- Chopper and K-47: the magazine rocks in, front edge first ------------------------------------
local LIP = cm(0, -0.8, 15.2)
local function rock(x, y, z, angle)
	return CF(x, y, z) * Motion.about(LIP, A(angle, 0, 0))
end
local CURVED = table.clone(Weapons.Rifle.Reload)
CURVED.Seconds, CURVED.LoadAt, CURVED.Release = 2.7, 1.5, 2.12
CURVED.Gun = { { 0, HOME }, { 0.32, CF(-0.12, 0.3, 0.04) * A(14, 16, -24) }, { 1.05, CF(-0.12, 0.28, 0.04) * A(18, 20, -24) }, { 1.36, CF(-0.11, 0.26, 0.04) * A(13, 17, -26) },
	{ 1.5, CF(-0.11, 0.35, 0.04) * A(21, 17, -22) }, { 1.9, CF(-0.07, 0.2, 0.02) * A(6, 8, 24) }, { 2.1, CF(-0.07, 0.17, 0.1) * A(8, 8, 26) }, { 2.7, HOME } }
CURVED.Parts = {
	Magazine = { { 0, HOME }, { 0.32, HOME }, { 0.44, rock(0, -0.06, -0.04, 34) }, { 0.54, CF(-0.4, -2.6, 0.6) * A(20, 0, 12) },
		{ 1.08, rock(-0.04, -0.62, -0.1, 40) }, { 1.3, rock(0, -0.05, -0.03, 34) }, { 1.46, HOME } },
	Bolt = { { 0, HOME }, { 1.94, HOME }, { 2.08, CHARGE }, { 2.15, HOME } },
}
CURVED.Hands = {
	LeftPump = { { 0, HOME }, { 0.06, HOME }, { 0.38, RIFLEAWAY }, { 2.16, RIFLEAWAY }, { 2.55, HOME } },
	LeftMagazine = { { 0.54, CF(-0.4, -2.6, 0.6) * A(20, 0, 12) * RIFLEMAG }, { 1.08, rock(-0.04, -0.62, -0.1, 40) * RIFLEMAG }, { 1.3, rock(0, -0.05, -0.03, 34) * RIFLEMAG }, { 1.46, RIFLEMAG },
		{ 1.54, RIFLEMAG }, { 1.76, CF(-0.1, -0.1, -0.5) }, { 1.94, CF(0.28, 0.72, -0.62) }, { 2.08, CF(0.28, 0.72, -0.34) }, { 2.18, CF(-0.1, 0.4, -0.2) }, { 2.36, CF(-0.8, -1.9, 0.3) } },
}
CURVED.Show = { LeftPump = { { 0, 0.38 }, { 2.2, 9 } }, LeftMagazine = { { 0.54, 2.36 } } }
CURVED.Events = { { 0.32, "sound", "MagOut" }, { 0.44, "drop", "Magazine" }, { 0.75, "sound", "Cloth" }, { 1.4, "sound", "MagIn" }, { 1.46, "push", V(0, 1.8, 0), V(1.6, 0, -0.9) },
	{ 1.98, "sound", "BoltBack" }, { 2.04, "push", V(0, 0, 1.4), V(0.8, 0, 0) }, { 2.12, "sound", "BoltHome" }, { 2.14, "push", V(0, 0, -1.6), V(-1, 0, 0) } }
CURVED.WhenEmpty = {}

Weapons.Chopper = like("Rifle", {
	Parts = { "Frame", "Body", "Barrel", "Guard", "Trigger", "Magazine", "Bolt", "Grip" },
	Muzzle = cm(0, 1.9, 47), Port = cm(2, 2.9, 8),
	Sight = 0.345, AimAt = 1.42, AimFov = 60, Flash = 2,
	Hip = CF(0.44, -0.66, -1.46) * A(0.5, 3, -6),
	Sounds = { Shot = { "ChopperShot", "KLow" }, Far = "FarBig" },
	Handling = {
		Weight = 1.75, AimTime = 0.29, DrawTime = 0.6, StowTime = 0.36,
		Kick = { Back = 8.4, Up = 1.8, Side = 1.5, Flip = 4.4, Roll = 3, Shake = 1, Climb = { 0.95, 1.35 }, Drift = 0.72, Settle = 0.4 },
		Spread = { Hip = 2.8, Aim = 0.42, Move = 1.2, Air = 4.4, Bloom = 0.26, BloomMax = 2.8, Cool = 6 },
	},
	Cycle = { Seconds = 0.09, Parts = { Bolt = { { 0, HOME }, { 0.028, CHARGE }, { 0.08, HOME } } }, Events = { { 0.016, "eject", 1 } } },
	Empty = {},
	Reload = CURVED,
	Body = { Up = CF(0.02, -0.1, -1.14), Low = CF(0.1, -0.46, -1.12) * A(-38, 24, 0) },
})
Weapons.K47 = like("Rifle", {
	Parts = { "Frame", "Body", "Barrel", "Guard", "Trigger", "Magazine", "Bolt", "Grip", "Stock" },
	Muzzle = cm(0, 1.9, 60), Port = cm(2, 2.9, 8),
	Sight = 0.345, AimAt = 1.4, AimFov = 52, Flash = 1.5,
	Hip = CF(0.46, -0.66, -1.44) * A(0.5, 2.5, -4),
	Sounds = { Shot = { "KShot", "KLow" }, Far = "FarBig" },
	Handling = {
		Weight = 2.15, AimTime = 0.33, DrawTime = 0.74, StowTime = 0.44,
		Kick = { Back = 7.6, Up = 1.2, Side = 0.9, Flip = 2.9, Roll = 2, Shake = 0.8, Climb = { 0.68, 0.96 }, Drift = 0.42, Settle = 0.5 },
		Spread = { Hip = 2.4, Aim = 0.1, Move = 1.2, Air = 4.2, Bloom = 0.17, BloomMax = 1.7, Cool = 6.5 },
	},
	Cycle = Weapons.Chopper.Cycle,
	Empty = {},
	Reload = CURVED,
})

-- Knife: one hand, nothing to aim, nothing to reload ---------------------------------------------
-- Swings take turns. Each one is the hand's path, across your view and back.
local SLASH = {
	Seconds = 0.62, Events = {},
	Gun = { { 0, HOME }, { 0.1, CF(0.22, 0.3, 0.16) * A(24, -14, -34) }, { 0.2, CF(-0.5, 0.2, -0.62) * A(-30, 26, 44) }, { 0.28, CF(-0.95, -0.06, -0.34) * A(-34, 44, 74) },
		{ 0.4, CF(-0.7, -0.3, 0) * A(-14, 24, 40) }, { 0.62, HOME } },
}
local BACKHAND = {
	Seconds = 0.6, Events = {},
	Gun = { { 0, HOME }, { 0.1, CF(-0.5, 0.16, 0.06) * A(8, 34, 58) }, { 0.2, CF(-0.1, 0.24, -0.72) * A(-40, 4, 6) }, { 0.28, CF(0.34, 0.16, -0.5) * A(-34, -26, -32) },
		{ 0.4, CF(0.24, -0.1, -0.06) * A(-10, -14, -20) }, { 0.6, HOME } },
}
Weapons.Knife = {
	Class = "Blade", Melee = true,
	Parts = { "Frame", "Blade" },
	Right = "RightFist", OneHand = true,
	Muzzle = cm(0, 17, 0), Port = Vector3.zero, Shell = "Casing",
	Sight = 0, AimAt = 1.3, AimFov = 66,
	Hip = CF(0.62, -0.62, -1.5) * A(-34, 16, 14),
	Run = CF(0.7, -0.78, -1.24) * A(-8, 22, 30),
	Wall = CF(0.6, -0.62, -1.4) * A(-34, 16, 14),
	Low = CF(0.7, -2, -1.1) * A(-70, 10, 10),
	Flash = 0,
	Sounds = { Draw = "KnifeDraw", Swing = "KnifeSwing", Shot = {}, Far = "KnifeSwing", Quiet = true },
	Handling = {
		Weight = 0.7, AimTime = 0.2, DrawTime = 0.34, StowTime = 0.22,
		Kick = { Back = 0, Up = 0, Side = 0, Flip = 0, Roll = 0, Shake = 0, Climb = { 0, 0 }, Drift = 0, Settle = 0.6 },
		Spread = { Hip = 0, Aim = 0, Move = 0, Air = 0, Bloom = 0, BloomMax = 0, Cool = 4 },
	},
	Cycle = SLASH, Swings = { SLASH, BACKHAND },
	Empty = {},
	Reload = { Seconds = 0.1, LoadAt = 0 },
	Body = { Up = CF(0.16, 0.16, -1.12) * A(-34, 0, 0), Low = CF(0.3, -0.36, -0.94) * A(-46, 10, 0) },
}

-- Shank: held like the knife, a little shorter
Weapons.Shank = table.clone(Weapons.Knife)
Weapons.Shank.Sounds = { Draw = "KnifeDraw", Swing = "KnifeSwing", Shot = {}, Far = "KnifeSwing", Quiet = true }

-- In a car: passengers can use any gun, the driver only the small ones (Driveby). No knife.
function Weapons.inCar(kind, driving)
	local look = Weapons[kind]
	return look ~= nil and not look.Melee and (not driving or look.Driveby == true)
end

-- Every hand a gun needs. The first is the one holding it.
function Weapons.hands(look)
	if look.OneHand then
		return { look.Right }
	end
	return { look.Right or "RightGrip", look.Left, "LeftMagazine" }
end

-- Pieces that ride in the hand for part of a reload (the new magazine on its way in).
-- While it's in the hand it follows the hand's own path, so the two can never drift
-- apart between keys. Worked out from the data: the stretch where every hand key is the
-- piece's key times the same grip. Returns { piece = { keys, off, from, to } }.
local heldCache = setmetatable({}, { __mode = "k" })
function Weapons.held(step)
	if heldCache[step] then
		return heldCache[step]
	end
	local out = {}
	local hand = step.Hands and step.Hands.LeftMagazine
	for piece, keys in hand and step.Parts or {} do
		local at = {}
		for _, key in keys do
			at[key[1]] = key[2]
		end
		local off, from, to
		for _, key in hand do
			local p = at[key[1]]
			if p then
				local o = p:Inverse() * key[2]
				if not off then
					off, from, to = o, key[1], key[1]
				elseif (o.Position - off.Position).Magnitude < 1e-3 and o.LookVector:Dot(off.LookVector) > 0.99999 and o.UpVector:Dot(off.UpVector) > 0.99999 then
					to = key[1]
				else
					break
				end
			end
		end
		if off and to > from then
			out[piece] = { keys = hand, off = off:Inverse(), from = from, to = to }
		end
	end
	heldCache[step] = out
	return out
end

-- Where a piece is at time t of a movement: in the hand while it's held, else its own track.
function Weapons.piece(step, name, t)
	local held = Weapons.held(step)[name]
	if held and t >= held.from and t <= held.to then
		return Motion.at(held.keys, t) * held.off
	end
	return Motion.at(step.Parts[name], t)
end

-- Wrist of the trigger hand, in gun space at the size other people see it.
Weapons.TOOL_SCALE = 0.74
Weapons.GRIP = V(0, -0.181, -0.026)

return Weapons
