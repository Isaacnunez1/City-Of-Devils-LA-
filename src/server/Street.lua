--[[
	Street: asking around. People on the sidewalk know things: who runs the
	block, where the shoes are, which shops pay. What they tell you depends on how
	they feel about the people in charge. If they like them, those people hear
	about you, with what you're wearing.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Remotes = require(script.Parent.Remotes)
local Corner = require(script.Parent.Corner)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Orgs = require(script.Parent.Orgs)
local People = require(script.Parent.People)
local Residents = require(script.Parent.Residents)
local Shops = require(script.Parent.Shops)
local Territory = require(script.Parent.Territory)
local Use = require(script.Parent.Use)

local Street = {}

Street.police = function() end -- (person, player) -> true if they answered a cop (Server.Badge)
Street.heard = function() end -- (player, org, kind, words, where) somebody told you something worth money (Server.Tips)

local rng = Random.new()
local quiet = {} -- [org id .. hood] = don't warn them again before this

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

-- What there is to know about a block, from what everybody knows to what gets people hurt.
-- tips[i] = { kind, words, where } when list[i] is worth money to another crew (Shared.Tips).
local function facts(hood, org)
	local list = { Orgs.name(org) .. " runs " .. hood .. ". Everybody knows that." }
	local tips = {}
	local holder = Corner.holder(hood)
	if holder then
		local spot = Corner.spot(hood)
		table.insert(list, "They got shoes up. " .. spot:GetAttribute("Address") .. ".")
		tips[#list] = { "Shoes", "Shoes up on " .. hood .. ", " .. spot:GetAttribute("Address") .. ".", spot.Position }
	end
	local paying, soonest
	for _, shop in Shops.all() do
		if shop.hood == hood and shop.payer == org.id then
			paying = paying and paying .. ", " .. shop.name or shop.name
			local due = Shops.due(shop)
			if due and (not soonest or due < soonest[1]) then
				soonest = { due, shop.name }
			end
		end
	end
	if paying then
		table.insert(list, "Who pays them? " .. paying .. ".")
		local minutes = math.ceil(soonest[1] / 60)
		table.insert(list, soonest[1] <= 0 and soonest[2] .. " got an envelope waiting right now."
			or ("Somebody picks up at %s in about %d minutes."):format(soonest[2], minutes))
		tips[#list] = { "Pickup", paying .. " pay them. " .. (soonest[1] <= 0 and "An envelope's waiting at " .. soonest[2] .. " right now."
			or ("Next pickup at %s in about %d minutes."):format(soonest[2], minutes)) }
	end
	local top
	for _, member in Orgs.here(org) do
		if not top or Orgs.rankOf(member) > Orgs.rankOf(top) then
			top = member
		end
	end
	for _, member in Orgs.here(org) do
		if member:GetAttribute("Home") then
			table.insert(list, "One of them stays at " .. member:GetAttribute("Home") .. ". You didn't hear it from me.")
			tips[#list] = { "Home", "One of them stays at " .. member:GetAttribute("Home") .. ".", member:GetAttribute("Home") }
			break
		end
	end
	if top then
		table.insert(list, top.DisplayName .. " calls it around here. " .. Looks.describe(top) .. ".")
		tips[#list] = { "Boss", top.DisplayName .. " calls it on " .. hood .. ". " .. Looks.describe(top) .. "." }
	end
	return list, tips
end

local function tipOff(org, hood, player, chance)
	local key = org.id .. hood
	if os.clock() < (quiet[key] or 0) then
		return
	end
	local _, corner = Corner.holder(hood)
	local posted = corner and corner.lookout and corner.lookout:alive()
	if not posted and rng:NextNumber() > chance then
		return
	end
	quiet[key] = os.clock() + 45
	local text = "Somebody's asking about you on " .. hood .. ". " .. Looks.describe(player) .. "."
	if posted then
		text = "Your lookout: " .. text
		Orgs.news(org, 6, text) -- straight to the top, whatever server they're in
	end
	for _, member in Orgs.here(org) do
		if not posted or Orgs.rankOf(member) < 6 then
			Remotes.notify(member, text)
		end
	end
end

-- How this block feels, when nobody runs it or your own people do.
local function aboutBlock(hood, org)
	if not org then
		local holder = Corner.holder(hood)
		return holder and "Nobody runs this. But somebody got shoes up on " .. Corner.spot(hood):GetAttribute("Address") .. "."
			or pick({ "Nobody runs " .. hood .. ". Not yet.", "This block? It's up for grabs.", "Ain't nobody in charge here. Feels like it, too." })
	end
	local fear, respect, hate = Territory.fear(org, hood), Territory.respect(org, hood), Territory.resentment(org, hood)
	return hate > 45 and "Everything's... fine. Please, I gotta go."
		or respect > 45 and "Y'all look out for us. I see anybody asking, you'll hear it."
		or fear > 45 and "I didn't see nothing. I never see nothing."
		or "It's quiet. People are still making up their minds about you."
end

-- told = what they've already said to you this time
local function talk(person, player, line, told)
	local hood = Hoods.at(person.root.Position)
	local place = Hoods.isBlock(person.root.Position) -- (the port is nobody's block)
	local org = place and Territory.owner(hood) or nil
	local mine = Orgs.of(player)
	local life = person.life -- nil = not from around here
	if player:GetAttribute("OnDuty") and Street.police(person, player) then
		task.delay(2.5, person.hold, person, false)
		return
	end
	told = told or { n = 0 }
	local function done()
		task.delay(1.5, person.hold, person, false)
	end
	local function chat(key) -- things you can say to anybody
		told[key] = true
		talk(person, player, key == "hey" and Residents.hey(life, player) or key == "news" and Residents.gossip(life, player) or aboutBlock(hood, org), told)
	end
	local choices = {}
	if life and not told.hey then
		table.insert(choices, { "hey", "How you doing?" })
	end
	if life and not told.news then
		table.insert(choices, { "news", "What's been going on?" })
	end

	if not org or org == mine then
		if not life then
			line = aboutBlock(hood, org)
		elseif place and not told.block then
			table.insert(choices, { "block", org and "How people feel about us?" or "Who runs this block?" })
		end
		if #choices == 0 then
			person:say(line)
			done()
			return
		end
		table.insert(choices, { "leave", "Leave" })
		Dialog.open(player, person.root, Residents.title(life, player), line or Residents.greet(life, player), choices, function(key)
			if person:alive() then
				chat(key)
			end
		end, done)
		return
	end

	if told.n == 0 and not told.asked then
		table.insert(choices, { "ask", "Who runs this block?" })
	end
	if not told.paid then
		table.insert(choices, { "pay", "Slip them $" .. Config.AskPrice })
	end
	if not told.scared then
		table.insert(choices, { "scare", "Scare it out of them" })
	end
	if #choices == 0 then
		person:say(line or "That's all I got.")
		done()
		return
	end
	table.insert(choices, { "leave", "Leave" })
	Dialog.open(player, person.root, life and Residents.title(life, player) or "Somebody from around here", line or life and Residents.greet(life, player) or "What you want?", choices, function(key)
		if Territory.owner(hood) ~= org or not person:alive() then
			return
		end
		if key == "hey" or key == "news" then
			return chat(key)
		end
		local fear, respect, hate = Territory.fear(org, hood), Territory.respect(org, hood), Territory.resentment(org, hood)
		local depth, chance = 0, respect / 100
		if key == "ask" then
			told.asked = true
			depth = 1 + hate / 30 - fear / 45 - respect / 60
		elseif key == "pay" then
			if not Inventory.takeCash(player, Config.AskPrice, "Asked around") then
				Remotes.notify(player, "You don't have that on you.")
				return talk(person, player, line, told)
			end
			told.paid = true
			depth = 3 + hate / 30 - respect / 40
			if life then
				Residents.feel(life, player, 5, 0)
			end
			chance *= 0.6
		else
			told.scared = true
			local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
			depth = (tool and tool:GetAttribute("IsGun") and 4.4 or 2.6) - fear / 40
			chance = math.max(chance, 0.25)
			if life then
				Residents.feel(life, player, -30, 35)
			end
			if mine then
				Territory.feel(mine, hood, 2, -1, 2)
			end
		end
		tipOff(org, hood, player, chance)
		local list, tips = facts(hood, org)
		local upTo = math.clamp(math.floor(depth + rng:NextNumber()), 0, #list)
		if upTo <= told.n then
			return talk(person, player, respect > 45 and "They look out for us. I ain't telling you nothing."
				or fear > 45 and "You trying to get me killed? I don't know nothing." or "I don't know nothing about that.", told)
		end
		local said = {}
		for i = math.max(told.n + 1, upTo - 1), upTo do
			table.insert(said, list[i])
			if tips[i] then
				Street.heard(player, org, tips[i][1], tips[i][2], tips[i][3])
			end
		end
		told.n = upTo
		talk(person, player, table.concat(said, " "), told)
	end, done)
end

function Street.init()
	People.onStroller = function(person)
		local busy = false
		local prompt = Use.prompt(person.root, "Talk", "", 0)
		prompt.MaxActivationDistance = 5
		Use.on(prompt, person.root, function(player)
			if person.held or busy or person.leaving or player:GetAttribute("Inside") then
				return
			end
			busy = true
			task.delay(3, function()
				busy = false
			end)
			person:hold(true)
			person:face(player.Character.HumanoidRootPart.Position)
			talk(person, player)
		end)
	end
end

return Street
