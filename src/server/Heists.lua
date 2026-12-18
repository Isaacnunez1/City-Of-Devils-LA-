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
The port container (Kind = "Box", model tagged HeistBox): "Cut the seal" (tracker: the police
come), the doors swing, "Take a crate" gives item Crate (heavy), Nando buys them (Theft.fence).
The armored truck (Kind = "Truck"): planning it sends a cash truck out into The Flats' traffic
(Traffic.join with the Armored paint; car.armored, so nobody can pull the guard out or steal it).
	rolling -> "Set the charge" at the back, only while it stands still (a light, boxed in, a pickup):
	           the truck stays put (car.heist), the guard radios it in
	fuse     -> it blows: the back doors open, Stacks of cash inside
	cracked  -> "Grab the cash" -> empty; the truck is taken away later, no new one for Reset.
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
local Traffic = require(script.Parent.Traffic)
local Theft = require(script.Parent.Theft)
local Dialog = require(script.Parent.Dialog)
local Goods = require(ReplicatedStorage.Shared.Goods)

local Server = {}

local L = Heists.Lines
local rng = Random.new()
local shown = Instance.new("Folder")
shown.Name = "Heists"
shown.Parent = ReplicatedStorage

local plans = {} -- [org id] = { job, org, roles = { [role] = player }, at }
local targets = {} -- [job] = { job, def, model, office, door, safe, sdoor, bell, phase, by, progress, copsAt, stacks, full }

local SOUNDS = { Bell = 9113084849, Drill = 9125450626, Beep = 9113865897 }

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function near(player, position, reach)
	local root = rootOf(player)
	return root ~= nil and Use.alive(player) and (root.Position - position).Magnitude <= reach
end

-- Where the job is right now (the truck moves).
local function site(t)
	if t.truck then
		return t.car and not t.car.gone and t.car.root.Position or t.last or Vector3.zero
	end
	return t.sdoor.Position
end

local function crimeOf(t)
	return t.truck and "robbing an armored truck" or t.box and "breaking into a container" or "robbing a safe"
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
	local goal = open and hinge * CFrame.Angles(0, 1.9 * (part:GetAttribute("Way") or 1), 0) * hinge:Inverse() * shut or shut
	TweenService:Create(part, TweenInfo.new(seconds or 1.2, Enum.EasingStyle.Quad), { CFrame = goal }):Play()
	part.CanCollide = not open
end

local function cash(t, visible)
	for _, p in t.cashIn and t.cashIn:GetChildren() or {} do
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
		Remotes.Waypoint:FireClient(player, on and t and site(t) or nil, t and t.truck and "Truck" or "Job", nil, on and not (t and t.truck) or nil)
	end
end

local function endPlan(plan, line)
	if plans[plan.org.id] ~= plan then
		return
	end
	plans[plan.org.id] = nil
	brief(plan, false)
	local t = targets[plan.job]
	if t and t.truck and t.phase == "rolling" then -- nobody touched it: back to the depot
		Server.home(t)
	end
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
	local site = site(t)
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
		local cf, size = (t.shed or t.car.model):GetBoundingBox()
		local p = cf:PointToObjectSpace(root.Position)
		if not t.shed or math.abs(p.X) > size.X / 2 or math.abs(p.Z) > size.Z / 2 then -- outside the building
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
	Wanted.call(site(t))
	if not plan then
		return
	end
	for _, player in Orgs.here(plan.org) do
		if near(player, site(t), t.def.Seen) then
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
					require(script.Parent.Radio).news(def.Radio:format(def.Where))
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
	for _, p in t.cashIn:GetChildren() do
		if p.Name == "Cash" and p.Transparency == 0 then
			left += 1
			if left == 1 then
				p.Transparency = 1
			end
		end
	end
	Inventory.addCash(player, share, t.def.Name, "crime")
	Protection.crime(player, crimeOf(t), "Heist")
	if t.stacks <= 0 then
		phase(t, "empty")
		endPlan(plan, L.Done)
		if t.truck then
			Server.done(t)
		else
			task.delay(t.def.Reset, function()
				if t.phase == "empty" then
					reset(t)
				end
			end)
		end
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
		job = job, def = def, model = office, office = office, safe = model, cashIn = model, shed = shed or office,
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

-- The armored truck ------------------------------------------------------------------------
local function anybody(position, reach)
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and (root.Position - position).Magnitude < reach then
			return true
		end
	end
	return false
end

