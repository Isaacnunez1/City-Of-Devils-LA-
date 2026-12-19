--[[
	Jobs: the legit side jobs (DESIGN.md 13b, part 4; data in Shared.Work, places from
	tools/build_jobs.luau). Talk to the boss, you're on the clock: the next spot is marked, you
	hold E there, sometimes carry something to the next one, and every round adds to your pay.
	Clean money, into your bank when the shift ends (done, quit, or you walked off). It's also
	your story: a cop who stops you soon after hears where you work (Police.cover).
	Saved as data.Work = { Job, Last, N }. Player attributes: Job (while on the clock), JobAt
	(the Id of the spot you're headed to; Client.Jobs shows only that spot's prompt).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Work = require(ReplicatedStorage.Shared.Work)
local Data = require(script.Parent.Data)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local People = require(script.Parent.People)
local Police = require(script.Parent.Police)
local Remotes = require(script.Parent.Remotes)
local Shops = require(script.Parent.Shops)
local Use = require(script.Parent.Use)

local Jobs = {}

local rng = Random.new()
local FLAT = Vector3.new(1, 0, 1)
local shifts = {} -- [player] = { name, def, step, left, done, earned, at, home, carry }
local spots = {} -- [job][spot name] = { parts }
local bosses = {} -- [job] = { base = part, person }

local function money(n)
	return "$" .. tostring(math.floor(n))
end

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

local function bossSays(name, line)
	local b = bosses[name]
	if b and b.person and b.person:alive() then
		b.person:say(line)
	elseif name == "Taco" then
		local shop = Shops.all()[Work.Jobs.Taco.Shop]
		if shop and shop.person and shop.person:alive() then
			shop.person:say(line)
		end
	end
end

-- What's in your hands between two steps.
local function carry(player, s, what)
	if s.carry then
		s.carry:Destroy()
		s.carry = nil
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	character:SetAttribute("Act", what and "Carry" or nil)
	if not what then
		return
	end
	local thing
	local art = ServerStorage:FindFirstChild("CityAssets")
	if what == "Crate" and art and art:FindFirstChild("MachineCrate") then
		thing = art.MachineCrate:Clone()
		thing.Size *= 0.62
	else
		thing = Instance.new("Part")
		if what == "Plate" then -- a paper plate, the tacos on it
			thing.Size, thing.Color, thing.Material = Vector3.new(1.3, 0.12, 1.3), Color3.fromRGB(236, 232, 220), Enum.Material.SmoothPlastic
			local food = Instance.new("Part")
			food.Size, food.Color, food.Material = Vector3.new(1, 0.3, 0.9), Color3.fromRGB(150, 96, 52), Enum.Material.Sand
			food.CanCollide, food.CanQuery, food.CanTouch, food.Massless = false, false, false, true
			food.CFrame = thing.CFrame * CFrame.new(0, 0.2, 0)
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1, w.Parent = thing, food, food
			food.Parent = thing
		else -- a box of parts, greasy
			thing.Size, thing.Color, thing.Material = Vector3.new(1.4, 0.9, 1), Color3.fromRGB(70, 66, 60), Enum.Material.Metal
		end
	end
	thing.Name = "JobCarry"
	thing.Anchored, thing.CanCollide, thing.CanQuery, thing.CanTouch, thing.Massless = false, false, false, false, true
	thing.CFrame = root.CFrame * CFrame.new(0, -0.15, -1.6)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = root, thing
	weld.Parent = thing
	thing.Parent = character
	s.carry = thing
end

-- Points them at the next spot.
local function point(player, s)
	local step = s.def.Steps[s.step]
	local list = spots[s.name] and spots[s.name][step.Spot] or {}
	if #list == 0 then
		return false
	end
	s.at = list[rng:NextInteger(1, #list)]
	player:SetAttribute("JobAt", s.at:GetAttribute("Id"))
	Remotes.Waypoint:FireClient(player, s.at.Position, "Work", nil, true)
	if s.step == 1 and s.name == "Taco" and s.done > 0 then
		bossSays(s.name, s.def.Orders[rng:NextInteger(1, #s.def.Orders)])
	end
	return true
end

local function finish(player, how)
	local s = shifts[player]
	if not s then
		return
	end
	shifts[player] = nil
	carry(player, s, nil)
	player:SetAttribute("Job", nil)
	player:SetAttribute("JobAt", nil)
	if player.Parent then
		Remotes.Waypoint:FireClient(player, nil, "Work")
	end
	if s.earned > 0 then
		Inventory.addBank(player, s.earned, ("Pay, %s at %s"):format(s.def.Title, s.def.Place))
		if player.Parent then
			Remotes.notify(player, ("%s, clean, in your account."):format(money(s.earned)))
		end
	end
	local data = Data.get(player)
	if data and s.done > 0 then
		data.Work = data.Work or {}
		data.Work.Job, data.Work.Last, data.Work.N = s.name, os.time(), (data.Work.N or 0) + s.done
	end
	if how == "done" then
		bossSays(s.name, s.def.Lines.Done)
	elseif how == "quit" then
		bossSays(s.name, s.def.Lines.Quit)
	end
end

local function start(player, name)
	if shifts[player] or player:GetAttribute("Jailed") or player:GetAttribute("OnDuty") then
		return
	end
	local def = Work.Jobs[name]
	local first = spots[name] and spots[name][def.Steps[1].Spot]
	if not first or #first == 0 then
		return
	end
	local s = { name = name, def = def, step = 1, left = def.Shift, done = 0, earned = 0, home = first[1].Position }
	shifts[player] = s
	player:SetAttribute("Job", def.Title)
	bossSays(name, def.Lines.Start)
	point(player, s)
end

-- They held E at a spot.
local function stepAt(player, part)
	local s = shifts[player]
	if not s or s.at ~= part then
		return
	end
	local step = s.def.Steps[s.step]
	carry(player, s, step.Carry)
	if s.step < #s.def.Steps then
		s.step += 1
		point(player, s)
		return
	end
	-- a round done
	local pay = s.def.Pay
	if s.def.Tip and rng:NextNumber() < s.def.Tip[1] then
		local tip = rng:NextInteger(s.def.Tip[2], s.def.Tip[3])
		pay += tip
		Remotes.notify(player, ("They left you a %s tip."):format(money(tip)))
	end
	s.earned += pay
	s.done += 1
	s.left -= 1
	s.step = 1
	if s.left <= 0 then
		finish(player, "done")
	else
		point(player, s)
	end
end

-- The boss ------------------------------------------------------------------------------------------
local function talk(player, name, person)
	local def = Work.Jobs[name]
	local s = shifts[player]
	local choices, line
	if s and s.name == name then
		line = def.Lines.Busy or ("%d down. Keep going."):format(s.done)
		choices = { { "quit", "I'm done for today." }, { "leave", "Back to it." } }
	elseif s then
		line = "You already got somewhere to be."
		choices = { { "leave", "Yeah." } }
	else
		line = def.Lines.Hello
		choices = { { "work", "Got any work?" }, { "leave", "Just looking." } }
	end
	Dialog.open(player, person.root, def.Boss, line, choices, function(key)
		if key == "work" then
			start(player, name)
		elseif key == "quit" then
			finish(player, "quit")
		end
	end)
end

-- A boss who's already somebody in the world (Lalo, Server.Mechanic) does his own talking: he puts
-- the job's choices in with his, and gives us their answers.
function Jobs.host(name, person)
	bosses[name] = { base = person.root, person = person, hosted = true }
end
function Jobs.offer(name, player)
	local s = shifts[player]
	if s and s.name == name then
		return { "quit", "I'm done for today" }
	end
	return not s and { "work", "Got any work?" } or nil
end
function Jobs.answer(name, player, key)
	if key == "work" then
		start(player, name)
	elseif key == "quit" then
		finish(player, "quit")
	end
end

local function bodies()
	for name, b in bosses do
		if b.hosted then
			continue
		end
		local near = false
		for _, player in Players:GetPlayers() do
			local root = rootOf(player)
			near = near or root ~= nil and ((root.Position - b.base.Position) * FLAT).Magnitude < 140
		end
		if near and not (b.person and b.person:alive() and b.person.model.Parent) then
			local def = Work.Jobs[name]
			local ok, person = pcall(People.make, b.base.Position + Vector3.new(0, 3, 0), def.Seed, def.Her and "her" or "him")
			if ok and person then
				b.person = person
				person.brave = true
				person.model:SetAttribute("Act", "Arms")
				task.delay(1, function()
					if b.person == person then
						person:face(b.base.Position + b.base.CFrame.LookVector * 10)
					end
				end)
				local prompt = Use.first(Use.prompt(person.root, "Talk", def.Boss))
				prompt.MaxActivationDistance = 7
				Use.on(prompt, person.root, function(player)
					if b.person == person then
						person:face(rootOf(player).Position)
						talk(player, name, person)
					end
				end)
			end
		elseif not near and b.person then
			if b.person.model.Parent then
				b.person.model:Destroy()
			end
			b.person = nil
		end
	end
end

-- The Taco Spot's owner hires through the shop's own talk (Shops.extra).
local function offer(shop, player)
	if shop.name ~= Work.Jobs.Taco.Shop then
		return nil
	end
	local s = shifts[player]
	if s and s.name == "Taco" then
		return ("%d plates out. Keep them coming."):format(s.done), { { "jobquit", "I'm done for today." } }
	elseif not s then
		return nil, { { "job", "Need a cook?" } }
	end
	return nil
end

local function answer(shop, player, key)
	if shop.name ~= Work.Jobs.Taco.Shop then
		return
	end
	if key == "job" then
		if shop.person and shop.person:alive() then
			shop.person:say(Work.Jobs.Taco.Lines.Hello)
		end
		task.delay(1.5, start, player, "Taco")
	elseif key == "jobquit" then
		finish(player, "quit")
	end
end

-- Something to tell the cops: where you work, if you've been there lately.
function Jobs.cover(player)
	local s = shifts[player]
	if s then
		return s.def
	end
	local data = Data.get(player)
	local w = data and data.Work
	if w and w.Last and os.time() - w.Last < Work.Recent and Work.Jobs[w.Job] then
		return Work.Jobs[w.Job]
	end
	return nil
end

function Jobs.cleanup(player)
	finish(player, "left")
end

function Jobs.state(player) -- for testing
	local s = shifts[player]
	return s and { job = s.name, step = s.step, done = s.done, earned = s.earned, at = s.at and s.at:GetAttribute("Id") } or nil
end

function Jobs.step(player) -- for testing: as if they held E at the spot they're headed to
	local s = shifts[player]
	if s and s.at then
		stepAt(player, s.at)
	end
end

function Jobs.start(player, name) -- for testing
	start(player, name)
end

local function addSpot(part)
	local job, name = part:GetAttribute("Job"), part:GetAttribute("Spot")
	local def = Work.Jobs[job]
	if not def then
		return
	end
	spots[job] = spots[job] or {}
	spots[job][name] = spots[job][name] or {}
	table.insert(spots[job][name], part)
	local verb, hold = "Work", 0.5
	for _, step in def.Steps do
		if step.Spot == name then
			verb, hold = step.Verb, step.Hold
		end
	end
	local prompt = Use.prompt(part, verb, "", hold, Enum.KeyCode.E)
	prompt.Name = "JobStep"
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("Spot", part:GetAttribute("Id"))
	CollectionService:AddTag(prompt, "JobStep") -- Client.Jobs shows it only to whoever's headed there
	Use.on(prompt, part, function(player)
		stepAt(player, part)
	end)
end

function Jobs.init()
	for _, part in CollectionService:GetTagged("JobSpot") do
		addSpot(part)
	end
	for _, part in CollectionService:GetTagged("JobBoss") do
		local job = part:GetAttribute("Job")
		bosses[job] = bosses[job] or { base = part }
	end
	Shops.extra(offer, answer)
	Police.cover = function(player)
		local def = Jobs.cover(player)
		return def and ("I work %s at %s."):format(def.Title == "cook" and "the grill" or "as a " .. def.Title, def.Place) or nil
	end
	task.spawn(function()
		while true do
			task.wait(1)
			pcall(bodies)
			for player, s in shifts do
				local root = rootOf(player)
				if not player.Parent or not root or ((root.Position - s.home) * FLAT).Magnitude > Work.Far then
					if player.Parent then
						Remotes.notify(player, "You walked off the job.")
					end
					finish(player, "left")
				end
			end
		end
	end)
end

return Jobs
