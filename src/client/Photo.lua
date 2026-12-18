--[[
	Photo: the phone's Camera app (DESIGN.md 13b, part 5). Photo.open() puts the phone away and
	takes everything off the screen except a thin strip of controls. You still walk and turn the
	camera like always; on top of that you can tilt it, zoom, and run it through a filter made
	for these streets. The shutter takes a clean picture (no screen in it) with CaptureService
	and asks to save it to your Roblox captures, where you can share it.
	Keys: click or Enter = picture, F = next filter, Q / E = tilt, Z / C = zoom, X = done.
	Phones and pads get buttons instead. The filter is a ColorCorrectionEffect under the
	camera, its own one: Client.Sky's light is never touched.
]]

local CaptureService = game:GetService("CaptureService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent.UIKit)

local make, label = UIKit.make, UIKit.label

local Photo = {}

local FILTERS = {
	{ "Street" },
	{ "Film", Brightness = 0.02, Contrast = 0.12, Saturation = -0.22, TintColor = Color3.fromRGB(255, 236, 214) },
	{ "Sodium", Brightness = -0.02, Contrast = 0.18, Saturation = -0.3, TintColor = Color3.fromRGB(255, 205, 150) },
	{ "Faded", Brightness = 0.05, Contrast = -0.18, Saturation = -0.45, TintColor = Color3.fromRGB(236, 232, 222) },
	{ "Noir", Brightness = -0.02, Contrast = 0.35, Saturation = -1, TintColor = Color3.fromRGB(240, 240, 240) },
	{ "Cold", Brightness = -0.03, Contrast = 0.15, Saturation = -0.25, TintColor = Color3.fromRGB(205, 222, 255) },
}
local TILT = math.rad(35)
local ZOOM = { 18, 90 }

local on = false
local filter, roll, fov = 1, 0, 70
local held = { tiltL = false, tiltR = false, zoomIn = false, zoomOut = false }
local effect, restore
local hidden = {} -- the screens photo mode turned off, to turn back on

-- The strip of controls at the bottom
local gui = make("ScreenGui", { Name = "PhotoMode", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 50, Enabled = false }, game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui"))
local flash = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 5 }, gui)
local strip = make("Frame", { Size = UDim2.new(1, 0, 0, 30), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), BackgroundTransparency = 1 }, gui)
local hint = label("", strip, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, TextColor3 = UIKit.GREY })
make("UIStroke", { Thickness = 1, Transparency = 0.5, Color = Color3.new() }, hint)
local name = label("", gui, { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 17, FontFace = UIKit.BOLD })
make("UIStroke", { Thickness = 1, Transparency = 0.5, Color = Color3.new() }, name)

local pad = make("Frame", { Size = UDim2.fromOffset(330, 70), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -40), BackgroundTransparency = 1, Visible = false }, gui)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center }, pad)
local function padButton(text, order, size)
	local b = UIKit.button(text, UIKit.DARK, pad, { Size = UDim2.fromOffset(size or 54, size or 54), BackgroundTransparency = 0.45, LayoutOrder = order, TextSize = 14 })
	UIKit.round(b, (size or 54) / 2)
	return b
end

local function showName()
	name.Text = FILTERS[filter][1]
	name.TextTransparency = 0
	task.delay(1.2, function()
		if name.Text == FILTERS[filter][1] then
			TweenService:Create(name, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
		end
	end)
end

local function apply()
	local f = FILTERS[filter]
	effect.Enabled = f.Brightness ~= nil
	effect.Brightness, effect.Contrast, effect.Saturation = f.Brightness or 0, f.Contrast or 0, f.Saturation or 0
	effect.TintColor = f.TintColor or Color3.new(1, 1, 1)
end

local function nextFilter()
	filter = filter % #FILTERS + 1
	apply()
	showName()
end

local function shoot()
	if not on then
		return
	end
	strip.Visible, pad.Visible, name.Visible = false, false, false
	task.wait()
	local ok = pcall(function()
		CaptureService:TakeScreenshotCaptureAsync(function(result, capture)
			if result == Enum.ScreenshotCaptureResult.Success and capture then
				pcall(function()
					CaptureService:PromptSaveCapturesToGallery({ capture }, function() end)
				end)
			end
		end, { UICaptureMode = Enum.UICaptureMode.None })
	end)
	if not ok then -- older devices: the plain screenshot
		pcall(function()
			CaptureService:CaptureScreenshot(function(id)
				pcall(function()
					CaptureService:PromptSaveCapturesToGallery({ id }, function() end)
				end)
			end)
		end)
	end
	flash.BackgroundTransparency = 0.25
	TweenService:Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
	task.wait(0.4)
	if on then
		strip.Visible, name.Visible = true, true
		pad.Visible = UIKit.touch()
	end
end

-- Keys, only while it's open (Sink: Q, E, F and the rest don't do their usual thing)
local context = make("InputContext", { Name = "PhotoKeys", Enabled = false, Priority = 3000, Sink = true }, ReplicatedStorage)
local function key(keyName, codes, pressed, released)
	local action = make("InputAction", { Name = keyName, Type = Enum.InputActionType.Bool }, context)
	for _, code in codes do
		make("InputBinding", { KeyCode = code }, action)
	end
	action.Pressed:Connect(pressed)
	if released then
		action.Released:Connect(released)
	end
