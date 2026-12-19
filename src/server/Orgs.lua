--[[
	Orgs: organizations. Who's in, who's over who, and where the money goes.

	  * Crime pays up the chain: a cut of everything you make goes to the Vault,
	    the boss who's here, and this server's Street Fund.
	  * The highest rank here runs things (the acting boss). He can spend the
	    Street Fund on the business, never pocket it.
	  * Only the Kingpin and the Underboss touch the Vault, the cut and ranks.
	  * All of it works no matter which server anybody is in (OrgStore saves it,
	    MessagingService carries the news).
]]

local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local Data = require(script.Parent.Data)
local Inventory = require(script.Parent.Inventory)
local Security = require(script.Parent.Security)
local Moderation = require(script.Parent.Moderation)
local OrgStore = require(script.Parent.OrgStore)
local Use = require(script.Parent.Use)

local Orgs = {}

local KINGPIN, UNDERBOSS, SOLDIER = 7, 6, 3
local RANKS = Config.OrgRanks
local TOPIC = "Orgs"

local belongs = {} -- [player] = org
local invites = {} -- [player] = { [org id] = { Name, From, Until } }
local nextName = {} -- [player] = when they can try another name
local nextBackup = {}
local working = {} -- [player] = busy with a step, so a double click can't do it twice

local function uidOf(player)
	return "u" .. player.UserId
end

local function here(org)
	local list = {}
	for player, mine in belongs do
		if mine == org and player.Parent then
			table.insert(list, player)
		end
	end
	return list
end

local function memberOf(player)
	local org = belongs[player]
	return org and org.record.Members[uidOf(player)], org
end

local function rankOf(player)
	local member = memberOf(player)
	return member and member.R or 0
end

local function money(amount)
	local text = tostring(math.floor(amount))
	local done
	repeat
		text, done = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
	until done == 0
	return "$" .. text
end

-- What other systems ask -------------------------------------------------------
function Orgs.of(player)
	return belongs[player]
end

function Orgs.same(a, b)
	return a ~= b and belongs[a] ~= nil and belongs[a] == belongs[b]
end

Orgs.here = here
Orgs.rankOf = rankOf
Orgs.money = money

function Orgs.name(org)
	return org.shownName or org.record.Name
end

function Orgs.byId(id)
	local org = OrgStore.all()[id]
	return org and not org.closing and not org.gone and org or nil
end

-- Fear, respect and loyalty: small pushes up or down, saved with the organization.
function Orgs.nudge(org, where, name, field, by)
	local path = where .. "|" .. name .. "|" .. field
	org.pending.nudge[path] = (org.pending.nudge[path] or 0) + by
end

function Orgs.level(org, where, name, field)
	local entry = org.record[where] and org.record[where][name]
	local path = where .. "|" .. name .. "|" .. field
	return math.clamp((entry and entry[field] or 0) + (org.pending.nudge[path] or 0) + (org.batch and org.batch.nudge[path] or 0), 0, 100)
end

Orgs.extras = {} -- other systems add to what your phone shows: fn(player, view)

-- Tells everybody here in the same organization (not the player themselves).
function Orgs.tell(player, text, position, label, seconds)
	local org = belongs[player]
	if not org then
		return
	end
	for _, other in here(org) do
		if other ~= player then
			Remotes.notify(other, text)
			if position then
				Remotes.Waypoint:FireClient(other, position, label, seconds)
			end
		end
	end
end

-- What you see on your phone ------------------------------------------------------
local function made(org, uid)
	local member = org.record.Members[uid]
	local waiting = (org.pending.made[uid] or 0) + (org.batch and org.batch.made[uid] or 0)
	return member.M + waiting, member.T + waiting
end

