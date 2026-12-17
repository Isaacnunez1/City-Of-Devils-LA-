--[[
	Looks: what people in Los Diablos look like. Everyone, players and NPCs, is an
	R15 body with the same build and real 3D clothes, so nobody looks like they
	came from a different game. Players keep their own head, hair and skin.
]]

local Players = game:GetService("Players")

local Data = require(script.Parent.Data)

local Looks = {}

local BODY = { Torso = 2490661289, LeftArm = 2490651894, RightArm = 2490659002, LeftLeg = 2490653036, RightLeg = 2490660219 }
local HEAD = 10725826963
local MOVES = {
	IdleAnimation = 2510235063, WalkAnimation = 2510242378, RunAnimation = 2510238627,
	JumpAnimation = 2510236649, FallAnimation = 2510233257, ClimbAnimation = 2510230574, SwimAnimation = 2510240941,
}
local PARTS = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local HAIR = { 7193405096, 7193450455, 9243992729, 9174355709, 7193452166, 7193401217, 7193454569 }
local SKIN = {
	Color3.fromRGB(84, 56, 42), Color3.fromRGB(104, 70, 51), Color3.fromRGB(124, 85, 62),
	Color3.fromRGB(150, 104, 74), Color3.fromRGB(176, 128, 96), Color3.fromRGB(194, 148, 116),
}

local TEE = { 9112474888, "TShirt" }
local BLACK_PANTS, BROWN_PANTS = { 9112492265, "Pants" }, { 6984740059, "Pants" }
local CANVAS = { { 9483690316, "LeftShoe" }, { 9483697460, "RightShoe" } }
local SKATE = { { 7193165925, "LeftShoe" }, { 7193166879, "RightShoe" } }

-- Innermost first. sleeve = colour of the sleeves you see in first person (nil = bare arms).
local OUTFITS = {
	{ BLACK_PANTS, CANVAS[1], CANVAS[2], TEE },
	{ BLACK_PANTS, CANVAS[1], CANVAS[2], TEE, { 7192553841, "Jacket" }, sleeve = Color3.fromRGB(40, 40, 43) },
	{ BROWN_PANTS, SKATE[1], SKATE[2], TEE, { 8516620262, "Jacket" }, sleeve = Color3.fromRGB(112, 106, 102) },
	{ BLACK_PANTS, SKATE[1], SKATE[2], TEE, { 7272478690, "Shirt" }, sleeve = Color3.fromRGB(96, 70, 46) },
	{ BROWN_PANTS, CANVAS[1], CANVAS[2], TEE },
	{ BLACK_PANTS, SKATE[1], SKATE[2], TEE, { 8516609675, "Jacket" }, sleeve = Color3.fromRGB(112, 132, 152) },
	{ BLACK_PANTS, CANVAS[1], CANVAS[2], TEE, { 7192549218, "Jacket" }, sleeve = Color3.fromRGB(34, 33, 33) },
}
Looks.Outfits = #OUTFITS

-- The people who run things.
local CAST = {
	Dealer = {
		skin = 1, outfit = { BLACK_PANTS, CANVAS[1], CANVAS[2], TEE, { 7192553841, "Jacket" } },
		extra = { { 12272142322, "Face" } },
	},
	Supplier = {
		skin = 5, outfit = OUTFITS[4],
		extra = { { 3210191970, "Hat" } },
	},
}

local function dress(desc, outfit, extra)
	for name, id in BODY do
		desc[name] = id
	end
	for name, id in MOVES do
		desc[name] = id
	end
	desc.Shirt, desc.Pants, desc.GraphicTShirt = 0, 0, 0
	desc.HeightScale, desc.WidthScale, desc.DepthScale, desc.HeadScale = 1, 0.87, 0.9, 0.92
	desc.BodyTypeScale, desc.ProportionScale = 0, 0
	local list = {}
	for order, item in outfit do
		if type(order) == "number" then
			table.insert(list, { Order = order, AssetId = item[1], AccessoryType = Enum.AccessoryType[item[2]], IsLayered = true })
		end
	end
	for _, item in extra do
		table.insert(list, { AssetId = item[1], AccessoryType = Enum.AccessoryType[item[2]], IsLayered = false })
	end
	desc:SetAccessories(list, true)
	return desc
