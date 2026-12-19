--[[
	Beacon: a faint light in the sky over where you're headed, only for you: the place you
	pinned in Maps, or else the job you said yes to, whoever you asked where they are, and the steps of your first day (owner, Dec 19:
	"no real instruction"). Never over something somebody only offered you. It's a thin column of haze-colored light,
	brighter up high and fading into the street, so you can find it over the roofs
	without anything drawn on your screen. Up close it fades away.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Guide = require(script.Parent.Guide)

local player = Players.LocalPlayer
local PINNED = "Pinned"
local TALL = 420 -- how high the light goes
local NEAR, FAR = 16, 50 -- gone inside NEAR, full past FAR

local holder = Instance.new("Part")
holder.Name = "PinBeacon"
holder.Anchored, holder.CanCollide, holder.CanQuery, holder.CanTouch = true, false, false, false
holder.Transparency = 1
holder.Size = Vector3.one
local foot = Instance.new("Attachment")
foot.Parent = holder
local top = Instance.new("Attachment")
top.Position = Vector3.new(0, TALL, 0)
top.Parent = holder

local function beam(width, see)
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = foot, top
	b.FaceCamera = true
	b.Width0, b.Width1 = width, width * 1.6
	b.LightEmission, b.LightInfluence = 0.35, 0 -- (pure light can't be seen against a bright sky)
	b.Color = ColorSequence.new(Color3.fromRGB(255, 176, 72), Color3.fromRGB(255, 204, 120))
	b.Segments = 16 -- (with 1 it only looks at both ends, where it is see-through)
	b.Parent = holder
	return b, see
end
-- a thin bright core and a wide soft glow around it
local core, coreSee = beam(1.8, { 1, 0.12, 0.25, 0.8 })
local glow, glowSee = beam(8, { 1, 0.7, 0.78, 0.95 })

local function fade(b, see, amount) -- amount 0 = full, 1 = gone
	local function t(v)
		return 1 - (1 - v) * (1 - amount)
	end
	b.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, t(see[1])), -- the street: nothing
		NumberSequenceKeypoint.new(0.08, t(see[2])),
		NumberSequenceKeypoint.new(0.7, t(see[3])),
		NumberSequenceKeypoint.new(1, t(see[4])), -- melts into the sky
	})
end

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Exclude
local footY, footAt -- where the ground is under it, once that part of the city is loaded

RunService.Heartbeat:Connect(function()
	local pin = Guide.waypoints[PINNED] or Guide.headed()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not pin or not root then
		holder.Parent = nil
		return
	end
	local at = pin.position
	if footAt ~= at then
		footAt, footY = at, nil
	end
	if not footY then
		ground.FilterDescendantsInstances = { player.Character }
		local hit = workspace:Raycast(Vector3.new(at.X, 400, at.Z), Vector3.new(0, -800, 0), ground)
		footY = hit and hit.Position.Y or nil
	end
	holder.CFrame = CFrame.new(at.X, footY or at.Y, at.Z)
	holder.Parent = workspace.CurrentCamera
	local away = (Vector2.new(root.Position.X, root.Position.Z) - Vector2.new(at.X, at.Z)).Magnitude
	local gone = 1 - math.clamp((away - NEAR) / (FAR - NEAR), 0, 1)
	gone = math.max(gone, player:GetAttribute("Inside") and 0.6 or 0)
	local wide = math.max(1, away / 160) -- far away it would shrink to a hair: it keeps about the same size on screen
	core.Width0, core.Width1 = 1.8 * wide, 2.6 * wide
	glow.Width0, glow.Width1 = 8 * wide, 12 * wide
	fade(core, coreSee, gone)
	fade(glow, glowSee, gone)
end)

return {}