local function build(player)
	local member, org = memberOf(player)
	local calls = {}
	local now = os.clock()
	for id, invite in invites[player] or {} do
		if invite.Until > now then
			table.insert(calls, { id = id, name = invite.Name, from = invite.From })
		end
	end
	if not member then
		return { invites = calls }
	end
	local record = org.record
	local top = member.R >= UNDERBOSS
	local uid = uidOf(player)
	local mine, since = made(org, uid)
	local present = {}
	for _, other in here(org) do
		present[uidOf(other)] = true
	end
	local people = {}
	for id, other in record.Members do
		local total = made(org, id)
		table.insert(people, {
			u = id, n = other.N, r = other.R, here = present[id] or nil,
			made = top and total or nil, blocked = top and other.B or nil,
		})
	end
	table.sort(people, function(a, b)
		if a.r ~= b.r then
			return a.r > b.r
		end
		return a.n < b.n
	end)
	local asked
	for _, request in record.Requests do
		if request.U == uid and request.K == "cash" then
			asked = request.A
		end
	end
	local acting = org.acting
	local boss = acting == player
	return {
		invites = calls,
		id = org.id, name = org.shownName or record.Name,
		rank = member.R, uid = uid, cut = record.Cut,
		acting = acting and acting.DisplayName, boss = boss,
		fund = (boss or top) and org.fund or nil, useFund = org.useFund or false,
		canInvite = boss or member.R >= 5,
		made = mine, since = since, target = Config.OrgTargets[member.R],
		asked = asked, people = people,
		vault = top and (record.Vault + org.pending.vault + (org.batch and org.batch.vault or 0)) or nil,
		budget = top and record.Budget or nil,
		requests = top and record.Requests or nil,
		log = top and record.Log or nil,
	}
end

local function view(player)
	local made = build(player)
	for _, fn in Orgs.extras do
		fn(player, made)
	end
	return made
end

local function push(player)
	if player.Parent then
		Remotes.Org:FireClient(player, view(player))
	end
end

local soon = {}
local function pushAll(org) -- a moment later, so ten changes are one update
	if soon[org] then
		return
	end
	soon[org] = true
	task.delay(0.3, function()
		soon[org] = nil
		for _, player in here(org) do
			push(player)
		end
	end)
end

-- Everybody here in the crew sees it on their phone.
Orgs.refresh = pushAll

-- News between servers -------------------------------------------------------------
-- to = a rank ("this rank and up") or a member's uid
local function deliver(org, to, text, title)
	for _, player in here(org) do
		if type(to) == "number" and rankOf(player) >= to or to == uidOf(player) then
			if Remotes.deaf(player) then -- (they'll hear when they're out, or when somebody writes)
				continue
			elseif title then
				Remotes.OrgNews:FireClient(player, title, text)
			else
				Remotes.notify(player, text)
			end
		end
	end
end

local function news(org, to, text)
	if text then
		deliver(org, to, text)
	end
	if not org.offline then
		task.spawn(pcall, MessagingService.PublishAsync, MessagingService, TOPIC, { id = org.id, job = game.JobId, to = to, text = text })
	end
end

-- The same, for an organization that may not be in this server. title = it also stays on the phone's lock screen.
function Orgs.tellId(id, to, text, title)
	local org = Orgs.byId(id)
	if org then
		deliver(org, to, text, title)
	end
	if not org or not org.offline then
		task.spawn(pcall, MessagingService.PublishAsync, MessagingService, TOPIC, { id = id, job = game.JobId, to = to, text = text, title = title })
	end
end

-- Acting boss -------------------------------------------------------------------------
local function openFund(org)
	org.fundOpen = true
	local toFund = { n = 0 }
	OrgStore.write(org, function(record)
		toFund.n = math.min(record.Budget, record.Vault)
		record.Vault -= toFund.n
		if toFund.n > 0 then
			OrgStore.log(record, "Vault", money(toFund.n) .. " to a Street Fund")
		end
		return true
	end, toFund)
	pushAll(org)
end

local function chooseBoss(org)
	local best, bestMember
	for _, player in here(org) do
		local member = memberOf(player)
		if member and member.R >= SOLDIER and (member.R >= UNDERBOSS or not member.B) then
			if not best or member.R > bestMember.R or member.R == bestMember.R and member.M > bestMember.M then
				best, bestMember = player, member
			end
		end
	end
	if org.acting == best then
		return
	end
	local before = org.acting
	org.acting, org.useFund = best, false
	if best then
		if bestMember.R < KINGPIN then
			Remotes.notify(best, before and "You're running things now." or "You're the highest rank around. You run things here.")
			news(org, KINGPIN, best.DisplayName .. " is running a block for you.")
		end
		if not org.fundOpen then
			task.spawn(openFund, org)
		end
	end
	pushAll(org)
end