local function groundOf(car)
	return car.root.CFrame * CFrame.new(0, -car.def.Low[4], -car.def.Low[5])
end

local function piece(name, size, cf, color, material, parent, root)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, cf, color, material
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
	p.CastShadow = false
	p.CollisionGroup = "Cars"
	p.Parent = parent
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = root, p, p
	return p
end

-- The company name on its sides, the back where the crew works, and the cash inside (hidden till it blows).
local function dress(t)
	local car, def = t.car, t.def
	local c = car.def.Cargo
	local ground = groundOf(car)
	local f = Instance.new("Folder")
	f.Name = "Heist"
	f.Parent = car.model
	for _, s in { -1, 1 } do
		local plate = piece("Brand", Vector3.new(0.05, 1.5, 8.5), ground * CFrame.new(s * 4.27, (c.Floor + c.Roof) / 2 + 1.2, (c.Front + c.Back) / 2), Color3.new(), Enum.Material.SmoothPlastic, f, car.root)
		plate.Transparency = 1
		local gui = Instance.new("SurfaceGui")
		gui.Face = s > 0 and Enum.NormalId.Right or Enum.NormalId.Left
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 1
		gui.MaxDistance = 160
		local words = Instance.new("TextLabel")
		words.Size = UDim2.fromScale(1, 1)
		words.BackgroundTransparency = 1
		words.Text = def.Brand
		words.TextScaled = true
		words.FontFace = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
		words.TextColor3 = Color3.fromRGB(176, 170, 152)
		words.TextTransparency = 0.12
		words.Parent = gui
		gui.Parent = plate
	end
	local back = piece("HeistBack", Vector3.new(4, 4, 0.3), ground * CFrame.new(0, c.Floor + 2.4, c.Back + 0.9), Color3.new(), Enum.Material.SmoothPlastic, f, car.root)
	back.Transparency = 1
	t.back = back
	local load = Instance.new("Folder")
	load.Name = "Load"
	load.Parent = f
	local template = targets.Safe and targets.Safe.cashIn and targets.Safe.cashIn:FindFirstChild("Cash")
	for row = 1, 2 do
		for i, x in { -2.1, -0.7, 0.7, 2.1 } do
			local spot = ground * CFrame.new(x, c.Floor + 0.4, c.Back - 1.4 * row) * CFrame.Angles(0, (i + row) % 2 * 0.2 - 0.1, 0)
			local p
			if template then
				p = template:Clone()
				p.CFrame = spot
				p.Anchored, p.CanCollide, p.CanQuery, p.Massless = false, false, false, true
				p.Parent = load
				local weld = Instance.new("WeldConstraint")
				weld.Part0, weld.Part1, weld.Parent = car.root, p, p
			else
				p = piece("Cash", Vector3.new(1.1, 0.6, 0.8), spot, Color3.fromRGB(96, 112, 84), Enum.Material.SmoothPlastic, load, car.root)
			end
			p.Name = "Cash"
			p.Transparency = 1
		end
	end
	t.cashIn = load
	Use.on(prompt(back, t.job, "rolling", "Set the charge", "Back doors", def.Set), back, function(player)
		Server.charge(t, player)
	end)
	Use.on(prompt(back, t.job, "cracked", "Grab the cash", "Truck", def.Take), back, function(player)
		takeStack(t, player)
	end)
end

-- It goes away, once nobody's looking.
local function haul(car, d, after)
	task.spawn(function()
		task.wait(after or 0)
		while car and not car.gone and anybody(car.root.Position, 160) do
			task.wait(5)
		end
		if d then
			Traffic.forget(d)
		end
		if car and not car.gone then
			car.npc = nil
			Cars.remove(car)
		end
	end)
end

function Server.send(t, plan)
	local d
	for _ = 1, 3 do
		d = Traffic.join(false, nil, "Box", "Armored")
		if d then
			break
		end
	end
	if not d then
		return false
	end
	local car = d.car
	d.armored, d.trips = true, 1
	car.armored = true
	car.model:SetAttribute("Armored", true)
	t.d, t.car, t.by, t.out = d, car, nil, os.clock()
	t.last = car.root.Position
	dress(t)
	phase(t, "rolling")
	task.spawn(function() -- the crew's map follows it
		while t.car == car and t.phase == "rolling" do
			task.wait(3)
			if t.car ~= car or t.phase ~= "rolling" then
				return
			elseif car.gone then -- wrecked and towed: another one goes out
				t.car, t.d = nil, nil
				if plans[plan.org.id] ~= plan or not Server.send(t, plan) then
					endPlan(plan, L.Gone)
					phase(t, "shut")
				end
				return
			end
			t.last = car.root.Position
			if plans[plan.org.id] == plan then
				brief(plan, true)
			end
			if os.clock() - t.out > t.def.Out then
				endPlan(plan, L.Gone)
				return
			end
		end
	end)
	return true
