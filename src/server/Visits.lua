--[[
	Visits: collect calls out of County and visits through the glass (County.Calls, County.Visit).
	- A line is two players and a private TextChannel (TextChatService.TextChannels.Line_<a>_<b>):
	  player attribute OnLine = its name, and Client.Calls points the chat bar at it, so only the
	  two of them read what they type (Roblox filters it like any chat). It ends on time, or when
	  one of them leaves the receiver or the glass.
	- Calls: the payphone's "Call somebody collect" (Jail.collect) lists people outside you know
	  (your crew, Roblox friends, anybody who visited you this stay). It rings on their phone
	  (contact County); "Accept the call." pays County.Calls.Cost, bank first.
	- Visits: anybody outside books through the County contact (not with a warrant, not from a
	  car). The County 9 bus drops them at the visitor door (VisitDrop); Officer Ochoa checks
	  them in at the window (part VisitDesk) and the inmate is brought to the booth. Jail.excused
	  keeps the count from missing somebody at the glass. Lockdown and the hole cancel visits.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local County = require(ReplicatedStorage.Shared.County)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Jail = require(script.Parent.Jail)
local Moderation = require(script.Parent.Moderation)
local Orgs = require(script.Parent.Orgs)
local Phone = require(script.Parent.Phone)
local Remotes = require(script.Parent.Remotes)
local Use = require(script.Parent.Use)

local C, V = County.Calls, County.Visit
local CL, VL = C.Lines, V.Lines

local Visits = {}

local lines = {} -- [player] = line, for both ends
local ringing = {} -- [player outside] = { from, part, at }
local booked = {} -- [visitor] = { inmate, at }
local seen = {} -- [inmate] = { [userId] = true }: who came to see them (they can call them)
local boothOf = {} -- [booth] = line
local friendCache = {} -- ["a|b"] = bool
local seats = { In = {}, Out = {} } -- [booth] = CFrame of the stool spot on each side

local function loadSeats()
	local place = workspace.City:FindFirstChild("Jail")
	for _, s in place and place.Spots:GetChildren() or {} do
		local side = s.Name == "VisitIn" and "In" or s.Name == "VisitOut" and "Out"
		if side and s:GetAttribute("Booth") then
			seats[side][s:GetAttribute("Booth")] = s.CFrame
		end
	end
end

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function friends(a, b)
	local key = math.min(a.UserId, b.UserId) .. "|" .. math.max(a.UserId, b.UserId)
	if friendCache[key] == nil then
		local ok, yes = pcall(a.IsFriendsWith, a, b.UserId)
		friendCache[key] = ok and yes or false
	end
	return friendCache[key]
end

local function knows(inmate, other) -- somebody they could call, or who'd come see them
	return Orgs.same(inmate, other) or (seen[inmate] and seen[inmate][other.UserId]) or friends(inmate, other)
end

-- The line ---------------------------------------------------------------------------------------
local function close(line, text, other)
	if line.closed then
		return
	end
	line.closed = true
	if line.channel then
		line.channel:Destroy()
	end
	for _, p in { line.a, line.b } do
		if lines[p] == line then
			lines[p] = nil
		end
		if p.Parent then
			p:SetAttribute("OnLine", nil)
			Remotes.notify(p, p == line.a and text or other or text)
		end
	end
	if line.booth then
		boothOf[line.booth] = nil
	end
	if line.done then
		line.done(line)
	end
end

local function open(a, b, seconds, kind)
	local folder = TextChatService:FindFirstChild("TextChannels") or TextChatService
	local channel = Instance.new("TextChannel")
	channel.Name = ("Line_%d_%d"):format(a.UserId, b.UserId)
	channel.Parent = folder
	local line = { a = a, b = b, channel = channel, ends = os.clock() + seconds, kind = kind }
	for _, p in { a, b } do
		local ok = pcall(channel.AddUserAsync, channel, p.UserId)
		if not ok then
			warn("Visits: couldn't put " .. p.Name .. " on the line")
		end
		lines[p] = line
		p:SetAttribute("OnLine", channel.Name)
	end
	return line
end

-- Calls ------------------------------------------------------------------------------------------
local function collect(player, part)
	if not Jail.inside(player) or lines[player] then
		return
	end
	local list = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and not Jail.inside(other) and #list < 4 and knows(player, other) then
			table.insert(list, { tostring(other.UserId), other.DisplayName })
		end
	end
	if #list == 0 then
		Remotes.notify(player, CL.Nobody)
		return
	end
	table.insert(list, { "leave", "Hang up" })
	Dialog.open(player, part, "Payphone", CL.Pick, list, function(key)
		local other = Players:GetPlayerByUserId(tonumber(key) or 0)
		if not other or not Jail.inside(player) or lines[player] then
			return
		end
		if lines[other] or (ringing[other] and os.clock() - ringing[other].at < C.Ring) then
			Remotes.notify(player, CL.Busy)
			return
		end
		local ring = { from = player, part = part, at = os.clock() }
		ringing[other] = ring
		Phone.add(other, "County")
		Phone.text(other, "County", CL.Ring:format(player.DisplayName, C.Cost))
		Remotes.notify(player, CL.Waiting)
		task.delay(C.Ring, function()
			if ringing[other] == ring then
				ringing[other] = nil
				if player.Parent then
					Remotes.notify(player, CL.NoAnswer)
				end
			end
		end)
	end)
end

local function accept(player)
	local ring = ringing[player]
	ringing[player] = nil
	local inmate = ring and ring.from
	if not ring or os.clock() - ring.at > C.Ring or not inmate.Parent or not Jail.inside(inmate) or lines[inmate] then
		Phone.text(player, "County", CL.Stale)
		return
	end
	if lines[player] then
		Phone.text(player, "County", CL.Busy)
		return
	end
	if not Inventory.payBill(player, C.Cost, "Collect call from County") then
		Phone.text(player, "County", CL.Broke:format(C.Cost))
		Remotes.notify(inmate, CL.NoAnswer)
		return
	end
	local line = open(inmate, player, C.Seconds, "call")
	line.part = ring.part
	Remotes.notify(inmate, CL.Start:format(player.DisplayName, C.Seconds))
	Remotes.notify(player, CL.Start:format(inmate.DisplayName, C.Seconds))
	Moderation.log("Jail", "Collect call to " .. player.Name, inmate)
end

-- Visits -----------------------------------------------------------------------------------------
local function inmates()
	local list = {}
	for _, p in Players:GetPlayers() do
		if Jail.inside(p) and not p:GetAttribute("Booked") then
			table.insert(list, p)
		end
	end
	return list
end

local function who(player)
	local names = {}
	for _, p in inmates() do
		table.insert(names, p.DisplayName)
	end
	Phone.text(player, "County", #names > 0 and VL.Who:format(table.concat(names, ", ")) or VL.NoOne)
end

local function book(player)
	if Jail.inside(player) then
		return
	elseif (player:GetAttribute("Wanted") or 0) > 0 then
		Phone.text(player, "County", VL.Warrant)
		return
	elseif booked[player] or lines[player] then
		Phone.text(player, "County", VL.Already)
		return
	end
	local best, score, hole = nil, -1, nil
	for _, p in inmates() do
		if p:GetAttribute("InHole") then
			hole = hole or p
			continue
		end
		local s = Orgs.same(player, p) and 3 or (seen[p] and seen[p][player.UserId]) and 2 or friends(player, p) and 1 or 0
		if s > score then
			best, score = p, s
		end
	end
	if not best then
		Phone.text(player, "County", hole and VL.Hole:format(hole.DisplayName) or VL.NoOne)
		return
	end
	if player:GetAttribute("InCar") or player:GetAttribute("Downed") or player:GetAttribute("Cuffed") then
		Phone.text(player, "County", "Visitors come on foot. The County 9 picks up when you're out of the car.")
		return
	end
	booked[player] = { inmate = best, at = os.clock() }
	Phone.text(player, "County", VL.Booked:format(best.DisplayName))
	local drop = Jail.spotsOf("VisitDrop")[1]
	if not drop then
		return
	end
	-- the ride out: a dark bus, then the visitor door
	task.wait(2)
	Remotes.notify(player, VL.Ride)
	player:SetAttribute("Booked", true)
	task.wait(V.Ride)
	if player.Parent then
		Jail.move(player, drop * CFrame.new(0, 3.2, 0))
		task.wait(0.5)
		player:SetAttribute("Booked", nil)
	end
end

local function finishVisit(line)
	local inmate, visitor = line.a, line.b
	seen[inmate] = seen[inmate] or {}
	seen[inmate][visitor.UserId] = true
	if inmate.Parent and Jail.inside(inmate) then
		inmate:SetAttribute("Visiting", nil)
		Jail.toCell(inmate)
	end
	if visitor.Parent then
		task.delay(2, Remotes.notify, visitor, VL.Home)
	end
end

local function checkIn(player, desk)
	local say = Jail.speaker("Ochoa", player)
	local b = booked[player]
	if not b then
		say(VL.NotBooked)
		return
	end
	local inmate = b.inmate
	if os.clock() - b.at > V.Window then
		booked[player] = nil
		say(VL.Late)
		return
	elseif not inmate.Parent or not Jail.inside(inmate) then
		booked[player] = nil
		say(VL.Gone:format(inmate.DisplayName))
		return
	elseif inmate:GetAttribute("InHole") or Jail.locked() then
		booked[player] = nil
		say(VL.Hole:format(inmate.DisplayName))
		return
	elseif lines[inmate] or lines[player] then
		say(CL.Busy)
		return
	end
	local booth
	for i = 1, #seats.In do
		if not boothOf[i] and seats.Out[i] then
			booth = i
			break
		end
	end
	if not booth then
		say("All the booths are full. Have a seat.")
		return
	end
	booked[player] = nil
	say(VL.Check:format(booth))
	local line = open(inmate, player, V.Seconds + 6, "visit")
	line.booth = booth
	line.done = finishVisit
	boothOf[booth] = line
	-- they bring him out
	Jail.quit(inmate)
	Dialog.close(inmate)
	inmate:SetAttribute("Visiting", true)
	Remotes.notify(inmate, VL.Called:format(inmate.DisplayName))
	task.delay(3, function()
		if not line.closed and Jail.inside(inmate) then
			Jail.move(inmate, line.seatIn)
			Remotes.notify(inmate, VL.Start:format(booth, V.Seconds))
			Remotes.notify(player, VL.Start:format(booth, V.Seconds))
		end
	end)
	line.seatIn = seats.In[booth] * CFrame.new(0, 3.2, 0)
	line.seatOut = seats.Out[booth]
	Moderation.log("Jail", "Visit with " .. inmate.Name, player)
end

-- Watching every line, once a second ---------------------------------------------------------------
local function flat(a, b)
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function tick()
	local done = {}
	for _, line in lines do
		done[line] = true
	end
	for line in done do
		local a, b = line.a, line.b
		local left = line.ends - os.clock()
		if not a.Parent or not b.Parent then
			close(line, CL.Over)
		elseif not Jail.inside(a) or a:GetAttribute("InHole") or a:GetAttribute("Downed") then
			close(line, CL.Over)
		elseif left <= 0 then
			close(line, line.kind == "visit" and VL.Over or CL.Over)
		elseif line.kind == "call" then
			local root = rootOf(a)
			if root and line.part and flat(root.Position, line.part.Position) > C.Reach then
				close(line, CL.Cord, CL.Over)
			elseif left <= 30 and not line.warned then
				line.warned = true
				Remotes.notify(a, CL.Warn)
				Remotes.notify(b, CL.Warn)
			end
		elseif line.kind == "visit" then
			if Jail.locked() then
				close(line, VL.Over)
				continue
			end
			local ra, rb = rootOf(a), rootOf(b)
			local v = workspace.City.Jail:FindFirstChild("Visiting")
			local inside = false
			if rb and v and line.seatOut then -- still in the visitor side of the room
				local cf, size = v:GetBoundingBox()
				local here = cf:PointToObjectSpace(rb.Position)
				inside = math.abs(here.X) < size.X / 2 and math.abs(here.Z) < size.Z / 2 and rb.Position.X > line.seatOut.X - 3
			end
			if rb and not inside then
				close(line, VL.Left, VL.Over)
			elseif ra and line.seatIn and os.clock() > line.ends - V.Seconds and flat(ra.Position, line.seatIn.Position) > 5 then
				Jail.move(a, line.seatIn) -- the CO puts him back on the stool
			end
		end
	end
end

-- test hooks
Visits.collect = collect
Visits.accept = accept
Visits.book = book
Visits.checkIn = function(player)
	checkIn(player)
end
function Visits.state(player)
	local line = lines[player]
	return {
		line = line and { kind = line.kind, left = math.floor(line.ends - os.clock()), booth = line.booth, channel = line.channel and line.channel.Name } or nil,
		ringing = ringing[player] and ringing[player].from.Name or nil,
		booked = booked[player] and booked[player].inmate.Name or nil,
	}
end

function Visits.init()
	Jail.collect = collect
	Jail.excused = function(player)
		return player:GetAttribute("Visiting") == true
	end
	Phone.onAsk("County", function(player, index)
		if index == 1 then
			who(player)
		elseif index == 2 then
			book(player)
		elseif index == 3 then
			accept(player)
		end
	end)
	task.spawn(function()
		local place = workspace:WaitForChild("City"):WaitForChild("Jail", 30)
		loadSeats()
		local desk = place and place:FindFirstChild("VisitDesk", true)
		if desk then
			local prompt = Use.prompt(desk, "Check in", "Visiting")
			prompt.MaxActivationDistance = 7
			Use.on(prompt, desk, function(player)
				if not Jail.inside(player) then
					checkIn(player, desk)
				end
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		if lines[player] then
			close(lines[player], CL.Over)
		end
		ringing[player] = nil
		booked[player] = nil
		seen[player] = nil
	end)
	local released = Jail.onRelease
	Jail.onRelease = function(player, jail)
		if released then
			released(player, jail)
		end
		player:SetAttribute("Visiting", nil)
		seen[player] = nil
		if lines[player] then
			close(lines[player], CL.Over)
		end
	end
	task.spawn(function()
		while true do
			task.wait(1)
			tick()
		end
	end)
end

return Visits
