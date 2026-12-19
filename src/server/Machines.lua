--[[
	Machines: pots and beds, presses, the refinery, the mixing drum, canning
	benches, shelves and stashes: the models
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
local Data = require(script.Parent.Data)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)
local Use = require(script.Parent.Use)
local Haul = require(script.Parent.Haul)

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
		Protection.crime(player, "stole from " .. (live.site.owner and live.site.owner.Name or "a stranger"), "Theft")
	end
end

local function give(player, kind, count, octane)
	local got = Inventory.carry(player, kind, count, octane)
	if got == 0 then
		Remotes.notify(player, "You can't carry any more.")
	end
	return got
end

-- Small things that stand on a machine: they're only there to look at.
local function extra(live, part, cf)
	part.CFrame = live.parts.Body.CFrame * cf
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
	part.Parent = live.model
	return part
end

local function slab(live, name, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material = name, size, color, material
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Shape = shape or Enum.PartType.Block
	p.CastShadow = material ~= Enum.Material.Neon
	return extra(live, p, cf)
end

local function lamp(part, color, range, brightness)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = color, range, brightness
	light.Parent = part
	return light
end

-- Growing: a clay pot, a raised bed and a hydro rack ---------------------------------
-- S = { Soil = harvests left, Add = octane from the soil, Seed, G = seconds grown, W = water 0-1, Wet = seconds watered }
-- Items.Grow = { Plants, Speed, Octane, Auto = waters itself and needs no soil, Scale = how big the plants get }
local AGES = { { 0.2, "Thorn1" }, { 0.52, "Thorn2" }, { 0.999, "Thorn3" }, { math.huge, "Thorn4" } }

-- Where the plants stand, from the middle of the machine. Second list = the soil under them.
local BEDS = {
	Pot = function(size)
		return { CFrame.new(0, size.Y / 2 - 0.16, 0) }, { { Vector3.new(0.12, 1.3, 1.3), CFrame.new(0, size.Y / 2 - 0.2, 0) * CFrame.Angles(0, 0, math.pi / 2), Enum.PartType.Cylinder } }
	end,
	Planter = function(size)
		local y = size.Y / 2 - 0.26
		return { CFrame.new(-1.7, y, 0), CFrame.new(0, y, 0.06) * CFrame.Angles(0, 2, 0), CFrame.new(1.7, y, -0.05) * CFrame.Angles(0, 4, 0) },
			{ { Vector3.new(size.X - 0.5, 0.2, size.Z - 0.5), CFrame.new(0, y - 0.06, 0) } }
	end,
	HydroRack = function(size)
		local spots, soil = {}, {}
		for i, y in { 0.62, 3.05 } do
			for _, x in { -0.85, 1.5 } do
				table.insert(spots, CFrame.new(x, y + 0.06 - size.Y / 2, 0) * CFrame.Angles(0, x + i, 0))
			end
			table.insert(soil, { Vector3.new(4.7, 0.16, 1.9), CFrame.new(0.325, y - size.Y / 2, 0) })
		end
		return spots, soil
	end,
}

local function grower(kind)
	local grow = Items[kind].Grow
	local title = Items[kind].Name
	local pods = grow.Plants * Config.PodsPerPlant
	-- the steps, for a player's hands or somebody on your payroll (Server.Help)
	local function fill(s, soil)
		s.Soil, s.Add = Config.SoilHarvests, Items[soil].Octane
	end
	local function plant(s)
		s.Seed, s.G, s.W, s.Wet = true, 0, grow.Auto and 1 or 0, 0
	end
	local function harvest(s) -- returns the octane
		local care = math.clamp((s.Wet or 0) / Config.GrowSeconds, 0, 1)
		s.Seed, s.G = nil, 0
		if not grow.Auto then
			s.Soil -= 1
		end
		return Config.BaseOctane + (grow.Octane or 0) + (s.Add or 0) + Config.CareOctane * care + math.random(0, 2)
	end
	return {
		grow = grow, pods = pods, fill = fill, plant = plant, harvest = harvest,
		look = function(live)
			local s = live.record.S
			local soil, grown = grow.Auto and 1 or s.Soil or 0, (s.G or 0) / Config.GrowSeconds
			local dry = s.Seed and grown < 1 and not grow.Auto and (s.W or 0) < 0.6
			-- what it's waiting for, so a thing you can use right now gets the key first (Client.Prompts); "-" = just growing
			live.parts.Body:SetAttribute("Takes", soil <= 0 and "Soil|RichSoil" or not s.Seed and "Seeds" or grown < 1 and not dry and "-" or nil)
			if soil <= 0 then
				write(live.use, "Fill with soil", title)
			elseif not s.Seed then
				write(live.use, grow.Plants > 1 and "Plant " .. grow.Plants .. " seeds" or "Plant a seed", title)
			elseif grown >= 1 then
				write(live.use, "Harvest", "Diablo Thorn", 0.6)
			elseif not grow.Auto and (s.W or 0) < 0.6 then
				write(live.use, "Water it", (s.W or 0) <= 0 and "Bone dry" or "Getting dry, " .. percent(grown) .. " grown", 0.6)
			else
				write(live.use, percent(grown) .. " grown", "Diablo Thorn")
			end
			for _, dirt in live.dirt do
				dirt.Transparency = soil > 0 and 0 or 1
				dirt.Color = (grow.Auto or (s.W or 0) > 0.25) and Color3.fromRGB(40, 30, 24) or Color3.fromRGB(86, 70, 54)
			end
			local step = s.Seed and math.floor(math.clamp(grown, 0, 1) * 16) or -1
			if step == live.step then
				return
			end
			live.step = step
			local from, name = 0, nil
			for _, age in step >= 0 and AGES or {} do
				if step / 16 < age[1] then
					name = age[2]
					local into = math.clamp((step / 16 - from) / (math.min(age[1], 1) - from), 0, 1)
					live.grownTo = grow.Scale * (name == "Thorn4" and 1 or 0.78 + 0.22 * into)
					break
				end
				from = age[1]
			end
			if name ~= live.age then
				live.age = name
				for i, old in live.plants do
					old:Destroy()
					live.plants[i] = nil
				end
				for _, spot in name and live.spots or {} do
					local plant = assetCopy(name)
					if plant then
						plant.Name = "Plant"
						plant:SetAttribute("Full", plant.Size)
						table.insert(live.plants, extra(live, plant, spot))
					end
				end
			end
			for i, plant in live.plants do
				local size = plant:GetAttribute("Full") * live.grownTo
				plant.Size = size
				plant.CFrame = live.parts.Body.CFrame * live.spots[i] * CFrame.new(0, size.Y / 2 - 0.1, 0)
			end
		end,
		use = function(player, live)
			local s = live.record.S
			if not grow.Auto and (s.Soil or 0) <= 0 then
				local kind = Goods.count(Inventory.goods(player), "RichSoil") > 0 and "RichSoil" or "Soil"
				if Inventory.takeGoods(player, kind, 1) == 0 then
					Remotes.notify(player, "You need potting soil.")
					return
				end
				fill(s, kind)
			elseif not s.Seed then
				if Goods.count(Inventory.goods(player), "Seeds") < grow.Plants then
					Remotes.notify(player, grow.Plants > 1 and "You need " .. grow.Plants .. " thorn seeds." or "You need a thorn seed.")
					return
				end
				Inventory.takeGoods(player, "Seeds", grow.Plants)
				plant(s)
			elseif s.G >= Config.GrowSeconds then
				if Inventory.room(player, "Pods") < pods then
					Remotes.notify(player, "You can't carry any more.")
					return
				end
				local octane = harvest(s)
				Inventory.addGoods(player, "Pods", pods, octane)
				Remotes.notify(player, pods .. " thorn pods, " .. math.floor(octane + 0.5) .. " octane.")
				took(player, live)
			elseif not grow.Auto and (s.W or 0) < 0.6 then
				s.W = 1
			end
		end,
		tick = function(live, dt)
			local s = live.record.S
			dt *= grow.Speed or 1
			if s.Seed and s.G < Config.GrowSeconds and (grow.Auto or (s.W or 0) > 0) then
				s.G = math.min(Config.GrowSeconds, s.G + dt)
				s.Wet = (s.Wet or 0) + dt
				s.W = grow.Auto and 1 or math.max(0, s.W - dt / Config.WaterSeconds)
			elseif s.Seed and s.G < Config.GrowSeconds then
				s.G += dt * 0.25 -- it's a desert plant: it survives dry, but slowly and badly
			end
		end,
		empty = function(live)
			return not live.record.S.Seed
		end,
		dress = function(live)
			local size = live.parts.Body.Size
			local spots, soil = BEDS[kind](size)
			live.spots, live.plants, live.dirt = spots, {}, {}
			for _, d in soil do
				table.insert(live.dirt, slab(live, "Dirt", d[1], d[2], Color3.fromRGB(86, 70, 54), Enum.Material.Ground, d[3]))
			end
			if kind ~= "HydroRack" then
				return
			end
			for _, y in { 2.52, 5.2 } do -- the grow lights
				for _, z in { -0.36, 0.36 } do
					slab(live, "Tube", Vector3.new(4.5, 0.07, 0.16), CFrame.new(0.325, y - size.Y / 2, z), Color3.fromRGB(236, 120, 255), Enum.Material.Neon)
				end
				lamp(slab(live, "Glow", Vector3.new(0.2, 0.05, 0.2), CFrame.new(0.325, y - size.Y / 2 - 0.2, 0), Color3.fromRGB(236, 120, 255), Enum.Material.Neon), Color3.fromRGB(214, 70, 255), 7, 1.6)
			end
			local tank = assetCopy("WaterTank")
			if tank then
				extra(live, tank, CFrame.new(-3.2, tank.Size.Y / 2 - size.Y / 2, 0) * CFrame.Angles(0, math.pi / 2, 0))
			end
		end,
	}
end
for _, kind in { "Pot", "Planter", "HydroRack" } do
	KINDS[kind] = grower(kind)
end

-- Everything that turns one thing into another -----------------------------------------
-- S = { In = how many, InQ = their octane, InK = what they are, T, Out, OutQ }. info.from = what
-- it takes, best first. One kind at a time, so good fuel never gets poured in with bad.
local function worker(info)
	local def = Items[info.kind]
	local tier = def.Work or {}
	local seconds, holds, title = tier.Seconds or info.seconds, tier.Holds or info.holds, def.Name
	local function outputOctane(s)
		return s.OutQ and math.floor(s.OutQ + 0.5)
	end
	local function loading(player, s) -- what they've got that could go in
		for _, kind in info.from do
			if Goods.count(Inventory.goods(player), kind) > 0 and ((s.In or 0) == 0 or (s.InK or info.from[#info.from]) == kind) then
				return kind
			end
		end
	end
	-- take(kind, n) gets jugs from wherever the fuel came from. Returns what went in with it.
	local function put(s, kind, taken, octane, take)
		local more, names = 0, nil
		if info.extras then
			more, names = info.extras(take, taken)
		end
		octane = (octane or Config.BaseOctane) + (tier.Octane or 0) + more
		local had = s.In or 0
		s.InQ = ((s.InQ or 0) * had + octane * taken) / (had + taken)
		s.In, s.InK = had + taken, kind
		return names
	end
	return {
		per = info.per, from = info.from, out = info.out, holds = holds, also = info.also, put = put,
		look = function(live)
			local s = live.record.S
			local waiting, done = s.In or 0, s.Out or 0
			local busy = waiting >= info.per
			live.parts.Body:SetAttribute("Takes", done <= 0 and table.concat(info.from, "|") or nil) -- nothing to take out: what it's waiting for (Client.Prompts)
			if done > 0 and not busy then
				write(live.use, "Take " .. done .. " " .. info.outWord(done), outputOctane(s) .. " octane", 0.4)
			elseif busy then
				write(live.use, done > 0 and "Take " .. done .. " " .. info.outWord(done) or info.busy,
					title .. ", " .. math.floor(waiting / info.per) .. " to go", done > 0 and 0.4 or 0)
			else
				write(live.use, info.load, info.alsoPer and waiting > 0 and ("%s, %d of %d gal"):format(title, waiting, info.per) or title)
			end
			if live.busy ~= busy then
				live.busy = busy
				live.model:SetAttribute("Busy", busy)
				if info.busyLook then
					info.busyLook(live, busy)
				end
			end
			if info.show and live.shown ~= done then
				live.shown = done
				info.show(live, done)
			end
		end,
		use = function(player, live)
			local s = live.record.S
			if info.drums then -- what comes out goes on the hand truck (Server.Haul), and can go back
				local q = Haul.has(player)
				if q and (s.Out or 0) < math.floor(holds / info.per) then
					Haul.give(player)
					local made = s.Out or 0
					s.OutQ, s.Out = ((s.OutQ or 0) * made + q) / (made + 1), made + 1
					Data.made(player, "Drum", -1)
					Remotes.WorldSound:FireAllClients("TrunkOpen", live.parts.Body.Position)
					return
				elseif q then
					Remotes.notify(player, "One drum at a time.")
					return
				elseif (s.Out or 0) > 0 then
					if Haul.take(player, outputOctane(s)) then
						Data.made(player, "Drum", 1)
						s.Out -= 1
						if s.Out <= 0 then
							s.Out, s.OutQ = 0, nil
						end
						took(player, live)
					end
					return
				end
			end
			if (s.Out or 0) > 0 then
				local got = give(player, info.out, s.Out, s.OutQ)
				if got > 0 then
					if info.out == "Can" then
						Data.made(player, "Can", got)
					end
					s.Out -= got
					if s.Out <= 0 then
						s.Out, s.OutQ = 0, nil
					end
					took(player, live)
				end
				return
			end
			local space = holds - (s.In or 0)
			local kind = loading(player, s)
			if not kind then
				local other = false -- carrying something it takes, just not what's already in it
				for _, k in info.from do
					other = other or Goods.count(Inventory.goods(player), k) > 0
				end
				if other and (s.In or 0) > 0 and s.InK then
					Remotes.notify(player, "It's still got " .. Items[s.InK].Name:lower() .. " in it. One kind at a time.")
				elseif (s.In or 0) < info.per then
					Remotes.notify(player, info.need)
				end
				return
			elseif space < (info.alsoPer and 1 or info.per) then
				return
			end
			local count = math.min(space, Goods.count(Inventory.goods(player), kind))
			if info.alsoPer then -- one empty for every info.alsoPer that goes in (s.E = empties standing in it)
				local short = math.ceil(((s.In or 0) + count) / info.alsoPer) - (s.E or 0)
				local got = short > 0 and Inventory.takeGoods(player, info.also[1], short) or 0
				s.E = (s.E or 0) + got
				count = math.min(count, s.E * info.alsoPer - (s.In or 0))
				if count <= 0 then
					Remotes.notify(player, info.also[2])
					return
				end
			elseif info.also then -- something that has to come along, one for one
				count = math.min(count, Goods.count(Inventory.goods(player), info.also[1]))
				if count == 0 then
					Remotes.notify(player, info.also[2])
					return
				end
				Inventory.takeGoods(player, info.also[1], count)
			end
			local taken, octane = Inventory.takeGoods(player, kind, count)
			local names = put(s, kind, taken, octane, function(jug, n)
				return (Inventory.takeGoods(player, jug, n))
			end)
			if names then
				Remotes.notify(player, #names > 0 and "Mixed in: " .. table.concat(names, ", ") .. "." or "Nothing in it but fuel. Jugs would bring the octane up.")
			end
		end,
		tick = function(live, dt)
			local s = live.record.S
			if (s.In or 0) < info.per then
				s.T = 0
				return
			end
			s.T = (s.T or 0) + dt
			while s.T >= seconds and s.In >= info.per do
				s.T -= seconds
				s.In -= info.per
				if info.alsoPer then
					s.E = math.max(0, (s.E or 0) - 1)
				end
				local made = s.Out or 0
				s.OutQ = ((s.OutQ or 0) * made + s.InQ) / (made + 1)
				s.Out = made + 1
			end
		end,
		empty = function(live)
			local s = live.record.S
			return (s.In or 0) == 0 and (s.Out or 0) == 0 and (s.E or 0) == 0
		end,
		dress = info.dress, manual = info.drums,
	}
end

local function same(word)
	return function()
		return word
	end
end

KINDS.Press = worker({
	kind = "Press", from = { "Pods" }, out = "Resin", per = Config.PodsPerResin, seconds = Config.PressSeconds, holds = Config.PressHolds,
	load = "Load pods", busy = "Pressing", need = "You need thorn pods.", outWord = same("resin"),
	dress = function(live)
		local size = live.parts.Body.Size
		live.parts.Bucket = slab(live, "Bucket", Vector3.new(0.95, 1.15, 1.15), CFrame.new(0, 0.6 - size.Y / 2, -0.3) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(128, 126, 122), Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
		live.parts.Resin = slab(live, "Resin", Vector3.new(0.04, 1, 1), CFrame.new(0, 1.1 - size.Y / 2, -0.3) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(34, 26, 24), Enum.Material.Glass, Enum.PartType.Cylinder)
	end,
	busyLook = function(live, busy)
		for _, pod in live.pods or {} do
			pod:Destroy()
		end
		live.pods = {}
		for i = 1, busy and 3 or 0 do
			local pod = assetCopy("Pod")
			if pod then
				table.insert(live.pods, extra(live, pod, CFrame.new((i - 2) * 0.42, 0.22, -0.35 + (i % 2) * 0.12) * CFrame.Angles(0, i * 2, 0.15 * (i - 2))))
			end
		end
	end,
	show = function(live, done)
		live.parts.Resin.Color = done > 0 and Color3.fromRGB(150, 26, 16) or Color3.fromRGB(34, 26, 24)
	end,
})

-- The refinery: resin in, raw Redline out. The better the machine, the faster and the higher the octane.
local function refinery(kind, dress, busyLook)
	return worker({
		kind = kind, from = { "Resin" }, out = "Raw", per = 1, load = "Load resin", busy = "Refining", need = "You need thorn resin.",
		outWord = same("raw"), dress = dress, busyLook = busyLook,
	})
end
KINDS.BoilerStill = refinery("BoilerStill", function(live)
	local size = live.parts.Body.Size
	local flame = slab(live, "Flame", Vector3.new(0.1, 0.62, 0.62), CFrame.new(0.83, 1.5 - size.Y / 2, -0.05) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(70, 130, 255), Enum.Material.Neon, Enum.PartType.Cylinder)
	live.parts.Flame = flame
	live.light = lamp(flame, Color3.fromRGB(80, 140, 255), 5, 1.4)
end, function(live, busy)
	live.parts.Flame.Transparency = busy and 0.25 or 1
	live.light.Enabled = busy
end)
local function heat(x, y, range)
	return function(live)
		live.light = lamp(slab(live, "Heat", Vector3.new(0.1, 0.1, 0.1), CFrame.new(x, y, -live.parts.Body.Size.Z / 2 - 0.1), Color3.fromRGB(255, 120, 40), Enum.Material.Neon), Color3.fromRGB(255, 110, 40), range, 1.2)
		live.light.Parent.Transparency = 1
	end, function(live, busy)
		live.light.Brightness = busy and 1.8 or 0.5
	end
end
KINDS.ColumnRefinery = refinery("ColumnRefinery", heat(-0.3, 0.3, 8))
KINDS.Cracker = refinery("Cracker", heat(-2.2, -1.6, 14))

-- The mixing drum: raw in, a blend out. Jugs in your pockets go in with it: one of each covers 12.
local dressMixer, mixerLook = heat(-0.5, 0, 7)
KINDS.MixingDrum = worker({
	kind = "MixingDrum", from = { "Raw" }, out = "Blend", per = 1, load = "Load raw Redline", busy = "Mixing", need = "You need raw Redline.",
	outWord = same("blend"), dress = dressMixer, busyLook = mixerLook,
	extras = function(take, count)
		local octane, names = 0, {}
		for _, kind in { "Additive", "Booster", "Stabilizer" } do
			local needed = math.ceil(count / Config.JugCovers)
			local used = take(kind, needed)
			if used > 0 then
				octane += Items[kind].Boost * used / needed
				table.insert(names, Items[kind].Name:lower())
			end
		end
		return octane, names
	end,
})

KINDS.CanningBench = worker({
	kind = "CanningBench", from = { "Blend", "Raw", "Resin" }, out = "Can", per = 1, seconds = Config.CanSeconds, holds = Config.BenchHolds,
	load = "Fill cans", busy = "Filling cans", need = "You need a blend, raw Redline or thorn resin.", also = { "EmptyCan", "You need empty cans." },
	outWord = function(n)
		return n == 1 and "can" or "cans"
	end,
	dress = function(live)
		local top = 0.17
		slab(live, "Tray", Vector3.new(1.9, 0.06, 1.95), CFrame.new(-1.98, top, -0.12), Color3.fromRGB(92, 90, 88), Enum.Material.CorrodedMetal)
		slab(live, "Tray", Vector3.new(1.5, 0.05, 0.8), CFrame.new(0.95, top - 0.01, -0.62), Color3.fromRGB(84, 80, 76), Enum.Material.CorrodedMetal)
		live.cans = {}
	end,
	show = function(live, done) -- the cans you made stand on the tray
		for i = #live.cans, math.min(done, 12) + 1, -1 do
			live.cans[i]:Destroy()
			live.cans[i] = nil
		end
		for i = #live.cans + 1, math.min(done, 12) do
			local can = assetCopy("Can")
			if not can then
				return
			end
			local column, row = (i - 1) % 4, math.floor((i - 1) / 4)
			live.cans[i] = extra(live, can, CFrame.new(-1.4 - column * 0.4, 0.62, -0.5 + row * 0.36) * CFrame.Angles(0, (i * 7 % 5 - 2) * 0.12, 0))
		end
	end,
})

-- The drum filler: a blend, raw or cans pumped into 55-gallon drums (Config.Port). Every drum needs an
-- empty one set in first. A full drum goes on your hand truck (Server.Haul), never in your pockets, and
-- you can wheel one back in. The people you hire leave it alone.
local DRUM_RED = Color3.fromRGB(140, 34, 26)
KINDS.DrumFiller = worker({
	kind = "DrumFiller", from = { "Blend", "Raw", "Can" }, out = "Drum", per = Config.Port.Gallons,
	load = "Pump it in", busy = "Filling a drum", need = "You need a blend, raw Redline or cans.",
	also = { "EmptyDrum", "You need an empty drum." }, alsoPer = Config.Port.Gallons, drums = true,
	outWord = function(n)
		return n == 1 and "drum" or "drums"
	end,
	dress = function(live)
		local size = live.parts.Body.Size
		local top = size.Y / 2
		-- the pump on its stand at the back, a hose over to the drum's bung, a dial
		slab(live, "Pump", Vector3.new(1.3, 1.1, 0.9), CFrame.new(-1.15, top + 0.55, 1.35), Color3.fromRGB(46, 70, 104), Enum.Material.Metal)
		slab(live, "Motor", Vector3.new(0.8, 0.8, 0.8), CFrame.new(-0.3, top + 0.45, 1.35) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(40, 44, 48), Enum.Material.Metal, Enum.PartType.Cylinder)
		slab(live, "Mast", Vector3.new(0.18, 4.2, 0.18), CFrame.new(-1.6, top + 2.1, 1.6), Color3.fromRGB(90, 92, 94), Enum.Material.Metal)
		slab(live, "Arm", Vector3.new(1.9, 0.16, 0.16), CFrame.new(-0.7, top + 4.1, 1.6), Color3.fromRGB(90, 92, 94), Enum.Material.Metal)
		slab(live, "Hose", Vector3.new(0.16, 0.16, 1.7), CFrame.new(0.2, top + 4.1, 0.8), Color3.fromRGB(24, 24, 24), Enum.Material.Rubber)
		slab(live, "Nozzle", Vector3.new(0.2, 0.75, 0.2), CFrame.new(0.2, top + 3.75, 0), Color3.fromRGB(150, 150, 150), Enum.Material.Metal)
		slab(live, "Dial", Vector3.new(0.1, 0.5, 0.5), CFrame.new(-1.81, top + 0.75, 1.35) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(214, 210, 196), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		live.drums = {}
	end,
	show = function(live, done) -- the drum being filled under the nozzle, and the full ones beside it
		for _, part in live.drums do
			part:Destroy()
		end
		live.drums = {}
		local s = live.record.S
		local top = live.parts.Body.Size.Y / 2
		local spots = { CFrame.new(0.2, 0, 0), CFrame.new(1.15, 0, -1.2), CFrame.new(-1, 0, -1.2) }
		local standing = math.min(((s.E or 0) > 0 and 1 or 0) + done, #spots)
		for i = 1, standing do
			local drum = assetCopy("Drum")
			if not drum then
				drum = Instance.new("Part")
				drum.Shape, drum.Size, drum.Color = Enum.PartType.Cylinder, Vector3.new(3.2, 1.82, 1.82), DRUM_RED
				drum.CFrame = CFrame.Angles(0, 0, math.pi / 2)
			end
			local turn = drum:IsA("Part") and drum.Shape == Enum.PartType.Cylinder and CFrame.Angles(0, 0, math.pi / 2) or CFrame.identity
			local height = drum:IsA("Part") and drum.Shape == Enum.PartType.Cylinder and drum.Size.X or drum.Size.Y
			table.insert(live.drums, extra(live, drum, spots[i] * CFrame.new(0, top + height / 2, 0) * CFrame.Angles(0, i * 1.3, 0) * turn))
		end
	end,
})
local fillerLook = KINDS.DrumFiller.look
KINDS.DrumFiller.look = function(live) -- the empties standing in it show too
	local s = live.record.S
	local key = (s.Out or 0) * 10 + math.min(s.E or 0, 1)
	if live.drumKey ~= key then
		live.drumKey = key
		live.shown = nil
	end
	fillerLook(live)
end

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

-- Furniture (Round 98): it stands there and makes the place yours. You sit on couches, chairs
-- and the mattress (Objects.seat), the TV and the lamp turn on and off (S.On), and the TV and the
-- lamp can be carried off by whoever breaks in. Config.Decor caps how many pieces a place holds.
local function decor(kind)
	local def = Items[kind]
	local d = def.Decor
	local function show(live)
		local on = live.record.S.On ~= false
		local glow = live.parts.Glow
		if glow then
			glow.Enabled = on
		end
		local screen = live.parts.Screen
		if screen then
			screen.Material = on and Enum.Material.Neon or Enum.Material.Glass
			screen.Color = on and Color3.fromRGB(70, 92, 124) or Color3.fromRGB(14, 15, 17) -- (neon: a dim blue reads as a lit screen, not a white sheet)
		end
	end
	return {
		dress = function(live)
			local body = live.parts.Body
			local cf = body.CFrame
			local floor = cf.Y - body.Size.Y / 2
			if d.Flat then
				body.CanCollide = false
			end
			if d.Seats then
				local Objects = require(script.Parent.Objects) -- (asked for here: Objects needs the city first)
				local z = d.Low and -body.Size.Z / 2 + 1.5 or -0.25
				local drop = d.Low and Config.SeatHeight - 1.1 or 0
				for i = 1, d.Seats do
					local x = (i - (d.Seats + 1) / 2) * (body.Size.X - 1.2) / d.Seats
					local p = (cf * CFrame.new(x, 0, z)).Position
					Objects.seat({ pos = Vector3.new(p.X, floor - drop, p.Z), seat = p, look = cf.LookVector }, live.model)
				end
			end
			if d.Screen then -- the picture, lit when it's on
				local screen = Instance.new("Part")
				screen.Name = "Screen"
				screen.Size = Vector3.new(body.Size.X * 0.78, body.Size.Y * 0.44, 0.05)
				live.parts.Screen = extra(live, screen, CFrame.new(0, body.Size.Y * 0.2, -0.12))
				local light = Instance.new("SurfaceLight")
				light.Name = "Glow"
				light.Face = Enum.NormalId.Front
				light.Color, light.Brightness, light.Range, light.Angle = Color3.fromRGB(150, 180, 220), 1.4, 14, 120
				light.Parent = screen
				live.parts.Glow = light
			end
			if d.Light then
				local light = Instance.new("PointLight")
				light.Name = "Glow"
				light.Color, light.Brightness, light.Range, light.Shadows = Color3.fromRGB(255, 196, 120), 1.2, 18, true
				local at = Instance.new("Attachment")
				at.Position = Vector3.new(0, body.Size.Y / 2 - 0.9, 0)
				at.Parent = body
				light.Parent = at
				live.parts.Glow = light
			end
			if d.Cam then -- the little red light that says it's recording
				local dot = Instance.new("Part")
				dot.Name = "Rec"
				dot.Shape = Enum.PartType.Ball
				dot.Size = Vector3.new(0.12, 0.12, 0.12)
				dot.Material, dot.Color = Enum.Material.Neon, Color3.fromRGB(220, 40, 30)
				live.parts.Rec = extra(live, dot, CFrame.new(0.32, body.Size.Y / 2 - 0.55, -body.Size.Z / 2 + 0.12))
			end
			if d.Take then -- a break-in: the first thing out the door (Client.Homes hides it from the owner)
				local steal = Use.prompt(body, "Take", def.Name, 1.5, Enum.KeyCode.F)
				steal.Name = "Steal"
				steal.MaxActivationDistance = 7
				Use.on(steal, body, function(player)
					if live.gone or player == live.site.owner then
						return
					end
					if give(player, kind, 1) == 1 then
						took(player, live)
						local index = table.find(live.site.records, live.record)
						if index then
							table.remove(live.site.records, index)
						end
						Machines.remove(live)
					end
				end)
			end
			show(live)
		end,
		look = function(live)
			if d.Laptop then
				write(live.use, "Open", def.Name)
			elseif d.Screen or d.Light then
				local on = live.record.S.On ~= false
				write(live.use, on and "Turn off" or "Turn on", def.Name)
			else
				live.use.Enabled = false -- nothing to do but sit on it (its own prompts) or look at it
			end
		end,
		use = function(player, live)
			if d.Laptop then
				if Machines.onLaptop then -- (Server.Laptop)
					Machines.onLaptop(player, live)
				end
			elseif d.Screen or d.Light then
				live.record.S.On = live.record.S.On == false
				show(live)
			end
		end,
		empty = function()
			return true
		end,
	}
end
for kind, def in Items do
	if def.Decor then
		KINDS[kind] = decor(kind)
	end
end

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
KINDS.FloorSafe = storage("Floor safe")
KINDS.Vault = storage("Hidden vault")
KINDS.Boxes = storage("Your boxes")

-- They stopped looking in it (closed it, walked off, died or left). def.onClose(player) hears about it.
local function letGo(player, live)
	local id = looking[player]
	looking[player] = nil
	live = live or id and byId[id]
	if live and live.def.onClose then
		task.spawn(live.def.onClose, player)
	end
end

local function closeStore(player, live)
	if looking[player] then
		letGo(player, live)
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
	if live.def.Hidden and player ~= live.site.owner and os.clock() > (live.found and live.found[player] or 0) then
		return
	end
	if live.allowed and not live.allowed(player) then
		closeStore(player)
		return
	end
	if live.def.onMove then -- (a car compartment: your hand goes in)
		task.spawn(live.def.onMove, player)
	end
	local s, def = live.record.S, live.def
	local space = def.Holds - (def.Trunk and Goods.extra(s.Guns, s.Cash) or 0) -- in a trunk, guns and money take up room too
	-- "key@n" moves only n of a stack (or n dollars): dragging part of a pile
	local part = nil
	local base, n = key:match("^(.-)@(%d+)$")
	if base then
		key, part = base, math.max(1, tonumber(n) or 1)
	end
	if key == "Duffel" and direction == "put" then -- the bag in your left hand
		local cash = Inventory.bag(player)
		if not cash or def.Holds <= 0 then
			return
		end
		local pounds = Config.Duffel.Empty + cash / Config.CashPerPound
		if pounds > space - Goods.weight(s.Items) + 1e-4 then
			Remotes.notify(player, "The duffel won't fit in there.")
			return
		end
		local entry = Inventory.giveBag(player, "Put a duffel bag in the " .. def.Name:lower())
		if entry then
			table.insert(s.Items, entry)
		end
		refreshStore(live)
		return
	end
	if key == "Pack" and direction == "put" then -- the bag off your back, as it is
		local items = Inventory.packItems(player)
		if not items or def.Holds <= 0 or player:GetAttribute("OnDuty") then
			return
		elseif Items.Pack.Weight + Goods.weight(items) > space - Goods.weight(s.Items) + 1e-4 then
			Remotes.notify(player, "It won't fit in there.")
			return
		end
		local entry = require(script.Parent.Crates).off(player)
		if entry then
			table.insert(s.Items, entry)
		end
		refreshStore(live)
		return
	end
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
			local amount = math.min(Inventory.pocket(player), part or math.huge) -- the bag goes in as a bag
			if def.Trunk then
				amount = math.min(amount, math.floor((space - Goods.weight(s.Items)) * Config.CashPerPound))
			end
			local ok, dirty = false, 0
			if amount > 0 then
				ok, dirty = Inventory.takeCash(player, amount, "Put cash in the " .. def.Name:lower())
			end
			if ok then
				s.Cash = (s.Cash or 0) + amount
				s.Dirty = (s.Dirty or 0) + dirty -- it stays as dirty as it went in
			end
		elseif direction == "take" and (s.Cash or 0) > 0 then
			local amount = math.min(s.Cash, part or math.huge)
			local dirty = math.min(s.Dirty or 0, amount) -- dirty bills come out first
			s.Cash, s.Dirty = s.Cash - amount, math.max(0, (s.Dirty or 0) - dirty)
			if s.Cash <= 0 then
				s.Dirty = nil
			end
			Inventory.addCash(player, amount, "Took cash from the " .. def.Name:lower(), false, dirty)
			if def.Trunk then
				took(player, live)
			end
		end
	elseif direction == "put" then
		local entry = Inventory.find(player, key)
		if not entry or def.Holds <= 0 then
			return
		end
		local kind, octane = entry.K, entry.Q
		local count = math.min(entry.N, part or math.huge, Goods.room(s.Items, space, kind))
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
		if entry.Items then -- somebody's backpack: onto your back
			if require(script.Parent.Crates).on(player, entry) then
				table.remove(s.Items, table.find(s.Items, entry))
				took(player, live)
				refreshStore(live)
			else
				Remotes.notify(player, "You've already got one on. Put yours down first.")
			end
			return
		end
		if entry.B then -- a duffel bag: into your left hand, if it's free
			if Inventory.holdBag(player, entry, "Took a duffel bag from the " .. def.Name:lower()) then
				table.remove(s.Items, table.find(s.Items, entry))
				took(player, live)
				refreshStore(live)
			else
				Remotes.notify(player, "Your left hand's full. Put the duffel you've got down first.")
			end
			return
		end
		if entry.K == "Drum" then -- one at a time, onto the hand truck (Server.Haul)
			if Haul.take(player, entry.Q) then
				Goods.take(s.Items, key, 1)
				took(player, live)
				refreshStore(live)
			end
			return
		end
		local got = Inventory.carry(player, entry.K, math.min(entry.N, part or math.huge), entry.Q)
		if got == 0 then
			Remotes.notify(player, "You can't carry any more.")
		else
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

-- def.onOpen(player), onMove(player) and onClose(player), if a trunk has them, hear about it being used.
function Machines.openTrunk(player, live)
	if looking[player] and looking[player] ~= live.id then
		letGo(player)
	end
	looking[player] = live.id
	if live.def.onOpen then
		task.spawn(live.def.onOpen, player)
	end
	showStore(player, live)
end

function Machines.dropTrunk(live)
	byId[live.id] = nil
	for viewer, id in looking do
		if id == live.id then
			closeStore(viewer, live)
		end
	end
end

-- For people on your payroll (Server.Help): what a machine does, and "I changed something in it".
function Machines.info(kind)
	return KINDS[kind]
end

function Machines.touch(live)
	if not live.gone then
		local kind = KINDS[live.record.K] -- a trunk or a compartment (Machines.trunk) has no kind
		if kind then
			kind.look(live)
		end
		refreshStore(live)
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

function Machines.byId(id)
	return byId[id]
end

-- To another spot in the same place, with everything that's in it (Server.Property checked that it fits).
function Machines.move(live, x, z, r)
	if live.gone then
		return
	end
	for _, seat in live.model:GetDescendants() do
		if seat:IsA("Seat") and seat.Occupant then
			Remotes.notify(live.site.owner, "Somebody's on it.")
			return
		end
	end
	local site, record = live.site, live.record
	record.X, record.Z, record.R = x, z, r
	Machines.remove(live)
	Machines.build(site, record)
end

-- A stash is a piece of the floor it's in (owner, Dec 19): same color, same material, level with it.
-- The floor you see is often a thin layer of wood or tile a ray goes through, so look for the top one here.
local function floorAt(site, at, hit)
	local best, high
	local function look(root)
		for _, part in root and root:GetDescendants() or {} do
			if part:IsA("BasePart") and part.Transparency < 0.5 and part.Size.X * part.Size.Z > 16 and part.CFrame.UpVector.Y > 0.99 then
				local spot, size = part.CFrame:PointToObjectSpace(at), part.Size
				local top = part.Position.Y + size.Y / 2
				if math.abs(spot.X) < size.X / 2 and math.abs(spot.Z) < size.Z / 2 and math.abs(top - site.cf.Y) < 0.4 and (not high or top > high) then
					best, high = part, top
				end
			end
		end
	end
	for _, room in game:GetService("CollectionService"):GetTagged("HomeRoom") do
		local spot = room.CFrame:PointToObjectSpace(at)
		if math.abs(spot.X) < room.Size.X / 2 + 12 and math.abs(spot.Z) < room.Size.Z / 2 + 12 and math.abs(spot.Y) < 3 then
			look(room.Parent)
		end
	end
	if hit and hit.Parent ~= workspace then
		look(hit.Parent)
	end
	return best or hit, high
end

local function likeFloor(site, record, body)
	local ray = RaycastParams.new()
	local skip = { site.folder }
	for _, person in game:GetService("Players"):GetPlayers() do
		table.insert(skip, person.Character)
	end
	ray.FilterDescendantsInstances = skip
	ray.RespectCanCollide = true
	local floor = workspace:Raycast((site.cf * CFrame.new(record.X, 1.5, record.Z)).Position, Vector3.new(0, -4, 0), ray)
	if not floor or not floor.Instance:IsA("BasePart") or floor.Instance:IsA("Terrain") then
		return
	end
	local _, top = floorAt(site, floor.Position, floor.Instance)
	body.Transparency = 1 -- nothing to see: it's the real floor, cut so well you can't tell
	body.Size = Vector3.new(body.Size.X, 0.05, body.Size.Z)
	body.CFrame = body.CFrame.Rotation + Vector3.new(floor.Position.X, (top or floor.Position.Y) + 0.005, floor.Position.Z)
	-- the edges of the cut, which only the owner's own device shows (Client.Homes)
	local w, d = body.Size.X, body.Size.Z
	for i, cut in { { 0, -d / 2, w }, { 0, d / 2, w }, { -w / 2, 0, d }, { w / 2, 0, d } } do
		local seam = Instance.new("Part")
		seam.Name, seam.Transparency = "Seam", 1
		seam.Size = i < 3 and Vector3.new(cut[3], 0.02, 0.05) or Vector3.new(0.05, 0.02, cut[3])
		seam.Color, seam.Material = Color3.fromRGB(22, 18, 14), Enum.Material.SmoothPlastic
		seam.Anchored, seam.CanCollide, seam.CanQuery, seam.CanTouch, seam.CastShadow = true, false, false, false, false
		seam.CFrame = body.CFrame * CFrame.new(cut[1], 0.026, cut[2])
		seam.Parent = body
	end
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
		body.Material = Enum.Material.WoodPlanks
		if record.K == "Rug" then -- a cheap rug, faded
			body.Size = Vector3.new(def.W, 0.08, def.D)
			body.Color, body.Material = Color3.fromRGB(104, 46, 40), Enum.Material.Fabric
		end
		body.TopSurface, body.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		body.Anchored = true
	end
	body.Name = "Body"
	body.CanTouch = false
	body.CanCollide = not def.Hidden
	body.CFrame = site.cf * CFrame.new(record.X, record.Y or 0, record.Z)
		* CFrame.Angles(0, record.R * math.pi / 2, 0) * CFrame.new(0, body.Size.Y / 2, 0)
	if def.Hidden then
		body.CastShadow = false
		likeFloor(site, record, body)
	end
	body.Parent = model
	model.PrimaryPart = body
	local w, d, t = Rooms.footprint(def, record.R)
	model:SetAttribute("X", record.X)
	model:SetAttribute("Z", record.Z)
	model:SetAttribute("W", w)
	model:SetAttribute("D", d)
	model:SetAttribute("T", t)
	model:SetAttribute("OwnerId", site.owner.UserId)
	model:SetAttribute("Hidden", def.Hidden)
	model:SetAttribute("Flat", def.Decor and def.Decor.Flat or nil)

	local live = {
		id = HttpService:GenerateGUID(false), site = site, record = record, def = def,
		model = model, parts = { Body = body },
	}
	model:SetAttribute("Id", live.id)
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
	if def.Hidden then -- somebody else in here: only if they happen to stand right on it, and it takes a while
		local feel = Use.prompt(body, "Feel around", "Something's off about this floor", Config.StashFeel)
		feel.Name = "Found" -- (Client.Homes hides it from the owner)
		feel.MaxActivationDistance = 4
		Use.on(feel, body, function(player)
			if live.gone or player == site.owner then
				return
			end
			live.found = live.found or {}
			live.found[player] = os.clock() + 120
			looking[player] = live.id
			showStore(player, live)
			Remotes.notify(site.owner, "Somebody found your " .. def.Name:lower() .. ".")
		end)
	end
	if def.Kind == "Machine" and site.size then
		local round = Use.prompt(body, "Move", def.Name, 0, Enum.KeyCode.T)
		round.Name = "Turn" -- (hidden from everyone but the owner, like picking it up)
		round.MaxActivationDistance = 7
		round.GamepadKeyCode, round.UIOffset = Enum.KeyCode.DPadRight, Vector2.new(0, -92)
		Use.on(round, body, function(player)
			if player == site.owner and not live.gone then
				Remotes.Place:FireClient(player, record.K, live.id) -- (Client.Placement)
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
		local kind = KINDS[record.K]
		if kind and kind.out then
			if (s.In or 0) > 0 then
				Goods.add(into.Items, s.InK or kind.from[#kind.from], s.In, s.InQ)
				if record.K == "CanningBench" then
					Goods.add(into.Items, "EmptyCan", s.In)
				end
			end
			if (s.E or 0) > 0 then
				Goods.add(into.Items, "EmptyDrum", s.E)
			end
			Goods.add(into.Items, kind.out, s.Out or 0, s.OutQ)
		end
		for _, entry in s.Items or {} do
			Goods.add(into.Items, entry.K, entry.N, entry.Q, entry)
		end
		into.Cash += s.Cash or 0
		into.Dirty = (into.Dirty or 0) + (s.Dirty or 0)
	end
end

-- For the police ---------------------------------------------------------------------
local ILLEGAL = { Pods = true, Resin = true, Raw = true, Blend = true, Can = true, JerryCan = true, Drum = true, Seeds = true }
local GEAR = { Pot = true, Planter = true, HydroRack = true, Press = true, BoilerStill = true, ColumnRefinery = true, Cracker = true, MixingDrum = true, CanningBench = true, DrumFiller = true, Filter = true }

function Machines.working(live)
	local s, kind = live.record.S, live.record.K
	if Items[kind] and Items[kind].Grow then
		return s.Seed == true and s.G < Config.GrowSeconds
	end
	local per = KINDS[kind] and KINDS[kind].per
	return per ~= nil and (s.In or 0) >= per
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
		if ILLEGAL[entry.K] or entry.B then -- a bag of cash on the shelf goes too
			any = true
			local count, octane = Goods.take(items, Goods.key(entry), entry.N)
			Goods.add(into.Items, entry.K, count, octane, entry)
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
	letGo(player)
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
		letGo(player)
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
