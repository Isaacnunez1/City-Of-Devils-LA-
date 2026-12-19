--[[
	Daily: what the people inside do with themselves when nobody's telling them where to be (County.Daily
	is the data, places from JailBuilder J.hall). Server.Jail hands each one over with Jail.daily(one) at
	the free hours: sitting or standing at their group's table (talking, playing cards, drumming on the
	steel while somebody raps), hitting the heavy sacks, table tennis, the weights, yelling into a phone,
	walking up and down, leaning on the rail upstairs. And the noise that goes with it: people shouting
	across the block at each other, whistles, laughing, coughing, steel doors, the COs' radios.
	Anything else can take them at any moment (one.borrowed): then this lets go and doesn't touch them.
	Test hook: Daily.state().
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local County = require(ReplicatedStorage.Shared.County)
local Jail = require(script.Parent.Jail)
local Muscle = require(script.Parent.Muscle)
local Remotes = require(script.Parent.Remotes)
local Trouble = require(script.Parent.Trouble)
local Yard = require(script.Parent.Yard)

local D = County.Daily

local Daily = {}

local rng = Random.new()
local hang, pace, phones, rail, work, sacks, pong = {}, {}, {}, {}, {}, {}, {} -- places
local sackOf, topOf, restOf = {}, {}, {} -- [spot] = the sack; [sack] = where it hangs from, how it hangs
local taken = {} -- [spot] = one
local here = {} -- [group] = { one, ... } at their table right now
local doing = {} -- [name] = what, for tests
local ball

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function over(one, seen)
	return Jail.now() ~= seen or one.borrowed or not one.person:alive()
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

local function noise(kind, position)
	Remotes.WorldSound:FireAllClients(kind, position)
end

local function act(one, what)
	if not one.borrowed and one.person:alive() then
		one.person.model:SetAttribute("Act", what)
	end
end

local function free(list)
	local open = {}
	for _, spot in list do
		if not taken[spot] then
			table.insert(open, spot)
		end
	end
	return #open > 0 and pick(open) or nil
end

-- Walks them to a spot that's theirs till they leave it. body(spot, phase) does the rest.
local function at(one, spot, name, body)
	if not spot then
		return false
	end
	taken[spot] = one
	doing[one.who.Name] = name
	local seen = Jail.now()
	one.person:go(spot.Position, 5.4)
	if not over(one, seen) and (one.person.root.Position - spot.Position).Magnitude < 6 then
		one.person:face(spot.Position + spot.CFrame.LookVector * 6)
		body(spot, seen)
		act(one, nil)
	end
	taken[spot] = nil
	doing[one.who.Name] = nil
	return true
end

local function rest(one, seen, least, most) -- stands there a moment, or as long as somebody's talking to them
	local stop = os.clock() + rng:NextNumber(least, most)
	while (os.clock() < stop or busy(one)) and not over(one, seen) do
		task.wait(0.3)
	end
end

-- At their table ----------------------------------------------------------------------------------------
local function join(one, seen, seconds)
	local list = here[one.group]
	table.insert(list, one)
	rest(one, seen, seconds[1], seconds[2])
	local i = table.find(list, one)
	if i then
		table.remove(list, i)
	end
end

local function sit(one)
	local open = {}
	for part, s in Jail.seats("TableSeat") do
		if part:GetAttribute("Group") == one.group and not s.user then
			table.insert(open, s)
		end
	end
	if #open < 2 then -- (one stool stays yours)
		return false
	end
	local s, person, seen = pick(open), one.person, Jail.now()
	local mine = { there = false, one = one }
	s.user = mine
	doing[one.who.Name] = "Table"
	person:go(s.pos, 5.4)
	if not over(one, seen) and s.user == mine and (person.root.Position - s.pos).Magnitude < 4.5 then
		mine.there = true
		person:sit(CFrame.lookAlong(Vector3.new(s.seat.X, s.pos.Y + Config.SeatHeight, s.seat.Z), s.look))
		join(one, seen, D.Sit)
		act(one, nil)
		if person:alive() then
			person:stand()
		end
	end
	if s.user == mine then
		s.user = nil
	end
	doing[one.who.Name] = nil
	return true
end

local function stand(one)
	return at(one, free(hang[one.group] or {}), "Hang", function(_, seen)
		act(one, rng:NextNumber() < 0.5 and "Arms" or nil)
		join(one, seen, D.Stand)
	end)
