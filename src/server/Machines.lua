--[[
	Machines: planters, presses, canning benches, shelves and stashes: the models
	you see, the prompts on them, and the work they do. Nothing runs while the
	owner is offline, because a machine only exists while its owner is here.

	A "site" is somewhere machines stand: a rented place or the open street.
	  site = { owner, cf, size (nil on the street), records, live, folder }
	A record is what gets saved: { K = kind, X, Z, R = quarter turns, S = state }.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Rooms = require(ReplicatedStorage.Shared.Rooms)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)
local Use = require(script.Parent.Use)

local Machines = {}

local sites = {} -- [site] = true
local byId = {} -- [id] = live machine (for the storage window)
local looking = {} -- [player] = id of the storage they have open

local KINDS = {}

local function assetCopy(name)
	local assets = ServerStorage:FindFirstChild("CityAssets")
	local original = assets and assets:FindFirstChild(name)
	return original and original:Clone()
end

-- Text only changes when it's different, so it isn't sent to everyone every second.
local function write(prompt, action, object, hold)
	if prompt.ActionText ~= action then
		prompt.ActionText = action
	end
	if prompt.ObjectText ~= object then
		prompt.ObjectText = object
	end
	if prompt.HoldDuration ~= (hold or 0) then
		prompt.HoldDuration = hold or 0
	end
end

local function percent(x)
	return math.floor(math.clamp(x, 0, 1) * 20 + 1e-6) * 5 .. "%"
end

-- Taking from somebody else's machine is a crime.
local function took(player, live)
	if player ~= live.site.owner and not (live.friendly and live.friendly(player)) then
		Protection.crime(player, "stole from " .. live.site.owner.Name, "Theft")
	end
end

local function give(player, kind, count, octane)
	local got = Inventory.addGoods(player, kind, count, octane)
	if got == 0 then
		Remotes.notify(player, "You can't carry any more.")
	end
	return got
end

-- Planter ---------------------------------------------------------------------
-- S = { Soil = harvests left, Add = octane from the soil, Seed, G = seconds grown, W = water 0-1, Wet = seconds watered }
KINDS.Planter = {
	look = function(live)
		local s = live.record.S
		local soil, grown = s.Soil or 0, (s.G or 0) / Config.GrowSeconds
		if soil <= 0 then
			write(live.use, "Fill with soil", "Planter box")
		elseif not s.Seed then
			write(live.use, "Plant seeds", "Planter box")
		elseif grown >= 1 then
			write(live.use, "Harvest", "Diablo Thorn", 0.6)
		elseif (s.W or 0) < 0.6 then
			write(live.use, "Water it", (s.W or 0) <= 0 and "Bone dry" or "Getting dry, " .. percent(grown) .. " grown", 0.6)
		else
			write(live.use, percent(grown) .. " grown", "Diablo Thorn")
		end
		local dirt = live.parts.Dirt
		dirt.Material = soil > 0 and Enum.Material.Ground or Enum.Material.WoodPlanks -- bare boards until it's filled
		dirt.Color = soil <= 0 and Color3.fromRGB(92, 76, 58) or (s.W or 0) > 0.25 and Color3.fromRGB(40, 30, 24) or Color3.fromRGB(86, 70, 54)
		local plant = live.parts.Plant
		local step = s.Seed and math.floor(math.clamp(grown, 0, 1) * 12) or -1
		if plant and step ~= live.step then
			live.step = step
			plant.Transparency = step < 0 and 1 or 0
			local size = live.plantSize * (0.14 + 0.86 * math.max(step, 0) / 12)
			plant.Size = size
			plant.CFrame = live.top * CFrame.new(0, size.Y / 2 - 0.1, 0)
		end
	end,
	use = function(player, live)
		local s = live.record.S
		if (s.Soil or 0) <= 0 then
			local kind = Goods.count(Inventory.goods(player), "RichSoil") > 0 and "RichSoil" or "Soil"
			if Inventory.takeGoods(player, kind, 1) == 0 then
				Remotes.notify(player, "You need potting soil.")
				return
			end
			s.Soil, s.Add = Config.SoilHarvests, Items[kind].Octane
		elseif not s.Seed then
			if Inventory.takeGoods(player, "Seeds", 1) == 0 then
				Remotes.notify(player, "You need thorn seeds.")
				return
			end
			s.Seed, s.G, s.W, s.Wet = true, 0, 0, 0
		elseif s.G >= Config.GrowSeconds then
			local care = math.clamp((s.Wet or 0) / Config.GrowSeconds, 0, 1)
			local octane = Config.BaseOctane + (s.Add or 0) + Config.CareOctane * care + math.random(0, 2)
			local got = math.min(Config.PodsPerPlant, Inventory.room(player, "Pods"))
			if got < Config.PodsPerPlant then
				Remotes.notify(player, "You can't carry any more.")
				return
			end
			Inventory.addGoods(player, "Pods", got, octane)
			s.Seed, s.G = nil, 0
			s.Soil -= 1
			Remotes.notify(player, got .. " thorn pods, " .. math.floor(octane + 0.5) .. " octane.")
			took(player, live)
		elseif (s.W or 0) < 0.6 then
			s.W = 1
		end
	end,
	tick = function(live, dt)
		local s = live.record.S
		if s.Seed and s.G < Config.GrowSeconds and (s.W or 0) > 0 then
			s.G = math.min(Config.GrowSeconds, s.G + dt)
			s.Wet = (s.Wet or 0) + dt
			s.W = math.max(0, s.W - dt / Config.WaterSeconds)
		elseif s.Seed and s.G < Config.GrowSeconds then
			s.G += dt * 0.25 -- it's a desert plant: it survives dry, but slowly and badly
		end
	end,
	empty = function(live)
		return not live.record.S.Seed
	end,
	dress = function(live)
		local body = live.parts.Body
		live.top = body.CFrame * CFrame.new(0, body.Size.Y / 2 - 0.28, 0)
		local dirt = Instance.new("Part")
		dirt.Name = "Dirt"
		dirt.Size = Vector3.new(body.Size.X * 0.86, 0.2, body.Size.Z * 0.86)
		dirt.CFrame = live.top
		dirt.Material = Enum.Material.Ground
		dirt.Anchored, dirt.CanCollide, dirt.CanQuery, dirt.CanTouch = true, false, false, false
		dirt.Parent = live.model
		live.parts.Dirt = dirt
		local plant = assetCopy("Thorn")
		if plant then
			plant.Name = "Plant"
			plant.CanCollide, plant.CanQuery, plant.CanTouch = false, false, false
			live.plantSize = plant.Size
			plant.CFrame = live.top
			plant.Parent = live.model
			live.parts.Plant = plant
		end
	end,
}

-- Press and canning bench -------------------------------------------------------
-- Both: things in (In, at InQ octane), slowly turned into things out (Out, OutQ).
local function worker(info)
	local function outputOctane(s)
		return s.OutQ and math.floor(s.OutQ + 0.5)
	end
	return {
		look = function(live)
			local s = live.record.S
			local waiting, done = s.In or 0, s.Out or 0
			if done > 0 and waiting < info.per then
				write(live.use, "Take " .. done .. " " .. info.outWord(done), outputOctane(s) .. " octane", 0.4)
			elseif waiting >= info.per then
				write(live.use, done > 0 and "Take " .. done .. " " .. info.outWord(done) or info.busy,
					info.title .. ", " .. math.floor(waiting / info.per) .. " to go", done > 0 and 0.4 or 0)
			else
				write(live.use, info.load, info.title)
			end
		end,
		use = function(player, live)
			local s = live.record.S
			if (s.Out or 0) > 0 then
				local got = give(player, info.out, s.Out, s.OutQ)
				if got > 0 then
					s.Out -= got
					if s.Out <= 0 then
						s.Out, s.OutQ = 0, nil
					end
					took(player, live)
				end
				return
			end
			info.fill(player, s)
		end,
		tick = function(live, dt)
			local s = live.record.S
			if (s.In or 0) < info.per then
				s.T = 0
				return
			end
			s.T = (s.T or 0) + dt
			if s.T >= info.seconds then
				s.T = 0
				s.In -= info.per
				local made = s.Out or 0
				s.OutQ = ((s.OutQ or 0) * made + s.InQ) / (made + 1)
				s.Out = made + 1
			end
		end,
		empty = function(live)
			local s = live.record.S
			return (s.In or 0) == 0 and (s.Out or 0) == 0
		end,
	}
end

local function mixIn(s, count, octane)
	local had = s.In or 0
	s.InQ = ((s.InQ or 0) * had + octane * count) / (had + count)
	s.In = had + count
end

KINDS.Press = worker({
	title = "Resin press", load = "Load pods", busy = "Pressing", out = "Resin",
	outWord = function()
		return "resin"
	end,
	per = Config.PodsPerResin, seconds = Config.PressSeconds,
	fill = function(player, s)
		local space = Config.PressHolds - (s.In or 0)
		if space < Config.PodsPerResin then
			return
		end
		local count, octane = Inventory.takeGoods(player, "Pods", space)
		if count == 0 then
			if (s.In or 0) < Config.PodsPerResin then
				Remotes.notify(player, "You need thorn pods.")
			end
			return
		end
		mixIn(s, count, octane)
	end,
})

KINDS.CanningBench = worker({
	title = "Canning bench", load = "Load resin and cans", busy = "Filling cans", out = "Can",
	outWord = function(n)
		return n == 1 and "can" or "cans"
	end,
	per = 1, seconds = Config.CanSeconds,
	fill = function(player, s)
		local mine = Inventory.goods(player)
		local count = math.min(Goods.count(mine, "Resin"), Goods.count(mine, "EmptyCan"), Config.BenchHolds - (s.In or 0))
		if count <= 0 then
			if (s.In or 0) == 0 then
				Remotes.notify(player, Goods.count(mine, "Resin") == 0 and "You need thorn resin." or "You need empty cans.")
			end
			return
		end
		Inventory.takeGoods(player, "EmptyCan", count)
		local taken, octane = Inventory.takeGoods(player, "Resin", count)
		mixIn(s, taken, octane)
	end,
})

-- Carbon filter and blanket: they just stand there and help (Server.Suspicion) --------
Machines.check = function() end -- (player, live) tells them how well it's working
local function quietGear(action, title)
	return {
		look = function(live)
			write(live.use, action, title)
		end,
		use = function(player, live)
			Machines.check(player, live)
		end,
		empty = function()
			return true
		end,
	}
end
KINDS.Filter = quietGear("Check the air", "Carbon filter")
KINDS.Foam = quietGear("Listen", "Moving blanket")

-- Shelf, stash and the boxes you get back after an eviction -----------------------
-- S = { Items = goods, Cash }
local function showStore(player, live)
	local s = live.record.S
	local def = live.def
	Remotes.StoreOpen:FireClient(player, live.id, def.Name, s.Items, def.Holds, (def.Hidden or def.Trunk) and (s.Cash or 0) or nil, def.Trunk and s.Guns or nil)
end

local function refreshStore(live)
	for viewer, id in looking do
		if id == live.id then
			showStore(viewer, live)
		end
	end
end

local function storage(title)
	return {
		look = function(live)
			write(live.use, "Open", title)
		end,
		use = function(player, live)
			looking[player] = live.id
			showStore(player, live)
		end,
		empty = function(live)
			local s = live.record.S
			return #s.Items == 0 and (s.Cash or 0) == 0
		end,
	}
end
KINDS.Shelf = storage("Metal shelf")
KINDS.Stash = storage("Floor stash")
KINDS.Boxes = storage("Your boxes")

local function closeStore(player)
	if looking[player] then
		looking[player] = nil
		Remotes.StoreClose:FireClient(player)
	end
end

-- Guns go in and out of a trunk one at a time.
local function moveGun(player, live, direction, id, space)
	local guns = live.record.S.Guns
	if direction == "put" then
		local record = Inventory.findWeapon(player, id)
		if not record or Inventory.isDuty(record) then
			return
		elseif (Items[record.Kind].Weight or 0) > space then
			Remotes.notify(player, "It's full.")
			return
		end
		Inventory.removeWeapon(player, id)
		table.insert(guns, record)
	elseif direction == "take" then
		for i, record in guns do
			if record.Id == id then
				if Inventory.addWeapon(player, record.Kind, record.Ammo, record.Id) then
					table.remove(guns, i)
					took(player, live)
				else
					Remotes.notify(player, "You can't carry more than " .. Config.MaxWeapons .. " weapons.")
				end
				return
			end
		end
	end
end

local function moveStore(player, id, direction, key)
	local live = byId[id]
	if not live or looking[player] ~= id or not Use.alive(player) or not Use.near(player, live.parts.Body) then
		closeStore(player)
		return
	end
	if live.def.Hidden and player ~= live.site.owner then
		return
	end
	if live.allowed and not live.allowed(player) then
		closeStore(player)
		return
	end
	local s, def = live.record.S, live.def
	local space = def.Holds - (def.Trunk and Goods.extra(s.Guns, s.Cash) or 0) -- in a trunk, guns and money take up room too
	if key:sub(1, 4) == "Gun:" then
		local id = key:sub(5)
		if def.Trunk then
			moveGun(player, live, direction, id, space - Goods.weight(s.Items))
		end
	elseif key == "Cash" then
		if not def.Hidden and not def.Trunk then
			return
		end
		if direction == "put" then
			local amount = Inventory.cash(player)
			if def.Trunk then
				amount = math.min(amount, math.floor((space - Goods.weight(s.Items)) * Config.CashPerPound))
			end
			if amount > 0 and Inventory.takeCash(player, amount, "Put cash in the " .. def.Name:lower()) then
				s.Cash = (s.Cash or 0) + amount
			end
		elseif direction == "take" and (s.Cash or 0) > 0 then
			local amount = s.Cash
			s.Cash = 0
			Inventory.addCash(player, amount, "Took cash from the " .. def.Name:lower(), false)
			if def.Trunk then
				took(player, live)
			end
		end
	elseif direction == "put" then
		local entry = Goods.find(Inventory.goods(player), key)
		if not entry or def.Holds <= 0 then
			return
		end
		local kind, octane = entry.K, entry.Q
		local count = math.min(entry.N, Goods.room(s.Items, space, kind))
		if count <= 0 then
			Remotes.notify(player, "It's full.")
			return
		end
		Inventory.takeGoods(player, key, count)
		Goods.add(s.Items, kind, count, octane)
	elseif direction == "take" then
		local entry = Goods.find(s.Items, key)
		if not entry then
			return
		end
		local got = give(player, entry.K, entry.N, entry.Q)
		if got > 0 then
			Goods.take(s.Items, key, got)
			took(player, live)
		end
	end
	refreshStore(live)
	if live.def.Kind == "Fixture" and #s.Items == 0 then
		Machines.remove(live)
	end
end

-- A trunk is storage that drives around (Server.Cars). def = { Name, Holds, Trunk = true },
-- s = { Items, Cash, Guns }, allowed(player) = may they have it open right now, friendly(player) = is it fine
function Machines.trunk(owner, part, def, s, allowed, friendly)
	local live = {
		id = HttpService:GenerateGUID(false), site = { owner = owner }, record = { K = "Trunk", S = s }, def = def,
		parts = { Body = part }, allowed = allowed, friendly = friendly,
	}
	byId[live.id] = live
	return live
end

function Machines.openTrunk(player, live)
	looking[player] = live.id
	showStore(player, live)
end

function Machines.dropTrunk(live)
	byId[live.id] = nil
	for viewer, id in looking do
		if id == live.id then
			closeStore(viewer)
		end
	end
end

-- Building and removing ---------------------------------------------------------
function Machines.remove(live)
	if live.gone then
		return
	end
	live.gone = true
	byId[live.id] = nil
	for viewer, id in looking do
		if id == live.id then
			closeStore(viewer)
		end
	end
	local index = table.find(live.site.live, live)
	if index then
		table.remove(live.site.live, index)
	end
	live.model:Destroy()
end

local function pickUp(player, live)
	if player ~= live.site.owner then
		return
	end
	if not KINDS[live.record.K].empty(live) then
		Remotes.notify(player, "Empty it first.")
		return
	end
	if give(player, live.record.K, 1) == 0 then
		return
	end
	local index = table.find(live.site.records, live.record)
	if index then
		table.remove(live.site.records, index)
	end
	Machines.remove(live)
end

-- Stands a machine up from its saved record.
function Machines.build(site, record)
	local def = Items[record.K]
	if not def or not KINDS[record.K] then
		return nil
	end
	record.S = record.S or {}
	if (def.Holds or def.Kind == "Fixture") and not record.S.Items then
		record.S.Items = {}
	end
	local model = Instance.new("Model")
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Name = record.K
	local body = assetCopy(record.K)
	if not body then
		body = Instance.new("Part")
		body.Size = Vector3.new(def.W, def.Hidden and 0.12 or 3, def.D)
		body.Color = Color3.fromRGB(84, 64, 46)
		body.Material = Enum.Material.WoodPlanks -- a stash is just a few loose boards
		body.TopSurface, body.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		body.Anchored = true
	end
	body.Name = "Body"
	body.CanTouch = false
	body.CanCollide = not def.Hidden
	body.CFrame = site.cf * CFrame.new(record.X, record.Y or 0, record.Z)
		* CFrame.Angles(0, record.R * math.pi / 2, 0) * CFrame.new(0, body.Size.Y / 2, 0)
	body.Parent = model
	model.PrimaryPart = body
	local w, d = Rooms.footprint(def, record.R)
	model:SetAttribute("X", record.X)
	model:SetAttribute("Z", record.Z)
	model:SetAttribute("W", w)
	model:SetAttribute("D", d)
	model:SetAttribute("Power", def.Power)
	model:SetAttribute("OwnerId", site.owner.UserId)
	model:SetAttribute("Hidden", def.Hidden)

	local live = {
		id = HttpService:GenerateGUID(false), site = site, record = record, def = def,
		model = model, parts = { Body = body },
	}
	local kind = KINDS[record.K]
	if kind.dress then
		kind.dress(live)
	end
	live.use = Use.prompt(body, "", def.Name, 0, Enum.KeyCode.E)
	live.use.MaxActivationDistance = 7
	Use.on(live.use, body, function(player)
		if live.gone or (def.Hidden and player ~= site.owner) then
			return
		end
		kind.use(player, live)
		kind.look(live)
	end)
	if def.Kind == "Machine" then
		local pick = Use.prompt(body, "Pick up", def.Name, 1.2, Enum.KeyCode.R)
		pick.Name = "PickUp" -- the Homes client module hides this from everyone but the owner
		pick.MaxActivationDistance = 7
		Use.on(pick, body, function(player)
			if not live.gone then
				pickUp(player, live)
			end
		end)
	end
	kind.look(live)
	table.insert(site.live, live)
	byId[live.id] = live
	model.Parent = site.folder
	return live
end

function Machines.open(site)
	site.live = {}
	sites[site] = true
	for _, record in site.records do
		Machines.build(site, record)
	end
end

function Machines.close(site)
	sites[site] = nil
	for _, live in table.clone(site.live) do
		Machines.remove(live)
	end
end

-- Turns machines and everything in them into a plain list of goods (for storage).
function Machines.pack(records, into)
	for _, record in records do
		local s = record.S or {}
		if Items[record.K] and Items[record.K].Kind == "Machine" then
			Goods.add(into.Items, record.K, 1)
		end
		if record.K == "Press" and (s.In or 0) > 0 then
			Goods.add(into.Items, "Pods", s.In, s.InQ)
		elseif record.K == "CanningBench" and (s.In or 0) > 0 then
			Goods.add(into.Items, "Resin", s.In, s.InQ)
			Goods.add(into.Items, "EmptyCan", s.In)
		end
		if (s.Out or 0) > 0 then
			Goods.add(into.Items, record.K == "Press" and "Resin" or "Can", s.Out, s.OutQ)
		end
		for _, entry in s.Items or {} do
			Goods.add(into.Items, entry.K, entry.N, entry.Q)
		end
		into.Cash += s.Cash or 0
	end
end

-- For the police ---------------------------------------------------------------------
local ILLEGAL = { Pods = true, Resin = true, Can = true, Drum = true, Seeds = true }
local GEAR = { Planter = true, Press = true, CanningBench = true, Filter = true }

function Machines.working(live)
	local s, kind = live.record.S, live.record.K
	return kind == "Planter" and s.Seed == true and s.G < Config.GrowSeconds or kind == "Press" and (s.In or 0) >= Config.PodsPerResin or kind == "CanningBench" and (s.In or 0) >= 1
end

-- How much there is to find. Nobody looks under the floor.
function Machines.evidence(site)
	local count = 0
	for _, live in site.live do
		if not live.def.Hidden then
			count += GEAR[live.record.K] and live.record.K ~= "Filter" and 1 or 0
			for _, entry in live.record.S.Items or {} do
				count += ILLEGAL[entry.K] and entry.N or 0
			end
		end
	end
	return count
end

-- Takes one machine, or what's on one shelf. Returns true if there was anything.
function Machines.seize(live, into)
	local s, items = live.record.S, live.record.S.Items
	if live.gone or live.def.Hidden then
		return false
	elseif GEAR[live.record.K] then
		Machines.pack({ live.record }, into)
		local index = table.find(live.site.records, live.record)
		if index then
			table.remove(live.site.records, index)
		end
		Machines.remove(live)
		return true
	end
	local any = false
	for _, entry in items and table.clone(items) or {} do
		if ILLEGAL[entry.K] then
			any = true
			local count, octane = Goods.take(items, Goods.key(entry), entry.N)
			Goods.add(into.Items, entry.K, count, octane)
		end
	end
	if any then
		refreshStore(live)
		if live.def.Kind == "Fixture" and #s.Items == 0 then
			Machines.remove(live)
		end
	end
	return any
end

function Machines.cleanup(player)
	looking[player] = nil
end

function Machines.init()
	-- copies every device can use for the see-through preview while placing
	local previews = Instance.new("Folder")
	previews.Name = "MachineModels"
	for kind, def in Items do
		local copy = def.Kind == "Machine" and assetCopy(kind)
		if copy then
			copy.Parent = previews
		end
	end
	previews.Parent = ReplicatedStorage

	Security.on(Remotes.StoreMove, { rate = 8, burst = 12, types = { "string", "string", "string" } }, moveStore)
	Security.on(Remotes.StoreClose, { rate = 4, burst = 8, types = {} }, function(player)
		looking[player] = nil
	end)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(1)
			local now = os.clock()
			local dt = math.min(now - last, 5)
			last = now
			for site in sites do
				for _, live in site.live do
					local kind = KINDS[live.record.K]
					if kind.tick then
						kind.tick(live, dt)
						kind.look(live)
					end
				end
			end
		end
	end)
end

return Machines
