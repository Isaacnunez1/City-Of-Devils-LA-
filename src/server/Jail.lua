--[[
	Jail: what happens after you're booked. You do your time in County, and it only
	counts while you're playing. Fold laundry to make it shorter, pay bail at the
	window, let your crew pay it, or find the drain. Numbers and people: Shared.County.
	The staff are correctional officers (Looks kind "CO"). The day runs on the city's clock
	(County.Schedule): count, chow, yard, dayroom, lockdown. The officers call it out, the people
	inside follow it, the board on the wall shows it (workspace attribute JailPhase), and missing
	a count adds time.
	You come in through booking (the wing, JailBuilder J.wing): photo on the line, prints, your
	things in a bag and the uniform on (booking[player].step). Time served, bail or bonds: your
	things back at the property cage (leaving[player]), out the steel door, and County 9 from the
	bus stop to the city. Admin release and the drain still put you straight outside.
	Chow is in the chow hall (JailBuilder J.chow): people sit on the stools (spots Chow, seats from
	Objects.seat), a tray at ChowLine once a meal feeds you. The dayroom (J.dayroom) has the TV
	(TVScreen, the radio's city news) and chairs (spots TVSeat). Meals are Server.Chow, showers Server.Showers.
	Your books (data.Jail.Books, BooksDirty, player attribute Books) are a jail account: laundry pays
	into it, the Bank app sends to it (Remotes.Books), the commissary window (part Commissary) spends
	it, and what's left is paid back as cash on the way out.
	Cells (Round 159): 16 on two tiers (A1 to A8, B1 to B8 = numbers 1 to 16). Inmates have the bunks
	downstairs and the top ones upstairs; a player gets a bottom bunk upstairs (data.Jail.Cell), with their
	name on the door (CellCard). At a count or lockdown the doors (models CellDoor) slide shut after
	County.Cells.Call seconds and whoever isn't in their cell gets walked there (roundUp). At lights out
	people lie down (Person:lie), and a player can too ("Lie down" on their bunk, player attribute
	Sleeping): their time runs faster. The officers' minds are Server.Officers, what inmates get up to
	is Server.Block.
	Saved as data.Jail = { Left, Of, L = level, Why, Phone, Cutters, Asked, Loads, Worked = seconds laundry took off }.
]]

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local County = require(ReplicatedStorage.Shared.County)
local Items = require(ReplicatedStorage.Shared.Items)
local Data = require(script.Parent.Data)
local Death = require(script.Parent.Death)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Moderation = require(script.Parent.Moderation)
local Needs = require(script.Parent.Needs)
local Objects = require(script.Parent.Objects)
local Orgs = require(script.Parent.Orgs)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Police = require(script.Parent.Police)
local Property = require(script.Parent.Property)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Use = require(script.Parent.Use)
local Wanted = require(script.Parent.Wanted)

local Jail = {}

local rng = Random.new()
local spots = {} -- [name] = { CFrames }
local parts = {} -- [name] = { the parts }
local crowd = {} -- who's in there right now: { person, who, guard }
local templates = {}
local open = false -- somebody's locked up, so the place is running
local phase = nil -- the County.Schedule entry running now
local board = nil -- the rows on the schedule board
local tubes = {} -- [light] = how bright it is in the day
local booking = {} -- [player] = { step = "photo" | "prints" | "bag", at = when they came in }
local leaving = {} -- [player] = { collected = got their bag back }: free, walking out
local wing = {} -- the parts that matter: camera, door, doorAt (closed), bag
local walkOut -- (player, title, text): set further down, once the people are known
local seats = {} -- [spot part] = the Objects.seat spot: { pos, seat, look, user }
local rounds = {} -- [player] = { kind, left, list, stop }: on the mop or the book cart
local barber = {} -- part = the BarberChair spot, chair = the chair you cut at

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function of(player)
	local data = Data.get(player)
	return data and data.Jail
end

-- Money on your books. dirty = how much of it was dirty cash, so getting it back doesn't clean it.
local function books(player, amount, why, dirty)
	local jail = of(player)
	amount = math.floor(amount or 0)
	if not jail or amount <= 0 then
		return false
	end
	jail.Books = (jail.Books or 0) + amount
	if dirty and dirty > 0 then
		jail.BooksDirty = (jail.BooksDirty or 0) + math.min(dirty, amount)
	end
	player:SetAttribute("Books", jail.Books)
	Data.ledger(player, 0, "+$" .. amount .. " on your books: " .. why)
	return true
end
Jail.books = books -- (player, amount, why, dirty), also a test hook

-- There's no cash in here: they took it. Everything you pay for comes off your books.
local function fromBooks(player, amount, why)
	local jail = of(player)
	if not jail or (jail.Books or 0) < amount then
		return false
	end
	jail.Books -= amount
	jail.BooksDirty = math.min(jail.BooksDirty or 0, jail.Books)
	player:SetAttribute("Books", jail.Books)
	Data.ledger(player, 0, "-$" .. amount .. " off your books: " .. why)
	return true
end
Jail.fromBooks = fromBooks

local function clock(seconds)
	if seconds >= 3600 then
		return ("%d:%02d:%02d"):format(seconds // 3600, seconds % 3600 // 60, seconds % 60)
	end
	return ("%d:%02d"):format(seconds // 60, seconds % 60)
end

local function long(seconds)
	local minutes = math.max(math.ceil(seconds / 60), 1)
	return minutes == 1 and "one more minute" or minutes .. " minutes"
end

local function show(player)
	local jail = of(player)
	player:SetAttribute("Inside", jail and County.Name or nil)
	player:SetAttribute("Jailed", jail and math.ceil(jail.Left) or nil)
	player:SetAttribute("Books", jail and jail.Books or nil)
	player:SetAttribute("JailedFor", jail and jail.Why or nil)
	player:SetAttribute("NoPhone", jail and not jail.Phone or nil)
	player:SetAttribute("Cell", jail and jail.Cell and Jail.cellName(jail.Cell) or nil)
	player:SetAttribute("Trustee", jail and jail.Trustee or nil)

	-- the car keys are in the bag too: you get them back at the window (the car's still yours)
	local data = Data.get(player)
	player:SetAttribute("CarKeys", not jail and data and data.Cars and #data.Cars > 0 or nil)
end

Jail.show = show
function Jail.bail(player) -- nil = there's no bail for them
	local jail = of(player)
	if Jail.noBail and Jail.noBail(jail) then -- (Server.Court) not for what they did
		return nil
	end
	local share = math.max(jail.Left / jail.Of, County.LeastBail)
	return math.ceil((County.Bail[jail.L] + (Jail.more and Jail.more(jail) or 0)) * share / 10) * 10
end

-- Moves them once there's a floor to land on.
local function move(player, cf)
	pcall(player.RequestStreamAroundAsync, player, cf.Position, 5)
	local character = player.Character
	if character and character.Parent then
		Security.allowTeleport(player, 3)
		character:PivotTo(cf)
	end
end

-- Cells ------------------------------------------------------------------------------------------
local cellDoors = {} -- [cell] = { model, block, card, held = open till then }
local shutAt = nil -- when the doors shut in the count or lockdown that's on
local rounded = false -- everybody's been put in their cell this time
local outSince = {} -- [player] = how long they've been out of their cell with the doors shut

local function cellName(index)
	return (index > 8 and "B" or "A") .. (index - 1) % 8 + 1
end
Jail.cellName = cellName

local function nameCards() -- who lives where, on the strip by each door
	local names = {}
	for _, one in crowd do
		if one.bunk then
			names[one.bunk.cell] = names[one.bunk.cell] or {}
			table.insert(names[one.bunk.cell], one.who.Name)
		end
	end
	for _, player in Players:GetPlayers() do
		local jail = of(player)
		if jail and jail.Cell then
			names[jail.Cell] = names[jail.Cell] or {}
			table.insert(names[jail.Cell], 1, player.DisplayName)
		end
	end
	for i, d in cellDoors do
		local label = d.card and d.card:FindFirstChildWhichIsA("TextLabel", true)
		if label then
			label.Text = names[i] and table.concat(names[i], " / ") or ""
		end
	end
end

-- Your bunk: the bottom one in a cell upstairs, the same the whole stay (data.Jail.Cell), so your stash is
-- where you left it. With somebody from your own neighborhood on top, if there's room.
local function cellOf(player)
	local jail = player and of(player)
	local list = spots.Cell
	if not jail or not list then
		return nil
	end
	local first = #list > 8 and 9 or 1
	if not jail.Cell or not list[jail.Cell] or jail.Cell < first then
		local mine = Jail.homeGroup and Jail.homeGroup(player)
		local taken, with = {}, {}
		for _, other in Players:GetPlayers() do
			local theirs = other ~= player and of(other)
			if theirs and theirs.Cell then
				taken[theirs.Cell] = true
			end
		end
		for _, one in crowd do
			if one.bunk then
				with[one.bunk.cell] = one.group
			end
		end
		local best, score
		for i = first, #list do
			local s = rng:NextNumber() + (taken[i] and -10 or 0) + (mine and with[i] == mine and 5 or with[i] and 3 or 0) -- with somebody, best of all one of yours
			if not score or s > score then
				best, score = i, s
			end
		end
		jail.Cell = best
		task.defer(nameCards)
	end
	return jail.Cell
end

-- Where somebody lies on a bunk: on their back, head to the wall.
local function bedOf(index, top)
	local at = spots.Cell[index].Position
	return CFrame.fromMatrix(Vector3.new(at.X - 4.1, at.Y + (top and 5.6 or 2.1) + 0.62, at.Z - 1.9), -Vector3.xAxis, -Vector3.zAxis, -Vector3.yAxis)
end

local function inCellAt(position, index)
	local at = spots.Cell[index]
	return math.abs(position.X - (at.X - 1.2)) < 5 and position.Z < at.Z + 5.2 and position.Z > at.Z - 6.5 and math.abs(position.Y - at.Y) < 8 and position.Y > at.Y - 1
end

-- Somebody the cells have no say over right now.
local function exempt(player)
	return booking[player] or leaving[player] or player:GetAttribute("Booked") or player:GetAttribute("Escorted") or player:GetAttribute("InHole") or player:GetAttribute("Transfer")
		or player:GetAttribute("Visiting") or player:GetAttribute("Downed") or (Jail.excused and Jail.excused(player)) or false
end

local function inOwnCell(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local index = cellOf(player)
	return not root or not index or inCellAt(root.Position, index)
end

local function cell(player)
	local hole = Jail.holeAt and Jail.holeAt(player) -- (Server.Hole: in the box, that's your cell)
	if hole then
		return hole * CFrame.new(0, 3.2, 0)
	end
	local index = cellOf(player)
	return (index and spots.Cell[index] or pick(spots.Cell)) * CFrame.new(0, 3.2, 0)
end

-- Written down the moment they're caught, so leaving the game doesn't get anybody out of it.
function Jail.mark(player, level, why)
	local data = Data.get(player)
	if data and not data.Jail then
		local seconds = County.Sentence[level] * (data.Stays and 1 or County.First)
		data.Stays = (data.Stays or 0) + 1
		data.Jail = { Left = seconds, Of = seconds, L = level, Why = why, Loads = 0, Counts = data.Wanted and data.Wanted.C and table.clone(data.Wanted.C) }
		Moderation.log("Police", "County, " .. math.floor(seconds / 60) .. " minutes, for " .. why, player)
	end
end

local photo -- (player): the booking, set further down

local function enter(player)
	local jail = of(player)
	if not jail then
		return
	end
	open = true
	jail.since = os.clock() -- a count doesn't catch somebody who just got here
	show(player)
	local line = spots.BookIn and spots.BookIn[1]
	if line then -- through booking first
		move(player, line * CFrame.new(0, 3.2, 0))
		booking[player] = { step = "photo", at = os.clock() }
		task.spawn(photo, player)
		return
	end
	move(player, cell(player))
	task.spawn(Looks.change, player)
	Remotes.notify(player, County.Name .. ": " .. long(jail.Left) .. " for " .. jail.Why .. ".")
	if Jail.onEnter then -- (Server.Inside: who already knows you)
		task.delay(4, Jail.onEnter, player, jail)
	end
end

-- walk = out through the property cage and the front door, instead of straight onto the street
-- here = they're already out in the city (Server.Infirmary), so nobody moves them
local function out(player, title, text, walk, here)
	local data = Data.get(player)
	if not data or not data.Jail then
		return
	end
	local left, dirty = data.Jail.Books or 0, math.min(data.Jail.BooksDirty or 0, data.Jail.Books or 0)
	if Jail.onRelease then -- (Server.Inside: what the street hears)
		Jail.onRelease(player, data.Jail)
	end
	Jail.wake(player)
	data.Jail = nil
	booking[player] = nil
	player:SetAttribute("BookStep", nil)
	player:SetAttribute("BookShot", nil)
	Jail.quit(player)
	nameCards()
	player:SetAttribute("Books", nil)
	if left - dirty > 0 then -- what's left on your books, in cash
		Inventory.addCash(player, left - dirty, "back from your books")
	end
	if dirty > 0 then
		Inventory.addCash(player, dirty, nil, nil, true)
	end
	Dialog.close(player)
	-- nothing from the arrest or the booking photo follows them out: cuffs off, feet free
	if Police.holding(player) then
		Police.free(player)
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = false
	end
	if walk and walkOut and spots.BookIn and player.Character then
		walkOut(player, title, text)
		return
	end
	if here then
		show(player)
		task.spawn(Looks.change, player)
		player:SetAttribute("Booked", nil)
		Remotes.notify(player, title .. " " .. text)
		return
	end
	player:SetAttribute("Booked", true)
	task.wait(1.2)
	if not player.Parent then
		return
	end
	show(player)
	task.spawn(Looks.change, player)
	local point = pick(workspace.SpawnPoints:GetChildren())
	move(player, point.CFrame + Vector3.new(0, 4, 0))
	task.wait(0.4)
	player:SetAttribute("Booked", nil)
	Remotes.notify(player, title .. " " .. text)
end

-- Admin panel: let them out now. False if they're not inside.
function Jail.release(player)
	local data = Data.get(player)
	if not data or not data.Jail then
		return false
	end
	task.spawn(out, player, "Released", "You're back on the street.")
	return true
end

-- Time off, in seconds. Negative adds.
local function knock(player, seconds)
	local jail = of(player)
	if jail then
		jail.Left = math.clamp(jail.Left - seconds, 1, County.Sentence[#County.Sentence])
		jail.Of = math.max(jail.Of, jail.Left)
		show(player)
	end
end

-- Work ------------------------------------------------------------------------------------
-- One job done: time off (up to the share of the sentence work can take), pay on your books, and
-- a trustee after enough of them. Returns the seconds off and the dollars.
local worked = {} -- [player] = when they last finished a bit of work
local function earn(player, pay, off, why)
	local jail = of(player)
	if not jail then
		return 0, 0
	end
	local T = County.Jobs.Trustee
	local most = County.Sentence[jail.L] * (jail.Trustee and T.Most or County.Fold.Most)
	off = math.clamp(most - (jail.Worked or 0), 0, off)
	pay = jail.Trustee and math.ceil(pay * T.Pay) or pay
	jail.Worked = (jail.Worked or 0) + off
	worked[player] = os.clock()
	jail.Jobs = (jail.Jobs or 0) + 1
	Jail.respect(player, County.Inside.Gain.Job)
	knock(player, off)
	books(player, pay, why)
	if not jail.Trustee and jail.Jobs + (jail.Loads or 0) >= T.After then
		jail.Trustee = true
		show(player)
		task.spawn(Looks.change, player)
		task.delay(2, Remotes.notify, player, County.Jobs.Lines.Trustee)
	end
	return off, pay
end

local function shut()
	return phase and County.Jobs.Shut[phase.Is] == true
end

local function laundry(part)
	local fold = County.Fold
	local prompt = Use.prompt(part, "Fold a load", "", fold.Hold)
	prompt.MaxActivationDistance = 6
	prompt.PromptButtonHoldBegan:Connect(function(player)
		if of(player) and player.Character then
			player.Character:SetAttribute("Act", "Push")
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(player)
		if player.Character and player.Character:GetAttribute("Act") == "Push" then
			player.Character:SetAttribute("Act", nil)
		end
	end)
	local last = {}
	prompt.Destroying:Once(function()
		table.clear(last)
	end)
	Use.on(prompt, part, function(player)
		local jail = of(player)
		if not jail or os.clock() - (last[player] or 0) < fold.Hold * 0.85 then
			return
		end
		last[player] = os.clock()
		jail.Loads += 1
		jail.Jobs = (jail.Jobs or 0) - 1 -- earn counts it, and loads are already counted
		local off, pay = earn(player, fold.Pay, fold.Off, "laundry")
		Remotes.notify(player, (off > 0 and "One load. " .. math.ceil(off) .. " seconds off, " or "One load. That's all the time they'll take off for work. ") .. "$" .. pay .. " on your books.")
	end)
end

local COURT = require(ReplicatedStorage.Shared.Cellblock).Court.Lines
local function comma(n)
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

-- Getting out the front ----------------------------------------------------------------------
local function window(part)
	local prompt = Use.prompt(part, "Property & release", "")
	prompt.MaxActivationDistance = 7
	Use.on(prompt, part, function(player)
		local jail = of(player)
		if not jail then
			return
		end
		local price = Jail.bail(player)
		local left = clock(math.ceil(jail.Left))
		local choices = { { "lawyer", "Call a lawyer" }, { "leave", "Never mind" } }
		if price then
			table.insert(choices, 1, { "pay", "Pay the $" .. comma(price) })
		end
		Dialog.open(player, part, "Release clerk", price and COURT.Window:format(left, comma(price)) or COURT.NoBail:format(left), choices, function(key)
			if key == "lawyer" and of(player) then
				task.defer(Jail.court, player, part)
				return
			end
			if key ~= "pay" or not of(player) then
				return
			end
			if not Inventory.payBill(player, price, "Bail") then
				Remotes.notify(player, "You don't have it.")
				return
			end
			out(player, "Out on bail.", "Your clothes and keys are at the property window.", true)
		end)
	end)
end

-- Anybody in your crew can pay it, from wherever they are. The Street Fund covers it if they run things.
local function crewInside(player)
	local list = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and of(other) and Orgs.same(player, other) then
			table.insert(list, other)
		end
	end
	return list
end

local function payphone(part)
	local prompt = Use.prompt(part, "Make a call", "")
	prompt.MaxActivationDistance = 5
	local called = setmetatable({}, { __mode = "k" })
	Use.on(prompt, part, function(player)
		local jail = of(player)
		if not jail then
			return
		end
		Dialog.open(player, part, "Payphone", "Dial tone. Somebody scratched WIRES SELLS PHONES into the paint.", {
			{ "crew", "Call your crew about bail" },
			{ "lawyer", "Call a lawyer" },
			{ "collect", "Call somebody collect" },
			{ "leave", "Hang up" },
		}, function(key)
			if key == "collect" and of(player) and Jail.collect then -- (Server.Visits)
				task.defer(Jail.collect, player, part)
				return
			elseif key == "lawyer" and of(player) then -- (Server.Court)
				task.defer(Jail.court, player, part)
				return
			end
			if key ~= "crew" or not of(player) then
				return
			end
			local reached = 0
			if os.clock() - (called[player] or -99) < 30 then
				Remotes.notify(player, "You just called. Give them a minute.")
				return
			end
			for _, other in Players:GetPlayers() do
				if other ~= player and Orgs.same(player, other) and not of(other) then
					reached += 1
					Phone.add(other, "Bonds")
					local price = Jail.bail(player)
					Phone.text(other, "Bonds", price and COURT.Crew:format(player.DisplayName, jail.Why, comma(price)) or COURT.CrewNo:format(player.DisplayName, jail.Why))
				end
			end
			if reached > 0 then
				called[player] = os.clock()
			end
			Remotes.notify(player, reached > 0 and "They know where you are. Now you wait." or "It just rings.")
		end)
	end)
end

local function bonds(player, index)
	local list = crewInside(player)
	if #list == 0 then
		Phone.text(player, "Bonds", "Nobody of yours is in there. Good for you. Bad for me.")
	elseif index == 1 then
		for _, other in list do
			local price = Jail.bail(other)
			Phone.text(player, "Bonds", other.DisplayName .. ", " .. of(other).Why .. ". " .. (price and "$" .. comma(price) .. "." or "No bail."))
		end
	elseif index == 3 and Jail.hire then -- (Server.Court)
		Jail.hire(player, list[1])
	elseif index == 4 and Jail.sendIn then -- (Server.Contraband)
		Jail.sendIn(player, list[1])
	elseif not Jail.bail(list[1]) then
		Phone.text(player, "Bonds", "The judge said no bail for " .. list[1].DisplayName .. ". I can't write what they won't take. Get them a lawyer.")
	else
		local other = list[1]
		local price = Jail.bail(other)
		if Orgs.payFor(player, price, "Bail for " .. other.DisplayName) then
			Phone.text(player, "Bonds", "Done. " .. other.DisplayName .. "'s walking out right now.")
			out(other, "Somebody paid your bail.", player.DisplayName .. " put up $" .. price .. ". Your clothes and keys are at the property window.", true)
		else
			Phone.text(player, "Bonds", "$" .. price .. " for " .. other.DisplayName .. ". Cash on you, or your Street Fund. Not a story.")
		end
	end
end

-- Getting out the back --------------------------------------------------------------------------
local function watching(player) -- a guard who can see them
	local head = player.Character and player.Character:FindFirstChild("Head")
	for _, one in crowd do
		local eye = one.guard and one.person:alive() and one.person.model:FindFirstChild("Head")
		if eye and head then
			local way = head.Position - eye.Position
			if way.Magnitude < County.GuardSees and (way.Magnitude < 8 or one.person.root.CFrame.LookVector:Dot(way.Unit) > 0.1) and Wanted.clear(eye.Position, head.Position) then
				return one
			end
		end
	end
	return nil
end

local function drain(part)
	local prompt = Use.prompt(part, "Cut the grate", "", County.DrainHold)
	prompt.MaxActivationDistance = 6
	local working = {} -- [player] = true while they're on their knees at it
	local function caught(player, guard)
		local jail = of(player)
		working[player] = nil
		if not jail then
			return
		end
		jail.Cutters = nil
		guard.person:say(pick(County.Caught))
		guard.person:face(player.Character.HumanoidRootPart.Position)
		knock(player, -County.CaughtAdds)
		Remotes.notify(player, "They took your bolt cutters. " .. math.floor(County.CaughtAdds / 60) .. " more minutes.")
		move(player, cell(player))
	end
	prompt.PromptButtonHoldBegan:Connect(function(player)
		local jail = of(player)
		if not jail then
			return
		elseif not jail.Cutters then
			Remotes.notify(player, "You'd need bolt cutters.")
			return
		end
		working[player] = true
		player.Character:SetAttribute("Act", "Push")
		Remotes.WorldSound:FireAllClients("Rummage", part.Position)
		while working[player] and of(player) do
			local guard = watching(player)
			if guard then
				caught(player, guard)
				break
			end
			task.wait(0.25)
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(player)
		working[player] = nil
		if player.Character then
			player.Character:SetAttribute("Act", nil)
		end
	end)
	local started = {}
	prompt.PromptButtonHoldBegan:Connect(function(player)
		started[player] = os.clock()
	end)
	Use.on(prompt, part, function(player)
		local jail = of(player)
		local held = os.clock() - (started[player] or math.huge)
		started[player] = nil
		if jail and jail.Cutters and held > County.DrainHold * 0.85 then
			working[player] = nil
			Moderation.log("Police", "Broke out of County", player)
			out(player, "You're out.", "And every cop in the city knows it.")
			Wanted.add(player, "Escape")
		end
	end)
end

-- The people ------------------------------------------------------------------------------------
local function spend(player, price, what)
	if not fromBooks(player, price, what) then
		Remotes.notify(player, "You don't have that on your books.")
		return false
	end
	return true
end

local TALK = {}

function TALK.Wires(player, one, say)
	local jail = of(player)
	if jail.Phone then
		say("Keep it off during count.")
		return
	end
	Dialog.open(player, one.person.root, one.who.Name, "Want to talk to your people without them listening? $" .. County.Phone .. ".", {
		{ "buy", "Buy the phone, $" .. County.Phone }, { "leave", "Not today" },
	}, function(key)
		if key == "buy" and of(player) == jail and spend(player, County.Phone, "A smuggled phone") then
			jail.Phone = true
			show(player)
			say("That's yours. You never met me.")
		end
	end)
end

function TALK.Tito(player, one, say)
	local jail = of(player)
	if jail.Cutters then
		say("Behind the handball wall. Wait until the CO turns around.")
		return
	end
	Dialog.open(player, one.person.root, one.who.Name, "I got bolt cutters. Don't ask me how I got bolt cutters. $" .. County.Cutters .. ".", {
		{ "buy", "Buy them, $" .. County.Cutters }, { "why", "What would I cut with those?" }, { "leave", "I'm good" },
	}, function(key)
		if key == "why" then
			say("You been out to the handball wall? Go look behind it.")
		elseif key == "buy" and of(player) == jail and spend(player, County.Cutters, "Bolt cutters") then
			jail.Cutters = true
			say("If they find them, they're yours.")
		end
	end)
end

function TALK.Cruz(player, one, say)
	local data = Data.get(player)
	local left = County.VouchLoads - data.Jail.Loads
	if data.Vouched then
		say("Tell Chuy his uncle says he's still too skinny.")
	elseif left > 0 then
		say(data.Jail.Loads == 0 and "Sit down. You're blocking my sun. Or go fold something, then maybe we talk." or "I see you working. " .. left .. (left == 1 and " more load" or " more loads") .. ", then come see me.")
	else
		data.Vouched = true
		say("You work. I like that. My nephew's Chuy, behind Diablo Freight on 7th. Steel door. I'll tell him to pay you right.")
		Remotes.notify(player, "Chuy pays you more for cans now.")
	end
end

local function talk(player, one)
	local function say(text)
		one.person:say(text)
	end
	if one.person.sitting and one.person.model:GetAttribute("Lying") then
		say(pick(County.Cells.Lines.Asleep))
		return
	end
	if one.borrowed or one.busy then
		return
	end
	one.person:hold(true)
	one.until_ = os.clock() + 9
	one.person:face(player.Character.HumanoidRootPart.Position)
	local function plain() -- what they'd say without Server.Inside
		if TALK[one.who.Key] then
			TALK[one.who.Key](player, one, say)
		else
			one.line = (one.line or 0) % #one.who.Lines + 1
			say(one.who.Lines[one.line])
		end
	end
	local function rest() -- whatever they'd say if they had nothing to sell
		if Jail.onTalk and not one.post and not one.guard and Jail.onTalk(player, one, say, plain) then
			return
		end
		if one.post then
			one.line = (one.line or 0) % #one.who.Lines + 1
			say(one.who.Lines[one.line])
		elseif one.guard then
			local jail = of(player)
			if jail.Asked then
				say(pick(County.GuardLines))
				return
			end
			Dialog.open(player, one.person.root, one.who.Name, pick(County.GuardLines), {
				{ "bribe", "\"$" .. County.GuardPrice .. " says some of my paperwork gets lost.\"" }, { "leave", "Walk away" },
			}, function(key)
				if key ~= "bribe" or of(player) ~= jail or jail.Asked then
					return
				end
				if (jail.Books or 0) < County.GuardPrice then
					say("With what money?")
					return
				end
				jail.Asked = true
				if rng:NextNumber() < County.GuardOdds then
					fromBooks(player, County.GuardPrice, "paid off " .. one.who.Name)
					knock(player, jail.Left * County.GuardOff)
					say("Paperwork gets lost all the time around here.")
				else
					knock(player, -County.GuardAdds)
					say("That's another minute for every dumb thing you say to me.")
				end
			end)
		elseif TALK[one.who.Key] then
			TALK[one.who.Key](player, one, say)
		else
			one.line = (one.line or 0) % #one.who.Lines + 1
			say(one.who.Lines[one.line])
		end
	end
	local hustle = Jail.hustle[one.who.Key]
	if hustle and not one.post then -- (Server.Hustle: ink, haircuts; Blades; Contraband: one of the officers)
		hustle(player, one, say, rest)
		return
	end
	rest()
end

local function where(one) -- where the schedule has them now
	local now = phase and County.Phases[phase.Is]
	if now and now.Where == "Cell" and one.cell then
		return one.cell
	end
	if barber.part and not one.post and barber.waiting and barber.waiting() and rng:NextNumber() < 0.35 then -- a haircut
		local s = seats[barber.part]
		if s and not s.user then
			return barber.part.CFrame, nil, barber.part
		end
	end
	local sitAt = now and (now.Where == "Chow" and "Chow" or now.Is == "Free" and rng:NextNumber() < 0.4 and "TVSeat")
	if sitAt and parts[sitAt] then -- a free stool or chair
		local free = {}
		local mine = sitAt == "Chow" and Jail.tableOf(one.who.Key) or 0 -- groups eat at their own table, the rest at the open ones
		for _, part in parts[sitAt] do
			if sitAt == "Chow" and (part:GetAttribute("Table") or 0) ~= mine and (mine ~= 0 or Jail.claimed(part:GetAttribute("Table"))) then
				continue
			end
			if seats[part] and not seats[part].user then
				table.insert(free, part)
			end
		end
		if #free > (mine ~= 0 and 1 or 0) then -- (they leave one stool for you)
			local part = pick(free)
			return part.CFrame, nil, part
		end
	end
	local list = now and spots[now.Where] or (rng:NextNumber() < 0.6 and spots.Yard or spots.Stand)
	if now and now.Is == "Free" then
		list = rng:NextNumber() < 0.75 and spots.Stand or spots.Yard
	end
	return pick(list)
end

-- The way between the two floors: Roblox can't find it in one piece, so it's walked in legs.
local TIER, FOOT, TOP = 10.4, Vector3.new(13, 0, 2938.5), Vector3.new(35.4, 10.4, 2938.4)
local function tier(x)
	return Vector3.new(math.clamp(x, -42, 42), TIER, 2933.4)
end
local function route(from, goal)
	local up, to = from.Y > 8, goal.Y > 6
	if not up and not to then
		return { goal }
	end
	local legs = {}
	if up and from.Z < 2931 then -- out of a cell first
		table.insert(legs, tier(from.X - 1.4))
	end
	if up ~= to then
		for _, at in up and { tier(35.4), TOP, FOOT } or { FOOT, TOP, tier(35.4) } do
			table.insert(legs, at)
		end
	end
	if to and (goal.Z < 2931 or math.abs(goal.X - from.X) > 12) then
		table.insert(legs, tier(goal.X))
	end
	table.insert(legs, goal)
	return legs
end

local function live(one) -- walks around, stands around, goes where the schedule says
	local person = one.person
	while person:alive() and open do
		if one.post then -- booking staff keep to their spot
			if not one.away and (person.root.Position - one.post.Position).Magnitude > 2.5 then
				person:go(one.post.Position, 5)
			end
			if not one.away and not (one.until_ and os.clock() < one.until_) then
				person:face((one.post * CFrame.new(0, 0, -6)).Position)
			end
			task.wait(2)
			continue
		end
		if one.guard then -- (Server.Officers has their whole day)
			if Jail.officer then
				Jail.officer(one)
			end
			task.wait(1)
			continue
		end
		while one.borrowed do -- in the middle of something (Server.Block, Trouble, Inside)
			task.wait(0.5)
		end
		if not person:alive() then
			return
		end
		if one.bunk and phase and County.Phases[phase.Is].Where == "Cell" then
			local seen = phase
			local bunk = one.bunk
			local function inside()
				return inCellAt(person.root.Position, bunk.cell)
			end
			if not inside() then -- home before the doors shut
				person:go((one.cell * CFrame.new(-1.45, 0, -7)).Position, 10)
				if phase ~= seen or one.borrowed then
					continue
				end
				person:go((one.cell * CFrame.new(-0.6, 0, -2)).Position, 6)
			end
			if phase ~= seen or one.borrowed or not person:alive() then
				continue
			end
			if not inside() then
				Jail.put(one)
			end
			if seen.Is == "Lockdown" or (seen.Is == "Locked" and rng:NextNumber() < 0.5) then
				task.wait(rng:NextNumber(1, 14)) -- nobody lies down in the same second
				if phase == seen and not one.borrowed and person:alive() then
					person:lie(bedOf(bunk.cell, bunk.top), one.cell * CFrame.new(bunk.top and 1 or 0, person.model:GetAttribute("StandHeight") or 3, 0))
				end
			else -- on the bars, where they can be counted
				local at = one.cell * CFrame.new(bunk.top and 1.9 or -1, 0, -3.2)
				person:go(at.Position, 5)
				person:face((at * CFrame.new(0, 0, -6)).Position)
				person.model:SetAttribute("Act", seen.Is ~= "Count" and "Arms" or nil)
			end
			while phase == seen and person:alive() and not one.borrowed do
				task.wait(0.5)
			end
			person.model:SetAttribute("Act", nil)
			person:stand()
			task.wait(rng:NextNumber(0, 2.5)) -- they don't all walk out at once
			continue
		end
		if one.bunk and inCellAt(person.root.Position, one.bunk.cell) then -- out of the cell first, whatever the hour
			person:go((one.cell * CFrame.new(-1.45, 0, -7)).Position, 8)
			if person:alive() and not one.borrowed and phase and County.Phases[phase.Is].Where ~= "Cell" and inCellAt(person.root.Position, one.bunk.cell) then
				person.trip += 1 -- wedged on the bunk or the door: set down outside it
				person.root.CFrame = one.cell * CFrame.new(-1.45, person.model:GetAttribute("StandHeight") or 3, -7)
			end
		end
		if phase and phase.Is == "Chow" and Jail.chow then -- (Server.Chow: line, tray, table, the whole meal)
			Jail.chow(one)
			task.wait()
			continue
		end
		if phase and phase.Is == "Showers" and Jail.wash then -- (Server.Showers)
			Jail.wash(one)
			task.wait()
			continue
		end
		if phase and phase.Is == "Yard" and Jail.rec and Jail.rec(one) then -- (Server.Rec: the iron, a game, their people)
			task.wait(rng:NextNumber(0.5, 2))
			continue
		end
		if phase and phase.Is == "Free" and Jail.daily and Jail.daily(one) then -- (Server.Daily: their table, the sacks, the phones)
			task.wait(rng:NextNumber(0.5, 2))
			continue
		end
		local goal, _, seatPart = where(one)
		local seen = phase
		if seatPart then -- walk up behind it, sit, and stay till the schedule moves on
			local s = seats[seatPart]
			local mine = { there = false, one = one }
			s.user = mine
			person:go(s.pos, 5.4)
			if person:alive() and s.user == mine and (person.root.Position - s.pos).Magnitude < 4 then
				mine.there = true
				person:sit(CFrame.lookAlong(Vector3.new(s.seat.X, s.pos.Y + Config.SeatHeight, s.seat.Z), s.look))
				local stay = os.clock() + rng:NextNumber(40, 90)
				while os.clock() < stay and phase == seen and person:alive() and not mine.done and not one.borrowed and not (one.until_ and os.clock() < one.until_) do
					task.wait(0.5)
				end
				person:stand()
			end
			if s.user == mine then
				s.user = nil
			end
			if not person:alive() then
				return
			end
			task.wait(rng:NextNumber(1, 3))
			continue
		end
		person:go(goal.Position + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)), 5.4)
		if not person:alive() then
			return
		end
		if one.borrowed then
			continue
		end
		person.model:SetAttribute("Act", rng:NextNumber() < 0.45 and "Arms" or nil)
		local stay = os.clock() + rng:NextNumber(9, 26)
		while os.clock() < stay and phase == seen and not one.borrowed do -- the schedule moving on moves them at once
			task.wait(0.5)
		end
		if not one.borrowed then
			person.model:SetAttribute("Act", nil)
		end
		while one.until_ and os.clock() < one.until_ and not one.borrowed do -- somebody's talking to them
			task.wait(0.5)
		end
		person.held = nil
	end
end

local function add(who, guard, at)
	local person = People.make(at, templates[who])
	person.brave = true
	person.radius = 1.4 -- the tier and the cell doors are narrow
	person.route = route
	local one = { person = person, who = who, guard = guard, post = who.Post and spots[who.Post] and spots[who.Post][who.N or 1] }
	if not guard then
		one.group = Jail.groupOf(who.Key)
		if spots.Cell then -- everybody has a bunk
			one.bunk = Jail.bunks[who.Key] or { cell = #spots.Cell, top = true }
			one.cell = spots.Cell[one.bunk.cell]
		end
	end
	person.onStruck = function(player)
		if Jail.onStruck then
			Jail.onStruck(one, player)
		end
	end
	table.insert(crowd, one)
	task.defer(nameCards)
	local group = one.group and County.Inside.Groups[one.group]
	local prompt = Use.prompt(person.root, "Talk", who.Name .. (group and ", " .. group.Name or "")) -- who they are, and who they're with
	prompt.MaxActivationDistance = 5
	Use.on(prompt, person.root, function(player)
		if of(player) then
			talk(player, one)
		end
	end)
	person.model.Destroying:Once(function()
		local index = table.find(crowd, one)
		if index then
			table.remove(crowd, index)
		end
	end)
	task.spawn(live, one)
end

local function fill()
	local here = {}
	for _, one in crowd do
		here[one.who] = true
	end
	for i, who in County.Inmates do
		if not here[who] and templates[who] then
			add(who, false, pick(i % 2 == 0 and spots.Yard or spots.Stand).Position)
		end
	end
	for i, who in County.Guards do
		if not here[who] and templates[who] then
			add(who, true, spots.Guard[(i - 1) % #spots.Guard + 1].Position)
		end
	end
	for _, who in County.Staff do
		if not here[who] and templates[who] and spots[who.Post] then
			add(who, true, (spots[who.Post][who.N or 1] or spots[who.Post][1]).Position)
		end
	end
end

-- The day ----------------------------------------------------------------------------------------
local function phaseAt(hour)
	local now = County.Schedule[1]
	for _, entry in County.Schedule do
		if hour >= entry.From then
			now = entry
		end
	end
	return now
end

local function hourText(hour)
	local h, m = math.floor(hour), math.floor((hour % 1) * 60 + 0.5)
	return ("%d:%02d %s"):format((h - 1) % 12 + 1, m, h < 12 and "AM" or "PM")
end

-- The sheet pinned up in the block: today's times, the one running now picked out.
local function drawBoard(part)
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face, gui.CanvasSize, gui.LightInfluence = "Schedule", Enum.NormalId.Front, Vector2.new(360, 300), 1
	local paper = Instance.new("Frame")
	paper.Size, paper.Position, paper.BackgroundColor3, paper.BorderSizePixel = UDim2.new(1, -24, 1, -24), UDim2.fromOffset(12, 12), Color3.fromRGB(208, 202, 184), 0
	paper.Rotation = -1.2
	paper.Parent = gui
	local function label(text, y, height, size, color)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency, l.Size, l.Position = 1, UDim2.new(1, -28, 0, height), UDim2.fromOffset(14, y)
		l.Font, l.TextSize, l.TextColor3, l.TextXAlignment, l.Text = Enum.Font.SpecialElite, size, color or Color3.fromRGB(46, 44, 40), Enum.TextXAlignment.Left, text
		l.Parent = paper
		return l
	end
	label("COUNTY CORRECTIONS - DAILY SCHEDULE", 8, 22, 15)
	board = {}
	for i, entry in County.Schedule do
		local row = label(("%-9s %s"):format(hourText(entry.From), County.Phases[entry.Is].Name:upper()), 30 + i * 22, 20, 15, Color3.fromRGB(70, 66, 58))
		board[entry] = row
	end
	label("MISSING COUNT ADDS TIME", 30 + (#County.Schedule + 1) * 22, 20, 12, Color3.fromRGB(128, 40, 34))
	gui.Parent = part
end

local function markBoard()
	for entry, row in board or {} do
		local here = entry == phase
		row.TextColor3 = here and Color3.fromRGB(150, 30, 24) or Color3.fromRGB(70, 66, 58)
		row.Text = (here and "> " or "") .. ("%-9s %s"):format(hourText(entry.From), County.Phases[entry.Is].Name:upper())
	end
end

local function sergeant() -- whoever's on the radio: the sergeant, or any officer
	local any
	for _, one in crowd do
		if one.guard and not one.post and one.person:alive() then
			if one.who.Sergeant then
				return one
			end
			any = any or one
		end
	end
	return any
end

local function nearestGuard(position)
	local best, far = nil, math.huge
	for _, one in crowd do
		if one.guard and not one.post and one.person:alive() then
			local way = one.person.root.Position - position
			local d = way.Magnitude + (math.abs(way.Y) > 7 and 60 or 0) -- the stairs are a long way around
			if d < far then
				best, far = one, d
			end
		end
	end
	return best
end

-- Shut or open. The server decides; Client.Doors slides them.
local function setCell(d, open)
	if (d.model:GetAttribute("Open") == true) == open then
		return false
	end
	d.model:SetAttribute("Open", open or nil)
	d.block.CanCollide = not open
	return true
end

-- Puts an inmate in their cell (they didn't make it back before the doors).
function Jail.put(one)
	local person = one.person
	if one.cell and person:alive() then
		person:stand()
		person.trip += 1
		person.root.CFrame = one.cell * CFrame.new(one.bunk.top and 1 or -0.5, person.model:GetAttribute("StandHeight") or 3, one.bunk.top and 1.5 or -1)
	end
end

-- A CO walks them to their cell: a blink of dark, and they're in it.
local function walkIn(player)
	player:SetAttribute("Booked", true)
	task.wait(0.7)
	if player.Parent and of(player) then
		move(player, cell(player))
		Remotes.notify(player, County.Cells.Lines.Walked:format(cellName(cellOf(player))))
	end
	task.wait(0.4)
	player:SetAttribute("Booked", nil)
end

local missed = 0 -- this count
local function roundUp() -- the doors are shutting: everybody who isn't in their cell
	for _, one in crowd do
		if one.bunk and not one.guard and not one.borrowed and one.person:alive() and not inCellAt(one.person.root.Position, one.bunk.cell) then
			Jail.put(one)
		end
	end
	for _, player in Players:GetPlayers() do
		local jail = of(player)
		if jail and not exempt(player) and not inOwnCell(player) then
			if phase.Is == "Count" and os.clock() - (jail.since or 0) > 60 then
				missed += 1
				knock(player, -County.CountAdds)
				Remotes.notify(player, County.Cells.Lines.Missed:format(math.ceil(County.CountAdds / 60)))
			end
			task.spawn(walkIn, player)
		elseif jail and not exempt(player) and phase.Is == "Lockdown" then
			Remotes.notify(player, County.Cells.Lines.Shut)
		end
	end
end

local function cellTick() -- several times a second while the place is open
	local closed = phase and shutAt and County.Phases[phase.Is].Where == "Cell" and os.clock() >= shutAt
	local moved
	for i, d in cellDoors do
		local open = not closed or os.clock() < (d.held or 0)
		if not open then -- somebody who lives there, standing outside of it
			for _, player in Players:GetPlayers() do
				local jail = of(player)
				local root = jail and jail.Cell == i and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root and not exempt(player) and not inCellAt(root.Position, i) and (root.Position - spots.Cell[i].Position).Magnitude < 13 then
					open = true
				end
				local free = leaving[player] and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if free and inCellAt(free.Position, i) then -- served their time in the middle of the night
					open, d.held = true, os.clock() + 8
				end
			end
		end
		if setCell(d, open) and (not moved or i % 5 == 0) then
			moved = true
			Remotes.WorldSound:FireAllClients("RollUp", d.block.Position)
			if not open then
				task.delay(1.4, function()
					Remotes.WorldSound:FireAllClients("HitMetal", d.block.Position)
				end)
			end
		end
	end
	if closed and not rounded then
		rounded = true
		roundUp()
	end
	for _, player in Players:GetPlayers() do -- out of their cell with the place shut
		if closed and of(player) and not exempt(player) and not inOwnCell(player) then
			outSince[player] = outSince[player] or os.clock()
			if os.clock() - outSince[player] > County.Cells.Out then
				outSince[player] = nil
				task.spawn(walkIn, player)
			end
		else
			outSince[player] = nil
		end
	end
end

function Jail.holdOpen(index, seconds) -- a CO going in (Server.Hustle)
	if cellDoors[index] then
		cellDoors[index].held = os.clock() + seconds
	end
end
function Jail.shut() -- the doors are shut right now
	return shutAt ~= nil and os.clock() >= shutAt
end
Jail.inOwnCell = inOwnCell
Jail.exempt = exempt

-- Sleeping ------------------------------------------------------------------------------------------
local beds = {} -- [cell] = the prompt on its bottom bunk

function Jail.wake(player)
	if not player:GetAttribute("Sleeping") then
		return
	end
	player:SetAttribute("Sleeping", nil)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local index = cellOf(player)
	if character then
		character:SetAttribute("Lying", nil)
	end
	if index and beds[index] then
		beds[index].ActionText = "Lie down"
	end
	if root then
		Security.allowTeleport(player, 2)
		root.Anchored = false
		if index then
			character:PivotTo(spots.Cell[index] * CFrame.new(0, 3.2, 0))
		end
	end
end

local function bed(index)
	local at = spots.Cell[index].Position
	local pad = Instance.new("Part")
	pad.Name, pad.Transparency, pad.Anchored, pad.CanCollide, pad.CanQuery, pad.CanTouch = "BunkSpot", 1, true, false, false, false
	pad.Size, pad.Position = Vector3.one, Vector3.new(at.X - 4.1, at.Y + 2.6, at.Z + 0.4)
	pad.Parent = workspace.City.Jail
	local prompt = Use.prompt(pad, "Lie down", "Your bunk")
	prompt.MaxActivationDistance = 6
	beds[index] = prompt
	Use.on(prompt, pad, function(player)
		if not of(player) or exempt(player) then
			return
		end
		if cellOf(player) ~= index then
			Remotes.notify(player, County.Cells.Lines.NotYours:format(cellName(cellOf(player))))
			return
		end
		if player:GetAttribute("Sleeping") then
			Jail.wake(player)
			return
		end
		local character = player.Character
		local root, humanoid = character.HumanoidRootPart, character:FindFirstChildOfClass("Humanoid")
		humanoid:UnequipTools()
		humanoid.Sit = false
		character:SetAttribute("Fists", nil)
		Security.allowTeleport(player, 2)
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = true
		character:PivotTo(bedOf(index, false))
		character:SetAttribute("Lying", true)
		player:SetAttribute("Sleeping", true)
		prompt.ActionText = "Get up"
		if phase and phase.Is == "Lockdown" then
			Remotes.notify(player, County.Cells.Lines.Sleep)
		end
	end)
end

local function lights(dim)
	for light, bright in tubes do
		if light.Parent then
			light.Brightness = dim and bright * 0.22 or bright
			light.Parent.Color = dim and Color3.fromRGB(96, 104, 92) or Color3.fromRGB(232, 240, 226)
		end
	end
end

local lockUntil = 0 -- Jail.lock: the place is locked down till then, whatever the clock says
local LOCKED = { Is = "Locked", From = -1 }

local function schedule() -- runs once a second while the place is open
	local now = os.clock() < lockUntil and LOCKED or phaseAt(game:GetService("Lighting").ClockTime)
	if now == phase then
		return
	end
	local before = phase
	phase = now
	workspace:SetAttribute("JailPhase", County.Phases[now.Is].Name)
	markBoard()
	lights(County.Phases[now.Is].Dim == true)
	local cells = County.Phases[now.Is].Where == "Cell"
	if not cells then
		shutAt = nil
	elseif now.Is == "Locked" then
		shutAt = os.clock() + County.Cells.Alarm
	elseif not before then
		shutAt = os.clock() + 1 -- the place was already running: they've been in there a while
	elseif not (shutAt and County.Phases[before.Is].Where == "Cell") then
		shutAt = os.clock() + County.Cells.Call
	end
	rounded = cells and shutAt ~= nil and os.clock() > shutAt
	if before and before.Is == "Count" then
		local sarge = sergeant()
		if missed == 0 and sarge then
			sarge.person:say(pick(County.CountClear))
		end
		missed = 0
	end
	if not cells then -- morning
		for _, player in Players:GetPlayers() do
			Jail.wake(player)
		end
	end
	if County.Jobs.Shut[now.Is] then -- put the mop away
		for player in rounds do
			Jail.quit(player)
			Remotes.notify(player, County.Jobs.Lines.Shut)
		end
	end
	if Jail.onPhase then -- (Server.Hustle: shakedowns at a count)
		task.spawn(Jail.onPhase, now.Is, before and before.Is)
	end
	local sarge = sergeant()
	if sarge and before then -- not when the place has just opened: it was already running
		Remotes.WorldSound:FireAllClients("Radio", sarge.person.root.Position + Vector3.yAxis * 2)
		task.delay(before.Is == "Count" and 2.5 or 0.4, function()
			if sarge.person:alive() and phase == now then
				sarge.person:say(pick(County.Phases[now.Is].Call))
			end
		end)
	end
end

-- Booking and release ------------------------------------------------------------------------------
local function staffOf(key)
	for _, one in crowd do
		if one.who.Key == key and one.person:alive() then
			return one
		end
	end
	return nil
end

local function speaker(key, player) -- says it out loud, or on your screen if they're not there
	local one = staffOf(key)
	return function(text)
		if one and one.person:alive() then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root then
				one.until_ = os.clock() + 4
				one.person:face(root.Position)
			end
			one.person:say(text)
		else
			Remotes.notify(player, text)
		end
	end
end

local function snap()
	local camera = wing.camera
	if camera then
		Remotes.WorldSound:FireAllClients("Shutter", camera.Position)
		local flash = camera:FindFirstChild("Flash")
		if flash then
			flash.Enabled = true
			task.delay(0.12, function()
				flash.Enabled = false
			end)
		end
	end
end

local booked = {} -- [player] = when they finished booking and the gate to the block opened for them

local function tell(player, step) -- the line at the bottom of their screen (Client.Booking)
	player:SetAttribute("BookStep", step and County.Booking.Steps[step] or nil)
	local to = step == "prints" and "PrintsCounter" or step == "bag" and "PropertyCounter" or step == "block" and "BookGate"
	local place = to and workspace.City.Jail:FindFirstChild(to, true)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if place and root then -- their eyes go to where they're going (Client.View)
		local way = (place:GetPivot().Position - root.Position) * Vector3.new(1, 0, 1)
		if way.Magnitude > 1 then
			character:SetAttribute("FaceTo", way.Unit)
		end
	end
end

-- People in here squeeze past you instead of climbing over you when you're standing in a door.
local function slim(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local from, to = "Default", "Jailed"
	if not of(player) then
		from, to = to, from
	end
	if root.CollisionGroup == from then
		for _, part in character:GetChildren() do
			if part:IsA("BasePart") and part.CollisionGroup == from then
				part.CollisionGroup = to
			end
		end
	end
end

local function slate(character, name, number) -- the board they hold up
	local torso = character:FindFirstChild("UpperTorso")
	if not torso then
		return nil
	end
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material = "BookSlate", Vector3.new(2.1, 1.15, 0.08), Color3.fromRGB(24, 25, 28), Enum.Material.SmoothPlastic
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = false, false, false, true
	p.CFrame = torso.CFrame * CFrame.new(0, -0.1, -1.22) * CFrame.Angles(math.rad(-6), 0, 0)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 90, 0.8
	gui.Parent = p
	for i, line in { "LOS DIABLOS COUNTY", name:upper(), number } do
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency, label.TextScaled, label.Text = 1, true, line
		label.Font, label.TextColor3 = Enum.Font.SpecialElite, Color3.fromRGB(224, 222, 210)
		label.Size, label.Position = UDim2.fromScale(0.9, i == 2 and 0.36 or 0.24), UDim2.fromScale(0.05, ({ 0.06, 0.32, 0.7 })[i])
		label.Parent = gui
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = torso, p
	weld.Parent = p
	p.Parent = character
	return p
end

photo = function(player)
	local B = County.Booking
	local say = speaker("Pruitt", player)
	local note = Police.notes[player]
	local jail = of(player)
	player:SetAttribute("BookShot", true)
	tell(player, "photo")
	task.wait(2.4) -- the screen coming back
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local line = spots.BookIn[1]
	local board
	local function done()
		player:SetAttribute("BookShot", nil)
		if board then
			board:Destroy()
		end
		if root and root.Parent then
			root.Anchored = false
			character:SetAttribute("Act", nil)
		end
	end
	if not booking[player] or not root or not jail then
		done()
		return
	end
	character:SetAttribute("Fists", nil)
	root.Anchored = true -- hold still
	character:SetAttribute("Act", "Ball")
	board = slate(character, player.DisplayName, ("LD-%06d"):format(player.UserId % 1000000))
	local front = CFrame.lookAlong(Vector3.new(line.X, root.Position.Y, line.Z), line.LookVector)
	for i, shot in { { "Line", 0, "photo" }, { "Left", math.pi / 2, "left" }, { "Right", -math.pi / 2, "right" } } do
		if not booking[player] or not root.Parent then
			break
		end
		tell(player, shot[3])
		local words = pick(B[shot[1]])
		say(i == 1 and words:format(note and note.why or jail.Why) or words)
		task.wait(i == 1 and 2.6 or 1)
		Security.allowTeleport(player, 3)
		game:GetService("TweenService"):Create(root, TweenInfo.new(0.8, Enum.EasingStyle.Sine), { CFrame = front * CFrame.Angles(0, shot[2], 0) }):Play()
		task.wait(1.7)
		snap()
		task.wait(1.1)
	end
	done()
	if booking[player] then
		booking[player].step = "prints"
		tell(player, "prints")
		say(pick(B.Prints))
	end
end

-- Four presses on the scanner, one thing at a time.
local function prints(player, part)
	local b = booking[player]
	local say = speaker("Pruitt", player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	b.step = "press"
	tell(player, "press")
	character:SetAttribute("Fists", nil)
	Security.allowTeleport(player, 3)
	root.Anchored = true
	root.CFrame = CFrame.lookAt(Vector3.new(part.Position.X, root.Position.Y, part.Position.Z + 2.5), Vector3.new(part.Position.X, root.Position.Y, part.Position.Z))
	local glass = part.Parent:FindFirstChild("PrintGlass")
	for i, words in County.Booking.Press do
		if booking[player] ~= b or not root.Parent then
			break
		end
		say(words)
		character:SetAttribute("Act", ({ "PrintR", "PrintL", "PrintB" })[i])
		task.wait(1.1)
		if i < 4 then
			Remotes.WorldSound:FireAllClients("DoorLocked", part.Position + Vector3.yAxis * 2) -- the beep
			if glass then
				glass.Material = Enum.Material.Neon
				task.wait(0.5)
				glass.Material = Enum.Material.Glass
			end
		end
		task.wait(0.5)
	end
	if root.Parent then
		root.Anchored = false
		character:SetAttribute("Act", nil)
	end
	if booking[player] == b then
		b.step = "bag"
		tell(player, "bag")
		say(pick(County.Booking.Bag))
	end
end

local function finishBooking(player, byClerk)
	local B = County.Booking
	local jail = of(player)
	booking[player] = nil
	if not jail then
		return
	end
	local note = Police.notes[player]
	Police.notes[player] = nil
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and root.Anchored then
		root.Anchored = false
	end
	if byClerk then
		local said = {}
		if note then
			if #note.found > 0 then
				table.insert(said, B.Took:format(table.concat(note.found, ", ")))
			end
			table.insert(said, note.fine > 0 and B.Fine:format(note.fine) or B.NoFine)
			if note.easy then
				table.insert(said, B.Easy)
			end
		end
		speaker("Dunbar", player)(#said > 0 and table.concat(said, " ") or "Everything in the bag.")
		if wing.bag then
			wing.bag.Transparency = 0
			task.delay(14, function()
				wing.bag.Transparency = 1
			end)
		end
	else
		speaker("Pruitt", player)(B.Hurry)
	end
	player:SetAttribute("BookShot", nil)
	tell(player, "block")
	booked[player] = math.huge -- (the gate waits till they're dressed)
	task.spawn(function() -- the county's clothes: a blink of dark while you change
		if byClerk then
			task.wait(2.6)
			speaker("Dunbar", player)(B.Oranges)
			task.wait(0.8)
			player:SetAttribute("Booked", true)
			task.wait(0.7)
		end
		Looks.change(player)
		if byClerk then
			Remotes.WorldSound:FireAllClients("Cloth", wing.bag and wing.bag.Position or root.Position)
			task.wait(0.5)
			player:SetAttribute("Booked", nil)
		end
		booked[player] = of(player) and os.clock() or nil
	end)
	local sentence = long(jail.Left):gsub("^%l", string.upper) .. " for " .. jail.Why
	task.delay(byClerk and 5.4 or 2, function()
		if of(player) then
			speaker("Pruitt", player)(pick(B.Done):format(sentence))
		end
	end)
	task.delay(byClerk and 8.5 or 5.5, function() -- booked in after lights out (or in a count): new, no phone, no idea
		-- where their bunk is, so the officer takes them, or they'd miss the count for it
		if of(player) and shut() and not player:GetAttribute("InHole") and not player:GetAttribute("Downed") then
			speaker("Pruitt", player)(B.LightsOut)
			task.wait(1.5)
			if of(player) and shut() then
				move(player, cell(player))
			end
		end
	end)
	Remotes.notify(player, County.Name .. ": " .. sentence .. ".")
	task.delay(4, function() -- which cell is yours
		local index = of(player) and cellOf(player)
		if index then
			show(player)
			local K = County.Cells.Lines
			Remotes.notify(player, K.Yours:format(cellName(index), index > 8 and K.Up or K.Down))
		end
	end)
	if Jail.onEnter then -- (Server.Inside: who already knows you)
		task.delay(6, Jail.onEnter, player, jail)
	end
end

walkOut = function(player, title, text)
	leaving[player] = { since = os.clock() }
	player:SetAttribute("Jailed", nil) -- free; the phone and your clothes come back with the bag
	player:SetAttribute("JailedFor", nil)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local guard = root and nearestGuard(root.Position)
	if guard then
		guard.person:face(root.Position)
		guard.person:say(pick(County.Release.Call))
	end
	Remotes.notify(player, title .. " " .. text)
end

local function collect(player)
	local left = leaving[player]
	left.collected = true
	show(player) -- the phone's back
	task.spawn(Looks.change, player)
	local say = speaker("Dunbar", player)
	say(pick(County.Release.Collect))
	task.delay(3, function()
		if leaving[player] then
			say(County.Release.Bus)
		end
	end)
end

local function counter(part) -- the property cage: your bag in, your bag out
	local prompt = Use.prompt(part, "Talk to the clerk", "Property")
	prompt.MaxActivationDistance = 7
	Use.on(prompt, part, function(player)
		local b = booking[player]
		if b and b.step == "bag" then
			finishBooking(player, true)
		elseif leaving[player] and not leaving[player].collected then
			collect(player)
		elseif b then
			speaker("Dunbar", player)("Pictures and prints first. Then me.")
		else
			local clerk = staffOf("Dunbar")
			if clerk then
				clerk.line = (clerk.line or 0) % #clerk.who.Lines + 1
				speaker("Dunbar", player)(clerk.who.Lines[clerk.line])
			end
		end
	end)
end

local function scanner(part)
	local prompt = Use.prompt(part, "Hand on the glass", "Prints", 0.4)
	prompt.MaxActivationDistance = 6
	Use.on(prompt, part, function(player)
		local b = booking[player]
		if b and b.step == "prints" then
			prints(player, part)
		end
	end)
end

local function setDoor(opened)
	local door = wing.door
	if not door or wing.opened == opened then
		return
	end
	wing.opened = opened
	door.CanCollide = not opened
	Remotes.WorldSound:FireAllClients(opened and "DoorOpen" or "DoorShut", door.Position)
	local from, to = door.CFrame, opened and wing.doorAt * CFrame.new(0, 0, -4.1) or wing.doorAt
	task.spawn(function()
		for t = 0, 1, 0.1 do
			door.CFrame = from:Lerp(to, t * t * (3 - 2 * t))
			task.wait(0.03)
		end
		door.CFrame = to
	end)
end

local function gate() -- the steel door opens for somebody who's free, never with an inmate next to it
	local door = wing.door
	if not door then
		return
	end
	local function near(player, reach)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local flat = root and (root.Position - wing.doorAt.Position) * Vector3.new(1, 0, 1)
		return flat and flat.Magnitude < reach
	end
	local free, inmate = false, false
	for _, player in Players:GetPlayers() do
		if leaving[player] and leaving[player].collected and near(player, 9) then
			free = true
		elseif of(player) and near(player, 8) then
			inmate = true
		end
	end
	if free and not inmate then
		wing.until_ = os.clock() + 2.5
	end
	setDoor(os.clock() < (wing.until_ or 0) and not inmate)
end

-- The barred gate between booking and the block: open for somebody who's just been booked, or who's
-- free and on their way out. Once you're in the block there's no going back.
local function blockGate()
	local g = wing.gate
	if not g then
		return
	end
	local open = false
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root or root.Position.Z < 2000 then
			continue
		end
		local side = root.Position.X - g.at.X -- over 0 = in booking
		local flat = ((root.Position - g.at.Position) * Vector3.new(1, 0, 1)).Magnitude
		local inWing = side > 0.8 and root.Position.X < wing.doorAt.X + 1 and root.Position.Z > 2927 and root.Position.Z < 2963
		if leaving[player] then
			open = open or flat < 12
		elseif not of(player) then
			open = open or flat < 9 and not inWing
		elseif booking[player] then
			continue
		elseif booked[player] == math.huge then
			continue
		elseif booked[player] then
			if inWing then
				open = open or flat < 26
				if os.clock() - booked[player] > County.Booking.Linger and not player:GetAttribute("Booked") then
					booked[player] = os.clock()
					speaker("Pruitt", player)(pick(County.Booking.Move))
					move(player, g.at * CFrame.new(-5, 3.2, 0))
				end
			elseif side < -3 then -- in: it shuts behind you
				booked[player] = nil
				tell(player, nil)
			else
				open = true
			end
		elseif inWing and not player:GetAttribute("InHole") and not (Jail.excused and Jail.excused(player)) then -- shouldn't be in here at all
			move(player, g.at * CFrame.new(-5, 3.2, 0))
		end
	end
	if g.open ~= open then
		g.open = open
		g.block.CanCollide = not open
		Remotes.WorldSound:FireAllClients(open and "DoorOpen" or "DoorShut", g.at.Position)
		local from, to = g.model:GetPivot(), open and g.at * CFrame.new(0, 0, -4.1) or g.at
		task.spawn(function()
			for k = 0.1, 1, 0.1 do
				if g.open ~= open then
					return
				end
				g.model:PivotTo(from:Lerp(to, k * k * (3 - 2 * k)))
				task.wait(0.03)
			end
			g.model:PivotTo(to)
		end)
	end
end

local function slipped(player) -- an inmate who got out the front: dragged back in
	local jail = of(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not jail or not root or not wing.doorAt or root.Position.Z < 2000 or (Jail.excused and Jail.excused(player)) then
		return -- (out in the city on a transfer, with a deputy)
	end
	if (root.Position - wing.doorAt.Position):Dot(wing.out) > 1.5 then
		if booking[player] then
			finishBooking(player, false)
		end
		knock(player, -County.CaughtAdds)
		move(player, cell(player))
		Remotes.notify(player, pick(County.Release.Caught))
	end
end

local riding = false
local function bus()
	local stop = spots.BusStop and spots.BusStop[1]
	local asset = ServerStorage:FindFirstChild("CityAssets") and ServerStorage.CityAssets:FindFirstChild("Bus")
	if riding or not stop or not asset then
		return
	end
	riding = true
	local Bus = County.Bus
	local coach = asset:Clone()
	coach.Anchored, coach.CanCollide, coach.CanQuery = true, false, false
	local lane = stop * CFrame.new(0, 0, -5) -- the stop faces the road
	local base = CFrame.new(lane.X, stop.Y + coach.Size.Y / 2 + 0.05, lane.Z) * CFrame.Angles(0, math.pi, 0) -- heading south, the door on the stop's side
	local function drive(from, to, seconds, slowing)
		local started = os.clock()
		while true do
			local t = math.min((os.clock() - started) / seconds, 1)
			local k = slowing and 1 - (1 - t) ^ 2 or t * t
			coach.CFrame = base * CFrame.new(0, 0, -(from + (to - from) * k))
			if t >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
		end
	end
	coach.CFrame = base * CFrame.new(0, 0, 170)
	coach.Parent = workspace
	Remotes.WorldSound:FireAllClients("TruckHorn", coach.Position)
	drive(-170, 0, Bus.Come, true)
	Remotes.WorldSound:FireAllClients("CarDoor", coach.Position)
	task.wait(Bus.Stop)
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and not of(player) and (root.Position - stop.Position).Magnitude < Bus.Reach then
			task.spawn(function() -- on the bus, a dark ride, off in the city
				player:SetAttribute("Booked", true)
				task.wait(1.4)
				leaving[player] = nil
				if player.Parent then
					show(player)
					local point = pick(workspace.SpawnPoints:GetChildren())
					move(player, point.CFrame + Vector3.new(0, 4, 0))
					task.wait(0.5)
					player:SetAttribute("Booked", nil)
					Remotes.notify(player, County.Release.Off)
				end
			end)
		end
	end
	task.wait(1)
	drive(0, 170, 5, false)
	coach:Destroy()
	riding = false
end

local function busStop(part)
	local prompt = Use.prompt(part, "Wait for the bus", "County 9")
	prompt.MaxActivationDistance = 9
	local eye = Instance.new("Attachment") -- the spot is on the ground under your feet: lift the prompt to where you look
	eye.Position = Vector3.new(0, 4, 0)
	eye.Parent = part
	prompt.Parent = eye
	Use.on(prompt, part, function(player)
		if not of(player) then
			task.spawn(bus)
		end
	end)
end

-- The TV ---------------------------------------------------------------------
local function tv(screen)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.LightInfluence, gui.Brightness = Enum.NormalId.Front, 0, 1.3
	gui.CanvasSize = Vector2.new(600, 340)
	local back = Instance.new("Frame")
	back.Size, back.BorderSizePixel = UDim2.fromScale(1, 1), 0
	back.BackgroundColor3 = Color3.fromRGB(22, 34, 52)
	back.Parent = gui
	local function label(text, y, h, size, color, bold)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency, l.Position, l.Size = 1, UDim2.new(0, 24, 0, y), UDim2.new(1, -48, 0, h)
		l.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
		l.TextSize, l.TextColor3, l.TextWrapped = size, color, true
		l.TextXAlignment, l.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
		l.Text = text
		l.Parent = back
		return l
	end
	label(County.TV.Channel .. "  NEWS", 18, 30, 24, Color3.fromRGB(214, 196, 120), true)
	local bar = Instance.new("Frame")
	bar.Position, bar.Size, bar.BorderSizePixel = UDim2.new(0, 0, 1, -46), UDim2.new(1, 0, 0, 46), 0
	bar.BackgroundColor3 = Color3.fromRGB(150, 40, 36)
	bar.Parent = back
	local story = label("", 76, 200, 38, Color3.fromRGB(232, 232, 226), true)
	local ticker = label("", 0, 46, 22, Color3.fromRGB(240, 236, 226), false)
	ticker.Parent, ticker.Position, ticker.TextYAlignment = bar, UDim2.new(0, 24, 0, 0), Enum.TextYAlignment.Center
	gui.Parent = screen
	local glow = Instance.new("SurfaceLight")
	glow.Face, glow.Range, glow.Brightness, glow.Angle = Enum.NormalId.Front, 12, 0.6, 120
	glow.Color = Color3.fromRGB(150, 170, 210)
	glow.Parent = screen
	local n = 0
	task.spawn(function()
		while screen.Parent do
			local off = phase and County.Phases[phase.Is].Dim
			back.Visible, glow.Enabled = not off, not off
			local lines = {}
			for line in string.gmatch(ReplicatedStorage:GetAttribute("RadioNews") or "", "[^\n]+") do
				table.insert(lines, line)
			end
			for _, line in County.TV.Filler do
				table.insert(lines, line)
			end
			n += 1
			story.Text = lines[(n - 1) % #lines + 1]
			ticker.Text = hourText(game:GetService("Lighting").ClockTime) .. "   " .. lines[n % #lines + 1]
			task.wait(County.TV.Every)
		end
	end)
end

-- The commissary window: soups, snacks, coffee and stamps, off your books.
local function commissary(part)
	local prompt = Use.prompt(part, "Commissary", "Window")
	prompt.MaxActivationDistance = 7
	local C = County.Commissary
	local function shop(player, more)
		local jail = of(player)
		if not jail or not Use.near(player, part, 10) then
			return
		end
		local say = speaker("Reyes", player)
		local now = phase and phase.Is
		if now == "Lockdown" or now == "Count" then
			say(pick(C.Shut))
			return
		end
		-- soups and stamps up front, the rest on a second page (the dialog holds 8 choices)
		local choices = {}
		for i, entry in C.Items do
			if (entry.Front == true) ~= (more == true) then
				table.insert(choices, { "buy|" .. i, Items[entry.Id].Name .. "  $" .. entry.Price })
			end
		end
		local clean = Inventory.clean(player)
		if more then
			table.insert(choices, { "back", "Soups and stamps" })
		else
			table.insert(choices, { "more", "Snacks and coffee" })
			for _, amount in C.FromBank do
				if clean >= amount then
					table.insert(choices, { "bank|" .. amount, "Put $" .. amount .. " on your books from the bank" })
				end
			end
		end
		if not more then -- the second page is full: "back" is the way out
			table.insert(choices, { "leave", "That's all" })
		end
		Dialog.open(player, part, "Ms. Reyes", C.Hello:format(jail.Books or 0), choices, function(key)
			if of(player) ~= jail or not Use.near(player, part, 10) then
				return
			end
			if key == "more" or key == "back" then
				shop(player, key == "more")
				return
			elseif type(key) == "string" and key:sub(1, 5) == "bank|" then
				local amount = tonumber(key:sub(6)) or 0
				if table.find(C.FromBank, amount) and Inventory.payClean(player, amount, "Put on your jail books") then
					books(player, amount, "your bank account")
					say(C.Put:format(amount))
				end
			elseif type(key) == "string" and key:sub(1, 4) == "buy|" then
				local entry = C.Items[tonumber(key:sub(5)) or 0]
				if not entry then
					return
				end
				if (jail.Books or 0) < entry.Price then
					say(pick(C.Broke))
					return
				end
				jail.Books -= entry.Price
				player:SetAttribute("Books", jail.Books)
				Data.ledger(player, 0, "-$" .. entry.Price .. " off your books: " .. Items[entry.Id].Name)
				Inventory.addGoods(player, entry.Id, 1)
				Remotes.WorldSound:FireAllClients("Rummage", part.Position)
				say(pick(C.Sold))
			else
				return
			end
			task.delay(0.3, shop, player, more) -- anything else?
		end)
	end
	Use.on(prompt, part, shop)
end

-- Somebody outside puts money on an inmate's books from the Bank app.
local function sendBooks(player, userId, amount)
	local other = Players:GetPlayerByUserId(userId)
	amount = math.floor(amount)
	if not other or other == player or not of(other) or of(player) then
		return
	end
	if amount < County.Books.Least or amount > County.Books.Most then
		return
	end
	if not Inventory.payClean(player, amount, "Books for " .. other.DisplayName) then
		Remotes.notify(player, "Not enough clean money for that.")
		return
	end
	books(other, amount, "from " .. player.DisplayName)
	Remotes.notify(other, player.DisplayName .. " put $" .. amount .. " on your books.")
	Remotes.notify(player, "$" .. amount .. " on " .. other.DisplayName .. "'s books.")
end

-- Pots in the kitchen: hold to scrub, like laundry.
local function pots(part)
	local job = County.Jobs.Pots
	local prompt = Use.prompt(part, "Scrub pots", "Kitchen", job.Hold)
	prompt.MaxActivationDistance = 6
	prompt.PromptButtonHoldBegan:Connect(function(player)
		if of(player) and player.Character then
			player.Character:SetAttribute("Act", "Push")
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(player)
		if player.Character and player.Character:GetAttribute("Act") == "Push" then
			player.Character:SetAttribute("Act", nil)
		end
	end)
	local last = {}
	Use.on(prompt, part, function(player)
		if not of(player) or os.clock() - (last[player] or 0) < job.Hold * 0.85 then
			return
		end
		if shut() then
			Remotes.notify(player, County.Jobs.Lines.Shut)
			return
		end
		last[player] = os.clock()
		local off, pay = earn(player, job.Pay, job.Off, "kitchen")
		Remotes.WorldSound:FireAllClients("Rummage", part.Position)
		if rng:NextNumber() < 0.35 then
			speaker("Lou", player)(pick(County.Jobs.Lines.Pots))
		end
		Remotes.notify(player, "Pots done. " .. (off > 0 and math.ceil(off) .. " seconds off, " or "") .. "$" .. pay .. " on your books.")
	end)
end

-- For Server.Yard: who's inside, what the day is doing, and an inmate to play against.
Jail.inside = of
function Jail.booking(player) -- still at the counter: photo, prints, bag
	return booking[player] ~= nil
end
-- Lockdown (Server.Trouble): everybody to their cells till it's over.
function Jail.lock(seconds)
	lockUntil = math.max(lockUntil, os.clock() + seconds)
	schedule()
end
function Jail.locked()
	return os.clock() < lockUntil
end
function Jail.inCell(player, range) -- standing by their own bunk
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local bunk = cellOf(player) and spots.Cell and spots.Cell[cellOf(player)]
	return root and bunk and math.abs(root.Position.Y - bunk.Y) < 8 and ((root.Position - bunk.Position) * Vector3.new(1, 0, 1)).Magnitude < (range or 8) or false
end
function Jail.working(player) -- on a job right now: nobody sends them off
	return rounds[player] ~= nil or os.clock() - (worked[player] or -math.huge) < 25
end
function Jail.toCell(player)
	move(player, cell(player))
end
Jail.move = move -- (player, cf), lets the anti-cheat know first
function Jail.freed(player, title, text) -- (Server.Court) let go, out the front
	out(player, title, text, true)
end
function Jail.escape(player, title, text, here) -- (Server.Breakout, Server.Infirmary) gone, sentence and all, with a warrant
	Moderation.log("Police", "Broke out of County", player)
	out(player, title, text, nil, here)
	Wanted.add(player, "Escape")
end
function Jail.spotsOf(name) -- the CFrames of every spot with that name
	return spots[name] or {}
end
-- Somebody who isn't one of the regulars (Server.Faces). who = { Key, Name, Seed, Lines }.
function Jail.bring(who)
	if not open or not spots.Stand then
		return nil
	end
	if not templates[who] then
		local ok, model = pcall(Looks.npc, "Inmate", who.Seed, "him")
		templates[who] = ok and model or nil
	end
	if not templates[who] then
		return nil
	end
	add(who, false, pick(spots.Stand).Position)
	for _, one in crowd do
		if one.who == who then
			return one
		end
	end
	return nil
end
function Jail.drop(one)
	templates[one.who] = nil
	if one.person:alive() then
		one.person:remove()
	end
end
Jail.hustle = {} -- [inmate key] = function(player, one, say, rest): somebody with something to sell
Jail.cellOf = cellOf -- (player) the index of their cell, for the stash
function Jail.cellAt(index) -- where that cell's bunk is
	return spots.Cell and spots.Cell[index]
end
-- [inmate key] = { cell, top }: most of a group downstairs, the last of each on a top bunk upstairs.
Jail.bunks = {}
do
	local down, up = {}, {}
	for _, gk in { "Flats", "Ceniza", "Harbor", "Kingsdale", "Jade" } do
		local g = County.Inside.Groups[gk]
		table.insert(down, g.Boss)
		for i, key in g.Members do
			table.insert(i == #g.Members and up or down, key)
		end
	end
	while #down > 16 do
		table.insert(up, table.remove(down))
	end
	for i, key in down do
		Jail.bunks[key] = { cell = (i + 1) // 2, top = i % 2 == 1 }
	end
	for i, key in up do
		Jail.bunks[key] = { cell = 8 + i, top = true }
	end
end
function Jail.groupOf(key) -- the group an inmate is with, and whether they run it
	for gk, g in County.Inside.Groups do
		if g.Boss == key then
			return gk, true
		elseif table.find(g.Members, key) then
			return gk, false
		end
	end
	return nil
end
Jail.knock = knock -- (player, seconds) time off; negative adds
Jail.watching = function(player) -- a guard who can see them, or nil
	return watching(player)
end
Jail.nearestGuard = function(position)
	return nearestGuard(position)
end
Jail.speaker = function(key, player)
	return speaker(key, player)
end
do
	local lists = {}
	function Jail.seats(name) -- [spot part] = { pos, seat, look, user }: the stools or chairs with that spot name
		if not lists[name] then
			lists[name] = {}
			for _, part in parts[name] or {} do
				lists[name][part] = seats[part]
			end
		end
		return lists[name]
	end
end
Jail.crowd = crowd -- { person, who, guard }, for Server.Inside
function Jail.respect(player, amount, why) -- (Server.Inside sets onRespect)
	if Jail.onRespect then
		Jail.onRespect(player, amount, why)
	end
end
function Jail.tableOf(key) -- the chow table an inmate's group owns (0 = none)
	for _, g in County.Inside.Groups do
		if g.Boss == key or table.find(g.Members, key) then
			return g.Table
		end
	end
	return 0
end
function Jail.claimed(index)
	for _, g in County.Inside.Groups do
		if g.Table == index then
			return true
		end
	end
	return false
end
function Jail.now()
	return phase and phase.Is
end
function Jail.borrow(near) -- the nearest inmate who isn't working a post; holds them till giveBack
	local best, far = nil, math.huge
	for _, one in crowd do
		if not one.guard and not one.post and not one.borrowed and one.person:alive() then
			local d = (one.person.root.Position - near).Magnitude
			if d < far then
				best, far = one, d
			end
		end
	end
	if best then
		best.borrowed = true
		best.until_ = os.clock() + 3600
		best.person.model:SetAttribute("Act", nil)
	end
	return best
end
function Jail.giveBack(one)
	one.borrowed, one.until_ = nil, nil
end

-- The mop and the book cart: a round of stops, one at a time, that only you can do.
function Jail.quit(player)
	local r = rounds[player]
	rounds[player] = nil
	if r and r.stop then
		r.stop:Destroy()
	end
end

local function stop(player)
	local r = rounds[player]
	if not r then
		return
	end
	if r.stop then
		r.stop:Destroy()
		r.stop = nil
	end
	local job = County.Jobs[r.kind]
	if r.left <= 0 then
		rounds[player] = nil
		local off, pay = earn(player, job.Pay, job.Off, r.kind == "Mop" and "mopping" or "book cart")
		Remotes.notify(player, County.Jobs.Lines.Done:format(pay, off > 0 and ", " .. math.ceil(off) .. " seconds off" or ""))
		return
	end
	local choices = {}
	for _, spot in r.list do
		if spot ~= r.last then
			table.insert(choices, spot)
		end
	end
	local spot = pick(choices)
	local cf = spot.CFrame
	r.last = spot
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanTouch, part.CastShadow = true, false, false, false
	if r.kind == "Mop" then -- a wet mess on the floor
		part.Name = "WetFloor"
		part.Size = Vector3.new(rng:NextNumber(2.6, 4), 0.05, rng:NextNumber(2, 3.2))
		part.CFrame = CFrame.new(cf.Position + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
		part.Material, part.Color, part.Transparency, part.Reflectance = Enum.Material.Glass, Color3.fromRGB(70, 74, 70), 0.35, 0.15
	else -- a request slip stuck in the bars
		part.Name = "BookSlip"
		part.Size = Vector3.new(0.7, 1, 0.05)
		part.CFrame = cf
		part.Material, part.Color = Enum.Material.Fabric, Color3.fromRGB(226, 220, 196)
	end
	part.Parent = workspace.City.Jail
	r.stop = part
	if r.kind == "Mop" and r.left < job.Stops then
		Remotes.notify(player, "Next one's by " .. (spot:GetAttribute("Near") or "the tables") .. ".")
	end
	local prompt = Use.prompt(part, r.kind == "Mop" and "Mop" or "Hand out a book", "", job.Hold)
	prompt.MaxActivationDistance = 6
	prompt.PromptButtonHoldBegan:Connect(function(who)
		if who == player and player.Character then
			player.Character:SetAttribute("Act", "Push")
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(who)
		if who.Character and who.Character:GetAttribute("Act") == "Push" then
			who.Character:SetAttribute("Act", nil)
		end
	end)
	Use.on(prompt, part, function(who)
		if who ~= player then
			Remotes.notify(who, County.Jobs.Lines.Theirs)
			return
		end
		if rounds[player] ~= r or r.stop ~= part then
			return
		end
		r.left -= 1
		if r.kind == "Cart" then
			Remotes.WorldSound:FireAllClients("Rummage", part.Position)
		end
		stop(player)
	end)
end

local function station(part, kind, list, ask)
	local prompt = Use.prompt(part, ask, "", 0)
	prompt.MaxActivationDistance = 6
	Use.on(prompt, part, function(player)
		if not of(player) then
			return
		end
		if shut() then
			Remotes.notify(player, County.Jobs.Lines.Shut)
			return
		end
		if rounds[player] then
			Remotes.notify(player, County.Jobs.Lines.Busy)
			return
		end
		if #list < 2 then
			return
		end
		rounds[player] = { kind = kind, left = County.Jobs[kind].Stops, list = list }
		stop(player)
		local first = rounds[player] and rounds[player].last
		if kind == "Mop" and first then
			Remotes.notify(player, County.Jobs.Lines.Mop:format(first:GetAttribute("Near") or "the tables"))
		else
			Remotes.notify(player, County.Jobs.Lines.Cart)
		end
	end)
end

-- The clippers: stand by the chair and somebody sits down for a cut.
local function chair(part)
	local job = County.Jobs.Barber
	barber.chair = part
	barber.waiting = function()
		if shut() then
			return false
		end
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and of(player) and (root.Position - part.Position).Magnitude < job.Wait then
				return true
			end
		end
		return false
	end
	local prompt = Use.prompt(part, "Cut hair", "Clippers", job.Hold, Enum.KeyCode.F)
	prompt.MaxActivationDistance = 6
	prompt.PromptButtonHoldBegan:Connect(function(player)
		if of(player) and player.Character then
			player.Character:SetAttribute("Act", "Push")
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(player)
		if player.Character and player.Character:GetAttribute("Act") == "Push" then
			player.Character:SetAttribute("Act", nil)
		end
	end)
	Use.on(prompt, part, function(player)
		if not of(player) then
			return
		end
		local s = barber.part and seats[barber.part]
		local sat = s and s.user
		if not (sat and sat.there and sat.one and not sat.done) then
			Remotes.notify(player, County.Jobs.Lines.Empty)
			return
		end
		sat.done = true
		local off, pay = earn(player, job.Pay, job.Off, "a haircut")
		Remotes.WorldSound:FireAllClients("Rummage", part.Position)
		local person = sat.one.person
		task.delay(0.6, function()
			if person:alive() then
				person:say(pick(County.Jobs.Lines.Thanks))
			end
		end)
		Remotes.notify(player, "Cut done. " .. (off > 0 and math.ceil(off) .. " seconds off, " or "") .. "$" .. pay .. " on your books.")
	end)
end

function Jail.init()
	local place = workspace.City:WaitForChild("Jail", 10)
	if not place then
		warn("No jail on this map: require(ServerStorage.JailBuilder).build()")
		return
	end
	for _, part in place.Spots:GetChildren() do
		spots[part.Name] = spots[part.Name] or {}
		parts[part.Name] = parts[part.Name] or {}
		table.insert(spots[part.Name], part.CFrame)
		table.insert(parts[part.Name], part)
	end
	if parts.Cell then -- in a fixed order, ground floor first, west to east, so a saved cell number means the same bunk everywhere
		table.sort(parts.Cell, function(a, b)
			if math.abs(a.Position.Y - b.Position.Y) > 3 then
				return a.Position.Y < b.Position.Y
			end
			return a.Position.X < b.Position.X
		end)
		for i, part in parts.Cell do
			spots.Cell[i] = part.CFrame
		end
		for i in parts.Cell do
			bed(i)
		end
		for _, at in County.Floor do -- all over the dayroom, not in one corner of it
			table.insert(spots.Stand, CFrame.new(at[1], 0, 3000 + at[2]))
		end
		-- nobody walks on the tables: a block over each one that only stops people who aren't players
		pcall(PhysicsService.RegisterCollisionGroup, PhysicsService, "Furniture")
		pcall(PhysicsService.RegisterCollisionGroup, PhysicsService, "Jailed") -- (slim)
		PhysicsService:CollisionGroupSetCollidable("Jailed", "People", false)
		for _, group in PhysicsService:GetRegisteredCollisionGroups() do
			PhysicsService:CollisionGroupSetCollidable("Furniture", group.name, group.name == "People")
		end
		for _, top in place:GetDescendants() do
			if top:IsA("BasePart") and math.abs(top.Size.X * top.Size.Z - 23.8) < 0.1 and top.Size.Y < 0.3 then
				local block = Instance.new("Part")
				block.Name, block.Transparency, block.Anchored, block.CanQuery, block.CanTouch = "TableBlock", 1, true, false, false
				block.Size, block.CFrame = Vector3.new(top.Size.X, 7, top.Size.Z), top.CFrame * CFrame.new(0, 0.6, 0)
				block.CollisionGroup = "Furniture"
				block.Parent = top.Parent
			end
		end
		for _, m in place:GetDescendants() do
			if m.Name == "CellDoor" and m:FindFirstChild("Block") then
				cellDoors[m:GetAttribute("Cell")] = { model = m, block = m.Block }
			end
		end
		for _, card in place:GetDescendants() do
			if card.Name == "CellCard" and cellDoors[card:GetAttribute("Cell")] then
				cellDoors[card:GetAttribute("Cell")].card = card
			end
		end
	end
	for _, glow in place:GetDescendants() do
		if glow.Name == "Tube" and glow:FindFirstChildOfClass("PointLight") then
			local light = glow:FindFirstChildOfClass("PointLight")
			tubes[light] = light.Brightness
		end
	end
	for _, name in { "Chow", "TVSeat", "Barber", "TableSeat", "BenchSeat" } do
		for _, part in parts[name] or {} do
			local s = { pos = (part.CFrame * CFrame.new(0, 0, 1.6)).Position, seat = part.Position, look = part.CFrame.LookVector }
			seats[part] = s
			Objects.seat(s, place)
		end
	end
	local hatch = place:FindFirstChild("Chow") and place.Chow:FindFirstChild("Commissary") -- not the spot of the same name
	if hatch then
		commissary(hatch)
	end
	Security.on(Remotes.Books, { rate = 1, burst = 3, types = { "number", "number" } }, sendBooks)
	local work = place:FindFirstChild("Jobs")
	if work then
		barber.part = parts.Barber and parts.Barber[1]
		for _, part in work:GetChildren() do
			if part.Name == "PotSink" then
				pots(part)
			elseif part.Name == "MopBucket" then
				station(part, "Mop", parts.MopSpot or {}, "Take the mop")
			elseif part.Name == "BookCart" then
				station(part, "Cart", parts.BookSlip or {}, "Push the book cart")
			elseif part.Name == "BarberChair" then
				chair(part)
			end
		end
	end
	for _, screen in place:GetDescendants() do
		if screen.Name == "TVScreen" then
			tv(screen)
		end
	end
	local room = place:FindFirstChild("Wing")
	if room then
		wing.camera = room:FindFirstChild("BookCamera", true)
		wing.door = room:FindFirstChild("ExitDoor", true)
		wing.bag = room:FindFirstChild("CounterBag", true)
		local bars = place:FindFirstChild("BookGate", true)
		if bars then
			wing.gate = { model = bars, block = bars.Block, at = bars:GetPivot() }
		end
		if wing.door then
			wing.doorAt = wing.door.CFrame
			wing.out = Vector3.new(1, 0, 0) -- the door is in the wing's east wall
		end
		local prints, cage = room:FindFirstChild("PrintsCounter", true), room:FindFirstChild("PropertyCounter", true)
		if prints then
			scanner(prints)
		end
		if cage then
			counter(cage)
		end
	end
	for _, part in parts.BusStop or {} do
		busStop(part)
	end
	Players.PlayerRemoving:Connect(function(player)
		booking[player], leaving[player], outSince[player], booked[player], worked[player] = nil, nil, nil, nil, nil
		Jail.quit(player)
		Police.notes[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.3)
			for _, player in Players:GetPlayers() do
				slim(player)
			end
			if open then
				gate()
				blockGate()
				cellTick()
			end
		end
	end)
	local sheet = place:FindFirstChild("ScheduleBoard", true)
	if sheet then
		drawBoard(sheet)
	end
	for name, setup in { Laundry = laundry, Window = window, Payphone = payphone, Drain = drain } do
		for _, part in parts[name] do
			setup(part)
		end
	end
	Phone.onAsk("Bonds", bonds)

	Police.marked = Jail.mark
	Police.booked = function(player)
		Property.release(player)
		enter(player)
	end
	Death.held = function(player) -- you wake up where you were
		if of(player) then
			player:SetAttribute("Sleeping", nil)
			open = true
			show(player)
			local cf = cell(player)
			task.spawn(pcall, player.RequestStreamAroundAsync, player, cf.Position, 5)
			return cf
		end
		return nil
	end

	task.spawn(function() -- the clock
		while true do
			task.wait(1)
			local anybody = false
			for _, player in Players:GetPlayers() do
				local jail = of(player)
				if jail and not player:GetAttribute("Booked") then
					anybody = true
					jail.Left -= player:GetAttribute("Sleeping") and phase and phase.Is == "Lockdown" and County.Cells.Rate or 1
					if jail.Left <= 0 then
						task.spawn(out, player, "Time served.", "Your clothes and keys are at the property window.", true)
					else
						player:SetAttribute("Jailed", math.ceil(jail.Left))
					end
				end
				anybody = anybody or jail ~= nil or leaving[player] ~= nil
				local b = booking[player]
				if b and jail then
					local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					local inBlock = root and wing.doorAt and root.Position.X < 47 and root.Position.Z > 2900 -- went through to the block (the wall is at 50)
					if os.clock() - b.at > County.Booking.Wait or (b.step ~= "photo" and inBlock) then
						finishBooking(player, false)
					end
				end
				slipped(player)
			end
			if open and not anybody then
				open = false
				for _, one in table.clone(crowd) do
					one.person:remove()
				end
			elseif anybody then
				open = true
				for _, who in County.Inmates do -- made the first time they're needed
					if not templates[who] then
						local ok, model = pcall(Looks.npc, "Inmate", who.Seed, "him")
						templates[who] = ok and model or nil
					end
				end
				for _, who in County.Guards do
					if not templates[who] then
						local ok, model = pcall(Looks.npc, "CO", who.Seed, "him")
						templates[who] = ok and model or nil
					end
				end
				for _, who in County.Staff do
					if not templates[who] then
						local ok, model = pcall(Looks.npc, who.Kind or "CO", who.Seed, who.Her and "her" or "him")
						templates[who] = ok and model or nil
					end
				end
				fill()
				schedule()
			end
			if not open and phase then -- nobody inside: it starts over next time
				phase, shutAt, rounded = nil, nil, false
				for _, d in cellDoors do
					setCell(d, true)
				end
				workspace:SetAttribute("JailPhase", nil)
			end
		end
	end)
end

return Jail
