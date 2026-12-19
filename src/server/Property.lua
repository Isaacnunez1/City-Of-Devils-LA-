--[[
	Property: renting. Every marked door in the city can be rented. Your setup
	belongs to you, not to the address: when you join, you get your usual place
	if it's free, or any free place of the same size, and your machines load in.

	  * Rent is paid every in-game day, from the bank first, then your pocket.
	    It only counts while you're online.
	  * Miss it and you get a warning. Still short after that, and you're out:
	    everything inside goes to the landlord's storage until you pay the fee.
	  * Other players can kick a door in and take what they find. A floor stash
	    is the only thing they can't see.

	Real rooms (owner, Dec 17: nothing teleports you): a place whose building has a Room part
	with its address (tag HomeRoom, from KitBuilder Kit.insides()) is that room, in the city. You
	open the door and walk in; who's inside is worked out from where they stand. Every place is one
	(Round 64): the rooms under the map are gone, and a door without a room isn't offered for rent.
]]

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Rooms = require(ReplicatedStorage.Shared.Rooms)
local Remotes = require(script.Parent.Remotes)
local Data = require(script.Parent.Data)
local Security = require(script.Parent.Security)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)
local Moderation = require(script.Parent.Moderation)
local Machines = require(script.Parent.Machines)
local Doors = require(script.Parent.Doors)
local Phone = require(script.Parent.Phone)
local Use = require(script.Parent.Use)

local Property = {}

local DAY = Config.DayLengthMinutes * 60

