--[[
	Checkpoint: everybody through the border booths gets searched by hand (the owner, Dec 17: "every car
	that crosses the border checkpoint gets manually checked by border patrol agents, it could be like a
	luck thing"). The numbers are Shared.Smuggle.

	Stop in the box at the booths (Smuggle.Box), in a car or on foot, and an agent searches you. Each place
	you could hide something is its own roll: your pockets, the trunk, Nando's compartment. Whatever they
	find is taken (Redline, guns, and going north, cash over Smuggle.CashLimit) and you're wanted for
	smuggling, with the agents right there. Clean, and the arm goes up. Drive or walk past the booths
	without stopping and that's running the checkpoint.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Goods = require(ReplicatedStorage.Shared.Goods)
local Items = require(ReplicatedStorage.Shared.Items)
local Smuggle = require(ReplicatedStorage.Shared.Smuggle)
local Cars = require(script.Parent.Cars)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Machines = require(script.Parent.Machines)
local Moderation = require(script.Parent.Moderation)
local People = require(script.Parent.People)
local Police = require(script.Parent.Police)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Wanted = require(script.Parent.Wanted)

local Checkpoint = {}

local V3 = Vector3.new
local FLAT = V3(1, 0, 1)
local CENTER = V3(910, 0, 560)
local NEAR = 320
local BOX, ROAD, LINE = Smuggle.Box, Smuggle.Road, Smuggle.Line
local L = Smuggle.Lines
local POSTS = { -- the booth agents: one at each booth, facing its lane
	{ at = V3(896.5, 0.9, 556), lane = 902.5 }, -- southbound, into the other side
	{ at = V3(923.5, 0.9, 552), lane = 917.5 }, -- northbound, into the city
}
local rng = Random.new()

local state = {} -- [player] = { side, cleared, still, told, searching }
local officers = {} -- [i] = person
local template

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function rootOf(player)
	local character = player.Character
	local root, humanoid = character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 then
		return root
	end
end

local function inBox(p) -- the whole width of the road, either side of the booths
	return p.X > ROAD[1] and p.X < ROAD[2] and p.Z > BOX[3] and p.Z < BOX[4]
end
local function sideOf(p)
	return p.Z < LINE and "city" or "other"
end

local function officerFor(p) -- the one at the booth for this lane
	local best, bestAway
	for i, post in POSTS do
		local person = officers[i]
		if person and person:alive() then
			local away = math.abs(post.lane - p.X)
			if not bestAway or away < bestAway then
				best, bestAway = person, away
			end
		end
	end
	return best
end

local function say(p, lines)
	local person = officerFor(p)
	if person then
		person:face(p)
		person:say(type(lines) == "table" and pick(lines) or lines)
	end
end

-- The booth agents: bodies only while somebody's close.
local function staff()
	local near = false
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		near = near or root ~= nil and ((root.Position - CENTER) * FLAT).Magnitude < NEAR
	end
	for i, post in POSTS do
		local person = officers[i]
		if near and template and not (person and person:alive() and person.model.Parent) then
			local ok, made = pcall(People.make, post.at + V3(0, 3, 0), template[i])
			if ok and made then
				made.brave = true
				made.model:SetAttribute("Border", "Booth")
				officers[i] = made
				task.delay(1, function()
					made:face(V3(post.lane, post.at.Y, post.at.Z))
				end)
			end
		elseif not near and person then
			officers[i] = nil
			if person.model.Parent then
				person.model:Destroy()
			end
		end
	end
end

-- Searching -------------------------------------------------------------------------------------
-- What in a list of goods/guns/cash they'd take. north = coming into the city (cash counts too).
local contraband
function contraband(items, guns, cash, north)
	local bad = { goods = {}, guns = {}, cash = 0 }
	for _, entry in items or {} do
		if Police.ILLEGAL[entry.K] or entry.Items and contraband(entry.Items, nil, 0, north) or north and entry.B and (entry.C or 0) > Smuggle.CashLimit then -- (a duffel bag full of cash)
			table.insert(bad.goods, entry)
		end
	end
	for _, gun in guns or {} do
		if not Inventory.isDuty(gun) then
			table.insert(bad.guns, gun)
		end
	end
	if north and (cash or 0) > Smuggle.CashLimit then
		bad.cash = cash
	end
	return (#bad.goods > 0 or #bad.guns > 0 or bad.cash > 0) and bad or nil
end

local function words(bad, found)
	local cans = 0
	for _, entry in bad.goods do
		if entry.K == "Can" then
			cans += entry.N
		elseif entry.B then
			table.insert(found, "a duffel bag with $" .. (entry.C or 0))
		else
			table.insert(found, entry.N .. " " .. Goods.name(entry):lower())
		end
	end
	if cans > 0 then
		table.insert(found, cans .. (cans == 1 and " can" or " cans") .. " of Redline")
	end
	if #bad.guns > 0 then
		table.insert(found, #bad.guns == 1 and "a " .. Items[bad.guns[1].Kind].Name:lower() or #bad.guns .. " guns")
	end
	if bad.cash > 0 then
		table.insert(found, "$" .. bad.cash .. " in cash")
	end
	return cans
end

local function takeFromPockets(player, bad)
	for _, entry in bad.goods do
		Inventory.takeGoods(player, Goods.key(entry), entry.N)
	end
	for _, gun in bad.guns do
		Inventory.removeWeapon(player, gun.Id)
	end
	if bad.cash > 0 then
		Inventory.takeCash(player, bad.cash, "Taken at the border")
	end
end

local function takeFromStore(live, bad)
	local s = live.record.S
	for _, entry in bad.goods do
		local at = table.find(s.Items, entry)
		if at then
			table.remove(s.Items, at)
		end
	end
	for _, gun in bad.guns do
		local at = table.find(s.Guns, gun)
		if at then
			table.remove(s.Guns, at)
		end
	end
	if bad.cash > 0 then
		s.Cash, s.Dirty = 0, nil
	end
	Machines.touch(live)
end

local function search(player, car, north)
	local st = state[player]
	st.searching = true
	local root = rootOf(player)
	say(root.Position, car and L.Look or L.Walk)
	local person = officerFor(root.Position)
	if person and car then -- a walk round the car
		task.spawn(person.go, person, car.root.Position + car.root.CFrame.RightVector * (car.root.Position.X > 910 and 5 or -5), 6)
	end
	local started = os.clock()
	while os.clock() - started < Smuggle.Seconds do
		task.wait(0.25)
		root = rootOf(player)
		if not root or not inBox(root.Position) or not player.Parent then
			st.searching = false
			return
		end
	end
	-- every place is its own roll
	local found, cans = {}, 0
	local pockets = contraband(Inventory.goods(player), Inventory.weapons(player), Inventory.cash(player), north)
	if pockets and rng:NextNumber() < Smuggle.Found.Pockets then
		cans += words(pockets, found)
		takeFromPockets(player, pockets)
	end
	if car and car.seats[1].who == player then -- the driver answers for the car
		local trunk = car.trunk and contraband(car.trunk.record.S.Items, car.trunk.record.S.Guns, car.trunk.record.S.Cash, north)
		if trunk and rng:NextNumber() < Smuggle.Found.Trunk then
			cans += words(trunk, found)
			takeFromStore(car.trunk, trunk)
		end
		local drums = car.record.Drums
		if drums and #drums > 0 and rng:NextNumber() < Smuggle.Found.Cargo then -- you can't hide a drum
			table.insert(found, #drums == 1 and "a drum of Redline" or #drums .. " drums of Redline")
			cans += #drums * 55
			table.clear(drums)
			Cars.showDrums(car)
		end
		local level = car.record.Stash and car.record.Stash.Level
		local hidden = car.stash and level and contraband(car.stash.record.S.Items, car.stash.record.S.Guns, car.stash.record.S.Cash, north)
		if hidden and rng:NextNumber() < Smuggle.Compartments[level].Found then
			local inside = {}
			cans += words(hidden, inside)
			takeFromStore(car.stash, hidden)
			table.insert(found, "a hidden compartment with " .. table.concat(inside, ", "))
		end
	end
	if person and person:alive() then
		task.spawn(person.go, person, POSTS[table.find(officers, person) or 1].at, 6)
	end
	st.searching = false
	root = rootOf(player)
	if not root then
		return
	end
	if #found > 0 then
		say(root.Position, L.Found)
		Remotes.notify(player, "They found " .. table.concat(found, ", ") .. ".")
		Moderation.log("Border", "Caught at the checkpoint with " .. table.concat(found, ", "), player)
		Protection.crime(player, "smuggling at the checkpoint", "Smuggling")
		Wanted.add(player, "Smuggling", cans >= 8 and 2 or 1.2, Looks.masked(player))
		st.cleared = nil
	else
		say(root.Position, L.Clean)
		st.cleared = os.clock() + Smuggle.Clear + 6
		local lane = root.Position.X > 910 and 917.5 or 902.5
		local stage = workspace:FindFirstChild("City") and workspace.City:FindFirstChild("L_Checkpoint", true)
		for _, arm in stage and stage:GetChildren() or {} do
			if arm.Name == "Arm" and arm:GetAttribute("Lane") == lane then
				arm:SetAttribute("Clear", workspace:GetServerTimeNow() + Smuggle.Clear)
			end
		end
	end
end

-- In the box you came from one end. Out the other end without being waved through is running it.
local function watch()
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local st = state[player]
		if not root or player:GetAttribute("Jailed") then
			state[player] = nil
			continue
		end
		local p = root.Position
		if not st then
			st = {}
			state[player] = st
		end
		local car = player:GetAttribute("InCar") and Cars.last(player) or nil
		local inside = inBox(p)
		if inside and not st.from then
			st.from = sideOf(p)
		elseif not inside and st.from then
			local through = sideOf(p) ~= st.from
			if through and not player:GetAttribute("OnDuty") and not (st.cleared and os.clock() < st.cleared) and not player:GetAttribute("Cuffed") then
				say(p, L.Ran) -- blew straight through
				Protection.crime(player, "running the border checkpoint", "Checkpoint")
				Wanted.add(player, "Checkpoint", 1, Looks.masked(player))
			end
			st.from, st.cleared, st.told, st.still = nil, nil, nil, nil
		end
		if inside and not st.searching and not (st.cleared and os.clock() < st.cleared) and not player:GetAttribute("OnDuty") and Wanted.level(player) == 0 then
			if not st.told then
				st.told = true
				say(p, car and L.Stop or L.Walk)
			end
			local moving = (car and car.root.AssemblyLinearVelocity or root.AssemblyLinearVelocity).Magnitude > 2
			if moving then
				st.still = nil
			else
				st.still = st.still or os.clock()
				if os.clock() - st.still > 1.2 then
					st.still = nil
					task.spawn(function()
						local ok, err = pcall(search, player, car, st.from == "other")
						if not ok then -- never left stuck mid-search
							st.searching = false
							warn("Checkpoint search: " .. tostring(err))
						end
					end)
				end
			end
		end
	end
end

function Checkpoint.init()
	Players.PlayerRemoving:Connect(function(player)
		state[player] = nil
	end)
	task.spawn(function()
		template = {}
		for i = 1, #POSTS do
			local ok, model = pcall(Looks.npc, "Agent", 400 + i * 17, i == 2 and "her" or "him")
			template[i] = ok and model or nil
			task.wait(0.3)
		end
		local tick = 0
		while true do
			task.wait(0.25)
			tick += 1
			if tick % 8 == 0 then
				local ok, err = pcall(staff)
				if not ok then
					warn("Checkpoint staff: " .. tostring(err))
				end
			end
			local ok, err = pcall(watch)
			if not ok then
				warn("Checkpoint: " .. tostring(err))
			end
		end
	end)
end

return Checkpoint
