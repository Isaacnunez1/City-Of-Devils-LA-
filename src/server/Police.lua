--[[
	Police: cops on foot. A couple of them always walk the neighborhood. They come
	and look when there's shooting, stop you if you have a gun out, chase you if
	you're wanted. "Put your hands up": do it and you get cuffed, don't and you get
	tased, and a gun or shots fired means they shoot to kill. Get caught and you can go
	quietly, try money, or try to break loose. Who they are is in Shared.Law.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Beat = require(ReplicatedStorage.Shared.Beat)
local Config = require(ReplicatedStorage.Shared.Config)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Items = require(ReplicatedStorage.Shared.Items)
local Law = require(ReplicatedStorage.Shared.Law)
local Work = require(ReplicatedStorage.Shared.Work)
local Combat = require(script.Parent.Combat)
local Corner = require(script.Parent.Corner)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Moderation = require(script.Parent.Moderation)
local People = require(script.Parent.People)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Use = require(script.Parent.Use)
local Wanted = require(script.Parent.Wanted)

local Police = {}

local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()
local units = {} -- { person, who, beat, target, spot, blind = { [player] = until }, ... }
local templates = {} -- [index in Law.Cops] = model to copy
local held = {} -- [player] = the unit that has them
local still = {} -- [player] = since when they've stood there with empty hands
local told = {} -- [player] = when the first "hands up" was
local hot = {} -- [player] = until when they shoot back no matter what
local lastCall = -99

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function bodyOf(player)
	local character = player.Character
	local root, humanoid = character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 and not player:GetAttribute("Inside") then
		return root, humanoid, character
	end
	return nil
end

-- Somebody who isn't already after them has to get close to know who they are, unless the whole city's looking.
local function known(player, from, root)
	return Wanted.level(player) >= 3 or (root.Position - from).Magnitude < Law.Search.Notice[(Lighting.ClockTime > 19 or Lighting.ClockTime < 5.8) and 2 or 1]
end
Police.known = known

local function gunOut(player)
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	return tool ~= nil and tool:GetAttribute("IsGun") == true
end

local function dark()
	return Lighting.ClockTime > 19 or Lighting.ClockTime < 5.8
end

local function sees(unit, player, root, character)
	local eye, head = unit.person.model:FindFirstChild("Head"), character:FindFirstChild("Head")
	if not eye or not head then
		return false
	end
	local way = head.Position - eye.Position
	if way.Magnitude < 6.5 then
		return true -- right on top of you
	end
	local reach = Law.Sight[dark() and 2 or 1] * (character:GetAttribute("Crouching") and 0.6 or 1)
	if way.Magnitude > reach then
		return false
	elseif unit.target ~= player and way.Magnitude > 13 and unit.person.root.CFrame.LookVector:Dot(way.Unit) < 0.15 then
		return false -- their back's turned
	end
	return Wanted.clear(eye.Position, head.Position)
end

-- Guns -------------------------------------------------------------------------------
local function draw(unit, on, kind)
	kind = kind or unit.weapon or "Pistol"
	if on and unit.gun and unit.gun:GetAttribute("Kind") ~= kind then
		unit.gun:Destroy()
		unit.gun = nil
	end
	if on and not unit.gun then
		unit.gun = Inventory.prop(kind)
		unit.gun.Parent = unit.person.model
		unit.person.model:SetAttribute("Aiming", true)
		Remotes.WorldSound:FireAllClients("Draw", unit.person.root.Position)
	elseif not on and unit.gun then
		unit.gun:Destroy()
		unit.gun = nil
		unit.person.model:SetAttribute("Aiming", nil)
	end
end

Police.carOf = function() end -- (character) -> the car they're sitting in (Server.Cars)
local shotParams = RaycastParams.new()
shotParams.FilterType = Enum.RaycastFilterType.Exclude
local function fire(unit, root, humanoid)
	local from = unit.person.model.Head.Position
	local to = root.Position + Vector3.yAxis * 0.6
	local away = (to - from).Magnitude
	local speed = (root.AssemblyLinearVelocity * FLAT).Magnitude
	local chance = math.clamp(0.66 - away / 120 - speed / 55, 0.06, 0.6) * (0.6 + unit.who.Nerve * 0.5)
	local hit = rng:NextNumber() < chance
	local aim = hit and to or to + root.CFrame.RightVector * rng:NextNumber(1.6, 4) * (rng:NextNumber() < 0.5 and -1 or 1) + Vector3.yAxis * rng:NextNumber(-1, 2.5)
	shotParams.FilterDescendantsInstances = { unit.person.model }
	local result = workspace:Raycast(from, (aim - from).Unit * 260, shotParams)
	local riding = root.Parent and root.Parent:GetAttribute("InCar")
	local struck = result and root.Parent and (result.Instance:IsDescendantOf(root.Parent) or riding and Police.carOf(root.Parent) == result.Instance:FindFirstAncestorOfClass("Model"))
	if hit and struck then
		humanoid:TakeDamage((riding and 0.55 or 1) * (unit.damage and rng:NextNumber(unit.damage[1], unit.damage[2]) or rng:NextNumber(10, 17)))
	end
	local place = result and result.Position or from + (aim - from).Unit * 260
	local flesh = result ~= nil and result.Instance:FindFirstAncestorOfClass("Model") ~= nil and result.Instance:FindFirstAncestorOfClass("Model"):FindFirstChildOfClass("Humanoid") ~= nil
	Remotes.ShotFx:FireAllClients(unit.person.model, unit.weapon or "Pistol", { { P = place, N = result and result.Normal or Vector3.yAxis, I = result and not flesh and result.Instance or nil, F = flesh } })
	People.danger(from, 60)
end

Police.draw, Police.fire = draw, fire

-- Down, stiff as a board. Their own device lets go of their legs (Client.Hands).
function Police.stun(player, seconds)
	local root, humanoid = bodyOf(player)
	local character = player.Character
	root, humanoid = root or character and character:FindFirstChild("HumanoidRootPart"), humanoid or character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 or held[player] or player:GetAttribute("Stunned") then
		return false
	end
	humanoid:UnequipTools()
	player:SetAttribute("Stunned", true)
	character:SetAttribute("Shock", true)
	task.delay(seconds, function()
		player:SetAttribute("Stunned", nil)
		character:SetAttribute("Shock", nil)
	end)
	return true
end

Police.ordered = {} -- [player] = until when, for orders given inside

-- Hands up, on the ground, or standing dead still: that's giving up.
local function surrendered(player)
	return player:GetAttribute("HandsUp") == true or player:GetAttribute("Stunned") == true or still[player] ~= nil and os.clock() - math.max(still[player], told[player] or os.clock()) > Law.GiveUp
end

-- Server.Raids uses these too, for people who are inside.
function Police.tase(unit, player, root)
	local now = os.clock()
	if now < (unit.taseAt or 0) or player:GetAttribute("InCar") then
		return
	end
	unit.taseAt = now + Law.Taser.Every
	draw(unit, true, "Taser")
	local from = unit.person.model.Head.Position
	local away = (root.Position - from).Magnitude
	local hit = rng:NextNumber() < math.clamp(0.95 - away / 45 - (root.AssemblyLinearVelocity * FLAT).Magnitude / 70, 0.2, 0.9)
	local to = root.Position + Vector3.yAxis * 0.5 + (hit and Vector3.zero or root.CFrame.RightVector * 2.4)
	Remotes.ShotFx:FireAllClients(unit.person.model, "Taser", { { P = to, N = Vector3.yAxis, F = hit } })
	if hit then
		Police.stun(player, Law.Taser.Seconds)
	end
end

-- Getting caught -----------------------------------------------------------------------
local gaveUp = {} -- [player] = true if they put their hands up on their own

local function free(player)
	held[player] = nil
	player:SetAttribute("Cuffed", nil)
	if player.Character then
		player.Character:SetAttribute("Act", nil)
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		root.Anchored = false
	end
end

-- Everything you had on you is gone: guns, bullets, cash, the duffel, every item (owner, Dec 19).
-- Returns what they took, in words.
local ILLEGAL = { Pods = true, Resin = true, Raw = true, Blend = true, Can = true, Drum = true, Seeds = true }
Police.ILLEGAL = ILLEGAL
local function search(player)
	local found = {}
	local function add(text)
		table.insert(found, text)
	end
	local had = Inventory.clearCarried(player, "Taken at your arrest")
	if Looks.lose(player, "Mask") then
		add("your mask")
	end
	Looks.lose(player, "Gloves")
	if #had.Weapons > 0 then
		add(#had.Weapons == 1 and "your " .. Items[had.Weapons[1].Kind].Name:lower() or #had.Weapons .. " weapons")
	end
	local cash, bullets, other, hot = had.Cash, false, 0, 0
	for _, entry in had.Goods do
		if entry.B then -- the duffel
			cash += entry.C or 0
			add("your duffel bag")
		elseif ILLEGAL[entry.K] then
			hot += 1
			if hot <= 2 then
				add(entry.N .. " " .. Items[entry.K].Name:lower() .. (entry.N > 1 and (entry.K == "Can" or entry.K == "Drum") and "s" or ""))
			end
		elseif Items[entry.K] and Items[entry.K].MagFor then
			bullets = true
		else
			other += entry.N or 1
		end
	end
	if cash > 0 then
		add("$" .. cash .. " in cash")
	end
	if bullets then
		add("your bullets")
	end
	if hot > 2 or other > 0 then
		add("everything else in your pockets")
	end
	return found
end

Police.trunk = function() -- (player) what was in the car they came in (Server.Patrol)
	return {}
end
Police.carSees = function() -- (player, root, character) does a police car see them (Server.Patrol)
	return false
end
Police.backup = function() -- (player, where) send a car. True if one's coming
	return false
end
Police.callCar = function() end -- (position) somebody heard something
Police.bribed = function() end -- (player, who) when one of them takes the money
Police.cover = function() end -- (player) -> "I work ...", their story (Server.Jobs)
Police.marked = function() end -- (player, level, why) the second they're caught for good
Police.notes = {} -- [player] = { why, found, fine, easy }: what booking took, for Server.Jail to say

-- Server.Jail takes over what happens after this.
Police.booked = function(player, level)
	local points = workspace.SpawnPoints:GetChildren()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		Security.allowTeleport(player, 3)
		player.Character:PivotTo(pick(points).CFrame + Vector3.new(0, 4, 0))
	end
end

local function book(player, unit)
	local easy = gaveUp[player] and Wanted.level(player) > 1 -- giving up is worth something
	local level = math.max(Wanted.level(player) - (easy and 1 or 0), 1)
	local why = player:GetAttribute("WantedFor") or "nothing"
	gaveUp[player] = nil
	Police.marked(player, level, why)
	player:SetAttribute("Booked", true) -- the screen goes dark
	task.wait(1.2)
	local found = search(player)
	for _, what in Police.trunk(player) do
		table.insert(found, what)
	end
	local fine = math.min(Law.Fine[level], Inventory.bank(player) + Inventory.cash(player))
	Inventory.payBill(player, fine, "Fine: " .. why)
	if unit.paid then -- another player brought them in (Server.Badge)
		task.spawn(unit.paid, level, why)
	end
	Wanted.drop(player)
	-- no card over the screen: the booking officer and the property clerk tell you (Server.Jail)
	Police.notes[player] = { why = why, found = found, fine = fine, easy = easy }
	Moderation.log("Police", "Arrested for " .. why .. " by " .. unit.who.Name, player)
	task.wait(3)
	if player.Parent then
		free(player)
		Police.booked(player, level)
		player:SetAttribute("Booked", nil)
	end
end

Police.unseat = function() end -- (player) out of the car first (Server.Cars)

-- Hands behind their back. by = a unit, or { who = { Name }, paid } when a player has them.
local function hold(player, by)
	local character = player.Character -- inside a home counts too, unlike bodyOf
	local root, humanoid = character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChildOfClass("Humanoid")
	if held[player] or not root or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	Police.unseat(player)
	held[player] = by
	gaveUp[player] = player:GetAttribute("HandsUp") == true and not hot[player] or nil
	player:SetAttribute("Cuffed", true)
	player.Character:SetAttribute("Act", "Cuffed")
	humanoid:UnequipTools()
	player:SetAttribute("HandsUp", nil)
	player:SetAttribute("Stunned", nil)
	character:SetAttribute("Shock", nil)
	told[player], hot[player] = nil, nil
	local look = root.CFrame.LookVector * FLAT
	local under = RaycastParams.new()
	under.FilterDescendantsInstances = { character }
	local floor = workspace:Raycast(root.Position + Vector3.yAxis, Vector3.yAxis * -9, under)
	local tall = character:GetAttribute("StandHeight") or humanoid.HipHeight + root.Size.Y / 2
	if root.CFrame.UpVector.Y < 0.8 or floor and root.Position.Y - floor.Position.Y < tall - 1.2 then -- picked up off the ground
		root.CFrame = CFrame.lookAlong(Vector3.new(root.Position.X, (floor and floor.Position.Y or root.Position.Y - 1) + tall, root.Position.Z), look.Magnitude > 0.1 and look.Unit or Vector3.zAxis)
	end
	root.Anchored = true
	for _, other in units do -- everybody else stands down
		if other ~= by and other.target == player then
			draw(other, false)
		end
	end
	return root
end
Police.hold, Police.free, Police.book = hold, free, book
function Police.holding(player)
	return held[player]
end

-- Small stuff, once: a ticket, right where you're standing.
local function cite(unit, player)
	local why, cost = player:GetAttribute("WantedFor") or "nothing", Law.Ticket.Cost
	unit.person.trip += 1
	unit.person.humanoid:MoveTo(unit.person.root.Position)
	local paid = Inventory.payBill(player, cost, "Ticket: " .. why)
	unit.person:say(paid and pick(Law.Ticket.Pay):format(cost) or pick(Law.Ticket.Broke))
	unit.blind[player] = os.clock() + 45
	unit.target, unit.seeing = nil, nil
	Wanted.drop(player)
	Moderation.log("Police", "Ticket for " .. why .. " from " .. unit.who.Name, player)
	if paid then
		Remotes.notify(player, "Ticket for " .. why .. ".")
	end
	task.wait(2)
end

local function caught(unit, player)
	local root = hold(player, unit)
	if not root then
		return
	end
	draw(unit, false)
	unit.person.trip += 1
	unit.person.humanoid:MoveTo(unit.person.root.Position)
	unit.person:face(root.Position)

	local level = math.max(Wanted.level(player), 1)
	local price = Law.Bribe[level]
	local done = false
	local function finish(fn, ...)
		if not done then
			done = true
			task.spawn(fn, ...)
		end
	end
	local function quiet()
		if held[player] == unit then -- not if they were let go meanwhile (Police.letGo)
			finish(book, player, unit)
		end
	end
	local function ask()
		local story = Police.cover(player) -- Server.Jobs: where they work, if they've been lately
		local choices = {
			{ "quiet", "Go quietly" },
			{ "bribe", "\"Maybe $" .. price .. " says you never saw me.\"" },
			{ "run", "Snatch your arm away and run" },
		}
		if story then
			table.insert(choices, 2, { "work", "\"" .. story .. " Call them.\"" })
		end
		Dialog.open(player, unit.person.root, unit.who.Name, unit.who.Caught, choices, function(key)
			if done or held[player] ~= unit then
				return
			end
			if key == "work" then
				if rng:NextNumber() < (Work.Cover[Wanted.level(player)] or 0) then
					finish(function()
						unit.person:say("...Fine. Get out of here. Go home.")
						unit.blind[player] = os.clock() + 90
						unit.target = nil
						Wanted.drop(player)
						free(player)
					end)
				else
					unit.person:say("Sure you do.")
					quiet()
				end
			elseif key == "bribe" then
				local watched = false
				for _, other in units do
					watched = watched or other ~= unit and (other.person.root.Position - unit.person.root.Position).Magnitude < 32
				end
				if Inventory.cash(player) < price then
					unit.person:say("With what money?")
					quiet()
				elseif rng:NextNumber() < unit.who.Greed * (watched and 0.5 or 1.1) then
					finish(function()
						Inventory.takeCash(player, price, "Paid off " .. unit.who.Name)
						unit.person:say(unit.who.Yes)
						unit.blind[player] = os.clock() + 150
						Police.bribed(player, unit.who)
						unit.target = nil
						Wanted.drop(player)
						free(player)
					end)
				else
					Wanted.add(player, "Bribe")
					unit.person:say(unit.who.No)
					quiet()
				end
			elseif key == "run" then
				if rng:NextNumber() < 0.3 + (1 - unit.who.Nerve) * 0.3 then
					finish(function()
						Wanted.add(player, "Running")
						gaveUp[player] = nil
						free(player)
						unit.person:knock(1.7)
						unit.slow = os.clock() + 2.6
					end)
				else
					unit.person:say("Nice try.")
					quiet()
				end
			else
				quiet()
			end
		end, quiet)
	end
	ask()
	task.delay(14, function()
		if not done then
			Dialog.close(player)
			quiet()
		end
	end)
end

-- One cop ---------------------------------------------------------------------------------
local function shout(unit, lines, every)
	if os.clock() > (unit.quietTill or 0) then
		unit.quietTill = os.clock() + (every or 4)
		unit.person:say(pick(lines))
	end
end

-- Runs at them: straight if there's nothing in the way, around things if there is.
local function chase(unit, goal, close)
	local person = unit.person
	local humanoid, root = person.humanoid, person.root
	local legs = People.legs(person, os.clock() < (unit.slow or 0) and 5 or unit.who.Legs * Law.Breath.Pace) -- (cops get winded too, and sooner than you)
	if person.winded and not unit.puffed then
		shout(unit, Law.Winded, 5)
	end
	unit.puffed = person.winded
	if close and os.clock() > (unit.around or 0) then
		person:stand()
		person.trip += 1
		humanoid.WalkSpeed = legs
		humanoid:MoveTo(goal)
		local before = root.Position
		task.wait(0.2)
		if ((root.Position - before) * FLAT).Magnitude < 0.5 and ((goal - root.Position) * FLAT).Magnitude > 5 then
			unit.stuck = (unit.stuck or 0) + 1
			if unit.stuck == 2 then
				humanoid.Jump = true
			elseif unit.stuck > 3 then
				unit.around, unit.stuck = os.clock() + 2.5, 0 -- find another way
			end
		else
			unit.stuck = 0
		end
		return
	end
	local arrived = false
	task.spawn(function()
		person:go(goal, legs)
		arrived = true
	end)
	local till = os.clock() + (close and 0.8 or 1.6)
	repeat
		task.wait(0.1)
	until arrived or os.clock() > till or unit.seeing and not close
end

-- Which way to step so they don't all stand in one spot.
local function room(unit)
	local here, push = unit.person.root.Position, Vector3.zero
	for _, other in units do
		if other ~= unit and other.person:alive() then
			local off = (here - other.person.root.Position) * FLAT
			if off.Magnitude < 8 then
				local side = unit.index > other.index and 1 or -1
				push += (off.Magnitude > 0.5 and off.Unit or Vector3.zero) + unit.person.root.CFrame.RightVector * side * 0.8
			end
		end
	end
	return push.Magnitude > 0.1 and push.Unit or nil
end

local function fight(unit, player, root, humanoid, away)
	local person = unit.person
	if not unit.gun or unit.gun:GetAttribute("Kind") == "Taser" then
		draw(unit, true)
		shout(unit, gunOut(player) and Law.Drop or Law.Hands, 3)
		unit.fireAt = os.clock() + 3.2 - unit.who.Nerve -- a chance to drop it
	end
	draw(unit, true)
	if hot[player] then -- they started it
		unit.fireAt = math.min(unit.fireAt or 0, os.clock() + 0.5)
	end
	person.trip += 1
	local aside = room(unit)
	if away > 20 + unit.index % 10 * 4 then
		person.humanoid.WalkSpeed = People.legs(person, unit.who.Legs * 0.8)
		person.humanoid:MoveTo(root.Position)
	else
		person.humanoid.WalkSpeed = 8
		person.humanoid:MoveTo(person.root.Position + (aside and aside * 4 or Vector3.zero))
		local flat = Vector3.new(root.Position.X, person.root.Position.Y, root.Position.Z)
		person.root.CFrame = person.root.CFrame:Lerp(CFrame.lookAt(person.root.Position, flat), 0.6)
	end
	local rise = (root.Position.Y - person.root.Position.Y) / math.max(away, 1)
	person.model:SetAttribute("Pitch", math.round(math.atan(rise) * 50) / 50)
	if os.clock() > unit.fireAt then
		unit.fireAt = os.clock() + rng:NextNumber(0.45, 1.1) * (1.4 - unit.who.Nerve * 0.5)
		fire(unit, root, humanoid)
	else
		shout(unit, gunOut(player) and Law.Drop or Law.Hands, 3)
	end
	task.wait(0.12)
end

local function wander(unit)
	local person = unit.person
	local near = {}
	for _, corner in unit.posts or People.corners do -- border units keep to their own posts
		local away = (corner - person.root.Position).Magnitude
		if (unit.posts and away > 12 or away > 30 and away < 150) and corner ~= unit.was then
			table.insert(near, corner)
		end
	end
	unit.was = #near > 0 and pick(near) or person.root.Position
	unit.walk = task.spawn(function()
		person:go(unit.was + Vector3.new(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5)), 6.4)
		person.model:SetAttribute("Act", rng:NextNumber() < 0.5 and "Arms" or nil)
		task.wait(rng:NextNumber(4, 14))
		person.model:SetAttribute("Act", nil)
		unit.walk = nil
	end)
end

local function stopWalking(unit)
	if unit.walk then
		task.cancel(unit.walk)
		unit.walk = nil
		unit.person.model:SetAttribute("Act", nil)
	end
end

local function drive(unit)
	local person = unit.person
	while person:alive() do
		local player = unit.target
		local root, humanoid, character
		if player and player.Parent then
			root, humanoid, character = bodyOf(player)
		end
		if held[player] == unit then
			task.wait(0.3)
		elseif held[player] or player and Wanted.level(player) == 0 then
			unit.target, unit.seeing = nil, nil
			draw(unit, false)
		elseif player then
			stopWalking(unit)
			local where, ago = Wanted.last(player)
			if root and unit.seeing then
				local level = Wanted.level(player)
				local away = ((root.Position - person.root.Position) * FLAT).Magnitude
				local small = Wanted.small(player) and not gunOut(player) and not hot[player]
				if not small then
					Combat.tag(player)
				end
				local done = surrendered(player)
				told[player] = not small and (told[player] or os.clock()) or nil
				if small then
					draw(unit, false)
					if away < (player:GetAttribute("InCar") and 9 or 6) and math.abs(root.Position.Y - person.root.Position.Y) < 7 then
						person:face(root.Position)
						cite(unit, player)
					else
						shout(unit, Law.Ticket.Word, 6)
						chase(unit, root.Position + (person.root.Position - root.Position).Unit * 4, true)
					end
				elseif not done and (gunOut(player) or hot[player]) then
					fight(unit, player, root, humanoid, away)
				else
					local waited = os.clock() - told[player]
					if done then
						if level >= 2 then
							draw(unit, true)
						end
						shout(unit, Law.Stay, 5)
					else
						if waited > Law.Grace * 0.5 then
							draw(unit, true, level >= Law.ShootFrom and unit.index % 2 == 0 and "Pistol" or "Taser")
						end
						shout(unit, waited > Law.Grace * 0.6 and rng:NextNumber() < 0.5 and Law.Warn or rng:NextNumber() < 0.3 and unit.who.Stop or player:GetAttribute("InCar") and Law.Out or Law.Hands, 3)
						if waited > Law.Grace and away < Law.Taser.Reach and away > 4 then
							Police.tase(unit, player, root)
						end
					end
					-- a few steps back with the order first; they only close in once you give up, or run, or won't listen
					local standoff = not done and waited < Law.Grace and away < 13 and (root.AssemblyLinearVelocity * FLAT).Magnitude < 9
					if standoff then
						unit.grab = nil
						person.trip += 1
						person.humanoid:MoveTo(person.root.Position)
						person:face(root.Position)
						task.wait(0.15)
					elseif away < 5.2 and math.abs(root.Position.Y - person.root.Position.Y) < 7 then
						unit.grab = (unit.grab or os.clock())
						if os.clock() - unit.grab > 0.45 then
							unit.grab = nil
							caught(unit, player)
						end
					elseif away > 7 then
						unit.grab = nil
					end
					if held[player] ~= unit and not standoff then
						local lead = root.Position + root.AssemblyLinearVelocity * FLAT * 0.22
						local way = (person.root.Position - lead) * FLAT
						if away < 4 then -- got a hand on them
							person.humanoid:MoveTo(person.root.Position)
							task.wait(0.1)
						else
							chase(unit, lead + (way.Magnitude > 0.1 and way.Unit * 2.6 or Vector3.zero), true)
						end
					end
				end
			elseif where and ago < 60 then
				draw(unit, false)
				if ((where - person.root.Position) * FLAT).Magnitude < 7 then -- gone
					shout(unit, Law.Lost, 9)
					chase(unit, where + Vector3.new(rng:NextNumber(-28, 28), 0, rng:NextNumber(-28, 28)), false)
				else
					chase(unit, where, false)
				end
			else
				unit.target = nil
			end
		elseif unit.spot then -- somebody called
			stopWalking(unit)
			local spot = unit.spot
			local made = person:go(spot + Vector3.new(rng:NextNumber(-5, 5), 0, rng:NextNumber(-5, 5)), 14)
			if unit.spot == spot and not unit.target then
				unit.spot = nil
				if made then
					shout(unit, Law.Look, 4)
					for _ = 1, 3 do
						person:face(person.root.Position + Vector3.new(rng:NextNumber(-9, 9), 0, rng:NextNumber(-9, 9)))
						task.wait(2)
						if unit.target then
							break
						end
					end
				end
			end
		elseif not unit.beat then
			draw(unit, false)
			if not unit.ride then
				person:leave(7)
				return
			elseif unit.ride(unit) then -- back in the car
				return
			end
		else
			if not unit.walk then
				wander(unit)
			end
			task.wait(0.3)
		end
		task.wait()
	end
end

local enlist
local function hire(position, beat, target)
	local free = {}
	for i in Law.Cops do
		local busy = false
		for _, unit in units do
			busy = busy or unit.index == i
		end
		if not busy and templates[i] then
			table.insert(free, i)
		end
	end
	if #free == 0 then
		return nil
	end
	local index = pick(free)
	return enlist(position, Law.Cops[index], templates[index], { index = index, beat = beat, target = target })
end

-- Anybody with a badge: city cops, and the border agents and deputies (Server.BorderWatch).
function enlist(position, who, template, unit)
	local person = People.make(position, template)
	person.brave, person.cop, person.pace = true, who, 6.4
	person.lungs, person.catch = Law.Breath.Run * (who.Legs or 18) / 18, Law.Breath.Catch
	person.humanoid.MaxHealth, person.humanoid.Health = 160, 160 -- the vest
	unit.person, unit.who, unit.blind = person, who, {}
	table.insert(units, unit)
	person.onHit = function(player)
		hot[player] = os.clock() + Law.Hot
		Wanted.add(player, "Cop", 1, Looks.masked(player))
		Wanted.saw(player)
		unit.target, unit.seeing = player, true
	end
	person.onFall = function(player)
		if player then
			Wanted.add(player, "CopDown", 1, Looks.masked(player))
			for _, other in units do
				if other ~= unit and other.person:alive() and (other.person.root.Position - person.root.Position).Magnitude < 160 then
					other.target, other.spot = player, nil
					other.person:say(pick(Law.Down))
				end
			end
		end
	end
	person.model.Destroying:Once(function()
		local at = table.find(units, unit)
		if at then
			table.remove(units, at)
		end
	end)
	local prompt = Use.prompt(person.root, "Talk", "", 0)
	prompt.MaxActivationDistance = 5
	Use.on(prompt, person.root, function(player)
		if not unit.target and Wanted.level(player) == 0 then
			person:face(player.Character.HumanoidRootPart.Position)
			shout(unit, player:GetAttribute("OnDuty") and Beat.Partner or who.Idle, 2)
		end
	end)
	task.spawn(drive, unit)
	return unit
end

Police.hire = hire
-- A unit that keeps to its own posts and never leaves on its own. index: above 10 (not a city cop).
function Police.post(position, who, template, index, posts)
	return enlist(position, who, template, { index = index, beat = "post", posts = posts })
end

-- A city cop kept on a few corners (a crackdown, Server.Events). nil if every one of them is busy.
-- Setting unit.beat = nil sends them home.
function Police.sweep(position, posts)
	local unit = hire(position, "post")
	if unit then
		unit.posts = posts
	end
	return unit
end

-- Who's where ---------------------------------------------------------------------------------
Wanted.copSees = function(player)
	local root, _, character = bodyOf(player)
	if root then
		for _, unit in units do
			if unit.person:alive() and os.clock() > (unit.blind[player] or 0) and sees(unit, player, root, character) then
				return true
			end
		end
		if Police.carSees(player, root, character) then
			return true
		end
	end
	return Police.playerSees(player) ~= nil
end

-- Players in uniform count too. They can look around, so only walls and distance stop them.
function Police.playerSees(player)
	local _, _, character = bodyOf(player)
	local head = character and character:FindFirstChild("Head")
	for _, cop in head and Players:GetPlayers() or {} do
		local _, _, body = bodyOf(cop)
		local eye = cop ~= player and cop:GetAttribute("OnDuty") and body and body:FindFirstChild("Head")
		if eye and (eye.Position - head.Position).Magnitude < (dark() and 45 or 70) and Wanted.clear(eye.Position, head.Position) then
			return cop
		end
	end
	return nil
end

local function nearestFree(position, reach)
	local best, how
	for _, unit in units do
		local away = unit.person:alive() and not unit.target and not unit.person.leaving and os.clock() > (unit.recall or 0) and (unit.person.root.Position - position).Magnitude or math.huge
		if away < reach and (not how or away < how) then
			best, how = unit, away
		end
	end
	return best
end

Wanted.call = function(position) -- somebody phoned it in
	if os.clock() - lastCall < 12 then
		return
	end
	lastCall = os.clock()
	task.delay(rng:NextNumber(2, 5), function()
		local unit = nearestFree(position, 320)
		if unit then
			unit.spot = position
			unit.person.trip += 1
		end
		if not unit or (unit.person.root.Position - position).Magnitude > 120 then
			Police.callCar(position)
		end
	end)
end

local function look() -- everything the cops can see right now
	for _, player in Players:GetPlayers() do
		local root, _, character = bodyOf(player)
		local spotted = false
		if hot[player] and (not root or os.clock() > hot[player]) then
			hot[player] = nil
		end
		if not root or gunOut(player) or root.AssemblyLinearVelocity.Magnitude > 2 then
			still[player] = nil
		else
			still[player] = still[player] or os.clock()
		end
		for _, unit in units do
			local mine = root and unit.person:alive() and not held[player] and os.clock() > (unit.blind[player] or 0) and sees(unit, player, root, character)
			if mine and gunOut(player) and not player:GetAttribute("OnDuty") and not Protection.isProtected(player) then
				Wanted.add(player, "Gun", 1, Looks.masked(player))
			end
			if mine and Wanted.level(player) > 0 and (unit.target == player or known(player, unit.person.root.Position, root)) then
				Wanted.saw(player)
				spotted = true
				if not unit.target and os.clock() > (unit.recall or 0) then
					unit.target, unit.spot = player, nil
					unit.person.trip += 1
				end
			end
			if unit.target == player then
				unit.seeing = mine
			end
		end
		if root and not player:GetAttribute("OnDuty") and not held[player] and (gunOut(player) or Wanted.level(player) > 0) and Police.carSees(player, root, character, not gunOut(player)) then
			if gunOut(player) and not Protection.isProtected(player) then
				Wanted.add(player, "Gun", 1, Looks.masked(player))
			end
			if Wanted.level(player) > 0 then
				Wanted.saw(player)
				spotted = true
			end
		end
		if root and not player:GetAttribute("OnDuty") and not held[player] and (gunOut(player) or Wanted.level(player) > 0) and Police.playerSees(player) then
			if gunOut(player) and not Protection.isProtected(player) then
				Wanted.add(player, "Gun", 1, Looks.masked(player))
			end
			if Wanted.level(player) > 0 then
				Wanted.saw(player)
				spotted = true
			end
		end
		if root and player:GetAttribute("OnDuty") then
			Corner.police(root.Position)
		end
		if not spotted and told[player] and os.clock() - told[player] > 8 then
			local _, ago = Wanted.last(player)
			if ago > 8 then
				told[player] = nil
			end
		end
		local ordered = (spotted and told[player] ~= nil or os.clock() < (Police.ordered[player] or 0)) and not held[player]
		if (player:GetAttribute("Ordered") or false) ~= ordered then
			player:SetAttribute("Ordered", ordered or nil)
		end
		if (player:GetAttribute("Spotted") or false) ~= spotted then
			player:SetAttribute("Spotted", spotted or nil)
		end
	end
	for _, unit in units do
		if unit.person:alive() then
			Corner.police(unit.person.root.Position)
		end
	end
end

local sent = 0
-- The idle city cop furthest from any player, taken off the street where nobody sees it go. True if one went.
local function offBeat(where)
	local best, how
	for _, unit in units do
		if unit.index <= #Law.Cops and unit.beat ~= "post" and not unit.target and unit.person:alive() and not unit.person.leaving then
			local at, near = unit.person.root.Position, math.huge
			for _, player in Players:GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root then
					near = math.min(near, (root.Position - at).Magnitude)
				end
			end
			if near > 250 and (at - where).Magnitude > 260 and (not how or near > how) then
				best, how = unit, near
			end
		end
	end
	if best then
		best.person:remove() -- (its Destroying takes it out of units)
		return true
	end
	return false
end

local function dispatch() -- more of them, if you're worth it
	local city = 0
	for _, unit in units do
		city += unit.index <= #Law.Cops and 1 or 0
	end
	if os.clock() < sent then
		return
	end
	for _, player in Players:GetPlayers() do
		local level = Wanted.level(player)
		local where, ago = Wanted.last(player)
		if level > 0 and where and ago < Law.Search.Grace[level] and not held[player] then -- (once they've lost you, nobody new comes)
			local on = 0
			for _, unit in units do
				on += unit.target == player and 1 or 0
			end
			if on < Law.Levels[level].Cops then
				sent = os.clock() + rng:NextNumber(4, 7)
				local unit = nearestFree(where, 90)
				if not unit and level >= 2 and Police.backup(player, where) then -- (one star is officers on foot)
					return
				end
				unit = unit or nearestFree(where, 260)
				if not unit and city >= #Law.Cops then
					-- every city cop is out, all of them far off (a beat in The Flats, a crackdown): one
					-- nobody can see right now leaves his corner, and a fresh one comes round the block here
					city -= offBeat(where) and 1 or 0
				end
				if not unit and city < #Law.Cops then
					unit = hire(People.hiddenCorner(where, 60, 200), false, player)
					Remotes.WorldSound:FireAllClients("Siren", unit and unit.person.root.Position or where)
				end
				if unit then
					unit.target, unit.spot = player, nil
					unit.person.trip += 1
				end
				return
			end
		end
	end
end

function Police.units() -- for tests and the admin panel
	return units
end

-- The admin panel's "Clear wanted": any cop who has them lets go and leaves them be for a minute.
function Police.letGo(player)
	if held[player] then
		free(player) -- first: closing the cop's talk counts as "go quietly" while he still has them
		Dialog.close(player)
	end
	Police.ordered[player] = nil
	told[player], hot[player], gaveUp[player] = nil, nil, nil
	for _, unit in units do
		if unit.target == player then
			unit.target = nil
		end
		unit.blind[player] = os.clock() + 60
	end
end

function Police.leaving(player)
	if held[player] then
		search(player) -- no getting out of it that way
		Police.marked(player, math.max(Wanted.level(player), 1), player:GetAttribute("WantedFor") or "running from the police")
		Wanted.drop(player)
	end
	Police.ordered[player] = nil
	held[player], still[player], told[player], hot[player], gaveUp[player] = nil, nil, nil, nil, nil
	for _, unit in units do
		if unit.target == player then
			unit.target = nil
		end
		unit.blind[player] = nil
	end
end

function Police.init()
	Combat.onFire(function(player) -- shooting with a cop this close is shooting at a cop
		local root = bodyOf(player)
		for _, unit in root and not player:GetAttribute("OnDuty") and units or {} do
			if unit.person:alive() and (unit.person.root.Position - root.Position).Magnitude < 70 and (unit.target == player or sees(unit, player, root, player.Character)) then
				hot[player] = os.clock() + Law.Hot
				return
			end
		end
	end)
	Combat.onStun = function(cop, what, seconds) -- a player cop's taser
		if typeof(what) == "Instance" and what:IsA("Player") then
			if Wanted.level(what) == 0 then
				Remotes.notify(cop, "They're not wanted for anything.")
			else
				Police.stun(what, seconds)
			end
		else
			People.stun(what, seconds)
		end
	end
	People.onDanger(function(position, range)
		if range >= Config.GunshotRange then
			Wanted.call(position)
		end
	end)
	task.spawn(function()
		for i, who in Law.Cops do
			local ok, model = pcall(Looks.npc, "Cop", who.Seed, who.Her and "her" or "him")
			if ok then
				templates[i] = model
			else
				warn("Could not make " .. who.Name .. ": " .. tostring(model))
			end
			task.wait(0.3)
		end
		local short = 0
		while true do
			local beat = 0
			for _, unit in units do
				beat += unit.beat == true and unit.person:alive() and 1 or 0
			end
			if beat < Config.BeatCops and os.clock() > short and #Players:GetPlayers() > 0 then
				short = os.clock() + 45 -- a dead one isn't replaced right away
				local near = Vector3.zero
				for _, player in Players:GetPlayers() do
					local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
					if root and root.Position.Z < 2000 then -- (z 2000 on is County: city cops have no business in there)
						near = root.Position
						break
					end
				end
				hire(People.hiddenCorner(near, 70, 260), true)
			end
			local ok, err = pcall(dispatch)
			if not ok then
				warn("Police dispatch: " .. tostring(err))
			end
			task.wait(1)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(look)
			if not ok then
				warn("Police: " .. tostring(err))
			end
		end
	end)
end

return Police
