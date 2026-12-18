--[[
	Events: city-wide happenings that last a few minutes (data and lines: Shared.Events).
	They run as Happenings (Happenings.add), so they're picked at random with the street ones and
	ForceEvent works for them in Studio.
	  * Crackdown: one district (where somebody is). Workspace attribute Crackdown = its name.
	    Police.sweep puts extra city cops on its corners (Strollers.cornersOf / People.corners), and
	    Wanted.boost makes crimes there count for E.Crackdown.Heat times the heat. The radio says it,
	    and anybody in the district gets a heads-up.
	  * Shipment: workspace attribute Shipment = true. Dock.boost raises what Ozzie pays for drums,
	    he texts anybody who has his number, and a pallet of crates (item Crate, sold to Nando) sits on
	    the Terminal 4 quay. Taking one is theft.
	Test hooks: Events.state().
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local E = require(ReplicatedStorage.Shared.Events)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Dock = require(script.Parent.Dock)
local Happenings = require(script.Parent.Happenings)
local Inventory = require(script.Parent.Inventory)
local Moderation = require(script.Parent.Moderation)
local People = require(script.Parent.People)
local Phone = require(script.Parent.Phone)
local Police = require(script.Parent.Police)
local Protection = require(script.Parent.Protection)
local Radio = require(script.Parent.Radio)
local Remotes = require(script.Parent.Remotes)
local Strollers = require(script.Parent.Strollers)
local Use = require(script.Parent.Use)
local Wanted = require(script.Parent.Wanted)

local Events = {}

local V3 = Vector3.new
local rng = Random.new()
local sweep -- { district, units, ends } while there's a crackdown
local ship -- { pallet, left, ends } while a ship's in

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function money(n)
	return "$" .. tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

-- Crackdown ---------------------------------------------------------------------------------------
local function cornersIn(district)
	if district == "The Flats" then
		return People.corners
	end
	return Strollers.cornersOf(district)
end

local function crackdown()
	local out = {}
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and not player:GetAttribute("Jailed") then
			table.insert(out, root.Position)
		end
	end
	if #out == 0 then
		return false
	end
	local district = Hoods.district(pick(out))
	local corners = cornersIn(district)
	if not corners or #corners == 0 then
		return false
	end
	local def = E.Crackdown
	sweep = { district = district, units = {}, ends = os.clock() + rng:NextNumber(def.Seconds[1], def.Seconds[2]) }
	workspace:SetAttribute("Crackdown", district)
	Radio.news(pick(def.Start):format(district))
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and Hoods.district(root.Position) == district then
			Remotes.notify(player, def.Heard:format(district))
		end
	end
	Moderation.log("Events", "Crackdown in " .. district)
	while os.clock() < sweep.ends do
		-- keep the extra officers out there (one can get shot, or called off to a chase)
		for i = #sweep.units, 1, -1 do
			local unit = sweep.units[i]
			if not unit.person:alive() or unit.person.model.Parent == nil then
				table.remove(sweep.units, i)
			end
		end
		if #sweep.units < def.Cops then
			local posts = {}
			for _ = 1, 6 do
				table.insert(posts, corners[rng:NextInteger(1, #corners)])
			end
			local start = People.hiddenCorner(posts[1], 40, 220, corners)
			local unit = Police.sweep(start + V3(0, 3, 0), posts)
			if unit then
				table.insert(sweep.units, unit)
			end
		end
		task.wait(5)
	end
	for _, unit in sweep.units do
		if unit.person:alive() and not unit.target then
			unit.beat = nil -- Police walks them off
		end
	end
	workspace:SetAttribute("Crackdown", nil)
	Radio.news(pick(def.End):format(district))
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and Hoods.district(root.Position) == district then
			Remotes.notify(player, def.Gone:format(district))
		end
	end
	sweep = nil
	return true
end

-- Shipment ----------------------------------------------------------------------------------------
local function part(parent, size, cf, color, material)
	local p = Instance.new("Part")
	p.Anchored, p.Size, p.CFrame, p.Color, p.Material = true, size, cf, color, material or Enum.Material.WoodPlanks
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function buildPallet()
	local def = E.Shipment
	local model = Instance.new("Model")
	model.Name = "ShipmentPallet"
	local base = CFrame.new(def.Pallet) * CFrame.Angles(0, math.rad(rng:NextNumber(-8, 8)), 0)
	local wood = Color3.fromRGB(122, 98, 66)
	local deck = part(model, V3(8.4, 0.35, 6.2), base * CFrame.new(0, 0.62, 0), wood)
	for _, x in { -3.6, 0, 3.6 } do
		part(model, V3(0.9, 0.45, 6.2), base * CFrame.new(x, 0.22, 0), wood:Lerp(Color3.new(0, 0, 0), 0.2))
	end
	local crates = {}
	local slots = { { -2.1, 0, -1.4 }, { 2.1, 0, -1.4 }, { -2.1, 0, 1.4 }, { 2.1, 0, 1.4 }, { -2.1, 1, 0 }, { 2.1, 1, 0 } }
	for i = 1, math.min(def.Crates, #slots) do
		local s = slots[i]
		local tint = Color3.fromRGB(143, 113, 75):Lerp(Color3.fromRGB(110, 92, 70), rng:NextNumber())
		local crate = part(model, V3(3.3, 2.4, 2.4), base * CFrame.new(s[1], 2.0 + s[2] * 2.4, s[3]) * CFrame.Angles(0, math.rad(rng:NextNumber(-4, 4)), 0), tint)
		crate.Name = "Crate"
		table.insert(crates, crate)
	end
	local tag = part(model, V3(1.6, 0.9, 0.05), base * CFrame.new(0, 1.6, -2.62), Color3.fromRGB(214, 206, 180), Enum.Material.Plastic) -- the manifest, stapled on
	tag.Name = "Manifest"
	model.PrimaryPart = deck
	model.Parent = workspace
	return model, crates
end

local function takeCrate(player)
	if not ship or #ship.crates == 0 or player:GetAttribute("Jailed") or player:GetAttribute("Downed") then
		return
	elseif Inventory.addGoods(player, "Crate", 1) < 1 then
		Remotes.notify(player, E.Shipment.Full)
		return
	end
	local crate = table.remove(ship.crates)
	crate:Destroy()
	Remotes.notify(player, E.Shipment.Took)
	Protection.crime(player, "stole off the dock", "Theft")
	Moderation.log("Events", "Took a crate off the shipment", player)
	if #ship.crates == 0 and ship.prompt then
		ship.prompt.Enabled = false
	end
end

local function shipment()
	local def = E.Shipment
	if ship then
		return false
	end
	local model, crates = buildPallet()
	ship = { model = model, crates = crates, ends = os.clock() + rng:NextNumber(def.Seconds[1], def.Seconds[2]) }
	local prompt = Use.prompt(model.PrimaryPart, "Take a crate", "Shipment", def.Take)
	prompt.MaxActivationDistance = 7
	ship.prompt = prompt
	Use.on(prompt, model.PrimaryPart, takeCrate)
	workspace:SetAttribute("Shipment", true)
	Dock.boost = def.Pay
	Radio.news(pick(def.Start))
	Remotes.WorldSound:FireAllClients("TruckHorn", def.Pallet + V3(-60, 30, 0))
	for _, player in Players:GetPlayers() do
		if Phone.has(player, "Ozzie") then
			Phone.text(player, "Ozzie", def.Ozzie:format(money(Dock.worth(90) * def.Pay)))
		end
	end
	Moderation.log("Events", "Ship in at Terminal 4")
	while os.clock() < ship.ends do
		task.wait(2)
	end
	Dock.boost = 1
	workspace:SetAttribute("Shipment", nil)
	Radio.news(def.End)
	for _, player in Players:GetPlayers() do
		if Phone.has(player, "Ozzie") then
			Phone.text(player, "Ozzie", def.OzzieEnd)
		end
	end
	model:Destroy()
	ship = nil
	return true
end

function Events.state()
	return ("sweep %s (%d cops, %.0fs left) | ship %s (%d crates, %.0fs left) | dock x%.2f"):format(
		sweep and sweep.district or "-", sweep and #sweep.units or 0, sweep and sweep.ends - os.clock() or 0,
		ship and "in" or "-", ship and #ship.crates or 0, ship and ship.ends - os.clock() or 0, Dock.boost or 1)
end

function Events.stop() -- for tests: both end at the next check
	if sweep then
		sweep.ends = 0
	end
	if ship then
		ship.ends = 0
	end
end

function Events.init()
	Wanted.boost = function(player)
		local root = sweep and rootOf(player)
		return root and Hoods.district(root.Position) == sweep.district and E.Crackdown.Heat or 1
	end
	Happenings.add("Crackdown", { Odds = E.Crackdown.Odds, Run = crackdown })
	Happenings.add("Shipment", { Odds = E.Shipment.Odds, Hours = E.Shipment.Hours, Run = shipment })
end

return Events