-- Coming and going ------------------------------------------------------------------------
local function out(player, org, text)
	belongs[player] = nil
	local data = Data.get(player)
	if data then
		data.Org = nil
	end
	if text then
		Remotes.notify(player, text)
	end
	push(player)
	if #here(org) == 0 then
		task.spawn(OrgStore.close, org)
	else
		chooseBoss(org)
		pushAll(org)
	end
end

-- Money the top sent you lands in your bank.
local function collect(player, org)
	local uid = uidOf(player)
	if (org.record.Owed[uid] or 0) <= 0 then
		return
	end
	local amount = 0
	local ok = OrgStore.write(org, function(record)
		amount = record.Owed[uid] or 0
		record.Owed[uid] = nil
		return amount > 0
	end)
	if ok and amount > 0 then
		if Inventory.addBank(player, amount, "From the organization") then
			Remotes.notify(player, money(amount) .. " came down from the top. It's in your bank.")
			Data.save(player, false)
		else -- they left in that second
			OrgStore.write(org, function(record)
				record.Owed[uid] = (record.Owed[uid] or 0) + amount
				return true
			end)
		end
	end
end

-- After the record changed: who's still in, who's boss, who's owed.
local function settle(org)
	for _, player in here(org) do
		if org.gone then
			out(player, org, "The organization is done.")
		elseif not org.record.Members[uidOf(player)] then
			out(player, org, "You're out of " .. org.record.Name .. ".")
		else
			task.spawn(collect, player, org)
		end
	end
	if not org.gone then
		chooseBoss(org)
		pushAll(org)
	end
end

Orgs.news = news
Orgs.push = push

local function write(org, change, toFund)
	local ok, why = OrgStore.write(org, change, toFund)
	settle(org)
	return ok, why
end

Orgs.write = write

local function join(player, org)
	belongs[player] = org
	local data = Data.get(player)
	if data then
		data.Org = org.id
	end
	invites[player] = nil
	chooseBoss(org)
	pushAll(org)
end

-- Names are checked again every time the person who picked it is around.
local function checkName(text, userId)
	local ok, clean = pcall(function()
		return TextService:FilterStringAsync(text, userId):GetNonChatStringForBroadcastAsync()
	end)
	return ok and clean or nil
end

function Orgs.setup(player)
	local data = Data.get(player)
	local id = data and data.Org
	if not id then
		push(player)
		return
	end
	local org, why = OrgStore.load(id)
	if not player.Parent then
		if org and #here(org) == 0 then
			OrgStore.close(org)
		end
		return
	end
	if not org then
		if why == "gone" then
			data.Org = nil
			Remotes.notify(player, "Your organization is gone.")
		else
			Remotes.notify(player, "Can't reach your organization right now.")
		end
		push(player)
		return
	end
	local member = org.record.Members[uidOf(player)]
	if not member then
		data.Org = nil
		Remotes.notify(player, "You're out of " .. org.record.Name .. ".")
		push(player)
		if #here(org) == 0 then
			OrgStore.close(org)
		end
		return
	end
	join(player, org)
	collect(player, org)
	if member.R == KINGPIN then
		local clean = checkName(org.record.Name, player.UserId)
		org.shownName = clean ~= org.record.Name and "Organization" or nil
	end
end

function Orgs.leaving(player)
	local org = belongs[player]
	belongs[player], invites[player], nextName[player], nextBackup[player], working[player] = nil, nil, nil, nil, nil
	if org then
		if #here(org) == 0 then
			org.acting = nil
			OrgStore.close(org)
		else
			chooseBoss(org)
			pushAll(org)
		end
	end
end

-- The server is shutting down: everything pending goes in, funds go home.
function Orgs.closeAll()
	local waiting = 0
	for _, org in table.clone(OrgStore.all()) do
		waiting += 1
		task.spawn(function()
			OrgStore.close(org)
			waiting -= 1
		end)
	end
	while waiting > 0 do
		task.wait(0.1)
	end
end

-- Money ------------------------------------------------------------------------------------
local function askPromotion(org, uid, member)
	local id = HttpService:GenerateGUID(false)
	local fresh = false
	write(org, function(record)
		local now = record.Members[uid]
		if not now or now.R ~= member.R or #record.Requests >= 30 then
			return false
		end
		for _, request in record.Requests do
			if request.U == uid and request.K == "rank" then
				return false
			end
		end
		table.insert(record.Requests, { Id = id, U = uid, N = now.N, K = "rank", A = now.R + 1, M = now.T })
		fresh = true
		return true
	end)
	if fresh then
		news(org, UNDERBOSS, member.N .. " is ready for " .. RANKS[member.R + 1] .. ". Check your phone.")
	end
