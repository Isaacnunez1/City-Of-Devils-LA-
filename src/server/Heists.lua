--[[
	Heists: crew jobs (data in Shared.Heists, places from tools/build_heists.luau).
	A Captain or higher plans one on the phone (Crew app, Heists page: Orgs.acts.heist "plan|Safe"),
	members pick a role ("role|Muscle"), everyone in the crew gets the spot on their map and the
	player attribute Heist = the job. Only they see its prompts (Client.Heists).
	The payroll safe:
	  shut     -> "Cut the lock" on the office door (quiet)
	  open     -> "Drill it" on the safe: the alarm bell rings, the police come in Response seconds;
	             the drill only runs while somebody of the crew is near it (faster with the Muscle)
	  drilling -> cracked: the door swings open, Stacks of dirty cash to grab, each one
	             Pot / Stacks, plus RoleBonus for each role that's in place right then
	  then the safe stays empty until Reset (per server). The crew can't do it again for Crew
	  seconds (saved as record.Heists[job]).
	State for the client: ReplicatedStorage.Heists attributes <job> = phase, <job>Drill = 0..1.
	Test hooks: Heists.force(player, job) plans it without the head count, Heists.state(job).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Heists = require(ReplicatedStorage.Shared.Heists)
local Orgs = require(script.Parent.Orgs)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)
local Wanted = require(script.Parent.Wanted)
local Remotes = require(script.Parent.Remotes)
local Cars = require(script.Parent.Cars)
local Use = require(script.Parent.Use)

local Server = {}

local L = Heists.Lines
local rng = Random.new()
local shown = Instance.new("Folder")
shown.Name = "Heists"
shown.Parent = ReplicatedStorage

local plans = {} -- [org id] = { job, org, roles = { [role] = player }, at }
local targets = {} -- [job] = { job, def, model, office, door, safe, sdoor, bell, phase, by, progress, copsAt, stacks, full }

local SOUNDS = { Bell = 9113084849, Drill = 9125450626 }

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function near(player, position, reach)
	local root = rootOf(player)
	return root ~= nil and Use.alive(player) and (root.Position - position).Magnitude <= reach
end

local function phase(t, name)
	t.phase = name
	shown:SetAttribute(t.job, name)
end

local function loop(parent, id, volume, reach)
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Looped, s.Volume = true, volume
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance, s.RollOffMaxDistance = 8, reach
	s.Parent = parent
	return s
end

-- Doors swing on the hinge the builder left on them (attribute Hinge).
local function swing(part, open, seconds)
	local hinge = part:GetAttribute("Hinge")
	if not part:GetAttribute("Shut") then
		part:SetAttribute("Shut", part.CFrame)
	end
	local shut = part:GetAttribute("Shut")
	local goal = open and hinge * CFrame.Angles(0, 1.9, 0) * hinge:Inverse() * shut or shut
	TweenService:Create(part, TweenInfo.new(seconds or 1.2, Enum.EasingStyle.Quad), { CFrame = goal }):Play()
	part.CanCollide = not open
end

local function cash(t, visible)
	for _, p in t.safe:GetChildren() do
		if p.Name == "Cash" then
			p.Transparency = visible and 0 or 1
		end
	end
end

-- Everybody in the crew here: the job, its spot on the map.
local function brief(plan, on)
	local t = targets[plan.job]
	for _, player in Orgs.here(plan.org) do
		player:SetAttribute("Heist", on and plan.job or nil)
		Remotes.Waypoint:FireClient(player, on and t and t.sdoor.Position or nil, "Job", nil, on or nil)
	end
end

local function endPlan(plan, line)
	if plans[plan.org.id] ~= plan then
		return
	end
	plans[plan.org.id] = nil
	brief(plan, false)
	if line then
		Orgs.news(plan.org, 1, line)
	end
end

local function planOf(player)
	local org = Orgs.of(player)
	return org and plans[org.id], org
end

-- The roles that are where they should be right now.
local function inPlace(plan, t)
	local site = t.sdoor.Position
	local count, who = 0, {}
	local driver = plan.roles.Driver
	if driver and driver.Parent then
		local car, ago = Cars.last(driver)
		if car and ago == 0 and car.model:GetAttribute("Driver") == driver.UserId and (car.root.Position - site).Magnitude < 130 then
			count += 1
			table.insert(who, "Driver")
		end
	end
	local lookout = plan.roles.Lookout
	if lookout and lookout.Parent and near(lookout, site, 130) then
		local root = rootOf(lookout)
		local cf, size = t.shed:GetBoundingBox()
		local p = cf:PointToObjectSpace(root.Position)
		if math.abs(p.X) > size.X / 2 or math.abs(p.Z) > size.Z / 2 then -- outside the building
			count += 1
			table.insert(who, "Lookout")
		end
	end
	local muscle = plan.roles.Muscle
	if muscle and muscle.Parent and near(muscle, site, t.def.Near) then
		count += 1
		table.insert(who, "Muscle")
	end
	return count, who
end

-- Back to how it was: shut, full, quiet.
local function reset(t)
	swing(t.door, false, 0.1)
	swing(t.sdoor, false, 0.1)
	cash(t, false)
	if t.bellSound then
		t.bellSound:Destroy()
		t.bellSound = nil
	end
	if t.drill then
		t.drill:Destroy()
		t.drill = nil
	end
	t.by, t.progress, t.copsAt, t.stacks, t.pot = nil, 0, nil, 0, nil
	shown:SetAttribute(t.job .. "Drill", nil)
	phase(t, "shut")
end

-- The police arrive: everybody of the crew still around gets noticed, and cars come.
local function copsArrive(t)
	local plan = t.by and plans[t.by]
	Wanted.call(t.sdoor.Position)
	if not plan then
		return
	end
	for _, player in Orgs.here(plan.org) do
		if near(player, t.sdoor.Position, t.def.Seen) then
			local character = player.Character
			Wanted.add(player, "Heist", 1, character and require(script.Parent.Looks).masked(player))
		end
	end
	if plan.roles.Lookout and plan.roles.Lookout.Parent then
		Remotes.notify(plan.roles.Lookout, L.Here)
	end
end

local function setDrill(t)
	local m = Instance.new("Model")
	m.Name = "Drill"
	local face = t.sdoor.CFrame * CFrame.new(0.4, 0.6, -0.6)
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Vector3.new(0.9, 0.9, 1.4)
	body.CFrame = face * CFrame.new(0, 0, -0.5)
	body.Color, body.Material = Color3.fromRGB(196, 140, 30), Enum.Material.SmoothPlastic
	body.Anchored, body.CanCollide = true, false
	body.Parent = m
	local bit = Instance.new("Part")
	bit.Name = "Bit"
	bit.Shape = Enum.PartType.Cylinder
	bit.Size = Vector3.new(0.8, 0.14, 0.14)
	bit.CFrame = face * CFrame.new(0, 0, 0.3) * CFrame.Angles(0, math.pi / 2, 0)
	bit.Color, bit.Material = Color3.fromRGB(150, 150, 150), Enum.Material.Metal
	bit.Anchored, bit.CanCollide = true, false
	bit.Parent = m
	local stand = Instance.new("Part")
	stand.Name = "Stand"
	stand.Size = Vector3.new(0.25, face.Position.Y - t.sdoor.Position.Y + t.sdoor.Size.Y / 2, 0.25)
	stand.CFrame = face * CFrame.new(0, -stand.Size.Y / 2, -0.5)
	stand.Color, stand.Material = Color3.fromRGB(40, 40, 40), Enum.Material.Metal
	stand.Anchored, stand.CanCollide = true, false
	stand.Parent = m
	local at = Instance.new("Attachment")
	at.Position = Vector3.new(0.4, 0, 0)
	at.Parent = bit
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 196, 96))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.12, 0)
	sparks.Lifetime = NumberRange.new(0.2, 0.45)
	sparks.Speed = NumberRange.new(6, 12)
	sparks.SpreadAngle = Vector2.new(40, 40)
	sparks.Acceleration = Vector3.new(0, -30, 0)
	sparks.Rate = 40
	sparks.EmissionDirection = Enum.NormalId.Bottom
	sparks.Parent = at
	m.Parent = t.model
	t.drill = m
	t.drillSound = loop(body, SOUNDS.Drill, 0.6, 140)
	t.drillSound:Play()
