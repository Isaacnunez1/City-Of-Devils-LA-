--[[
	Gigs: crews post one-off jobs, strangers take them (data and lines: Shared.Gigs).
	  * Posting: the Crew app (Orgs.acts.gig "post|Watch|300"). The pay is taken right away, from the
	    Street Fund if the poster is running things here and it's switched on, otherwise their cash.
	  * Taking: Night Shift, the site in the Underground browser (Client.Gigs, Remotes.Gigs: "get",
	    "take", id, "drop"). Not your own crew's, not a crew you're at war with. Taking one ends
	    new-player protection. One at a time.
	  * Watch: time on one of the crew's blocks (Hoods.at), within Within; anybody from another crew who
	    walks through gets texted to the crew. Hold: a Package in your pockets for Seconds (the police
	    take it like Redline). Drive: a car lent to you (car.lent, like Beto's van), left at the Terminal 4
	    workshop (Config.Port.Buyer).
	  * Paid in dirty cash. Never taken: the pay goes back (dirty cash to the poster if they're here,
	    or the crew's Vault). Taken and failed: the money's gone.
	Gigs only live in this server, in memory: they're short.
	Test hooks: Gigs.post(player, kind, pay), Gigs.take(player, id), Gigs.state().
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local G = require(ReplicatedStorage.Shared.Gigs)
local Cars = require(script.Parent.Cars)
local Data = require(script.Parent.Data)
local Inventory = require(script.Parent.Inventory)
local Moderation = require(script.Parent.Moderation)
local Orgs = require(script.Parent.Orgs)
local OrgStore = require(script.Parent.OrgStore)
local Police = require(script.Parent.Police)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Territory = require(script.Parent.Territory)
local War = require(script.Parent.War)

local Gigs = {}

Gigs.extras = {} -- other things Night Shift shows: fn(player, view) (Server.Tips)

local L = G.Lines
local FLAT = Vector3.new(1, 0, 1)
local gigs = {} -- [id] = gig (see post)
local doing = {} -- [player] = the gig they took
local lastPost = {} -- [player] = os.clock()
local MIDDLE = {} -- [block name] = its middle on the ground
for _, block in Hoods.all() do
	MIDDLE[block.name] = Vector3.new(block.middle.X, 0, block.middle.Y)
end

Police.ILLEGAL.Package = true

local function money(n)
	return "$" .. tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end

local function rootOf(player)
	local character = player and player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function what(gig)
	local name = G.Kinds[gig.kind].Name
	return gig.block and name .. " on " .. gig.block or name
end

local function onBlock(position, block)
	return Hoods.at(position) == block and ((position - MIDDLE[block]) * FLAT).Magnitude < 90
end

local function heldBlocks(org)
	local list = {}
	for name in MIDDLE do
		if Territory.owner(name) == org then
			table.insert(list, name)
		end
	end
	table.sort(list)
	return list
end

-- The list Night Shift shows, and what you're doing.
local function viewFor(player)
	local org = Orgs.of(player)
	local list = {}
	for id, gig in gigs do
		if not gig.taker then
			table.insert(list, {
				id = id, k = gig.kind, p = gig.pay, c = gig.orgName, b = gig.block,
				mine = org ~= nil and org.id == gig.org or nil,
				left = math.max(0, math.floor(gig.at + G.Open - os.clock())),
			})
		end
	end
	table.sort(list, function(a, b)
		return a.p > b.p
	end)
	local gig = doing[player]
	local current = gig and {
		k = gig.kind, p = gig.pay, c = gig.orgName, b = gig.block,
		done = gig.kind == "Watch" and math.floor(gig.progress) or gig.kind == "Hold" and math.floor(os.clock() - gig.started) or nil,
		need = G.Kinds[gig.kind].Seconds,
		left = gig.ends and math.max(0, math.floor(gig.ends - os.clock())) or nil,
	}
	local view = { list = list, doing = current }
	local data = not org and Data.get(player)
	if data and data.Trial then -- crews you've been working for (Orgs.trial)
		local trial = {}
		for id, made in data.Trial do
			local crew = Orgs.byId(id)
			if crew and made > 0 then
				table.insert(trial, { n = Orgs.name(crew), m = made, t = Config.OrgTrial })
			end
		end
		view.trial = #trial > 0 and trial or nil
	end
	for _, fn in Gigs.extras do
		fn(player, view)
	end
	return view
end

local function send(player)
	if player.Parent then
		Remotes.Gigs:FireClient(player, viewFor(player))
	end
end

Gigs.send = send

local function sendAll()
	for _, player in Players:GetPlayers() do
		send(player)
	end
end

local function tellCrew(gig, text)
	Orgs.tellId(gig.org, G.Rank, text)
end

local function giveBack(gig)
	gigs[gig.id] = nil
	if gig.by and gig.by.Parent then
		Inventory.addCash(gig.by, gig.pay, "Gig not taken", nil, true)
		Remotes.notify(gig.by, L.BackCash:format(money(gig.pay)))
	else
		task.spawn(OrgStore.touch, gig.org, function(record)
			record.Vault += gig.pay
			OrgStore.log(record, "Night Shift", money(gig.pay) .. " back from a gig nobody took")
		end)
		tellCrew(gig, L.Back:format(money(gig.pay)))
	end
end

local function stopCar(gig)
	local car = gig.car
	gig.car = nil
	if car and not car.gone then
		car.lent = nil
		car.model:SetAttribute("Lent", nil)
		task.spawn(function()
			while not car.gone and Cars.busy(car) do
				task.wait(5)
			end
			if not car.gone then
				Cars.remove(car)
			end
		end)
	end
end

local function finish(gig, ok, why)
	local player = gig.taker
	gigs[gig.id] = nil
	if doing[player] == gig then
		doing[player] = nil
	end
	if player.Parent then
		Remotes.Waypoint:FireClient(player, nil, "Gig")
	end
	if gig.kind == "Hold" and player.Parent then
		local entry
		for _, e in Inventory.goods(player) do
			entry = entry or (e.K == "Package" and e or nil)
		end
		if entry then
			Inventory.takeGoods(player, Goods.key(entry), 1)
		end
	end
	if gig.kind == "Drive" then
		if ok and gig.car and not gig.car.gone then
			for _, seat in gig.car.seats do
				if seat.who then
					Cars.getOut(seat.who, true)
				end
			end
		end
		stopCar(gig)
	end
	if ok then
		Inventory.addCash(player, gig.pay, "Gig: " .. G.Kinds[gig.kind].Name, "crime")
		Orgs.trial(player, gig.org, gig.pay)
		Remotes.notify(player, L.Paid:format(money(gig.pay)))
		tellCrew(gig, L.Done:format(what(gig)))
		Moderation.log("Gigs", ("Did a gig for %s: %s, %s"):format(gig.orgName, what(gig), money(gig.pay)), player)
	else
		if player.Parent and why then
			Remotes.notify(player, why)
		end
		tellCrew(gig, L.Failed:format(what(gig)))
	end
	send(player)
end

-- Posting (from the Crew app) -------------------------------------------------------------------
function Gigs.post(player, kind, pay)
	local org = Orgs.of(player)
	local def = G.Kinds[kind]
	if not org or not def or not table.find(G.Pay, pay) then
		return
	elseif Orgs.rankOf(player) < G.Rank then
		return "A Crew Chief or higher posts gigs."
	elseif os.clock() - (lastPost[player] or -math.huge) < G.Every then
		return "Give it a minute."
	end
	local open = 0
	for _, gig in gigs do
		open += gig.org == org.id and 1 or 0
	end
	if open >= G.Most then
		return "The crew has " .. G.Most .. " gigs up already."
	end
	local root = rootOf(player)
	local block
	if kind == "Watch" then
		local held = heldBlocks(org)
		local here = root and Hoods.at(root.Position)
		block = table.find(held, here) and here or held[1]
		if not block then
			return "You don't hold a block to watch."
		end
	end
	if not root then
		return
	end
	local fromFund = org.acting == player and org.useFund and org.fund >= pay
	if not Orgs.payFor(player, pay, "Gig: " .. def.Name) then
		return money(pay) .. ", cash. You're short."
	end
	lastPost[player] = os.clock()
	local id = HttpService:GenerateGUID(false)
	gigs[id] = {
		id = id, kind = kind, pay = pay, org = org.id, orgName = Orgs.name(org), by = player,
		fromFund = fromFund, block = block, spot = root.Position, at = os.clock(),
	}
	Moderation.log("Gigs", ("Posted %s for %s"):format(what(gigs[id]), money(pay)), player)
	sendAll()
	return L.Posted:format(what(gigs[id]), money(pay))
end

-- Taking (from Night Shift) -------------------------------------------------------------------
function Gigs.take(player, id)
	local gig = gigs[id]
	local mine = Orgs.of(player)
	if doing[player] then
		return L.Busy
	elseif not gig or gig.taker then
		return L.Gone
	elseif mine and mine.id == gig.org then
		return L.Theirs
	elseif mine and Orgs.byId(gig.org) and War.fighting(mine, Orgs.byId(gig.org)) then
		return L.War
	elseif player:GetAttribute("Jailed") then
		return
	end
	local def = G.Kinds[gig.kind]
	if gig.kind == "Hold" and Inventory.addGoods(player, "Package", 1) < 1 then
		return "Your pockets are full."
	end
	if gig.kind == "Drive" then
		local spot = Cars.free(gig.spot, def.Kind)
		local ok, car = pcall(Cars.spawn, nil, { Id = HttpService:GenerateGUID(false), Kind = def.Kind, Tint = math.random(1, 4), Hurt = 0, Trunk = { Items = {}, Cash = 0, Guns = {} } }, spot)
		if not ok or not car then
			return "No car right now. Try another one."
		end
		car.lent = player
		car.model:SetAttribute("Lent", player.UserId)
		gig.car = car
		Remotes.Waypoint:FireClient(player, car.root.Position, "Gig", def.Within)
		Remotes.notify(player, L.Drive)
	end
	gig.taker, gig.started, gig.progress, gig.seen = player, os.clock(), 0, {}
	gig.ends = def.Within and os.clock() + def.Within or nil
	doing[player] = gig
	Protection.crime(player, "took a gig")
	if gig.kind == "Watch" then
		Remotes.Waypoint:FireClient(player, MIDDLE[gig.block] + Vector3.new(0, 3, 0), "Gig", def.Within)
		Remotes.notify(player, L.Watch:format(gig.block, def.Seconds / 60))
	elseif gig.kind == "Hold" then
		Remotes.notify(player, L.Hold:format(def.Seconds / 60))
	end
	tellCrew(gig, L.Taken:format(what(gig)))
	Moderation.log("Gigs", ("Took %s for %s"):format(what(gig), gig.orgName), player)
	sendAll()
end

local function step(gig, dt)
	local def = G.Kinds[gig.kind]
	local player = gig.taker
	local now = os.clock()
	if not player.Parent then
		finish(gig, false)
		return
	elseif gig.ends and now > gig.ends then
		finish(gig, false, L.Late)
		return
	end
	local root = rootOf(player)
	if gig.kind == "Watch" then
		if root and onBlock(root.Position, gig.block) then
			local before = math.floor(gig.progress / 60)
			gig.progress += dt
			if gig.progress >= def.Seconds then
				finish(gig, true)
				return
			elseif math.floor(gig.progress / 60) > before then
				Remotes.notify(player, L.Watching:format(math.floor(gig.progress / 60), def.Seconds / 60))
			end
			-- the point of it: who comes through
			for _, other in Players:GetPlayers() do
				local theirs = Orgs.of(other)
				local where = rootOf(other)
				if theirs and theirs.id ~= gig.org and other ~= player and where and onBlock(where.Position, gig.block) and not gig.seen[theirs.id] then
					gig.seen[theirs.id] = true
					local line = L.Seen:format(Orgs.name(theirs), gig.block)
					tellCrew(gig, line)
					Remotes.notify(player, "You saw " .. Orgs.name(theirs) .. "'s people. The crew knows.")
				end
			end
		end
	elseif gig.kind == "Hold" then
		if Goods.count(Inventory.goods(player), "Package") < 1 then
			finish(gig, false, L.Lost)
		elseif now - gig.started >= def.Seconds then
			finish(gig, true)
		end
	elseif gig.kind == "Drive" then
		local car = gig.car
		if not car or car.gone or not car.root.Parent then
			finish(gig, false, L.Wrecked)
		elseif ((car.root.Position - Config.Port.Buyer) * FLAT).Magnitude < def.Drop and Cars.speedOf(car) < 6 then
			finish(gig, true)
		elseif car.seats[1] and car.seats[1].who == player and not gig.driving then
			gig.driving = true
			Remotes.Waypoint:FireClient(player, Config.Port.Buyer + Vector3.new(0, 3, 0), "Gig", math.max(gig.ends - now, 10))
		end
	end
end

function Gigs.state()
	local out = {}
	for _, gig in gigs do
		table.insert(out, ("%s %s %s by %s taker %s progress %.0f"):format(gig.id:sub(1, 6), gig.kind, money(gig.pay), gig.orgName, gig.taker and gig.taker.Name or "-", gig.progress or 0))
	end
	return #out > 0 and table.concat(out, " | ") or "none"
end

function Gigs.list()
	local out = {}
	for id in gigs do
		table.insert(out, id)
	end
	return out
end

function Gigs.cleanup(player)
	local gig = doing[player]
	if gig then
		finish(gig, false)
	end
	for _, posted in gigs do
		if posted.by == player then
			posted.by = nil -- the money goes back to the Vault if nobody takes it
		end
	end
	lastPost[player] = nil
end

function Gigs.init()
	Orgs.acts.gig = function(player, value)
		local how, kind, pay = value:match("^(%a+)|(%a*)|?(%d*)$")
		if how == "post" then
			return Gigs.post(player, kind, tonumber(pay))
		end
	end
	table.insert(Orgs.extras, function(player, view)
		if not view.id then
			return
		end
		local list = {}
		for _, gig in gigs do
			if gig.org == view.id then
				table.insert(list, { k = gig.kind, p = gig.pay, b = gig.block, t = gig.taker and gig.taker.DisplayName or nil })
			end
		end
		view.gigs = { can = Orgs.rankOf(player) >= G.Rank, list = list }
	end)
	Security.on(Remotes.Gigs, { rate = 3, burst = 6, types = { "string", "string" } }, function(player, how, id)
		local said
		if how == "take" then
			said = Gigs.take(player, id)
		elseif how == "drop" and doing[player] then
			finish(doing[player], false, "You dropped the gig.")
		end
		if said then
			Remotes.notify(player, said)
		end
		send(player)
	end)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(1)
			local now = os.clock()
			local dt = now - last
			last = now
			for _, gig in table.clone(gigs) do
				local ok, err = pcall(function()
					if gig.taker then
						step(gig, dt)
					elseif now - gig.at > G.Open then
						giveBack(gig)
						sendAll()
					end
				end)
				if not ok then
					warn("Gigs: " .. tostring(err))
				end
			end
		end
	end)
end

return Gigs
