--[[
	War: what organizations are to each other. Numbers are in Config.War.

	  street = a war in this server only. An acting boss can start one, if they got hit first.
	  war    = in every server. Kingpin or Underboss.
	  kos    = on sight: everybody, everywhere, and they're marked. Kingpin only, costs Vault money.
	  peace  = a deal both sides said yes to: no taking each other's blocks for a while.
	  ally   = both said yes: allies don't stop a claim, and they hear it when you call for backup.
	  over   = somebody called it off.

	Both organizations keep the same note about each other in record.Ties, and the newest
	note counts. So if one of the two saves fails, the other one still decides, and it
	gets copied over the next time both are in one server.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Looks = require(script.Parent.Looks)
local Orgs = require(script.Parent.Orgs)
local OrgStore = require(script.Parent.OrgStore)
local Remotes = require(script.Parent.Remotes)
local Reputation = require(script.Parent.Reputation)

local War = {}

local RULES = Config.War
local KINGPIN, UNDERBOSS = 7, 6
local acts, money = Orgs.acts, Orgs.money

local street = {} -- [pair] = { F = who started it, N = { [id] = name } }
local heat = {} -- [pair] = { { by = org id, at } }: who dropped who lately
local counted = {} -- [killer|victim] = when that counts again

local function pairOf(a, b)
	return a < b and a .. "|" .. b or b .. "|" .. a
end

-- What they are to each other -----------------------------------------------------------
local function newest(a, b)
	if not a or b and b.T > a.T then
		return b
	end
	return a
end

local function alive(tie)
	if not tie or tie.S == "over" or tie.S == "peace" and os.time() - tie.T > RULES.Truce then
		return nil
	end
	return tie
end

-- org = somebody who's here. id = anybody. Returns the state and the note.
local function between(org, id)
	local other = Orgs.byId(id)
	local tie = alive(newest(org.record.Ties[id], other and other.record.Ties[org.id]))
	if not tie and street[pairOf(org.id, id)] then
		return "street", street[pairOf(org.id, id)]
	end
	return tie and tie.S, tie
end

local FIGHTING = { street = true, war = true, kos = true }

function War.state(a, b) -- two organizations
	return a and b and a ~= b and (between(a, b.id)) or nil
end

function War.fighting(a, b)
	return FIGHTING[War.state(a, b) or ""] == true
end

-- Blocks you gave your word on.
function War.offLimits(org, owner)
	local state = War.state(org, owner)
	return state == "peace" or state == "ally"
end

local function friends(org)
	local list = {}
	for id in org.record.Ties do
		local other = Orgs.byId(id)
		if other and War.state(org, other) == "ally" then
			table.move(Orgs.here(other), 1, #Orgs.here(other), #list + 1, list)
		end
	end
	return list
end

-- Writing it down -------------------------------------------------------------------------
-- rule(record) like OrgStore.write, for an organization that may not be in this server.
local function change(id, rule)
	local org = Orgs.byId(id)
	if org and not org.loading then
		return Orgs.write(org, rule)
	end
	return OrgStore.touch(id, rule)
end

local function setTie(record, id, tie)
	local old = record.Ties[id]
	if old and old.T > tie.T then
		return
	end
	record.Ties[id] = tie
	if tie.S ~= "peace" and tie.S ~= "ally" and not FIGHTING[old and old.S or ""] then
		record.Score[id] = nil -- a new war starts at zero
	end
	for i = #record.Offers, 1, -1 do
		if record.Offers[i].From == id then
			table.remove(record.Offers, i)
		end
	end
	local oldest, count = nil, 0
	for other, entry in record.Ties do -- forget what's over
		count += 1
		if not alive(entry) and other ~= id and (not oldest or entry.T < record.Ties[oldest].T) then
			oldest = other
		end
	end
	if count > RULES.MaxTies and oldest then
		record.Ties[oldest], record.Score[oldest] = nil, nil
	end
end

-- The same note for both sides. names = { [id] = name }
local function note(state, from, a, b, aName, bName, latest)
	local T = math.max(os.time(), latest and latest.T and latest.T + 1 or 0)
	return { S = state, F = from, T = T, N = bName }, { S = state, F = from, T = T, N = aName }
end

local function rankIn(record, player)
	local me = record.Members["u" .. player.UserId]
	return me and me.R or 0
end

-- "Who": an ID of somebody you know about, somebody here, or a name typed in.
local function find(org, who)
	if who == org.id then
		return nil
	end
	local here, tie = Orgs.byId(who), org.record.Ties[who]
	if here or tie then
		return who, here and Orgs.name(here) or tie.N
	end
	local id, name = OrgStore.find(who)
	if id and id ~= org.id then
		return id, name
	end
	return nil
end

local function mine(player)
	local org = Orgs.of(player)
	return org, Orgs.rankOf(player)
end

-- Starting it -------------------------------------------------------------------------------
local function hitBy(org, id) -- did they drop one of yours lately
	for _, hit in heat[pairOf(org.id, id)] or {} do
		if hit.by == id and os.clock() - hit.at < RULES.HeatSeconds then
			return true
		end
	end
	return false
end

local waiting = {} -- [org id] = when they can start another one

function acts.declare(player, who)
	local org, rank = mine(player)
	if not org then
		return
	end
	local boss = org.acting == player
	if rank < UNDERBOSS and not boss then
		return "That's not your call."
	end
	local id, name = find(org, who)
	if not id then
		return "Nobody runs under that name."
	end
	local state, tie = between(org, id)
	if state == "ally" then
		return "They're with you. Cut them off first."
	elseif state == "peace" then
		return "You gave your word. Wait until the deal runs out."
	elseif state == "war" or state == "kos" then
		return "You're already at war with them."
	end
	local us = Orgs.name(org)
	if os.clock() < (waiting[org.id] or 0) then
		return "One at a time. Give it ten minutes."
	end
	if rank < UNDERBOSS then -- this server only
		if state == "street" then
			return "You're already at war with them."
		elseif not hitBy(org, id) then
			return "They didn't touch you. Only the top can start one."
		end
		waiting[org.id] = os.clock() + 600
		street[pairOf(org.id, id)] = { F = org.id }
		for _, side in { org, Orgs.byId(id) } do
			for _, other in Orgs.here(side) do
				Remotes.notify(other, side == org and "It's war with " .. name .. ". Here, for now." or us .. " is coming for you. Watch your back.")
			end
		end
		require(script.Parent.Radio).news("Two crews are going at it again. If you hear shots, get inside.")
		return
	end
	local ours, theirs = note("war", org.id, org.id, id, us, name, org.record.Ties[id])
	local ok, why = Orgs.write(org, function(record)
		if rankIn(record, player) < UNDERBOSS then
			return false, "That's not your call."
		end
		setTie(record, id, ours)
		OrgStore.log(record, player.DisplayName, "went to war with " .. name)
		return true
	end)
	if not ok then
		return why == "error" and "Didn't go through. Try again." or why
	end
	waiting[org.id] = os.clock() + 600
	street[pairOf(org.id, id)] = nil
	change(id, function(record)
		setTie(record, org.id, theirs)
		OrgStore.log(record, us, "went to war with you")
		return true
	end)
	Orgs.tellId(org.id, 1, "We're at war with " .. name .. ".")
	Orgs.tellId(id, 1, us .. " declared war on us.")
end

-- On sight: everybody, in every server.
function acts.kos(player, who)
	local org, rank = mine(player)
	if not org or rank < KINGPIN then
		return org and "Only the Kingpin can do that."
	end
	local id, name = find(org, who)
	if not id then
		return "Nobody runs under that name."
	end
	local state = between(org, id)
	if state == "ally" or state == "peace" then
		return "You gave your word."
	elseif state == "kos" then
		return "The word's already out."
	end
	local us = Orgs.name(org)
	local ours, theirs = note("kos", org.id, org.id, id, us, name, org.record.Ties[id])
	local ok, why = Orgs.write(org, function(record)
		if rankIn(record, player) < KINGPIN then
			return false, "Only the Kingpin can do that."
		end
		local left = RULES.KosWait - (os.time() - (record.KosAt or 0))
		if left > 0 then
			return false, ("You did that not long ago. Wait %d more hours."):format(math.ceil(left / 3600))
		elseif record.Vault < RULES.KosPrice then
			return false, "It takes " .. money(RULES.KosPrice) .. " from the Vault. You're short."
		end
		record.Vault -= RULES.KosPrice
		record.KosAt = os.time()
		setTie(record, id, ours)
		OrgStore.log(record, player.DisplayName, "put the word out on " .. name .. ", " .. money(RULES.KosPrice))
		return true
	end)
	if not ok then
		return why == "error" and "Didn't go through. Try again." or why
	end
	street[pairOf(org.id, id)] = nil
	change(id, function(record)
		setTie(record, org.id, theirs)
		OrgStore.log(record, us, "put the word out on all of you")
		return true
	end)
	Orgs.tellId(org.id, 1, "Everybody with " .. name .. ". Everywhere. Boss's orders.", us)
	Orgs.tellId(id, 1, us .. " put the word out on every one of you. In every server.", name)
end

-- Ending it ------------------------------------------------------------------------------------
-- The side that started it can just stop. An alliance, either side can walk out of.
function acts.calloff(player, id)
	local org, rank = mine(player)
	if not org then
		return
	end
	local state, tie = between(org, id)
	if not state or state == "peace" then
		return
	end
	local us, name = Orgs.name(org), tie.N or Orgs.byId(id) and Orgs.name(Orgs.byId(id)) or "them"
	if tie == org.record.Ties[id] or not org.record.Ties[id] then
		name = Orgs.byId(id) and Orgs.name(Orgs.byId(id)) or name
	else
		name = org.record.Ties[id].N
	end
	if state ~= "ally" and tie.F ~= org.id then
		return "They started it. Offer them a deal."
	end
	if state == "street" then
		if org.acting ~= player and rank < UNDERBOSS then
			return "That's not your call."
		end
		street[pairOf(org.id, id)] = nil
		Orgs.news(org, 1, "It's over with " .. name .. ".")
		Orgs.tellId(id, 1, us .. " backed off.")
		return
	end
	local need = state == "kos" and KINGPIN or UNDERBOSS
	if rank < need then
		return "That's not your call."
	end
	local ours, theirs = note("over", org.id, org.id, id, us, name, tie)
	local ok, why = Orgs.write(org, function(record)
		if rankIn(record, player) < need then
			return false, "That's not your call."
		end
		setTie(record, id, ours)
		OrgStore.log(record, player.DisplayName, state == "ally" and "cut off " .. name or "called it off with " .. name)
		return true
	end)
	if not ok then
		return why == "error" and "Didn't go through. Try again." or why
	end
	change(id, function(record)
		setTie(record, org.id, theirs)
		return true
	end)
	Orgs.tellId(org.id, 1, state == "ally" and "We're not with " .. name .. " anymore." or "It's over with " .. name .. ".")
	Orgs.tellId(id, 1, us .. (state == "ally" and " isn't with you anymore." or " backed off."))
end

-- Deals: peace (even, or with money on it) and alliances. Both sides have to say yes.
local TERMS = { even = 0, wepay = 1, theypay = -1 } -- 1 = the one who offers pays

-- Who can sign: once the word is out, only the Kingpin who put it out can take it back.
local function canSign(org, rank, state, tie)
	return rank >= (state == "kos" and tie.F == org.id and KINGPIN or UNDERBOSS)
end

local nextOffer = {} -- [from|to] = when

local function offer(player, id, kind, pay)
	local org, rank = mine(player)
	if not org then
		return
	end
	local state, tie = between(org, id)
	if not canSign(org, rank, state, tie) then
		return "That's not your call."
	end
	if kind == "peace" and not FIGHTING[state or ""] then
		return "You're not at war with them."
	elseif kind == "ally" and state and state ~= "peace" then
		return state == "ally" and "They're already with you." or "You're at war with them."
	end
	if pay > 0 and org.record.Vault < pay then
		return "The Vault's short."
	end
	local us = Orgs.name(org)
	if os.clock() < (nextOffer[org.id .. "|" .. id] or 0) then
		return "You just asked them. Give it a minute."
	end
	nextOffer[org.id .. "|" .. id] = os.clock() + 60
	local ok, why = change(id, function(record)
		for i = #record.Offers, 1, -1 do
			if record.Offers[i].From == org.id or os.time() - record.Offers[i].T > RULES.OfferSeconds then
				table.remove(record.Offers, i)
			end
		end
		if #record.Offers >= 10 then
			return false, "They're not taking calls."
		end
		table.insert(record.Offers, { Id = HttpService:GenerateGUID(false), K = kind, From = org.id, N = us, P = pay, T = os.time() })
		return true
	end)
	if not ok then
		return why == "gone" and "They're done. Nobody left." or why == "error" and "Didn't go through. Try again." or why
	end
	Orgs.tellId(id, UNDERBOSS, us .. (kind == "ally" and " wants to work with you." or " wants to make a deal.") .. " Check your phone.")
	return "They got the offer."
end

function acts.peace(player, value) -- "id|terms"
	local id, terms = table.unpack(value:split("|"))
	local way = TERMS[terms or ""]
	return way and offer(player, id, "peace", way * RULES.PeaceMoney) or nil
end

function acts.ally(player, who)
	local org = Orgs.of(player)
	local id = org and find(org, who)
	if not id then
		return org and "Nobody runs under that name."
	end
	return offer(player, id, "ally", 0)
end

local function offerIn(record, offerId)
	for i, entry in record.Offers do
		if entry.Id == offerId then
			return entry, i
		end
	end
	return nil
end

function acts.nodeal(player, offerId)
	local org = Orgs.of(player)
	if not org then
		return
	end
	local from
	local ok, why = Orgs.write(org, function(record)
		local entry, index = offerIn(record, offerId)
		if not entry or rankIn(record, player) < UNDERBOSS then
			return false, "That offer's gone."
		end
		from = entry.From
		table.remove(record.Offers, index)
		return true
	end)
	if ok then
		Orgs.tellId(from, UNDERBOSS, Orgs.name(org) .. " said no.")
		return
	end
	return why
end

function acts.deal(player, offerId)
	local org, rank = mine(player)
	local entry = org and offerIn(org.record, offerId)
	if not entry or rank < UNDERBOSS or os.time() - entry.T > RULES.OfferSeconds then
		return "That offer's gone."
	end
	local id, kind, pay = entry.From, entry.K, entry.P
	local state, tie = between(org, id)
	if not canSign(org, rank, state, tie) then
		return "The Kingpin put the word out. Only they can take it back."
	end
	if kind == "peace" and not FIGHTING[state or ""] or kind == "ally" and FIGHTING[state or ""] then
		return "That offer's gone."
	end
	local us, name = Orgs.name(org), entry.N
	local ours, theirs = note(kind, id, org.id, id, us, name, newest(org.record.Ties[id], tie and tie.T and tie))
	local amount = math.abs(pay)
	local word = kind == "ally" and "made an alliance with " or "made peace with "

	local function we(record)
		if not offerIn(record, offerId) or rankIn(record, player) < UNDERBOSS then
			return false, "That offer's gone."
		elseif pay < 0 and record.Vault < amount then
			return false, "The Vault's short."
		end
		record.Vault += pay
		setTie(record, id, ours)
		OrgStore.log(record, player.DisplayName, word .. name .. (pay > 0 and ", they paid " .. money(amount) or pay < 0 and ", for " .. money(amount) or ""))
		return true
	end
	local function they(record)
		if pay > 0 and record.Vault < amount then
			return false, "They can't pay it."
		end
		record.Vault -= pay
		setTie(record, org.id, theirs)
		OrgStore.log(record, us, "took the deal" .. (pay > 0 and " for " .. money(amount) or pay < 0 and " and paid " .. money(amount) or ""))
		return true
	end
	-- whoever pays goes first, so nobody gets money that wasn't there
	local ok, why
	if pay > 0 then
		ok, why = change(id, they)
		if ok then
			ok, why = Orgs.write(org, we)
			if not ok then
				change(id, function(record)
					record.Vault += amount
					return true
				end)
			end
		end
	else
		ok, why = Orgs.write(org, we)
		if ok then
			local sent, reason = change(id, they)
			if not sent and amount > 0 and reason ~= "gone" then
				Orgs.write(org, function(record)
					record.Vault += amount
					return true
				end)
			end
		end
	end
	if not ok then
		return why == "error" and "Didn't go through. Try again." or why == "gone" and "They're done. Nobody left." or why
	end
	street[pairOf(org.id, id)], heat[pairOf(org.id, id)] = nil, nil
	if kind == "ally" then
		Orgs.tellId(org.id, 1, name .. " is with us now. Leave their people alone.")
		Orgs.tellId(id, 1, us .. " is with us now. Leave their people alone.")
	else
		Orgs.tellId(org.id, 1, "It's over with " .. name .. ". Stay off their blocks.")
		Orgs.tellId(id, 1, "It's over with " .. us .. ". Stay off their blocks.")
	end
end

-- Bodies ----------------------------------------------------------------------------------------
function War.onDeath(victim, _, killer)
	if not killer or killer == victim or not killer.Parent then
		return
	end
	local ours, theirs = Orgs.of(killer), Orgs.of(victim)
	if not ours or not theirs or ours == theirs then
		return
	end
	local pair, now = pairOf(ours.id, theirs.id), os.clock()
	local who = killer.UserId .. "|" .. victim.UserId
	if now < (counted[who] or 0) then
		return
	end
	counted[who] = now + RULES.SamePair
	local state = War.state(ours, theirs)
	if FIGHTING[state or ""] then
		Orgs.nudge(ours, "Score", theirs.id, "K", 1)
		Orgs.nudge(theirs, "Score", ours.id, "D", 1)
		return
	elseif state == "ally" then
		Orgs.news(theirs, UNDERBOSS, killer.DisplayName .. " from " .. Orgs.name(ours) .. " dropped " .. victim.DisplayName .. ". They're supposed to be with us.")
		return
	end
	local list = heat[pair] or {}
	heat[pair] = list
	for i = #list, 1, -1 do
		if now - list[i].at > RULES.HeatSeconds then
			table.remove(list, i)
		end
	end
	table.insert(list, { by = ours.id, at = now })
	if #list == RULES.HeatKills then
		for _, side in { { ours, theirs }, { theirs, ours } } do
			Orgs.news(side[1], 1, ("This thing with %s is turning into a war. %d down so far."):format(Orgs.name(side[2]), #list))
		end
	elseif state == nil then
		Orgs.news(theirs, 1, Orgs.name(ours) .. " dropped " .. victim.DisplayName .. ".")
	end
end

-- What the phone shows ------------------------------------------------------------------------------
-- Who's marked: enemies, unless a mask hides them (it doesn't when the word is out), and allies.
local function marks(org)
	local list = {}
	for _, other in OrgStore.all() do
		local state, tie
		if other ~= org and not other.closing and not other.loading then
			state, tie = between(org, other.id)
		end
		if state == "kos" and tie.F ~= org.id then
			state = "war" -- they put it out, not you: a mask still works on you
		end
		if state and state ~= "peace" then
			for _, player in Orgs.here(other) do
				if not player:GetAttribute("OnDuty") and not player:GetAttribute("Jailed") and (state == "kos" or state == "ally" or not Looks.masked(player)) then
					table.insert(list, { u = player.UserId, n = player.DisplayName, s = state, o = Orgs.name(other) })
				end
			end
		end
	end
	table.sort(list, function(a, b)
		return a.u < b.u
	end)
	return list
end

local function extra(player, view)
	local org, rank = mine(player)
	if not org then
		return
	end
	local seen, list = {}, {}
	local function add(id, name)
		if seen[id] or id == org.id then
			return
		end
		seen[id] = true
		local other = Orgs.byId(id)
		local state, tie = between(org, id)
		if not other and not state then
			return
		end
		table.insert(list, {
			id = id, n = other and Orgs.name(other) or name or "?", s = state, f = tie and tie.F == org.id or nil, here = other and #Orgs.here(other) or nil,
			k = Orgs.level(org, "Score", id, "K"), d = Orgs.level(org, "Score", id, "D"), hit = hitBy(org, id) or nil,
			left = state == "peace" and RULES.Truce - (os.time() - tie.T) or nil,
		})
	end
	for id, tie in org.record.Ties do
		add(id, tie.N)
	end
	for id, other in OrgStore.all() do
		if #Orgs.here(other) > 0 then
			add(id)
		end
	end
	table.sort(list, function(a, b)
		return a.n < b.n
	end)
	view.ties, view.marks = list, marks(org)
	if rank >= UNDERBOSS then
		view.offers = {}
		for _, entry in org.record.Offers do
			if os.time() - entry.T < RULES.OfferSeconds then
				table.insert(view.offers, entry)
			end
		end
	end
end

-- Both here, but their notes don't match: a save didn't go through. The newest one wins.
local function heal(org)
	for _, other in OrgStore.all() do
		if other ~= org and not other.closing and not other.loading and #Orgs.here(other) > 0 then
			local a, b = org.record.Ties[other.id], other.record.Ties[org.id]
			if a and (not b or b.T < a.T) then
				Orgs.write(other, function(record)
					setTie(record, org.id, { S = a.S, F = a.F, T = a.T, N = Orgs.name(org) })
					return true
				end)
			end
		end
	end
end

function War.init()
	table.insert(Orgs.extras, extra)
	Orgs.friends = friends
	Reputation.worth = function(killer, victim) -- your name grows faster in a war, and not at all off your own allies
		local state = War.state(Orgs.of(killer), Orgs.of(victim))
		return state == "ally" and 0 or state == "kos" and 2 or FIGHTING[state or ""] and 1.5 or 1
	end

	task.spawn(function()
		local shown = {} -- [org] = what they saw last
		local beats = 0
		while true do
			task.wait(2)
			beats += 1
			for id, org in table.clone(OrgStore.all()) do
				if not org.closing and not org.loading and not org.gone and #Orgs.here(org) > 0 then
					local parts = {}
					for _, mark in marks(org) do
						table.insert(parts, mark.u .. mark.s)
					end
					for other, them in OrgStore.all() do
						if other ~= id then
							table.insert(parts, other .. #Orgs.here(them))
						end
					end
					table.sort(parts)
					local now = table.concat(parts, ",")
					if shown[id] ~= now then
						shown[id] = now
						for _, player in Orgs.here(org) do
							Orgs.push(player)
						end
					end
					if beats % 15 == 0 then
						local ok, err = pcall(heal, org)
						if not ok then
							warn("War: " .. tostring(err))
						end
					end
				else
					shown[id] = nil
				end
			end
			if beats % 150 == 0 then
				for who, at in counted do
					counted[who] = at > os.clock() and at or nil
				end
			end
		end
	end)
end

return War
