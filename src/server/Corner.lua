--[[
	Corner: shoes on the wire. Hang a pair over a street and people know you're
	open. They walk up, wait their turn and buy what you've got on you. Better
	shoes bring more of them, and people with more money.

	It cuts both ways: anybody can see the shoes, and anybody can cut them down.
	Gunshots clear the line and the block stays dead for a while.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Remotes = require(script.Parent.Remotes)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)
local Moderation = require(script.Parent.Moderation)
local Supplier = require(script.Parent.Supplier)
local Orders = require(script.Parent.Orders)
local People = require(script.Parent.People)
local Use = require(script.Parent.Use)
local Orgs = require(script.Parent.Orgs)
local Wanted = require(script.Parent.Wanted)

local Corner = {}

local corners = {} -- [spot part] = { spot, address, owner, kind, line, hotUntil, nextAt, shoes, prompts, lookout }
local rng = Random.new()

-- Territory fills this in: how much better buyers pay here.
Corner.worth = function()
	return 1
end

local ASKS = { "You open?", "You got that Redline?", "Yo, what you got?", "Heard you got cans.", "Got %d for me?" }
local THANKS = { "Good looks.", "Appreciate it.", "That's what I'm talking about.", "I'll be back.", "Bet." }
local DRY = { "You're dry? Come on, man.", "Nothing? Then take the shoes down.", "Wasting my time." }
local WEAK = { "That's weak. I need %d or better.", "My engine won't run on that. %d at least." }
local WATCHED = { "Not with that cop looking.", "You see that cop? Wait.", "Nah. That cop sees us." }
local BORED = { "Forget it.", "I ain't got all night.", "Man, I'm gone." }

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

-- A prompt only some people see (the Prompts module on each device hides it from the rest).
local function private(corner, name, onlyFor, notFor, action, object, hold, key, handler)
	local prompt = Use.prompt(corner.spot, action, object, hold, key)
	prompt.Parent = nil
	prompt:SetAttribute("OnlyFor", onlyFor)
	prompt:SetAttribute("NotFor", notFor)
	CollectionService:AddTag(prompt, "Private")
	prompt.Parent = corner.spot
	Use.on(prompt, corner.spot, function(player)
		if (not onlyFor or player.UserId == onlyFor) and player.UserId ~= notFor then
			handler(player)
		end
	end)
	corner.prompts[name] = prompt
end

local function clearPrompts(corner)
	for _, prompt in corner.prompts do
		prompt:Destroy()
	end
	corner.prompts = {}
end

-- The line ------------------------------------------------------------------------
local function place(corner, index)
	local spot = corner.spot.CFrame
	local at = spot * CFrame.new(2 + index * 3, 0, 3.2)
	return Vector3.new(at.X, 0.6, at.Z)
end

local serve

local function shuffle(corner)
	for index, buyer in corner.line do
		if buyer.index ~= index then
			buyer.index = index
			task.spawn(function()
				local person = buyer.person
				local arrived = person:go(place(corner, index))
				if arrived and buyer.index == index and person:alive() then
					person:face(corner.spot.Position)
					buyer.waiting = true
					if index == 1 then
						serve(corner, buyer)
					end
				elseif buyer.index == index and person:alive() and not person.leaving then
					-- couldn't get there
					local now = table.find(corner.line, buyer)
					if now then
						table.remove(corner.line, now)
						person:leave()
						shuffle(corner)
					end
				end
			end)
		end
	end
end

local function drop(corner, buyer)
	local index = table.find(corner.line, buyer)
	if index then
		table.remove(corner.line, index)
		if buyer.prompt then
			buyer.prompt:Destroy()
			buyer.prompt = nil
		end
		shuffle(corner)
	end
end

-- Takes cans that are good enough, weakest first. Returns how many, and the price. look = only says what it would be.
function Corner.sellCans(player, want, least, base, look)
	local good = {}
	for _, entry in Inventory.goods(player) do
		if entry.K == "Can" and (entry.Q or 90) >= least then
			table.insert(good, { key = Goods.key(entry), octane = entry.Q or 90, count = entry.N })
		end
	end
	table.sort(good, function(a, b)
		return a.octane < b.octane
	end)
	local sold, money = 0, 0
	for _, stack in good do
		local n = math.min(stack.count, want - sold)
		if n > 0 then
			sold += look and n or Inventory.takeGoods(player, stack.key, n)
			money += Supplier.canPrice(base, stack.octane) * n
		end
	end
	return sold, money
end

local function sell(corner, buyer, player)
	if corner.owner ~= player or corner.line[1] ~= buyer or not buyer.waiting or buyer.served then
		return
	end
	local person = buyer.person
	if Goods.count(Inventory.goods(player), "Can") == 0 then
		buyer.served = true
		person:say(pick(DRY))
		drop(corner, buyer)
		person:leave()
		return
	end
	if Wanted.copSees(player) then
		person:say(pick(WATCHED))
		corner.hotUntil = math.max(corner.hotUntil, os.clock() + 6)
		return -- they wait, if you do
	end
	local sold, money = Corner.sellCans(player, buyer.want, buyer.least, buyer.pay)
	if sold == 0 then
		person:say(pick(WEAK):format(buyer.least))
		return -- they'll give you a minute to find something better
	end
	buyer.served = true
	Inventory.addCash(player, money, "Sold " .. sold .. " cans at " .. corner.address, "crime")
	Protection.crime(player, "sold Redline", "Redline")
	local Primer = require(script.Parent.Primer)
	Primer.did(player, "sold")
	Primer.did(player, "corner")
	person:face(player.Character.HumanoidRootPart.Position)
	if buyer.customer and Orders.meet(player, buyer.customer) then
		person:say("Take my number.")
	else
		person:say(pick(THANKS))
	end
	task.wait(0.7)
	drop(corner, buyer)
	person:leave()
end

function serve(corner, buyer)
	local person = buyer.person
	person:say(pick(ASKS):format(buyer.want))
	local words = ("Sell %d %s"):format(buyer.want, buyer.want == 1 and "can" or "cans")
	local function terms() -- what they'd really pay you for what's in your pockets
		local n, money = 0, 0
		if corner.owner then
			n, money = Corner.sellCans(corner.owner, buyer.want, buyer.least, buyer.pay, true)
		end
		if n == 0 then
			return buyer.least > 0 and "Wants " .. buyer.least .. " octane or better" or "You're out of cans"
		end
		return "$" .. money .. (n < buyer.want and " for the " .. n .. " you got" or "")
	end
	local prompt = Use.first(Use.prompt(person.root, words, terms(), 0.4))
	prompt.Parent = nil
	prompt:SetAttribute("OnlyFor", corner.owner and corner.owner.UserId or 0)
	CollectionService:AddTag(prompt, "Private")
	prompt.Parent = person.root
	buyer.prompt = prompt
	task.spawn(function()
		while prompt.Parent do
			task.wait(1)
			local now = terms()
			if prompt.ObjectText ~= now then
				prompt.ObjectText = now
			end
		end
	end)
	Use.on(prompt, person.root, function(player)
		sell(corner, buyer, player)
	end)
	task.delay(Config.BuyerPatience, function()
		if corner.line[1] == buyer and not buyer.served and person:alive() and not person.leaving then
			person:say(pick(BORED))
			drop(corner, buyer)
			person:leave()
		end
	end)
end

local function newBuyer(corner)
	local shoes = Items[corner.kind].Shoes
	local customer = rng:NextNumber() < 0.3 and Orders.stranger(corner.owner) or nil
	local buyer = {
		want = rng:NextInteger(shoes.Want[1], shoes.Want[2]),
		least = shoes.Octane,
		pay = math.floor(shoes.Pay * rng:NextNumber(0.9, 1.12) * Corner.worth(corner.owner, corner.spot) + 0.5),
		customer = customer,
	}
	table.insert(corner.line, buyer)
	local ok, person = pcall(People.make, People.hiddenCorner(corner.spot.Position, 60, 200), customer and Config.Customers[customer].Looks)
	local index = table.find(corner.line, buyer)
	if not ok or not index or not corner.owner then
		if index then
			table.remove(corner.line, index)
		end
		if ok then
			person:remove()
		end
		return
	end
	buyer.person = person
	person.onScare = function()
		drop(corner, buyer)
	end
	person.onFall = person.onScare
	shuffle(corner)
end

-- Out of cans (owner, Dec 19): they're told, the line goes home and nobody new walks up until
-- they're back with something to sell.
-- stocked: is there something to sell here, and are there any cans at all (even too weak)?
local function stocked(corner)
	local least, any = Items[corner.kind].Shoes.Octane, false
	for _, entry in Inventory.goods(corner.owner) do
		if entry.K == "Can" then
			any = true
			if (entry.Q or 90) >= least then
				return true, true
			end
		end
	end
	return false, any
end

-- Everybody in line goes home.
local function sendHome(corner, line)
	for _, buyer in table.clone(corner.line) do
		if not buyer.served then
			buyer.served = true
			drop(corner, buyer)
			if buyer.person then
				if line then
					buyer.person:say(line)
					line = nil
				end
				buyer.person:leave()
			end
		end
	end
end

local function checkStock(corner)
	local good, any = stocked(corner)
	if good == not corner.dry then
		return
	end
	corner.dry = not good
	if good then
		corner.nextAt = os.clock() + rng:NextNumber(5, 9)
		Remotes.notify(corner.owner, "You got Redline again. Buyers are on their way.")
		return
	end
	Remotes.notify(corner.owner, any and ("What you got left is too weak for this corner. They want %d octane or better, so nobody else is coming."):format(Items[corner.kind].Shoes.Octane)
		or "You're out of Redline. Nobody else is coming till you bring more cans. Your shoes stay up.")
	sendHome(corner, pick(DRY))
end

-- The shoes -----------------------------------------------------------------------
local function hangModel(corner, player)
	local look = ServerStorage.CityAssets:FindFirstChild(corner.kind)
	local model = Instance.new("Model")
	model.Name = "Shoes"
	local knot = Instance.new("Part")
	knot.Size = Vector3.new(0.16, 0.16, 0.3)
	knot.Color = Color3.fromRGB(196, 190, 178)
	local org = Orgs.of(player)
	if org then -- laces in the crew's colour (Marks)
		knot.Color = require(script.Parent.Marks).color(org)
	end
	knot.Material = Enum.Material.Fabric
	knot.Anchored = true
	knot.CanCollide, knot.CanTouch, knot.CanQuery = false, false, false
	knot.Parent = model
	model.PrimaryPart = knot
	local over = corner.spot:GetAttribute("Wire")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local turn = CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
	knot.CFrame = CFrame.new(root and root.Position + Vector3.new(0, 2, 0) or over) * turn
	local function hang(part, offset)
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, false, true
		part.CFrame = knot.CFrame * offset
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = knot, part
		weld.Parent = part
		part.Parent = model
	end
	for _, side in { -1, 1 } do
		local long = side == 1 and 1.5 or 2.1
		local lace = Instance.new("Part")
		lace.Size = Vector3.new(0.05, long, 0.05)
		lace.Color, lace.Material = knot.Color, knot.Material
		hang(lace, CFrame.new(side * 0.12, -long / 2, 0))
		local shoe = look and look:Clone() or Instance.new("Part")
		shoe.Name = "Shoe"
		hang(shoe, CFrame.new(side * 0.3, -long - 0.45, 0) * CFrame.Angles(math.rad(-52), math.rad(side * 24), 0))
	end
	model.Parent = corner.spot
	-- one good throw
	local up = CFrame.new((knot.Position + over) / 2 + Vector3.new(0, 7, 0)) * CFrame.Angles(2, 1, 0)
	TweenService:Create(knot, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = up }):Play()
	task.delay(0.45, function()
		TweenService:Create(knot, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(over) * turn }):Play()
	end)
	corner.shoes = model
