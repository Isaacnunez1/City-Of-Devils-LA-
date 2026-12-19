--[[
	Down: at zero health you go down instead of dying (DESIGN.md 13b item 8). Numbers: Config.Down.
	  * The humanoid can't die on its own (its Dead state is off, here and on the player's device:
	    Client.Down). At zero you go down: player and character attribute Downed, your health becomes
	    the blood you have left (Pool) and runs out over Bleed seconds. Shot again, it runs out sooner.
	    At zero: Death.finish, the normal harsh death (Server.Death).
	  * Somebody calls 911: the ambulance gets to you in Ambulance seconds, more the farther you are from
	    the hospital (player attribute Ambulance = when). Still down when it does: it takes you to the ER.
	  * Getting to the ER yourself (crawling, dragged, driven: parts tagged ERBay, DowntownBuilder
	    D.hospital) does the same, sooner.
	  * At the ER you keep what you carried. The bill (Bill) comes out of the bank first. If the police
	    want you, a deputy is waiting by the bed: you're booked like any arrest (Police.booked).
	  * Anyone can hold E to help you up (UpHealth), or F to drag you: a rope from their hand to your
	    shoulders, their device moves both of you (network owner), they walk slowly (player attribute
	    Dragging). Dragging somebody to a car and getting in puts them in a back seat (Cars.onRide).
	  * You can't use anything or shoot while you're down (Use.on, Combat); you can crawl (Client.Down).
	  * In jail you don't go down: the normal death, and you wake up in your cell.
	Test hooks: Down.hurt(player), Down.state(player).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Law = require(ReplicatedStorage.Shared.Law)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Inventory = require(script.Parent.Inventory)
local Death = require(script.Parent.Death)
local Wanted = require(script.Parent.Wanted)
local Police = require(script.Parent.Police)
local Cars = require(script.Parent.Cars)
local Use = require(script.Parent.Use)
local Moderation = require(script.Parent.Moderation)

local Down = {}

local C = Config.Down
local rng = Random.new()
local state = {} -- [player] = { since, prompts, by, rope, grip, hand, at (ambulance) }
local dragging = {} -- [dragger] = the player they're dragging

local LINES = {
	Down = "You're down. Bleeding out.",
	Called = "Somebody called 911.",
	Up = "%s got you back on your feet.",
	Bill = "County General. ER bill: $%d.",
	Broke = "County General. ER bill: $%d. You had $%d. They took that.",
	Booked = "A deputy was waiting by your bed.",
}

local function rootOf(player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function humanoidOf(player)
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function regen(player, on) -- Roblox's own health script heals you a little every second
	local script = player.Character and player.Character:FindFirstChild("Health")
	if script and script:IsA("Script") then
		script.Enabled = on
	end
end

function Down.is(player)
	return state[player] ~= nil
end

local function letGo(s, victim)
	if s.rope then
		s.rope:Destroy()
	end
	for _, a in { s.grip, s.hand } do
		if a then
			a:Destroy()
		end
	end
	s.rope, s.grip, s.hand = nil, nil, nil
	if s.by then
		dragging[s.by] = nil
		if s.by.Parent then
			s.by:SetAttribute("Dragging", nil)
		end
		s.by = nil
		local root = rootOf(victim)
		if root and root:CanSetNetworkOwnership() and victim.Parent then
			root:SetNetworkOwner(victim) -- back to their own device
		end
		victim:SetAttribute("Dragged", nil)
	end
end

-- The end of being down: up again, at the ER, or dead.
local function clear(player, s)
	letGo(s, player)
	for _, p in s.prompts do
		p:Destroy()
	end
	state[player] = nil
	player:SetAttribute("Downed", nil)
	player:SetAttribute("Ambulance", nil)
	if player.Character then
		player.Character:SetAttribute("Downed", nil)
	end
	regen(player, true)
end

local function finish(player)
	local s = state[player]
	if s then
		clear(player, s)
	end
	Death.finish(player)
end

local function standUp(player, health)
	local s = state[player]
	if not s then
		return
	end
	clear(player, s)
	local humanoid = humanoidOf(player)
	if humanoid then
		humanoid.Health = health
	end
end

local function drag(who, player, s)
	local mine, theirs = rootOf(who), rootOf(player)
	if not mine or not theirs or who == player or dragging[who] or state[who] or who:GetAttribute("InCar") or player:GetAttribute("InCar") then
		return
	end
	letGo(s, player)
	local hand = Instance.new("Attachment")
	hand.Name, hand.Position = "DragHand", Vector3.new(0, -0.6, 0.9)
	hand.Parent = mine
	local grip = Instance.new("Attachment") -- lying on their front, the root's up is where the head is
	grip.Name, grip.Position = "DragGrip", Vector3.new(0, 1.3, 0)
	grip.Parent = theirs
	local rope = Instance.new("RopeConstraint")
	rope.Attachment0, rope.Attachment1, rope.Length, rope.Visible = hand, grip, C.DragLength, false
	rope.Parent = theirs
	s.rope, s.grip, s.hand, s.by = rope, grip, hand, who
	dragging[who] = player
	who:SetAttribute("Dragging", player.UserId)
	player:SetAttribute("Dragged", who.UserId)
	if theirs:CanSetNetworkOwnership() then
		theirs:SetNetworkOwner(who) -- one device moves both bodies, so the rope doesn't fight the lag
	end
end

-- The ER: they patch you up, you pay, and if you're wanted the police are already there.
local function treat(player, ambulance)
	local s = state[player]
	if not s or s.treating then
		return
	end
	s.treating = true
	player:SetAttribute("Blackout", true) -- Client.Down: the screen goes dark
	task.wait(1.6)
	if state[player] ~= s or not player.Parent then
		player:SetAttribute("Blackout", nil)
		return
	end
	if player:GetAttribute("InCar") then
		Cars.getOut(player, true)
	end
	clear(player, s)
	local humanoid = humanoidOf(player)
	if humanoid then
		humanoid.Health = C.Treated
	end
	local wake = CollectionService:GetTagged("ERWake")[1]
	if wake and player.Character then
		Security.allowTeleport(player, 3)
		player.Character:PivotTo(wake.CFrame + Vector3.new(0, 3, 0))
	end
	local bill = rng:NextInteger(C.Bill[1], C.Bill[2])
	local have = Inventory.bank(player) + Inventory.cash(player)
	local paid = math.min(bill, have)
	if paid > 0 then
		Inventory.payBill(player, paid, "ER bill")
	end
	Remotes.notify(player, paid < bill and LINES.Broke:format(bill, paid) or LINES.Bill:format(bill))
	Moderation.log("Down", ("%s was treated at County General (%s), paid $%d"):format(player.Name, ambulance and "ambulance" or "brought in", paid), player)
	task.wait(1.2)
	player:SetAttribute("Blackout", nil)
	local level = Wanted.level(player)
	if level > 0 then -- booked from the bed
		local why = player:GetAttribute("WantedFor") or "nothing"
		local fine = math.min(Law.Fine[level], Inventory.bank(player) + Inventory.cash(player))
		Inventory.payBill(player, fine, "Fine: " .. why)
		Police.marked(player, level, why)
		Wanted.drop(player)
		Remotes.big(player, "Booked for " .. why .. ".", LINES.Booked .. (fine > 0 and " $" .. fine .. " fine." or ""))
		task.wait(3)
		if player.Parent then
			Police.booked(player, level)
		end
	end
end

local function hospitalNear(position)
	local best
	for _, bay in CollectionService:GetTagged("ERBay") do
		local away = (bay.Position - position).Magnitude
		best = best and math.min(best, away) or away
	end
	return best or 0
end

local function inBay(position)
	for _, bay in CollectionService:GetTagged("ERBay") do
		local p = bay.CFrame:PointToObjectSpace(position)
		if math.abs(p.X) < bay.Size.X / 2 and math.abs(p.Y) < bay.Size.Y / 2 and math.abs(p.Z) < bay.Size.Z / 2 then
			return true
		end
	end
	return false
end

local function goDown(player)
	local humanoid, root = humanoidOf(player), rootOf(player)
	if state[player] or not humanoid or not root then
		return
	elseif player:GetAttribute("Jailed") or player:GetAttribute("Booked") then
		if not (Down.jailed and Down.jailed(player)) then -- (Server.Infirmary: carried out to the hospital)
			Death.finish(player)
		end
		return
	end
	if player:GetAttribute("InCar") then
		Cars.getOut(player, true)
	end
	humanoid:UnequipTools()
	regen(player, false)
	local s = { since = os.clock(), prompts = {} }
	state[player] = s
	humanoid.Health = C.Pool
	player:SetAttribute("HandsUp", nil)
	player:SetAttribute("Downed", true)
	player.Character:SetAttribute("Downed", true)
	-- what other people can do for you (Client.Down hides these from you)
	local help = Use.prompt(root, "Help them up", player.DisplayName, C.HelpUp)
	help.Name = "HelpUp"
	local pull = Use.prompt(root, "Drag", player.DisplayName, 0.4, Enum.KeyCode.F)
	pull.Name = "Drag"
	for _, p in { help, pull } do
		p.MaxActivationDistance = 7
		p:AddTag("DownPrompt")
		p.Parent = root
		table.insert(s.prompts, p)
	end
	Use.on(help, root, function(who)
		if who ~= player and state[player] == s and not s.treating then
			standUp(player, C.UpHealth)
			Remotes.notify(player, LINES.Up:format(who.DisplayName))
		end
	end)
	Use.on(pull, root, function(who)
		if state[player] ~= s or s.treating then
			return
		elseif s.by == who then
			letGo(s, player)
		else
			drag(who, player, s)
		end
	end)
	-- somebody always calls it in
	local wait = rng:NextNumber(C.Ambulance[1], C.Ambulance[2]) + hospitalNear(root.Position) / 100 * C.Far
	s.at = os.clock() + wait
	Remotes.notify(player, LINES.Down)
	task.delay(rng:NextNumber(6, 14), function()
		if state[player] == s then
			player:SetAttribute("Ambulance", workspace:GetServerTimeNow() + (s.at - os.clock()))
			Remotes.notify(player, LINES.Called)
		end
	end)
	Moderation.log("Down", player.Name .. " went down", player)
end

function Down.setup(player)
	player.CharacterAdded:Connect(function(character)
		if state[player] then -- a new life never starts down (the old body died some other way)
			clear(player, state[player])
		end
		local humanoid = character:WaitForChild("Humanoid")
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
		humanoid.HealthChanged:Connect(function(health)
			if health > 0 or player.Character ~= character then
				return
			elseif state[player] then
				finish(player) -- finished off, or bled out
			else
				goDown(player)
			end
		end)
	end)
end

function Down.cleanup(player)
	local s = state[player]
	if s then
		letGo(s, player)
		state[player] = nil
	end
	local victim = dragging[player]
	if victim and state[victim] then
		letGo(state[victim], victim)
	end
end

-- Admin panel: on your feet now, at full health. False if they weren't down.
function Down.up(player)
	if not state[player] then
		return false
	end
	local humanoid = humanoidOf(player)
	standUp(player, humanoid and humanoid.MaxHealth or 100)
	return true
end

-- Test hooks
function Down.hurt(player)
	local humanoid = humanoidOf(player)
	if humanoid then
		humanoid.Health = 0
	end
	return Down.state(player)
end

function Down.state(player)
	local s = state[player]
	local humanoid = humanoidOf(player)
	return s and ("down %.0fs health %.1f ambulance in %.0f dragged by %s"):format(os.clock() - s.since, humanoid and humanoid.Health or -1, s.at - os.clock(), s.by and s.by.Name or "nobody") or "up, health " .. tostring(humanoid and humanoid.Health)
end

function Down.init()
	-- dragging somebody to a car and getting in puts them in the back
	Cars.onRide = function(who, car)
		local victim = dragging[who]
		local s = victim and state[victim]
		if not s then
			return false
		end
		for i = #car.seats, 2, -1 do
			if not car.seats[i].who then
				letGo(s, victim)
				Cars.getIn(victim, car, i)
				return true
			end
		end
		return false
	end
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			for player, s in state do
				local humanoid, root = humanoidOf(player), rootOf(player)
				if not player.Parent or not humanoid or not root then
					state[player] = nil
				elseif not s.treating then
					humanoid.Health = math.max(humanoid.Health - C.Pool / C.Bleed * 0.5, 0) -- 0 sets off HealthChanged: dead
					if state[player] == s and humanoid.Health > 0 then
						if inBay(root.Position) and now - s.since > 8 then -- not a safe spot to fall in a fight
							task.spawn(treat, player, false)
						elseif now > s.at then
							task.spawn(treat, player, true)
						elseif s.by and (not s.by.Parent or not rootOf(s.by) or (rootOf(s.by).Position - root.Position).Magnitude > 12 or state[s.by]) then
							letGo(s, player) -- they let go, or got dropped themselves
						end
					end
				end
			end
		end
	end)
end

return Down
