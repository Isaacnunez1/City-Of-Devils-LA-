--[[
	GameServer  (a Script inside ServerScriptService)

	First test map for City Of Devils (LA). Runs the whole loop:
	  earn cash (box run) -> carry it (risky) -> bank it at the ATM (safe)
	  -> buy an unmarked pistol + ammo from the Black Market dealer
	     (after your first buy, his contact saves in your phone; he moves
	     every few in-game days and texts you his new address on request)
	  -> rob people (dead players drop their carried cash).

	The SERVER decides every money change, every hit and every purchase.
	The client only asks ("I clicked here"); it never says "give me $500".

	It expects these Anchored parts in Workspace, named exactly:
	  JobPickup, JobDropoff, ATM
	plus "BlackMarket": either a Part, or an NPC model (a rig) with that name.
	Optional: a Folder named "DealerSpots" holding small parts where the dealer
	can move to. Name each part with its made-up address, e.g. "1187 Calle Ceniza".
	It adds the "press E" prompts to them itself.
]]

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

-- Tweak numbers here -------------------------------------------------------
local SETTINGS = {
	JobPay = 50,            -- paid per delivered box
	MinDeliverySeconds = 5, -- a delivery faster than this is refused (anti-teleport)
	WithdrawAmount = 100,   -- ATM withdraw step
	GunPrice = 250,         -- includes GunStartAmmo rounds
	GunStartAmmo = 12,
	AmmoPrice = 30,
	AmmoPerBuy = 12,
	MaxAmmo = 60,
	GunDamage = 25,         -- 4 hits to kill
	GunRange = 200,
	GunCooldown = 0.4,      -- seconds between shots
	CashBagLifetime = 60,   -- dropped cash disappears after this
	PromptDistance = 10,
	AutosaveSeconds = 60,
	DayLengthMinutes = 10,  -- one in-game day (day + night) in real minutes
	DealerMoveEveryDays = 2,
	TextReplySeconds = 2,   -- the dealer "types" before answering
	TextCooldown = 8,       -- seconds between texts, so nobody spams him
}
-----------------------------------------------------------------------------

local store = DataStoreService:GetDataStore("PlayerMoney_v1")

local function makeRemote(name)
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = ReplicatedStorage
	return remote
end

local shootEvent = makeRemote("Shoot")
local notifyEvent = makeRemote("Notify")
local phoneAskEvent = makeRemote("PhoneAsk")         -- client -> server: "Where you stay at?"
local phoneMessageEvent = makeRemote("PhoneMessage") -- server -> client: a text arrives
local waypointEvent = makeRemote("Waypoint")         -- server -> client: mark (or clear) a spot

local function notify(player, text)
	notifyEvent:FireClient(player, text)
end

local function getStat(player, name)
	local stats = player:FindFirstChild("leaderstats")
	return stats and stats:FindFirstChild(name)
end

local function isAlive(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- Server-side distance check, so nobody can trigger a prompt from across the map.
local function isNear(player, part)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - part.Position).Magnitude <= SETTINGS.PromptDistance + 5
end

-- Saving -------------------------------------------------------------------
-- Only save players whose data loaded, so a failed load never wipes a save.
local loaded = {}