end

function Server.home(t) -- nobody hit it: it finishes its rounds
	local car, d = t.car, t.d
	t.car, t.d, t.by, t.progress, t.stacks, t.pot = nil, nil, nil, 0, 0, nil
	phase(t, "shut")
	if car and not car.gone then
		local dressed = car.model:FindFirstChild("Heist")
		if dressed then
			dressed:Destroy()
		end
		haul(car, d)
	end
end

function Server.done(t) -- emptied or left: the wreck is taken away later, a new truck only after Reset
	local car = t.car
	t.car, t.d = nil, nil
	haul(car, nil, 120)
	task.delay(t.def.Reset, function()
		if t.phase == "empty" then
			t.by, t.progress, t.stacks, t.pot, t.cashIn = nil, 0, 0, nil, nil
			phase(t, "shut")
		end
	end)
end

local function blast(t, plan)
	local car = t.car
	if not car or car.gone then
		return
	end
	local at = t.back.Position
	Remotes.WorldSound:FireAllClients("Blast", at)
	local puff = Instance.new("Part")
	puff.Anchored, puff.CanCollide, puff.CanQuery, puff.CanTouch, puff.Transparency = true, false, false, false, 1
	puff.Size, puff.Position = Vector3.one, at
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(70, 68, 64), Color3.fromRGB(150, 146, 138))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 9) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(2.5, 5)
	smoke.Speed = NumberRange.new(3, 9)
	smoke.SpreadAngle = Vector2.new(70, 70)
	smoke.Acceleration = Vector3.new(0, 2.5, 0)
	smoke.Drag = 1.5
	smoke.RotSpeed = NumberRange.new(-40, 40)
	smoke.Rate = 0
	smoke.Parent = puff
	local flash = Instance.new("PointLight")
	flash.Color, flash.Range, flash.Brightness, flash.Shadows = Color3.fromRGB(255, 170, 90), 26, 9, true
	flash.Parent = puff
	puff.Parent = workspace
	smoke:Emit(45)
	TweenService:Create(flash, TweenInfo.new(0.5), { Brightness = 0 }):Play()
	task.delay(7, puff.Destroy, puff)
	for _, player in Players:GetPlayers() do -- standing right at the doors hurts
		local root = rootOf(player)
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and (root.Position - at).Magnitude < 6 then
			humanoid:TakeDamage(40 * (1 - (root.Position - at).Magnitude / 6) + 10)
		end
	end
	Cars.openBack(car, true)
	local count = inPlace(plan, t)
	t.pot = math.floor(rng:NextInteger(t.def.Pot[1], t.def.Pot[2]) * (1 + Heists.RoleBonus * count))
	t.stacks = t.def.Stacks
	cash(t, true)
	local dome = Instance.new("PointLight") -- the box's own dome light, so you see the cash at night
	dome.Color, dome.Range, dome.Brightness = Color3.fromRGB(255, 214, 160), 9, 0.7
	dome.Parent = t.cashIn:FindFirstChild("Cash")
	phase(t, "cracked")
	Orgs.news(plan.org, 1, L.Open)
	require(script.Parent.Radio).news(t.def.Radio:format(t.def.Where))
end

