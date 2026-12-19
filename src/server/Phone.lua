--[[
	Phone: who's in your contacts, texts from them, and the ready-made texts you
	can send back. Other systems add what a contact answers with Phone.onAsk.

	The gate (feature freeze, Dec 19): a phone that never shuts up is a phone nobody reads.
	  * Phone.text: an answer, or something about a job you already took. Always goes through.
	  * Phone.offer: somebody wants something from you out of nowhere. Only people you've met,
	    only once the first day's story is over (Server.Primer), never while you're busy, and
	    at most one every Config.Quiet.OfferEvery seconds, from everybody together. Returns
	    whether it went, so nobody starts an order you never heard about (Phone.ready asks first).
	  * Phone.deal: a buyer asks if you have what they need, with a yes and a no under it. Nothing
	    starts until you say yes; say no (or never answer) and they leave you alone until you text them.
	  * Phone.later: worth knowing, not worth interrupting. Waits until your hands are free.
	  * Phone.news: a line at the top of the screen about something around you. Dropped when busy.
	A system that gives the player a job adds a check to Phone.working: fn(player) -> true while on it.
]]

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local Data = require(script.Parent.Data)
local Security = require(script.Parent.Security)

local Phone = {}

local Q = Config.Quiet
local last = {} -- [player] = when the last text of any kind came
local offered = {} -- [player] = when the last offer came
local newsAt = {} -- [player] = when the last bit of news came
local taken = {} -- [player] = the last time they were in the middle of something
local busyAt = {} -- [player] = the last time they were in the middle of something, or on a job
local waiting = {} -- [player] = { { contact, text, key, till, story } } texts for when their hands are free

local handlers = {} -- [contact] = function(player, index)
local lastText = {} -- [player] = { [contact] = time }

local function publish(player)
	local data = Data.get(player)
	local known = {}
	for contact in data and data.Contacts or {} do
		if Config.Contacts[contact] then
			table.insert(known, contact)
		end
	end
	table.sort(known)
	player:SetAttribute("Contacts", table.concat(known, ","))
end

function Phone.has(player, contact)
	local data = Data.get(player)
	return data ~= nil and data.Contacts[contact] == true
end

function Phone.text(player, contact, text)
	if player.Parent then
		last[player] = os.clock()
		Remotes.PhoneMessage:FireClient(player, contact, text)
	end
end

-- The gate ------------------------------------------------------------------------------------
Phone.working = {} -- fn(player) -> true while they're on a job somebody gave them
Phone.settled = function() -- is their first day's story over? (Server.Primer)
	return true
end

local TAKEN = { -- attributes that mean: not now
	"Jailed", "NoPhone", "Booked", "OnDuty", "Downed", "KnockedOut", "Stunned", "HandsUp", "HeldUp", "InCar", "Boarding",
	"Flying", "Hauling", "Transfer", "OnLine", "Visiting", "InMenu",
}

-- In the middle of something: a fight, a screen, a car, cops. The word for it, or nil. except = one that doesn't count.
function Phone.occupied(player, except)
	for _, name in TAKEN do
		if name ~= except and player:GetAttribute(name) then
			return name
		end
	end
	if (player:GetAttribute("Wanted") or 0) > 0 then
		return "Wanted"
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return "Dead"
	end
	return require(script.Parent.Combat).inCombat(player) and "Fight" or nil
end

-- That, or on a job.
function Phone.busy(player)
	local why = Phone.occupied(player)
	if why then
		return why
	elseif player:GetAttribute("Job") or player:GetAttribute("Heist") then
		return "Job"
	end
	for _, check in Phone.working do
		if check(player) then
			return "Work"
		end
	end
	return nil
end

-- Could somebody they know ask them for something right now?
function Phone.ready(player, contact)
	local now = os.clock()
	return Data.get(player) ~= nil and Phone.has(player, contact) and Phone.settled(player)
		and now - (offered[player] or now) >= Q.OfferEvery
		and now - (last[player] or 0) >= Q.Between
		and #(waiting[player] or {}) == 0
		and Phone.busy(player) == nil and now - (busyAt[player] or 0) >= Q.Settle
end

function Phone.offer(player, contact, text)
	if not Phone.ready(player, contact) then
		return false
	end
	offered[player] = os.clock()
	Phone.text(player, contact, text)
	return true
end

-- Questions with two buttons (Client.Phone draws them) ----------------------------------------------
local asking = {} -- [player] = { [contact] = { id, reply, till } }

function Phone.asking(player, contact)
	return (asking[player] or {})[contact] ~= nil
end

local function settle(player, contact, answer, words)
	local ask = (asking[player] or {})[contact]
	if ask then
		asking[player][contact] = nil
		Remotes.Offer:FireClient(player, "gone", ask.id, words)
		ask.reply(answer)
	end
end

-- What they tapped. Returns false if it isn't one of ours (Server.Deliveries has its own).
function Phone.answer(player, what, id)
	for contact, ask in asking[player] or {} do
		if ask.id == id then
			settle(player, contact, what == "accept" and "yes" or "no", what == "accept" and "You said yes." or "You said no.")
			return true
		end
	end
	return false
end