end

local function running(t, on)
	if t.drill then
		t.drill.Bit.Attachment.Sparks.Enabled = on
		if on and not t.drillSound.Playing then
			t.drillSound:Resume()
		elseif not on and t.drillSound.Playing then
			t.drillSound:Pause()
		end
	end
end

-- The prompts on a place, and what they do -------------------------------------------------
local function prompt(part, job, phaseName, action, object, hold)
	local p = Use.prompt(part, action, object, hold)
	p.Name = "Heist" .. phaseName
	p.MaxActivationDistance = 7
	p.Enabled = false -- Client.Heists turns it on for the crew on the job
	p:SetAttribute("Job", job)
	p:SetAttribute("Phase", phaseName)
	p:AddTag("HeistPrompt")
	p.Parent = part
	return p
end

local function onJob(player, t)
	local plan, org = planOf(player)
	return plan and plan.job == t.job and (not t.by or t.by == org.id) and plan or nil
end

local function cutLock(t, player)
	local plan = onJob(player, t)
	if not plan or t.phase ~= "shut" then
		return
	end
	t.by = plan.org.id
	swing(t.door, true)
	phase(t, "open")
	Remotes.WorldSound:FireAllClients("Pry", t.door.Position)
end

local function startDrill(t, player)
	local plan = onJob(player, t)
	if not plan or t.phase ~= "open" then
		return
	end
	local def = t.def
	t.progress = 0
	setDrill(t)
	phase(t, "drilling")
	-- the alarm
	t.bellSound = loop(t.bell, SOUNDS.Bell, 0.9, 320)
	t.bellSound:Play()
	local wait = rng:NextInteger(def.Response[1], def.Response[2])
	t.copsAt = os.clock() + wait
	if plan.roles.Lookout and plan.roles.Lookout.Parent then
		Remotes.notify(plan.roles.Lookout, L.Alarm:format(wait))
	end
	Protection.crime(player, "robbing a safe", nil)
	-- the crew can't do this one again for a while (saved)
	task.spawn(Orgs.write, plan.org, function(record)
		record.Heists = record.Heists or {}
		record.Heists[t.job] = os.time()
		return true
	end)
	local warned, arrived = false, false
	local lastNear, crackedAt = os.clock(), nil
	task.spawn(function()
		while t.phase == "drilling" or t.phase == "cracked" or (t.phase == "empty" and not arrived) do
			task.wait(0.5)
			local now = os.clock()
			-- walked away from it: it goes back to how it was, later
			if t.phase == "drilling" and now - lastNear > 300 or t.phase == "cracked" and now - crackedAt > 600 then
				phase(t, "empty")
				endPlan(plan, L.Off)
				task.delay(def.Reset, function()
					if t.phase == "empty" then
						reset(t)
					end
				end)
			end
			if t.copsAt then
				local left = t.copsAt - now
				if not warned and left <= 15 then
					warned = true
					local lookout = plan.roles.Lookout
					if lookout and lookout.Parent then
						Remotes.notify(lookout, L.Close:format(math.max(math.floor(left), 1)))
					end
				end
				if not arrived and left <= 0 then
					arrived = true
					copsArrive(t)
				end
			end
			if t.phase == "drilling" then
				local here, muscle = false, false
				for _, other in Orgs.here(plan.org) do
					if near(other, t.sdoor.Position, def.Near) then
						here = true
						muscle = muscle or other == plan.roles.Muscle
					end
				end
				running(t, here)
				if here then
					lastNear = now
					t.progress = math.min(t.progress + 0.5 / def.Drill * (muscle and def.Muscle or 1), 1)
					shown:SetAttribute(t.job .. "Drill", t.progress)
					t.jammed = nil
				elseif not t.jammed then
					t.jammed = true
					Orgs.news(plan.org, 1, L.Jam)
				end
				if t.progress >= 1 then
					-- cracked
					local count = inPlace(plan, t)
					t.pot = math.floor(rng:NextInteger(def.Pot[1], def.Pot[2]) * (1 + Heists.RoleBonus * count))
					t.stacks = def.Stacks
					t.drillSound:Stop()
					t.drill:Destroy()
					t.drill = nil
					swing(t.sdoor, true, 1.6)
					cash(t, true)
					phase(t, "cracked")
					crackedAt = now
					shown:SetAttribute(t.job .. "Drill", nil)
					Orgs.news(plan.org, 1, L.Open)
					require(script.Parent.Radio).news(L.Radio:format(def.Where))
				end
			end
		end
		task.delay(150, function() -- somebody finally shuts it off
			if t.bellSound then
				t.bellSound:Stop()
			end
		end)
	end)
