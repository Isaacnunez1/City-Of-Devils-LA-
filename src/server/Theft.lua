--[[
	Theft: other people's cars. A few strangers' cars are always parked around the
	neighborhood. Jimmy the lock, hotwire it, and it's yours until somebody stops you.

	  * The alarm might go off. Then the block hears it and somebody calls it in.
	  * Every car has a tracker. While it's alive the police hear where the car is
	    (and so does the owner, if it's a player's). Nando on Rust St pays full price
	    for a car that's still hot off the street, less once the plates are known.
	  * A player's car that gets stripped isn't gone: Ray can put it back together
	    for part of the price, and whatever was in the trunk is still there.
	The numbers are in Shared.Motors.Hot.
]]

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local County = require(ReplicatedStorage.Shared.County)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Motors = require(ReplicatedStorage.Shared.Motors)
local Styles = require(ReplicatedStorage.Shared.Styles)
local Smuggle = require(ReplicatedStorage.Shared.Smuggle)
local Cars = require(script.Parent.Cars)
local Data = require(script.Parent.Data)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Moderation = require(script.Parent.Moderation)
local Orgs = require(script.Parent.Orgs)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Territory = require(script.Parent.Territory)
local Use = require(script.Parent.Use)
local Wanted = require(script.Parent.Wanted)

local Theft = {}

local Hot = Motors.Hot
local rng = Random.new()
local strangers = {} -- [car] = when it was parked
local nando, pad -- the person, and the part a car has to stand on
local stripping = false
local order = { kind = "Sedan", until_ = 0 }

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function plain(car)
	return car.def.Plain
end

-- Strangers' cars ------------------------------------------------------------------------
local GLOVEBOX = { "Water", "Chips", "Bandage", "Flashlight", "Soda", "EmptyCan", "Cookies", "EnergyDrink" }
local function kindOfCar()
	local roll = rng:NextNumber()
	for _, kind in Hot.Kinds do
		roll -= Hot.Mix[kind] or 0
		if roll <= 0 then
			return kind
		end
	end
	return "Beater"
end
Theft.kind = kindOfCar

local function nearest(position)
	local best = math.huge
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			best = math.min(best, (root.Position - position).Magnitude)
		end
	end
	return best
end