-- t = what's saved about them: Off (don't ask again), Miss (questions nobody answered), Next.
-- card = { Title, Note, Yes, No }. every = { least, most } seconds until they ask again. start() runs on a yes.
-- asked = you texted them first, so it goes through the gate.
function Phone.deal(player, contact, t, text, card, every, start, asked)
	if not asking[player] or Phone.asking(player, contact) or not asked and (t.Off or not Phone.ready(player, contact)) then
		return false
	end
	if asked then
		t.Off, t.Miss = nil, nil
	else
		offered[player] = os.clock()
	end
	Phone.text(player, contact, text)
	local ask = { id = HttpService:GenerateGUID(false), till = os.clock() + Config.Wholesale.Answer }
	function ask.reply(answer)
		if answer == "yes" then
			t.Miss = nil
			start()
			return
		end
		t.Next = os.time() + math.random(every[1], every[2])
		if answer == "no" then
			t.Off = true
			Phone.text(player, contact, "Alright. Text me when you got some.")
		else
			t.Miss = (t.Miss or 0) + 1
			t.Off = t.Miss >= Config.Wholesale.Miss or nil
		end
	end
	asking[player][contact] = ask
	Remotes.Offer:FireClient(player, "ask", ask.id, { Contact = contact, Title = card.Title, Note = card.Note, Yes = card.Yes, No = card.No })
	return true
end

-- key: a newer one with the same key takes its place. story = part of the first day: it can come while
-- they're on a job (that's usually what it's about), just not in the middle of a fight or a screen.
function Phone.later(player, contact, text, key, story)
	local list = waiting[player]
	if not list then
		return
	end
	for i = #list, 1, -1 do
		if key and list[i].key == key then
			table.remove(list, i)
		end
	end
	table.insert(list, story and 1 or #list + 1, { contact = contact, text = text, key = key, till = os.clock() + Q.Stale, story = story })
end

function Phone.forget(player, key) -- it doesn't matter anymore
	local list = waiting[player] or {}
	for i = #list, 1, -1 do
		if list[i].key == key then
			table.remove(list, i)
		end
	end
end

function Phone.news(player, text)
	local now = os.clock()
	if Phone.settled(player) and Phone.occupied(player) == nil and now - (newsAt[player] or 0) >= Q.NewsEvery then
		newsAt[player] = now
		Remotes.notify(player, text)
		return true
	end
	return false
end

local function watch(player, now)
	for contact, ask in asking[player] or {} do
		if now > ask.till then
			settle(player, contact, "none", "You didn't answer.")
		end
	end
	local list = waiting[player]
	if not list then
		return
	end
	if Phone.occupied(player) then
		taken[player], busyAt[player] = now, now
		return
	elseif Phone.busy(player) then
		busyAt[player] = now
	end
	for i, note in list do
		if now > note.till and not note.story then
			table.remove(list, i)
			return
		end
		local since = math.max(taken[player] or 0, last[player] or 0)
		if now - since >= (note.story and Q.Story or Q.Between) and (note.story or Phone.settled(player)) then
			table.remove(list, i)
			Phone.text(player, note.contact, note.text)
			return
		end
	end
end

-- Saves a number. Returns true if it's new.
function Phone.add(player, contact)
	local data = Data.get(player)
	if not data or data.Contacts[contact] then
		return false
	end
	data.Contacts[contact] = true
	publish(player) -- (no notice: whoever it is texts you right after)
	return true
end

function Phone.remove(player, contact)
	local data = Data.get(player)
	if data and data.Contacts[contact] then
		data.Contacts[contact] = nil
		publish(player)
	end
end

function Phone.onAsk(contact, handler)
	handlers[contact] = handler
end

function Phone.handlerOf(contact) -- so another module can add to a contact's answers
	return handlers[contact]
end

function Phone.setup(player)
	publish(player)
	waiting[player] = {}
	asking[player] = {}
	offered[player] = os.clock() - Q.OfferEvery + Q.FirstOffer -- a moment to look around first
	newsAt[player] = os.clock()
end

function Phone.cleanup(player)
	for _, list in { lastText, last, offered, newsAt, taken, busyAt, waiting, asking } do
		list[player] = nil
	end
end

function Phone.state(player) -- test hook
	local now = os.clock()
	return ("busy %s, settled %s, last text %.0fs ago, last offer %.0fs ago, %d waiting"):format(tostring(Phone.busy(player)), tostring(Phone.settled(player)),
		now - (last[player] or 0), now - (offered[player] or 0), #(waiting[player] or {}))
end

function Phone.init()
	-- Which screen is open is only known on their device. The worst a lie does is keep their own phone quiet.
	Security.on(Remotes.Screen, { rate = 6, burst = 20, types = { "boolean" } }, function(player, open)
		player:SetAttribute("InMenu", open or nil)
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				local ok, problem = pcall(watch, player, now)
				if not ok then
					warn("Phone: " .. tostring(problem))
				end
			end
		end
	end)
	Security.on(Remotes.PhoneAsk, { rate = 1, burst = 4, types = { "string", "number" } }, function(player, contact, index)
		local info = Config.Contacts[contact]
		if player:GetAttribute("NoPhone") or not info or not info.Asks[index] or not handlers[contact] or not Phone.has(player, contact) then
			return
		end
		local mine = lastText[player] or {}
		lastText[player] = mine
		local now = os.clock()
		if mine[contact] and now - mine[contact] < Config.TextCooldown - 0.5 then
			return
		end
		mine[contact] = now
		task.wait(Config.TextReplySeconds)
		if player.Parent then
			handlers[contact](player, index)
		end
	end)
end

return Phone
