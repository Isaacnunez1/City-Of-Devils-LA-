--[[
	Radio: car radios. Any running car whose model has the attribute Radio plays that station
	(Shared.Radio) out of its own speakers: loud and clear inside, muffled from the street, gone
	past Radio.Hear studs. Everybody hears the same second of the same song because the station
	runs on the server clock. Between songs the DJ talks: only the people inside the car hear
	the voice (AudioTextToSpeech), so a car rolling by is just music.
	The driver changes the station with R (pad: right on the d-pad; phone: the radio button
	next to the car buttons): off, then each station in turn. The server checks it's the driver
	(Remotes.Radio, in Server.Cars). The station's name shows for a moment over the dash.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Radio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Radio"))
local UIKit = require(script.Parent.UIKit)

local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Radio")
local me = Players.LocalPlayer

local live = {} -- [car model] = { spot, player, filter, emitter, voice, asset, said }
local cars = {} -- [car model] = true, every car this device has

local function clock()
	return workspace:GetServerTimeNow()
end

-- The car I'm sitting in, and whether I'm the one driving it.
local function mine()
	local character = me.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local part = humanoid and humanoid.Health > 0 and me:GetAttribute("InCar") and humanoid.SeatPart
	local model = part and part.Parent
	if model and cars[model] then
		return model, part.Name == "Seat1"
	end
	return nil, false
end

-- What the DJ says in break number n: news first if there is any, then the weather, the hour, talk.
local function line(station, n)
	local pick = Random.new(n * 31 + #station.Name)
	local news = {}
	for text in tostring(ReplicatedStorage:GetAttribute("RadioNews") or ""):gmatch("[^\n]+") do
		table.insert(news, text)
	end
	local hello = station.Hello[pick:NextInteger(1, #station.Hello)]
	local roll = pick:NextNumber()
	if #news > 0 and roll < 0.6 then
		return hello .. " " .. news[pick:NextInteger(1, #news)]
	end
	local weather = workspace:GetAttribute("Weather")
	if roll < 0.75 and (weather == "Rain" or weather == "Storm") then
		return hello .. " It's coming down out there. Slow down on the freeway, it's slick."
	end
	if roll < 0.85 then
		local hour = math.floor(game:GetService("Lighting").ClockTime)
		local shown = hour % 12 == 0 and 12 or hour % 12
		return hello .. (" It's %d o'clock in Los Diablos. %s"):format(shown, (hour >= 20 or hour < 5) and "Night people, this one's yours." or "Stay up, stay out of trouble.")
	end
	return hello .. " " .. station.Talk[pick:NextInteger(1, #station.Talk)]
end

local function build(model)
	local root = (model:FindFirstChild("Chassis") or model.PrimaryPart)
	if not root then
		return nil
	end
	local spot = Instance.new("Attachment")
	spot.Name = "Radio"
	spot.Position = Vector3.new(0, 1, 0)
	local player = Instance.new("AudioPlayer")
	player.Looping = false
	local voice = Instance.new("AudioTextToSpeech")
	voice.AutoLocalize = false
	local filter = Instance.new("AudioFilter")
	filter.FilterType = Enum.AudioFilterType.Lowpass12dB
	local emitter = Instance.new("AudioEmitter")
	emitter:SetDistanceAttenuation({ [0] = 1, [10] = 0.55, [35] = 0.18, [Radio.Hear] = 0 })
	for _, pair in { { player, filter }, { voice, filter }, { filter, emitter } } do
		local wire = Instance.new("Wire")
		wire.SourceInstance, wire.TargetInstance, wire.Parent = pair[1], pair[2], spot
	end
	player.Parent, voice.Parent, filter.Parent, emitter.Parent = spot, spot, spot, spot
	spot.Parent = root
	return { spot = spot, player = player, voice = voice, filter = filter, emitter = emitter }
end

local function drop(model)
	local r = live[model]
	if r then
		live[model] = nil
		r.spot:Destroy()
	end
end

-- Keeps one car's radio where the station is.
local function tune(model, inside)
	local station = Radio.Stations[model:GetAttribute("Radio") or 0]
	local root = (model:FindFirstChild("Chassis") or model.PrimaryPart)
	local camera = workspace.CurrentCamera
	if not station or not model:GetAttribute("Running") or not root or not camera
		or not inside and (root.Position - camera.CFrame.Position).Magnitude > Radio.Hear + 10 then
		drop(model)
		return
	end
	local r = live[model] or build(model)
	if not r then
		return
	end
	live[model] = r
	r.filter.Frequency = (inside or model:HasTag("Speaker")) and 9000 or 900 -- through the doors it's mostly bass
	r.player.Volume = inside and 0.55 or 0.8
	local what, part, into = Radio.at(table.find(Radio.Stations, station), clock())
	if what == "song" then
		local asset = "rbxassetid://" .. string.format("%d", part[1])
		if r.asset ~= asset then
			r.asset = asset
			r.player:Stop()
			r.player.Asset = asset
			r.player.TimePosition = into
			r.player:Play()
		elseif r.player.IsReady and math.abs(r.player.TimePosition - into) > 1.5 then
			r.player.TimePosition = into
			if not r.player.IsPlaying then
				r.player:Play()
			end
		end
		r.said = nil
	else
		if r.asset then
			r.asset = nil
			r.player:Stop()
		end
		-- the DJ: only inside, once a break, and not halfway through
		local key = station.Name .. part
		if inside and r.said ~= key and into < 3 then
			r.said = key
			r.voice:Pause()
			r.voice.VoiceId = station.Voice
			r.voice.Text = line(station, part):sub(1, 290)
			r.voice.Volume = 1.4
			r.voice.TimePosition = 0
			local voice = r.voice
			task.spawn(function() -- the voice has to be made before it can play
				local ok, status = pcall(voice.LoadAsync, voice)
				if ok and status == Enum.AssetFetchStatus.Success and voice.Parent then
					voice:Play()
				end
			end)
		elseif not inside and r.voice.IsPlaying then
			r.voice:Pause()
		end
	end
end

-- The station name over the dash for a moment.
local sign = UIKit.label("", UIKit.gui, {
	Size = UDim2.fromOffset(320, 22), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -122),
	TextXAlignment = Enum.TextXAlignment.Center, TextSize = 16, FontFace = UIKit.BOLD, TextTransparency = 1, Visible = true,
})
local signStroke = UIKit.make("UIStroke", { Thickness = 1, Transparency = 1, Color = Color3.new() }, sign)
local shown = 0
local function show(text)
	shown += 1
	local mark = shown
	sign.Text = text
	sign.TextTransparency, signStroke.Transparency = 0, 0.6
	task.delay(2.2, function()
		if shown == mark then
			TweenService:Create(sign, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
			TweenService:Create(signStroke, TweenInfo.new(0.6), { Transparency = 1 }):Play()
		end
	end)
end

local function turn()
	local model, driving = mine()
	if not model or not driving then
		return
	end
	local now = model:GetAttribute("Radio") or 0
	local after = (now + 1) % (#Radio.Stations + 1)
	remote:FireServer(after)
	local station = Radio.Stations[after]
	show(station and (station.Freq .. "  " .. station.Name) or "Radio off")
end

-- R, the d-pad, or the button on a phone. Bound in Drive's keys, so it only works in a car.
task.spawn(function()
	local context = ReplicatedStorage:WaitForChild("DriveKeys", 30)
	if context then
		local action = UIKit.make("InputAction", { Name = "Radio", Type = Enum.InputActionType.Bool }, context)
		for _, code in { Enum.KeyCode.R, Enum.KeyCode.DPadRight } do
			UIKit.make("InputBinding", { KeyCode = code }, action)
		end
		action.Pressed:Connect(turn)
	end
end)
local button = UIKit.button("Radio", UIKit.DARK, UIKit.gui, {
	Size = UDim2.fromOffset(60, 60), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -88, 1, -88), BackgroundTransparency = 0.35, Visible = false, TextSize = 13,
})
UIKit.round(button, 30)
button.Activated:Connect(turn)

local function add(model)
	if model:IsA("Model") then
		cars[model] = true
	end
end
for _, tag in { "Car", "Speaker" } do -- Speaker: a parked car at a street meet with its radio up (Server.Races)
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(model)
		cars[model] = nil
		drop(model)
	end)
	for _, model in CollectionService:GetTagged(tag) do
		add(model)
	end
end

task.spawn(function()
	while true do
		task.wait(0.5)
		local inCar, driving = mine()
		button.Visible = driving and UIKit.touch() and not me:GetAttribute("OnPhone") and not me:GetAttribute("OnScreen")
		for model in cars do
			if model.Parent then
				local ok, err = pcall(tune, model, model == inCar)
				if not ok then
					warn("Radio: " .. tostring(err))
					drop(model)
				end
			else
				cars[model] = nil
				drop(model)
			end
		end
	end
end)

return {}
