--[[
	Officers: what the correctional officers do all day (County.Officers is the data). Server.Jail makes
	their bodies and calls Jail.officer(one) again and again for each of them.
	- Posts: every phase spreads them out where the people are (POSTS), and each walks his own beat there:
	  stops, looks the nearest people over, tells somebody to move along.
	- Fights: whoever's swinging in front of a CO gets noticed. The two nearest run over and break it up.
	  Inmates put their hands on their heads. You get an order to put your fists down, then the taser and
	  the hole. Three warnings (jail.Warned) is the hole too. A fight for the top seat (model attribute
	  Duel) they let go.
	- Pat-downs: now and then, one walks up and searches you: a blade is the hole, a phone or cutters are
	  gone. Walking off on him is a warning.
	- Being where you should be, the hole for inmates and the towers are Server.Rules.
	- Hitting one of them: every CO around is on you.
	At night they carry a light. one.busy = in the middle of something.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local County = require(ReplicatedStorage.Shared.County)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Jail = require(script.Parent.Jail)
local Moderation = require(script.Parent.Moderation)
local Police = require(script.Parent.Police)
local Remotes = require(script.Parent.Remotes)
local Wanted = require(script.Parent.Wanted)

local O = County.Officers
local L = O.Lines

local Officers = {}

local rng = Random.new()
local punched = {} -- [model] = { value = its Punch attribute, at = when it changed, seen = when a CO reacts }
local answered = {} -- [model] = when a CO last went to it
local nextPat = {} -- [player] = when somebody searches them next

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function at(x, y, z)
	return Vector3.new(x, y, 3000 + z)
end

-- Beats: each a few points to walk between. Which ones are manned when.
local BEATS = {
	Low = { at(-40, 0, -66.6), at(-12, 0, -66.6), at(12, 0, -66.6) },
	LowEast = { at(43, 0, -66.6), at(14, 0, -57), at(43, 0, -50) },
	High = { at(-41, 10.4, -66.6), at(-18, 10.4, -66.6), at(6, 10.4, -66.6) },
	HighEast = { at(41, 10.4, -66.6), at(26, 10.4, -66.6), at(8, 10.4, -66.6) },
	Day = { at(0, 0, -57), at(-17, 0, -45), at(0, 0, -36), at(17, 0, -45) },
	DayWest = { at(-18, 0, -36), at(-35, 0, -46), at(-20, 0, -57) },
	DayEast = { at(26, 0, -38), at(42, 0, -44), at(24, 0, -54) },
	Hall = { at(-26, 0, 20), at(-5, 0, 6), at(6, 0, 25) },
	HallWest = { at(-24, 0, -23), at(-44, 0, -14), at(-26, 0, 2) },
	Yard = { at(-14, 0, 38), at(0, 0, 44), at(-8, 0, 56) },
	YardSouth = { at(0, 0, 50), at(18, 0, 34), at(-20, 0, 46) },
	HallEast = { at(44, 0, 24), at(45, 0, 3), at(24, 0, 12) },
	YardDoor = { at(0, 0, -20), at(-20, 0, -14), at(20, 0, -16) },
	Chow = { at(-56, 0, -39.5), at(-69.8, 0, -40), at(-60, 0, -52) },
	ChowBack = { at(-60, 0, -64), at(-60, 0, -88), at(-60, 0, -111) },
	ChowFar = { at(-75, 0, -84), at(-75, 0, -106), at(-66, 0, -111) },
	Wash = { at(53, 0, 15), at(53, 0, 23), at(45, 0, 19) },
	WashIn = { at(57, 0, 11), at(57, 0, 27), at(84, 0, 11), at(57, 0, 11) },
	Iron = { at(-10, 0, 90), at(-10, 0, 110), at(-16, 0, 128) },
	Court = { at(8, 0, 104), at(8, 0, 126), at(30, 0, 100) },
	Tables = { at(0, 0, 76), at(26, 0, 88), at(-24, 0, 82) },
}
local POSTS = {
	Lockdown = { "Low", "High", "HighEast", "LowEast", "Day", "Low", "DayWest", "DayEast", "High", "LowEast", "HighEast", "YardDoor" },
	Count = { "Low", "High", "HighEast", "LowEast", "Day", "High", "DayWest", "DayEast", "Low", "LowEast", "HighEast", "YardDoor" },
	Locked = { "Low", "High", "HighEast", "LowEast", "Day", "High", "DayWest", "DayEast", "Low", "LowEast", "HighEast", "YardDoor" },
	Chow = { "Chow", "ChowBack", "ChowFar", "High", "Day", "ChowBack", "DayWest", "Chow", "YardDoor", "ChowFar", "DayEast", "LowEast" },
	Showers = { "Wash", "WashIn", "HallEast", "YardDoor", "Day", "High", "Wash", "DayEast", "HallEast", "Hall", "Low", "WashIn" },
	Yard = { "Yard", "YardSouth", "HallEast", "Day", "YardDoor", "High", "Iron", "Court", "Tables", "Iron", "Hall", "Court" },
	Free = { "Day", "DayWest", "Hall", "HighEast", "YardDoor", "HallEast", "Low", "High", "HallWest", "DayEast", "Yard", "Hall" },
}

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function officers()
	local list = {}
	for _, one in Jail.crowd do
		if one.guard and not one.post and one.person:alive() then
			table.insert(list, one)
		end
	end
	return list
end

local function sees(one, position)
	local head = one.person.model:FindFirstChild("Head")
	if not head then
		return false
	end
	local away = (position - head.Position).Magnitude
	return away < O.Hears or away < O.Sees and Wanted.clear(head.Position, position + Vector3.yAxis)
end

local function nearest(position, skip)
	local best, far = nil, math.huge
	for _, one in officers() do
		if one ~= skip and not one.busy then
			local d = (one.person.root.Position - position).Magnitude
			if d < far then
				best, far = one, d
			end
		end
	end
	return best, far
end

local function spotName(position)
	if position.Z > 2971 and position.Z < 3031 and math.abs(position.X) < 50 then
		return L.Where.Hall
	end
	return position.Z > 2971 and (position.X > 50 and L.Where.Wash or L.Where.Yard) or position.X < -50 and L.Where.Chow or L.Where.Tier
end

-- Runs somebody to a thing that moves. True if they got there.
local function reach(one, where, speed, close, seconds)
	local stop = os.clock() + (seconds or 12)
	while os.clock() < stop and one.person:alive() do
		local goal = where()
		if not goal then
			return false
		end
		local way = (one.person.root.Position - goal) * Vector3.new(1, 0, 1)
		if way.Magnitude < close and math.abs(one.person.root.Position.Y - goal.Y) < 7 then
			return true
		end
		one.person:go(goal + (way.Magnitude > 0.1 and way.Unit or Vector3.xAxis) * (close * 0.6), speed)
		task.wait()
	end
	return false
end

-- The taser and the cuffs. It ends in the box.
local function take(one, player, why)
	local root = rootOf(player)
	if not root or not Jail.inside(player) or player:GetAttribute("InHole") then
		return
	end
	one.person:face(root.Position)
	one.person:say(L.Tased)
	Remotes.ShotFx:FireAllClients(one.person.model, "Taser", { { P = root.Position + Vector3.yAxis * 0.5, N = Vector3.yAxis, F = true } })
	Police.stun(player, 4)
	task.wait(3)
	if player.Parent and Jail.inside(player) and Jail.toHole then
		Jail.toHole(player, why)
	end
end

local function writeUp(one, player, line)
	local jail = Jail.inside(player)
	if not jail then
		return
	end
	jail.Warned = (jail.Warned or 0) + 1
	if jail.Warned >= O.Warn then
		jail.Warned = 0
		one.person:say(L.Warned[3])
		if Jail.toHole then
			Jail.toHole(player, "Fight")
		end
		return
	end
	one.person:say(line or L.Warned[math.min(jail.Warned, 2)])
end

-- Everybody swinging around here stops.
local function breakUp(one, position)
	one.person:say(pick(L.Break))
	local caught = {}
	Remotes.WorldSound:FireAllClients("Radio", one.person.root.Position + Vector3.yAxis * 2)
	for _, other in Jail.crowd do
		local model = other.person.model
		if not other.guard and other.person:alive() and model:GetAttribute("Fists") and not model:GetAttribute("Duel") and (other.person.root.Position - position).Magnitude < 16 then
			other.stop = true
			table.insert(caught, other)
			model:SetAttribute("Fists", nil)
			other.person:hold(true)
			model:SetAttribute("Act", "HandsUp")
			task.delay(rng:NextNumber(0.4, 1.6), function()
				if other.person:alive() then
					other.person:say(pick(L.Off))
				end
			end)
			task.delay(5, function()
				if other.person:alive() and model:GetAttribute("Act") == "HandsUp" then
					model:SetAttribute("Act", nil)
					other.person:hold(false)
				end
			end)
		end
	end
	if Officers.onBreak and #caught > 0 then -- (Server.Rules: the hole's for them too)
		Officers.onBreak(one, caught)
	end
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local p = root and punched[player.Character]
		if root and Jail.inside(player) and (root.Position - position).Magnitude < 16 and player.Character:GetAttribute("Fists")
			and p and os.clock() - p.at < 6 and not player:GetAttribute("KnockedOut") then
			one.person:face(root.Position)
			one.person:say(pick(L.Order))
			local n = player.Character:GetAttribute("Punch")
			task.wait(O.Order)
			root = rootOf(player)
			if not root or not Jail.inside(player) or player:GetAttribute("KnockedOut") then
				continue
			end
			if player.Character:GetAttribute("Fists") and player.Character:GetAttribute("Punch") ~= n then -- still swinging
				take(one, player, "Fight")
			else
				writeUp(one, player)
			end
		end
	end
end

local function respond(position, model)
	answered[model] = os.clock()
	local first = nearest(position)
	if not first then
		return
	end
	first.busy = true
	local crew = { first }
	local second = nearest(position, first)
	if second then
		table.insert(crew, second)
	end
	first.person:hold(true)
	first.person:say(pick(L.Radio):format(spotName(position)))
	for _, one in crew do
		one.busy = true
		task.spawn(function()
			local ok = reach(one, function()
				local root = model.Parent and model:FindFirstChild("HumanoidRootPart")
				return root and root.Position
			end, O.Run, 8, 14)
			local root = model.Parent and model:FindFirstChild("HumanoidRootPart")
			if ok and root and one.person:alive() then
				breakUp(one, root.Position)
				task.wait(rng:NextNumber(4, 7)) -- stands there till it's over
			end
			if not one.hauling then
				one.busy = nil
			end
		end)
	end
end

-- Who's swinging, and does anybody see it?
local function watchFights()
	local now = os.clock()
	local list = {}
	for _, one in Jail.crowd do
		if not one.guard and one.person:alive() then
			table.insert(list, one.person.model)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character and Jail.inside(player) and not player:GetAttribute("InHole") then
			table.insert(list, player.Character)
		end
	end
	for _, model in list do
		local value = model:GetAttribute("Punch")
		local p = punched[model]
		if not p then
			punched[model] = { value = value, at = -math.huge }
			continue
		end
		if value ~= p.value then
			if now - p.at > 8 then
				p.seen = nil
			end
			p.value, p.at = value, now
		end
		local root = model:FindFirstChild("HumanoidRootPart")
		if not root or now - p.at > 2 or not model:GetAttribute("Fists") or model:GetAttribute("Duel") then
			continue
		end
		if not p.seen then
			for _, one in officers() do
				if sees(one, root.Position) then
					p.seen = now + rng:NextNumber(O.React[1], O.React[2])
					break
				end
			end
		elseif now > p.seen and now - (answered[model] or -math.huge) > 14 then
			local handled = false -- the other one of the two is already being dealt with
			for other, when in answered do
				local there = now - when < 12 and other.Parent and other:FindFirstChild("HumanoidRootPart")
				if there and (there.Position - root.Position).Magnitude < 14 then
					handled = true
				end
			end
			if not handled then
				task.spawn(respond, root.Position, model)
			end
		end
	end
	for model in punched do
		if not model.Parent then
			punched[model], answered[model] = nil, nil
		end
	end
end

-- Pat-downs ------------------------------------------------------------------------------------------
local function search(one, player, jail)
	local took, blade = {}, false
	if rng:NextNumber() < O.Find.Blade then
		for _, record in table.clone(Inventory.weapons(player)) do
			if record.Kind == County.Hustle.Blade.Makes then
				Inventory.removeWeapon(player, record.Id)
				blade = true
			end
		end
	end
	if blade then
		table.insert(took, "the blade")
	end
	if jail.Phone and rng:NextNumber() < O.Find.Phone then
		jail.Phone = nil
		player:SetAttribute("NoPhone", true)
		table.insert(took, "the phone")
	end
	if jail.Cutters and rng:NextNumber() < O.Find.Cutters then
		jail.Cutters = nil
		table.insert(took, "the bolt cutters")
	end
	if #took == 0 then
		one.person:say(pick(L.Clean))
		return
	end
	one.person:say(L.Found)
	Remotes.notify(player, L.Took:format(table.concat(took, " and ")))
	Moderation.log("Jail", "Pat-down: " .. table.concat(took, ", "), player)
	if blade and Jail.toHole then
		task.delay(1.5, Jail.toHole, player, "Blade")
	end
end

local function pat(one, player)
	one.busy = true
	local jail = Jail.inside(player)
	one.person:hold(true)
	local ok = reach(one, function()
		local root = rootOf(player)
		return root and Jail.inside(player) == jail and not Jail.exempt(player) and root.Position or nil
	end, 8, 5, 14)
	local root = rootOf(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if ok and root and one.person:alive() and humanoid and not humanoid.Sit and not root.Anchored and not player:GetAttribute("KnockedOut") then
		one.person:hold(true)
		one.person:face(root.Position)
		one.person:say(pick(L.Pat))
		Dialog.close(player)
		task.wait(1.6)
		root = rootOf(player)
		if root and Jail.inside(player) == jail then
			if (root.Position - one.person.root.Position).Magnitude > 13 then
				writeUp(one, player, L.Ran)
			else
				local character = player.Character
				root.Anchored = true
				character:SetAttribute("Fists", nil)
				character:SetAttribute("Act", "HandsUp")
				one.person.model:SetAttribute("Act", "Push")
				task.wait(O.PatHold)
				one.person.model:SetAttribute("Act", nil)
				if character.Parent then
					character:SetAttribute("Act", nil)
					root.Anchored = false
				end
				if Jail.inside(player) == jail and one.person:alive() then
					search(one, player, jail)
				end
			end
		end
	end
	if one.person:alive() then
		one.person:hold(false)
	end
	one.busy = nil
end

-- For Server.Rules
Officers.reach, Officers.nearest, Officers.take = reach, nearest, take
function Officers.swinging(where) -- [model] = its root: everybody who threw a punch in the last moments, where(position) is true
	local list = {}
	for model, p in punched do
		local root = model.Parent and model:FindFirstChild("HumanoidRootPart")
		if root and os.clock() - p.at < 2.2 and model:GetAttribute("Fists") and not model:GetAttribute("Duel") and where(root.Position) then
			list[model] = root
		end
	end
	return list
end

-- A CO got hit ------------------------------------------------------------------------------------------
local onHim = {} -- [player] = true while they're being dealt with
function Officers.struck(one, player)
	if not Jail.inside(player) or onHim[player] then
		return
	end
	onHim[player] = true
	Remotes.WorldSound:FireAllClients("JailAlarm", one.person.root.Position)
	Jail.knock(player, -O.StruckAdds)
	local helper = nearest(one.person.root.Position, one) or one
	helper.busy = true
	helper.person:hold(true)
	helper.person:say(pick(L.Struck))
	task.spawn(function()
		reach(helper, function()
			local root = rootOf(player)
			return root and root.Position
		end, O.Run, 9, 8)
		take(helper, player, "Fight")
		onHim[player] = nil
		helper.busy = nil
	end)
end

-- The beat -----------------------------------------------------------------------------------------------
local function torch(one, on)
	local head = one.person.model:FindFirstChild("Head")
	local light = head and head:FindFirstChild("Torch")
	if on and head and not light then
		light = Instance.new("SpotLight")
		light.Name, light.Face, light.Angle, light.Range, light.Brightness = "Torch", Enum.NormalId.Front, 42, 34, 2.2
		light.Color, light.Shadows = Color3.fromRGB(255, 240, 210), false
		light.Parent = head
	elseif not on and light then
		light:Destroy()
	end
end

local function around(position, range) -- an inmate worth a look
	local best, far = nil, range
	for _, other in Jail.crowd do
		if not other.guard and not other.borrowed and other.person:alive() and math.abs(other.person.root.Position.Y - position.Y) < 6 then
			local d = (other.person.root.Position - position).Magnitude
			if d < far then
				best, far = other, d
			end
		end
	end
	return best
end

Jail.officer = function(one) -- one stop on his beat
	local person = one.person
	if one.busy or one.until_ and os.clock() < one.until_ then
		return
	end
	local phase = Jail.now() or "Free"
	local index = table.find(County.Guards, one.who) or 1
	local posts = POSTS[phase] or POSTS.Free
	local beat = BEATS[posts[(index - 1) % #posts + 1]]
	one.step = (one.step or rng:NextInteger(0, 2)) % #beat + 1
	torch(one, phase == "Lockdown")
	person:hold(false)
	local goal = beat[one.step] + Vector3.new(rng:NextNumber(-1.2, 1.2), 0, rng:NextNumber(-0.5, 0.5))
	person:go(goal, (person.root.Position - goal).Magnitude > 45 and 9 or 6)
	if one.busy or not person:alive() then
		return
	end
	local who = around(person.root.Position, 26)
	if phase == "Lockdown" or phase == "Count" or phase == "Locked" then -- looks into the cells
		person:face(Vector3.new(person.root.Position.X, person.root.Position.Y, 2924))
		if rng:NextNumber() < 0.12 then
			person:say(pick(phase == "Lockdown" and L.Night or L.Quiet))
		end
	elseif who then
		person:face(who.person.root.Position)
		if Officers.frisk then -- (Server.Blades)
			Officers.frisk(one, who)
		end
		if rng:NextNumber() < 0.22 and not (who.until_ and os.clock() < who.until_) then
			person:say(pick(L.Watch):format(who.who.Name))
			person.model:SetAttribute("Act", rng:NextNumber() < 0.5 and "Point" or nil)
			task.delay(2.2, function()
				if who.person:alive() and not who.borrowed and person:alive() then
					who.person:face(person.root.Position)
					who.person:say(pick(L.Answer))
				end
			end)
		elseif rng:NextNumber() < 0.1 then
			person:say(pick(L.Quiet))
		end
	end
	local stay = os.clock() + rng:NextNumber(4, 10)
	local turn = os.clock() + rng:NextNumber(2, 4)
	while os.clock() < stay and not one.busy and person:alive() and Jail.now() == phase do
		if os.clock() > turn then -- eyes moving over the room
			turn = os.clock() + rng:NextNumber(2, 4)
			local other = around(person.root.Position + Vector3.new(rng:NextNumber(-20, 20), 0, rng:NextNumber(-20, 20)), 30)
			if other then
				person:face(other.person.root.Position)
			end
		end
		task.wait(0.4)
	end
	if not one.busy then
		person.model:SetAttribute("Act", nil)
	end
end

-- Test hooks
function Officers.pat(player)
	local root = rootOf(player)
	local one = root and nearest(root.Position)
	if one then
		task.spawn(pat, one, player)
	end
end
function Officers.state()
	local list = {}
	for _, one in officers() do
		local p = one.person.root.Position
		table.insert(list, ("%s%s %d,%d,%d"):format(one.who.Name, one.busy and " busy" or "", p.X, p.Y, p.Z - 3000))
	end
	return table.concat(list, "; ")
end

function Officers.init()
	local before = Jail.onStruck
	Jail.onStruck = function(one, player)
		if one.guard then
			Officers.struck(one, player)
		elseif before then
			before(one, player)
		end
	end
	task.spawn(function()
		while true do
			task.wait(0.5)
			local phase = Jail.now()
			if not phase then
				continue
			end
			watchFights()
			local closing = County.Phases[phase].Where == "Cell"
			for _, player in Players:GetPlayers() do
				local root = rootOf(player)
				if not root or not Jail.inside(player) or Jail.exempt(player) then
					continue
				end
				if closing then
					continue
				end
				nextPat[player] = nextPat[player] or os.clock() + rng:NextNumber(O.Pat[1], O.Pat[2])
				if os.clock() > nextPat[player] and not Dialog.talking(player) then
					local one, far = nearest(root.Position)
					if one and far < O.PatRange then
						nextPat[player] = os.clock() + rng:NextNumber(O.Pat[1], O.Pat[2])
						task.spawn(pat, one, player)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		nextPat[player], onHim[player] = nil, nil
	end)
end

return Officers
