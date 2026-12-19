--[[
	People: the bodies of everybody on the street who isn't a player. They walk,
	sit, talk, and run for it when somebody starts shooting. Residents decides who
	lives here and what they do all day; Corner, Orders and lookouts use people
	from here too.
]]

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local Looks = require(script.Parent.Looks)

local People = {}

local ANIMATIONS = { Idle = 2510197257, Walk = 2510202577, Run = 2510198475, Sit = 2506281703, Wave = 507770239 }
local FACES = 9 -- strangers made when the server starts, for buyers and lookouts

local folder = Instance.new("Folder")
folder.Name = "People"
folder.Parent = workspace

local templates = {}
local everyone = {} -- [model] = person
local rng = Random.new()

-- They bump into you, but not into each other (or a line would jam).
PhysicsService:RegisterCollisionGroup("People")
PhysicsService:CollisionGroupSetCollidable("People", "People", false)

-- Every sidewalk corner in the neighborhood.
local CORNERS = {}
for ix = Hoods.WEST, 1 do
	for iz = Hoods.NORTH, 2 do -- row 2's south corners are on Frontera St, for the people on Fence Row
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				table.insert(CORNERS, Vector3.new(ix * 140 + sx * 46.5, 0.6, iz * 140 + sz * 46.5))
			end
		end
	end
end
for iz = Hoods.NORTH, 1 do -- the deep blocks by the freeway: one more in the middle, so nobody walks too far without turning
	for _, x in { Hoods.DEEP.Column * 140 - 46.5, 304, Hoods.DEEP.East } do
		for _, sz in { -1, 1 } do
			table.insert(CORNERS, Vector3.new(x, 0.6, iz * 140 + sz * 46.5))
		end
	end
end

People.corners = CORNERS

local killHooks = {}
function People.onKill(fn) -- fn(player, position, person)
	table.insert(killHooks, fn)
end

People.places = function() end -- shops fill this in
People.onStroller = function() end -- runs for everybody who's just walking around

local Person = {}
Person.__index = Person

local function play(self, name)
	if self.playing == name then
		return
	end
	self.playing = name
	for key, track in self.tracks do
		if key == "Sit" or key == "Wave" then
			continue
		elseif key == name then
			track:Play(0.25)
		elseif track.IsPlaying then
			track:Stop(0.25)
		end
	end
end

