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

-- The light through a day. Everything between two of these is blended, so it never jumps.
-- The two looks to match are docs/art/flats-corner-golden-hour.png and flats-corner-night.png.
--   Inside, Outside = light in the shadows    Haze, Decay = the air, toward and away from the sun
--   Thick = how much haze    Glare = how far the sun's color spreads    Offset = how hazy near things get    Dense = how soon the haze starts
--   Sun = how strong    Warm = color added where the sun lands    Expose = the camera's exposure
--   Tint, Color, Contrast = the final grade    Cloud = the clouds' color (by CloudBy)    Open = fewer clouds
--   Bloom = glow around bright things
local DAY = {
	Inside = rgb(86, 82, 79), Outside = rgb(148, 143, 138), Haze = rgb(210, 160, 126), Decay = rgb(190, 130, 90), Thick = 2.5,
	Glare = 0, Offset = 0.6, Dense = 1, Sun = 2.3, Warm = rgb(0, 0, 0), Expose = 0.45, Tint = rgb(252, 242, 226), Color = -0.25, Contrast = 0.08,
	Cloud = rgb(156, 148, 138), CloudBy = 0, Open = 1, Bloom = 0.3,
}
local GOLDEN = {
	Inside = rgb(100, 76, 64), Outside = rgb(176, 126, 106), Haze = rgb(255, 206, 178), Decay = rgb(255, 176, 130), Thick = 2.1,
	Glare = 0.35, Offset = 0.3, Dense = 0.78, Sun = 4.8, Warm = rgb(110, 52, 10), Expose = 0.2, Tint = rgb(255, 232, 208), Color = 0.04, Contrast = 0.12,
	Cloud = rgb(245, 140, 134), CloudBy = 1, Open = 0.7, Bloom = 0.45,
}
local DUSK = { -- the sun is down, the sky still burns
	Inside = rgb(78, 62, 72), Outside = rgb(128, 96, 110), Haze = rgb(196, 98, 104), Decay = rgb(150, 70, 84), Thick = 2.3,
	Glare = 0.3, Offset = 0.5, Dense = 0.9, Sun = 2, Warm = rgb(60, 20, 20), Expose = 0.2, Tint = rgb(255, 236, 228), Color = 0.02, Contrast = 0.12,
	Cloud = rgb(190, 96, 116), CloudBy = 1, Open = 0.7, Bloom = 0.6,
}
local NIGHT = {
	Inside = rgb(72, 65, 80), Outside = rgb(96, 93, 130), Haze = rgb(26, 32, 62), Decay = rgb(20, 24, 48), Thick = 1.7,
	Glare = 0, Offset = 0.5, Dense = 1, Sun = 1.5, Warm = rgb(0, 0, 0), Expose = 0.85, Tint = rgb(250, 244, 244), Color = -0.06, Contrast = 0.08,
	Cloud = rgb(48, 52, 82), CloudBy = 0.85, Open = 0.8, Bloom = 0.8,
}
local KEYS = {
	{ 0, NIGHT }, { 5.3, NIGHT }, { 6.1, DUSK }, { 6.7, GOLDEN }, { 8, DAY }, { 15.6, DAY }, { 17, GOLDEN }, { 17.65, GOLDEN }, { 18.25, DUSK }, { 19.2, NIGHT }, { 24, NIGHT },
}

local NUMBERS = { "Cover", "Thick", "Fog", "Haze", "TintBy", "Sun", "Shade", "Color", "Gloom", "Rain", "Wind", "Litter" }
local now = table.clone(Skies[workspace:GetAttribute("Weather") or "Smog"] or Skies.Smog)
Sky.now = now

local air = Lighting:WaitForChild("Atmosphere", 10)
local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
local shine = Lighting.EnvironmentSpecularScale

local light = {} -- the hour's look, blended
local function hourLook(hour)
	local a, b = KEYS[1], KEYS[2]
	for i = 1, #KEYS - 1 do
		if hour >= KEYS[i][1] and hour <= KEYS[i + 1][1] then
			a, b = KEYS[i], KEYS[i + 1]
			break
		end
	end
	local t = (hour - a[1]) / (b[1] - a[1])
	t = t * t * (3 - 2 * t) -- ease in and out
	for name, from in a[2] do
		local to = b[2][name]
		light[name] = typeof(from) == "Color3" and from:Lerp(to, t) or from + (to - from) * t
	end
end

local function paint()
	local hour = Lighting.ClockTime
	hourLook(hour)
	local fair = 1 - math.min(now.Gloom * 1.6, 1) -- a grey sky has no golden hour
	Sky.night = math.clamp(hour < 12 and (7 - hour) / 1.5 or (hour - 18) / 1.5, 0, 1)
	local flash = Sky.flash * (1 - Sky.indoors * 0.7)
	-- at night low clouds throw the city's orange glow back down, so a storm is never pitch black
	local open = now.Shade + (1 + now.Gloom * 0.45 - now.Shade) * Sky.night
	local glow = Color3.new(1, 1, 1):Lerp(rgb(255, 214, 178), Sky.night * now.Gloom)
	local shade = open * (1 - Sky.indoors * 0.38)
	local function dim(c, by)
		return Color3.new(math.min(c.R * by + flash * 0.5, 1), math.min(c.G * by + flash * 0.53, 1), math.min(c.B * by + flash * 0.6, 1))
	end
	Lighting.Ambient = dim(light.Inside, shade)
	local sky = light.Outside
	Lighting.OutdoorAmbient = dim(Color3.new(sky.R * glow.R, sky.G * glow.G, sky.B * glow.B), open)
	Lighting.Brightness = light.Sun * now.Sun
	Lighting.ColorShift_Top = Color3.new():Lerp(light.Warm, fair)
	Lighting.ExposureCompensation = light.Expose
	Lighting.EnvironmentSpecularScale = shine + (0.8 - shine) * math.min((workspace:GetAttribute("Wet") or 0) * 2, 1) -- wet streets mirror the sky
	if air then
		local grey = now.Tint:Lerp(rgb(20, 24, 44), Sky.night * 0.8)
		air.Color = dim(light.Haze:Lerp(grey, now.TintBy), 1)
		air.Decay = light.Decay:Lerp(grey, now.TintBy)
		air.Haze = math.max(light.Thick + now.Haze, 0)
		air.Glare, air.Offset = light.Glare * fair, light.Offset
		air.Density = now.Fog * light.Dense
	end
	if clouds then
		clouds.Cover, clouds.Density = now.Cover * (1 + (light.Open - 1) * fair), now.Thick
		clouds.Color = dim(now.Cloud:Lerp(light.Cloud, light.CloudBy * math.max(fair, Sky.night)), 1)
	end
	if grade then
		grade.TintColor = light.Tint
		grade.Saturation, grade.Contrast = light.Color + now.Color, light.Contrast
	end
	if bloom then
		bloom.Intensity = light.Bloom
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