end

-- Runs on everything earned from crime. Returns what's left for you.
function Orgs.takeCut(player, amount)
	local member, org = memberOf(player)
	if not member then
		return amount
	end
	local uid = uidOf(player)
	local pending = org.pending
	pending.made[uid] = (pending.made[uid] or 0) + amount
	local cut = 0
	if member.R < KINGPIN then
		cut = math.floor(amount * org.record.Cut / 100)
		local boss = org.acting
		local bossShare = boss and boss ~= player and math.floor(cut * Config.OrgBossShare) or 0
		local street = org.fundOpen and math.floor(cut * Config.OrgFundShare) or 0
		if bossShare > 0 then
			Inventory.addBank(boss, bossShare, "Boss's share from " .. player.Name)
		end
		org.fund += street
		pending.vault += cut - bossShare - street
		if cut > 0 then
			Remotes.notify(player, money(cut) .. " goes up the chain.")
		end
	end
	local target = Config.OrgTargets[member.R]
	if target then
		local _, since = made(org, uid)
		if since >= target and not (org.asking and org.asking[uid]) then
			org.asking = org.asking or {}
			org.asking[uid] = true
			task.spawn(function()
				askPromotion(org, uid, member)
				org.asking[uid] = nil
			end)
		end
	end
	pushAll(org)
	return amount - cut
end

-- Trial period (DESIGN.md section 7): money somebody in no crew made working for this one (gigs,
-- word sold to it). At Config.OrgTrial the Kingpin gets a "join" request; approving it sends them an
-- invite. Kept in their data as Trial = { [org id] = money }.
function Orgs.trial(player, id, amount)
	local data = Data.get(player)
	local org = Orgs.byId(id)
	if not data or not org or Orgs.of(player) or data.Org or not amount or amount <= 0 then
		return
	end
	data.Trial = data.Trial or {}
	local made = (data.Trial[id] or 0) + math.floor(amount)
	data.Trial[id] = made
	if made < Config.OrgTrial then
		return
	end
	local uid, name = uidOf(player), player.DisplayName
	local fresh = false
	write(org, function(record)
		if record.Members[uid] or #record.Requests >= 30 then
			return false
		end
		for _, request in record.Requests do
			if request.U == uid and request.K == "join" then
				return false
			end
		end
		table.insert(record.Requests, { Id = HttpService:GenerateGUID(false), U = uid, N = name, K = "join", M = made })
		OrgStore.log(record, name, "keeps putting in work for us (" .. money(made) .. ")")
		fresh = true
		return true
	end)
	if fresh then
		news(org, KINGPIN, name .. " keeps putting in work for us. " .. money(made) .. " so far. Bring them in? Check your phone.")
		Remotes.notify(player, Orgs.name(org) .. " noticed the work you put in for them.")
	end
end

-- Business costs: the Street Fund pays if you're running things and switched it on.
function Orgs.payFor(player, amount, what)
	local org = belongs[player]
	if org and org.acting == player and org.useFund and org.fund >= amount then
		org.fund -= amount
		table.insert(org.pending.log, { w = player.DisplayName, x = what .. ", " .. money(amount) .. " from the Street Fund" })
		pushAll(org)
		return true
	end
	return Inventory.takeCash(player, amount, what)
end

-- What you can do from the phone -------------------------------------------------------------
local acts = {}
Orgs.acts = acts -- War adds to these
Orgs.friends = function() -- people from allied organizations who are here (War)
	return {}
end

local function amountFrom(text)
	local amount = tonumber(text)
	return amount and table.find(Config.OrgAmounts, amount) and amount or nil
end

