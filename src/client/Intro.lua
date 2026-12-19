--[[
	Intro: no menus and no welcome. The screen is black until you're standing in
	the city, then it fades in. It goes black again when you die.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "Fade"
gui.ResetOnSpawn = false
gui.DisplayOrder = 100
gui.ScreenInsets = Enum.ScreenInsets.None
local black = Instance.new("Frame")
black.Size = UDim2.fromScale(1, 1)
black.BackgroundColor3 = Color3.new()
black.BorderSizePixel = 0
black.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")

local first = true

local function fade(transparency, seconds)
	TweenService:Create(black, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { BackgroundTransparency = transparency }):Play()
end

-- Waits until there's a street (or a floor) under your feet.
local function settled(longest)
	local params = RaycastParams.new()
	local give = os.clock() + longest
	while os.clock() < give do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		params.FilterDescendantsInstances = { player.Character }
		if root and not player.GameplayPaused and workspace:Raycast(root.Position, Vector3.yAxis * -12, params) then
			return
		end
		task.wait(0.1)
	end
end

-- You got somewhere before it loaded: go dark for a moment instead of the stock "paused" box.
pcall(GuiService.SetGameplayPausedNotificationEnabled, GuiService, false)
player:GetPropertyChangedSignal("GameplayPaused"):Connect(function()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if first or not humanoid or humanoid.Health <= 0 then
		return
	end
	fade(player.GameplayPaused and 0 or 1, 0.3)
end)

local function onCharacter(character)
	black.BackgroundTransparency = 0
	local humanoid = character:WaitForChild("Humanoid", 10)
	character:WaitForChild("HumanoidRootPart", 10)
	task.wait(first and 1.6 or 0.6) -- the server moves you to a random block; let it load in
	settled(12)
	fade(1, first and 3 or 1.2)
	first = false
	if humanoid then
		humanoid.Died:Once(function()
			task.wait(2.6)
			if player.Character == character then
				fade(0, 1.6)
			end
		end)
	end
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

-- Nobody's name and cash listed in the corner, and no Roblox health bar on top of ours when you're hurt.
for _, what in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Health } do
	task.spawn(function()
		for _ = 1, 20 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, what, false) then
				return
			end
			task.wait(0.5)
		end
	end)
end

local Intro = {}

-- Arrested: dark until they let you go.
player:GetAttributeChangedSignal("Booked"):Connect(function()
	if player:GetAttribute("Booked") then
		fade(0, 1)
	else
		settled(6)
		fade(1, 1.5)
	end
end)

-- A quick cut to black while you go through a door.
function Intro.blink()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if first or not humanoid or humanoid.Health <= 0 then
		return
	end
	black.BackgroundTransparency = 0
	task.wait(0.35)
	settled(6)
	fade(1, 0.5)
end

return Intro
