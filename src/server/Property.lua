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
]]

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
local Interiors = require(script.Parent.Interiors)
local Phone = require(script.Parent.Phone)
local Use = require(script.Parent.Use)

local Property = {}

local DAY = Config.DayLengthMinutes * 60

local places = {} -- [address] = { address, size, door, origin, owner, home, site, room, people, openUntil }
local ordered = {} -- the same places in a fixed order
local placeOf = {} -- [player] = the place they rent
local insideOf = {} -- [player] = the place they're standing in
local street = {} -- [player] = site for machines left outside
local leaving = {} -- [player] = time they texted "I'm moving out"

local roomsFolder = Instance.new("Folder")
roomsFolder.Name = "Interiors"
roomsFolder.Parent = workspace

local function say(player, text)
	Phone.text(player, "Landlord", text)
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

local function showDoor(place)
	local sealed = place.home ~= nil and place.home.Sealed ~= nil
	place.door:SetAttribute("OwnerId", place.owner and place.owner.UserId or 0)
	place.door:SetAttribute("Broken", place.openUntil ~= nil)
	place.door:SetAttribute("Sealed", sealed or nil)
	tape(place.door, sealed)
	local sign = place.door:FindFirstChild("ForRent")
	if sign then
		sign.Transparency = place.owner and 1 or 0
		for _, post in sign:GetChildren() do
			if post:IsA("BasePart") then
				post.Transparency = sign.Transparency
			end
		end
		local gui = sign:FindFirstChildOfClass("SurfaceGui")
		if gui then
			gui.Enabled = place.owner == nil
		end
	end
end

-- Going in and out ----------------------------------------------------------------
local function move(player, cf)
	local character = player.Character
	if character then
		Security.allowTeleport(player, 2)
		character:PivotTo(cf)
	end
end

local enterHooks, leaveHooks = {}, {}
function Property.onEnter(fn) -- fn(player, place, kicked)
	table.insert(enterHooks, fn)
end
function Property.onLeave(fn) -- fn(player, place) once they're standing outside
	table.insert(leaveHooks, fn)
end

local function goIn(player, place, kicked)
	if not place.room then
		return
	end
	for _, fn in enterHooks do
		task.spawn(fn, player, place, kicked)
	end
	insideOf[player] = place
	place.people[player] = true
	player:SetAttribute("Inside", place.address)
	local size = Rooms.Sizes[place.size]
	move(player, place.origin * CFrame.new(size.DoorX, 3.2, -size.Depth / 2 + 2.6) * CFrame.Angles(0, math.pi, 0))
end

local function goOut(player)
	local place = insideOf[player]
	if not place then
		return
	end
	insideOf[player] = nil
	place.people[player] = nil
	player:SetAttribute("Inside", nil)
	move(player, place.door.CFrame * CFrame.new(0, 3.2 - place.door.Size.Y / 2, -2.6))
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
local function boxesRecord(home)
	local size = Rooms.Sizes[home.Size]
	return { K = "Boxes", X = size.DoorX + 4.5, Z = -size.Depth / 2 + 1.6, R = 0, S = { Items = home.Boxes } }
end

local function showBoxes(place)
	if #place.home.Boxes > 0 then
		for _, live in place.site.live do
			if live.record.K == "Boxes" then
				return
			end
		end
		Machines.build(place.site, boxesRecord(place.home))
	end
end

local function occupy(player, place, home)
	place.owner, place.home = player, home
	place.people, place.openUntil = {}, nil
	home.Address = place.address
	place.room, place.exit = Interiors.build(place.address, place.size, place.origin)
	place.room.Parent = roomsFolder
	Use.on(Use.prompt(place.exit, "Go out", place.address), place.exit, goOut)
	place.site = {
		owner = player, cf = place.origin, size = Rooms.Sizes[place.size],
		records = home.Machines, folder = place.room,
	}
	Machines.open(place.site)
	placeOf[player] = place
	showBoxes(place)
	player:SetAttribute("Home", place.address)
	showDoor(place)
end

local function vacate(place)
	for person in place.people do
		goOut(person)
	end
	Machines.close(place.site)
	place.room:Destroy()
	placeOf[place.owner] = nil
	if place.owner.Parent then
		place.owner:SetAttribute("Home", nil)
	end
	place.owner, place.home, place.site, place.room, place.exit, place.openUntil = nil, nil, nil, nil, nil, nil
	showDoor(place)
end