function acts.create(player, name)
	if belongs[player] or Data.get(player).Org then
		return
	end
	name = name:gsub("%s+", " "):match("^%s*(.-)%s*$")
	if #name < 3 or #name > 20 or name:find("[^%w ']") then
		return "3 to 20 letters and numbers."
	end
	local now = os.clock()
	if now < (nextName[player] or 0) then
		return "Give it a minute, then try another name."
	end
	if Inventory.bank(player) + Inventory.cash(player) < Config.OrgPrice then
		return "It's " .. money(Config.OrgPrice) .. ". You're short."
	end
	nextName[player] = now + 60
	if checkName(name, player.UserId) ~= name then
		return "You can't use that name."
	end
	if not Inventory.payBill(player, Config.OrgPrice, "Started " .. name) then -- (bank first, then your pockets)
		return "It's " .. money(Config.OrgPrice) .. ". You're short."
	end
	local org, why = OrgStore.create(name, uidOf(player), player.DisplayName)
	if not org then
		Inventory.addCash(player, Config.OrgPrice, "Organization didn't go through")
		return why == "taken" and "Somebody already runs under that name." or "Didn't go through. Try again later."
	end
	if not player.Parent then
		OrgStore.close(org)
		return
	end
	join(player, org)
	task.spawn(Data.save, player, false)
	Moderation.log("Org", player.Name .. " started " .. name)
	return name .. ". It's yours."
end

function acts.invite(player, who)
	local member, org = memberOf(player)
	local other = Players:GetPlayerByUserId(tonumber(who) or 0)
	if not member or not other or not (org.acting == player or member.R >= 5) then
		return
	end
	if belongs[other] or not Data.get(other) or Data.get(other).Org then
		return "They're already with somebody."
	end
	local list = invites[other] or {}
	invites[other] = list
	if list[org.id] and list[org.id].Until > os.clock() then
		return "Already asked. Give them a minute."
	end
	list[org.id] = { Name = org.shownName or org.record.Name, From = player.DisplayName, Until = os.clock() + 120, By = player }
	Remotes.notify(other, player.DisplayName .. " wants you with " .. list[org.id].Name .. ". Check your phone.")
	push(other)
	return "Asked " .. other.DisplayName .. "."
end

function acts.decline(player, id)
	if invites[player] then
		invites[player][id] = nil
		push(player)
	end
end

function acts.accept(player, id)
	local invite = invites[player] and invites[player][id]
	local org = OrgStore.all()[id]
	if not invite or invite.Until < os.clock() or belongs[player] or not org or org.closing then
		return "That offer's gone."
	end
	invites[player] = nil
	local uid, name = uidOf(player), player.DisplayName
	local ok, why = OrgStore.write(org, function(record)
		local count = 0
		for _ in record.Members do
			count += 1
		end
		if count >= Config.OrgMaxMembers then
			return false, "They're full."
		end
		record.Members[uid] = record.Members[uid] or { N = name, R = 1, M = 0, T = 0, J = os.time() }
		OrgStore.log(record, name, "came in")
		return true
	end)
	if not ok then
		push(player)
		return why == "error" and "Didn't go through. Try again." or why
	end
	if player.Parent then
		join(player, org)
		task.spawn(Data.save, player, false)
		news(org, 1, name .. " is with us now.")
	end
end

-- Changes one person. rule(record, me, them) edits and returns true, or false and why.
local function onMember(player, uid, rule)
	local org = belongs[player]
	if not org or uid == uidOf(player) then
		return
	end
	local mine = uidOf(player)
	local ok, why = write(org, function(record)
		local me, them = record.Members[mine], record.Members[uid]
		if not me or not them or me.R < UNDERBOSS or them.R >= me.R then
			return false, "You can't do that."
		end
		return rule(record, me, them)
	end)
	return ok, why, org
end

local function dropRequests(record, uid, kind)
	for i = #record.Requests, 1, -1 do
		local request = record.Requests[i]
		if request.U == uid and (not kind or request.K == kind) then
			table.remove(record.Requests, i)
		end
	end
end

function acts.promote(player, uid)
	local rank, name
	local ok, why, org = onMember(player, uid, function(record, me, them)
		if them.R + 1 >= me.R then
			return false, "That's as high as you can put them."
		end
		them.R += 1
		them.T = 0
		dropRequests(record, uid, "rank")
		rank, name = them.R, them.N
		OrgStore.log(record, player.DisplayName, "made " .. them.N .. " " .. RANKS[them.R])
		return true
	end)
	if ok then
		news(org, uid, "You moved up. " .. RANKS[rank] .. ".")
		return name .. " is " .. RANKS[rank] .. " now."
	end
	return why
end

