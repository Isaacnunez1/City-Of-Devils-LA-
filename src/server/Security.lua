--[[
	Security: the guard on every door between players' devices and the server.

	  * Security.on(remote, rules, handler) wraps a RemoteEvent: it checks the
	    argument types and limits how fast a player can fire it. Bad input adds
	    suspicion; it never runs the handler.
	  * Trap remotes: firing one is hard proof of a cheat tool -> ban.
	  * Movement check twice a second: too fast or a sudden jump gets you
	    snapped back and adds suspicion. Lag can look like this, so it's never
	    an instant ban; too much suspicion is only a kick.
	  * Earnings check: making money impossibly fast flags the account for review.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local Moderation = require(script.Parent.Moderation)

local Security = {}

local suspicion = {} -- [player] = number
local buckets = {} -- [player][remote] = { tokens, last }
local movement = {} -- [player] = { pos, time, skipUntil }
local earnings = {} -- [player] = { {t, amount} }
local kicking = {}

-- Suspicion ---------------------------------------------------------------
function Security.suspicion(player)
	return suspicion[player] or 0
end

function Security.addSuspicion(player, amount, reason)
	if kicking[player] or not player.Parent then
		return
	end
	local value = (suspicion[player] or 0) + amount
	suspicion[player] = value
	player:SetAttribute("Suspicion", math.floor(value))
	local limit = Config.SuspicionKick
	if player:GetAttribute("Watched") then
		limit /= 2
	end
	if value >= limit then
		kicking[player] = true
		Moderation.suspicionKick(player, reason)
	end
end

function Security.hardProof(player, reason)
	if kicking[player] then
		return
	end
	kicking[player] = true
	Moderation.ban(player, "Hard proof: " .. reason)
end

task.spawn(function()
	while true do
		task.wait(15)
		local decay = Config.SuspicionDecayPerMinute / 4
		for player, value in suspicion do
			suspicion[player] = math.max(0, value - decay)
			if player.Parent then
				player:SetAttribute("Suspicion", math.floor(suspicion[player]))
			end
		end
	end
end)

-- Remote guard --------------------------------------------------------------
local function allow(player, remote, rate, burst)
	local perPlayer = buckets[player]
	if not perPlayer then
		perPlayer = {}
		buckets[player] = perPlayer
	end
	local now = os.clock()
	local bucket = perPlayer[remote]
	if not bucket then
		bucket = { tokens = burst, last = now }
		perPlayer[remote] = bucket
	end
	bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.last) * rate)
	bucket.last = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

-- rules = { rate = per second, burst = max at once, types = { "string", "Vector3", ... } }
function Security.on(remote, rules, handler)
	local rate = rules.rate or 2
	local burst = rules.burst or 4
	local types = rules.types or {}
	remote.OnServerEvent:Connect(function(player, ...)
		local args = table.pack(...)
		if not allow(player, remote, rate, burst) then
			Security.addSuspicion(player, 0.5, "Flooding " .. remote.Name)
			return
		end
		if args.n > #types then
			Security.addSuspicion(player, 4, "Extra data sent to " .. remote.Name)
			return
		end
		for i, expected in types do
			local value = args[i]
			if typeof(value) ~= expected then
				Security.addSuspicion(player, 4, "Bad data sent to " .. remote.Name)
				return
			end
			if expected == "number" and (value ~= value or math.abs(value) == math.huge) then
				Security.addSuspicion(player, 4, "Broken number sent to " .. remote.Name)
				return
			end
			if expected == "string" and #value > 1000 then
				Security.addSuspicion(player, 4, "Oversized text sent to " .. remote.Name)
				return
			end
		end
		handler(player, table.unpack(args, 1, args.n))
	end)
end

for _, trap in Remotes.Traps do
	trap.OnServerEvent:Connect(function(player)
		Security.hardProof(player, "fired trap remote '" .. trap.Name .. "'")
	end)
end

-- Movement ----------------------------------------------------------------
-- Call this before the server moves a player on purpose (spawning, jail, ...).
function Security.allowTeleport(player, seconds)
	local state = movement[player]
	if not state then
		state = {}
		movement[player] = state
	end
	state.pos = nil
	state.skipUntil = os.clock() + (seconds or 2)
end

local function horizontal(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function checkMovement(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		movement[player] = nil
		return
	end
	local state = movement[player]
	if not state then
		state = {}
		movement[player] = state
	end
	local now = os.clock()
	if (state.skipUntil and now < state.skipUntil) or humanoid.SeatPart or player:GetAttribute("InCar") or root.Anchored then
		state.pos, state.time, state.cframe = root.Position, now, root.CFrame
		return
	end
	if not state.pos then
		state.pos, state.time, state.cframe = root.Position, now, root.CFrame
		return
	end

	local moved = horizontal(root.Position - state.pos).Magnitude
	if moved < 0.5 then
		-- Not moving. Keep the old reference point, so if a laggy player's
		-- position arrives all at once later, it's measured over the whole pause.
		return
	end
	local elapsed = math.min(now - state.time, 3)
	local allowed = math.max(humanoid.WalkSpeed, Config.SprintSpeed) * Config.SpeedTolerance * elapsed + Config.SpeedSlack
	if moved > allowed then
		root.CFrame = state.cframe -- snap back
		root.AssemblyLinearVelocity = Vector3.zero
		if moved > allowed + Config.TeleportDistance then
			Security.addSuspicion(player, 3, ("Teleported %d studs"):format(math.floor(moved)))
		else
			Security.addSuspicion(player, 1, ("Moving too fast (%d studs in %.1fs)"):format(math.floor(moved), elapsed))
		end
		state.time = now
		return
	end
	state.pos, state.time, state.cframe = root.Position, now, root.CFrame
end

task.spawn(function()
	while true do
		task.wait(0.5)
		for _, player in Players:GetPlayers() do
			local ok, err = pcall(checkMovement, player)
			if not ok then
				warn("Movement check error: " .. tostring(err))
			end
		end
	end
end)

-- Earnings ------------------------------------------------------------------
function Security.onEarn(player, amount)
	local list = earnings[player]
	if not list then
		list = {}
		earnings[player] = list
	end
	local now = os.time()
	table.insert(list, { t = now, a = amount })
	local total = 0
	local kept = {}
	for _, entry in list do
		if now - entry.t < 3600 then
			table.insert(kept, entry)
			total += entry.a
		end
	end
	earnings[player] = kept
	if total > Config.MaxEarnPerHour and not player:GetAttribute("EarnFlagged") then
		player:SetAttribute("EarnFlagged", true)
		Moderation.flag(player, ("Earned $%d in under an hour - check their ledger"):format(total))
	end
end

function Security.cleanup(player)
	suspicion[player] = nil
	buckets[player] = nil
	movement[player] = nil
	earnings[player] = nil
	kicking[player] = nil
end

return Security
