--[[
	Primer: learning the game from your phone and the street (data: Shared.Primer).
	  * The first hour is a story (Primer.Story): data.Primer.Step is where you are in it, Done once
	    it's over. Each step has a check in DONE and a place in MARK (the light in the sky, and
	    Maps). Primer.did(player, "ate" or "sold") is how other modules say something happened.
	    Player attribute GuideNow = "title|what to do", for the top of the Guide app. Attribute
	    Story = the step you're on, nil once it's over: while it's set, Chuy shows only the starter
	    gear (Config.StarterGear) and the phone only the apps you need (LATER in Client.Phone).
	  * After it, Nene puts you on to the rest of the city one thing at a time (Primer.Later).
	  * The Guide app's pages: some open from the start, the rest when you reach them
	    (player attribute GuidePages = the open ones, comma-separated).
	  * Hints: the client shows one line under a prompt you've never used, and tells us when you
	    use it (Remotes.Primer "used", kind). Player attribute PrimerUsed = the kinds you've used.
	Saved as data.Primer = { Step, Done, Did = { ate, sold }, Told = { [later id] = true },
	Pages = { [id] = true }, Used = { [kind] = true } }.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Items = require(ReplicatedStorage.Shared.Items)
local Primer = require(ReplicatedStorage.Shared.Primer)
local Data = require(script.Parent.Data)
local Inventory = require(script.Parent.Inventory)
local Phone = require(script.Parent.Phone)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)

local Server = {}

