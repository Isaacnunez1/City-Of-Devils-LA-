--[[
	Crates: what's too much for your pockets, and the bag on your back (owner, Dec 19).
	  A crate: something you bought or took that doesn't fit goes in a crate in both your arms (Inventory.holdBox,
	  data.Box). Put it down with X, put it in a trunk by pressing the trunk, or set it up straight from your arms.
	  A backpack (Threads with Holds): data.Pack is what's in it. Take it off and it lies there, or sits in a
	  trunk, with everything still inside: { K = "Pack", N = 1, B = id, P = which bag, Items }.
	Remotes.Pack(key, count): moves things between your pockets and your bag ("bp:" = out of the bag).
	Crates.deliver(player, kind, n, octane) is for shops: pockets, then arms, then the floor. Nothing gets lost.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Threads = require(ReplicatedStorage.Shared.Threads)
local Drops = require(script.Parent.Drops)
local Inventory = require(script.Parent.Inventory)
local Looks = require(script.Parent.Looks)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Use = require(script.Parent.Use)

local Crates = {}

local function perCrate(kind)
	local def = Items[kind]
	return def.Kind == "Machine" and 1 or math.max(1, math.floor(Config.Crate.Pounds / math.max(def.Weight or 1, 0.01)))
end

function Crates.deliver(player, kind, count, octane)
	local left = count - Inventory.addGoods(player, kind, count, octane)
	if left <= 0 then
		return
	end
	local each = perCrate(kind)
	local armful = math.min(left, each)
	if Inventory.holdBox(player, { K = kind, N = armful, Q = octane }) then
		left -= armful
		Remotes.notify(player, "It's in a crate in your arms. Put it in a trunk, or set it down.")
	end
	if left > 0 then
		while left > 0 do
			local n = math.min(left, each)
			Drops.layCrate(player, { K = kind, N = n, Q = octane })
			left -= n
		end
		Remotes.notify(player, "The rest is in a crate on the floor next to you.")
	end
end

-- The bag off your back, as one thing. nil if you're not wearing one that holds anything.
function Crates.off(player)
	local items = Inventory.packItems(player)
	local id = items and Looks.closet(player).Wear.Carry
	if not id then
		return nil
	end
	Looks.lose(player, "Carry")
	Inventory.setPack(player, nil)
	require(script.Parent.Stores).sendCloset(player)
	task.spawn(Looks.change, player)
	return { K = "Pack", N = 1, B = HttpService:GenerateGUID(false):sub(1, 8), P = id, Items = items }
end

-- Onto your back. False if there's something there already.
function Crates.on(player, entry)
	if not Threads.Items[entry.P or ""] or player:GetAttribute("Jailed") or player:GetAttribute("OnDuty") or Looks.has(player, "Carry") then
		return false
	end
	Looks.closet(player).Own[entry.P] = true
	require(script.Parent.Stores).putOn(player, entry.P)
	Inventory.setPack(player, entry.Items or {})
	return true
end

-- Whatever's in their arms goes on the ground: hands up, knocked down, and so on.
function Crates.spill(player)
	local entry = Inventory.giveBox(player)
	if entry and not Drops.layCrate(player, entry) then
		Inventory.addGoods(player, entry.K, entry.N, entry.Q)
	end
end

function Crates.init()
	Security.on(Remotes.Pack, { rate = 5, burst = 10, types = { "string", "number" } }, function(player, key, count)
		if count ~= count or count < 1 or not Use.alive(player) then
			return
		end
		if Inventory.shift(player, key, math.floor(count)) < 1 then
			Remotes.notify(player, key:sub(1, 3) == "bp:" and "Your pockets are full." or "It won't fit in there.")
		end
	end)
	local function joined(player)
		for _, name in { "HandsUp", "Stunned", "KnockedOut", "Downed", "Jailed" } do
			player:GetAttributeChangedSignal(name):Connect(function()
				if player:GetAttribute(name) and Inventory.box(player) then
					Crates.spill(player)
				end
			end)
		end
		local function body(character)
			character.ChildAdded:Connect(function(child) -- both arms are full
				if child:IsA("Tool") and Inventory.box(player) then
					task.defer(function()
						if child.Parent == character then
							child.Parent = player:FindFirstChildOfClass("Backpack")
							Remotes.notify(player, "Your arms are full. Put the crate down first.")
						end
					end)
				end
			end)
		end
		player.CharacterAdded:Connect(body)
		if player.Character then
			body(player.Character)
		end
	end
	Players.PlayerAdded:Connect(joined)
	for _, player in Players:GetPlayers() do
		joined(player)
	end
end

return Crates
