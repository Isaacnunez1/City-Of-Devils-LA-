--[[
	Looks: what people in Los Diablos look like. Everyone, players and NPCs, is an
	R15 body with the same build and real 3D street clothes (Shared.Threads),
	so nobody looks like they came from a different game. You start in whatever
	was on the floor; better clothes cost money.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local County = require(ReplicatedStorage.Shared.County)
local Selves = require(ReplicatedStorage.Shared.Selves)
local Threads = require(ReplicatedStorage.Shared.Threads)
local Data = require(script.Parent.Data)

local Looks = {}

-- Everybody has the same build, from the owner's sheet: blocky rounded head, big
-- shoulders, curled hands, about two heads wide and a bit over four tall. The clothes follow
-- whatever's under them, so a wide body means ballooned sleeves.
local MAN = {
	Torso = 27112025, LeftArm = 27112052, RightArm = 27112039, LeftLeg = 27112056, RightLeg = 27112068,
	HeightScale = 1.02, WidthScale = 0.79, DepthScale = 0.87, HeadScale = 1, BodyTypeScale = 0.3, ProportionScale = 0,
}
local WOMAN = table.clone(MAN)
WOMAN.WidthScale, WOMAN.DepthScale = 0.73, 0.82
local BODIES = { Broad = MAN, Lean = WOMAN }
-- Everyone shares one blank head with a face drawn on it (ServerStorage.CityArt draws them).
local BLANK = 94191288988769
local FACES = {}
for name, face in Selves.Faces do
	FACES[name] = face.Image
end
local PLAYER_FACES = { "Neutral", "Serious", "Angry", "Squint", "Tired", "Goatee", "Scar", "TearTattoo", "BrowCut" }
local MOVES = {
	IdleAnimation = 2510235063, WalkAnimation = 2510242378, RunAnimation = 2510238627,
	JumpAnimation = 2510236649, FallAnimation = 2510233257, ClimbAnimation = 2510230574, SwimAnimation = 2510240941,
}
local PARTS = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local SKIN = table.move(Selves.Skins, 1, 6, 1, {}) -- what the neighborhood picks from
local LAYERED = { LeftShoe = true, RightShoe = true, Pants = true, Shorts = true, TShirt = true, Shirt = true, Jacket = true, Sweater = true }
local WOMEN_HAIR = { "LongBraids", "Straight", "Fluffy", "Cornrows" }

-- The people who run things.
local CAST = {
	Dealer = { skin = 1, face = "Serious", wear = { Shoes = "DutyBoots", Bottom = "LooseCargos", Layer = "DealerHood", Over = "UtilityVest", Gloves = "CutGloves", Mask = "ChinMask", Carry = "Duffel" } },
	Ray = { skin = 6, face = "Tired", wear = { Shoes = "BlackKicks", Bottom = "GreyJeans", Top = "WhiteTee", Layer = "WorkJacket", Hat = "FrontCap", Chain = "GoldCross" } },
	Nando = { skin = 4, face = "Goatee", wear = { Shoes = "BlackKicks", Bottom = "StainJeans", Top = "DirtyTank", Gloves = "CutGloves", Hat = "Beanie" } },
	Lalo = { skin = 5, face = "Tired", wear = { Shoes = "BlackKicks", Bottom = "StainJeans", Top = "DirtyTank", Gloves = "CutGloves", Hat = "FrontCap" } },
	Supplier = { skin = 5, face = "OldTear", wear = { Shoes = "BlackKicks", Bottom = "GreyJeans", Top = "DirtyTank", Layer = "WorkJacket", Hat = "Beanie" } },
}

-- The kinds of people you see, from the owner's sheet. Every slot is a list to pick from;
-- false = nothing there. odds = how common they are. calm = could be standing behind a counter.
local HAIR = { "Buzz", "Waves", "Taper", "Curls", "Freeforms", "Cornrows", "ShortDreads", "FadeDreads" }
local KINDS = {
	{ name = "Block", odds = 13, face = { "Neutral", "Serious", "Squint" }, wear = {
		Shoes = { "BlackKicks", "CanvasHighs" }, Bottom = { "RipGrey", "RipDark", "SagBlack" }, Top = { "BlackTee" }, Layer = { "PufferHood", "PufferHood", "HoodUp" },
		Mask = { "HalfMask", "HalfMask", "ClothMask" }, Chain = { false, false, "SilverChain" } } },
	{ name = "Tank", odds = 17, face = { "Tired", "Squint", "TearTattoo", "FaceTattoo", "BrowCut" }, wear = {
		Shoes = { "WhiteLows", "WhiteHighs", "RedBlacks" }, Bottom = { "RipBlue", "SagBlue", "RipGrey", "BlackSweats" }, Top = { "WhiteTank", "WhiteTank", "WhiteTee", "DirtyTank" },
		Hat = { false, false, "FrontCap", "Durag" }, Carry = { "RedRag", false, false }, Chain = { "GoldCross", "CrossChain", "SilverChain", false },
		Hair = { "ShortDreads", "ShortDreads", "FadeDreads", "Cornrows" } } },
	{ name = "Hustler", odds = 14, face = { "Serious", "Neutral", "Squint" }, wear = {
		Shoes = { "WhiteLows", "WhiteSocks", "OldSneakers" }, Bottom = { "GreySweats", "GreySweats", "BlackSweats" }, Top = { "GreyTee" }, Layer = { "GreyHoodUp" },
		Mask = { "ClothMask", "HalfMask", false }, Carry = { "Backpack", "Backpack", "Satchel", false } } },
	{ name = "Drill", odds = 13, face = { "Angry", "Serious", "BrowCut" }, wear = {
		Shoes = { "RedBlacks", "BlackKicks" }, Bottom = { "RipDark", "RipGrey", "BlackSweats" }, Top = { "BlackTee" }, Layer = { "HoodUp" },
		Mask = { "Shiesty", "HalfMask" }, Carry = { false, false, "Crossbody" } } },
	{ name = "Local", odds = 14, calm = true, face = { "Neutral", "Scar", "Tired", "Goatee" }, wear = {
		Shoes = { "BlackKicks", "OldSneakers" }, Bottom = { "GreyJeans", "RipDark", "SagBlue" }, Top = { "WhiteTank", "DirtyTank", "GreyTee" }, Layer = { "WorkJacket", "WorkJacket", "PlaidShirt", "Denim" },
		Hat = { "Beanie", "Beanie", "FrontCap", false }, Hair = HAIR } },
	{ name = "Vet", odds = 9, calm = true, face = { "OldTear", "Goatee" }, wear = {
		Shoes = { "BlackKicks", "CanvasHighs" }, Bottom = { "SagBlack", "StainJeans", "GreyJeans" }, Top = { "DirtyTank", "WhiteTank", "BlackTank" }, Layer = { false, false, "PlaidShirt" },
		Hat = { "Beanie", "Beanie", "Durag", false }, Chain = { "GoldCross", "CrossChain", false }, Hair = { "Bald", "Buzz" } } },
	{ name = "Crew", odds = 7, face = { "Squint", "Angry", "TearTattoo" }, wear = {
		Shoes = { "WhiteLows", "RedBlacks" }, Bottom = { "RedSweats", "RedSweats", "RipGrey" }, Top = { "WhiteTank" }, Layer = { "RedHoodUp" }, Mask = { "HalfMask", "HalfMask", false } } },
	{ name = "Casual", odds = 13, calm = true, face = { "Tired", "Neutral", "Goatee", "Bruised" }, wear = {
		Shoes = { "OldSneakers", "BlackKicks", "Slides" }, Bottom = { "StainJeans", "GreyJeans", "GreySweats", "BlueJorts", "RipBlue" }, Top = { "GreyTee", "BlackTee", "WhiteTee", "DirtyTank" },
		Layer = { false, false, false, "GreyHoodie", "ZipHoodie" }, Hat = { "Beanie", "FrontCap", "BackCap", false }, Carry = { false, false, "Crossbody", "Satchel" }, Hair = HAIR } },
}
local WOMAN_KIND = { name = "Woman", face = { "HerCalm", "HerHard", "HerTired" }, wear = {
	Shoes = { "WhiteLows", "CanvasHighs", "Slides", "OldSneakers" }, Bottom = { "GreySweats", "BlackSweats", "RipBlue", "SagBlue", "BlackJorts" }, Top = { "WhiteTank", "BlackTank", "GreyTee", "BlackTee" },
	Layer = { false, false, "GreyHoodie", "ZipHoodie", "BlackHoodie", "Denim", "Puffer" }, Carry = { false, false, "Crossbody", "Satchel" }, Chain = { false, false, "SilverChain" }, Hair = WOMEN_HAIR } }

local COP_KIND = { name = "Cop", face = { "Serious", "Squint", "Neutral", "Tired", "Goatee" }, wear = {
	Shoes = { "DutyBoots" }, Bottom = { "DutyPants" }, Top = { "DutyShirt" }, Layer = { "DutyVest", "DutyVest", "DutyPouches", false }, Hat = { false, false, "DutyCap" },
	Carry = { "DutyBelt" }, Hair = { "Buzz", "Waves", "Taper" } } }

local SWAT_KIND = { name = "Swat", face = { "Serious", "Squint", "Angry" }, wear = {
	Shoes = { "DutyBoots" }, Bottom = { "DutyPants" }, Top = { "DutyShirt" }, Layer = { "SwatVest" }, Hat = { "SwatHelmet" }, Mask = { "ClothMask", "HalfMask" }, Carry = { "DutyBelt" }, Hair = { "Bald" } } }

local DETECTIVE_KIND = { name = "Detective", face = { "Goatee", "Tired" }, wear = {
	Shoes = { "BlackKicks" }, Bottom = { "GreyJeans" }, Top = { "GreyTee" }, Layer = { "Leather" }, Carry = { "DutyBelt" }, Hair = { "Buzz", "Taper" } } }
local AGENT_KIND = { name = "Agent", face = { "Serious", "Squint", "Neutral", "Tired" }, wear = {
	Shoes = { "DutyBoots" }, Bottom = { "LinePants" }, Top = { "LineShirt" }, Layer = { "DutyPouches", false }, Hat = { "LineCap", false },
	Carry = { "DutyBelt" }, Hair = { "Buzz", "Taper" } } }

local DEPUTY_KIND = { name = "Deputy", face = { "Serious", "Squint", "Goatee", "Tired" }, wear = {
	Shoes = { "DutyBoots" }, Bottom = { "SheriffPants" }, Top = { "SheriffShirt" }, Layer = { false, false, "DutyVest" }, Hat = { false, "DutyCap" },
	Carry = { "DutyBelt" }, Hair = { "Buzz", "Waves", "Taper" } } }
local DOCK_KIND = { name = "Dock", face = { "Tired", "Goatee", "Neutral", "Squint", "OldTear" }, wear = { -- longshoremen at Terminal 4
	Shoes = { "DutyBoots", "BlackKicks" }, Bottom = { "GreyJeans", "StainJeans", "GreyJeans" }, Top = { "DockTee", "DockTee", "DockLime" }, Layer = { false, false, "WorkJacket" },
	Hat = { "DockCap", "DockCap", "Beanie", false }, Gloves = { "CutGloves", false }, Hair = { "Buzz", "Bald", "Waves", "Taper" } } }
local GUARD_KIND = { name = "Guard", face = { "Serious", "Squint", "Neutral", "Goatee" }, wear = { -- Halcón Security in Cresta Heights
	Shoes = { "DutyBoots" }, Bottom = { "GuardPants" }, Top = { "GuardShirt" }, Layer = { false, "DutyVest" }, Hat = { "GuardCap", false },
	Carry = { "DutyBelt" }, Hair = { "Buzz", "Taper", "Waves" } } }
local CO_KIND = { name = "CO", face = { "Serious", "Squint", "Tired", "Goatee", "Neutral" }, wear = { -- County Corrections, in the jail
	Shoes = { "DutyBoots" }, Bottom = { "COPants" }, Top = { "COShirt" }, Hat = { false, "COCap", "COCap" },
	Carry = { "DutyBelt" }, Hair = { "Buzz", "Taper", "Waves", "Bald" } } }
local NURSE_KIND = { name = "Nurse", face = { "Tired", "Neutral" }, wear = { -- the County infirmary
	Shoes = { "WhiteLows" }, Bottom = { "GreySweats" }, Top = { "WhiteTee" }, Layer = { "ZipHoodie", false }, Hair = { "Buzz", "Taper" } } }
local ISSUED = { Nurse = NURSE_KIND, CO = CO_KIND, Cop = COP_KIND, Swat = SWAT_KIND, Detective = DETECTIVE_KIND, Agent = AGENT_KIND, Deputy = DEPUTY_KIND, Dock = DOCK_KIND, Guard = GUARD_KIND }

local INMATE_KIND = { name = "Inmate", face = { "Tired", "Scar", "Squint", "Goatee", "OldTear", "TearTattoo", "FaceTattoo", "Bruised" }, wear = {
	Shoes = { "Slides", "OldSneakers" }, Bottom = { "JailPants" }, Top = { "JailShirt", "JailShirt", "DirtyTank", "WhiteTank" }, Hair = { "Bald", "Buzz", "Cornrows", "ShortDreads", "Waves", "FadeDreads" } } }

local dressed = {} -- what each inmate was made from: { body, skin, wear, face, ink }

local function chosen(pick, list)
	return list[pick:NextInteger(1, #list)]
end

-- What somebody with no money has on.
local function lowEnd(pick)
	local wear = {
		Shoes = chosen(pick, Threads.inSlot("Shoes", true)),
		Bottom = chosen(pick, Threads.inSlot("Bottom", true)),
		Top = chosen(pick, Threads.inSlot("Top", true)),
		Hair = chosen(pick, Threads.inSlot("Hair", true)),
	}
	return wear
end

local function kindOf(pick, calm)
	local total = 0
	for _, kind in KINDS do
		total += (kind.calm or not calm) and kind.odds or 0
	end
	local roll = pick:NextNumber() * total
	for _, kind in KINDS do
		if kind.calm or not calm then
			roll -= kind.odds
			if roll <= 0 then
				return kind
			end
		end
	end
	return KINDS[#KINDS]
end

local function outfit(pick, kind)
	local wear = {}
	for _, slot in Threads.Slots do -- in a fixed order, so a seed always gives the same person
		wear[slot] = kind.wear[slot] and chosen(pick, kind.wear[slot]) or nil
	end
	return wear
end

-- A half mask with nothing over it would show hair sticking out of the top: that's a ski mask, then.
local function maskOf(wear)
	local layer, mask = Threads.Items[wear.Layer or ""], Threads.Items[wear.Mask or ""]
	if mask and mask.Bare and not (layer and layer.Hood) then
		return Threads.Items[mask.Bare]
	end
	return mask
end

local function pieces(wear)
	local layer = Threads.Items[wear.Layer or ""]
	local bottom = Threads.Items[wear.Bottom or ""]
	local hat, mask, hair = Threads.Items[wear.Hat or ""], maskOf(wear), Threads.Items[wear.Hair or ""]
	local covered = layer and layer.Hood or mask and mask.Full
	local list, order = {}, 0
	for _, slot in Threads.Slots do
		local item = slot == "Mask" and mask or Threads.Items[wear[slot] or ""]
		local hidden = (slot == "Top" and layer and layer.Closed)
			or (slot == "Shoes" and bottom and bottom.Shod)
			or (slot == "Hat" and covered)
			or (slot == "Hair" and (covered or hat and not (hat.Loose and hair and hair.Hangs)))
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

local function describe(body, skin, wear, face)
	local desc = Instance.new("HumanoidDescription")
	for name, value in body do
		desc[name] = value
	end
	for name, id in MOVES do
		desc[name] = id
	end
	desc.Head = FACES[face] and BLANK or face or 0 -- 0 = Roblox's plain head
	for _, name in PARTS do
		desc[name .. "Color"] = skin
	end
	desc:SetAccessories(pieces(wear), true)
	return desc
end

-- Chains are made for a thinner chest: let them out so they hang over the clothes.
local CHAIN = Vector3.new(1.22, 1.05, 1.3)
local function hang(accessory)
	local handle = accessory:IsA("Accessory") and accessory:WaitForChild("Handle", 5)
	local point = handle and handle:FindFirstChild("NeckAttachment")
	local size = CHAIN
	if not point then
		return
	end
	task.wait() -- Roblox scales it to the body first, and again every time you change
	local out = accessory:GetAttribute("LetOut")
	if out and (handle.Size - out).Magnitude < 0.01 then
		return
	end
	local short = math.max(1, 1.6 / (handle.Size.Z * size.Z)) -- the small ones would sink into a shirt
	size *= Vector3.new(short, 1, short)
	handle.Size *= size
	accessory:SetAttribute("LetOut", handle.Size)
	point.Position *= size
	local weld = handle:FindFirstChild("AccessoryWeld") -- people who aren't players still use the old kind
	if weld then
		weld.C0 = weld.C0.Rotation + weld.C0.Position * size
	end
	if handle.Anchored then -- a body on the ground: nothing pulls it into place
		for _, part in accessory.Parent and accessory.Parent:GetChildren() or {} do
			local spot = part:IsA("BasePart") and part:FindFirstChild(point.Name)
			if spot then
				handle.CFrame = spot.WorldCFrame * point.CFrame:Inverse()
			end
		end
	end
end

-- Our own masks: made from the same head everybody has.
local function cover(character, wear)
	local old = character:FindFirstChild("OwnMask")
	if old then
		old:Destroy()
	end
	local mask, head = maskOf(wear), character:FindFirstChild("Head")
	local model = mask and mask.Own and head and ServerStorage.Wear:FindFirstChild(mask.Own)
	if not model then
		return
	end
	local part = model:Clone()
	local scale = head.Size.Y / 1.17 -- how tall the head was when they were made
	part.Name, part.Size = "OwnMask", part.Size * scale
	part.CFrame = head.CFrame * CFrame.new(part:GetAttribute("Offset") * scale)
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = head, part, CFrame.new(part:GetAttribute("Offset") * scale)
	weld.Parent = part
	part.Anchored = false
	part.Parent = character
end

-- Some clothes are another colour of the same piece.
local function dye(accessory, wear)
	if not accessory:IsA("Accessory") then
		return
	end
	local carry = Threads.Items[wear.Carry or ""]
	if carry and carry.Plain and accessory.AccessoryType == Enum.AccessoryType[carry.Parts[1][2]] then
		local handle = accessory:WaitForChild("Handle", 5)
		if handle and handle:IsA("MeshPart") then
			handle.TextureID, handle.Color, handle.Material = "", carry.Plain, Enum.Material.Fabric
		end
	end
	for _, slot in { "Over", "Gloves" } do -- worn on top of a jacket, and the catalog says they're jackets too
		local item = Threads.Items[wear[slot] or ""]
		if item and item.Called and string.find(accessory.Name, item.Called, 1, true) then
			local handle = item.Tint and accessory:WaitForChild("Handle", 5)
			local skin = handle and handle:FindFirstChildOfClass("SurfaceAppearance")
			if skin then
				skin.Color = item.Tint
			end
			return
		end
	end
	for _, slot in { "Top", "Bottom", "Layer", "Shoes" } do
		local item = Threads.Items[wear[slot] or ""]
		local hood = item and item.HoodTint and accessory.AccessoryType == Enum.AccessoryType.Hat
		if item and (hood or (item.Tint or accessory:GetAttribute("Dyed")) and (accessory.AccessoryType == Enum.AccessoryType[item.Parts[1][2]] or slot == "Shoes" and accessory.AccessoryType == Enum.AccessoryType[item.Parts[2][2]])) then
			local handle = accessory:WaitForChild("Handle", 5)
			local skin = handle and handle:FindFirstChildOfClass("SurfaceAppearance")
			if skin then
				skin.Color = hood and item.HoodTint or item.Tint or Color3.new(1, 1, 1) -- your own pants can be the same piece, so it comes off again
				accessory:SetAttribute("Dyed", item.Tint ~= nil or nil)
			elseif hood and handle then -- painted on, so it takes plain cloth instead
				handle.TextureID, handle.Color, handle.Material = "", item.HoodTint, Enum.Material.Rubber
			end
		end
	end
end

-- Copies of people lose the fit: this puts it back.
function Looks.refit(model)
	for _, child in model:GetChildren() do
		task.spawn(hang, child)
	end
end

-- Puts the drawn face on the blank head.
local function paint(head)
	local character = head.Parent
	local picture = character and character:GetAttribute("Face")
	if head.Name ~= "Head" or not picture or not head:IsA("BasePart") then
		return
	end
	local decal
	for _, child in head:GetChildren() do
		if child:IsA("SurfaceAppearance") then -- the blank head's own skin, which hides the face
			child:Destroy()
		elseif child:IsA("Decal") then
			if decal or child.Name ~= "face" then
				child:Destroy()
			else
				decal = child
			end
		end
	end
	decal = decal or Instance.new("Decal")
	decal.Name, decal.Face, decal.Texture = "face", Enum.NormalId.Front, picture
	decal.Parent = head
	if not head:GetAttribute("Painted") then
		head:SetAttribute("Painted", true)
		head.ChildAdded:Connect(function(child)
			if child:IsA("SurfaceAppearance") then
				task.defer(paint, head)
			end
		end)
	end
end

function Looks.paint(character, face)
	character:SetAttribute("Face", FACES[face] and "rbxassetid://" .. FACES[face] or nil)
	local head = character:FindFirstChild("Head")
	if head then
		paint(head)
	end
end

-- Tattoos (Selves.Ink) from the character attribute Ink = "left|right". A Texture, not a Decal, so it
-- can sit a little toward the body, where the front of a forearm really is.
local function ink(part)
	local character = part.Parent
	local side = part.Name == "LeftLowerArm" and 1 or part.Name == "RightLowerArm" and 2
	if not side or not character or not part:IsA("BasePart") then
		return
	end
	local marks = string.split(character:GetAttribute("Ink") or "|", "|")
	local def = Selves.Ink[marks[side] or ""]
	local old = part:FindFirstChild("Ink")
	if not def then
		if old then
			old:Destroy()
		end
		return
	end
	local t = old or Instance.new("Texture")
	t.Name, t.Face, t.Texture = "Ink", Enum.NormalId.Front, "rbxassetid://" .. def.Image
	t.StudsPerTileU, t.StudsPerTileV = part.Size.X, part.Size.Y
	t.OffsetStudsU, t.OffsetStudsV = (0.5 + (side == 1 and 0.08 or -0.08)) * part.Size.X, 0.5 * part.Size.Y
	t.Parent = part
end

-- marks = { L = key, R = key } or nil
function Looks.ink(character, marks)
	character:SetAttribute("Ink", marks and (marks.L or "") .. "|" .. (marks.R or "") or nil)
	for _, name in { "LeftLowerArm", "RightLowerArm" } do
		local arm = character:FindFirstChild(name)
		if arm then
			ink(arm)
		end
	end
end

-- Gloves are the hands themselves in another colour.
local function glove(character, wear)
	local item = Threads.Items[wear.Gloves or ""]
	local color = item and item.Hands
	if not color and not character:GetAttribute("Hands") then
		return
	end
	character:SetAttribute("Hands", color)
	local skin = character:FindFirstChildOfClass("BodyColors")
	for _, side in { "Left", "Right" } do
		local hand = character:FindFirstChild(side .. "Hand")
		if hand then
			hand.Color = color or skin and skin[side .. "ArmColor3"] or hand.Color
		end
	end
end

local function finish(character, wear, face, marks)
	local layer = Threads.Items[wear.Layer or ""]
	glove(character, wear)
	Looks.paint(character, face)
	Looks.ink(character, marks)
	cover(character, wear)
	for _, child in character:GetChildren() do
		task.spawn(hang, child)
		task.spawn(dye, child, wear)
	end
	if not character:GetAttribute("Dressed") then
		character:SetAttribute("Dressed", true)
		character.ChildAdded:Connect(hang) -- new clothes can land a moment later
		character.ChildAdded:Connect(paint)
		character.ChildAdded:Connect(ink)
	end
	character.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- nobody loads in one leg at a time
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

-- What they picked in a mirror: { Face, Skin, Build }.
local function picked(player)
	local closet = Looks.closet(player)
	closet.Me = closet.Me or {}
	return closet.Me
end

local function skinOf(player, own)
	local pick = not own and Selves.Skins[picked(player).Skin or 0]
	if pick then
		return pick
	end
	if not skins[player] then
		local ok, desc = pcall(Players.GetHumanoidDescriptionFromUserIdAsync, Players, player.UserId)
		skins[player] = ok and realSkin(desc.HeadColor) and lit(desc.HeadColor) or SKIN[Random.new(math.abs(player.UserId)):NextInteger(1, #SKIN)]
	end
	return skins[player]
end

-- Also returns the skin they came with.
function Looks.me(player)
	return picked(player), skinOf(player, true)
end

-- Until you pick one, it's always the same one.
function Looks.faceOf(player)
	local face = picked(player).Face
	return FACES[face or ""] and face or PLAYER_FACES[math.abs(player.UserId) % #PLAYER_FACES + 1]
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
		data.Closet = { Own = own, Wear = wear, One = true }
	end
	local closet = data.Closet
	if not closet.One then -- from when people kept a whole wardrobe: just what's on, plus a mask in the pocket
		local mask = nil
		for id in closet.Own do
			local item = Threads.Items[id]
			if item and item.Slot == "Mask" then
				mask = id
			end
		end
		local own = {}
		for slot, id in closet.Wear do
			if slot ~= "Hair" then
				own[id] = true
			end
		end
		if mask and not closet.Wear.Mask then
			own[mask] = true
		end
		closet.Own, closet.One = own, true
	end
	return closet
end

-- The one piece they have for this slot, on or off.
function Looks.has(player, slot)
	for id in Looks.closet(player).Own do
		local item = Threads.Items[id]
		if item and item.Slot == slot then
			return id
		end
	end
	return nil
end

-- That slot's piece is gone: replaced, dropped or taken.
function Looks.lose(player, slot)
	local closet = Looks.closet(player)
	local id = Looks.has(player, slot)
	if id then
		closet.Own[id] = nil
	end
	if closet.Wear[slot] == id then
		closet.Wear[slot] = nil
	end
	return id
end

-- What they have on right now: in jail you wear what everybody in jail wears.
local function wearing(player)
	local data = Data.get(player)
	local own = Looks.closet(player).Wear
	if data and data.Jail then
		if player:GetAttribute("Showering") then
			local wash = table.clone(County.Shower.Wear)
			wash.Hair = own.Hair
			return wash
		end
		return { Shoes = "Slides", Bottom = "JailPants", Top = data.Jail.Trustee and "TrusteeShirt" or "JailShirt", Hair = own.Hair }
	end
	if player:GetAttribute("OnDuty") then
		return { Shoes = "DutyBoots", Bottom = "DutyPants", Top = "DutyShirt", Layer = "DutyVest", Carry = "DutyBelt", Hair = own.Hair }
	end
	return own
end

-- Puts the player in the world looking like they live here.
function Looks.spawn(player)
	local wear, skin = wearing(player), skinOf(player)
	local body = BODIES[picked(player).Build] or MAN
	if not player.Parent then
		return
	end
	local ok, err = pcall(player.LoadCharacterWithHumanoidDescriptionAsync, player, describe(body, skin, wear, Looks.faceOf(player)))
	if not ok and player.Parent then
		warn("Could not dress " .. player.Name .. ": " .. tostring(err))
		player:LoadCharacterWithHumanoidDescriptionAsync(describe(MAN, skin, {}))
	end
	if player.Character then
		finish(player.Character, wear, Looks.faceOf(player), picked(player).Ink)
	end
end

-- Changes clothes on the spot.
local changing = setmetatable({}, { __mode = "k" }) -- [player] = "busy" or "again"
local function change(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	local wear = wearing(player)
	local ok, err = pcall(humanoid.ApplyDescriptionAsync, humanoid, describe(BODIES[picked(player).Build] or MAN, skinOf(player), wear, Looks.faceOf(player)))
	if not ok then
		warn("Could not change " .. player.Name .. "'s clothes: " .. tostring(err))
	end
	if player.Character then
		finish(player.Character, wear, Looks.faceOf(player), picked(player).Ink)
	end
end

-- One at a time: somebody clicking through the rack ends up in the last thing they clicked.
function Looks.change(player)
	if changing[player] then
		changing[player] = "again"
		return
	end
	repeat
		changing[player] = "busy"
		local ok, err = pcall(change, player)
		if not ok then
			warn("Looks.change: " .. tostring(err))
		end
	until changing[player] ~= "again"
	changing[player] = nil
end

function Looks.masked(player)
	return wearing(player).Mask ~= nil
end

-- Full gloves: no fingerprints (Law.Prints).
function Looks.gloved(player)
	local item = Threads.Items[wearing(player).Gloves or ""]
	return item ~= nil and item.Hands ~= nil
end

-- How a witness would describe them.
function Looks.describe(player)
	local wear = wearing(player)
	local words = {}
	for _, slot in { wear.Layer and "Layer" or "Top", "Bottom", wear.Mask and "Mask" or "Hat", "Carry" } do
		local item = Threads.Items[wear[slot] or ""]
		if item then
			table.insert(words, #words == 0 and item.Name or item.Name:lower())
		end
	end
	local face = Selves.Faces[Looks.faceOf(player)]
	if face.Seen and not wear.Mask then
		table.insert(words, face.Seen)
	end
	return #words > 0 and table.concat(words, ", ") or "Couldn't see their clothes"
end

-- An inmate changes: over = { Top, Bottom, Shoes } on top of what's theirs, nil = back in their own.
function Looks.dress(model, over)
	local was = dressed[model:GetAttribute("Dress") or 0]
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not was or not humanoid then
		return
	end
	local wear = table.clone(was.wear)
	for slot, id in over or {} do
		wear[slot] = id
	end
	local old = {} -- they're copies, and Roblox doesn't count what a copy came with: it has to go by hand
	for _, child in model:GetChildren() do
		if child:IsA("Accessory") then
			table.insert(old, child)
		end
	end
	if pcall(humanoid.ApplyDescriptionResetAsync, humanoid, describe(was.body, was.skin, wear, was.face)) and model.Parent then
		for _, child in old do
			child:Destroy()
		end
		finish(model, wear, was.face, was.ink)
	end
end

-- A person for the map. who = a name from CAST, "Cop", "Inmate", or nil for a random stranger.
-- calm = "him" or "her": somebody who runs a shop, so no masks.
-- turn = a number that goes up, so a crowd gets some of every kind.
function Looks.npc(who, seed, calm, turn)
	local pick = Random.new(seed or os.clock() * 1000)
	local cast = CAST[who]
	local woman = not cast and pick:NextNumber() < 0.2
	local kind = woman and WOMAN_KIND or not cast and kindOf(pick, calm)
	if turn then
		kind = KINDS[turn % (#KINDS + 1)] or WOMAN_KIND
		woman = kind == WOMAN_KIND
	elseif calm then
		woman = calm == "her"
		kind = woman and WOMAN_KIND or kindOf(pick, true)
	end
	if ISSUED[who] then
		woman, kind = (who == "Cop" or who == "Agent" or who == "Deputy" or who == "CO" or who == "Nurse") and calm == "her", ISSUED[who]
	end
	if who == "Inmate" then
		woman, kind = false, INMATE_KIND
	end
	local wear = cast and cast.wear or outfit(pick, kind)
	if ISSUED[who] and woman then
		wear.Hair, wear.Hat = "Cornrows", nil
	end
	local skin = SKIN[cast and cast.skin or pick:NextInteger(1, #SKIN)]
	local face = cast and cast.face or chosen(pick, ISSUED[who] and woman and WOMAN_KIND.face or kind.face)
	local ok, model = pcall(Players.CreateHumanoidModelFromDescriptionAsync, Players, describe(woman and WOMAN or MAN, skin, wear, face), Enum.HumanoidRigType.R15)
	if not ok then
		model = Players:CreateHumanoidModelFromDescriptionAsync(describe(MAN, skin, {}), Enum.HumanoidRigType.R15)
	end
	local inked = who == "Inmate" and pick:NextNumber() < 0.6 and { -- most people inside have some
		L = pick:NextNumber() < 0.7 and Selves.InkOrder[pick:NextInteger(1, #Selves.InkOrder)] or nil,
		R = Selves.InkOrder[pick:NextInteger(1, #Selves.InkOrder)],
	} or nil
	finish(model, wear, face, inked)
	model:SetAttribute("Kind", kind and kind.name or who)
	if who == "Inmate" then -- so they can change for the showers (Looks.dress; copies of them keep the number)
		table.insert(dressed, { body = MAN, skin = skin, wear = wear, face = face, ink = inked })
		model:SetAttribute("Dress", #dressed)
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	model:SetAttribute("StandHeight", humanoid.HipHeight + model.HumanoidRootPart.Size.Y / 2)
	return model
end

return Looks
