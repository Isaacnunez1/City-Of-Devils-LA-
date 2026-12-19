--[[
	Fausto: the buyer on the other side of the border (the owner, Dec 17: "a client in Mexico is the one
	that contacts you when he needs more product ... he's waiting for you in some shady alley and you hand
	him the goods ... he hands you a load of cash that you have to smuggle back").

	Once you're in the business (you know Chuy, or you're carrying cans) he texts you out of nowhere, then
	every so often asks for a number of cans with a deadline. He waits in the alley behind the shops on the
	other side (Smuggle.Alley, built by L.alley). Hand them over there for Smuggle.Pay a can, three times
	the city, in cash: that cash still has to get back through the checkpoint (Server.Checkpoint).
	Drone drops (Server.Drones) count toward his order too, at the drone's own pay.
	Saved as data.Fausto = { Next, Order = { N, Left, Until } } (os.time()).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Goods = require(ReplicatedStorage.Shared.Goods)
local Smuggle = require(ReplicatedStorage.Shared.Smuggle)
local Data = require(script.Parent.Data)
local Inventory = require(script.Parent.Inventory)
local Moderation = require(script.Parent.Moderation)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Supplier = require(script.Parent.Supplier)
local TruckRun = require(script.Parent.TruckRun)
local Use = require(script.Parent.Use)

local Fausto = {}

local L = Smuggle.Lines
local V3 = Vector3.new
local FLAT = V3(1, 0, 1)
local SEED = 7311 -- always the same face and clothes
local NEAR = 260
local rng = Random.new()
local person -- his body, while somebody with an order is close

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function recordOf(player)
	local data = Data.get(player)
	if not data then
		return nil
	end
	data.Fausto = data.Fausto or {}
	return data.Fausto
end

local function carrying(player)
	local count = 0
	for _, entry in Inventory.goods(player) do
		if entry.K == "Can" then
			count += entry.N
		end
	end
	return count
end

local function inBusiness(player)
	return not Protection.isProtected(player) and (Phone.has(player, "Supplier") or carrying(player) > 0)
end

local function showWay(player)
	Remotes.Waypoint:FireClient(player, Smuggle.Alley + V3(0, 3, 0), "Fausto", 900, "light")
end

local function done(f)
	f.Order = nil
	f.Next = os.time() + rng:NextInteger(Smuggle.Every[1], Smuggle.Every[2])
end

local function newOrder(player, f)
	local want = rng:NextInteger(Smuggle.Want[1], Smuggle.Want[2])
	if not Phone.offer(player, "Fausto", pick(L.Order):format(want)) then
		return -- not now: think() tries again
	end
	f.Order = { N = want, Left = want, Until = os.time() + Smuggle.Within }
	showWay(player)
end

-- Every so often, for each player: first contact, new orders, orders running out.
local function think(player)
	local f = recordOf(player)
	if not f then
		return
	end
	local now = os.time()
	if f.Order then
		if now > f.Order.Until then
			if f.Order.Left < f.Order.N then
				Phone.later(player, "Fausto", L.Late, "Fausto")
			end
			done(f)
		end
		return
	end
	if not inBusiness(player) or not Phone.has(player, "Fausto") then -- he only writes people he's met
		return
	end
	if not f.Next then
		f.Next = now + Smuggle.First
	elseif now >= f.Next then
		newOrder(player, f)
	end
end

-- You walked into his alley, or somebody sent you (Server.Primer).
function Fausto.meet(player)
	if inBusiness(player) and Phone.add(player, "Fausto") then
		Phone.later(player, "Fausto", L.Hello, "Fausto")
		return true
	end
	return false
end

-- The hand-off ------------------------------------------------------------------------------------
local function handOver(player)
	local f = recordOf(player)
	if not f or not f.Order then
		person:say(Fausto.meet(player) and L.Met or pick(L.Idle))
		return
	end
	local cans = {}
	for _, entry in Inventory.goods(player) do
		if entry.K == "Can" then
			table.insert(cans, { key = Goods.key(entry), N = entry.N, Q = entry.Q or 90 })
		end
	end
	table.sort(cans, function(a, b)
		return a.Q > b.Q
	end)
	local left, given, pay = f.Order.Left, 0, 0
	for _, stack in cans do
		local n = math.min(stack.N, left - given)
		if n > 0 and Inventory.takeGoods(player, stack.key, n) then
			given += n
			pay += Supplier.canPrice(Smuggle.Pay, stack.Q) * n
		end
	end
	if given == 0 then
		person:say(L.Nothing)
		return
	end
	person.model:SetAttribute("Act", "Carry")
	task.delay(2.5, function()
		if person and person.model.Parent then
			person.model:SetAttribute("Act", "Arms")
		end
	end)
	Inventory.addCash(player, pay, "Fausto", "crime")
	Moderation.log("Border", ("Sold %d cans to Fausto for $%d"):format(given, pay), player)
	f.Order.Left -= given
	if f.Order.Left <= 0 then
		person:say(pick(L.Paid))
		done(f)
	else
		person:say(L.Short .. " " .. f.Order.Left .. " more.")
	end
end

local function needed()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and ((root.Position - Smuggle.Alley) * FLAT).Magnitude < NEAR then
			return true
		end
	end
	return false
end

local function body()
	local want = needed()
	if want and not (person and person:alive() and person.model.Parent) then
		local ok, made = pcall(People.make, Smuggle.Alley + V3(0, 3, 0), SEED, "him")
		if not ok or not made then
			return
		end
		person = made
		person.model:SetAttribute("Act", "Arms")
		local root = person.root
		task.delay(1, function()
			if person == made then
				made:face(Smuggle.Alley + V3(0, 0, 10)) -- looking down the alley to the street
			end
		end)
		local prompt = Use.first(Use.prompt(root, "Talk", "Fausto", 0.4))
		prompt.MaxActivationDistance = 6
		Use.on(prompt, root, function(player)
			if person == made then
				made:face(player.Character.HumanoidRootPart.Position)
				local f = recordOf(player)
				if f and f.Order and carrying(player) > 0 then
					made:say(pick(L.Waiting))
					task.wait(1.2)
				end
				if person == made then
					handOver(player)
				end
			end
		end)
	elseif not want and person then
		if person.model.Parent then
			person.model:Destroy()
		end
		person = nil
	end
end

-- Drone drops count toward his order (Server.Drones pays for them).
function Fausto.dropped(player, count)
	local f = recordOf(player)
	if f and f.Order and count > 0 then
		f.Order.Left -= count
		Phone.text(player, "Fausto", L.Drone .. (f.Order.Left > 0 and " " .. f.Order.Left .. " more." or ""))
		if f.Order.Left <= 0 then
			done(f)
		end
	end
end

function Fausto.init()
	Phone.onAsk("Fausto", function(player, index)
		local f = recordOf(player)
		if index == 1 then
			local drums = TruckRun.status(player)
			if f and f.Order then
				Phone.text(player, "Fausto", ("%d cans. You've got %d minutes."):format(f.Order.Left, math.max(1, math.floor((f.Order.Until - os.time()) / 60))) .. (drums and " " .. drums or ""))
			else
				Phone.text(player, "Fausto", drums and drums:gsub("^And ", "") or "Nothing right now. I'll text you.")
			end
		elseif not (f and f.Order) and TruckRun.where(player) then
			return
		else
			Phone.text(player, "Fausto", "The alley behind the shops, my side of the line. Come through the checkpoint like everybody else.")
			showWay(player)
		end
	end)
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(think, player)
				if not ok then
					warn("Fausto: " .. tostring(err))
				end
			end
			for _ = 1, 10 do
				task.wait(2)
				local ok, err = pcall(body)
				if not ok then
					warn("Fausto body: " .. tostring(err))
				end
			end
		end
	end)
end

return Fausto
