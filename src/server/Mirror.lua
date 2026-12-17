--[[
	Mirror: choosing what you look like (Shared.Selves). Every mirror in the city
	(tag "Mirror") and the button in your pockets open the same screen. Your face, skin
	and build are free. Hair is the barber's job, except the very first time.
	Saved in data.Closet.Me = { Face, Skin, Build, CutAt }.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Selves = require(ReplicatedStorage.Shared.Selves)
local Threads = require(ReplicatedStorage.Shared.Threads)
local Looks = require(script.Parent.Looks)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Stores = require(script.Parent.Stores)
local Use = require(script.Parent.Use)
local Wanted = require(script.Parent.Wanted)

local Mirror = {}

local function freeCut(me)
	return not me.CutAt or os.time() - me.CutAt < Selves.FreeCut
end

function Mirror.send(player, open)
	local me, skin = Looks.me(player)
	Remotes.Mirror:FireClient(player, { Face = Looks.faceOf(player), Skin = me.Skin, Own = skin, Build = me.Build or "Broad", Free = freeCut(me) }, open == true)
end

local CHOICES = {
	Face = function(player, me, value)
		local face = Selves.Faces[value]
		if face and not face.Only and Looks.faceOf(player) ~= value then
			me.Face = value
			if player.Character then
				Looks.paint(player.Character, value)
			end
			return true
		end
	end,
	Skin = function(player, me, value)
		local skin = value ~= "Own" and tonumber(value) or nil
		if (value == "Own" or skin and Selves.Skins[skin]) and me.Skin ~= skin then
			me.Skin = skin
			task.spawn(Looks.change, player)
			return true
		end
	end,
	Build = function(player, me, value)
		if Selves.Builds[value] and (me.Build or "Broad") ~= value then
			me.Build = value
			task.spawn(Looks.change, player)
			return true
		end
	end,
	Hair = function(player, me, value)
		local item, closet = Threads.Items[value], Looks.closet(player)
		if not item or item.Slot ~= "Hair" or closet.Wear.Hair == value then
			return
		elseif not freeCut(me) then
			Remotes.notify(player, "You'd mess it up yourself. Fade Kings does that.")
			return
		end
		me.CutAt = me.CutAt or os.time()
		closet.Wear.Hair = value
		Stores.sendCloset(player)
		task.spawn(Looks.change, player)
		return true
	end,
}

local function refuse(player)
	if not Use.alive(player) or player:GetAttribute("Cuffed") or player:GetAttribute("Stunned") or player:GetAttribute("HandsUp") then
		return "Not right now."
	elseif Wanted.level(player) > 0 then
		return "Not while they're looking for you."
	end
	return nil
end

local function hang(part)
	if not part:IsA("BasePart") or part:FindFirstChildOfClass("ProximityPrompt") then
		return
	end
	local prompt = Use.prompt(part, "Look in the mirror", "Mirror")
	prompt.MaxActivationDistance = 5
	Use.on(prompt, part, function(player)
		Mirror.send(player, true)
	end)
end

function Mirror.setup(player)
	Mirror.send(player)
end

function Mirror.init()
	CollectionService:GetInstanceAddedSignal("Mirror"):Connect(hang)
	for _, part in CollectionService:GetTagged("Mirror") do
		hang(part)
	end

	Security.on(Remotes.Mirror, { rate = 3, burst = 8, types = { "string", "string" } }, function(player, what, value)
		local choose = CHOICES[what]
		if not choose then
			return
		end
		local why = refuse(player)
		if why then
			Remotes.notify(player, why)
		else
			choose(player, (Looks.me(player)), value)
		end
		Mirror.send(player)
	end)
end

return Mirror
