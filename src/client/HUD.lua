--[[
	HUD: the only things always on the screen are your body and what it needs.
	Health shows what you just lost, where it left you, and flashes when you're
	hit. Under it: breath, water and food. Above it, only while a security camera can see you:
	a small red recording mark (player attribute OnCamera, Server.Wanted). While you're new
	(attribute Protected), a small shield sits on the end of the health bar; your first crime cracks it. Money is in your pockets and the Bank
	app, the police are on your phone. The server decides all of these numbers.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Audio = require(script.Parent.Audio)
local Movement = require(script.Parent.Movement)
local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local player = Players.LocalPlayer

local BLOOD, BREATH, WATER, FOOD = Color3.fromRGB(158, 34, 28), Color3.fromRGB(176, 170, 156), Color3.fromRGB(78, 122, 142), Color3.fromRGB(176, 120, 58)
local BAD = Color3.fromRGB(206, 52, 36)

local corner = make("Frame", { Name = "Body", AnchorPoint = Vector2.new(0, 1), Size = UDim2.fromOffset(236, 92), BackgroundTransparency = 1 }, UIKit.stage)
make("UIScale", { Scale = 1.25 }, corner) -- the owner asked for the bars 25% bigger (Dec 17); grows out from the anchored corner
UIKit.onInput(function(touch) -- thumbs need the bottom corner
	corner.AnchorPoint = Vector2.new(0, touch and 0 or 1)
	corner.Position = touch and UDim2.fromOffset(18, 12) or UDim2.new(0, 20, 1, -16)
end)

-- One worn bar with its sign. Returns { track, fill, icon, set(share, dt) }.
local function bar(name, y, tall, wide, icon, color)
	local sign = UIKit.icon(icon, corner, { Name = name .. "Sign", Size = UDim2.fromOffset(tall + 7, tall + 7), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(9, y + tall / 2), ImageColor3 = Color3.fromRGB(206, 200, 188) })
	make("UIStroke", { Color = Color3.new(), Transparency = 0.5 }, sign)
	local track = make("Frame", { Name = name, Size = UDim2.fromOffset(wide, tall), Position = UDim2.fromOffset(26, y), BackgroundColor3 = Color3.fromRGB(16, 14, 13), BackgroundTransparency = 0.28, BorderSizePixel = 0 }, corner)
	make("UIStroke", { Color = Color3.fromRGB(8, 7, 7), Transparency = 0.25, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, track)
	local function strip(tint, z) -- shows more or less of the same painted strip
		local clip = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = z }, track)
		local paint = make("ImageLabel", { Size = UDim2.fromOffset(wide, tall), BackgroundTransparency = 1, Image = UIKit.ART.Bar, ImageColor3 = tint, ZIndex = z }, clip)
		return clip, paint
	end
	return { track = track, sign = sign, strip = strip, color = color, wide = wide }
end

-- Health ------------------------------------------------------------------------------------
local health = bar("Health", 20, 15, 204, "heart", BLOOD)
local lost, lostPaint = health.strip(Color3.fromRGB(214, 190, 170), 1) -- what you just lost, draining away
local left, leftPaint = health.strip(BLOOD, 2)
for i = 1, 9 do -- every tenth
	make("Frame", { Size = UDim2.new(0, 1, i == 5 and 1 or 0.5, 0), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(i / 10, 1), BackgroundColor3 = Color3.fromRGB(10, 8, 8), BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 3 }, health.track)
end
local hitMark = make("Frame", { Size = UDim2.new(0, 2, 1, 6), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(255, 236, 220), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 4 }, health.track)
local state = UIKit.label("", corner, { Size = UDim2.fromOffset(204, 18), Position = UDim2.fromOffset(26, 0), FontFace = UIKit.BOLD, TextSize = 14, TextColor3 = Color3.fromRGB(222, 206, 190), TextWrapped = false })
make("UIStroke", { Color = Color3.new(), Transparency = 0.4 }, state)

-- The three that run down ----------------------------------------------------------------------
local needs = {}
local NEEDS = {
	{ "Breath", "run", BREATH }, { "Water", "drop", WATER }, { "Food", "food", FOOD },
}
for i, info in NEEDS do
	local made = bar(info[1], 43 + (i - 1) * 16, 7, 148, info[2], info[3])
	made.clip, made.paint = made.strip(info[3], 2)
	made.shown = 1
	needs[info[1]] = made
end
local spent = make("Frame", { Size = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.fromRGB(66, 22, 18), BackgroundTransparency = 0.35, BorderSizePixel = 0 }, needs.Breath.track) -- what hunger took away

local function words(share)
	local jailed = player:GetAttribute("Jailed")
	local hole = player:GetAttribute("InHole")
	if jailed and hole then
		return ("the hole %d:%02d, %d:%02d left inside"):format(hole // 60, hole % 60, jailed // 60, jailed % 60)
	elseif jailed then
		return ("%d:%02d left inside"):format(jailed // 60, jailed % 60)
	elseif share <= 0 then
		return "DOWN"
	elseif share < 0.15 then
		return "BARELY STANDING"
	elseif share < 0.35 then
		return "LIMPING"
	elseif share < 0.7 then
		return "HURT"
	end
	return ""
end

local last, drained, flash, held = 1, 1, 0, 0
RunService.Heartbeat:Connect(function(dt)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local share = humanoid and math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1) or 0
	local now = os.clock()
	if share < last - 0.008 then
		flash, held = 1, now + 0.55
		hitMark.Position = UDim2.fromScale(share, 0.5)
		drained = math.max(drained, last)
	end
	last = share
	flash = math.max(flash - dt * 2.6, 0)
	if now > held then
		drained = math.max(share, drained - dt * 0.4)
	end
	left.Size, lost.Size = UDim2.fromScale(share, 1), UDim2.fromScale(math.max(drained, share), 1)
	local beat = share < 0.35 and math.max(math.sin(now * 7), 0) or 0
	leftPaint.ImageColor3 = BLOOD:Lerp(BAD, math.max(flash, beat * 0.8))
	lostPaint.ImageTransparency = 0.15 + (1 - flash) * 0.3
	hitMark.BackgroundTransparency = 1 - flash
	health.track.Position = UDim2.fromOffset(26 + math.sin(now * 70) * flash * 3, 20)
	health.sign.Size = UDim2.fromOffset(22 + beat * 4, 22 + beat * 4)
	health.sign.ImageColor3 = Color3.fromRGB(206, 200, 188):Lerp(BAD, math.max(flash, share < 0.35 and 1 or 0))
	state.Text = words(share)

	for _, info in NEEDS do
		local made = needs[info[1]]
		local goal = info[1] == "Breath" and Movement.breath or (player:GetAttribute(info[1]) or 100) / 100
		made.shown += (goal - made.shown) * math.min(dt * 8, 1)
		made.clip.Size = UDim2.fromScale(math.clamp(made.shown, 0, 1), 1)
		local low = goal < 0.25
		local pulse = low and 0.5 + math.sin(now * 4) * 0.5 or 0
		made.paint.ImageColor3 = info[3]:Lerp(BAD, low and 0.45 + pulse * 0.4 or 0)
		made.sign.ImageColor3 = Color3.fromRGB(206, 200, 188):Lerp(BAD, pulse)
	end
	spent.Size = UDim2.fromScale(1 - Movement.cap, 1)
end)

-- On camera: a small red recording mark over the bars, so you think twice (owner, Dec 18) --------
local rec = make("Frame", { Name = "OnCamera", Size = UDim2.fromOffset(118, 20), Position = UDim2.fromOffset(26, -24), BackgroundColor3 = Color3.fromRGB(14, 12, 12), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false }, corner)
UIKit.round(rec, 4)
local recStroke = make("UIStroke", { Color = Color3.fromRGB(150, 30, 24), Transparency = 1, Thickness = 1 }, rec)
local dot = make("Frame", { Size = UDim2.fromOffset(8, 8), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(11, 10), BackgroundColor3 = Color3.fromRGB(226, 40, 30), BorderSizePixel = 0 }, rec)
UIKit.round(dot, 4)
local lens = UIKit.icon("camera", rec, { Size = UDim2.fromOffset(15, 15), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(20, 10), ImageColor3 = Color3.fromRGB(222, 206, 190) })
local recText = UIKit.label("ON CAMERA", rec, { Size = UDim2.new(1, -40, 1, 0), Position = UDim2.fromOffset(39, 0), FontFace = UIKit.BOLD, TextSize = 12, TextColor3 = Color3.fromRGB(232, 214, 200), TextWrapped = false })
UIKit.onInput(function(touch) -- under the bars when they sit at the top of the screen
	rec.Position = touch and UDim2.fromOffset(26, 96) or UDim2.fromOffset(26, -24)
end)
local shown, since = 0, 0
RunService.Heartbeat:Connect(function(dt)
	local on = player:GetAttribute("OnCamera") ~= nil and not player:GetAttribute("Protected") -- (nobody is looking at you for anything yet)
	if on and shown == 0 then
		since = os.clock()
	end
	shown = math.clamp(shown + (on and dt * 6 or -dt * 2.5), 0, 1)
	rec.Visible = shown > 0
	if shown > 0 then
		local blink = (os.clock() - since) % 1.1 < 0.75 and 0 or 0.85 -- the light on a recorder
		rec.BackgroundTransparency = 1 - shown * 0.62
		recStroke.Transparency = 1 - shown * 0.7
		dot.BackgroundTransparency = 1 - shown * (1 - blink)
		lens.ImageTransparency, recText.TextTransparency = 1 - shown, 1 - shown
	end
end)

-- Wanted: small stars over the bars, only while the police want you. Steady red while they can see you,
-- blinking while they've lost you and are looking around: stay out of sight and they go out one by one (owner, Dec 19).
local stars = make("Frame", { Name = "Wanted", Size = UDim2.fromOffset(80, 18), BackgroundTransparency = 1, Visible = false }, corner)
local marks = {}
for i = 1, 4 do
	marks[i] = UIKit.icon("star", stars, { Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset((i - 1) * 19, 1) })
end
local byTouch = false
UIKit.onInput(function(touch)
	byTouch = touch
end)
RunService.Heartbeat:Connect(function()
	local level = player:GetAttribute("Wanted") or 0
	local on = level > 0 and not player:GetAttribute("Jailed") and not player:GetAttribute("OnDuty")
	stars.Visible = on
	if not on then
		return
	end
	local beside = rec.Visible and 126 or 0 -- next to the camera mark when that's up too
	stars.Position = UDim2.fromOffset(26 + beside, byTouch and 97 or -23)
	local lost = player:GetAttribute("Searching")
	local lit = not lost or os.clock() % 0.9 < 0.5
	for i, mark in marks do
		mark.ImageColor3 = i <= level and (lost and Color3.fromRGB(222, 206, 190) or Color3.fromRGB(214, 52, 38)) or Color3.fromRGB(60, 54, 50)
		mark.ImageTransparency = i <= level and (lit and 0.05 or 0.65) or 0.55
	end
end)

-- Protected: a small shield on the end of the bar until your first crime; then it cracks and falls away
-- while you keep playing (owner, Dec 18: no big message, no pause). Client.Phone shows the notice.
local SAFE, EDGE = Color3.fromRGB(168, 186, 200), Color3.fromRGB(8, 7, 7)
local healthStroke = health.track:FindFirstChildOfClass("UIStroke")
local guard = make("Frame", { Name = "Protected", Size = UDim2.fromOffset(17, 17), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(242, 27.5), BackgroundTransparency = 1, Visible = false }, corner)
local halves = {}
for side = 0, 1 do -- two halves, so it can split down the middle
	local clip = make("Frame", { Size = UDim2.fromScale(0.5, 1), Position = UDim2.fromScale(side * 0.5, 0), BackgroundTransparency = 1, ClipsDescendants = true }, guard)
	local img = UIKit.icon("shield", clip, { Size = UDim2.fromOffset(17, 17), Position = UDim2.fromOffset(-side * 8.5, 0), ImageColor3 = SAFE, ImageTransparency = 0.15 })
	make("UIStroke", { Color = Color3.new(), Transparency = 0.55 }, img)
	table.insert(halves, { clip = clip, img = img, side = side, way = side * 2 - 1 })
end
local split = make("Frame", { Size = UDim2.fromOffset(2, 16), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = 14, BackgroundColor3 = Color3.fromRGB(22, 19, 18), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3 }, guard)

local function showGuard(on)
	guard.Visible = on
	if healthStroke then
		healthStroke.Color = on and SAFE:Lerp(EDGE, 0.55) or EDGE -- a faint cold edge on the bar while you're covered
	end
end
local function breakGuard()
	guard.Visible = true
	split.BackgroundTransparency = 0.05
	for _, h in halves do
		h.img.ImageColor3 = Color3.fromRGB(236, 240, 244) -- a quick flash
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		Audio.play("HitGlass", root, { Vol = 0.45 })
	end
	task.wait(0.14)
	local fall = TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, h in halves do
		h.img.ImageColor3 = SAFE
		TweenService:Create(h.clip, fall, { Position = UDim2.new(h.side * 0.5, h.way * 5, 0, 10) }):Play()
		TweenService:Create(h.img, fall, { ImageTransparency = 1 }):Play()
	end
	TweenService:Create(split, TweenInfo.new(0.7), { BackgroundTransparency = 1 }):Play()
	if healthStroke then
		TweenService:Create(healthStroke, TweenInfo.new(1.3), { Color = EDGE }):Play()
	end
	task.wait(1.3)
	guard.Visible = player:GetAttribute("Protected") == true
	for _, h in halves do -- whole again, in case it's ever given back (admin)
		h.clip.Position = UDim2.fromScale(h.side * 0.5, 0)
		h.img.ImageTransparency = 0.15
	end
end
local covered = player:GetAttribute("Protected")
showGuard(covered == true)
player:GetAttributeChangedSignal("Protected"):Connect(function()
	local now = player:GetAttribute("Protected")
	if covered == true and now == false then
		task.spawn(breakGuard)
	else
		showGuard(now == true)
	end
	covered = now
end)

-- Nothing on the screen while they take your picture, or while the screen's black.
local function hide()
	UIKit.hud.Enabled = not player:GetAttribute("Booked")
end
player:GetAttributeChangedSignal("Booked"):Connect(hide)
hide()

return {}
