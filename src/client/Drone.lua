--[[
	Drone: flying a drone on your device (Server.Drones flies it, this only sends the stick).
	  WASD or the stick = fly where the camera looks, Space / Ctrl (A / B) = up and down,
	  E (Y) = land it where it is. Bring it back to the pad and it lands by itself.
	Also draws the border patrol's lights for everybody: each one sweeps by the clock
	(Shared.Border), the same sweep the server checks.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Border = require(ReplicatedStorage.Shared.Border)
local UIKit = require(script.Parent.UIKit)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer
local controls = require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")):GetControls()

local flying -- the drone model, while you fly one
local held = { up = 0, down = 0 }

-- Keys --------------------------------------------------------------------------------------------
local context = UIKit.make("InputContext", { Name = "DroneKeys", Enabled = false, Priority = 2100, Sink = true }, ReplicatedStorage)
local function key(name, ...)
	local action = UIKit.make("InputAction", { Name = name, Type = Enum.InputActionType.Bool }, context)
	for _, code in { ... } do
		UIKit.make("InputBinding", { KeyCode = code }, action)
	end
	return action
end
local up = key("DroneUp", Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
local down = key("DroneDown", Enum.KeyCode.LeftControl, Enum.KeyCode.C, Enum.KeyCode.ButtonB)
local land = key("DroneLand", Enum.KeyCode.E, Enum.KeyCode.ButtonY)
up.Pressed:Connect(function() held.up = 1 end)
up.Released:Connect(function() held.up = 0 end)
down.Pressed:Connect(function() held.down = 1 end)
down.Released:Connect(function() held.down = 0 end)
local function setDown()
	if flying then
		Remotes.Drone:FireServer("land")
	end
end
land.Pressed:Connect(setDown)

-- What you see while flying: the battery, and a warning when a light has it. Nothing else. -----
local dash = UIKit.make("Frame", {
	Name = "DroneDash", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -64), Size = UDim2.fromOffset(170, 48),
	BackgroundTransparency = 1, Visible = false,
}, UIKit.gui)
local warning = UIKit.label("", dash, { Size = UDim2.new(1, 120, 0, 20), Position = UDim2.new(0, -60, 0, 0), TextColor3 = UIKit.HOT, TextSize = 15, FontFace = UIKit.BOLD, TextXAlignment = Enum.TextXAlignment.Center })
UIKit.make("UIStroke", { Thickness = 1, Transparency = 0.5, Color = Color3.new() }, warning)
local cell = UIKit.round(UIKit.make("Frame", { Size = UDim2.fromOffset(110, 5), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 26), BackgroundColor3 = UIKit.PANEL, BackgroundTransparency = 0.3 }, dash), 2)
local charge = UIKit.round(UIKit.make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = UIKit.WHITE }, cell), 2)
local hint = UIKit.label("", dash, { Size = UDim2.new(1, 160, 0, 16), Position = UDim2.new(0, -80, 0, 34), TextColor3 = UIKit.GREY, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 13 })
UIKit.make("UIStroke", { Thickness = 1, Transparency = 0.6, Color = Color3.new() }, hint)

local buttons = {}
for i, info in { { "Land", setDown }, { "Down", "down" }, { "Up", "up" } } do
	local button = UIKit.button(info[1], UIKit.DARK, UIKit.gui, {
		Size = UDim2.fromOffset(60, 60), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24 - (i - 1) * 70, 1, -120), BackgroundTransparency = 0.5, Visible = false,
	})
	UIKit.round(button, 30)
	if typeof(info[2]) == "function" then
		button.Activated:Connect(info[2])
	else
		button.InputBegan:Connect(function() held[info[2]] = 1 end)
		button.InputEnded:Connect(function() held[info[2]] = 0 end)
	end
	buttons[i] = button
end

