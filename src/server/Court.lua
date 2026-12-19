--[[
	Court: what it costs to get out of County, and who'll try to get you out (Cellblock.Court).
	- Bail goes by what they had on you (data.Wanted.C, how many times for each thing, kept by
	  Server.Wanted and copied into jail.Counts when you're caught). Killing a cop: no bail at all.
	- A lawyer, from the payphone or the release window: a free public defender, or two you pay from
	  the bank. Prices are different every time (jail.Quotes). It's a hearing some minutes later
	  (jail.Case = { Tier, T }, counted while you're inside): you walk, or they take some time off, or
	  nothing. Better lawyer, better odds; dead cops make it worse. Then nobody files for a while (jail.Again).
	- Somebody in your crew can pay for the good one, through Sal.
	Test hooks: Court.menu, Court.hear(player, "Win"|"Deal"|"Lose"), Court.state.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage.Shared.Cellblock).Court
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Jail = require(script.Parent.Jail)
local Moderation = require(script.Parent.Moderation)
local Orgs = require(script.Parent.Orgs)
local Phone = require(script.Parent.Phone)
local Remotes = require(script.Parent.Remotes)

local L = C.Lines

local Court = {}

local rng = Random.new()

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function comma(n)
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function about(seconds)
	local minutes = math.max(math.ceil(seconds / 60), 1)
	return minutes == 1 and "a minute" or minutes .. " minutes"
end

local function cops(jail)
	return jail.Counts and jail.Counts[C.Never] or 0
end

Jail.noBail = function(jail)
	return cops(jail) > 0
end

Jail.more = function(jail) -- on top of the bail for how badly they wanted you
	local sum = 0
	for kind, n in jail.Counts or {} do
		sum += (C.More[kind] or 0) * n
	end
	return math.min(sum, C.Most)
end

local function quotes(jail)
	if not jail.Quotes then
		jail.Quotes = {}
		for key, lawyer in C.Lawyers do
			jail.Quotes[key] = math.floor(rng:NextNumber(lawyer.Price[1], lawyer.Price[2]) / 50) * 50
		end
	end
	return jail.Quotes
end

local function file(player, jail, key)
	local lawyer = C.Lawyers[key]
	jail.Case = { Tier = key, T = rng:NextInteger(lawyer.Wait[1], lawyer.Wait[2]) }
	Moderation.log("Jail", "Hired " .. lawyer.Name, player)
end

function Court.menu(player, part)
	local jail = Jail.inside(player)
	if not jail then
		return
	end
	local line
	if jail.Case then
		line = L.Still:format(C.Lawyers[jail.Case.Tier].Name, about(jail.Case.T))
	elseif (jail.Again or 0) > 0 then
		line = L.Wait:format(about(jail.Again))
	end
	if line then
		Dialog.open(player, part, "Legal line", line, { { "leave", "Okay" } }, function() end)
		return
	end
	local price = quotes(jail)
	local choices = {}
	for _, key in C.Order do
		table.insert(choices, { key, C.Lawyers[key].Name .. (price[key] > 0 and ", $" .. comma(price[key]) or ", free") })
	end
	table.insert(choices, { "leave", "Hang up" })
	Dialog.open(player, part, "Legal line", L.Pick, choices, function(key)
		local lawyer = C.Lawyers[key]
		if not lawyer or Jail.inside(player) ~= jail then
			return
		end
		Dialog.open(player, part, lawyer.Name, lawyer.Says .. " (" .. lawyer.Odds .. ")", {
			{ "yes", price[key] > 0 and "Hire them, $" .. comma(price[key]) or "Take it" }, { "back", "Somebody else" }, { "leave", "Hang up" },
		}, function(answer)
			if answer == "back" then
				task.defer(Court.menu, player, part)
			elseif answer == "yes" and Jail.inside(player) == jail and not jail.Case then
				if price[key] > 0 and not Inventory.payBill(player, price[key], lawyer.Name .. ", attorney") then
					Remotes.notify(player, L.Broke:format(comma(price[key])))
					return
				end
				file(player, jail, key)
				Remotes.notify(player, L.Filed:format(lawyer.Name))
			end
		end)
	end)
end
Jail.court = Court.menu

-- The answer, on paper.
function Court.hear(player, how)
	local jail = Jail.inside(player)
	if not jail then
		return nil
	end
	local key = jail.Case and jail.Case.Tier or "Public"
	local lawyer = C.Lawyers[key]
	jail.Case = nil
	if not how then
		local odds = math.max(1 - cops(jail) * C.PerCop, C.Least)
		local roll = rng:NextNumber()
		how = roll < lawyer.Win * odds and "Win" or roll < (lawyer.Win + lawyer.Deal) * odds and "Deal" or "Lose"
	end
	local text
	if how == "Win" then
		text = pick(L.Win)
	elseif how == "Deal" then
		local off = jail.Left * rng:NextNumber(lawyer.Off[1], lawyer.Off[2])
		Jail.knock(player, off)
		text = pick(L.Deal):format(about(off))
	else
		text = pick(quotes(jail)[key] > 0 and L.LosePaid or L.Lose)
	end
	Moderation.log("Jail", "Hearing with " .. lawyer.Name .. ": " .. how, player)
	jail.Again = C.Again
	jail.Quotes = nil -- next time it's another price
	Jail.wake(player)
	Remotes.Mail:FireClient(player, { { L.Title, text .. "\n\n" .. lawyer.Name } })
	if how == "Win" then
		task.delay(6, function()
			if Jail.inside(player) == jail then
				Jail.freed(player, L.Out, "Your clothes and keys are at the property window.")
			end
		end)
	end
	return how
end

local function ready(player)
	if Jail.booking(player) or Dialog.talking(player) or not player.Character then
		return false
	end
	for _, name in { "InHole", "Visiting", "Transfer", "Downed", "KnockedOut", "Stunned", "HandsUp", "Booked", "OnScreen", "Escorted", "Showering" } do
		if player:GetAttribute(name) then
			return false
		end
	end
	return true
end

-- Sal: the good lawyer for somebody of yours who's in there.
Jail.hire = function(player, other)
	local jail = Jail.inside(other)
	if not jail then
		return
	elseif jail.Case or (jail.Again or 0) > 0 then
		Phone.text(player, "Bonds", L.CrewHas:format(other.DisplayName))
		return
	end
	local price = quotes(jail).Top
	if not Orgs.payFor(player, price, "A lawyer for " .. other.DisplayName) then
		Phone.text(player, "Bonds", L.CrewBroke:format(comma(price)))
		return
	end
	file(other, jail, "Top")
	Phone.text(player, "Bonds", L.CrewHired:format(other.DisplayName, comma(price)))
	Remotes.notify(other, L.Filed:format(C.Lawyers.Top.Name))
end

function Court.state(player)
	local jail = Jail.inside(player)
	return jail and { bail = Jail.bail(player) or "none", case = jail.Case and jail.Case.Tier .. " " .. jail.Case.T, again = jail.Again, counts = jail.Counts }
end

function Court.init()
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local jail = Jail.inside(player)
				if jail then
					if (jail.Again or 0) > 0 then
						jail.Again -= 1
					end
					if jail.Case then
						jail.Case.T = math.max(jail.Case.T - 1, 0)
						if jail.Case.T <= 0 and ready(player) then
							task.spawn(Court.hear, player)
						end
					end
				end
			end
		end
	end)
end

return Court
