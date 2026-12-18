--[[
	Marks: the tag prompt on a wall (Server.Marks) shows only to people in the crew holding that
	block (ReplicatedStorage.Turf, attribute OwnerId) when the wall doesn't have their tag yet.
	Everyone else sees nothing. The server checks again.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local me = Players.LocalPlayer
local board = ReplicatedStorage:WaitForChild("Turf")

local Marks = {}

local function show(prompt)
	local spot = prompt.Parent
	local mine = me:GetAttribute("OrgId")
	local block = spot and board:FindFirstChild(spot:GetAttribute("Hood") or "")
	prompt.Enabled = mine ~= nil and block ~= nil and block:GetAttribute("OwnerId") == mine and spot:GetAttribute("Org") ~= mine
end

local function all()
	for _, prompt in CollectionService:GetTagged("TagPrompt") do
		show(prompt)
	end
end

local function watch(prompt)
	show(prompt)
	local spot = prompt.Parent
	if spot then
		spot:GetAttributeChangedSignal("Org"):Connect(function()
			show(prompt)
		end)
	end
end

do
	CollectionService:GetInstanceAddedSignal("TagPrompt"):Connect(watch)
	for _, prompt in CollectionService:GetTagged("TagPrompt") do
		watch(prompt)
	end
	me:GetAttributeChangedSignal("OrgId"):Connect(all)
	local function hook(block)
		block:GetAttributeChangedSignal("OwnerId"):Connect(all)
	end
	board.ChildAdded:Connect(hook)
	for _, block in board:GetChildren() do
		hook(block)
	end
end

return Marks