local CONTACT = Primer.Contact
local BETO = Vector3.new(24, 0.6, 47) -- Server.Deliveries SPOT
local START = CFrame.lookAt(Vector3.new(41, 4.6, 48.4), Vector3.new(24, 4.6, 47))
local SMALL = 80 -- a room this cheap (dollars a day) is the one she sends you to
local marks = {} -- [player] = { where the light is, the door or shop it's for }
local rich = {} -- [player] = the step they've been told they can afford
local laterAt = {} -- [player] = when Nene has something new

local function stateOf(player)
	local data = Data.get(player)
	if not data then
		return nil
	end
	data.Primer = data.Primer or {}
	local s = data.Primer
	s.Pages = s.Pages or {}
	s.Used = s.Used or {}
	s.Did = s.Did or {}
	s.Told = s.Told or {}
	return s, data
end

local function publish(player, s)
	local pages, used = {}, {}
	for _, page in Primer.Pages do
		if not page.Open or s.Pages[page.Id] then
			table.insert(pages, page.Id)
		end
	end
	for kind in s.Used do
		table.insert(used, kind)
	end
	player:SetAttribute("GuidePages", table.concat(pages, ","))
	player:SetAttribute("PrimerUsed", table.concat(used, ","))
end


-- What opens each page that isn't open from the start.
local OPENS = {
	home = function(player)
		return player:GetAttribute("Home") ~= nil
	end,
	dirty = function(player)
		return (player:GetAttribute("Dirty") or 0) > 0
	end,
	cops = function(player)
		return (player:GetAttribute("Wanted") or 0) > 0 or player:GetAttribute("Jailed") ~= nil
	end,
	guns = function(player)
		return Phone.has(player, "BlackMarket")
	end,
	fair = function(player)
		return player:GetAttribute("Protected") == false
	end,
	done = function(player, data) -- the first day's over
		return data.Primer ~= nil and data.Primer.Done == true
	end,
	car = function(player, data)
		return data.Cars ~= nil and #data.Cars > 0
	end,
}

-- The story ------------------------------------------------------------------------------------
local STEP = {}
for i, step in Primer.Story do
	STEP[step.Id] = i
end

local function money(player)
	return Inventory.bank(player) + Inventory.cash(player)
end

local function holding(player, kind)
	return Goods.count(Inventory.goods(player), kind)
end

-- A machine that passes the test, set down at one of their places (or, with pockets, still boxed up).
local function machine(player, data, test, pockets)
	for _, home in data.Homes or {} do
		for _, record in home.Machines or {} do
			if test(record.K, record.S or {}) then
				return true
			end
		end
	end
	if pockets then
		for _, entry in Inventory.goods(player) do
			if test(entry.K, {}) then
				return true
			end
		end
	end
	return false
end
local function grows(kind)
	return Items[kind] ~= nil and Items[kind].Grow ~= nil
end
local function is(wanted)
	return function(kind)
		return kind == wanted
	end
end

local DONE = {
	beto = function(player, data)
		return data.Courier.N > 0 or holding(player, "Parcel") > 0
	end,
	boxes = function(player, data)
		return data.Courier.N >= Config.ParcelHand or data.Courier.N > 0 and holding(player, "Parcel") == 0
	end,
	eat = function(_, _, s)
		return s.Did.ate == true
	end,
	save = function(player, data)
		return money(player) >= 150 or #(data.Homes or {}) > 0
	end,
	rent = function(_, data)
		return #(data.Homes or {}) > 0
	end,
	gear = function(player, data)
		return machine(player, data, grows) or machine(player, data, grows, true) and holding(player, "Seeds") > 0
			and holding(player, "Soil") + holding(player, "RichSoil") > 0
	end,
	plant = function(player, data)
		return holding(player, "Pods") > 0 or machine(player, data, function(kind, state)
			return grows(kind) and state.Seed and ((state.W or 0) > 0 or (state.G or 0) > 0)
		end)
	end,
	press = function(player, data)
		return machine(player, data, is("Press"), true) and machine(player, data, is("CanningBench"), true)
			and (holding(player, "EmptyCan") > 0 or holding(player, "Can") > 0)
	end,
	cans = function(player)
		return holding(player, "Can") > 0
	end,
	sell = function(_, _, s)
		return s.Did.sold == true
	end,
}
-- Being this far means everything before it is behind you, whatever order you did it in.
local SOLID = { "boxes", "rent", "gear", "plant", "press", "sell" }

local function nearest(player, list, test)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local best, at = nil, math.huge
	for _, thing in root and list or {} do
		local part = thing:IsA("BasePart") and thing or nil
		local far = part and (part.Position - root.Position).Magnitude or math.huge
		if far < at and test(part) then
			best, at = part, far
		end
	end
	return best
end
local function beto(player) -- him, unless you're still carrying his boxes
	return holding(player, "Parcel") == 0 and BETO or nil
end
local function chuy(player) -- the shop, then the door in the back, then him
	return require(script.Parent.Supplier).where(player)
end
local function home(_, data)
	local first = (data.Homes or {})[1]
	local door = first and workspace.Homes:FindFirstChild(first.Address)
	return door and door.Position
end
-- What's in their hands or already set down, so she never sends them to buy something twice.
local function has(player, data, kind)
	return machine(player, data, is(kind), true)
end
-- What the gear they're still missing costs.
local function short(player, data)
	local cost = holding(player, "EmptyCan") < 1 and 3 * Items.EmptyCan.Price or 0
	for _, kind in { "Press", "CanningBench" } do
		cost += has(player, data, kind) and 0 or Items[kind].Price
	end
	return cost
end
-- The light goes over a shop's door, and moves to the shelf once they're in.
local function wayIn(player, shelf)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local shops = workspace:FindFirstChild("Shops")
	local shop = shelf and root and shops and shelf:IsDescendantOf(shops) and shelf
	while shop and shop.Parent ~= shops do
		shop = shop.Parent
	end
	if not shop or not shop:IsA("BasePart") then
		return shelf and shelf.Position
	end
	local at = shop.CFrame:PointToObjectSpace(root.Position)
	if at.Z > 0 and at.Z < 40 and math.abs(at.X) < (shop:GetAttribute("Width") or 0) / 2 then
		return shelf.Position
	end
	return shop.CFrame * Vector3.new(shop:GetAttribute("Door") or (shop:GetAttribute("Width") or 7.2) / 2 - 3.6, 3, 0) -- (where Server.Shops has it)
end
local MARK = {
	beto = beto,
	eat = function(player)
		if holding(player, "Water") > 0 then
			return nil -- they've been: now they have to drink it
		end
		local old = marks[player]
		if old and old.part and old.part.Parent then
			return wayIn(player, old.part), old.part -- (the same store till they've been in it)
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local shelf = root and require(script.Parent.Stores).nearest("Fridge", root.Position, chuy(player)) -- (he is the next one they need to find)
		return wayIn(player, shelf), shelf
	end,
	save = beto,
	rent = function(player)
		local old = marks[player]
		if old and old.part and old.part.Parent and (old.part:GetAttribute("OwnerId") or 0) == 0 and old.part:GetAttribute("Rent") then
			return old.part.Position, old.part
		end
		local door = nearest(player, workspace.Homes:GetChildren(), function(part)
			return (part:GetAttribute("OwnerId") or 0) == 0 and (part:GetAttribute("Rent") or math.huge) <= SMALL and not part:GetAttribute("Out")
				and part.Position.Y < 6.5
		end)
		return door and door.Position, door
	end,
	gear = chuy,
	plant = home,
	press = function(player, data)
		return money(player) >= short(player, data) and chuy(player) or beto(player)
	end,
	cans = home,
	sell = chuy,
}

-- What it's called on your map.
local NAMES = { beto = "Talk to Beto", eat = "Food and water", save = "Talk to Beto", rent = "Room for rent", gear = "Buy from Chuy", plant = "Your place", cans = "Your place", sell = "Sell to Chuy" }

-- The light in the sky follows the step you're on.
local function mark(player, data, step)
	local where, part
	if step and MARK[step.Id] then
		where, part = MARK[step.Id](player, data)
	end
	local old = marks[player]
	if where == nil then
		if old then
			marks[player] = nil
			Remotes.Waypoint:FireClient(player, nil, old.name)
		end
		return
	end
	local name = NAMES[step.Id] or money(player) >= short(player, data) and NAMES.gear or NAMES.save -- (press: boxes till they can pay)
	if not old or old.name ~= name or (old.at - where).Magnitude > 4 then
		if old and old.name ~= name then
			Remotes.Waypoint:FireClient(player, nil, old.name)
		end
		marks[player] = { at = where, part = part, name = name }
		Remotes.Waypoint:FireClient(player, where, name, nil, true)
	end
end

-- After the story: is this one behind them, and where would they go for it?
local function armed(player)
	for _, place in { player:FindFirstChild("Backpack") or false, player.Character or false } do
		for _, tool in place and place:GetChildren() or {} do
			if tool:GetAttribute("IsWeapon") then
				return true
			end
		end
	end
	return false
end
local function shod(player) -- in their pockets, or already up on a wire
	local spots = workspace:FindFirstChild("ShoeSpots")
	for _, spot in spots and spots:GetChildren() or {} do
		if spot:GetAttribute("OwnerId") == player.UserId then
			return true
		end
	end
	for _, kind in Config.Shoes do
		if holding(player, kind) > 0 then
			return true
		end
	end
	return false
end
local NEXT = {
	bank = {
		done = function(player)
			return Inventory.cash(player) < 500 or Inventory.weekLeft(player) <= 0 and Inventory.clean(player) - Inventory.bank(player) < 200
		end,
		at = function(player)
			local atm = nearest(player, CollectionService:GetTagged("ATM"), function()
				return true
			end)
			return atm and atm.Position, "ATM"
		end,
	},
	bed = {
		done = function(player, data)
			return machine(player, data, function(kind)
				return grows(kind) and kind ~= "Pot"
			end, true)
		end,
		at = function(player)
			return chuy(player), "Buy from Chuy"
		end,
	},
	corner = {
		done = function(_, _, s)
			return s.Did.corner == true
		end,
		at = function(player)
			if not shod(player) then
				return chuy(player), "Buy from Chuy"
			end
			local spots = workspace:FindFirstChild("ShoeSpots")
			local Wanted = require(script.Parent.Wanted)
			local spot = nearest(player, spots and spots:GetChildren(), function(part) -- (theirs, or a free one no camera can see)
				local owner = part:GetAttribute("OwnerId") or 0
				return owner == player.UserId or owner == 0 and not Wanted.covered(part.Position)
			end)
			return spot and spot.Position, "Open corner"
		end,
	},
	gun = {
		done = function(player)
			return armed(player) or not Phone.has(player, "BlackMarket") -- (Nene gives them his number first)
		end,
	},
	still = {
		done = function(player, data)
			return machine(player, data, function(kind)
				return kind == "BoilerStill" or kind == "ColumnRefinery" or kind == "Cracker"
			end, true)
		end,
		at = function(player)
			return chuy(player), "Buy from Chuy"
		end,
	},
	car = {
		done = function(_, data)
			return #(data.Cars or {}) > 0
		end,
	},
	crew = {
		done = function(player)
			return player:GetAttribute("OrgId") ~= nil
		end,
	},
}
-- "Take me there" on a Guide page (Shared.Primer, Go).
local GO = {
	Chuy = function(player)
		return chuy(player), "Buy from Chuy"
	end,
	Wire = function(player)
		local spots = workspace:FindFirstChild("ShoeSpots")
		local spot = nearest(player, spots and spots:GetChildren(), function(part)
			local owner = part:GetAttribute("OwnerId") or 0
			return owner == 0 or owner == player.UserId
		end)
		return spot and spot.Position, "Open corner"
	end,
	Parts = function(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local best, far = nil, math.huge
		for _, kind in { "Parts", "Pawned" } do
			local shelf = root and require(script.Parent.Stores).nearest(kind, root.Position)
			local away = shelf and (shelf.Position - root.Position).Magnitude or math.huge
			if away < far then
				best, far = shelf, away
			end
		end
		return wayIn(player, best), "Lockpicks"
	end,
	Lalo = function()
		return require(game:GetService("ReplicatedStorage").Shared.Motors).Lalo.Bay + Vector3.new(22, 0, 0), "Car repair"
	end,
	Nando = function()
		local yard = workspace:FindFirstChild("ChopShop")
		return yard and yard:FindFirstChild("Nando") and yard.Nando.Position, "Nando"
	end,
}
local function after(player, s, data)
	for _, goal in Primer.Next do
		if not NEXT[goal.Id].done(player, data, s) then
			if goal.Got and shod(player) then
				return { Id = goal.Id, Title = goal.Title, Says = goal.Got[1], Now = goal.Got[2] }
			end
			return goal
		end
	end
	return nil
end

local function now(player, s, data)
	local step = not s.Done and Primer.Story[s.Step]
	if not step then
		local goal = after(player, s, data)
		if goal then
			return goal.Title, goal.Now
		end
		return "You're on your own", Primer.After
	end
	if step.Rich and money(player) >= short(player, data) then
		return step.Title, step.Rich[2]
	end
	return step.Title, step.Now
end

local function advance(player, s, data)
	local function guide()
		local title, text = now(player, s, data)
		player:SetAttribute("GuideNow", title .. "|" .. text)
	end
	if s.Done then
		guide()
		return
	end
	local step = s.Step or 1
	for _, id in SOLID do
		if STEP[id] >= step and DONE[id](player, data, s) then
			step = STEP[id] + 1
		end
	end
	while Primer.Story[step] and DONE[Primer.Story[step].Id](player, data, s) do
		step += 1
	end
	if step ~= s.Step then
		s.Step = step
		local to = Primer.Story[step]
		if not to then
			s.Done, s.Step = true, nil
			Phone.later(player, CONTACT, Primer.End, "Story", true)
			laterAt[player] = os.clock() + Primer.Gap / 2
		elseif to.Text then
			Phone.later(player, CONTACT, to.Text, "Story", true)
		else
			Phone.forget(player, "Story")
		end
	end
	local at = Primer.Story[s.Step or 0]
	if at and at.Rich and rich[player] ~= s.Step and money(player) >= short(player, data) then
		rich[player] = s.Step
		Phone.later(player, CONTACT, at.Rich[1], "Story", true)
	end
	mark(player, data, at or nil)
	player:SetAttribute("Story", at and at.Id or nil)
	guide()
end

-- The rest of the city, one thing at a time ---------------------------------------------------------
local NEEDS = {
	smallPot = function(player, data)
		return not machine(player, data, function(kind)
			return grows(kind) and kind ~= "Pot"
		end, true)
	end,
	noCar = function(_, data)
		return #(data.Cars or {}) == 0
	end,
	hasCar = function(_, data)
		return #(data.Cars or {}) > 0
	end,
	noCrew = function(player)
		return player:GetAttribute("OrgId") == nil
	end,
	cans = function(player) -- they make enough for somebody who buys a lot
		return Data.made(player, "Can") >= Config.Wholesale.Cans
	end,
	drums = function(player)
		return Data.made(player, "Can") >= Config.Wholesale.Truckloads
	end,
	big = function(player)
		return money(player) >= 6000
	end,
}
local function putOn(player, s, data)
	if not s.Done or os.clock() < (laterAt[player] or math.huge) then
		return
	end
	for _, thing in Primer.Later do
		if not s.Told[thing.Id] and not (thing.Contact and Phone.has(player, thing.Contact)) and (not thing.Need or NEEDS[thing.Need](player, data)) then
			if Phone.offer(player, CONTACT, thing.Text) then
				s.Told[thing.Id] = true
				laterAt[player] = os.clock() + Primer.Gap
				if thing.Contact then
					Phone.add(player, thing.Contact)
				end
			end
			return
		end
	end
end

function Server.did(player, what) -- "ate", "sold", "corner"
	local s = stateOf(player)
	if s then
		s.Did[what] = true
	end
end

local function check(player)
	local s, data = stateOf(player)
	if not s then
		return
	end
	local opened
	for _, page in Primer.Pages do
		if page.Open and not s.Pages[page.Id] and OPENS[page.Open] and OPENS[page.Open](player, data) then
			s.Pages[page.Id] = true
			opened = opened or page
		end
	end
	if opened then
		publish(player, s) -- (the Guide app's icon shows there's something new)
	end
	advance(player, s, data)
	putOn(player, s, data)
end

function Server.setup(player)
	local s, data = stateOf(player)
	if not s then
		return
	end
	if s.Step == nil and not s.Done and (#(data.Homes or {}) > 0 or data.Courier.N >= 15 or data.Protected == false) then
		s.Done = true -- they knew their way around before there was a story
	end
	s.Texted = nil
	laterAt[player] = os.clock() + Primer.Gap
	publish(player, s)
	Phone.add(player, CONTACT)
	if not s.Done and s.Step and Primer.Story[s.Step] then -- back for more of their first day: where they left off
		Phone.later(player, CONTACT, Primer.Story[s.Step].Text or Primer.Story[s.Step].Now, "Story", true)
	end
end

function Server.cleanup(player)
	marks[player], rich[player], laterAt[player] = nil, nil, nil
end

-- Test hooks
function Server.state(player)
	local s = stateOf(player)
	local at = s and marks[player]
	return s and ("step %s done %s mark %s pages %s used %s"):format(s.Step and Primer.Story[s.Step].Id or "-", tostring(s.Done), tostring(at and at.at), player:GetAttribute("GuidePages") or "", player:GetAttribute("PrimerUsed") or "") or "no data"
end
function Server.finish(player) -- as if their first hour was behind them
	local s = stateOf(player)
	if s then
		s.Done, s.Step, s.Did.ate, s.Did.sold = true, nil, true, true
		laterAt[player] = os.clock() + Primer.Gap / 2
		mark(player, Data.get(player), nil)
		player:SetAttribute("Story", nil)
	end
end
function Server.reset(player) -- as if they'd never played
	local _, data = stateOf(player)
	if data then
		data.Primer = nil
		Server.cleanup(player)
		Server.setup(player)
	end
end

function Server.init()
	Phone.onAsk(CONTACT, function(player, index)
		local _, data = stateOf(player)
		if not data then
			return
		end
		if index == 2 then
			Phone.text(player, CONTACT, "by the plaza on 7th. i put it on your map")
			Remotes.Waypoint:FireClient(player, BETO, "Beto", 240, "light")
			return
		end
		local s = data.Primer
		local _, text = now(player, s, data)
		local goal = s.Done and after(player, s, data)
		Phone.text(player, CONTACT, goal and goal.Says or s.Done and "you know more than me now lol. check the Guide" or text)
		local where, name
		if goal and NEXT[goal.Id].at then
			where, name = NEXT[goal.Id].at(player)
		end
		if where then
			Remotes.Waypoint:FireClient(player, where, name, 240, "light")
		end
	end)
	require(script.Parent.Death).first = function(player) -- day one: down the sidewalk from Beto, looking at him
		local s, data = stateOf(player)
		if s and not s.Done and (s.Step or 1) == 1 and #(data.Homes or {}) == 0 and data.Courier.N == 0 and data.Protected ~= false then
			return START
		end
		return nil
	end
	Security.on(Remotes.Primer, { rate = 2, burst = 6, types = { "string", "string" } }, function(player, what, kind)
		local s = stateOf(player)
		if what == "used" and s and Primer.Hints[kind] and not s.Used[kind] then
			s.Used[kind] = true
			publish(player, s)
		elseif what == "go" and s and GO[kind] then
			local where, name = GO[kind](player)
			if where then
				Remotes.Waypoint:FireClient(player, where, name, 600, "light")
				Remotes.notify(player, "It's on your map. Follow the trail.")
			else
				Remotes.notify(player, "Nothing like that around right now.")
			end
		end
	end)
	Phone.settled = function(player)
		local s = stateOf(player)
		return s ~= nil and s.Done == true
	end
	task.spawn(function()
		while true do
			task.wait(2)
			for _, player in Players:GetPlayers() do
				if laterAt[player] and player:GetAttribute("GuidePages") then
					local ok, problem = pcall(check, player)
					if not ok then
						warn("Primer: " .. tostring(problem))
					end
				end
			end
		end
	end)
end

return Server
