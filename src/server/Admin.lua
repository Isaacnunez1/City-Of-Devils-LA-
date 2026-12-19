--[[
	Admin: the moderator panel. Only admins see it. Admins are:
	  * the game's owner, anyone in Config.Admins, and anyone testing in Studio.
	A normal player poking these remotes is hard proof of a cheat tool -> ban.
	Test tools (owner's playtest, Dec 18): release from jail, clear wanted, heal / get up,
	test cash (logged in the ledger as admin money), and "Go to" a place. Every use is logged.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local Data = require(script.Parent.Data)
local Security = require(script.Parent.Security)
local Moderation = require(script.Parent.Moderation)
local Inventory = require(script.Parent.Inventory)
local Feedback = require(script.Parent.Feedback)

local CollectionService = game:GetService("CollectionService")
local Hoods = require(ReplicatedStorage.Shared.Hoods)

local TEST_CASH = 1000

-- Required when used, so nothing here changes the order the game starts in.
local function mod(name)
	return require(script.Parent[name])
end

local Admin = {}

function Admin.isAdmin(player)
	if RunService:IsStudio() then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId then
		return true
	end
	return table.find(Config.Admins, player.UserId) ~= nil
end

function Admin.setup(player)
	player:SetAttribute("IsAdmin", Admin.isAdmin(player))
end

local function overview()
	local list = {}
	for _, player in Players:GetPlayers() do
		table.insert(list, {
			UserId = player.UserId,
			Name = player.Name,
			Cash = Inventory.cash(player),
			Bank = Inventory.bank(player),
			Watched = player:GetAttribute("Watched") == true,
			Protected = player:GetAttribute("Protected") == true,
			Suspicion = math.floor(Security.suspicion(player)),
			Frozen = player:GetAttribute("Frozen") == true,
		})
	end
	local events = {}
	local all = Moderation.events()
	for i = #all, math.max(1, #all - 40), -1 do
		table.insert(events, all[i])
	end
	return { Players = list, Events = events, Feedback = Feedback.list(30) }
end

-- "Go to": somewhere to stand near each place. Worked out when asked, since some move (Lefty).
local function corner(list)
	local c = list and list[1]
	return c and (typeof(c) == "Vector3" and c or c.Position)
end

local PLACES = {
	{ "Where you start", function()
		local folder = workspace:FindFirstChild("SpawnPoints")
		local point = folder and folder:GetChildren()[1]
		return point and point.Position
	end },
	{ "Beto", function()
		return mod("Deliveries").SPOT + Vector3.new(0, 0, 6)
	end },
	{ "Lefty (dealer)", function()
		local dealer = workspace:FindFirstChild("BlackMarket")
		if not dealer then
			return nil
		end
		local cf = dealer:IsA("Model") and dealer:GetPivot() or dealer.CFrame
		return (cf * CFrame.new(0, 0, -7)).Position
	end },
	{ "ER (County General)", function()
		local wake = CollectionService:GetTagged("ERWake")[1]
		return wake and wake.Position + Vector3.new(0, 0, 0)
	end },
	{ "Port, Terminal 4", function()
		return Vector3.new(-1300, 1, -240)
	end },
	{ "The Flats", function()
		return corner(mod("People").corners)
	end, true },
}
for _, district in Hoods.DISTRICTS do
	table.insert(PLACES, { district.Name, function()
		return corner(mod("Strollers").cornersOf(district.Name))
	end, true })
end

-- Out in the open near a spot: open sky above, at street level (a corner can have a building on it).
local function openNear(spot)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { workspace:FindFirstChild("People"), workspace:FindFirstChild("Cars") }
	for _, r in { 0, 8, 16, 26, 38, 52, 70 } do
		for a = 0, 7 do
			local angle = a * math.pi / 4
			local p = spot + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
			local hit = workspace:Raycast(p + Vector3.new(0, 150, 0), Vector3.new(0, -300, 0), params)
			if hit and math.abs(hit.Position.Y - spot.Y) < 3 then
				return hit.Position
			end
			if r == 0 then
				break
			end
		end
	end
	return spot
end

local function placeNames()
	local names = {}
	for _, place in PLACES do
		table.insert(names, place[1])
	end
	return names
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function goTo(player, index)
	local place = PLACES[index]
	if not place then
		return "No such place."
	end
	if player:GetAttribute("Jailed") then
		return "Release yourself from jail first."
	end
	local ok, spot = pcall(place[2])
	if not ok or typeof(spot) ~= "Vector3" then
		return place[1] .. " isn't on this map."
	end
	if place[3] then
		spot = openNear(spot)
	end
	if player:GetAttribute("InCar") then
		mod("Cars").getOut(player, true)
		task.wait(0.3)
	end
	pcall(player.RequestStreamAroundAsync, player, spot, 5)
	-- the floor right there (from just above, so a spot indoors stays indoors, not on the roof)
	local params = RaycastParams.new()
	local character = player.Character
	params.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(spot + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
	local ground = hit and hit.Position or spot
	local root = rootOf(player)
	if not root then
		return "You have no body right now."
	end
	Security.allowTeleport(player, 4)
	character:PivotTo(CFrame.new(ground + Vector3.new(0, 4, 0)) * root.CFrame.Rotation)
	return "Went to " .. place[1] .. "."
end

-- Puts somebody next to somebody else.
local function putBy(who, other)
	local there = rootOf(other)
	if who == other then
		return "That's you."
	elseif not there or not rootOf(who) then
		return "One of you has no body right now."
	elseif who:GetAttribute("Jailed") or other:GetAttribute("Jailed") then
		return "Somebody's in jail. Let them out first."
	end
	if who:GetAttribute("InCar") then
		mod("Cars").getOut(who, true)
		task.wait(0.3)
	end
	local spot = (there.CFrame * CFrame.new(0, 0, -5)).Position
	if workspace:Raycast(there.Position, spot - there.Position) then -- a wall right there
		spot = there.Position + Vector3.new(0, 1, 0)
	end
	pcall(who.RequestStreamAroundAsync, who, spot, 5)
	local root = rootOf(who)
	if not root then
		return who.Name .. " has no body right now."
	end
	Security.allowTeleport(who, 4)
	who.Character:PivotTo(CFrame.lookAt(spot, Vector3.new(there.Position.X, spot.Y, there.Position.Z + 0.01)))
	return who.Name .. " is next to " .. other.Name .. "."
end

local function heal(target)
	if mod("Down").up(target) then
		return "Got " .. target.Name .. " up."
	end
	local character = target.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return target.Name .. " is dead: wait for the respawn."
	end
	humanoid.Health = humanoid.MaxHealth
	mod("Needs").feed(target, 100, 100)
	target:SetAttribute("Stunned", nil)
	return "Healed " .. target.Name .. "."
end

local function setFrozen(target, frozen)
	target:SetAttribute("Frozen", frozen)
	local character = target.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = frozen
	end
end

function Admin.init()
	Remotes.AdminGet.OnServerInvoke = function(player, what, userId)
		if not Admin.isAdmin(player) then
			Security.hardProof(player, "non-admin called AdminGet")
			return nil
		end
		if what == "overview" then
			return overview()
		elseif what == "places" then
			return placeNames()
		elseif what == "ledger" and type(userId) == "number" then
			local target = Players:GetPlayerByUserId(userId)
			local data = target and Data.get(target)
			return data and data.Ledger or {}
		end
		return nil
	end

	Remotes.AdminAction.OnServerEvent:Connect(function(player, action, userId)
		if not Admin.isAdmin(player) then
			Security.hardProof(player, "non-admin fired AdminAction")
			return
		end
		if type(action) ~= "string" or type(userId) ~= "number" then
			return
		end
		if action == "goto" then -- userId is the place's number here: it's always the admin who goes
			local said = goTo(player, userId)
			Moderation.log("Admin", "Go to: " .. said, player)
			Remotes.notify(player, said)
			return
		end
		if action == "unban" then
			local ok = Moderation.unban(userId, player)
			Remotes.notify(player, ok and ("Unbanned " .. userId .. " (still watched)") or "Unban failed (normal in Studio)")
			return
		end
		local target = Players:GetPlayerByUserId(userId)
		if not target then
			Remotes.notify(player, "That player isn't in this server.")
			return
		end
		if action == "kick" then
			Moderation.kick(target, player)
		elseif action == "ban" then
			if target == player then
				Remotes.notify(player, "You can't ban yourself.")
				return
			end
			Moderation.ban(target, "Banned by " .. player.Name, player)
		elseif action == "freeze" then
			setFrozen(target, true)
			Moderation.log("Admin", "Frozen by " .. player.Name, target)
		elseif action == "unfreeze" then
			setFrozen(target, false)
			Moderation.log("Admin", "Unfrozen by " .. player.Name, target)
		elseif action == "givecash" then
			Inventory.addCash(target, TEST_CASH, "Admin test cash (" .. player.Name .. ")", false)
			Moderation.log("Admin", "$" .. TEST_CASH .. " test cash from " .. player.Name, target)
		elseif action == "release" then
			local ok = mod("Jail").release(target)
			Moderation.log("Admin", ok and ("Let out of jail by " .. player.Name) or "Release tried, not in jail", target)
			Remotes.notify(player, ok and (target.Name .. " is out.") or (target.Name .. " isn't in jail."))
		elseif action == "unwanted" then
			mod("Wanted").drop(target)
			mod("Police").letGo(target)
			Moderation.log("Admin", "Wanted cleared by " .. player.Name, target)
			Remotes.notify(player, target.Name .. " isn't wanted now.")
		elseif action == "goplayer" or action == "bring" then
			local said
			if action == "bring" then
				said = putBy(target, player)
			else
				said = putBy(player, target)
			end
			Moderation.log("Admin", said .. " (" .. player.Name .. ")", target)
			Remotes.notify(player, said)
		elseif action == "heal" then
			local said = heal(target)
			Moderation.log("Admin", said .. " (" .. player.Name .. ")", target)
			Remotes.notify(player, said)
		end
	end)
end

return Admin
