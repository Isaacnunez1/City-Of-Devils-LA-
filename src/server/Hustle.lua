--[[
	Hustle: what people inside sell and make (County.Hustle).
	  Ink     Smiley tattoos a forearm for soups. It stays on you outside (data.Closet.Me.Ink,
	          drawn by Looks.ink).
	  Cuts    Junebug cuts your hair for soups (closet.Wear.Hair, like the barber outside).
	  Blade   a Toothbrush ground down on your cell floor becomes a Shank (Stores.uses.Shank).
	          A guard who sees you doing it takes it and adds time.
	  Stash   the loose block in your cell's back wall (parts StashBlock, attribute Cell), a
	          Machines.trunk saved as data.Jail.Stash. What's in it comes out with you.
	  Shake   at the start of a count, sometimes, the COs toss one cell with a player in it:
	          what they find goes, and a blade adds time (Jail.onPhase).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local County = require(ReplicatedStorage.Shared.County)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Items = require(ReplicatedStorage.Shared.Items)
local Selves = require(ReplicatedStorage.Shared.Selves)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Jail = require(script.Parent.Jail)
local Looks = require(script.Parent.Looks)
local Machines = require(script.Parent.Machines)
local Moderation = require(script.Parent.Moderation)
local Remotes = require(script.Parent.Remotes)
local Stores = require(script.Parent.Stores)
local Use = require(script.Parent.Use)

local H = County.Hustle

local Hustle = {}

local rng = Random.new()
local busy = {} -- [player] = true while something's being done to them or by them
local stashes = {} -- [player] = { live, jail }

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function pay(player, kind, count)
	return Goods.count(Inventory.goods(player), kind) >= count
end

-- Somebody working on you: they hold still, talk, and you have to stay put. True if it got done.
local function sitting(player, one, seconds, lines)
	local jail = Jail.inside(player)
	one.until_ = os.clock() + seconds + 4
	one.person:hold(true)
	busy[player] = true
	local root = rootOf(player)
	if root then
		one.person:face(root.Position)
	end
	local done = os.clock() + seconds
	local nextLine = os.clock() + 1
	while os.clock() < done do
		task.wait(0.25)
		if Jail.inside(player) ~= jail or not Use.near(player, one.person.root, 9) or not one.person:alive() then
			busy[player] = nil
			return false
		end
		if os.clock() > nextLine then
			one.person:say(pick(lines))
			Remotes.WorldSound:FireAllClients("Rummage", one.person.root.Position)
			nextLine = os.clock() + 3.5
		end
	end
	busy[player] = nil
	return true
end

-- Ink -------------------------------------------------------------------------------------------
local function tattoo(player, one, say)
	local I = H.Ink
	local me = Looks.me(player)
	me.Ink = me.Ink or {}
	if me.Ink.L and me.Ink.R then
		say(I.Full)
		return
	end
	local designs = {}
	for _, key in Selves.InkOrder do
		table.insert(designs, { "d|" .. key, Selves.Ink[key].Name })
	end
	Dialog.open(player, one.person.root, one.who.Name, I.Pick, designs, function(key)
		local design = type(key) == "string" and Selves.Ink[key:sub(3)] and key:sub(3)
		if not design or not Jail.inside(player) then
			return
		end
		local arms = {}
		for _, side in { "L", "R" } do
			if not me.Ink[side] then
				table.insert(arms, { side, I.Arms[side] })
			end
		end
		table.insert(arms, { "leave", "Never mind" })
		Dialog.open(player, one.person.root, one.who.Name, I.Where, arms, function(side)
			if (side ~= "L" and side ~= "R") or me.Ink[side] or busy[player] or not Jail.inside(player) then
				return
			end
			if not pay(player, I.Pay, I.Price) then
				say(I.Broke)
				return
			end
			Inventory.takeGoods(player, I.Pay, I.Price)
			if not sitting(player, one, I.Seconds, I.Work) then
				Inventory.addGoods(player, I.Pay, I.Price)
				say("Come back when you can sit still.")
				return
			end
			me.Ink[side] = design
			if player.Character then
				Looks.ink(player.Character, me.Ink)
			end
			say(pick(I.Done))
			Remotes.notify(player, I.Got:format(Selves.Ink[design].Name, I.Arms[side]:lower()))
		end)
	end)
end

Jail.hustle.Smiley = function(player, one, say, rest)
	Dialog.open(player, one.person.root, one.who.Name, H.Ink.Offer, {
		{ "ink", "Get a tattoo (" .. H.Ink.Price .. " soups)" }, { "talk", "Something else" }, { "leave", "Not today" },
	}, function(key)
		if key == "ink" then
			tattoo(player, one, say)
		elseif key == "talk" then
			rest()
		end
	end)
end

-- Haircuts --------------------------------------------------------------------------------------
local function haircut(player, one, say)
	local C = H.Cut
	local styles = {}
	for _, id in C.Hair do
		table.insert(styles, { "h|" .. id, (require(ReplicatedStorage.Shared.Threads).Items[id] or { Name = id }).Name })
	end
	Dialog.open(player, one.person.root, one.who.Name, C.Pick, styles, function(key)
		local style = type(key) == "string" and key:sub(3)
		if not style or not table.find(C.Hair, style) or busy[player] or not Jail.inside(player) then
			return
		end
		local closet = Looks.closet(player)
		if closet.Wear.Hair == style then
			say(C.Same)
			return
		end
		if not pay(player, C.Pay, C.Price) then
			say(C.Broke)
			return
		end
		Inventory.takeGoods(player, C.Pay, C.Price)
		if not sitting(player, one, C.Seconds, C.Work) then
			Inventory.addGoods(player, C.Pay, C.Price)
			say("Half a haircut's worse than none. Come back.")
			return
		end
		local me = Looks.me(player)
		me.CutAt = me.CutAt or os.time()
		closet.Wear.Hair = style
		Stores.sendCloset(player)
		task.spawn(Looks.change, player)
		say(pick(C.Done))
	end)
end

Jail.hustle.Junebug = function(player, one, say, rest)
	Dialog.open(player, one.person.root, one.who.Name, H.Cut.Offer, {
		{ "cut", "Get a cut (" .. H.Cut.Price .. " soups)" }, { "talk", "Something else" }, { "leave", "I'm good" },
	}, function(key)
		if key == "cut" then
			haircut(player, one, say)
		elseif key == "talk" then
			rest()
		end
	end)
end

-- The blade -------------------------------------------------------------------------------------
local function inCell(player)
	local index = Jail.cellOf(player)
	local bunk = index and Jail.cellAt(index)
	local root = rootOf(player)
	if not bunk or not root then
		return false
	end
	local flat = Vector3.new(root.Position.X - bunk.X, 0, root.Position.Z - bunk.Z)
	return flat.Magnitude < H.Blade.Cell and math.abs(root.Position.Y - bunk.Y) < 8
end

local function sharpen(player)
	local B = H.Blade
	local jail = Jail.inside(player)
	if not jail then
		Remotes.notify(player, "It's a toothbrush.")
		return
	elseif busy[player] then
		return
	elseif not inCell(player) then
		Remotes.notify(player, B.Lines.Where)
		return
	end
	busy[player] = true
	local character = player.Character
	character:SetAttribute("Act", "Push")
	Remotes.notify(player, B.Lines.Start)
	local done, nextSound = os.clock() + B.Seconds, 0
	local ok = true
	while os.clock() < done do
		task.wait(0.25)
		if Jail.inside(player) ~= jail or not inCell(player) or Goods.count(Inventory.goods(player), B.Item) < 1 then
			ok = false
			break
		end
		if os.clock() > nextSound then
			Remotes.WorldSound:FireAllClients("Rummage", rootOf(player).Position)
			nextSound = os.clock() + 1.6
		end
		local guard = Jail.watching(player)
		if guard then
			ok = false
			Inventory.takeGoods(player, B.Item, 1)
			guard.person:say(B.Lines.Caught)
			guard.person:face(rootOf(player).Position)
			Jail.knock(player, -B.CaughtAdds)
			Remotes.notify(player, ("They took it. %d more minutes."):format(math.floor(B.CaughtAdds / 60)))
			break
		end
	end
	if character.Parent then
		character:SetAttribute("Act", nil)
	end
	busy[player] = nil
	if not ok then
		return
	end
	if not Inventory.addWeapon(player, B.Makes, 1) then
		Remotes.notify(player, "Your hands are full.")
		return
	end
	Inventory.takeGoods(player, B.Item, 1)
	Moderation.log("Jail", "Made a shank", player)
	Remotes.notify(player, B.Lines.Done)
end

-- The stash -------------------------------------------------------------------------------------
local function stashOf(player, part)
	local jail = Jail.inside(player)
	if not jail then
		return nil
	end
	local had = stashes[player]
	if had and had.jail == jail and had.part == part then
		return had.live
	end
	if had then
		Machines.dropTrunk(had.live)
	end
	jail.Stash = jail.Stash or { Items = {}, Guns = {}, Cash = 0 }
	local live = Machines.trunk(player, part, { Name = H.Stash.Name, Holds = H.Stash.Holds, Trunk = true }, jail.Stash, function(who)
		return who == player and Jail.inside(player) == jail
	end, function(who)
		return who == player
	end)
	stashes[player] = { live = live, jail = jail, part = part }
	return live
end

local function block(part)
	local prompt = Use.prompt(part, "Loose block", "", 0.6)
	prompt.MaxActivationDistance = 6
	Use.on(prompt, part, function(player)
		if not Jail.inside(player) or busy[player] then
			return
		end
		if part:GetAttribute("Cell") ~= Jail.cellOf(player) then
			Remotes.notify(player, H.Stash.NotYours)
			return
		end
		if Jail.claim then -- (Server.Contraband) something was left there for you
			Jail.claim(player)
		end
		local live = stashOf(player, part)
		if live then
			Remotes.WorldSound:FireAllClients("Rummage", part.Position)
			Machines.openTrunk(player, live)
		end
	end)
end

-- What's in the wall and your pockets when you walk out.
local function walkOut(player, jail)
	local s = jail.Stash
	local had = stashes[player]
	if had then
		Machines.dropTrunk(had.live)
		stashes[player] = nil
	end
	for _, record in table.clone(Inventory.weapons(player)) do -- the cage keeps the blade
		if record.Kind == H.Blade.Makes then
			Inventory.removeWeapon(player, record.Id)
		end
	end
	if not s then
		return
	end
	local any = false
	for _, entry in s.Items or {} do
		if entry.B then -- a duffel of cash: addGoods won't take it, and it must never be lost
			Inventory.addCash(player, entry.C or 0, "Out of your stash in County", false, math.min(entry.D or 0, entry.C or 0))
			any = true
		elseif Items[entry.K] then
			Inventory.addGoods(player, entry.K, entry.N, entry.Q)
			any = true
		end
	end
	if (s.Cash or 0) > 0 then
		Inventory.addCash(player, s.Cash, "Out of your stash in County", false, math.min(s.Dirty or 0, s.Cash))
		any = true
	end
	jail.Stash = nil
	if any then
		task.delay(3, Remotes.notify, player, H.Stash.Out)
	end
end

-- Shakedowns ------------------------------------------------------------------------------------
local function shakedown(player)
	local S = H.Shake
	local jail = Jail.inside(player)
	local index = Jail.cellOf(player)
	local bunk = index and Jail.cellAt(index)
	local guard = bunk and Jail.nearestGuard(bunk.Position)
	if not guard then
		return
	end
	local person = guard.person
	guard.until_ = os.clock() + S.Wait + 30
	guard.busy = true
	person:say(S.Call:format(Jail.cellName(index)))
	Remotes.notify(player, S.Call:format(Jail.cellName(index)))
	person:go((bunk * CFrame.new(-1.45, 0, -7)).Position, 12)
	Jail.holdOpen(index, S.Wait + 10)
	if not person:alive() then
		guard.busy = nil
		return
	end
	person:go(bunk.Position, 5)
	person.model:SetAttribute("Act", "Push")
	local done = os.clock() + S.Wait
	while os.clock() < done and person:alive() do
		Remotes.WorldSound:FireAllClients("Rummage", person.root.Position)
		task.wait(1.5)
	end
	if person:alive() then
		person.model:SetAttribute("Act", nil)
	end
	guard.until_ = os.clock() + 3
	guard.busy = nil
	if not player.Parent or Jail.inside(player) ~= jail then
		return
	end
	local took, blades = {}, 0
	if rng:NextNumber() < S.Find.Pocket then
		for _, record in table.clone(Inventory.weapons(player)) do
			if record.Kind == H.Blade.Makes then
				Inventory.removeWeapon(player, record.Id)
				blades += 1
			end
		end
	end
	if jail.Phone and rng:NextNumber() < S.Find.Phone then
		jail.Phone = nil
		player:SetAttribute("NoPhone", true)
		table.insert(took, "your phone")
	end
	if jail.Cutters and rng:NextNumber() < S.Find.Cutters then
		jail.Cutters = nil
		table.insert(took, "the bolt cutters")
	end
	local s = jail.Stash
	local full = s and (#(s.Items or {}) > 0 or #(s.Guns or {}) > 0 or (s.Cash or 0) > 0)
	if full and rng:NextNumber() < S.Find.Stash then
		for _, gun in s.Guns or {} do
			if gun.Kind == H.Blade.Makes then
				blades += 1
			end
		end
		if (s.Cash or 0) > 0 then
			table.insert(took, "$" .. s.Cash)
		end
		if #(s.Items or {}) > 0 then
			table.insert(took, "everything in the wall")
		end
		s.Items, s.Guns, s.Cash, s.Dirty = {}, {}, 0, nil
		local had = stashes[player]
		if had then
			Machines.touch(had.live)
		end
	end
	if jail.Wall and rng:NextNumber() < S.Find.Stash then
		jail.Wall = nil
		table.insert(took, "what was waiting in the wall")
	end
	if blades > 0 then
		table.insert(took, 1, blades == 1 and "a shank" or blades .. " shanks")
	end
	if #took == 0 then
		person:say(pick(S.Clean))
		return
	end
	person:say(S.Found)
	Remotes.notify(player, S.Took:format(table.concat(took, ", ")))
	if blades > 0 then
		Jail.knock(player, -H.Blade.FoundAdds)
		Moderation.log("Jail", "Shank found in a shakedown", player)
		task.delay(2.5, Remotes.notify, player, S.Adds:format(math.floor(H.Blade.FoundAdds / 60)))
		if Jail.toHole then -- (Server.Hole) and the box for it
			task.delay(6, Jail.toHole, player, "Blade")
		end
	end
end

function Hustle.shake(player) -- also a test hook
	task.spawn(shakedown, player)
end

function Hustle.init()
	Stores.uses.Shank = function(player)
		task.spawn(sharpen, player)
	end
	local before = Jail.onRelease
	Jail.onRelease = function(player, jail) -- (Server.Inside was here first)
		if before then
			before(player, jail)
		end
		walkOut(player, jail)
	end
	local prior = Jail.onPhase -- (Server.Inside: rent)
	Jail.onPhase = function(now, was)
		if prior then
			task.spawn(prior, now, was)
		end
		if now ~= "Count" or rng:NextNumber() >= H.Shake.Chance then
			return
		end
		local inside = {}
		for _, player in Players:GetPlayers() do
			if Jail.inside(player) and Jail.cellOf(player) and not busy[player] and not Jail.booking(player)
				and not player:GetAttribute("InHole") and not player:GetAttribute("Transfer") and not player:GetAttribute("Visiting") then
				table.insert(inside, player)
			end
		end
		if #inside > 0 then
			task.delay(4, shakedown, pick(inside))
		end
	end
	local place = workspace:FindFirstChild("City") and workspace.City:FindFirstChild("Jail")
	if place then
		for _, part in place:GetDescendants() do
			if part.Name == "StashBlock" and part:IsA("BasePart") then
				block(part)
			end
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		local had = stashes[player]
		if had then
			Machines.dropTrunk(had.live)
		end
		stashes[player], busy[player] = nil, nil
	end)
end

return Hustle
