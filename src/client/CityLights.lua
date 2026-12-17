--[[
	CityLights: turns street lamps, lit windows and neon signs on at night and
	tints the sky through the day. It only runs on your own screen, so it costs
	the server nothing. Parts are found by their tags (set by the city builder).
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local LAMP = Color3.fromRGB(255, 214, 150)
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
			part.Color = WINDOWS[math.random(#WINDOWS)]:Lerp(Color3.new(), 0.55)
		end
	else
		part.Material, part.Color = saved[part][1], saved[part][2]
	end
	for _, light in part:GetChildren() do
		if light:IsA("Light") then
			light.Enabled = on
		end
	end
end

local TAGS = { "StreetLamp", "NightWindow", "NightNeon" }

-- hour, Ambient, OutdoorAmbient, haze color, haze amount
local KEYS = {
	{ 0, Color3.fromRGB(78, 78, 104), Color3.fromRGB(112, 114, 156), Color3.fromRGB(40, 42, 66), 1.2 },
	{ 5.5, Color3.fromRGB(78, 78, 104), Color3.fromRGB(112, 114, 156), Color3.fromRGB(60, 56, 82), 1.4 },
	{ 7, Color3.fromRGB(84, 74, 72), Color3.fromRGB(150, 132, 122), Color3.fromRGB(246, 196, 150), 2.3 },
	{ 10, Color3.fromRGB(80, 76, 74), Color3.fromRGB(150, 144, 140), Color3.fromRGB(222, 212, 198), 1.6 },
	{ 15, Color3.fromRGB(78, 72, 70), Color3.fromRGB(150, 140, 134), Color3.fromRGB(232, 206, 178), 2 },
	{ 18, Color3.fromRGB(76, 60, 60), Color3.fromRGB(136, 108, 104), Color3.fromRGB(250, 160, 104), 2.6 },
	{ 19.5, Color3.fromRGB(78, 72, 96), Color3.fromRGB(116, 106, 146), Color3.fromRGB(104, 72, 104), 1.8 },
	{ 24, Color3.fromRGB(78, 78, 104), Color3.fromRGB(112, 114, 156), Color3.fromRGB(40, 42, 66), 1.2 },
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