end

local function takeStack(t, player)
	local plan = onJob(player, t)
	if not plan or t.phase ~= "cracked" or t.stacks <= 0 then
		return
	end
	local share = math.floor(t.pot / t.def.Stacks)
	t.stacks -= 1
	local left = 0
	for _, p in t.safe:GetChildren() do
		if p.Name == "Cash" and p.Transparency == 0 then
			left += 1
			if left == 1 then
				p.Transparency = 1
			end
		end
	end
	Inventory.addCash(player, share, t.def.Name, "crime")
	Protection.crime(player, "robbing a safe", "Heist")
	if t.stacks <= 0 then
		phase(t, "empty")
		endPlan(plan, L.Done)
		task.delay(t.def.Reset, function()
			if t.phase == "empty" then
				reset(t)
			end
		end)
	end
end

local function setupSafe(model)
	local job = model:GetAttribute("Job")
	local def = Heists.Jobs[job]
	if not def or targets[job] then
		return
	end
	local office = model.Parent
	local shed = workspace.City:FindFirstChild("B_Sheds") and workspace.City.B_Sheds:FindFirstChild("SteelShed")
	local t = {
		job = job, def = def, model = office, office = office, safe = model, shed = shed or office,
		door = office:FindFirstChild("OfficeDoor"), sdoor = model:FindFirstChild("SafeDoor"), bell = office:FindFirstChild("AlarmBell"),
		progress = 0, stacks = 0,
	}
	if not (t.door and t.sdoor and t.bell) then
		warn("Heists: " .. job .. " is missing a door or its bell")
		return
	end
	targets[job] = t
	reset(t)
	Use.on(prompt(t.door, job, "shut", "Cut the lock", "Office door", def.Lock), t.door, function(player)
		cutLock(t, player)
	end)
	Use.on(prompt(t.sdoor, job, "open", "Drill it", "Safe", def.Set), t.sdoor, function(player)
		startDrill(t, player)
	end)
	Use.on(prompt(t.sdoor, job, "cracked", "Grab the cash", "Safe", def.Take), t.sdoor, function(player)
		takeStack(t, player)
	end)
