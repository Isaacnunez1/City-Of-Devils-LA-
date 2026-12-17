--[[
	Folks: tells other modules when a body shows up near you, player or not. People
	far away aren't loaded on your device. They arrive whole, leave when they're too
	far, and can come back, so anything that follows bodies asks here.
	Folks.watch(add): add(character) runs every time somebody turns up.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Folks = {}

local here = {} -- [character] = true while they're loaded
local watchers = {}

local function whole(character)
	local root = character:FindFirstChild("HumanoidRootPart")
	return root and root:IsDescendantOf(workspace) and character:FindFirstChildOfClass("Humanoid") ~= nil
end

local function check(character)
	if here[character] or not whole(character) then
		return
	end
	here[character] = true
	for _, add in watchers do
		task.spawn(add, character)
	end
end

function Folks.watch(add)
	table.insert(watchers, add)
	for character in here do
		task.spawn(add, character)
	end
end

task.spawn(function()
	while true do
		for character in here do
			if not whole(character) then
				here[character] = nil
			end
		end
		for _, player in Players:GetPlayers() do
			if player.Character then
				check(player.Character)
			end
		end
		for _, npc in CollectionService:GetTagged("Person") do
			check(npc)
		end
		task.wait(0.25)
	end
end)

return Folks
