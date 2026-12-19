--[[
	Icons: small pictures of things, made from the same models you see in the game.
	Change a gun model in ReplicatedStorage.GunModels (or something in ItemModels)
	and its picture changes too. Food and drinks are put together from a shape.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Items = require(Shared.Items)
local Weapons = require(Shared.Weapons)
local Shapes = require(Shared.Shapes)
local UIKit = require(script.Parent.UIKit)

local guns = ReplicatedStorage:WaitForChild("GunModels")
local things = ReplicatedStorage:WaitForChild("ItemModels")

local Icons = {}

-- Things with no model of their own are drawn from a simple shape (Shared.Shapes)
local V, CF, R = Vector3.new, CFrame.new, math.rad
local SAME = Shapes.SAME

-- How to look at it: turned a little for solid things, straight from the side for guns.
local SIDE = CFrame.Angles(0, R(90), 0)
local CORNER = CFrame.Angles(0, R(150), 0) * CFrame.Angles(R(-18), 0, 0)
local KNIFE = CFrame.Angles(R(-52), 0, 0)

local function build(kind, world)
	if kind == "Fists" then -- slot 1: a closed fist, the same one you see in your hand
		local fist = guns.Hands.RightFist:Clone()
		fist.Anchored, fist.CFrame = true, CF()
		fist.Color = Color3.fromRGB(150, 104, 74)
		fist.Parent = world
		return CFrame.Angles(0, R(-28), 0) * CFrame.Angles(R(-12), 0, 0)
	end
	local folder = guns:FindFirstChild(kind)
	if folder then
		local only = Weapons[kind] and Weapons[kind].Only or {}
		for _, part in folder:GetChildren() do
			if not only[part.Name] then
				local copy = part:Clone()
				copy.Anchored = true
				copy.CFrame = ((kind == "Knife" or kind == "Shank") and KNIFE or CF()) * CF(part:GetAttribute("Offset"))
				copy.Parent = world
			end
		end
		return SIDE
	end
	local thing = things:FindFirstChild(SAME[kind] or kind)
	if thing then
		thing:Clone().Parent = world
		return CORNER
	end
	local magazine = Shapes.magazine(kind)
	if magazine then
		magazine.Anchored, magazine.CFrame = true, CF()
		magazine.Parent = world
		return SIDE * CFrame.Angles(0, R(-25), 0)
	end
	local shape = Shapes.build(kind, world)
	if shape then
		return shape == "Packet" and SIDE or CORNER
	end
	return nil
end

-- Puts a picture of `kind` in `parent` and returns it. "Cash" works too.
function Icons.show(kind, parent, props)
	local frame
	if kind == "Cash" then
		frame = UIKit.make("ImageLabel", { BackgroundTransparency = 1, Image = UIKit.ART.Cash, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromScale(1, 1) }, parent)
	else
		frame = UIKit.make("ViewportFrame", {
			BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(205, 205, 210), LightColor = Color3.fromRGB(255, 250, 240), LightDirection = V(-1, -1.2, -0.5),
		}, parent)
		local world = Instance.new("Model")
		local turn = build(kind, world)
		if turn then
			world.Parent = frame
			local middle, size = world:GetBoundingBox()
			local camera = Instance.new("Camera")
			camera.FieldOfView = 12
			-- how big it looks from there
			local wide, tall = 0, 0
			for x = -1, 1, 2 do
				for y = -1, 1, 2 do
					for z = -1, 1, 2 do
						local corner = turn:VectorToObjectSpace(middle:VectorToWorldSpace(V(x, y, z) * size / 2))
						wide, tall = math.max(wide, math.abs(corner.X)), math.max(tall, math.abs(corner.Y))
					end
				end
			end
			local function aim()
				local shape = frame.AbsoluteSize.X / math.max(frame.AbsoluteSize.Y, 1)
				local back = math.max(tall, wide / math.max(shape, 0.1)) / math.tan(R(6)) * 1.08 + size.Magnitude / 2
				camera.CFrame = CF(middle.Position) * turn * CF(0, 0, back)
			end
			aim()
			frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(aim)
			camera.Parent = frame
			frame.CurrentCamera = camera
		else
			UIKit.icon("box", frame, { Size = UDim2.fromScale(0.62, 0.62), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ImageColor3 = UIKit.GREY })
		end
	end
	for key, value in props or {} do
		frame[key] = value
	end
	return frame
end

return Icons