function acts.demote(player, uid)
	local rank, name
	local ok, why, org = onMember(player, uid, function(record, _, them)
		if them.R <= 1 then
			return false, "They can't go any lower."
		end
		them.R -= 1
		them.T = 0
		dropRequests(record, uid, "rank")
		rank, name = them.R, them.N
		OrgStore.log(record, player.DisplayName, "put " .. them.N .. " down to " .. RANKS[them.R])
		return true
	end)
	if ok then
		news(org, uid, "You got put down to " .. RANKS[rank] .. ".")
		return name .. " is " .. RANKS[rank] .. " now."
	end
	return why
end

function acts.trust(player, uid)
	local ok, why, org = onMember(player, uid, function(record, _, them)
		them.B = not them.B or nil
		OrgStore.log(record, player.DisplayName, (them.B and "doesn't trust " or "trusts ") .. them.N .. " to run things")
		return true
	end)
	if ok then
		news(org, uid)
		return
	end
	return why
end

function acts.kick(player, uid)
	local name
	local ok, why, org = onMember(player, uid, function(record, _, them)
		name = them.N
		record.Members[uid] = nil
		dropRequests(record, uid)
		OrgStore.log(record, player.DisplayName, "put " .. them.N .. " out")
		return true
	end)
	if ok then
		news(org, UNDERBOSS, name .. " is out.")
		return
	end
	return why
end

-- The Kingpin hands it all over. Only to the Underboss.
function acts.crown(player, uid)
	local name
	local ok, why, org = onMember(player, uid, function(record, me, them)
		if me.R ~= KINGPIN or them.R ~= UNDERBOSS then
			return false, "Only the Underboss can take over."
		end
		me.R, them.R = UNDERBOSS, KINGPIN
		me.T, them.T = 0, 0
		them.B = nil
		name = them.N
		OrgStore.log(record, player.DisplayName, "handed it over to " .. them.N)
		return true
	end)
	if ok then
		news(org, 1, name .. " is the Kingpin now.")
		return
	end
	return why
end

local function answer(player, id, yes)
	local org = belongs[player]
	if not org then
		return
	end
	local mine = uidOf(player)
	local request, rank, joining
	local ok, why = write(org, function(record)
		local me = record.Members[mine]
		local index
		for i, entry in record.Requests do
			if entry.Id == id then
				index = i
			end
		end
		request = index and record.Requests[index]
		if not me or me.R < UNDERBOSS or not request then
			return false, "Somebody already answered that."
		end
		local them = record.Members[request.U]
		if request.U == mine then
			return false, "You can't answer your own."
		end
		if them and request.K == "rank" then
			if yes and them.R + 1 >= me.R then
				return false, "Only the Kingpin can do that."
			end
			rank = yes and them.R + 1 or nil
			them.R = rank or them.R
			them.T = yes and 0 or math.floor(them.T / 2)
			OrgStore.log(record, player.DisplayName, yes and ("made " .. them.N .. " " .. RANKS[rank]) or ("said no to moving up " .. them.N))
		elseif request.K == "join" then -- somebody from outside who did enough work for us
			if yes then
				local other = Players:GetPlayerByUserId(tonumber(request.U:sub(2)) or 0)
				local data = other and Data.get(other)
				if me.R < KINGPIN then
					return false, "Only the Kingpin brings somebody in."
				elseif not data then
					return false, request.N .. " isn't around. Ask again when they are."
				elseif Orgs.of(other) or data.Org then
					return false, request.N .. " is with somebody now."
				end
				joining = other
			end
			OrgStore.log(record, player.DisplayName, yes and ("asked " .. request.N .. " to come in") or ("passed on " .. request.N))
		elseif them and request.K == "cash" then
			if yes then
				if record.Vault < request.A then
					return false, "The Vault's short."
				end
				record.Vault -= request.A
				record.Owed[request.U] = (record.Owed[request.U] or 0) + request.A
			end
			OrgStore.log(record, player.DisplayName, (yes and "sent " or "wouldn't send ") .. them.N .. " " .. money(request.A))
		end
		table.remove(record.Requests, index)
		return true
	end)
	if not ok then
		return why
	end
	if request.K == "join" then
		local other = joining or Players:GetPlayerByUserId(tonumber(request.U:sub(2)) or 0)
		local data = other and Data.get(other)
		if data and data.Trial then
			data.Trial[org.id] = nil -- in, or start over
		end
		if joining then
			local list = invites[joining] or {}
			invites[joining] = list
			list[org.id] = { Name = Orgs.name(org), From = player.DisplayName, Until = os.clock() + 600, By = player }
			Remotes.notify(joining, Orgs.name(org) .. " wants you in. You earned it. Check your phone.")
			push(joining)
			return "Asked " .. request.N .. " in."
		elseif other then
			Remotes.notify(other, "Word is " .. Orgs.name(org) .. " ain't ready for you. Keep working.")
		end
	elseif request.K == "rank" then
		news(org, request.U, yes and ("You moved up. " .. RANKS[rank] .. ".") or "Not yet. Keep working.")
	else
		news(org, request.U, not yes and "The boss said no on the money." or nil)
	end
