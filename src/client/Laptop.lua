--[[
	Laptop: the screen of the laptop you set up at home (Server.Laptop decides, Remotes.Laptop).
	Two programs down the side:
	  * Crew: the phone's Crew pages on a bigger screen (Client.Crew lends its list).
	  * Cameras: every Home camera in every place you rent. Pick one and you're looking through it:
	    grainy, grey, a timestamp and REC in the corner. The camera is held each frame (RenderStep),
	    the way Client.Photo does it, and given back when you leave.
	Walk away from the laptop and it shuts.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ProximityPromptService = game:GetService("ProximityPromptService")

local UIKit = require(script.Parent.UIKit)
local Crew = require(script.Parent.Crew)

local make, label = UIKit.make, UIKit.label
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Laptop")
local player = Players.LocalPlayer

local CODE = Font.new("rbxasset://fonts/families/Inconsolata.json")
local CODE_BOLD = Font.new("rbxasset://fonts/families/Inconsolata.json", Enum.FontWeight.Bold)
local DESK = Color3.fromRGB(22, 30, 38)
local SIDE = Color3.fromRGB(14, 18, 22)
local PICKED = Color3.fromRGB(44, 56, 66)

local frame, body, _, title = UIKit.window("Laptop", 860, 540)
frame.Name = "Laptop"
title.FontFace = CODE_BOLD
title.TextColor3 = UIKit.GREY

-- the screen: a dark desktop, programs down the left
local screen = UIKit.round(make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = DESK, ClipsDescendants = true }, body), 6)
make("UIStroke", { Color = Color3.fromRGB(4, 6, 8), Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, screen)
make("UIGradient", {
	Rotation = 90,
	Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 176, 182)),
}, screen)
local side = make("Frame", { Size = UDim2.new(0, 170, 1, 0), BackgroundColor3 = SIDE, BorderSizePixel = 0 }, screen)
UIKit.pad(side, 10)
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, side)
local content = make("Frame", { Size = UDim2.new(1, -186, 1, -16), Position = UDim2.fromOffset(178, 8), BackgroundTransparency = 1 }, screen)

local program -- "Crew" or "Cameras"
local cams = {} -- names, from the server
local viewing -- { n, cf, name } while looking through a camera
local openedAt -- where you stood when it opened

local tabs = {}
local function tab(name, icon, order)
	local b = UIKit.button("", SIDE, side, { Size = UDim2.new(1, 0, 0, 40), LayoutOrder = order, AutoButtonColor = true })
	UIKit.icon(icon, b, { Size = UDim2.fromOffset(20, 20), Position = UDim2.new(0, 10, 0.5, -10) })
	label(name, b, { Size = UDim2.new(1, -44, 1, 0), Position = UDim2.fromOffset(40, 0), FontFace = CODE_BOLD, TextSize = 17 })
	tabs[name] = b
	return b
end

local function camList()
	UIKit.clear(content)
	local list = UIKit.list(content, { ScrollBarThickness = 3 })
	label("CAMERAS", list, { Size = UDim2.new(1, 0, 0, 26), FontFace = CODE_BOLD, TextSize = 20, TextColor3 = UIKit.GREY, LayoutOrder = 0 })
	if #cams == 0 then
		label("No cameras. Pawn shops sell them. Set one up in any place you rent and point it at what you want to watch.", list, {
			Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, FontFace = CODE, TextSize = 17, TextColor3 = UIKit.GREY, LayoutOrder = 1,
		})
		return
	end
	for i, name in cams do
		local row = UIKit.button("", Color3.fromRGB(30, 38, 46), list, { Size = UDim2.new(1, -8, 0, 46), LayoutOrder = i })
		UIKit.icon("camera", row, { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(0, 12, 0.5, -11) })
		label(name, row, { Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(46, 0), FontFace = CODE, TextSize = 17 })
		row.Activated:Connect(function()
			remote:FireServer("cam", i)
		end)
	end
end

local function show(name)
	if program == "Crew" then
		Crew.back() -- before the screen is cleared, or the list goes with it
	end
	program = name
	for key, b in tabs do
		b.BackgroundColor3 = key == name and PICKED or SIDE
	end
	if name == "Crew" then
		UIKit.clear(content)
		Crew.into(content)
	else
		camList()
	end
end

tab("Crew", "people", 1).Activated:Connect(function()
	show("Crew")
end)
tab("Cameras", "camera", 2).Activated:Connect(function()
	show("Cameras")
end)

