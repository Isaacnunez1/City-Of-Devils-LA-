--[[
	Placement: setting a machine up. A see-through copy follows your aim, green
	where it fits and red where it doesn't. Click (or Place) to put it down, R to
	turn it, X to put it back in your pocket. The server checks it all again.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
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
local current = nil -- { kind, def, ghost, turns, spot, ok }

-- Three buttons that also work on touch screens and show the keys on a keyboard.
local bar = UIKit.make("Frame", {
	Size = UDim2.fromOffset(330, 38),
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

-- The closest spot to where you're aiming that it fits in, so you never have to hunt for the exact stud.
-- If it only fits turned the other way it turns by itself, and it only says no when the room is really full.
local SLIDE = 5 -- how far it slides over before it tries turning
local WALL = 2.5 -- closer to a wall than this and it goes right up against it, so there's room left to walk
local function closest(size, at, def, turns, others, good)
	local function try(turned, reach)
		local w, d = Rooms.footprint(def, turned)
		local function fits(x, z)
			return Rooms.fits(size, x, z, w, d, others) and (not good or good(x, z, w, d))
		end
		local x = math.clamp(Rooms.snap(at.X, w), -size.Width / 2 + w / 2, size.Width / 2 - w / 2)
		local z = math.clamp(Rooms.snap(at.Z, d), -size.Depth / 2 + d / 2, size.Depth / 2 - d / 2)
		if not (def.Decor and def.Decor.Flat) then
			local sideX, sideZ = size.Width / 2 - w / 2 - math.abs(x), size.Depth / 2 - d / 2 - math.abs(z)
			if math.min(sideX, sideZ) < WALL then
				if sideX < sideZ then
					x += sideX * (x < 0 and -1 or 1)
				else
					z += sideZ * (z < 0 and -1 or 1)
				end
			end
		end
		x, z = Rooms.snap(x, w), Rooms.snap(z, d)
		if fits(x, z) then
			return x, z, turned, true
		end
		local best, bx, bz = math.huge, x, z
		for dx = -reach, reach do
			for dz = -reach, reach do
				local away = dx * dx + dz * dz
				if away < best and fits(x + dx, z + dz) then
					best, bx, bz = away, x + dx, z + dz
				end
			end
		end
		return bx, bz, turned, best < math.huge
	end
	local x, z, turned, fits = try(turns, SLIDE)
	for _, other in { { turns + 1, SLIDE }, { turns, 20 }, { turns + 1, 20 } } do
		if fits then
			break
		end
		x, z, turned, fits = try(other[1] % 4, other[2])
	end
	return x, z, turned, fits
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
local turnAction, turnButton = control(2, "Turn", Enum.KeyCode.R, Enum.KeyCode.ButtonL1)
local stopAction, stopButton = control(3, "Cancel", Enum.KeyCode.X, Enum.KeyCode.ButtonB)

local function relabel()
	local preferred = UserInputService.PreferredInput
	local names = { "", "", "" }
	if preferred == Enum.PreferredInput.KeyboardAndMouse then
		names = { "  Click", "  R", "  X" }
	elseif preferred == Enum.PreferredInput.Gamepad then
		names = { "  RT", "  LB", "  B" }
	end
	placeButton.Text, turnButton.Text, stopButton.Text = "Place" .. names[1], "Turn" .. names[2], "Cancel" .. names[3]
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

-- Without a mouse you aim past yourself: you go see-through so you can tell where it lands.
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
	end
end

local function update()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not current or not root then
		return
	end
	if UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse then
		ghostly(true)
	end
	crate(true)
	local def, ghost, turns = current.def, current.ghost, current.turns
	local w, d = Rooms.footprint(def, turns)
	local ray = aim()
	local room = myRoom()
	local base
	if room then
		local origin = room:GetAttribute("Origin")
		local size = Rooms.Sizes[room:GetAttribute("Size")]
		if room:GetAttribute("Width") then -- a real room in the city, measured (Server.Property)
			size = {
				Width = room:GetAttribute("Width"), Depth = room:GetAttribute("Depth"), Power = room:GetAttribute("Power"),
				Blocks = HttpService:JSONDecode(room:GetAttribute("Blocks") or "[]"),
			}
		end
		local height = ray.Origin.Y - origin.Y
		local flat = ray.Direction.Y < -0.02 and ray.Origin + ray.Direction * (height / -ray.Direction.Y)
			or root.Position + ray.Direction * 10
		local spot = origin:PointToObjectSpace(near(root, Vector3.new(flat.X, origin.Y, flat.Z)))
		local others, power = {}, def.Power
		for _, machine in room:GetChildren() do
			if machine:GetAttribute("W") then
				if not (def.Decor and def.Decor.Flat) and not machine:GetAttribute("Flat") then -- rugs go under things
					table.insert(others, { X = machine:GetAttribute("X"), Z = machine:GetAttribute("Z"), W = machine:GetAttribute("W"), D = machine:GetAttribute("D") })
				end
				power += machine:GetAttribute("Power") or 0
			end
		end
		local x, z, fits
		local me, apart = origin:PointToObjectSpace(root.Position), table.clone(others) -- not on your own feet if there's anywhere else
		table.insert(apart, { X = me.X, Z = me.Z, W = 1.8, D = 1.8 })
		-- The same spot gives the same answer, so it's only worked out again when something moved.
		local key = table.concat({ math.floor(spot.X * 2), math.floor(spot.Z * 2), math.floor(me.X), math.floor(me.Z), turns, #others }, ",")
		if current.key ~= key then
			local function good(x2, z2, w2, d2) -- never walls in another machine, the door or you
				if def.Decor and def.Decor.Flat then
					return true
				end
				local all = table.clone(others)
				table.insert(all, { X = x2, Z = z2, W = w2, D = d2 })
				return Rooms.open(size, me, all)
			end
			local found = { closest(size, spot, def, turns, apart, good) }
			if not found[4] then
				found = { closest(size, spot, def, turns, others, good) }
			end
			if not found[4] then
				found = { closest(size, spot, def, turns, others) }
			end
			current.key, current.found = key, found
		end
		x, z, turns, fits = table.unpack(current.found)
		base = origin * CFrame.new(x, 0, z)
		local mine = player:GetAttribute("Inside") ~= nil and ("|" .. (player:GetAttribute("Homes") or "") .. "|"):find("|" .. player:GetAttribute("Inside") .. "|", 1, true) ~= nil
		current.ok = mine and power <= size.Power and fits
		because(not mine and "This isn't your place." or power > size.Power and "The wiring in here can't take any more."
			or not fits and "No room left in here. Pick something up first." or UIKit.touch() and "Tap the floor where you want it." or nil)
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
			and #workspace:GetPartBoundsInBox(base * CFrame.new(0, 2.2, 0), Vector3.new(w, 3, d), overlap) == 0
		because(def.Hidden and "That goes under a floor." or not current.ok and "No room for it there." or (player:GetAttribute("Homes") or "") ~= "" and "Out here anybody can take from it. Your place is safer." or nil)
	end
	current.spot, current.turned = base.Position, turns
	ghost.CFrame = base * CFrame.Angles(0, turns * math.pi / 2, 0) * CFrame.new(0, ghost.Size.Y / 2, 0)
	ghost.Color = current.ok and FITS or BLOCKED
end

function Placement.stop()
	if current then
		current.ghost:Destroy()
		current, tapped = nil, nil
		ghostly(false)
		crate(false)
		player:SetAttribute("Placing", nil)
	end
	bar.Visible = false
	because(nil)
	context.Enabled = false
end

function Placement.start(kind)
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
	current = { kind = kind, def = def, ghost = ghost, turns = 0, turned = 0, ok = false }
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
	for _, button in { turnButton, stopButton } do
		local offset = mouse - button.AbsolutePosition
		if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
			and offset.X >= 0 and offset.Y >= 0 and offset.X <= button.AbsoluteSize.X and offset.Y <= button.AbsoluteSize.Y then
			return
		end
	end
	PlaceRemote:FireServer(current.kind, current.spot, current.turned)
end)
turnAction.Pressed:Connect(function()
	if current then
		current.turns = ((current.turned or current.turns) + 1) % 4
	end
end)
stopAction.Pressed:Connect(Placement.stop)

-- It left your pockets, so it's standing there now. Keep going if you have more.
Pockets.changed:Connect(function()
	if current and Goods.count(Pockets.goods, current.kind) == 0 then
		Placement.stop()
	end
end)
player:GetAttributeChangedSignal("Inside"):Connect(Placement.stop)
player.CharacterRemoving:Connect(Placement.stop)
RunService.RenderStepped:Connect(update)

return Placement
