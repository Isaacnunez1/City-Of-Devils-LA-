--[[
	Muscle: working out (Shared.Fitness is the data, Client.Workouts draws it).
	- Anywhere, a cell or the hole too: Remotes.Muscle "PushUp", "SitUp", "Burpee" (the Body page of your
	  pockets), "stop" to get up. At the jail's equipment: parts WorkSpot (Kind = Bench with N, Bar with
	  High, Curl, Floor), the old yard's Dumbbells and PullUpBar.
	- While somebody's at it: character attributes Workout (the kind), WorkAt (server time it began), and
	  for equipment WorkBench (which bench) or WorkHigh (how high the bar is). The body is held upright
	  where it stands; everything you see is the joints.
	- Muscle.person(person, spot, reps, quit) makes an NPC do a set there, and waits till it's done.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fitness = require(ReplicatedStorage.Shared.Fitness)
local Data = require(script.Parent.Data)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Use = require(script.Parent.Use)

local L = Fitness.Lines
local Muscle = {}

local active = {} -- [player] = { kind, spot, reps, back }
local tired = {} -- [player] = { much = 0..1, at }
local users = {} -- [spot part] = player or person

local function fit(player)
	local data = Data.get(player)
	if not data then
		return nil
	end
	if type(data.Fit) ~= "table" then -- (data.Lift: sets counted by the yard before this)
		data.Fit = { S = math.min((tonumber(data.Lift) or 0) * 0.5, 50), W = 0, Idle = 0, T = os.time() }
	end
	return data.Fit
end

local function show(player)
	local f = fit(player)
	if f then
		player:SetAttribute("Strength", math.floor(f.S + 0.5))
		player:SetAttribute("Lungs", math.floor(f.W + 0.5))
		player:SetAttribute("Strong", math.round(f.S * Fitness.Most.Strong) / 100)
		player:SetAttribute("Wind", math.round(f.W * Fitness.Most.Wind) / 100)
	end
end

local function weary(player)
	local t = tired[player]
	return t and math.max(t.much - (os.clock() - t.at) / Fitness.Rest, 0) or 0
end

local function bodyOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return character, root, humanoid
	end
	return nil
end

local STOPS = { "Stunned", "KnockedOut", "Downed", "Escorted", "Cuffed", "InCar", "Transfer", "Visiting", "Booked", "HandsUp", "Sleeping", "Hauling", "Dragging", "Dragged", "Flying" }
local function able(player, character)
	for _, name in STOPS do
		if player:GetAttribute(name) then
			return false
		end
	end
	return not (character:GetAttribute("Seated") or character:GetAttribute("Boarding") or character:GetAttribute("Tray") or character:GetAttribute("Ball") or character:GetAttribute("Rally"))
end

local function clear(model)
	for _, name in { "Workout", "WorkAt", "WorkBench", "WorkHigh" } do
		model:SetAttribute(name, nil)
	end
end

local function tall(character, root, humanoid)
	return character:GetAttribute("StandHeight") or humanoid.HipHeight + root.Size.Y / 2
end

-- Where the body stands for this spot: on a bench, with its head under the bar.
local function frameOf(spot, high)
	local kind = spot:GetAttribute("Kind")
	if kind == "Bench" then
		for _, bench in spot.Parent.Parent.YardSouth:GetChildren() do
			if bench.Name == "Bench" and bench:GetAttribute("N") == spot:GetAttribute("N") then
				return bench.WorldPivot * CFrame.Angles(0, math.pi, 0) * CFrame.new(0, high - 1.75, 0)
			end
		end
	end
	return spot.CFrame * CFrame.new(0, high, 0)
end

local function begin(model, kind, spot)
	model:SetAttribute("Act", nil)
	model:SetAttribute("Fists", nil)
	model:SetAttribute("WorkBench", spot and spot:GetAttribute("N") or nil)
	model:SetAttribute("WorkHigh", spot and spot:GetAttribute("High") or nil)
	model:SetAttribute("WorkAt", workspace:GetServerTimeNow() + 0.6) -- (getting into it)
	model:SetAttribute("Workout", kind)
end

local function stop(player)
	local a = active[player]
	if not a then
		return
	end
	active[player] = nil
	if a.spot and users[a.spot] == player then
		users[a.spot] = nil
	end
	local character, root = a.character, a.root
	if character.Parent then
		clear(character)
		if root.Parent then
			if a.back and not player:GetAttribute("Escorted") then
				Security.allowTeleport(player, 2)
				root.CFrame = a.back
			end
			if not player:GetAttribute("Escorted") then
				root.Anchored = false
			end
		end
	end
	if a.reps > 0 and player.Parent then
		Remotes.notify(player, L.Set:format(a.reps, Fitness.Kinds[a.kind].Name:lower()))
	end
end
Muscle.stop = stop

local function rep(player, a)
	local f, kind = fit(player), Fitness.Kinds[a.kind]
	a.reps += 1
	if not f then
		return
	end
	local before = f.S
	f.S = math.min(f.S + kind.S * (1 - f.S / 104), 100)
	f.W = math.min(f.W + kind.W * (1 - f.W / 104), 100)
	f.Idle = 0
	for level, line in Fitness.Levels do
		if before < level and f.S >= level - 0.05 and f.S > before then
			if f.S < level then
				f.S = level
			end
			Remotes.notify(player, line)
		end
	end
	show(player)
	local most = kind.Reps[1] + kind.Reps[2] * f.S / 100
	tired[player] = { much = weary(player) + 1 / most + kind.Seconds / Fitness.Rest, at = os.clock() }
end

-- Clear ground along the way the body will lie, turning a quarter if it has to.
local function room(character, root)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	local _, yaw = root.CFrame:ToOrientation()
	for _, turn in { 0, math.pi / 2, -math.pi / 2, math.pi / 4, -math.pi / 4, math.pi } do
		local cf = CFrame.new(root.Position) * CFrame.Angles(0, yaw + turn, 0)
		local ok = true
		for _, way in { -3, 2.8 } do
			local hit = workspace:Spherecast(cf.Position - Vector3.yAxis * 1.6, 0.5, cf.LookVector * -way, params)
			if hit and hit.Instance.CanCollide then
				ok = false
			end
		end
		if ok then
			return cf
		end
	end
	return nil
end

function Muscle.start(player, kind, spot)
	local character, root, humanoid = bodyOf(player)
	local def = Fitness.Kinds[kind]
	if not character or not def or active[player] then
		return
	end
	if not able(player, character) or humanoid.Sit or humanoid.FloorMaterial == Enum.Material.Air or root.Anchored then
		Remotes.notify(player, L.Busy)
		return
	end
	if weary(player) > 0.75 then
		Remotes.notify(player, L.Tired)
		return
	end
	if spot and users[spot] then
		Remotes.notify(player, L.Taken)
		return
	end
	local cf, back
	if spot then
		local high = tall(character, root, humanoid)
		cf = frameOf(spot, high)
		back = kind == "Bench" and spot.CFrame * CFrame.new(0, high + 0.1, 0) or nil
	else
		cf = room(character, root)
		if not cf then
			Remotes.notify(player, L.Room)
			return
		end
	end
	humanoid:UnequipTools()
	local a = { kind = kind, spot = spot, reps = 0, back = back, character = character, root = root, health = humanoid.Health }
	active[player] = a
	if spot then
		users[spot] = player
	end
	Security.allowTeleport(player, 2)
	root.Anchored = true
	root.CFrame = cf
	begin(character, kind, spot)
	Remotes.notify(player, L.How)
	task.spawn(function()
		local started = character:GetAttribute("WorkAt")
		while active[player] == a do
			task.wait(0.1)
			if active[player] ~= a then
				return
			end
			if not character.Parent or humanoid.Health <= 0 or humanoid.Health < a.health - 1 or not able(player, character) or character:GetAttribute("Workout") ~= kind then
				break
			end
			a.health = humanoid.Health
			local done = math.floor((workspace:GetServerTimeNow() - started) / def.Seconds)
			if done > a.reps then
				rep(player, a)
				if weary(player) >= 1 then
					Remotes.notify(player, L.Tired)
					break
				end
			end
		end
		if active[player] == a then
			stop(player)
		end
	end)
end

-- An NPC does a set. quit() = time to get up early. True if they finished it.
-- No spot: right where they stand.
function Muscle.person(person, spot, reps, quit)
	local kind = spot and spot:GetAttribute("Kind") or "Floor"
	if kind == "Floor" then
		kind = math.random() < 0.5 and "PushUp" or math.random() < 0.6 and "Burpee" or "SitUp"
	end
	if spot and users[spot] or not person:alive() then
		return false
	end
	if spot then
		users[spot] = person
		local high = person.model:GetAttribute("StandHeight") or 3.2
		person:lie(frameOf(spot, high), spot.CFrame * CFrame.new(0, high, 0))
	else
		person:lie(person.root.CFrame)
	end
	person.model:SetAttribute("Lying", nil)
	begin(person.model, kind, spot)
	local till = os.clock() + 0.6 + reps * Fitness.Kinds[kind].Seconds
	local trip = person.trip
	while os.clock() < till and person:alive() and person.sitting and person.trip == trip and not quit() do
		task.wait(0.2)
	end
	if spot and users[spot] == person then
		users[spot] = nil
	end
	if person.model.Parent then
		clear(person.model)
		if person:alive() and person.sitting and person.trip == trip then
			task.wait(0.35)
			person:stand()
		end
	end
	return os.clock() >= till
end
function Muscle.free(spot)
	return users[spot] == nil
end

function Muscle.setup(player)
	local f = fit(player)
	if f then -- days away
		local days = (os.time() - (f.T or os.time())) / 86400
		if days > 1 then
			local gone = math.min((days - 1) * Fitness.Fade.Day, Fitness.Fade.MostAway)
			f.S, f.W = math.max(f.S - gone, 0), math.max(f.W - gone, 0)
		end
		f.T = os.time()
	end
	show(player)
end

local function place(part, kind, verb)
	local at = part
	if part.Name ~= "WorkSpot" then -- the old yard's: a spot of its own in front of it
		at = Instance.new("Part")
		at.Name = "WorkSpot"
		at.Size, at.Transparency, at.Anchored = Vector3.new(1, 0.2, 1), 1, true
		at.CanCollide, at.CanQuery, at.CanTouch = false, false, false
		local ground = 0
		local stand = part.CFrame * CFrame.new(kind == "Bar" and 0 or 1.6, 0, 0)
		local spot = Vector3.new(stand.X, ground, stand.Z)
		at.CFrame = CFrame.lookAt(spot, spot + part.CFrame.RightVector * Vector3.new(1, 0, 1))
		at:SetAttribute("Kind", kind)
		at:SetAttribute("High", kind == "Bar" and part.Position.Y - ground or nil)
		at.Parent = part.Parent
	end
	local hold = Instance.new("Attachment") -- (a prompt at your feet never shows)
	hold.Position = Vector3.new(0, kind == "Bar" and 4 or 2.4, 0)
	hold.Parent = at
	local prompt = Use.prompt(at, verb, "", 0)
	prompt.MaxActivationDistance = 5
	prompt.Parent = hold
	Use.on(prompt, at, function(player)
		Muscle.start(player, kind == "Floor" and "PushUp" or kind, at)
	end)
end

function Muscle.state(player) -- test hook
	local f, a = fit(player), active[player]
	return { S = f and f.S, W = f and f.W, Idle = f and f.Idle, doing = a and a.kind, reps = a and a.reps, tired = weary(player) }
end
function Muscle.set(player, s, w, idle) -- test hook
	local f = fit(player)
	f.S, f.W, f.Idle = s or f.S, w or f.W, idle or f.Idle
	show(player)
end

function Muscle.init()
	local jail = workspace.City:FindFirstChild("Jail")
	local verbs = { Bench = "Bench press", Bar = "Pull-ups", Curl = "Curls", Floor = "Push-ups" }
	for _, part in jail and jail:GetDescendants() or {} do
		if part:IsA("BasePart") then
			if part.Name == "WorkSpot" then
				place(part, part:GetAttribute("Kind"), verbs[part:GetAttribute("Kind")])
			elseif part.Name == "Dumbbells" then
				place(part, "Curl", verbs.Curl)
			elseif part.Name == "PullUpBar" then
				place(part, "Bar", verbs.Bar)
			end
		end
	end
	Security.on(Remotes.Muscle, { rate = 3, burst = 5, types = { "string" } }, function(player, what)
		if what == "stop" then
			stop(player)
		elseif table.find(Fitness.Anywhere, what) then
			Muscle.start(player, what)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		stop(player)
		tired[player] = nil
	end)
	task.spawn(function() -- it goes if you don't keep it up
		while true do
			task.wait(10)
			for _, player in Players:GetPlayers() do
				local f = fit(player)
				if f then
					f.T = os.time()
					f.Idle = (f.Idle or 0) + 10
					if f.Idle >= Fitness.Fade.After + Fitness.Fade.Every then
						f.Idle -= Fitness.Fade.Every
						f.S, f.W = math.max(f.S - 1, 0), math.max(f.W - 1, 0)
						show(player)
					end
				end
			end
		end
	end)
end

return Muscle
