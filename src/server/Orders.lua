--[[
	Orders: some buyers leave you their number. Now and then they text you what
	they need and where they are. Bring it before they get tired of waiting. The
	more you come through, the more they order.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Remotes = require(script.Parent.Remotes)
local Data = require(script.Parent.Data)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)
local Phone = require(script.Parent.Phone)
local People = require(script.Parent.People)
local Use = require(script.Parent.Use)

local Orders = {}

local active = {} -- [player] = { who, want, least, pay, door, address, deadline, person, done }
local nextAt = {} -- [player] = when somebody texts next
local rng = Random.new()

local function wait()
	return rng:NextNumber(Config.OrderEvery[1], Config.OrderEvery[2])
end

local function known(player)
	local data = Data.get(player)
	return data and data.Customers or {}
end

-- Somebody whose number you don't have yet.
function Orders.stranger(player)
	local choices = {}
	for who in Config.Customers do
		if not known(player)[who] then
			table.insert(choices, who)
		end
	end
	return choices[1] and choices[rng:NextInteger(1, #choices)]
end

function Orders.meet(player, who)
	local data = Data.get(player)
	if not data or data.Customers[who] then
		return false
	end
	data.Customers[who] = { N = 0 }
	Phone.add(player, who)
	Phone.text(player, who, Config.Customers[who].Hello)
	nextAt[player] = math.min(nextAt[player] or math.huge, os.clock() + wait() * 0.6)
	return true
end

local function finish(player, order)
	order.done = true
	if active[player] == order then
		active[player] = nil
		nextAt[player] = os.clock() + wait()
	end
	Remotes.Waypoint:FireClient(player, nil, Config.Contacts[order.who].Name)
	if order.prompt then
		order.prompt:Destroy()
	end
end

local function handOver(player, order)
	if order.done or not order.person:alive() then
		return
	end
	local person = order.person
	if Goods.count(Inventory.goods(player), "Can") == 0 then
		person:say("Where's it at? You came empty?")
		return
	end
	if require(script.Parent.Wanted).copSees(player) then
		person:say("Not with that cop looking. Wait.")
		return
	end
	local sold, money = require(script.Parent.Corner).sellCans(player, order.want, order.least, order.pay)
	if sold == 0 then
		person:say("I said " .. order.least .. " octane. Go get the good stuff.")
		return
	end
	order.want -= sold
	Inventory.addCash(player, money, "Delivered " .. sold .. " cans to " .. order.who, "crime")
	Protection.crime(player, "delivered Redline", "Redline")
	if order.want > 0 then
		person:say("That's only " .. sold .. ". Bring me the rest.")
		order.prompt.ActionText = "Hand over " .. order.want .. (order.want == 1 and " can" or " cans")
		return
	end
	local record = known(player)[order.who]
	if record then
		record.N += 1
	end
	person:say("My guy. Hit you up next time.")
	finish(player, order)
	person:leave()
end

-- They come outside when you're getting close.
local function comeOut(player, order)
	local front = order.door.CFrame * CFrame.new(1.5, 0, -7)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { workspace.Homes, workspace.People }
	local floor = workspace:Raycast(Vector3.new(front.X, order.door.Position.Y + 1, front.Z), Vector3.new(0, -14, 0), params)
	local person = People.make(floor and floor.Position or Vector3.new(front.X, 0.6, front.Z), Config.Customers[order.who].Looks)
	if order.done then
		person:remove()
		return
	end
	order.person = person
	person:face((front * CFrame.new(0, 0, -10)).Position)
	local prompt = Use.first(Use.prompt(person.root, "Hand over " .. order.want .. (order.want == 1 and " can" or " cans"), Config.Contacts[order.who].Name, 0.8))
	prompt.Parent = nil
	prompt:SetAttribute("OnlyFor", player.UserId)
	CollectionService:AddTag(prompt, "Private")
	prompt.Parent = person.root
	order.prompt = prompt
	Use.on(prompt, person.root, function(who)
		if who == player then
			handOver(player, order)
		end
	end)
	person.onScare = function()
		if not order.done then
			Phone.text(player, order.who, "They shooting out here. Forget it, I'm gone.")
			finish(player, order)
		end
	end
	person.onFall = function()
		local data = Data.get(player)
		if data then -- nobody texts you from the ground
			data.Customers[order.who] = nil
			Phone.remove(player, order.who)
		end
		finish(player, order)
	end
end

-- Anything to sell? Nobody asks somebody who's got nothing.
local function stocked(player)
	if Goods.count(Inventory.goods(player), "Can") > 0 then
		return true
	end
	local data = Data.get(player)
	for _, home in data and data.Homes or {} do
		for _, record in home.Machines or {} do
			local s = record.S or {}
			if record.K == "CanningBench" and ((s.Out or 0) > 0 or (s.In or 0) > 0) or s.Items and Goods.count(s.Items, "Can") > 0 then
				return true
			end
		end
	end
	return false
end

local function order(player, forced)
	local choices = {}
	for who in known(player) do
		if forced or Phone.ready(player, who) then
			table.insert(choices, who)
		end
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if #choices == 0 or not root or active[player] then
		return false
	end
	local who = choices[rng:NextInteger(1, #choices)]
	local doors = {}
	for _, door in workspace.Homes:GetChildren() do
		local far = (door.Position - root.Position).Magnitude
		if far > 90 and door.Position.Y < 6.5 and door:GetAttribute("Size") ~= "Warehouse" and not door:GetAttribute("Out") then -- ground floor
			table.insert(doors, door)
		end
	end
	if #doors == 0 then
		return false
	end
	local door = doors[rng:NextInteger(1, #doors)]
	local loyal = math.min(known(player)[who].N, 10)
	local info = Config.Customers[who]
	local made = {
		who = who, door = door, address = door:GetAttribute("Address"),
		want = rng:NextInteger(2, 4 + math.floor(loyal / 3)), least = info.Octane,
		pay = math.floor(info.Pay * (1 + loyal * 0.02) + 0.5), deadline = os.clock() + Config.OrderSeconds,
	}
	local words = ("Need %d cans%s. $%d each if it's 90 octane. I'm at %s."):format(made.want, made.least > 0 and (", " .. made.least .. " or better") or "", made.pay, made.address)
	if forced then
		Phone.text(player, who, words)
	elseif not Phone.offer(player, who, words) then
		return false
	end
	active[player] = made
	Remotes.Waypoint:FireClient(player, door.Position, Config.Contacts[who].Name, Config.OrderSeconds, "light")
	return true
end

function Orders.setup(player)
	nextAt[player] = os.clock() + wait()
end

function Orders.cleanup(player)
	local current = active[player]
	if current then
		current.done = true
		if current.person then
			current.person:leave()
		end
	end
	active[player], nextAt[player] = nil, nil
end

function Orders.init()
	table.insert(Phone.working, function(player)
		local current = active[player]
		return current ~= nil and current.person ~= nil -- they're outside waiting for you
	end)
	for who in Config.Customers do
		Phone.onAsk(who, function(player)
			local current = active[player]
			if current and current.who == who then
				Phone.text(player, who, ("Still waiting. %s, %d cans."):format(current.address, current.want))
				Remotes.Waypoint:FireClient(player, current.door.Position, Config.Contacts[who].Name, math.max(current.deadline - os.clock(), 10), "light")
			elseif current then
				Phone.text(player, who, "Nah, I'm good.")
			elseif rng:NextNumber() < 0.5 then
				Phone.text(player, who, "Let me see.")
				task.delay(rng:NextNumber(4, 10), function()
					if player.Parent and not active[player] then
						order(player, true)
					end
				end)
			else
				Phone.text(player, who, "I'm good for now. I'll hit you.")
			end
		end)
	end
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				local current = active[player]
				if current and not current.done then
					if now > current.deadline then
						if current.person then -- (you never showed up at all: they just stop waiting)
							Phone.text(player, current.who, "Too slow. I got it somewhere else.")
						end
						local record = known(player)[current.who]
						if record then
							record.N = math.max(record.N - 1, 0)
						end
						finish(player, current)
						if current.person then
							current.person:leave()
						end
					elseif not current.person and not current.coming and Use.alive(player) and Use.near(player, current.door, 120) then
						current.coming = true
						task.spawn(comeOut, player, current)
					end
				elseif nextAt[player] and now > nextAt[player] then
					nextAt[player] = now + wait()
					if not stocked(player) or not order(player) then
						nextAt[player] = now + 10 -- not a good time: try again soon
					end
				end
			end
		end
	end)
end

-- For testing from Studio.
Orders.force = function(player)
	return order(player, true)
end

return Orders
