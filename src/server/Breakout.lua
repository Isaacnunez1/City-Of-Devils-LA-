--[[
	Breakout: bigger ways out of County than the drain (County.Breakout is the data).
	- The laundry truck: at County.Breakout.Laundry.Hours (the jail clock) a box truck backs up to the
	  dock in the block's north wall (JailBuilder J.laundry, spot TruckDock) and waits Stay seconds.
	  The "Climb in" prompt on the cart by the door (part CartBin) works only then, and only while
	  no CO can see you. In the cart you're under the sheets (player attribute Booked, so the screen
	  goes dark). At the gate they search the load: Search, Trustee or Fixed chance to find you.
	  Found: Adds seconds, and the hole (Jail.toHole "Escape"). Not found: Jail.escape (out, with
	  the crime Escape).
	- Help from outside: Nando's third answer, "Get my people out of County.", costs Price in cash
	  and sets jail.Fixed = "Laundry" on a crewmate (or friend) inside; they get a kite about it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local County = require(ReplicatedStorage.Shared.County)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Jail = require(script.Parent.Jail)
local Moderation = require(script.Parent.Moderation)
local Orgs = require(script.Parent.Orgs)
local Phone = require(script.Parent.Phone)
local Remotes = require(script.Parent.Remotes)
local Use = require(script.Parent.Use)

local B = County.Breakout.Laundry
local L = B.Lines

local Breakout = {}

local rng = Random.new()
local truck -- the model while it's at the dock
local hiding = {} -- [player] = true while they're in the cart

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function tellInside(text) -- only whoever's looked into the cart, or had it set up from outside
	for _, player in Players:GetPlayers() do
		local jail = Jail.inside(player)
		if jail and (jail.Cart or jail.Fixed == "Laundry") and not player:GetAttribute("InHole") then
			Remotes.notify(player, text)
		end
	end
end

-- The truck ------------------------------------------------------------------------------------------
local function arrive()
	local dock = Jail.spotsOf("TruckDock")[1]
	local asset = ServerStorage:FindFirstChild("CityAssets") and ServerStorage.CityAssets:FindFirstChild("BoxTruck")
	if truck or not dock or not asset then
		return
	end
	local body = asset:Clone()
	body.Anchored, body.CanCollide, body.CanQuery = true, false, false
	body.Name = "LaundryTruck"
	-- long side along z, back to the dock
	local long = body.Size.X > body.Size.Z and CFrame.Angles(0, math.pi / 2, 0) or CFrame.new()
	local parked = CFrame.new(dock.X, dock.Y + body.Size.Y / 2 + 0.05, dock.Z - math.max(body.Size.X, body.Size.Z) / 2 + 2) * long
	truck = body
	body.CFrame = parked * CFrame.new(0, 0, 0) + Vector3.new(0, 0, -120)
	body.Parent = workspace
	Remotes.WorldSound:FireAllClients("TruckHorn", body.Position)
	tellInside(L.Here)
	local started = os.clock()
	while true do -- backing up the track
		local t = math.min((os.clock() - started) / 8, 1)
		body.CFrame = parked + Vector3.new(0, 0, -120 * (1 - t) ^ 2)
		if t >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
	workspace:SetAttribute("LaundryTruck", true)
	task.wait(B.Stay)
	workspace:SetAttribute("LaundryTruck", nil)
	while next(hiding) do -- not with somebody still climbing in
		task.wait(1)
	end
	started = os.clock()
	while body.Parent do
		local t = math.min((os.clock() - started) / 6, 1)
		body.CFrame = parked + Vector3.new(0, 0, -140 * t * t)
		if t >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
	body:Destroy()
	truck = nil
end

-- Watches the jail clock for the truck's hours.
local function schedule()
	local last = Lighting.ClockTime
	while true do
		task.wait(1)
		local now = Lighting.ClockTime
		for _, hour in B.Hours do
			local crossed = (last < hour and now >= hour) or (last > now and (hour >= last or hour <= now)) -- (past midnight)
			if crossed and not truck then
				local anybody = false
				for _, player in Players:GetPlayers() do
					anybody = anybody or Jail.inside(player) ~= nil
				end
				if anybody then
					task.spawn(arrive)
				end
			end
		end
		last = now
	end
end

-- The cart --------------------------------------------------------------------------------------------
local function caught(player, why)
	hiding[player] = nil
	local root = rootOf(player)
	if root then
		root.Anchored = false
	end
	player:SetAttribute("Booked", nil)
	local jail = Jail.inside(player)
	if not jail then
		return
	end
	jail.Fixed = nil
	Jail.knock(player, -B.Adds)
	Remotes.notify(player, why)
	local guard = root and Jail.nearestGuard(root.Position)
	if guard then
		guard.person:say(pick(L.Caught))
	end
	Moderation.log("Jail", "Caught in the laundry cart", player)
	task.delay(1.5, function()
		if Jail.toHole then
			Jail.toHole(player, "Escape")
		else
			Jail.toCell(player)
		end
	end)
end

local function climbIn(player, bin)
	local jail = Jail.inside(player)
	if not jail or hiding[player] or player:GetAttribute("InHole") or player:GetAttribute("Visiting") or player:GetAttribute("Transfer") then
		return
	end
	if not workspace:GetAttribute("LaundryTruck") then
		jail.Cart = true
		Remotes.notify(player, L.NoTruck)
		return
	end
	local guard = Jail.watching(player)
	if guard then
		caught(player, L.Seen)
		return
	end
	hiding[player] = true
	Jail.quit(player)
	Dialog.close(player)
	Jail.move(player, bin.CFrame * CFrame.new(0, 0.6, 0))
	task.wait(0.3)
	local root = rootOf(player)
	if root then
		root.Anchored = true
	end
	player:SetAttribute("Booked", true)
	Remotes.notify(player, L.In)
	task.wait(5)
	if not hiding[player] or not Jail.inside(player) then
		return
	end
	Remotes.notify(player, L.Gate)
	task.wait(4)
	if not hiding[player] or not Jail.inside(player) then
		return
	end
	local chance = jail.Fixed == "Laundry" and B.Fixed or jail.Trustee and B.Trustee or B.Search
	if rng:NextNumber() < chance then
		caught(player, L.Found)
		return
	end
	Remotes.notify(player, L.Out)
	task.wait(B.Ride)
	hiding[player] = nil
	if not player.Parent or not Jail.inside(player) then
		return
	end
	root = rootOf(player)
	if root then
		root.Anchored = false
	end
	player:SetAttribute("Booked", nil)
	Jail.escape(player, "Out the back.", L.Escaped)
end

-- Help from outside: Nando pays off the driver ---------------------------------------------------------
local function fix(player)
	if Jail.inside(player) then
		return
	end
	local best, score
	for _, p in Players:GetPlayers() do
		local jail = p ~= player and Jail.inside(p)
		if jail then
			local ok, friend = pcall(p.IsFriendsWith, p, player.UserId)
			local s = Orgs.same(player, p) and 2 or (ok and friend) and 1 or 0
			if s > 0 and (not best or s > score) then
				best, score = p, s
			end
		end
	end
	if not best then
		Phone.text(player, "Nando", L.Nobody)
		return
	end
	local jail = Jail.inside(best)
	if jail.Fixed == "Laundry" then
		Phone.text(player, "Nando", L.Already)
		return
	end
	if Inventory.cash(player) < B.Price then
		Phone.text(player, "Nando", L.Short:format(B.Price))
		return
	end
	Inventory.takeCash(player, B.Price, "Nando: the laundry driver")
	jail.Fixed = "Laundry"
	Phone.text(player, "Nando", L.Done:format(best.DisplayName))
	Moderation.log("Jail", "Paid Nando to get " .. best.Name .. " out", player)
	task.delay(rng:NextNumber(10, 25), function()
		if best.Parent and Jail.inside(best) == jail then
			Remotes.notify(best, L.Kite)
		end
	end)
end

-- test hooks
Breakout.arrive = function()
	task.spawn(arrive)
end
Breakout.climb = function(player)
	local place = workspace.City:FindFirstChild("Jail")
	local bin = place and place:FindFirstChild("CartBin", true)
	if bin then
		task.spawn(climbIn, player, bin)
	end
end
Breakout.fix = fix
function Breakout.state(player)
	local jail = Jail.inside(player)
	return { truck = truck ~= nil, here = workspace:GetAttribute("LaundryTruck") == true, hiding = hiding[player] == true, fixed = jail and jail.Fixed or nil }
end

function Breakout.init()
	local prior = Phone.handlerOf("Nando")
	Phone.onAsk("Nando", function(player, index)
		if index == 3 then
			fix(player)
		elseif prior then
			prior(player, index)
		end
	end)
	task.spawn(function()
		local place = workspace:WaitForChild("City"):WaitForChild("Jail", 30)
		local bin = place and place:FindFirstChild("CartBin", true)
		if bin then
			local prompt = Use.prompt(bin, "Climb in", "Laundry cart", B.Hold)
			prompt.MaxActivationDistance = 6
			Use.on(prompt, bin, function(player)
				task.spawn(climbIn, player, bin)
			end)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		hiding[player] = nil
	end)
	task.spawn(schedule)
end

return Breakout
