--[[
	Territory: who runs which block, live. Hang your shoes on a block's corner and
	stay there: after a few minutes it's yours. Everybody from another
	organization standing on the block stops the clock.

	It's yours while any of you are in this server, and a few minutes after.
	Fear and respect are saved with the organization, so the blocks that know you
	come back faster.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Remotes = require(script.Parent.Remotes)
local Corner = require(script.Parent.Corner)
local Orgs = require(script.Parent.Orgs)
local People = require(script.Parent.People)
local Protection = require(script.Parent.Protection)
local Use = require(script.Parent.Use)
local War = require(script.Parent.War)

local Territory = {}

local hoods = {} -- [name] = { name, shown, owner = org id, ownerName, alone = since, claim = { id, seconds, need, empty } }
local board = Instance.new("Folder") -- what everybody can see
board.Name = "Turf"
board.Parent = ReplicatedStorage

function Territory.owner(name) -- the organization, if it's loaded here
	local hood = hoods[name]
	return hood and hood.owner and Orgs.byId(hood.owner)
end

function Territory.ownerName(name)
	return hoods[name] and hoods[name].ownerName
end

function Territory.fear(org, name)
	return Orgs.level(org, "Hoods", name, "F")
end

function Territory.respect(org, name)
	return Orgs.level(org, "Hoods", name, "R")
end

function Territory.resentment(org, name)
	return Orgs.level(org, "Hoods", name, "X")
end

-- The street talks. fear, respect, resentment = pushes up or down.
function Territory.feel(org, name, fear, respect, resentment)
	for field, by in { F = fear, R = respect, X = resentment } do
		if by and by ~= 0 then
			Orgs.nudge(org, "Hoods", name, field, by)
		end
	end
end

local function show(hood)
	local shown = hood.shown
	shown:SetAttribute("OwnerId", hood.owner)
	shown:SetAttribute("Owner", hood.ownerName)
	local claim = hood.claim
	shown:SetAttribute("ClaimId", claim and claim.id)
	shown:SetAttribute("Claim", claim and claim.name)
	shown:SetAttribute("Progress", claim and math.clamp(claim.seconds / claim.need, 0, 1))
	shown:SetAttribute("Stopped", claim and claim.stopped or nil)
end

-- Everybody on each block, by organization.
local function census()
	local found = {}
	for _, player in Players:GetPlayers() do
		local org = Orgs.of(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if org and root and Use.alive(player) and not player:GetAttribute("Inside") then
			local name = Hoods.at(root.Position)
			found[name] = found[name] or {}
			found[name][org] = (found[name][org] or 0) + 1
		end
	end
	return found
end

Territory.watched = function() -- is the crew's lookout on this block? (Server.Lookouts)
	return false
end

local function need(hood, org)
	local known = math.max(Territory.fear(org, hood.name), Territory.respect(org, hood.name)) / 100
	local seconds = Config.ClaimSeconds * (1 - 0.4 * known)
	local holder = Territory.owner(hood.name)
	if holder then
		seconds *= 1 + 0.5 * Territory.respect(holder, hood.name) / 100
		if Territory.watched(holder, hood.name) then
			seconds *= Config.Lookouts.Hold
		end
		if War.fighting(org, holder) then
			seconds *= Config.War.ClaimSpeed
		end
	end
	return seconds
end

local function take(hood, org, player)
	local before = Territory.owner(hood.name)
	if before then
		Orgs.news(before, 1, "You lost " .. hood.name .. " to " .. Orgs.name(org) .. ".")
		Territory.feel(before, hood.name, -8, -4)
	end
	hood.owner, hood.ownerName, hood.claim, hood.alone = org.id, Orgs.name(org), nil, nil
	Territory.feel(org, hood.name, 4, 3)
	Orgs.news(org, 1, hood.name .. " is yours.")
	require(script.Parent.Radio).news(hood.name .. " has new people running it. Keep your head down over there.")
	Protection.crime(player, "took over a block")
end

-- Test hook: hand a block to the player's crew at once (pass the player: a table sent through a
-- BindableFunction arrives as a copy).
function Territory.force(name, player)
	local hood, org = hoods[name], Orgs.of(player)
	if hood and org then
		take(hood, org, player)
		show(hood)
	end
end

local function step(hood, present)
	local here = present[hood.name] or {}
	-- losing it: nobody of yours in the server for a while
	if hood.owner then
		local org = Orgs.byId(hood.owner)
		if org and #Orgs.here(org) > 0 then
			hood.alone = nil
			hood.ownerName = Orgs.name(org)
		else
			hood.alone = hood.alone or os.clock()
			if os.clock() - hood.alone > Config.TurfGraceSeconds then
				hood.owner, hood.ownerName, hood.alone = nil, nil, nil
			end
		end
	end

	local holder = Corner.holder(hood.name)
	local org = holder and Orgs.of(holder)
	local claim = hood.claim
	if claim and (not org or org.id ~= claim.id) then
		claim, hood.claim = nil, nil
	end
	if not org or org.id == hood.owner then
		hood.claim = nil
		return
	end
	local keeper = Territory.owner(hood.name)
	if keeper and War.offLimits(org, keeper) then -- a deal, or an ally
		hood.claim = nil
		if os.clock() > (hood.toldAt or 0) and here[org] then
			hood.toldAt = os.clock() + 120
			Orgs.news(org, 1, hood.name .. " is " .. Orgs.name(keeper) .. "'s. You gave your word.")
		end
		return
	end
	if not claim then
		if not here[org] then
			return
		end
		claim = { id = org.id, name = Orgs.name(org), seconds = 0, need = need(hood, org), empty = 0 }
		hood.claim = claim
		Orgs.news(org, 1, "Taking " .. hood.name .. ". Hold the block.")
		local owner = Territory.owner(hood.name)
		if owner then
			Orgs.news(owner, 1, Orgs.name(org) .. " is moving in on " .. hood.name .. "!")
			for _, player in Orgs.here(owner) do
				Remotes.Waypoint:FireClient(player, holder and Corner.spot(hood.name).Position, hood.name, 120)
			end
		end
	end
	local rivals = false
	for other in here do
		rivals = rivals or other ~= org and War.state(org, other) ~= "ally"
	end
	claim.stopped = nil
	if not here[org] then
		claim.empty += 1
		claim.seconds = math.max(claim.seconds - 1, 0)
		claim.stopped = "Nobody's holding it"
		if claim.empty > 45 then
			hood.claim = nil
			Orgs.news(org, 1, "You let go of " .. hood.name .. ".")
			hood.restAt = os.clock() + 5
		end
	elseif rivals then
		claim.stopped = "Somebody else is here"
	else
		claim.empty = 0
		claim.seconds += 1
		if not claim.half and claim.seconds >= claim.need / 2 and claim.seconds < claim.need then
			claim.half = true
			Orgs.news(org, 1, ("Halfway. %d more seconds and %s is yours."):format(math.ceil(claim.need - claim.seconds), hood.name))
		end
		if claim.seconds >= claim.need then
			take(hood, org, holder)
		end
	end
end

function Territory.init()
	for _, block in Hoods.all() do
		local shown = Instance.new("Configuration")
		shown.Name = block.name
		shown:SetAttribute("District", block.district)
		shown.Parent = board
		hoods[block.name] = { name = block.name, shown = shown }
	end
	-- your own block pays better
	Corner.worth = function(player, spot)
		local org = Orgs.of(player)
		return org and hoods[Hoods.at(spot.Position)].owner == org.id and 1 + Config.TurfBonus or 1
	end
	-- people remember who shoots who
	People.onKill(function(player, position)
		local org = Orgs.of(player)
		if org then
			Territory.feel(org, Hoods.at(position), 3, -5, 4)
		end
	end)

	task.spawn(function()
		local beats = 0
		while true do
			task.wait(1)
			beats += 1
			local present = census()
			for _, hood in hoods do
				local ok, err = pcall(step, hood, present)
				if not ok then
					warn("Territory: " .. tostring(err))
				end
				show(hood)
			end
			if beats % 60 == 0 then -- fear fades, and fear without respect turns into hate
				for name, hood in hoods do
					local org = Territory.owner(name)
					if org then
						local fear, respect = Territory.fear(org, name), Territory.respect(org, name)
						Territory.feel(org, name, fear > 0 and -0.5 or 0, 0.3, fear - respect > 30 and 1 or Territory.resentment(org, name) > 0 and -0.5 or 0)
					end
				end
			end
		end
	end)
end

return Territory
