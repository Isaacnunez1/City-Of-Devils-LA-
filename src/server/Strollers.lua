--[[
	Strollers: people out on the sidewalks of the districts outside The Flats (Hoods.DISTRICTS, the port).
	Each is somebody (Residents.visitor, Lives.Districts): a name, a voice, things to say about where they
	live. You can talk to them, they react to you, and they remember you until you leave the city. They walk
	corner to corner, stop on their phone or to talk to each other, go into the shops on their streets, and
	run from gunfire like everybody else (People.danger). They only have bodies while a player is in or
	near the district, so an empty barrio costs nothing.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Lives = require(script.Parent.Lives)
local Looks = require(script.Parent.Looks)
local People = require(script.Parent.People)
local Residents = require(script.Parent.Residents)

local Strollers = {}

local HOW_MANY = 12 -- bodies in a district while somebody's there
local NEAR = 200 -- how far past a district's edge a player still brings it to life
local CORNER = 46.5 -- from the middle of a block to its sidewalk corners
local FLAT = Vector3.new(1, 0, 1)
local rng = Random.new()

local districts = {} -- { name, box, corners, walking = { person, ... }, who, many }

-- Places that aren't blocks you take, with their own people walking fixed spots. who = a Looks kind
-- (every body is one of a few made at the start), many = how many at once.
Strollers.PLACES = {
	{
		name = "Port Diablo", who = "Dock", many = 9, box = { -1352, -1114, -372, 420 },
		corners = { -- Terminal 4: the apron under the ship cranes, the truck lot, the office and the workshop
			Vector3.new(-1305, 0.5, -320), Vector3.new(-1305, 0.5, -240), Vector3.new(-1305, 0.5, -175), Vector3.new(-1305, 0.5, -110),
			Vector3.new(-1305, 0.5, -40), Vector3.new(-1305, 0.5, 30), Vector3.new(-1305, 0.5, 100),
			Vector3.new(-1240, 0.5, 232), Vector3.new(-1180, 0.5, 232), Vector3.new(-1150, 0.5, 196),
			Vector3.new(-1200, 0.5, 340), Vector3.new(-1170, 0.5, 340), Vector3.new(-1262, 0.5, 340), Vector3.new(-1196, 0.5, 286),
		},
	},
}
local templates = {} -- [who] = { model, ... }
local function bodyFor(who)
	if not templates[who] then
		templates[who] = {}
		for k = 1, 4 do
			local ok, model = pcall(Looks.npc, who, k * 7919)
			if ok and model then
				table.insert(templates[who], model)
			end
		end
	end
	local list = templates[who]
	return #list > 0 and list[rng:NextInteger(1, #list)] or nil
end

-- Somewhere a person can stand: on a block's slab (a model named "Block"), with nothing solid in the way.
-- Freeways cut some blocks short (the Industrial Belt), so a corner may have to move in toward the middle.
local slabs
local function standable(p)
	if not slabs then
		slabs = RaycastParams.new()
		slabs.FilterType = Enum.RaycastFilterType.Include
		local list = {}
		for _, m in workspace:GetDescendants() do
			if m:IsA("Model") and m.Name == "Block" then
				table.insert(list, m)
			end
		end
		slabs.FilterDescendantsInstances = list
	end
	local hit = workspace:Raycast(p + Vector3.new(0, 20, 0), Vector3.new(0, -40, 0), slabs)
	if not hit or hit.Position.Y > 1.5 then
		return false
	end
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(hit.Position + Vector3.new(0, 3.4, 0)), Vector3.new(3, 5, 3)) do
		local body = part:FindFirstAncestorOfClass("Model")
		if part.CanCollide and not (body and body:FindFirstChildOfClass("Humanoid")) then
			return false
		end
	end
	return true
end

local function cornersOf(name)
	local list = {}
	for _, block in Hoods.all() do
		if block.district == name then
			local middle = Vector3.new(block.middle.X, 0.6, block.middle.Y)
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local corner = Vector3.new(block.middle.X + sx * CORNER, 0.6, block.middle.Y + sz * CORNER)
					for step = 0, 10 do
						local tries = { corner + (middle - corner).Unit * step * 4 }
						if step > 0 then
							table.insert(tries, corner - Vector3.xAxis * sx * step * 4)
							table.insert(tries, corner - Vector3.zAxis * sz * step * 4)
						end
						local found
						for _, try in tries do
							if standable(try) then
								found = try
								break
							end
						end
						if found then
							table.insert(list, found)
							break
						end
					end
				end
			end
		end
	end
	return list
end

local function nearby(d)
	local b = d.box
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local p = root and root.Position
		if p and p.X > b[1] - NEAR and p.X < b[2] + NEAR and p.Z > b[3] - NEAR and p.Z < b[4] + NEAR then
			return true
		end
	end
	return false
end

local function onward(d, from) -- a corner a short walk away
	local choices = {}
	for _, corner in d.corners do
		local away = ((corner - from) * FLAT).Magnitude
		if away > 30 and away < 160 then
			table.insert(choices, corner)
		end
	end
	local corner = #choices > 0 and choices[rng:NextInteger(1, #choices)] or d.corners[rng:NextInteger(1, #d.corners)]
	return corner + Vector3.new(rng:NextNumber(-2.5, 2.5), 0, rng:NextNumber(-2.5, 2.5))
end

-- Standing around for a bit: on their phone, arms crossed, or talking to whoever's next to them.
local STAND = { "Phone", "Phone", "Arms", "Watch" }
local function stand(d, person, seconds)
	local act = rng:NextNumber() < 0.75 and STAND[rng:NextInteger(1, #STAND)] or nil
	person.idle = true
	person.model:SetAttribute("Act", act)
	local ends = os.clock() + seconds
	while person:alive() and not person.leaving and (os.clock() < ends or person.held) do
		if person.life and not person.held then
			for _, other in d.walking do
				if other ~= person and other.life and other:alive() and (other.root.Position - person.root.Position).Magnitude < 8 and (other.idle or rng:NextNumber() < 0.3) and Residents.small(person.life, other.life) then
					person.model:SetAttribute("Act", nil)
					other.pause = os.clock() + 7 -- the other one stops for it
					ends = math.max(ends, os.clock() + 7)
					break
				end
			end
		end
		task.wait(0.5)
	end
	person.idle = nil
	if person:alive() then
		person.model:SetAttribute("Act", nil)
	end
end

local function live(d, person)
	person.corners = d.corners -- where they run to (Person:flee)
	while person:alive() and not person.leaving do
		if person.held or (person.pause or 0) > os.clock() then -- somebody's talking to them
			task.wait(0.4)
			continue
		end
		if rng:NextNumber() < 0.22 then -- a stop at one of the shops on their streets
			local inside, counter = People.places(person.root.Position)
			if inside and ((inside - person.root.Position) * FLAT).Magnitude < 260 then
				if person:go(inside) and not person.leaving then
					person:face(counter)
					stand(d, person, rng:NextNumber(10, 26))
				end
			end
		end
		if person.leaving or not person:alive() then
			break
		end
		if person:go(onward(d, person.root.Position)) and rng:NextNumber() < 0.6 then
			stand(d, person, rng:NextNumber(5, 18))
		else
			task.wait(0.5)
		end
	end
end

-- Somebody from here who isn't out already, or nil.
local function somebody(d)
	local free = {}
	for _, life in d.lives do
		if not life.body and os.clock() > life.away then
			table.insert(free, life)
		end
	end
	return free[rng:NextInteger(1, math.max(#free, 1))]
end

local function tick(d)
	for i = #d.walking, 1, -1 do
		if not d.walking[i]:alive() then
			table.remove(d.walking, i)
		end
	end
	if not nearby(d) then
		for _, person in d.walking do
			person:remove()
		end
		table.clear(d.walking)
		return
	end
	if #d.walking < (d.many or HOW_MANY) and #d.corners > 0 then
		-- somewhere nobody's looking, so they don't pop out of the air
		local at = People.hiddenCorner(d.corners[rng:NextInteger(1, #d.corners)], 0, 400, d.corners)
		local life = somebody(d)
		if life and not d.who and not life.template then -- made once, so they always look the same
			local ok, model = pcall(Looks.npc, nil, life.seed, false, life.looks)
			life.template = ok and model or nil
		end
		local person = People.make(at + Vector3.new(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)), d.who and bodyFor(d.who) or life and life.template)
		if life then
			person.pace = life.pace
			Residents.arrive(life, person)
		end
		table.insert(d.walking, person)
		task.spawn(live, d, person)
	end
end

function Strollers.cornersOf(name) -- a district's sidewalk corners (Server.Events)
	for _, d in districts do
		if d.name == name then
			return d.corners
		end
	end
	return nil
end

function Strollers.count(name) -- for tests
	for _, d in districts do
		if d.name == name then
			return #d.walking
		end
	end
	return 0
end

local function livesOf(name, men) -- men = their bodies are all the same kind of man (a Looks kind)
	local list = {}
	local d = Lives.Districts[name]
	for n = 1, d and #d.him + (men and 0 or #d.her) or 0 do
		table.insert(list, Residents.visitor(name, n))
	end
	return list
end

function Strollers.init()
	for _, district in Hoods.DISTRICTS do
		local b = district.Box
		-- a district whose streets curve gives its own spots (Cresta Heights)
		table.insert(districts, { name = district.Name, box = b, corners = district.Corners or cornersOf(district.Name), walking = {}, who = district.Who, many = district.Many, lives = livesOf(district.Name, district.Who) })
	end
	for _, place in Strollers.PLACES do
		table.insert(districts, { name = place.name, box = place.box, corners = place.corners, walking = {}, who = place.who, many = place.many, lives = livesOf(place.name, place.who) })
	end
	task.spawn(function() -- what they do about the players around them
		while true do
			task.wait(0.5)
			for _, d in districts do
				for _, person in d.walking do
					if person.life and person:alive() and not person.leaving then
						local ok, err = pcall(Residents.notice, person.life, person)
						if not ok then
							warn("Strollers:", err)
						end
					end
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1.5)
			for _, d in districts do
				local ok, err = pcall(tick, d)
				if not ok then
					warn("Strollers:", err)
				end
			end
		end
	end)
end

return Strollers
