--[[
	World: the places on the map you interact with.

	  * ATM: E opens the machine's screen (deposit, withdraw, the log).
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

local Dialog = require(script.Parent.Dialog)
local Use = require(script.Parent.Use)

local makePrompt, onUse = Use.prompt, Use.on

local function dollars(n) -- $1,234
	local text, done = tostring(math.floor(n)), 0
	repeat
		text, done = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
	until done == 0
	return "$" .. text
end

local World = {}

-- ATM -------------------------------------------------------------------------
-- ATM: the prompt opens the machine's screen (Client.ATM); the screen only asks, through
-- Remotes.ATM, and only while you stand at the machine you opened.
local atmOf = {} -- player -> the ATM part they're using

-- What the screen shows: balances, this week's room for dirty cash, and the bank's side of the ledger.
local function atmState(player)
	local data = Data.get(player)
	if not data then
		return nil
	end
	local log, last = {}, nil
	for _, entry in data.Ledger do
		if last and entry.bank and entry.bank ~= last then
			table.insert(log, 1, { t = entry.t, r = entry.r, d = entry.bank - last, b = entry.bank })
		end
		last = entry.bank or last
	end
	while #log > 25 do
		table.remove(log)
	end
	return {
		Bank = data.Bank, Cash = Inventory.cash(player), Dirty = Inventory.dirty(player),
		Left = Inventory.weekLeft(player), Week = Config.Clean.Week, Log = log,
	}
end

local function atmOK(player)
	local atm = atmOf[player]
	return atm ~= nil and Use.alive(player) and not player:GetAttribute("Cuffed") and not player:GetAttribute("HandsUp")
		and not player:GetAttribute("Stunned") and not player:GetAttribute("InCar") and Use.near(player, atm, Config.PromptDistance + 3)
end

local function oneATM(atm)
	onUse(makePrompt(atm, "Use ATM", "ATM", 0, Enum.KeyCode.E), atm, function(player)
		atmOf[player] = atm
		Remotes.ATM:FireClient(player, atmState(player), true)
	end)
end

local function atmRemote()
	Security.on(Remotes.ATM, { rate = 3, burst = 6, types = { "string", "number" } }, function(player, what, amount)
		if not atmOK(player) then
			atmOf[player] = nil
			Remotes.ATM:FireClient(player, nil, false) -- walked off: the screen shuts
			return
		end
		amount = math.floor(math.clamp(amount, 0, 1e9))
		local said
		if what == "deposit" then
			local put, held = Inventory.deposit(player, amount > 0 and amount or nil)
			if held > 0 then -- past the week's dirty cash, the machine spits the rest back
				said = (put > 0 and dollars(put) .. " deposited. " or "") .. dollars(held) .. " returned: this account is over its weekly limit. Clean it first."
			elseif put > 0 then
				said = dollars(put) .. " deposited."
			else
				said = "No cash to deposit."
			end
		elseif what == "withdraw" then
			local got = Inventory.withdraw(player, amount)
			said = got > 0 and ("Take your cash: " .. dollars(got) .. ".") or "Insufficient funds."
		elseif what ~= "log" then
			return
		end
		Remotes.ATM:FireClient(player, atmState(player), false, said)
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		atmOf[player] = nil
	end)
end

-- Every cash machine in the city: the plaza's, and the ones CityBuilder.atms() put up (tag ATM).
local function setupATM()
	atmRemote()
	local done = {}
	local function add(atm)
		if not done[atm] and atm:IsA("BasePart") then
			done[atm] = true
			oneATM(atm)
		end
	end
	add(workspace:WaitForChild("ATM"))
	for _, atm in game:GetService("CollectionService"):GetTagged("ATM") do
		add(atm)
	end
end

-- Lefty, the Black Market dealer (DESIGN.md 12b item 8) ------------------------------
local NAME = "Lefty" -- what he goes by; Ramón Arriaga only if you ask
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
		dealerText(player, "It's Lefty. Somebody said you need something.")
		task.delay(2, function()
			dealerText(player, "Save this number. I don't stay in one spot. Text me when you need me.")
		end)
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
	local NAMES = { "Ramón. Ramón Arriaga. You ain't heard it from me.", "...Ramón Arriaga. Everybody else calls me Lefty. So do you." }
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
	onUse(Use.first(makePrompt(dealerPart, "See what he's got", NAME, 0.4, Enum.KeyCode.E)), dealerPart, function(player) -- (wins E over his sedan, parked right there)
		if cop(player) then
			return
		end
		local asks = {}
		for i, shelf in Config.GunsForSale do
			table.insert(asks, { tostring(i), shelf[1] .. "." })
		end
		table.insert(asks, { "name", "What's your real name?" })
		table.insert(asks, { "leave", "I'm good." })
		Dialog.open(player, dealerPart, NAME, LINES[math.random(#LINES)], asks, function(index)
			if index == "name" then
				Dialog.open(player, dealerPart, NAME, NAMES[math.random(#NAMES)], { { "leave", "Alright." } }, function() end)
				return
			end
			local shelf = Config.GunsForSale[tonumber(index)]
			local choices = {}
			for i = 2, #shelf do
				local kind = shelf[i]
				local gun = Items[kind]
				table.insert(choices, { kind, gun.Name .. ", $" .. commas(gun.Price) .. "   (" .. gun.Note .. ")" })
			end
			table.insert(choices, { "leave", "Not today." })
			Dialog.open(player, dealerPart, NAME, SHOW[math.random(#SHOW)], choices, function(kind)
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
	onUse(Use.first(makePrompt(dealerPart, "Buy rounds", NAME, 0.5, Enum.KeyCode.R)), dealerPart, function(player)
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
		Dialog.open(player, dealerPart, NAME, "Rounds for what?", choices, function(id)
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
		lantern.Parent = not currentSpot:GetAttribute("Lamp") and workspace or nil -- most spots have a lamp of their own
		lantern:PivotTo(currentSpot.CFrame * CFrame.new(-1.2, 0.07, -2.4) * CFrame.Angles(0, 0.5, 0))
		local park = currentSpot:GetAttribute("Car") -- where his car fits, trunk toward him
		if car then
			car.Parent = park and workspace or nil
			if park then
				car:PivotTo(park)
			end
		end
		Remotes.Waypoint:FireAllClients(nil, NAME) -- old directions are wrong now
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
		Remotes.Waypoint:FireClient(player, dealerPart.Position, NAME, nil, "light")
	end)
end

function World.init()

	setupATM()
	setupDealer()
end



return World
