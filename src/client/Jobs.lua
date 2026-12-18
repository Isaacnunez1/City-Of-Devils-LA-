--[[
	Jobs: on a shift (Server.Jobs) every work spot has its prompt, but you only see the one
	you're headed to (player attribute JobAt = the prompt's Spot). Everyone else sees none.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local me = Players.LocalPlayer

local Jobs = {}

local function show(prompt)
	local at = me:GetAttribute("JobAt")
	prompt.Enabled = at ~= nil and at == prompt:GetAttribute("Spot")
end

local function all()
	for _, prompt in CollectionService:GetTagged("JobStep") do
		show(prompt)
	end
end

do
	CollectionService:GetInstanceAddedSignal("JobStep"):Connect(show)
	me:GetAttributeChangedSignal("JobAt"):Connect(all)
	all()
end

return Jobs