end

local function close()
	if not on then
		return
	end
	on = false
	context.Enabled = false
	gui.Enabled = false
	RunService:UnbindFromRenderStep("PhotoClean")
	RunService:UnbindFromRenderStep("Photo")
	if effect then
		effect:Destroy()
		effect = nil
	end
	local camera = workspace.CurrentCamera
	if restore then
		camera.CFrame = restore
		restore = nil
	end
	camera.FieldOfView = 70
	ProximityPromptService.Enabled = true
	UIKit.hud.Enabled, UIKit.gui.Enabled = true, true
	for _, other in hidden do
		other.Enabled = true
	end
	table.clear(hidden)
end

key("PhotoShoot", { Enum.KeyCode.Return, Enum.KeyCode.ButtonR2 }, function()
	task.spawn(shoot)
end)
key("PhotoFilter", { Enum.KeyCode.F, Enum.KeyCode.ButtonY }, nextFilter)
key("PhotoTiltL", { Enum.KeyCode.Q, Enum.KeyCode.ButtonL1 }, function() held.tiltL = true end, function() held.tiltL = false end)
key("PhotoTiltR", { Enum.KeyCode.E, Enum.KeyCode.ButtonR1 }, function() held.tiltR = true end, function() held.tiltR = false end)
key("PhotoZoomIn", { Enum.KeyCode.Z, Enum.KeyCode.DPadUp }, function() held.zoomIn = true end, function() held.zoomIn = false end)
key("PhotoZoomOut", { Enum.KeyCode.C, Enum.KeyCode.DPadDown }, function() held.zoomOut = true end, function() held.zoomOut = false end)
key("PhotoDone", { Enum.KeyCode.X, Enum.KeyCode.ButtonB }, close)

UserInputService.InputBegan:Connect(function(input, used)
	if on and not used and input.UserInputType == Enum.UserInputType.MouseButton1 then
		task.spawn(shoot)
	end
end)

padButton("Done", 1).Activated:Connect(close)
padButton("Filter", 2).Activated:Connect(nextFilter)
local tiltL, tiltR = padButton("Tilt", 3, 46), padButton("Tilt", 4, 46)
tiltL.Text, tiltR.Text = "<", ">"
for b, which in { [tiltL] = "tiltL", [tiltR] = "tiltR" } do
	b.InputBegan:Connect(function()
		held[which] = true
	end)
	b.InputEnded:Connect(function()
		held[which] = false
	end)
end
local shutter = UIKit.round(make("TextButton", { Text = "", Size = UDim2.fromOffset(66, 66), BackgroundColor3 = UIKit.WHITE, LayoutOrder = 5 }, pad), 33)
make("UIStroke", { Color = Color3.fromRGB(60, 60, 64), Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, shutter)
shutter.Activated:Connect(function()
	task.spawn(shoot)
end)

function Photo.open()
	if on then
		return
	end
	on = true
	roll, fov = 0, 70
	for k in held do
		held[k] = false
	end
	local camera = workspace.CurrentCamera
	effect = make("ColorCorrectionEffect", { Name = "PhotoFilter" }, camera)
	apply()
	UIKit.hud.Enabled, UIKit.gui.Enabled = false, false
	for _, other in gui.Parent:GetChildren() do -- names over people, everything else on screen
		if other:IsA("ScreenGui") and other ~= gui and other.Enabled and other.Name ~= "BubbleChat" and other.Name ~= "Chat" then
			other.Enabled = false
			table.insert(hidden, other)
		end
	end
	ProximityPromptService.Enabled = false
	context.Enabled = true
	hint.Text = UIKit.touch() and "" or "Click or Enter: take it   F: filter   Q / E: tilt   Z / C: zoom   X: done"
	pad.Visible = UIKit.touch()
	strip.Visible, name.Visible = true, true
	gui.Enabled = true
	showName()
	-- the tilt and zoom go on last, and come off first, so the normal camera never sees them
	RunService:BindToRenderStep("PhotoClean", Enum.RenderPriority.Camera.Value - 3, function()
		if restore then
			workspace.CurrentCamera.CFrame = restore
			restore = nil
		end
	end)
	RunService:BindToRenderStep("Photo", Enum.RenderPriority.Last.Value, function(dt)
		local cam = workspace.CurrentCamera
		local character = game:GetService("Players").LocalPlayer.Character
		if character and character:FindFirstChildOfClass("Tool") then -- no guns out while the camera is
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid:UnequipTools()
			end
		end
		local turn = (held.tiltR and 1 or 0) - (held.tiltL and 1 or 0)
		roll = math.clamp(roll + turn * dt * math.rad(40), -TILT, TILT)
		local zoom = (held.zoomOut and 1 or 0) - (held.zoomIn and 1 or 0)
		fov = math.clamp(fov + zoom * dt * 30, ZOOM[1], ZOOM[2])
		cam.FieldOfView = fov
		if roll ~= 0 then
			restore = cam.CFrame
			cam.CFrame = cam.CFrame * CFrame.Angles(0, 0, roll)
		end
	end)
end

Photo.close = close
function Photo.isOpen()
	return on
end

return Photo
