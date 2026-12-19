--[[
	CitySound: what the city sounds like. The freeway never stops, crickets come
	out at night, and now and then there's a siren or a dog a few blocks over.
	It only plays on your own device.
]]

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local FREEWAY = 9112784949
local STREET = 9112758500
local CRICKETS = 9112764023
local SIRENS = { 9112871933, 9112871822 }
local RAIN = 9112855479
local ROOF = 9118033647
local WIND = 81404060588532
local VOICES, ROWDY = 9112842418, 9113273896 -- a room full of people talking; a room full of people yelling
local THUNDER = { 9120018411, 9120018695, 9120018861, 9120018692 } -- long rolling recordings: we use a piece of one
local DOGS = { 8678449977, 9120051478, 9120051636 }

local Audio = require(script.Parent.Audio)
local Sky = require(script.Parent.Sky)

local speakers = Instance.new("AudioDeviceOutput")
speakers.Name = "CitySpeakers"
speakers.Parent = SoundService

local function play(id, looping, filter)
	local sound = Instance.new("AudioPlayer")
	sound.Asset = "rbxassetid://" .. string.format("%d", id)
	sound.Looping = looping
	sound.Volume = 0
	local wire = Instance.new("Wire")
	wire.SourceInstance = sound
	wire.TargetInstance = filter or speakers
	wire.Parent = sound
	sound.Parent = speakers
	sound:Play()
	return sound
end

local function volume(sound, level, seconds)
	TweenService:Create(sound, TweenInfo.new(seconds), { Volume = level }):Play()
end

local freeway, street, crickets = play(FREEWAY, true), play(STREET, true), play(CRICKETS, true)

local function isNight()
	return Lighting.ClockTime >= 18.8 or Lighting.ClockTime < 6
end

-- indoors it all comes through the walls
local function mix(seconds)
	local night = isNight()
	local indoors = workspace.CurrentCamera.CFrame.Position.Z > 2000 and 0.05 -- County's a long way from the freeway
		or Players.LocalPlayer:GetAttribute("Inside") and 0.3 or 1
	volume(freeway, (night and 0.16 or 0.26) * indoors, seconds)
	volume(street, (night and 0.1 or 0.2) * indoors, seconds)
	volume(crickets, night and Sky.now.Rain < 0.1 and 0.16 * indoors or 0, seconds)
end

task.spawn(function()
	while true do
		mix(5)
		task.wait(6)
	end
end)
Players.LocalPlayer:GetAttributeChangedSignal("Inside"):Connect(function()
	mix(0.3)
end)

-- County: forty people talking at once under a concrete roof. How loud goes by the hour, and where you are.
do
	local HOURS = { Dayroom = 1, Yard = 0.75, Chow = 1.1, Showers = 0.6, Count = 0.22, Lockdown = 0.07 }
	local hollow = Instance.new("AudioReverb")
	hollow.DecayTime, hollow.WetLevel, hollow.DryLevel = 2.4, -6, -4
	hollow.Parent = speakers
	local far = Instance.new("AudioFilter")
	far.FilterType, far.Frequency = Enum.AudioFilterType.Lowpass12dB, 1500
	far.Parent = speakers
	for _, w in { { far, hollow }, { hollow, speakers } } do
		local wire = Instance.new("Wire")
		wire.SourceInstance, wire.TargetInstance, wire.Parent = w[1], w[2], w[1]
	end
	local voices, rowdy
	task.spawn(function()
		while true do
			local at = workspace.CurrentCamera.CFrame.Position
			local inside = at.Z > 2880 and at.Z < 3160 and math.abs(at.X) < 130
			if inside and not voices then
				voices, rowdy = play(VOICES, true, far), play(ROWDY, true, far)
				rowdy.TimePosition = math.random(0, 50)
			end
			if voices then
				local level = inside and (HOURS[workspace:GetAttribute("JailPhase") or ""] or 0.1) or 0
				local room = math.abs(at.X) < 50 and at.Z > 2918 and (at.Z < 3031 and 1 or 0.45) or 0.5 -- the block and the hall, the yard, any other room
				volume(voices, 0.55 * level * room, 1.4)
				volume(rowdy, 0.2 * level ^ 2 * room, 1.4)
				if not inside and voices.Volume < 0.01 then
					voices:Destroy()
					rowdy:Destroy()
					voices, rowdy = nil, nil
				end
			end
			task.wait(1)
		end
	end)
end

-- Weather. Walls keep the hiss out and leave the low end.
local muffle = Instance.new("AudioFilter")
muffle.FilterType = Enum.AudioFilterType.Lowpass12dB
local out = Instance.new("Wire")
out.SourceInstance, out.TargetInstance, out.Parent = muffle, speakers, muffle
muffle.Parent = speakers
local rain, roof, wind = play(RAIN, true, muffle), play(ROOF, true), play(WIND, true, muffle)
task.spawn(function()
	while true do
		local under = Players.LocalPlayer:GetAttribute("Inside") and 1 or Audio.room()
		local now = Sky.now
		muffle.Frequency = 15000 - 14000 * under ^ 0.5
		volume(rain, now.Rain ^ 0.7 * 0.5 * (1 - under * 0.55), 0.5)
		volume(roof, now.Rain * 0.4 * under, 0.5)
		volume(wind, math.max(workspace.GlobalWind.Magnitude / 24 - 0.2, 0) * 0.4 * (1 - under * 0.6), 0.5)
		task.wait(0.5)
	end
end)
workspace:GetAttributeChangedSignal("Bolt"):Connect(function()
	local close = workspace:GetAttribute("Bolt") or 0.5
	task.wait((1 - close) * 5 + 0.4) -- light gets here first
	local under = Audio.room()
	if close > 0.7 then
		Audio.play("ThunderCrack", workspace.CurrentCamera.CFrame.Position + Vector3.new(30, 60, 0), { Vol = close * (1 - under * 0.5), Cut = 5000 - 4000 * under })
	end
	local roll = play(THUNDER[math.random(#THUNDER)], false, muffle)
	roll.TimePosition = math.random(5, 60)
	volume(roll, 0.25 + close * 0.5, 0.4)
	task.wait(5 + close * 3)
	volume(roll, 0, 5)
	Debris:AddItem(roll, 6)
end)

-- something happening a few blocks away
task.spawn(function()
	local rng = Random.new()
	while true do
		task.wait(rng:NextNumber(30, 80))
		if rng:NextNumber() < (isNight() and 0.45 or 0.6) then
			local siren = play(SIRENS[rng:NextInteger(1, #SIRENS)], false)
			volume(siren, rng:NextNumber(0.05, 0.13), 6)
			task.wait(rng:NextNumber(12, 20))
			volume(siren, 0, 7)
			Debris:AddItem(siren, 8)
		else
			local dog = play(DOGS[rng:NextInteger(1, #DOGS)], false)
			dog.Volume = rng:NextNumber(0.08, 0.2)
			Debris:AddItem(dog, 12)
		end
	end
end)

return {}
