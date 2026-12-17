--[[
	Inventory: what each player carries. The server is the only one who can
	change it. Guns are Tools in your backpack, but the real record (and the
	ammo count) lives here, so a cheat can't give itself a gun or bullets.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Data = require(script.Parent.Data)

local Inventory = {}

local earnHook = nil -- called with (player, amount) for money actually earned

function Inventory.setEarnHook(fn)
	earnHook = fn
end

-- Money ---------------------------------------------------------------------
function Inventory.refresh(player)
	local data = Data.get(player)
	if not data then
		return
	end
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		stats = Instance.new("Folder")
		stats.Name = "leaderstats" -- shows on the player list
		for _, name in { "Cash", "Bank" } do
			local value = Instance.new("IntValue")
			value.Name = name
			value.Parent = stats
		end
		stats.Parent = player
	end
	stats.Cash.Value = data.Cash
	stats.Bank.Value = data.Bank
end

function Inventory.cash(player)
	local data = Data.get(player)
	return data and data.Cash or 0
end

function Inventory.bank(player)
	local data = Data.get(player)
	return data and data.Bank or 0
end

-- earned = true for money made from work (counts toward the "impossible earnings" check)
function Inventory.addCash(player, amount, reason, earned)
	local data = Data.get(player)
	if not data or amount <= 0 or amount ~= amount then
		return false
	end
	amount = math.floor(amount)
	data.Cash += amount
	Data.ledger(player, amount, reason)
	Inventory.refresh(player)
	if earned and earnHook then
		earnHook(player, amount)
	end
	return true
end

function Inventory.takeCash(player, amount, reason)
	local data = Data.get(player)
	if not data or amount <= 0 or data.Cash < amount then
		return false
	end
	data.Cash -= amount
	Data.ledger(player, -amount, reason)
	Inventory.refresh(player)
	return true
end

function Inventory.deposit(player)
	local data = Data.get(player)
	if not data or data.Cash <= 0 then
		return 0
	end
	local amount = data.Cash
	data.Cash = 0
	data.Bank += amount
	Data.ledger(player, 0, "Deposited $" .. amount)
	Inventory.refresh(player)
	return amount
end

function Inventory.withdraw(player, amount)
	local data = Data.get(player)
	if not data then
		return 0
	end
	amount = math.min(amount, data.Bank)
	if amount <= 0 then
		return 0
	end
	data.Bank -= amount
	data.Cash += amount
	Data.ledger(player, 0, "Withdrew $" .. amount)
	Inventory.refresh(player)
	return amount
end

-- Weapons -------------------------------------------------------------------
local function containers(player)
	return { player:FindFirstChild("Backpack"), player.Character }
end

local function findTool(player, id)
	for _, container in containers(player) do
		if container then
			for _, item in container:GetChildren() do
				if item:IsA("Tool") and item:GetAttribute("WeaponId") == id then
					return item
				end
			end
		end
	end
	return nil
end

local function makeTool(record)
	local def = Items[record.Kind]
	local tool = Instance.new("Tool")
	tool.Name = def.Name
	tool.CanBeDropped = false
	tool:SetAttribute("WeaponId", record.Id)
	tool:SetAttribute("IsGun", true)
	tool:SetAttribute("Ammo", record.Ammo)
	tool.ToolTip = "Ammo: " .. record.Ammo

	local assets = ServerStorage:FindFirstChild("CityAssets")
	local looks = assets and assets:FindFirstChild(record.Kind)
	local handle
	if looks then
		handle = looks:Clone()
		handle.Anchored = false
		handle.Massless = true
		tool.GripPos = Vector3.new(0, -0.14, 0.4) -- the hand goes around the grip
	else
		handle = Instance.new("Part")
		handle.Size = Vector3.new(0.4, 0.8, 1.6)
		handle.Color = Color3.fromRGB(30, 30, 30)
	end
	handle.Name = "Handle"
	handle.CanCollide = false
	handle.Parent = tool
	return tool
end

-- Makes the Tools in the backpack match the saved weapons exactly.
function Inventory.syncTools(player)
	local data = Data.get(player)
	local backpack = player:FindFirstChild("Backpack")
	if not data or not backpack then
		return
	end
	local wanted = {}
	for _, record in data.Weapons do
		wanted[record.Id] = true
		local tool = findTool(player, record.Id)
		if tool then
			tool:SetAttribute("Ammo", record.Ammo)
			tool.ToolTip = "Ammo: " .. record.Ammo
		else
			makeTool(record).Parent = backpack
		end
	end
	for _, container in containers(player) do
		if container then
			for _, item in container:GetChildren() do
				if item:IsA("Tool") and not wanted[item:GetAttribute("WeaponId") or ""] then
					item:Destroy()
				end
			end
		end
	end
end

function Inventory.weaponCount(player)
	local data = Data.get(player)
	return data and #data.Weapons or 0
end

function Inventory.findWeapon(player, id)
	local data = Data.get(player)
	if not data then
		return nil
	end
	for _, record in data.Weapons do
		if record.Id == id then
			return record
		end
	end
	return nil
end

function Inventory.firstWeapon(player)
	local data = Data.get(player)
	return data and data.Weapons[1]
end

-- Returns false if the carry limit is reached.
function Inventory.addWeapon(player, kind, ammo, id)
	local data = Data.get(player)
	if not data or not Items[kind] or #data.Weapons >= Config.MaxWeapons then
		return false
	end
	table.insert(data.Weapons, {
		Id = id or HttpService:GenerateGUID(false),
		Kind = kind,
		Ammo = math.clamp(math.floor(ammo), 0, Items[kind].MaxAmmo),
	})
	Inventory.syncTools(player)
	return true
end

function Inventory.setAmmo(player, id, ammo)
	local record = Inventory.findWeapon(player, id)
	if not record then
		return
	end
	record.Ammo = math.clamp(math.floor(ammo), 0, Items[record.Kind].MaxAmmo)
	local tool = findTool(player, id)
	if tool then
		tool:SetAttribute("Ammo", record.Ammo)
		tool.ToolTip = "Ammo: " .. record.Ammo
	end
end

-- Empties everything the player carries and returns it (for their body).
function Inventory.clearCarried(player, reason)
	local data = Data.get(player)
	if not data then
		return { Cash = 0, Weapons = {} }
	end
	local snapshot = { Cash = data.Cash, Weapons = data.Weapons }
	if data.Cash > 0 then
		Data.ledger(player, -data.Cash, reason)
	end
	data.Cash = 0
	data.Weapons = {}
	Inventory.syncTools(player)
	Inventory.refresh(player)
	return snapshot
end

return Inventory
