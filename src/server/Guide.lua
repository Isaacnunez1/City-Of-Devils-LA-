--[[
	Guide: decides what each player should do next and sends it to their
	screen (title, short explanation, a marker in the world, progress).

	New players get 6 steps: pick up a box -> deliver it -> bank the cash ->
	save up -> find the Black Market -> text him. After that the guide keeps
	suggesting the next useful thing, so nobody is ever left wondering.

	It only READS the game's state, so it can't get stuck: die, rejoin or do
	things out of order, and it simply shows what makes sense now.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Remotes = require(script.Parent.Remotes)
local Data = require(script.Parent.Data)
local Death = require(script.Parent.Death)
local World = require(script.Parent.World)

local Guide = {}

local STEPS = 6
local MILESTONES = { 500, 1000, 2500, 5000, 10000, 25000, 50000, 100000 }

local lastKey = {} -- [player] = what we sent last, so we only send changes

local function place(name)
	local part = workspace:FindFirstChild(name)
	return part and part.Position
end

local function objective(player, data)
	local cash, bank = data.Cash, data.Bank
	local total = cash + bank
	local price = Items.Pistol.Price
	local done = data.Guide
	local carrying = player:GetAttribute("CarryingBox") == true
	local hasContact = data.Contacts.BlackMarket == true

	-- Your own body, with your stuff still on it, beats everything else.
	local body = Death.ownBody(player)
	if body then
		return {
			Id = "Body",
			Title = "Get your stuff back",
			Detail = "Everything you carried is still on your body. {hold} to search it before somebody else does.",
			Target = body.Position,
			Label = "Your body",
			Seconds = body.Seconds,
		}
	end

	if carrying then
		return {
			Id = "Deliver",
			Step = not done.Delivered and 2 or (not hasContact and 4) or nil,
			Title = "Deliver the box",
			Detail = "Take it to the Diablo Freight drop-off. {press} there to get paid $" .. Config.JobPay .. ".",
			Target = place("JobDropoff"),
			Label = "Drop-off",
		}
	end

	if not hasContact then
		if not done.Delivered and total < price then
			return {
				Id = "FirstBox",
				Step = 1,
				Title = "Make your first money",
				Detail = "You're broke. Go to the Rust St warehouse and {pressLower} to pick up a box.",
				Target = place("JobPickup"),
				Label = "Pick up a box",
			}
		elseif not done.Banked and cash > 0 and total < price then
			return {
				Id = "FirstBank",
				Step = 3,
				Title = "Put your cash in the bank",
				Detail = "If you die, you lose all the cash you carry. Money in the bank is safe. {hold} at the ATM to deposit.",
				Target = place("ATM"),
				Label = "ATM",
			}
		elseif total < price then
			return {
				Id = "Save",
				Step = 4,
				Title = "Save $" .. price .. " for a piece",
				Detail = "Keep running boxes. Stop at the ATM on the way back so you never carry too much.",
				Target = place("JobPickup"),
				Label = "Pick up a box",
				Progress = total,
				Goal = price,
			}
		elseif cash < price then
			return {
				Id = "Withdraw",
				Step = 5,
				Title = "Take out $" .. price,
				Detail = "The Black Market only takes cash. {withdraw} at the ATM to take out $" .. Config.WithdrawAmount .. " at a time.",
				Target = place("ATM"),
				Label = "ATM",
				Progress = cash,
				Goal = price,
			}
		end
		local hint = World.dealerHint()
		return {
			Id = "FindDealer",
			Step = 5,
			Title = "Find the Black Market dealer",
			Detail = "Word is a guy in a black hoodie sells unmarked pieces " .. hint.Text
				.. ". Careful: buying ends your new-player protection.",
			Target = hint.Area,
			Label = "Search around here",
			Radius = 45,
		}
	end

	if not done.Texted then
		return {
			Id = "Text",
			Step = 6,
			Title = "Text the Black Market",
			Detail = "He moves around, but you have his number now. {phone}, tap Black Market and ask where he is.",
		}
	end

	-- Free play ----------------------------------------------------------------
	if #data.Weapons == 0 and cash >= price then
		return {
			Id = "Rebuy",
			Title = "Get a new piece",
			Detail = "You're walking around unarmed. {phone} and text the Black Market to find him.",
		}
	elseif cash >= Config.GuideBankAt then
		return {
			Id = "Bank",
			Title = "Bank your cash",
			Detail = "You're carrying $" .. cash .. ". Anyone who drops you takes all of it.",
			Target = place("ATM"),
			Label = "ATM",
		}
	end
	local goal = MILESTONES[#MILESTONES]
	for _, amount in MILESTONES do
		if bank < amount then
			goal = amount
			break
		end
	end
	if bank >= goal then
		return {
			Id = "Top",
			Title = "Run the city",
			Detail = "You've got serious money. Protect it, and watch your back.",
		}
	end
	return {
		Id = "Stack",
		Title = "Stack $" .. goal .. " in the bank",
		Detail = "Run boxes, or take cash off people who carry too much. Then bank it.",
		Target = place("JobPickup"),
		Label = "Pick up a box",
		Progress = bank,
		Goal = goal,
	}
end

local function update(player)
	local data = Data.get(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not data or not humanoid then
		return
	end
	local goal = humanoid.Health > 0 and objective(player, data) or nil
	local key = "none"
	if goal then
		key = table.concat({
			goal.Id, goal.Title, goal.Detail, tostring(goal.Target),
			tostring(goal.Step), tostring(goal.Progress),
		}, "|")
	end
	if lastKey[player] == key then
		return
	end
	lastKey[player] = key
	if goal and goal.Step then
		goal.Steps = STEPS
	end
	Remotes.Objective:FireClient(player, goal)
end

-- Shown once, the first time you ever play.
function Guide.welcome(player)
	local data = Data.get(player)
	if not data or data.Guide.Welcomed then
		return
	end
	data.Guide.Welcomed = true
	Remotes.big(player, "Welcome to Los Diablos", "You start with nothing. Follow the yellow marker.")
end

function Guide.init()
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(update, player)
				if not ok then
					warn("Guide error: " .. tostring(err))
				end
			end
		end
	end)
end

function Guide.cleanup(player)
	lastKey[player] = nil
end

return Guide
