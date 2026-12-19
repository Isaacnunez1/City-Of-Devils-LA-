--[[
	Fists: slot 1 unless you move them (DESIGN.md 12b item 10). Press its number to put them up, again to
	drop them. Click to jab (left and right in turn), hold for the big swing, right
	click to block. Every punch costs breath. The server decides what lands
	(Server.Brawl); Client.Bodies draws the moves for everybody.

	While they're up you face where you look, and the mouse turns the camera.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Brawl = require(ReplicatedStorage:WaitForChild("Shared").Brawl)
local UIKit = require(script.Parent.UIKit)
local Movement = require(script.Parent.Movement)
local Bodies = require(script.Parent.Bodies)

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local Fists = {}

local count = 0 -- each punch gets its own number (odd = left)
local pressedAt = nil
local nextAt = 0
local locked = false -- we hold the mouse in the middle
local turned = false -- we turn the body

local function character()
	return player.Character
end

function Fists.up()
	local c = character()
	return c ~= nil and c:GetAttribute("Fists") == true
end

local function screenOpen()
	if UIKit.gui:FindFirstChild("PhoneOut") and UIKit.gui.PhoneOut.Visible then
		return true
	end
	return UserInputService:GetFocusedTextBox() ~= nil
end

function Fists.toggle()
	local c = character()
	if not c or player:GetAttribute("InCar") then
		return
	end
	local up = not Fists.up()
	if up then
		UIKit.gui.PhoneOut.Visible = false
		local humanoid = c:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:UnequipTools()
		end
	end
	c:SetAttribute("Fists", up or nil) -- right away on this screen; the server says it for everybody
	remotes.Fists:FireServer(up)
end

local function throw(kind)
	local c = character()
	local move = Brawl[kind]
	if not c or not Fists.up() or c:GetAttribute("Blocking") or screenOpen() then
		return
	end
	local now = os.clock()
	if now < nextAt or Movement.breath < math.max(Brawl.Tired, move.Breath * 0.5) then
		return -- too soon, or out of breath: the arms won't go
	end
	nextAt = now + move.Cool
	Movement.spend(move.Breath)
	count += 1
	if kind == "Heavy" and count % 2 == 1 then
		count += 1 -- the big one is always the right
	end
	c:SetAttribute("Punch", kind .. ":" .. count)
	remotes.Punch:FireServer(kind, workspace.CurrentCamera.CFrame.LookVector, count)
end

local function block(on)
	local c = character()
	if not c or not Fists.up() then
		return
	end
	c:SetAttribute("Blocking", on or nil)
	remotes.Block:FireServer(on)
end

-- the keys, only while the fists are up
local context = UIKit.make("InputContext", { Name = "FistKeys", Enabled = false, Priority = 1400 }, ReplicatedStorage)
local function action(name, keys, pressed, released)
	local a = UIKit.make("InputAction", { Name = name, Type = Enum.InputActionType.Bool }, context)
	for _, key in keys do
		UIKit.make("InputBinding", { KeyCode = key }, a)
	end
	a.Pressed:Connect(pressed)
	a.Released:Connect(released)
	return a
end
local busyAt = -1 -- when a screen was last open: the click that closed it isn't a punch
local punchAction = action("Punch", { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 }, function()
	if screenOpen() or os.clock() - busyAt < 0.15 then
		return
	end
	pressedAt = os.clock()
end, function()
	if not pressedAt then
		return
	end
	local held = os.clock() - pressedAt
	pressedAt = nil
	Bodies.winding(false)
	throw(held >= Brawl.Heavy.Hold and "Heavy" or "Jab")
end)
local blockAction = action("Block", { Enum.KeyCode.MouseRightButton, Enum.KeyCode.ButtonL2 }, function()
	block(true)
end, function()
	block(false)
end)

-- on a phone: two buttons
local touch = UIKit.make("Frame", { Name = "FistTouch", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, UIKit.gui)
for i, info in { { "Punch", punchAction, UDim2.new(1, -110, 1, -120) }, { "Block", blockAction, UDim2.new(1, -30, 1, -200) } } do
	local button = UIKit.button(info[1], UIKit.DARK, touch, {
		Size = UDim2.fromOffset(64, 64), AnchorPoint = Vector2.new(1, 1), Position = info[3], BackgroundTransparency = 0.5,
	})
	button.Name = info[1]
	UIKit.round(button, 32)
	UIKit.make("InputBinding", { UIButton = button }, info[2])
	button.LayoutOrder = i
end

-- catching a punch costs breath too
remotes:WaitForChild("Brace").OnClientEvent:Connect(function(amount)
	if typeof(amount) == "number" then
		Movement.spend(math.clamp(amount, 0, 0.3))
	end
end)

RunService:BindToRenderStep("Fists", Enum.RenderPriority.Character.Value + 1, function()
	local c = character()
	local humanoid = c and c:FindFirstChildOfClass("Humanoid")
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local up = Fists.up() and humanoid and humanoid.Health > 0 and not player:GetAttribute("Stunned")
	context.Enabled = up == true
	if screenOpen() then
		busyAt = os.clock()
	end
	touch.Visible = up == true and UserInputService.PreferredInput == Enum.PreferredInput.Touch
	if pressedAt and os.clock() - pressedAt >= Brawl.Heavy.Hold then
		Bodies.winding(true)
	end
	if up and not screenOpen() then
		-- you face where you look, like squaring up
		local look = workspace.CurrentCamera.CFrame.LookVector * Vector3.new(1, 0, 1)
		if look.Magnitude > 0.1 and root then
			humanoid.AutoRotate, turned = false, true
			root.CFrame = CFrame.lookAlong(root.Position, look.Unit)
		end
		if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
			locked = true
		end
	elseif locked or turned then
		if locked then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			locked = false
		end
		if turned and humanoid then
			humanoid.AutoRotate = true
		end
		turned = false
		if c and c:GetAttribute("Blocking") then
			c:SetAttribute("Blocking", nil)
		end
		pressedAt = nil
		Bodies.winding(false)
	end
end)

-- The mouse must never stay stuck in the middle. Roblox's camera remembers the mouse as "locked" if
-- you go from over the shoulder to the sights, and puts that back once the gun is away (owner, Dec 19).
-- So: nothing in your hands and not looking through your own eyes = the mouse is free.
RunService:BindToRenderStep("FreeMouse", Enum.RenderPriority.Last.Value, function()
	if locked or UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		return
	end
	local c = character()
	local head = c and c:FindFirstChild("Head")
	local camera = workspace.CurrentCamera
	if c and c:FindFirstChildOfClass("Tool") or player.CameraMode == Enum.CameraMode.LockFirstPerson then
		return
	end
	if not head or (camera.CFrame.Position - head.Position).Magnitude > 1.6 then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	end
end)

return Fists
