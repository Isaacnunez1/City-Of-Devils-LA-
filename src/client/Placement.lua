--[[
	Placement: setting a machine up. A see-through copy follows your aim, green
	where it fits and red where it doesn't. It goes exactly where you point, with no grid, anywhere in
	your place, and slides along walls and other machines. Hold Q or E and it turns,
	slowly at first. Click (or Place) to put it down, X to put it back in your pocket. Something that's
	already standing in your place moves the same way (its Move prompt). The server checks it all again.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local Goods = require(Shared.Goods)
local Rooms = require(Shared.Rooms)
local UIKit = require(script.Parent.UIKit)
local Pockets = require(script.Parent.Pockets)

local player = Players.LocalPlayer
local PlaceRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Place")

local FITS, BLOCKED = Color3.fromRGB(110, 190, 110), Color3.fromRGB(205, 70, 58)
local REACH = 18

local Placement = {}
local current = nil -- { kind, def, ghost, turns, spot, ok, moving = the model already standing there }
local SLOW, FAST, RAMP = 40, 170, 0.8 -- degrees a second: a tap, then after holding it this long
local held = { 0, 0 } -- when Q and E went down (0 = not held)

-- Three buttons that also work on touch screens and show the keys on a keyboard.
local bar = UIKit.make("Frame", {
	Size = UDim2.fromOffset(450, 38),
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -84),
	BackgroundTransparency = 1,
	Visible = false,
}, UIKit.gui)
UIKit.make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, bar)

local why = UIKit.round(UIKit.label("", UIKit.gui, { -- why it's red
	Size = UDim2.fromOffset(0, 24), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -128),
	BackgroundColor3 = UIKit.DARK, BackgroundTransparency = 0.3, TextSize = 15, TextWrapped = false, TextXAlignment = Enum.TextXAlignment.Center, Visible = false,
}), 6)
UIKit.make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, why)
UIKit.onSmall(function(small) -- on a phone they go up top, off the floor you're looking at
	bar.AnchorPoint, bar.Position = Vector2.new(0.5, small and 0 or 1), small and UDim2.new(0.62, 0, 0, 6) or UDim2.new(0.5, 0, 1, -84)
	why.Position = small and UDim2.new(0.62, 0, 0, 74) or UDim2.new(0.5, 0, 1, -128)
end)
local function because(words)
	why.Visible = words ~= nil
	why.Text = words or ""
end

local context = UIKit.make("InputContext", { Name = "PlacingKeys", Enabled = false, Priority = 2000, Sink = true }, ReplicatedStorage)
local function control(order, words, keys, pad)
	local button = UIKit.button(words, UIKit.DARK, bar, { Size = UDim2.fromOffset(104, 34), LayoutOrder = order, BackgroundTransparency = 0.3 })
	local action = UIKit.make("InputAction", { Name = words }, context)
	UIKit.make("InputBinding", { KeyCode = keys }, action)
	UIKit.make("InputBinding", { KeyCode = pad }, action)
	UIKit.make("InputBinding", { UIButton = button }, action)
	return action, button
end
local placeAction, placeButton = control(1, "Place", Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2)
local leftAction, leftButton = control(2, "Turn left", Enum.KeyCode.Q, Enum.KeyCode.ButtonL1)
local rightAction, rightButton = control(3, "Turn right", Enum.KeyCode.E, Enum.KeyCode.ButtonR1)
local stopAction, stopButton = control(4, "Cancel", Enum.KeyCode.X, Enum.KeyCode.ButtonB)

local function relabel()
	local preferred = UserInputService.PreferredInput
	local names = { "", "", "", "" }
	if preferred == Enum.PreferredInput.KeyboardAndMouse then
		names = { "  Click", "  Q", "  E", "  X" }
	elseif preferred == Enum.PreferredInput.Gamepad then
		names = { "  RT", "  LB", "  RB", "  B" }
	end
	placeButton.Text, leftButton.Text, rightButton.Text, stopButton.Text = "Place" .. names[1], "Turn" .. names[2], "Turn" .. names[3], "Cancel" .. names[4]
	if preferred == Enum.PreferredInput.Touch then
		leftButton.Text, rightButton.Text = "Turn left", "Turn right"
	end