-- Your usual address if it's free, otherwise any free place of the same size.
local function settle(player)
	local data = Data.get(player)
	local home = data and data.Home
	if not home or placeOf[player] then
		return placeOf[player] ~= nil
	end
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
		return false
	end
	local moved = choice.address ~= home.Address
	occupy(player, choice, home)
	if moved then
		say(player, "Had to put somebody in your old spot. Your stuff's at " .. choice.address .. " now.")
	end
	return true
end

-- Stuff the landlord is holding ---------------------------------------------------
local function pack(player)
	local data = Data.get(player)
	Machines.pack(data.Home.Machines, data.Impound)
	for _, entry in data.Home.Boxes do
		Goods.add(data.Impound.Items, entry.K, entry.N, entry.Q)
	end
end

local function endLease(player, why)
	local place = placeOf[player]
	local data = Data.get(player)
	if not data or not data.Home then
		return
	end
	if place then
		vacate(place)
	end
	pack(player)
	data.Home = nil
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
	if data.Home then
		Remotes.notify(player, "You already got a place.")
		return
	end
	local price = Rooms.Sizes[place.size].Rent
	if not Inventory.payBill(player, price, "Rent at " .. place.address) then
		Remotes.notify(player, "$" .. price .. " for the first day. You're short.")
		return
	end
	data.Home = { Address = place.address, Size = place.size, Left = DAY, Late = false, Machines = {}, Boxes = {} }
	occupy(player, place, data.Home)
	local new = Phone.add(player, "Landlord")
	goIn(player, place)
	if new then
		task.delay(6, function()
			say(player, "It's Lenny, your landlord. $" .. price .. " a day, from your bank. I don't care what you do in there.")
			task.wait(9)
			say(player, "Last guy was making race fuel in there. Got his gear off Chuy, behind the gas station on 7th.")
		end)
	elseif holding(data) then
		task.delay(4, say, player, "I still got your stuff in storage. $" .. Config.StorageFee .. " and it's yours.")
	end
end

local function onDoor(player, place, heldFor)
	if place.owner == nil then
		rent(player, place)
	elseif place.home.Sealed then -- cutting the tape is a crime, even on your own door
		if heldFor >= Config.BreakInSeconds * 0.85 then
			Protection.crime(player, "cut police tape at " .. place.address, "BreakIn")
			Moderation.log("Property", player.Name .. " cut the tape at " .. place.address, player)
			goIn(player, place)
		end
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
	if Inventory.payBill(player, price, "Rent at " .. place.address) then
		home.Left, home.Late, home.Warned = DAY, false, false
		Remotes.notify(player, "Rent paid: $" .. price .. ".")
	elseif home.Late then
		endLease(player, "Evicted from " .. place.address)
		say(player, "That's it, you're out. Changed the locks. Your stuff's in my storage.")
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

local function placeInside(player, place, kind, x, z, r)
	local def = Items[kind]
	if place.owner ~= player then
		Remotes.notify(player, "This isn't your place.")
		return
	end
	local w, d = Rooms.footprint(def, r)
	x, z = Rooms.snap(x, w), Rooms.snap(z, d)
	local others, power = {}, def.Power
	for _, live in place.site.live do
		local w2, d2 = Rooms.footprint(live.def, live.record.R)
		table.insert(others, { X = live.record.X, Z = live.record.Z, W = w2, D = d2 })
		power += live.def.Power
	end
	if not Rooms.fits(place.site.size, x, z, w, d, others) then
		return
	end
	if power > place.site.size.Power then
		Remotes.notify(player, "The wiring in here can't take any more.")
		return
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
	local w, d = Rooms.footprint(def, r)
	local overlap = OverlapParams.new()
	overlap.FilterDescendantsInstances = { player.Character }
	overlap.RespectCanCollide = true
	if #workspace:GetPartBoundsInBox(CFrame.new(ground.Position + Vector3.new(0, 2.2, 0)), Vector3.new(w, 3, d), overlap) > 0 then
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

local function onPlace(player, kind, position, r)
	local def = Items[kind]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not def or def.Kind ~= "Machine" or not root or not Use.alive(player) then
		return
	end
	if (position - root.Position).Magnitude > 24 then
		return
	end
	r = math.floor(r) % 4
	local place = insideOf[player]
	if place then
		local spot = place.origin:PointToObjectSpace(position)
		placeInside(player, place, kind, spot.X, spot.Z, r)
	else
		placeOutside(player, kind, position, r)
	end
end