end

-- Planning on the phone -------------------------------------------------------------------
local function waitFor(org, job)
	local def = Heists.Jobs[job]
	local last = org.record.Heists and org.record.Heists[job]
	return last and math.max(def.Crew - (os.time() - last), 0) or 0
end

local function plan(org, job, player)
	local t = targets[job]
	if not t then
		return "That job isn't around."
	end
	for _, other in plans do
		if other.job == job then
			return "Somebody's already on that one."
		end
	end
	if t.phase ~= "shut" then
		return "It's been hit already. Give it time."
	end
	local p = { job = job, org = org, roles = {}, at = os.clock() }
	plans[org.id] = p
	brief(p, true)
	Orgs.news(org, 1, L.Plan:format(Heists.Jobs[job].Name, Heists.Jobs[job].Where))
	task.delay(Heists.Expire, function()
		if plans[org.id] == p and (t.phase == "shut" or t.by ~= org.id) then
			endPlan(p, L.Off)
		end
	end)
	return nil
end

function Server.force(player, job) -- test hook (a table sent through a BindableFunction is a copy: pass the player)
	local org = Orgs.of(player)
	plans[org.id] = nil
	return plan(org, job, player)
end

function Server.state(job)
	local t = targets[job]
	local p
	for _, x in plans do
		if x.job == job then
			p = x
		end
	end
	local roles = {}
	for role, who in p and p.roles or {} do
		table.insert(roles, role .. "=" .. who.Name)
	end
	return t and ("%s progress %.2f stacks %d pot %s by %s roles %s"):format(t.phase, t.progress, t.stacks, tostring(t.pot), tostring(t.by), table.concat(roles, ","))
