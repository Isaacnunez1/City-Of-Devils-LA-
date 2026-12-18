--[[
	Audio: plays every sound in the world. It knows how far away a shot is (sound
	takes time to get to you, and only the low end arrives), whether you're in a
	room or out on the street, and whether there's a wall in the way. The
	recordings are in Shared.Sounds.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Settings = require(script.Parent.Settings)

local Audio = {}

local VOICES = 56 -- how many sounds at once; after that the oldest one stops
local SPEED_OF_SOUND = 1225 -- studs a second

local rng = Random.new()
local anchor = Instance.new("Part")
anchor.Name = "Voices"
anchor.Anchored, anchor.Transparency, anchor.Size = true, 1, Vector3.one * 0.05
anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
anchor.CFrame = CFrame.identity
anchor.Parent = workspace

local voices, turn = {}, 0
local function build(index)
	local spot = Instance.new("Attachment")
	local player, filter, emitter = Instance.new("AudioPlayer"), Instance.new("AudioFilter"), Instance.new("AudioEmitter")
	filter.FilterType = Enum.AudioFilterType.Lowpass24dB
	local first, second = Instance.new("Wire"), Instance.new("Wire")
	first.SourceInstance, first.TargetInstance = player, filter
	second.SourceInstance, second.TargetInstance = filter, emitter
	first.Parent, second.Parent, player.Parent, filter.Parent, emitter.Parent = spot, spot, spot, spot, spot
	spot.Parent = anchor
	voices[index] = { spot = spot, player = player, filter = filter, emitter = emitter, reach = 0, asset = "" }
	return voices[index]
end

local function ear()
	return workspace.CurrentCamera.CFrame.Position
end

-- Do we have a wall between us? Only big things count.
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local function blocked(from, to)
	local character = game.Players.LocalPlayer.Character
	params.FilterDescendantsInstances = { character, workspace.CurrentCamera }
	local hit = workspace:Raycast(from, to - from, params)
	return hit ~= nil and (hit.Position - to).Magnitude > 3 and hit.Instance.Size.Magnitude > 6
end

-- 0 = out in the open, 1 = in a small room. Checked at most four times a second.
local roomAt, room = 0, 0
function Audio.room()
	local now = os.clock()
	if now - roomAt > 0.25 then
		roomAt = now
		params.FilterDescendantsInstances = { game.Players.LocalPlayer.Character, workspace.CurrentCamera }
		local at = ear()
		local closed = workspace:Raycast(at, Vector3.yAxis * 30, params) and 2 or 0
		for _, way in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
			closed += workspace:Raycast(at, way * 28, params) and 1 or 0
		end
		room = math.clamp((closed - 2) / 4, 0, 1)
	end
	return room
end

-- at = a place, or something to stick to. options: Vol, Speed, Cut (all multiply or limit), Delay
function Audio.play(name, at, options)
	local sound = Sounds[name]
	if not sound then
		return
	end
	options = options or {}
	if not at then -- whatever it was stuck to is gone (a body that just died)
		return
	end
	local position = typeof(at) == "Vector3" and at or at.Position
	local far = (position - ear()).Magnitude
	local volume = sound.Vol * (options.Vol or 1) * Settings.get("Volume")
	if far > sound.Reach or volume < 0.01 then
		return
	end
	if options.Delay and options.Delay > 0.01 then
		task.delay(options.Delay, Audio.play, name, position, { Vol = options.Vol, Speed = options.Speed, Cut = options.Cut })
		return
	end
	turn = turn % VOICES + 1
	local voice = voices[turn]
	if not voice or not voice.spot.Parent then -- what it was stuck to is gone
		voice = build(turn)
	end
	local player = voice.player
	player:Stop()
	if typeof(at) == "Vector3" then
		voice.spot.Parent = anchor
		voice.spot.Position = at
	else
		voice.spot.Parent = at
		voice.spot.Position = Vector3.zero
	end
	if voice.reach ~= sound.Reach then
		voice.reach = sound.Reach
		local r = sound.Reach
		voice.emitter:SetDistanceAttenuation({ [0] = 1, [r * 0.08] = 0.8, [r * 0.35] = 0.28, [r] = 0 })
	end
	local asset = "rbxassetid://" .. string.format("%d", sound.Ids[rng:NextInteger(1, #sound.Ids)])
	if voice.asset ~= asset then
		voice.asset = asset
		player.Asset = asset
	end
	local speed = sound.Speed or { 0.96, 1.04 }
	player.PlaybackSpeed = rng:NextNumber(speed[1], speed[2]) * (options.Speed or 1)
	player.PlaybackRegion = sound.Region and NumberRange.new(sound.Region[1], sound.Region[2]) or NumberRange.new(0, 60000)
	player.TimePosition = sound.Region and sound.Region[1] or 0
	player.Volume = math.min(volume, 3)
	voice.filter.Frequency = math.clamp(math.min(sound.Cut or 20000, options.Cut or 20000), 60, 20000)
	player:Play()
end

-- A whole gunshot: the crack, the punch, the street or the room answering, and what
-- it sounds like from blocks away. at = the gun, or where it was.
function Audio.shot(weapon, at, mine)
	local position = typeof(at) == "Vector3" and at or at.Position
	local far = mine and 0 or (position - ear()).Magnitude
	local near = 1 - math.clamp((far - 70) / 170, 0, 1)
	local delay = far / SPEED_OF_SOUND
	local wall = not mine and blocked(position, ear())
	local cut = 20000 / (1 + (far / 90) ^ 1.6)
	if wall and not Settings.level().Echo then -- newer devices work this out by themselves
		cut = math.min(cut, 1500)
	end
	local inside = Audio.room()
	for _, name in weapon.Sounds.Shot do
		Audio.play(name, far > 60 and position or at, { Vol = (0.25 + near * 0.75) * (wall and 0.75 or 1), Cut = cut, Delay = delay })
	end
	if far > 60 then
		Audio.play(weapon.Sounds.Far, position, { Vol = 1 - near * 0.8, Delay = delay, Cut = wall and 1200 or 20000 })
	end
	if weapon.Sounds.Quiet then
		return
	end
	if mine or far < 40 then
		Audio.play("TailRoom", position, { Vol = inside })
	end
	Audio.play("TailStreet", position, { Vol = (1 - inside * 0.8) * (0.4 + near * 0.4), Delay = delay + 0.02, Cut = cut })
end

-- A bullet going past your head: how close it came (math.huge = nowhere near).
local function miss(from, to)
	local character = game.Players.LocalPlayer.Character
	local own = character and character:FindFirstChild("Head") -- your head, not the camera behind it
	local head, way = own and own.Position or ear(), to - from
	if way.Magnitude < 1 then
		return math.huge
	end
	local along = math.clamp((head - from):Dot(way.Unit), 0, way.Magnitude)
	if along < 6 then -- you're the one holding it, or right next to them
		return math.huge
	end
	local closest = from + way.Unit * along
	return (closest - head).Magnitude, closest
end
Audio.miss = miss

-- Within a few feet you hear the death whistle and the snap of it splitting the air by your ear;
-- further out, a zing going by. A shotgun's pellets count as one shot: the closest one.
function Audio.whiz(from, to, more)
	local best, at = miss(from, to)
	for _, other in more or {} do
		local near, spot = miss(from, other)
		if near < best then
			best, at = near, spot
		end
	end
	if best < 3.5 then
		Audio.play("Snap", at)
		Audio.play("Whistle", at, { Vol = 1.2 - best / 7 })
		Audio.flinched = os.clock()
	elseif best < 9 then
		Audio.play(rng:NextNumber() < 0.5 and "Whiz" or "PassBy", at, { Vol = 1.1 - best / 18 })
	end
end

-- Things breaking out in the world.
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("WorldSound").OnClientEvent:Connect(function(kind, position)
	if typeof(position) == "Vector3" then
		Audio.play(kind, position)
	end
end)

return Audio
