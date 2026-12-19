--[[
	BorderWatch: border patrol agents and county sheriff's deputies down by the border (the owner, Dec 17:
	"maybe we should consider adding some sort of border patrol or sheriffs patrolling that area in
	lookout for smugglers and suspicious activity"). Who they are is Law.Border.

	They're police units like any other (Police.post): they see what city cops see, give the same
	orders, tase, cuff and take money. They just keep to their posts: agents walk the fence line,
	deputies the streets nearby. They only have bodies while a player is near.

	On top of that:
	  - standing at the fence (Law.Border.Fence) gets you told to move, then charged if they can see you
	  - going over the fence anywhere but the crossing trips the sensors: they come running
	  - a drone in the patrol lights (Server.Drones) sends them looking for whoever's flying it
	  - their trucks (Law.Border.Trucks, drawn by Client.Linewatch) see you like a police car does
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Law = require(ReplicatedStorage.Shared.Law)
local Looks = require(script.Parent.Looks)
local Police = require(script.Parent.Police)
local Protection = require(script.Parent.Protection)
local Wanted = require(script.Parent.Wanted)

local BorderWatch = {}

local B = Law.Border
local V3 = Vector3.new
local FLAT = V3(1, 0, 1)
local FENCE_Z = 500 -- W.FENCE.Z in tools/build_world.luau
local FENCE_WEST, FENCE_EAST = -925, 1820
local CROSSING = { 790, 1010, 830 } -- x from, x to, z to: the checkpoint, the walkway, the shops past it and Fausto's alley
local rng = Random.new()

-- Two stretches of border. Agents walk the fence line, deputies the street behind it.
local ZONES = {
	{ name = "West", center = V3(-300, 0, 420), reach = 560,
		agents = { V3(-770, 0.1, 486), V3(-630, 0.1, 486), V3(-490, 0.1, 486), V3(-210, 0.7, 488), V3(70, 0.7, 488), V3(300, 0.7, 488) },
		deputies = { V3(-746, 0.1, 327), V3(-606, 0.1, 327), V3(-466, 0.1, 327), V3(-326.5, 0.7, 326.5), V3(-46.5, 0.7, 326.5), V3(233.5, 0.7, 326.5) } },
	{ name = "East", center = V3(950, 0, 450), reach = 480,
		agents = { V3(700, 0.4, 490), V3(800, 0.4, 490), V3(1000, 0.4, 490), V3(1200, 0.4, 490), V3(885, 0.9, 530), V3(940, 0.9, 530) },
		deputies = { V3(649, 0.7, 369), V3(929, 0.7, 369), V3(1209, 0.7, 369), V3(789, 0.7, 229), V3(1069, 0.7, 229), V3(929, 0.7, 451) } },
}

local templates = { Agents = {}, Deputies = {} } -- [i] = model to copy
local on = {} -- [kind .. i] = unit
local quietSince = {} -- [zone] = when the last player left it
local fence = {} -- [player] = { since, warned }

local function rootOf(player)
	local character = player.Character
	local root, humanoid = character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 and not player:GetAttribute("Inside") then
		return root
	end
	return nil
end

local function playersIn(zone)
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and ((root.Position - zone.center) * FLAT).Magnitude < zone.reach then
			return true
		end
	end
	return false
end

local function alive(unit)
	return unit and unit.person:alive() and unit.person.model.Parent ~= nil
end

local function ours()
	local list = {}
	for _, unit in on do
		if alive(unit) then
			table.insert(list, unit)
		end
	end
	return list
end

local function nearest(position, reach)
	local best, bestAway
	for _, unit in ours() do
		local away = ((unit.person.root.Position - position) * FLAT).Magnitude
		if away < (reach or math.huge) and (not bestAway or away < bestAway) then
			best, bestAway = unit, away
		end
	end
	return best
end

-- Where to put a new one: a post nobody's looking at.
local function hidden(posts)
	local best, bestScore
	for _, post in posts do
		local score = rng:NextNumber(0, 40)
		for _, unit in ours() do -- not on top of one of their own
			score -= math.max(0, 60 - (unit.person.root.Position - post).Magnitude) * 4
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

local function staff(zone, group, want, base)
	local have = 0
	for key, unit in on do
		if alive(unit) and unit.zone == zone and unit.group == group then
			have += 1
		elseif not alive(unit) then
			on[key] = nil
		end
	end
	for i, who in B[group] do
		if have >= want then
			return
		end
		local key = group .. i
		if not on[key] and templates[group][i] then
			local unit = Police.post(hidden(zone[group:lower()]) + V3(0, 3, 0), who, templates[group][i], base + i, zone[group:lower()])
			if unit then
				unit.zone, unit.group = zone, group
				unit.person.model:SetAttribute("Border", group)
				on[key] = unit
				have += 1
			end
		end
	end
end

local function sendHome(zone)
	for key, unit in on do
		if unit.zone == zone and alive(unit) and not unit.target and not unit.spot then
			unit.beat = nil -- Police walks them off and they're gone
			on[key] = nil
		end
	end
end

local function keep()
	for _, zone in ZONES do
		if playersIn(zone) then
			quietSince[zone] = nil
			staff(zone, "Agents", B.Agent, 10)
			staff(zone, "Deputies", B.Deputy, 20)
		else
			quietSince[zone] = quietSince[zone] or os.clock()
			if os.clock() - quietSince[zone] > 40 then
				sendHome(zone)
			end
		end
	end
end

-- The fence ---------------------------------------------------------------------------------
local function atCrossing(p)
	return p.X > CROSSING[1] and p.X < CROSSING[2] and p.Z < CROSSING[3]
end

-- One of theirs close by with nothing in the way (they're watching the fence, not the street).
local function watched(player, p)
	if Wanted.copSees(player) then
		return true
	end
	local unit = nearest(p, 45)
	local eye = unit and unit.person.model:FindFirstChild("Head")
	return eye ~= nil and Wanted.clear(eye.Position, p + Vector3.yAxis * 1.5)
end

local function watchFence()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local p = root and root.Position
		local state = fence[player]
		if not p or player:GetAttribute("OnDuty") or player:GetAttribute("Flying") or player:GetAttribute("Cuffed") or p.X < FENCE_WEST or p.X > FENCE_EAST or atCrossing(p) or p.Z > 2000 then -- (z 2000 on: County, off the map)
			fence[player] = nil
		elseif p.Z > FENCE_Z + 1.5 then -- over it
			if not state or not state.over then
				fence[player] = { since = now, over = true }
				Protection.crime(player, "climbing the border fence", "Crossing") -- the sensors: they know somebody did, not who
				local unit = nearest(p, 600)
				if unit and not unit.target then
					unit.spot = p
					unit.person.trip += 1
				end
			elseif Wanted.level(player) == 0 and watched(player, p) then
				Wanted.add(player, "Crossing", 1, Looks.masked(player)) -- and now they've seen who
			end
		elseif p.Z > FENCE_Z - B.Fence.Near then
			if not state or state.over then
				state = { since = now }
				fence[player] = state
			end
			local stood = now - state.since
			if stood > B.Fence.Warn and not state.warned and watched(player, p) then
				state.warned = now
				local unit = nearest(p, 120)
				if unit then
					unit.person:face(p)
					unit.person:say(B.FenceWarn[rng:NextInteger(1, #B.FenceWarn)])
				end
			elseif state.warned and now - state.warned > B.Fence.Charge - B.Fence.Warn and not state.charged and not Protection.isProtected(player) and watched(player, p) then
				state.charged = true
				Protection.crime(player, "hanging around the border fence", "Fence")
				Wanted.add(player, "Fence", 1, Looks.masked(player)) -- they saw it even if Police's eyes didn't
				local unit = nearest(p, 120)
				if unit and not unit.target then
					unit.target, unit.spot = player, nil -- come over and deal with it
					unit.person.trip += 1
				end
			end
		elseif state and p.Z < FENCE_Z - B.Fence.Near - 8 then
			fence[player] = nil -- walked away
		end
	end
end

-- The trucks --------------------------------------------------------------------------------
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
local function truckSees(player, root, character)
	local head = character and character:FindFirstChild("Head")
	if not head then
		return false
	end
	local city = workspace:FindFirstChild("City")
	local t = workspace:GetServerTimeNow()
	local reach = B.Sees * ((Lighting.ClockTime > 19 or Lighting.ClockTime < 5.8) and 0.67 or 1)
	for i in B.Trucks do
		local x, z = Law.truckAt(i, t)
		if math.abs(head.Position.X - x) < reach and math.abs(head.Position.Z - z) < reach then
			local y = 1
			if city then
				params.FilterDescendantsInstances = { city }
				local hit = workspace:Raycast(V3(x, 30, z), V3(0, -60, 0), params)
				y = hit and hit.Position.Y or y
			end
			local eye = V3(x, y + 4.5, z)
			if (eye - head.Position).Magnitude < reach and Wanted.clear(eye, head.Position) then
				return true
			end
		end
	end
	return false
end

function BorderWatch.units() -- for tests
	return ours()
end

function BorderWatch.init()
	local cars = Police.carSees
	Police.carSees = function(player, root, character, who)
		return cars(player, root, character, who) or truckSees(player, root, character)
	end
	Protection.onCrime(function(player, kind)
		if kind ~= "Smuggling" or not player:GetAttribute("Flying") then -- a drone in the lights (the checkpoint has its own agents)
			return
		end
		local root = rootOf(player) or player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		local unit = nearest(root.Position, 700)
		if unit and not unit.target then
			unit.spot = root.Position
			unit.person.trip += 1
			unit.person:say(B.Drone[rng:NextInteger(1, #B.Drone)])
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		fence[player] = nil
	end)
	task.spawn(function()
		for _, group in { "Agents", "Deputies" } do
			for i, who in B[group] do
				local ok, model = pcall(Looks.npc, group == "Agents" and "Agent" or "Deputy", who.Seed, who.Her and "her" or "him")
				if ok then
					templates[group][i] = model
				else
					warn("Could not make " .. who.Name .. ": " .. tostring(model))
				end
				task.wait(0.3)
			end
		end
		while true do
			local ok, err = pcall(keep)
			if not ok then
				warn("BorderWatch: " .. tostring(err))
			end
			for _ = 1, 6 do
				task.wait(0.5)
				ok, err = pcall(watchFence)
				if not ok then
					warn("BorderWatch fence: " .. tostring(err))
				end
			end
		end
	end)
end

return BorderWatch
