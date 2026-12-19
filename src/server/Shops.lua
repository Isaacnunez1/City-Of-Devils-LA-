--[[
	Shops: the owners, and who they pay. Every owner is somebody: some fold when
	you ask nicely, some won't until the window's gone and the place is wrecked.

	An owner who pays you expects something for it. When somebody hits the place
	you have a minute and a half to show up, or you don't get paid any more.
	Which shops pay who, and when, is saved with the organization.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Hoods = require(ReplicatedStorage.Shared.Hoods)
local Remotes = require(script.Parent.Remotes)
local Dialog = require(script.Parent.Dialog)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Moderation = require(script.Parent.Moderation)
local OrgStore = require(script.Parent.OrgStore)
local Orgs = require(script.Parent.Orgs)
local People = require(script.Parent.People)
local Protection = require(script.Parent.Protection)
local Reputation = require(script.Parent.Reputation)
local Territory = require(script.Parent.Territory)
local Trade = require(script.Parent.Trade)
local Use = require(script.Parent.Use)

local Shops = {}

local DAY = Config.DayLengthMinutes * 60
local rng = Random.new()
local shops = {} -- [name] = { name, spot, hood, chain, owner, person, payer, pressure, ... }

local NAMES = {
	"Mr. Ortega", "Doña Carmen", "Mr. Kim", "Old Walt", "Miss Renee", "Efraín", "Mr. Sarkis", "Yolanda", "Big Earl", "Mrs. Tran",
	"Rogelio", "Mr. Petrov", "Auntie Pearl", "Chava", "Mr. Osei", "Gloria", "Manny", "Mr. Haddad",
	"Mr. Salas", "Lupe", "Mr. Nguyen", "Miss Dolores", "Mrs. Park", "Mr. Castellanos", "Big Tina", "Wilmer", "Mr. Boyd", "Miss Loretta",
	"Octavio", "Mrs. Aguirre", "Samir", "Old Cleo", "Teresa", "Mr. Huang", "Berta", "Isidro",
}
local WOMEN = { Lupe = true, ["Miss Dolores"] = true, ["Mrs. Park"] = true, ["Big Tina"] = true, ["Miss Loretta"] = true, ["Mrs. Aguirre"] = true, Teresa = true, Berta = true,
	["Doña Carmen"] = true, ["Miss Renee"] = true, Yolanda = true, ["Mrs. Tran"] = true, ["Auntie Pearl"] = true, Gloria = true }
-- How they talk. tough = how much it takes.
local KINDS = {
	{
		tough = { 0.3, 0.5 }, near = "Please... just tell me what you want.", hello = "Please, no trouble. What do you need?", no = "I... I need to think about it.",
		yes = "Okay, okay. Just don't hurt nobody.", due = "Here, it's all there.", hit = "Please! I got kids!",
	},
	{
		tough = { 1, 1.8 }, near = "Alright, alright, stop. Let me think.", hello = "Buying something, or just standing there?", no = "I already pay rent. I ain't paying you too.",
		yes = "Fine. But if somebody comes in here, I better see you.", due = "Count it if you want.", hit = "You're gonna regret that!",
	},
	{
		tough = { 2, 3 }, near = "...My wife said this day would come.", hello = "Thirty years I been on this block. What do you want?", no = "I buried better men than you. Get out.",
		yes = "...You win. Don't make me say it twice.", due = "Take it and go.", hit = "That all you got?",
	},
	{
		tough = { 3, 4.2 }, near = "Enough. ...Enough. Say it one more time.", hello = "I know your type. Keep walking.", no = "Never. You hear me? Never.",
		yes = "God forgive me. Fine.", due = "I hope you choke on it.", hit = "Do it again. I ain't scared of you.",
	},
}

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function sound(kind, position)
	Remotes.WorldSound:FireAllClients(kind, position)
end

local function payerOf(shop)
	return shop.payer and Orgs.byId(shop.payer)
end

local function dueOf(shop, org)
	local entry = org.record.Shops and org.record.Shops[shop.name]
	return entry and entry.D
end

-- Other modules can give owners more to talk about (Fronts): offer(shop, player) returns a line
-- (or nil) and choices; answer(shop, player, key) handles them.
local extras = {}
function Shops.extra(offer, answer)
	table.insert(extras, { offer = offer, answer = answer })
end

function Shops.ownerOf(name)
	return shops[name] and shops[name].owner
end

function Shops.all()
	return shops
end

-- Seconds until the next envelope (0 = it's ready), or nil if they don't pay anybody here.
function Shops.due(shop)
	local org = payerOf(shop)
	local due = org and dueOf(shop, org)
	return due and math.max(due - os.time(), 0)
end

-- The front of the shop ------------------------------------------------------------
local function piece(shop, size, offset, color, material, class)
	local part = Instance.new(class or "Part")
	part.Size, part.Color, part.Material = size, color, material
	part.CFrame = shop.spot.CFrame * offset
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = shop.mess
	return part
end

-- Paint and posters on the glass go when the glass goes.
local function paint(shop, on)
	if not shop.paint then
		shop.paint = {}
		for _, look in workspace.City:GetDescendants() do
			local part = (look:IsA("SurfaceGui") or look:IsA("Decal")) and look.Parent
			if part and part:IsA("BasePart") and math.min(part.Size.X, part.Size.Z) < 0.2 then
				local at = shop.spot.CFrame:PointToObjectSpace(part.Position)
				if math.abs(at.X - shop.paneAt) < shop.pane / 2 and at.Y > 2 and at.Y < 9 and at.Z < -0.3 and at.Z > -0.95 then
					table.insert(shop.paint, { look, look:IsA("Decal") and look.Transparency, part, part.Transparency })
				end
			end
		end
	end
	for _, entry in shop.paint do
		local look, was = entry[1], entry[2]
		entry[3].Transparency = on and entry[4] or 1
		if was then
			look.Transparency = on and was or 1
		else
			look.Enabled = on
		end
	end
end

local function fix(shop)
	if shop.broken then
		paint(shop, true)
	end
	if shop.glass then
		shop.glass.Transparency, shop.glass.CanCollide = shop.clear, true
	end
	for part, cf in shop.fallen do
		part.CFrame = cf
	end
	table.clear(shop.fallen)
	shop.mess:ClearAllChildren()
	shop.broken, shop.wrecked, shop.boards = nil, nil, nil
end

local GLASS = Color3.fromRGB(176, 192, 194)

local function breakWindow(shop)
	if shop.broken then
		return
	end
	shop.broken = os.clock()
	Trade.hurt(shop.name, 0.15)
	paint(shop, false)
	local width = shop.pane
	local middle = CFrame.new(shop.paneAt, 5.3, 0)
	sound("Glass", (shop.spot.CFrame * middle).Position)
	if shop.glass then -- you can climb right in
		shop.glass.Transparency, shop.glass.CanCollide = 1, false
	end
	-- what's left of the glass, still in the frame
	for i = 0, math.floor(width / 1.1) do
		for _, top in { true, false } do
			local tall = rng:NextNumber(0.4, top and 2.6 or 1.5)
			local wedge = piece(shop, Vector3.new(0.06, tall, rng:NextNumber(0.6, 1.3)),
				middle * CFrame.new(-width / 2 + 0.5 + i * 1.1, top and 3.7 - tall / 2 or -3.7 + tall / 2, -0.06)
					* CFrame.Angles(0, math.rad(rng:NextNumber() < 0.5 and 90 or -90), 0) * CFrame.Angles(top and math.pi or 0, 0, 0),
				GLASS, Enum.Material.SmoothPlastic, "WedgePart")
			wedge.Transparency = 0.45
			wedge.Reflectance = 0.12
		end
	end
	-- and the rest, all over the sidewalk
	for _ = 1, 26 do
		local shard = piece(shop, Vector3.new(0.04, rng:NextNumber(0.2, 0.8), rng:NextNumber(0.15, 0.6)),
			CFrame.new(shop.paneAt + rng:NextNumber(-width / 2, width / 2), shop.floor + 0.03, -1.2 - rng:NextNumber() ^ 1.6 * 4.5)
				* CFrame.Angles(0, rng:NextNumber(0, 6.28), math.pi / 2), GLASS, Enum.Material.SmoothPlastic, "WedgePart")
		shard.Transparency = 0.2
		shard.Reflectance = 0.15
	end
end

local function board(shop) -- somebody nails plywood over the hole
	shop.boards = true
	local width = shop.pane
	for i = 1, 4 do
		piece(shop, Vector3.new(width + rng:NextNumber(0, 0.8), 1.9, 0.12),
			CFrame.new(shop.paneAt + rng:NextNumber(-0.2, 0.2), 1.6 + (i - 0.5) * 1.95, -0.8 - i * 0.015) * CFrame.Angles(0, 0, rng:NextNumber(-0.03, 0.03)),
			Color3.fromRGB(128, 104, 76):Lerp(Color3.fromRGB(92, 78, 62), rng:NextNumber()), Enum.Material.WoodPlanks)
	end
end

local LITTER = {
	{ Color3.fromRGB(126, 100, 72), Enum.Material.Cardboard }, { Color3.fromRGB(112, 60, 50), Enum.Material.Metal },
	{ Color3.fromRGB(70, 84, 74), Enum.Material.SmoothPlastic }, { Color3.fromRGB(150, 144, 130), Enum.Material.SmoothPlastic },
}

local function wreck(shop) -- everything that can go over goes over
	shop.wrecked = os.clock()
	Trade.hurt(shop.name, 0.3)
	local stands = {}
	for _, part in shop.spot:GetDescendants() do
		if part:IsA("BasePart") and part:GetAttribute("Tips") then
			table.insert(stands, part)
		end
	end
	if #stands == 0 then
		for _, part in shop.spot:GetDescendants() do
			if part:IsA("BasePart") and part:GetAttribute("Stock") then
				table.insert(stands, part)
			end
		end
	end
	for k, part in stands do
		task.delay(k * 0.35, function()
			if not shop.wrecked then
				return
			end
			local half = part.Size / 2
			if part:GetAttribute("Tips") and k % 4 ~= 0 then
				shop.fallen[part] = part.CFrame
				local foot = part.CFrame * CFrame.new(0, -half.Y, -half.Z)
				part.CFrame = foot * CFrame.Angles(math.rad(-84), 0, 0) * CFrame.new(0, half.Y, half.Z)
			end
			sound(k % 2 == 0 and "Glass" or "Wood", part.Position)
			for _ = 1, 5 do
				local look = pick(LITTER)
				local junk = piece(shop, Vector3.new(0.6, 0.5, 0.45) * rng:NextNumber(0.6, 1.5), CFrame.identity, look[1], look[2])
				junk.CFrame = part.CFrame * CFrame.new(rng:NextNumber(-2, 2), 0.5, -half.Z - 0.6) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
				junk.Anchored, junk.CanCollide = false, true
				junk.CollisionGroup = "People"
				junk.AssemblyLinearVelocity = Vector3.new(rng:NextNumber(-7, 7), rng:NextNumber(3, 8), rng:NextNumber(-7, 7))
				task.delay(4, function()
					junk.Anchored, junk.CanCollide = true, false
				end)
			end
		end)
	end
end

-- The shop this is in, or nil.
function Shops.at(part)
	for _, shop in shops do
		if part:IsDescendantOf(shop.spot) then
			return shop
		end
	end
	return nil
end

-- Why you can't buy anything here right now, or nil if you can.
function Shops.shut(part)
	local shop = Shops.at(part)
	if not shop then
		return nil
	elseif not shop.staffed or shop.person and not shop.person:alive() then -- (staffed with no body: they're there, nobody's close enough to see them)
		return "Nobody's behind the counter."
	elseif shop.wrecked then
		return "Everything's on the floor."
	elseif shop.hit and not shop.hit.by then
		return "Not while that's going on."
	end
	return nil
end

-- Trouble -------------------------------------------------------------------------------
local function quit(shop, org, why)
	shop.payer = nil
	shop.hit = nil
	Orgs.write(org, function(record)
		record.Shops[shop.name] = nil
		return true
	end)
	for path in org.pending.nudge do
		if path:find("Shops|" .. shop.name .. "|", 1, true) == 1 then
			org.pending.nudge[path] = nil
		end
	end
	if why then
		Orgs.news(org, 1, why)
	end
end

-- How long they'll hold out: long enough for whoever's closest to really get there (owner, Dec 19).
local function patience(shop, org)
	local closest = math.huge
	for _, member in Orgs.here(org) do
		local root = member.Character and member.Character:FindFirstChild("HumanoidRootPart")
		if root then
			closest = math.min(closest, (root.Position - shop.spot.Position).Magnitude)
		end
	end
	local H = Config.ShopHelp
	return math.clamp(H.Least + (closest < math.huge and closest or 0) / H.Pace, H.Least, H.Most)
end
-- Takes the mark off everybody's map again.
local function unmark(shop, org)
	for _, member in Orgs.here(org) do
		Remotes.Waypoint:FireClient(member, nil, shop.name)
	end
end

-- Somebody hit a place that pays for protection. by = the player, or nil for some fool off the street.
local function attacked(shop, by, seconds)
	local org = payerOf(shop)
	if not org or shop.hit then
		return
	end
	if by and Orgs.of(by) == org then
		Orgs.nudge(org, "Shops", shop.name, "L", -25)
		Territory.feel(org, shop.hood, 0, -4, 5)
		if Orgs.level(org, "Shops", shop.name, "L") <= 0 then
			quit(shop, org, shop.owner .. " at " .. shop.name .. " won't pay you any more.")
		end
		return
	end
	seconds = seconds or patience(shop, org)
	local hit = { by = by, till = os.clock() + seconds }
	shop.hit = hit
	Orgs.news(org, 1, by and ("Somebody's smashing up %s! %s."):format(shop.name, Looks.describe(by)) or "Somebody's hitting " .. shop.name .. "! Get over there.")
	for _, member in Orgs.here(org) do
		Remotes.Waypoint:FireClient(member, shop.spot.Position, shop.name, seconds)
	end
	task.spawn(function()
		while shop.hit == hit and os.clock() < hit.till do
			for _, member in Orgs.here(org) do
				if member ~= by and Use.alive(member) and not member:GetAttribute("Inside") and Use.near(member, shop.spot, 40) then
					hit.helped = true
				end
			end
			if hit.helped and by then
				break
			end
			task.wait(0.5)
		end
		if shop.hit ~= hit then
			return
		end
		if not by then
			return -- the fool's own story decides that one (trouble)
		end
		shop.hit = nil
		unmark(shop, org)
		if hit.helped then
			Orgs.nudge(org, "Shops", shop.name, "L", 5)
			Territory.feel(org, shop.hood, 0, 3)
		else
			Territory.feel(org, shop.hood, -3, -6)
			quit(shop, org, "Nobody showed up. " .. shop.name .. " don't pay you any more.")
		end
	end)
end

-- The owner -----------------------------------------------------------------------------
local function home(shop)
	local at = shop.spot.CFrame * shop.home -- behind the counter
	return Vector3.new(at.X, shop.spot.Position.Y + shop.floor, at.Z)
end

local function lookAt(shop) -- they watch the door
	return (shop.spot.CFrame * CFrame.new(shop.doorAt, 0, 0)).Position
end

local talk, after, fold, wake

local function score(shop, org)
	local value = (shop.pressure[org.id] or 0)
		+ Territory.fear(org, shop.hood) / 30 + Territory.respect(org, shop.hood) / 35
	if Territory.owner(shop.hood) == org then
		value += 1
	end
	if shop.chain then
		value -= 1
	end
	local payer = payerOf(shop)
	if payer and payer ~= org then
		value -= 0.5 + Orgs.level(payer, "Shops", shop.name, "L") / 30
	end
	return value
end

local function press(shop, org, by)
	shop.pressure[org.id] = math.min((shop.pressure[org.id] or 0) + by, 8)
end

-- They pay you from now on.
local function agree(shop, org, player)
	local before = payerOf(shop)
	local ok = Orgs.write(org, function(record)
		local entry = record.Shops[shop.name] or {}
		entry.D = math.max(entry.D or 0, os.time() + DAY) -- the first one comes quicker
		entry.L = math.max(entry.L or 0, 20)
		record.Shops[shop.name] = entry
		OrgStore.log(record, player.DisplayName, "got " .. shop.name .. " paying")
		return true
	end)
	if not ok then
		return false
	end
	shop.payer = org.id
	shop.hit = nil
	if before and before ~= org then
		task.spawn(quit, shop, before, shop.name .. " pays " .. Orgs.name(org) .. " now.")
		shop.payer = org.id
	end
	Reputation.add(player, 4)
	Moderation.log("Shop", player.Name .. " got " .. shop.name .. " paying " .. org.record.Name)
	return true
end

local function collect(shop, org, player)
	local ready = false
	local ok = Orgs.write(org, function(record)
		local entry = record.Shops[shop.name]
		ready = entry ~= nil and (entry.D or 0) <= os.time()
		if not ready then
			return false
		end
		entry.D = os.time() + Config.ShopPayDays * DAY
		return true
	end)
	if not ok or not ready or not player.Parent then
		return
	end
	local range = Config.ShopPay[shop.chain and "Chain" or "Family"]
	local week = 1 + Trade.luck(shop.name) * 0.35 -- they can't give you what they didn't make
	local amount = math.floor(rng:NextInteger(range[1], range[2]) * week / 5) * 5
	if not Inventory.addCash(player, amount, "Envelope from " .. shop.name, "crime") then
		return
	end
	Reputation.add(player, 1)
	Orgs.nudge(org, "Shops", shop.name, "L", 2)
	Territory.feel(org, shop.hood, 0, 1)
	local hate = Territory.resentment(org, shop.hood)
	if rng:NextNumber() < (hate - 50) / 100 and Orgs.level(org, "Shops", shop.name, "L") < 50 then
		task.delay(20, function()
			if payerOf(shop) == org then
				quit(shop, org, shop.owner .. " at " .. shop.name .. " is done paying. People here can't stand you.")
			end
		end)
	end
	return amount
end

local function swing(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animator then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://522635514"
		local track = animator:LoadAnimation(animation)
		track.Priority = Enum.AnimationPriority.Action
		track:Play(0.05, 1, 1.4)
	end
end

local function answer(shop, player, key)
	local org = Orgs.of(player)
	local person, kind = shop.person, shop.kind
	if key == "ask" and not org and person and person:alive() then
		person:say("Protection from who? You're by yourself.")
		Remotes.notify(player, "You need a crew first. Start one in the Crew app on your phone.")
		return
	end
	if not org or not person or not person:alive() then
		return
	end
	if key == "envelope" then
		if payerOf(shop) == org and collect(shop, org, player) then
			person:say(kind.due)
		end
	elseif key == "drop" then
		if payerOf(shop) == org then
			quit(shop, org, player.DisplayName .. " let " .. shop.name .. " off the hook.")
			Territory.feel(org, shop.hood, -2, 5, -8)
			person:say("You mean that? ...Thank you.")
		end
	elseif key == "ask" then
		Protection.crime(player, "leaned on a shop", "Extortion")
		local payer = payerOf(shop)
		if payer and payer ~= org and Orgs.level(payer, "Shops", shop.name, "L") >= 50 then
			Orgs.news(payer, 1, shop.owner .. " at " .. shop.name .. ": somebody's in here asking me to pay them. " .. Looks.describe(player) .. ".")
		end
		if os.clock() > (shop.asked[org.id] or 0) then
			shop.asked[org.id] = os.clock() + 20
			if (shop.pressure[org.id] or 0) < 1.2 then -- words only go so far
				press(shop, org, 0.6)
			end
			Territory.feel(org, shop.hood, 1)
		end
		if fold(shop, org, player) then
			talk(shop, player, kind.yes)
		else
			talk(shop, player, payer and payer ~= org and "I already pay somebody. Talk to them." or shop.tough - score(shop, org) < 1 and kind.near or kind.no)
		end
	elseif key == "hit" then
		if os.clock() < (shop.swung or 0) then
			return
		end
		shop.swung = os.clock() + 3
		Protection.crime(player, "roughed up a shop owner", "Assault")
		swing(player)
		task.wait(0.22)
		if not person:alive() or not Use.near(player, person.root) then
			return
		end
		sound("Hit", person.root.Position)
		person:face(player.Character.HumanoidRootPart.Position)
		person:knock(2.6)
		People.danger(person.root.Position, 28)
		press(shop, org, 1.4)
		Territory.feel(org, shop.hood, 6, -2, 3)
		attacked(shop, player)
		task.delay(1, person.say, person, kind.hit)
		if person.humanoid.Health > 30 then
			person.humanoid:TakeDamage(12)
		end
		task.spawn(after, shop, org, player)
	end
end

-- E on the owner. line = what they just said, or nil for hello.
function talk(shop, player, line)
	local person = shop.person
	if not person or not person:alive() then
		return
	end
	person:face(player.Character.HumanoidRootPart.Position)
	local org = Orgs.of(player)
	local choices = {}
	local more, by = {}, {} -- what other modules add
	for _, e in extras do
		local said, list = e.offer(shop, player)
		line = line or said
		for _, c in list or {} do
			table.insert(more, c)
			by[c[1]] = e
		end
	end
	if not org then
		line = line or rng:NextNumber() < 0.6 and Trade.word(shop.name) or shop.kind.hello
		table.insert(choices, { "ask", "You need protection around here" })
		table.insert(choices, { "leave", "Leave" })
	elseif payerOf(shop) == org then
		local left = Shops.due(shop) or 0
		if left <= 0 then
			line = line or "I got it right here."
			table.insert(choices, { "envelope", "Pick up the envelope" })
		else
			local days = math.ceil(left / DAY)
			line = line or ("Come back in " .. (days <= 1 and "a day" or days .. " days") .. ".")
		end
		table.insert(choices, { "leave", "Leave" })
		table.insert(choices, { "drop", "You don't have to pay any more" })
	else
		line = line or shop.kind.hello
		table.insert(choices, { "ask", "You need protection around here" })
		table.insert(choices, { "hit", "Rough them up" })
		table.insert(choices, { "leave", "Leave" })
	end
	for i, c in more do
		table.insert(choices, i, c)
	end
	Dialog.open(player, person.root, shop.owner .. ", " .. shop.name, line, choices, function(key)
		if by[key] then
			by[key].answer(shop, player, key)
		else
			answer(shop, player, key)
		end
	end)
end

local opened

-- They've had enough: they pay from now on. True if they do.
function fold(shop, org, player)
	if payerOf(shop) == org or score(shop, org) < shop.tough or not agree(shop, org, player) then
		return false
	end
	Remotes.notify(player, shop.name .. " pays your crew now. Come back in a day for the envelope.")
	return true
end

-- After a hit, a window or a wrecked shop: what that did to them.
function after(shop, org, player)
	task.wait(2.9) -- getting up
	local person = shop.person
	if not person or not person:alive() or payerOf(shop) == org then
		return
	end
	if fold(shop, org, player) then
		person:say(shop.kind.yes)
	else
		local close = shop.tough - score(shop, org) < 1.5
		person:say(close and shop.kind.near or shop.kind.no)
		if close and Use.near(player, person.root) then
			talk(shop, player, shop.kind.near)
		end
	end
end
local function died(shop, killer)
	shop.person, shop.staffed = nil, nil
	shop.pressure = {}
	shop.openAt = os.clock() + rng:NextInteger(Config.OwnerReplaceSeconds[1], Config.OwnerReplaceSeconds[2])
	local org = killer and Orgs.of(killer)
	if org then
		Territory.feel(org, shop.hood, 9, -8, 10)
	end
	local payer = payerOf(shop)
	if payer then
		task.spawn(quit, shop, payer, shop.owner .. " at " .. shop.name .. " is dead. Nobody's paying you there.")
	end
end

function opened(shop)
	shop.openAt = nil
	shop.kind = pick(KINDS)
	shop.tough = rng:NextNumber(shop.kind.tough[1], shop.kind.tough[2])
	shop.owner = pick(NAMES)
	shop.pressure, shop.asked = {}, {}
	shop.look = rng:NextInteger(1000, 99999)
	shop.staffed = true
end

-- There are close to 200 shops: the owner only has a body while somebody is around to see it.
local AWAKE, ASLEEP = 150, 210
function wake(shop)
	if shop.person or shop.waking or not shop.staffed then
		return
	end
	shop.waking = true
	local ok, person = pcall(People.make, home(shop), shop.look, WOMEN[shop.owner] and "her" or "him")
	shop.waking = nil
	if not ok then
		return
	end
	person.brave = true -- it's their shop
	person.onFall = function(killer)
		died(shop, killer)
	end
	person:face(lookAt(shop))
	shop.person = person
	local prompt = Use.prompt(person.root, "Talk", shop.owner, 0) -- (no Use.first: their counter is right in front of them, so what you look at decides)
	prompt.MaxActivationDistance = 8.5 -- across the counter
	Use.on(prompt, person.root, function(player)
		talk(shop, player)
	end)
end

local function tend() -- wake them or let them go, the ones closest to somebody first
	local near, due = {}, {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(near, root.Position)
		end
	end
	for _, shop in shops do
		local far = math.huge
		for _, at in near do
			far = math.min(far, (at - shop.spot.Position).Magnitude)
		end
		if shop.staffed and not shop.person and far < AWAKE then
			table.insert(due, { shop, far })
		elseif shop.person and far > ASLEEP and not shop.hit and not shop.person.held then
			shop.person:remove()
			shop.person = nil
		end
	end
	table.sort(due, function(a, b)
		return a[2] < b[2]
	end)
	for i = 1, math.min(4, #due) do
		task.spawn(wake, due[i][1])
	end
end

-- Some fool off the street tries a shop that pays you.
local function trouble(shop, org)
	wake(shop)
	local at = home(shop) + shop.spot.CFrame.LookVector * 5 -- across the counter from them
	local function watched(range) -- is a player close enough to see him show up?
		for _, player in Players:GetPlayers() do
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root and (root.Position - at).Magnitude < range then
				return true
			end
		end
		return false
	end
	-- nobody around: he's in there already. He only walks in when somebody could watch him do it.
	local walks = watched(120)
	local ok, fool = pcall(People.make, walks and People.hiddenCorner(shop.spot.Position, 50, 170) or at)
	if not ok then
		return
	end
	fool.brave = true
	local function there()
		return ((fool.root.Position - at) * Vector3.new(1, 0, 1)).Magnitude < 5 and math.abs(fool.root.Position.Y - at.Y) < 6
	end
	local function put()
		fool.model:PivotTo(CFrame.new(at + Vector3.new(0, (fool.model:GetAttribute("StandHeight") or 3) + 0.1, 0)))
	end
	local over = false
	local function finish(chased)
		if over then
			return
		end
		over = true
		shop.hit = nil
		unmark(shop, org)
		if payerOf(shop) ~= org then
			return
		end
		if chased then
			Orgs.nudge(org, "Shops", shop.name, "L", 8)
			Territory.feel(org, shop.hood, 1, 4, -2)
			if shop.person then
				shop.person:say("That's what I pay you for.")
			end
		else
			Orgs.nudge(org, "Shops", shop.name, "L", -30)
			Territory.feel(org, shop.hood, -2, -5)
			if Orgs.level(org, "Shops", shop.name, "L") <= 0 then
				quit(shop, org, "Nobody showed up. " .. shop.name .. " don't pay you any more.")
			else
				Orgs.news(org, 1, shop.owner .. " at " .. shop.name .. ": where were you? Last time I put up with that.")
			end
		end
	end
	fool.onFall = function()
		finish(true)
	end
	if walks then
		fool:go(at)
	end
	if not fool:alive() then
		return
	elseif not there() then -- a door or a fence stopped him: never a call for help with nobody there (owner, Dec 19)
		if watched(25) then
			fool:leave()
			return
		end
		put()
	end
	if shop.person then
		fool:face(shop.person.root.Position)
	end
	fool:say("Open the register. Now!")
	local seconds = patience(shop, org)
	attacked(shop, nil, seconds)
	local prompt = Use.first(Use.prompt(fool.root, "Run him off", "Trouble at " .. shop.name, 1))
	Use.on(prompt, fool.root, function(player)
		if Orgs.of(player) == org and not over then
			prompt:Destroy()
			swing(player)
			sound("Hit", fool.root.Position)
			fool:knock(1.4)
			finish(true)
			Reputation.add(player, 2)
			task.wait(2)
			fool:say("Alright, alright! I'm gone!")
			fool:leave(19)
		end
	end)
	local began = os.clock()
	local till = began + seconds
	while not over and fool:alive() and os.clock() < till do
		task.wait(1)
		for _, member in Orgs.here(org) do -- you're pulling up: he's still at it when you walk in
			if Use.alive(member) and Use.near(member, shop.spot, 160) and os.clock() - began < Config.ShopHelp.Most + 60 then
				till = math.max(till, os.clock() + Config.ShopHelp.Stay)
			end
		end
		if not over and fool:alive() and not there() and not watched(25) then
			put()
		end
		if rng:NextNumber() < 0.06 then
			fool:say(pick({ "I said everything!", "Hurry up!", "You think I'm playing?" }))
		end
	end
	if not over and fool:alive() then
		breakWindow(shop)
		prompt:Destroy()
		finish(false)
		fool:leave(19)
	elseif not over then -- gone some other way
		over = true
		shop.hit = nil
		unmark(shop, org)
	end
end
-- Test hook: one at this shop, now.
function Shops.rob(name)
	local shop = shops[name]
	local org = shop and payerOf(shop)
	if org then
		task.spawn(trouble, shop, org)
	end
	return org ~= nil
end
function Shops.pay(name, player) -- test hook: they pay the player's crew
	return agree(shops[name], Orgs.of(player), player)
end
Shops.trouble = trouble

local panes
local function setup(spot)
	local shop = {
		name = spot:GetAttribute("Name"), spot = spot, chain = spot:GetAttribute("Chain"), width = spot:GetAttribute("Width"),
		floor = spot:GetAttribute("Floor") or 0, hood = Hoods.at(spot.Position + spot.CFrame.LookVector * 3), pressure = {}, asked = {},
		openAt = 0, fallen = {}, home = spot:GetAttribute("Home") or Vector3.new(spot:GetAttribute("Width") / 2 - 6, 0, 17),
	}
	shop.paneAt, shop.pane = spot:GetAttribute("Glass") or -2.2, spot:GetAttribute("GlassWide") or shop.width - 7.5 -- the window
	shop.doorAt = spot:GetAttribute("Door") or shop.width / 2 - 3.6
	shop.district = Hoods.district(spot.Position)
	shops[shop.name] = shop
	Trade.add(shop.name)
	if not panes then -- every shop window in the city, looked up once
		panes = {}
		for _, part in workspace.City:GetDescendants() do
			if part.Name == "ShopGlass" then
				table.insert(panes, part)
			end
		end
	end
	for _, part in panes do
		if (part.Position - (spot.CFrame * CFrame.new(shop.paneAt, 5.3, 0)).Position).Magnitude < 1.2 then
			shop.glass, shop.clear = part, part.Transparency
		end
	end
	shop.mess = Instance.new("Folder")
	shop.mess.Name = "Mess"
	shop.mess.Parent = spot

	local function handle(offset, words, hold, act)
		local grip = Instance.new("Part")
		grip.Name = "Grip"
		grip.Size = Vector3.one
		grip.Transparency = 1
		grip.Anchored, grip.CanCollide, grip.CanTouch, grip.CanQuery = true, false, false, false
		grip.CFrame = spot.CFrame * offset
		grip.Parent = spot
		local prompt = Use.prompt(grip, words, shop.name, hold)
		prompt.MaxActivationDistance = 5
		Use.on(prompt, grip, function(player)
			if not Orgs.of(player) then
				Remotes.notify(player, "Not without people behind you.")
				return
			end
			act(player, Orgs.of(player))
		end)
		return prompt
	end
	shop.window = handle(CFrame.new(shop.paneAt - 1.3, 3.6, -1), "Break the window", 2, function(player, org)
		if shop.broken then
			return
		end
		swing(player)
		breakWindow(shop)
		Protection.crime(player, "broke a shop window", "Window")
		People.danger(spot.Position, 45)
		press(shop, org, 1)
		Territory.feel(org, shop.hood, 4, -2, 2)
		attacked(shop, player)
		if shop.person then
			shop.person:say(pick({ "My window!", "Are you crazy?", "You're paying for that!" }))
		end
		task.spawn(after, shop, org, player)
	end)
	shop.door = handle(CFrame.new(shop.doorAt - 1, 3.6, 8), "Wreck the place", 6, function(player, org)
		if shop.wrecked or not shop.broken then
			return
		end
		swing(player)
		wreck(shop)
		Protection.crime(player, "wrecked a shop", "Wreck")
		People.danger(spot.Position, 60)
		press(shop, org, 1.6)
		Territory.feel(org, shop.hood, 7, -4, 5)
		Reputation.add(player, 2)
		attacked(shop, player)
		if shop.person then
			shop.person:say("Stop! Stop it! That's everything I have!")
		end
		task.spawn(after, shop, org, player)
	end)
	shop.door.Enabled = false
end

-- Shops that already pay somebody here (saved from before).
local function remember(shop)
	local payer = payerOf(shop)
	if payer and #Orgs.here(payer) > 0 then
		shop.alone = nil
		if not dueOf(shop, payer) then
			shop.payer = nil
		end
		return
	elseif shop.payer then
		shop.alone = shop.alone or os.clock()
		if os.clock() - shop.alone < Config.TurfGraceSeconds then
			return
		end
		shop.payer, shop.alone = nil, nil
	end
	local best, most
	for _, org in OrgStore.all() do
		if not org.closing and not org.gone and #Orgs.here(org) > 0 and dueOf(shop, org) then
			local loyal = Orgs.level(org, "Shops", shop.name, "L")
			if not best or loyal > most then
				best, most = org, loyal
			end
		end
	end
	shop.payer = best and best.id
end

function Shops.init()
	local spots = workspace:WaitForChild("Shops", 10)
	if not spots then
		return
	end
	for _, spot in spots:GetChildren() do
		setup(spot)
	end
	-- gunfire close by: whoever runs the shop gets down behind the counter until it's quiet
	People.onDanger(function(position, range)
		for _, shop in shops do
			local person = shop.person
			if person and person:alive() and not person.held and (person.root.Position - position).Magnitude < range then
				local until_ = os.clock() + rng:NextNumber(9, 15)
				person.down = until_
				person.model:SetAttribute("Crouching", true)
				if rng:NextNumber() < 0.6 then
					person:say(pick({ "Get down!", "Not in here! Not in here!", "Take it outside!", "I'm calling somebody!" }))
				end
				task.delay(until_ - os.clock(), function()
					if person.down == until_ and person:alive() then
						person.model:SetAttribute("Crouching", nil)
					end
				end)
			end
		end
	end)
	People.places = function(near) -- somewhere open to walk into, and where to stand in there (in near's district)
		local district = near and Hoods.district(near) or "The Flats"
		local open = {}
		for _, shop in shops do
			if shop.staffed and not shop.wrecked and not shop.hit and shop.district == district then
				table.insert(open, shop)
			end
		end
		local shop = #open > 0 and pick(open)
		if not shop then
			return nil
		end
		Trade.visit(shop.name)
		local at = shop.spot.CFrame * CFrame.new(shop.doorAt - rng:NextNumber(0.4, 2.9), 0, rng:NextNumber(4, 10))
		return Vector3.new(at.X, shop.spot.Position.Y + shop.floor, at.Z), home(shop)
	end
	table.insert(Orgs.extras, function(player, view)
		local org = Orgs.of(player)
		if org then
			view.shops = {}
			for _, shop in shops do
				if payerOf(shop) == org then
					table.insert(view.shops, { n = shop.name, o = shop.owner, d = Shops.due(shop) or 0, h = shop.hood })
				end
			end
			table.sort(view.shops, function(a, b)
				return a.d < b.d
			end)
		end
	end)
	task.spawn(function()
		while true do
			tend()
			task.wait(0.7)
		end
	end)
	task.spawn(function()
		while true do
			local now = os.clock()
			for _, shop in shops do
				local ok, err = pcall(function()
					if shop.openAt and now > shop.openAt then
						fix(shop)
						opened(shop)
					end
					remember(shop)
					if shop.broken and not shop.boards and now - shop.broken > 60 then
						board(shop)
					elseif shop.broken and now - math.max(shop.broken, shop.wrecked or 0) > Config.ShopFixDays * DAY then
						fix(shop)
					end
					shop.window.Enabled = not shop.broken and shop.person ~= nil
					shop.door.Enabled = shop.broken ~= nil and not shop.wrecked and shop.person ~= nil
					for id, value in shop.pressure do -- they calm down, about one notch a day
						shop.pressure[id] = math.max(value - 2 / DAY, 0)
					end
					local person = shop.person
					if person and person:alive() and not person.walking and not person.humanoid.PlatformStand and ((person.root.Position - home(shop)) * Vector3.new(1, 0, 1)).Magnitude > 1.8 then
						person.walking = true
						task.spawn(function()
							person:go(home(shop))
							if person:alive() and ((person.root.Position - home(shop)) * Vector3.new(1, 0, 1)).Magnitude > 1.8 then -- stuck behind something
								person.model:PivotTo(CFrame.new(home(shop) + Vector3.new(0, (person.model:GetAttribute("StandHeight") or 3) + 0.1, 0)))
							end
							person:face(lookAt(shop))
							person.walking = nil
						end)
					end
					if person and person.humanoid.Health < 100 and now - (shop.swung or 0) > 60 then
						person.humanoid.Health += 1
					end
				end)
				if not ok then
					warn("Shops: " .. tostring(err))
				end
			end
			task.wait(2)
		end
	end)
	task.spawn(function() -- now and then, one of the shops that pay gets a visit
		while true do
			task.wait(rng:NextNumber(Config.TroubleEvery[1], Config.TroubleEvery[2]))
			local paying = {}
			for _, shop in shops do
				local org = payerOf(shop)
				if org and shop.staffed and not shop.hit and #Orgs.here(org) > 0 then
					table.insert(paying, { shop, org })
				end
			end
			if #paying > 0 then
				task.spawn(trouble, table.unpack(pick(paying)))
			end
		end
	end)
end

return Shops
