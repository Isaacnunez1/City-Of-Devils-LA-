--[[
	Puddles: lamps and neon signs mirrored as long streaks on a wet street, like
	docs/art/flats-corner-night.png. Roblox doesn't mirror lights on the ground, so
	for the ones near you this lays a soft streak where the reflection would be.
	A small pool is reused: the number of lights in the city doesn't matter.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local MANY = 18 -- streaks at once
local FAR = 190
local STREAK = "rbxassetid://106330793121120" -- tools/art/glow.js, with "streak"

local anchor = Instance.new("Part") -- holds the attachments, far from sight
anchor.Name = "PuddleLights"
anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.Transparency = true, false, false, false, 1
anchor.Size = Vector3.one
anchor.Position = Vector3.new(0, 0, 0)
anchor.Parent = workspace

local pool = {}
for i = 1, MANY do
	local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.Parent, b.Parent = anchor, anchor
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera = true
	beam.Texture, beam.TextureMode, beam.TextureSpeed = STREAK, Enum.TextureMode.Stretch, 0
	beam.LightEmission, beam.LightInfluence = 1, 0
	beam.Segments = 1
	beam.Enabled = false
	beam.Parent = anchor
	pool[i] = { a = a, b = b, beam = beam, seen = 0 }
end

-- Is this lamp or sign on right now, and what color does it throw?
local function shining(part)
	for _, light in part:GetChildren() do
		if light:IsA("Light") and light.Enabled then
			return light.Color
		end
	end
	return nil
end

local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
rays.IgnoreWater = true

-- Where the reflection lands, or nothing if something's in the way.
local function land(part, eye)
	local from = part.Position
	local ground = math.min(eye.Y, from.Y) - 60
	local under = workspace:Raycast(Vector3.new(eye.X, eye.Y, eye.Z), Vector3.new(0, -60, 0), rays)
	ground = under and under.Position.Y or 0
	local up, down = from.Y - ground, eye.Y - ground
	if up < 1 or down < 0.5 then
		return nil
	end
	local flat = Vector3.new(from.X - eye.X, 0, from.Z - eye.Z)
	local spot = Vector3.new(eye.X, ground, eye.Z) + flat * (down / (up + down))
	local hit = workspace:Raycast(spot + Vector3.new(0, 5, 0), Vector3.new(0, -9, 0), rays)
	if not hit or hit.Normal.Y < 0.95 or not hit.Instance:GetAttribute("Wet") then
		return nil
	end
	local way = from - hit.Position
	local block = workspace:Raycast(hit.Position + Vector3.new(0, 0.3, 0), way * 0.94, rays)
	if block and block.Instance ~= part and not block.Instance:IsDescendantOf(part.Parent) then
		return nil
	end
	return hit.Position, flat.Magnitude
end

local near = {}
task.spawn(function()
	game:GetService("ContentProvider"):PreloadAsync({ pool[1].beam }) -- a streak without its picture is an ugly solid bar
	while true do
		local wet = workspace:GetAttribute("Wet") or 0
		near = {}
		if wet > 0.12 then
			local eye = workspace.CurrentCamera.CFrame
			local me = game:GetService("Players").LocalPlayer.Character
			rays.FilterDescendantsInstances = me and { me, anchor } or { anchor }
			for _, tag in { "StreetLamp", "GlowSign", "NightNeon" } do
				for _, part in CollectionService:GetTagged(tag) do
					if part:IsA("BasePart") then
						local way = part.Position - eye.Position
						local far = way.Magnitude
						if far < FAR and far > 4 and eye.LookVector:Dot(way) > 0 then
							local color = shining(part)
							if color then
								table.insert(near, { part = part, far = far, color = color, wide = math.clamp(math.max(part.Size.X, part.Size.Z) * 0.22, 2.2, 5) })
							end
						end
					end
				end
			end
			table.sort(near, function(x, y)
				return x.far < y.far
			end)
		end
		for i, slot in pool do
			slot.want = near[i]
		end
		task.wait(0.35)
	end
end)

local turn, idle = 0, true
RunService.RenderStepped:Connect(function(dt)
	if #near == 0 and idle then
		return
	end
	idle = true
	local wet = math.clamp(((workspace:GetAttribute("Wet") or 0) - 0.12) / 0.4, 0, 1)
	local eye = workspace.CurrentCamera.CFrame.Position
	turn += 1
	for i, slot in pool do
		local want = slot.want
		if (turn + i) % 3 == 0 then -- rays for a third of them each frame
			slot.spot, slot.len = nil, nil
			if want and want.part.Parent then
				slot.spot, slot.len = land(want.part, eye)
			end
			if want and slot.spot then
				slot.color, slot.wide, slot.part = want.color, want.wide, want.part
				slot.at = slot.spot
				local way = Vector3.new(slot.spot.X - eye.X, 0, slot.spot.Z - eye.Z)
				slot.way, slot.dist = way.Unit, way.Magnitude
			end
		end
		local to = slot.spot and 1 or 0
		slot.seen += (to - slot.seen) * (1 - math.exp(-dt * 9))
		if slot.seen > 0.02 and slot.at and slot.way.X == slot.way.X then
			idle = false
			local y = Vector3.new(0, 0.06 + i * 0.002, 0)
			slot.a.WorldPosition = slot.at + y - slot.way * math.clamp(slot.dist * 0.48, 2, 26)
			slot.b.WorldPosition = slot.at + y + slot.way * math.clamp(slot.dist * 0.75, 3, 34)
			slot.beam.Width0, slot.beam.Width1 = slot.wide * 0.85, slot.wide * 1.3
			slot.beam.Color = ColorSequence.new(slot.color)
			slot.beam.Transparency = NumberSequence.new(1 - slot.seen * wet * 0.75)
			slot.beam.Enabled = true
		elseif slot.beam.Enabled then
			slot.beam.Enabled = false
		end
	end
end)

return {}
