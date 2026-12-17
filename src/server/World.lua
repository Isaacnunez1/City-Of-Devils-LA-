--[[
	World: the places on the map you interact with.
	  * Run job: carry a box from JobPickup to JobDropoff.
	  * ATM: deposit (E) / withdraw (R).
	  * Black Market dealer: guns (E) / ammo (R). After your first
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
local Orgs = require(script.Parent.Orgs)
local Protection = require(script.Parent.Protection)
local Phone = require(script.Parent.Phone)
local Guide = require(script.Parent.Guide)
local Dialog = require(script.Parent.Dialog)
local Use = require(script.Parent.Use)

local makePrompt, onUse = Use.prompt, Use.on

local World = {}

local pickupTimes = {}
-- Run job ---------------------------------------------------------------------
local function setupJob()
	local pickup = workspace:WaitForChild("JobPickup")
	local dropoff = workspace:WaitForChild("JobDropoff")

	onUse(makePrompt(pickup, "Pick up box", "Cash job"), pickup, function(player)
		if player:GetAttribute("CarryingBox") then
			Remotes.notify(player, "You already got one. Diablo Freight, 7th and Diablo.")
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
		box.Material = Enum.Material.Cardboard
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
		Guide.did(player, "grab")
	end)

	onUse(makePrompt(dropoff, "Drop it off", "Diablo Freight"), dropoff, function(player)
		if not player:GetAttribute("CarryingBox") then
			Remotes.notify(player, "You got nothing to drop off.")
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
		Inventory.addCash(player, Config.JobPay, "Run job", "job")
		Guide.did(player, "drop")
	end)
end

-- ATM -------------------------------------------------------------------------
local function setupATM()
	local atm = workspace:WaitForChild("ATM")
	onUse(makePrompt(atm, "Deposit all", "ATM", 1, Enum.KeyCode.E), atm, function(player)
		local amount = Inventory.deposit(player)
		if amount > 0 then
			Remotes.notify(player, "$" .. amount .. " in the bank. That's safe.")
			Guide.did(player, "bank")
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

	local function dealerText(player, text)
		Phone.text(player, "BlackMarket", text)
	end

	local function saveContact(player)
		if not Phone.add(player, "BlackMarket") then
			return
		end
		dealerText(player, "Save this number. I don't stay in one spot. Text me when you need me.")
	end

	local function pay(player, price, what)
		if Orgs.payFor(player, price, what) then
			return true
		end
		Remotes.notify(player, "$" .. price .. ", cash. You're short.")
		return false
	end

	local function sell(player, kind)
		local gun = Items[kind]
		if Inventory.weaponCount(player) >= Config.MaxWeapons then
			Remotes.notify(player, "You can't carry more than " .. Config.MaxWeapons .. " weapons.")
			return
		end
		if not pay(player, gun.Price, "Bought " .. gun.Name) then
			return
		end
		Inventory.addWeapon(player, kind, gun.StartAmmo)
		Protection.crime(player, "bought from the Black Market")
		saveContact(player)
		Remotes.notify(player, "No serial, no questions.")
	end

	local LINES = { "Quick. What you need.", "You wasn't followed, right? Look.", "Cash only. Don't point it at me.", "Everything here's clean. Cleaner than you." }
	local SHOW = { "This is what I got. Pick.", "No serials on none of it.", "You touch it, you bought it." }
	local function commas(n)
		return (tostring(n):gsub("^(%d+)(%d%d%d)$", "%1,%2"))
	end
	local function cop(player)
		if player:GetAttribute("OnDuty") then
			Remotes.Say:FireAllClients(dealer, "I'm waiting on a bus, officer.")
			return true
		end
		return false
	end
	onUse(makePrompt(dealerPart, "See what he's got", "Black Market", 0.4, Enum.KeyCode.E), dealerPart, function(player)
		if cop(player) then
			return
		end
		local asks = {}
		for i, shelf in Config.GunsForSale do
			table.insert(asks, { tostring(i), shelf[1] .. "." })
		end
		table.insert(asks, { "leave", "I'm good." })
		Dialog.open(player, dealerPart, "Black Market", LINES[math.random(#LINES)], asks, function(index)
			local shelf = Config.GunsForSale[tonumber(index)]
			local choices = {}
			for i = 2, #shelf do
				local kind = shelf[i]
				local gun = Items[kind]
				table.insert(choices, { kind, gun.Name .. ", $" .. commas(gun.Price) .. "   (" .. gun.Note .. ")" })
			end
			table.insert(choices, { "leave", "Not today." })
			Dialog.open(player, dealerPart, "Black Market", SHOW[math.random(#SHOW)], choices, function(kind)
				sell(player, kind)
			end)
		end)
	end)

	local function rounds(player, id)
		local record = Inventory.findWeapon(player, id)
		if not record then
			return
		end
		local gun = Items[record.Kind]
		if record.Ammo >= gun.MaxAmmo then
			Remotes.notify(player, "You can't carry more rounds for that one.")
			return
		end
		if not pay(player, gun.AmmoPrice, "Bought ammo") then
			return
		end
		Inventory.setAmmo(player, record.Id, math.min(record.Ammo + gun.AmmoPerBuy, gun.MaxAmmo))
		Remotes.notify(player, gun.Name .. ": " .. record.Ammo .. " rounds.")
		Protection.crime(player, "bought from the Black Market")
		saveContact(player)
	end
	-- your hands are empty when you talk to him, so he asks which gun it's for
	onUse(makePrompt(dealerPart, "Buy rounds", "Black Market", 0.5, Enum.KeyCode.R), dealerPart, function(player)
		if cop(player) then
			return
		end
		local choices = {}
		for _, record in Inventory.weapons(player) do
			local gun = Items[record.Kind]
			if gun.Melee or gun.AmmoPrice <= 0 then
				continue
			end
			table.insert(choices, { tostring(record.Id), ("%s: %d rounds, $%d"):format(gun.Name, gun.AmmoPerBuy, gun.AmmoPrice) })
		end
		if #choices == 0 then
			Remotes.notify(player, "You need a gun first.")
			return
		end
		table.insert(choices, { "leave", "I'm good." })
		Dialog.open(player, dealerPart, "Black Market", "Rounds for what?", choices, function(id)
			for _, record in Inventory.weapons(player) do
				if tostring(record.Id) == id then
					rounds(player, record.Id)
				end
			end
		end)
	end)

	-- Moving between spots --------------------------------------------------
	local spotsFolder = workspace:FindFirstChild("DealerSpots")
	local currentSpot = nil

	-- what he keeps with him: a heavy bag by his feet, and an old dark sedan with the trunk open
	local assets = game:GetService("ServerStorage").CityAssets
	local bag = assets.Duffel:Clone()
	bag.Parent = workspace
	local car = assets:FindFirstChild("DealerCar") and assets.DealerCar:Clone()
	local lantern = assets.Lantern:Clone() -- his one warm light, on after sundown
	lantern.Parent = workspace
	local glow = lantern:FindFirstChildWhichIsA("PointLight", true)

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
		local target = currentSpot.CFrame * CFrame.new(0, dealer:GetAttribute("StandHeight") or 3, 0)
		if dealer:IsA("Model") then
			dealer:PivotTo(target)
		else
			dealerPart.CFrame = target
		end
		bag:PivotTo(currentSpot.CFrame * CFrame.new(1.9, bag.Size.Y / 2 - 0.05, -0.5) * CFrame.Angles(0, 1.2, 0))
		lantern:PivotTo(currentSpot.CFrame * CFrame.new(-1.2, 0.07, -2.4) * CFrame.Angles(0, 0.5, 0))
		local park = currentSpot:GetAttribute("Car") -- where his car fits, trunk toward him
		if car then
			car.Parent = park and workspace or nil
			if park then
				car:PivotTo(park)
			end
		end
		Remotes.Waypoint:FireAllClients(nil, "Black Market") -- old directions are wrong now
	end

	moveDealer()

	Use.idle(dealer)
	dealer:SetAttribute("Flip", true) -- an old flip phone
	task.spawn(function() -- checks his phone, then both ends of the street
		while true do
			local hour = game:GetService("Lighting").ClockTime
			glow.Enabled = hour > 17.6 or hour < 6.4
			glow.Parent.Material = glow.Enabled and Enum.Material.Neon or Enum.Material.Glass
			dealer:SetAttribute("Act", "Burner")
			task.wait(math.random(5, 11))
			dealer:SetAttribute("Act", "Watch")
			task.wait(math.random(7, 16))
		end
	end)

	-- Day clock
	-- { part of the day gone, hour }: evenings take their time, so golden hour isn't over in half a minute
	local CLOCK = { { 0, 0 }, { 0.17, 5.5 }, { 0.25, 7 }, { 0.58, 16.4 }, { 0.8, 18.7 }, { 1, 24 } }
	local function hourAt(part)
		for i = 2, #CLOCK do
			local a, b = CLOCK[i - 1], CLOCK[i]
			if part <= b[1] then
				return a[2] + (b[2] - a[2]) * (part - a[1]) / (b[1] - a[1])
			end
		end
		return 0
	end
	local BEGIN = 0.57 -- each server starts late in the afternoon, just before golden hour
	local clockStart = os.clock()
	local currentDay = 1
	workspace:SetAttribute("Day", currentDay)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local days = (os.clock() - clockStart) / (Config.DayLengthMinutes * 60)
			local force = game:GetService("RunService"):IsStudio() and workspace:GetAttribute("ForceHour") -- for tests
			Lighting.ClockTime = force or hourAt((BEGIN + days) % 1) % 24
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
	Phone.onAsk("BlackMarket", function(player)
		if currentSpot then
			local address = currentSpot:GetAttribute("Address") or currentSpot.Name
			dealerText(player, address .. ". Come alone.")
		else
			dealerText(player, "Same spot as always.")
		end
		Remotes.Waypoint:FireClient(player, dealerPart.Position, "Black Market")
	end)
end

function World.init()
	setupJob()
	setupATM()
	setupDealer()
end

function World.cleanup(player)
	pickupTimes[player] = nil
end

return World