end

local closed

local function close(corner)
	for _, buyer in table.clone(corner.line) do
		if buyer.prompt then
			buyer.prompt:Destroy()
		end
		if buyer.person then
			buyer.person:leave()
		end
	end
	corner.line = {}
	if corner.lookout then
		corner.lookout:leave()
		corner.lookout = nil
	end
	if corner.shoes then
		corner.shoes:Destroy()
		corner.shoes = nil
	end
	corner.owner, corner.kind = nil, nil
	corner.spot:SetAttribute("OwnerId", nil)
	closed(corner)
end

local SIDES = { "north", "east", "south", "west" }
local function direction(from, to)
	local way = to - from
	local angle = math.deg(math.atan2(way.X, -way.Z)) % 360
	return SIDES[math.floor((angle + 45) / 90) % 4 + 1]
end

-- A lookout's shout. Cops will come through here too.
function Corner.warn(corner, position, what)
	local lookout = corner.lookout
	if not lookout or not lookout:alive() or os.clock() < (corner.quiet or 0) then
		return
	end
	corner.quiet = os.clock() + 15
	local text = what .. ", " .. direction(corner.spot.Position, position) .. " side!"
	lookout:face(position)
	Remotes.Say:FireAllClients(lookout.model, text, 140)
end

local function postLookout(corner, player)
	if corner.lookout then
		return
	end
	if not Orgs.payFor(player, Config.LookoutPrice, "Paid a lookout") then
		Remotes.notify(player, "$" .. Config.LookoutPrice .. ", cash. You're short.")
		return
	end
	local person = People.make(People.hiddenCorner(corner.spot.Position, 50, 160))
	if corner.owner ~= player then
		person:remove()
		return
	end
	corner.lookout = person
	corner.seen = {}
	person.brave = true -- it's his job
	person.onFall = function()
		if corner.lookout == person then
			corner.lookout = nil
			Remotes.notify(player, "Your lookout got dropped.")
		end
	end
	Remotes.notify(player, "He's on his way.")
	task.spawn(function()
		local at = corner.spot.CFrame * CFrame.new(-9, 0, 2)
		person:go(Vector3.new(at.X, 0.6, at.Z))
		person:say("I got eyes on it.")
		local off = os.clock() + Config.DayLengthMinutes * 60
		while corner.lookout == person and person:alive() and os.clock() < off do
			for _, other in Players:GetPlayers() do
				local root = other ~= corner.owner and not Orgs.same(other, corner.owner) and other.Character and other.Character:FindFirstChild("HumanoidRootPart")
				local far = root and (root.Position - person.root.Position).Magnitude or math.huge
				if far < 85 then
					local tool = other.Character:FindFirstChildOfClass("Tool")
					if tool and tool:GetAttribute("IsGun") then
						Corner.warn(corner, root.Position, "Yo! Somebody strapped")
					elseif not corner.seen[other] and far < 60 then
						corner.seen[other] = true
						Corner.warn(corner, root.Position, "Ay, somebody coming")
					end
				elseif far > 120 then
					corner.seen[other] = nil
				end
			end
			task.wait(0.7)
		end
		if corner.lookout == person and person:alive() then
			corner.lookout = nil
			person:say("That's my shift. I'm out.")
			person:leave()
		end
	end)
