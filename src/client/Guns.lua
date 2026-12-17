--[[
	Guns: when you click with a gun, tell the server where you aimed.
	The server does everything else.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local mouse = player:GetMouse()
local shoot = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Shoot")

local hooked = setmetatable({}, { __mode = "k" })

local function hookTool(tool)
	if hooked[tool] or not tool:IsA("Tool") or not tool:GetAttribute("IsGun") then
		return
	end
	hooked[tool] = true
	tool.Activated:Connect(function()
		shoot:FireServer(mouse.Hit.Position)
	end)
end

-- A tool moves into your character when you equip it.
local function onCharacter(character)
	for _, child in character:GetChildren() do
		hookTool(child)
	end
	character.ChildAdded:Connect(hookTool)
end

if player.Character then
	onCharacter(player.Character)
end
player.CharacterAdded:Connect(onCharacter)

return {}
