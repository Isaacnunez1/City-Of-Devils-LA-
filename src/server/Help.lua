--[[
	Help: people you pay to run your machines. Chuy finds them (Shared.Hire), they take
	what they need off your metal shelves, carry it from machine to machine, and put what
	comes out back on the shelf. They never touch a floor stash, they never buy anything,
	and they only work while you're in the city.

	Saved in home.Crew = { { W = who, Left = paid seconds left, Late = seconds they've waited } }.
	Nobody sees them while the place is empty, so then they work as numbers and have no body.
	Goods move in one step, at the machine, so nothing can get lost or doubled on the way.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Hire = require(ReplicatedStorage.Shared.Hire)
local Rooms = require(ReplicatedStorage.Shared.Rooms)
local Data = require(script.Parent.Data)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Machines = require(script.Parent.Machines)
local Orgs = require(script.Parent.Orgs)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Property = require(script.Parent.Property)
local Remotes = require(script.Parent.Remotes)
local Use = require(script.Parent.Use)

local Help = {}

local DAY = Config.DayLengthMinutes * 60
local rng = Random.new()
local working = {} -- [entry in home.Crew] = { place, home, entry, who, person, spot }
local told = {} -- [home] = { [what] = when it can be said again }
local scared = {} -- [home] = until when

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function text(owner, who, line)
	Phone.add(owner, "Help")
	Phone.later(owner, "Help", who.Name .. ": " .. line, "Help" .. who.Name)
end

local function tell(hand, what)
	local list = told[hand.home] or {}
	told[hand.home] = list
	if os.clock() > (list[what] or 0) then
		list[what] = os.clock() + 300
		text(hand.place.owner, hand.who, Hire.Needs[what])
	end
end

-- The shelves, as one pile ----------------------------------------------------------------
local function shelves(site)
	local list = {}
	for _, live in site.live do
		if live.record.K == "Shelf" and not live.gone then
			table.insert(list, live)
		end
	end
	return list
end

local function has(list, kind)
	local total = 0
	for _, shelf in list do
		total += Goods.count(shelf.record.S.Items, kind)
	end
	return total
end

local function shelfWith(list, kind)
	for _, shelf in list do
		if Goods.count(shelf.record.S.Items, kind) > 0 then
			return shelf
		end
	end
	return nil
end

local function shelfFor(list, kind, least)
	for _, shelf in list do
		local room = Goods.room(shelf.record.S.Items, shelf.def.Holds, kind)
		if room >= least then
			return shelf, room
		end
	end
	return nil, 0
end

local function take(list, kind, count)
	local taken, octane = 0, 0
	for _, shelf in list do
		if taken < count then
			local n, q = Goods.take(shelf.record.S.Items, kind, count - taken)
			if n > 0 then
				taken += n
				octane += (q or 0) * n
				Machines.touch(shelf)
			end
		end
	end
	return taken, octane > 0 and octane / taken or nil
end

-- What needs doing --------------------------------------------------------------------------
-- Each one returns nil, or { live = machine, from = shelf, to = shelf, run = fn }. run checks
-- everything again, because you may have been quicker.
local function better(site, kind, skip) -- is there a machine here that would make more of it first
	for _, live in site.live do
		local info = live ~= skip and Machines.info(live.record.K)
		if info and info.from and info.from[1] == kind and live.record.K ~= "CanningBench" then
			return true
		end
	end
	return false
end

local function plants(hand, live, info, list, wants)
	local s, grow = live.record.S, info.grow
	if s.Seed and s.G >= Config.GrowSeconds then
		local to = shelfFor(list, "Pods", info.pods)
		if not to then
			wants.Full = true
			return nil
		end
		return { live = live, to = to, run = function()
			local shelf = shelfFor(shelves(hand.place.site), "Pods", info.pods)
			if shelf and s.Seed and s.G >= Config.GrowSeconds then
				Goods.add(shelf.record.S.Items, "Pods", info.pods, math.max(1, info.harvest(s) + hand.who.Octane))
				Machines.touch(shelf)
			end
		end }
	elseif s.Seed then
		return not grow.Auto and (s.W or 0) < 0.4 and { live = live, run = function()
			s.W = 1
		end } or nil
	elseif not grow.Auto and (s.Soil or 0) <= 0 then
		local kind = has(list, "RichSoil") > 0 and "RichSoil" or "Soil"
		if has(list, kind) == 0 then
			wants.Soil = true
			return nil
		end
		return { live = live, from = shelfWith(list, kind), run = function()
			if (s.Soil or 0) <= 0 and take(shelves(hand.place.site), kind, 1) == 1 then
				info.fill(s, kind)
			end
		end }
	end
	if has(list, "Seeds") < grow.Plants then
		wants.Seeds = true
		return nil
	end
	return { live = live, from = shelfWith(list, "Seeds"), run = function()
		local now = shelves(hand.place.site)
		if not s.Seed and (grow.Auto or (s.Soil or 0) > 0) and has(now, "Seeds") >= grow.Plants then
			take(now, "Seeds", grow.Plants)
			info.plant(s)
			s.W = 1 -- and waters it while they're there
		end
	end }
end

local function feeding(hand, live, info, list, wants)
	local s, site = live.record.S, hand.place.site
	local busy = (s.In or 0) >= info.per
	if (s.Out or 0) > 0 and (not busy or s.Out >= 8) then
		local to = shelfFor(list, info.out, 1)
		if to then
			return { live = live, to = to, run = function()
				local shelf, room = shelfFor(shelves(site), info.out, 1)
				local count = math.min(s.Out or 0, room)
				if shelf and count > 0 then
					Goods.add(shelf.record.S.Items, info.out, count, s.OutQ)
					s.Out -= count
					if s.Out <= 0 then
						s.Out, s.OutQ = 0, nil
					end
					Machines.touch(shelf)
				end
			end }
		end
		wants.Full = true
		return nil
	end
	if (s.In or 0) > info.holds / 2 then -- top it up before it runs dry
		return nil
	end
	for _, kind in info.from do
		local right = (s.In or 0) == 0 or (s.InK or info.from[#info.from]) == kind
		if right and (s.In or 0) + has(list, kind) >= info.per and not (live.record.K == "CanningBench" and better(site, kind, live)) then
			if info.also and has(list, info.also[1]) == 0 then
				wants[info.also[1]] = true
				return nil
			end
			return { live = live, from = shelfWith(list, kind), run = function()
				local now = shelves(site)
				local count = math.min(info.holds - (s.In or 0), has(now, kind), info.also and has(now, info.also[1]) or math.huge)
				if count <= 0 or (s.In or 0) > 0 and (s.InK or info.from[#info.from]) ~= kind then
					return
				end
				local _, octane = take(now, kind, count)
				if info.also then
					take(now, info.also[1], count)
				end
				info.put(s, kind, count, octane, function(jug, n)
					return (take(now, jug, n))
				end)
			end }
		end
	end
	return nil
end

local function nextJob(hand)
	local site = hand.place.site
	local list = shelves(site)
	local wants, any, best = {}, false, nil
	for _, live in site.live do
		local info = Machines.info(live.record.K)
		if info and (info.grow or info.from) and not info.manual then
			any = true
			if not best and not live.hand and not live.gone and #list > 0 then
				best = (info.grow and plants or feeding)(hand, live, info, list, wants)
			end
		end
	end
	if not any then
		tell(hand, "Nothing")
	elseif #list == 0 then
		tell(hand, "Shelf")
	end
	for what in wants do
		tell(hand, what)
	end
	return best
end

-- Their body ------------------------------------------------------------------------------------
local function crowded(hand, x, z) -- is one of the others standing there
	for _, other in working do
		if other ~= hand and other.home == hand.home and other.person and other.at and (other.at - Vector3.new(x, 0, z)).Magnitude < 2.6 then
			return true
		end
	end
	return false
end

local function footprints(place)
	local taken = {}
	for _, other in place.site.live do
		if not other.def.Hidden then
			local w2, d2, t2 = Rooms.footprint(other.def, other.record.R)
			table.insert(taken, { X = other.record.X, Z = other.record.Z, W = w2, D = d2, T = t2 })
		end
	end
	return taken
end

-- Somewhere to stand next to a machine, on the side they're on.
local function beside(hand, live)
	local place, record = hand.place, live.record
	local size = Property.shape(place)
	local w, d, t = Rooms.footprint(live.def, record.R)
	local c, s = math.cos(t), math.sin(t)
	local taken = footprints(place)
	local best, bestAway
	local from = place.origin:PointToObjectSpace(hand.person.root.Position)
	for _, side in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		for _, along in { 0, 1.4, -1.4 } do
			local a, b = side[1] * (w / 2 + 1.5) + side[2] * along, side[2] * (d / 2 + 1.5) + side[1] * along
			local x, z = record.X + a * c + b * s, record.Z - a * s + b * c
			local away = (Vector3.new(x, 0, z) - from * Vector3.new(1, 0, 1)).Magnitude + math.abs(along) + (crowded(hand, x, z) and 12 or 0)
			if Rooms.fits(size, x, z, 1.8, 1.8, taken) and (not bestAway or away < bestAway) then
				best, bestAway = Vector3.new(x, 0, z), away
			end
		end
	end
	hand.at = best
	return best and place.origin * (best + Vector3.yAxis * 0.2)
end

-- Nothing to do: out of the way, with some room around them.
local function rest(hand)
	local place = hand.place
	local size, taken = Property.shape(place), footprints(place)
	for _ = 1, 12 do
		local x, z = rng:NextNumber(-0.42, 0.42) * size.Width, rng:NextNumber(-0.42, 0.42) * size.Depth
		if Rooms.fits(size, x, z, 3, 3, taken) and not crowded(hand, x, z) then
			hand.at = Vector3.new(x, 0, z)
			hand.person:go(place.origin * Vector3.new(x, 0.2, z), 5)
			return
		end
	end
end

local function load(hand, on) -- a box in their arms
	local person = hand.person
	if hand.box then
		hand.box:Destroy()
		hand.box = nil
	end
	if not person or not person:alive() then
		return
	end
	person.model:SetAttribute("Act", on and "Carry" or nil)
	local art = ServerStorage:FindFirstChild("CityAssets") and ServerStorage.CityAssets:FindFirstChild("MachineCrate")
	if on and art then
		local box = art:Clone()
		box.Size = art.Size * 0.66
		box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch, box.Massless = false, false, false, false, true
		box.CFrame = person.root.CFrame * CFrame.new(0, -0.15, -1.75)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = person.root, box
		weld.Parent = box
		box.Parent = person.model
		hand.box = box
	end
end

local function still(hand)
	return working[hand.entry] == hand and hand.place.home == hand.home and hand.place.site ~= nil and not hand.home.Sealed and table.find(hand.home.Crew, hand.entry) ~= nil
end

local function walk(hand, live)
	if not hand.person or live.gone then
		return
	end
	local spot = beside(hand, live)
	if spot then
		hand.person:go(spot)
	end
	if hand.person and hand.person:alive() and not live.gone then
		hand.person:face(live.parts.Body.Position)
		task.wait(0.35)
	end
end

local quit

local function talk(hand, player)
	local person, owner = hand.person, hand.place.owner
	person:face(player.Character:GetPivot().Position)
	if player ~= owner then
		person:say(pick(Hire.Lines.Stranger))
		return
	end
	hand.held = true
	local minutes = math.max(1, math.ceil(hand.entry.Left / 60))
	local line = hand.entry.Late and "You owe me $" .. hand.who.Wage .. ". I'm not touching anything till I see it."
		or ("I'm good for %d more minute%s. Then it's another $%d."):format(minutes, minutes == 1 and "" or "s", hand.who.Wage)
	Dialog.open(player, person.root, hand.who.Name, line, { { "how", "What's on the shelf?" }, { "fire", "That's it. Go home." }, { "leave", "Keep going." } }, function(key)
		hand.held = nil
		if key == "how" then
			person:say(Help.stock(hand.place))
		elseif still(hand) then
			person:say(pick(Hire.Lines.Fired))
			quit(hand, true)
		end
	end, function()
		hand.held = nil
	end)
end

local function appear(hand)
	local place = hand.place
	local size = Property.shape(place)
	local spot = hand.spot or place.origin * Vector3.new(size.DoorX + 3.2, 0, -size.Depth / 2 + 3.4)
	hand.making = true
	local person = People.make(spot, hand.who.Seed, hand.who.Calm)
	hand.making = nil
	if not still(hand) or not seen(place) then
		person:remove()
		return
	end
	hand.person = person
	person.brave, person.worker = true, hand -- they don't run out into the street
	local prompt = Use.first(Use.prompt(person.root, "Talk", hand.who.Name, 0))
	prompt.MaxActivationDistance = 6
	Use.on(prompt, person.root, function(player)
		if hand.person == person then
			talk(hand, player)
		end
	end)
	person.onFall = function(killer)
		if hand.person ~= person then
			return
		end
		hand.person = nil
		local owner = place.owner
		if still(hand) then
			quit(hand)
			if owner and killer ~= owner then
				Phone.add(owner, "Help")
				Phone.text(owner, "Help", hand.who.Name .. " got shot at your place. " .. (killer and Looks.describe(killer) .. "." or ""))
			end
		end
	end
	if not hand.entry.Met then
		hand.entry.Met = true
		person:say(pick(Hire.Lines.Hello))
	end
end

local function vanish(hand)
	load(hand, false)
	local person = hand.person
	hand.person = nil
	if person then
		hand.spot = person:feet()
		person:remove()
	end
end

-- One of them, from the first day to the last ----------------------------------------------------
local function afraid(hand)
	return os.clock() < (scared[hand.home] or 0) or Property.busy(hand.place)
end

-- Somebody who could see them: inside, or (a real room in the city) anywhere near the door.
local NEAR_DOOR = 60
local function seen(place)
	if next(place.people) ~= nil then
		return true
	end
	if place.real then
		for _, player in game:GetService("Players"):GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - place.door.Position).Magnitude < NEAR_DOOR then
				return true
			end
		end
	end
	return false
end

local function live(hand)
	while still(hand) do
		local place = hand.place
		local watched = seen(place)
		if watched and not hand.person then
			appear(hand)
		elseif not watched and hand.person then
			vanish(hand)
		end
		if not still(hand) then
			break
		end
		local person = hand.person
		if afraid(hand) then
			load(hand, false)
			if person then
				person:hold(true)
				person.model:SetAttribute("Act", "HandsUp")
			end
			task.wait(1)
			if person and not afraid(hand) and person:alive() then
				person:hold(false)
				person.model:SetAttribute("Act", nil)
			end
			continue
		end
		local job = not hand.entry.Late and not hand.held and nextJob(hand)
		if not job then
			if person and not hand.held then
				if not hand.resting then
					hand.resting = true
					person.model:SetAttribute("Act", nil)
					rest(hand)
				end
				person.model:SetAttribute("Act", hand.entry.Late and "Arms" or "Burner")
			end
			task.wait(2)
			if person and person:alive() and not hand.held then
				person.model:SetAttribute("Act", nil)
			end
			continue
		end
		job.live.hand, hand.resting = hand, nil
		if person then
			if job.from then
				walk(hand, job.from)
				load(hand, true)
			end
			walk(hand, job.live)
			load(hand, false)
			if hand.person then
				hand.person.model:SetAttribute("Act", "Push")
				if rng:NextNumber() < 0.08 then
					hand.person:say(pick(Hire.Lines.Working))
				end
			end
		else
			task.wait(2.5) -- about what the walk takes
		end
		task.wait(hand.who.Seconds)
		if still(hand) and not job.live.gone and not afraid(hand) then
			job.run()
			Machines.touch(job.live)
			if hand.person then
				hand.person.model:SetAttribute("Act", nil)
				if job.to then
					load(hand, true)
					walk(hand, job.to)
					load(hand, false)
				end
			end
		end
		job.live.hand = nil
		task.wait(0.4)
	end
	if working[hand.entry] == hand then
		working[hand.entry] = nil
	end
	local person = hand.person
	if person then
		load(hand, false)
		hand.person = nil
		if person:alive() then
			person:fade()
		end
	end
end

function quit(hand)
	local index = hand.home.Crew and table.find(hand.home.Crew, hand.entry)
	if index then
		table.remove(hand.home.Crew, index)
	end
end

local function start(place, entry)
	local who = Hire.People[entry.W]
	if not who then
		return
	end
	local hand = { place = place, home = place.home, entry = entry, who = who }
	working[entry] = hand
	task.spawn(function()
		local ok, err = pcall(live, hand)
		if not ok then
			warn("Help: " .. tostring(err))
			if hand.person then
				hand.person:remove()
			end
			for _, machine in hand.place.site and hand.place.site.live or {} do
				machine.hand = machine.hand ~= hand and machine.hand or nil
			end
			task.wait(5)
			if working[entry] == hand then
				working[entry] = nil -- starts over
			end
		end
	end)
end

-- Money -----------------------------------------------------------------------------------------------
local function pay(player, who)
	local what = "Paid " .. who.Name
	return Orgs.payFor(player, who.Wage, what) or Inventory.payBill(player, who.Wage, what)
end

local function payday(place, entry)
	local who, owner = Hire.People[entry.W], place.owner
	if entry.Late then
		entry.Late += 1
		if entry.Late % 10 == 0 and pay(owner, who) then
			entry.Late, entry.Left = nil, DAY
			text(owner, who, "got it. Back to work.")
		elseif entry.Late > Hire.LateSeconds then
			table.remove(place.home.Crew, table.find(place.home.Crew, entry))
			text(owner, who, "I'm done waiting. Find somebody else.")
		end
		return
	end
	entry.Left -= 1
	if entry.Left <= 0 then
		if pay(owner, who) then
			entry.Left = DAY
			Remotes.notify(owner, who.Name .. " got paid: $" .. who.Wage .. ".")
		else
			entry.Late = 0
			text(owner, who, "it's payday. $" .. who.Wage .. ". I'm sitting down till I get it.")
		end
	end
end

-- Finding somebody ----------------------------------------------------------------------------------
local function available(player)
	local taken = {}
	for _, place in Property.all() do
		for _, entry in place.home and place.home.Crew or {} do
			taken[entry.W] = true
		end
	end
	local list = {}
	local day = math.floor(workspace:GetServerTimeNow() / (DAY * 2))
	for i = 0, #Hire.Order - 1 do
		local key = Hire.Order[(i + day + player.UserId) % #Hire.Order + 1]
		if not taken[key] and #list < Hire.Offered then
			table.insert(list, key)
		end
	end
	return list
end

-- Chuy. say(line) = him talking, part = him.
local offer
function Help.ask(player, part, say)
	local places = Property.placesOf(player)
	if #places == 0 or not Data.get(player) then
		say("Help with what? You don't even have a place.")
		return
	end
	local room = {} -- the places with space for one more
	for _, place in places do
		place.home.Crew = place.home.Crew or {}
		if #place.home.Crew < Hire.Most[place.size] then
			table.insert(room, place)
		end
	end
	if #room == 0 then
		local last = places[#places]
		say(#places == 1 and last.size == "Warehouse" and "Four's enough. Any more and somebody talks." or "You can't fit anybody else in there. Get a bigger place.")
		return
	elseif #room == 1 then
		offer(player, part, say, room[1])
		return
	end
	local choices = {}
	for i, place in room do
		table.insert(choices, { tostring(i), place.address .. (place.size == "Warehouse" and ", the warehouse" or "") })
	end
	table.insert(choices, { "leave", "Never mind." })
	Dialog.open(player, part, "Chuy", "Which place? You got a couple.", choices, function(key)
		local place = room[tonumber(key)]
		if place and place.owner == player then
			offer(player, part, say, place)
		end
	end)
end

function offer(player, part, say, place)
	local home = place.home
	local choices = {}
	for _, key in available(player) do
		local who = Hire.People[key]
		table.insert(choices, { key, ("%s, $%d a day. %s"):format(who.Name, who.Wage, who.About) })
	end
	if #choices == 0 then
		say("Everybody I know is working. Come back later.")
		return
	end
	table.insert(choices, { "leave", "Never mind." })
	Dialog.open(player, part, "Chuy", "I know some people. They work, they don't ask questions. First day's up front.", choices, function(key)
		if place.home ~= home or #home.Crew >= Hire.Most[place.size] or not table.find(available(player), key) then
			return
		end
		local who = Hire.People[key]
		if not pay(player, who) then
			say("$" .. who.Wage .. ". You don't have it.")
			return
		end
		table.insert(home.Crew, { W = key, Left = DAY })
		say(who.Name .. "'s on the way over.")
		task.delay(8, function()
			if player.Parent and place.home == home then
				text(player, who, "I'm at " .. place.address .. ". Keep seeds, soil and cans on the shelf and I'll do the rest.")
			end
		end)
	end)
end

function Help.stock(place)
	local counts, order = {}, {}
	for _, shelf in shelves(place.site) do
		for _, entry in shelf.record.S.Items do
			if not counts[entry.K] then
				counts[entry.K] = 0
				table.insert(order, entry.K)
			end
			counts[entry.K] += entry.N
		end
	end
	local words = {}
	for _, kind in order do
		table.insert(words, counts[kind] .. " " .. require(ReplicatedStorage.Shared.Items)[kind].Name:lower())
	end
	return #words > 0 and table.concat(words, ", ") .. "." or "Nothing. It's empty."
end

function Help.init()
	Phone.onAsk("Help", function(player, index)
		local place, entry
		for _, other in Property.placesOf(player) do -- the first place somebody's working
			if not entry and other.home.Crew and other.home.Crew[1] then
				place, entry = other, other.home.Crew[1]
			end
		end
		if not entry then
			Phone.text(player, "Help", "Nobody's working for you right now. Ask Chuy.")
		elseif index == 1 then
			text(player, Hire.People[entry.W], Help.stock(place))
		else
			local minutes = math.max(1, math.ceil(entry.Left / 60))
			text(player, Hire.People[entry.W], entry.Late and "right now." or "in " .. minutes .. (minutes == 1 and " minute." or " minutes."))
		end
	end)

	-- somebody came in who shouldn't be there
	Property.onEnter(function(player, place, kicked)
		local home = place.home
		if not kicked or not home or not home.Crew or #home.Crew == 0 or player == place.owner then
			return
		end
		scared[home] = os.clock() + Hire.ScareSeconds
		local who = Hire.People[home.Crew[1].W]
		text(place.owner, who, "somebody just kicked the door in! " .. Looks.describe(player) .. ".")
		task.wait(1.2)
		for _, hand in working do
			if hand.home == home and hand.person then
				hand.person:say(pick(Hire.Lines.Broken))
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			for _, place in Property.all() do
				local home = place.home
				if home and home.Crew and place.site and Data.get(place.owner) then
					if home.Sealed then
						if #home.Crew > 0 then -- the raid got them
							local names = {}
							for _, entry in home.Crew do
								table.insert(names, Hire.People[entry.W] and Hire.People[entry.W].Name)
							end
							home.Crew = {}
							Phone.add(place.owner, "Supplier")
							task.delay(12, Phone.text, place.owner, "Supplier", "They walked " .. table.concat(names, " and ") .. " out in cuffs. Nobody said your name. You need somebody new, come see me.")
						end
					else
						for _, entry in table.clone(home.Crew) do
							if not Hire.People[entry.W] then
								table.remove(home.Crew, table.find(home.Crew, entry))
							else
								payday(place, entry)
								if not working[entry] and table.find(home.Crew, entry) then
									start(place, entry)
								end
							end
						end
					end
				end
			end
		end
	end)
end

return Help