end

-- The corner stays yours while the shoes are up; whether you're selling is up to you (owner, Dec 19).
local function sellingPrompt(corner)
	if corner.prompts.selling then
		corner.prompts.selling:Destroy()
	end
	local on = corner.selling
	private(corner, "selling", corner.owner.UserId, nil, on and "Stop selling" or "Start selling", on and "You're open" or "You're closed", 0.3, Enum.KeyCode.F, function(player)
		if corner.owner ~= player then
			return
		end
		corner.selling = not corner.selling
		if corner.selling then
			corner.dry = not stocked(corner)
			corner.nextAt = os.clock() + rng:NextNumber(4, 8)
			Remotes.notify(player, corner.dry and "You're open, but you got no Redline on you that they'd buy. Nobody's coming till you do." or "You're open. Buyers are on their way.")
		else
			sendHome(corner, "Closed? Aight.")
			Remotes.notify(player, "You quit selling. Nobody's coming till you start again. The corner's still yours.")
		end
		sellingPrompt(corner)
	end)
end

local function opened(corner)
	clearPrompts(corner)
	local owner = corner.owner
	local name = Items[corner.kind].Name
	sellingPrompt(corner)
	private(corner, "down", owner.UserId, nil, "Take your shoes down", name, 1.5, Enum.KeyCode.E, function(player)
		if corner.owner == player then
			if Inventory.addGoods(player, corner.kind, 1) == 0 then
				Remotes.notify(player, "You can't carry any more.")
				return
			end
			close(corner)
		end
	end)
	private(corner, "lookout", owner.UserId, nil, "Post a lookout", "$" .. Config.LookoutPrice .. " for the day", 0.6, Enum.KeyCode.R, function(player)
		if corner.owner == player then
			postLookout(corner, player)
		end
	end)
	private(corner, "cut", nil, owner.UserId, "Cut the shoes down", "Somebody's corner", 4, Enum.KeyCode.E, function(player)
		local victim = corner.owner
		if not victim or victim == player then
			return
		elseif Orgs.same(player, victim) then
			Remotes.notify(player, "That's one of yours.")
			return
		end
		Protection.crime(player, "cut somebody's shoes down", "Theft")
		Moderation.log("Corner", player.Name .. " cut down " .. victim.Name .. "'s shoes at " .. corner.address)
		close(corner)
		Remotes.notify(victim, "Somebody cut your shoes down. " .. corner.address .. ".")
		Remotes.notify(player, "That corner's open.")
	end)
