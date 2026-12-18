--[[
	Jail: what happens after you're booked. You do your time in County, and it only
	counts while you're playing. Fold laundry to make it shorter, pay bail at the
	window, let your crew pay it, or find the drain. Numbers and people: Shared.County.
	The staff are correctional officers (Looks kind "CO"). The day runs on the city's clock
	(County.Schedule): count, chow, yard, dayroom, lockdown. The officers call it out, the people
	inside follow it, the board on the wall shows it (workspace attribute JailPhase), and missing
	a count adds time.
	Saved as data.Jail = { Left, Of, L = level, Why, Phone, Cutters, Asked, Loads, Worked = seconds laundry took off }.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local County = require(ReplicatedStorage.Shared.County)
local Data = require(script.Parent.Data)
local Death = require(script.Parent.Death)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Moderation = require(script.Parent.Moderation)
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

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function of(player)
	local data = Data.get(player)
	return data and data.Jail
end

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
	player:SetAttribute("JailedFor", jail and jail.Why or nil)
	player:SetAttribute("NoPhone", jail and not jail.Phone or nil)
end

function Jail.bail(player)
	local jail = of(player)
	local share = math.max(jail.Left / jail.Of, County.LeastBail)
	return math.ceil(County.Bail[jail.L] * share / 10) * 10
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

local function cell()
	return pick(spots.Cell) * CFrame.new(0, 3.2, 0)
end

-- Written down the moment they're caught, so leaving the game doesn't get anybody out of it.
function Jail.mark(player, level, why)
	local data = Data.get(player)
	if data and not data.Jail then
		local seconds = County.Sentence[level]
		data.Jail = { Left = seconds, Of = seconds, L = level, Why = why, Loads = 0 }
		Moderation.log("Police", "County, " .. math.floor(seconds / 60) .. " minutes, for " .. why, player)
	end
end

local function enter(player)
	local jail = of(player)
	if not jail then
		return
	end
	open = true
	jail.since = os.clock() -- a count doesn't catch somebody who just got here
	show(player)
	move(player, cell())
	task.spawn(Looks.change, player)
	Remotes.big(player, County.Name, long(jail.Left) .. " for " .. jail.Why .. ".")
end

local function out(player, title, text)
	local data = Data.get(player)
	if not data or not data.Jail then
		return
	end
	data.Jail = nil
	Dialog.close(player)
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
	Remotes.big(player, title, text)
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
		local most = County.Sentence[jail.L] * fold.Most
		local off = math.clamp(most - (jail.Worked or 0), 0, fold.Off)
		jail.Worked = (jail.Worked or 0) + off
		knock(player, off)
		Inventory.addCash(player, fold.Pay, "Jail laundry", "job")
		Remotes.notify(player, off > 0 and "One load. " .. math.ceil(off) .. " seconds off." or "One load. $" .. fold.Pay .. ". That's all the time they'll take off for laundry.")
	end)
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
		Dialog.open(player, part, "Release clerk", "You've got " .. clock(math.ceil(jail.Left)) .. " left. Bail's $" .. price .. ". Bank or cash, I don't care which.", {
			{ "pay", "Pay the $" .. price },
			{ "leave", "Never mind" },
		}, function(key)
			if key ~= "pay" or not of(player) then
				return
			end
			if not Inventory.payBill(player, price, "Bail") then
				Remotes.notify(player, "You don't have it.")
				return
			end
			out(player, "Out on bail.", "Don't be back here tomorrow.")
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
			{ "leave", "Hang up" },
		}, function(key)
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
					Phone.text(other, "Bonds", player.DisplayName .. " just called from County. " .. jail.Why .. ". $" .. Jail.bail(player) .. " and they walk.")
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
			Phone.text(player, "Bonds", other.DisplayName .. ", " .. of(other).Why .. ". $" .. Jail.bail(other) .. ".")
		end
	else
		local other = list[1]
		local price = Jail.bail(other)
		if Orgs.payFor(player, price, "Bail for " .. other.DisplayName) then
			Phone.text(player, "Bonds", "Done. " .. other.DisplayName .. "'s walking out right now.")
			out(other, "Somebody paid your bail.", player.DisplayName .. " put up $" .. price .. ".")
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
		Remotes.big(player, "They took your bolt cutters.", math.floor(County.CaughtAdds / 60) .. " more minutes.")
		move(player, cell())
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
	if Inventory.cash(player) < price then
		Remotes.notify(player, "You're short.")
		return false
	end
	Inventory.takeCash(player, price, what)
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
		say("You work. I like that. My nephew's Chuy, behind the gas station. I'll tell him to pay you right.")
		Remotes.notify(player, "Chuy pays you more for cans now.")
	end
end

local function talk(player, one)
	local function say(text)
		one.person:say(text)
	end
	one.person:hold(true)
	one.until_ = os.clock() + 9
	one.person:face(player.Character.HumanoidRootPart.Position)
	if one.guard then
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
			if Inventory.cash(player) < County.GuardPrice then
				say("With what money?")
				return
			end
			jail.Asked = true
			if rng:NextNumber() < County.GuardOdds then
				Inventory.takeCash(player, County.GuardPrice, "Paid off " .. one.who.Name)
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

local function where(one) -- where the schedule has them now
	local now = phase and County.Phases[phase.Is]
	if one.guard then
		if now and now.Where == "Cell" and spots.Cell then -- walking the tier, counting heads
			local cell = pick(spots.Cell)
			return cell * CFrame.new(0, 0, -8), cell.Position
		end
		return pick(spots.Guard)
	end
	if now and now.Where == "Cell" and one.cell then
		return one.cell
	end
	local list = now and spots[now.Where] or (rng:NextNumber() < 0.6 and spots.Yard or spots.Stand)
	if now and now.Is == "Free" then
		list = rng:NextNumber() < 0.75 and spots.Stand or spots.Yard
	end
	return pick(list)
end

local function live(one) -- walks around, stands around, goes where the schedule says
	local person = one.person
	while person:alive() and open do
		local goal, look = where(one)
		local seen = phase
		local home = one.cell and goal == one.cell
		if home and (person.root.Position - goal.Position).Magnitude > 9 then
			-- a cell door is too narrow to find a way through: walk up to it, then step in
			person:go((goal * CFrame.new(-1.45, 0, -7)).Position, 5.4)
		end
		person:go(goal.Position + (home and Vector3.zero or Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2))), one.guard and 6 or 5.4)
		if not person:alive() then
			return
		end
		if one.guard then
			person:face(look or person.root.Position + Vector3.new(rng:NextNumber(-9, 9), 0, rng:NextNumber(-9, 9)))
		elseif home then
			person:face((goal * CFrame.new(0, 0, -6)).Position)
			person.model:SetAttribute("Act", seen and seen.Is == "Count" and nil or rng:NextNumber() < 0.5 and "Arms" or nil)
		else
			person.model:SetAttribute("Act", rng:NextNumber() < 0.45 and "Arms" or nil)
		end
		local stay = os.clock() + (one.guard and rng:NextNumber(4, 9) or home and rng:NextNumber(20, 40) or rng:NextNumber(9, 26))
		while os.clock() < stay and phase == seen do -- the schedule moving on moves them at once
			task.wait(0.5)
		end
		person.model:SetAttribute("Act", nil)
		while one.until_ and os.clock() < one.until_ do -- somebody's talking to them
			task.wait(0.5)
		end
		person.held = nil
	end