-- Starting and stopping ---------------------------------------------------------------------------
local zoom
local function show(model)
	local camera = workspace.CurrentCamera
	flying = model
	context.Enabled = model ~= nil
	dash.Visible = model ~= nil
	held.up, held.down = 0, 0
	for _, button in buttons do
		button.Visible = model ~= nil and UIKit.touch()
	end
	if model then
		zoom = zoom or { player.CameraMinZoomDistance, player.CameraMaxZoomDistance }
		camera.CameraSubject = model:WaitForChild("Body", 5)
		player.CameraMinZoomDistance, player.CameraMaxZoomDistance = 9, 26
		hint.Text = UIKit.touch() and "" or "SPACE  up    CTRL  down    E  land"
		task.delay(8, function()
			hint.Text = ""
		end)
	else
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		if zoom then
			player.CameraMinZoomDistance, player.CameraMaxZoomDistance = zoom[1], zoom[2]
			zoom = nil
		end
	end
end
Remotes:WaitForChild("Drone").OnClientEvent:Connect(show)
player.CharacterAdded:Connect(function()
	if flying then
		show(nil)
	end
end)

local sent, last = 0, Vector3.zero
RunService.RenderStepped:Connect(function()
	if not flying then
		return
	end
	if not flying.Parent or flying:GetAttribute("Down") then
		show(nil)
		return
	end
	local camera = workspace.CurrentCamera.CFrame
	local look = Vector3.new(camera.LookVector.X, 0, camera.LookVector.Z)
	local right = Vector3.new(camera.RightVector.X, 0, camera.RightVector.Z)
	look = look.Magnitude > 0.01 and look.Unit or Vector3.zAxis
	right = right.Magnitude > 0.01 and right.Unit or Vector3.xAxis
	local move = controls:GetMoveVector()
	local flat = right * move.X - look * move.Z
	local stick = Vector3.new(flat.X, held.up - held.down, flat.Z)
	local now = os.clock()
	if now - sent > 1 / 15 and (stick - last).Magnitude > 0.02 or now - sent > 0.5 then
		sent, last = now, stick
		Remotes.DroneStick:FireServer(stick)
	end
	local battery = flying:GetAttribute("Battery") or 1
	charge.Size = UDim2.fromScale(math.clamp(battery, 0, 1), 1)
	charge.BackgroundColor3 = battery < 0.2 and UIKit.HOT or UIKit.WHITE
	warning.Text = flying:GetAttribute("Spotted") and flying:GetAttribute("Lit") and "THEY'RE SHOOTING AT IT"
		or flying:GetAttribute("Lit") and "IN THE LIGHT"
		or battery < 0.2 and "BATTERY LOW"
		or ""
end)

-- The patrol lights -------------------------------------------------------------------------------
local heads = {} -- [head part] = { index, beam, spot }
local function track(head)
	local index = head:GetAttribute("Index")
	if not index or heads[head] then
		return
	end
	local ground = Instance.new("Part")
	ground.Anchored, ground.CanCollide, ground.CanQuery, ground.CanTouch, ground.Transparency = true, false, false, false, 1
	ground.Size = Vector3.one
	ground.Parent = workspace.CurrentCamera
	local a0 = Instance.new("Attachment")
	a0.Parent = head
	local a1 = Instance.new("Attachment")
	a1.Parent = ground
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Width0, beam.Width1 = 1.4, 22
	beam.FaceCamera = true
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 236, 200))
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 0.92) })
	beam.Segments = 1
	beam.Parent = head
	heads[head] = { index = index, ground = ground, beam = beam }
end
local function untrack(head)
	local h = heads[head]
	if h then
		h.ground:Destroy()
		h.beam:Destroy()
		heads[head] = nil
	end
end
CollectionService:GetInstanceAddedSignal("BorderLight"):Connect(track)
CollectionService:GetInstanceRemovedSignal("BorderLight"):Connect(untrack)
for _, head in CollectionService:GetTagged("BorderLight") do
	track(head)
end

RunService.RenderStepped:Connect(function()
	local t = workspace:GetServerTimeNow()
	local dark = (game.Lighting.ClockTime < 6.3 or game.Lighting.ClockTime > 18.4)
	for head, h in heads do
		if not head.Parent then
			untrack(head)
			continue
		end
		local aim = Border.aim(h.index, t)
		head.CFrame = CFrame.lookAt(head.Position, aim)
		h.ground.Position = aim
		h.beam.Enabled = dark
	end
end)

return {}