end

function closed(corner)
	clearPrompts(corner)
	private(corner, "hang", nil, nil, "Hang your shoes", corner.address, 1.2, Enum.KeyCode.E, function(player)
		if corner.owner then
			return
		end
		for _, other in corners do
			if other.owner == player then
				Remotes.notify(player, "You already got shoes up. " .. other.address .. ".")
				return
			end
		end
		local best
		for _, kind in Config.Shoes do
			if Goods.count(Inventory.goods(player), kind) > 0 then
				best = kind
			end
		end
		if not best then
			Remotes.notify(player, "You need a pair of shoes to throw up there.")
			return
		elseif Wanted.copSees(player) then
			Remotes.notify(player, "Not with a cop looking right at you. Wait till they walk off.")
			return
		end
		Inventory.takeGoods(player, best, 1)
		Protection.crime(player, "opened a corner", "Corner")
		corner.owner, corner.kind, corner.line = player, best, {}
		corner.selling, corner.awayAt = true, nil
		corner.nextAt = os.clock() + 7
		corner.spot:SetAttribute("OwnerId", player.UserId)
		hangModel(corner, player)
		opened(corner)
		corner.dry = not stocked(corner)
		if corner.dry then
			Remotes.notify(player, "Shoes are up, but you got no Redline on you that they'd buy. Nobody's coming till you do.")
			return
		end
		Remotes.notify(player, Wanted.covered(corner.spot.Position) and "Shoes are up. That camera sees every sale here, so keep your face covered." or "Shoes are up. Word gets around.")
	end)