-- Somebody's car, with whatever they left in it. No look = any style of that kind (Shared.Styles).
local function make(kind, spot, tint, look)
	if not look and type(tint) ~= "string" then
		look = Styles.pick(rng, kind)
	end
	local trunk = { Items = {}, Cash = rng:NextNumber() < 0.3 and rng:NextInteger(6, 60) or 0, Guns = {} }
	for _ = 1, rng:NextInteger(0, 3) do
		Goods.add(trunk.Items, pick(GLOVEBOX), 1)
	end
	return Cars.spawn(nil, { Id = HttpService:GenerateGUID(false), Kind = kind, Tint = tint or rng:NextInteger(1, #Motors.Kinds[kind].Tints), Look = look, Trunk = trunk }, spot)
end
Theft.make = make

function Theft.adopt(car, junk) -- it stays where it is, like any other parked car. Junk = towed as soon as nobody's around
	strangers[car] = os.clock() - (junk and Hot.Stay or rng:NextNumber(0, Hot.Stay * 0.7))
end

-- The cars the city was built with turn into real ones you can take.
local PROPS = { Beater1 = { "Beater", 1 }, Beater2 = { "Beater", 2 }, Beater3 = { "Beater", 3 }, Beater4 = { "Beater", 4 }, Beater5 = { "Beater", 5 }, Pickup1 = { "Pickup", 1 }, Pickup2 = { "Pickup", 2 }, BoxTruck = { "Box", 1 } }
local function wakeUp()
	for _, prop in workspace.City:GetDescendants() do
		if prop:IsA("Model") and (prop.Name == "ParkedCar" or prop.Name == "BoxTruck") then
			local body = prop:FindFirstChildWhichIsA("MeshPart")
			local what = body and PROPS[body.Name]
			if what then
				local spot = body.CFrame * CFrame.new(0, -Motors.Kinds[what[1]].Body[2], 0)
				prop:Destroy()
				Theft.adopt(make(what[1], spot, what[2]))
				task.wait()
			end
		end
	end
end

-- The cars parked along every curb are scenery (hundreds of real cars would be too much for the
-- server). Walk up to one and it turns into a real car you can break into; once everybody's gone
-- and nobody touched it, it goes back to being scenery. If somebody took it, the spot stays empty.
local CURB = { -- body mesh -> what it is
	Beater1 = { "Beater", 1 }, Beater2 = { "Beater", 2 }, Beater3 = { "Beater", 3 }, Beater4 = { "Beater", 4 }, Beater5 = { "Beater", 5 },
	Pickup1 = { "Pickup", 1 }, Pickup2 = { "Pickup", 2 },
	Car1 = { "Sedan" }, Car2 = { "Sedan" }, Car3 = { "Sedan" }, Car4 = { "Sedan" }, Car7 = { "Sedan" }, Car8 = { "Sedan" }, Car5 = { "Suv" }, Car6 = { "Suv" },
}
local CELL = 60
local curbGrid = {} -- ["x,z"] = { prop models }
local awake = {} -- [car] = { prop, parent, quiet }
local awakeCount = 0
local function curbCars()
	for _, prop in workspace.City:GetDescendants() do
		if prop:IsA("Model") and prop.Name == "CurbCar" then
			local body = prop:FindFirstChildWhichIsA("MeshPart", true)
			if body and (prop:GetAttribute("Style") or CURB[body.Name]) then
				local p = body.Position
				local key = math.floor(p.X / CELL) .. "," .. math.floor(p.Z / CELL)
				curbGrid[key] = curbGrid[key] or {}
				table.insert(curbGrid[key], prop)
			end
		end
	end
end
local function wake(prop)
	local body = prop:FindFirstChildWhichIsA("MeshPart", true)
	local style = Styles.read(prop:GetAttribute("Style"))
	local what = style and { style.Kind, 1 } or body and CURB[body.Name]
	if not what then
		return
	end
	local def = Motors.Kinds[what[1]]
	local spot = style and prop:GetPivot() or body.CFrame * CFrame.new(0, -body.Size.Y / 2, 0) -- the ground under it: Cars.spawn stands it up from there
	local parent = prop.Parent
	prop.Parent = nil
	local ok, car = pcall(make, what[1], spot, what[2] or rng:NextInteger(1, #def.Tints), style and prop:GetAttribute("Style") or not what[2] and body.Name or nil)
	if not ok or not car then
		prop.Parent = parent
		return
	end
	awake[car] = { prop = prop, parent = parent, quiet = 0 }
	awakeCount += 1
end
local function curbTick()
	local Curb = Hot.Curb
	for car, a in awake do -- back to sleep, or gone for good
		if car.gone or car.holder or car.model:GetAttribute("Open") or car.model:GetAttribute("Smashed") then
			awake[car], awakeCount = nil, awakeCount - 1
			a.prop:Destroy()
			if not car.gone then
				strangers[car] = os.clock() -- somebody's been at it: from now on it's any stranger's car
			end
		elseif nearest(car.root.Position) > Curb.Sleep and not Cars.busy(car) then
			a.quiet += 1
			if a.quiet >= Curb.Quiet then
				awake[car], awakeCount = nil, awakeCount - 1
				Cars.remove(car)
				a.prop.Parent = a.parent
			end
		else
			a.quiet = 0
		end
	end
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and awakeCount < Curb.Most then
			local p = root.Position
			for i = math.floor((p.X - Curb.Wake) / CELL), math.floor((p.X + Curb.Wake) / CELL) do
				for j = math.floor((p.Z - Curb.Wake) / CELL), math.floor((p.Z + Curb.Wake) / CELL) do
					local list = curbGrid[i .. "," .. j]
					for k = #(list or {}), 1, -1 do
						local prop = list[k]
						if not prop.Parent then -- awake, or taken
							continue
						end
						local body = prop:FindFirstChildWhichIsA("MeshPart", true)
						if body and (body.Position - p).Magnitude < Curb.Wake and awakeCount < Curb.Most then
							wake(prop)
						end
					end
				end
			end
		end
	end
end

local function leaveOne(kind, near)
	kind = kind or kindOfCar()
	for _ = 1, 8 do
		local spot = Cars.free(near or Vector3.new(rng:NextNumber(-200, 200), 0, rng:NextNumber(-200, 200)), kind)
		if near or nearest(spot.Position) > 70 then -- not out of thin air in front of somebody
			local car = make(kind, spot)
			strangers[car] = os.clock()
			return car
		end
	end
	return nil
end
Theft.leaveOne = leaveOne

-- Locks, wires and the alarm ----------------------------------------------------------------
local function alarm(car)
	if (car.alarm or 0) > os.clock() then
		return
	end
	car.alarm = os.clock() + Hot.Blare
	Wanted.call(car.root.Position)
	People.danger(car.root.Position, 24, true)
	task.spawn(function()
		local lights = {}
		for _, item in car.root:GetDescendants() do
			if item:IsA("Light") then
				table.insert(lights, item)
			end
		end
		local beat = 0
		while not car.gone and car.alarm > os.clock() do
			if beat % 8 == 0 then
				Remotes.WorldSound:FireAllClients("CarAlarm", car.root.Position)
			end
			beat += 1
			for _, light in lights do
				light.Enabled = beat % 2 == 1
			end
			task.wait(0.45)
		end
	end)
end

-- They're holding the prompt: how long they really held it, and the noise it makes.
local function working(prompt, part, sound, every)
	local began = {}
	prompt.PromptButtonHoldBegan:Connect(function(who)
		local at = os.clock()
		began[who] = at
		while began[who] == at and who.Parent and os.clock() - at < prompt.HoldDuration do
			Remotes.WorldSound:FireAllClients(sound, part.Position)
			task.wait(every)
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(who)
		local at = began[who]
		task.delay(0.3, function()
			if began[who] == at then
				began[who] = nil
			end
		end)
	end)
	return function(who)
		local held = began[who] and os.clock() - began[who] or 0
		began[who] = nil
		return held >= prompt.HoldDuration * 0.85
	end
end

local function canSteal(who, car)
	if Cars.mine(who, car) or car.seats[1].who or car.npc or car.armored or car.strip or car.gone or Cars.speedOf(car) > 4 then
		return false
	elseif car.owner and Protection.isProtected(car.owner) then
		Remotes.notify(who, "Won't budge.") -- new players keep their cars
		return false
	elseif (car.record.Hurt or 0) >= 100 then
		Remotes.notify(who, "That one's not going anywhere.")
		return false
	end
	return true
end

local function hotwired(who, car, keys) -- keys: taken off the driver, the key's still in it (no wires hanging)
	car.holder, car.alarm = who, 0
	if not keys then
		car.record.Wired = true -- the plastic off the column and the wires out: anybody looking in can tell
		car.model:SetAttribute("Wired", true)
	end
	car.tracker = os.clock() + Hot.Tracker
	car.ping = os.clock() + Hot.Ping
	car.model:SetAttribute("Tracked", workspace:GetServerTimeNow() + Hot.Tracker)
	car.model:SetAttribute("Holder", who.UserId)
	Moderation.log("Cars", who.Name .. " stole " .. (car.owner and car.owner.Name .. "'s " or "a ") .. plain(car), who)
	Cars.getIn(who, car, 1)
	if car.def.Police then
		Protection.crime(who, "took a police car", "PoliceCar")
		Wanted.add(who, "PoliceCar") -- they know exactly where that one is
	elseif pad then
		Remotes.Waypoint:FireClient(who, pad.Position, "Nando", 240)
		if not Phone.has(who, "Nando") then
			Remotes.notify(who, "There's a guy on Rust St who buys cars. Doesn't ask whose.")
		end
	end
	if car.owner then
		Remotes.notify(car.owner, "Somebody's driving off with your " .. plain(car) .. ".")
		Cars.say(car.owner, "Your tracker's moving and it isn't you. I put it on your map. Hurry up.")
		Remotes.Waypoint:FireClient(car.owner, car.root.Position, "Your " .. plain(car), 60)
	end
end

Theft.take = hotwired
Cars.take = hotwired -- a car taken off a player behind the wheel (Server.Cars)

Cars.lock = function(car, jimmy, wire, part)
	local jimmied, wired = working(jimmy, part, "Pry", 1.3), working(wire, part, "Gear", 0.7)
	Use.on(jimmy, part, function(who)
		if not jimmied(who) or car.model:GetAttribute("Open") or not canSteal(who, car) then
			return
		end
		-- a lockpick if they have one: quiet, and no glass. Otherwise the elbow goes through the window
		local picked = Goods.count(Inventory.goods(who), "Lockpick") > 0
		car.model:SetAttribute("Open", true)
		if picked then
			Remotes.WorldSound:FireAllClients("CarDoor", part.Position)
			if rng:NextNumber() < Hot.PickBreaks * (who:GetAttribute("ReadLocks") and 0.5 or 1) then -- the locks book (Server.Tables)
				Inventory.takeGoods(who, "Lockpick", 1)
				Remotes.notify(who, "The pick snapped in the lock. Door's open, though.")
			end
		else
			car.record.Smashed = true
			car.model:SetAttribute("Smashed", true)
			Remotes.WorldSound:FireAllClients("Glass", part.Position)
			People.danger(part.Position, 14, true)
		end
		Protection.crime(who, "broke into a car", car.def.Police and "PoliceCar" or "CarTheft")
		if rng:NextNumber() < (picked and Hot.PickAlarm or Hot.Alarm) then
			alarm(car)
			Remotes.notify(who, "The alarm! Get it started or get out of here.")
		end
		if car.owner then
			Remotes.notify(car.owner, "Somebody's messing with your " .. plain(car) .. ".")
		end
		task.delay(90, function() -- nobody took it: it locks again
			if not car.gone and not car.holder then
				car.model:SetAttribute("Open", nil)
			end
		end)
	end)
	Use.on(wire, part, function(who)
		if wired(who) and car.model:GetAttribute("Open") and canSteal(who, car) then
			local keys = car.model:GetAttribute("Keys") -- the driver got out to fight and left them in it (Server.Traffic)
			car.model:SetAttribute("Keys", nil)
			hotwired(who, car, keys)
		end
	end)
end

-- Burning Redline where a cop can see it. Only matters if they're looking.
Cars.boosted = function(player)
	if not Protection.isProtected(player) and Wanted.copSees(player) then
		Wanted.add(player, "Racing")
	end
end

-- The tracker ------------------------------------------------------------------------------------
local function follow(car, now)
	local driver = car.seats[1].who
	local thief = driver and driver ~= car.owner and not Orgs.same(driver, car.owner or driver) and driver or driver == car.holder and driver
	if car.owner and driver == car.owner then -- got it back
		car.holder, car.tracker = nil, nil
		for _, name in { "Tracked", "Open", "Holder" } do
			car.model:SetAttribute(name, nil)
		end
		return
	end
	if car.tracker and now > car.tracker then
		car.tracker = nil
		car.model:SetAttribute("Tracked", nil)
		if car.holder and car.holder.Parent then
			Remotes.notify(car.holder, "The tracker's dead. So is the price: every cop has the plates by now.")
		end
	end
	if car.tracker and now > car.ping then
		car.ping = now + Hot.Ping
		if car.owner then
			Remotes.Waypoint:FireClient(car.owner, car.root.Position, "Your " .. plain(car), Hot.Ping + 4)
		end
		if not car.strip then
			Wanted.call(car.root.Position)
		end
	end
	if thief and Cars.speedOf(car) > 5 and Wanted.copSees(thief) then
		Protection.crime(thief, "was driving a stolen car", "Stolen")
	end
end

-- Nando ---------------------------------------------------------------------------------------------
local function wanting()
	if os.clock() > order.until_ then
		order.kind = rng:NextNumber() < 0.5 and "Van" or rng:NextNumber() < 0.5 and "Suv" or "Sedan"
		order.until_ = os.clock() + rng:NextNumber(300, 540)
	end
	return order.kind
end

local function runs(player) -- does their organization have this block
	return Territory.owner(Hoods.at(pad.Position)) ~= nil and Territory.owner(Hoods.at(pad.Position)) == Orgs.of(player)
end

local function worth(player, car)
	local range = Hot.Pay[car.record.Kind]
	if not range then
		return nil
	end
	car.worth = car.worth or rng:NextInteger(range[1], range[2])
	local pay = car.owner and range[1] or car.worth -- never worth more than it costs to fix: no insurance jobs
	if not car.tracker then
		pay *= Hot.Cold
	end
	if not car.owner and car.record.Kind == wanting() then
		pay *= Hot.Order
	end
	pay *= 1 - Hot.Bent * (car.record.Hurt or 0) / 100
	if runs(player) then
		pay *= Hot.Turf
	end
	return math.floor(pay / 5) * 5
end

local function nandoSays(line)
	Remotes.Say:FireAllClients(nando, line)
end

local function parked(player) -- what they brought
	local own
	for _, car in Cars.all do
		local spot = pad.CFrame:PointToObjectSpace(car.root.Position)
		if not car.strip and math.abs(spot.X) < pad.Size.X / 2 and math.abs(spot.Z) < pad.Size.Z / 2 then
			if car.holder and Cars.mine(player, car) and (player == car.holder or Orgs.same(player, car.holder)) then
				return car
			elseif car.owner and Cars.mine(player, car) then
				own = car
			end
		end
	end
	return nil, own
end

local function wheelless(car) -- what's left when he's done
	local model = car.model
	local shell = Instance.new("Model")
	shell.Name = "Shell"
	local body = model.Body:Clone()
	for _, item in body:GetDescendants() do
		if item:IsA("WeldConstraint") then
			item:Destroy()
		end
	end
	body.Anchored = true
	body.SurfaceAppearance.Color = body.SurfaceAppearance.Color:Lerp(Color3.fromRGB(70, 62, 56), 0.55)
	body.Parent = shell
	shell.Parent = workspace.ChopShop
	return shell, body
end

local function goTo(cf) -- he walks over to it, and back
	local root, humanoid = nando.HumanoidRootPart, nando:FindFirstChildOfClass("Humanoid")
	local goal = CFrame.new(cf.X, root.Position.Y, cf.Z) * cf.Rotation
	root.Anchored = false
	humanoid.WalkSpeed = 5
	humanoid:MoveTo(goal.Position)
	local since = os.clock()
	while os.clock() - since < 3 and ((root.Position - goal.Position) * Vector3.new(1, 0, 1)).Magnitude > 0.7 do
		task.wait()
	end
	root.Anchored = true
	root.CFrame = goal
end

local function strip(player, car, pay)
	stripping = true
	car.strip = true
	car.model:SetAttribute("Strip", true)
	local root, model, record, owner = car.root, car.model, car.record, car.owner
	root.Anchored = true
	nandoSays(pick(Hot.Nando.Start))
	local radius = car.def.Wheel[2]
	local home = nando.HumanoidRootPart.CFrame
	goTo(pad.CFrame * CFrame.new(5, 0, -5.2) * CFrame.Angles(0, math.pi / 2, 0))
	local low = root.CFrame * CFrame.new(0, -(radius * 1.15), 0) * CFrame.Angles(0, 0, math.rad(1.6))
	nando:SetAttribute("Act", "Push")
	local step = Hot.Strip / 5
	for i = 1, 4 do
		for _ = 1, 2 do
			Remotes.WorldSound:FireAllClients("Wrench", root.Position)
			task.wait(step / 2)
		end
		local wheel = model:FindFirstChild("Wheel" .. i)
		if wheel then
			wheel:Destroy()
		end
		Remotes.WorldSound:FireAllClients("HitMetal", root.Position)
	end
	if car.gone then -- the owner left the game halfway through
		nando:SetAttribute("Act", nil)
		goTo(home)
		stripping = false
		return
	end
	TweenService:Create(root, TweenInfo.new(0.5, Enum.EasingStyle.Bounce), { CFrame = low }):Play()
	task.wait(0.3)
	Remotes.WorldSound:FireAllClients("Scrape", root.Position)
	task.wait(step - 0.3)
	nando:SetAttribute("Act", nil)
	task.spawn(goTo, home)
	if not car.gone then
		local shell, body = wheelless(car)
		strangers[car] = nil
		if owner and owner.Parent then
			record.Wrecked = true -- the trunk stays with the record: nothing in it is lost
			record.Fuel = 0
			Cars.say(owner, ("Found your %s. Parts of it. $%d and I put it back together. Your stuff's still in the trunk."):format(plain(car), Cars.fee(record)))
		end
		Cars.remove(car)
		task.spawn(function()
			local since = os.clock()
			while os.clock() - since < Hot.Shell and nearest(body.Position) < 90 do
				task.wait(2)
			end
			shell:Destroy()
			stripping = false
		end)
	else
		stripping = false
	end
	if player.Parent then
		if player:GetAttribute("NumberTito") then -- a number from County (Server.Inside)
			pay = math.floor(pay * (1 + County.Inside.Favors.Tito.More))
		end
		Inventory.addCash(player, pay, "Stripped a " .. plain(car), "crime")
		Moderation.log("Cars", ("%s sold a stolen %s for $%d"):format(player.Name, plain(car), pay), player)
		nandoSays(pick(Hot.Nando.Done))
		Remotes.WorldSound:FireAllClients("Coins", nando:GetPivot().Position)
		if Phone.add(player, "Nando") then
			task.delay(5, Phone.text, player, "Nando", Hot.Nando.First)
		end
	end
end

-- Your own car on his pad: he'll build a hidden compartment into it (Shared.Smuggle), or a bigger one.
local function compartment(player, car)
	local torso = nando.HumanoidRootPart
	local sizes = Smuggle.Compartments
	local level = car.record.Stash and car.record.Stash.Level or 0
	if level >= #sizes then
		nandoSays(Smuggle.Lines.Best)
		return
	end
	local choices = {}
	local prices = {}
	for l = level + 1, #sizes do
		prices[l] = sizes[l].Price - (level > 0 and math.floor(sizes[level].Price / 2) or 0) -- what's there already counts for half
		table.insert(choices, { "build" .. l, ("%s. Holds %d lb. $%d"):format(sizes[l].Name, sizes[l].Holds, prices[l]) })
	end
	table.insert(choices, { "leave", "Not now" })
	local line = level == 0 and "Yours, huh. I don't take those apart. But I can put a place in it nobody finds. Cash only." or "You want more room? I can do that."
	Dialog.open(player, torso, "Nando", line, choices, function(key)
		local l = tonumber(tostring(key):match("^build(%d)$"))
		if not l or stripping then
			return
		end
		local _, now = parked(player)
		if now ~= car or car.owner ~= player or Cars.busy(car) then
			nandoSays(Hot.Nando.Out)
			return
		elseif not Inventory.takeCash(player, prices[l], "Nando: hidden compartment") then
			nandoSays(Smuggle.Lines.Broke)
			return
		end
		stripping = true -- one job at a time
		nandoSays(pick(Smuggle.Lines.Build))
		Remotes.WorldSound:FireAllClients("Pry", car.root.Position)
		task.wait(Smuggle.Build)
		stripping = false
		if car.gone then
			return
		end
		car.hide(l)
		nandoSays(Smuggle.Lines.Built)
		Remotes.notify(player, "Hidden compartment: " .. sizes[l].Name:lower() .. ". Open it from the passenger side.")
		Moderation.log("Cars", ("Nando built a compartment (%s) for $%d"):format(sizes[l].Name, prices[l]), player)
	end)
end

local function talk(player)
	local torso = nando.HumanoidRootPart
	if stripping then
		nandoSays(Hot.Nando.Busy)
		return
	elseif Theft.fence and Theft.fence(player, torso) then -- crates off the port (Server.Heists)
		return
	end
	local car, own = parked(player)
	if not car and own and own.owner == player and not Cars.busy(own) then
		compartment(player, own)
		return
	elseif not car then
		nandoSays(own and Hot.Nando.Own or pick(Hot.Nando.None) .. " I need a " .. Motors.Kinds[wanting()].Plain .. ".")
		return
	elseif Cars.busy(car) then
		nandoSays(Hot.Nando.Out)
		return
	end
	local pay = worth(player, car)
	if not pay then
		nandoSays("I can't hide a " .. plain(car) .. ". Get it out of here.")
		return
	end
	local line = not car.owner and car.record.Kind == wanting() and "That's the one I need." or not car.tracker and "Plates are all over the radio. That costs you." or pick(Hot.Nando.Hello)
	Dialog.open(player, torso, "Nando", line, { { "sell", "Take it apart. $" .. pay }, { "leave", "Not yet" } }, function()
		local now = parked(player)
		if stripping or now ~= car or Cars.busy(car) then
			nandoSays(stripping and Hot.Nando.Busy or Hot.Nando.Out)
			return
		end
		strip(player, car, math.min(pay, worth(player, car)))
	end)
end

local function open()
	local place = workspace:FindFirstChild("ChopShop")
	if not place then
		return
	end
	pad = place.Pad
	nando = Looks.npc("Nando")
	nando.Name = "Nando"
	nando:PivotTo(place.Nando.CFrame * CFrame.new(0, nando:GetAttribute("StandHeight") - place.Nando.Size.Y / 2, 0))
	nando.HumanoidRootPart.Anchored = true
	nando.Parent = workspace
	CollectionService:AddTag(nando, "Person")
	Use.idle(nando)
	Use.on(Use.first(Use.prompt(nando.HumanoidRootPart, "Talk", "Nando")), nando.HumanoidRootPart, talk)
	Phone.onAsk("Nando", function(player, index)
		if index == 1 then
			Phone.text(player, "Nando", ("I got somebody asking for a %s. Half more on top if it's still warm."):format(Motors.Kinds[wanting()].Plain))
		else
			Phone.text(player, "Nando", "Rust St Warehouse. By the containers. Back it in.")
			Remotes.Waypoint:FireClient(player, pad.Position, "Nando", 240, "light")
		end
	end)
end

-- The Garage app -----------------------------------------------------------------------------------------
local function garage(player)
	local data, car = Data.get(player), Cars.out[player]
	local list = {}
	for _, record in data and data.Cars or {} do
		local def = Motors.Kinds[record.Kind]
		local here = car and car.record == record
		table.insert(list, {
			Id = record.Id, Kind = record.Kind, Name = def.Name, Plain = def.Plain, Fee = Cars.fee(record), Fuel = record.Fuel or 0, Octane = record.FuelQ,
			Hurt = math.floor(record.Hurt or 0),
			State = record.Wrecked and "Stripped" or here and (car.holder and "Stolen" or "Out") or "Lot",
			Load = math.floor(Goods.weight(record.Trunk.Items) + Goods.extra(record.Trunk.Guns, record.Trunk.Cash) + 0.5), Holds = def.Trunk,
		})
	end
	Remotes.Garage:FireClient(player, list)
end

function Theft.init()
	open()
	Security.on(Remotes.Garage, { rate = 2, burst = 5, types = { "string", "string" } }, function(player, act, id)
		local data, car = Data.get(player), Cars.out[player]
		local record = data and Cars.recordOf(data, id)
		if player:GetAttribute("NoPhone") then
			return
		elseif act == "find" and car and car.record == record and (not car.holder or car.tracker) then
			Remotes.Waypoint:FireClient(player, car.root.Position, "Your " .. plain(car), 120, "light")
		elseif act == "bring" and record then
			Cars.bring(player, record)
		end
		garage(player)
	end)
	task.spawn(function()
		wakeUp()
		curbCars()
		task.spawn(function()
			while true do
				task.wait(1)
				local ok, problem = pcall(curbTick)
				if not ok then
					warn("Curb cars: " .. tostring(problem))
				end
			end
		end)
		local nextOne = 0
		while true do
			task.wait(1)
			local now, count = os.clock(), 0
			for _, car in table.clone(Cars.all) do
				if car.holder and not car.strip then
					local ok, problem = pcall(follow, car, now)
					if not ok then
						warn("Tracker: " .. tostring(problem))
					end
				end
				local since = strangers[car]
				if since then
					count += car.holder and 0 or 1
					local alone = not Cars.busy(car) and not car.strip and nearest(car.root.Position) > 110
					if Cars.busy(car) then
						car.leftAt = now
					end
					-- somebody drives it home, or the city tows what you left behind
					if alone and (car.holder and now - (car.leftAt or now) > 120 or not car.holder and now - since > Hot.Stay) then
						strangers[car] = nil
						Cars.remove(car)
					end
				end
			end
			if count < Hot.Street and now > nextOne then
				nextOne = now + Hot.Every
				leaveOne()
			end
		end
	end)
end

return Theft
