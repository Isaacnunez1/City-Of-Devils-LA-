--[[
	Remotes: every channel between players' devices and the server.
	Also creates "trap" remotes: no real player ever fires them, so anyone who
	does is using a cheat tool. That's hard proof, so it means an instant ban.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = { Traps = {} }

local folder = Instance.new("Folder")
folder.Name = "Remotes"
folder.Parent = ReplicatedStorage

local EVENTS = {
	"Say", "Shoot", "Reload", "ShotFx", "Notify", "BigMessage",
	"PhoneAsk", "PhoneMessage", "OrgNews", "Waypoint", "Offer", "Primer",
	"Goods", "Place", "StoreOpen", "StoreMove", "StoreClose", "Counter", "CounterBuy", "CounterSell",
	"Org", "OrgDo", "Dialog", "DialogPick", "WorldSound",
	"StockOpen", "StockBuy", "Closet", "ClosetWear", "Mirror", "UseItem",
	"LootOpen", "LootTake", "LootClose",
	"Hands", "Fists", "Punch", "Block", "Brace", "ATM", "Wallet", "CarOut", "Horn", "Lights", "Boost", "Garage", "SendFeedback", "AdminAction", "Crouch", "Climb", "Settings", "Drone", "Radio", "Gigs", "Tips", "Jack", "Books", "Mail", "Yard", "Muscle", "PhoneUp", "Laptop", "Drop", "Pack", "Split", "Screen", "Bar", "Keys",
}
for _, name in EVENTS do
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = folder
	Remotes[name] = remote
end

-- Where you're aiming, many times a second. Losing one doesn't matter.
local stance = Instance.new("UnreliableRemoteEvent")
stance.Name = "Stance"
stance.Parent = folder
Remotes.Stance = stance

-- The stick while you fly a drone (Server.Drones), many times a second.
local stick = Instance.new("UnreliableRemoteEvent")
stick.Name = "DroneStick"
stick.Parent = folder
Remotes.DroneStick = stick

local adminGet = Instance.new("RemoteFunction")
adminGet.Name = "AdminGet"
adminGet.Parent = folder
Remotes.AdminGet = adminGet

for _, name in { "GiveCash", "AddMoney", "SetBank", "AdminCommand", "DupeItem" } do
	local trap = Instance.new("RemoteEvent")
	trap.Name = name
	trap.Parent = folder
	table.insert(Remotes.Traps, trap)
end

-- In County, without a phone, nobody tells you what's going on in the street: whatever these modules
-- have to say waits outside (the mail, a visit or a smuggled phone is how you hear things in there).
local STREET = {}
for _, name in { "Shops", "Territory", "Orgs", "War", "Fronts", "Happenings", "Events", "Lookouts", "Corner", "Property", "Suspicion", "Raids", "Reputation",
	"Street", "Cars", "Theft", "Traffic", "Help", "Machines", "Fausto", "Races", "Hideouts", "Marks", "Gigs", "Tips", "Heists", "GunRun", "Clients", "Deliveries",
	"TruckRun", "ShipRun", "Dock", "Broker", "Radio", "Trade", "Residents", "Street", "Happenings", "Mechanic", "Supplier", "Phone", "Weather", "Wild" } do
	STREET[name] = true
end
function Remotes.deaf(player) -- locked up with no phone
	return player:GetAttribute("Jailed") ~= nil and player:GetAttribute("NoPhone") == true
end

function Remotes.notify(player, text)
	local from = Remotes.deaf(player) and debug.info(2, "s")
	if from and STREET[from:match("([%w_]+)$") or ""] then
		return
	end
	Remotes.Notify:FireClient(player, text)
end

function Remotes.big(player, title, text)
	Remotes.BigMessage:FireClient(player, title, text)
end

return Remotes