end

local function add(who, guard, at)
	local person = People.make(at, templates[who])
	person.brave = true
	local one = { person = person, who = who, guard = guard }
	if not guard and spots.Cell then -- everybody has a bunk
		one.cell = spots.Cell[(table.find(County.Inmates, who) or 1) % #spots.Cell + 1]
	end
	table.insert(crowd, one)
	local prompt = Use.prompt(person.root, "Talk", "")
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
			add(who, true, spots.Guard[i].Position)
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
		if one.guard and one.person:alive() then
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
		if one.guard and one.person:alive() then
			local d = (one.person.root.Position - position).Magnitude
			if d < far then
				best, far = one, d
			end
		end
	end
	return best
end

local function atCell(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return true -- not standing anywhere: don't punish a respawn
	end
	for _, cf in spots.Cell or {} do
		local flat = Vector3.new(root.Position.X - cf.X, 0, root.Position.Z - cf.Z)
		if flat.Magnitude < County.CountNear and math.abs(root.Position.Y - cf.Y) < 16 then
			return true
		end
	end
	return false
end

local function clearCount() -- the count that just ended: who wasn't on their door
	local missed = 0
	for _, player in Players:GetPlayers() do
		local jail = of(player)
		if jail and not player:GetAttribute("Booked") and not player:GetAttribute("Downed") and os.clock() - (jail.since or 0) > 25 and not atCell(player) then
			missed += 1
			knock(player, -County.CountAdds)
			local line = pick(County.CountMissed)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local guard = root and nearestGuard(root.Position)
			if guard then
				guard.person:go(root.Position + (guard.person.root.Position - root.Position).Unit * 4, 9)
				guard.person:face(root.Position)
				guard.person:say(line)
			end
			Remotes.notify(player, line)
		end
	end
	local sarge = sergeant()
	if missed == 0 and sarge then
		sarge.person:say(pick(County.CountClear))
	end
end

local function lights(dim)
	for light, bright in tubes do
		if light.Parent then
			light.Brightness = dim and bright * 0.22 or bright
			light.Parent.Color = dim and Color3.fromRGB(96, 104, 92) or Color3.fromRGB(232, 240, 226)
		end
	end
end

local function schedule() -- runs once a second while the place is open
	local now = phaseAt(game:GetService("Lighting").ClockTime)
	if now == phase then
		return
	end
	local before = phase
	phase = now
	workspace:SetAttribute("JailPhase", County.Phases[now.Is].Name)
	markBoard()
	lights(County.Phases[now.Is].Dim == true)
	if before and before.Is == "Count" then
		clearCount()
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

local function greet(player) -- somebody says something to the new guy
	task.delay(9, function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not of(player) or not root then
			return
		end
		for _, one in crowd do
			if one.who.Key == "Deacon" and one.person:alive() then
				one.person:go(root.Position + root.CFrame.LookVector * 5, 9)
				one.person:face(root.Position)
				one.person:say(pick(County.Hello))
			end
		end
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
	for _, glow in place:GetDescendants() do
		if glow.Name == "Tube" and glow:FindFirstChildOfClass("PointLight") then
			local light = glow:FindFirstChildOfClass("PointLight")
			tubes[light] = light.Brightness
		end
	end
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
		greet(player)
	end
	Death.held = function(player) -- you wake up where you were
		if of(player) then
			open = true
			show(player)
			local cf = cell()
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
					jail.Left -= 1
					if jail.Left <= 0 then
						task.spawn(out, player, "Time served.", "They gave you your clothes back.")
					else
						player:SetAttribute("Jailed", math.ceil(jail.Left))
					end
				end
				anybody = anybody or jail ~= nil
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
				fill()
				schedule()
			end
			if not open and phase then -- nobody inside: it starts over next time
				phase = nil
				workspace:SetAttribute("JailPhase", nil)
			end
		end
	end)
end

return Jail