function Server.charge(t, player)
	local plan = onJob(player, t)
	local car = t.car
	if not plan or t.phase ~= "rolling" or not car or car.gone then
		return
	elseif Cars.speedOf(car) > 2 then
		Remotes.notify(player, "It has to be standing still.")
		return
	end
	local def = t.def
	t.by = plan.org.id
	t.last = car.root.Position
	car.heist = true -- the guard stays locked in (Server.Traffic leaves it where it is)
	if t.d then
		if t.d.driving then
			Traffic.stop(t.d)
		end
		Traffic.forget(t.d)
	end
	car.root.AssemblyLinearVelocity = Vector3.zero
	car.root.Anchored = true
	Remotes.Say:FireAllClients(car.model, L.Guards[rng:NextInteger(1, #L.Guards)])
	phase(t, "fuse")
	-- the charge on the doors, blinking faster and faster
	local c = car.def.Cargo
	local charge = piece("Charge", Vector3.new(1.1, 0.7, 0.35), groundOf(car) * CFrame.new(0.35, c.Floor + 3, c.Back + 0.62), Color3.fromRGB(44, 46, 42), Enum.Material.SmoothPlastic, car.model, car.root)
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness = Color3.fromRGB(255, 40, 30), 5, 3
	lamp.Parent = charge
	local beep = loop(charge, SOUNDS.Beep, 0.6, 90)
	beep:Play()
	Orgs.news(plan.org, 1, L.Charge)
	Protection.crime(player, crimeOf(t), nil)
	local wait = rng:NextInteger(def.Response[1], def.Response[2])
	t.copsAt = os.clock() + wait
	if plan.roles.Lookout and plan.roles.Lookout.Parent then
		Remotes.notify(plan.roles.Lookout, L.Guard:format(wait))
	end
	task.spawn(Orgs.write, plan.org, function(record)
		record.Heists = record.Heists or {}
		record.Heists[t.job] = os.time()
		return true
	end)
	task.spawn(function()
		local start = os.clock()
		while os.clock() - start < def.Fuse do
			lamp.Enabled = not lamp.Enabled
			task.wait(0.4 - 0.3 * (os.clock() - start) / def.Fuse)
		end
		charge:Destroy()
		blast(t, plan)
	end)
	task.spawn(function() -- the police, and walking away from it
		local warned, arrived, crackedAt = false, false, nil
		while t.phase == "fuse" or t.phase == "cracked" or (t.phase == "empty" and not arrived) do
			task.wait(0.5)
			local now = os.clock()
			if t.phase == "cracked" then
				crackedAt = crackedAt or now
				if now - crackedAt > 600 then
					phase(t, "empty")
					endPlan(plan, L.Off)
					Server.done(t)
				end
			end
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
	end)
end

-- The port container ------------------------------------------------------------------------
local function crates(t, shown) -- the first so many crates are there, the rest are gone
	for _, c in t.crates do
		local on = c:GetAttribute("Order") <= shown
		c.Transparency = on and 0 or 1
		c.CanCollide = on
	end
end

local function resetBox(t)
	swing(t.doorL, false, 0.1)
	swing(t.doorR, false, 0.1)
	t.sdoor.Transparency = 0
	crates(t, #t.crates)
	t.by, t.copsAt, t.stacks, t.progress = nil, nil, 0, 0
	phase(t, "shut")
end

-- After the seal's cut: the police on the tracker's say, and nobody left working it.
local function watchBox(t, plan)
	task.spawn(function()
		local warned, arrived, since = false, false, os.clock()
		while t.phase == "open" or (t.phase == "empty" and not arrived) do
			task.wait(0.5)
			local now = os.clock()
			if t.phase == "open" then
				for _, other in Orgs.here(plan.org) do
					if near(other, t.sdoor.Position, 40) then
						since = now
					end
				end
				if now - since > 600 then -- walked off and left it open
					phase(t, "empty")
					endPlan(plan, L.Off)
					task.delay(t.def.Reset, function()
						if t.phase == "empty" then
							resetBox(t)
						end
					end)
				end
			end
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
	end)
end

local function cutSeal(t, player)
	local plan = onJob(player, t)
	if not plan or t.phase ~= "shut" then
		return
	end
	local def = t.def
	t.by = plan.org.id
	t.sdoor.Transparency = 1
	Remotes.WorldSound:FireAllClients("Pry", t.sdoor.Position)
	swing(t.doorL, true, 1.6)
	swing(t.doorR, true, 1.6)
	t.stacks = math.min(def.Stacks + inPlace(plan, t), #t.crates)
	crates(t, t.stacks)
	phase(t, "open")
	Orgs.news(plan.org, 1, L.Crates:format(t.stacks))
	Protection.crime(player, crimeOf(t), nil)
	local wait = rng:NextInteger(def.Response[1], def.Response[2])
	t.copsAt = os.clock() + wait
	if plan.roles.Lookout and plan.roles.Lookout.Parent then
		Remotes.notify(plan.roles.Lookout, L.Tracker:format(wait))
	end
	task.spawn(Orgs.write, plan.org, function(record)
		record.Heists = record.Heists or {}
		record.Heists[t.job] = os.time()
		return true
	end)
	watchBox(t, plan)
end

local function takeCrate(t, player)
	local plan = onJob(player, t)
	if not plan or t.phase ~= "open" or t.stacks <= 0 then
		return
	elseif Inventory.addGoods(player, "Crate", 1) < 1 then
		Remotes.notify(player, L.Full)
		return
	end
	t.stacks -= 1
	crates(t, t.stacks)
	Protection.crime(player, crimeOf(t), "Heist")
	if t.stacks <= 0 then
		phase(t, "empty")
		endPlan(plan, L.Done)
		require(script.Parent.Radio).news(t.def.Radio:format(t.def.Where))
		task.delay(t.def.Reset, function()
			if t.phase == "empty" then
				resetBox(t)
			end
		end)
	end
end

local function setupBox(model)
	local job = model:GetAttribute("Job")
	local def = Heists.Jobs[job]
	if not def or targets[job] then
		return
	end
	local t = {
		job = job, def = def, model = model, box = true, shed = model.Parent:FindFirstChild("HoldPen"),
		doorL = model:FindFirstChild("DoorL"), doorR = model:FindFirstChild("DoorR"), sdoor = model:FindFirstChild("Seal"),
		crates = {}, progress = 0, stacks = 0,
	}
	for _, c in model:GetChildren() do
		if c.Name == "Crate" then
			table.insert(t.crates, c)
		end
	end
	if not (t.doorL and t.doorR and t.sdoor) then
		warn("Heists: " .. job .. " is missing its doors or seal")
		return
	end
	targets[job] = t
	resetBox(t)
	Use.on(prompt(t.sdoor, job, "shut", "Cut the seal", "Container", def.Lock), t.sdoor, function(player)
		cutSeal(t, player)
	end)
	Use.on(prompt(t.sdoor, job, "open", "Take a crate", "Container", def.Take), t.sdoor, function(player)
		takeCrate(t, player)
	end)
end

-- Nando buys the crates (Server.Theft asks before anything else when you talk to him).
local function fence(player, torso)
	local have = Goods.count(Inventory.goods(player), "Crate")
	local def = Heists.Jobs.Box
	if have <= 0 or not def then
		return false
	end
	local price = def.Fence
	Dialog.open(player, torso, "Nando", L.Fence[rng:NextInteger(1, #L.Fence)]:format(price), {
		{ "crates", ("Sell %d crate%s. $%d"):format(have, have == 1 and "" or "s", have * price) },
		{ "leave", "Not now" },
	}, function(key)
		if key ~= "crates" then
			return
		end
		local n = Inventory.takeGoods(player, "Crate", have)
		if n > 0 then
			Inventory.addCash(player, n * price, "Nando: crates", "crime")
			Remotes.Say:FireAllClients(torso.Parent, L.Fenced)
		end
	end)
	return true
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
		return t.truck and "No truck's going out right now. Give it time." or "It's been hit already. Give it time."
	end
	local p = { job = job, org = org, roles = {}, at = os.clock() }
	if t.truck and not Server.send(t, p) then
		return "No truck's going out right now. Try again in a bit."
	end
	plans[org.id] = p
	brief(p, true)
	Orgs.news(org, 1, t.truck and L.Truck or L.Plan:format(Heists.Jobs[job].Name, Heists.Jobs[job].Where))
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
	local car = t and t.car and not t.car.gone and t.car
	return t and ("%s progress %.2f stacks %d pot %s by %s roles %s%s"):format(t.phase, t.progress, t.stacks, tostring(t.pot), tostring(t.by), table.concat(roles, ","),
		car and (" truck at %d,%d speed %.1f"):format(car.root.Position.X, car.root.Position.Z, Cars.speedOf(car)) or "")
end

function Server.park(job) -- test hook: the truck stops where it is, like at a light
	local t = targets[job]
	if t and t.d and t.d.driving then
		Traffic.stop(t.d)
		return "parked"
	end
	return "not driving"
end

function Server.init()
	for _, model in CollectionService:GetTagged("HeistSafe") do
		setupSafe(model)
	end
	CollectionService:GetInstanceAddedSignal("HeistSafe"):Connect(setupSafe)
	for _, model in CollectionService:GetTagged("HeistBox") do
		setupBox(model)
	end
	CollectionService:GetInstanceAddedSignal("HeistBox"):Connect(setupBox)
	Theft.fence = fence
	for job, def in Heists.Jobs do
		if def.Kind == "Truck" then
			targets[job] = { job = job, def = def, truck = true, progress = 0, stacks = 0 }
			phase(targets[job], "shut")
		end
	end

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
