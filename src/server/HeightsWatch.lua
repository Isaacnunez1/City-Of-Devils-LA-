--[[
	HeightsWatch: Cresta Heights looks after itself (owner, 2026-12-18: "more security and cops roaming the
	streets"). Who they are is Law.Heights.

	  - Halcón Security guards: police units like the border agents (Police.post). One keeps the booth at the
	    foot of Cresta Rd, the others walk Mirador Dr, Encanto Dr and the ridge. They see, order, tase, cuff
	    and can be paid like any cop.
	  - City cops: while somebody's up there, a couple more city officers are sent up to walk it too
	    (Police.sweep), on top of whatever the rest of the city has going on.
	  - Residents call everything in: any crime anywhere in the district sends the nearest guard to look,
	    whether a guard saw it or not. (Heat counting for more up there is Config.Districts, Server.Wanted.)

	Nobody has a body while no player is near, so an empty hill costs nothing.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Law = require(ReplicatedStorage.Shared.Law)
local Looks = require(script.Parent.Looks)
local Police = require(script.Parent.Police)
local Protection = require(script.Parent.Protection)

local HeightsWatch = {}

local H = Law.Heights
local NAME = "Cresta Heights"
local V3 = Vector3.new
local FLAT = V3(1, 0, 1)
local rng = Random.new()

local district
for _, d in Hoods.DISTRICTS do
	if d.Name == NAME then
		district = d
	end
end

local templates = {} -- [i] = model to copy
local guards = {} -- [i] = unit
local cops = {} -- { unit, ... }
local quietSince

local function rootOf(player)
	local character = player.Character
	local root, humanoid = character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 and not player:GetAttribute("Inside") then
		return root
	end
	return nil
end

local function inside(p, pad)
	local b = district.Box
	return p.X > b[1] - pad and p.X < b[2] + pad and p.Z > b[3] - pad and p.Z < b[4] + pad
end

local function anybodyNear()
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and (inside(root.Position, H.Near) or ((root.Position - H.Gate[1]) * FLAT).Magnitude < H.Near) then
			return true
		end
	end
	return false
end

local function alive(unit)
	return unit and unit.person:alive() and unit.person.model.Parent ~= nil
end

-- A post nobody's looking at, away from their own people.
local function hidden(posts)
	local best, bestScore
	for _, post in posts do
		local score = rng:NextNumber(0, 40)
		for _, unit in guards do
			if alive(unit) then
				score -= math.max(0, 60 - (unit.person.root.Position - post).Magnitude) * 4
			end
		end
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root then
				score += math.min((root.Position - post).Magnitude, 150)
			end
		end
		if not bestScore or score > bestScore then
			best, bestScore = post, score
		end
	end
	return best
end

local function staff()
	local have = 0
	for i, unit in guards do
		if alive(unit) then
			have += 1
		else
			guards[i] = nil
		end
	end
	for i, who in H.Guards do
		if have >= H.Guard then
			break
		end
		if not guards[i] and templates[i] then
			local posts = who.Gate and H.Gate or district.Corners
			local unit = Police.post(hidden(posts) + V3(0, 3, 0), who, templates[i], 30 + i, posts)
			if unit then
				unit.person.model:SetAttribute("Security", "Halcón")
				guards[i] = unit
				have += 1
			end
		end
	end
	for k = #cops, 1, -1 do
		if not alive(cops[k]) or cops[k].beat ~= "post" then
			table.remove(cops, k)
		end
	end
	if #cops < H.Cop then
		local unit = Police.sweep(hidden(district.Corners) + V3(0, 3, 0), district.Corners)
		if unit then
			table.insert(cops, unit)
		end
	end
end

local function sendHome()
	for i, unit in guards do
		if alive(unit) and not unit.target and not unit.spot then
			unit.beat = nil -- Police walks them off and they're gone
			guards[i] = nil
		end
	end
	for k = #cops, 1, -1 do
		local unit = cops[k]
		if alive(unit) and not unit.target and not unit.spot then
			unit.beat = nil
			table.remove(cops, k)
		end
	end
end

local function keep()
	if anybodyNear() then
		quietSince = nil
		staff()
	else
		quietSince = quietSince or os.clock()
		if os.clock() - quietSince > 40 then
			sendHome()
		end
	end
end

-- The nearest guard (or cop up here) with nothing else to do.
local function free(position)
	local best, bestAway
	local function try(unit)
		if alive(unit) and not unit.target and not unit.spot then
			local away = ((unit.person.root.Position - position) * FLAT).Magnitude
			if away < H.Respond and (not bestAway or away < bestAway) then
				best, bestAway = unit, away
			end
		end
	end
	for _, unit in guards do
		try(unit)
	end
	for _, unit in cops do
		try(unit)
	end
	return best
end

function HeightsWatch.units() -- for tests: guards, cops
	local g = {}
	for _, unit in guards do
		if alive(unit) then
			table.insert(g, unit.person.model.Name)
		end
	end
	return g, #cops
end

function HeightsWatch.init()
	if not district then
		warn("HeightsWatch: no " .. NAME .. " in Hoods.DISTRICTS")
		return
	end
	Protection.onCrime(function(player)
		local root = rootOf(player) or player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root or not inside(root.Position, 0) then
			return
		end
		local unit = free(root.Position)
		if unit then -- somebody in one of those houses saw it and called
			unit.spot = root.Position
			unit.person.trip += 1
			unit.person:say(H.Called[rng:NextInteger(1, #H.Called)])
		end
	end)
	task.spawn(function()
		for i, who in H.Guards do
			local ok, model = pcall(Looks.npc, "Guard", who.Seed, who.Her and "her" or "him")
			if ok then
				templates[i] = model
			else
				warn("Could not make " .. who.Name .. ": " .. tostring(model))
			end
			task.wait(0.3)
		end
		while true do
			local ok, err = pcall(keep)
			if not ok then
				warn("HeightsWatch: " .. tostring(err))
			end
			task.wait(3)
		end
	end)
end

return HeightsWatch
