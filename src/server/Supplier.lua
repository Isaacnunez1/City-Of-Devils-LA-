--[[
	Supplier: Chuy, in the warehouse behind Diablo Freight on 7th. He sells machine crates, seeds,
	soil and empty cans, and takes finished Redline off your hands at a bad price.
	You knock on the steel door at the back of the shop, or pull up to the roll-up gate round the back,
	on Mission, and they let you in or they don't. Inside you load your trunk and let yourself out.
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

-- The door (CityBuilder B.supplier, owner, Dec 19): he's in the warehouse behind Diablo Freight. You knock, a
-- slot slides open, a pair of eyes looks you over, and it's yes or no. Once he knows you it's always yes,
-- unless you bring the cops with you.
local D = Config.BackRoom
local room, door, guard, busy
local gate, outside, gateman, ringing -- the roll-up gate, the spot in front of it, who works it
local refused = {} -- [player] = when the gate said no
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
	return p ~= nil and p.Z > room.KnockSpot:GetAttribute("Wall") and p.Z < 49.4 and math.abs(p.X) < 30
end
-- Where to send somebody who's looking for him: the shop's way in (the gate round the back if they're
-- driving), then the steel door, then him.
function Supplier.where(player)
	if not room then
		return stand and stand.Position
	end
	local root = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local spot = room.Parent
	local p = root and spot.CFrame:PointToObjectSpace(root.Position)
	if p and inside(player) then
		return stand.Position
	elseif p and p.Z > 0 and p.Z < 18 and math.abs(p.X) < spot:GetAttribute("Width") / 2 then
		return room.KnockSpot.Position
	elseif player and player:GetAttribute("InCar") then
		return outside.Position
	end
	return spot.CFrame * Vector3.new(spot:GetAttribute("Door"), spot:GetAttribute("Floor") + 3, 0)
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
-- The gate round the back. Pull up to it (or ring the bell) and whoever's on it looks at who you are on the
-- little camera; the lamp goes green and he rolls it up. It comes down by itself once the way is clear.
local function rolling(list) -- is anybody, or any car, in the gateway?
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local p = root and gate.Curtain.CFrame:PointToObjectSpace(root.Position)
		if p and math.abs(p.X) < 8 and math.abs(p.Z) < 6 then
			return true
		end
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace:FindFirstChild("Cars") }
	return #workspace:GetPartBoundsInBox(CFrame.new(outside.Position.X, 6, list.Z), Vector3.new(D.Gate.Wide, 11, 9), params) > 0
end
local function roll()
	if Doors.isOpen(gate) then
		return
	end
	room.GateLight.Color = Color3.fromRGB(70, 200, 90)
	Doors.set(gate, true)
	task.spawn(function()
		local wall, clear = outside:GetAttribute("Wall"), 0
		task.wait(D.Gate.Open)
		while clear < D.Gate.Clear do
			task.wait(0.5)
			clear = rolling({ Z = wall }) and 0 or clear + 0.5
		end
		Doors.set(gate, false)
		task.wait(1)
		room.GateLight.Color = Color3.fromRGB(190, 40, 30)
	end)
end
local function ring(player)
	if ringing or Doors.isOpen(gate) or inside(player) then
		return
	end
	ringing = true
	Remotes.WorldSound:FireAllClients("Buzzer", room.GateBell.Position)
	task.wait(1)
	local ok, line = Supplier.lets(player)
	if ok then
		line = pick(D.Lines.Gate)
	end
	if player.Parent and Use.near(player, outside, 16) then
		Remotes.Say:FireAllClients(room.GateBell, line) -- (out of the little speaker)
		if ok then
			if gateman and gateman:alive() then
				gateman:face(room.GateButton.Position)
			end
			task.wait(0.9)
			roll()
		else
			refused[player] = os.clock()
		end
	end
	task.wait(1)
	ringing = false
end
-- Somebody at the wheel: no need to get out and ring, coming in or going out.
local function watchGate()
	while true do
		task.wait(0.4)
		if not Doors.isOpen(gate) and not ringing then
			for _, player in Players:GetPlayers() do
				local root = player:GetAttribute("InCar") and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local p = root and outside.CFrame:PointToObjectSpace(root.Position) -- -Z = out to the street
				if p and math.abs(p.X) < D.Gate.Wide / 2 + 1 and math.abs(p.Y) < 12 then
					local speed = root.AssemblyLinearVelocity
					if p.Z > -D.Gate.Out and p.Z < 5.5 and speed.Magnitude < 5 then
						if os.clock() - (refused[player] or -99) > D.Gate.Again then
							task.spawn(ring, player)
							break
						end
					elseif p.Z >= 5.5 and p.Z < 38 and outside.CFrame.LookVector:Dot(speed) > 1.5 then -- inside, rolling at it
						roll()
						break
					end
				end
			end
		end
	end
end
local function worker(spot, seed, look, act) -- somebody who works for him, there for good
	task.spawn(function()
		while true do
			local ok, made = pcall(People.make, spot.Position, seed, "him")
			if ok and made then
				made.brave = true
				made.model:SetAttribute("Act", act)
				task.wait(1)
				made:face(look)
				if act then
					guard = made
				else
					gateman = made
				end
				while made:alive() do
					task.wait(5)
				end
				task.wait(D.Gone)
				if made.model.Parent then
					made:remove()
				end
			end
			task.wait(5)
		end
	end)
end
local function setUpGate()
	gate = room.Gate
	while not gate:HasTag("RollUp") do
		task.wait(0.2)
	end
	Doors.manage(gate)
	local curtain = gate.Curtain
	outside = Instance.new("Part")
	outside.Name, outside.Size, outside.Transparency = "GateSpot", Vector3.one, 1
	outside.Anchored, outside.CanCollide, outside.CanQuery, outside.CanTouch = true, false, false, false
	outside.CFrame = curtain.CFrame * CFrame.new(0, 3.5 - curtain.Size.Y / 2, -6)
	outside:SetAttribute("Wall", curtain.Position.Z)
	outside.Parent = room
	local bell = Use.prompt(room.GateBell, "Ring", "Back gate")
	bell.MaxActivationDistance = 6
	Use.on(bell, room.GateBell, ring)
	local button = Use.prompt(room.GateButton, "Open the gate", "Back gate")
	button.MaxActivationDistance = 5.5
	Use.on(button, room.GateButton, function(player)
		if inside(player) then
			roll()
		end
	end)
	worker(room.Gateman, D.Gate.Seed, curtain.Position)
	task.spawn(watchGate)
end
local function setUpDoor()
	local shop = workspace:WaitForChild("Shops"):FindFirstChild("Diablo Freight")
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
		p:SetAttribute("Wall", shop.CFrame:PointToObjectSpace(slab.Position).Z)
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
	worker(room.Doorman, D.Seed, slab.Position, "Arms") -- the one behind the door
	setUpGate()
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
			Phone.text(player, "Supplier", "Diablo Freight on 7th, across from the gas station. Steel door in the back of the shop, knock. Got a car? Pull up to the gate round the back, on Mission.")
			Remotes.Waypoint:FireClient(player, Supplier.where(player), "Chuy", nil, "light")
		else
			Phone.text(player, "Supplier", ("$%d a can if it's 90 octane. More if it's better. You want real money, sell it on the street."):format(Config.WholesalePrice))
		end
	end)
end

return Supplier
