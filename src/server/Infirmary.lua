--[[
	Infirmary: sick call inside County, and the transfer out to County General (County.Infirmary).
	- The counter (part SickCall in JailBuilder J.infirmary): Nurse Paz (County.Staff, Post Nurse)
	  patches you up if you're under Hurt of your health. Under Bad, or limping from a blade, she
	  writes you out. Going down anywhere inside does too (Down.jailed), instead of dying.
	- The transfer: a dark van ride (Booked), then County General's ambulance bay (tag ERWake) in the
	  city, cuffed (character Act), player attribute Transfer, a deputy at the curtain. Your crew is
	  told where you are. Leash studs while he watches = tackled (time added, the hole on the way
	  back); Gone studs while he's on his break, down or dead = out (Jail.escape, here). After Stay,
	  patched up and the van back to your cell.
	- Jail.excused covers the trip, so the count and the front door leave you alone.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local County = require(ReplicatedStorage.Shared.County)
local Dialog = require(script.Parent.Dialog)
local Down = require(script.Parent.Down)
local Jail = require(script.Parent.Jail)
local Looks = require(script.Parent.Looks)
local Moderation = require(script.Parent.Moderation)
local Objects = require(script.Parent.Objects)
local Orgs = require(script.Parent.Orgs)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Remotes = require(script.Parent.Remotes)
local Use = require(script.Parent.Use)

local I = County.Infirmary
local L = I.Lines

local Infirmary = {}

local rng = Random.new()
local trips = {} -- [player] = { bed = CFrame, deputy = person, away = bool, left = seconds, breakAt, caught }
local lastCall = {} -- [player] = os.clock() of their last sick call
local deputyLook -- the template, made once

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function humanoidOf(player)
	return player.Character and player.Character:FindFirstChildOfClass("Humanoid")
end

local function limping(player)
	local character = player.Character
	local untilAt = character and character:GetAttribute("LimpUntil")
	return untilAt ~= nil and untilAt > workspace:GetServerTimeNow()
end

local function share(player)
	local humanoid = humanoidOf(player)
	return humanoid and humanoid.Health / math.max(humanoid.MaxHealth, 1) or 1
end

local function cuff(player, on)
	local character = player.Character
	if character then
		character:SetAttribute("Act", on and "Cuffed" or nil)
	end
end

-- The trip ---------------------------------------------------------------------------------------------
local function endTrip(player, linger) -- linger = seconds the deputy stays (he just took you down)
	local trip = trips[player]
	if not trip then
		return nil
	end
	trips[player] = nil
	player:SetAttribute("Transfer", nil)
	cuff(player, false)
	local deputy = trip.deputy
	if deputy then
		task.delay(linger or 0, function()
			if deputy.model.Parent then
				deputy:remove()
			end
		end)
	end
	return trip
end

local function walk(person, goal, speed) -- (Person:go waits till they get there)
	task.spawn(function()
		if person:alive() then
			person:go(goal, speed)
		end
	end)
end

local function heard(player) -- the crew finds out where you are
	for _, p in Players:GetPlayers() do
		if p ~= player and not Jail.inside(p) and Orgs.same(player, p) then
			Phone.text(p, "County", L.Heard:format(player.DisplayName))
		end
	end
end

local function backInside(player, hole)
	player:SetAttribute("Booked", true)
	Remotes.notify(player, hole and L.Caught or L.Patched)
	task.wait(I.Ride)
	if not player.Parent or not Jail.inside(player) then
		player:SetAttribute("Booked", nil)
		return
	end
	local humanoid = humanoidOf(player)
	if humanoid and not hole then
		humanoid.Health = humanoid.MaxHealth
	end
	Jail.toCell(player)
	task.wait(0.5)
	player:SetAttribute("Booked", nil)
	if hole and Jail.toHole then
		Jail.toHole(player, "Escape")
	end
end

local function transfer(player, carried)
	local wake = CollectionService:GetTagged("ERWake")[1]
	if trips[player] or not wake or not Jail.inside(player) or player:GetAttribute("InHole") then
		return false
	end
	local trip = { left = I.Stay, breakAt = I.Stay - rng:NextNumber(I.Break[1], I.Break[2]) }
	trips[player] = trip
	player:SetAttribute("Transfer", true)
	Jail.quit(player)
	Dialog.close(player)
	Moderation.log("Jail", "Taken to County General", player)
	player:SetAttribute("Booked", true)
	Remotes.notify(player, carried and L.Carried or L.Ride)
	task.wait(I.Ride)
	if trips[player] ~= trip or not player.Parent or not Jail.inside(player) then
		endTrip(player)
		player:SetAttribute("Booked", nil)
		return true
	end
	trip.bed = wake.CFrame * CFrame.new(-4, 0, 0)
	Jail.move(player, trip.bed + Vector3.new(0, 3, 0))
	local humanoid = humanoidOf(player)
	if humanoid then
		humanoid.Health = math.max(humanoid.Health, humanoid.MaxHealth * 0.5)
	end
	task.wait(0.4)
	player:SetAttribute("Booked", nil)
	cuff(player, true)
	Remotes.notify(player, L.There)
	heard(player)
	-- the deputy, at the curtain
	if not deputyLook then
		local ok, model = pcall(Looks.npc, "Deputy", I.Seed, "him")
		deputyLook = ok and model or nil
	end
	if deputyLook and trips[player] == trip then
		local post = (trip.bed * CFrame.new(3, 0, -2)).Position
		local deputy = People.make(post, deputyLook)
		deputy.brave = true
		trip.deputy, trip.post = deputy, post
		deputy:face(trip.bed.Position)
		task.delay(1.5, function()
			if deputy:alive() then
				deputy:say(pick(L.Watch))
			end
		end)
	end
	return true
end

-- Every quarter second, for everybody out on a trip.
local function watch(player, trip, dt)
	local root = rootOf(player)
	if not root or not trip.bed then
		return
	end
	trip.left -= dt
	local deputy = trip.deputy
	local standing = deputy and deputy:alive() and not deputy.humanoid.PlatformStand
	-- his break
	if standing and not trip.away and not trip.wasAway and trip.left <= trip.breakAt then
		trip.away, trip.wasAway = true, true
		trip.backAt = trip.left - I.Away
		Remotes.notify(player, L.Break)
		walk(deputy, trip.bed.Position + (trip.bed.LookVector * -26), 6)
	elseif trip.away and trip.left <= trip.backAt then
		trip.away = false
		if standing then
			Remotes.notify(player, L.Back)
			walk(deputy, trip.post, 8)
			task.delay(4, function()
				if deputy:alive() then
					deputy:face(trip.bed.Position)
				end
			end)
		end
	end
	local far = Vector3.new(root.Position.X - trip.bed.X, 0, root.Position.Z - trip.bed.Z).Magnitude
	local watching = standing and not trip.away
	if watching and far > I.Leash then
		-- tackled
		endTrip(player, 4)
		walk(deputy, root.Position, 16)
		deputy:say(pick(L.Grab))
		Jail.knock(player, -I.Adds)
		Moderation.log("Jail", "Ran from the deputy at County General", player)
		task.spawn(backInside, player, true)
	elseif not watching and far > I.Gone then
		endTrip(player)
		Jail.escape(player, "Gone from County General.", L.Escaped, true)
	elseif trip.left <= 0 then
		endTrip(player)
		task.spawn(backInside, player, false)
	end
end

-- Sick call --------------------------------------------------------------------------------------------
local function sickCall(player, counter)
	local jail = Jail.inside(player)
	if not jail or trips[player] or player:GetAttribute("InHole") then
		return
	end
	local say = Jail.speaker("Paz", player)
	if Jail.locked and Jail.locked() then
		say(L.Closed)
		return
	end
	if lastCall[player] and os.clock() - lastCall[player] < I.Again then
		say(L.Again)
		return
	end
	local health = share(player)
	if health < I.Bad or limping(player) then
		lastCall[player] = os.clock()
		say(L.Send)
		task.wait(2.5)
		if Jail.inside(player) then
			transfer(player, false)
		end
		return
	elseif health >= I.Hurt then
		say(L.Fine)
		return
	end
	lastCall[player] = os.clock()
	say(L.Patch)
	task.wait(I.Treat)
	local root = rootOf(player)
	if not root or (root.Position - counter.Position).Magnitude > 9 or not Jail.inside(player) then
		Remotes.notify(player, L.Walked)
		return
	end
	local humanoid = humanoidOf(player)
	if humanoid then
		humanoid.Health = humanoid.MaxHealth
	end
	say(L.Done)
end

-- test hooks
Infirmary.send = function(player, carried)
	task.spawn(transfer, player, carried)
end
Infirmary.sick = function(player)
	local place = workspace.City:FindFirstChild("Jail")
	local counter = place and place:FindFirstChild("SickCall", true)
	if counter then
		task.spawn(sickCall, player, counter)
	end
end
Infirmary.breakNow = function(player) -- the deputy's break starts now
	local trip = trips[player]
	if trip then
		trip.breakAt = trip.left
	end
end
function Infirmary.state(player)
	local trip = trips[player]
	return trip and { left = math.floor(trip.left), away = trip.away == true, deputy = trip.deputy ~= nil and trip.deputy:alive() } or nil
end

function Infirmary.init()
	local excused = Jail.excused
	Jail.excused = function(player)
		return trips[player] ~= nil or (excused ~= nil and excused(player))
	end
	local released = Jail.onRelease
	Jail.onRelease = function(player, jail)
		endTrip(player)
		if released then
			released(player, jail)
		end
	end
	Down.jailed = function(player) -- down inside: carried out, not dead
		local humanoid = humanoidOf(player)
		if trips[player] or player:GetAttribute("Booked") or player:GetAttribute("InHole") or not humanoid or not Jail.inside(player) then
			return false
		end
		humanoid.Health = math.max(humanoid.MaxHealth * 0.12, 1)
		task.spawn(transfer, player, true)
		return true
	end
	task.spawn(function()
		local place = workspace:WaitForChild("City"):WaitForChild("Jail", 30)
		local counter = place and place:FindFirstChild("SickCall", true)
		if counter then
			local prompt = Use.prompt(counter, "Sick call", "Infirmary")
			prompt.MaxActivationDistance = 6
			Use.on(prompt, counter, function(player)
				task.spawn(sickCall, player, counter)
			end)
		end
		for _ = 1, 60 do -- (Jail reads its spots as it starts)
			if #Jail.spotsOf("SickBed") > 0 then
				break
			end
			task.wait(0.5)
		end
		for _, cf in Jail.spotsOf("SickBed") do
			Objects.seat({ pos = (cf * CFrame.new(0, 0, 1.6)).Position, seat = cf.Position, look = cf.LookVector }, place)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		endTrip(player)
		lastCall[player] = nil
	end)
	task.spawn(function()
		while true do
			local dt = task.wait(0.25)
			for player, trip in trips do
				if not player.Parent or not Jail.inside(player) then
					endTrip(player)
				elseif not player:GetAttribute("Booked") then
					local ok, err = pcall(watch, player, trip, dt)
					if not ok then
						warn("Infirmary: " .. tostring(err))
					end
				end
			end
		end
	end)
	-- a respawn (shot dead at the hospital) ends it: Death.held puts them back in their cell
	Players.PlayerAdded:Connect(function(player)
		player.CharacterRemoving:Connect(function()
			if trips[player] and trips[player].bed then
				endTrip(player)
			end
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterRemoving:Connect(function()
			if trips[player] and trips[player].bed then
				endTrip(player)
			end
		end)
	end
end

return Infirmary
