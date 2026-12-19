--[[
	Cars: everybody's cars, and Ray's lot where you buy them.

	  * You can own a few, but only one is out on the street at a time. It's
	    parked near your place when you join, and it's put away when you leave.
	  * You and your crew can drive it and open the trunk. Anybody can hop in
	    while somebody's behind the wheel. Strangers have to pry the trunk open.
	  * The trunk is storage (Server.Machines): goods, guns and cash, by weight.
	    It's saved with you, so it's still in there tomorrow.
	  * The driver's device moves the car (Shared.Chassis). The server checks it
	    never goes faster than that car can, and puts it back if it does.
	  * A car can belong to nobody in particular (Server.Theft parks those), and
	    somebody who hotwired one is its holder: they drive it like it's theirs.
	  * Redline goes in the tank. Boost burns it.
	The cars themselves are data, in Shared.Motors.
]]

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local County = require(ReplicatedStorage.Shared.County)
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Goods = require(ReplicatedStorage.Shared.Goods)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Motors = require(ReplicatedStorage.Shared.Motors)
local Styles = require(ReplicatedStorage.Shared.Styles)
local Chassis = require(ReplicatedStorage.Shared.Chassis)
local Smuggle = require(ReplicatedStorage.Shared.Smuggle)
local Combat = require(script.Parent.Combat)
local Data = require(script.Parent.Data)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Machines = require(script.Parent.Machines)
local Moderation = require(script.Parent.Moderation)
local Orgs = require(script.Parent.Orgs)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Police = require(script.Parent.Police)
local Property = require(script.Parent.Property)
local Doors = require(script.Parent.Doors)
local Rooms = require(game:GetService("ReplicatedStorage").Shared.Rooms)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Use = require(script.Parent.Use)
local Haul = require(script.Parent.Haul)
local Config = require(ReplicatedStorage.Shared.Config)

local Cars = {}

local V, at = Vector3.new, CFrame.new
local FLAT = V(1, 0, 1)
local rng = Random.new()

local out = {} -- [player] = the car they have on the street
local byModel = {} -- [model] = car
local riding = {} -- [player] = { car, seat }
local lately = {} -- [player] = { car, at }: the last one they got out of
local ray, lot -- the person, and where he stands

local folder = Instance.new("Folder")
folder.Name = "Cars"
folder.Parent = workspace

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function say(player, text)
	Phone.text(player, "Ray", text)
end

-- Building one ---------------------------------------------------------------------------
local function ghost(part)
	part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
	return part
end

-- Returns the model, standing on the ground at cf. Used for the lot too.
-- look = one of the bodies parked along the curbs (Server.Theft): it stays the car you saw, in its own paint.
local function bodyFor(def, tint, dented, open, look)
	local name = def.Body[1]
	local assets = ServerStorage.CityAssets
	local styled, middle = Styles.body(assets, look, dented) -- Shared.Styles: "Coupe#7"
	if styled then
		styled.Anchored, styled.CanCollide, styled.CanTouch, styled.Massless = false, false, false, true
		styled.CollisionGroup = "Cars"
		return styled, middle
	end
	if look and assets:FindFirstChild(look) then
		local body = assets[look]:Clone()
		body.Name = "Body"
		body.Anchored, body.CanCollide, body.CanTouch, body.Massless = false, false, false, true
		body.CollisionGroup = "Cars"
		if dented then
			body.SurfaceAppearance.Color = body.SurfaceAppearance.Color:Lerp(Color3.fromRGB(64, 58, 52), 0.35)
		end
		return body, at(V(0, body.Size.Y / 2, 0))
	end
	local source = open and assets:FindFirstChild(name .. "Open") or assets[name .. (dented and "Dent" or "")]
	local body = source:Clone()
	body.Name = "Body"
	body.Anchored, body.CanCollide, body.CanTouch, body.Massless = false, false, false, true
	body.CollisionGroup = "Cars"
	local paint = def.Tints[tint] or def.Tints[1]
	body.SurfaceAppearance.Color = dented and paint:Lerp(Color3.fromRGB(64, 58, 52), 0.22) or paint
	return body, at(V(0, def.Body[2], 0) + (source:GetAttribute("Off") or Vector3.zero))
end

local function build(kind, tint, cf, dented, look)
	local def = Motors.Kinds[kind]
	local assets = ServerStorage.CityAssets
	local model = Instance.new("Model")
	model.Name = def.Name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local function box(name, size, spot)
		local part = Instance.new("Part")
		part.Name, part.Size, part.CFrame = name, size, cf * spot
		part.Transparency, part.CastShadow = 1, false
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		return part
	end
	local low, high = def.Low, def.Cabin
	local root = box("Chassis", V(low[1], low[2], low[3]), at(0, low[4], low[5]))
	root.CustomPhysicalProperties = PhysicalProperties.new(2.4, 0.25, 0.05)
	root.Anchored, root.CanTouch, root.RootPriority = true, false, 100
	root.Parent = model
	model.PrimaryPart = root
	local function stick(part)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = root, part, part
		part.Parent = model
		return part
	end
	local cabin = box("Cabin", V(high[1], high[2], high[3]), at(0, high[4], high[5]))
	cabin.Massless, cabin.CanTouch = true, false
	stick(cabin)
	local body, where = bodyFor(def, tint, dented, nil, look)
	body.CFrame = cf * where
	stick(body)
	for _, extra in Styles.extras(look) do -- a roof rack, a camper shell
		extra[1].CFrame = cf * extra[2]
		stick(extra[1])
	end
	local hidden, stretch = look ~= nil and Styles.bare(look), Styles.stretch(look)
	local name, radius, track, front, back, scale = table.unpack(def.Wheel)
	front, back = front * stretch, back * stretch
	for i, spot in { V(-track, radius, front), V(track, radius, front), V(-track, radius, back), V(track, radius, back) } do
		local wheel = ghost(assets[name]:Clone())
		wheel.Name, wheel.Anchored, wheel.Size = "Wheel" .. i, false, wheel.Size * (scale or 1)
		wheel.Transparency = hidden and 1 or 0 -- (those bodies have their wheels on already)
		local joint = Instance.new("Motor6D") -- devices turn these (Client.Drive)
		joint.Name = "Joint"
		joint.C0 = root.CFrame:ToObjectSpace(cf * at(spot) * CFrame.Angles(0, i % 2 == 0 and math.pi or 0, 0))
		joint.Part0, joint.Part1 = root, wheel
		wheel.CFrame = root.CFrame * joint.C0
		joint.Parent = wheel
		wheel.Parent = model
	end
	stick(ghost(box("Eye", V(0.2, 0.2, 0.2), at(0, def.Eye, 0)))) -- what the camera follows
	for _, part in model:GetChildren() do
		part.CollisionGroup = "Cars" -- people don't stop a car: runOver decides what happens to them
	end
	return model, root, def
end

-- Where to leave a car ---------------------------------------------------------------------
local ROADS = { -210, -70, 70, 210 }
local function clear(cf, kind, ignore)
	local def = Motors.Kinds[kind]
	local params = OverlapParams.new()
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = { ignore }
	return #workspace:GetPartBoundsInBox(cf * at(0, 3.6, 0), V(def.Low[1] + 0.8, 5.4, def.Low[3] + 8), params) == 0
end

-- The closest free spot along a curb, pointing the way traffic goes.
local function curb(near, kind, ignore)
	local spots = {}
	for _, road in ROADS do
		for _, side in { -13.8, 13.8 } do
			for along = Hoods.REACH.West, Hoods.REACH.East, 7 do
				local crossing = false
				for _, other in ROADS do
					crossing = crossing or math.abs(along - other) < 32
				end
				if not crossing then
					if along >= Hoods.REACH.North and along <= Hoods.REACH.South then
						table.insert(spots, at(road + side, 0, along) * CFrame.Angles(0, side > 0 and 0 or math.pi, 0))
					end
					table.insert(spots, at(along, 0, road + side) * CFrame.Angles(0, side > 0 and -math.pi / 2 or math.pi / 2, 0))
				end
			end
		end
	end
	table.sort(spots, function(a, b)
		return (a.Position - near).Magnitude < (b.Position - near).Magnitude
	end)
	for _, spot in spots do
		if clear(spot, kind, ignore) then
			return spot
		end
	end
	return spots[1]
end

-- In and out -----------------------------------------------------------------------------------
local function belongs(player, who)
	return who ~= nil and (player == who or Orgs.same(player, who))
end
local function mine(player, car)
	return car.def.Police and not car.holder and player:GetAttribute("OnDuty") ~= nil or belongs(player, car.owner) or belongs(player, car.holder) or car.lent == player
end

local function speedOf(car)
	return car.root.Anchored and 0 or car.root.AssemblyLinearVelocity.Magnitude
end

local function show(car)
	local full = true
	for _, seat in car.seats do
		full = full and seat.who ~= nil
	end
	local driver = car.seats[1].who
	car.model:SetAttribute("Driver", driver and driver.UserId or car.npc and -1 or 0) -- -1 = somebody who lives here (Server.Traffic)
	car.model:SetAttribute("Full", full)
end

-- The headlights: on by themselves after dark, unless the driver pressed L (car.wants).
local function lamps(car)
	local lights = (car.seats[1].who ~= nil or car.npc == true) and (Lighting.ClockTime > 18.4 or Lighting.ClockTime < 6.3 or workspace:GetAttribute("Weather") == "Storm")
	if car.seats[1].who == nil then
		car.wants = nil
	elseif car.wants ~= nil then
		lights = car.wants
	end
	if lights ~= car.lit then
		car.lit = lights
		for _, item in car.root:GetDescendants() do
			if item:IsA("Light") then
				item.Enabled = lights
			end
		end
	end
end

-- Next to the car, on the side you were sitting if there's room.
local function beside(car, index)
	local root, low = car.root, car.def.Low
	local yaw = CFrame.lookAlong(root.Position, (root.CFrame.LookVector * FLAT).Magnitude > 0.1 and root.CFrame.LookVector * FLAT or Vector3.zAxis)
	local side = index % 2 == 1 and -1 or 1
	local params = OverlapParams.new()
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = { car.model }
	local ray = RaycastParams.new()
	ray.FilterDescendantsInstances = { car.model }
	ray.RespectCanCollide = true
	local x, z = low[1] / 2 + 2, index > 2 and 2.4 or -0.8
	for _, spot in { V(side * x, 0, z), V(-side * x, 0, z), V(side * x, 0, 5), V(-side * x, 0, 5), V(0, 0, low[3] / 2 + 2.6), V(0, 0, -low[3] / 2 - 2.6) } do
		local here = (yaw * at(spot)).Position
		local floor = workspace:Raycast(here + V(0, 2.5, 0), V(0, -9, 0), ray)
		if floor and #workspace:GetPartBoundsInBox(at(floor.Position + V(0, 3.2, 0)), V(1.8, 4.4, 1.8), params) == 0 then
			return at(floor.Position + V(0, 3.2, 0)) * yaw.Rotation
		end
	end
	return yaw * at(0, low[2] + 8, 0)
