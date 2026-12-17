--[[
	Badge: players who are cops. Sign on at the substation on Rust St, get a uniform
	and a duty pistol, and take calls. Cuff the people dispatch sends you after, or
	players who are wanted. You can take money to look away, but if anybody sees it
	you're the one they're looking for. Numbers and lines are in Shared.Beat.
	Saved as data.Badge = { N = arrests, Out = suspended until }.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Beat = require(ReplicatedStorage.Shared.Beat)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Law = require(ReplicatedStorage.Shared.Law)
local Combat = require(script.Parent.Combat)
local Data = require(script.Parent.Data)
local Death = require(script.Parent.Death)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Moderation = require(script.Parent.Moderation)
local People = require(script.Parent.People)
local Police = require(script.Parent.Police)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Use = require(script.Parent.Use)
local Wanted = require(script.Parent.Wanted)
local Property = require(script.Parent.Property)
local Raid = require(ReplicatedStorage.Shared.Raid)
local Raids = require(script.Parent.Raids)
local Street = require(script.Parent.Street)
local Suspicion = require(script.Parent.Suspicion)

local Badge = {}

local rng = Random.new()
local calls = {} -- [cop] = { person, crime, found, held, over }
local nextCall = {} -- [cop] = when dispatch has something for them
local paid = {} -- [cop id .. player id] = when, so friends can't farm each other
local lastCall = {} -- [cop] = what they were sent to last
local radioed = {} -- [player] = last time dispatch said their name
local sergeant

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function on(player)
	return player:GetAttribute("OnDuty") ~= nil
end

local function record(player)
	local data = Data.get(player)
	if data then
		data.Badge = data.Badge or { N = 0 }
		return data.Badge
	end
	return nil
end

local function rank(player)
	local r, best = record(player), Beat.Ranks[1]
	for _, step in Beat.Ranks do
		if r and r.N >= step[1] then
			best = step
		end
	end
	return best[2], best[3]
end

local function name(player)
	return rank(player) .. " " .. player.DisplayName
end

local function working()
	local list = {}
	for _, player in Players:GetPlayers() do
		if on(player) then
			table.insert(list, player)
		end
	end
	return list
end

local function rootOf(player)
	return Use.alive(player) and player.Character:FindFirstChild("HumanoidRootPart") or nil
end

-- What everybody on duty hears.
local function radio(text, position, seconds)
	for _, cop in working() do
		Remotes.notify(cop, "Dispatch: " .. text)
		Remotes.WorldSound:FireClient(cop, "Radio", rootOf(cop) and rootOf(cop).Position or position)
		if position then
			Remotes.Waypoint:FireClient(cop, position, "Dispatch", seconds or 45)
		end
	end
end

local function credit(cop, amount, what)
	local before = rank(cop)
	local r = record(cop)
	r.N += 1
	local title, more = rank(cop)
	amount = math.floor(amount * more)
	if amount > 0 then
		Inventory.addCash(cop, amount, "Arrest: " .. what, "job")
	end
	Remotes.notify(cop, amount > 0 and "$" .. amount .. " for " .. what .. "." or "You already brought them in today. No pay for that one.")
	cop:SetAttribute("OnDuty", title)
	if title ~= before then
		Remotes.big(cop, title .. ".", "Voss put your name in. Don't make him regret it.")
	end
end

-- Signing on and off ------------------------------------------------------------------------
local function disarm(player)
	for _, gun in table.clone(Inventory.weapons(player)) do
		if Inventory.isDuty(gun) then
			Inventory.removeWeapon(player, gun.Id)
		end
	end
end

local function drop(cop) -- whoever they were after gets away
	local call = calls[cop]
	calls[cop], nextCall[cop] = nil, nil
	if call and not call.over then
		call.over = true
		if call.person:alive() and not call.held then
			call.person:leave(12)
		elseif call.person:alive() then
			call.person:fade()
		end
	end
end

function Badge.off(player)
	if not on(player) then
		return
	end
	drop(player)
	player:SetAttribute("OnDuty", nil)
	disarm(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid.MaxHealth = 100
		humanoid.Health = math.min(humanoid.Health, 100)
		task.spawn(Looks.change, player)
	end
end

-- Somebody saw them do something. That's the end of that.
local function suspend(player, why)
	if not on(player) then
		return
	end
	record(player).Out = os.time() + Beat.Suspended
	Badge.off(player)
	Moderation.log("Police", "Suspended from the force for " .. why, player)
	Remotes.big(player, "You're suspended.", "Somebody saw that. Now they're looking for you.")
end

-- Making a case: what a neighbor says and pictures of the door are enough for a warrant --------
local asked = {} -- [cop id .. hood] = when

local function proof(cop, place, kind, what)
	local home = place.home
	home.Proof = home.Proof or {}
	if home.Proof[kind] then
		Remotes.notify(cop, "You've already got that on " .. place.address .. ".")
		return
	end
	home.Proof[kind] = true
	Suspicion.add(place, Raid.Proof.Adds)
	Inventory.addCash(cop, Raid.Proof.Pay, "Evidence on " .. place.address, "job")
	Remotes.notify(cop, what .. " $" .. Raid.Proof.Pay .. ". " .. (home.Proof.Word and home.Proof.Photo and "That's enough for a judge. Talk to Voss."
		or kind == "Word" and "Now get pictures of the door." or "Now find a neighbor who'll say it out loud."))
end

local function worthIt(cop, place)
	return place.owner and place.owner ~= cop and place.home and not place.home.Sealed and (place.home.Cool or 0) <= 0 and Suspicion.of(place) >= Raid.Proof.Seen
end

local function neighbor(person, cop)
	local hood = Hoods.at(person.root.Position)
	local key = cop.UserId .. hood
	if os.clock() - (asked[key] or -999) < Raid.Proof.AskEvery then
		person:say(pick(Raid.Silent))
		return true
	end
	asked[key] = os.clock()
	local hottest
	for _, place in Property.all() do
		if worthIt(cop, place) and Hoods.at(place.door.Position) == hood and (not hottest or Suspicion.of(place) > Suspicion.of(hottest)) then
			hottest = place
		end
	end
	if not hottest then
		person:say(pick(Raid.Nothing))
		return true
	end
	local data = Data.get(hottest.owner)
	local known = person.life and data and data.Known and data.Known[person.life.id] -- they don't tell on people they like, or are scared of
	local chance = 0.6 - (known and ((known.L or 0) + (known.F or 0)) / 120 or 0)
	if rng:NextNumber() > chance then
		person:say(pick(Raid.Silent))
		return true
	end
	person:say(pick(Raid.Neighbor):format(hottest.address))
	Remotes.Waypoint:FireClient(cop, hottest.door.Position, hottest.address, 90)
	proof(cop, hottest, "Word", "Somebody talked.")
	return true
end

local function camera(place)
	local prompt = Use.prompt(place.door, "Take pictures", "", 4, Enum.KeyCode.R)
	prompt.Name = "PhotoPrompt"
	CollectionService:AddTag(prompt, "CopPrompt")
	Use.on(prompt, place.door, function(cop)
		if not on(cop) then
			return
		elseif worthIt(cop, place) then
			proof(cop, place, "Photo", "Foil on the windows, hoses, fans going.")
		else
			Remotes.notify(cop, "Looks like anybody's front door.")
		end
	end)
end

local function ready(cop) -- the best case anybody's made
	local best
	for _, place in Property.all() do
		local made = worthIt(cop, place) and place.home.Proof
		if made and made.Word and made.Photo and Suspicion.of(place) >= Raid.Proof.Needs and (not best or Suspicion.of(place) > Suspicion.of(best)) then
			best = place
		end
	end
	return best
end

local ILLEGAL = Police.ILLEGAL
local function dirty(player)
	if #Inventory.weapons(player) > 0 then
		return true
	end
	for _, entry in Inventory.goods(player) do
		if ILLEGAL[entry.K] then
			return true
		end
	end
	return false
end

local function arm(player)
	disarm(player)
	Inventory.addWeapon(player, "Pistol", Beat.Rounds, Inventory.DUTY .. player.UserId)
	Inventory.addWeapon(player, "Taser", 4, Inventory.DUTY .. "taser" .. player.UserId)
end

local function start(player)
	local who = Beat.Sergeant
	local r = record(player)
	if not r or on(player) then
		return
	elseif Wanted.level(player) > 0 then
		sergeant:say(who.Wanted)
		Wanted.saw(player)
		return
	elseif (r.Out or 0) > os.time() then
		sergeant:say(who.Suspended)
		return
	elseif dirty(player) then
		sergeant:say(who.Armed)
		return
	elseif #working() >= math.max(Beat.AtLeast, math.floor(#Players:GetPlayers() / Beat.Share)) then
		sergeant:say(who.Full)
		return
	end
	Protection.crime(player, "became a cop") -- people shoot back
	player:SetAttribute("OnDuty", (rank(player)))
	arm(player)
	local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
	humanoid.MaxHealth, humanoid.Health = Beat.Vest, Beat.Vest
	task.spawn(Looks.change, player)
	sergeant:say(who.Yes)
	Remotes.notify(player, "Dispatch will call you. Hold E on somebody to cuff them. If they run, use the taser.")
	nextCall[player] = os.clock() + 9
	Moderation.log("Police", "Went on duty", player)
end

local function desk(spot)
	local who = Beat.Sergeant
	local model = Looks.npc("Cop", who.Seed, "him")
	sergeant = People.make(spot.Position, model)
	model:Destroy()
	sergeant.brave, sergeant.safe = true, true
	local root = sergeant.root
	root.Anchored = true
	root.CFrame = CFrame.new(root.Position) * spot.CFrame.Rotation
	local prompt = Use.prompt(root, "Talk", "")
	prompt.MaxActivationDistance = 8
	Use.on(prompt, root, function(player)
		if on(player) then
			local case = ready(player)
			local choices = { { "rounds", "I need rounds" }, { "off", "Clock out" }, { "leave", "Nothing" } }
			if case then
				table.insert(choices, 1, { "warrant", "I need a warrant for " .. case.address })
			end
			Dialog.open(player, root, who.Name, pick(who.Again), choices, function(key)
				if not on(player) then
					return
				elseif key == "warrant" then
					sergeant:say(case == ready(player) and Raids.start(case, name(player) .. "'s case") and who.Signed or who.Unsigned)
				elseif key == "rounds" then
					arm(player)
					sergeant:say("Sign for them. Every one.")
				else
					Badge.off(player)
					sergeant:say(who.Bye)
				end
			end)
			return
		end
		local function ask(line)
			Dialog.open(player, root, who.Name, line, {
				{ "join", "Put me on the street" }, { "pay", "What's it pay?" }, { "leave", "Wrong trailer" },
			}, function(key)
				if key == "pay" then
					ask(who.Pay)
				else
					start(player)
				end
			end)
		end
		ask(pick(who.Hello))
	end)
end

-- Cuffing a player who's wanted -----------------------------------------------------------------
local function seenTaking(cop)
	local root = rootOf(cop)
	if Wanted.copSees(cop) or root and Wanted.camera(root.Position + Vector3.yAxis * 2) then
		Wanted.add(cop, "Bribe", 2)
	end
end

local function cuff(cop, player)
	local root, mine = rootOf(player), rootOf(cop)
	if not root or not mine or player == cop or not on(cop) or Wanted.level(player) == 0 or player:GetAttribute("Inside") ~= cop:GetAttribute("Inside")
		or (root.Position - mine.Position).Magnitude > 10 or cop:GetAttribute("Cuffed") then
		return
	end
	local by = { who = { Name = name(cop) }, cop = cop }
	by.paid = function(level, why)
		if not cop.Parent or not on(cop) then
			return
		end
		local pair = cop.UserId .. "|" .. player.UserId
		local again = os.clock() < (paid[pair] or 0) -- only fresh faces are worth money
		paid[pair] = os.clock() + Beat.SamePerson
		credit(cop, again and 0 or Law.Fine[level] * Beat.Cut, why)
	end
	if not Police.hold(player, by) then
		return
	end
	local level = math.max(Wanted.level(player), 1)
	local price = Law.Bribe[level]
	local done = false
	local function finish(fn, ...)
		if not done then
			done = true
			Dialog.close(cop)
			task.spawn(fn, ...)
		end
	end
	local function quiet()
		finish(Police.book, player, by)
	end
	Remotes.notify(cop, "You've got " .. player.DisplayName .. ".")
	Dialog.open(player, root, name(cop), "You're under arrest for " .. (player:GetAttribute("WantedFor") or "something") .. ".", {
		{ "quiet", "Go quietly" },
		{ "bribe", "\"Maybe $" .. price .. " says you never saw me.\"" },
		{ "run", "Snatch your arm away and run" },
	}, function(key)
		if done or Police.holding(player) ~= by then
			return
		elseif key == "run" and rng:NextNumber() < 0.3 then
			finish(function()
				Wanted.add(player, "Running")
				Police.free(player)
				Remotes.notify(cop, player.DisplayName .. " got loose.")
			end)
		elseif key == "bribe" and Inventory.cash(player) >= price and on(cop) and rootOf(cop) then
			Remotes.notify(player, "They're thinking about it.")
			Dialog.open(cop, root, player.DisplayName, "\"$" .. price .. ". Right now. You never saw me.\"", {
				{ "take", "Take the money" }, { "book", "Book them anyway" },
			}, function(answer)
				if answer ~= "take" or done or not Inventory.takeCash(player, price, "Paid off " .. name(cop)) then
					quiet()
					return
				end
				finish(function()
					Inventory.addCash(cop, price, "Looked the other way", "crime")
					Wanted.drop(player)
					Police.free(player)
					Remotes.notify(player, "They're letting you walk.")
					seenTaking(cop)
				end)
			end, quiet)
		else
			quiet()
		end
	end, function()
		if not done and not rootOf(player) then
			quiet()
		end
	end)
	task.spawn(function()
		local till = os.clock() + 20
		while not done and player.Parent do
			task.wait(0.4)
			if not cop.Parent or not rootOf(cop) or not on(cop) then -- nobody's holding them any more
				finish(Police.free, player)
			elseif os.clock() > till then
				Dialog.close(player)
				quiet()
			end
		end
	end)
end

local function cuffable(player)
	local function ready(character)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if not root then
			return
		end
		local prompt = Use.prompt(root, "Cuff", "", 0.8)
		prompt.Name = "CuffPrompt"
		prompt.MaxActivationDistance = 7
		prompt:SetAttribute("Owner", player.UserId)
		CollectionService:AddTag(prompt, "CopPrompt") -- Client.Badge hides it from everybody else
		prompt.Triggered:Connect(function(cop)
			if on(cop) and Use.alive(cop) then
				cuff(cop, player)
			end
		end)
	end
	player.CharacterAdded:Connect(ready)
	if player.Character then
		task.spawn(ready, player.Character)
	end
end

-- Calls: somebody up to something, for when nobody real is --------------------------------------
local function arrest(cop, call)
	local person, crime = call.person, call.crime
	if call.held or call.over or not on(cop) or not person:alive() then
		return
	end
	call.held = true
	person:hold(true)
	person.model:SetAttribute("Act", "Cuffed")
	if not call.shoved and rng:NextNumber() < Beat.Shoves then
		call.shoved = true
		task.wait(0.8)
		if call.over or not person:alive() then
			return
		end
		person:say(pick(Beat.Loose))
		person.model:SetAttribute("Act", nil)
		person.held, call.held, call.found = nil, nil, true
		call.headstart = os.clock() + 1.2
		return
	end
	local function take()
		if call.over then
			return
		end
		call.over = true
		Remotes.Say:FireAllClients(cop.Character, Beat.Taken)
		credit(cop, crime.Pay, crime.Name)
		task.delay(7, function()
			if person:alive() then
				person:fade()
			end
		end)
	end
	local function walk()
		person.model:SetAttribute("Act", nil)
		person.held = nil
		person:leave(9)
	end
	local choices = { { "take", "Take them in" }, { "go", "Let them go" } }
	local offer = rng:NextNumber() < Beat.Offers and math.floor(crime.Pay * rng:NextNumber(1.6, 2.6) / 5) * 5
	if offer then
		table.insert(choices, 2, { "money", "\"How much you got on you?\"" })
	end
	person:face(cop.Character.HumanoidRootPart.Position)
	Dialog.open(cop, person.root, "Suspect, " .. crime.Name, pick(crime.Caught), choices, function(key)
		if call.over then
			return
		elseif key == "go" then
			call.over = true
			walk()
		elseif key == "money" then
			Dialog.open(cop, person.root, "Suspect, " .. crime.Name, "\"I got $" .. offer .. ". Take it.\"", {
				{ "yes", "Take the $" .. offer }, { "no", "Take them in" },
			}, function(answer)
				if answer == "yes" and not call.over then
					call.over = true
					Inventory.addCash(cop, offer, "Looked the other way", "crime")
					person:say(Beat.Paid)
					walk()
					seenTaking(cop)
				else
					take()
				end
			end, take)
		else
			take()
		end
	end, take)
end

local function run(cop, call) -- what the suspect does, until it's over one way or another
	local person, started = call.person, os.clock()
	while person:alive() and not call.over and on(cop) do
		local root = rootOf(cop)
		local away = root and (root.Position - person.root.Position).Magnitude or math.huge
		if call.held then
			task.wait(0.3)
		elseif not call.found then
			if away < 24 and Wanted.clear(person.model.Head.Position, root.Parent.Head.Position) then
				call.found = true
				person.model:SetAttribute("Act", nil)
				person:face(root.Position)
				if rng:NextNumber() < Beat.Runs then
					person:say(pick(Beat.Spotted))
					task.wait(0.35)
				else
					call.calm = true
				end
			end
			task.wait(0.2)
		elseif call.calm and not call.shoved then
			task.wait(0.3)
		else -- gone
			if call.found ~= "run" then
				call.found = "run"
				Remotes.notify(cop, "They're running!")
			end
			local from = root and root.Position or person.root.Position
			local best, score
			for _, corner in People.corners do
				local far = (corner - person.root.Position).Magnitude
				if far > 35 and far < 130 and corner ~= call.was then
					local way = (corner - person.root.Position).Unit:Dot((person.root.Position - from).Unit) + rng:NextNumber(0, 0.7)
					if not score or way > score then
						best, score = corner, way
					end
				end
			end
			call.was = best
			person:go(best, Beat.RunSpeed * (os.clock() < (call.headstart or 0) + 2 and 1.15 or 1))
		end
		if not call.held and not call.over and (away > 170 and call.found or os.clock() - started > Beat.GiveUpAfter) then
			call.over = true
			Remotes.notify(cop, "Dispatch: lost them. It happens.")
			person:leave(10)
		end
	end
	if calls[cop] == call then
		calls[cop] = nil
		nextCall[cop] = os.clock() + rng:NextNumber(Beat.CallEvery[1], Beat.CallEvery[2])
	end
	call.over = true
end

local function send(cop)
	local root = rootOf(cop)
	if not root or cop:GetAttribute("Inside") then
		return
	end
	local corner = People.hiddenCorner(root.Position, 60, 170)
	local crime
	repeat
		crime = pick(Beat.Calls)
	until crime ~= lastCall[cop]
	lastCall[cop] = crime
	local person = People.make(corner + Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3)))
	person.brave = true
	if not on(cop) then
		person:remove()
		return
	end
	local call = { person = person, crime = crime }
	calls[cop] = call
	person.model:SetAttribute("Act", crime.Act)
	person.onFall = function()
		call.over = true
	end
	local prompt = Use.prompt(person.root, "Cuff", crime.Name, 0.7)
	prompt.MaxActivationDistance = 7
	CollectionService:AddTag(prompt, "CopPrompt")
	Use.on(prompt, person.root, function(player)
		if on(player) then
			arrest(player, call)
		end
	end)
	local looks = Beat.Kinds[person.model:GetAttribute("Kind") or ""] or "plain clothes"
	Remotes.notify(cop, "Dispatch: " .. crime.Says .. ", " .. Hoods.at(corner) .. ". " .. looks:sub(1, 1):upper() .. looks:sub(2) .. ".")
	Remotes.WorldSound:FireClient(cop, "Radio", root.Position)
	Remotes.Waypoint:FireClient(cop, corner + Vector3.new(0, 3, 0), "Dispatch", 70)
	task.spawn(run, cop, call)
end

-- -------------------------------------------------------------------------------------------------
local function postBoard(board)
	local lines = {}
	for _, player in Players:GetPlayers() do
		if Wanted.level(player) > 0 then
			table.insert(lines, player.DisplayName:upper() .. ", " .. (player:GetAttribute("WantedFor") or ""))
		end
	end
	local text = #lines > 0 and "WANTED\n" .. table.concat(lines, "\n", 1, math.min(#lines, 6)) or "NOBODY TODAY"
	local label = board:FindFirstChildWhichIsA("TextLabel", true)
	if label.Text ~= text then
		label.Text = text
	end
end

function Badge.setup(player) -- a duty pistol never leaves with you
	disarm(player)
	cuffable(player)
end

function Badge.leaving(player)
	drop(player)
	player:SetAttribute("OnDuty", nil)
	disarm(player)
	radioed[player], lastCall[player] = nil, nil
end

function Badge.init()
	local station = workspace.City:WaitForChild("Station", 10)
	if not station then
		warn("No police substation on this map: require(ServerStorage.StationBuilder).build()")
		return
	end
	task.spawn(desk, station.Spots:WaitForChild("Desk"))

	-- a cop shooting at somebody who's armed or wanted for something bad isn't a crime
	Protection.lawful = function(player, victim)
		if not on(player) then
			return false
		end
		local tool = victim.Character and victim.Character:FindFirstChildOfClass("Tool")
		return not on(victim) and Wanted.level(victim) > 0 and (Wanted.level(victim) >= Law.ShootFrom or tool ~= nil and tool:GetAttribute("IsGun") == true)
	end
	Wanted.onAdd(function(player, kind)
		suspend(player, Law.Crimes[kind].Name)
		local root = rootOf(player)
		if root and Law.Crimes[kind].Heat >= 18 and os.clock() - (radioed[player] or -99) > 25 then
			radioed[player] = os.clock()
			radio(Law.Crimes[kind].Name .. ", " .. Hoods.at(root.Position) .. ". " .. Looks.describe(player) .. ".", root.Position)
		end
	end)
	local call = Wanted.call
	Wanted.call = function(position)
		call(position)
		if os.clock() - (radioed.call or -99) > 20 then
			radioed.call = os.clock()
			radio("somebody called about noise, " .. Hoods.at(position) .. ".", position)
		end
	end
	Death.onDeath(function(player, _, killer)
		if on(player) then
			Badge.off(player)
			if killer and killer ~= player and killer.Parent and not on(killer) then
				Wanted.add(killer, "CopDown", 1, Looks.masked(killer))
			end
		end
	end)
	Street.police = neighbor
	for _, place in Property.all() do
		camera(place)
	end
	Raids.radio = function(text, position)
		radio(text .. ".", position, 120)
	end
	Raids.reward = function(cop)
		credit(cop, Raid.CopPay, "the raid")
	end
	Death.ILLEGAL = ILLEGAL
	Death.seized = function(cop, guns, goods)
		local worth = guns * Beat.Seized.Gun + goods * Beat.Seized.Goods
		if worth > 0 then
			Inventory.addCash(cop, worth, "Evidence", "job")
		end
		Remotes.notify(cop, worth > 0 and "Logged as evidence. $" .. worth .. "." or "Nothing on them.")
	end

	task.spawn(function()
		while true do
			task.wait(1)
			for _, cop in working() do
				if not calls[cop] and os.clock() > (nextCall[cop] or 0) then
					nextCall[cop] = os.clock() + 20
					task.spawn(send, cop)
				end
			end
			local board = station:FindFirstChild("WantedBoard")
			if board then
				postBoard(board)
			end
		end
	end)
end

return Badge
