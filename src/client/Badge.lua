--[[
	Badge: only cops see "Cuff", and only on people they can take in.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local player = Players.LocalPlayer

local function check(prompt)
	local on = player:GetAttribute("OnDuty") ~= nil
	local id = prompt:GetAttribute("Owner")
	if on and id then
		local owner = Players:GetPlayerByUserId(id)
		on = owner ~= nil and owner ~= player and (owner:GetAttribute("Wanted") or 0) > 0 and not owner:GetAttribute("Cuffed")
		if on then
			prompt.ObjectText = "Wanted for " .. (owner:GetAttribute("WantedFor") or "something")
		end
	end
	if prompt.Enabled ~= on then
		prompt.Enabled = on
	end
end

CollectionService:GetInstanceAddedSignal("CopPrompt"):Connect(check)
task.spawn(function()
	while true do
		for _, prompt in CollectionService:GetTagged("CopPrompt") do
			check(prompt)
		end
		task.wait(0.3)
	end
end)

return {}
