--[[
	Admin: the moderator panel. Only admins see it. Admins are:
	  * the game's owner, anyone in Config.Admins, and anyone testing in Studio.
	A normal player poking these remotes is hard proof of a cheat tool -> ban.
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
		elseif action == "givecash" and RunService:IsStudio() then
			Inventory.addCash(target, 500, "Studio test cash", false)
		end
	end)
end

return Admin
