--[[
	GunRun: buying guns by the case out in the desert and selling them one at a time in the city.
	Data and lines: Shared.Iron.
	  * Hollis gets your number once you've carried a gun for a while (Iron.First) and you're past
	    new-player protection. He stands at his table at Sol Seco (part tagged HollisSpot) while anybody
	    is near, and only sells to people who have his number and aren't wanted.
	  * A case goes in your pockets as boxed guns (Box<gun> goods); bring a car for more than one.
	  * While you have boxed guns (in your pockets or any of your trunks), somebody texts now and then
	    (contact Iron) wanting one of the kinds you have, at a ground-floor door in the city. They come
	    outside when you get close. Hand it over: dirty cash, and the crime GunSale.
	  * "Unbox" in your pockets turns one into a real gun (Stores.uses.Gun), if you have a free hand.
	Saved as data.Iron = { Seen, Met } (os.time()).
	Test hooks: GunRun.meet(player), GunRun.order(player), GunRun.state(player).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Items = require(ReplicatedStorage.Shared.Items)
local Iron = require(ReplicatedStorage.Shared.Iron)
local Data = require(script.Parent.Data)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Moderation = require(script.Parent.Moderation)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Police = require(script.Parent.Police)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Stores = require(script.Parent.Stores)
local Use = require(script.Parent.Use)
local Wanted = require(script.Parent.Wanted)

local GunRun = {}

local L = Iron.Lines
local FLAT = Vector3.new(1, 0, 1)
local SEED = 8820 -- always the same face and clothes
local rng = Random.new()
local hollis -- his body, while somebody is close
local active = {} -- [player] = { case, door, address, pay, deadline, person, prompt, done }
local nextAt = {} -- [player] = os.clock() of the next text

local CASE = {} -- [box item] = its case in Iron.Cases
for _, case in Iron.Cases do
	CASE[case.Box] = case
	Police.ILLEGAL[case.Box] = true -- searches take them like Redline
end

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function recordOf(player)
	local data = Data.get(player)
	if not data then
		return nil
	end
	data.Iron = data.Iron or {}
	return data.Iron
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function spot()
	return CollectionService:GetTagged("HollisSpot")[1]
end

-- How many boxed guns of each kind they have: pockets and every trunk of theirs.
local function boxes(player)
	local have = {}
	local function count(list)
		for _, entry in list or {} do
			if CASE[entry.K] then
				have[entry.K] = (have[entry.K] or 0) + entry.N
			end
		end
	end
	count(Inventory.goods(player))
	local data = Data.get(player)
	for _, record in data and data.Cars or {} do
		count(record.Trunk and record.Trunk.Items)
	end
	return have
end

local function carriesGun(player)
	for _, record in Inventory.weapons(player) do
		if not Inventory.isDuty(record) and Items[record.Kind] and not Items[record.Kind].Melee then
			return true
		end
	end
	return false
end

local function showHollis(player)
	local s = spot()
	if s then
		Remotes.Waypoint:FireClient(player, s.Position + Vector3.new(0, 3, 0), "Hollis", 900, "light")
	end
end

-- Hollis's table ------------------------------------------------------------------------------
local function buy(player, case)
	if not hollis then
		return
	end
	if Inventory.room(player, case.Box) < case.N then
		hollis:say(pick(L.Full))
		return
	elseif Inventory.cash(player) < case.Price then
		hollis:say(pick(L.Broke))
		return
	end
	if not Inventory.takeCash(player, case.Price, "Hollis: a case of " .. Items[case.Gun].Name) then
		hollis:say(pick(L.Broke))
		return
	end
	local got = Inventory.addGoods(player, case.Box, case.N)
	if got < case.N then -- (shouldn't happen: room was checked) give the difference back
		Inventory.addCash(player, math.floor(case.Price * (case.N - got) / case.N), "Hollis: short a box")
	end
	hollis.model:SetAttribute("Act", "Carry")
	task.delay(2.5, function()
		if hollis and hollis.model.Parent then
			hollis.model:SetAttribute("Act", "Arms")
		end
	end)
	hollis:say(pick(L.Sold))
	Moderation.log("Guns", ("Bought a case of %d %s from Hollis for $%d"):format(got, Items[case.Gun].Name, case.Price), player)
end

local function talk(player, torso)
	if not Protection.isProtected(player) and carriesGun(player) then
		GunRun.meet(player) -- you came all the way out here, and not empty-handed
	end
	if not Phone.has(player, "Hollis") or Protection.isProtected(player) then
		hollis:say(pick(L.Stranger))
		return
	elseif Wanted.level(player) > 0 then
		hollis:say(L.Wanted)
		return
	end
	local choices = {}
	for _, case in Iron.Cases do
		local name = Items[case.Gun].Name
		table.insert(choices, { case.Box, ("A case of %d %s%s. $%d"):format(case.N, name, name:sub(-1) == "s" and "" or "s", case.Price) })
	end
	table.insert(choices, { "bye", "Nothing" })
	Dialog.open(player, torso, "Hollis", pick(L.Greet) .. " " .. L.Pick, choices, function(key)
		if CASE[key] then
			buy(player, CASE[key])
		elseif hollis then
			hollis:say(pick(L.Bye))
		end
	end)
end

local function needed()
	local s = spot()
	if not s then
		return false
	end
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and ((root.Position - s.Position) * FLAT).Magnitude < Iron.Near then
			return true
		end
	end
	return false
end

local function body()
	local want = needed()
	if want and not (hollis and hollis:alive() and hollis.model.Parent) then
		local s = spot()
		local ok, made = pcall(People.make, s.Position + Vector3.new(0, 2.5, 0), SEED, "him")
		if not ok or not made then
			return
		end
		hollis = made
		made.model:SetAttribute("Act", "Arms")
		local root = made.root
		task.delay(1, function()
			if hollis == made then
				made:face(s.Position + s.CFrame.LookVector * 10)
			end
		end)
		local prompt = Use.first(Use.prompt(root, "Talk", "Hollis", 0.4))
		prompt.MaxActivationDistance = 7
		Use.on(prompt, root, function(player)
			if hollis == made then
				made:face(rootOf(player).Position)
				talk(player, root)
			end
		end)
	elseif not want and hollis then
		if hollis.model.Parent then
			hollis.model:Destroy()
		end
		hollis = nil
	end
end

-- Buyers in the city ---------------------------------------------------------------------------
local function finish(player, order)
	order.done = true
	if active[player] == order then
		active[player] = nil
		nextAt[player] = os.clock() + rng:NextNumber(Iron.Every[1], Iron.Every[2])
	end
	if player.Parent then
		Remotes.Waypoint:FireClient(player, nil, Config.Contacts.Iron.Name)
	end
	if order.prompt then
		order.prompt:Destroy()
	end
end

local function handOver(player, order)
	local person = order.person
	if order.done or not person or not person:alive() then
		return
	end
	local box = order.case.Box
	local entry
	for _, e in Inventory.goods(player) do
		if e.K == box then
			entry = e
			break
		end
	end
	if not entry then
		local any = false
		for _, e in Inventory.goods(player) do
			any = any or CASE[e.K] ~= nil
		end
		person:say(any and L.Wrong:format(Items[order.case.Gun].Name) or L.Empty)
		return
	end
	if Inventory.takeGoods(player, Goods.key(entry), 1) < 1 then
		return
	end
	Inventory.addCash(player, order.pay, "Sold a " .. Items[order.case.Gun].Name, "crime")
	Protection.crime(player, "selling guns", "GunSale")
	Moderation.log("Guns", ("Sold a %s for $%d"):format(Items[order.case.Gun].Name, order.pay), player)
	person.model:SetAttribute("Act", "Carry")
	person:say(pick(L.Got))
	finish(player, order)
	task.delay(1.5, function()
		if person:alive() then
			person:leave()
		end
	end)
end

-- They come outside when you're getting close.
local function comeOut(player, order)
	local front = order.door.CFrame * CFrame.new(1.5, 0, -7)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { workspace.Homes, workspace.People }
	local floor = workspace:Raycast(Vector3.new(front.X, order.door.Position.Y + 1, front.Z), Vector3.new(0, -14, 0), params)
	local ok, person = pcall(People.make, floor and floor.Position or Vector3.new(front.X, 0.6, front.Z), rng:NextInteger(1, 1e6))
	if not ok or not person then
		return
	elseif order.done then
		person:remove()
		return
	end
	order.person = person
	person:face((front * CFrame.new(0, 0, -10)).Position)
	local prompt = Use.first(Use.prompt(person.root, "Hand over the " .. Items[order.case.Gun].Name, Config.Contacts.Iron.Name, 0.8))
	prompt.Parent = nil
	prompt:SetAttribute("OnlyFor", player.UserId)
	CollectionService:AddTag(prompt, "Private")
	prompt.Parent = person.root
	order.prompt = prompt
	Use.on(prompt, person.root, function(who)
		if who == player then
			handOver(player, order)
		end
	end)
	person.onScare = function()
		if not order.done then
			Phone.text(player, "Iron", L.Scared)
			finish(player, order)
		end
	end
	person.onFall = function()
		finish(player, order)
	end
end

function GunRun.order(player)
	local root = rootOf(player)
	if active[player] or not root then
		return false
	end
	local kinds = {}
	for box, n in boxes(player) do
		if n > 0 then
			table.insert(kinds, CASE[box])
		end
	end
	if #kinds == 0 then
		return false
	end
	local near, far = {}, {}
	for _, door in workspace.Homes:GetChildren() do
		if door.Position.Y < 6.5 and door:GetAttribute("Size") ~= "Warehouse" and not door:GetAttribute("Out") then -- ground floor, in the city
			local away = ((door.Position - root.Position) * FLAT).Magnitude
			if away > Iron.Far then
				table.insert(away < 700 and near or far, door)
			end
		end
	end
	local doors = #near > 0 and near or far
	if #doors == 0 then
		return false
	end
	local case = pick(kinds)
	local door = pick(doors)
	local order = {
		case = case, door = door, address = door:GetAttribute("Address") or "the corner",
		pay = rng:NextInteger(case.Pay[1], case.Pay[2]), deadline = os.clock() + Iron.Within,
	}
	active[player] = order
	Phone.add(player, "Iron")
	local words = pick(L.Want):format(Items[case.Gun].Name, order.pay, order.address)
	if not Phone.offer(player, "Iron", words) then
		Phone.text(player, "Iron", words) -- (only a test gets here: think() asks Phone.ready first)
	end
	Remotes.Waypoint:FireClient(player, door.Position, Config.Contacts.Iron.Name, Iron.Within, "light")
	return true
end

-- Every few seconds for each player: Hollis's first text, buyers, buyers giving up.
local function think(player)
	local r = recordOf(player)
	if not r then
		return
	end
	local order = active[player]
	if order then
		local root = rootOf(player)
		if os.clock() > order.deadline then
			if order.person then
				Phone.text(player, "Iron", L.Gave)
			end
			finish(player, order)
			if order.person and order.person:alive() then
				order.person:leave()
			end
		elseif not order.person and not order.coming and root and ((root.Position - order.door.Position) * FLAT).Magnitude < 120 then
			order.coming = true
			task.spawn(comeOut, player, order)
		end
	elseif os.clock() >= (nextAt[player] or math.huge) then
		nextAt[player] = os.clock() + 10
		if not Protection.isProtected(player) and Phone.ready(player, "Hollis") and GunRun.order(player) then
			nextAt[player] = os.clock() + rng:NextNumber(Iron.Every[1], Iron.Every[2])
		end
	end
end

-- Unboxing one for yourself.
local function unbox(player, kind)
	local def = Items[kind]
	if not def or not def.Gun then
		return
	elseif Inventory.weaponCount(player) >= Config.MaxWeapons then
		Remotes.notify(player, L.Hands)
		return
	elseif Inventory.takeGoods(player, kind, 1) < 1 then
		return
	end
	if Inventory.addWeapon(player, def.Gun, Items[def.Gun].StartAmmo or 0) then
		Remotes.notify(player, L.Unboxed)
	else
		Inventory.addGoods(player, kind, 1) -- no hands after all: back in the box
	end
end

function GunRun.meet(player)
	local r = recordOf(player)
	if r and Phone.add(player, "Hollis") then
		r.Met = os.time()
		Phone.later(player, "Hollis", L.Hello, "Hollis")
		return true
	end
	return false
end

function GunRun.state(player)
	local order = active[player]
	local have = {}
	for box, n in boxes(player) do
		table.insert(have, box .. "=" .. n)
	end
	return ("hollis %s, body %s, boxes {%s}, order %s"):format(tostring(Phone.has(player, "Hollis")), tostring(hollis ~= nil),
		table.concat(have, ","), order and ("%s at %s $%d, person %s"):format(order.case.Gun, order.address, order.pay, tostring(order.person ~= nil)) or "none")
end

function GunRun.setup(player)
	nextAt[player] = os.clock() + rng:NextNumber(Iron.Every[1], Iron.Every[2])
end

function GunRun.cleanup(player)
	local order = active[player]
	if order then
		order.done = true
		if order.person then
			order.person:leave()
		end
	end
	active[player], nextAt[player] = nil, nil
end

function GunRun.init()
	Stores.uses.Gun = unbox
	table.insert(Phone.working, function(player)
		local order = active[player]
		return order ~= nil and order.person ~= nil
	end)
	Phone.onAsk("Hollis", function(player, index)
		if index == 1 then
			Phone.text(player, "Hollis", L.Where)
			showHollis(player)
		else
			Phone.text(player, "Hollis", L.Prices)
		end
	end)
	Phone.onAsk("Iron", function(player)
		local order = active[player]
		if order then
			Phone.text(player, "Iron", L.Still:format(order.address, Items[order.case.Gun].Name))
			Remotes.Waypoint:FireClient(player, order.door.Position, Config.Contacts.Iron.Name, math.max(order.deadline - os.clock(), 10), "light")
		else
			Phone.text(player, "Iron", L.Busy)
		end
	end)
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(think, player)
				if not ok then
					warn("GunRun: " .. tostring(err))
				end
			end
			local ok, err = pcall(body)
			if not ok then
				warn("GunRun body: " .. tostring(err))
			end
			task.wait(3)
		end
	end)
end

return GunRun