-- The landlord's phone ---------------------------------------------------------------------
local function landlordAnswers(player, index)
	local data = Data.get(player)
	local home = data.Home
	if index == 1 then
		if not home then
			say(player, "You don't rent from me right now.")
			return
		end
		local minutes = math.max(1, math.ceil(home.Left / 60))
		say(player, ("$%d, due in %d minute%s.%s"):format(Rooms.Sizes[home.Size].Rent, minutes, minutes == 1 and "" or "s",
			home.Late and " And you're already late." or ""))
	elseif index == 2 then
		if not holding(data) then
			say(player, "I don't have anything of yours.")
		elseif not placeOf[player] then
			say(player, "It's in storage. Rent a place first, then we talk.")
		elseif Inventory.payBill(player, Config.StorageFee, "Storage fee") then
			local place = placeOf[player]
			for _, entry in data.Impound.Items do
				Goods.add(place.home.Boxes, entry.K, entry.N, entry.Q)
			end
			Inventory.addCash(player, data.Impound.Cash, "Cash from storage", false)
			data.Impound = { Items = {}, Cash = 0 }
			showBoxes(place)
			say(player, "Alright. Boxes are by your door.")
		else
			say(player, "$" .. Config.StorageFee .. " for storage. Call me when you have it.")
		end
	elseif index == 4 then
		say(player, Property.talk(player) or "You don't rent from me right now.")
	elseif index == 3 then
		if not home then
			say(player, "You don't rent from me right now.")
		elseif leaving[player] and os.clock() - leaving[player] < 60 then
			leaving[player] = nil
			endLease(player, "Moved out of " .. home.Address)
			say(player, "Keys under the mat. Anything you left is in my storage.")
		else
			leaving[player] = os.clock()
			say(player, "You sure? Text me that again and I rent it to somebody else.")
		end
	end
end

-- Players ------------------------------------------------------------------------------------
Property.talk = function() end -- (player) what people are saying about their place (Server.Suspicion)

function Property.all()
	return ordered
end

-- The raid team takes the door off.
function Property.breach(place, seconds)
	place.openUntil = os.clock() + seconds
	showDoor(place)
end

-- Everybody out, and tape on the door if it's sealed.
function Property.seal(place)
	for person in table.clone(place.people) do
		if not person:GetAttribute("Cuffed") then
			goOut(person)
		end
	end
	place.openUntil = nil
	showDoor(place)
end

function Property.placeOf(player)
	return placeOf[player]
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
	if data.Home and not settle(player) then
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
	if placeOf[player] then
		vacate(placeOf[player])
	end
	leaving[player] = nil
end

function Property.init()
	local outside = Instance.new("Folder")
	outside.Name = "StreetMachines"
	outside.Parent = workspace

	local homes = workspace:WaitForChild("Homes", 10)
	for _, door in homes and homes:GetChildren() or {} do
		local address = door:GetAttribute("Address")
		if address and Rooms.Sizes[door:GetAttribute("Size")] then
			table.insert(ordered, { address = address, size = door:GetAttribute("Size"), door = door, people = {} })
		end
	end
	table.sort(ordered, function(a, b)
		return a.address < b.address
	end)
	for i, place in ordered do
		places[place.address] = place
		place.origin = CFrame.new(((i - 1) % 6 - 2.5) * 70, -140, (math.floor((i - 1) / 6) - 1) * 70)
		place.door:SetAttribute("Rent", Rooms.Sizes[place.size].Rent)
		showDoor(place)
		-- The words on the prompt are different for everyone, so each device writes
		-- them itself (Homes client module). The hold time is checked here.
		local prompt = Use.prompt(place.door, "", place.address, 0.5)
		prompt.Name = "DoorPrompt"
		local began = {}
		prompt.PromptButtonHoldBegan:Connect(function(player)
			began[player] = os.clock()
		end)
		Use.on(prompt, place.door, function(player)
			local heldFor = began[player] and os.clock() - began[player] or 0
			began[player] = nil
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
					home.Left -= 1
					if home.Left <= 0 then
						rentDue(owner, place)
					elseif home.Left <= 60 and not home.Warned and not home.Late
						and Inventory.bank(owner) + Inventory.cash(owner) < Rooms.Sizes[place.size].Rent then
						home.Warned = true
						say(owner, "Rent's due in a minute. I don't see it in the bank.")
					end
				end
				if place.openUntil and os.clock() > place.openUntil then
					place.openUntil = nil
					showDoor(place)
				end
			end
			for _, player in Players:GetPlayers() do
				local data = Data.get(player)
				if data and data.Home and not placeOf[player] then
					if settle(player) then
						say(player, "Got you a spot. " .. placeOf[player].address .. ".")
					end
				end
			end
		end
	end)
end

return Property