end

local function setSkin(desc, color)
	for _, name in PARTS do
		desc[name .. "Color"] = color
	end
end

-- The body comes with clothes painted on. Ours are real, so take the paint off.
function Looks.finish(character, sleeve)
	for _, part in character:GetChildren() do
		if part:IsA("MeshPart") and part.Name ~= "Head" then
			part.TextureID = ""
		end
	end
	character:SetAttribute("Sleeve", sleeve)
end

-- Some avatars are pure white, blue or green. People here aren't.
local function realSkin(color)
	local hue, saturation, value = color:ToHSV()
	return hue > 0.015 and hue < 0.14 and saturation > 0.14 and saturation < 0.8 and value > 0.2
end

local own = setmetatable({}, { __mode = "k" }) -- [player] = their avatar, asked for once

local function hairOf(desc)
	local hair = {}
	for _, item in desc:GetAccessories(false) do
		if item.AccessoryType == Enum.AccessoryType.Hair and #hair < 2 then
			table.insert(hair, { item.AssetId, "Hair" })
		end
	end
	return hair
end

-- Puts the player in the world looking like they live here.
function Looks.spawn(player)
	local data = Data.get(player)
	if data and not data.Outfit then
		data.Outfit = math.random(1, #OUTFITS)
	end
	local outfit = OUTFITS[data and data.Outfit or 1] or OUTFITS[1]
	if own[player] == nil then
		local ok, desc = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, player.UserId)
		own[player] = ok and desc or false
	end
	local desc, hair
	if own[player] then
		desc = own[player]:Clone()
		hair = hairOf(desc)
		if realSkin(desc.HeadColor) then
			setSkin(desc, desc.HeadColor)
		else
			setSkin(desc, SKIN[Random.new(math.abs(player.UserId)):NextInteger(1, #SKIN)])
		end
		if desc.Head == 0 then
			desc.Head = HEAD
		end
	else
		local pick = Random.new(math.abs(player.UserId))
		desc = Instance.new("HumanoidDescription")
		desc.Head = HEAD
		setSkin(desc, SKIN[pick:NextInteger(1, #SKIN)])
		hair = { { HAIR[pick:NextInteger(1, #HAIR)], "Hair" } }
	end
	if not player.Parent then
		return
	end
	player:LoadCharacterWithHumanoidDescriptionAsync(dress(desc, outfit, hair))
	local character = player.Character
	if character then
		Looks.finish(character, outfit.sleeve)
	end
end

local WORDS = { "Plain tee, black pants", "Black hoodie, black pants", "Grey jacket, brown pants", "Brown flannel, black pants", "Plain tee, brown pants", "Denim jacket, black pants", "Black jacket, black pants" }
-- How a witness would describe them.
function Looks.describe(player)
	local data = Data.get(player)
	return WORDS[data and data.Outfit or 1] or "Couldn't see their clothes"
end

-- A person for the map. who = a name from CAST, or nil for a random stranger.
function Looks.npc(who, seed)
	local pick = Random.new(seed or os.clock() * 1000)
	local cast = CAST[who]
	local outfit = cast and cast.outfit or OUTFITS[pick:NextInteger(1, #OUTFITS)]
	local desc = Instance.new("HumanoidDescription")
	desc.Head = HEAD
	setSkin(desc, SKIN[cast and cast.skin or pick:NextInteger(1, #SKIN)])
	dress(desc, outfit, cast and cast.extra or { { HAIR[pick:NextInteger(1, #HAIR)], "Hair" } })
	local model = Players:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
	Looks.finish(model, outfit.sleeve)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	model:SetAttribute("StandHeight", humanoid.HipHeight + model.HumanoidRootPart.Size.Y / 2)
	return model
end

return Looks