end

function acts.approve(player, id)
	return answer(player, id, true)
end

function acts.deny(player, id)
	return answer(player, id, false)
end

function acts.ask(player, text)
	local member, org = memberOf(player)
	local amount = amountFrom(text)
	if not member or not amount or member.R >= UNDERBOSS then
		return
	end
	local uid, id = uidOf(player), HttpService:GenerateGUID(false)
	local ok, why = write(org, function(record)
		for _, request in record.Requests do
			if request.U == uid and request.K == "cash" then
				return false, "You already asked."
			end
		end
		if #record.Requests >= 30 then
			return false, "They got enough on their plate."
		end
		table.insert(record.Requests, { Id = id, U = uid, N = player.DisplayName, K = "cash", A = amount })
		return true
	end)
	if ok then
		news(org, UNDERBOSS, player.DisplayName .. " is asking for " .. money(amount) .. ". Check your phone.")
		return "Asked for " .. money(amount) .. "."
	end
	return why
end

function acts.putin(player, text)
	local org = belongs[player]
	local amount = amountFrom(text)
	if not org or not amount then
		return
	end
	if not Inventory.takeCash(player, amount, "Put in the Vault") then
		return "You don't have that on you."
	end
	org.pending.vault += amount
	table.insert(org.pending.log, { w = player.DisplayName, x = "put in " .. money(amount) })
	write(org)
	return money(amount) .. " in the Vault."
end

-- A step only the Kingpin and Underboss can do.
local function fromTop(player, rule, toFund)
	local org = belongs[player]
	if not org then
		return false
	end
	local mine = uidOf(player)
	return write(org, function(record)
		local me = record.Members[mine]
		if not me or me.R < UNDERBOSS then
			return false, "That's not yours to touch."
		end
		return rule(record)
	end, toFund)
end
Orgs.fromTop = fromTop -- Marks: only the Kingpin and Underboss change these

function acts.takeout(player, text)
	local amount = amountFrom(text)
	if not amount then
		return
	end
	local org = belongs[player]
	local ok, why = fromTop(player, function(record)
		if record.Vault < amount then
			return false, "The Vault's short."
		end
		record.Vault -= amount
		OrgStore.log(record, player.DisplayName, "took out " .. money(amount))
		return true
	end)
	if not ok then
		return why
	end
	if not Inventory.addCash(player, amount, "Took from the Vault", false, true) then -- the crew's money is street money: dirty
		OrgStore.write(org, function(record) -- they left in that second
			record.Vault += amount
			return true
		end)
	end
end

function acts.fund(player, text)
	local amount = amountFrom(text)
	local org = belongs[player]
	if not amount or not org or not org.fundOpen then
		return
	end
	local toFund = { n = 0 }
	local ok, why = fromTop(player, function(record)
		toFund.n = 0
		if record.Vault < amount then
			return false, "The Vault's short."
		end
		record.Vault -= amount
		toFund.n = amount
		OrgStore.log(record, player.DisplayName, "put " .. money(amount) .. " in a Street Fund")
		return true
	end, toFund)
	return not ok and why or nil
end

function acts.cut(player, way)
	local step = way == "up" and 5 or way == "down" and -5
	if not step then
		return
	end
	local now
	local ok, why = fromTop(player, function(record)
		now = math.clamp(record.Cut + step, Config.OrgCut[1], Config.OrgCut[2])
		if now == record.Cut then
			return false, ("It stays between %d and %d percent."):format(Config.OrgCut[1], Config.OrgCut[2])
		end
		record.Cut = now
		OrgStore.log(record, player.DisplayName, "set the cut to " .. now .. "%")
		return true
	end)
	if ok then
		news(belongs[player], 1)
		return
	end
	return why