end

function Server.init()
	for _, model in CollectionService:GetTagged("HeistSafe") do
		setupSafe(model)
	end
	CollectionService:GetInstanceAddedSignal("HeistSafe"):Connect(setupSafe)

	Orgs.acts.heist = function(player, value)
		local what, arg = string.match(tostring(value), "^(%a+)|?(%a*)$")
		local org = Orgs.of(player)
		if not org then
			return
		end
		local rank = Orgs.rankOf(player) or 0
		local mine = plans[org.id]
		if what == "plan" then
			if rank < Heists.PlanRank then
				return "A Captain or higher sets up jobs."
			elseif mine then
				return "You've already got a job on."
			elseif not Heists.Jobs[arg] then
				return
			elseif waitFor(org, arg) > 0 then
				return "Too soon. Let it cool off."
			elseif #Orgs.here(org) < Heists.Need then
				return ("You need at least %d of your people around for this."):format(Heists.Need)
			end
			return plan(org, arg, player)
		elseif what == "role" and mine then
			local taken = mine.roles[arg]
			local known = false
			for _, r in Heists.Roles do
				known = known or r.Id == arg
			end
			if not known then
				return
			end
			if taken and taken ~= player and taken.Parent then
				return taken.DisplayName .. " has that."
			end
			for role, who in mine.roles do
				if who == player then
					mine.roles[role] = nil
				end
			end
			if taken ~= player then
				mine.roles[arg] = player
			end
		elseif what == "drop" and mine then
			if rank < Heists.PlanRank then
				return "Not your call."
			end
			local t = targets[mine.job]
			if t and t.by == org.id and t.phase ~= "shut" then
				return "Too late for that. Finish it."
			end
			endPlan(mine, L.Off)
		end
	end
	table.insert(Orgs.extras, function(player, view)
		local org = Orgs.of(player)
		if not org then
			return
		end
		local jobs = {}
		for id, def in Heists.Jobs do
			local t = targets[id]
			table.insert(jobs, { id = id, n = def.Name, w = def.Where, o = def.Order, wait = waitFor(org, id), hit = t and t.phase ~= "shut" and not (plans[org.id] and plans[org.id].job == id) })
		end
		table.sort(jobs, function(a, b)
			return a.o < b.o
		end)
		local mine = plans[org.id]
		local roles
		if mine then
			roles = {}
			for role, who in mine.roles do
				roles[role] = who == player and "You" or who.DisplayName
			end
		end
		view.heists = { jobs = jobs, can = (Orgs.rankOf(player) or 0) >= Heists.PlanRank, plan = mine and { job = mine.job, roles = roles } }
	end)

	-- people who join or leave a crew mid-job
	task.spawn(function()
		while true do
			task.wait(2)
			for _, player in Players:GetPlayers() do
				local plan = planOf(player)
				local want = plan and plan.job or nil
				if player:GetAttribute("Heist") ~= want then
					player:SetAttribute("Heist", want)
				end
			end
			for _, p in plans do
				for role, who in p.roles do
					if not who.Parent or Orgs.of(who) ~= p.org then
						p.roles[role] = nil
					end
				end
			end
		end
	end)
end

function Server.cleanup(player)
	for _, p in plans do
		for role, who in p.roles do
			if who == player then
				p.roles[role] = nil
			end
		end
	end
end

return Server