local function loadData(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats" -- this exact name shows it on the player list
	stats.Parent = player

	local cash = Instance.new("IntValue")
	cash.Name = "Cash" -- carried: dropped when you die
	cash.Parent = stats

	local bank = Instance.new("IntValue")
	bank.Name = "Bank" -- safe
	bank.Parent = stats

	local ok, data = pcall(function()
		return store:GetAsync("u_" .. player.UserId)
	end)
	if ok then
		if type(data) == "table" then
			cash.Value = tonumber(data.Cash) or 0
			bank.Value = tonumber(data.Bank) or 0
			if type(data.Contacts) == "table" and data.Contacts.BlackMarket then
				player:SetAttribute("HasDealerContact", true)
			end
		end
		loaded[player] = true
	else
		warn("Could not load data for " .. player.Name .. ": " .. tostring(data)
			.. " (in Studio, turn on 'Enable Studio Access to API Services'). Progress will NOT save.")
	end
end

local function saveData(player)
	if not loaded[player] then
		return
	end
	local cash, bank = getStat(player, "Cash"), getStat(player, "Bank")
	if not cash or not bank then
		return
	end
	local ok, err = pcall(function()
		store:SetAsync("u_" .. player.UserId, {
			Cash = cash.Value,
			Bank = bank.Value,
			Contacts = { BlackMarket = player:GetAttribute("HasDealerContact") == true },
		})
	end)
	if not ok then
		warn("Could not save data for " .. player.Name .. ": " .. tostring(err))
	end
end

-- Dropped cash (this is what makes robbing work) ---------------------------
local function makePrompt(part, actionText, objectText, holdSeconds, key)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = holdSeconds or 0
	prompt.MaxActivationDistance = SETTINGS.PromptDistance
	prompt.RequiresLineOfSight = false
	if key then
		prompt.KeyboardKeyCode = key
	end
	prompt.Parent = part
	return prompt
end

local function spawnCashBag(position, amount)
	local bag = Instance.new("Part")
	bag.Name = "CashBag"
	bag.Size = Vector3.new(1.2, 1, 1.2)
	bag.Color = Color3.fromRGB(40, 160, 60)
	bag.Position = position + Vector3.new(0, 1, 0)
	bag.Parent = workspace

	local taken = false
	local prompt = makePrompt(bag, "Grab", "$" .. amount, 0.5)
	prompt.Triggered:Connect(function(grabber)
		if taken or not isAlive(grabber) or not isNear(grabber, bag) then
			return
		end
		local cash = getStat(grabber, "Cash")
		if not cash then
			return
		end
		taken = true
		cash.Value += amount
		notify(grabber, "You grabbed $" .. amount)
		bag:Destroy()
	end)

	Debris:AddItem(bag, SETTINGS.CashBagLifetime)
end

-- Players ------------------------------------------------------------------
local function onCharacterAdded(player, character)
	player:SetAttribute("CarryingBox", false)
	local humanoid = character:WaitForChild("Humanoid")
	humanoid.Died:Connect(function()
		local cash = getStat(player, "Cash")
		local root = character:FindFirstChild("HumanoidRootPart")
		if cash and cash.Value > 0 and root then
			local amount = cash.Value
			cash.Value = 0
			spawnCashBag(root.Position, amount)
			notify(player, "You dropped $" .. amount .. ". Bank your cash next time.")
		end
	end)
end

local function onPlayerAdded(player)
	loadData(player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		onCharacterAdded(player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do -- anyone who joined before this script ran
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	saveData(player)
	loaded[player] = nil
end)

game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		saveData(player)
	end
end)

task.spawn(function()
	while true do
		task.wait(SETTINGS.AutosaveSeconds)
		for _, player in Players:GetPlayers() do
			saveData(player)
		end
	end
end)

-- Job: carry a box from the pickup to the drop-off -------------------------
local pickupPart = workspace:WaitForChild("JobPickup")
local dropoffPart = workspace:WaitForChild("JobDropoff")
local pickupTimes = {}

makePrompt(pickupPart, "Pick up box", "Run job").Triggered:Connect(function(player)
	if not isAlive(player) or not isNear(player, pickupPart) then
		return
	end
	if player:GetAttribute("CarryingBox") then
		notify(player, "You already have a box. Take it to the drop-off.")
		return
	end
	local root = player.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	local box = Instance.new("Part")
	box.Name = "CarriedBox"
	box.Size = Vector3.new(1.6, 1.2, 1.6)
	box.Color = Color3.fromRGB(150, 105, 60)
	box.CanCollide = false
	box.Massless = true
	box.CFrame = root.CFrame * CFrame.new(0, 0, -1.6)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = box
	weld.Parent = box
	box.Parent = player.Character

	player:SetAttribute("CarryingBox", true)
	pickupTimes[player] = os.clock()
	notify(player, "Take the box to the drop-off for $" .. SETTINGS.JobPay)
end)

makePrompt(dropoffPart, "Deliver box", "Drop-off").Triggered:Connect(function(player)
	if not isAlive(player) or not isNear(player, dropoffPart) then
		return
	end
	if not player:GetAttribute("CarryingBox") then
		notify(player, "Pick up a box first.")
		return
	end
	if os.clock() - (pickupTimes[player] or 0) < SETTINGS.MinDeliverySeconds then
		return -- too fast to be legit
	end
	local cash = getStat(player, "Cash")
	if not cash then
		return
	end

	player:SetAttribute("CarryingBox", false)
	local box = player.Character:FindFirstChild("CarriedBox")
	if box then
		box:Destroy()
	end
	cash.Value += SETTINGS.JobPay
	notify(player, "+$" .. SETTINGS.JobPay .. " (carried, not safe yet)")
end)

-- ATM: deposit (E) and withdraw (R) ----------------------------------------
local atmPart = workspace:WaitForChild("ATM")

makePrompt(atmPart, "Deposit all", "ATM", 1, Enum.KeyCode.E).Triggered:Connect(function(player)
	if not isAlive(player) or not isNear(player, atmPart) then
		return
	end
	local cash, bank = getStat(player, "Cash"), getStat(player, "Bank")
	if not cash or not bank or cash.Value <= 0 then
		return
	end
	local amount = cash.Value
	cash.Value = 0
	bank.Value += amount
	notify(player, "Deposited $" .. amount)
end)

makePrompt(atmPart, "Withdraw $" .. SETTINGS.WithdrawAmount, "ATM", 1, Enum.KeyCode.R).Triggered:Connect(function(player)
	if not isAlive(player) or not isNear(player, atmPart) then
		return
	end
	local cash, bank = getStat(player, "Cash"), getStat(player, "Bank")
	if not cash or not bank then
		return
	end
	local amount = math.min(SETTINGS.WithdrawAmount, bank.Value)
	if amount <= 0 then
		notify(player, "Your bank is empty.")
		return
	end
	bank.Value -= amount
	cash.Value += amount
	notify(player, "Withdrew $" .. amount)
end)

-- Black Market dealer: unmarked pistol (E) and ammo (R) -------------------
local dealer = workspace:WaitForChild("BlackMarket")
local dealerPart = dealer
if dealer:IsA("Model") then
	dealerPart = dealer:FindFirstChild("HumanoidRootPart") or dealer.PrimaryPart
		or dealer:FindFirstChildWhichIsA("BasePart", true)
end

local saveDealerContact -- defined below, used by the purchase prompts

local function setAmmo(tool, amount)
	tool:SetAttribute("Ammo", amount)
	tool.ToolTip = "Ammo: " .. amount
end

local function makePistol()
	local tool = Instance.new("Tool")
	tool.Name = "Unmarked Pistol"
	tool.CanBeDropped = false
	tool:SetAttribute("IsGun", true)
	setAmmo(tool, SETTINGS.GunStartAmmo)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 0.8, 1.6)
	handle.Color = Color3.fromRGB(30, 30, 30)
	handle.CanCollide = false
	handle.Parent = tool
	return tool
