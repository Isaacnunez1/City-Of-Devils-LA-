--[[
	Sky: paints the air. It blends the time of day with the weather, so the light
	never jumps, and rooms are darker than the street. Everything that changes the
	light goes through here. The looks are in Shared.Skies.
	Other modules read Sky.now (the blended numbers) and Sky.night (0..1).
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Skies = require(ReplicatedStorage.Shared.Skies)
local Audio = require(script.Parent.Audio)

local rgb = Color3.fromRGB
local Sky = { night = 0, flash = 0, indoors = 0 }

local BLEND = 14 -- seconds to get most of the way to new weather

-- hour, Ambient, OutdoorAmbient, haze color, haze amount
local KEYS = {
	{ 0, rgb(74, 74, 90), rgb(102, 103, 126), rgb(30, 30, 38), 1.6 },
	{ 5.5, rgb(74, 74, 90), rgb(102, 103, 126), rgb(48, 46, 54), 1.8 },
	{ 7, rgb(82, 76, 73), rgb(140, 131, 124), rgb(206, 146, 108), 2.8 },
	{ 10, rgb(86, 83, 81), rgb(148, 144, 140), rgb(206, 160, 126), 2.4 },
	{ 15, rgb(84, 80, 77), rgb(146, 141, 135), rgb(214, 158, 120), 2.6 },
	{ 18, rgb(76, 66, 62), rgb(128, 111, 103), rgb(206, 126, 80), 3 },
	{ 19.5, rgb(64, 60, 73), rgb(94, 88, 108), rgb(66, 54, 62), 2.2 },
	{ 24, rgb(74, 74, 90), rgb(102, 103, 126), rgb(30, 30, 38), 1.6 },
}

local NUMBERS = { "Cover", "Thick", "Fog", "Haze", "TintBy", "Sun", "Shade", "Color", "Gloom", "Rain", "Wind", "Litter" }
local now = table.clone(Skies[workspace:GetAttribute("Weather") or "Smog"] or Skies.Smog)
Sky.now = now

local air = Lighting:WaitForChild("Atmosphere", 10)
local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
local shine = Lighting.EnvironmentSpecularScale
local sunlight, color = Lighting.Brightness, grade and grade.Saturation or 0

local function paint()
	local hour = Lighting.ClockTime
	local a, b = KEYS[1], KEYS[2]
	for i = 1, #KEYS - 1 do
		if hour >= KEYS[i][1] and hour <= KEYS[i + 1][1] then
			a, b = KEYS[i], KEYS[i + 1]
			break
		end
	end
	local t = (hour - a[1]) / (b[1] - a[1])
	Sky.night = math.clamp(hour < 12 and (7 - hour) / 1.5 or (hour - 18) / 1.5, 0, 1)
	local flash = Sky.flash * (1 - Sky.indoors * 0.7)
	-- at night low clouds throw the city's orange glow back down, so a storm is never pitch black
	local open = now.Shade + (1 + now.Gloom * 0.45 - now.Shade) * Sky.night
	local glow = Color3.new(1, 1, 1):Lerp(rgb(255, 214, 178), Sky.night * now.Gloom)
	local shade = open * (1 - Sky.indoors * 0.38)
	local function dim(c, by)
		return Color3.new(math.min(c.R * by + flash * 0.5, 1), math.min(c.G * by + flash * 0.53, 1), math.min(c.B * by + flash * 0.6, 1))
	end
	Lighting.Ambient = dim(a[2]:Lerp(b[2], t), shade)
	local sky = a[3]:Lerp(b[3], t)
	Lighting.OutdoorAmbient = dim(Color3.new(sky.R * glow.R, sky.G * glow.G, sky.B * glow.B), open)
	Lighting.Brightness = sunlight * now.Sun
	Lighting.EnvironmentSpecularScale = shine + (0.8 - shine) * math.min((workspace:GetAttribute("Wet") or 0) * 2, 1) -- wet streets mirror the sky
	if air then
		air.Color = dim(a[4]:Lerp(b[4], t):Lerp(now.Tint:Lerp(Color3.new(), Sky.night * 0.76), now.TintBy), 1)
		air.Decay = rgb(190, 130, 90):Lerp(now.Tint, now.TintBy):Lerp(Color3.new(), Sky.night * 0.6)
		air.Haze = math.max(a[5] + (b[5] - a[5]) * t + now.Haze, 0)
		air.Density = now.Fog
	end
	if clouds then
		clouds.Cover, clouds.Density = now.Cover, now.Thick
		clouds.Color = dim(now.Cloud, 1)
	end
	if grade then
		grade.Saturation = color + now.Color
	end
end

local since, flickers = 0, {}
RunService.Heartbeat:Connect(function(dt)
	since += dt
	local lit = #flickers > 0
	if lit then -- lightning: a few quick pulses
		Sky.flash = 0
		for i = #flickers, 1, -1 do
			local f = flickers[i]
			local age = os.clock() - f[1]
			if age > 0.6 then
				table.remove(flickers, i)
			elseif age > 0 then
				Sky.flash = math.max(Sky.flash, f[2] * math.exp(-age * 9))
			end
		end
	end
	if since < 0.1 and not lit then
		return
	end
	local ease = 1 - math.exp(-since / BLEND)
	local want = Skies[workspace:GetAttribute("Weather")] or Skies.Smog
	for _, name in NUMBERS do
		now[name] += (want[name] - now[name]) * ease
	end
	now.Cloud, now.Tint = now.Cloud:Lerp(want.Cloud, ease), now.Tint:Lerp(want.Tint, ease)
	Sky.indoors += (Audio.room() - Sky.indoors) * (1 - math.exp(-since * 2.5)) -- your eyes take a moment
	since = 0
	paint()
end)

workspace:GetAttributeChangedSignal("Bolt"):Connect(function()
	local close = workspace:GetAttribute("Bolt") or 0.5
	local t = os.clock()
	table.insert(flickers, { t, close })
	table.insert(flickers, { t + 0.09 + math.random() * 0.06, close * 0.6 })
	table.insert(flickers, { t + 0.25 + math.random() * 0.15, close * 0.9 })
end)

return Sky