local places = {} -- [address] = { address, size, door, origin, owner, home, site, room, people, openUntil }
local ordered = {} -- the same places in a fixed order
local placeOf = {} -- [player] = { place, ... } every place they rent (Config.MostHomes homes and Config.MostWarehouses warehouses)
local insideOf = {} -- [player] = the place they're standing in
local street = {} -- [player] = site for machines left outside
local watching = {} -- [player] = { [stranger] = seconds they've been outside }
local leaving = {} -- [player] = time they texted "I'm moving out"

local roomsFolder = Instance.new("Folder")
roomsFolder.Name = "Interiors"
roomsFolder.Parent = workspace

local function say(player, text)
	Phone.text(player, "Landlord", text)
end

-- Every lease a player has, oldest first. Saves from before you could rent two had a single data.Home: it becomes the first.
local function homesOf(data)
	if data.Home then
		data.Homes = data.Homes or {}
		table.insert(data.Homes, 1, data.Home)
		data.Home = nil
	end
	data.Homes = data.Homes or {}
	return data.Homes
end

local function placeFor(player, home) -- the place a lease is in right now (nil while the building's full)
	for _, place in placeOf[player] or {} do
		if place.home == home then
			return place
		end
	end
	return nil
end

-- Player attributes: Home = the first address (the one on your keys), Homes = all of them, split by "|".
local function keys(player)
	if not player.Parent then
		return
	end
	local list = {}
	for _, place in placeOf[player] or {} do
		table.insert(list, place.address)
	end
	player:SetAttribute("Home", list[1])
	player:SetAttribute("Homes", #list > 0 and table.concat(list, "|") or nil)
end

-- Police tape across the door.
local function tape(door, on)
	local old = door:FindFirstChild("Tape")
	if on == (old ~= nil) then
		return
	elseif old then
		old:Destroy()
		return
	end
	local model = Instance.new("Model")
	model.Name = "Tape"
	for i, tilt in { 0.5, -0.42, 0.06 } do
		local strip = Instance.new("Part")
		strip.Size = Vector3.new(i == 3 and 5 or 5.8, 0.42, 0.04)
		strip.Color, strip.Material = Color3.fromRGB(176, 146, 34), Enum.Material.SmoothPlastic
		strip.Anchored, strip.CanCollide, strip.CanQuery, strip.CanTouch = true, false, false, false
		strip.CFrame = door.CFrame * CFrame.new(0, i == 3 and -0.9 or 0.2, -0.62 - i * 0.04) * CFrame.Angles(0, 0, tilt)
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.SizingMode, gui.PixelsPerStud = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 60
		gui.LightInfluence = 1
		local label = Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		label.Text, label.Font, label.TextScaled, label.TextColor3 = "POLICE LINE   DO NOT CROSS   POLICE LINE", Enum.Font.GothamBold, true, Color3.fromRGB(24, 22, 18)
		label.Parent = gui
		gui.Parent = strip
		strip.Parent = model
	end
	model.Parent = door
end

local function realDoors(place) -- the kit door(s) in the wall behind the address
	if not place.doors or #place.doors == 0 then -- (empty until Server.Doors has looked round the city)
		place.doors = {}
		for _, model in Doors.near(place.door.Position, 4) do
			if model:GetAttribute("Home") == place.address then
				table.insert(place.doors, model)
			end
		end
	end
	return place.doors
end

local function swing(place)
	if not place.real then
		return
	end
	local open = (place.openUntil ~= nil or place.doorOpen == true) and not (place.home and place.home.Sealed)
		or place.letOut == true -- somebody inside opened it to leave
	for _, model in realDoors(place) do
		Doors.set(model, open)
	end
	place.door:SetAttribute("Open", open or nil)
end

local function showDoor(place)
	swing(place)
	local sealed = place.home ~= nil and place.home.Sealed ~= nil
	place.door:SetAttribute("OwnerId", place.owner and place.owner.UserId or 0)
	place.door:SetAttribute("Broken", place.openUntil ~= nil)
	place.door:SetAttribute("Sealed", sealed or nil)
	tape(place.door, sealed)
	local sign = place.door:FindFirstChild("ForRent")
	if sign then
		local away = place.owner or place.door:GetAttribute("Expecting") -- (somebody is at the door waiting for a box: they live here)
		sign.Transparency = away and 1 or 0
		for _, post in sign:GetChildren() do
			if post:IsA("BasePart") then
				post.Transparency = sign.Transparency
			end
		end
		local gui = sign:FindFirstChildOfClass("SurfaceGui")
		if gui then
			gui.Enabled = not away
		end
	end
end

-- Going in and out ----------------------------------------------------------------
local enterHooks, leaveHooks = {}, {}
function Property.onEnter(fn) -- fn(player, place, kicked)
	table.insert(enterHooks, fn)
end
function Property.onLeave(fn) -- fn(player, place) once they're standing outside
	table.insert(leaveHooks, fn)
end

local function goIn(_player, place)
	if not place.room then
		return
	end
	place.doorOpen = true -- the door opens; they walk in themselves
	swing(place)
end

local function goOut(player)
	local place = insideOf[player]
	if not place then
		return
	end
	insideOf[player] = nil
	place.people[player] = nil
	player:SetAttribute("Inside", nil) -- (nobody is moved: they're already standing where they are)
	for _, fn in leaveHooks do
		task.spawn(fn, player, place)
	end
end

-- In or out without being moved: walking through a real room's door (track, below), or sitting in a car.
-- kicked = they came in through a door somebody kicked in, and it isn't theirs.
function Property.enterBy(player, place, kicked)
	if not place.room or insideOf[player] == place then
		return
	end
	for _, fn in enterHooks do
		task.spawn(fn, player, place, kicked)
	end
	insideOf[player] = place
	place.people[player] = true
	player:SetAttribute("Inside", place.address)
end

function Property.leaveBy(player)
	local place = insideOf[player]
	if not place then
		return
	end
	insideOf[player] = nil
	place.people[player] = nil
	player:SetAttribute("Inside", nil)
	for _, fn in leaveHooks do
		task.spawn(fn, player, place)
	end
end

-- They're being taken somewhere else (Server.Jail moves them).
function Property.release(player)
	local place = insideOf[player]
	if place then
		insideOf[player] = nil
		place.people[player] = nil
	end
end

-- Moving in -------------------------------------------------------------------------
local function boxesRecord(home, shape)
	local size = shape or Rooms.Sizes[home.Size]
	local x = size.DoorX + 4.5 > size.Width / 2 - 1.5 and size.DoorX - 4.5 or size.DoorX + 4.5
	return { K = "Boxes", X = x, Z = -size.Depth / 2 + 1.6, R = 0, S = { Items = home.Boxes } }
end

local function showBoxes(place)
	if #place.home.Boxes > 0 then
		for _, live in place.site.live do
			if live.record.K == "Boxes" then
				return
			end
		end
		Machines.build(place.site, boxesRecord(place.home, place.shape))
	end
end

-- What was already in there (owner, Dec 19): the mattress and couch that come with a place are real
-- furniture while you rent it. Sit on them, turn them, carry them off or throw them out. The ones nobody
-- touched stay behind when you leave. A piece that came with the place keeps its address (record.Came)
-- and stands where it stood, even where you can't set things down yourself. home.Furn = it's been done.
-- (A builder can also say it on the part: attribute Comes = the item, EstatesBuilder.)
local COMES = { Mattress = "FloorBed", Couch = "Sofa", Boxes = false } -- [what the builders call it] = item (false: just gone)
local function fixtures(place) -- found once, and hidden while somebody rents it
	if place.fixtures then
		return place.fixtures
	end
	place.fixtures = {}
	local box = place.real.Parent
	local rooms = {}
	for _, p in box:GetDescendants() do
		if p:HasTag("HomeRoom") then
			table.insert(rooms, p)
		end
	end
	for _, p in box:GetDescendants() do
		if p:IsA("BasePart") and (p:GetAttribute("Comes") or p:IsA("MeshPart") and COMES[p.Name] ~= nil) then
			local best, far = nil, math.huge
			for _, room in rooms do -- the closest room on that floor is the one it belongs to
				local off = p.Position - room.Position
				if off.Y > -1.5 and off.Y < 6 and off.Magnitude < far then
					best, far = room, off.Magnitude
				end
			end
			if best == place.real and far < 34 then
				table.insert(place.fixtures, { part = p, home = p.Parent })
			end
		end
	end
	return place.fixtures
end

-- A place with nothing in it gets the basics: back corner, side wall. { item, x, z, quarter turns }
local function basics(place)
	local w, d = place.shape.Width / 2, place.shape.Depth / 2
	if place.size == "Villa" or place.size == "Mansion" then
		return {
			{ "Rug", -9, 1, 0 }, { "Sofa", -9, 5, 0 }, { "CoffeeTable", -9, 1, 0 }, { "TV", -9, -7, 2 }, { "Armchair", -14, 1, 3 }, { "FloorLamp", -15, 6, 0 },
			{ "FloorBed", w - 3, d - 4, 0 }, { "FloorLamp", w - 7, d - 2, 0 },
		}
	end
	return { { "FloorBed", w - 3, d - 4, 0 }, { "Armchair", 2 - w, 1, 3 }, { "CoffeeTable", 5 - w, 1, 1 }, { "FloorLamp", 2 - w, 4, 0 } }
end

local function furnish(place, home)
	local had = fixtures(place)
	if not home.Furn and place.size ~= "Warehouse" then
		local beds = false
		for _, it in had do
			local kind, cf = it.part:GetAttribute("Comes") or COMES[it.part.Name], place.origin:ToObjectSpace(it.part.CFrame)
			if kind then
				beds = true
				local look = cf.LookVector
				local r = math.floor(math.atan2(-look.X, -look.Z) / (math.pi / 2) + 0.5) % 4
				table.insert(home.Machines, { K = kind, X = cf.X, Z = cf.Z, R = r, S = {}, Came = place.address })
			end
		end
		if not beds and #home.Machines == 0 then
			local others = {}
			for _, it in basics(place) do
				local def = Items[it[1]]
				local iw, id = Rooms.footprint(def, it[4])
				local x, z = Rooms.snap(it[2], iw), Rooms.snap(it[3], id)
				if Rooms.fits(place.shape, x, z, iw, id, def.Decor.Flat and {} or others) then
					if not def.Decor.Flat then
						table.insert(others, { X = x, Z = z, W = iw, D = id })
					end
					table.insert(home.Machines, { K = it[1], X = x, Z = z, R = it[4], S = {}, Came = place.address })
				end
			end
		end
	end
	home.Furn = true
	for _, it in had do
		it.part.Parent = nil
	end
end

-- Saved machines into a real room: where they stood if they fit, anywhere they fit if not,
-- and the moving boxes if there's no room at all. Nothing is lost.
local function fit(player, place, home)
	local shape = place.shape
	local kept, boxed, others, moved = {}, {}, {}, 0
	for _, record in home.Machines do
		local def = Items[record.K]
		local placed = false
		if def then
			local w, d, t = Rooms.footprint(def, record.R or 0)
			local function try(x, z, stood) -- stood = it was right there before: good enough
				if Rooms.fits(shape, x, z, w, d, others, t) or stood and shape.Core and Rooms.fits(shape.Core, x, z, w, d, others, t) then
					record.X, record.Z = x, z
					table.insert(others, { X = x, Z = z, W = w, D = d, T = t })
					return true
				end
				return false
			end
			if record.Came == place.address then -- it was here before they were
				placed = true
				if not (def.Decor and def.Decor.Flat) then
					table.insert(others, { X = record.X, Z = record.Z, W = w, D = d, T = t })
				end
			else
				record.Came = nil
				placed = try(record.X or 0, record.Z or 0, true)
			end
			if not placed then
				local reach = shape.Reach or { -shape.Width / 2, shape.Width / 2, -shape.Depth / 2, shape.Depth / 2 }
				for z = reach[3] + d / 2, reach[4] - d / 2, 1 do
					for x = reach[1] + w / 2, reach[2] - w / 2, 1 do
						if try(x, z) then
							placed, moved = true, moved + 1
							break
						end
					end
					if placed then
						break
					end
				end
			end
		end
		table.insert(placed and kept or boxed, record)
	end
	if #boxed > 0 then
		local into = { Items = home.Boxes, Cash = 0 }
		Machines.pack(boxed, into)
		table.clear(home.Machines)
		for _, record in kept do
			table.insert(home.Machines, record)
		end
		if into.Cash > 0 then
			Inventory.addCash(player, into.Cash, "Cash out of a machine that didn't fit at " .. place.address, false, into.Dirty)
		end
		say(player, "New place is smaller. Some of your gear didn't fit, it's in the boxes by the door.")
	elseif moved > 0 then
		say(player, "Had to move some of your gear around to make it fit.")
	end
end

-- All of its floor, not just the room by the door (owner, Dec 19). Done each time somebody moves in.
local function survey(place)
	local shape = place.shape
	if not place.real or not place.bounds then
		return
	end
	shape.Core = shape.Core or { Width = shape.Width, Depth = shape.Depth, Blocks = shape.Blocks }
	local skip = { workspace:FindFirstChild("Homes"), workspace:FindFirstChild("People"), workspace:FindFirstChild("Cars"), roomsFolder }
	for _, it in fixtures(place) do
		table.insert(skip, it.part)
	end
	for _, player in Players:GetPlayers() do
		table.insert(skip, player.Character)
	end
	local doorZ = place.origin:PointToObjectSpace(place.door.Position).Z
	local reach, solids, mask, studs = Rooms.survey(place.origin, place.bounds, doorZ, skip)
	if studs < 20 then
		return -- couldn't make it out: the room by the door it is
	end
	shape.Reach, shape.Solids, shape.Mask = reach, solids, mask
	if place.size ~= "Warehouse" then
		shape.Blocks = { { shape.DoorX, doorZ + 1.9, 4.6, 3.8 } }
	end
end

local function occupy(player, place, home)
	place.owner, place.home = player, home
	place.people, place.openUntil, place.doorOpen = {}, nil, nil
	home.Address = place.address
	local shape = place.shape
	survey(place)
	place.room = Instance.new("Model") -- what the machines are kept in, and what Client.Placement reads
	place.room.Name = "Inside " .. place.address
	place.room:SetAttribute("Size", place.size)
	place.room:SetAttribute("Origin", place.origin)
	place.room:SetAttribute("Width", shape.Width)
	place.room:SetAttribute("Depth", shape.Depth)
	place.room:SetAttribute("Power", shape.Power)
	place.room:SetAttribute("Blocks", HttpService:JSONEncode(shape.Blocks))
	if shape.Mask then
		place.room:SetAttribute("Reach", HttpService:JSONEncode(shape.Reach))
		place.room:SetAttribute("Solids", HttpService:JSONEncode(shape.Solids))
		place.room:SetAttribute("Mask", shape.Mask)
	end
	if not home.Faced then -- saved when rooms were measured from the wrong wall: turn it around, so everything stays where it stood
		home.Faced = true
		for _, record in home.Machines do
			record.X, record.Z, record.R = -(record.X or 0), -(record.Z or 0), ((record.R or 0) + 2) % 4
		end
	end
	furnish(place, home)
	fit(player, place, home)
	place.room.Parent = roomsFolder
	place.site = {
		owner = player, cf = place.origin, size = place.shape,
		records = home.Machines, folder = place.room,
	}
	Machines.open(place.site)
	placeOf[player] = placeOf[player] or {}
	table.insert(placeOf[player], place)
	showBoxes(place)
	keys(player)
	showDoor(place)
end

local function vacate(place)
	for person in place.people do
		goOut(person)
	end
	Machines.close(place.site)
	place.room:Destroy()
	for _, it in place.fixtures or {} do
		it.part.Parent = it.home
	end
	local list = placeOf[place.owner]
	local index = list and table.find(list, place)
	if index then
		table.remove(list, index)
	end
	if list and #list == 0 then
		placeOf[place.owner] = nil
	end
	keys(place.owner)
	place.owner, place.home, place.site, place.room, place.openUntil, place.doorOpen = nil, nil, nil, nil, nil, nil
	showDoor(place)
end

-- Your usual address if it's free, otherwise any free place of the same size.
local function settleOne(player, home)
	local choice
	local usual = places[home.Address]
	if usual and usual.size == home.Size and not usual.owner then
		choice = usual
	else
		for _, place in ordered do
			if place.size == home.Size and not place.owner then
				choice = place
				break
			end
		end
	end
	if not choice then
		return nil
	end
	local moved = choice.address ~= home.Address
	occupy(player, choice, home)
	if moved then
		say(player, "Had to put somebody in your old spot. Your stuff's at " .. choice.address .. " now.")
	end
	return choice
end

-- Every lease that doesn't have a place yet. Returns the places it found and whether any lease is still waiting.
local function settle(player)
	local data = Data.get(player)
	local found, waiting = {}, false
	if not data then
		return found, waiting
	end
	for _, home in homesOf(data) do
		if not placeFor(player, home) then
			local got = settleOne(player, home)
			if got then
				table.insert(found, got)
			else
				waiting = true
			end
		end
	end
	return found, waiting
end

-- Stuff the landlord is holding ---------------------------------------------------
local function pack(player, home)
	local data = Data.get(player)
	local theirs = {}
	for _, record in home.Machines do
		if not record.Came then -- (what came with the place stays with it)
			table.insert(theirs, record)
		end
	end
	Machines.pack(theirs, data.Impound)
	for _, entry in home.Boxes do
		Goods.add(data.Impound.Items, entry.K, entry.N, entry.Q, entry)
	end
end

local function endLease(player, home, why)
	local data = Data.get(player)
	local list = data and homesOf(data)
	local index = list and table.find(list, home)
	if not index then
		return
	end
	local place = placeFor(player, home)
	if place then
		vacate(place)
	end
	pack(player, home)
	table.remove(list, index)
	Moderation.log("Property", why, player)
end

local function holding(data)
	return #data.Impound.Items > 0 or data.Impound.Cash > 0
end

-- Renting ------------------------------------------------------------------------------
local function rent(player, place)
	local data = Data.get(player)
	if not data then
		return
	end
	local homes, warehouse = homesOf(data), place.size == "Warehouse"
	local count = 0
	for _, home in homes do
		if (home.Size == "Warehouse") == warehouse then
			count += 1
		end
	end
	if count >= (warehouse and Config.MostWarehouses or Config.MostHomes) then
		Remotes.notify(player, warehouse and "You already got a warehouse. Lenny only rents one to a name."
			or "You already rent " .. count .. (count == 1 and " place" or " places") .. ". Text Lenny if you want to give one up.")
		return
	end
	local price = Rooms.Sizes[place.size].Rent
	local pay = place.size == "Warehouse" and Inventory.payClean or Inventory.payBill -- a lease is on paper; Lenny takes cash
	if not pay(player, price, "Rent at " .. place.address) then
		Remotes.notify(player, pay == Inventory.payClean and Inventory.bank(player) + Inventory.cash(player) >= price
			and "A lease goes on paper: $" .. price .. " in clean money. Yours isn't." or "$" .. price .. " for the first day. You're short.")
		return
	end

	local home = { Address = place.address, Size = place.size, Left = DAY, Late = false, Machines = {}, Boxes = {}, Faced = true }
	table.insert(homes, home)
	occupy(player, place, home)
	local new = Phone.add(player, "Landlord")
	goIn(player, place)
	if new then
		task.delay(4, say, player, "It's Lenny, your landlord. $" .. price .. " a day, out of your bank or your pocket. I don't care what you do in there.")
	elseif holding(data) then
		task.delay(4, say, player, "I still got your stuff in storage. $" .. Config.StorageFee .. " and it's yours.")
	end
end

-- Anybody standing in or right by the doorway (a door never shuts on someone).
local function inDoorway(place)
	for _, other in Players:GetPlayers() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - place.door.Position).Magnitude < 5 then
			return true
		end
	end
	return false
end

-- On the room side of a real door. A door always opens from the inside, whoever you are.
local function onInnerSide(player, place)
	local root = place.real and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and place.door.CFrame:PointToObjectSpace(root.Position).Z > 0.3
end

local kicking, measure
local function onDoor(player, place, heldFor)
	if onInnerSide(player, place) and (place.owner ~= player or place.home.Sealed) then
		if place.owner and not place.home.Sealed then
			place.doorOpen = not (place.doorOpen or place.openUntil) -- a guest opens or shuts it
			if not place.doorOpen then
				place.openUntil = nil
			end
		elseif place.letOut then
			place.letOut = nil
		else
			place.letOut = true -- swings shut again behind you, once the doorway's clear
			task.spawn(function()
				task.wait(Config.LetOutSeconds)
				while place.letOut and inDoorway(place) do
					task.wait(1)
				end
				place.letOut = nil
				showDoor(place)
			end)
		end
		showDoor(place)
		return
	end
	if place.owner == nil then
		rent(player, place)
	elseif place.home.Sealed then -- cutting the tape is a crime, even on your own door
		if heldFor >= Config.BreakInSeconds * 0.85 then
			Protection.crime(player, "cut police tape at " .. place.address, "BreakIn")
			Moderation.log("Property", player.Name .. " cut the tape at " .. place.address, player)
			goIn(player, place)
		end
	elseif place.real and place.owner == player then
		if place.openUntil then
			place.openUntil, place.doorOpen = nil, false -- you put the door back on its hinges
		else
			place.doorOpen = not place.doorOpen
		end
		showDoor(place)
	elseif place.real and place.openUntil then
		return -- it's hanging open: walk in
	elseif place.owner == player or place.openUntil then
		if place.owner == player and place.openUntil then
			place.openUntil = nil -- you put the door back on its hinges
			showDoor(place)
		end
		goIn(player, place)
	else
		if Protection.isProtected(place.owner) then
			Remotes.notify(player, "Locked up tight.")
			return
		end
		if heldFor < Config.BreakInSeconds * 0.85 then
			return
		end
		Protection.crime(player, "broke into " .. place.address, "BreakIn")
		Moderation.log("Property", player.Name .. " broke into " .. place.address, player)
		place.openUntil = os.clock() + Config.BrokenDoorSeconds
		showDoor(place)
		say(place.owner, "Neighbors say somebody just kicked your door in. " .. place.address .. ".")
		goIn(player, place, true)
	end
end

local function rentDue(player, place)
	local home = place.home
	local price = Rooms.Sizes[place.size].Rent
	if (place.size == "Warehouse" and Inventory.payClean or Inventory.payBill)(player, price, "Rent at " .. place.address) then
		home.Left, home.Late, home.Warned = DAY, false, false
		Remotes.notify(player, "Rent paid: $" .. price .. ".")
	elseif home.Late then
		endLease(player, home, "Evicted from " .. place.address)
		say(player, "That's it, you're out of " .. place.address .. ". Changed the locks. Your stuff's in my storage.")
	else
		home.Late, home.Left = true, Config.RentGraceSeconds
		say(player, "Rent bounced. Put $" .. price .. " in the bank in the next " .. math.floor(Config.RentGraceSeconds / 60) .. " minutes or you're out.")
	end
end

-- Setting machines up -----------------------------------------------------------------
local function streetSite(player)
	local site = street[player]
	if not site then
		site = { owner = player, cf = CFrame.new(), records = {}, folder = workspace.StreetMachines }
		street[player] = site
		Machines.open(site)
	end
	return site
end

-- Anything goes anywhere it fits (owner, Dec 19): no wiring limit, nothing only for warehouses.
-- moving = something of theirs that's already standing in there.
local function placeInside(player, place, kind, x, z, r, moving)
	local def = Items[kind]
	if place.owner ~= player then
		Remotes.notify(player, "This isn't your place.")
		return
	end
	local w, d, t = Rooms.footprint(def, r)
	local others = {}
	local flat = def.Decor and def.Decor.Flat -- a rug goes under things, and things go on a rug
	for _, live in place.site.live do
		local w2, d2, t2 = Rooms.footprint(live.def, live.record.R)
		if live ~= moving and not flat and not (live.def.Decor and live.def.Decor.Flat) then
			table.insert(others, { X = live.record.X, Z = live.record.Z, W = w2, D = d2, T = t2 })
		end
	end
	if not Rooms.fits(place.site.size, x, z, w, d, others, t) then
		Remotes.notify(player, "It doesn't fit there.")
		return
	end
	if moving then
		Machines.move(moving, x, z, r)
		return
	end
	if def.Decor then -- furniture: a cap per place, so it stays quick on phones
		local pieces = 0
		for _, live in place.site.live do
			pieces += live.def.Decor and 1 or 0
		end
		if pieces >= Config.Decor.Most then
			Remotes.notify(player, ("That's all the furniture this place takes (%d)."):format(Config.Decor.Most))
			return
		end
	end
	if Inventory.takeGoods(player, kind, 1) == 1 then
		local record = { K = kind, X = x, Z = z, R = r, S = {} }
		table.insert(place.home.Machines, record)
		Machines.build(place.site, record)
	end
end

local function placeOutside(player, kind, position, r)
	local def = Items[kind]
	local site = streetSite(player)
	if def.Hidden then
		Remotes.notify(player, "That goes under a floor, not out here.")
		return
	elseif def.Decor then
		Remotes.notify(player, "Furniture goes inside your place.")
		return
	end
	if #site.records >= Config.StreetMachines then
		Remotes.notify(player, "You can't watch any more machines out here.")
		return
	end
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Exclude
	ray.FilterDescendantsInstances = { player.Character }
	local ground = workspace:Raycast(position + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), ray)
	if not ground or ground.Normal.Y < 0.95 then
		return
	end
	local overlap = OverlapParams.new()
	overlap.FilterDescendantsInstances = { player.Character }
	overlap.RespectCanCollide = true
	if #workspace:GetPartBoundsInBox(CFrame.new(ground.Position + Vector3.new(0, 2.2, 0)) * CFrame.Angles(0, r * math.pi / 2, 0), Vector3.new(def.W, 3, def.D), overlap) > 0 then
		return
	end
	if Inventory.takeGoods(player, kind, 1) == 1 then
		local p = ground.Position
		local record = { K = kind, X = p.X, Y = p.Y, Z = p.Z, R = r, S = {} }
		table.insert(site.records, record)
		Machines.build(site, record)
		Remotes.notify(player, "Anybody can walk up to this. It won't be here when you leave the city.")
	end
end

local function onPlace(player, kind, position, r) -- kind = an item, or "@" and the id of something that's already standing there
	local moving = kind:sub(1, 1) == "@" and Machines.byId(kind:sub(2)) or nil
	if moving then
		kind = moving.record.K
		if not insideOf[player] or moving.site ~= insideOf[player].site then
			return
		end
	end
	local def = Items[kind]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not def or def.Kind ~= "Machine" or not root or not Use.alive(player) then
		return
	end
	if (position - root.Position).Magnitude > 24 then
		return
	end
	r = math.floor(r * 100 + 0.5) / 100 % 4 -- quarter turns, down to about a degree
	local place = insideOf[player]
	if place then
		local spot = place.origin:PointToObjectSpace(position)
		placeInside(player, place, kind, spot.X, spot.Z, r, moving)
	else
		placeOutside(player, kind, position, r)
	end
end

-- Moving out ---------------------------------------------------------------------------------
Property.busy = function() end -- (place) -> true while the police are on their way in (Server.Raids)

local function plural(name, n)
	return n .. " " .. name:lower() .. (n > 1 and (name:find("ch$") and "es" or not name:find("s$") and "s" or "") or "")
end

-- What's still in there, in words. Nothing = nil.
local function leftBehind(home)
	local counts, order, loose = {}, {}, #home.Boxes > 0
	for _, record in home.Machines do
		if record.Came then
			continue
		end
		if not counts[record.K] then
			counts[record.K] = 0
			table.insert(order, record.K)
		end
		counts[record.K] += 1
		local inside = record.S or {}
		loose = loose or inside.Items and #inside.Items > 0 or (inside.Cash or 0) > 0
	end
	local list = {}
	for _, kind in order do
		table.insert(list, plural(Items[kind].Name, counts[kind]))
	end
	if loose then
		table.insert(list, "some boxes")
	end
	return #list > 0 and table.concat(list, ", ") or nil
end

local function vacancies() -- one line for each kind of place, with a couple of addresses
	local found, order = {}, {}
	for _, place in ordered do
		if not place.owner then
			if not found[place.size] then
				found[place.size] = {}
				table.insert(order, place.size)
			end
			table.insert(found[place.size], place.address)
		end
	end
	table.sort(order, function(a, b)
		return Rooms.Sizes[a].Rent < Rooms.Sizes[b].Rent
	end)
	local lines = {}
	for _, size in order do
		local at = found[size]
		table.insert(lines, ("$%d a day: %s%s"):format(Rooms.Sizes[size].Rent, table.concat(at, ", ", 1, math.min(#at, 2)), #at > 2 and ", couple more" or ""))
	end
	return #lines > 0 and table.concat(lines, ". ") .. "." or "Nothing. I'm full. Try me tomorrow."
end

local function movingOut(player, home)
	local place = placeFor(player, home)
	local sure = leaving[player] and leaving[player].home == home and os.clock() - leaving[player].at < 180
	if place and Property.busy(place) then
		say(player, "There's cops all over the front of it. I'm not touching that lease right now.")
	elseif not sure then
		leaving[player] = { home = home, at = os.clock() }
		local left = leftBehind(home)
		say(player, left and ("You still got %s in " .. home.Address .. ". Pack it up and take it with you, or it goes in my storage and it's $%d to get it back. Text me again when you're ready."):format(left, Config.StorageFee)
			or home.Address .. " is empty? Good. Text me that again and I'll rent it to somebody else.")
	else
		leaving[player] = nil
		local left, address = leftBehind(home), home.Address
		local back = home.Late and 0 or math.floor(Rooms.Sizes[home.Size].Rent * math.clamp(home.Left / DAY, 0, 1) * 0.8 / 5) * 5
		endLease(player, home, "Moved out of " .. address)
		if back > 0 then
			Inventory.addBank(player, back, "Rent back from " .. address)
		end
		say(player, "Alright, you're out of " .. address .. "." .. (back > 0 and " $" .. back .. " back for the rest of the day." or "") .. (left and " What you left is in my storage." or "")
			.. " Nobody's getting the new address from me.")
		task.delay(5, say, player, "What I got open: " .. vacancies())
	end
end

-- The landlord's phone ---------------------------------------------------------------------
local function landlordAnswers(player, index)
	local data = Data.get(player)
	local homes = homesOf(data)
	local here = insideOf[player]
	here = here and here.owner == player and here or nil -- the one of yours you're standing in
	if index == 1 then
		if #homes == 0 then
			say(player, "You don't rent from me right now.")
			return
		end
		local lines = {}
		for _, home in homes do
			local minutes = math.max(1, math.ceil(home.Left / 60))
			table.insert(lines, ("%s$%d, due in %d minute%s%s"):format(#homes > 1 and home.Address .. ": " or "", Rooms.Sizes[home.Size].Rent,
				minutes, minutes == 1 and "" or "s", home.Late and ", and you're already late" or ""))
		end
		say(player, table.concat(lines, ". ") .. ".")
	elseif index == 2 then
		local place = here or (placeOf[player] or {})[1]
		if not holding(data) then
			say(player, "I don't have anything of yours.")
		elseif not place then
			say(player, "It's in storage. Rent a place first, then we talk.")
		elseif Inventory.payBill(player, Config.StorageFee, "Storage fee") then
			for _, entry in data.Impound.Items do
				Goods.add(place.home.Boxes, entry.K, entry.N, entry.Q, entry)
			end
			Inventory.addCash(player, data.Impound.Cash, "Cash from storage", false, data.Impound.Dirty)
			data.Impound = { Items = {}, Cash = 0 }
			showBoxes(place)
			say(player, "Alright. Boxes are by your door at " .. place.address .. ".")
		else
			say(player, "$" .. Config.StorageFee .. " for storage. Call me when you have it.")
		end
	elseif index == 4 then
		say(player, Property.talk(player) or "You don't rent from me right now.")
	elseif index == 3 then
		if #homes == 0 then
			say(player, "You don't rent from me right now.")
		elseif #homes == 1 or here then
			movingOut(player, here and here.home or homes[1])
		else
			local list = {}
			for _, home in homes do
				table.insert(list, home.Address)
			end
			say(player, "You got " .. #homes .. " leases with me: " .. table.concat(list, ", ") .. ". Go stand in the one you're giving up and text me again.")
		end
	elseif index == 5 then
		say(player, (#homes > 0 and "You already got a place, but sure. " or "") .. vacancies())
	end
end

-- Players ------------------------------------------------------------------------------------
Property.talk = function() end -- (player) what people are saying about their place (Server.Suspicion)

function Property.all()
	return ordered
end

-- A real place's door opened or shut for its renter by something else (the gate clicker in Server.Cars).
function Property.setOpen(place, open)
	if place.real and place.owner and not place.home.Sealed then
		place.doorOpen = open == true
		showDoor(place)
	end
end

-- The room's size, measured from the real room (Rooms.Sizes only names the kind and its rent).
function Property.shape(place)
	return place.shape or Rooms.Sizes[place.size]
end

-- The raid team takes the door off.
function Property.breach(place, seconds)
	place.openUntil = os.clock() + seconds
	showDoor(place)
end

-- Everybody out, and tape on the door if it's sealed.
function Property.seal(place)
	place.openUntil = nil -- (nobody is moved: whoever is inside walks out the door themselves)
	showDoor(place)
end

-- The place of theirs they're standing in, otherwise the first one they rent.
function Property.placeOf(player)
	local here = insideOf[player]
	if here and here.owner == player then
		return here
	end
	return (placeOf[player] or {})[1]
end

-- Every place they rent (a copy).
function Property.placesOf(player)
	return table.clone(placeOf[player] or {})
end

function Property.inside(player)
	return insideOf[player]
end

function Property.setup(player)
	local data = Data.get(player)
	if not data then
		return
	end
	player.CharacterAdded:Connect(function()
		local place = insideOf[player]
		if place then
			place.people[player] = nil
			insideOf[player] = nil
		end
	end)
	local _, waiting = settle(player)
	if waiting then
		say(player, "Building's full tonight. I'll text you when something opens up.")
	end
end

-- Runs before the save when somebody leaves: street machines go into storage.
function Property.leaving(player)
	local data = Data.get(player)
	local site = street[player]
	if site then
		street[player] = nil
		Machines.close(site)
		if data then
			Machines.pack(site.records, data.Impound)
		end
	end
	if insideOf[player] then
		insideOf[player].people[player] = nil
		insideOf[player] = nil
	end
	for _, place in table.clone(placeOf[player] or {}) do
		vacate(place)
	end
	leaving[player], watching[player] = nil, nil
end

-- Every kick can be heard, on both sides of the door.
function kicking(player, place, began)
	local started, warned = began[player], false
	while began[player] == started and place.owner and not place.openUntil and Use.alive(player) do
		task.wait(0.9)
		if began[player] ~= started or not place.owner then
			break
		end
		player.Character:SetAttribute("Act", "Push")
		Remotes.WorldSound:FireAllClients("Pound", place.door.Position)
		for _, model in realDoors(place) do -- the door jumps in its frame
			model:SetAttribute("Kick", os.clock())
		end
		if not warned and os.clock() - started > 1.5 then
			warned = true
			if place.people[place.owner] then
				Remotes.big(place.owner, "Somebody's at your door.", "They're trying to break it down.")
			end
		end
		task.wait(0.4)
		if player.Character and player.Character:GetAttribute("Act") == "Push" then
			player.Character:SetAttribute("Act", nil)
		end
	end
end

-- Somebody who isn't yours, standing around outside. Lenny hears everything.
local function strangers(place)
	local owner = place.owner
	local seen = watching[owner] or {}
	watching[owner] = seen
	for _, player in Players:GetPlayers() do
		local root = player ~= owner and not player:GetAttribute("OnDuty") and not Property.friends(player, owner) and not insideOf[player] and Use.alive(player) and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - place.door.Position).Magnitude < Config.WatchedRange then
			seen[player] = (seen[player] or 0) + 1
			local tool = player.Character:FindFirstChildOfClass("Tool")
			if seen[player] == Config.WatchedSeconds then
				say(owner, ("Somebody's been standing outside your place.%s You expecting company?"):format(tool and tool:GetAttribute("IsGun") and " With a gun out." or ""))
			end
		elseif seen[player] then
			seen[player] = seen[player] > Config.WatchedSeconds and Config.WatchedSeconds + 1 or nil -- one text about each of them
		end
	end
end
Property.friends = function() -- (a, b) same organization (Server.Orgs)
	return false
end

-- A real room: its floor faces the door (-Z), and the box you count
-- as standing inside reaches the walls round it (rays that only see walls, not the furniture).
function measure(place, part)
	local toDoor = (place.door.Position - part.Position) * Vector3.new(1, 0, 1)
	local best, turn
	for k = 0, 3 do
		local cf = part.CFrame * CFrame.Angles(0, k * math.pi / 2, 0)
		local dot = cf.LookVector:Dot(toDoor.Unit)
		if not best or dot > best then
			best, turn = dot, k
		end
	end
	local flat = part.CFrame * CFrame.Angles(0, turn * math.pi / 2, 0)
	local origin = CFrame.fromMatrix(part.Position - Vector3.new(0, 0.05, 0), flat.RightVector, Vector3.yAxis, -flat.LookVector)
	local w, d = part.Size.X, part.Size.Z
	if turn % 2 == 1 then
		w, d = d, w
	end
	local base = Rooms.Sizes[place.size]
	local doorX = math.clamp(origin:PointToObjectSpace(place.door.Position).X, -w / 2 + 2.5, w / 2 - 2.5)
	place.shape = {
		Name = base.Name, Width = math.floor(w), Depth = math.floor(d), Height = 10, Power = base.Power, Rent = base.Rent,
		DoorX = doorX, Blocks = { { doorX, -math.floor(d) / 2 + 2.2, place.size == "Warehouse" and 11 or 5, 4.4 } }, -- where the door swings (a gate: its whole width)
	}
	place.origin, place.real = origin, part
	-- how far the walls are, from a few spots on the floor
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local skip = { workspace:FindFirstChild("Homes"), roomsFolder }
	for _, p in part.Parent:GetDescendants() do
		if p:IsA("MeshPart") then
			table.insert(skip, p) -- the kitchenette and the mattress aren't walls
		end
	end
	params.FilterDescendantsInstances = skip
	local reach = { -w / 2 - 0.5, w / 2 + 0.5, -d / 2 - 0.5, d / 2 + 0.5 }
	for _, sx in { -0.35, 0, 0.35 } do
		for _, sz in { -0.35, 0, 0.35 } do
			local from = origin * Vector3.new(sx * w, 4, sz * d)
			for k, dir in { -Vector3.xAxis, Vector3.xAxis, -Vector3.zAxis, Vector3.zAxis } do
				local hit = workspace:Raycast(from, origin:VectorToWorldSpace(dir) * 60, params)
				local at = origin:PointToObjectSpace(hit and hit.Position or from + origin:VectorToWorldSpace(dir) * 60)
				local edge = k <= 2 and at.X or at.Z
				reach[k] = k % 2 == 1 and math.min(reach[k], edge) or math.max(reach[k], edge)
			end
		end
	end
	place.bounds = reach
end

-- Who's standing in which real room, from where they are.
local function standingIn(position)
	for _, place in ordered do
		local b = place.real and place.owner and place.bounds
		if b then
			local p = place.origin:PointToObjectSpace(position)
			if p.X > b[1] and p.X < b[2] and p.Z > b[3] and p.Z < b[4] and p.Y > -1 and p.Y < 11 then
				return place
			end
		end
	end
	return nil
end

local function track()
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local now = root and standingIn(root.Position)
		local was = insideOf[player]
		if now ~= was and (not was or was.real) then
			if was then
				Property.leaveBy(player)
			end
			if now then
				Property.enterBy(player, now, now.openUntil ~= nil and player ~= now.owner and not player:GetAttribute("OnDuty")
					and not (Property.friends and Property.friends(player, now.owner)))
			end
		end
	end
end

function Property.init()
	local outside = Instance.new("Folder")
	outside.Name = "StreetMachines"
	outside.Parent = workspace

	local real = {}
	for _, r in CollectionService:GetTagged("HomeRoom") do
		local address = r:GetAttribute("Address")
		if address then
			real[address] = r
		end
	end
	local homes = workspace:WaitForChild("Homes", 10)
	for _, door in homes and homes:GetChildren() or {} do
		local address = door:GetAttribute("Address")
		if address and Rooms.Sizes[door:GetAttribute("Size")] then
			if real[address] then
				table.insert(ordered, { address = address, size = door:GetAttribute("Size"), door = door, people = {} })
			else -- no room behind this door (KitBuilder Kit.insides() wasn't run on it): not for rent
				warn("Property: no room for " .. address)
			end
		end
	end
	-- A house's garage gate and back door (attribute Garage = the address): its renter and their crew, and
	-- anybody who's already inside
	Doors.guard(function(player, model)
		local place = places[model:GetAttribute("Garage") or ""]
		if not place then
			return nil
		end
		local part = model:FindFirstChild("Curtain") or model:FindFirstChild("Slab")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if part and root and part.CFrame:PointToObjectSpace(root.Position).Z > 0.2 then
			return true
		elseif not place.owner then
			return false, "It's for lease. Rent the house and this comes with it."
		elseif place.home.Sealed then
			return false, "Sealed by the police."
		end
		local ok = place.owner == player or Property.friends(player, place.owner)
		return ok, not ok and "Locked." or nil
	end)
	local garages = {}
	for _, gate in CollectionService:GetTagged("RollUp") do
		garages[gate:GetAttribute("Garage") or ""] = gate
	end
	table.sort(ordered, function(a, b)
		return a.address < b.address
	end)
	for _, place in ordered do
		places[place.address] = place
		place.garage = garages[place.address]
		place.shape = Rooms.Sizes[place.size]
		measure(place, real[place.address])
		place.door:SetAttribute("Real", true)
		place.door:GetAttributeChangedSignal("Expecting"):Connect(function()
			showDoor(place)
		end)
		place.door:SetAttribute("Rent", Rooms.Sizes[place.size].Rent)
		showDoor(place)
		-- The words on the prompt are different for everyone, so each device writes
		-- them itself (Homes client module). The hold time is checked here.
		local prompt = Use.prompt(place.door, "", place.address, 0.5)
		prompt.Name = "DoorPrompt"
		local began = {}
		prompt.PromptButtonHoldBegan:Connect(function(player)
			began[player] = os.clock()
			if place.owner and place.owner ~= player and not place.openUntil and not place.home.Sealed and not Protection.isProtected(place.owner) and Use.alive(player) then
				task.spawn(kicking, player, place, began)
			end
		end)
		prompt.PromptButtonHoldEnded:Connect(function(player)
			local at = began[player]
			task.delay(0.3, function() -- the door finds out first
				if began[player] == at then
					began[player] = nil
				end
			end)
		end)
		Use.on(prompt, place.door, function(player)
			local heldFor = began[player] and os.clock() - began[player] or 0
			onDoor(player, place, heldFor)
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		for _, place in ordered do
			place.people[player] = nil
		end
	end)

	Security.on(Remotes.Place, { rate = 3, burst = 5, types = { "string", "Vector3", "number" } }, function(player, kind, position, r)
		if position ~= position then
			return
		end
		onPlace(player, kind, position, r)
	end)
	Phone.onAsk("Landlord", landlordAnswers)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(track)
			if not ok then
				warn("Property track: " .. tostring(err))
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			for _, place in ordered do
				local owner, home = place.owner, place.home
				if owner and Data.get(owner) then
					if home.Sealed then -- no rent while the police have it
						home.Sealed -= 1
						if home.Sealed <= 0 then
							home.Sealed = nil
							showDoor(place)
							say(owner, "Tape's down. " .. place.address .. " is yours again. What's left of it.")
						end
						continue
					end
					if not owner:GetAttribute("Story") or home.Late then -- (Lenny waits till you've sold your first cans: Server.Primer)
						home.Left -= 1
					end
					if home.Left <= 0 then
						rentDue(owner, place)
					elseif home.Left <= 60 and not home.Warned and not home.Late
						and Inventory.bank(owner) + Inventory.cash(owner) < Rooms.Sizes[place.size].Rent then
						home.Warned = true
						say(owner, ("Rent's due in a minute. It's $%d, and you don't have it."):format(Rooms.Sizes[place.size].Rent))
					end
				end
				if owner and place.owner == owner then
					strangers(place)
				end
				if place.openUntil and os.clock() > place.openUntil then
					place.openUntil = nil
					showDoor(place)
				end
			end
			for _, player in Players:GetPlayers() do
				local data = Data.get(player)
				if data and #(placeOf[player] or {}) < #homesOf(data) then
					for _, place in (settle(player)) do
						say(player, "Got you a spot. " .. place.address .. ".")
					end
				end
			end
		end
	end)
end

return Property