-- Makes somebody. who = a seed, so the same customer always looks the same, or a model to copy.
-- calm = "him" or "her" if they run a shop, so no masks. Yields a moment.
function People.make(position, who, calm)
	local model
	if typeof(who) == "Instance" then
		model = who:Clone()
	elseif who then
		model = Looks.npc(nil, who, calm)
	else
		while #templates == 0 do
			task.wait(0.5)
		end
		model = templates[rng:NextInteger(1, #templates)]:Clone()
	end
	model.Name = "Person"
	local humanoid, root = model:FindFirstChildOfClass("Humanoid"), model.HumanoidRootPart
	humanoid.BreakJointsOnDeath = false
	humanoid.WalkSpeed = 7
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false) -- a curb never lays them out
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = "People"
		end
	end
	model:PivotTo(CFrame.new(position + Vector3.new(0, (model:GetAttribute("StandHeight") or 3) + 0.1, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
	model.Parent = folder
	root:SetNetworkOwner(nil)
	CollectionService:AddTag(model, "Person")

	local self = setmetatable({ model = model, humanoid = humanoid, root = root, tracks = {}, trip = 0, pace = rng:NextNumber(6.2, 8) }, Person)
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
	for name, id in ANIMATIONS do
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. id
		local track = animator:LoadAnimation(animation)
		track.Looped = name ~= "Wave"
		track.Priority = Enum.AnimationPriority[(name == "Wave" or name == "Sit") and "Action" or name == "Idle" and "Idle" or "Movement"]
		self.tracks[name] = track
	end
	play(self, "Idle")
	humanoid.Running:Connect(function(speed)
		play(self, speed > 11 and "Run" or speed > 0.8 and "Walk" or "Idle")
		self.tracks.Walk:AdjustSpeed(math.clamp(speed / 7, 0.6, 1.5))
	end)
	humanoid.Died:Once(function()
		self:fall()
	end)
	everyone[model] = self
	return self
end

-- One of the regular faces, to make the same stranger more than once.
function People.face()
	return templates[1] and templates[rng:NextInteger(1, #templates)]
end

function Person:alive()
	return self.model.Parent ~= nil and self.humanoid.Health > 0
end

function Person:remove()
	everyone[self.model] = nil
	self.trip += 1
	self.model:Destroy()
end

-- Sits down at cf (where their hips go), and gets back up where they were standing.
function Person:sit(cf)
	self.trip += 1
	self.standAt = self.root.CFrame
	self.sitting = true
	self.root.Anchored = true
	self.root.CFrame = cf
	self.model:SetAttribute("Seated", true) -- Client.Bodies does the rest
end

-- Lies down at cf (the middle of their body: LookVector is where their face points, UpVector where their
-- head is). at = where they stand when they get up.
function Person:lie(cf, at)
	self.trip += 1
	if not self.sitting then
		self.standAt = at or self.root.CFrame
	end
	self.sitting = true
	self.root.Anchored = true
	self.root.CFrame = cf
	self.model:SetAttribute("Seated", nil)
	self.model:SetAttribute("Lying", true)
end

function Person:stand()
	if self.sitting then
		self.sitting = nil
		self.model:SetAttribute("Seated", nil)
		self.model:SetAttribute("Lying", nil)
		self.root.CFrame = self.standAt
		self.root.Anchored = false
		self.root:SetNetworkOwner(nil)
	end
end

function Person:wave()
	self.tracks.Wave:Play(0.2)
end

-- The ground under them.
function Person:feet()
	local at = self.sitting and self.standAt or self.root.CFrame
	return at.Position - Vector3.new(0, self.model:GetAttribute("StandHeight") or 3, 0)
end

-- Through a door and gone.
function Person:fade()
	self.leaving = true
	for _, piece in self.model:GetDescendants() do
		if piece:IsA("BasePart") or piece:IsA("Decal") then
			TweenService:Create(piece, TweenInfo.new(0.5), { Transparency = 1 }):Play()
		elseif piece:IsA("ProximityPrompt") then
			piece:Destroy()
		end
	end
	task.delay(0.55, self.remove, self)
end

-- Dropped: goes limp, and somebody takes them away after a while.
function Person:fall()
	self.trip += 1
	everyone[self.model] = nil
	self:stand()
	for _, track in self.tracks do
		track:Stop(0)
	end
	for _, prompt in self.model:GetDescendants() do
		if prompt:IsA("ProximityPrompt") then
			prompt:Destroy()
		end
	end
	if self.onFall then
		task.spawn(self.onFall, self.hitBy)
	end
	if self.hitBy then
		for _, fn in killHooks do
			task.spawn(fn, self.hitBy, self.root.Position, self)
		end
	end
	task.delay(45, self.model.Destroy, self.model)
end

-- Walks there around things. Returns true if they made it.
function Person:go(goal, speed)
	self:stand()
	self.trip += 1
	local trip = self.trip
	self.humanoid.WalkSpeed = People.legs(self, speed or self.pace)
	for _, leg in self.route and self.route(self.root.Position, goal) or { goal } do -- (route: Server.Jail's stairs)
		if not self:leg(leg, trip) then
			return false
		end
	end
	return true
end

function Person:leg(goal, trip)
	local path = PathfindingService:CreatePath({ AgentRadius = self.radius or 2, AgentHeight = 6, AgentCanJump = false, AgentCanClimb = false, WaypointSpacing = 10 })
	local ok = pcall(path.ComputeAsync, path, self.root.Position, goal)
	local points = ok and path.Status == Enum.PathStatus.Success and path:GetWaypoints() or { { Position = goal } }
	for i, point in points do
		if i > 1 or #points == 1 then
			local started = os.clock()
			local far = (point.Position - self.root.Position).Magnitude
			self.humanoid:MoveTo(point.Position)
			local last, lastAt, tries = self.root.Position, started, 0
			while self.trip == trip and self:alive() do
				local offset = (point.Position - self.root.Position) * Vector3.new(1, 0, 1)
				if offset.Magnitude < (i == #points and 1.6 or 2.2) then
					break
				end
				if os.clock() - lastAt > 0.7 then
					if (self.root.Position - last).Magnitude < 0.6 and tries < 5 then -- snagged on a corner: step around it
						tries += 1
						local side = offset.Unit:Cross(Vector3.yAxis) * (tries % 2 == 0 and 1 or -1) * (2 + tries * 0.4)
						self.humanoid:MoveTo(self.root.Position + side)
						task.wait(0.4)
						if self.trip ~= trip or not self:alive() then
							return false
						end
						started += 1.1
						self.humanoid:MoveTo(point.Position)
					end
					last, lastAt = self.root.Position, os.clock()
				end
				local spent = os.clock() - started
				if spent > far / self.humanoid.WalkSpeed * 1.6 + 2 then
					if self.trip == trip then
						return false -- stuck
					end
				elseif spent % 5 > 4.9 then
					self.humanoid:MoveTo(point.Position) -- Roblox forgets after 8 seconds
				end
				task.wait(0.1)
			end
			if self.trip ~= trip or not self:alive() then
				return false
			end
		end
	end
	return true
end

-- Knocked to the ground, and back up.
function Person:knock(seconds)
	if not self:alive() then
		return
	end
	self:stand()
	self.trip += 1
	self.humanoid.PlatformStand = true
	self.root:ApplyImpulse((-self.root.CFrame.LookVector * 18 + Vector3.yAxis * 6) * self.root.AssemblyMass)
	self.root:ApplyAngularImpulse(self.root.CFrame.RightVector * 14 * self.root.AssemblyMass)
	task.delay(seconds, function()
		if self:alive() then
			self.humanoid.PlatformStand = false
			self.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

-- Stops to talk.
function Person:hold(on)
	self.held = on
	if on then
		self.trip += 1
		self.humanoid:MoveTo(self.root.Position)
	end
end

function Person:face(position)
	if self.sitting then
		return
	end
	local from = self.root.Position
	local flat = Vector3.new(position.X, from.Y, position.Z)
	if (flat - from).Magnitude <= 0.5 then
		return
	end
	local look = CFrame.lookAt(from, flat).Rotation
	local trip = self.trip
	self.turn = (self.turn or 0) + 1
	local turn = self.turn
	task.spawn(function() -- turns around, instead of snapping
		for i = 1, 9 do
			if self.trip ~= trip or self.turn ~= turn or not self:alive() then
				return
			end
			local now = self.root.CFrame
			self.root.CFrame = CFrame.new(now.Position) * now.Rotation:Lerp(look, 1 / (10 - i))
			task.wait()
		end
	end)
end

function Person:say(text)
	if self:alive() then
		Remotes.Say:FireAllClients(self.model, text)
	end
end

-- Open ground around a place with no corners of its own (the Belt, the port, the desert): somewhere a
-- body fits, about as high as the place, as far from every player as it can get. nil if there's none.
local OPEN = RaycastParams.new()
OPEN.FilterType = Enum.RaycastFilterType.Exclude
local ROOM = OverlapParams.new()
ROOM.FilterType = Enum.RaycastFilterType.Exclude
local function openGround(near, least, most)
	local skip = { folder }
	for _, player in Players:GetPlayers() do
		table.insert(skip, player.Character)
	end
	local cars = workspace:FindFirstChild("Cars")
	if cars then
		table.insert(skip, cars)
	end
	OPEN.FilterDescendantsInstances, ROOM.FilterDescendantsInstances = skip, skip
	local best, bestScore
	for _ = 1, 28 do
		local angle, away = rng:NextNumber(0, math.pi * 2), rng:NextNumber(least, math.min(most, least + 140))
		local top = Vector3.new(near.X + math.cos(angle) * away, near.Y + 40, near.Z + math.sin(angle) * away)
		local hit = workspace:Raycast(top, Vector3.new(0, -90, 0), OPEN)
		if hit and hit.Normal.Y > 0.8 and math.abs(hit.Position.Y - near.Y) < 9 and #workspace:GetPartBoundsInBox(CFrame.new(hit.Position + Vector3.new(0, 3.2, 0)), Vector3.new(2.6, 5, 2.6), ROOM) == 0 then
			local score = rng:NextNumber(0, 30)
			for _, player in Players:GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root then
					score += math.min((root.Position - hit.Position).Magnitude, 160)
				end
			end
			if not bestScore or score > bestScore then
				best, bestScore = hit.Position, score
			end
		end
	end
	return best
end

-- A corner nobody can watch them appear on.
function People.hiddenCorner(near, least, most, list) -- list = other corners (Server.Strollers)
	list = list or CORNERS
	local best, bestScore
	for _, corner in list do
		local away = (corner - near).Magnitude
		if away >= least and away <= most then
			local score = rng:NextNumber(0, 60)
			for _, player in Players:GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root then
					score += math.min((root.Position - corner).Magnitude, 120)
				end
			end
			if not bestScore or score > bestScore then
				best, bestScore = corner, score
			end
		end
	end
	if best then
		return best
	end
	-- no corner near enough (somewhere outside the streets these corners are on): open ground right there,
	-- or else the closest corner. Never a random one across the map: they'd walk a thousand studs.
	local open = openGround(near, least, most)
	if open then
		return open
	end
	local closest, how
	for _, corner in list do
		local away = (corner - near).Magnitude
		if not how or away < how then
			closest, how = corner, away
		end
	end
	return closest or near
end

-- Walks off somewhere and is gone.
function Person:leave(speed)
	if self.leaving then
		return
	end
	self.leaving = true
	task.spawn(function()
		self:go(People.hiddenCorner(self.root.Position, 70, 220, self.corners), speed)
		if self:alive() then
			self:remove()
		end
	end)
end

function People.each() -- [model] = person
	return everyone
end

-- Runs the other way and is gone.
function Person:flee(position)
	if self.leaving then
		return
	end
	if self.onScare then
		self.onScare()
	end
	local offset = (self.root.Position - position) * Vector3.new(1, 0, 1)
	local away
	local corners = self.corners or CORNERS -- people in other districts run to their own corners
	for _, corner in corners do -- the corner most directly away from the noise
		local way = corner - self.root.Position
		if way.Magnitude > 60 and way.Magnitude < 190 then
			local score = offset.Magnitude > 0.5 and way.Unit:Dot(offset.Unit) or rng:NextNumber()
			if not away or score > away[1] then
				away = { score, corner }
			end
		end
	end
	self.leaving = true
	task.spawn(function()
		task.wait(rng:NextNumber(0.05, 0.5)) -- nobody reacts in the same instant
		self:go(away and away[2] or corners[1], rng:NextNumber(17, 20))
		if self:alive() then
			self:remove()
		end
	end)
end

local SCARED = { "Oh my God!", "They shooting!", "Nah, I'm out.", "Run!", "Get down!" }
local SHAKEN = { "Yo, watch out!", "Oh my God!", "Nah, I'm out.", "You see that?", "Somebody call somebody!" }

-- Something bad happened here: everybody close runs the other way.
local listeners = {}
function People.onDanger(fn)
	table.insert(listeners, fn)
end

-- minor = a car hit somebody, an alarm, a window: the people right there scatter, but nobody was shot at,
-- so it doesn't clear a corner or scare off buyers.
function People.danger(position, range, minor)
	if position.Y < -60 then
		return -- inside somebody's home
	end
	for _, self in everyone do
		local offset = self:alive() and (self.root.Position - position) * Vector3.new(1, 0, 1)
		if offset and offset.Magnitude < range and not self.brave and not self.leaving then
			if rng:NextNumber() < 0.35 then
				local lines = minor and SHAKEN or SCARED
				self:say(lines[rng:NextInteger(1, #lines)])
			end
			self:flee(position)
		end
	end
	if minor then
		return
	end
	for _, fn in listeners do
		task.spawn(fn, position, range)
	end
end

function People.isCop(model)
	local self = everyone[model]
	return self ~= nil and self.cop ~= nil
end

-- Combat asks: did that bullet hit one of ours?
function People.hit(model, amount, player)
	local self = everyone[model]
	if not self or self.safe then
		return false
	end
	self.hitBy = player
	if self.onHit then
		task.spawn(self.onHit, player)
	end
	self.humanoid:TakeDamage(amount)
	return true
end

-- The taser: down, and back up when it lets go.
function People.stun(model, seconds)
	local self = everyone[model]
	if not self or self.safe or self.cop then
		return nil
	end
	self.model:SetAttribute("Shock", true)
	self:knock(seconds)
	task.delay(seconds, function()
		self.model:SetAttribute("Shock", nil)
	end)
	return self
end

-- Breath: the same as a player's (Config.StaminaSeconds of running, Config.StaminaRecoverSeconds
-- to get it back, and out of it you walk until a quarter is back). Model attribute Winded.
function People.legs(self, speed) -- the speed they can really do right now
	return self.winded and math.min(speed, Config.WalkSpeed) or speed
end

local function breathe(dt)
	for model, self in everyone do
		local humanoid, root = self.humanoid, self.root
		if humanoid and root and humanoid.Health > 0 then
			local running = humanoid.WalkSpeed > Config.RunsAbove and (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude > Config.RunsAbove * 0.6
			self.breath = math.clamp((self.breath or 1) + (running and -dt / (self.lungs or Config.StaminaSeconds) or dt / Config.StaminaRecoverSeconds), 0, 1)
			if self.breath <= 0 and not self.winded then
				self.winded = true
				model:SetAttribute("Winded", true)
			elseif self.winded and self.breath > (self.catch or Config.CatchBreath) then
				self.winded = nil
				model:SetAttribute("Winded", nil)
				if self.wanted and humanoid.WalkSpeed == Config.WalkSpeed then
					humanoid.WalkSpeed = self.wanted -- back up to what they were doing
				end
				self.wanted = nil
			end
			if self.winded and humanoid.WalkSpeed > Config.WalkSpeed then
				self.wanted = humanoid.WalkSpeed
				humanoid.WalkSpeed = Config.WalkSpeed
			end
		end
	end
end

function People.init()
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= 0.2 then
			breathe(since)
			since = 0
		end
	end)
	task.spawn(function()
		for i = 1, FACES do
			local ok, model = pcall(Looks.npc, nil, i * 37, false, i)
			if ok then
				table.insert(templates, model)
			else
				warn("Could not make a person: " .. tostring(model))
			end
			task.wait(0.3)
		end
	end)
end

return People
