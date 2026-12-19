--[[
	Stores: buying what's on the shelves, trying on clothes, sitting down for a
	haircut, and using what you bought (eating, drinking, a speaker, a flashlight).
	Every shelf in the city is a part with a "Stock" attribute (see Shared.Stock).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Items = require(ReplicatedStorage.Shared.Items)
local Stock = require(ReplicatedStorage.Shared.Stock)
local Threads = require(ReplicatedStorage.Shared.Threads)
local Counter = require(script.Parent.Counter)
local Data = require(script.Parent.Data)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Shops = require(script.Parent.Shops)
local Trade = require(script.Parent.Trade)
local Use = require(script.Parent.Use)
local Wanted = require(script.Parent.Wanted)

local Stores = {}
Stores.uses = {} -- [Use.Keep] = function(player, kind, use), for items other modules handle

local shelves = {} -- [stock name] = { parts }
local busy = setmetatable({}, { __mode = "k" }) -- [player] = when they're done chewing

function Stores.sendCloset(player)
	local closet = Looks.closet(player)
	Remotes.Closet:FireClient(player, closet.Own, closet.Wear)
end

-- The shelf they're standing at, if the place is open.
local function standing(player, name, quiet)
	for _, part in shelves[name] or {} do
		if Use.near(player, part) then
			local why = Shops.shut(part)
			if not why then
				return part
			elseif not quiet then
				Remotes.notify(player, why)
			end
			return nil
		end
	end
	return nil
end

local function sells(list, what)
	return list ~= nil and table.find(list, what) ~= nil
end

local function coins(part)
	Remotes.WorldSound:FireAllClients("Coins", part.Position)
end

-- What one of these costs at this shelf today, and how many are left (nil = plenty).
local function tag(part, id)
	local shop = Shops.at(part)
	local def = Items[id] or Threads.Items[id]
	if not shop then
		return def.Price
	end
	local left = def.Slot ~= "Hair" and Trade.left(shop.name, id, def.Price, def.Shelf) or nil
	if left and def.Use and (def.Use.Food or def.Use.Water) then
		left = math.max(left, 1) -- nobody goes hungry because a shelf is empty
	end
	return Trade.price(shop.name, def.Price), left
end

local function tags(part, stock)
	local list = {}
	for _, id in stock.Items or stock.Wear do
		list[id] = { tag(part, id) }
	end
	return list
end

local function sold(part, id, price)
	local shop = Shops.at(part)
	if shop then
		Trade.sold(shop.name, id, price)
	end
end

-- Things for your pockets: the same window everywhere (Server.Counter).
local function counter(part, stock, title, stand)
	return {
		Title = title or stock.Name, Part = stand or part,
		List = function()
			local list = {}
			for _, id in stock.Items do
				local price, left = tag(part, id)
				table.insert(list, { K = id, Price = price, Left = left })
			end
			return list
		end,
		Pay = Inventory.takeCash,
		Sold = function(_, kind, price, n)
			for _ = 1, n do
				sold(part, kind, price / n)
			end
			coins(part)
		end,
	}
end

-- Asking whoever runs the place: everything on their shelves, right across the counter.
local function wares(shop)
	local items, at = {}, nil
	for _, part in shop.spot:GetDescendants() do
		local stock = part:IsA("BasePart") and Stock[part:GetAttribute("Stock") or ""]
		for _, id in stock and stock.Items or {} do
			at = at or part
			if not table.find(items, id) then
				table.insert(items, id)
			end
		end
	end
	return items, at
end

local function wear(player, id)
	local closet, item = Looks.closet(player), Threads.Items[id]
	closet.Wear[item.Slot] = id
	Stores.sendCloset(player)
	if item.Slot == "Carry" then
		Inventory.sendGoods(player) -- more room, or less
	end
	Looks.change(player)
	Wanted.changed(player)
end

function Stores.putOn(player, id) -- (Server.Crates: a backpack picked back up)
	wear(player, id)
end

local function buyThread(player, part, id)
	local closet, item = Looks.closet(player), Threads.Items[id]
	if closet.Wear[item.Slot] == id then
		return
	elseif closet.Own[id] then -- it's in their pocket already
		wear(player, id)
		return
	end
	local packed = item.Slot == "Carry" and not item.Holds and Inventory.packItems(player)
	if packed and #packed > 0 then
		Remotes.notify(player, "Empty your bag first, or put it down somewhere.")
		return
	end
	local price, left = tag(part, id)
	if left and left < 1 then
		Remotes.notify(player, "Not in your size. Try tomorrow.")
		return
	end
	if not Inventory.takeCash(player, price, (item.Slot == "Hair" and "Haircut: " or "Bought ") .. item.Name) then
		Remotes.notify(player, "$" .. price .. ", cash. You're short.")
		return
	end
	sold(part, id, price)
	coins(part)
	if item.Slot ~= "Hair" then
		Looks.lose(player, item.Slot) -- the old one's gone: nobody carries a wardrobe around
		closet.Own[id] = true
	end
	wear(player, id)
end

-- Found on the ground (Server.Drops). false = they've already got one of those.
function Stores.find(player, id)
	local item = Threads.Items[id]
	if Looks.has(player, item.Slot) then
		return false
	end
	Looks.closet(player).Own[id] = true
	wear(player, id)
	return true
end

-- Using things ---------------------------------------------------------------------
local SHAPES = {
	Can = { Vector3.new(0.5, 0.3, 0.3), Enum.PartType.Cylinder, Enum.Material.Metal },
	Bottle = { Vector3.new(0.8, 0.28, 0.28), Enum.PartType.Cylinder, Enum.Material.Glass },
	Cup = { Vector3.new(0.48, 0.34, 0.34), Enum.PartType.Cylinder, Enum.Material.SmoothPlastic },
	Packet = { Vector3.new(0.55, 0.45, 0.12), Enum.PartType.Block, Enum.Material.Foil },
	Round = { Vector3.new(0.36, 0.36, 0.36), Enum.PartType.Ball, Enum.Material.Sand },
	Roll = { Vector3.new(0.75, 0.28, 0.28), Enum.PartType.Cylinder, Enum.Material.Sand },
	Parcel = { Vector3.new(0.7, 0.3, 0.55), Enum.PartType.Block, Enum.Material.Cardboard }, -- a takeout box, a parcel
	Brush = { Vector3.new(0.65, 0.08, 0.08), Enum.PartType.Block, Enum.Material.SmoothPlastic },
}

-- Hand up to the mouth with it, a couple of times.
local function raise(character, look, seconds, drink)
	local hand, humanoid, root = character:FindFirstChild("RightHand"), character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("HumanoidRootPart")
	local head, arm = character:FindFirstChild("Head"), character:FindFirstChild("RightUpperArm")
	if not (hand and humanoid and root and head and arm) then
		return
	end
	local shape = SHAPES[look and look[1] or "Round"] or SHAPES.Round
	local thing = Instance.new("Part")
	thing.Name = "InHand"
	thing.Size, thing.Shape, thing.Material = shape[1], shape[2], shape[3]
	thing.Color = look and look[2] or Color3.fromRGB(180, 140, 90)
	thing.CanCollide, thing.CanQuery, thing.CanTouch, thing.Massless = false, false, false, true
	thing.CFrame = hand.CFrame * CFrame.new(0, -0.35, -0.12) * CFrame.Angles(0, 0, math.pi / 2)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = hand, thing, thing
	thing.Parent = character
	local goal = Instance.new("Attachment")
	goal.Name = "Mouth"
	goal.Parent = root
	local ik = Instance.new("IKControl")
	ik.Type = Enum.IKControlType.Position
	ik.ChainRoot, ik.EndEffector, ik.Target = arm, hand, goal
	ik.SmoothTime, ik.Priority = 0.12, 1
	ik.Parent = humanoid
	local mouth = root.CFrame:PointToObjectSpace(head.Position) + Vector3.new(0.2, 0, -0.9)
	local chest = mouth + Vector3.new(0.35, -0.9, -0.15)
	local till = os.clock() + seconds
	while os.clock() < till and humanoid.Health > 0 and character.Parent do
		goal.Position = mouth
		if drink then
			Remotes.WorldSound:FireAllClients("Drink", head.Position)
		end
		task.wait(0.8)
		goal.Position = chest
		task.wait(0.5)
	end
	ik:Destroy()
	goal:Destroy()
	thing:Destroy()
end

local function consume(player, kind, use)
	local character = player.Character
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if (busy[player] or 0) > os.clock() then
		return
	end
	if character:FindFirstChildOfClass("Tool") then
		Remotes.notify(player, "Put that away first.")
		return
	end
	if use.Hold and humanoid.Health >= humanoid.MaxHealth then
		Remotes.notify(player, "You're not hurt.")
		return
	end
	if Inventory.takeGoods(player, kind, 1) < 1 then
		return
	end
	local chewing = use.Hold and 3.5 or 2.4
	busy[player] = os.clock() + chewing
	task.spawn(raise, character, Items[kind].Look, chewing, use.Verb == "Drink")
	task.delay(chewing, function()
		if player.Character ~= character or humanoid.Health <= 0 then
			return
		end
		if use.Food or use.Water then
			require(script.Parent.Needs).feed(player, use.Food, use.Water)
		end
		if use.Wired then
			character:SetAttribute("WiredUntil", math.max(character:GetAttribute("WiredUntil") or 0, workspace:GetServerTimeNow()) + use.Wired)
		end
		if use.Breath then
			character:SetAttribute("Breath", (character:GetAttribute("Breath") or 0) + use.Breath)
		end
		for _ = 1, use.Seconds do
			if humanoid.Health <= 0 then
				return
			end
			humanoid.Health = math.min(humanoid.Health + use.Heal / use.Seconds, humanoid.MaxHealth)
			task.wait(1)
		end
	end)
end

local function quiet(character)
	local speaker = character and character:FindFirstChild("CarriedSpeaker")
	if speaker then
		speaker:Destroy()
		return true
	end
	return false
end

local function music(player, use)
	local character = player.Character
	local root = character:FindFirstChild("LowerTorso")
	if Goods.count(Inventory.goods(player), "Speaker") < 1 then
		Remotes.notify(player, "You need a portable speaker.")
		return
	end
	local playing = character:FindFirstChild("CarriedSpeaker")
	local same = playing and playing:GetAttribute("Song") == use.Song
	quiet(character)
	if same or not root then
		return
	end
	local speaker = game:GetService("ServerStorage").CityAssets:FindFirstChild("Speaker")
	speaker = speaker and speaker:Clone() or Instance.new("Part")
	speaker.Name = "CarriedSpeaker"
	speaker.Size = speaker.Size * (1.15 / math.max(speaker.Size.X, speaker.Size.Y, speaker.Size.Z))
	speaker.Anchored, speaker.CanCollide, speaker.CanQuery, speaker.CanTouch, speaker.Massless = false, false, false, false, true
	speaker.CFrame = root.CFrame * CFrame.new(-0.95, -0.15, 0) * CFrame.Angles(0, math.pi / 2, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = root, speaker, speaker
	local sound = Instance.new("Sound")
	sound.SoundId = "rbxassetid://" .. use.Song
	sound.Looped, sound.Volume = true, 0.6
	sound.RollOffMinDistance, sound.RollOffMaxDistance = 8, 75
	sound.Parent = speaker
	speaker:SetAttribute("Song", use.Song)
	speaker.Parent = character
	sound:Play()
end

local function light(player)
	local head = player.Character:FindFirstChild("Head")
	local on = head and head:FindFirstChild("Flashlight")
	if on then
		on:Destroy()
	elseif head then
		local beam = Instance.new("SpotLight")
		beam.Name = "Flashlight"
		beam.Face, beam.Angle, beam.Range, beam.Brightness = Enum.NormalId.Front, 48, 60, 3
		beam.Color = Color3.fromRGB(255, 244, 220)
		beam.Shadows = true
		beam.Parent = head
	end
end

function Stores.setup(player)
	Stores.sendCloset(player)
end

-- Makes this part somewhere you can buy things. name = what's on it (Shared.Stock).
function Stores.shelf(part, name)
	local stock = Stock[name]
	if not stock then
		return
	end
	shelves[name] = shelves[name] or {}
	table.insert(shelves[name], part)
	part.Destroying:Once(function() -- a street vendor packing up
		table.remove(shelves[name], table.find(shelves[name], part))
	end)
	local prompt = Use.prompt(part, stock.Verb, stock.Name)
	prompt.MaxActivationDistance = 6.5
	local items = stock.Items and counter(part, stock)
	Use.on(prompt, part, function(player)
		if not standing(player, name) then
			return
		elseif items then
			Counter.show(player, items)
		else
			Remotes.StockOpen:FireClient(player, name, part.Position, tags(part, stock))
		end
	end)
end

-- The closest shelf of this kind that's open right now (nil = none). toward = somewhere they're going next:
-- then it's the one that's least out of the way.
function Stores.nearest(name, position, toward)
	local best, at = nil, math.huge
	for _, part in shelves[name] or {} do
		local far = (part.Position - position).Magnitude + (toward and (part.Position - toward).Magnitude or 0)
		if far < at and not Shops.shut(part) then
			best, at = part, far
		end
	end
	return best
end

function Stores.init()
	Shops.extra(function(shop)
		local _, at = wares(shop)
		return nil, at and { { "wares", "What you got?" } } or nil
	end, function(shop, player)
		local items, at = wares(shop)
		local why = at and Shops.shut(at)
		if why then
			Remotes.notify(player, why)
		elseif at and shop.person then
			Counter.show(player, counter(at, { Items = items }, shop.name, shop.person.root))
		end
	end)
	local shops = workspace:FindFirstChild("Shops")
	for _, part in shops and shops:GetDescendants() or {} do
		if part:IsA("BasePart") and part:GetAttribute("Stock") then
			Stores.shelf(part, part:GetAttribute("Stock"))
		end
	end
	for _, part in game:GetService("CollectionService"):GetTagged("StockStall") do -- stalls out in the city (Jade Row's night market)
		if part:IsA("BasePart") then
			Stores.shelf(part, part:GetAttribute("Stock"))
		end
	end

	Security.on(Remotes.StockBuy, { rate = 4, burst = 8, types = { "string", "string" } }, function(player, name, what)
		local stock = Stock[name]
		if not stock or not Use.alive(player) then
			return
		end
		local part = standing(player, name)
		if not part then
			return
		end
		if sells(stock.Wear, what) then
			buyThread(player, part, what)
		end
		Remotes.StockOpen:FireClient(player, name, nil, tags(part, stock)) -- what's left
	end)

	Security.on(Remotes.ClosetWear, { rate = 1.5, burst = 5, types = { "string" } }, function(player, id)
		local item = Threads.Items[id]
		if not item or not Threads.Off[item.Slot] or not Use.alive(player) or player:GetAttribute("Jailed") or player:GetAttribute("OnDuty") then
			return
		end
		local closet = Looks.closet(player)
		if closet.Wear[item.Slot] == id then
			if item.Holds then -- it doesn't go in your pocket: you put it down (Server.Drops, "Pack")
				return
			end
			closet.Wear[item.Slot] = nil
			Stores.sendCloset(player)
			Looks.change(player)
			Wanted.changed(player)
		elseif closet.Own[id] then
			wear(player, id)
		end
	end)

	Security.on(Remotes.UseItem, { rate = 2, burst = 4, types = { "string" } }, function(player, kind)
		local use = Items[kind] and Items[kind].Use
		if not use or not Use.alive(player) or Goods.count(Inventory.goods(player), kind) < 1 then
			return
		end
		if use.Keep == "Light" then
			light(player)
		elseif use.Keep == "Music" then
			music(player, use)
		elseif Stores.uses[use.Keep] then -- other modules' items (Server.GunRun: unboxing)
			Stores.uses[use.Keep](player, kind, use)
		elseif use.Keep == "Quiet" then
			if not quiet(player.Character) then
				Remotes.notify(player, "Pick a record to play.")
			end
		else
			consume(player, kind, use)
		end
	end)

	-- hand over the speaker or the flashlight and it goes off
	Inventory.onGoods(function(player, goods)
		local character = player.Character
		if character and character:FindFirstChild("CarriedSpeaker") and Goods.count(goods, "Speaker") < 1 then
			quiet(character)
		end
		local head = character and character:FindFirstChild("Head")
		local beam = head and head:FindFirstChild("Flashlight")
		if beam and Goods.count(goods, "Flashlight") < 1 then
			beam:Destroy()
		end
	end)
end

return Stores
