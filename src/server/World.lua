--[[
	World: the places on the map you interact with.
	  * Run job: carry a box from JobPickup to JobDropoff.
	  * ATM: deposit (E) / withdraw (R).
	  * Black Market dealer: unmarked pistol (E) / ammo (R). After your first
	    buy his contact saves in your phone. He moves every few in-game days
	    and texts you his new address when you ask "Where you stay at?".
	  * The day/night clock.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(script.Parent.Remotes)
local Data = require(script.Parent.Data)
local Security = require(script.Parent.Security)
local Inventory = require(script.Parent.Inventory)
local Protection = require(script.Parent.Protection)

local World = {}

local pickupTimes = {}
local lastText = {}

local function isAlive(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- Server-side distance check, so nobody can trigger a prompt from across the map.
local function isNear(player, part)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - part.Position).Magnitude <= Config.PromptDistance + 5
end

local function makePrompt(part, actionText, objectText, holdSeconds, key)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = holdSeconds or 0
	prompt.MaxActivationDistance = Config.PromptDistance
	prompt.RequiresLineOfSight = false
	if key then
		prompt.KeyboardKeyCode = key
		if key == Enum.KeyCode.R then
			prompt.GamepadKeyCode = Enum.KeyCode.ButtonY -- so both choices work on a controller
			prompt.UIOffset = Vector2.new(0, -80) -- sits under the E button instead of on top of it
		end
	end
	prompt.Parent = part
	return prompt
end

-- When a prompt fires: only for living players standing next to it.
local function onUse(prompt, part, handler)
	prompt.Triggered:Connect(function(player)
		if isAlive(player) and isNear(player, part) then
			handler(player)
		end
	end)
end

-- Remembers a first-time step for the objective guide.
local function markStep(player, step)
	local data = Data.get(player)
	if data then
		data.Guide[step] = true
	end
end

-- Run job ---------------------------------------------------------------------
local function setupJob()
	local pickup = workspace:WaitForChild("JobPickup")
	local dropoff = workspace:WaitForChild("JobDropoff")

	onUse(makePrompt(pickup, "Pick up box", "Run job"), pickup, function(player)
		if player:GetAttribute("CarryingBox") then
			Remotes.notify(player, "You already have a box. Take it to the drop-off.")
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
		Remotes.notify(player, "Take the box to the drop-off for $" .. Config.JobPay)
	end)

	onUse(makePrompt(dropoff, "Deliver box", "Drop-off"), dropoff, function(player)
		if not player:GetAttribute("CarryingBox") then
			Remotes.notify(player, "Pick up a box first.")
			return
		end
		if os.clock() - (pickupTimes[player] or 0) < Config.MinDeliverySeconds then
			Security.addSuspicion(player, 2, "Delivered a box impossibly fast")
			return
		end
		player:SetAttribute("CarryingBox", false)
		local box = player.Character:FindFirstChild("CarriedBox")
		if box then
			box:Destroy()
		end
		Inventory.addCash(player, Config.JobPay, "Run job", true)
		markStep(player, "Delivered")
		Remotes.notify(player, "+$" .. Config.JobPay .. " (carried, not safe yet)")
	end)
end

-- ATM -------------------------------------------------------------------------
local function setupATM()
	local atm = workspace:WaitForChild("ATM")
	onUse(makePrompt(atm, "Deposit all", "ATM", 1, Enum.KeyCode.E), atm, function(player)
		local amount = Inventory.deposit(player)
		if amount > 0 then
			markStep(player, "Banked")
			Remotes.notify(player, "Deposited $" .. amount)
		else
			Remotes.notify(player, "You have no cash to deposit.")
		end
	end)
	onUse(makePrompt(atm, "Withdraw $" .. Config.WithdrawAmount, "ATM", 1, Enum.KeyCode.R), atm, function(player)
		local amount = Inventory.withdraw(player, Config.WithdrawAmount)
		Remotes.notify(player, amount > 0 and ("Withdrew $" .. amount) or "Your bank is empty.")
	end)
end

-- Black Market dealer -----------------------------------------------------------
local function setupDealer()
	local dealer = workspace:WaitForChild("BlackMarket")
	local dealerPart = dealer
	if dealer:IsA("Model") then
		dealerPart = dealer:FindFirstChild("HumanoidRootPart") or dealer.PrimaryPart
			or dealer:FindFirstChildWhichIsA("BasePart", true)
	end
	local pistol = Items.Pistol

	local function dealerText(player, text)
		Remotes.PhoneMessage:FireClient(player, "BlackMarket", text)
	end

	local function saveContact(player)
		local data = Data.get(player)
		if not data or data.Contacts.BlackMarket then
			return
		end
		data.Contacts.BlackMarket = true
		player:SetAttribute("HasDealerContact", true)
		Remotes.notify(player, "New contact saved: Black Market. Press P for your phone.")
		dealerText(player, "Save this number. I don't stay in one spot. Text me when you need me.")
	end

	local function pay(player, price, what)
		if Inventory.takeCash(player, price, what) then
			return true
		end
		Remotes.notify(player, "You need $" .. price .. " in cash. Withdraw at the ATM.")
		return false
	end

	onUse(makePrompt(dealerPart, "Buy unmarked pistol", "Black Market  $" .. pistol.Price, 0.5, Enum.KeyCode.E), dealerPart, function(player)
		if Inventory.weaponCount(player) >= Config.MaxWeapons then
			Remotes.notify(player, "You can't carry more than " .. Config.MaxWeapons .. " weapons.")
			return
		end
		if not pay(player, pistol.Price, "Bought " .. pistol.Name) then
			return
		end
		Inventory.addWeapon(player, "Pistol", pistol.StartAmmo)
		Protection.crime(player, "bought from the Black Market")
		saveContact(player)
		Remotes.notify(player, "No serial, no questions. Press its number to equip, click to shoot.")
	end)

	onUse(makePrompt(dealerPart, "Buy " .. Config.AmmoPerBuy .. " rounds", "Black Market  $" .. Config.AmmoPrice, 0.5, Enum.KeyCode.R), dealerPart, function(player)
		-- ammo goes into the gun in your hand, or else your first gun
		local record
		local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
		if tool and tool:GetAttribute("WeaponId") then
			record = Inventory.findWeapon(player, tool:GetAttribute("WeaponId"))
		end
		record = record or Inventory.firstWeapon(player)
		if not record then
			Remotes.notify(player, "You need a gun first.")
			return
		end
		if record.Ammo >= Items[record.Kind].MaxAmmo then
			Remotes.notify(player, "You can't carry more ammo for that gun.")
			return
		end
		if not pay(player, Config.AmmoPrice, "Bought ammo") then
			return
		end
		Inventory.setAmmo(player, record.Id, record.Ammo + Config.AmmoPerBuy)
		Remotes.notify(player, "Ammo: " .. record.Ammo)
		Protection.crime(player, "bought from the Black Market")
		saveContact(player)
	end)

	-- Moving between spots --------------------------------------------------
	local spotsFolder = workspace:FindFirstChild("DealerSpots")
	local currentSpot = nil

	local function moveDealer()
		local choices = {}
		for _, spot in spotsFolder and spotsFolder:GetChildren() or {} do
			if spot:IsA("BasePart") and spot ~= currentSpot then
				table.insert(choices, spot)
			end
		end
		if #choices == 0 then
			return -- no DealerSpots folder: he stays where you built him
		end
		currentSpot = choices[math.random(1, #choices)]
		local target = currentSpot.CFrame * CFrame.new(0, 3, 0)
		if dealer:IsA("Model") then
			-- Work out every part's new position first, then apply them, so it
			-- works for loose block NPCs and jointed rigs alike.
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
		Remotes.Waypoint:FireAllClients(nil) -- old directions are wrong now
	end

	moveDealer()

	-- A street tip for the objective guide: the area, never the exact spot.
	function World.dealerHint()
		return {
			Text = currentSpot and currentSpot:GetAttribute("Hint") or "somewhere in the back alleys",
			Area = currentSpot and currentSpot:GetAttribute("Area") or dealerPart.Position,
		}
	end

	-- Day clock
	local clockStart = os.clock()
	local currentDay = 1
	workspace:SetAttribute("Day", currentDay)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local days = (os.clock() - clockStart) / (Config.DayLengthMinutes * 60)
			Lighting.ClockTime = (8 + days * 24) % 24 -- each server starts at 8 AM
			local day = math.floor(days) + 1
			if day ~= currentDay then
				currentDay = day
				workspace:SetAttribute("Day", day)
				if (day - 1) % Config.DealerMoveEveryDays == 0 then
					moveDealer()
				end
			end
		end
	end)

	-- "Where you stay at?"
	Security.on(Remotes.PhoneAsk, { rate = 1, burst = 3, types = { "string" } }, function(player, contact)
		local data = Data.get(player)
		if contact ~= "BlackMarket" or not data or not data.Contacts.BlackMarket then
			return
		end
		local now = os.clock()
		if lastText[player] and now - lastText[player] < Config.TextCooldown then
			return
		end
		lastText[player] = now
		task.wait(Config.TextReplySeconds)
		if not player.Parent then
			return
		end
		if currentSpot then
			local address = currentSpot:GetAttribute("Address") or currentSpot.Name
			dealerText(player, address .. ". Come alone.")
		else
			dealerText(player, "Same spot as always.")
		end
		Remotes.Waypoint:FireClient(player, dealerPart.Position, "Black Market")
		markStep(player, "Texted")
	end)
end

function World.setupPlayer(player)
	local data = Data.get(player)
	player:SetAttribute("HasDealerContact", data ~= nil and data.Contacts.BlackMarket == true)
end

function World.init()
	setupJob()
	setupATM()
	setupDealer()
end

function World.cleanup(player)
	pickupTimes[player] = nil
	lastText[player] = nil
end

return World