end

-- Whose shoes are up on this block (nil = nobody's), and where.
function Corner.holder(hood)
	for spot, corner in corners do
		if Hoods.at(spot.Position) == hood then
			return corner.owner, corner
		end
	end
	return nil
end

function Corner.spot(hood)
	for spot in corners do
		if Hoods.at(spot.Position) == hood then
			return spot
		end
	end
	return nil
end

-- A cop is standing here: lookouts call it, and nobody buys in front of them.
function Corner.police(position)
	for _, corner in corners do
		local away = corner.owner and (corner.spot.Position - position).Magnitude or math.huge
		if away < 85 then
			Corner.warn(corner, position, "Cops")
		end
		if away < 42 then
			corner.hotUntil = math.max(corner.hotUntil, os.clock() + 8)
			for i = #corner.line, 1, -1 do
				local buyer = corner.line[i]
				if buyer.person and not buyer.person.leaving then
					buyer.person:leave(11)
					drop(corner, buyer)
				end
			end
		end
	end
end

-- Gives the shoes back when you leave the game.
function Corner.leaving(player)
	for _, corner in corners do
		if corner.owner == player then
			Inventory.addGoods(player, corner.kind, 1)
			close(corner)
		end
	end
end

function Corner.init()
	local spots = workspace:WaitForChild("ShoeSpots", 10)
	if not spots then
		return
	end
	for _, spot in spots:GetChildren() do
		local corner = { spot = spot, address = spot:GetAttribute("Address") or spot.Name, line = {}, prompts = {}, hotUntil = 0, nextAt = 0 }
		corners[spot] = corner
		closed(corner)
	end

	People.onDanger(function(position, range)
		for _, corner in corners do
			if corner.owner and (corner.spot.Position - position).Magnitude < range + 20 then
				local now = os.clock()
				if corner.hotUntil < now then
					Remotes.notify(corner.owner, "The block's hot. Nobody's coming till it cools off.")
				end
				corner.hotUntil = now + Config.CornerHotSeconds
			end
		end
	end)

	task.spawn(function()
		while true do
			local now = os.clock()
			for _, corner in corners do
				local owner = corner.owner
				local there = owner and Use.alive(owner) and not owner:GetAttribute("Inside") and Use.near(owner, corner.spot, 60)
				if there then
					corner.awayAt = nil
					if corner.selling then
						checkStock(corner)
					end
				elseif owner then -- you walked off: nobody stands around waiting for you
					corner.awayAt = corner.awayAt or now
					if #corner.line > 0 and now - corner.awayAt > Config.CornerAwaySeconds then
						sendHome(corner, pick(BORED))
					end
				end
				if there and corner.selling and not corner.dry and now > corner.hotUntil and now > corner.nextAt then
					local shoes = Items[corner.kind].Shoes
					if #corner.line < shoes.Line then
						corner.nextAt = now + rng:NextNumber(shoes.Every[1], shoes.Every[2])
						task.spawn(newBuyer, corner)
					end
				end
			end
			task.wait(0.5)
		end
	end)
end

return Corner
