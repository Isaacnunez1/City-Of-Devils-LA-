--[[
	Main: starts every server system in order and handles players joining
	and leaving. Each system lives in its own module next to this script.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local Data = require(script.Parent.Data)
local Moderation = require(script.Parent.Moderation)
local Security = require(script.Parent.Security)
local Inventory = require(script.Parent.Inventory)
local Combat = require(script.Parent.Combat)
local Death = require(script.Parent.Death)
local Feedback = require(script.Parent.Feedback)
local Admin = require(script.Parent.Admin)
local World = require(script.Parent.World)
local Weather = require(script.Parent.Weather)
local Phone = require(script.Parent.Phone)
local Machines = require(script.Parent.Machines)
local Property = require(script.Parent.Property)
local Supplier = require(script.Parent.Supplier)
local People = require(script.Parent.People)
local Orders = require(script.Parent.Orders)
local Corner = require(script.Parent.Corner)
local Orgs = require(script.Parent.Orgs)
local Dialog = require(script.Parent.Dialog)
local War = require(script.Parent.War)
local Territory = require(script.Parent.Territory)
local Reputation = require(script.Parent.Reputation)
local Shops = require(script.Parent.Shops)
local Fronts = require(script.Parent.Fronts)
local Broker = require(script.Parent.Broker)
local Street = require(script.Parent.Street)
local Residents = require(script.Parent.Residents)
local Strollers = require(script.Parent.Strollers)
local Stores = require(script.Parent.Stores)
local Counter = require(script.Parent.Counter)
local Mirror = require(script.Parent.Mirror)
local Trade = require(script.Parent.Trade)
local Objects = require(script.Parent.Objects)
local Happenings = require(script.Parent.Happenings)
local Preferences = require(script.Parent.Preferences)
local Wanted = require(script.Parent.Wanted)
local Police = require(script.Parent.Police)
local Jail = require(script.Parent.Jail)
local Badge = require(script.Parent.Badge)
local Suspicion = require(script.Parent.Suspicion)
local Raids = require(script.Parent.Raids)
local Holdup = require(script.Parent.Holdup)
local Brawl = require(script.Parent.Brawl)
local Cars = require(script.Parent.Cars)
local Theft = require(script.Parent.Theft)
local Traffic = require(script.Parent.Traffic)
local Patrol = require(script.Parent.Patrol)
local Needs = require(script.Parent.Needs)
local Deliveries = require(script.Parent.Deliveries)
local Hideouts = require(script.Parent.Hideouts)
local Drones = require(script.Parent.Drones)
local Wild = require(script.Parent.Wild)
local Races = require(script.Parent.Races)
local Jobs = require(script.Parent.Jobs)
local Marks = require(script.Parent.Marks)
local Heists = require(script.Parent.Heists)
local Down = require(script.Parent.Down)
local GunRun = require(script.Parent.GunRun)
local Gigs = require(script.Parent.Gigs)
local Tips = require(script.Parent.Tips)
local Primer = require(script.Parent.Primer)
local Atlas = require(script.Parent.Atlas)
local Crossing = require(script.Parent.Crossing)
local BorderWatch = require(script.Parent.BorderWatch)
local HeightsWatch = require(script.Parent.HeightsWatch)
local Checkpoint = require(script.Parent.Checkpoint)
local Fausto = require(script.Parent.Fausto)
local Haul = require(script.Parent.Haul)
local Crates = require(script.Parent.Crates)
local Dock = require(script.Parent.Dock)
local Events = require(script.Parent.Events)
local TruckRun = require(script.Parent.TruckRun)
local ShipRun = require(script.Parent.ShipRun)
local Doors = require(script.Parent.Doors)

-- The server decides when you spawn (after your save has loaded).
Players.CharacterAutoLoads = false

Inventory.setEarnHook(Security.onEarn)
Inventory.setCutHook(Orgs.takeCut)
Death.onDeath(function(player, position)
	Orgs.tell(player, player.DisplayName .. " got dropped.", position, player.DisplayName .. "'s body", Config.BodySeconds)
end)
Death.onDeath(Reputation.onDeath)
Death.onDeath(War.onDeath)
Death.onDeath(Haul.onDeath) -- the drum stands where you fell
Combat.init()
Death.init()
Feedback.init()
Admin.init()
Phone.init()
World.init()
Weather.init()
Machines.init()
Property.init()
Supplier.init()
People.init()
Orders.init()
Corner.init()
Orgs.init()
Dialog.init()
Territory.init()
Reputation.init()
War.init()
Street.init()
require(script.Parent.Lookouts).init() -- after Territory: it watches the blocks crews hold
Shops.init()
Fronts.init()
Broker.init()
Stores.init()
Counter.init()
Mirror.init()
Trade.init()
Residents.init()
require(script.Parent.Clients).init() -- Beto's clients are residents
Strollers.init()
Objects.init()
Happenings.init()
Preferences.init()
Wanted.init()
Police.init()
Jail.init()
require(script.Parent.Yard).init() -- after the jail: it borrows its inmates
require(script.Parent.Muscle).init() -- working out, here and anywhere
require(script.Parent.Rec).init() -- the yard: what the inmates do out there
require(script.Parent.Tables).init() -- after the jail too
require(script.Parent.Daily).init() -- the free hours: their tables, the sacks, the phones, and the noise
require(script.Parent.Inside).init() -- after the jail: its chow stools
require(script.Parent.Hustle).init() -- after Inside: it wraps Jail.onRelease
require(script.Parent.Faces).init() -- after Inside: it wraps Jail.onEnter, onRelease and Brawl.onKnock
require(script.Parent.Trouble).init() -- after Faces: it wraps Brawl.onKnock
require(script.Parent.Hole).init() -- after Trouble: it wraps Brawl.onKnock, Jail.onPhase and Jail.onRelease
require(script.Parent.Officers).init() -- after Hole: what the COs do all day
require(script.Parent.Rules).init() -- after Officers: where you should be, the hole for inmates, the towers
require(script.Parent.Block).init() -- after Officers: what the inmates get up to
require(script.Parent.Chow).init() -- after Block and Inside (it marks the stools with their table)
require(script.Parent.Showers).init()
require(script.Parent.Mail).init()
require(script.Parent.Blades).init() -- after Hole, Officers, Rules and Rec: it wraps Brawl.onKnock and Jail.onPhase
require(script.Parent.Cellie).init()
require(script.Parent.Court).init()
require(script.Parent.Contraband).init()
require(script.Parent.Visits).init() -- after Hole: it wraps Jail.onRelease
require(script.Parent.Infirmary).init() -- after Visits: it wraps Jail.excused and Jail.onRelease
Suspicion.init()
Raids.init()
require(script.Parent.Help).init()
Badge.init()
Holdup.init()
Brawl.onOut = Holdup.knocked -- knocked out: anybody can go through your pockets
Brawl.init()
Theft.init() -- before the cars: it puts the locks on them
require(script.Parent.Breakout).init() -- after Theft: it adds to Nando's answers
require(script.Parent.Laptop).init() -- sets Machines.onLaptop
Cars.init()
Traffic.init()
Patrol.init()
Needs.init()
Deliveries.init()
Hideouts.init()
Drones.init()
Wild.init()
Races.init()
Jobs.init()
Marks.init()
Heists.init()
Down.init()
GunRun.init()
Gigs.init()
Tips.init()
Primer.init()
Atlas.init()
Crossing.init()
BorderWatch.init() -- after Patrol: it adds its trucks to what police cars see
HeightsWatch.init() -- Cresta Heights: guards and extra cops
Checkpoint.init()
Fausto.init()
Haul.init()
Crates.init()
require(script.Parent.Drops).init()
Dock.init()
require(script.Parent.Mechanic).init()
Events.init()
TruckRun.init()
ShipRun.init()
Doors.init()
Drones.onDrop = Fausto.dropped
Death.onDeath(Wanted.drop)

local function onPlayerAdded(player)
	Moderation.load(player)
	if not player.Parent then
		return
	end

	local profile, problem = Data.load(player)
	if not player.Parent then
		if profile then
			Data.save(player, true)
			Data.remove(player)
		end
		return
	end
	if problem == "locked" then
		player:Kick("Your data is still open in another server. Wait a minute and rejoin.")
		return
	elseif problem == "error" then
		Data.useTemporary(player)
		if RunService:IsStudio() then
			warn("Saving is off in this Studio test (Game Settings > Security > API access).")
		else
			Remotes.notify(player, "Saving is offline right now: progress in this session won't be kept.")
		end
	end

	Badge.setup(player)
	require(script.Parent.Muscle).setup(player)
	require(script.Parent.Tables).setup(player)
	require(script.Parent.Inside).setup(player)
	Holdup.setup(player)
	Inventory.refresh(player)
	Admin.setup(player)
	Phone.setup(player)
	Property.setup(player)
	Orders.setup(player)
	Inventory.sendGoods(player)
	Death.setup(player)
	Down.setup(player)
	GunRun.setup(player)
	player.CharacterAdded:Connect(function(character)
		if player:GetAttribute("Frozen") then
			local root = character:WaitForChild("HumanoidRootPart", 5)
			if root then
				root.Anchored = true
			end
		end
	end)
	Death.spawn(player)
	Stores.setup(player)
	Mirror.setup(player)
	Preferences.setup(player)
	Orgs.setup(player)
	Wanted.setup(player)
	Cars.setup(player)
	Needs.setup(player)
	Deliveries.setup(player)
	Hideouts.setup(player)
	Primer.setup(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do -- anyone who joined before this script ran
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	Drones.leaving(player)
	Cars.leaving(player)
	Police.leaving(player)
	Badge.leaving(player)
	Holdup.cleanup(player)
	Wanted.cleanup(player)
	Death.onLeaving(player)
	Raids.leaving(player)
	Hideouts.leaving(player)
	Property.leaving(player)
	Corner.leaving(player)
	Orders.cleanup(player)
	Dialog.cleanup(player)
	task.spawn(Orgs.leaving, player)
	Data.save(player, true)
	Data.remove(player)
	Moderation.forget(player)
	Security.cleanup(player)
	Combat.cleanup(player)
	Feedback.cleanup(player)
	Deliveries.cleanup(player)
	Races.cleanup(player)
	Jobs.cleanup(player)
	Heists.cleanup(player)
	Down.cleanup(player)
	GunRun.cleanup(player)
	Gigs.cleanup(player)
	Tips.cleanup(player)
	Phone.cleanup(player)
	Primer.cleanup(player)
	Machines.cleanup(player)
end)

game:BindToClose(function()
	local waiting = 1
	task.spawn(function()
		Orgs.closeAll()
		waiting -= 1
	end)
	for _, player in Players:GetPlayers() do
		waiting += 1
		task.spawn(function()
			Data.save(player, true)
			waiting -= 1
		end)
	end
	local started = os.clock()
	while waiting > 0 and os.clock() - started < 25 do
		task.wait(0.1)
	end
end)

task.spawn(function()
	while true do
		task.wait(Config.AutosaveSeconds)
		for _, player in Data.players() do
			if player.Parent then
				task.spawn(Data.save, player, false)
			end
		end
	end
end)