end

function acts.budget(player, way)
	local step = way == "up" and 500 or way == "down" and -500
	if not step then
		return
	end
	local ok, why = fromTop(player, function(record)
		local now = math.clamp(record.Budget + step, 0, Config.OrgMaxBudget)
		if now == record.Budget then
			return false
		end
		record.Budget = now
		return true
	end)
	return not ok and why or nil
end

function acts.usefund(player)
	local org = belongs[player]
	if org and org.acting == player then
		org.useFund = not org.useFund
		push(player)
	end
end

function acts.backup(player)
	local org = belongs[player]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not org or not root or not Use.alive(player) then
		return
	end
	local now = os.clock()
	if now < (nextBackup[player] or 0) then
		return "You just called. They heard you."
	end
	local friends = Orgs.friends(org)
	if #here(org) < 2 and #friends == 0 then
		return "Nobody's around."
	end
	nextBackup[player] = now + 45
	for _, friend in friends do
		Remotes.notify(friend, player.DisplayName .. " from " .. Orgs.name(org) .. " needs backup!")
		Remotes.Waypoint:FireClient(friend, root.Position, player.DisplayName, 90)
	end
	Orgs.tell(player, player.DisplayName .. " needs backup!", root.Position, player.DisplayName, 90)
	return "They know where you are."
end

function acts.leave(player)
	local member, org = memberOf(player)
	if not member then
		return
	end
	if member.R == KINGPIN then
		return "You run this. Hand it to your Underboss first."
	end
	local uid, name = uidOf(player), player.DisplayName
	local ok = write(org, function(record)
		record.Members[uid] = nil
		dropRequests(record, uid)
		OrgStore.log(record, name, "walked away")
		return true
	end)
	if ok then
		news(org, 1, name .. " walked away.")
		return
	end
	return "Didn't go through. Try again."
end

-- Only when you're the last one. What's in the Vault goes to your bank.
function acts.disband(player)
	local member, org = memberOf(player)
	if not member or member.R ~= KINGPIN then
		return
	end
	local uid, left = uidOf(player), 0
	local fund = org.fund
	org.fund, org.fundOpen = 0, false
	local ok, why = OrgStore.write(org, function(record)
		for id in record.Members do
			if id ~= uid then
				return false, "You still got people."
			end
		end
		left = record.Vault + fund + (record.Owed[uid] or 0)
		record.Vault, record.Owed = 0, {}
		return true
	end)
	if not ok then
		org.fund, org.fundOpen = fund, true
		return why == "error" and "Didn't go through. Try again." or why
	end
	Inventory.addBank(player, left, "Closed the organization")
	OrgStore.disband(org)
	belongs[player], Data.get(player).Org = nil, nil
	task.spawn(Data.save, player, false)
	push(player)
	return "It's over. " .. money(left) .. " in your bank."
end

function acts.look(player)
	push(player)
end

function Orgs.init()
	Security.on(Remotes.OrgDo, { rate = 3, burst = 8, types = { "string", "string" } }, function(player, what, value)
		local act = acts[what]
		if not act or not Data.get(player) or working[player] then
			return
		end
		working[player] = true
		local ok, text = pcall(act, player, value)
		working[player] = nil
		if not ok then
			warn("Orgs." .. what .. ": " .. tostring(text))
		elseif type(text) == "string" and player.Parent then
			Remotes.notify(player, text)
		end
		if belongs[player] then
			pushAll(belongs[player])
		end
	end)

	task.spawn(pcall, function()
		MessagingService:SubscribeAsync(TOPIC, function(message)
			local data = message.Data
			local org = type(data) == "table" and data.job ~= game.JobId and OrgStore.all()[data.id]
			if not org or org.closing then
				return
			end
			if data.text then
				deliver(org, data.to, data.text, data.title)
			end
			if not org.refreshing then -- get the newest copy, but not ten times in a row
				org.refreshing = true
				task.delay(2, function()
					org.refreshing = nil
					if not org.closing then
						write(org)
					end
				end)
			end
		end)
	end)

	task.spawn(function()
		while true do
			task.wait(Config.OrgSaveSeconds)
			for _, org in table.clone(OrgStore.all()) do
				if not org.closing and not org.loading and #here(org) > 0 then
					task.spawn(write, org)
				end
			end
		end
	end)
end

return Orgs
