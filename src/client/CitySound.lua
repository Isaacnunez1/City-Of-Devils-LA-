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
local DOGS = { 8678449977, 9120051478, 9120051636 }

local speakers = Instance.new("AudioDeviceOutput")
speakers.Name = "CitySpeakers"
speakers.Parent = SoundService

local function play(id, looping)
	local sound = Instance.new("AudioPlayer")
	sound.Asset = "rbxassetid://" .. string.format("%d", id)
	sound.Looping = looping
	sound.Volume = 0
	local wire = Instance.new("Wire")
	wire.SourceInstance = sound
	wire.TargetInstance = speakers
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
	local indoors = Players.LocalPlayer:GetAttribute("Inside") and 0.3 or 1
	volume(freeway, (night and 0.16 or 0.26) * indoors, seconds)
	volume(street, (night and 0.1 or 0.2) * indoors, seconds)
	volume(crickets, night and 0.16 * indoors or 0, seconds)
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