end

local function park(car) -- nobody's driving: the server rolls it to a stop
	if not car.root.Anchored then
		car.rolling = os.clock()
		car.root:SetNetworkOwner(nil)
	end
end

-- Climbing in and out: the server walks the body between the street and the seat (in the car's
-- own frame, so it follows if the car rocks), ducking through the door, while every device
-- swings that door open and shut (model attribute Door = the seat, Client.CarFx).
local CLIMB = { -- seconds into it, and where: 1 = standing at the door, 2 = ducked in the doorway, 3 = in the seat
	In = { { 0, 1 }, { 0.32, 1.25 }, { 0.62, 2 }, { 0.95, 3 } },
	Out = { { 0, 3 }, { 0.3, 2 }, { 0.62, 1.2 }, { 0.85, 1 } },
}
local function smooth(t)
	return t * t * (3 - 2 * t)
end
-- While somebody climbs through a door their body is inside the car's own shape. If the two can touch, the
-- physics throws them apart: the car jumped sideways and you ended up flat on the street (owner, Dec 19).
local passing = {} -- [character] = how many reasons it has to pass through cars
local function passThrough(character, on)
	local n = math.max((passing[character] or 0) + (on and 1 or -1), 0)
	passing[character] = n > 0 and character.Parent and n or nil
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") and (part.CollisionGroup == "Default" or part.CollisionGroup == "Boarding") then
			part.CollisionGroup = n > 0 and "Boarding" or "Default"
		end
	end
end
local function climbSpots(car, seat, character)
	local low = car.def.Low
	local side = seat.index % 2 == 1 and -1 or 1
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local tall = character:GetAttribute("StandHeight") or humanoid.HipHeight + root.Size.Y / 2
	local here = car.root.CFrame:ToObjectSpace(seat.part.CFrame).Position
	local ground = -low[4] -- the root sits low[4] above the ground
	local door = V(side * (low[1] / 2 + 1.5), ground + tall, here.Z + 0.3)
	return {
		CFrame.lookAlong(door, V(-side, 0, 0)), -- facing the door
		at(side * (low[1] / 2 - 0.1), math.max(ground + tall - 0.9, here.Y + 1.2), here.Z + 0.2), -- ducked in the doorway, facing forward
		at(here + V(0, 1.55, 0)), -- in the seat
	}