end
relabel()
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(relabel)

local function myRoom()
	local address = player:GetAttribute("Inside")
	local rooms = workspace:FindFirstChild("Interiors")
	return address and rooms and rooms:FindFirstChild("Inside " .. address)
end

-- Where you're aiming: the mouse, where you last tapped the floor, or the middle of the screen.
local tapped
UserInputService.TouchTap:Connect(function(where, onScreenThing)
	if current and not onScreenThing then
		tapped = workspace.CurrentCamera:ScreenPointToRay(where[1].X, where[1].Y)
	end
end)
local function aim()
	local camera = workspace.CurrentCamera
	if tapped and UIKit.touch() then
		return tapped
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
		local mouse = UserInputService:GetMouseLocation()
		return camera:ViewportPointToRay(mouse.X, mouse.Y)
	end
	local size = camera.ViewportSize
	return camera:ViewportPointToRay(size.X / 2, size.Y * 0.55)
end

local function near(root, position)
	local offset = (position - root.Position) * Vector3.new(1, 0, 1)
	if offset.Magnitude > REACH then
		offset = offset.Unit * REACH
	end
	return Vector3.new(root.Position.X + offset.X, position.Y, root.Position.Z + offset.Z)
end

-- The floor it will take, under the see-through copy: green or red, with a bright edge on its front.
local pad = UIKit.make("Part", { Name = "PlacePad", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Transparency = 0.6 })
local front = UIKit.make("Part", { Name = "PlaceFront", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon, Transparency = 0.15 })
local function showPad(base, turns, long, deep, color)
	pad.Size, pad.CFrame, pad.Color = Vector3.new(long, 0.06, deep), base * CFrame.Angles(0, turns * math.pi / 2, 0) * CFrame.new(0, 0.05, 0), color
	front.Size = Vector3.new(long, 0.07, 0.18)
	front.CFrame, front.Color = base * CFrame.Angles(0, turns * math.pi / 2, 0) * CFrame.new(0, 0.07, -deep / 2 + 0.09), color
	pad.Parent, front.Parent = workspace, workspace
end

-- You're in your own way: you go see-through so you can tell where it lands.
local function ghostly(on)
	for _, part in player.Character and player.Character:GetDescendants() or {} do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = on and 0.7 or 0
		end
	end
end

-- The crate you carry it home in sits right where you're aiming, so you don't see it while you place.
local function crate(hidden)
	local box = player.Character and player.Character:FindFirstChild("CarriedCrate")
	if box then
		box.LocalTransparencyModifier = hidden and 1 or 0
		for _, sign in box:GetChildren() do
			if sign:IsA("SurfaceGui") then
				sign.Enabled = not hidden
			end
		end
	end
end

