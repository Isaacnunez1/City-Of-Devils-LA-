--[[
	Crossing: the people at the border checkpoint (the owner, Dec 17: "it's way too empty and
	isolated, add more npc's and movement around the border area"). Vendors walk up and down
	the line of cars between the lanes, and people cross on foot along the walkway inside the
	east fence. They only have bodies while a player is close; the cars are Client.Crossing.
]]

local Players = game:GetService("Players")

local People = require(script.Parent.People)

local Crossing = {}

local CENTER = Vector3.new(910, 0, 640)
local NEAR = 330 -- a player this close and they're out there
local DECK = 0.9 -- the checkpoint road
local WALK = { x = 959, y = 1.2, north = 519, south = 812 } -- the walkway outside the east fence (L.WALK in tools/build_linea.luau): north = the crossing's door
local VENDORS, WALKERS = 3, 7
local CALLS = {
	"¡Churros, churros calientes!", "¡Agua fría, agua fría!", "Water, cold water, one dollar!", "¡Elotes, elotes!",
	"Chargers, phone chargers, five dollars!", "¡Chicles, mazapanes, cacahuates!", "¡Rosarios para el viaje!",
	"Long line today, compa. Get a churro.", "¡Paletas, paletas de hielo!", "Sunglasses, hats, five dollars!",
}

local rng = Random.new()
local vendors, walkers = {}, {}
local active = false

local function near()
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and (root.Position * Vector3.new(1, 0, 1) - CENTER).Magnitude < NEAR then
			return true
		end
	end
	return false
end

local function tray(person) -- what they carry: a cooler or a tray of things on a strap
	local model, root = person.model, person.root
	local box = Instance.new("Part")
	box.Name = "Tray"
	box.Size = rng:NextNumber() < 0.5 and Vector3.new(2.2, 1.4, 1.4) or Vector3.new(2.6, 0.5, 1.8)
	box.Color = ({ Color3.fromRGB(196, 58, 46), Color3.fromRGB(226, 220, 204), Color3.fromRGB(60, 96, 150), Color3.fromRGB(150, 116, 76) })[rng:NextInteger(1, 4)]
	box.Material = box.Size.Y > 1 and Enum.Material.SmoothPlastic or Enum.Material.Wood
	box.CanCollide, box.CanQuery, box.CanTouch, box.Massless = false, false, false, true
	box.CFrame = root.CFrame * CFrame.new(0, -0.6, -1.5)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = root, box, box
	box.Parent = model
	model:SetAttribute("Act", "Carry")
end

local function vendor(slot)
	local z = rng:NextNumber(600, 790)
	local ok, person = pcall(People.make, Vector3.new(910, DECK + 0.1, z), rng:NextInteger(1000, 90000), rng:NextNumber() < 0.4 and "her" or "him")
	if not ok or not person then
		return
	end
	tray(person)
	person.pace = 5
	vendors[slot] = person
	task.spawn(function()
		while active and vendors[slot] == person and person:alive() do
			local goal = Vector3.new(910 + rng:NextNumber(-0.6, 0.6), DECK, rng:NextNumber(565, 795))
			person:go(goal, 4 + rng:NextNumber(0, 2))
			if not (active and person:alive()) then
				break
			end
			person:face(Vector3.new(rng:NextNumber() < 0.5 and 902.5 or 917.5, DECK, person.root.Position.Z))
			if rng:NextNumber() < 0.45 then
				person:say(CALLS[rng:NextInteger(1, #CALLS)])
			end
			task.wait(rng:NextNumber(3, 9))
		end
	end)
end

local function walker(slot, first)
	local north = rng:NextNumber() < 0.8 -- most of them are coming in
	local from = first and rng:NextNumber(WALK.north + 20, WALK.south - 20) or (north and WALK.south or WALK.north)
	local to = north and WALK.north or WALK.south -- in at the door, where they fade
	local x = WALK.x + rng:NextNumber(-3, 3)
	local ok, person = pcall(People.make, Vector3.new(x, WALK.y, from), rng:NextInteger(1000, 90000), rng:NextNumber() < 0.5 and "her" or "him")
	if not ok or not person then
		return
	end
	walkers[slot] = person
	if rng:NextNumber() < 0.35 then
		person.model:SetAttribute("Act", rng:NextNumber() < 0.5 and "Phone" or "Carry")
	end
	task.spawn(function()
		local done = person:go(Vector3.new(x, WALK.y, to), rng:NextNumber(5, 7.5))
		if walkers[slot] ~= person then
			return
		end
		if done and person:alive() then
			person:fade()
			task.wait(0.8)
		end
		person:remove()
		walkers[slot] = nil
		task.wait(rng:NextNumber(2, 9))
		if active then
			walker(slot)
		end
	end)
end

local function start()
	active = true
	for i = 1, VENDORS do
		vendor(i)
	end
	for i = 1, WALKERS do
		walker(i, true)
	end
end

local function stop()
	active = false
	for _, list in { vendors, walkers } do
		for slot, person in list do
			list[slot] = nil
			pcall(person.remove, person)
		end
	end
end

function Crossing.init()
	task.spawn(function()
		while true do
			task.wait(2)
			local want = near()
			if want and not active then
				start()
			elseif not want and active then
				stop()
			end
		end
	end)
end

return Crossing