end
local function climb(player, car, seat, keys, ride, finish)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local spots = climbSpots(car, seat, character)
	local function spot(k)
		local i = math.floor(k)
		local a, b = spots[i], spots[math.min(i + 1, 3)]
		return a:Lerp(b, k - i)
	end
	Security.allowTeleport(player, keys[#keys][1] + 1.5)
	passThrough(character, true)
	root.Anchored = true
	character:SetAttribute("Boarding", true)
	car.model:SetAttribute("Door", seat.index)
	Remotes.WorldSound:FireAllClients("CarDoor", car.root.Position)
	local began = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local t = os.clock() - began
		local broken = ride.cancel or not character.Parent or not humanoid or humanoid.Health <= 0 or car.gone or not car.root.Parent
		if not broken then
			local k = keys[#keys][2]
			for i = 1, #keys - 1 do
				local a, b = keys[i], keys[i + 1]
				if t < b[1] then
					k = a[2] + (b[2] - a[2]) * smooth((t - a[1]) / (b[1] - a[1]))
					break
				end
			end
			root.CFrame = car.root.CFrame * spot(k)
		end
		if broken or t >= keys[#keys][1] then
			connection:Disconnect()
			character:SetAttribute("Boarding", nil)
			if car.model.Parent and car.model:GetAttribute("Door") == seat.index then
				car.model:SetAttribute("Door", nil)
				Remotes.WorldSound:FireAllClients("CarDoor", car.root.Position) -- shut
			end
			if character.Parent then
				root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
				root.Anchored = false
			end
			task.delay(0.4, passThrough, character, false)
			finish(not broken)
		end
	end)
end
local function clearOf(car, cf, character) -- nothing solid where they'd stand
	local params = OverlapParams.new()
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = { car.model, character }
	return #workspace:GetPartBoundsInBox(cf, V(1.8, 4.2, 1.8), params) == 0
end

local function getOut(player, quick)
	local ride = riding[player]
	if not ride then
		return
	elseif ride.boarding then -- still climbing in: stop where they are
		ride.cancel = true
		return
	end
	local car, seat = ride.car, ride.seat
	riding[player] = nil
	lately[player] = { car = car, at = os.clock() }
	seat.who = nil
	local speed = speedOf(car)
	local spot = beside(car, seat.index)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if seat.index == 1 then
		park(car)
		if car.model:GetAttribute("Siren") then
			car.model:SetAttribute("Siren", 1) -- the lights stay on, the noise doesn't
		end
		car.model:SetAttribute("Running", nil)
	end
	show(car)
	if player.Parent then
		player:SetAttribute("InCar", nil)
	end
	Remotes.WorldSound:FireAllClients("CarDoor", car.root.Position)
	if not character or not character.Parent then
		return
	end
	passThrough(character, true) -- before they come apart
	task.delay(0.7, passThrough, character, false)
	if seat.index == 1 and speed < 1.5 and car.root.CFrame.UpVector.Y > 0.8 then -- it's standing still: it stays right there
		car.root.AssemblyLinearVelocity, car.root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
		car.root.Anchored = true
		car.chassis = nil
	end
	local weld = seat.part:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	if humanoid then
		humanoid.Sit = false
	end
	-- climbing out, if there's time and room: back through the door to the street
	local door = not quick and speed < 4 and humanoid and humanoid.Health > 0 and character:FindFirstChild("HumanoidRootPart") and car.root.Parent
		and car.root.CFrame * climbSpots(car, seat, character)[1]
	if door and clearOf(car, door, character) then
		character:SetAttribute("InCar", nil)
		climb(player, car, seat, CLIMB.Out, {}, function() end)
		return
	end
	Security.allowTeleport(player, 2)
	character:PivotTo(spot)
	task.delay(0.12, function() -- their own device has to let go first
		if character.Parent and not riding[player] then
			if not character.PrimaryPart.Anchored then
				character:PivotTo(spot)
			end
			character:SetAttribute("InCar", nil)
		end
	end)
	if humanoid and speed > 22 then
		humanoid:TakeDamage((speed - 18) * 0.9)
		Remotes.WorldSound:FireAllClients("HitBody", spot.Position)
	end
end
Cars.getOut = getOut

-- Somebody at the door of a player's car. A gun: a few seconds to get out (hands up after that is the
-- usual rules), or floor it and maybe get shot. No gun: a struggle; drive off or shove them (Remotes.Jack).
-- Nobody moves: pulled out, and the car's theirs (Cars.take, from Server.Theft). Owner, Dec 18.
local jacks = {} -- [driver] = { by, armed, over }
function Cars.jack(who, car, driver, armed)
	if jacks[driver] then
		return
	end
	local J = Motors.Traffic.Jack
	local j = { by = who, armed = armed }
	jacks[driver] = j
	driver:SetAttribute("JackedBy", who.DisplayName)
	driver:SetAttribute("Jacked", armed and "Gun" or "Hands")
	car.model:SetAttribute("Door", 1)
	Protection.crime(who, (armed and "pulled a gun on " or "grabbed ") .. driver.Name .. " in their car", "Carjack")
	Combat.tag(who)
	Combat.tag(driver)
	local ends = os.clock() + (armed and J.Window or J.Struggle)
	while os.clock() < ends and not j.over do
		task.wait(0.1)
		local ride = riding[driver]
		local character = who.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local tool = character and character:FindFirstChildOfClass("Tool")
		if not ride or ride.car ~= car then
			j.over = "out" -- they got out
		elseif speedOf(car) > 7 then
			j.over = "gone" -- they floored it
		elseif not Use.alive(who) or not root or who:GetAttribute("Stunned") or (root.Position - beside(car, 1).Position).Magnitude > 8 then
			j.over = "left"
		elseif armed and not (tool and tool:GetAttribute("IsGun")) then
			j.over = "left" -- put the gun away
		end
	end
	jacks[driver] = nil
	if driver.Parent then
		driver:SetAttribute("Jacked", nil)
		driver:SetAttribute("JackedBy", nil)
	end
	if car.model.Parent and car.model:GetAttribute("Door") == 1 then
		car.model:SetAttribute("Door", nil)
	end
	if j.over or not riding[driver] then
		return
	end
	local character = driver.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	getOut(driver, true)
	Remotes.notify(driver, who.DisplayName .. " pulled you out of the car.")
	if not armed and root then -- dragged out by the shirt: down on the street for a second
		local away = (root.Position - car.root.Position) * Vector3.new(1, 0, 1)
		character:SetAttribute("Thrown", (away.Magnitude > 0.1 and away.Unit or -car.root.CFrame.RightVector) * 14 + Vector3.yAxis * 8)
		Police.stun(driver, 1.2)
		task.delay(1, function()
			if character.Parent then
				character:SetAttribute("Thrown", nil)
			end
		end)
	end
	task.wait(0.35)
	if Cars.take and Use.alive(who) and car.model.Parent and not car.seats[1].who then
		Cars.take(who, car, true)
	end
end

local function shove(driver) -- the driver swings at whoever's pulling them
	local j = jacks[driver]
	local by = j and j.by.Character
	local ride = riding[driver]
	if not j or j.armed or j.over or not by or not ride or not driver.Character then
		return
	end
	j.over = "shoved"
	require(script.Parent.Brawl).land(driver.Character, by, "Heavy")
	local root = by:FindFirstChild("HumanoidRootPart")
	if root then
		local away = (root.Position - ride.car.root.Position) * Vector3.new(1, 0, 1)
		by:SetAttribute("Thrown", (away.Magnitude > 0.1 and away.Unit or Vector3.xAxis) * 22 + Vector3.yAxis * 7)
		Police.stun(j.by, 1.1)
		task.delay(1, function()
			if by.Parent then
				by:SetAttribute("Thrown", nil)
			end
		end)
	end
end
Cars.onRide = function() -- (who, car) -> true if it took care of it (Server.Down)
	return false
end

local function getIn(player, car, index)
	local seat = car.seats[index]
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if car.strip then
		Remotes.notify(player, "Somebody's working on it.")
		return
	end
	if riding[player] or seat.who or not humanoid or humanoid.Health <= 0 or humanoid.Sit or player:GetAttribute("Jailed") or player:GetAttribute("CarryingBox") then
		return
	elseif player:GetAttribute("Crate") then
		Remotes.notify(player, "Not with a crate in your arms. Put it in the trunk first.")
		return
	elseif player:GetAttribute("Hauling") then
		Remotes.notify(player, "Not with a drum on the hand truck. Load it or put it back.")
		return
	end
	humanoid:UnequipTools()
	local ride = { car = car, seat = seat, at = os.clock() }
	riding[player] = ride
	seat.who = player
	player:SetAttribute("InCar", car.model.Name)
	local root = character:FindFirstChild("HumanoidRootPart")
	local door = root and car.root.CFrame * climbSpots(car, seat, character)[1]
	if door and (root.Position - door.Position).Magnitude < 14 and clearOf(car, door, character) then
		ride.boarding = true
		climb(player, car, seat, CLIMB.In, ride, function(made)
			ride.boarding = nil
			if made and riding[player] == ride and not ride.cancel then
				ride.at = os.clock()
				Cars.seat(player, car, seat, index)
			elseif riding[player] == ride then -- shot, stunned or the car left: back out on the street
				riding[player], seat.who = nil, nil
				if player.Parent then
					player:SetAttribute("InCar", nil)
				end
			end
		end)
		return
	end
	Remotes.WorldSound:FireAllClients("CarDoor", car.root.Position)
	Cars.seat(player, car, seat, index)
end

-- The moment they're in the seat
function Cars.seat(player, car, seat, index)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	character:SetAttribute("InCar", true)
	if index == 1 then
		car.rolling = nil
		car.root.Anchored = false
	end
	seat.part:Sit(humanoid)
	show(car)
	if index == 1 then
		car.safe, car.safeAt = car.root.CFrame, os.clock()
		car.model:SetAttribute("Running", true)
		Remotes.WorldSound:FireAllClients("Ignition", car.root.Position)
	end
	-- sitting down joins the two bodies, and that can change who moves them
	local driver = car.seats[1].who
	for _, wait in { 0, 0.2 } do
		task.delay(wait, function()
			if driver and driver.Parent and car.seats[1].who == driver and not car.root.Anchored then
				car.root:SetNetworkOwner(driver)
			end
		end)
	end
end

-- On the street -----------------------------------------------------------------------------------
local function remove(car)
	if car.gone then
		return
	end
	for _, seat in car.seats do
		if seat.who then
			getOut(seat.who, true)
		end
	end
	car.gone = true
	byModel[car.model] = nil
	Machines.dropTrunk(car.trunk)
	if car.stash then
		Machines.dropTrunk(car.stash)
	end
	if car.owner and out[car.owner] == car then
		out[car.owner] = nil
	end
	car.model:Destroy()
end

-- player = whose it is. Nobody in particular: nil.
local function spawnCar(player, record, cf)
	local model, root, def = build(record.Kind, record.Tint, cf, (record.Hurt or 0) >= Motors.Damage.Dent, record.Look)
	local car = { model = model, root = root, def = def, record = record, owner = player, seats = {}, hit = {}, loud = 0 }
	local low = def.Low
	local rows = { V(-1.5, 0, def.Door.Z + 0.2), V(1.5, 0, def.Door.Z + 0.2), V(-1.5, 0, def.Door.Z + 3.8), V(1.5, 0, def.Door.Z + 3.8) }
	for i = 1, def.Seats do
		local part = Instance.new("Seat")
		part.Name, part.Size, part.Transparency = "Seat" .. i, V(1.6, 0.3, 1.6), 1
		part.CFrame = cf * at(rows[i] + V(0, math.min(low[4] + low[2] / 2, 4) - 1.2, 0))
		ghost(part)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = root, part, part
		part.Parent = model
		car.seats[i] = { part = part, index = i }
	end
	local function handle(name, spot) -- an invisible spot to put a prompt on
		local part = Instance.new("Part")
		part.Name, part.Size, part.Transparency, part.CFrame = name, V(0.4, 0.4, 0.4), 1, cf * at(spot)
		ghost(part)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = root, part, part
		part.Parent = model
		return part
	end
	local left, right, hatch = handle("Left", def.Door), handle("Right", def.Door * V(-1, 1, 1)), handle("Hatch", def.Hatch)
	local cap = handle("Cap", V(def.Low[1] / 2 + 0.2, def.Low[4] + 0.5, def.Wheel[5] + 1.6)) -- where the fuel goes in
	for _, side in { -1, 1 } do
		local spot = Instance.new("Attachment")
		spot.Name = "Lamp"
		spot.CFrame = root.CFrame:ToObjectSpace(cf * at(def.Lamp * V(side, 1, 1)))
		local beam = Instance.new("SpotLight")
		beam.Angle, beam.Range, beam.Brightness, beam.Color = 62, 60, 2.6, Color3.fromRGB(255, 222, 170)
		beam.Shadows, beam.Enabled = side == 1, false
		beam.Parent, spot.Parent = spot, root
		local rear = Instance.new("Attachment")
		rear.Name = "Tail"
		rear.CFrame = root.CFrame:ToObjectSpace(cf * at(def.Tail * V(side, 1, 1) + V(0, 0, 0.5)))
		local glow = Instance.new("PointLight")
		glow.Range, glow.Brightness, glow.Color, glow.Enabled = 7, 0.8, Color3.fromRGB(255, 34, 18), false
		glow.Parent, rear.Parent = rear, root
	end

	local function prompt(part, name, action, hold, reach)
		local p = Use.prompt(part, action, def.Name, hold, Enum.KeyCode.E)
		p.Name, p.MaxActivationDistance = name, reach
		p.Enabled = false -- each device turns on the ones that are for you (Client.Drive)
		return p
	end
	Use.on(prompt(left, "Drive", "Drive", 0, 6), left, function(who)
		if not mine(who, car) then
			return
		elseif car.seats[1].who or car.npc then
			return
		end
		getIn(who, car, 1)
	end)
	local pull = prompt(left, "Pull", "Pull them out", 2.2, 6)
	pull.PromptButtonHoldBegan:Connect(function(who)
		if car.npc and not car.def.Police and Use.alive(who) and Use.near(who, left, 6) and speedOf(car) < 8 then
			local tool = who.Character:FindFirstChildOfClass("Tool")
			Cars.grab(who, car, tool ~= nil and tool:GetAttribute("IsGun") == true)
		end
	end)
	Use.on(pull, left, function(who)
		local driver = car.seats[1].who
		local tool = who.Character:FindFirstChildOfClass("Tool")
		if car.def.Police and car.npc then
			return
		elseif car.npc and not driver and speedOf(car) < 8 then
			Cars.yank(who, car)
			return
		elseif not driver or mine(who, car) and driver ~= car.holder or speedOf(car) > 7 then
			return
		elseif Protection.isProtected(driver) then
			Remotes.notify(who, driver.DisplayName .. " is a new player and is protected.")
			return
		end
		task.spawn(Cars.jack, who, car, driver, tool ~= nil and tool:GetAttribute("IsGun") == true)
	end)
	Use.on(prompt(right, "Ride", "Get in", 0, 6), right, function(who)
		if Cars.onRide(who, car) then -- dragging somebody who's down: they go in the back (Server.Down)
			return
		elseif car.npc or not car.seats[1].who and not mine(who, car) or speedOf(car) > 9 then
			return
		end
		for i = 2, #car.seats do
			if not car.seats[i].who then
				getIn(who, car, i)
				return
			end
		end
	end)

	if Cars.lock then
		Cars.lock(car, prompt(left, "Jimmy", "Break in", Motors.Hot.Jimmy, 6), prompt(left, "Wire", "Hotwire it", Motors.Hot.Wire, 6), left)
	end
	if Cars.searchable then -- for cops (Server.Patrol)
		Cars.searchable(car, hatch)
	end
	Use.on(prompt(cap, "Pour", "Pour in Redline", 1.6, 5), cap, function(who)
		if mine(who, car) and speedOf(car) < 2 then
			Cars.pour(who, car, cap)
		end
	end)

	-- the trunk
	local opened = {} -- [player] = until when a pried trunk stays open for them
	local stash = record.Trunk
	car.trunk = Machines.trunk(player, hatch, { Name = "Trunk", Holds = def.Trunk, Trunk = true }, stash, function(who)
		return speedOf(car) < 4 and (mine(who, car) or (opened[who] or 0) > os.clock())
	end, function(who)
		return mine(who, car)
	end)
	Use.on(prompt(hatch, "Trunk", "Open the trunk", 0.35, 6.5), hatch, function(who)
		if mine(who, car) and speedOf(car) < 4 then
			Remotes.WorldSound:FireAllClients("TrunkOpen", hatch.Position)
			if Inventory.box(who) then -- the crate in your arms goes straight in
				local box, s = Inventory.box(who), record.Trunk
				if Goods.room(s.Items, def.Trunk - Goods.extra(s.Guns, s.Cash), box.K) >= box.N then
					Goods.add(s.Items, box.K, box.N, box.Q)
					Inventory.giveBox(who)
					Machines.touch(car.trunk)
					Remotes.notify(who, "It's in the trunk.")
					return
				end
				Remotes.notify(who, "It won't fit. Make some room in there.")
			end
			Machines.openTrunk(who, car.trunk)
		end
	end)
	local pry = prompt(hatch, "Pry", "Pry it open", Motors.PryTime, 6.5)
	local began = {}
	pry.PromptButtonHoldBegan:Connect(function(who)
		began[who] = os.clock()
		while began[who] and os.clock() - began[who] < Motors.PryTime do
			Remotes.WorldSound:FireAllClients("Pry", hatch.Position)
			task.wait(1.4)
		end
	end)
	pry.PromptButtonHoldEnded:Connect(function(who)
		task.delay(0.3, function()
			began[who] = nil
		end)
	end)
	Use.on(pry, hatch, function(who)
		local held = began[who] and os.clock() - began[who] or 0
		if mine(who, car) or held < Motors.PryTime * 0.85 or speedOf(car) > 4 then
			return
		elseif player and Protection.isProtected(player) then
			Remotes.notify(who, "Won't budge.")
			return
		end
		local whose = player and player.Name or "somebody"
		opened[who] = os.clock() + 90
		Protection.crime(who, "broke into " .. whose .. "'s trunk", "BreakIn")
		Moderation.log("Cars", who.Name .. " broke into " .. whose .. "'s trunk", who)
		Remotes.WorldSound:FireAllClients("TrunkOpen", hatch.Position)
		if player then
			Remotes.notify(player, "Your car alarm's going off.")
		end
		Machines.openTrunk(who, car.trunk)
	end)

	-- the back of a box truck: doors and drums (Cars.openBack, Cars.loadDrum further down)
	if def.Cargo then
		record.Drums = record.Drums or {}
		local back = handle("Back", V(0, def.Cargo.Floor + 2.4, def.Cargo.Back + 0.5))
		local doors = prompt(back, "Doors", "Open the back", 0.5, 8)
		doors.KeyboardKeyCode, doors.GamepadKeyCode, doors.UIOffset = Enum.KeyCode.R, Enum.KeyCode.ButtonY, Vector2.new(0, -46)
		Use.on(doors, back, function(who)
			if mine(who, car) and speedOf(car) < 4 then
				Cars.openBack(car, not car.backOpen)
			end
		end)
		Use.on(prompt(back, "Load", "Roll the drum in", Config.Port.LoadTime, 8), back, function(who)
			Cars.loadDrum(who, car)
		end)
		Use.on(prompt(back, "Unload", "Take a drum out", Config.Port.LoadTime, 8), back, function(who)
			Cars.unloadDrum(who, car)
		end)
		task.defer(Cars.showDrums, car)
	end

	-- the hidden compartment (Shared.Smuggle): only there if Nando built one. Its prompt is only on for
	-- the owner and their crew (Client.Drive), on the passenger side, not the trunk.
	local secret = Use.prompt(right, "Compartment", "", 1.2, Enum.KeyCode.R)
	secret.Name, secret.MaxActivationDistance, secret.Enabled = "Stash", 6, false
	-- Using it shows: the passenger door swings open, you crouch, pull the trim panel off the inside of the
	-- door (model attribute Panel, drawn by Client.CarFx) and reach in each time something goes in or out.
	local digging = {} -- [player] = true while they have it open
	local function pose(who, act)
		local body = digging[who] and who.Character
		if body then
			body:SetAttribute("Act", act)
		end
	end
	local function stashDef(size)
		return {
			Name = "Compartment: " .. size.Name:lower(), Holds = size.Holds, Trunk = true,
			onOpen = function(who) -- (again if it is already open: it just plays again)
				digging[who] = true
				if who.Character then
					who.Character:SetAttribute("Crouching", true)
				end
				pose(who, "Push")
				if not model:GetAttribute("Door") and not (car.seats[2] and car.seats[2].who) then
					model:SetAttribute("Door", 2)
					car.stashDoor = true
				end
				Remotes.WorldSound:FireAllClients("CarDoor", right.Position)
				task.wait(0.35)
				model:SetAttribute("Panel", true)
				task.wait(0.5)
				pose(who, "Low")
			end,
			onMove = function(who)
				if digging[who] then
					pose(who, "Push")
					Remotes.WorldSound:FireAllClients("Rummage", right.Position)
					task.wait(0.6)
					pose(who, "Low")
				end
			end,
			onClose = function(who)
				if not digging[who] then
					return
				end
				pose(who, nil)
				digging[who] = nil
				if who.Character then
					who.Character:SetAttribute("Crouching", nil)
				end
				if next(digging) == nil then
					model:SetAttribute("Panel", nil)
					task.wait(0.4)
					if next(digging) == nil and car.stashDoor then
						car.stashDoor = nil
						if model:GetAttribute("Door") == 2 then
							model:SetAttribute("Door", nil)
							Remotes.WorldSound:FireAllClients("CarDoor", right.Position)
						end
					end
				end
			end,
		}
	end
	function car.hide(level) -- build it, or make it bigger
		local size = Smuggle.Compartments[level]
		record.Stash = record.Stash or { Level = level, S = { Items = {}, Cash = 0, Guns = {} } }
		record.Stash.Level = level
		secret.ObjectText = size.Name
		model:SetAttribute("Stash", level)
		if car.stash then
			car.stash.def.Name, car.stash.def.Holds = "Compartment: " .. size.Name:lower(), size.Holds
		else
			car.stash = Machines.trunk(player, right, stashDef(size), record.Stash.S, function(who)
				return speedOf(car) < 4 and mine(who, car)
			end, function(who)
				return mine(who, car)
			end)
		end
	end
	if record.Stash and Smuggle.Compartments[record.Stash.Level] then
		car.hide(record.Stash.Level)
	end
	Use.on(secret, right, function(who)
		if car.stash and mine(who, car) and speedOf(car) < 4 then
			Machines.openTrunk(who, car.stash)
		end
	end)

	for i, seat in car.seats do -- knocked out, dead, or the device let go by itself
		seat.part:GetPropertyChangedSignal("Occupant"):Connect(function()
			local who = seat.who
			if who and not seat.part.Occupant and riding[who] and not riding[who].boarding and os.clock() - riding[who].at > 0.5 then
				getOut(who)
			end
		end)
	end

	model:SetAttribute("Kind", record.Kind)
	model:SetAttribute("OwnerId", player and player.UserId or 0)
	model:SetAttribute("Friends", "")
	model:SetAttribute("Hurt", record.Hurt and math.floor(record.Hurt) or nil)
	model:SetAttribute("Dented", (record.Hurt or 0) >= Motors.Damage.Dent or nil)
	model:SetAttribute("Smashed", record.Smashed) -- the driver's window, broken getting in (Server.Theft)
	model:SetAttribute("Wired", record.Wired) -- the column cracked open, wires hanging under the dash
	car.safe, car.safeAt = root.CFrame, os.clock()
	byModel[model] = car
	show(car)
	model.Parent = folder
	CollectionService:AddTag(model, "Car")
	if player then
		out[player] = car
		player:SetAttribute("CarKeys", true)
		Data.get(player).CarOut = record.Id
	end
	Cars.gauge(car)
	return car
end

local function recordOf(data, id)
	for i, record in data.Cars do
		if record.Id == id then
			return record, i
		end
	end
	return nil
end

-- A test car from the admin panel: next to them, theirs, and the last test car goes away.
function Cars.give(player, kind)
	local data = Data.get(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local spot = root and (Cars.streetNear(root.Position, kind) or Cars.free(root.Position, kind))
	if not data or not spot or out[player] and Cars.busy(out[player]) then
		return nil
	end
	if out[player] then
		remove(out[player])
	end
	for i = #data.Cars, 1, -1 do
		if data.Cars[i].Test then
			table.remove(data.Cars, i)
		end
	end
	local record = { Id = HttpService:GenerateGUID(false), Kind = kind, Tint = 1, Test = true, Trunk = { Items = {}, Cash = 0, Guns = {} } }
	table.insert(data.Cars, record)
	spawnCar(player, record, spot)
	return record
end

-- A free bit of street close to somebody, anywhere in the city: real asphalt, at their height, room to drive off.
local function streetNear(near, kind)
	local def = Motors.Kinds[kind]
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { folder, workspace:FindFirstChild("People") }
	local function asphalt(p)
		local hit = workspace:Raycast(V(p.X, near.Y + 7, p.Z), V(0, -22, 0), params)
		return hit and hit.Material == Enum.Material.Asphalt and hit.Normal.Y > 0.97 and hit.Position.Y or nil
	end
	local long, wide = def.Low[3] / 2 + 2, def.Low[1] / 2 + 0.6
	for _, r in { 14, 20, 27, 35, 44, 54, 66, 80, 96, 115, 140 } do
		local best, bestFree
		local turns = math.ceil(r / 3)
		for i = 1, turns do
			local a = i / turns * math.pi * 2
			local p = V(near.X + math.cos(a) * r, 0, near.Z + math.sin(a) * r)
			local y = asphalt(p)
			if y and math.abs(y - (near.Y - 3)) < 8 then
				for _, turn in { 0, math.pi / 2, math.pi, -math.pi / 2 } do
					local cf = at(p.X, y, p.Z) * CFrame.Angles(0, turn, 0)
					local ok = clear(cf, kind)
					for _, c in ok and { V(-wide, 0, -long), V(wide, 0, -long), V(-wide, 0, long), V(wide, 0, long) } or {} do
						local h = asphalt((cf * at(c)).Position)
						ok = ok and h ~= nil and math.abs(h - y) < 0.6
					end
					if ok then
						local free = 0 -- how far it can just drive off, and at the side of the road rather than in the middle of it
						for k = 1, 8 do
							free += asphalt((cf * at(0, 0, -long - k * 6)).Position) and 1 or 0
						end
						local edge = asphalt((cf * at(wide + 5, 0, 0)).Position)
						free += (edge and 0 or 4) + (asphalt((cf * at(-wide - 6, 0, 0)).Position) and 1 or 0)
						if not bestFree or free > bestFree then
							best, bestFree = cf, free
						end
					end
				end
			end
		end
		if best then
			return best
		end
	end
	return nil
end
Cars.streetNear = streetNear

local function homeOf(player)
	local place = Property.placeOf(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return place and place.door.Position or root and root.Position or Vector3.zero
end

-- What it's been through -------------------------------------------------------------------------------
-- record.Hurt = 0 to 100. Past Motors.Damage.Dent the body's the crashed one, at 100 it doesn't run.
local function wear(car) -- the bent body goes where the good one was, or the other way around (or the open-backed one)
	local dented = (car.record.Hurt or 0) >= Motors.Damage.Dent
	local open = car.backOpen == true
	if car.gone or (car.model:GetAttribute("Dented") or false) == dented and (car.model:GetAttribute("BackOpen") or false) == open then
		return
	end
	local old = car.model:FindFirstChild("Body")
	local body, where = bodyFor(car.def, car.record.Tint, dented, open, car.record.Look)
	local root, low = car.root, car.def.Low
	body.CFrame = root.CFrame * at(0, -low[4], -low[5]) * where
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = root, body, body
	body.Parent = car.model
	if old then
		old:Destroy()
	end
	car.model:SetAttribute("Dented", dented or nil)
	car.model:SetAttribute("BackOpen", open or nil)
end

-- The back of a box truck (Motors Cargo) -----------------------------------------------------------------
-- Doors you open by hand, drums rolled in off a hand truck (Server.Haul), saved as record.Drums = { octane, ... }.
-- While it's open the body is "<Body>Open" (tools/build_dents.luau) and the box is lined, so you see in, not
-- through. Ozzie buys them at the port (Server.Dock).
local SPIN = { 0.4, 2.1, 1.2, 2.8, 0.9, 1.7, 2.4 }
local function weldOn(car, part, cf, parent)
	part.CFrame = cf
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, false, true
	part.CollisionGroup = "Cars"
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = car.root, part, part
	part.Parent = parent
	return part
end
local function groundOf(car)
	return car.root.CFrame * at(0, -car.def.Low[4], -car.def.Low[5])
end

function Cars.showDrums(car)
	local c, drums = car.def.Cargo, car.record.Drums or {}
	local old = car.model:FindFirstChild("Drums")
	if old then
		old:Destroy()
	end
	if #drums > 0 then
		local folder = Instance.new("Folder")
		folder.Name = "Drums"
		local ground = groundOf(car)
		for i = 1, math.min(#drums, #c.Across * #c.Rows) do -- from the front of the box back to the doors
			local drum = Haul.drum()
			local row, column = #c.Rows - math.ceil(i / #c.Across) + 1, (i - 1) % #c.Across + 1
			weldOn(car, drum, ground * at(c.Across[column], c.Floor + Haul.tall(drum) / 2, c.Rows[row]) * CFrame.Angles(0, SPIN[i % #SPIN + 1], 0) * Haul.upright(drum), folder)
		end
		folder.Parent = car.model
	end
	car.model:SetAttribute("Drums", #drums > 0 and #drums or nil)
end

local function liner(car, open) -- the inside of the box and the doors swung right round, while it's open
	local old = car.model:FindFirstChild("Liner")
	if old then
		old:Destroy()
	end
	if not open then
		return
	end
	local c = car.def.Cargo
	local folder = Instance.new("Folder")
	folder.Name = "Liner"
	local ground = groundOf(car)
	local long, mid = c.Back - c.Front, (c.Back + c.Front) / 2
	local tall, middle = c.Roof - c.Floor, (c.Roof + c.Floor) / 2
	local wall, frame = Color3.fromRGB(96, 98, 96), Color3.fromRGB(150, 146, 138)
	local function slab(size, spot, color, material)
		local p = Instance.new("Part")
		p.Size, p.Color, p.Material = size, color, material
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		return weldOn(car, p, ground * spot, folder)
	end
	slab(V(c.Wide * 2, 0.2, long), at(0, c.Floor - 0.1, mid), Color3.fromRGB(92, 76, 58), Enum.Material.WoodPlanks)
	slab(V(c.Wide * 2, 0.15, long), at(0, c.Roof, mid), wall, Enum.Material.Metal)
	slab(V(c.Wide * 2, tall, 0.15), at(0, middle, c.Front), wall, Enum.Material.Metal)
	slab(V(c.Wide * 2 + 0.5, 0.4, 0.3), at(0, c.Roof + 0.1, c.Back - 0.05), frame, Enum.Material.Metal)
	slab(V(c.Wide * 2 + 0.5, 0.25, 0.5), at(0, c.Floor - 0.05, c.Back - 0.1), Color3.fromRGB(120, 120, 118), Enum.Material.DiamondPlate)
	local paint = (car.def.Tints[car.record.Tint] or car.def.Tints[1]):Lerp(Color3.fromRGB(40, 38, 36), 0.18)
	for _, s in { -1, 1 } do
		slab(V(0.15, tall, long), at(s * c.Wide, middle, mid), wall, Enum.Material.Metal)
		slab(V(0.12, 0.3, long - 0.4), at(s * (c.Wide - 0.12), c.Floor + 2.4, mid), Color3.fromRGB(58, 60, 62), Enum.Material.DiamondPlate) -- the tie-down rail
		slab(V(0.4, tall + 0.3, 0.3), at(s * (c.Wide + 0.05), middle, c.Back - 0.05), frame, Enum.Material.Metal)
		-- the door, swung all the way round flat against the side of the box, its inside showing
		local door = at(s * (c.Wide + 0.36), middle, c.Back - c.Wide / 2 - 0.1)
		slab(V(0.12, tall - 0.1, c.Wide), door, paint, Enum.Material.Metal)
		for _, z in { -c.Wide * 0.28, c.Wide * 0.22 } do -- the locking bars
			slab(V(0.1, tall + 0.4, 0.1), door * at(s * 0.1, 0, z), Color3.fromRGB(122, 124, 124), Enum.Material.Metal)
		end
		slab(V(0.06, tall - 0.8, c.Wide - 0.7), door * at(s * 0.07, 0, 0), paint:Lerp(Color3.fromRGB(30, 30, 30), 0.2), Enum.Material.Metal)
	end
	folder.Parent = car.model
end

function Cars.openBack(car, open)
	if car.gone or not car.def.Cargo or (car.backOpen or false) == (open or false) then
		return
	end
	car.backOpen = open or nil
	wear(car)
	liner(car, open)
	Remotes.WorldSound:FireAllClients(open and "TrunkOpen" or "CarDoor", (groundOf(car) * at(0, car.def.Cargo.Floor + 2, car.def.Cargo.Back)).Position)
end

function Cars.loadDrum(player, car)
	local drums = car.record.Drums
	if car.gone or not car.backOpen or not drums or speedOf(car) > 4 or not Haul.has(player) then
		return
	elseif #drums >= Config.Port.Load then
		Remotes.notify(player, "It's full. " .. Config.Port.Load .. " drums is all it can carry.")
		return
	end
	local q = Haul.give(player)
	if q then
		table.insert(drums, q)
		Cars.showDrums(car)
		Remotes.WorldSound:FireAllClients("TrunkOpen", car.root.Position)
	end
end

function Cars.unloadDrum(player, car)
	local drums = car.record.Drums
	if car.gone or not car.backOpen or not drums or #drums == 0 or speedOf(car) > 4 or Haul.has(player) then
		return
	end
	if Haul.take(player, drums[#drums]) then
		table.remove(drums)
		Cars.showDrums(car)
		if not mine(player, car) then
			Protection.crime(player, "took a drum out of somebody's truck", "Theft")
		end
	end
end

Cars.onWreck = function() end -- (car) the engine just died for good (Server.Traffic, Server.Patrol)
Cars.onCrash = function() end -- (car, studs a second it lost)

local hinted = setmetatable({}, { __mode = "k" })
function Cars.hurt(car, amount, how) -- how = "shot" or "crash"
	local record = car.record
	local before = record.Hurt or 0
	if car.gone or car.strip or before >= 100 or amount <= 0 then
		return
	end
	record.Hurt = math.min(before + amount, 100)
	car.model:SetAttribute("Hurt", math.floor(record.Hurt))
	wear(car)
	local driver = car.seats[1].who
	if driver and before < Motors.Damage.Weak and record.Hurt >= Motors.Damage.Weak and record.Hurt < 100 and not hinted[driver] then
		hinted[driver] = true -- once each time they play
		Remotes.notify(driver, "It's losing power. Lalo on Rust St fixes cars.")
	end
	if record.Hurt < 100 then
		return
	end
	Remotes.WorldSound:FireAllClients("HitMetal", car.root.Position)
	car.model:SetAttribute("Boost", nil)
	if rng:NextNumber() < Motors.Damage.Fire * (how == "shot" and 1.3 or 1) then
		car.burning = os.clock() + Motors.Damage.Burns
		car.blowAt = os.clock() + rng:NextNumber(Motors.Damage.Blow[1], Motors.Damage.Blow[2])
		car.model:SetAttribute("Burning", true)
		People.danger(car.root.Position, 45)
	end
	for _, seat in car.seats do
		if seat.who then
			Remotes.notify(seat.who, car.burning and "The engine's on fire. Get out!" or "The engine's dead.")
		end
	end
	if car.owner then
		Cars.say(car.owner, ("Somebody told me what your %s looks like. Bring it to me, or have me bring it to you."):format(car.def.Plain))
	end
	task.spawn(Cars.onWreck, car)
end

function Cars.fix(car, left) -- left = how beat up it stays (Server.Mechanic's half job: the engine, not the window)
	car.record.Hurt, car.burning = left, nil
	car.model:SetAttribute("Hurt", left)
	if not left then
		car.record.Smashed, car.record.Wired = nil, nil
		car.model:SetAttribute("Smashed", nil)
		car.model:SetAttribute("Wired", nil)
	end
	car.model:SetAttribute("Burning", nil)
	wear(car)
end

function Cars.price(record) -- to fix it, all of it
	local hurt = record.Hurt or 0
	if hurt < 5 and not record.Smashed and not record.Wired then -- (a new window and ignition cost the least he'll get up for)
		return nil
	end
	return math.max(math.floor(Motors.Kinds[record.Kind].Price * Motors.Damage.Fix * hurt / 100 / 5) * 5, Motors.Damage.Least)
end

local function value(record) -- what Ray gives you for it
	return math.floor(Motors.Kinds[record.Kind].Price * (record.Wrecked and Motors.Scrap or Motors.SellBack * (1 - (record.Hurt or 0) / 250)))
end

-- Redline in the tank ---------------------------------------------------------------------------------
-- record.Fuel = seconds left, record.FuelQ = octane. How hard it kicks comes from the octane.
function Cars.gauge(car)
	local record, model = car.record, car.model
	local fuel = math.ceil((record.Fuel or 0) * 4) / 4
	if model:GetAttribute("Fuel") ~= fuel then
		model:SetAttribute("Fuel", fuel)
	end
	local share = math.clamp(((record.FuelQ or 86) - 86) / 34, 0, 1)
	model:SetAttribute("Kick", 1 + Motors.Boost.Least + (Motors.Boost.Most - Motors.Boost.Least) * share)
	if fuel <= 0 then
		model:SetAttribute("Boost", nil)
	end
end

function Cars.pour(player, car, cap)
	local choices = {}
	for _, entry in Inventory.goods(player) do
		if entry.K == "Can" then
			table.insert(choices, { Goods.key(entry), Goods.name(entry) })
		end
	end
	local function pour(key)
		local entry = Goods.find(Inventory.goods(player), key)
		local record = car.record
		local fuel = record.Fuel or 0
		if car.gone or not entry or entry.K ~= "Can" or (cap.Position - player.Character:GetPivot().Position).Magnitude > 12 then
			return
		elseif fuel > Motors.Boost.Tank - 2 then
			Remotes.notify(player, "The tank's full.")
			return
		end
		local octane = entry.Q or 86
		Inventory.takeGoods(player, key, 1)
		record.FuelQ = math.floor(((record.FuelQ or octane) * fuel + octane * Motors.Boost.Can) / (fuel + Motors.Boost.Can) + 0.5)
		record.Fuel = math.min(fuel + Motors.Boost.Can, Motors.Boost.Tank)
		Cars.gauge(car)
		Remotes.WorldSound:FireAllClients("Drink", cap.Position)
		Remotes.notify(player, ("That's %d seconds of boost. Don't waste it."):format(record.Fuel))
	end
	if #choices == 0 then
		Remotes.notify(player, "You don't have any Redline on you.")
	elseif #choices == 1 then
		pour(choices[1][1])
	else
		while #choices > 4 do
			table.remove(choices)
		end
		table.insert(choices, { "leave", "Never mind" })
		Dialog.open(player, cap, "Your " .. car.def.Plain, "Which one?", choices, pour)
	end
end

-- Buying and selling ---------------------------------------------------------------------------------
local function busy(car)
	if car.npc then
		return true
	end
	for _, seat in car.seats do
		if seat.who then
			return true
		end
	end
	return false
end

local function buy(player, kind, tint)
	local data, def = Data.get(player), Motors.Kinds[kind]
	if not data then
		return
	end
	local cruz = County.Inside.Favors.Cruz -- a number from County (Server.Inside)
	local price = math.floor(def.Price * (player:GetAttribute("NumberCruz") and 1 - cruz.Off or 1))
	local old = out[player]
	local line
	if #data.Cars >= Motors.Most then
		line = Motors.Ray.Full
	elseif old and busy(old) then
		line = "Get everybody out of the other one first."
	elseif Inventory.clean(player) < price and Inventory.bank(player) + Inventory.cash(player) >= price then
		line = Motors.Ray.Dirty -- the title goes on paper
	elseif not Inventory.payClean(player, price, "Bought a " .. def.Plain) then
		line = Motors.Ray.Short
	end
	if line then
		Remotes.Say:FireAllClients(ray, line)
		return
	end
	local record = { Id = HttpService:GenerateGUID(false), Kind = kind, Tint = tint, Trunk = { Items = {}, Cash = 0, Guns = {} } }
	table.insert(data.Cars, record)
	player:SetAttribute("CarKeys", true)
	if old then
		remove(old)
	end
	local car = spawnCar(player, record, curb(lot, kind))
	Remotes.Say:FireAllClients(ray, pick(Motors.Ray.Sold))
	Remotes.WorldSound:FireAllClients("Coins", ray:GetPivot().Position)
	Remotes.Waypoint:FireClient(player, car.root.Position, "Your " .. def.Plain, 120, "light")
	Moderation.log("Cars", "Bought a " .. def.Name .. " for $" .. price, player)
	if Phone.add(player, "Ray") then
		task.delay(6, say, player, Motors.Ray.First .. (old and " Your other one's in my back lot." or ""))
	elseif old then
		task.delay(4, say, player, "I put your other one in my back lot. Text me if you want to switch.")
	end
end

local function talk(player)
	local data = Data.get(player)
	local choices = {}
	for _, record in data and data.Cars or {} do
		local def = Motors.Kinds[record.Kind]
		table.insert(choices, { record.Id, ("Sell the %s, $%d"):format(def.Plain, value(record)) })
		local car = out[player]
		if car and car.record == record and Cars.price(record) and (car.root.Position - lot).Magnitude < 90 then
			table.insert(choices, 1, { "fix", "Fix it, $" .. Cars.price(record) })
		end
	end
	if #choices == 0 then
		table.insert(choices, { "how", "How do I buy one?" })
	end
	table.insert(choices, { "leave", "Just looking" })
	local torso = ray:FindFirstChild("HumanoidRootPart")
	Dialog.open(player, torso, "Ray", pick(Motors.Ray.Hello), choices, function(id)
		if id == "how" then
			Remotes.Say:FireAllClients(ray, Motors.Ray.How:format(Motors.Kinds[Motors.Order[1]].Price))
		elseif id == "fix" then
			local car = out[player]
			local price = car and Cars.price(car.record)
			if not price or (car.root.Position - lot).Magnitude > 90 or busy(car) then
				Remotes.Say:FireAllClients(ray, "Get out of it and leave it where I can see it.")
			elseif not Inventory.payBill(player, price, "Car repairs") then
				Remotes.Say:FireAllClients(ray, Motors.Ray.Short)
			else
				Remotes.Say:FireAllClients(ray, "Give me a second. And a bigger hammer.")
				for _ = 1, 4 do
					Remotes.WorldSound:FireAllClients("Wrench", car.root.Position)
					task.wait(1.1)
				end
				if not car.gone then
					Cars.fix(car)
					Remotes.Say:FireAllClients(ray, "Good as it ever was. Which wasn't that good.")
				end
			end
			return
		end
		local record, index = recordOf(data, id)
		if not record then
			return
		end
		local def, trunk, car = Motors.Kinds[record.Kind], record.Trunk, out[player]
		if #trunk.Items > 0 or #trunk.Guns > 0 or trunk.Cash > 0 then
			Remotes.Say:FireAllClients(ray, "You left something in the trunk. I didn't look. Go get it.")
			return
		elseif car and car.record == record then
			if busy(car) then
				Remotes.Say:FireAllClients(ray, "There's somebody in it.")
				return
			elseif (car.root.Position - lot).Magnitude > 150 then
				Remotes.Say:FireAllClients(ray, "Bring it here first. I have to see it.")
				return
			end
			remove(car)
		end
		table.remove(data.Cars, index)
		player:SetAttribute("CarKeys", #data.Cars > 0 or nil)
		if data.CarOut == record.Id then
			data.CarOut = nil
		end
		Inventory.addCash(player, value(record), "Sold the " .. def.Plain, false)
		Remotes.Say:FireAllClients(ray, "Pleasure. Somebody's gonna love it.")
	end)
end

-- Ray's phone ----------------------------------------------------------------------------------------------
local towing = {}
function Cars.fee(record) -- what Ray wants to bring it, or to put it back together first
	return record.Wrecked and math.floor(Motors.Kinds[record.Kind].Price * Motors.Rebuild) or Motors.Tow + ((record.Hurt or 0) >= 100 and Cars.price(record) or 0)
end
local function bring(player, record)
	local data, car = Data.get(player), out[player]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if towing[player] then
		say(player, "I'm on my way. Relax.")
	elseif player:GetAttribute("Inside") or player:GetAttribute("Jailed") or player:GetAttribute("InCar") or not root then
		say(player, player:GetAttribute("InCar") and "You're sitting in a car right now." or "Go stand outside, then text me.")
	elseif Combat.inCombat(player) or (player:GetAttribute("Wanted") or 0) > 0 then
		say(player, "Not with all that going on around you. Call me when it's quiet.")
	elseif car and busy(car) then
		say(player, "Somebody's in it. I'm not a repo man. Well. I am, but not today.")
	elseif car and car.strip then
		say(player, "Somebody's taking it apart right now. I can hear it from here.")
	elseif not Inventory.payBill(player, Cars.fee(record), record.Wrecked and "Car put back together" or "Tow truck") then
		say(player, "It's $" .. Cars.fee(record) .. (record.Wrecked and " to put it back together." or " for the tow.") .. " You don't have it.")
	else
		towing[player] = true
		local fee = Cars.fee(record)
		local hurt, wrecked = record.Hurt, record.Wrecked
		say(player, record.Wrecked and "Four wheels, two doors and a miracle. $" .. fee .. "." or pick({ "On the way. $" .. fee .. ".", "Two minutes. $" .. fee .. ".", "Alright. Stay where I can see you." }))
		if record.Wrecked or (record.Hurt or 0) >= 100 then
			record.Hurt = nil
		end
		record.Wrecked = nil
		task.wait(rng:NextNumber(9, 16))
		towing[player] = nil
		root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		car = out[player]
		if not player.Parent or not recordOf(data, record.Id) then
			return
		end
		if not root or player:GetAttribute("Jailed") or car and busy(car) then -- couldn't drop it off: nobody pays for that
			record.Hurt, record.Wrecked = hurt, wrecked
			Inventory.addBank(player, fee, "Tow money back")
			say(player, "Couldn't get it to you. Your $" .. fee .. " is back in the bank.")
			return
		end
		local near = player:GetAttribute("Inside") and homeOf(player) or root.Position
		if car then
			remove(car)
		end
		car = spawnCar(player, record, streetNear(near, record.Kind) or curb(near, record.Kind))
		Remotes.WorldSound:FireAllClients("Horn", car.root.Position)
		local far = math.floor((car.root.Position - near).Magnitude / 3)
		say(player, "It's right by you, " .. far .. " steps away. Look for the light. Keys are in it.")
		Remotes.Waypoint:FireClient(player, car.root.Position, "Your " .. car.def.Plain, 900, "light")
	end
end

local function answers(player, index)
	local data, car = Data.get(player), out[player]
	if index == 4 then
		local list = {}
		for _, kind in Motors.Order do
			table.insert(list, ("%s, $%d"):format(Motors.Kinds[kind].Plain, Motors.Kinds[kind].Price))
		end
		say(player, table.concat(list, ". ") .. ". Lot's on the corner across from the taco place.")
		Remotes.Waypoint:FireClient(player, lot, "Ray's Autos", 120, "light")
	elseif #data.Cars == 0 then
		say(player, "You don't have a car. I can fix that.")
	elseif index == 1 then
		if car then
			say(player, "Found it.")
			Remotes.Waypoint:FireClient(player, car.root.Position, "Your " .. car.def.Plain, 120, "light")
		else
			local record = recordOf(data, data.CarOut) or data.Cars[1]
			say(player, record.Wrecked and "What's left of it is in my back lot. $" .. Cars.fee(record) .. " and it drives again." or "It's in my back lot. Want it?")
		end
	elseif index == 2 then
		bring(player, recordOf(data, data.CarOut) or data.Cars[1])
	elseif index == 3 then
		local _, now = recordOf(data, data.CarOut)
		if #data.Cars < 2 then
			say(player, "What other one? You got one car.")
		else
			bring(player, data.Cars[(now or 0) % #data.Cars + 1])
		end
	end
end

-- Keeping an eye on them ---------------------------------------------------------------------------------------
local function runOver(car, driver) -- no driver = one of the people who live here
	local root, low = car.root, car.def.Low
	local velocity = root.AssemblyLinearVelocity
	local speed = velocity.Magnitude
	if speed < 4 then
		return
	end
	local hurts = speed >= Motors.Hurts
	local now = os.clock()
	local function struck(body)
		local spot = root.CFrame:PointToObjectSpace(body.Position)
		if math.abs(spot.X) > low[1] / 2 + 1.1 or math.abs(spot.Z) > low[3] / 2 + 1.2 + speed * 0.09 or math.abs(spot.Y) > 5 or (car.hit[body] or 0) > now then
			return false
		end
		if velocity:Dot(body.Position - root.Position) < 0 then
			return false -- it's already past them
		end
		car.hit[body] = now + 1.6
		if hurts then
			Remotes.WorldSound:FireAllClients("CarHit", body.Position)
		end
		return true
	end
	local damage = (speed - Motors.Hurts) * 1.5 * (car.def.Heavy and 1.5 or 1) + 12
	-- thrown, down on the ground for a few seconds, then up and limping for a while (Config.CarHit)
	local function knocked(player)
		local hit, character = Config.CarHit, player.Character
		local share = math.clamp((speed - Motors.Hurts) / (hit.Fast - Motors.Hurts), 0, 1)
		character:SetAttribute("Thrown", velocity * hit.Throw + Vector3.yAxis * (10 + share * 14))
		character:SetAttribute("LimpUntil", workspace:GetServerTimeNow() + hit.Limp)
		Police.stun(player, hit.Down[1] + (hit.Down[2] - hit.Down[1]) * share)
		task.delay(1, function()
			if character.Parent then
				character:SetAttribute("Thrown", nil)
			end
		end)
	end
	for _, player in Players:GetPlayers() do
		local body = not riding[player] and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if body and hurts and not driver and struck(body) then
			player.Character.Humanoid:TakeDamage(damage * 0.6)
			knocked(player)
		elseif body and hurts and driver and struck(body) and Combat.hurt(driver, player, damage, "ran over ", player:GetAttribute("OnDuty") and "Cop" or "HitRun") then
			knocked(player)
		end
	end
	for model, person in table.clone(People.each()) do
		if person:alive() and person.root and struck(person.root) then
			person:knock(hurts and 2.4 or 1.1) -- slowly, it only shoves them out of the way
			local side = root.CFrame.RightVector * (root.CFrame:PointToObjectSpace(person.root.Position).X > 0 and 1 or -1)
			person.root:ApplyImpulse((hurts and velocity * 0.55 + Vector3.yAxis * 14 or side * 26) * person.root.AssemblyMass)
			if hurts and driver and People.hit(model, damage, driver) then
				Protection.crime(driver, "ran somebody over", People.isCop(model) and "Cop" or "HitRun")
			end
			if hurts then -- (a nudge is just a nudge)
				People.danger(person.root.Position, 24, true)
			end
		end
	end
end

-- It stopped a lot faster than brakes can stop it.
local function crash(car)
	local D, root = Motors.Damage, car.root
	local velocity = root.AssemblyLinearVelocity
	local before = car.before
	car.before = not root.Anchored and velocity or nil
	if not before or root.Anchored then
		return
	end
	local lost = ((before - velocity) * FLAT).Magnitude
	if lost < D.From or os.clock() < (car.crashed or 0) then
		return
	end
	car.crashed = os.clock() + 0.35
	car.felt = (lost - D.From) * D.Each
	local driver = car.seats[1].who
	for _, other in Players:GetPlayers() do -- the driver's own device already played it
		if other ~= driver then
			Remotes.WorldSound:FireClient(other, "Crunch", root.Position)
		end
	end
	if not (car.owner and Protection.isProtected(car.owner)) then
		Cars.hurt(car, (lost - D.From) * D.Each * (car.def.Heavy and 0.6 or 1), "crash")
	end
	if before.Magnitude > 4 then -- whatever it ran into can't always feel it by itself
		local way, hit, near = (before * FLAT).Unit, nil, nil
		for _, other in byModel do
			local off = (other.root.Position - root.Position) * FLAT
			if other ~= car and off.Magnitude < (other.root.Anchored and 18 or 27) and off:Dot(way) > 2 and (off - way * off:Dot(way)).Magnitude < 8 and (not near or off.Magnitude < near) then
				hit, near = other, off.Magnitude
			end
		end
		if hit and not (hit.owner and Protection.isProtected(hit.owner)) then
			local felt = os.clock() < (hit.crashed or 0) and hit.felt or 0 -- it already took that much
			Cars.hurt(hit, (lost - D.From) * D.Each * 0.7 * (hit.def.Heavy and 0.6 or 1) - felt, "crash")
			if not hit.root.Anchored then
				hit.crashed, hit.felt = os.clock() + 0.35, 100
				task.spawn(Cars.onCrash, hit, lost)
			elseif lost > 24 and not hit.strip and not hit.def.Heavy then
				hit.root.Anchored = false
				hit.rolling = os.clock()
				hit.root.AssemblyLinearVelocity = way * math.min(lost * 0.22, 12)
			end
		end
	end
	for _, seat in car.seats do
		local humanoid = seat.who and lost > D.Hurts and seat.who.Character and seat.who.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:TakeDamage((lost - D.Hurts) * D.Body)
		end
	end
	task.spawn(Cars.onCrash, car, lost)
end

-- Burning long enough, it goes up (owner, Dec 18): everybody close gets hurt and thrown, the cars
-- next to it take a hit (and can catch too), and the husk keeps burning. Client.CarFx draws it
-- (model attribute Blown = server time). by = whoever lit it, if anybody.
function Cars.explode(car, by)
	local model = car.model
	if car.gone or not model.Parent or model:GetAttribute("Blown") then
		return
	end
	local B = Motors.Damage.Blast
	local body = model:FindFirstChild("Body")
	local center = (body or car.root).Position
	model:SetAttribute("Blown", workspace:GetServerTimeNow())
	if car.record then
		car.record.Hurt = 100
	end
	model:SetAttribute("Hurt", 100)
	model:SetAttribute("Boost", nil)
	if not car.burning and not car.strip then -- what's left keeps burning a while
		car.burning = os.clock() + 40
		model:SetAttribute("Burning", true)
	end
	Remotes.WorldSound:FireAllClients("CarBlast", center)
	People.danger(center, 80)
	local look = RaycastParams.new()
	look.FilterType = Enum.RaycastFilterType.Exclude
	local skip = { model }
	for _, player in Players:GetPlayers() do
		table.insert(skip, player.Character)
	end
	for other in People.each() do
		table.insert(skip, other)
	end
	look.FilterDescendantsInstances = skip
	local from = center + Vector3.yAxis * 2
	local function share(position) -- 1 right next to it, 0 at the edge, less behind a wall
		local away = (position - center).Magnitude
		if away > B.Reach then
			return 0
		end
		local s = (1 - away / B.Reach) ^ 0.8
		if workspace:Raycast(from, position - from, look) then
			s *= B.Cover
		end
		return s
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local ride = riding[player]
		local s = root and humanoid and (ride and ride.car == car and 1 or share(root.Position)) or 0
		if s > 0 then
			if ride then
				getOut(player, true)
			end
			humanoid:TakeDamage(B.Most * s)
			if s > B.Down and humanoid.Health > 0 and not player:GetAttribute("Downed") then
				local way = ((root.Position - center) * FLAT)
				way = way.Magnitude > 0.1 and way.Unit or Vector3.xAxis
				character:SetAttribute("Thrown", way * B.Throw * s + Vector3.yAxis * (14 + 20 * s))
				character:SetAttribute("LimpUntil", workspace:GetServerTimeNow() + 30 * s)
				Police.stun(player, 2 + 3 * s)
				task.delay(1, function()
					if character.Parent then
						character:SetAttribute("Thrown", nil)
					end
				end)
			end
		end
	end
	for other, person in table.clone(People.each()) do
		local s = person:alive() and person.root and share(person.root.Position) or 0
		if s > 0 then
			if s > B.Down then
				person:knock(2 + 3 * s)
				local way = ((person.root.Position - center) * FLAT)
				way = way.Magnitude > 0.1 and way.Unit or Vector3.xAxis
				person.root:ApplyImpulse((way * B.Throw * s + Vector3.yAxis * (14 + 20 * s)) * person.root.AssemblyMass)
			end
			People.hit(other, B.Most * s * 0.8, by)
		end
	end
	for _, near in byModel do -- the cars around it
		if near ~= car and not near.gone then
			local s = share(near.root.Position)
			if s > 0 then
				Cars.hurt(near, B.Cars * s, "crash")
			end
		end
	end
end

local function burn(car)
	if car.blowAt and os.clock() > car.blowAt then
		car.blowAt = nil
		Cars.explode(car, car.lighter)
	end
	if os.clock() > car.burning then
		car.burning = nil
		car.model:SetAttribute("Burning", nil)
		local paint = car.model:FindFirstChild("Body") and car.model.Body:FindFirstChildOfClass("SurfaceAppearance")
		if paint then
			paint.Color = paint.Color:Lerp(Color3.fromRGB(34, 30, 28), 0.8)
		end
		return
	end
	for _, player in Players:GetPlayers() do
		local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local ride = riding[player]
		if body and (ride and ride.car == car or not ride and (body.Position - (car.root.CFrame * at(0, 1, -car.def.Low[3] * 0.33)).Position).Magnitude < 5) then
			player.Character.Humanoid:TakeDamage(0.6)
		end
	end
end

-- How high the ground is under a car, anywhere on the map (the roads in The Hills run 140 up). nil = nothing
-- within 45 studs under it: it's flying.
local below = RaycastParams.new()
below.RespectCanCollide = true
local function groundUnder(root)
	below.FilterDescendantsInstances = { folder, workspace:FindFirstChild("People") }
	for _, player in Players:GetPlayers() do
		if player.Character then
			below:AddToFilter(player.Character)
		end
	end
	local hit = workspace:Raycast(root.Position + Vector3.yAxis * 2, Vector3.yAxis * -47, below)
	return hit and hit.Position.Y or nil
end

local function check(car, dt)
	local root = car.root
	local driver = car.seats[1].who
	local now = os.clock()
	crash(car)
	if car.burning then
		burn(car)
	end
	if car.model:GetAttribute("Boost") then
		if not driver then
			car.model:SetAttribute("Boost", nil)
		else
			car.kicked = now
			car.record.Fuel = math.max((car.record.Fuel or 0) - 0.1, 0)
			Cars.gauge(car)
		end
	end
	if car.npc then
		if not root.Anchored then
			runOver(car)
		end
	elseif driver and not root.Anchored then
		runOver(car, driver)
		if now - car.safeAt > 0.5 then
			local moved = ((root.Position - car.safe.Position) * FLAT).Magnitude
			local kick = now - (car.kicked or -99) < 5 and car.model:GetAttribute("Kick") or 1
			local allowed = car.def.Top * 1.45 * kick * (now - car.safeAt) + 14
			if moved > allowed or root.Position.Y > 60 and not groundUnder(root) or root.Position.Y < -20 then
				root.CFrame, root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = car.safe, Vector3.zero, Vector3.zero
				car.before, car.crashed = nil, now + 1
				Security.addSuspicion(driver, moved > allowed + 60 and 3 or 1, moved > allowed and ("Car moved %d studs too far"):format(moved - allowed) or "Car in the air")
			else
				car.safe = root.CFrame
			end
			car.safeAt = now
		end
	elseif not driver and not root.Anchored then
		local left = speedOf(car)
		if left < 0.7 and root.CFrame.UpVector.Y > 0.5 or now - (car.rolling or 0) > 7 then
			local floor = root.Position.Y > 40 and groundUnder(root)
			if root.CFrame.UpVector.Y < 0.5 or root.Position.Y > 40 and not floor then -- on its roof: back on its wheels
				local look = root.CFrame.LookVector * FLAT
				root.CFrame = CFrame.lookAlong(V(root.Position.X, (floor or groundUnder(root) or 0) + car.def.Low[4] + 0.6, root.Position.Z), look.Magnitude > 0.1 and look or Vector3.zAxis)
			end
			root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			root.Anchored = true
			car.chassis = nil
		end
	end
end

-- Warehouse bays ---------------------------------------------------------------------------------------------------------
-- A real bay (the Rust St Warehouse, CityBuilder.blockNorthWest) is a room in the city: the renter rolls up slowly and
-- square to their own gate and it lifts, like a clicker on the visor; then they just drive in. Who's inside comes from
-- where they sit (Server.Property).
local BAY = { Out = 16, Wide = 6, Slow = 16 } -- (how far out the door starts noticing you, how far either side, how fast)
local function relocate(car, ground) -- the car (and whoever's in it) somewhere else at once, on the ground at ground
	local root, low = car.root, car.def.Low
	for _, seat in car.seats do
		if seat.who then
			Security.allowTeleport(seat.who, 3)
		end
	end
	root.Anchored = true
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	car.model:PivotTo(ground * at(0, low[4], low[5]))
	car.safe, car.safeAt, car.before, car.crashed = root.CFrame, os.clock(), nil, os.clock() + 1.5
	local driver = car.seats[1].who
	task.delay(0.15, function()
		if driver and car.seats[1].who == driver and not car.gone then
			root.Anchored = false
			root:SetNetworkOwner(driver)
		end
	end)
end

local function clicker(place, frame, isOpen, open) -- a real bay, or a house's garage: the gate lifts for its renter's car rolling up to it
	if isOpen or place.home.Sealed then
		return
	end
	for _, car in byModel do
		local driver = car.seats[1].who
		if driver == place.owner and not car.gone and speedOf(car) < BAY.Slow then
			local spot = frame:PointToObjectSpace(groundOf(car).Position)
			if math.abs(spot.X) < BAY.Wide and (spot.Z < 0 or place.garage and spot.Z < BAY.Out) and spot.Z > -(BAY.Out + car.def.Low[3] / 2) then
				if math.abs(frame:VectorToObjectSpace(car.root.CFrame.LookVector).Z) > 0.8 then
					open()
					return
				end
			end
		end
	end
end

local function bays()
	for _, place in Property.all() do
		if place.owner and place.home then
			if place.garage then -- a house in The Hills
				local curtain = place.garage:FindFirstChild("Curtain")
				if curtain then
					clicker(place, curtain.CFrame, Doors.isOpen(place.garage), function()
						Doors.set(place.garage, true)
					end)
				end
			elseif place.size == "Warehouse" then
				clicker(place, place.door.CFrame, place.door:GetAttribute("Open"), function()
					Property.setOpen(place, true)
				end)
			end
		end
	end
end

-- Ray's lot ------------------------------------------------------------------------------------------------------------
local function openLot()
	local spots = workspace:FindFirstChild("CarLot")
	if not spots then
		return
	end
	lot = spots.Ray.Position
	ray = Looks.npc("Ray")
	ray.Name = "Ray"
	ray:PivotTo(spots.Ray.CFrame * at(0, ray:GetAttribute("StandHeight") - spots.Ray.Size.Y / 2, 0))
	ray.HumanoidRootPart.Anchored = true
	ray.Parent = workspace
	Use.idle(ray)
	Use.on(Use.prompt(ray.HumanoidRootPart, "Talk", "Ray"), ray.HumanoidRootPart, talk)
	for i, kind in Motors.Order do
		local spot = spots:FindFirstChild(kind)
		if spot then
			local def = Motors.Kinds[kind]
			local model = build(kind, i, spot.CFrame * at(0, -spot.Size.Y / 2, 0))
			model.Parent = spots
			local board = spots:FindFirstChild(kind .. "Price")
			local prompt = Use.prompt(board, "Buy it, $" .. def.Price, ("%s, trunk holds %d lb"):format(def.Name, def.Trunk), 0.9)
			prompt.MaxActivationDistance = 6
			Use.on(prompt, board, function(player)
				buy(player, kind, rng:NextInteger(1, #def.Tints))
			end)
		end
	end
end

-- Players ---------------------------------------------------------------------------------------------------------------------
function Cars.setup(player)
	local data = Data.get(player)
	if not data then
		return
	end
	for _, name in { "Stunned", "Jailed" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if player:GetAttribute(name) then
				getOut(player, true)
			end
		end)
	end
	local function onCharacter(character)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid then
			humanoid.Died:Connect(function()
				getOut(player)
			end)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	if #data.Cars > 0 then
		task.delay(3, function()
			if player.Parent and not out[player] then
				local record = recordOf(data, data.CarOut) or data.Cars[1]
				if Motors.Kinds[record.Kind] and not record.Wrecked then
					spawnCar(player, record, curb(homeOf(player), record.Kind))
				end
			end
		end)
	end
end

function Cars.leaving(player)
	getOut(player, true)
	towing[player], lately[player] = nil, nil
	if out[player] then
		remove(out[player])
	end
end

function Cars.init()
	PhysicsService:RegisterCollisionGroup("Cars")
	PhysicsService:CollisionGroupSetCollidable("Cars", "People", false)
	PhysicsService:RegisterCollisionGroup("Boarding")
	PhysicsService:CollisionGroupSetCollidable("Cars", "Boarding", false)
	Police.unseat = getOut
	Police.carOf = function(character)
		local player = Players:GetPlayerFromCharacter(character)
		return player and riding[player] and riding[player].car.model
	end
	openLot()
	Phone.onAsk("Ray", answers)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(bays)
			if not ok then
				warn("Cars bays: " .. tostring(err))
			end
		end
	end)

	Security.on(Remotes.CarOut, { rate = 2, burst = 4, types = {} }, function(player)
		-- with the law on you or a gun in your hand, no slow door: straight out
		local character = player.Character
		local armed = character and character:FindFirstChildOfClass("Tool") ~= nil
		getOut(player, (player:GetAttribute("Wanted") or 0) > 0 or armed or player:GetAttribute("Ordered") ~= nil or player:GetAttribute("Jacked") ~= nil)
	end)
	Security.on(Remotes.Jack, { rate = 2, burst = 3, types = {} }, shove)
	Security.on(Remotes.Horn, { rate = 3, burst = 5, types = {} }, function(player)
		local ride = riding[player]
		if ride and ride.seat.index == 1 and ride.car.def.Police then
			ride.car.model:SetAttribute("Siren", ride.car.model:GetAttribute("Siren") ~= 2 and 2 or nil)
		elseif ride and ride.seat.index == 1 then
			Remotes.WorldSound:FireAllClients(ride.car.def.Heavy and "TruckHorn" or "Horn", ride.car.root.Position)
		end
	end)

	Security.on(Remotes.Lights, { rate = 3, burst = 5, types = {} }, function(player)
		local ride = riding[player]
		if ride and ride.seat.index == 1 then
			lamps(ride.car)
			ride.car.wants = not ride.car.lit
			lamps(ride.car)
		end
	end)

	-- the car keys (Client.Hotbar): close by it chirps and flashes; from further off you get the way there
	Security.on(Remotes.Keys, { rate = 2, burst = 4, types = {} }, function(player)
		local car, root = out[player], player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root or riding[player] then
			return
		elseif not car or not car.root.Parent then
			Remotes.notify(player, "Your car isn't out on the street. Open Garage on your phone.")
			return
		end
		if (car.root.Position - root.Position).Magnitude < 130 then
			car.model:SetAttribute("Chirp", (car.model:GetAttribute("Chirp") or 0) + 1)
			Remotes.WorldSound:FireAllClients("Chirp", car.root.Position)
		else
			Remotes.Waypoint:FireClient(player, car.root.Position, "Pinned")
			Remotes.notify(player, "Too far to hear it. Follow the blue line to your car.")
		end
	end)
	Security.on(Remotes.Radio, { rate = 4, burst = 6, types = { "number" } }, function(player, station) -- Client.Radio
		local ride = riding[player]
		local count = #require(ReplicatedStorage.Shared.Radio).Stations
		if ride and ride.seat.index == 1 and station == station and station % 1 == 0 and station >= 0 and station <= count then
			ride.car.model:SetAttribute("Radio", station > 0 and station or nil)
		end
	end)

	Security.on(Remotes.Boost, { rate = 6, burst = 8, types = { "boolean" } }, function(player, on)
		local ride = riding[player]
		local car = ride and ride.seat.index == 1 and ride.car
		if not car or on and ((car.record.Fuel or 0) <= 0 or player:GetAttribute("Cuffed")) then
			return
		end
		car.model:SetAttribute("Boost", on or nil)
		if on then
			car.kicked = os.clock()
			Remotes.WorldSound:FireAllClients("Backfire", (car.root.CFrame * at(0, 0, car.def.Low[3] / 2)).Position)
			if Cars.boosted then
				Cars.boosted(player)
			end
		end
	end)

	-- a bullet through the glass finds whoever's sitting there
	Combat.onBullet(function(player, part, position, damage)
		local car = byModel[part:FindFirstAncestorOfClass("Model")]
		if not car or not damage or damage <= 0 then
			return
		end
		Remotes.WorldSound:FireAllClients("HitMetal", position)
		if not (car.owner and car.owner ~= player and Protection.isProtected(car.owner)) then
			Cars.hurt(car, damage * Motors.Damage.Bullet, "shot")
		end
		if car.root.CFrame:PointToObjectSpace(position).Y < car.def.Low[2] * 0.2 then
			return -- into the door or the engine
		end
		local best, bestAway
		for _, seat in car.seats do
			local away = seat.who and seat.who ~= player and (seat.part.Position - position).Magnitude
			if away and away < 6 and (not best or away < bestAway) then
				best, bestAway = seat.who, away
			end
		end
		if best then
			Combat.hurt(player, best, damage * 0.6)
		end
	end)

	RunService.Heartbeat:Connect(function(dt)
		for _, car in byModel do
			if car.rolling and not car.root.Anchored and not car.seats[1].who then
				car.chassis = car.chassis or Chassis.new(car.model)
				local characters = {}
				for _, seat in car.seats do
					if seat.who and seat.who.Character then
						table.insert(characters, seat.who.Character)
					end
				end
				Chassis.ignore(car.chassis, characters)
				local speed = car.root.AssemblyLinearVelocity:Dot(car.root.CFrame.LookVector)
				Chassis.step(car.chassis, speed > 2.2 and -0.6 or 0, 0, speed < 3, 0, dt)
			end
		end
	end)
	task.spawn(function()
		local tick = 0
		while true do
			task.wait(0.1)
			tick += 1
			for _, car in table.clone(byModel) do
				local ok, problem = pcall(check, car)
				if not ok then
					warn("Car check: " .. tostring(problem))
				end
				if tick % 10 == 0 then
					if car.owner or car.holder or car.lent or car.def.Police then
						local friends = {}
						for _, other in Players:GetPlayers() do
							if mine(other, car) then
								table.insert(friends, other.UserId)
							end
						end
						car.model:SetAttribute("Friends", table.concat(friends, ","))
					end
					if car.backOpen and speedOf(car) > 8 then
						Cars.openBack(car, false)
					end
					local trunk = car.record.Trunk
					car.model:SetAttribute("Fill", math.clamp((Goods.weight(trunk.Items) + Goods.extra(trunk.Guns, trunk.Cash)) / car.def.Trunk, 0, 1))
					if car.alarm and car.alarm > os.clock() then
						car.lit = nil
						continue -- they're blinking (Server.Theft)
					end
					lamps(car)
				end
			end
		end
	end)
end

-- For the other systems: leaving a car somewhere, and Server.Theft
Cars.free, Cars.clear, Cars.spawn, Cars.remove, Cars.getIn = curb, clear, spawnCar, remove, getIn
Cars.mine, Cars.busy, Cars.speedOf, Cars.all, Cars.say = mine, busy, speedOf, byModel, say
Cars.bring, Cars.recordOf, Cars.out = bring, recordOf, out
Cars.show, Cars.beside, Cars.group = show, beside, folder
function Cars.last(player) -- the car they're in, or just got out of, and how long ago
	local ride = riding[player]
	local was = lately[player]
	if ride then
		return ride.car, 0
	elseif was and not was.car.gone then
		return was.car, os.clock() - was.at
	end
	return nil, math.huge
end

return Cars