local function update(dt)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not current or not root then
		return
	end
	ghostly(true)
	crate(true)
	for i, since in held do
		if since > 0 then
			local speed = SLOW + (FAST - SLOW) * math.clamp((os.clock() - since) / RAMP, 0, 1)
			current.turns = (current.turns + (i == 1 and 1 or -1) * speed / 90 * (dt or 0)) % 4
		end
	end
	if current.moving and not current.moving.Parent then -- it's standing in its new spot (or somebody took it)
		current.done = true
		return
	end
	local def, ghost, turns = current.def, current.ghost, current.turns
	local w, d, tilt = Rooms.footprint(def, turns)
	local ray = aim()
	local room = myRoom()
	local base
	if room then
		local origin = room:GetAttribute("Origin")
		local size = Rooms.Sizes[room:GetAttribute("Size")]
		if room:GetAttribute("Width") then -- a real room in the city, measured (Server.Property)
			size = {
				Width = room:GetAttribute("Width"), Depth = room:GetAttribute("Depth"),
				Blocks = HttpService:JSONDecode(room:GetAttribute("Blocks") or "[]"),
			}
		end
		if room:GetAttribute("Mask") then -- every room of it (Rooms.survey)
			if current.surveyed ~= room:GetAttribute("Mask") then
				current.surveyed = room:GetAttribute("Mask")
				current.reach, current.solids = HttpService:JSONDecode(room:GetAttribute("Reach")), HttpService:JSONDecode(room:GetAttribute("Solids"))
			end
			size.Reach, size.Solids, size.Mask = current.reach, current.solids, current.surveyed
		end
		local height = ray.Origin.Y - origin.Y
		local flat = ray.Direction.Y < -0.02 and ray.Origin + ray.Direction * (height / -ray.Direction.Y)
			or root.Position + ray.Direction * REACH
		local params = RaycastParams.new() -- pointing at a wall: up against that wall, not behind it
		params.FilterDescendantsInstances = { player.Character, ghost, room, workspace:FindFirstChild("People") }
		params.RespectCanCollide = true
		local eye = player.Character:FindFirstChild("Head") or root
		local wall = workspace:Raycast(eye.Position, (flat + Vector3.new(0, 1.2, 0)) - eye.Position, params)
		if wall and math.abs(wall.Normal.Y) < 0.5 then
			flat = wall.Position + wall.Normal * 0.2
		end
		local spot = origin:PointToObjectSpace(near(root, Vector3.new(flat.X, origin.Y, flat.Z)))
		local others = {}
		for _, machine in room:GetChildren() do
			if machine:GetAttribute("W") and machine ~= current.moving then
				if not (def.Decor and def.Decor.Flat) and not machine:GetAttribute("Flat") then -- rugs go under things
					table.insert(others, { X = machine:GetAttribute("X"), Z = machine:GetAttribute("Z"), W = machine:GetAttribute("W"), D = machine:GetAttribute("D"), T = machine:GetAttribute("T") })
				end
			end
		end
		local me, apart = origin:PointToObjectSpace(root.Position), table.clone(others) -- not on your own feet if there's anywhere else
		table.insert(apart, { X = me.X, Z = me.Z, W = 1.6, D = 1.6 })
		local x, z, fits = Rooms.settle(size, spot.X, spot.Z, w, d, def.Decor and def.Decor.Flat and others or apart, tilt)
		if not fits then
			x, z, fits = Rooms.settle(size, spot.X, spot.Z, w, d, others, tilt)
		end
		base = origin * CFrame.new(x, 0, z)
		local mine = player:GetAttribute("Inside") ~= nil and ("|" .. (player:GetAttribute("Homes") or "") .. "|"):find("|" .. player:GetAttribute("Inside") .. "|", 1, true) ~= nil
		current.ok = mine and fits
		because(not mine and "This isn't your place." or not fits and (UIKit.touch() and "It doesn't fit there. Turn it or try another spot." or "It doesn't fit there. Turn it with Q and E, or try another spot.") or UIKit.touch() and "Tap the floor where you want it." or nil)
	else
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { player.Character, ghost }
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 120, params)
		local spot = near(root, hit and hit.Position or root.Position + ray.Direction * 12)
		local ground = workspace:Raycast(Vector3.new(spot.X, root.Position.Y + 4, spot.Z), Vector3.new(0, -14, 0), params)
		if not ground then
			current.ok = false
			because("It needs flat ground.")
			return
		end
		base = CFrame.new(ground.Position)
		local overlap = OverlapParams.new()
		overlap.FilterDescendantsInstances = { player.Character, ghost }
		overlap.RespectCanCollide = true
		current.ok = not def.Hidden and ground.Normal.Y > 0.95
			and #workspace:GetPartBoundsInBox(base * CFrame.Angles(0, turns * math.pi / 2, 0) * CFrame.new(0, 2.2, 0), Vector3.new(def.W, 3, def.D), overlap) == 0
		because(def.Hidden and "That goes under a floor." or not current.ok and "No room for it there." or (player:GetAttribute("Homes") or "") ~= "" and "Out here anybody can take from it. Your place is safer." or nil)
	end
	current.spot, current.turned = base.Position, turns
	ghost.CFrame = base * CFrame.Angles(0, turns * math.pi / 2, 0) * CFrame.new(0, ghost.Size.Y / 2, 0)
	ghost.Color = current.ok and FITS or BLOCKED
	showPad(base, turns, def.W, def.D, ghost.Color)
end

