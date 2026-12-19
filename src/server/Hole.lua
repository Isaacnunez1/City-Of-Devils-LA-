--[[
	Hole: the discipline row behind the cell block (County.Hole is the data, JailBuilder J.hole the
	place, spots Hole one per box).
	- Jail.toHole(player, why) (why = Blade, Fight, Riot, Escape or Refuse): a CO says "cuff up", they strip you
	  (a smuggled phone is gone), and you're in a box with a steel door. Saved as jail.Hole
	  = { Left, Why, Box }, so leaving the game doesn't get you out of it.
	- While you're in it, the box is your cell: Jail.holeAt tells Server.Jail where you are, so the
	  count finds you there and anything that puts you "in your cell" puts you there. No rent man,
	  no faces from outside, no hit can reach you. Player attribute InHole = seconds left.
	- A tray through the slot at every chow, a voice through the vent now and then.
	- When it's done: back to your house, and a little respect for doing it quiet.
	- A knockout a CO sees (Brawl.onKnock) sends you; Server.Hustle sends you for a blade, and
	  Server.Trouble for being in a riot.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local County = require(ReplicatedStorage.Shared.County)
local Brawl = require(script.Parent.Brawl)
local Dialog = require(script.Parent.Dialog)
local Jail = require(script.Parent.Jail)
local Moderation = require(script.Parent.Moderation)
local Needs = require(script.Parent.Needs)
local Remotes = require(script.Parent.Remotes)

local H = County.Hole
local L = H.Lines

local Hole = {}

local rng = Random.new()
local voiceAt = {} -- [player] = os.clock() of the next voice through the vent
local going = {} -- [player] = on the way there: nobody puts them in the box early
Hole.inmates = {} -- [box] = the inmate in it (Server.Rules)

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function long(seconds)
	local minutes = math.max(math.ceil(seconds / 60), 1)
	return minutes == 1 and "a minute" or minutes .. " minutes"
end

local function holeOf(player)
	local jail = Jail.inside(player)
	return jail and jail.Hole, jail
end

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

-- The box they're in (a free one the first time it's asked).
local function boxOf(player)
	local h = holeOf(player)
	local list = Jail.spotsOf("Hole")
	if not h or #list == 0 then
		return nil
	end
	if not h.Box or not list[h.Box] then
		local taken = {}
		for _, other in Players:GetPlayers() do
			local oh = other ~= player and holeOf(other)
			if oh and oh.Box then
				taken[oh.Box] = true
			end
		end
		local free = {}
		for i in list do
			if not taken[i] and not Hole.inmates[i] then
				table.insert(free, i)
			end
		end
		h.Box = #free > 0 and pick(free) or rng:NextInteger(1, #list)
	end
	return list[h.Box]
end

local function send(player, why)
	local jail = Jail.inside(player)
	if not jail or jail.Hole or #Jail.spotsOf("Hole") == 0 or player:GetAttribute("Downed") then
		return false
	end
	local seconds = H.Time[why] or H.Time.Fight
	jail.Hole = { Left = seconds, Why = why }
	going[player] = true
	Jail.quit(player)
	Dialog.close(player)
	local character = player.Character
	local root = rootOf(player)
	local guard = root and Jail.nearestGuard(root.Position)
	if guard then
		guard.person:go(root.Position + (guard.person.root.Position - root.Position).Unit * 3, 10)
		guard.person:face(root.Position)
		guard.person:say(pick(L.Cuff))
	end
	Remotes.notify(player, L.Sent[why]:format(long(seconds)))
	if jail.Phone then -- the strip search
		jail.Phone = nil
		task.delay(1.5, Remotes.notify, player, L.Phone)
	end
	player:SetAttribute("InHole", seconds)
	player:SetAttribute("NoPhone", true)
	Moderation.log("Jail", "To the hole: " .. why, player)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Sit = false
	end
	if character then
		character:SetAttribute("Act", "Cuffed")
	end
	if guard and Hole.walk then -- (Server.Rules) by the arm, toward the back
		task.wait(1)
		Hole.walk(guard, player, Jail.spotsOf("HoleGate")[1], H.Walk)
	else
		task.wait(2.5)
	end
	going[player] = nil
	if character and character.Parent then
		character:SetAttribute("Act", nil)
	end
	if player.Parent and holeOf(player) then
		player:SetAttribute("Booked", true)
		task.wait(0.6)
		Jail.toCell(player) -- (Jail.holeAt: that's the box now)
		task.wait(0.3)
		player:SetAttribute("Booked", nil)
		voiceAt[player] = os.clock() + rng:NextNumber(H.Voice[1], H.Voice[2]) * 0.5
	end
	return true
end

local function finish(player)
	local h, jail = holeOf(player)
	if not h then
		return
	end
	jail.Hole = nil
	player:SetAttribute("InHole", nil)
	player:SetAttribute("NoPhone", not jail.Phone or nil)
	voiceAt[player] = nil
	Remotes.notify(player, L.Out)
	Jail.respect(player, H.Respect, "did your time in the box")
	Jail.toCell(player)
end

local function tick()
	for _, player in Players:GetPlayers() do
		local h = holeOf(player)
		if not h then
			if player:GetAttribute("InHole") then
				player:SetAttribute("InHole", nil)
			end
			continue
		end
		if player:GetAttribute("Booked") or player:GetAttribute("Downed") or player:GetAttribute("Escorted") or going[player] then
			continue
		end
		h.Left -= 1
		if h.Left <= 0 then
			finish(player)
			continue
		end
		player:SetAttribute("InHole", math.ceil(h.Left))
		player:SetAttribute("NoPhone", true)
		local root, box = rootOf(player), boxOf(player)
		if root and box then
			local flat = Vector3.new(root.Position.X - box.X, 0, root.Position.Z - box.Z)
			if flat.Magnitude > H.Leash or math.abs(root.Position.Y - box.Y) > 8 then
				Jail.toCell(player) -- nobody walks out of the box
			end
		end
		if os.clock() > (voiceAt[player] or 0) then
			if voiceAt[player] then
				Remotes.notify(player, pick(L.Vent))
			end
			voiceAt[player] = os.clock() + rng:NextNumber(H.Voice[1], H.Voice[2])
		end
	end
end

Hole.send = send -- (player, why), also a test hook
Hole.finish = finish -- (player), test hook: done now
function Hole.state(player) -- test hook
	local h = holeOf(player)
	return h and { Left = h.Left, Why = h.Why, Box = h.Box } or nil
end

function Hole.init()
	Jail.holeAt = boxOf
	Jail.toHole = function(player, why)
		task.spawn(send, player, why)
	end
	local prior = Jail.onPhase
	Jail.onPhase = function(now, was)
		if prior then
			prior(now, was)
		end
		if now ~= "Chow" then
			return
		end
		for _, player in Players:GetPlayers() do
			local box = holeOf(player) and boxOf(player)
			if box then -- a tray through the slot
				Needs.feed(player, County.Chow.Food, County.Chow.Water)
				Remotes.WorldSound:FireAllClients("HitMetal", (box * CFrame.new(0, 3.5, -4.5)).Position)
				Remotes.notify(player, pick(L.Tray))
			end
		end
	end
	local before = Jail.onRelease
	Jail.onRelease = function(player, jail)
		if before then
			before(player, jail)
		end
		if jail.Hole then -- out the box and through the block on the way to the property window
			jail.Hole = nil
			player:SetAttribute("InHole", nil)
			voiceAt[player] = nil
			task.delay(0.3, Jail.toCell, player)
		end
	end
	local knocked = Brawl.onKnock
	Brawl.onKnock = function(fromModel, model)
		if knocked then
			knocked(fromModel, model)
		end
		local player = Players:GetPlayerFromCharacter(fromModel)
		if player and Jail.inside(player) and not model:GetAttribute("Duel") and not holeOf(player) and Jail.watching(player) then -- (a fight for the top seat is between them)
			task.delay(2.5, function() -- a CO saw it
				if player.Parent and Jail.inside(player) then
					send(player, "Fight")
				end
			end)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		voiceAt[player], going[player] = nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			tick()
		end
	end)
end

return Hole
