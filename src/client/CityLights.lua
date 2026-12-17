--[[
	CityLights: turns street lamps, lit windows and neon signs on at night
	and in bad weather. It only runs on your own screen, so it costs
	the server nothing. Parts are found by their tags (set by the city builder).
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Hoods = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Hoods"))
local Sky = require(script.Parent.Sky)

local LAMP = Color3.fromRGB(255, 168, 78) -- orange sodium bulbs
local LAMP_LIGHT = Color3.fromRGB(255, 166, 86)
local GLOW = "rbxassetid://122534088213523" -- tools/art/glow.js
-- lit rooms: mostly warm, a few with the TV on
local WINDOWS = { Color3.fromRGB(255, 178, 84), Color3.fromRGB(255, 190, 104), Color3.fromRGB(255, 206, 136), Color3.fromRGB(255, 186, 96), Color3.fromRGB(255, 198, 120), Color3.fromRGB(140, 168, 226) }
-- what color each kind of shop's sign burns at night, by the words on it
local BLUE, RED, PURPLE = Color3.fromRGB(50, 130, 255), Color3.fromRGB(255, 50, 34), Color3.fromRGB(186, 70, 255)
local YELLOW, PINK, GREEN = Color3.fromRGB(255, 205, 50), Color3.fromRGB(255, 60, 150), Color3.fromRGB(70, 225, 120)
local NEON = {
	{ "LAUNDR", BLUE }, { "POLICE", BLUE }, { "BARBER", BLUE }, { "TACO", RED }, { "BBQ", RED }, { "GAS", RED }, { "PHONE", PURPLE }, { "RECORDS", PURPLE }, { "THREADS", PURPLE },
	{ "CASH", YELLOW }, { "PAWN", YELLOW }, { "PLAZA", YELLOW }, { "REG", YELLOW }, { "PANADERIA", YELLOW }, { "DONUTS", PINK }, { "MOTEL", PINK }, { "ATM", GREEN }, { "MART", GREEN },
	{ "MARKET", GREEN },
}

local saved = {} -- how each part looks in daytime
local night = nil
local out = nil -- the block with no power right now

-- a soft ball of light around something bright
local function halo(part, color, size, alpha)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Halo"
	gui.Size = UDim2.fromScale(size, size)
	gui.StudsOffset = Vector3.new(0, 0, 1.5)
	gui.LightInfluence, gui.MaxDistance = 0, 420
	gui.Brightness = 1.5
	local image = Instance.new("ImageLabel")
	image.Size = UDim2.fromScale(1, 1)
	image.BackgroundTransparency = 1
	image.Image, image.ImageColor3, image.ImageTransparency = GLOW, color, alpha
	image.Parent = gui
	gui.Parent = part
	return gui
end

-- Shop signs: painted boards by day, neon by night, throwing their color on the street.
local function setSign(part, on)
	local old = saved[part]
	if not old then
		if not part:FindFirstChildWhichIsA("TextLabel", true) then
			return -- its words haven't loaded in yet
		end
		old = { board = part.Color }
		saved[part] = old
		local sum, text = 0, ""
		for _, gui in part:GetChildren() do
			local label = gui:IsA("SurfaceGui") and gui:FindFirstChildWhichIsA("TextLabel", true)
			if label then
				text = label.Text
				table.insert(old, { gui, label, gui.LightInfluence, gui.Brightness, label.TextColor3 })
			end
		end
		old.color = Color3.fromRGB(255, 176, 96) -- plain old bulbs
		for _, kind in NEON do
			if string.find(text, kind[1], 1, true) then
				old.color = kind[2]
				break
			end
		end
		for i = 1, #text do
			sum += string.byte(text, i)
		end
		old.bad = sum % 5 == 0 -- this one buzzes and flickers
	end
	part.Color = on and old.color:Lerp(Color3.new(), 0.9) or old.board -- a dark board, or the letters drown
	for _, s in old do
		if type(s) ~= "table" then
			continue
		end
		local gui, label = s[1], s[2]
		gui.LightInfluence, gui.Brightness = on and 0 or s[3], on and 2.2 or s[4]
		label.TextColor3 = on and old.color:Lerp(Color3.new(1, 1, 1), 0.3) or s[5]
		local tube = gui:FindFirstChild("Tube") -- the neon line around the board
		if on and not tube then
			tube = Instance.new("Frame")
			tube.Name = "Tube"
			tube.BackgroundColor3, tube.BackgroundTransparency = old.color, 0.94
			tube.AnchorPoint, tube.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
			tube.Size = UDim2.new(1, -12, 1, -12)
			tube.ZIndex = 0
			local line = Instance.new("UIStroke")
			line.Thickness, line.Color = 3, old.color:Lerp(Color3.new(1, 1, 1), 0.2)
			line.Parent = tube
			tube.Parent = gui
			local shine = Instance.new("SurfaceLight")
			shine.Name = "Shine"
			shine.Face, shine.Angle = gui.Face, 140
			local face = part.Size -- a payphone doesn't light up the whole sidewalk
			shine.Color, shine.Brightness = old.color, 2
			shine.Range = math.clamp(math.sqrt(math.max(face.X, face.Z) * face.Y) * 2.6, 5, 22)
			shine.Parent = part
		end
		if tube then
			tube.Visible = on
		end
	end
	for _, light in part:GetChildren() do
		if light.Name == "Shine" then
			light.Enabled = on
		end
	end
end

local function setPart(part, on)
	if not part:IsA("BasePart") then
		return
	end
	if CollectionService:HasTag(part, "GlowSign") then
		return setSign(part, on)
	end
	saved[part] = saved[part] or { part.Material, part.Color }
	if on then
		part.Material = Enum.Material.Neon
		if CollectionService:HasTag(part, "StreetLamp") then
			part.Color = LAMP
		elseif CollectionService:HasTag(part, "NightWindow") then
			part.Color = WINDOWS[math.random(#WINDOWS)]:Lerp(Color3.new(), 0.28 + math.random() * 0.34)
		end
	else
		part.Material, part.Color = saved[part][1], saved[part][2]
	end
	for _, light in part:GetChildren() do
		if light:IsA("Light") then
			light.Enabled = on
			if CollectionService:HasTag(part, "StreetLamp") then
				light.Color = LAMP_LIGHT
				if light:IsA("SpotLight") then
					light.Brightness, light.Range = 3.4, 50
				end
			end
		elseif light:IsA("Beam") or light.Name == "Halo" then
			light.Enabled = on
		end
	end
	if on and CollectionService:HasTag(part, "StreetLamp") and not part:FindFirstChild("Halo") then
		if not part:FindFirstChildWhichIsA("SpotLight") then -- a lamp by a door: just its own glow
			halo(part, LAMP_LIGHT, 5, 0.35)
			return
		end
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
		halo(part, LAMP_LIGHT, 11, 0.25)
	end
end

local function powered(part)
	return not out or not part:IsA("BasePart") or Hoods.at(part.Position) ~= out
end

local TAGS = { "StreetLamp", "NightWindow", "NightNeon", "GlowSign" }

for _, tag in TAGS do
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(part)
		setPart(part, night == true and powered(part))
		if tag == "GlowSign" then
			task.delay(1.5, function() -- once its words are in
				if part:HasTag(tag) and part:IsDescendantOf(workspace) then
					setPart(part, night == true and powered(part))
				end
			end)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(part)
		if saved[part] then -- put it back, in case the same part streams in again
			setPart(part, false)
			saved[part] = nil
		end
	end)
end

-- Tired neon: now and then a bad sign stutters.
task.spawn(function()
	while true do
		task.wait(0.4 + math.random() * 2.5)
		if night then
			for part, old in saved do
				if type(old) == "table" and old.bad and powered(part) and math.random() < 0.6 then
					task.spawn(function()
						for _ = 1, math.random(2, 5) do
							setPart(part, false)
							task.wait(0.04 + math.random() * 0.12)
							setPart(part, night == true and powered(part))
							task.wait(0.03 + math.random() * 0.2)
						end
					end)
				end
			end
		end
	end
end)

task.spawn(function()
	while true do
		local hour = Lighting.ClockTime
		local dark = Sky.now.Gloom > (night and 0.45 or 0.65) -- they come on in a storm too
		local isNight = hour >= 17.7 or hour < 6.3 or dark
		if isNight ~= night then
			night = isNight
			for _, lights in CollectionService:GetTagged("SkyWindows") do -- Downtown, across the freeway
				lights.Enabled = night
			end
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
