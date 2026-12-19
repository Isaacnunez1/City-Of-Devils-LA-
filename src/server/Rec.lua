--[[
	Rec: yard time for the inmates (County.Rec is the data, places from JailBuilder J.yardSouth).
	Server.Jail hands each one over with Jail.rec(one) whenever the yard's open and they have nothing on:
	- working out on the iron pile or the open floor (WorkSpot, through Server.Muscle), sets with rests,
	- a pick-up game on the south court (Rim2): somebody brings it up, passes, shoots, somebody rebounds,
	- standing around their group's table (Hang) talking: whole conversations, one line after another.
	Once in a while somebody walks across the yard with a blade for somebody in another group. Their
	people jump in (Trouble.riot), the towers open up, and it's a lockdown. The one who got stuck is
	on his back in the infirmary for a while.
	Anything else can take them at any moment (one.borrowed): then this lets go and doesn't touch them.
	Test hooks: Rec.hit(a, b), Rec.state().
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local County = require(ReplicatedStorage.Shared.County)
local Inventory = require(script.Parent.Inventory)
local Jail = require(script.Parent.Jail)
local Muscle = require(script.Parent.Muscle)
local Remotes = require(script.Parent.Remotes)
local Trouble = require(script.Parent.Trouble)
local Yard = require(script.Parent.Yard)

local R = County.Rec
local G = County.Inside.Groups

local Rec = {}

local rng = Random.new()
local work, hang = {}, {} -- spots: work[n] = part, hang[group] = { part, ... }
local taken = {} -- [spot] = one
local standing = {} -- [group] = { one, ... } around their table right now
local team = {} -- who's on the court
local rim, ball, floor
local doing = {} -- [name] = what, for tests
local last = "" -- the last hit, for tests

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function groupOf(key)
	for gk, g in G do
		if g.Boss == key or table.find(g.Members, key) then
			return gk
		end
	end
	return nil
end

local function over(one)
	return Jail.now() ~= "Yard" or one.borrowed or not one.person:alive()
end

local function busy(one) -- somebody's talking to them
	return one.until_ and os.clock() < one.until_
end

local function watched(position, range)
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - position).Magnitude < range then
			return true
		end
	end
	return false
end

-- Sets on the iron pile ---------------------------------------------------------------------------------
local function lift(one)
	local free = {}
	for _, spot in work do
		if not taken[spot] and Muscle.free(spot) then
			table.insert(free, spot)
		end
	end
	if #free < 6 then -- (always something left for you)
		return false
	end
	local spot = pick(free)
	taken[spot] = one
	doing[one.who.Name] = spot:GetAttribute("Kind")
	local person = one.person
	person:go(spot.Position, 5.4)
	for _ = 1, rng:NextInteger(R.Sets[1], R.Sets[2]) do
		if over(one) or (person.root.Position - spot.Position).Magnitude > 6 then
			break
		end
		Muscle.person(person, spot, rng:NextInteger(R.Reps[1], R.Reps[2]), function()
			return over(one) or busy(one)
		end)
		if over(one) then
			break
		end
		if rng:NextNumber() < 0.4 and watched(spot.Position, 60) then
			person:say(pick(R.Grunt))
		end
		person.model:SetAttribute("Act", "Arms")
		local rest = os.clock() + rng:NextNumber(R.Rest[1], R.Rest[2])
		while (os.clock() < rest or busy(one)) and not over(one) do
			task.wait(0.3)
		end
		if not one.borrowed then
			person.model:SetAttribute("Act", nil)
		end
	end
	taken[spot] = nil
	return true
end

-- Around the table ----------------------------------------------------------------------------------------
local function hangOut(one)
	local gk = groupOf(one.who.Key)
	local list = gk and hang[gk]
	if not list then -- nobody's: next to somebody else's table, listening
		return false
	end
	local spot
	for _, part in list do
		if not taken[part] then
			spot = part
			break
		end
	end
	if not spot then
		return false
	end
	taken[spot] = one
	doing[one.who.Name] = "Hang"
	local person = one.person
	local there = person:go(spot.Position, 5.4)
	if there and not over(one) then
		person:face(spot.Position + spot.CFrame.LookVector * 5)
		table.insert(standing[gk], one)
		person.model:SetAttribute("Act", rng:NextNumber() < 0.5 and "Arms" or nil)
		local stay = os.clock() + rng:NextNumber(R.Stay[1], R.Stay[2])
		while (os.clock() < stay or busy(one)) and not over(one) do
			task.wait(0.5)
		end
		local i = table.find(standing[gk], one)
		if i then
			table.remove(standing[gk], i)
		end
		if not one.borrowed then
			person.model:SetAttribute("Act", nil)
		end
	end
	taken[spot] = nil
	return there
end

local function converse(gk)
	local here = standing[gk]
	while true do
		task.wait(rng:NextNumber(R.Quiet[1], R.Quiet[2]))
		if #here >= 2 and Jail.now() == "Yard" and watched(hang[gk][1].Position, 75) then
			local talk = pick(R.Talk)
			local first = rng:NextInteger(1, #here)
			for i, line in talk do
				local one = here[(first + i - 2) % math.max(#here, 1) + 1]
				if not one or over(one) or busy(one) then
					break
				end
				for _, other in here do
					if other ~= one and not over(other) and not busy(other) then
						other.person:face(one.person.root.Position)
					end
				end
				one.person.model:SetAttribute("Act", "Talk")
				one.person:say(line)
				task.wait(1.4 + #line * 0.045)
				if not one.borrowed and one.person:alive() then
					one.person.model:SetAttribute("Act", "Arms")
				end
			end
		end
	end
end

-- Pick-up game ----------------------------------------------------------------------------------------------
local function drop() -- out of whoever's hands
	local weld = ball:FindFirstChild("Hold")
	if weld then
		weld:Destroy()
	end
	ball.Anchored = true
end

local function handle(one)
	drop()
	ball.CFrame = one.person.root.CFrame * CFrame.new(0, 0.1, -1.3)
	local weld = Instance.new("WeldConstraint")
	weld.Name, weld.Part0, weld.Part1 = "Hold", one.person.root, ball
	weld.Parent = ball
	ball.Anchored = false
	one.person.model:SetAttribute("Act", "Ball")
end

local function court(angle, far) -- a place on the court, from the rim
	return Vector3.new(rim.X + math.sin(angle) * far, 0, rim.Z - math.cos(angle) * far)
end

local function inGame(one)
	return table.find(team, one) and not over(one) and not busy(one)
end

local function possession()
	local up = team[rng:NextInteger(1, #team)]
	if not inGame(up) then
		return
	end
	up.person:go(Vector3.new(ball.Position.X, 0, ball.Position.Z), 9)
	if not inGame(up) then
		return
	end
	handle(up)
	local angle = rng:NextNumber(-1.1, 1.1)
	for _, other in team do -- everybody finds a spot; somebody guards him
		if other ~= up then
			local a = angle + rng:NextNumber(0.5, 1.5) * (rng:NextNumber() < 0.5 and 1 or -1)
			task.spawn(function()
				if inGame(other) then
					other.person:go(court(math.clamp(a, -1.4, 1.4), rng:NextNumber(6, 15)), 8)
					if inGame(other) then
						other.person:face(up.person.root.Position)
					end
				end
			end)
		end
	end
	up.person:go(court(angle, rng:NextNumber(7, 16)), 8)
	if not inGame(up) then
		return drop()
	end
	if #team >= 3 and rng:NextNumber() < 0.5 then -- the pass
		local to = team[rng:NextInteger(1, #team)]
		if to ~= up and inGame(to) then
			up.person:face(to.person.root.Position)
			task.wait(0.35)
			drop()
			up.person.model:SetAttribute("Act", nil)
			Yard.arc(ball, ball.Position, (to.person.root.CFrame * CFrame.new(0, 0.1, -1.3)).Position, 0.45, 0.6)
			if not inGame(to) then
				return Yard.arc(ball, ball.Position, Vector3.new(ball.Position.X, floor, ball.Position.Z), 0.3, 0.2)
			end
			handle(to)
			up = to
			task.wait(0.5)
		end
	end
	local person = up.person
	person:face(rim)
	task.wait(0.45)
	if not inGame(up) then
		return drop()
	end
	drop()
	person.model:SetAttribute("Act", "Shoot")
	local far = ((person.root.Position - rim) * Vector3.new(1, 0, 1)).Magnitude
	local made = rng:NextNumber() < math.clamp(0.75 - far * 0.025, 0.2, 0.7)
	Yard.arc(ball, (person.root.CFrame * CFrame.new(0.2, 2.6, -0.8)).Position, rim + (made and Vector3.new(0, 0.4, 0) or Vector3.new(rng:NextNumber(-0.8, 0.8), 0.3, rng:NextNumber(-0.8, 0.8))), 0.55 + far * 0.022, 2.2 + far * 0.12)
	if not up.borrowed and person:alive() then
		person.model:SetAttribute("Act", nil)
	end
	local under = Vector3.new(rim.X, floor, rim.Z)
	if made then
		Yard.arc(ball, ball.Position, under, 0.45, 0)
	else
		Remotes.WorldSound:FireAllClients("HitMetal", rim)
	end
	local a = rng:NextNumber(-1.2, 1.2)
	local to = court(a, made and rng:NextNumber(2, 4) or rng:NextNumber(5, 10))
	Yard.arc(ball, ball.Position, Vector3.new(to.X, floor, to.Z), made and 0.35 or 0.7, made and 0.4 or 1.5)
	Remotes.WorldSound:FireAllClients("Land", ball.Position)
	local voice = team[rng:NextInteger(1, math.max(#team, 1))]
	if voice and inGame(voice) and watched(rim, 70) and rng:NextNumber() < 0.7 then
		voice.person:say(pick(made and R.Made or R.Missed))
	end
end

local function play(one)
	if not rim or #team >= R.Team then
		return false
	end
	table.insert(team, one)
	doing[one.who.Name] = "Ball"
	one.person:go(court(rng:NextNumber(-1, 1), rng:NextNumber(8, 14)), 6)
	local stay = os.clock() + rng:NextNumber(R.Game[1], R.Game[2])
	while os.clock() < stay and not over(one) do
		task.wait(0.5)
	end
	local i = table.find(team, one)
	if i then
		table.remove(team, i)
	end
	if not one.borrowed and one.person:alive() then
		one.person.trip += 1
		one.person.model:SetAttribute("Act", nil)
	end
	return true
end

-- A hit -----------------------------------------------------------------------------------------------------
function Rec.hit(a, b)
	if Trouble.busy() or Jail.now() ~= "Yard" then
		return false
	end
	if not a then
		local keys = {}
		for gk in G do
			table.insert(keys, gk)
		end
		a = table.remove(keys, rng:NextInteger(1, #keys))
		b = pick(keys)
	end
	local from, to
	for _, one in Jail.crowd do
		if Trouble.free(one) then
			local gk = groupOf(one.who.Key)
			if gk == a and G[a].Boss ~= one.who.Key then
				from = from or one
			elseif gk == b and (not to or rng:NextNumber() < 0.5) then
				to = one
			end
		end
	end
	if not from or not to then
		return false
	end
	last = from.who.Name .. " on " .. to.who.Name
	Trouble.hold(from)
	local person, victim = from.person, to.person
	local started = os.clock()
	while person:alive() and victim:alive() and (person.root.Position - victim.root.Position).Magnitude > 5 and os.clock() - started < 25 do -- nobody's looking at him
		person:go(victim.root.Position + (person.root.Position - victim.root.Position).Unit * 2.4, 6.5)
		task.wait(0.1)
	end
	if not person:alive() or not victim:alive() or to.borrowed or (person.root.Position - victim.root.Position).Magnitude > 6 then
		Trouble.release(from)
		return false
	end
	return Rec.stab(from, to, a, b)
end

-- One of them, right next to the other, with a blade. It ends in a riot, and he ends up in the infirmary.
function Rec.stab(from, to, a, b)
	local person, victim = from.person, to.person
	local blade = Inventory.prop("Shank")
	Trouble.hold(from)
	Trouble.hold(to)
	blade.Parent = person.model
	person:face(victim.root.Position)
	person:say(pick(R.Stab):format(G[a].Name))
	victim:hold(true)
	for _ = 1, 3 do
		local way = (person.root.Position - victim.root.Position).Unit
		Remotes.ShotFx:FireAllClients(person.model, "Shank", { { P = victim.root.Position + way * 0.6, N = way, F = true } })
		victim.model:SetAttribute("FlinchWay", person.root.Position)
		victim.model:SetAttribute("Flinch", (victim.model:GetAttribute("Flinch") or 0) + 1)
		task.wait(0.55)
	end
	-- he goes down where he stood
	local stand = victim.root.CFrame
	victim:hold(false)
	victim:lie(CFrame.fromMatrix(victim:feet() + Vector3.yAxis * 0.6, stand.RightVector, -stand.LookVector), stand) -- on his back
	victim.model:SetAttribute("Act", "Sleep")
	task.delay(1.2, function()
		blade:Destroy()
		Trouble.release(from)
	end)
	task.wait(0.6)
	task.spawn(Trouble.riot, a, b)
	task.delay(R.Down, function() -- carried off while everybody's being locked in
		local beds = Jail.spotsOf("SickBed")
		local bed = beds[#beds]
		if bed and victim:alive() then
			victim.standAt = bed * CFrame.new(0, 3.2, -1.5)
			local foot = bed.LookVector
			victim:lie(CFrame.fromMatrix((bed * CFrame.new(0, R.Bed, 3)).Position, foot:Cross(Vector3.yAxis), -foot), victim.standAt)
		end
		task.wait(R.Healing)
		if victim:alive() then
			victim.model:SetAttribute("Act", nil)
			victim:stand()
		end
		Jail.giveBack(to)
	end)
	return true
end

-- ---------------------------------------------------------------------------------------------------------------
function Rec.run(one) -- false: nothing for them here, let the schedule find them a place to stand
	local roll = rng:NextNumber()
	if #team < R.Team and roll < 0.3 then
		return play(one)
	elseif roll < 0.6 then
		return lift(one)
	elseif roll < 0.93 then
		return hangOut(one) or lift(one)
	end
	return false
end

function Rec.state()
	local n = {}
	for gk, list in standing do
		table.insert(n, gk .. "=" .. #list)
	end
	local list = {}
	for name, what in doing do
		table.insert(list, name .. ":" .. what)
	end
	return "team " .. #team .. " | " .. table.concat(n, " ") .. " | " .. table.concat(list, ", ") .. " | hit " .. last
end

function Rec.init()
	local jail = workspace.City:FindFirstChild("Jail")
	for gk in G do
		hang[gk], standing[gk] = {}, {}
	end
	for _, part in jail and jail:GetDescendants() or {} do
		if part:IsA("BasePart") then
			if part.Name == "WorkSpot" and part:GetAttribute("Kind") then
				table.insert(work, part)
			elseif part.Name == "Hang" and hang[part:GetAttribute("Group")] then
				table.insert(hang[part:GetAttribute("Group")], part)
			elseif part.Name == "Rim2" then
				rim = part.Position
			end
		end
	end
	if #work == 0 then
		return
	end
	if rim then
		floor = 0.6
		ball = Instance.new("Part")
		ball.Name, ball.Shape, ball.Size = "YardBall", Enum.PartType.Ball, Vector3.new(1.15, 1.15, 1.15)
		ball.Color, ball.Material = Color3.fromRGB(166, 82, 40), Enum.Material.Fabric
		ball.Anchored, ball.CanCollide, ball.CanTouch, ball.CanQuery, ball.Massless = true, false, false, false, true
		ball.Position = Vector3.new(rim.X, floor, rim.Z - 6)
		ball.Parent = jail
		task.spawn(function()
			while true do
				task.wait(0.5)
				if #team >= 2 and Jail.now() == "Yard" then
					local ok, err = pcall(possession)
					if not ok then
						warn("Yard game: " .. tostring(err))
						task.wait(3)
					end
				elseif ball:FindFirstChild("Hold") or ball.Position.Y > floor + 0.1 then
					drop()
					ball.Position = Vector3.new(ball.Position.X, floor, ball.Position.Z)
				end
			end
		end)
	end
	for gk in G do
		if #hang[gk] > 0 then
			task.spawn(converse, gk)
		end
	end
	Jail.rec = Rec.run
	local prior = Jail.onPhase
	Jail.onPhase = function(now, was)
		if prior then
			prior(now, was)
		end
		table.clear(doing)
		if now == "Yard" and rng:NextNumber() < R.HitOdds then
			task.delay(rng:NextNumber(R.HitAfter[1], R.HitAfter[2]), function()
				for _, player in Players:GetPlayers() do
					if Jail.inside(player) then
						Rec.hit()
						return
					end
				end
			end)
		end
	end
end

return Rec
