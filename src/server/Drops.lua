--[[
	Drops: put something you carry down on the ground, and anybody can pick it up.
	Remotes.Drop(key, count) from the pockets screen. key is a goods key ("Can|98"),
	"Box" (the crate in your arms), "Pack" (the bag on your back, with what's in it), "Gun:<id>", "Thread:<id>" (a hoodie, mask or gloves you took off), "Cash" (count = dollars, pockets only) or "Duffel" (the bag in your hand).
	A pile lies where you stood, in workspace.Dropped, with a "Pick up" prompt, for
	Config.Drops.Seconds. Nothing here is saved: leave it lying around and it's gone.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Weapons = require(ReplicatedStorage.Shared.Weapons)
local Shapes = require(ReplicatedStorage.Shared.Shapes)
local Threads = require(ReplicatedStorage.Shared.Threads)
local Data = require(script.Parent.Data)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Moderation = require(script.Parent.Moderation)
local Use = require(script.Parent.Use)

local Drops = {}

local D = Config.Drops
local folder = nil
local piles = {} -- [part] = { by = userId, what = "goods" | "gun" | "cash" | "bag", entry, record, cash, dirty, expires }
local byPlayer = {} -- [userId] = { part, ... } oldest first

local BLOCKED = { "Downed", "Jailed", "InCar", "Cuffed", "Flying", "HandsUp", "Stunned", "Hauling", "Dragging", "KnockedOut" }

local function busy(player, seated) -- seated = fine from a car seat
	if not Use.alive(player) then
		return true
	end
	for _, name in BLOCKED do
		if player:GetAttribute(name) and not (seated and name == "InCar") then
			return true
		end
	end
	return false
end

-- The ground a little in front of your feet.
local function groundAt(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return nil
	end
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.new(0, 0, -1)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { folder }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(skip, other.Character)
		end
	end
	params.FilterDescendantsInstances = skip
	-- (not through a wall: if something's right in front of you, it lands at your feet)
	local ahead = workspace:Raycast(root.Position, look * 2.2, params)
	local from = ahead and root.Position or root.Position + look * 2
	-- never on top of a car (it would float there once the car drives off): the ground under it
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		table.insert(skip, cars)
		params.FilterDescendantsInstances = skip
	end
	-- not on top of something already lying there: beside it
	local side = Vector3.new(-look.Z, 0, look.X)
	local hit
	local spots = { Vector3.zero, side * 1.4, -side * 1.4, look * 1.3, side * 1.4 - look * 1.2, -side * 1.4 - look * 1.2, -look * 1.6, side * 1.4 - look * 2.6, -side * 1.4 - look * 2.6 }
	for ring = 1, 3 do -- a crowded floor: further and further out around your feet
		for turn = 0, 7 do
			local angle = turn * math.pi / 4
			table.insert(spots, (look * math.cos(angle) + side * math.sin(angle)) * (1 + ring * 1.4) - look * 2)
		end
	end
	for _, offset in spots do
		local spot = from + offset
		local free = true
		for _, other in folder:GetChildren() do
			local d = other:GetPivot().Position - spot
			if Vector3.new(d.X, 0, d.Z).Magnitude < 1.3 then
				free = false
				break
			end
		end
		local through = offset ~= Vector3.zero and workspace:Raycast(root.Position, spot - root.Position, params)
		if free and not through then
			hit = workspace:Raycast(spot + Vector3.new(0, 1, 0), Vector3.new(0, -8, 0), params)
			if hit then
				break
			end
		end
	end
	hit = hit or workspace:Raycast(from + Vector3.new(0, 1, 0), Vector3.new(0, -8, 0), params)
	if not hit then
		return nil
	end
	local spin = math.random() * math.pi * 2
	return CFrame.new(hit.Position) * CFrame.Angles(0, spin, 0)
end

-- Clothes somebody took off, in a heap.
local function heap(item)
	local model = Instance.new("Model")
	local color = item.Sleeve or item.Hands or Color3.fromRGB(28, 28, 30)
	local big = item.Slot == "Layer" and 1 or 0.38
	for i, at in { { 0, 0, 0, 1.5, 0.2, 1.15, 0 }, { 0.22, 0.16, -0.12, 1.05, 0.2, 0.8, 34 }, { -0.55, 0.06, 0.34, 0.95, 0.16, 0.36, -28 }, { 0.6, 0.05, 0.3, 0.9, 0.16, 0.34, 52 } } do
		local part = Instance.new("Part")
		part.Size = Vector3.new(at[4], at[5], at[6]) * big
		part.CFrame = CFrame.new(Vector3.new(at[1], at[2], at[3]) * big) * CFrame.Angles(math.rad(i * 3), math.rad(at[7]), math.rad(i * -4))
		part.Color, part.Material = color:Lerp(Color3.new(), i * 0.04), Enum.Material.Fabric
		part.Parent = model
	end
	return model
end

-- What it looks like lying there: a model from ItemModels or GunModels when there is one.
local function shape(what, kind)
	local source
	if what == "thread" then
		return heap(Threads.Items[kind])
	elseif what == "bag" then
		return Shapes.duffel(0.5)
	elseif what == "crate" then
		return Inventory.crate(kind)
	elseif what == "gun" then
		local models = ReplicatedStorage:FindFirstChild("GunModels")
		source = models and models:FindFirstChild(kind)
	elseif what == "goods" then
		local models = ReplicatedStorage:FindFirstChild("ItemModels")
		source = models and models:FindFirstChild(kind) or Shapes.magazine(kind)
		if not source and Items[kind] and Items[kind].Kind == "Machine" then
			local assets = ServerStorage:FindFirstChild("CityAssets")
			source = assets and assets:FindFirstChild("AgCrate")
		end
	end
	local look
	if source and source:IsA("Folder") then -- a gun is a folder of parts, each at its Offset (Client.Icons does the same)
		local only = Weapons[kind] and Weapons[kind].Only or {}
		look = Instance.new("Model")
		for _, part in source:GetChildren() do
			if part:IsA("BasePart") and not only[part.Name] then
				local copy = part:Clone()
				copy.CFrame = CFrame.new(part:GetAttribute("Offset") or Vector3.zero)
				copy.Parent = look
			end
		end
		if #look:GetChildren() == 0 then
			look:Destroy()
			look = nil
		end
	elseif source then
		look = source:Clone()
	end
	if not look and what ~= "gun" then -- cash, or something with no model: the same shape as its picture (Shared.Shapes)
		look = Shapes.ground(what == "cash" and "Cash" or kind)
	end
	if not look then -- nothing at all: a plain bundle
		look = Instance.new("Part")
		if what == "cash" then
			look.Size = Vector3.new(0.62, 0.22, 0.3)
			look.Color = Color3.fromRGB(96, 112, 82)
		else
			look.Size = Vector3.new(0.9, 0.6, 0.7)
			look.Color = Color3.fromRGB(122, 100, 72)
		end
		look.Material = Enum.Material.Fabric
	end
	return look
end

local function settle(look, ground)
	local parts = look:IsA("BasePart") and { look } or {}
	for _, part in look:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(parts, part)
		elseif part:IsA("Script") or part:IsA("LocalScript") or part:IsA("ProximityPrompt") or part:IsA("Light") then
			part:Destroy()
		end
	end
	for _, part in parts do
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = true
	end
	-- sitting on the ground: the bottom of its box on the floor
	look:PivotTo(ground)
	local box, size = look:GetBoundingBox()
	look:PivotTo(look:GetPivot() + Vector3.new(0, ground.Position.Y - (box.Position.Y - size.Y / 2) + 0.02, 0))
end

local function remove(part)
	local pile = piles[part]
	piles[part] = nil
	if pile then
		local list = byPlayer[pile.by]
		local index = list and table.find(list, part)
		if index then
			table.remove(list, index)
		end
		pile.model:Destroy()
	end
end

local function label(pile)
	if pile.what == "cash" then
		return Goods.money(pile.cash)
	elseif pile.what == "thread" then
		return Threads.Items[pile.id].Name
	elseif pile.what == "bag" then
		return "Duffel bag"
	elseif pile.what == "pack" then
		return Threads.Items[pile.entry.P].Name
	elseif pile.what == "gun" then
		return Items[pile.record.Kind] and Items[pile.record.Kind].Name or pile.record.Kind
	end
	local entry = pile.entry
	return Goods.name(entry) .. (entry.N > 1 and " x" .. entry.N or "")
end

local pickUp -- (player, part)

local function place(player, pile, kind)
	local ground = groundAt(player)
	if not ground then
		return false
	end
	local look = shape(pile.what, kind)
	local model = look
	if not look:IsA("Model") then
		model = Instance.new("Model")
		look.Parent = model
		model.PrimaryPart = look
	end
	model.Name = "Dropped"
	-- a gun lies on its side, and so does a duffel (its strap flat on the ground)
	settle(model, pile.what == "gun" and ground * CFrame.Angles(0, 0, math.rad(90)) or pile.what == "bag" and ground * CFrame.Angles(math.rad(80), 0, 0) or ground)
	-- the prompt sits on a small invisible part just above it, so it's easy to aim at
	local hold = Instance.new("Part")
	hold.Name = "Grab"
	hold.Size = Vector3.new(1.2, 1, 1.2)
	hold.Transparency = 1
	hold.Anchored, hold.CanCollide, hold.CanTouch, hold.CanQuery = true, false, false, false
	hold.CFrame = CFrame.new(ground.Position + Vector3.new(0, 0.7, 0))
	hold.Parent = model
	pile.model = model
	pile.part = hold
	pile.expires = os.clock() + D.Seconds
	pile.by = player.UserId
	piles[hold] = pile
	local prompt = Use.prompt(hold, "Pick up", label(pile), 0.4)
	prompt.MaxActivationDistance = D.Reach
	pile.prompt = prompt
	Use.on(prompt, hold, function(who)
		pickUp(who, hold)
	end)
	model.Parent = folder

	local list = byPlayer[player.UserId] or {}
	byPlayer[player.UserId] = list
	table.insert(list, hold)
	while #list > D.Most do
		remove(list[1]) -- the oldest one is gone (somebody took it)
	end
	return true
end

pickUp = function(player, part)
	local pile = piles[part]
	if not pile or busy(player) then
		return
	end
	if pile.what == "cash" then
		remove(part)
		Inventory.addCash(player, pile.cash, "Picked up cash", false, pile.dirty)
		if pile.by ~= player.UserId then
			Moderation.log("Drop", ("picked up $%d"):format(pile.cash), player)
		end
	elseif pile.what == "thread" then
		if player:GetAttribute("OnDuty") then
			return
		elseif Looks.has(player, Threads.Items[pile.id].Slot) then
			Remotes.notify(player, "You've got one of those already. Take it off and drop it first.")
			return
		end
		remove(part)
		require(script.Parent.Stores).find(player, pile.id)
	elseif pile.what == "bag" then
		if not Inventory.holdBag(player, pile.entry, "Picked up a duffel bag") then
			Remotes.notify(player, "Your left hand's full. Put your own duffel down first.")
			return
		end
		remove(part)
		if pile.by ~= player.UserId then
			Moderation.log("Drop", ("picked up a duffel bag with $%d"):format(pile.entry.C or 0), player)
		end
	elseif pile.what == "crate" then
		if not Inventory.holdBox(player, pile.entry) then
			Remotes.notify(player, Inventory.box(player) and "One crate at a time." or "Your arms are full.")
			return
		end
		remove(part)
		Moderation.log("Drop", ("picked up a crate: %s x%d"):format(pile.entry.K, pile.entry.N), player)
	elseif pile.what == "pack" then
		if not require(script.Parent.Crates).on(player, pile.entry) then
			Remotes.notify(player, "You've already got one on. Put yours down first.")
			return
		end
		remove(part)
		if pile.by ~= player.UserId then
			Moderation.log("Drop", "picked up somebody's backpack", player)
		end
	elseif pile.what == "gun" then
		local record = pile.record
		if not Inventory.addWeapon(player, record.Kind, record.Ammo, record.Id) then
			Remotes.notify(player, "You can't carry more than " .. Config.MaxWeapons .. " weapons.")
			return
		end
		remove(part)
		if pile.by ~= player.UserId then
			Moderation.log("Drop", "picked up a " .. record.Kind, player)
		end
	else
		local entry = pile.entry
		local got = Inventory.carry(player, entry.K, entry.N, entry.Q)
		if got <= 0 then
			Remotes.notify(player, "You can't carry any more.")
			return
		end
		entry.N -= got
		if entry.N <= 0 then
			remove(part)
		else
			pile.prompt.ObjectText = label(pile)
			Remotes.notify(player, "You can't carry the rest.")
		end
	end
end

local function drop(player, key, count)
	if busy(player) then
		return
	end
	count = math.floor(count)
	if count <= 0 or count ~= count then
		return
	end
	local data = Data.get(player)
	if not data then
		return
	end
	local list = byPlayer[player.UserId]
	if list and #list >= D.Most then
		remove(list[1])
	end
	if key == "Cash" then
		local amount = math.min(count, Inventory.pocket(player))
		if amount <= 0 or not groundAt(player) then
			return
		end
		local ok, dirty = Inventory.takeCash(player, amount, "Dropped cash")
		if ok then
			local pile = { what = "cash", cash = amount, dirty = dirty }
			if not place(player, pile) then
				Inventory.addCash(player, amount, "Picked your cash back up", false, dirty)
				return
			end
			Moderation.log("Drop", ("dropped $%d"):format(amount), player)
		end
	elseif key == "Duffel" then
		if not Inventory.bag(player) or not groundAt(player) then
			return
		end
		local entry = Inventory.giveBag(player, "Put a duffel bag down")
		local pile = { what = "bag", entry = entry }
		if not place(player, pile) then
			Inventory.holdBag(player, entry, "Picked the duffel back up")
			return
		end
		Moderation.log("Drop", ("put down a duffel bag with $%d"):format(entry.C or 0), player)
	elseif key == "Box" then
		local entry = groundAt(player) and Inventory.giveBox(player)
		if entry and not place(player, { what = "crate", entry = entry }, entry) then
			Inventory.holdBox(player, entry)
		end
	elseif key == "Pack" then
		if player:GetAttribute("OnDuty") then
			return
		end
		local entry = groundAt(player) and require(script.Parent.Crates).off(player)
		if entry and not place(player, { what = "pack", entry = entry }, "Pack") then
			require(script.Parent.Crates).on(player, entry)
		end
	elseif key:sub(1, 7) == "Thread:" then -- only what you've taken off
		local id = key:sub(8)
		local item, closet = Threads.Items[id], Looks.closet(player)
		if not item or not Threads.Off[item.Slot] or not closet.Own[id] or closet.Wear[item.Slot] == id or not groundAt(player) then
			return
		end
		if place(player, { what = "thread", id = id }, id) then
			Looks.lose(player, item.Slot)
			require(script.Parent.Stores).sendCloset(player)
		end
	elseif key:sub(1, 4) == "Gun:" then
		local record = Inventory.findWeapon(player, key:sub(5))
		if not record or Inventory.isDuty(record) or not groundAt(player) then
			return
		end
		record = table.clone(record)
		Inventory.removeWeapon(player, record.Id)
		local pile = { what = "gun", record = record }
		if not place(player, pile, record.Kind) then
			Inventory.addWeapon(player, record.Kind, record.Ammo, record.Id)
			return
		end
		Moderation.log("Drop", "dropped a " .. record.Kind, player)
	else
		local entry = Inventory.find(player, key)
		if not entry or entry.K == "Drum" or not groundAt(player) then
			return
		end
		local kind, octane = entry.K, entry.Q
		local taken = Inventory.takeGoods(player, key, math.min(count, entry.N))
		if taken <= 0 then
			return
		end
		local pile = { what = "goods", entry = { K = kind, N = taken, Q = octane } }
		if not place(player, pile, kind) then
			Inventory.addGoods(player, kind, taken, octane)
		end
	end
end

-- Something they just bought, set down in front of them (Server.Counter).
function Drops.canLay(player)
	return not busy(player) and groundAt(player) ~= nil
end
function Drops.lay(player, kind, count, octane)
	local list = byPlayer[player.UserId]
	if list and #list >= D.Most then
		remove(list[1])
	end
	if Items[kind].Kind == "Weapon" then
		return place(player, { what = "gun", record = { Id = game:GetService("HttpService"):GenerateGUID(false), Kind = kind, Ammo = Items[kind].StartAmmo } }, kind)
	end
	return place(player, { what = "goods", entry = { K = kind, N = count, Q = octane } }, kind)
end

-- A crate by their feet, even if they can't do anything right now (Server.Crates).
function Drops.layCrate(player, entry)
	local list = byPlayer[player.UserId]
	if list and #list >= D.Most then
		remove(list[1])
	end
	return place(player, { what = "crate", entry = entry }, entry)
end

function Drops.init()
	folder = workspace:FindFirstChild("Dropped") or Instance.new("Folder")
	folder.Name = "Dropped"
	folder.Parent = workspace
	Security.on(Remotes.Split, { rate = 4, burst = 8, types = { "number" } }, function(player, pocket) -- pockets or duffel
		if not busy(player, true) then
			Inventory.split(player, pocket)
		end
	end)
	Security.on(Remotes.Drop, { rate = 4, burst = 8, types = { "string", "number" } }, drop)
	task.spawn(function()
		while true do
			task.wait(10)
			local now = os.clock()
			for part, pile in piles do
				if now > pile.expires then
					remove(part)
				end
			end
		end
	end)
end

-- Test hooks
Drops.drop = drop
Drops.pickUp = pickUp
function Drops.list()
	local out = {}
	for part, pile in piles do
		table.insert(out, { label = label(pile), what = pile.what, at = part.Position })
	end
	return out
end

return Drops