-- Looking through a camera ----------------------------------------------------------------------------
local feed = make("ScreenGui", { Name = "LaptopCam", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 40, Enabled = false }, player:WaitForChild("PlayerGui"))
local shade = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.2, BorderSizePixel = 0 }, feed)
make("UIGradient", { -- dark at the edges, the way a cheap lens is
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.2, 1), NumberSequenceKeypoint.new(0.8, 1), NumberSequenceKeypoint.new(1, 0.25) }),
}, shade)
local camName = label("", feed, { Size = UDim2.new(0.6, 0, 0, 26), Position = UDim2.fromOffset(28, 22), FontFace = CODE_BOLD, TextSize = 22, TextColor3 = Color3.fromRGB(230, 234, 226), TextStrokeTransparency = 0.6 })
local stamp = label("", feed, { Size = UDim2.new(0, 300, 0, 26), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 22), FontFace = CODE, TextSize = 22, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(230, 234, 226), TextStrokeTransparency = 0.6 })
local rec = label("● REC", feed, { Size = UDim2.new(0, 120, 0, 26), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 50), FontFace = CODE_BOLD, TextSize = 20, TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(226, 54, 40) })
local pad = make("Frame", { Size = UDim2.new(1, 0, 0, 44), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), BackgroundTransparency = 1 }, feed)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, pad)
local prev = UIKit.button("<  Prev", UIKit.DARK, pad, { LayoutOrder = 1 })
local back = UIKit.button("Laptop", UIKit.DARK, pad, { LayoutOrder = 2 })
local nextOne = UIKit.button("Next  >", UIKit.DARK, pad, { LayoutOrder = 3 })
for _, b in { prev, back, nextOne } do
	UIKit.edge(b)
end

local effect, hudWas
local function stopView()
	if not viewing then
		return
	end
	viewing = nil
	RunService:UnbindFromRenderStep("LaptopCam")
	feed.Enabled = false
	if effect then
		effect:Destroy()
		effect = nil
	end
	workspace.CurrentCamera.FieldOfView = 70
	ProximityPromptService.Enabled = true
	UIKit.hud.Enabled = hudWas ~= false
end

local function clock()
	local t = Lighting.ClockTime
	local h = math.floor(t)
	local m = math.floor((t - h) * 60)
	local s = math.floor(((t - h) * 60 - m) * 60)
	return string.format("%02d:%02d:%02d", h, m, s)
end

local function startView(n, cf, name)
	local fresh = viewing == nil
	viewing = { n = n, cf = cf, name = name }
	camName.Text = string.format("CAM %02d  ·  %s", n, name)
	if not fresh then
		return
	end
	hudWas = UIKit.hud.Enabled
	UIKit.hud.Enabled = false
	ProximityPromptService.Enabled = false
	frame.Visible = false
	feed.Enabled = true
	local camera = workspace.CurrentCamera
	effect = make("ColorCorrectionEffect", { Name = "LaptopFeed", Saturation = -0.85, Contrast = 0.22, Brightness = 0.02, TintColor = Color3.fromRGB(222, 236, 222) }, camera)
	local blink = 0
	RunService:BindToRenderStep("LaptopCam", Enum.RenderPriority.Camera.Value + 5, function(dt)
		if not viewing then
			return
		end
		camera.CFrame = viewing.cf
		camera.FieldOfView = 84
		blink += dt
		rec.Visible = blink % 1.2 < 0.7
		stamp.Text = os.date("%m/%d", os.time()) .. "  " .. clock()
	end)
end

prev.Activated:Connect(function()
	if viewing and #cams > 0 then
		remote:FireServer("cam", (viewing.n - 2) % #cams + 1)
	end
end)
nextOne.Activated:Connect(function()
	if viewing and #cams > 0 then
		remote:FireServer("cam", viewing.n % #cams + 1)
	end
end)
back.Activated:Connect(function()
	stopView()
	frame.Visible = true
	show("Cameras")
end)

-- Opening and shutting -------------------------------------------------------------------------------
local function shut(tell)
	stopView()
	if program == "Crew" then
		Crew.back()
	end
	program = nil
	openedAt = nil
	if frame.Visible then
		frame.Visible = false
	end
	if tell then
		remote:FireServer("shut", 0)
	end
end

frame:GetPropertyChangedSignal("Visible"):Connect(function()
	if not frame.Visible and not viewing and openedAt then
		shut(true) -- closed with the X, or another screen took over
	end
end)

remote.OnClientEvent:Connect(function(what, a, b, c)
	if what == "open" then
		cams = a or {}
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		openedAt = root and root.Position
		stopView()
		frame.Visible = true
		show(program == "Crew" and "Crew" or program or "Crew")
	elseif what == "view" then
		startView(a, b, c)
	elseif what == "shut" then
		shut(false)
	end
end)

-- walk off and it shuts
task.spawn(function()
	while true do
		task.wait(0.5)
		if openedAt then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if not root or (root.Position - openedAt).Magnitude > 12 then
				shut(true)
			end
		end
	end
end)

return {}
