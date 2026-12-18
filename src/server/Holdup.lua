--[[
	Holdup: hands up. Point a gun at somebody up close and they can raise their
	hands, which gives you everything they're carrying. Works on neighbors too.
	You can also raise them whenever you want, and hand things to people. Numbers
	and lines are in Shared.Stickup.

	Player attributes: HandsUp = they're up. HeldUp = somebody has a gun on them
	("Police" if it's a cop). Server.Police sets Ordered when a cop tells them to.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Items = require(ReplicatedStorage.Shared.Items)
local Stickup = require(ReplicatedStorage.Shared.Stickup)
local Combat = require(script.Parent.Combat)
local Death = require(script.Parent.Death)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Moderation = require(script.Parent.Moderation)
local People = require(script.Parent.People)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Residents = require(script.Parent.Residents)
local Security = require(script.Parent.Security)
local Use = require(script.Parent.Use)
local Wanted = require(script.Parent.Wanted)

local Holdup = {}

local rng = Random.new()
local heldTill = {} -- [player] = until when somebody's pointing a gun at them
local looking = {} -- [player] = { id, who, give, robbed }: whose pockets they're in
local told = {} -- [player] = last time we said "they're protected"

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function rootOf(player)
	return Use.alive(player) and player.Character:FindFirstChild("HumanoidRootPart") or nil
end

local function close(a, b)
	local one, two = rootOf(a), rootOf(b)
	return one ~= nil and two ~= nil and (one.Position - two.Position).Magnitude <= Stickup.HandReach + 4
end

-- A prompt on somebody that they don't see themselves.
local function onThem(player, root, name, action, object, hold, key)
	local prompt = Use.prompt(root, action, object, hold, key)
	prompt.Parent = nil
	prompt.Name = name
	prompt.MaxActivationDistance = Stickup.HandReach
	prompt:SetAttribute("NotFor", player.UserId)
	CollectionService:AddTag(prompt, "Private")
	prompt.Parent = root
	return prompt
end

-- Pockets ------------------------------------------------------------------------------------
local function stop(viewer)
	local view = looking[viewer]
	if view then
		looking[viewer] = nil
		if viewer.Parent then
			Remotes.LootClose:FireClient(viewer, view.id)
		end
	end
end

local function guns(player) -- duty guns never change hands
	local list = {}
	for _, record in Inventory.weapons(player) do
		if not Inventory.isDuty(record) then
			table.insert(list, record)
		end
	end
	return list
end

local function bunch(count) -- how many go over at once
	return count >= 10 and 5 or 1
end

local function show(viewer)
	local view = looking[viewer]
	local from = view.give and viewer or view.who
	local rows = {}
	local cash = Inventory.cash(from)
	if view.give then
		for _, bill in Stickup.Bills do
			if cash > bill then
				table.insert(rows, { "cash" .. bill, "$" .. bill })
			end
		end
	end
	if cash > 0 then
		table.insert(rows, { "cash", view.give and "All your cash: $" .. cash or "Cash: $" .. cash })
	end
	for _, record in guns(from) do
		table.insert(rows, { record.Id, Goods.gun(record.Kind, record.Ammo) })
	end
	for _, entry in Inventory.goods(from) do
		table.insert(rows, { Goods.key(entry), entry.N .. "x  " .. Goods.name(entry), view.give and bunch(entry.N) > 1 and "Give " .. bunch(entry.N) or nil })
	end
	local home = not view.give and view.who:GetAttribute("Homes")
	home = home and home:gsub("|", " and ")
	Remotes.LootOpen:FireClient(viewer, view.id, {
		Title = view.give and "Hand to " .. view.who.DisplayName or view.who.DisplayName .. "'s pockets",
		Verb = view.give and "Give" or "Take", All = not view.give, Rows = rows, Empty = view.give and "You've got nothing on you." or "Nothing on them.",
		Note = home and (home:find(" and ") and "Two sets of keys. The tags say " or "House keys. The tag says ") .. home .. "." or nil,
	})
end

local function move(viewer, what)
	local view = looking[viewer]
	local who = view.who
	if not close(viewer, who) or not view.give and not who:GetAttribute("HandsUp") and not who:GetAttribute("KnockedOut") then
		stop(viewer)
		return
	end
	local from, to = view.give and viewer or who, view.give and who or viewer
	local did, full = {}, false
	local why = view.give and "Handed over" or "Robbed"
	local function cash(amount)
		amount = math.min(amount, Inventory.cash(from))
		local ok, dirty = false, 0
		if amount > 0 then
			ok, dirty = Inventory.takeCash(from, amount, why .. ": " .. to.Name)
		end
		if ok then
			Inventory.addCash(to, amount, (view.give and "From " or "Robbed ") .. from.Name, false, not view.give or dirty)
			table.insert(did, "$" .. amount)
		end
	end
	local function gun(record)
		if Inventory.weaponCount(to) >= Config.MaxWeapons then
			full = true
			return
		end
		Inventory.removeWeapon(from, record.Id)
		Inventory.addWeapon(to, record.Kind, record.Ammo, record.Id)
		table.insert(did, Items[record.Kind].Name)
	end
	local function goods(entry, count)
		local key, kind, octane, name = Goods.key(entry), entry.K, entry.Q, Goods.name(entry)
		count = math.min(count, entry.N)
		local moved = Inventory.addGoods(to, kind, count, octane)
		if moved > 0 then
			Inventory.takeGoods(from, key, moved)
			table.insert(did, moved .. " " .. name:lower())
		end
		full = full or moved < count
	end
	if what == "cash" then
		cash(math.huge)
	elseif what:match("^cash%d+$") then
		local amount = tonumber(what:sub(5))
		if view.give and table.find(Stickup.Bills, amount) and Inventory.cash(from) >= amount then
			cash(amount)
		end
	elseif what == "all" and not view.give then
		cash(math.huge)
		for _, record in guns(from) do
			gun(record)
		end
		for _, entry in table.clone(Inventory.goods(from)) do
			goods(entry, entry.N)
		end
	else
		local entry = Goods.find(Inventory.goods(from), what)
		if entry then
			goods(entry, view.give and bunch(entry.N) or entry.N)
		else
			for _, record in guns(from) do
				if record.Id == what then
					gun(record)
					break
				end
			end
		end
	end
	if full then
		Remotes.notify(viewer, view.give and "They can't carry any more." or "You can't carry any more.")
	end
	if #did > 0 then
		local list = table.concat(did, ", ")
		Moderation.log("Trade", viewer.Name .. (view.give and " gave " .. who.Name .. " " or " robbed " .. who.Name .. " of ") .. list)
		Remotes.notify(who, viewer.DisplayName .. (view.give and " gave you " or " took your ") .. list .. ".")
		if not view.give and not view.robbed then
			view.robbed = true
			Protection.crime(viewer, "robbed " .. who.Name, "Robbery")
		end
	end
	show(viewer)
end

local function open(viewer, who, give)
	if viewer == who or not close(viewer, who) then
		return
	end
	stop(viewer)
	looking[viewer] = { id = (give and "G" or "P") .. who.UserId, who = who, give = give }
	show(viewer)
end

-- Hands up, hands down ---------------------------------------------------------------------------
function Holdup.hands(player, up)
	local character = player.Character
	if up == (player:GetAttribute("HandsUp") == true) then
		return
	elseif not up then
		player:SetAttribute("HandsUp", nil)
		if character and character:GetAttribute("Act") == "HandsUp" then
			character:SetAttribute("Act", nil)
		end
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local prompt = root and root:FindFirstChild("RobPrompt")
		if prompt then
			prompt:Destroy()
		end
		for viewer, view in looking do
			if view.who == player and not view.give then
				stop(viewer)
			end
		end
		return
	end
	local root = rootOf(player)
	if not root or player:GetAttribute("Cuffed") or player:GetAttribute("Stunned") or player:GetAttribute("CarryingBox") or player:GetAttribute("InCar") then
		return
	end
	character:FindFirstChildOfClass("Humanoid"):UnequipTools()
	stop(player)
	player:SetAttribute("HandsUp", true)
	character:SetAttribute("Act", "HandsUp")
	Remotes.WorldSound:FireAllClients("Cloth", root.Position)
	local prompt = onThem(player, root, "RobPrompt", "Go through their pockets", player.DisplayName, 0.8)
	CollectionService:AddTag(prompt, "RobPrompt")
	Use.on(prompt, root, function(viewer)
		if viewer:GetAttribute("OnDuty") then
			Remotes.notify(viewer, Wanted.level(player) > 0 and "Cuff them. Everything gets searched downtown." or "They're not wanted for anything.")
		elseif Protection.isProtected(player) then
			Remotes.notify(viewer, player.DisplayName .. " is a new player and is protected.")
		else
			open(viewer, player)
		end
	end)
end

-- Knocked out in a fight (Server.Brawl): anybody close can go through their pockets until they come to.
function Holdup.knocked(player, out)
	local root = rootOf(player)
	local old = root and root:FindFirstChild("RobPrompt")
	if not out then
		if old and not player:GetAttribute("HandsUp") then
			old:Destroy()
		end
		for viewer, view in looking do
			if view.who == player and not view.give and not player:GetAttribute("HandsUp") then
				stop(viewer)
			end
		end
		return
	end
	if not root or old then
		return
	end
	stop(player)
	local prompt = onThem(player, root, "RobPrompt", "Go through their pockets", player.DisplayName, 0.8)
	CollectionService:AddTag(prompt, "RobPrompt")
	Use.on(prompt, root, function(viewer)
		if viewer:GetAttribute("OnDuty") then
			Remotes.notify(viewer, Wanted.level(player) > 0 and "Cuff them. Everything gets searched downtown." or "They're not wanted for anything.")
		elseif Protection.isProtected(player) then
			Remotes.notify(viewer, player.DisplayName .. " is a new player and is protected.")
		elseif player:GetAttribute("KnockedOut") or player:GetAttribute("HandsUp") then
			open(viewer, player)
		end
	end)
end

-- Neighbors -----------------------------------------------------------------------------------------
local function letGo(person, from)
	person.stuck = nil
	if person.robPrompt then
		person.robPrompt:Destroy()
		person.robPrompt = nil
	end
	if person:alive() then
		person.model:SetAttribute("Act", nil)
		person.held = nil
		person:flee(from)
	end
end

local function phoneIn(person, player) -- nobody's pointing anything at them any more
	local position, masked = person.root.Position, Looks.masked(player)
	if rng:NextNumber() > Stickup.Calls then
		return
	end
	task.delay(rng:NextNumber(Stickup.CallAfter[1], Stickup.CallAfter[2]), function()
		if player.Parent and person.humanoid.Health > 0 and not player:GetAttribute("Jailed") and Wanted.add(player, "Robbery", masked and 0.6 or 1, masked) then
			Remotes.notify(player, "They called the police on you.")
			Wanted.call(position)
		end
	end)
end

local function stickUp(person, player)
	local life = person.life
	local stuck = { by = player, at = os.clock(), aimed = os.clock() }
	person.stuck = stuck
	person:stand()
	person:hold(true)
	local from = rootOf(player).Position
	person:face(from)
	task.wait(Stickup.Think)
	if person.stuck ~= stuck or not person:alive() then
		return
	end
	local runs = Stickup.Runs
	if rng:NextNumber() < runs[1] + (runs[2] - runs[1]) * (life and life.bold or 0.4) then
		person:say(pick(Stickup.Run))
		letGo(person, from)
		return
	end
	person.model:SetAttribute("Act", "HandsUp")
	person:say(pick(Stickup.Comply))
	if life then
		Residents.feel(life, player, -25, 35)
	end
	local prompt = Use.prompt(person.root, "Take their money", "", 0.7)
	prompt.MaxActivationDistance = Stickup.HandReach
	CollectionService:AddTag(prompt, "RobPrompt")
	person.robPrompt = prompt
	Use.on(prompt, person.root, function(robber)
		if person.stuck ~= stuck or stuck.done or robber:GetAttribute("OnDuty") then
			return
		end
		stuck.done = true
		prompt:Destroy()
		Protection.crime(robber, "robbed somebody on the street", "Robbery")
		local day = workspace:GetAttribute("Day") or 0
		local purse = life or person
		if purse.robbedOn == day then
			person:say(pick(Stickup.Broke))
		else
			purse.robbedOn = day
			local cash = rng:NextInteger(Stickup.Cash[1], Stickup.Cash[2])
			Inventory.addCash(robber, cash, "Robbed somebody on the street", "crime")
			Remotes.WorldSound:FireAllClients("Rummage", person.root.Position)
			person:say(pick(Stickup.Gave))
		end
		if life then
			Residents.feel(life, robber, -30, 25)
		end
		local hood = Hoods.at(person.root.Position)
		Residents.happened("rob" .. robber.UserId, "somebody's robbing people on " .. hood .. ". Had on: " .. Looks.describe(robber):lower() .. ".", person.root.Position, robber, 40)
		phoneIn(person, robber)
		task.wait(1.6)
		letGo(person, from)
	end)
	while person.stuck == stuck and not stuck.done and person:alive() do
		if os.clock() - stuck.at > Stickup.Wait or os.clock() - stuck.aimed > 5 then
			person:say(pick(Stickup.Bored))
			phoneIn(person, player)
			letGo(person, from)
			return
		end
		task.wait(0.25)
	end
end

-- Who's got a gun on who ---------------------------------------------------------------------------------
local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Exclude

local function pointedAt(player, root)
	local character = player.Character
	local eye = character.Head.Position
	local way = (root.CFrame * CFrame.Angles(character:GetAttribute("Pitch") or 0, 0, 0)).LookVector
	local best, how
	local function try(thing, model, chest)
		local offset = chest.Position - eye
		local far = offset.Magnitude
		if far > Stickup.Reach or far < 0.5 then
			return
		end
		local straight = way:Dot(offset.Unit)
		if straight > (far < 4 and 0.8 or Stickup.Straight) and (not how or straight > how) then
			sight.FilterDescendantsInstances = { character, model }
			if not workspace:Raycast(eye, offset, sight) then
				best, how = thing, straight
			end
		end
	end
	for _, other in Players:GetPlayers() do
		local chest = other ~= player and rootOf(other) and other.Character:FindFirstChild("UpperTorso")
		if chest then
			try(other, other.Character, chest)
		end
	end
	for model, person in People.each() do
		if not person.brave and not person.cop and not person.safe and not person.leaving and person:alive() and model:FindFirstChild("UpperTorso") then
			try(person, model, model.UpperTorso)
		end
	end
	return best
end

local function look()
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local tool = root and player.Character:FindFirstChildOfClass("Tool")
		if tool and tool:GetAttribute("IsGun") and player.Character:GetAttribute("Aiming") and player.Character:FindFirstChild("Head") then
			local at = pointedAt(player, root)
			if typeof(at) == "Instance" then
				if Protection.isProtected(at) then
					if os.clock() - (told[player] or -99) > 20 then
						told[player] = os.clock()
						Remotes.notify(player, at.DisplayName .. " is a new player and is protected.")
					end
				else
					heldTill[at] = os.clock() + Stickup.Forget
					at:SetAttribute("HeldUp", player:GetAttribute("OnDuty") and "Police" or "Somebody")
					Combat.tag(at) -- no logging out of it
					Combat.tag(player)
				end
			elseif at and not player:GetAttribute("OnDuty") then
				if at.stuck then
					at.stuck.aimed = os.clock()
				elseif not at.held then
					task.spawn(stickUp, at, player)
				end
			end
		end
	end
	for player, till in heldTill do
		if os.clock() > till or not player.Parent then
			heldTill[player] = nil
			player:SetAttribute("HeldUp", nil)
		end
	end
	for viewer, view in looking do -- walked off
		if not viewer.Parent or not close(viewer, view.who) then
			stop(viewer)
		end
	end
end

function Holdup.setup(player)
	local function ready(character)
		player:SetAttribute("HandsUp", nil)
		player:SetAttribute("Stunned", nil)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if not root then
			return
		end
		character.ChildAdded:Connect(function(child) -- reaching for something
			if child:IsA("Tool") then
				Holdup.hands(player, false)
			end
		end)
		local prompt = onThem(player, root, "GivePrompt", "Hand them something", player.DisplayName, 0.25, Enum.KeyCode.R)
		prompt.MaxActivationDistance = 5
		Use.on(prompt, root, function(giver)
			open(giver, player, true)
		end)
	end
	player.CharacterAdded:Connect(ready)
	if player.Character then
		task.spawn(ready, player.Character)
	end
end

function Holdup.cleanup(player)
	looking[player], heldTill[player], told[player] = nil, nil, nil
end

function Holdup.init()
	Security.on(Remotes.Hands, { rate = 3, burst = 5, types = { "boolean" } }, Holdup.hands)
	Death.pockets = function(viewer, id, what) -- the same window as searching a body
		local view = looking[viewer]
		if view and view.id == id then
			if what then
				move(viewer, what)
			else
				looking[viewer] = nil
			end
		end
	end
	Death.onDeath(function(player)
		player:SetAttribute("HandsUp", nil)
		for viewer, view in looking do
			if view.who == player or viewer == player then
				stop(viewer)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.15)
			local ok, err = pcall(look)
			if not ok then
				warn("Holdup: " .. tostring(err))
			end
		end
	end)
end

return Holdup
