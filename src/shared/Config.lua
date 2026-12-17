--[[
	Config: every number you might want to tweak, in one place.
	Shared by the server and the players' devices (nothing secret goes here).
]]

return {
	-- Phase 0 loop
	JobPay = 50,
	MinDeliverySeconds = 5, -- a box delivered faster than this is refused
	WithdrawAmount = 100,
	AmmoPrice = 30,
	AmmoPerBuy = 12,
	PromptDistance = 10,
	GuideBankAt = 200, -- the guide tells you to bank once you carry this much

	-- Day cycle and the Black Market dealer
	DayLengthMinutes = 10,
	DealerMoveEveryDays = 2,
	TextReplySeconds = 2,
	TextCooldown = 8,
	WaypointArriveDistance = 15,

	-- Death and looting
	RespawnSeconds = 5,
	RespawnProtectSeconds = 3, -- force field after spawning
	BodySeconds = 120, -- how long a body stays lootable
	LootOpenSeconds = 3, -- hold E this long to search a body
	LootRange = 10,
	CombatTagSeconds = 30, -- leaving within this long after a fight = death
	MaxWeapons = 3, -- carry limit

	-- Saving
	AutosaveSeconds = 60,
	SessionStaleSeconds = 900, -- a save lock older than this is treated as abandoned

	-- Security
	SpeedTolerance = 1.5, -- allowed speed = WalkSpeed x this + slack
	SpeedSlack = 8,
	TeleportDistance = 60, -- studs moved in half a second that count as a teleport
	SuspicionKick = 12, -- suspicion score that gets a player kicked (half for watched accounts)
	SuspicionDecayPerMinute = 4,
	KicksBeforeBan = 3, -- suspicion kicks within KickWindowDays that lead to a ban
	KickWindowDays = 7,
	FirstBanSeconds = 7 * 24 * 60 * 60, -- first ban: 1 week; any later ban: permanent
	MaxEarnPerHour = 20000, -- earning faster than this flags the account for review

	-- Feedback
	FeedbackCooldown = 60,
	FeedbackMaxLength = 500,

	-- Extra admins / moderators by Roblox user ID (the game's owner is always an admin)
	Admins = {},
}
