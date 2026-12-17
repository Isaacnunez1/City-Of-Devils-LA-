--[[
	Looks: what people in Los Diablos look like. Everyone, players and NPCs, is an
	R15 body with a lean, normal build and real 3D street clothes (Shared.Threads),
	so nobody looks like they came from a different game. You start in whatever
	was on the floor; better clothes cost money.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Threads = require(ReplicatedStorage.Shared.Threads)
local Data = require(script.Parent.Data)

local Looks = {}

local MAN = {
	Torso = 79418338717280, LeftArm = 77458402169586, RightArm = 121594678924210, LeftLeg = 84512788424940, RightLeg = 113243143782428,
	Head = 94012089976203, HeightScale = 1.08, WidthScale = 1.09, DepthScale = 1.09, HeadScale = 0.86,
}
local WOMAN = {
	Torso = 11584241181, LeftArm = 11584231502, RightArm = 11584238141, LeftLeg = 11584235843, RightLeg = 11584239464,
	Head = 78508778200321, HeightScale = 1.08, WidthScale = 1.07, DepthScale = 1.07, HeadScale = 0.86,
}
-- Roblox's own body, in case the one above can't be loaded.
local SPARE = {
	Torso = 11572083496, LeftArm = 11572074613, RightArm = 11572079320, LeftLeg = 11572076845, RightLeg = 11572081357,
	Head = 10725826963, HeightScale = 1.05, WidthScale = 1.05, DepthScale = 1.05, HeadScale = 0.9,
}
local MOVES = {
	IdleAnimation = 2510235063, WalkAnimation = 2510242378, RunAnimation = 2510238627,
	JumpAnimation = 2510236649, FallAnimation = 2510233257, ClimbAnimation = 2510230574, SwimAnimation = 2510240941,
}
local PARTS = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local SKIN = {
	Color3.fromRGB(112, 77, 57), Color3.fromRGB(124, 86, 64), Color3.fromRGB(138, 96, 70),
	Color3.fromRGB(150, 104, 74), Color3.fromRGB(176, 128, 96), Color3.fromRGB(194, 148, 116),
}
local LAYERED = { LeftShoe = true, RightShoe = true, Pants = true, Shorts = true, TShirt = true, Shirt = true, Jacket = true, Sweater = true }
local WOMEN_HAIR = { "LongBraids", "Straight", "Fringe", "Fluffy", "Cornrows" }

-- The people who run things.
local CAST = {
	Dealer = { skin = 1, wear = { Shoes = "BlackKicks", Bottom = "BlackSweats", Top = "BlackTee", Layer = "HoodUp", Chain = "CrossChain" } },
	Supplier = { skin = 5, wear = { Shoes = "BlackKicks", Bottom = "GreyJeans", Top = "DirtyTank", Layer = "PlaidShirt", Hat = "Beanie" } },
}

local function chosen(pick, list)
	return list[pick:NextInteger(1, #list)]
end

-- What somebody with no money has on.
local function lowEnd(pick, woman)
	local wear = {
		Shoes = chosen(pick, Threads.inSlot("Shoes", true)),
		Bottom = chosen(pick, Threads.inSlot("Bottom", true)),
		Top = chosen(pick, Threads.inSlot("Top", true)),
		Hair = chosen(pick, woman and WOMEN_HAIR or Threads.inSlot("Hair", true)),
	}
	return wear
end

local function pieces(wear)
	local layer = Threads.Items[wear.Layer or ""]
	local bottom = Threads.Items[wear.Bottom or ""]
	local list, order = {}, 0
	for _, slot in Threads.Slots do
		local item = Threads.Items[wear[slot] or ""]
		local hidden = (slot == "Shoes" and bottom and bottom.Shod)
			or (slot == "Hat" and layer and layer.Hood)
			or (slot == "Hair" and (wear.Hat or layer and layer.Hood))
		if item and item.Slot == slot and not hidden then
			for _, piece in item.Parts do
				if LAYERED[piece[2]] then
					order += 1
					table.insert(list, { Order = order, AssetId = piece[1], AccessoryType = Enum.AccessoryType[piece[2]], IsLayered = true })
				else
					table.insert(list, { AssetId = piece[1], AccessoryType = Enum.AccessoryType[piece[2]], IsLayered = false })
				end
			end
		end
	end
	return list
end

local function describe(body, skin, wear)
	local desc = Instance.new("HumanoidDescription")
	for name, value in body do
		desc[name] = value
	end
	for name, id in MOVES do
		desc[name] = id
	end
	desc.BodyTypeScale, desc.ProportionScale = 0, 0
	for _, name in PARTS do
		desc[name .. "Color"] = skin
	end
	desc:SetAccessories(pieces(wear), true)
	return desc
end

local function finish(character, wear)
	local layer = Threads.Items[wear.Layer or ""]
	character:SetAttribute("Sleeve", layer and layer.Sleeve)
end

-- Some avatars are pure white, blue or green. People here aren't.
local function realSkin(color)
	local hue, saturation, value = color:ToHSV()
	return hue > 0.015 and hue < 0.14 and saturation > 0.14 and saturation < 0.8 and value > 0.2
end

-- The face is painted for a lit face: on the very darkest tones the lips and eyes would glow.
local function lit(color)
	local hue, saturation, value = color:ToHSV()
	return Color3.fromHSV(hue, math.min(saturation, 0.55), math.max(value, 0.44))
end

local skins = setmetatable({}, { __mode = "k" }) -- [player] = their skin, asked for once

local function skinOf(player)
	if not skins[player] then
		local ok, desc = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, player.UserId)
		skins[player] = ok and realSkin(desc.HeadColor) and lit(desc.HeadColor) or SKIN[Random.new(math.abs(player.UserId)):NextInteger(1, #SKIN)]
	end
	return skins[player]
end

-- What a player has on. New people get whatever was on the floor.
function Looks.closet(player)
	local data = Data.get(player)
	if not data then
		return { Own = {}, Wear = lowEnd(Random.new(math.abs(player.UserId))) }
	end
	if not data.Closet then
		local wear, own = lowEnd(Random.new()), {}
		for slot, id in wear do
			if slot ~= "Hair" then
				own[id] = true
			end
		end
		data.Closet = { Own = own, Wear = wear }
	end
	return data.Closet
end

-- Puts the player in the world looking like they live here.
function Looks.spawn(player)
	local wear, skin = Looks.closet(player).Wear, skinOf(player)
	if not player.Parent then
		return
	end
	local ok, err = pcall(player.LoadCharacterWithHumanoidDescriptionAsync, player, describe(MAN, skin, wear))
	if not ok and player.Parent then
		warn("Could not dress " .. player.Name .. ": " .. tostring(err))
		player:LoadCharacterWithHumanoidDescriptionAsync(describe(SPARE, skin, {}))
	end
	if player.Character then
		finish(player.Character, wear)
	end
end

-- Changes clothes on the spot.
function Looks.change(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local wear = Looks.closet(player).Wear
	local ok, err = pcall(humanoid.ApplyDescriptionAsync, humanoid, describe(MAN, skinOf(player), wear))
	if not ok then
		warn("Could not change " .. player.Name .. "'s clothes: " .. tostring(err))
	end
	if player.Character then
		finish(player.Character, wear)
	end
end

-- How a witness would describe them.
function Looks.describe(player)
	local wear = Looks.closet(player).Wear
	local words = {}
	for _, slot in { wear.Layer and "Layer" or "Top", "Bottom", "Hat" } do
		local item = Threads.Items[wear[slot] or ""]
		if item then
			table.insert(words, #words == 0 and item.Name or item.Name:lower())
		end
	end
	return #words > 0 and table.concat(words, ", ") or "Couldn't see their clothes"
end

-- A person for the map. who = a name from CAST, or nil for a random stranger.
function Looks.npc(who, seed)
	local pick = Random.new(seed or os.clock() * 1000)
	local cast = CAST[who]
	local woman = not cast and pick:NextNumber() < 0.35
	local wear = cast and cast.wear
	if not wear then
		wear = lowEnd(pick, woman)
		if pick:NextNumber() < 0.45 then
			wear.Layer = chosen(pick, { "GreyHoodie", "ZipHoodie", "PlaidShirt", "HoodUp", "BlackHoodie", "Denim" })
		end
		if not woman and pick:NextNumber() < 0.35 then
			wear.Hat = chosen(pick, { "Durag", "Beanie", "BackCap" })
		end
	end
	local skin = SKIN[cast and cast.skin or pick:NextInteger(1, #SKIN)]
	local ok, model = pcall(Players.CreateHumanoidModelFromDescriptionAsync, Players, describe(woman and WOMAN or MAN, skin, wear), Enum.HumanoidRigType.R15)
	if not ok then
		model = Players:CreateHumanoidModelFromDescriptionAsync(describe(SPARE, skin, {}), Enum.HumanoidRigType.R15)
	end
	finish(model, wear)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	model:SetAttribute("StandHeight", humanoid.HipHeight + model.HumanoidRootPart.Size.Y / 2)
	return model
end

return Looks
