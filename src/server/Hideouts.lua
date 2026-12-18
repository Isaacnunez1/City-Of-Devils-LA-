--[[
	Hideouts: stash houses. A few empty casitas around town have hiding places in them (loose
	floorboards, a wall vent, a ceiling panel) that Nestor rents out by the few days, no questions.
	Rent one and it's yours to keep things in, away from your home: Redline, cash (dirty or clean)
	and guns. Numbers are Config.Hideout.

	  * Only you open your spot. Anybody can try to pry one up (it takes a while and it's loud).
	    If the spot is somebody's who's in this server, they get in, it's a break-in, and the
	    renter's phone buzzes. If not, there's nothing under there but dust.
	  * Your things are only there while you're in the game (no offline anything); they never
	    go away. When the rent runs out the spot stays shut to you until you pay again.
	Saved as data.Hideouts = { [spot id] = { Until = os.time, S = { Items, Cash, Guns } } }.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Data = require(script.Parent.Data)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Machines = require(script.Parent.Machines)
local Moderation = require(script.Parent.Moderation)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Use = require(script.Parent.Use)

local Hideouts = {}

local H = Config.Hideout
local DAY = 86400
local CF, V3 = CFrame.new, Vector3.new

-- The houses: empty casitas from InfillBuilder (all the same kit house, so the spots sit in the
-- same places inside each). A house is found by where its pivot is.
local HOUSES = {
	{ Id = "FlatsW", Name = "the empty casita in the west Flats", At = V3(-276.75, 0.6, -248.7) },
	{ Id = "FlatsE", Name = "the empty casita in the east Flats", At = V3(301.75, 0.6, -311.3) },
	{ Id = "Linea", Name = "the empty casita in La Línea", At = V3(846.2, 0.6, 141.85) },
}
-- In the casita's frame: +Y up, the front door at z = -6.8, the floor's top at y = 0.85.
local SPOTS = {
	{ Key = "A", Name = "Loose floorboards", CF = CF(-4.4, 0.88, -3.4), Size = V3(2.6, 0.06, 1.8), Look = "Floor" },
	{ Key = "B", Name = "Wall vent", CF = CF(-7.12, 1.7, 0.6) * CFrame.Angles(0, math.pi / 2, 0), Size = V3(1.8, 1.1, 0.08), Look = "Vent" },
	{ Key = "C", Name = "Ceiling panel", CF = CF(1.6, 9.42, -2.6), Size = V3(2.2, 0.06, 2.2), Look = "Ceiling" },
}

local spots = {} -- [spot id] = { id, house, spot, part }
local lives = {} -- [player] = { [spot id] = trunk live }
local opened = {} -- [thief] = { [spot id] = until (os.clock) }

local function money(n)
	return "$" .. tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

local function recordsOf(player)
	local data = Data.get(player)
	if not data then
		return nil
	end
	data.Hideouts = data.Hideouts or {}
	return data.Hideouts
end

local function count(records)
	local n = 0
	for _ in records do
		n += 1
	end
	return n
end

local function daysLeft(record)
	return (record.Until - os.time()) / DAY
end

-- The trunk-like store for one of your spots (Machines.trunk): only you, or whoever pried it up.
local function liven(player, id)
	local records = recordsOf(player)
	local record = records and records[id]
	local spot = spots[id]
	if not record or not spot then
		return nil
	end
	lives[player] = lives[player] or {}
	if lives[player][id] then
		return lives[player][id]
	end
	record.S = record.S or {}
	record.S.Items, record.S.Guns, record.S.Cash = record.S.Items or {}, record.S.Guns or {}, record.S.Cash or 0
	local live = Machines.trunk(player, spot.part, { Name = spot.spot.Name, Holds = H.Holds, Trunk = true }, record.S, function(who)
		if who == player then
			return os.time() < record.Until
		end
		local mine = opened[who]
		return mine ~= nil and (mine[id] or 0) > os.clock()
	end, function(who)
		return who == player
	end)
	lives[player][id] = live
	return live
end

local function rent(player, spot)
	local records = recordsOf(player)
	if not records then
		return
	end
	local record = records[spot.id]
	if not record and count(records) >= H.Most then
		Remotes.notify(player, ("You've already got %d spots. That's all Nestor rents to one person."):format(H.Most))
		return
	end
	if record and daysLeft(record) + H.Days > H.Ahead then
		Remotes.notify(player, "It's paid up. Nestor won't take money that far ahead.")
		return
	end
	if not Inventory.payBill(player, H.Rent, "Nestor: a spot in " .. spot.house.Name) then
		Remotes.notify(player, ("Nestor wants %s. You don't have it."):format(money(H.Rent)))
		return
	end
	if record then
		record.Until = math.max(record.Until, os.time()) + H.Days * DAY
		Remotes.notify(player, ("Paid. That spot's yours %d more days."):format(H.Days))
	else
		records[spot.id] = { Until = os.time() + H.Days * DAY, S = { Items = {}, Guns = {}, Cash = 0 } }
		Remotes.notify(player, ("That spot's yours for %d days. Nobody else knows. Keep it that way."):format(H.Days))
	end
	local live = liven(player, spot.id)
	if live then
		Machines.openTrunk(player, live)
	end
end

local function check(player, spot)
	local records = recordsOf(player)
	if not records then
		return
	end
	local record = records[spot.id]
	if record and daysLeft(record) > 1 then
		local live = liven(player, spot.id)
		if live then
			Remotes.WorldSound:FireAllClients("Rummage", spot.part.Position)
			Machines.openTrunk(player, live)
		end
		return
	end
	local choices, line = {}, nil
	if record then
		local left = daysLeft(record)
		if left > 0 then
			line = ("Paid up for %s more. Nestor's number is scratched in the wood: %s holds it %d more days."):format(left >= 1 and "a day" or "a few hours", money(H.Rent), H.Days)
			table.insert(choices, { "open", "Open it" })
		else
			line = ("The rent's run out. Your things are still under there, but Nestor wants %s before you get them back."):format(money(H.Rent))
		end
		table.insert(choices, { "pay", ("Text Nestor and pay %s"):format(money(H.Rent)) })
	else
		line = ("Somebody scratched a number in the wood: Nestor. %s holds a spot for %d days, no questions."):format(money(H.Rent), H.Days)
		table.insert(choices, { "pay", ("Text Nestor and pay %s"):format(money(H.Rent)) })
	end
	table.insert(choices, { "leave", "Leave it" })
	Dialog.open(player, spot.part, spot.spot.Name, line, choices, function(key)
		if key == "pay" then
			rent(player, spot)
		elseif key == "open" then
			local live = liven(player, spot.id)
			if live then
				Machines.openTrunk(player, live)
			end
		end
	end)
end

-- Somebody spent the time prying it up: whose is it, of the people in this server?
local function pried(who, spot)
	for _, owner in Players:GetPlayers() do
		local records = owner ~= who and recordsOf(owner)
		if records and records[spot.id] then
			if Protection.isProtected(owner) then
				Remotes.notify(who, "Won't budge.")
				return
			end
			local live = liven(owner, spot.id)
			if not live then
				return
			end
			opened[who] = opened[who] or {}
			opened[who][spot.id] = os.clock() + 90
			Protection.crime(who, "broke into " .. owner.Name .. "'s stash", "BreakIn")
			Moderation.log("Hideouts", who.Name .. " pried open " .. owner.Name .. "'s stash in " .. spot.house.Name, who)
			Remotes.WorldSound:FireAllClients("TrunkOpen", spot.part.Position)
			Remotes.notify(owner, "Somebody's in your stash at " .. spot.house.Name .. ".")
			Machines.openTrunk(who, live)
			return
		end
	end
	Remotes.notify(who, "Nothing under there but dust.")
end

local LOOKS = {
	Floor = function(part)
		part.Material, part.Color = Enum.Material.WoodPlanks, Color3.fromRGB(78, 60, 44)
	end,
	Vent = function(part)
		part.Material, part.Color = Enum.Material.DiamondPlate, Color3.fromRGB(120, 118, 112)
	end,
	Ceiling = function(part)
		part.Material, part.Color = Enum.Material.Plaster, Color3.fromRGB(176, 168, 150)
	end,
}

local function build(house)
	local found
	for _, model in workspace:GetDescendants() do
		if model:IsA("Model") and model.Name == "Casita" and model:GetAttribute("Vacant") and (model:GetPivot().Position - house.At).Magnitude < 2 then
			found = model
			break
		end
	end
	if not found then
		warn("Hideouts: no casita at " .. tostring(house.At))
		return
	end
	local frame = found:GetPivot()
	local folder = Instance.new("Folder")
	folder.Name = "Stash"
	for _, spot in SPOTS do
		local id = house.Id .. "-" .. spot.Key
		local part = Instance.new("Part")
		part.Name = "StashSpot"
		part.Anchored, part.CanCollide, part.CanTouch, part.CastShadow = true, false, false, false
		part.Size = spot.Size
		part.CFrame = frame * spot.CF
		LOOKS[spot.Look](part)
		part.Parent = folder
		local entry = { id = id, house = house, spot = spot, part = part }
		spots[id] = entry

		local look = Use.prompt(part, "Check", spot.Name, 0.5, Enum.KeyCode.E)
		look.MaxActivationDistance = 7
		look.RequiresLineOfSight = false
		Use.on(look, part, function(player)
			check(player, entry)
		end)

		local pry = Use.prompt(part, "Pry it up", spot.Name, H.PryTime, Enum.KeyCode.R)
		pry.MaxActivationDistance = 7
		local began = {}
		pry.PromptButtonHoldBegan:Connect(function(who)
			began[who] = os.clock()
			while began[who] and os.clock() - began[who] < H.PryTime do
				Remotes.WorldSound:FireAllClients("Pry", part.Position)
				task.wait(1.4)
			end
		end)
		pry.PromptButtonHoldEnded:Connect(function(who)
			task.delay(0.3, function()
				began[who] = nil
			end)
		end)
		Use.on(pry, part, function(who)
			local held = began[who] and os.clock() - began[who] or 0
			local records = recordsOf(who)
			if held < H.PryTime * 0.85 or (records and records[id]) then
				return
			end
			pried(who, entry)
		end)
	end
	folder.Parent = found
end

function Hideouts.setup(player)
	local records = recordsOf(player)
	for id in records or {} do
		liven(player, id)
	end
end

function Hideouts.leaving(player)
	for _, live in lives[player] or {} do
		Machines.dropTrunk(live)
	end
	lives[player] = nil
	opened[player] = nil
end

-- For the phone or anything else: { { house name, spot name, days left } }.
function Hideouts.list(player)
	local out = {}
	for id, record in recordsOf(player) or {} do
		local spot = spots[id]
		if spot then
			table.insert(out, { spot.house.Name, spot.spot.Name, daysLeft(record) })
		end
	end
	return out
end

function Hideouts.init()
	for _, house in HOUSES do
		build(house)
	end
end

return Hideouts
