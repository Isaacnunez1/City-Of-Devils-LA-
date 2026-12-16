--[[
	ClientMain  (a LocalScript inside StarterPlayer > StarterPlayerScripts)

	Runs on each player's own device. It only:
	  - shows the server's messages as pop-up notifications
	  - tells the server where you aimed when you click with a gun
	It never touches money or health: the server does that.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local mouse = player:GetMouse()
local shootEvent = ReplicatedStorage:WaitForChild("Shoot")
local notifyEvent = ReplicatedStorage:WaitForChild("Notify")

notifyEvent.OnClientEvent:Connect(function(text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "City Of Devils (LA)",
			Text = text,
			Duration = 3,
		})
	end)
end)

local hooked = setmetatable({}, { __mode = "k" })

local function hookTool(tool)
	if hooked[tool] or not tool:IsA("Tool") or not tool:GetAttribute("IsGun") then
		return
	end
	hooked[tool] = true
	tool.Activated:Connect(function()
		shootEvent:FireServer(mouse.Hit.Position)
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
