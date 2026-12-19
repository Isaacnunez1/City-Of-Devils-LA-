--[[
	Supplier: Chuy, in the back room of the Diablo Mart on 7th. He sells machine crates, seeds,
	soil and empty cans, and takes finished Redline off your hands at a bad price.
	You knock on the steel door at the back of the shop, and they let you in or they don't.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Goods = require(ReplicatedStorage.Shared.Goods)
local County = require(ReplicatedStorage.Shared.County)
local Data = require(script.Parent.Data)
local Remotes = require(script.Parent.Remotes)
local Counter = require(script.Parent.Counter)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)
local Phone = require(script.Parent.Phone)
local Use = require(script.Parent.Use)
local Doors = require(script.Parent.Doors)
local People = require(script.Parent.People)
local Orgs = require(script.Parent.Orgs)
local Help = require(script.Parent.Help)

local Supplier = {}

local stand -- the part you walk up to

-- What a can is worth: better octane, better money.
function Supplier.canPrice(base, octane)
	return math.max(1, math.floor(base * (1 + (octane - 90) * Config.OctaneBonus) + 0.5))
end

local function offer(player)
	local total = 0
	local data = Data.get(player)
	local base = Config.WholesalePrice * (data and data.Vouched and County.VouchPay or 1) -- somebody in County put in a word
	for _, entry in Inventory.goods(player) do
		if entry.K == "Can" then
			total += Supplier.canPrice(base, entry.Q or 90) * entry.N
		end
	end
	return total, Goods.count(Inventory.goods(player), "Can")
end

-- What Nene has you on, and what it takes: those are marked until you have one.
local NEED = { gear = { "Pot", "Soil", "Seeds" }, plant = { "Pot", "Soil", "Seeds" }, press = { "Press", "CanningBench", "EmptyCan" }, cans = { "EmptyCan" } }
local sellAll -- below
local shop = {
	Title = "Chuy",
	List = function(player)
		local story = player:GetAttribute("Story") -- their first hour (Server.Primer): just the starter gear, what they came for first
		local need = NEED[story or ""] or {}
		local list, rest = {}, {}
		for _, kind in story and Config.StarterGear or Config.SupplierStock do
			local wanted = table.find(need, kind) ~= nil
			table.insert(wanted and list or rest, { K = kind, Price = Items[kind].Price, Need = wanted and Goods.count(Inventory.goods(player), kind) == 0 })
		end
		table.move(rest, 1, #rest, #list + 1, list)
		return list
	end,
	Pay = function(player, price, what)
		return Orgs.payFor(player, price, what)
	end,
	Sell = function(player)
		local total, count = offer(player)
		return count > 0 and ("Sell %d %s  $%d"):format(count, count == 1 and "can" or "cans", total) or nil
	end,
	OnSell = function(player)
		sellAll(player)
	end,
}

local function ready(player)
	return Use.alive(player) and not player:GetAttribute("OnDuty") and stand ~= nil and Use.near(player, stand)
end

-- The door (CityBuilder B.supplier, owner, Dec 19): he's in the room behind the Diablo Mart. You knock, a
-- slot slides open, a pair of eyes looks you over, and it's yes or no. Once he knows you it's always yes,
-- unless you bring the cops with you.
local D = Config.BackRoom
local room, door, guard, busy
local shown = {} -- the eyes, and the shutter's way

local function pick(list)
	return list[math.random(#list)]
end
local function sound(name)
	Remotes.WorldSound:FireAllClients(name, door.Slab.Position)
end
-- Does he let them in? Returns yes or no, and what the eyes say.
function Supplier.lets(player)
	local L, data = D.Lines, Data.get(player)
	if player:GetAttribute("OnDuty") then
		return false, pick(L.Cop)
	elseif (player:GetAttribute("Wanted") or 0) > 0 then
		return false, pick(L.Hot)
	elseif Phone.has(player, "Supplier") then
		return true, pick(L.Known)
	elseif data and data.Courier and (data.Courier.N or 0) >= D.Boxes then
		return true, pick(L.Beto)
	elseif player:GetAttribute("OrgId") or data and (data.Rep or 0) >= D.Rep then
		return true, pick(L.Name)
	elseif Inventory.cash(player) >= D.Cash then
		return true, pick(L.Money)
	end
	return false, pick(L.No)
end
local function inside(player) -- on his side of the door?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local p = root and room.Parent.CFrame:PointToObjectSpace(root.Position)
	return p ~= nil and p.X < room.KnockSpot:GetAttribute("Wall") and p.X > -17 and p.Z > 0 and p.Z < 21
end
-- Where to send somebody who's looking for him: the shop's way in, then the steel door, then him.
function Supplier.where(player)
	if not room then
		return stand and stand.Position
	end
	local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local spot = room.Parent
	local p = root and spot.CFrame:PointToObjectSpace(root.Position)
	local wide = spot:GetAttribute("Width") / 2
	if p and p.Z > 0 and p.Z < 22 and math.abs(p.X) < wide then
		return inside(player) and stand.Position or room.KnockSpot.Position
	end
	return spot.CFrame * Vector3.new(wide - 3.6, 3, 0)
end
local function slot(open)
	for _, p in shown.Eyes do
		p.Transparency = open and 0 or 1
	end
	sound(open and "BoltBack" or "BoltHome")
	TweenService:Create(shown.Shutter, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = shown.Home * CFrame.new(open and shown.Shutter:GetAttribute("Slide") * 1.1 or 0, 0, 0) }):Play()
end
-- Opens it, and shuts it again once nobody's in the way.
local function letThrough()
	Doors.set(door, true)
	room.KnockSpot.Knock.Enabled, room.OutSpot.Open.Enabled = false, false
	local at, clear = door.Slab.Position, 0
	for _ = 1, 40 do
		task.wait(0.5)
		clear += 0.5
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - at).Magnitude < 6 then
				clear = 0
			end
		end
		if clear >= 1.5 then
			break
		end
	end
	Doors.set(door, false)
	task.wait(1)
	room.KnockSpot.Knock.Enabled, room.OutSpot.Open.Enabled = true, true
end
local function knock(player)
	if busy or inside(player) then
		return
	end
	busy = true
	sound("Knock")
	if guard and guard:alive() then
		guard:face(room.KnockSpot.Position)
	end
	task.wait(1.3)
	slot(true)
	task.wait(0.8)
	local ok, line = true, nil
	if player.Parent and Use.near(player, room.KnockSpot, 12) then
		ok, line = Supplier.lets(player)
		Remotes.Say:FireAllClients(door, line) -- (over the slot: the one talking is behind it)
		task.wait(ok and 1.1 or 2.4)
	else
		ok = false
	end
	slot(false)
	task.wait(0.4)
	if ok then
		letThrough()
	end
	busy = false
end
local function setUpDoor()
	local shop = workspace:WaitForChild("Shops"):FindFirstChild("Diablo Mart")
	room = shop and shop:FindFirstChild("BackRoom")
	if not room then
		return
	end
	door = room.Door
	while not door:HasTag("SwingDoor") do -- (Server.Doors starts after this)
		task.wait(0.2)
	end
	Doors.manage(door)
	shown.Eyes, shown.Shutter = {}, door.Shutter
	shown.Home = door.Shutter.CFrame
	for _, p in door:GetChildren() do
		if p.Name == "Peep" then
			table.insert(shown.Eyes, p)
		end
	end
	local slab = door.Slab
	local out = slab.CFrame.LookVector -- into the shop
	for name, way in { KnockSpot = 1, OutSpot = -1 } do
		local p = Instance.new("Part")
		p.Name, p.Size, p.Transparency = name, Vector3.one * 0.4, 1
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Position = slab.Position + out * way * 0.8 - Vector3.yAxis * 0.4
		p:SetAttribute("Wall", shop.CFrame:PointToObjectSpace(slab.Position).X)
		p.Parent = room
		local prompt = Use.prompt(p, way == 1 and "Knock" or "Open", way == 1 and "Steel door" or "Door")
		prompt.Name = way == 1 and "Knock" or "Open"
		prompt.MaxActivationDistance = 5
		Use.first(prompt) -- (the food counter is right next to it)
		Use.on(prompt, p, function(player)
			if not inside(player) then
				knock(player)
			elseif not busy then
				busy = true
				letThrough()
				busy = false
			end
		end)
	end
	for _, card in room:GetChildren() do
		local item = card.Name == "PriceCard" and Items[card:GetAttribute("Kind")]
		local label = item and card:FindFirstChildWhichIsA("TextLabel", true)
		if label then
			label.Text = ("%s\n$%d"):format(item.Name or card:GetAttribute("Kind"), item.Price)
		end
	end
	-- the one behind the door
	task.spawn(function()
		while true do
			if not (guard and guard:alive()) then
				local old = guard
				guard = nil
				if old and old.model.Parent then
					task.wait(D.Gone)
					old:remove()
				end
				local spot = room.Doorman
				local ok, made = pcall(People.make, spot.Position, D.Seed, "him")
				if ok and made then
					guard = made
					made.brave = true
					made.model:SetAttribute("Act", "Arms")
					task.wait(1)
					made:face(slab.Position)
				end
			end
			task.wait(10)
		end
	end)
end

function Supplier.init()
	local npc = workspace:WaitForChild("Supplier", 10)
	if not npc then
		return
	end
	stand = npc:FindFirstChild("HumanoidRootPart") or npc.PrimaryPart or npc:FindFirstChildWhichIsA("BasePart", true)
	Use.idle(npc)
	task.spawn(setUpDoor)
	shop.Part = stand
	local look, help = Use.first(Use.prompt(stand, "See what he's got", "Chuy")), Use.first(Use.prompt(stand, "I need some help", "Chuy", 0, Enum.KeyCode.R))
	look.MaxActivationDistance, help.MaxActivationDistance = 7.5, 7.5
	Use.on(look, stand, function(player)
		if player:GetAttribute("OnDuty") then
			Remotes.Say:FireAllClients(npc, "I sell plants, officer. Regular plants.")
			return
		end
		Phone.add(player, "Supplier")
		Counter.show(player, shop)
	end)

	Use.on(help, stand, function(player)
		local function say(line)
			Remotes.Say:FireAllClients(npc, line)
		end
		if player:GetAttribute("OnDuty") then
			say("Help? Call 911. Oh, wait.")
			return
		end
		Help.ask(player, stand, say)
	end)

	sellAll = function(player)
		local total, count = offer(player)
		if count == 0 or not ready(player) then
			return
		end
		Inventory.takeGoods(player, "Can", count)
		Inventory.addCash(player, total, "Sold " .. count .. " cans to the supplier", "crime")
		Protection.crime(player, "sold Redline", "Redline")
		require(script.Parent.Primer).did(player, "sold")
	end

	Phone.onAsk("Supplier", function(player, index)
		if index == 1 then
			Phone.text(player, "Supplier", "Diablo Mart on 7th, by the gas pumps. Steel door in the back. Knock.")
			Remotes.Waypoint:FireClient(player, Supplier.where(player), "Chuy", nil, "light")
		else
			Phone.text(player, "Supplier", ("$%d a can if it's 90 octane. More if it's better. You want real money, sell it on the street."):format(Config.WholesalePrice))
		end
	end)
end

return Supplier
