--[[
	CityLights: turns street lamps, lit windows and neon signs on at night and
	tints the sky through the day. It only runs on your own screen, so it costs
	the server nothing. Parts are found by their tags (set by the city builder).
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local LAMP = Color3.fromRGB(236, 168, 72) -- old sodium bulbs, gone a sick yellow
local LAMP_LIGHT = Color3.fromRGB(255, 184, 92)
local WINDOWS = { Color3.fromRGB(255, 205, 130), Color3.fromRGB(255, 226, 180), Color3.fromRGB(190, 215, 255) }

local saved = {} -- how each part looks in daytime
local night = nil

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

local TAGS = { "StreetLamp", "NightWindow", "NightNeon" }

-- hour, Ambient, OutdoorAmbient, haze color, haze amount
local KEYS = {
	{ 0, Color3.fromRGB(74, 74, 90), Color3.fromRGB(102, 103, 126), Color3.fromRGB(30, 30, 38), 1.6 },
	{ 5.5, Color3.fromRGB(74, 74, 90), Color3.fromRGB(102, 103, 126), Color3.fromRGB(48, 46, 54), 1.8 },
	{ 7, Color3.fromRGB(82, 76, 73), Color3.fromRGB(140, 131, 124), Color3.fromRGB(206, 146, 108), 2.8 },
	{ 10, Color3.fromRGB(86, 83, 81), Color3.fromRGB(148, 144, 140), Color3.fromRGB(206, 160, 126), 2.4 },
	{ 15, Color3.fromRGB(84, 80, 77), Color3.fromRGB(146, 141, 135), Color3.fromRGB(214, 158, 120), 2.6 },
	{ 18, Color3.fromRGB(76, 66, 62), Color3.fromRGB(128, 111, 103), Color3.fromRGB(206, 126, 80), 3 },
	{ 19.5, Color3.fromRGB(64, 60, 73), Color3.fromRGB(94, 88, 108), Color3.fromRGB(66, 54, 62), 2.2 },
	{ 24, Color3.fromRGB(74, 74, 90), Color3.fromRGB(102, 103, 126), Color3.fromRGB(30, 30, 38), 1.6 },
}

local function tint(hour)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	for i = 1, #KEYS - 1 do
		local a, b = KEYS[i], KEYS[i + 1]
		if hour >= a[1] and hour <= b[1] then
			local t = (hour - a[1]) / (b[1] - a[1])
			Lighting.Ambient = a[2]:Lerp(b[2], t)
			Lighting.OutdoorAmbient = a[3]:Lerp(b[3], t)
			if atmosphere then
				atmosphere.Color = a[4]:Lerp(b[4], t)
				atmosphere.Haze = a[5] + (b[5] - a[5]) * t
			end
			return
		end
	end
end

for _, tag in TAGS do
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(part)
		setPart(part, night == true)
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
		tint(hour)
		local isNight = hour >= 18.3 or hour < 6.2
		if isNight ~= night then
			night = isNight
			local count = 0
			for _, tag in TAGS do
				for _, part in CollectionService:GetTagged(tag) do
					setPart(part, night)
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

return {}