local function fade(model, share) -- the one you're moving, where it stood
	for _, part in model and model:GetDescendants() or {} do
		if part:IsA("BasePart") or part:IsA("Decal") then
			part.LocalTransparencyModifier = share
		end
	end
end

function Placement.stop()
	if current then
		fade(current.moving, 0)
		held[1], held[2] = 0, 0
		ProximityPromptService.Enabled = player:GetAttribute("InCar") == nil
		current.ghost:Destroy()
		pad.Parent, front.Parent = nil, nil
		current, tapped = nil, nil
		ghostly(false)
		crate(false)
		player:SetAttribute("Placing", nil)
	end
	bar.Visible = false
	because(nil)
	context.Enabled = false
end

function Placement.start(kind, moving)
	Placement.stop()
	local def = Items[kind]
	local original = ReplicatedStorage:WaitForChild("MachineModels"):FindFirstChild(kind)
	local ghost = original and original:Clone() or UIKit.make("Part", { Size = Vector3.new(def.W, (def.Hidden or def.Decor and def.Decor.Flat) and 0.12 or 3, def.D), TopSurface = Enum.SurfaceType.Smooth })
	local paint = ghost:FindFirstChildOfClass("SurfaceAppearance")
	if paint then
		paint:Destroy()
	end
	ghost.Anchored, ghost.CanCollide, ghost.CanQuery, ghost.CanTouch, ghost.CastShadow = true, false, false, false, false
	ghost.Transparency = 0.35
	ghost.Material = Enum.Material.SmoothPlastic
	if ghost:IsA("MeshPart") then
		ghost.TextureID = ""
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:UnequipTools() -- so a click never fires your gun
	end
	current = { kind = kind, def = def, ghost = ghost, turns = 0, turned = 0, ok = false, moving = moving, id = moving and moving:GetAttribute("Id") }
	if moving then
		local room = myRoom()
		local look = room and room:GetAttribute("Origin"):ToObjectSpace(moving:GetPivot()).LookVector or Vector3.new(0, 0, -1)
		current.turns = math.atan2(-look.X, -look.Z) / (math.pi / 2) % 4
		fade(moving, 0.85)
	end
	ProximityPromptService.Enabled = false -- E turns it
	player:SetAttribute("Placing", true) -- (Client.Movement makes room for the buttons)
	update()
	ghost.Parent = workspace
	bar.Visible = true
	context.Enabled = true
end

placeAction.Pressed:Connect(function()
	if not current or not current.ok or not current.spot then
		return
	end
	-- a click on Turn or Cancel isn't a click on the floor
	local mouse = UserInputService:GetMouseLocation() - game:GetService("GuiService"):GetGuiInset()
	for _, button in { leftButton, rightButton, stopButton } do
		local offset = mouse - button.AbsolutePosition
		if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
			and offset.X >= 0 and offset.Y >= 0 and offset.X <= button.AbsoluteSize.X and offset.Y <= button.AbsoluteSize.Y then
			return
		end
	end
	PlaceRemote:FireServer(current.id and "@" .. current.id or current.kind, current.spot, current.turned)
end)
for i, action in { leftAction, rightAction } do
	action.Pressed:Connect(function()
		held[i] = os.clock()
	end)
	action.Released:Connect(function()
		held[i] = 0
	end)
end
stopAction.Pressed:Connect(Placement.stop)

-- It left your pockets, so it's standing there now. Keep going if you have more.
Pockets.changed:Connect(function()
	if current and not current.moving and Goods.count(Pockets.goods, current.kind) == 0 then
		Placement.stop()
	end
end)
player:GetAttributeChangedSignal("Inside"):Connect(Placement.stop)
player.CharacterRemoving:Connect(Placement.stop)
RunService.RenderStepped:Connect(function(dt)
	update(dt)
	if current and current.done then
		Placement.stop()
	end
end)
PlaceRemote.OnClientEvent:Connect(function(kind, id) -- you want to move something that's already up
	local room = myRoom()
	for _, model in room and room:GetChildren() or {} do
		if model:GetAttribute("Id") == id then
			Placement.start(kind, model)
		end
	end
end)

return Placement
