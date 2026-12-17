--[[
	CityLights: turns street lamps, lit windows and neon signs on at night
	and in bad weather. It only runs on your own screen, so it costs
	the server nothing. Parts are found by their tags (set by the city builder).
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Hoods = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Hoods"))
local Sky = require(script.Parent.Sky)

local LAMP = Color3.fromRGB(236, 168, 72) -- old sodium bulbs, gone a sick yellow
local LAMP_LIGHT = Color3.fromRGB(255, 184, 92)
local WINDOWS = { Color3.fromRGB(255, 205, 130), Color3.fromRGB(255, 226, 180), Color3.fromRGB(190, 215, 255) }

local saved = {} -- how each part looks in daytime
local night = nil
local out = nil -- the block with no power right now

local function setPart(part, on)
	if not part:IsA("BasePart") then
		return
	end
	saved[part] = saved[part] or { part.Material, part.Color }
	if on then
		part.Material = Enum.Material.Neon
		if CollectionService:HasTag(part, "StreetLamp") then
			part.Color = LAMP
		elseif CollectionService:HasTag(part, "NightWindow") then
			part.Color = WINDOWS[math.random(#WINDOWS)]:Lerp(Color3.new(), 0.74)
		end
	else
		part.Material, part.Color = saved[part][1], saved[part][2]
	end
	for _, light in part:GetChildren() do
		if light:IsA("Light") then
			light.Enabled = on
			if CollectionService:HasTag(part, "StreetLamp") then
				light.Color = LAMP_LIGHT
			end
		elseif light:IsA("Beam") then
			light.Enabled = on
		end
	end
	if on and CollectionService:HasTag(part, "StreetLamp") and not part:FindFirstChild("Smog") then
		-- the dirty air under the lamp
		local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
		top.Parent, bottom.Parent = part, part
		top.WorldPosition = part.Position
		bottom.WorldPosition = part.Position - Vector3.new(0, 17, 0)
		local smog = Instance.new("Beam")
		smog.Name = "Smog"
		smog.Attachment0, smog.Attachment1 = top, bottom
		smog.FaceCamera = true
		smog.Width0, smog.Width1 = 1.5, 17
		smog.Segments = 8
		smog.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smog.TextureMode = Enum.TextureMode.Stretch
		smog.TextureSpeed = 0
		smog.Color = ColorSequence.new(LAMP_LIGHT)
		smog.LightEmission, smog.LightInfluence = 0.8, 0
		smog.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.72), NumberSequenceKeypoint.new(0.35, 0.86), NumberSequenceKeypoint.new(1, 1),
		})
		smog.Parent = part
	end
end

local function powered(part)
	return not out or not part:IsA("BasePart") or Hoods.at(part.Position) ~= out
end

local TAGS = { "StreetLamp", "NightWindow", "NightNeon" }

for _, tag in TAGS do
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(part)
		setPart(part, night == true and powered(part))
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(part)
		if saved[part] then -- put it back, in case the same part streams in again
			part.Material, part.Color = saved[part][1], saved[part][2]
			saved[part] = nil
		end
	end)
end

task.spawn(function()
	while true do
		local hour = Lighting.ClockTime
		local dark = Sky.now.Gloom > (night and 0.45 or 0.65) -- they come on in a storm too
		local isNight = hour >= 18.3 or hour < 6.2 or dark
		if isNight ~= night then
			night = isNight
			local count = 0
			for _, tag in TAGS do
				for _, part in CollectionService:GetTagged(tag) do
					setPart(part, night and powered(part))
					count += 1
					if count % 60 == 0 then
						task.wait() -- they flicker on in waves, and no lag spike
					end
				end
			end
		end
		task.wait(0.5)
	end
end)

-- The power goes out on a whole block: lamps, windows, signs, and the lights inside the shops.
local dead = {} -- [light or bright part] = what it was like
local function kill(thing)
	local parent = thing.Parent
	local at = thing:IsA("Light") and thing.Enabled and (parent:IsA("Attachment") and parent.WorldPosition or parent:IsA("BasePart") and parent.Position)
		or thing:IsA("SurfaceGui") and thing.LightInfluence < 1 and parent:IsA("BasePart") and parent.Position
		or thing:IsA("BasePart") and thing.Material == Enum.Material.Neon and thing.Position
	if not at or dead[thing] or Hoods.at(at) ~= out then
		return
	end
	if thing:IsA("Light") then
		dead[thing] = true
		thing.Enabled = false
	elseif thing:IsA("SurfaceGui") then
		dead[thing] = thing.LightInfluence
		thing.LightInfluence = 1
	else
		dead[thing] = { thing.Material, thing.Color }
		thing.Material, thing.Color = Enum.Material.SmoothPlastic, thing.Color:Lerp(Color3.new(), 0.75)
	end
end
local roots = { workspace:WaitForChild("Shops"), workspace:WaitForChild("City") }
for _, root in roots do
	root.DescendantAdded:Connect(function(thing) -- loaded in while the power's out
		if out then
			task.defer(function()
				if out and thing.Parent then
					kill(thing)
				end
			end)
		end
	end)
end
workspace:GetAttributeChangedSignal("Blackout"):Connect(function()
	local before = out
	out = workspace:GetAttribute("Blackout")
	for thing, was in dead do
		if thing:IsA("Light") then
			thing.Enabled = true
		elseif thing:IsA("SurfaceGui") then
			thing.LightInfluence = was
		else
			thing.Material, thing.Color = was[1], was[2]
		end
	end
	table.clear(dead)
	for _, tag in TAGS do
		for _, part in CollectionService:GetTagged(tag) do
			if part:IsA("BasePart") and (Hoods.at(part.Position) == out or Hoods.at(part.Position) == before) then
				setPart(part, night == true and powered(part))
			end
		end
	end
	if not out then
		return
	end
	for _, root in roots do
		for _, thing in root:GetDescendants() do
			kill(thing)
		end
	end
end)

return {}
