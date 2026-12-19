--[[
	Inventory: what each player carries. The server is the only one who can
	change it. Guns are Tools in your backpack, but the real record (and the
	ammo count) lives here, so a cheat can't give itself a gun or bullets.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local County = require(ReplicatedStorage.Shared.County)
local Items = require(ReplicatedStorage.Shared.Items)
local Weapons = require(ReplicatedStorage.Shared.Weapons)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Shapes = require(ReplicatedStorage.Shared.Shapes)
local Threads = require(ReplicatedStorage.Shared.Threads)
local Data = require(script.Parent.Data)
local Remotes = require(script.Parent.Remotes)

local Inventory = {}

local earnHook = nil -- called with (player, amount) for money actually earned

function Inventory.setEarnHook(fn)
	earnHook = fn
end

-- Money ---------------------------------------------------------------------
-- Cash on you is in two places: your pockets (data.Cash, data.Dirty, never more than
-- Config.Duffel.Pocket) and the duffel bag in your left hand (data.Bag = { C = cash, D = dirty }).
-- Inventory.cash and Inventory.dirty count both; spending takes from your pockets first.
local POCKET = Config.Duffel.Pocket

local function bagOf(data)
	local bag = data.Bag
	if bag and (bag.C or 0) <= 0 then
		data.Bag = nil
		return nil
	end
	return bag
end

local function total(data)
	local bag = bagOf(data)
	return data.Cash + (bag and bag.C or 0)
end

local function totalDirty(data)
	local bag = bagOf(data)
	return math.min(data.Dirty or 0, data.Cash) + (bag and math.min(bag.D or 0, bag.C) or 0)
end

-- How much they like to keep on them when there's a bag (they pick it in the pockets window).
local function keeps(data)
	return math.clamp(math.floor(tonumber(data.Keep) or Config.Duffel.Keep), 0, POCKET)
end

-- More than your pockets hold: the big money goes in the bag (you grab one if you haven't got one)
-- and what you like to carry stays on you. What's in the bag stays there until you take it out.
-- Returns true if a bag just appeared.
local function settle(data)
	data.Dirty = math.clamp(data.Dirty or 0, 0, data.Cash)
	local had = bagOf(data) ~= nil
	if data.Cash > POCKET then
		local extra = data.Cash - keeps(data)
		local dirty = math.floor(data.Dirty * extra / data.Cash)
		data.Cash, data.Dirty = data.Cash - extra, data.Dirty - dirty
		local bag = data.Bag or { C = 0, D = 0 }
		bag.C, bag.D = bag.C + extra, (bag.D or 0) + dirty
		data.Bag = bag
	end
	if data.Bag then
		data.Bag.D = math.clamp(data.Bag.D or 0, 0, data.Bag.C)
	end
	return not had and bagOf(data) ~= nil
end

-- Takes exactly clean + dirty dollars: your pockets first, then the bag.
local function drawSplit(data, clean, dirty)
	for _, inBag in { false, true } do
		local bag = inBag and bagOf(data)
		if inBag and not bag then
			break
		end
		local have = inBag and bag.C or data.Cash
		local haveDirty = inBag and math.min(bag.D or 0, bag.C) or math.min(data.Dirty or 0, data.Cash)
		local c = math.min(clean, have - haveDirty)
		local d = math.min(dirty, haveDirty)
		clean, dirty = clean - c, dirty - d
		if inBag then
			bag.C, bag.D = bag.C - c - d, haveDirty - d
		else
			data.Cash, data.Dirty = data.Cash - c - d, haveDirty - d
		end
	end
	bagOf(data)
end

-- Takes amount (you must have it): your pockets first, then the bag, dirty bills first in each.
-- Returns how much of it was dirty.
local function draw(data, amount)
	local fromPocket = math.min(amount, data.Cash)
	local d1 = math.min(math.min(data.Dirty or 0, data.Cash), fromPocket)
	drawSplit(data, fromPocket - d1, d1)
	local rest, d2 = amount - fromPocket, 0
	local bag = bagOf(data)
	if rest > 0 and bag then
		d2 = math.min(math.min(bag.D or 0, bag.C), rest)
		drawSplit(data, rest - d2, d2)
	end
	return d1 + d2
end

function Inventory.refresh(player)
	local data = Data.get(player)
	if not data then
		return
	end
	if settle(data) and player.Parent then
		Remotes.notify(player, "Too much for your pockets: most of it's in a duffel bag now. Open your pockets to pick how much you keep on you.")
	end
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		stats = Instance.new("Folder")
		stats.Name = "leaderstats" -- shows on the player list
		for _, name in { "Cash", "Bank" } do
			local value = Instance.new("IntValue")
			value.Name = name
			value.Parent = stats
		end
		stats.Parent = player
	end
	stats.Cash.Value = total(data)
	stats.Bank.Value = data.Bank
	player:SetAttribute("Dirty", totalDirty(data)) -- your pockets show how much of it is dirty
	player:SetAttribute("Pocket", data.Cash)
	local bag = bagOf(data)
	player:SetAttribute("BagCash", bag and bag.C or nil)
	Inventory.weigh(player)
	Inventory.showBag(player)
end

-- All the cash on you: pockets and the bag.
function Inventory.cash(player)
	local data = Data.get(player)
	return data and total(data) or 0
end

function Inventory.dirty(player)
	local data = Data.get(player)
	return data and totalDirty(data) or 0
end

-- Just your pockets (not the bag).
function Inventory.pocket(player)
	local data = Data.get(player)
	return data and data.Cash or 0
end

-- They pick how much stays in their pockets: the rest rides in the bag. Nothing is gained or lost,
-- and dirty bills move in the same share as the rest.
function Inventory.split(player, pocket)
	local data = Data.get(player)
	if not data or pocket ~= pocket then
		return
	end
	local all = total(data)
	if all <= 0 then
		return
	end
	local bag = bagOf(data) or { C = 0, D = 0 }
	data.Dirty = math.clamp(data.Dirty or 0, 0, data.Cash)
	bag.D = math.clamp(bag.D or 0, 0, bag.C)
	pocket = math.clamp(math.floor(pocket), 0, math.min(all, POCKET))
	local n = data.Cash - pocket -- into the bag (below zero: out of it)
	if n > 0 then
		local dirty = math.floor(data.Dirty * n / data.Cash)
		data.Cash, data.Dirty, bag.C, bag.D = data.Cash - n, data.Dirty - dirty, bag.C + n, bag.D + dirty
	elseif n < 0 then
		local dirty = math.min(math.ceil(bag.D * -n / bag.C), bag.D)
		data.Cash, data.Dirty, bag.C, bag.D = data.Cash - n, data.Dirty + dirty, bag.C + n, bag.D - dirty
	end
	data.Bag = bag
	if bag.C > 0 then
		data.Keep = pocket
	end
	Inventory.refresh(player)
end

-- The bag in your hand: its cash and how much of that is dirty, or nil.
function Inventory.bag(player)
	local data = Data.get(player)
	local bag = data and bagOf(data)
	return bag and bag.C, bag and math.min(bag.D or 0, bag.C)
end

-- Puts the bag down (into a trunk, on the ground): returns it as a stack, { K = "Duffel", N = 1, B, C, D }.
function Inventory.giveBag(player, reason)
	local data = Data.get(player)
	local bag = data and bagOf(data)
	if not bag then
		return nil
	end
	data.Bag = nil
	Data.ledger(player, -bag.C, reason)
	Inventory.refresh(player)
	return { K = "Duffel", N = 1, B = HttpService:GenerateGUID(false):sub(1, 8), C = bag.C, D = math.min(bag.D or 0, bag.C) }
end

-- Picks a bag up. Your left hand only holds one: false if it's full.
function Inventory.holdBag(player, entry, reason)
	local data = Data.get(player)
	if not data or bagOf(data) or not entry or (entry.C or 0) <= 0 then
		return false
	end
	data.Bag = { C = math.floor(entry.C), D = math.min(math.floor(entry.D or 0), math.floor(entry.C)) }
	Data.ledger(player, data.Bag.C, reason)
	settle(data)
	Inventory.refresh(player)
	return true
end

function Inventory.bank(player)
	local data = Data.get(player)
	return data and data.Bank or 0
end

local cutHook = nil -- called with (player, amount) for crime money; returns what's left for you

function Inventory.setCutHook(fn)
	cutHook = fn
end

-- earned = "job" for honest work, "crime" for the rest: your organization takes its cut of that.
-- Both count toward the "impossible earnings" check. Crime money is dirty; dirty = true (all of it)
-- or how much of it is dirty, for money that was dirty before (a stash, a body, a robbery).
function Inventory.addCash(player, amount, reason, earned, dirty)
	local data = Data.get(player)
	if not data or amount <= 0 or amount ~= amount then
		return false
	end
	amount = math.floor(amount)
	if earned and earnHook then
		earnHook(player, amount)
	end
	if earned == "crime" and cutHook then
		amount = cutHook(player, amount)
	end
	data.Cash += amount
	if earned == "crime" or dirty == true then
		data.Dirty = (data.Dirty or 0) + amount
	elseif type(dirty) == "number" and dirty > 0 then
		data.Dirty = (data.Dirty or 0) + math.min(math.floor(dirty), amount)
	end
	Data.ledger(player, amount, reason)
	Inventory.refresh(player)
	if amount > 0 and reason then -- "+$50 Run job" at the top of their screen
		Remotes.notify(player, "+$" .. amount .. " " .. reason)
	end
	return true
end

-- Straight to the bank (your share, money sent to you).
function Inventory.addBank(player, amount, reason)
	local data = Data.get(player)
	if not data or amount <= 0 or amount ~= amount then
		return false
	end
	amount = math.floor(amount)
	data.Bank += amount
	Data.ledger(player, amount, reason)
	Inventory.refresh(player)
	return true
end

-- Cash out of your pocket. The dirty bills go first. Returns true and how much of it was dirty.
function Inventory.takeCash(player, amount, reason)
	local data = Data.get(player)
	if not data or amount <= 0 or total(data) < amount then
		return false, 0
	end
	local dirty = draw(data, amount)
	Data.ledger(player, -amount, reason)
	Inventory.refresh(player)
	return true, dirty
end

-- Clean cash into the bank, and dirty cash up to what an account can take in a week without the
-- bank asking questions (Config.Clean.Week, all ATMs together). want = how much (nil = all of it):
-- clean bills go in first. Returns what went in, the part of what you asked for the machine
-- refused (dirty, past the week), and how much more dirty cash this week's limit still takes.
function Inventory.weekLeft(player)
	local data = Data.get(player)
	if not data then
		return 0
	end
	local week = os.date("!%Y-%W")
	if not data.Quiet or data.Quiet.W ~= week then
		data.Quiet = { W = week, N = 0 }
	end
	local cap = math.floor(Config.Clean.Week * (player:GetAttribute("ReadMoney") and County.Library.Money or 1)) -- the bookkeeping book (Server.Tables)
	return math.max(cap - data.Quiet.N, 0)
end

function Inventory.deposit(player, want)
	local data = Data.get(player)
	if not data then
		return 0, 0, 0
	end
	local room = Inventory.weekLeft(player)
	local have = total(data)
	local dirty = totalDirty(data)
	want = math.min(math.floor(want or have), have)
	if want <= 0 then
		return 0, 0, room
	end
	local cleanIn = math.min(have - dirty, want)
	local dirtyIn = math.min(room, dirty, want - cleanIn)
	local amount = cleanIn + dirtyIn
	if amount > 0 then
		data.Quiet.N += dirtyIn
		drawSplit(data, cleanIn, dirtyIn)
		data.Bank += amount
		Data.ledger(player, 0, "Deposited $" .. amount)
		Inventory.refresh(player)
	end
	return amount, want - amount, room - dirtyIn
end

function Inventory.withdraw(player, amount)
	local data = Data.get(player)
	if not data then
		return 0
	end
	amount = math.min(amount, data.Bank)
	if amount <= 0 then
		return 0
	end
	data.Bank -= amount
	data.Cash += amount
	Data.ledger(player, 0, "Withdrew $" .. amount)
	Inventory.refresh(player)
	return amount
end

-- Rent and fees: from the bank first, then from your pocket (dirty bills first). All or nothing.
function Inventory.payBill(player, amount, reason)
	local data = Data.get(player)
	if not data or amount <= 0 or data.Bank + total(data) < amount then
		return false
	end
	local fromBank = math.min(data.Bank, amount)
	local fromCash = amount - fromBank
	data.Bank -= fromBank
	draw(data, fromCash)
	Data.ledger(player, -amount, reason)
	Inventory.refresh(player)
	return true
end

-- Things that leave a paper trail (a car's title, a lease, a share in a business): only clean
-- money, the bank first, then the clean cash in your pocket.
function Inventory.clean(player)
	local data = Data.get(player)
	return data and data.Bank + total(data) - totalDirty(data) or 0
end
function Inventory.payClean(player, amount, reason)
	local data = Data.get(player)
	if not data or amount <= 0 or Inventory.clean(player) < amount then
		return false
	end
	local fromBank = math.min(data.Bank, amount)
	data.Bank -= fromBank
	drawSplit(data, amount - fromBank, 0)
	Data.ledger(player, -amount, reason)
	Inventory.refresh(player)
	return true
end

-- Goods (supplies, pods, resin, cans, machine crates) ------------------------
-- Three places: your pockets (data.Goods), the backpack on your back (data.Pack, only while you wear one
-- that Holds something) and the crate in your arms (data.Box = { K, N, Q }). Inventory.goods is all of it
-- together, and takeGoods looks everywhere, so nobody else has to care where a thing is.
local function holds(data) -- pounds the bag you're wearing takes
	local item = not data.Jail and data.Closet and Threads.Items[data.Closet.Wear.Carry or ""]
	return item and item.Holds or 0
end
local function packOf(data)
	if holds(data) <= 0 then
		return nil
	end
	data.Pack = data.Pack or {}
	return data.Pack
end

local function all(data)
	local pack, box = packOf(data), data.Box
	if not box and (not pack or #pack == 0) then
		return data.Goods
	end
	local list = {}
	for _, from in { data.Goods, pack or {}, box and { box } or {} } do
		for _, entry in from do
			Goods.add(list, entry.K, entry.N, entry.Q)
		end
	end
	return list
end

-- A key can say where: "bp:Can|98" is the stack in your backpack, "Box" the crate. Plain = pockets first, then the rest.
local function sources(data, key)
	local rest = key:match("^bp:(.+)$")
	if rest then
		return { packOf(data) or {} }, rest
	elseif key == "Box" then
		return { data.Box and { data.Box } or {} }, data.Box and Goods.key(data.Box) or ""
	end
	return { data.Goods, packOf(data) or {}, data.Box and { data.Box } or {} }, key
end

-- What a crate looks like, with what's in it stencilled on the front.
function Inventory.crate(entry)
	local assets = ServerStorage:FindFirstChild("CityAssets")
	local looks = assets and assets:FindFirstChild("AgCrate")
	local crate = looks and looks:Clone() or Instance.new("Part")
	crate.Name = "CarriedCrate"
	crate.Size = Vector3.new(2.5, 1.5, 1.55)
	crate.CanCollide, crate.CanTouch, crate.CanQuery, crate.Massless = false, false, false, true
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local sign = Instance.new("SurfaceGui")
		sign.Name, sign.Face, sign.SizingMode, sign.PixelsPerStud = "Stencil", face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 60
		sign.MaxDistance, sign.LightInfluence = 40, 1
		local words = Instance.new("TextLabel")
		words.Size, words.Position, words.BackgroundTransparency = UDim2.fromScale(0.72, 0.36), UDim2.fromScale(0.14, 0.32), 1
		words.Font, words.TextScaled, words.TextColor3, words.TextTransparency = Enum.Font.SpecialElite, true, Color3.fromRGB(30, 26, 22), 0.2
		words.Text = (Items[entry.K] and Items[entry.K].Name or entry.K):upper() .. (entry.N > 1 and " x" .. entry.N or "")
		words.Parent = sign
		sign.Parent = crate
	end
	return crate
end

-- The crate in your arms. Player and character attribute Crate = what's in it (Client.Bodies holds it,
-- Client.Movement slows you). It comes up off the ground the first time.
function Inventory.showCrate(player, lift)
	local data = Data.get(player)
	local character = player.Character
	if not data then
		return
	end
	local box = data.Box
	player:SetAttribute("Crate", box and box.K or nil)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local torso = character and character:FindFirstChild("UpperTorso")
	if not root or not torso then
		return
	end
	local crate = character:FindFirstChild("CarriedCrate")
	local tag = box and box.K .. box.N
	character:SetAttribute("Crate", box and box.K or nil)
	Inventory.showBag(player) -- the duffel goes over your shoulder while your hands are full
	if crate and crate:GetAttribute("Tag") ~= tag then
		crate:Destroy()
		crate = nil
	end
	if not box or crate then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:UnequipTools()
	end
	crate = Inventory.crate(box)
	crate:SetAttribute("Tag", tag)
	crate.Anchored = false
	local held = CFrame.new(0, -0.2, -1.62)
	local weld = Instance.new("Weld")
	weld.Name, weld.Part0, weld.Part1 = "Hold", torso, crate
	weld.C0 = lift and CFrame.new(0, -2.3, -2.3) or held
	weld.Parent = crate
	crate.Parent = character
	if lift then
		character:SetAttribute("Lifting", true)
		game:GetService("TweenService"):Create(weld, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, 0, false, 0.15), { C0 = held }):Play()
		task.delay(0.4, function()
			character:SetAttribute("Lifting", nil)
		end)
	end
end

-- The duffel bag hangs from your left hand, so your right one is free for a gun.
-- Pounds: the empty bag plus the bills. Player and character attribute Bag = that weight
-- (Client.Movement slows you, Client.Guns and Bodies shoot one-handed).
local watching = {}
function Inventory.showBag(player)
	local data = Data.get(player)
	local bag = data and bagOf(data)
	local pounds = bag and math.round((Config.Duffel.Empty + bag.C / Config.CashPerPound) * 10) / 10 or nil
	player:SetAttribute("Bag", pounds)
	if not watching[player] then
		watching[player] = player:GetAttributeChangedSignal("InCar"):Connect(function()
			Inventory.showBag(player)
		end)
		player.AncestryChanged:Connect(function()
			if not player.Parent and watching[player] then
				watching[player]:Disconnect()
				watching[player] = nil
			end
		end)
	end
	local character = player.Character
	if not character then
		return
	end
	character:SetAttribute("Bag", pounds)
	local hand = character:FindFirstChild("LeftHand")
	local held = character:FindFirstChild("HeldDuffel")
	local wanted = pounds and hand and not player:GetAttribute("InCar")
	if held and not wanted then
		held:Destroy()
	elseif wanted then
		-- fuller bags look fuller
		local fill = math.clamp((pounds - Config.Duffel.Empty) / 40, 0, 1)
		local back = data.Box ~= nil
		if held and (held:GetAttribute("Back") or false) == back and math.abs((held:GetAttribute("Fill") or 0) - fill) < 0.1 then
			return
		end
		if held then
			held:Destroy()
		end
		held = Shapes.duffel(fill, true)
		held.Name = "HeldDuffel"
		held:SetAttribute("Fill", fill)
		held:SetAttribute("Back", back)
		-- the handles in your fist, long side along your stride (Client.Bodies swings it)
		local weld = Instance.new("Weld")
		weld.Name = "Hang"
		weld.Part0, weld.Part1 = hand, held.PrimaryPart
		weld.C0 = CFrame.new(0, -0.08, 0) * CFrame.Angles(0, math.rad(90), 0)
		local torso = character:FindFirstChild("UpperTorso")
		if back and torso then
			weld.Name, weld.Part0 = "OnBack", torso
			local worn = data.Closet and data.Closet.Wear.Carry == "Backpack" -- then it rides on top of the crate
			weld.C0 = worn and CFrame.new(0, 1.55, -1.62) or CFrame.new(0, 1.3, 0.85) * CFrame.Angles(0, 0, math.rad(-14))
		end
		weld.Parent = held.PrimaryPart
		held.PrimaryPart.Anchored = false
		held.Parent = character
	end
end

-- Everything on you, in pounds. Devices read it from the Load attribute.
local function weighed(data)
	local guns = {}
	for _, record in data.Weapons do
		if not Inventory.isDuty(record) then -- that's on their belt
			table.insert(guns, record)
		end
	end
	return Goods.extra(guns, data.Cash)
end

local function weigh(player)
	local data = Data.get(player)
	if data then
		player:SetAttribute("Load", math.round((Goods.weight(data.Goods) + weighed(data)) * 10) / 10)
	end
end

Inventory.weigh = weigh

-- How many more of something they can pick up.
function Inventory.room(player, kind)
	local data = Data.get(player)
	if not data or Goods.bulky(kind) then
		return 0
	end
	local pack = packOf(data)
	return Goods.room(data.Goods, Config.CarryLimit - weighed(data), kind) + (pack and Goods.room(pack, holds(data), kind) or 0)
end

local goodsHooks = {}
function Inventory.onGoods(fn) -- fn(player, goods) whenever what they carry changes
	table.insert(goodsHooks, fn)
end

function Inventory.sendGoods(player)
	local data = Data.get(player)
	if data then
		local everything, pack = all(data), packOf(data)
		for _, fn in goodsHooks do
			task.spawn(fn, player, everything)
		end
		Inventory.showRounds(player)
		Remotes.Goods:FireClient(player, everything, { Pockets = data.Goods, Pack = pack, Holds = holds(data), Wear = pack and data.Closet.Wear.Carry or nil, Box = data.Box })
		weigh(player)
		Inventory.showCrate(player)
	end
end

-- Everything on you, from all three places. Read it, never change it: use addGoods and takeGoods.
function Inventory.goods(player)
	local data = Data.get(player)
	return data and all(data) or {}
end

-- One stack, by its key ("Can|98", "bp:Can|98", "Box"), or nil.
function Inventory.find(player, key)
	local data = Data.get(player)
	if not data then
		return nil
	end
	local lists, plain = sources(data, key)
	for _, list in lists do
		local entry = Goods.find(list, plain)
		if entry then
			return entry
		end
	end
	return nil
end

-- Moves things between your pockets and the bag on your back, as many as fit.
function Inventory.shift(player, key, count)
	local data = Data.get(player)
	local pack = data and packOf(data)
	if not pack then
		return 0
	end
	local out = key:sub(1, 3) == "bp:"
	local plain = out and key:sub(4) or key
	local from, to, limit = data.Goods, pack, holds(data)
	if out then
		from, to, limit = pack, data.Goods, Config.CarryLimit - weighed(data)
	elseif key == "Box" then
		return 0
	end
	local entry = Goods.find(from, plain)
	local n = entry and not Goods.bulky(entry.K) and math.min(entry.N, count, Goods.room(to, limit, entry.K)) or 0
	if n > 0 then
		local kind, octane = entry.K, entry.Q
		Goods.take(from, plain, n)
		Goods.add(to, kind, n, octane)
		Inventory.sendGoods(player)
	end
	return n
end

-- The crate: into your arms (false if they're full), and out of them again.
local FULL = { "Hauling", "CarryingBox", "Dragging", "Jailed", "InCar", "Cuffed", "HandsUp", "Downed", "Stunned", "KnockedOut", "Flying" }
function Inventory.holdBox(player, entry)
	local data = Data.get(player)
	if not data or data.Box or data.Haul or entry.B then
		return false
	end
	for _, name in FULL do
		if player:GetAttribute(name) then
			return false
		end
	end
	data.Box = { K = entry.K, N = entry.N, Q = entry.Q }
	Inventory.showCrate(player, true)
	Inventory.sendGoods(player)
	return true
end
function Inventory.box(player)
	local data = Data.get(player)
	return data and data.Box
end
function Inventory.giveBox(player)
	local data = Data.get(player)
	local entry = data and data.Box
	if entry then
		data.Box = nil
		Inventory.sendGoods(player)
	end
	return entry
end

-- The bag on your back, off and on (Server.Crates does the clothes part).
function Inventory.packItems(player)
	local data = Data.get(player)
	return data and packOf(data)
end
function Inventory.setPack(player, items)
	local data = Data.get(player)
	if data then
		data.Pack = items
		Inventory.sendGoods(player)
	end
end

-- Like addGoods, but when nothing fits it goes in your arms, in a crate. Returns how many you took.
function Inventory.carry(player, kind, count, octane)
	local got = Inventory.addGoods(player, kind, count, octane)
	if got == 0 and Items[kind] then
		local n = math.min(count, Items[kind].Kind == "Machine" and 1 or math.max(1, math.floor(Config.Crate.Pounds / math.max(Items[kind].Weight or 1, 0.01))))
		if Inventory.holdBox(player, { K = kind, N = n, Q = octane }) then
			return n
		end
	end
	return got
end

-- Adds as many as you can carry. Returns how many went in.
function Inventory.addGoods(player, kind, count, octane)
	local data = Data.get(player)
	if not data or not Items[kind] or kind == "Duffel" or kind == "Pack" then -- a bag is held, never pocketed (holdBag)
		return 0
	end
	count = math.min(count, Inventory.room(player, kind))
	if count > 0 then
		local inside = math.min(count, Goods.room(data.Goods, Config.CarryLimit - weighed(data), kind)) -- pockets first
		Goods.add(data.Goods, kind, inside, octane)
		if count > inside then
			Goods.add(packOf(data), kind, count - inside, octane)
		end
		Inventory.sendGoods(player)
	end
	return count
end

-- Returns how many were taken and their average octane.
function Inventory.takeGoods(player, key, count)
	local data = Data.get(player)
	if not data then
		return 0
	end
	local lists, plain = sources(data, key)
	local taken, octane = 0, 0
	for _, list in lists do
		if taken < count then
			local n, q = Goods.take(list, plain, count - taken)
			taken += n
			octane += (q or 0) * n
		end
	end
	if data.Box and data.Box.N <= 0 then
		data.Box = nil
	end
	if taken > 0 then
		Inventory.sendGoods(player)
	end
	return taken, taken > 0 and octane > 0 and octane / taken or nil
end

-- Weapons -------------------------------------------------------------------
local function containers(player)
	return { player:FindFirstChild("Backpack"), player.Character }
end

local function findTool(player, id)
	for _, container in containers(player) do
		if container then
			for _, item in container:GetChildren() do
				if item:IsA("Tool") and item:GetAttribute("WeaponId") == id then
					return item
				end
			end
		end
	end
	return nil
end

-- Rounds in the gun itself (Ammo counts everything you have for it).
local function loaded(record)
	if not record.Mag then
		record.Mag = Items[record.Kind].Mag
	end
	record.Mag = math.clamp(record.Mag, 0, math.min(record.Ammo, Items[record.Kind].Mag))
	return record.Mag
end

-- Magazines (Items, MagFor): what's in your pockets for this gun. A duty gun has no magazines of its own:
-- its spare rounds are just counted (record.Ammo). Everybody else's record.Ammo is what's in the gun.
local function fullest(data, record) -- the magazine with the most in it
	local best
	for _, entry in data and data.Goods or {} do
		if entry.K == "Mag" .. record.Kind and (entry.Q or 0) > 0 and (not best or entry.Q > best.Q) then
			best = entry
		end
	end
	return best
end

local function rounds(data, record) -- in the gun and in your pockets
	local total = record.Ammo
	if not Inventory.isDuty(record) then
		for _, entry in data and data.Goods or {} do
			if entry.K == "Mag" .. record.Kind then
				total += (entry.Q or 0) * entry.N
			end
		end
	end
	return total
end
function Inventory.rounds(player, record)
	return rounds(Data.get(player), record)
end

local function show(tool, record, data)
	tool:SetAttribute("Mag", loaded(record))
	tool:SetAttribute("Ammo", rounds(data, record)) -- all you have for it
	local best = fullest(data, record)
	tool:SetAttribute("Next", Inventory.isDuty(record) and math.min(record.Ammo, Items[record.Kind].Mag) or best and best.Q or 0) -- what a reload puts in
end

-- Rounds that aren't in the gun (a save from before magazines, the spare one it was sold with) go in magazines.
local function unpack(data)
	local moved = false
	for _, record in data.Weapons do
		local def = Items["Mag" .. record.Kind]
		local extra = record.Ammo - loaded(record)
		if def and extra > 0 and not Inventory.isDuty(record) then
			record.Ammo = record.Mag
			Goods.add(data.Goods, "Mag" .. record.Kind, extra // def.Rounds, def.Rounds)
			if extra % def.Rounds > 0 then
				Goods.add(data.Goods, "Mag" .. record.Kind, 1, extra % def.Rounds)
			end
			moved = true
		end
	end
	return moved
end

-- The counts on the guns, after something in your pockets changed.
function Inventory.showRounds(player)
	local data = Data.get(player)
	for _, record in data and data.Weapons or {} do
		local tool = findTool(player, record.Id)
		if tool then
			show(tool, record, data)
		end
	end
end

local TOOL_SCALE = Weapons.TOOL_SCALE -- the first-person models are drawn about twice life size

local function makeTool(record, data)
	local def = Items[record.Kind]
	local tool = Instance.new("Tool")
	tool.Name = Inventory.isDuty(record) and def.Duty or def.Name
	tool.CanBeDropped = false
	tool:SetAttribute("WeaponId", record.Id)
	tool:SetAttribute("IsWeapon", true)
	tool:SetAttribute("IsGun", not def.Melee) -- what the police mean by a gun
	tool:SetAttribute("Kind", record.Kind)
	show(tool, record, data)

	local look = Weapons[record.Kind]
	local models = ReplicatedStorage:WaitForChild("GunModels"):WaitForChild(record.Kind)
	local handle
	for _, name in look.Parts do -- the frame comes first: the rest hangs off it
		if look.Only and look.Only[name] then
			continue
		end
		local part = models[name]:Clone()
		local offset = part:GetAttribute("Offset") * TOOL_SCALE
		part.Size *= TOOL_SCALE
		part.Anchored, part.Massless = false, true
		if name == "Frame" then
			handle = part
			part.Name = "Handle"
		else
			local weld = Instance.new("Weld") -- devices move these when it fires or reloads
			weld.Name = "Joint"
			weld.C0 = CFrame.new(offset - handle:GetAttribute("Offset") * TOOL_SCALE)
			weld.Part0, weld.Part1 = handle, part
			part.CFrame = handle.CFrame * weld.C0
			weld.Parent = part
		end
		part.Parent = tool
	end
	tool.GripPos = Weapons.GRIP - handle:GetAttribute("Offset") * TOOL_SCALE -- the hand goes around the grip
	return tool
end

-- A gun for somebody who isn't a player. It does nothing by itself.
function Inventory.prop(kind)
	return makeTool({ Id = "prop", Kind = kind, Ammo = Items[kind].Mag })
end

-- Makes the Tools in the backpack match the saved weapons exactly.
function Inventory.syncTools(player)
	local data = Data.get(player)
	local backpack = player:FindFirstChild("Backpack")
	if not data or not backpack then
		return
	end
	if unpack(data) then
		Inventory.sendGoods(player)
	end
	Inventory.weigh(player)
	local wanted = {}
	for _, record in data.Weapons do
		wanted[record.Id] = true
		local tool = findTool(player, record.Id)
		if tool then
			show(tool, record, data)
		else
			makeTool(record, data).Parent = backpack
		end
	end
	for _, container in containers(player) do
		if container then
			for _, item in container:GetChildren() do
				if item:IsA("Tool") and not wanted[item:GetAttribute("WeaponId") or ""] then
					item:Destroy()
				end
			end
		end
	end
end

function Inventory.weaponCount(player)
	local data = Data.get(player)
	return data and #data.Weapons or 0
end

function Inventory.findWeapon(player, id)
	local data = Data.get(player)
	if not data then
		return nil
	end
	for _, record in data.Weapons do
		if record.Id == id then
			return record
		end
	end
	return nil
end

function Inventory.weapons(player)
	local data = Data.get(player)
	return data and data.Weapons or {}
end

-- Returns false if the carry limit is reached.
function Inventory.addWeapon(player, kind, ammo, id)
	local data = Data.get(player)
	if not data or not Items[kind] or #data.Weapons >= Config.MaxWeapons then
		return false
	end
	table.insert(data.Weapons, {
		Id = id or HttpService:GenerateGUID(false),
		Kind = kind,
		Ammo = math.clamp(math.floor(ammo), 0, Items[kind].MaxAmmo),
	})
	Inventory.syncTools(player)
	return true
end

-- Gone: somebody took it off you.
function Inventory.removeWeapon(player, id)
	local data = Data.get(player)
	for i, record in data and data.Weapons or {} do
		if record.Id == id then
			table.remove(data.Weapons, i)
			Inventory.syncTools(player)
			return
		end
	end
end

-- One round gone from the gun. Returns false if it's empty.
function Inventory.useRound(player, id)
	local record = Inventory.findWeapon(player, id)
	if not record or loaded(record) <= 0 then
		return false
	end
	record.Mag -= 1
	record.Ammo -= 1
	local tool = findTool(player, id)
	if tool then
		show(tool, record, Data.get(player))
	end
	return true
end

-- Is there anything to put in it? (a magazine with more in it than the one in the gun, or one more shell)
function Inventory.canReload(player, record)
	local def, now = Items[record.Kind], loaded(record)
	if now >= def.Mag then
		return false
	elseif Inventory.isDuty(record) then
		return record.Ammo > now
	end
	local best = fullest(Data.get(player), record)
	return best ~= nil and (Weapons[record.Kind].Reload.Each ~= nil or best.Q > now)
end

-- Swaps the magazine for the fullest one you have; the old one goes back in your pockets if there's
-- anything left in it. count = only that many rounds (a shell at a time, out of the box).
function Inventory.reload(player, id, count)
	local record = Inventory.findWeapon(player, id)
	local data = Data.get(player)
	if not record or not Inventory.canReload(player, record) then
		return
	end
	local kind, now = "Mag" .. record.Kind, loaded(record)
	if Inventory.isDuty(record) then
		record.Mag = math.min(record.Ammo, Items[record.Kind].Mag, count and now + count or math.huge)
	elseif count then
		local box = fullest(data, record)
		local n = math.min(count, box.Q, Items[record.Kind].Mag - now)
		local left = box.Q - n
		Goods.take(data.Goods, Goods.key(box), 1)
		if left > 0 then
			Goods.add(data.Goods, kind, 1, left)
		end
		record.Mag, record.Ammo = now + n, now + n
	else
		local best = fullest(data, record).Q
		Goods.take(data.Goods, kind .. "|" .. best, 1)
		if now > 0 then
			Goods.add(data.Goods, kind, 1, now)
		end
		record.Mag, record.Ammo = best, best
	end
	Inventory.sendGoods(player) -- (the counts on the gun too)
end

-- A duty pistol belongs to the police: it never ends up on a body or in a save for long.
Inventory.DUTY = "duty-"
function Inventory.isDuty(record)
	return tostring(record.Id):sub(1, #Inventory.DUTY) == Inventory.DUTY
end

-- Empties everything the player carries and returns it (for their body).
function Inventory.clearCarried(player, reason)
	local data = Data.get(player)
	if not data then
		return { Cash = 0, Weapons = {}, Goods = {} }
	end
	local snapshot = { Cash = data.Cash, Dirty = math.min(data.Dirty or 0, data.Cash), Weapons = data.Weapons, Goods = data.Goods }
	if data.Cash > 0 then
		Data.ledger(player, -data.Cash, reason)
	end
	for _, entry in data.Pack or {} do -- what's in the backpack goes with the rest (you keep the backpack)
		Goods.add(snapshot.Goods, entry.K, entry.N, entry.Q)
	end
	if data.Box then
		Goods.add(snapshot.Goods, data.Box.K, data.Box.N, data.Box.Q)
	end
	data.Pack, data.Box = nil, nil
	local bag = Inventory.giveBag(player, reason) -- the bag falls with you: whoever searches the body gets it
	if bag then
		table.insert(snapshot.Goods, bag)
	end
	for i = #snapshot.Weapons, 1, -1 do
		if Inventory.isDuty(snapshot.Weapons[i]) then
			table.remove(snapshot.Weapons, i)
		end
	end
	data.Cash = 0
	data.Dirty = 0
	data.Weapons = {}
	data.Goods = {}
	Inventory.syncTools(player)
	Inventory.sendGoods(player)
	Inventory.refresh(player)
	return snapshot
end

return Inventory