end

local function ready(one)
	return one and one.person:alive() and not one.borrowed and not busy(one)
end

local function turnTo(list, who) -- whoever's on their feet looks at who's talking
	for _, other in list do
		if other ~= who and ready(other) and not other.person.sitting then
			other.person:face(who.person.root.Position)
		end
	end
end

local function talk(list)
	local lines = pick(rng:NextNumber() < 0.5 and County.Rec.Talk or County.Block.Chat)
	local first = rng:NextInteger(1, #list)
	for i, line in lines do
		local one = list[(first + i - 2) % math.max(#list, 1) + 1]
		if not ready(one) then
			return
		end
		turnTo(list, one)
		act(one, "Talk")
		one.person:say(line)
		task.wait(1.3 + #line * 0.045)
		act(one, not one.person.sitting and "Arms" or nil)
	end
	if rng:NextNumber() < 0.5 and #list > 0 then
		noise("ManLaugh", list[1].person.root.Position)
	end
end

local function cards(list, where) -- slapped down on the steel, with opinions
	for _ = 1, rng:NextInteger(5, 9) do
		local one = list[rng:NextInteger(1, math.max(#list, 1))]
		if not ready(one) then
			return
		end
		act(one, "Wipe")
		task.wait(0.35)
		noise("TableSlap", where)
		if rng:NextNumber() < 0.5 then
			one.person:say(pick(D.Cards))
		end
		task.wait(rng:NextNumber(0.6, 1.6))
		act(one, nil)
	end
end

local function rap(list, where) -- one keeps the beat on the table, one's got bars, the rest nod
	local voice, drum = list[1], list[2]
	local all = table.clone(list)
	for _, one in all do
		act(one, one == drum and "Wipe" or "Groove")
	end
	local going = true
	task.spawn(function() -- boom, boom-boom, clap
		while going do
			for _, gap in { 0.42, 0.21, 0.42, 0.63 } do
				if not going then
					return
				end
				noise("TableDrum", where)
				task.wait(gap)
			end
			noise("TableSlap", where)
			task.wait(0.42)
		end
	end)
	task.wait(1.7)
	for _, line in pick(D.Bars) do
		if not ready(voice) then
			break
		end
		turnTo(list, voice)
		act(voice, "Talk")
		voice.person:say(line)
		task.wait(2.1)
	end
	going = false
	for _, one in all do
		act(one, nil)
	end
	local fan = list[rng:NextInteger(1, math.max(#list, 1))]
	if ready(fan) and fan ~= voice then
		act(fan, "Cheer")
		fan.person:say(pick(D.Ooh))
		noise("CrowdOoh", where)
		task.wait(2)
		act(fan, nil)
	end
end

local function tableLife(gk, where)
	local list = here[gk]
	while true do
		task.wait(rng:NextNumber(D.Quiet[1], D.Quiet[2]))
		if #list >= 2 and watched(where, 80) then
			local roll = rng:NextNumber()
			local ok, err = pcall(roll < 0.5 and talk or roll < 0.78 and cards or rap, list, where)
			if not ok then
				warn("Jail table: " .. tostring(err))
			end
		end
	end
end

-- The sacks, the phones, the floor -----------------------------------------------------------------------
local pushed = {} -- [sack] = which push this is
local function swing(sack, way) -- a nudge, and back
	local mine = (pushed[sack] or 0) + 1
	pushed[sack] = mine
	local top, lean = topOf[sack], rng:NextNumber(0.05, 0.1)
	for _, a in { 1, 0.5, -0.5, -0.2, 0 } do
		if pushed[sack] ~= mine then
			return
		end
		sack:PivotTo(CFrame.new(top) * CFrame.fromAxisAngle(way:Cross(Vector3.yAxis), lean * a) * CFrame.new(-top) * restOf[sack])
		task.wait(0.07)
	end
end

local function punch(one)
	return at(one, free(sacks), "Sack", function(spot, seen)
		local person, sack = one.person, sackOf[spot]
		local n = 0
		for _ = 1, rng:NextInteger(D.Rounds[1], D.Rounds[2]) do
			person.model:SetAttribute("Fists", true)
			local stop = os.clock() + rng:NextNumber(9, 16)
			while os.clock() < stop and not over(one, seen) and not busy(one) do
				n += 1
				local heavy = rng:NextNumber() < 0.28
				person.model:SetAttribute("Punch", (heavy and "Heavy:" or "Jab:") .. n)
				task.wait(heavy and 0.3 or 0.14)
				if sack and watched(spot.Position, 90) then
					noise(heavy and "SackHard" or "Sack", sack.PrimaryPart.Position)
					task.spawn(swing, sack, spot.CFrame.LookVector)
				end
				task.wait(n % rng:NextInteger(3, 5) == 0 and rng:NextNumber(0.7, 1.5) or heavy and 0.55 or 0.3)
			end
			if not Trouble.busy() and not person.model:GetAttribute("Duel") then -- (a fight wants his hands up)
				person.model:SetAttribute("Fists", nil)
			end
			if over(one, seen) then
				return
			end
			if rng:NextNumber() < 0.5 then
				person:say(pick(D.Puff))
			end
			act(one, "Arms")
			rest(one, seen, 4, 8)
			act(one, nil)
		end
	end)
end

local function lift(one)
	local spot = free(work)
	if not spot or not Muscle.free(spot) then
		return false
	end
	return at(one, spot, "Lift", function(_, seen)
		for _ = 1, rng:NextInteger(1, 3) do
			Muscle.person(one.person, spot, rng:NextInteger(6, 11), function()
				return over(one, seen) or busy(one)
			end)
			if over(one, seen) then
				return
			end
			noise("Weights", spot.Position)
			if rng:NextNumber() < 0.5 then
				one.person:say(pick(County.Rec.Grunt))
			end
			act(one, "Arms")
			rest(one, seen, 4, 8)
			act(one, nil)
		end
	end)
end

local function call(one)
	return at(one, free(phones), "Phone", function(_, seen)
		act(one, "Phone")
		for _, line in pick(D.Calls) do
			if over(one, seen) or busy(one) then
				return
			end
			one.person:say(line)
			task.wait(2.2 + #line * 0.05)
		end
		if rng:NextNumber() < 0.5 and not over(one, seen) then -- they hung up on him
			noise("HitMetal", one.person.root.Position)
			one.person:say(pick(D.HungUp))
			task.wait(1.5)
		end
	end)
end

local function walk(one) -- up and down, up and down
	return at(one, free(pace), "Pace", function(spot, seen)
		local a, b = spot.Position, Vector3.new(spot:GetAttribute("X"), spot.Position.Y, spot:GetAttribute("Z"))
		for i = 1, rng:NextInteger(3, 7) do
			one.person:go(i % 2 == 1 and b or a, rng:NextNumber(5, 6.6))
			if over(one, seen) then
				return
			end
			if rng:NextNumber() < 0.3 then
				one.person:say(pick(D.Alone))
			end
			rest(one, seen, 0.4, 2)
		end
	end)
end

local function lean(one) -- the rail upstairs, looking down on everybody
	return at(one, free(rail), "Rail", function(_, seen)
		act(one, "Low")
		rest(one, seen, D.Stand[1], D.Stand[2])
	end)
end

-- Table tennis --------------------------------------------------------------------------------------------
local court = {} -- who's at each end
local function rally()
	local a, b = court[1], court[2]
	local net = (pong[1].Position + pong[2].Position) / 2
	local function quit()
		return not (ready(a) and ready(b) and court[1] == a and court[2] == b)
	end
	local from = rng:NextInteger(1, 2)
	local function hand(i)
		return pong[i].Position + Vector3.yAxis * 3.9 + pong[i].CFrame.LookVector * 1.3 + Vector3.new(0, 0, rng:NextNumber(-1.2, 1.2))
	end
	local p = hand(from)
	ball.Position = p
	ball.Transparency = 0
	for _ = 1, rng:NextInteger(4, 15) do
		if quit() then
			break
		end
		local who, to = from == 1 and a or b, 3 - from
		act(who, "Swing")
		noise("PongHit", p)
		local q = hand(to)
		local land = Vector3.new(net.X + (q.X - net.X) * 0.45, net.Y + 3.1, (p.Z + q.Z) / 2)
		Yard.arc(ball, p, land, 0.3, 0.35)
		noise("PongTable", land)
		act(who, nil)
		Yard.arc(ball, land, q, 0.24, 0.25)
		p, from = q, to
	end
	Yard.arc(ball, p, p + (p - net) * Vector3.new(0.5, 0, 0) - Vector3.yAxis * 3.6, 0.45, 0.2) -- missed it
	task.wait(0.4)
	ball.Transparency = 1
	if not quit() then
		local lost = from == 1 and a or b
		if rng:NextNumber() < 0.5 then
			(lost == a and b or a).person:say(pick(D.PongWon))
		else
			lost.person:say(pick(D.PongLost))
		end
	end
end

local function play(one)
	local side = pong[1] and not taken[pong[1]] and 1 or pong[2] and not taken[pong[2]] and 2
	if not side then
		return false
	end
	return at(one, pong[side], "Pong", function(_, seen)
		court[side] = one
		local stay, alone = os.clock() + rng:NextNumber(D.Sit[1], D.Sit[2]), os.clock()
		while (os.clock() < stay or busy(one)) and not over(one, seen) do
			if court[3 - side] then
				alone = os.clock()
			elseif os.clock() - alone > 12 then
				one.person:say(pick(D.PongAsk))
				alone = os.clock()
			end
			task.wait(0.5)
		end
		court[side] = nil
	end)
end

-- --------------------------------------------------------------------------------------------------------
local WAYS = { { 34, sit }, { 18, stand }, { 9, punch }, { 10, play }, { 8, lift }, { 8, call }, { 7, walk }, { 8, lean } }
local total = 14 -- (the rest of the time: the TV, the floor)
for _, w in WAYS do
	total += w[1]
end

function Daily.run(one) -- false: nothing open, let the schedule find them a place to stand
	if not one.group then
		return false
	end
	if (court[1] == nil) ~= (court[2] == nil) and rng:NextNumber() < 0.4 and play(one) then -- somebody's waiting for a game
		return true
	end
	local roll = rng:NextNumber() * total
	for _, w in WAYS do
		roll -= w[1]
		if roll <= 0 then
			return w[2](one)
		end
	end
	return false
end

-- The noise: near any player who's inside, all day. Quieter things at night.
local function near(position, range)
	local list = {}
	for _, one in Jail.crowd do
		if one.group and ready(one) and (one.person.root.Position - position).Magnitude < range then
			table.insert(list, one)
		end
	end
	return list
end

local function shout(position)
	local list = near(position, 80)
	if #list < 2 then
		return
	end
	local one, other = pick(list), nil
	for _ = 1, 6 do
		other = pick(list)
		if other ~= one and (other.person.root.Position - one.person.root.Position).Magnitude > 18 then
			break
		end
		other = nil
	end
	if not other then
		return
	end
	local lines = pick(D.Shouts)
	one.person:say(lines[1]:find("%%s") and lines[1]:format(other.who.Name:upper()) or lines[1])
	noise("Whoop", one.person.root.Position)
	task.wait(1.7)
	if ready(other) then
		other.person:say(lines[2])
	end
	task.wait(1.9)
	if lines[3] and ready(one) then
		one.person:say(lines[3])
	end
end

local function sounds()
	while true do
		task.wait(rng:NextNumber(D.Noise[1], D.Noise[2]))
		local phase = Jail.now()
		local night = phase and County.Phases[phase].Dim
		for _, player in phase and Players:GetPlayers() or {} do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not root or not Jail.inside(player) or Jail.exempt(player) then
				continue
			end
			local away = root.Position + Vector3.new(rng:NextNumber(-40, 40), rng:NextNumber(2, 12), rng:NextNumber(-40, 40))
			local roll = rng:NextNumber()
			if night then
				noise(roll < 0.4 and "Cough" or roll < 0.75 and "FarDoor" or "COradio", away)
				task.wait(rng:NextNumber(5, 14))
			elseif roll < 0.4 then
				shout(root.Position)
			elseif roll < 0.6 then
				local list = near(root.Position, 70)
				if #list > 0 then
					noise(pick({ "ManLaugh", "ManLaugh", "ManWhistle", "Cough" }), pick(list).person.root.Position)
				end
			elseif roll < 0.72 then
				noise("CrowdOoh", away)
			elseif roll < 0.88 then
				noise(roll < 0.8 and "CellSlam" or "FarDoor", Vector3.new(math.clamp(away.X, -45, 45), 5, 2931))
			else
				local guard = Jail.nearestGuard(root.Position)
				if guard and guard.person:alive() then
					noise("COradio", guard.person.root.Position)
				end
			end
		end
	end
end

-- The TV gets a reaction when there are enough of them in front of it.
local function screen()
	while true do
		task.wait(rng:NextNumber(14, 30))
		local list = {}
		for _, s in Jail.seats("TVSeat") do
			local one = s.user and s.user.there and s.user.one
			if ready(one) then
				table.insert(list, one)
			end
		end
		if #list >= 2 and watched(list[1].person.root.Position, 70) then
			for i, line in pick(D.TV) do
				local one = list[(i - 1) % #list + 1]
				if ready(one) then
					act(one, i == 1 and "Point" or "Talk")
					one.person:say(line)
					task.wait(1.5 + #line * 0.04)
					act(one, nil)
				end
			end
			if rng:NextNumber() < 0.6 then
				noise(#list >= 3 and "CrowdOoh" or "ManLaugh", list[1].person.root.Position)
			end
		end
	end
end

function Daily.state()
	local list, tables = {}, {}
	for name, what in doing do
		table.insert(list, name .. ":" .. what)
	end
	for gk, people in here do
		table.insert(tables, gk .. "=" .. #people)
	end
	return table.concat(tables, " ") .. " | " .. table.concat(list, ", ")
end

function Daily.init()
	local jail = workspace.City:FindFirstChild("Jail")
	local spots = jail and jail:FindFirstChild("Spots")
	local hall = jail and jail:FindFirstChild("Hall")
	if not spots or not hall then
		return
	end
	local function place(name, cf)
		local s = Instance.new("Part")
		s.Name, s.Size, s.Transparency, s.Anchored, s.CFrame = name, Vector3.one, 1, true, cf
		s.CanCollide, s.CanQuery, s.CanTouch = false, false, false
		s.Parent = hall
		return s
	end
	for gk in County.Inside.Groups do
		hang[gk], here[gk] = {}, {}
	end
	local middle = {}
	for _, part in spots:GetChildren() do
		local gk = part:GetAttribute("Group")
		if part.Name == "DayHang" and hang[gk] then
			table.insert(hang[gk], part)
		elseif part.Name == "TableSeat" and gk then
			middle[gk] = (middle[gk] or Vector3.zero) + part.Position / 4
		elseif part.Name == "Pace" then
			table.insert(pace, part)
		elseif part.Name == "Payphone" and part.Position.Z > 2972 then -- (the ones in the block stay free for you)
			table.insert(phones, place("PhoneStand", CFrame.new(part.Position.X, 0, part.Position.Z - 1.4) * CFrame.Angles(0, math.pi, 0)))
		elseif part.Name == "Sack" then
			for _, m in hall:GetChildren() do
				if m.Name == "HeavySack" and m:GetAttribute("N") == part:GetAttribute("N") then
					sackOf[part], topOf[m], restOf[m] = m, m.PrimaryPart.Position + Vector3.yAxis * 6, m:GetPivot()
				end
			end
			table.insert(sacks, part)
		elseif part.Name == "Pong" then
			pong[part:GetAttribute("N")] = part
		end
	end
	for _, part in jail:GetDescendants() do -- the weights are indoors now
		if part:IsA("BasePart") and part.Name == "WorkSpot" and part:GetAttribute("Kind") and part.Position.Z < 3031 and part.Position.Z > 2970 then
			table.insert(work, part)
		end
	end
	for _, x in D.Rail do
		table.insert(rail, place("RailSpot", CFrame.new(x, 10.4, 2934.6) * CFrame.Angles(0, math.pi, 0)))
	end
	if pong[1] and pong[2] then
		ball = place("PongBall", CFrame.new(pong[1].Position))
		ball.Shape, ball.Size = Enum.PartType.Ball, Vector3.one * 0.3
		ball.Color, ball.Material = Color3.fromRGB(232, 226, 206), Enum.Material.SmoothPlastic
		task.spawn(function()
			while true do
				task.wait(rng:NextNumber(0.8, 1.6))
				if court[1] and court[2] and watched(pong[1].Position, 90) then
					local ok, err = pcall(rally)
					if not ok then
						warn("Jail table tennis: " .. tostring(err))
						task.wait(3)
					end
				end
			end
		end)
	end
	for gk in hang do
		if middle[gk] then
			task.spawn(tableLife, gk, middle[gk] + Vector3.yAxis * 3.1)
		end
	end
	task.spawn(sounds)
	task.spawn(screen)
	Jail.daily = Daily.run
end

return Daily
