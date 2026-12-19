--[[
	Raids: the van, the door, and what's left afterwards. Server.Suspicion (or a
	player cop with a warrant) says when; this runs it from start to finish:
	  signed   nobody knows yet, except a cop you've paid before
	  coming   the van's on the street
	  knock    they're at the door
	  inside   they're through it
	One raid at a time in each city. Whatever's under the floor stays there.
	Numbers and lines are in Shared.Raid.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Items = require(ReplicatedStorage.Shared.Items)
local Raid = require(ReplicatedStorage.Shared.Raid)
local Rooms = require(ReplicatedStorage.Shared.Rooms)
local Combat = require(script.Parent.Combat)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Machines = require(script.Parent.Machines)
local Moderation = require(script.Parent.Moderation)
local Orgs = require(script.Parent.Orgs)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Police = require(script.Parent.Police)
local Property = require(script.Parent.Property)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Suspicion = require(script.Parent.Suspicion)
local Use = require(script.Parent.Use)
local Wanted = require(script.Parent.Wanted)

local Raids = {}

local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()
local now -- the raid that's going on
local lastDone = -math.huge
local templates = {}

-- Server.Badge fills these in.
Raids.radio = function() end -- (text, position)
Raids.reward = function() end -- (cop)

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function alive(player)
	local character = player.Character
	local root, humanoid = character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChildOfClass("Humanoid")
	return root and humanoid and humanoid.Health > 0 and root or nil, humanoid
end

local function gunOut(player)
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	return tool ~= nil and tool:GetAttribute("IsGun") == true
end

local function carrying(player)
	for _, entry in Inventory.goods(player) do
		if Police.ILLEGAL[entry.K] then
			return true
		end
	end
	return false
end

-- People in there they'd take in.
local function suspects(raid)
	local list = {}
	for player in raid.place.people do
		if player.Parent and alive(player) and not player:GetAttribute("OnDuty") and not player:GetAttribute("Cuffed") and not player:GetAttribute("Booked")
			and not Protection.isProtected(player) and (raid.dirty or carrying(player) or gunOut(player)) then
			table.insert(list, player)
		end
	end
	return list
end

-- The van -------------------------------------------------------------------------------------
local ROADS = { -210, -70, 70, 210 }

-- Where it stops: in the road, as close to the door as a van gets. Faces the way traffic goes.
local function stopFor(door)
	local best, cf
	for _, road in ROADS do
		for _, upright in { true, false } do
			local off = upright and door.X - road or door.Z - road
			local reach = Hoods.REACH
			local along = upright and math.clamp(door.Z, reach.North + 12, reach.South - 12) or math.clamp(door.X, reach.West + 12, reach.East - 12)
			if not best or math.abs(off) < best then
				best = math.abs(off)
				local side = off > 0 and 1 or -1
				cf = upright and CFrame.lookAt(Vector3.new(road + side * 5.2, 0, along), Vector3.new(road + side * 5.2, 0, along - side))
					or CFrame.lookAt(Vector3.new(along, 0, road + side * 5.2), Vector3.new(along + side, 0, road + side * 5.2))
			end
		end
	end
	return cf
end

local function makeVan(cf)
	local van = ServerStorage.CityAssets.SwatVan:Clone()
	van.Name = "SwatVan"
	van.Anchored, van.CanCollide = true, false
	van.CFrame = cf * CFrame.new(0, van.Size.Y / 2, 0)
	for i, x in { -2.6, 2.6 } do
		local spot = Instance.new("Attachment")
		spot.Position = Vector3.new(x, van.Size.Y / 2 + 0.2, -van.Size.Z * 0.3)
		spot.Parent = van
		local light = Instance.new("PointLight")
		light.Color = i == 1 and Color3.fromRGB(255, 34, 24) or Color3.fromRGB(40, 70, 255)
		light.Range, light.Brightness = 34, 5
		light.Parent = spot
	end
	van.Parent = workspace.City
	task.spawn(function()
		local on = true
		while van.Parent do
			on = not on
			for i, spot in van:GetChildren() do
				local light = spot:FindFirstChildOfClass("PointLight")
				if light then
					light.Enabled = (spot.Position.X < 0) == on
				end
			end
			task.wait(0.28)
		end
	end)
	return van
end

local function roll(van, to, seconds, style, way)
	local tween = TweenService:Create(van, TweenInfo.new(seconds, style, way), { CFrame = to * CFrame.new(0, van.Size.Y / 2, 0) })
	tween:Play()
	tween.Completed:Wait()
end

-- The team -------------------------------------------------------------------------------------
local function hire(raid, position, index)
	local person = People.make(position, templates[(index - 1) % #templates + 1])
	person.brave, person.cop = true, { Name = "the raid team", Nerve = 0.8 }
	person.humanoid.MaxHealth, person.humanoid.Health = Raid.Health, Raid.Health
	local unit = { person = person, who = person.cop, index = index, weapon = "Rifle", damage = Raid.Damage }
	person.onHit = function(player)
		Wanted.add(player, "Cop", 1, Looks.masked(player))
	end
	person.onFall = function(player)
		if unit.gun then
			unit.gun:Destroy()
			local prompt = Use.prompt(person.root, "Take the rifle", "", 1.2) -- nobody sells these
			Use.on(prompt, person.root, function(taker)
				if taker:GetAttribute("OnDuty") then
					return
				elseif Inventory.addWeapon(taker, "Rifle", Raid.Rifle) then
					prompt:Destroy()
					Protection.crime(taker, "took a police rifle", "Theft")
					Moderation.log("Police", "Took a raid team rifle", taker)
				else
					Remotes.notify(taker, "You can't carry another gun.")
				end
			end)
		end
		if player then
			Wanted.add(player, "CopDown", 1, Looks.masked(player))
		end
	end
	table.insert(raid.team, unit)
	return unit
end

local function standing(raid)
	local count = 0
	for _, unit in raid.team do
		count += unit.person:alive() and 1 or 0
	end
	return count
end

local function shout(raid, lines)
	for _, unit in raid.team do
		if unit.person:alive() then
			unit.person:say(pick(lines))
			return
		end
	end
end

local function hear(raid, sound) -- at the door, on both sides of it
	Remotes.WorldSound:FireAllClients(sound, raid.place.door.Position)
end

local function carryRam(unit)
	local ram = ServerStorage.CityAssets.Ram:Clone()
	ram.Anchored, ram.CanCollide, ram.CanQuery, ram.CanTouch, ram.Massless = false, false, false, false, true
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = unit.person.root, ram
	weld.C0 = CFrame.new(0, -0.5, -1.5)
	weld.Parent = ram
	ram.Parent = unit.person.model
	unit.person.model:SetAttribute("Act", "Push")
	return ram, weld
end

local function take(raid, unit, player)
	local by = { who = { Name = "the raid team" } }
	if not Police.hold(player, by) then
		return
	end
	unit.person:say("Got one!")
	unit.person.humanoid:MoveTo(unit.person.root.Position)
	task.spawn(function()
		task.wait(2.5)
		if player.Parent then
			Police.book(player, by)
		end
	end)
end

-- Nothing in the way: not the walls, not a machine. The rest of the team doesn't count.
local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Exclude
local function sees(raid, unit, root)
	local skip = { root.Parent }
	for _, other in raid.team do
		table.insert(skip, other.person.model)
	end
	sight.FilterDescendantsInstances = skip
	local eye = unit.person.model.Head.Position
	return workspace:Raycast(eye, root.Position + Vector3.yAxis * 0.6 - eye, sight) == nil
end

-- Turns towards something without stopping their feet.
local function square(person, at)
	local root = person.root
	local way = (at - root.Position) * FLAT
	if way.Magnitude > 0.5 and root.CFrame.LookVector:Dot(way.Unit) < 0.985 then
		local speed = root.AssemblyLinearVelocity
		root.CFrame = CFrame.lookAt(root.Position, root.Position + way)
		root.AssemblyLinearVelocity = speed
	end
end

-- One of them, inside.
local function clearRoom(raid, unit)
	local person, place = unit.person, raid.place
	local size = Property.shape(place)
	local warned = {}
	while now == raid and raid.phase == "inside" and person:alive() do
		local target, root, humanoid, away
		for _, player in suspects(raid) do
			local r, h = alive(player)
			local far = r and (r.Position - person.root.Position).Magnitude or math.huge
			if not away or far < away then
				target, root, humanoid, away = player, r, h, far
			end
		end
		if target then
			raid.quiet = os.clock()
			Combat.tag(target)
			Wanted.saw(target)
			local armed = gunOut(target)
			local given = target:GetAttribute("HandsUp") or target:GetAttribute("Stunned")
			raid.told = raid.told or {}
			local waited = raid.told[target] and os.clock() - raid.told[target] or 0
			if armed then
				Police.draw(unit, true)
				if not warned[target] then
					warned[target] = os.clock() + rng:NextNumber(1, 1.6) -- a chance to drop it
					person:say(pick(Raid.Drop))
				end
				person.trip += 1
				person.humanoid.AutoRotate = false
				local open = sees(raid, unit, root)
				if open then -- each has their own corner to hold
					person.humanoid.WalkSpeed = 9
					local hold = place.origin * Vector3.new(math.clamp(size.DoorX + (unit.index - 1) * 4.2, -size.Width / 2 + 3, size.Width / 2 - 3), 0, -size.Depth / 2 + 3.5 + unit.index % 2 * 3.5)
					person.humanoid:MoveTo(hold + Vector3.new(math.sin(os.clock() * 0.9 + unit.index) * 1.5, 0, 0))
				else -- can't see them from here: spread out and close in
					person.humanoid.WalkSpeed = 11
					local side = Vector3.new(root.Position.Z - person.root.Position.Z, 0, person.root.Position.X - root.Position.X)
					side = side.Magnitude > 0.1 and side.Unit or Vector3.xAxis
					local drift = math.floor(os.clock() / 1.5 + unit.index) % 3 - 1
					person.humanoid:MoveTo(root.Position + side * drift * 9)
				end
				square(person, root.Position)
				if os.clock() > warned[target] and os.clock() > (unit.fireAt or 0) then
					unit.fireAt = os.clock() + rng:NextNumber(Raid.Every[1], Raid.Every[2])
					if open then
						Police.fire(unit, root, humanoid)
					end
				end
				task.wait(0.12)
			elseif away < 5 and (target:GetAttribute("HandsUp") or waited > 3.4) then
				person.humanoid.AutoRotate = true
				take(raid, unit, target)
				task.wait(0.5)
			else
				if given then
					person.humanoid.WalkSpeed = 9 -- nice and calm
				else
					raid.told[target] = raid.told[target] or os.clock()
					Police.ordered[target] = os.clock() + 1.5
					if not warned.hands or os.clock() > warned.hands then
						warned.hands = os.clock() + 3
						person:say(pick(Raid.Hands))
					end
					if waited > 2.2 and away < 16 and sees(raid, unit, root) then
						Police.tase(unit, target, root)
						task.delay(1, Police.draw, unit, true)
					end
					person.humanoid.WalkSpeed = 15
				end
				person.trip += 1
				if not given and waited < 2.2 and away < 11 then -- guns on you, waiting for your hands
					person.humanoid.AutoRotate = false
					local side = (unit.index % 2 == 0 and 1 or -1) * math.ceil((unit.index - 1) / 2) * 3 -- shoulder to shoulder, not in one spot
					local post = place.origin * Vector3.new(math.clamp(size.DoorX + side, -size.Width / 2 + 2.5, size.Width / 2 - 2.5), 0, -size.Depth / 2 + 4)
					person.humanoid:MoveTo(away < 6 and person.root.Position or post)
					square(person, root.Position)
				else
					person.humanoid.AutoRotate = true
					person.humanoid:MoveTo(root.Position)
				end
				task.wait(0.15)
			end
		else
			local goal = place.origin * Vector3.new(rng:NextNumber(-0.38, 0.38) * size.Width, 0, rng:NextNumber(-0.36, 0.3) * size.Depth)
			person.trip += 1
			person.humanoid.AutoRotate = true
			person.humanoid.WalkSpeed = 9
			person.humanoid:MoveTo(goal)
			task.wait(rng:NextNumber(1.2, 2.4))
			if rng:NextNumber() < 0.07 then
				person:say(pick(Raid.Clear))
			end
		end
	end
end

-- What's left afterwards ------------------------------------------------------------------------
local function words(into)
	local list = {}
	local counts, order = {}, {}
	for _, entry in into.Items do
		if entry.B then -- a duffel bag of cash
			table.insert(list, "a duffel bag with $" .. math.floor(entry.C or 0))
			continue
		end
		if not counts[entry.K] then
			table.insert(order, entry.K)
		end
		counts[entry.K] = (counts[entry.K] or 0) + entry.N
	end
	for _, kind in order do
		local name, n = Items[kind].Name:lower(), counts[kind]
		local plural = n > 1 and (name:find("x$") or name:find("ch$") or name:find("ss$")) and "es" or n > 1 and not name:find("s$") and not name:find("resin$") and not name:find("soil$") and "s" or ""
		table.insert(list, n .. " " .. name .. plural)
	end
	return #list > 0 and table.concat(list, ", ", 1, math.min(#list, 6)) .. (#list > 6 and " and more" or "") or "nothing"
end

local function finish(raid, found)
	local place, owner = raid.place, raid.owner
	local home = place.home
	if not home then
		return
	end
	home.Sus, home.Stage, home.Proof, home.Cool = found and 0 or 20, 0, nil, Raid.Cool
	if found then
		home.Sealed = Raid.Sealed
	end
	Property.seal(place)
	local text = found and "They took " .. words(raid.into) .. "." or "They didn't find anything."
	Moderation.log("Police", "Raid on " .. place.address .. ": " .. text, owner)
	if owner.Parent and not owner:GetAttribute("Jailed") and not owner:GetAttribute("Booked") then
		Remotes.big(owner, found and "They got your place." or "They came up empty.", text)
	end
	if owner.Parent then
		task.delay(7, Phone.text, owner, "Landlord", found and "Cops put tape on your door. Two days, they said. Don't call me about it." or "Cops kicked your door in for nothing. You're paying for that door. I'm kidding. Mostly.")
	end
end

local function pack(raid) -- one thing at a time, out the door
	shout(raid, Raid.Found)
	for _, live in table.clone(raid.place.site.live) do
		if now ~= raid or not raid.place.site or standing(raid) == 0 then
			return
		end
		if Machines.seize(live, raid.into) then
			Remotes.WorldSound:FireAllClients("Rummage", live.parts.Body.Position)
			task.wait(0.9)
		end
	end
	-- they found something, so they take the place apart: cushions cut open, the TV kicked in (Round 98)
	local trashed = 0
	for _, live in table.clone(raid.place.site and raid.place.site.live or {}) do
		if live.def.Decor and not live.gone and rng:NextNumber() < Config.Decor.Wreck then
			local index = table.find(live.site.records, live.record)
			if index then
				table.remove(live.site.records, index)
			end
			Remotes.WorldSound:FireAllClients("Rummage", live.parts.Body.Position)
			Machines.remove(live)
			trashed += 1
		end
	end
	if trashed > 0 and raid.owner and raid.owner.Parent then
		task.delay(9, Phone.text, raid.owner, "Landlord", ("They wrecked your furniture on the way out. %d %s, gone. I'm not paying for that either."):format(trashed, trashed == 1 and "piece" or "pieces"))
	end
end

local function goHome(raid)
	local van, place = raid.van, raid.place
	local front = place.door.CFrame * CFrame.new(0, -place.door.Size.Y / 2, -4)
	for _, unit in raid.team do
		local person = unit.person
		if person:alive() then
			Police.draw(unit, false)
			person.humanoid.AutoRotate = true
			if person.root.Position.Y < -60 then
				person.trip += 1
				person.model:PivotTo(front * CFrame.new(0, (person.model:GetAttribute("StandHeight") or 3) + 0.1, 0))
			end
			task.spawn(function()
				person:go(raid.back.Position + Vector3.new(0, 0.5, 0), 11)
				if person:alive() then
					person:fade()
				end
			end)
			task.wait(0.8) -- out the door one by one
		end
	end
	local till = os.clock() + 12
	repeat
		task.wait(0.5)
	until standing(raid) == 0 or os.clock() > till
	for _, unit in raid.team do
		if unit.person:alive() then
			unit.person:fade()
		end
	end
	task.wait(1)
	van.CanCollide = false
	roll(van, raid.stop * CFrame.new(0, 0, -190), 8, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	van:Destroy()
end

-- Start to finish ----------------------------------------------------------------------------------
local function still(raid)
	return now == raid and raid.place.owner == raid.owner and raid.place.home ~= nil
end

local function run(raid)
	local place, owner = raid.place, raid.owner
	-- signed
	if Phone.has(owner, "Friend") and rng:NextNumber() < Raid.Friend.Odds then
		task.delay(4, Phone.text, owner, "Friend", Raid.Friend.Tip)
	end
	Raids.radio("warrant's signed for " .. place.address .. ". Team's on the way, they want bodies", place.door.Position)
	task.wait(raid.lead or Raid.Lead)
	if not still(raid) then
		return
	end

	-- coming
	raid.phase = "coming"
	raid.stop = stopFor(place.door.Position)
	raid.van = makeVan(raid.stop * CFrame.new(0, 0, 170))
	raid.back = raid.stop * CFrame.new(0, 0, raid.van.Size.Z / 2 + 2.4)
	Remotes.WorldSound:FireAllClients("Siren", (raid.stop * CFrame.new(0, 3, 60)).Position)
	Orgs.tell(owner, "There's a raid van on " .. owner.DisplayName .. "'s street.", place.door.Position, place.address, 60)
	roll(raid.van, raid.stop, 5.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	raid.van.CanCollide = true
	Phone.text(owner, "Landlord", "There's a van full of cops outside your place. " .. place.address .. ". I don't know you.")
	local door = place.door
	local front = door.CFrame * CFrame.new(0, -door.Size.Y / 2, 0)
	local there = 0
	for i = 1, Raid.Team do
		local unit = hire(raid, (raid.back * CFrame.new((i % 3 - 1) * 2.2, 0.2, (i // 3) * 2)).Position, i)
		Police.draw(unit, i > 1)
		task.spawn(function()
			local spot = front * CFrame.new(i == 1 and 0 or i % 2 == 0 and 0.7 or -0.7, 0.2, -2.6 - (i - 1) * 1.7) -- in a line behind the ram
			unit.person:go(spot.Position, 17)
			if unit.person:alive() and ((unit.person.root.Position - spot.Position) * FLAT).Magnitude > 5 and now == raid and raid.phase == "coming" then
				unit.person.model:PivotTo(spot * CFrame.new(0, unit.person.model:GetAttribute("StandHeight") or 3, 0)) -- fences and stairs
			end
			unit.person:face(door.Position)
			there += 1
		end)
		task.wait(0.35)
	end
	local till = os.clock() + 22
	repeat
		task.wait(0.25)
	until there >= standing(raid) or os.clock() > till or not still(raid)
	if not still(raid) or standing(raid) == 0 then
		return standing(raid) == 0 and "fought" or nil
	end

	-- knock
	raid.phase = "knock"
	raid.dirty = Machines.evidence(place.site) > 0
	shout(raid, Raid.Shout)
	task.spawn(function()
		for _ = 1, 5 do
			hear(raid, "Pound")
			task.wait(0.24)
		end
	end)
	for player in place.people do
		if not player:GetAttribute("OnDuty") then
			Remotes.big(player, "Police are at the door.", "You've got a few seconds.")
		end
	end
	task.wait(Raid.Knock)
	if not still(raid) then
		return
	end
	local lead
	for _, unit in raid.team do
		lead = lead or unit.person:alive() and unit or nil
	end
	if not lead then
		return "fought"
	end
	local ram, weld = carryRam(lead)
	for i = 1, Raid.Hits do
		TweenService:Create(weld, TweenInfo.new(0.35), { C0 = CFrame.new(0, -0.5, -0.4) }):Play()
		task.wait(0.4)
		TweenService:Create(weld, TweenInfo.new(0.09), { C0 = CFrame.new(0, -0.5, -2.3) }):Play()
		task.wait(0.09)
		hear(raid, i < Raid.Hits and "Ram" or "DoorBreak")
		task.wait(0.35)
	end
	ram:Destroy()
	lead.person.model:SetAttribute("Act", nil)
	if not still(raid) then
		return
	end

	-- inside
	raid.phase, raid.quiet = "inside", os.clock()
	Property.breach(place, Raid.Longest + 60)
	Moderation.log("Police", "Raid team went into " .. place.address, owner)
	for _, player in suspects(raid) do
		Wanted.add(player, "Making", 1, Looks.masked(player))
	end
	shout(raid, Raid.Enter)
	local size = Property.shape(place)
	for i, unit in raid.team do
		if unit.person:alive() and still(raid) then
			Police.draw(unit, true)
			unit.person.trip += 1
			local inside = place.origin * CFrame.new(size.DoorX + (i % 2 == 0 and 1.6 or 0), (unit.person.model:GetAttribute("StandHeight") or 3) + 0.1, -size.Depth / 2 + 2.6) * CFrame.Angles(0, math.pi, 0)
			if place.real then -- a room in the city: through the broken door, one after another
				task.spawn(function()
					local door, person = place.door, unit.person -- lined up on the doorway, through it, then to their spot
					local sill = door.CFrame * CFrame.new(0, -door.Size.Y / 2, 0)
					for _, step in { sill * CFrame.new(0, 0, -2.2), sill * CFrame.new(0, 0, 2.6), inside * CFrame.new(0, -(person.model:GetAttribute("StandHeight") or 3), 0) } do
						if not (person:alive() and still(raid)) then
							break
						end
						person:go(step.Position, 12)
					end
					if unit.person:alive() and still(raid) and ((unit.person.root.Position - inside.Position) * FLAT).Magnitude > 6 then
						unit.person.model:PivotTo(inside) -- stuck on the step: the way the room under the map always did it
					end
					unit.person.root:SetNetworkOwner(nil)
					clearRoom(raid, unit)
				end)
			else
				unit.person.model:PivotTo(inside)
				unit.person.root:SetNetworkOwner(nil)
				task.spawn(clearRoom, raid, unit)
			end
			task.wait(0.55)
		end
	end
	local started = os.clock()
	while still(raid) and standing(raid) > 0 and os.clock() - raid.quiet < Raid.Sweep and os.clock() - started < Raid.Longest do
		task.wait(0.4)
	end
	if standing(raid) == 0 then
		return "fought"
	elseif not still(raid) then
		return
	end
	if raid.dirty then
		pack(raid)
	else
		shout(raid, { Raid.Empty })
	end
	if not still(raid) then
		return
	end
	for _, cop in Players:GetPlayers() do
		local root = cop:GetAttribute("OnDuty") and alive(cop)
		if root and (place.people[cop] or (root.Position - door.Position).Magnitude < Raid.CopRange) then
			task.spawn(Raids.reward, cop)
		end
	end
	raid.phase = "leaving"
	finish(raid, raid.dirty)
	goHome(raid)
	return "done"
end

-- why = for the log. Returns false if they can't right now.
function Raids.start(place, why, lead)
	if now or not place.owner or not place.home or place.home.Sealed or (place.home.Cool or 0) > 0 or #templates == 0
		or os.clock() - lastDone < Raid.Between or Protection.isProtected(place.owner) or not place.owner:GetAttribute("Home") then
		return false
	end
	local raid = { place = place, owner = place.owner, phase = "signed", team = {}, into = { Items = {}, Cash = 0 }, lead = lead }
	now = raid
	require(script.Parent.Radio).news("Somebody called in: police kicked in a door on " .. require(script.Parent.Radio).street(place.address) .. ". Stay safe out there.")
	Moderation.log("Police", "Warrant for " .. place.address .. " (" .. why .. ")", place.owner)
	task.spawn(function()
		local ok, result = pcall(run, raid)
		if not ok then
			warn("Raid: " .. tostring(result))
		end
		if result == "fought" and raid.place.home then -- nobody left to carry anything
			raid.place.home.Sus, raid.place.home.Cool = Raid.After, Raid.Cool
			Remotes.big(raid.owner, "They pulled back.", "Every cop in the city knows what you did.")
		end
		if result ~= "done" then
			for _, unit in raid.team do
				if unit.person:alive() then
					unit.person:fade()
				end
			end
			if raid.van and raid.van.Parent then
				task.delay(result == "fought" and 90 or 2, raid.van.Destroy, raid.van)
			end
		end
		lastDone = os.clock()
		now = nil
	end)
	return true
end

function Raids.now() -- the raid that's going on, if any
	return now
end

-- The owner quits with a van outside: they still take everything. Runs before the save.
function Raids.leaving(player)
	local raid = now
	if raid and raid.owner == player and raid.phase ~= "signed" and raid.phase ~= "leaving" and raid.place.site then
		local dirty = Machines.evidence(raid.place.site) > 0
		for _, live in dirty and table.clone(raid.place.site.live) or {} do
			Machines.seize(live, raid.into)
		end
		finish(raid, dirty)
	end
end

function Raids.init()
	Property.busy = function(place)
		return now ~= nil and now.place == place and now.phase ~= "signed"
	end
	Property.friends = Orgs.same
	Suspicion.full = function(place)
		Raids.start(place, "the neighbors")
	end
	Property.onLeave(function(player, place) -- out the door and into the street
		local raid = now
		if not raid or raid.place ~= place or raid.phase ~= "knock" and raid.phase ~= "inside" or player:GetAttribute("OnDuty") or player:GetAttribute("Cuffed")
			or not raid.dirty or Protection.isProtected(player) then
			return
		end
		Wanted.add(player, "Making", 1, Looks.masked(player))
		Wanted.saw(player)
		for _, unit in raid.team do
			if unit.person:alive() and unit.person.root.Position.Y > -60 then
				unit.person:say(pick(Raid.Runner))
				if rng:NextNumber() < 0.5 then
					task.delay(0.3, take, raid, unit, player)
				end
				return
			end
		end
	end)
	Police.bribed = function(player) -- he'll remember you
		if Phone.add(player, "Friend") then
			task.delay(8, Phone.text, player, "Friend", "Save this number. Don't put a name on it.")
		end
	end
	Phone.onAsk("Friend", function(player)
		local place -- the hottest one they rent
		for _, other in Property.placesOf(player) do
			if not place or Suspicion.of(other) > Suspicion.of(place) then
				place = other
			end
		end
		local says = Raid.Friend
		local sus = place and Suspicion.of(place) or 0
		Phone.text(player, "Friend", Wanted.level(player) > 0 and says.Wanted or not place and says.None
			or now and now.place == place and says.Tip or sus >= Raid.Stages[3] and says.Hot or sus >= Raid.Stages[1] and says.Warm or says.Cold)
	end)
	task.spawn(function()
		for i = 1, 3 do
			local ok, model = pcall(Looks.npc, "Swat", i, "him")
			if ok then
				table.insert(templates, model)
			else
				warn("Could not make the raid team: " .. tostring(model))
			end
			task.wait(0.3)
		end
	end)
end

return Raids
