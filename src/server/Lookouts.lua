--[[
	Lookouts: somebody who watches a corner or a block for you, on a payroll (owner, Dec 19).
	You hire once and that's it: they get paid by themselves every game day until you let them go.

	  * Your own corner: "Put a lookout on payroll" at the post (saved as data.Watch). Wherever you hang
	    your shoes next, one comes by himself. Paid from your pockets, then your bank.
	  * The blocks your crew runs: the Lookouts page in the Crew app (phone act "watch"), all of them at
	    once or one by one (record.Watch = { All, On = { [block] = true }, Off = { [block] = true } }).
	    Paid from the Vault, then this server's Street Fund.

	A lookout calls out who's coming, tells the crew when people from another one walk onto the block,
	and makes the block slower to take. He only has a body while a player is close. Numbers: Config.Lookouts.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Corner = require(script.Parent.Corner)
local Data = require(script.Parent.Data)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Orgs = require(script.Parent.Orgs)
local OrgStore = require(script.Parent.OrgStore)
local People = require(script.Parent.People)
local Remotes = require(script.Parent.Remotes)
local Territory = require(script.Parent.Territory)
local Use = require(script.Parent.Use)
local War = require(script.Parent.War)

local Lookouts = {}

local L = Config.Lookouts
local DAY = Config.DayLengthMinutes * 60
local UNDERBOSS = 6

local posts = {} -- [corner] = { corner, hood, boss = player or nil, org = org or nil, person, coming, seen, backAt }
local payday = {} -- [player or org] = when the next pay is due
local short = {} -- [org] = how many of its blocks went unpaid today
local told = {} -- [org .. block] = when the crew last heard about it

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

-- Who's on the payroll -------------------------------------------------------------------------
local function watches(org, hood)
	local w = org.record.Watch
	if not w then
		return false
	end
	return w.On and w.On[hood] or w.All and not (w.Off and w.Off[hood]) or false
end
local function blocks(org) -- the ones the crew runs here, in order
	local list = {}
	for _, block in Hoods.all() do
		if Territory.owner(block.name) == org then
			table.insert(list, block.name)
		end
	end
	return list
end
local function fromVault(org, amount, count)
	if org.record.Vault + org.pending.vault >= amount then
		local ok = OrgStore.write(org, function(record)
			if record.Vault < amount then
				return false
			end
			record.Vault -= amount
			return true
		end)
		if ok then
			return true
		end
	end
	if org.fund >= amount then
		org.fund -= amount
		table.insert(org.pending.log, { w = "Lookouts", x = ("%d paid, %s from the Street Fund"):format(count, Orgs.money(amount)) })
		return true
	end
	return false
end
-- Pays as many of the crew's lookouts as it can. Returns how many went without.
local function payCrew(org, count)
	for n = count, 1, -1 do
		if fromVault(org, n * L.Day, n) then
			return count - n
		end
	end
	return count
end
local function payOwn(player)
	return Inventory.takeCash(player, L.Day, "Paid your lookout") or Inventory.payBill(player, L.Day, "Paid your lookout")
end

-- The one on the corner ------------------------------------------------------------------------
local function stranger(post, other)
	if post.org then
		local theirs = Orgs.of(other)
		return theirs ~= post.org and not (theirs and War.state(post.org, theirs) == "ally")
	end
	return other ~= post.boss and not Orgs.same(other, post.boss)
end
local function tellCrew(post, other)
	local key = post.org.id .. post.hood
	if os.clock() < (told[key] or 0) then
		return
	end
	told[key] = os.clock() + L.Quiet
	local line = ("Lookout on %s: somebody from %s is here. %s."):format(post.hood, Orgs.name(Orgs.of(other)), Looks.describe(other))
	for _, member in Orgs.here(post.org) do
		local root = rootOf(member)
		if root and Hoods.at(root.Position) ~= post.hood then -- (whoever's standing there can see for themselves)
			Remotes.notify(member, line)
		end
	end
end
local function leave(post, line)
	local person = post.person
	post.person = nil
	if person then
		if post.corner.lookout == person then
			post.corner.lookout = nil
		end
		if person:alive() then
			if line then
				person:say(line)
			end
			person:leave()
		end
	end
end
local function arrive(post)
	post.coming = true
	local corner = post.corner
	local person = People.make(People.hiddenCorner(corner.spot.Position, 50, 160))
	post.coming = nil
	if posts[corner] ~= post then
		person:remove()
		return
	end
	post.person, corner.lookout = person, person
	person.brave = true -- it's his job
	person.onFall = function()
		if post.person ~= person then
			return
		end
		post.person, post.backAt = nil, os.clock() + L.Back
		corner.lookout, corner.watched = nil, nil
		local line = "Your lookout got dropped. " .. corner.address .. ". Somebody else comes in a few minutes."
		for _, player in post.org and Orgs.here(post.org) or { post.boss } do
			Remotes.notify(player, line)
		end
	end
	local at = corner.spot.CFrame * CFrame.new(-9, 0, 2)
	person:go(Vector3.new(at.X, 0.6, at.Z))
	if post.person == person then
		person:say("I got eyes on it.")
	end
end
local function look(post)
	local corner, close = post.corner, false
	local spot = corner.spot.Position
	for _, other in Players:GetPlayers() do
		local root = rootOf(other)
		local far = root and (root.Position - spot).Magnitude or math.huge
		close = close or far < L.Awake
		if root and not other:GetAttribute("Inside") and Use.alive(other) and stranger(post, other) then
			if post.org and Orgs.of(other) and Hoods.at(root.Position) == post.hood then
				tellCrew(post, other)
			end
			local person = post.person
			if person and person:alive() then
				far = (root.Position - person.root.Position).Magnitude
				local tool = other.Character:FindFirstChildOfClass("Tool")
				if far < 85 and tool and tool:GetAttribute("IsGun") then
					Corner.warn(corner, root.Position, "Yo! Somebody strapped")
				elseif far < 60 and not post.seen[other] then
					post.seen[other] = true
					Corner.warn(corner, root.Position, "Ay, somebody coming")
				end
			end
			if far > 120 then
				post.seen[other] = nil
			end
		end
	end
	if close and not post.person and not post.coming then
		task.spawn(arrive, post)
	elseif not close and post.person and not post.coming then -- nobody around to see him: he keeps watching, without a body
		local person = post.person
		post.person, corner.lookout = nil, nil
		person:remove()
	end
end

-- Who should be standing where, right now.
local function wanted()
	local want, count = {}, {} -- [corner] = { org, hood } or { boss }; [who pays] = how many they should be paying
	for _, org in OrgStore.all() do
		if org.record and org.record.Watch and not org.gone and not org.closing and #Orgs.here(org) > 0 then
			local left = short[org] or 0
			local list = blocks(org)
			for i = #list, 1, -1 do
				if watches(org, list[i]) then
					local _, corner = Corner.holder(list[i])
					count[org] = (count[org] or 0) + (corner and 1 or 0)
					if corner and left > 0 then
						left -= 1 -- no money for this one today
					elseif corner then
						want[corner] = { org = org, hood = list[i] }
					end
				end
			end
		end
	end
	for _, corner in Corner.all() do
		local owner = corner.owner
		local data = owner and Data.get(owner)
		if data and data.Watch and not want[corner] then
			want[corner] = { boss = owner, hood = Hoods.at(corner.spot.Position) }
			count[owner] = 1
		end
	end
	return want, count
end
local function step()
	local now = os.clock()
	local want, count = wanted()
	-- payday: once a game day for each payer, and right away for the first one
	for payer, n in count do
		if now >= (payday[payer] or 0) then
			payday[payer] = now + DAY
			if typeof(payer) == "Instance" then
				if not payOwn(payer) then
					Data.get(payer).Watch = nil
					payday[payer] = nil
					Remotes.notify(payer, ("You couldn't pay your lookout, $%d. He's gone."):format(L.Day))
					Corner.redraw(payer)
				end
			else
				local before = short[payer] or 0
				local without = payCrew(payer, n)
				short[payer] = without > 0 and without or nil
				if without > 0 and before == 0 then
					Orgs.news(payer, UNDERBOSS, ("The Vault can't pay %d of your lookouts. Put money in and they're back tomorrow."):format(without))
				end
			end
			return -- (look again with what's left)
		end
	end
	for corner, post in table.clone(posts) do
		local w = want[corner]
		if not w or w.org ~= post.org or w.boss ~= post.boss then
			posts[corner], corner.watched = nil, nil
			leave(post, "That's me. I'm out.")
		end
	end
	for corner, w in want do
		local post = posts[corner]
		if not post then
			post = { corner = corner, hood = w.hood, org = w.org, boss = w.boss, seen = {}, backAt = 0 }
			posts[corner] = post
		end
		if now >= post.backAt then
			corner.watched = true
			look(post)
		end
	end
end

-- Does a crew's lookout watch this block? (Territory: it takes longer to take.)
function Lookouts.on(org, hood)
	for _, post in posts do
		if post.org == org and post.hood == hood and os.clock() >= post.backAt then
			return true
		end
	end
	return false
end

-- Test hook: what's going on.
function Lookouts.state()
	local list = {}
	for corner, post in posts do
		table.insert(list, ("%s %s body=%s back=%d"):format(post.hood, post.org and "crew" or "own", tostring(post.person ~= nil), math.max(post.backAt - os.clock(), 0)))
	end
	for payer, at in payday do
		table.insert(list, ("pay %s in %d short %d"):format(typeof(payer) == "Instance" and payer.Name or payer.record.Name, at - os.clock(), short[payer] or 0))
	end
	return table.concat(list, "\n")
end
-- Test hook: the next payday is now.
function Lookouts.payday()
	for payer in payday do
		payday[payer] = 0
	end
end

-- At the post: once, and he stays on it.
function Lookouts.toggle(player)
	local data = Data.get(player)
	if not data then
		return
	end
	if data.Watch then
		data.Watch = nil
		Remotes.notify(player, "You let your lookout go. Nobody's getting paid.")
	else
		if os.clock() >= (payday[player] or 0) then
			if not payOwn(player) then
				Remotes.notify(player, ("$%d. You're short."):format(L.Day))
				return
			end
			payday[player] = os.clock() + DAY
		end
		data.Watch = true
		Remotes.notify(player, ("He's on his way. $%d a day, paid by itself, on any corner you open."):format(L.Day))
	end
	Corner.redraw(player)
end

local function may(player)
	local org = Orgs.of(player)
	return org and (org.acting == player or Orgs.rankOf(player) >= UNDERBOSS) and org or nil
end

function Lookouts.init()
	Corner.onLookout = Lookouts.toggle
	Territory.watched = Lookouts.on

	table.insert(Orgs.extras, function(player, view)
		local org = Orgs.of(player)
		if not org or not view.name then
			return
		end
		local list, on = {}, 0
		local without = short[org] or 0
		for _, name in blocks(org) do
			local is = watches(org, name)
			on += is and 1 or 0
			table.insert(list, { n = name, on = is or nil })
		end
		view.watch = { list = list, on = on, unpaid = without > 0 and without or nil, all = org.record.Watch and org.record.Watch.All or nil, can = may(player) ~= nil or nil }
	end)
	Orgs.acts.watch = function(player, value) -- "all", "none" or a block
		local org = may(player)
		if not org then
			return "Only the top, or whoever runs things here."
		end
		local known = value == "all" or value == "none"
		for _, block in Hoods.all() do
			known = known or block.name == value
		end
		if not known then
			return
		end
		local ok = OrgStore.write(org, function(record)
			local w = record.Watch or {}
			w.On, w.Off = w.On or {}, w.Off or {}
			if value == "all" then
				w = { All = true, On = {}, Off = {} }
			elseif value == "none" then
				w = { On = {}, Off = {} }
			elseif w.On[value] or w.All and not w.Off[value] then
				w.On[value], w.Off[value] = nil, w.All and true or nil
			else
				w.On[value], w.Off[value] = not w.All and true or nil, nil
			end
			record.Watch = w
			return true
		end)
		if not ok then
			return "Didn't go through. Try again."
		end
		if short[org] then -- somebody's sorting it out: see if there's money now
			short[org], payday[org] = nil, nil
		end
		Orgs.refresh(org)
	end

	Players.PlayerRemoving:Connect(function(player)
		payday[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local ok, err = pcall(step)
			if not ok then
				warn("Lookouts: " .. tostring(err))
			end
		end
	end)
end

return Lookouts