end

-- Returns the player's gun, wherever it is (backpack or in hand).
local function findGun(player)
	for _, container in { player:FindFirstChild("Backpack"), player.Character } do
		for _, item in container and container:GetChildren() or {} do
			if item:IsA("Tool") and item:GetAttribute("IsGun") then
				return item
			end
		end
	end
	return nil
end

local function payCash(player, price)
	local cash = getStat(player, "Cash")
	if not cash or cash.Value < price then
		notify(player, "You need $" .. price .. " in cash. Withdraw at the ATM.")
		return false
	end
	cash.Value -= price
	return true
end

-- Phone contact, in-game days and the dealer moving --------------------------
local function dealerText(player, text)
	phoneMessageEvent:FireClient(player, "BlackMarket", text)
end

saveDealerContact = function(player)
	if player:GetAttribute("HasDealerContact") then
		return
	end
	player:SetAttribute("HasDealerContact", true)
	notify(player, "New contact saved: Black Market. Press P for your phone.")
	dealerText(player, "Save this number. I don't stay in one spot. Text me when you need me.")
end

local spotsFolder = workspace:FindFirstChild("DealerSpots")
local currentSpot = nil

local function spotAddress(spot)
	return spot:GetAttribute("Address") or spot.Name
end

local function moveDealer()
	local spots = spotsFolder and spotsFolder:GetChildren() or {}
	local choices = {}
	for _, spot in spots do
		if spot:IsA("BasePart") and spot ~= currentSpot then
			table.insert(choices, spot)
		end
	end
	if #choices == 0 then
		return -- no DealerSpots folder: he stays where you built him
	end
	currentSpot = choices[math.random(1, #choices)]
	local target = currentSpot.CFrame * CFrame.new(0, 3, 0) -- stand on top of the marker
	if dealer:IsA("Model") then
		-- Move every part by the same amount, so the whole NPC moves together.
		-- Work out all the new positions first, then apply them. This works both
		-- for loose block NPCs and for jointed Rig Builder rigs.
		local shift = target * dealerPart.CFrame:Inverse()
		local moves = {}
		for _, part in dealer:GetDescendants() do
			if part:IsA("BasePart") then
				moves[part] = shift * part.CFrame
			end
		end
		for part, cframe in moves do
			part.CFrame = cframe
		end
	else
		dealerPart.CFrame = target
	end
	waypointEvent:FireAllClients(nil) -- old directions are wrong now
end

moveDealer()

local Lighting = game:GetService("Lighting")
local clockStart = os.clock()
local currentDay = 1
workspace:SetAttribute("Day", currentDay)

task.spawn(function()
	while true do
		task.wait(0.5)
		local days = (os.clock() - clockStart) / (SETTINGS.DayLengthMinutes * 60)
		Lighting.ClockTime = (8 + days * 24) % 24 -- each server starts at 8 AM
		local day = math.floor(days) + 1
		if day ~= currentDay then
			currentDay = day
			workspace:SetAttribute("Day", day)
			if (day - 1) % SETTINGS.DealerMoveEveryDays == 0 then
				moveDealer()
			end
		end
	end
end)

local lastText = {}
Players.PlayerRemoving:Connect(function(player)
	lastText[player] = nil
end)

phoneAskEvent.OnServerEvent:Connect(function(player, contact)
	if contact ~= "BlackMarket" or not player:GetAttribute("HasDealerContact") then
		return
	end
	local now = os.clock()
	if lastText[player] and now - lastText[player] < SETTINGS.TextCooldown then
		return
	end
	lastText[player] = now

	task.wait(SETTINGS.TextReplySeconds)
	if not player.Parent then
		return -- left the game while waiting
	end
	if currentSpot then
		dealerText(player, spotAddress(currentSpot) .. ". Come alone.")
		waypointEvent:FireClient(player, dealerPart.Position, "Black Market")
	else
		dealerText(player, "Same spot as always.")
		waypointEvent:FireClient(player, dealerPart.Position, "Black Market")
	end
end)

makePrompt(dealerPart, "Buy unmarked pistol", "Black Market  $" .. SETTINGS.GunPrice, 0.5, Enum.KeyCode.E).Triggered:Connect(function(player)
	if not isAlive(player) or not isNear(player, dealerPart) then
		return
	end
	if findGun(player) then
		notify(player, "You already have a piece. Buy ammo instead.")
		return
	end
	local backpack = player:FindFirstChild("Backpack")
	if not backpack or not payCash(player, SETTINGS.GunPrice) then
		return
	end
	makePistol().Parent = backpack -- lost when you die: buy again
	saveDealerContact(player)
	notify(player, "No serial, no questions. Press 1 to equip, click to shoot.")
end)

makePrompt(dealerPart, "Buy " .. SETTINGS.AmmoPerBuy .. " rounds", "Black Market  $" .. SETTINGS.AmmoPrice, 0.5, Enum.KeyCode.R).Triggered:Connect(function(player)
	if not isAlive(player) or not isNear(player, dealerPart) then
		return
	end
	local gun = findGun(player)
	if not gun then
		notify(player, "You need a gun first.")
		return
	end
	local ammo = gun:GetAttribute("Ammo") or 0
	if ammo >= SETTINGS.MaxAmmo then
		notify(player, "You can't carry more ammo.")
		return
	end
	if not payCash(player, SETTINGS.AmmoPrice) then
		return
	end
	setAmmo(gun, math.min(ammo + SETTINGS.AmmoPerBuy, SETTINGS.MaxAmmo))
	notify(player, "Ammo: " .. gun:GetAttribute("Ammo"))
	saveDealerContact(player)
end)

-- Shooting: the client only sends where it aimed; the server does the rest --
local lastShot = {}

Players.PlayerRemoving:Connect(function(player)
	lastShot[player] = nil
	pickupTimes[player] = nil
end)

local function drawTracer(from, to)
	local distance = (to - from).Magnitude
	local tracer = Instance.new("Part")
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanQuery = false
	tracer.CanTouch = false
	tracer.Material = Enum.Material.Neon
	tracer.Color = Color3.fromRGB(255, 200, 80)
	tracer.Size = Vector3.new(0.08, 0.08, distance)
	tracer.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -distance / 2)
	tracer.Parent = workspace
	Debris:AddItem(tracer, 0.06)
end

shootEvent.OnServerEvent:Connect(function(player, targetPosition)
	if typeof(targetPosition) ~= "Vector3" then
		return -- never trust what the client sends
	end
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head or not isAlive(player) then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool or not tool:GetAttribute("IsGun") then
		return
	end

	local now = os.clock()
	if lastShot[player] and now - lastShot[player] < SETTINGS.GunCooldown then
		return
	end
	lastShot[player] = now

	local ammo = tool:GetAttribute("Ammo") or 0
	if ammo <= 0 then
		notify(player, "Out of ammo. The Black Market dealer sells more.")
		return
	end
	setAmmo(tool, ammo - 1)

	local origin = head.Position
	local aim = targetPosition - origin
	if aim.Magnitude < 0.1 then
		return
	end
	local direction = aim.Unit * SETTINGS.GunRange

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = workspace:Raycast(origin, direction, params)
	local hitPosition = result and result.Position or (origin + direction)

	local handle = tool:FindFirstChild("Handle")
	drawTracer(handle and handle.Position or origin, hitPosition)

	if result then
		local model = result.Instance:FindFirstAncestorOfClass("Model")
		local humanoid = model and model:FindFirstChildOfClass("Humanoid")
		-- Only players take damage for now, so nobody can kill the dealer.
		if humanoid and humanoid.Health > 0 and Players:GetPlayerFromCharacter(model) then
			humanoid:TakeDamage(SETTINGS.GunDamage) -- does nothing during spawn protection
		end
	end
end)
