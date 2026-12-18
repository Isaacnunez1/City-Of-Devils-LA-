--[[
	Down: what being down looks and feels like (Server.Down decides it all).
	  * Your humanoid can't die on its own here either: the server says when you're dead.
	  * Down (player attribute Downed): you fall on your front and crawl with the move keys, slowly.
	    While somebody drags you (attribute Dragged) their device moves you, so you let go of the controls.
	  * The world goes grey and dim, your heartbeat, and one line at the bottom: how long you've got,
	    and whether an ambulance is coming. Nothing else.
	  * Blackout (attribute): the screen goes black while they carry you into the ER.
	  * "Help them up" and "Drag" (tag DownPrompt) are for everybody else, never on your own body.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local UIKit = require(script.Parent.UIKit)
local Audio = require(script.Parent.Audio)

local player = Players.LocalPlayer
local C = Config.Down

local Down = {}

-- the screen ----------------------------------------------------------------------------------
local gui = UIKit.make("ScreenGui", { Name = "Down", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 40 }, player:WaitForChild("PlayerGui"))
local tint = UIKit.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(70, 6, 4), BackgroundTransparency = 1, BorderSizePixel = 0 }, gui)
local dark = UIKit.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 5 }, gui)
local line = UIKit.label("", gui, {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -150), Size = UDim2.fromOffset(420, 20),
	TextXAlignment = Enum.TextXAlignment.Center, TextSize = 16, FontFace = UIKit.MEDIUM, TextColor3 = Color3.fromRGB(226, 200, 192), TextTransparency = 1,
})
local sub = UIKit.label("", gui, {
	AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -130), Size = UDim2.fromOffset(420, 18),
	TextXAlignment = Enum.TextXAlignment.Center, TextSize = 13, TextColor3 = UIKit.GREY, TextTransparency = 1,
})
local grey = UIKit.make("ColorCorrectionEffect", { Name = "Down", Enabled = false }, Lighting)
local blur = UIKit.make("BlurEffect", { Name = "DownBlur", Size = 0, Enabled = false }, Lighting)

local function down()
	return player:GetAttribute("Downed") == true
end

-- your own body ---------------------------------------------------------------------------------
local lie -- the AlignOrientation that keeps you on your front
local function setup(character)
	local humanoid = character:WaitForChild("Humanoid")
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false) -- Server.Down says when it's over
	humanoid.BreakJointsOnDeath = false
end

local function fall()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root then
		return
	end
	local riding = player:GetAttribute("InCar") ~= nil
	if down() and not riding then
		humanoid.PlatformStand = true
		if not lie then
			local hinge = UIKit.make("Attachment", { Name = "Down" }, root)
			lie = UIKit.make("AlignOrientation", {
				Name = "Down", Mode = Enum.OrientationAlignmentMode.OneAttachment, Attachment0 = hinge, Responsiveness = 8, MaxTorque = 1e7,
			}, root)
			lie:SetAttribute("Heading", Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit)
			root:ApplyImpulse((root.CFrame.LookVector * 3 + Vector3.yAxis * 2) * root.AssemblyMass)
		end
	else
		if lie then
			lie.Attachment0:Destroy()
			lie:Destroy()
			lie = nil
		end
		if humanoid.PlatformStand and not player:GetAttribute("Stunned") then
			humanoid.PlatformStand = false
			if not riding then
				humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
		end
	end
end
player:GetAttributeChangedSignal("Downed"):Connect(fall)
player:GetAttributeChangedSignal("InCar"):Connect(fall)

local beat = 0
RunService.RenderStepped:Connect(function(dt)
	local on = down()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	-- crawling: your own hands and knees, nobody else's
	if on and lie and root and humanoid then
		local heading = lie:GetAttribute("Heading") or Vector3.zAxis
		local move = humanoid.MoveDirection * Vector3.new(1, 0, 1)
		if move.Magnitude > 0.1 and not player:GetAttribute("Dragged") then
			heading = heading:Lerp(move.Unit, math.min(dt * 3, 1)).Unit
			lie:SetAttribute("Heading", heading)
			local v = root.AssemblyLinearVelocity
			local push = move.Unit * C.Crawl * (0.65 + 0.35 * math.abs(math.sin(os.clock() * 4.5))) -- one arm, then the other
			root.AssemblyLinearVelocity = Vector3.new(push.X, math.min(v.Y, 0), push.Z)
		end
		lie.CFrame = CFrame.lookAlong(Vector3.zero, heading) * CFrame.Angles(math.rad(-86), 0, math.rad(4))
	end
	-- the screen
	local goal = on and 1 or 0
	local t = tint.BackgroundTransparency
	tint.BackgroundTransparency = t + ((on and 0.78 or 1) - t) * math.min(dt * 3, 1)
	grey.Enabled = on or grey.Saturation < -0.02
	grey.Saturation += ((on and -0.75 or 0) - grey.Saturation) * math.min(dt * 2.5, 1)
	grey.Brightness += ((on and -0.08 or 0) - grey.Brightness) * math.min(dt * 2.5, 1)
	blur.Size += ((on and 4 or 0) - blur.Size) * math.min(dt * 3, 1)
	blur.Enabled = blur.Size > 0.2
	line.TextTransparency += ((1 - goal) - line.TextTransparency) * math.min(dt * 4, 1)
	sub.TextTransparency = line.TextTransparency
	local black = player:GetAttribute("Blackout") == true
	dark.BackgroundTransparency += ((black and 0 or 1) - dark.BackgroundTransparency) * math.min(dt * (black and 3 or 1.5), 1)
	if on and humanoid then
		local left = math.max(math.floor(humanoid.Health / (C.Pool / C.Bleed)), 0)
		line.Text = ("Bleeding out   %d:%02d"):format(left // 60, left % 60)
		local coming = player:GetAttribute("Ambulance")
		local dragged = player:GetAttribute("Dragged")
		sub.Text = dragged and "Somebody's dragging you." or coming and "Ambulance on the way." or "Crawl. Somebody might help you."
		beat -= dt
		if beat <= 0 then -- slower as it goes
			beat = 0.75 + (1 - humanoid.Health / C.Pool) * 0.7
			Audio.play("Heartbeat", root)
		end
	end
end)

-- prompts on a body that's down are for everybody else
local function prompt(p)
	local mine = player.Character and p:IsDescendantOf(player.Character)
	p.Enabled = not mine
end
CollectionService:GetInstanceAddedSignal("DownPrompt"):Connect(prompt)
for _, p in CollectionService:GetTagged("DownPrompt") do
	prompt(p)
end

if player.Character then
	task.spawn(setup, player.Character)
end
player.CharacterAdded:Connect(function(character)
	lie = nil
	setup(character)
end)

return Down
