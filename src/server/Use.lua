--[[
	Use: the small "E  Do something" prompts, with the server-side checks every
	one of them needs (you're alive and really standing there).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local Use = {}

function Use.alive(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

function Use.near(player, part, range)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and part.Parent ~= nil
		and (root.Position - part.Position).Magnitude <= (range or Config.PromptDistance) + 5
end

function Use.prompt(part, actionText, objectText, holdSeconds, key)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = holdSeconds or 0
	prompt.MaxActivationDistance = Config.PromptDistance
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by the Prompts client module
	if key then
		prompt.KeyboardKeyCode = key
		if key == Enum.KeyCode.R then
			prompt.GamepadKeyCode = Enum.KeyCode.ButtonY -- so both choices work on a controller
			prompt.UIOffset = Vector2.new(0, -46) -- sits under the E label instead of on top of it
		end
	end
	prompt.Parent = part
	return prompt
end

-- Somebody you deal with face to face (a buyer, a client, a contact): while you're in reach of them,
-- Client.Prompts takes the same key off the cars, doors and things around, so they can't steal it.
function Use.first(prompt)
	prompt:AddTag("FirstPrompt")
	return prompt
end

-- When a prompt fires: only for living players standing next to it.
function Use.on(prompt, part, handler)
	prompt.Triggered:Connect(function(player)
		if Use.alive(player) and not player:GetAttribute("Downed") and not player:GetAttribute("Cuffed") and not player:GetAttribute("HandsUp") and not player:GetAttribute("Stunned") and not player:GetAttribute("InCar") and Use.near(player, part, prompt.MaxActivationDistance) then
			handler(player)
		end
	end)
end

-- A person standing around: breathes and shifts their weight instead of freezing.
function Use.idle(npc)
	local humanoid = npc:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local idle = Instance.new("Animation")
	idle.AnimationId = "rbxassetid://507766388"
	local ok, track = pcall(animator.LoadAnimation, animator, idle)
	if ok then
		track.Looped = true
		track.Priority = Enum.AnimationPriority.Idle
		track:Play()
	end
end

return Use
