--[[
	Shower time in County (County.Shower is the data; the room is JailBuilder J.showers, off the yard).
	Everybody goes at once: they change into shorts and a tank top by the door, take a head each, wash,
	and change back when the hour's over. Server.Jail's live() hands each inmate over with Jail.wash(one).
	You do the same with E at any head. Player attribute Showering = in the shorts (Server.Looks).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local County = require(ReplicatedStorage.Shared.County)
local Jail = require(script.Parent.Jail)
local Looks = require(script.Parent.Looks)
local Remotes = require(script.Parent.Remotes)
local Use = require(script.Parent.Use)

local S = County.Shower

local Showers = {}

local rng = Random.new()
local heads = {} -- [n] = { part, spot = where you stand, facing the wall, user = who's under it }
local door = nil -- where the towels are
local using = {} -- [player] = true

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function on()
	return Jail.now() == "Showers"
end

local function water(h, yes)
	local hole = h.part:FindFirstChild("Hole")
	if hole then
		hole.Spray.Enabled, hole.Steam.Enabled = yes, yes
	end
end

local function free()
	local list = {}
	for _, h in heads do
		if not h.user then
			table.insert(list, h)
		end
	end
	return #list > 0 and pick(list) or nil
end

-- One inmate's shower. Returns when the hour's over, or somebody pulls them into something.
Jail.wash = function(one)
	local person = one.person
	local model = person.model
	local function still()
		return on() and person:alive() and not one.borrowed
	end
	if one.washed then -- done, waiting by the benches for the rest
		person:go(door.Position + Vector3.new(rng:NextNumber(-1.5, 3), 0, rng:NextNumber(-9, 9)), 5)
		local stay = os.clock() + rng:NextNumber(5, 9)
		while still() and os.clock() < stay do
			task.wait(0.5)
		end
	else
		person:go(door.Position + Vector3.new(0, 0, rng:NextNumber(-3, 3)), 9)
		local h = still() and free()
		if h then
			h.user = one
			if not one.wet then
				one.wet = true
				Looks.dress(model, S.Wear)
			end
			person:go(h.spot.Position, 6)
			if still() and (person.root.Position - h.spot.Position).Magnitude < 6 then
				person:face((h.spot * CFrame.new(0, 0, -6)).Position)
				water(h, true)
				model:SetAttribute("Act", "Wash")
				local stop = os.clock() + rng:NextNumber(24, 40)
				while still() and os.clock() < stop do
					task.wait(0.5)
				end
				if model:GetAttribute("Act") == "Wash" then
					model:SetAttribute("Act", nil)
				end
				water(h, false)
				one.washed = true
			end
			h.user = nil
		end
		task.wait(0.5)
	end
end

local function dry(player) -- back in the orange
	if player:GetAttribute("Showering") then
		player:SetAttribute("Showering", nil)
		if player.Parent then
			Looks.change(player)
		end
	end
end

local function wash(player, h)
	if not Jail.inside(player) or using[player] then
		return
	end
	if not on() then
		Remotes.notify(player, S.Lines.Dry)
		return
	elseif h.user then
		return
	end
	using[player], h.user = true, player
	local character = player.Character
	local root = character.HumanoidRootPart
	character:SetAttribute("Fists", nil)
	if not player:GetAttribute("Showering") then
		player:SetAttribute("Showering", true)
		Looks.change(player)
	end
	character:PivotTo(CFrame.lookAlong(Vector3.new(h.spot.X, root.Position.Y, h.spot.Z), h.spot.LookVector))
	character:SetAttribute("Act", "Wash")
	water(h, true)
	local stop = os.clock() + S.Seconds
	while os.clock() < stop and player.Character == character and root.Parent and ((root.Position - h.spot.Position) * Vector3.new(1, 0, 1)).Magnitude < 2.5
		and not player:GetAttribute("Downed") and not player:GetAttribute("KnockedOut") do
		task.wait(0.25)
	end
	water(h, false)
	if character:GetAttribute("Act") == "Wash" then
		character:SetAttribute("Act", nil)
	end
	if os.clock() >= stop then
		Remotes.notify(player, S.Lines.Clean)
	end
	using[player], h.user = nil, nil
end

local function chat() -- over the noise of the water
	local list = {}
	for _, h in heads do
		if type(h.user) == "table" and h.user.person:alive() and h.user.person.model:GetAttribute("Act") == "Wash" then
			table.insert(list, h.user)
		end
	end
	if #list < 2 then
		return
	end
	local a = pick(list)
	local b, far = nil, 12
	for _, one in list do
		local d = (one.person.root.Position - a.person.root.Position).Magnitude
		if one ~= a and d < far then
			b, far = one, d
		end
	end
	if b then
		for i, text in pick(S.Lines.Talk) do
			(i % 2 == 1 and a or b).person:say(text)
			task.wait(1.6 + #text * 0.035)
		end
	end
end

function Showers.state()
	local n = { heads = #heads, under = 0, on = 0, changed = 0 }
	for _, h in heads do
		n.under += h.user and 1 or 0
		n.on += h.part.Hole.Spray.Enabled and 1 or 0
	end
	for _, one in Jail.crowd do
		n.changed += one.wet and 1 or 0
	end
	return n
end

function Showers.init()
	local jail = workspace.City:WaitForChild("Jail", 10)
	local room = jail and jail:FindFirstChild("Showers")
	if not room then
		return
	end
	local spots = {}
	for _, s in jail.Spots:GetChildren() do
		if s.Name == "Shower" then
			spots[s:GetAttribute("N")] = s.CFrame
		elseif s.Name == "Towels" then
			door = s.CFrame
		end
	end
	for _, part in room:GetChildren() do
		local n = part.Name == "ShowerHead" and part:GetAttribute("N")
		if n and spots[n] then
			local h = { part = part, spot = spots[n] }
			heads[n] = h
			local at = Instance.new("Attachment")
			at.Position = part.CFrame:PointToObjectSpace(h.spot.Position + h.spot.LookVector * 1.2 + Vector3.yAxis * 4)
			at.Parent = part
			local prompt = Use.prompt(part, "Shower", "")
			prompt.MaxActivationDistance = 5
			prompt.Parent = at
			Use.on(prompt, part, function(player)
				wash(player, h)
			end)
		end
	end
	local before = Jail.onPhase
	Jail.onPhase = function(now, was)
		if before then
			task.spawn(before, now, was)
		end
		if was == "Showers" then
			for _, player in Players:GetPlayers() do
				task.spawn(dry, player)
			end
			for _, one in Jail.crowd do -- a few at a time: changing everybody at once would stutter
				one.washed = nil
				if one.wet then
					one.wet = nil
					if one.person:alive() then
						task.delay(rng:NextNumber(0, 5), Looks.dress, one.person.model)
					end
				end
			end
		end
	end
	local release = Jail.onRelease
	Jail.onRelease = function(player, ...)
		player:SetAttribute("Showering", nil)
		if release then
			return release(player, ...)
		end
	end
	task.spawn(function()
		local talk = 0
		while true do
			task.wait(1.2)
			if on() then
				for _, h in heads do
					if h.user and h.part.Hole.Spray.Enabled and rng:NextNumber() < 0.2 then
						Remotes.WorldSound:FireAllClients("Pour", h.spot.Position)
					end
				end
				if os.clock() > talk then
					talk = os.clock() + rng:NextNumber(6, 11)
					task.spawn(chat)
				end
				for _, player in Players:GetPlayers() do -- walked out: dressed again
					local root = player:GetAttribute("Showering") and not using[player] and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					if root and root.Position.X < 49 then
						task.spawn(dry, player)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		using[player] = nil
	end)
end

return Showers
