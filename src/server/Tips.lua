--[[
	Tips: selling what you know about one crew to another (data and lines: Shared.Tips).
	  * Learning: Server.Street calls Tips.learn when somebody tells you something worth money
	    (Street.heard); the nose loop here notices places where a crew member's machines smell from
	    the street (Suspicion.read, so filters hide it). Never about your own crew. Kept in memory,
	    per player, for Fresh seconds.
	  * Selling: Night Shift (Client.Gigs) shows what you know and which crews here could buy it
	    (Remotes.Tips "sell", tip id, crew id). Their Crew Chiefs and up get it on the lock screen and
	    in the Crew app ("Word for sale"), where they see what it's about and the price, not the words.
	  * Buying: Orgs.acts.word "buy|id" or "pass|id". Paid like any crew cost (Orgs.payFor); the seller
	    gets dirty cash and never a name; the buyers get the words and a mark on the map.
	Everything lives in this server, in memory.
	Test hooks: Tips.learn(player, org, kind, text, where), Tips.teach(player, otherPlayer, kind),
	Tips.offer(player, tipId, orgId), Tips.buy(player, offerId), Tips.state(), Tips.ids(player).
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local T = require(ReplicatedStorage.Shared.Tips)
local Gigs = require(script.Parent.Gigs)
local Inventory = require(script.Parent.Inventory)
local Moderation = require(script.Parent.Moderation)
local Orgs = require(script.Parent.Orgs)
local Property = require(script.Parent.Property)
local Protection = require(script.Parent.Protection)
local Phone = require(script.Parent.Phone)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Street = require(script.Parent.Street)
local Suspicion = require(script.Parent.Suspicion)

local Tips = {}

local L = T.Lines
local FLAT = Vector3.new(1, 0, 1)
local known = {} -- [player] = { tip } oldest first; tip = { id, kind, org, orgName, text, where, at, sold = { [org id] = true } }
local offers = {} -- [id] = { id, tip, seller, org, price, at }
local heard = {} -- [player] = true once they've been told it's worth money
local noses = {} -- [player] = { [address] = seconds standing there }
local growing = {} -- { { place, org } } places that smell, refreshed every few seconds

local function money(n)
	return "$" .. tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

local function rootOf(player)
	local character = player and player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function buyersIn(org)
	local list = {}
	for _, member in Orgs.here(org) do
		if Orgs.rankOf(member) >= T.Rank then
			table.insert(list, member)
		end
	end
	return list
end

local function pushCrew(orgId)
	local org = Orgs.byId(orgId)
	if org then
		for _, member in Orgs.here(org) do
			Orgs.push(member)
		end
	end
end

local function find(player, id)
	for _, tip in known[player] or {} do
		if tip.id == id then
			return tip
		end
	end
end

function Tips.learn(player, org, kind, text, where)
	if not player.Parent or not org or not T.Kinds[kind] then
		return
	end
	local mine = Orgs.of(player)
	if mine and mine.id == org.id then
		return
	end
	if type(where) == "string" then -- an address: its front door
		local address = where
		where = nil
		for _, place in Property.all() do
			if place.address == address then
				where = place.door.Position
				break
			end
		end
	end
	local list = known[player] or {}
	known[player] = list
	for _, tip in list do
		if tip.org == org.id and tip.kind == kind and tip.text == text then
			tip.at = os.clock() -- heard it again: still good
			return
		end
	end
	table.insert(list, {
		id = HttpService:GenerateGUID(false), kind = kind, org = org.id, orgName = Orgs.name(org),
		text = text, where = where, at = os.clock(), sold = {},
	})
	if #list > T.Most then
		table.remove(list, 1)
	end
	if not heard[player] then
		heard[player] = true
		task.delay(2.5, function()
			if player.Parent then
				Phone.news(player, L.First)
			end
		end)
	end
	Gigs.send(player)
end

-- What Night Shift shows the seller.
local function viewFor(player, view)
	local mine = Orgs.of(player)
	local list = {}
	for _, tip in known[player] or {} do
		local out = {}
		for _, offer in offers do
			if offer.tip == tip then
				table.insert(out, Orgs.name(Orgs.byId(offer.org) or { record = { Name = "?" } }))
			end
		end
		table.insert(list, 1, {
			id = tip.id, k = tip.kind, c = tip.orgName, t = tip.text, o = tip.org,
			left = math.max(0, math.floor(tip.at + T.Fresh - os.clock())), out = out, sold = tip.sold,
		})
	end
	local crews, seen = {}, {}
	for _, other in Players:GetPlayers() do
		local org = Orgs.of(other)
		if org and not seen[org.id] and (not mine or mine.id ~= org.id) and Orgs.rankOf(other) >= T.Rank then
			seen[org.id] = true
			table.insert(crews, { id = org.id, n = Orgs.name(org) })
		end
	end
	table.sort(crews, function(a, b)
		return a.n < b.n
	end)
	view.tips = { list = list, crews = crews }
end

local function close(offer, line)
	offers[offer.id] = nil
	if line and offer.seller.Parent then
		Remotes.notify(offer.seller, line)
	end
	pushCrew(offer.org)
	Gigs.send(offer.seller)
end

function Tips.offer(player, tipId, orgId)
	local tip = find(player, tipId)
	local org = Orgs.byId(orgId)
	local mine = Orgs.of(player)
	if not tip then
		return L.Gone
	elseif os.clock() - tip.at > T.Fresh then
		return L.Stale
	elseif not org or org.id == tip.org or (mine and mine.id == org.id) then
		return
	elseif tip.sold[org.id] then
		return L.Already
	end
	local open = 0
	for _, offer in offers do
		if offer.seller == player then
			open += 1
			if offer.tip == tip and offer.org == org.id then
				return L.Already
			end
		end
	end
	if open >= T.Offers then
		return L.Many
	end
	local buyers = buyersIn(org)
	if #buyers == 0 then
		return L.Nobody
	end
	local def = T.Kinds[tip.kind]
	local id = HttpService:GenerateGUID(false)
	offers[id] = { id = id, tip = tip, seller = player, org = org.id, price = def.Price, at = os.clock() }
	local text = L.Offer:format(tip.orgName, def.Name:lower(), money(def.Price))
	for _, buyer in buyers do
		Remotes.OrgNews:FireClient(buyer, "Word for sale", text)
	end
	pushCrew(org.id)
	Moderation.log("Tips", ("Offered %s on %s to %s for %s"):format(tip.kind, tip.orgName, Orgs.name(org), money(def.Price)), player)
	Gigs.send(player)
	return L.Offered:format(Orgs.name(org), T.Open // 60)
end

function Tips.buy(player, id)
	local offer = offers[id]
	local org = Orgs.of(player)
	if not offer or not org or org.id ~= offer.org then
		return L.Gone
	elseif Orgs.rankOf(player) < T.Rank then
		return L.Rank
	elseif not offer.seller.Parent then
		close(offer)
		return L.Gone
	end
	offers[id] = nil -- nobody else in the crew pays twice while this one does
	if not Orgs.payFor(player, offer.price, "Bought word") then
		offers[id] = offer
		return L.Short:format(money(offer.price))
	end
	local tip = offer.tip
	tip.sold[org.id] = true
	Inventory.addCash(offer.seller, offer.price, "Sold word", "crime")
	Remotes.notify(offer.seller, L.Paid:format(money(offer.price)))
	Protection.crime(offer.seller, "sold word")
	Orgs.trial(offer.seller, org.id, offer.price)
	local text = L.Bought:format(tip.orgName, tip.text)
	for _, member in buyersIn(org) do
		Remotes.OrgNews:FireClient(member, "Word", text)
		if tip.where then
			Remotes.Waypoint:FireClient(member, tip.where, "Word", 300)
		end
	end
	Moderation.log("Tips", ("Bought %s on %s for %s"):format(tip.kind, tip.orgName, money(offer.price)), player)
	pushCrew(org.id)
	Gigs.send(offer.seller)
end

function Tips.pass(player, id)
	local offer = offers[id]
	local org = Orgs.of(player)
	if offer and org and org.id == offer.org and Orgs.rankOf(player) >= T.Rank then
		close(offer, L.Passed)
	end
end

-- Your nose: the places a crew grows in, and who's standing outside them.
local function smellNow()
	table.clear(growing)
	for _, place in Property.all() do
		local org = place.owner and place.site and place.site.live and place.home and not place.home.Sealed and Orgs.of(place.owner)
		if org and Suspicion.read(place) >= T.Smell then
			table.insert(growing, { place, org })
		end
	end
end

local function sniff(dt)
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local mine = Orgs.of(player)
		local nose = noses[player] or {}
		noses[player] = nose
		for address in nose do
			nose[address] = nose[address] - dt * 0.5 -- walking off forgets slowly
			if nose[address] <= 0 then
				nose[address] = nil
			end
		end
		if root and not player:GetAttribute("Inside") then
			for _, entry in growing do
				local place, org = entry[1], entry[2]
				if place.owner ~= player and (not mine or mine.id ~= org.id) and ((root.Position - place.door.Position) * FLAT).Magnitude < T.Nose then
					nose[place.address] = (nose[place.address] or 0) + dt * 1.5
					if nose[place.address] >= T.Sniff and nose[place.address] < T.Sniff + 2 then
						nose[place.address] = T.Sniff + 60 -- sure now, and not again for a while
						Phone.news(player, L.Smelled:format(place.address))
						Tips.learn(player, org, "Grow", "They're growing at " .. place.address .. ".", place.door.Position)
					end
				end
			end
		end
	end
end

local function sweep()
	local now = os.clock()
	for _, offer in offers do
		if now - offer.at > T.Open then
			close(offer, L.NoAnswer)
		end
	end
	for player, list in known do
		for i = #list, 1, -1 do
			if now - list[i].at > T.Fresh then
				table.remove(list, i)
			end
		end
	end
end

-- Test hooks --------------------------------------------------------------------------------------
function Tips.teach(player, other, kind) -- player learns something about other's crew
	local org = Orgs.of(other)
	local root = rootOf(other)
	Tips.learn(player, org, kind or "Home", "Test: one of them is at " .. other.DisplayName .. "'s spot.", root and root.Position)
end

function Tips.ids(player)
	local out = {}
	for _, tip in known[player] or {} do
		table.insert(out, tip.id)
	end
	return out
end

function Tips.state()
	local out = {}
	for player, list in known do
		for _, tip in list do
			table.insert(out, ("%s knows %s on %s"):format(player.Name, tip.kind, tip.orgName))
		end
	end
	for id, offer in offers do
		table.insert(out, ("offer %s %s to %s %s"):format(id:sub(1, 6), offer.tip.kind, Orgs.name(Orgs.byId(offer.org) or { record = { Name = "?" } }), money(offer.price)))
	end
	return #out > 0 and table.concat(out, " | ") or "none"
end

function Tips.offerIds()
	local out = {}
	for id in offers do
		table.insert(out, id)
	end
	return out
end

function Tips.cleanup(player)
	for _, offer in offers do
		if offer.seller == player then
			close(offer)
		end
	end
	known[player], heard[player], noses[player] = nil, nil, nil
end

function Tips.init()
	Street.heard = Tips.learn
	table.insert(Gigs.extras, viewFor)
	table.insert(Orgs.extras, function(player, view)
		if not view.id then
			return
		end
		local list = {}
		for id, offer in offers do
			if offer.org == view.id then
				table.insert(list, {
					id = id, k = offer.tip.kind, c = offer.tip.orgName, p = offer.price,
					left = math.max(0, math.floor(offer.at + T.Open - os.clock())),
				})
			end
		end
		if #list > 0 then
			view.tips = { can = Orgs.rankOf(player) >= T.Rank, list = list }
		end
	end)
	Orgs.acts.word = function(player, value)
		local how, id = value:match("^(%a+)|(.+)$")
		if how == "buy" then
			return Tips.buy(player, id)
		elseif how == "pass" then
			return Tips.pass(player, id)
		end
	end
	Security.on(Remotes.Tips, { rate = 3, burst = 6, types = { "string", "string", "string" } }, function(player, how, id, org)
		local said
		if how == "sell" then
			said = Tips.offer(player, id, org)
		end
		if said then
			Remotes.notify(player, said)
		end
		Gigs.send(player)
	end)
	task.spawn(function()
		local beat = 0
		while true do
			local dt = task.wait(1)
			beat += 1
			if beat % 4 == 1 then
				smellNow()
			end
			sniff(dt)
			sweep()
		end
	end)
end

return Tips
