--[[
	Bodies: how people carry themselves. Two hands on the gun, pointed where
	they're really looking; low when they aren't aiming; and everybody leans
	into a run and banks through a turn. Knees bend when they crouch. Reloads and
	pumping are the same movements you see in your own hands (Shared.Weapons).
	Everybody breathes, looks at who's near them, twists into a sidestep, takes a
	landing in the knees, limps when they're bleeding, and puts their hands on what
	they climb. Also draws other people's gunshots.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Items = require(ReplicatedStorage.Shared.Items)
local Motion = require(ReplicatedStorage.Shared.Motion)
local Folks = require(script.Parent.Folks)
local Weapons = require(ReplicatedStorage.Shared.Weapons)
local Audio = require(script.Parent.Audio)
local Fx = require(script.Parent.Fx)
local Settings = require(script.Parent.Settings)
local Workouts = require(script.Parent.Workouts)

local models = ReplicatedStorage:WaitForChild("GunModels")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local CF, ANG, rad, clamp, V3 = CFrame.new, CFrame.Angles, math.rad, math.clamp, Vector3.new
local HOMEPOSE = CFrame.identity

local Bodies = {}
local people = {} -- [character] = what we know about them

local function ease(now, goal, rate, dt)
	return now + (goal - now) * (1 - math.exp(-rate * dt))
end

-- The pose the animation gave a joint. If the animation didn't write a new one since
-- last time, that's the old one, so what we add never piles up.
local posed = setmetatable({}, { __mode = "k" })
local function resting(joint)
	local last, base = posed[joint], joint.Transform
	return last and base:FuzzyEq(last.out, 1e-4) and last.base or base
end
local function setPose(joint, base, out)
	joint.Transform = out
	posed[joint] = { base = base, out = joint.Transform }
end
local function pose(joint, before, after)
	local base = resting(joint)
	setPose(joint, base, before * base * after)
end

-- Arms. Roblox's own reaching stops at 30 degrees of wrist, which points guns at the
-- sky, so the arms are worked out here: the hand goes exactly where it has to be and
-- the elbow bends to suit.
local function ends(joint)
	if joint:IsA("Motor6D") then
		return joint.C0, joint.C1
	end
	return joint.Attachment0.CFrame, joint.Attachment1.CFrame
end

local function frame(direction, axis)
	axis = (axis - direction * axis:Dot(direction)).Unit
	return CFrame.fromMatrix(Vector3.zero, axis, direction, axis:Cross(direction))
end

local ARM = { shoulder = { "UpperArm", "Shoulder" }, elbow = { "LowerArm", "Elbow" }, wrist = { "Hand", "Wrist" } }
local LEG = { shoulder = { "UpperLeg", "Hip" }, elbow = { "LowerLeg", "Knee" }, wrist = { "Foot", "Ankle" } } -- the same maths works for legs

local function arm(character, side, pole, kind)
	local limb = { pole = pole }
	for key, spot in kind or ARM do
		local part = character:FindFirstChild(side .. spot[1])
		limb[key] = part and part:FindFirstChild(side .. spot[2])
		if not limb[key] then
			return nil
		end
	end
	local _, top = ends(limb.shoulder)
	local elbow0, elbow1 = ends(limb.elbow)
	local wrist0 = ends(limb.wrist)
	local upper, lower = elbow0.Position - top.Position, wrist0.Position - elbow1.Position
	limb.upper, limb.lower = upper.Magnitude, lower.Magnitude
	limb.upperRest, limb.lowerRest = frame(upper.Unit, Vector3.xAxis):Inverse(), frame(lower.Unit, Vector3.xAxis):Inverse()
	return limb
end

-- torso: where the chest is. goal: where the wrist goes. hand: how the hand is turned, or nil to follow the arm.
local function stretch(limb, torso, goal, hand, amount)
	local s0, s1 = ends(limb.shoulder)
	local e0, e1 = ends(limb.elbow)
	local w0, w1 = ends(limb.wrist)
	local socket = torso * s0
	local from = socket.Position
	local way = goal - from
	local reach = clamp(way.Magnitude, math.abs(limb.upper - limb.lower) + 0.05, limb.upper + limb.lower - 0.01)
	local d = way.Unit
	local p = limb.pole - d * limb.pole:Dot(d)
	p = p.Magnitude > 1e-3 and p.Unit or Vector3.yAxis
	local along = (limb.upper ^ 2 - limb.lower ^ 2 + reach ^ 2) / (2 * reach)
	local elbow = from + d * along + p * math.sqrt(math.max(limb.upper ^ 2 - along ^ 2, 0))
	local wrist = from + d * reach
	local n = p:Cross(d)
	local upper = CF(from) * frame((elbow - from).Unit, n) * limb.upperRest * CF(-s1.Position)
	local lower = CF(elbow) * frame((wrist - elbow).Unit, n) * limb.lowerRest * CF(-e1.Position)
	local function set(joint, out)
		local base = resting(joint)
		setPose(joint, base, base:Lerp(out, amount))
	end
	set(limb.shoulder, socket:Inverse() * upper * s1)
	set(limb.elbow, (upper * e0):Inverse() * lower * e1)
	set(limb.wrist, hand and (lower * w0):Inverse() * CF(wrist) * hand * w1.Rotation or HOMEPOSE)
	return wrist -- where it really got to: arms only reach so far
end

-- What people do with their hands when they're just standing there: where each wrist
-- goes, and where they look. The server sets the Act attribute.
local ACTS = {
	Lap = { V3(0.46, -0.98, -0.86), V3(-0.46, -0.98, -0.86) }, -- sitting, hands on their legs
	Sleep = { V3(0.14, -0.35, -0.82), V3(-0.14, -0.42, -0.84) }, -- on their back, hands on the stomach
	Low = { V3(0.3, -0.5, -1.36), V3(-0.34, -0.62, -1.3) }, -- crouched, arms over the knees
	Arms = { V3(-0.42, 0.28, -0.98), V3(0.42, 0.1, -0.86) },
	Phone = { V3(0.28, 0.12, -1.3), nil, rad(-28) },
	Burner = { V3(0.3, 0.1, -1.25), V3(-0.62, -0.92, -0.3), rad(-28) }, -- checking an old flip phone, the other hand in a pocket
	Watch = { V3(0.62, -0.92, -0.3), V3(-0.62, -0.92, -0.3), sweep = true }, -- hands in pockets, eyes on both ends of the street
	Push = { V3(0.5, -0.5, -1.35), V3(-0.5, -0.5, -1.35) },
	Crate = { V3(1.16, -0.62, -1.28), V3(-1.16, -0.62, -1.28), move = function(_, t) -- both arms round a crate, and it shifts (Server.Inventory)
		return V3(0, math.sin(t * 2.2) * 0.03, 0)
	end },
	Pour = { V3(0.4, -0.15, -1.45), V3(-0.05, -0.6, -1.3), rad(-24) }, -- tipping a gas can over a car
	Cuffed = { V3(0.2, -0.95, 0.92), V3(-0.2, -0.95, 0.92), rad(-14) },
	HandsUp = { V3(1.02, 1.95, -0.28), V3(-1.02, 1.95, -0.28) },
	Carry = { V3(0.82, -0.28, -1.35), V3(-0.82, -0.28, -1.35) },
	Eat = { V3(0.34, -0.42, -1.35), V3(-0.5, -0.5, -1.2), rad(-12), move = function(i, t) -- fork to the mouth and back down (Server.Chow)
		local up = clamp(math.sin(t * 1.9) * 1.7, 0, 1)
		return i == 1 and V3(-0.2 * up, 1.16 * up, 0.5 * up) or Vector3.zero
	end },
	Wash = { V3(0.3, 0.1, -0.95), V3(-0.3, 0.1, -0.95), move = function(i, t) -- hair, chest, arms, round again (Server.Showers)
		local part = math.floor(t / 2.6 + i * 0.5) % 3
		local rub = V3(math.sin(t * 9 + i) * 0.16, math.cos(t * 7) * 0.2, 0)
		local side = i == 1 and 1 or -1
		if part == 0 then
			return V3(side * 0.18, 1.45, 0.5) + rub
		elseif part == 1 then
			return V3(side * -0.15, -0.25, -0.02) + rub
		end
		return V3(side * -0.75, -0.1, 0.05) + rub * 1.6
	end },
	PrintR = { V3(0.3, -0.12, -1.5), V3(-0.62, -0.92, -0.3), rad(-14) }, -- a hand on the print scanner (Server.Jail)
	PrintL = { V3(0.62, -0.92, -0.3), V3(-0.3, -0.12, -1.5), rad(-14) },
	PrintB = { V3(0.22, -0.12, -1.45), V3(-0.22, -0.12, -1.45), rad(-14), move = function(i, t)
		return V3(math.sin(t * 3) * 0.08, 0, 0)
	end },
	Ball = { V3(0.42, -0.05, -1.1), V3(-0.42, -0.05, -1.1) }, -- a basketball held at the chest (Server.Yard)
	Shoot = { V3(0.25, 1.75, -0.7), V3(-0.2, 1.6, -0.55) }, -- the follow-through
	Curl = { V3(0.48, 0.25, -0.55), V3(-0.48, -0.75, -0.35) },
	Bar = { V3(0.55, 3.2, -0.1), V3(-0.55, 3.2, -0.1) }, -- hanging off the pull-up bar
	Swing = { V3(0.7, 0.6, -1.2), V3(-0.6, -0.6, -0.4) }, -- handball, the hand out to meet it
	Read = { V3(0.32, 0.35, -1.05), V3(-0.32, 0.35, -1.05) }, -- a paperback held open (Server.Tables)
	-- A crowd (Server.Crowd). move = where each wrist goes from there (i = 1 right, 2 left; t = seconds), bob = bouncing.
	Film = { V3(0.2, 0.92, -1.2), V3(-0.14, 0.84, -1.14), move = function(_, t)
		return V3(math.noise(t * 0.4, 3) * 0.14, math.noise(t * 0.5, 9) * 0.08, 0)
	end },
	Cheer = { V3(0.72, 1.85, -0.45), V3(-0.72, 1.7, -0.5), bob = 0.13, beat = 8, move = function(i, t)
		return V3(0, math.sin(t * 8 + i * 0.7) * 0.26, math.cos(t * 8 + i) * 0.1)
	end },
	Clap = { V3(0.1, 0.3, -1.12), V3(-0.1, 0.3, -1.12), bob = 0.03, beat = 6, move = function(i, t)
		return V3((i == 1 and 1 or -1) * (0.5 + 0.5 * math.sin(t * 13)) * 0.3, 0, 0)
	end },
	Groove = { V3(0.52, -0.3, -0.95), V3(-0.52, -0.38, -0.9), bob = 0.1, beat = 5.2, nod = true, move = function(i, t)
		return V3(math.sin(t * 2.6) * 0.1, math.sin(t * 5.2 + i * 1.4) * 0.12, math.cos(t * 2.6 + i) * 0.1)
	end },
	Talk = { V3(0.5, -0.1, -1.05), V3(-0.55, -0.55, -0.7), move = function(i, t)
		return V3(math.noise(t * 1.5, i * 5.3) * 0.5, math.noise(t * 1.7, i * 9.1 + 2) * 0.7, math.noise(t * 1.3, i * 4.7 + 6) * 0.3) * (i == 1 and 1 or 0.4)
	end },
	PushUp = { V3(0.95, 0.35, -1.15), V3(-0.95, 0.35, -1.15) }, -- face down, hands on the floor (Server.Block)
	Point = { V3(0.34, 0.62, -1.75), V3(-0.62, -0.92, -0.3) },
	Wipe = { V3(0.25, -0.42, -1.45), V3(-0.62, -0.92, -0.3), rad(-20), move = function(i, t)
		return i == 1 and V3(math.cos(t * 4) * 0.3, 0, math.sin(t * 4) * 0.2) or Vector3.zero
	end },
}

-- Fists (Server.Brawl). Where each wrist goes, from the same frame as ACTS.
local GUARD = { V3(0.36, 0.72, -0.8), V3(-0.32, 0.8, -0.92) } -- up by the chin
local COVER = { V3(0.18, 1.04, -0.66), V3(-0.18, 1.08, -0.66) } -- forearms over the face
local REACH = { V3(0.1, 0.82, -2.1), V3(-0.08, 0.84, -2.1) } -- all the way out
local WIND = V3(0.74, 0.56, -0.16) -- drawn back for the big one
local HOOK = V3(-0.12, 0.86, -1.85) -- where the big one ends up
local function eased(t)
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function fistPose(person, character, now, dt)
	person.cover = ease(person.cover or 0, character:GetAttribute("Blocking") and 1 or 0, 16, dt)
	local r, l = GUARD[1]:Lerp(COVER[1], person.cover), GUARD[2]:Lerp(COVER[2], person.cover)
	local twist = 0
	local punch = person.punch
	local t = punch and now - punch.at or 9
	if punch and punch.kind == "Jab" and t < 0.32 then
		local out = t < 0.1 and math.sin(t / 0.1 * math.pi / 2) or t < 0.14 and 1 or 1 - eased((t - 0.14) / 0.18)
		if punch.left then
			l = l:Lerp(REACH[2], out)
			twist = -rad(16) * out
		else
			r = r:Lerp(REACH[1], out)
			twist = rad(18) * out
		end
	elseif punch and punch.kind == "Heavy" and t < 0.62 then
		local rest = r
		if t < 0.2 then
			local s = math.sin(t / 0.2 * math.pi / 2)
			r, twist = rest:Lerp(WIND, s), -rad(26) * s
		elseif t < 0.32 then
			local s = eased((t - 0.2) / 0.12)
			r, twist = WIND:Lerp(HOOK, s), -rad(26) + rad(64) * s
		else
			local s = eased((t - 0.32) / 0.3)
			r, twist = HOOK:Lerp(rest, s), rad(38) * (1 - s)
		end
	elseif person.winding then -- your own, while you hold the button
		r, twist = r:Lerp(WIND, 0.8), -rad(22)
	end
	person.swingTwist = ease(person.swingTwist or 0, twist, 30, dt)
	return r, l
end

local function screen(person, on) -- the phone in their hand
	if on and not person.phone then
		local part = Instance.new("Part")
		part.Name, part.Size, part.Color, part.Material = "Phone", V3(0.34, 0.66, 0.06), Color3.fromRGB(20, 20, 23), Enum.Material.SmoothPlastic
		part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0 = person.character.RightHand, part, CF(0, -0.3, -0.24) * ANG(rad(-75), 0, 0)
		weld.Parent = part
		local glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness = Color3.fromRGB(176, 200, 232), 3.5, 0.5
		glow.Parent = part
		if person.character:GetAttribute("Flip") then -- an old one that folds
			part.Size = V3(0.34, 0.44, 0.07)
			local lid = part:Clone()
			lid:ClearAllChildren()
			lid.Name, lid.Size = "Lid", V3(0.34, 0.44, 0.05)
			local glass = lid:Clone()
			glass.Name, glass.Size, glass.Color, glass.Material = "Glass", V3(0.26, 0.28, 0.02), Color3.fromRGB(112, 140, 150), Enum.Material.Neon
			for i, piece in { lid, glass } do
				local hinge = Instance.new("Weld")
				hinge.Part0, hinge.Part1 = part, piece
				hinge.C0 = CF(0, 0.22, 0.03) * ANG(rad(-28), 0, 0) * CF(0, 0.22, i == 2 and 0.03 or 0)
				hinge.Parent = piece
				piece.Parent = part
			end
		end
		part.Parent = person.character
		person.phone = part
	elseif not on and person.phone then
		person.phone:Destroy()
		person.phone = nil
	end
end

local function rig(person)
	local character = person.character
	local hand, chest, hips = character:FindFirstChild("RightHand"), character:FindFirstChild("UpperTorso"), character:FindFirstChild("LowerTorso")
	local grip = hand and hand:FindFirstChild("RightGripAttachment")
	local middle = person.middle
	local right, left = arm(character, "Right", V3(0.75, -1, 0.35)), arm(character, "Left", V3(-0.75, -1, 0.35))
	if not (grip and middle and hips and person.waist and right and left) then
		return false
	end
	person.right, person.left = right, left
	person.grip = grip.CFrame:Inverse()
	-- how high the chest is when they just stand there
	local a, b = ends(person.waist)
	local c, d = ends(middle)
	person.chest = (a * b:Inverse() * c * d:Inverse()).Position
	return true
end

-- Legs that have to end up somewhere: on the ground in front of a bench, or under you
-- when you're down low. Works out where everything is when they just stand there.
local function stance(person)
	local character = person.character
	local a, b = ends(person.waist)
	local pelvis = a * b:Inverse()
	local feet = {}
	for _, side in { "Left", "Right" } do
		local way = side == "Left" and -1 or 1
		local limb = arm(character, side, V3(way * 0.3, 0.1, -1), LEG)
		if not limb then
			return false
		end
		local s0, s1 = ends(limb.shoulder)
		local e0, e1 = ends(limb.elbow)
		local w0, w1 = ends(limb.wrist)
		local ankle = pelvis * s0 * s1:Inverse() * e0 * e1:Inverse() * w0
		limb.way, limb.rest = way, ankle.Position
		limb.sole = (ankle * w1:Inverse()).Y - character[side .. "Foot"].Size.Y / 2
		table.insert(feet, limb)
	end
	person.feet = feet
	return true
end

-- sit and low are how far into each one they are, 0 to 1. tall = how high their middle is off the ground.
local function plant(person, sit, low, speed)
	local a, b = ends(person.waist)
	local pelvis = a * person.waist.Transform * b:Inverse()
	for _, limb in person.feet do
		local way = limb.way
		if sit > 0.01 then
			local up = -limb.sole - Config.SeatHeight -- the ground is closer than when they stand
			stretch(limb, pelvis, limb.rest + V3(way * 0.1, up, -limb.upper * 0.97 - 0.04 * way), ANG(0, -way * 0.16, 0), sit)
		elseif low > 0.01 then
			local going = clamp(speed / 4, 0, 1)
			local swing = person.stride * 1.5 + (way > 0 and math.pi or 0)
			local back = way > 0 and (1 - going) or 0 -- one foot further back, up on the toes
			local lift = math.max(math.sin(swing), 0) * 0.3 * going + back * 0.1
			local ahead = (way < 0 and -0.34 or 0.02) * (1 - going) - (0.12 + math.cos(swing) * 0.5) * going
			stretch(limb, pelvis, limb.rest + V3(way * 0.15, Config.CrouchDrop * low + lift * low, ahead * low), ANG(0, -way * 0.22, 0) * ANG(-rad(18) * back - lift * going * 0.8, 0, 0), low)
		end
	end
end

-- Roblox hands can't close. While the gun is out, swap them for hands that really hold it.
local TOOL_SCALE = Weapons.TOOL_SCALE
local function small(cf) -- a movement from first person, at the size other people see
	return CF(cf.Position * TOOL_SCALE) * cf.Rotation
end

local function grips(person, tool)
	local handle = tool:FindFirstChild("Handle")
	local look = Weapons[tool:GetAttribute("Kind")]
	if not handle or not look then
		return
	end
	local frame = models[tool:GetAttribute("Kind")].Frame:GetAttribute("Offset")
	-- origin = where the gun's own middle is, seen from the handle
	person.grips = { tool = tool, look = look, list = Weapons.hands(look), hands = {}, joints = {}, origin = CF(-frame * TOOL_SCALE) }
	local sleeve = person.character:GetAttribute("Sleeve")
	local function add(hand, name, cloth)
		local part = models.Hands[name]:Clone()
		part.Size *= TOOL_SCALE
		part.Color = cloth and sleeve or person.character.RightHand.Color
		part.Anchored, part.Massless = false, true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		local weld = Instance.new("Weld")
		weld.C0 = CF((part:GetAttribute("Offset") - frame) * TOOL_SCALE)
		weld.Part0, weld.Part1 = handle, part
		weld.Parent = part
		part.Parent = person.character
		person.grips.hands[hand] = person.grips.hands[hand] or {}
		table.insert(person.grips.hands[hand], { part = part, weld = weld, base = weld.C0 })
	end
	for _, hand in person.grips.list do
		add(hand, hand .. "Far", false)
		if sleeve then
			add(hand, hand .. "Sleeve", true)
		end
	end
	for _, part in tool:GetChildren() do
		local joint = part:FindFirstChild("Joint")
		if joint then
			person.grips.joints[part.Name] = { weld = joint, base = joint.C0 }
		end
	end
end

local function letGo(person)
	for _, pieces in person.grips.hands do
		for _, piece in pieces do
			piece.part:Destroy()
		end
	end
	for _, joint in person.grips.joints do
		if joint.weld.Parent then
			joint.weld.C0 = joint.base
		end
	end
	person.grips = nil
	for _, name in { "RightHand", "LeftHand" } do
		local hand = person.character:FindFirstChild(name)
		if hand then
			hand.LocalTransparencyModifier = 0
		end
	end
end

local function add(character)
	if people[character] then
		return
	end
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local hips = character:WaitForChild("LowerTorso", 10)
	if not (humanoid and root and hips and character.Parent) then
		return
	end
	local person = { crouch = 0, sit = 0, character = character, humanoid = humanoid, root = root, hold = 0, raise = 0, lean = 0, bank = 0, look = root.CFrame.LookVector, speed = 0,
		twist = 0, climb = 0, squash = 0, falling = 0, stride = 0, limp = 0, effort = 0, headYaw = 0, headPitch = 0, phase = math.random() * 100 }
	person.waist = hips:WaitForChild("Root", 10) -- joints can arrive a moment after the body
	local chest, head = character:WaitForChild("UpperTorso", 10), character:WaitForChild("Head", 10)
	person.middle = chest and chest:WaitForChild("Waist", 10)
	person.neck = head and head:WaitForChild("Neck", 10)
	person.player = Players:GetPlayerFromCharacter(character)
	local legs = {} -- for crouching
	for _, spot in { { "UpperLeg", "Hip" }, { "LowerLeg", "Knee" }, { "Foot", "Ankle" } } do
		for _, side in { "Left", "Right" } do
			local limb = character:FindFirstChild(side .. spot[1])
			local name = side .. spot[2]
			legs[name] = limb and limb:FindFirstChild(name)
		end
	end
	if legs.LeftHip and legs.RightHip and legs.LeftKnee and legs.RightKnee and legs.LeftAnkle and legs.RightAnkle then
		person.legs = legs
		local _, hip = ends(legs.LeftHip)
		local knee0, knee1 = ends(legs.LeftKnee)
		local ankle = ends(legs.LeftAnkle)
		person.shin = hip.Y - knee0.Y + knee1.Y - ankle.Y -- hip to ankle, joint to joint
	end
	person.punchSeen, person.flinchSeen = character:GetAttribute("Punch"), character:GetAttribute("Flinch")
	people[character] = person
	local gone
	gone = root.AncestryChanged:Connect(function()
		if not root:IsDescendantOf(workspace) then
			Workouts.gone(person)
			people[character] = nil
			gone:Disconnect()
		end
	end)
end

Folks.watch(add)

-- Your own fists while you hold for the big one (Client.Fists): only you see the wind-up.
function Bodies.winding(on)
	local mine = Players.LocalPlayer.Character and people[Players.LocalPlayer.Character]
	if mine then
		mine.winding = on
	end
end

-- You fired over the shoulder (Client.Guns): your arms take the kick like anybody's.
function Bodies.fired(character)
	local person = people[character]
	if person then
		person.shotAt, person.kick = os.clock(), 1
	end
end

-- The gun in somebody else's hands: the slide, the pump, the magazine, and the hand
-- doing it. Returns how the whole gun tips, and where the left hand has moved to.
local LEFTREST = V3(-0.3, -0.24, 0.53) -- the left wrist at rest, from the gun's grip
local BAGHANG = V3(-1.36, -1.3, 0.02) -- the left wrist with a duffel bag hanging from it (same frame as ACTS): clear of the leg

-- The bag hangs straight down from the fist and swings: forward and back as you speed up, slow down
-- and step, and outward when you turn. A heavy pendulum, so it's always a little behind you.
local function hang(person, character, root, flat, speed, dt)
	local bag = character:FindFirstChild("HeldDuffel")
	local weld = bag and bag.PrimaryPart and bag.PrimaryPart:FindFirstChild("Hang")
	local hand = character:FindFirstChild("LeftHand")
	if not weld or not hand then
		person.hang = nil
		return
	end
	local h = person.hang
	if not h then
		h = { a = 0, va = 0, b = 0, vb = 0, flat = flat }
		person.hang = h
	end
	dt = math.min(dt, 1 / 20)
	local push = root.CFrame:VectorToObjectSpace((flat - h.flat) / math.max(dt, 1 / 240))
	h.flat = flat
	local step = math.sin(person.stride * 0.5) * clamp(speed / 14, 0, 1)
	h.va += (clamp(push.Z, -60, 60) * 0.35 - 34 * (h.a - step * 0.2) - 4.2 * h.va) * dt
	h.vb += (clamp(push.X, -60, 60) * -0.2 - 46 * h.b - 6 * h.vb) * dt
	h.a, h.b = clamp(h.a + h.va * dt, -0.6, 0.6), clamp(h.b + h.vb * dt, -0.45, 0.1)
	h.va *= math.abs(h.a) > 0.59 and 0.5 or 1
	local _, yaw = root.CFrame:ToOrientation()
	weld.C0 = CF(0, -0.08, 0) * hand.CFrame.Rotation:Inverse() * ANG(0, yaw, 0) * ANG(h.a, 0, h.b - 0.06) * ANG(0, rad(90), 0)
end
local function work(person, now)
	local g = person.grips
	local look = g.look
	local name = person.character:GetAttribute("Reloading")
	if name ~= g.step then
		g.step, g.stepAt = name, now
	end
	local steps = look.Reload
	local moving = name and (name == "Only" and steps or steps[name:match("%a+")]) or nil
	local since = now - (person.shotAt or 0)
	local cycling = not moving and since < look.Cycle.Seconds
	local t = moving and now - g.stepAt or since
	local rest = look.LeftBody and look.LeftBody * TOOL_SCALE or Vector3.zero
	if not moving and not cycling and g.still then
		return HOMEPOSE, LEFTREST + rest, look.Left
	end
	g.still = not moving and not cycling
	local doing = moving or cycling and look.Cycle or {}
	-- how far the left arm came up short last time: the hand (and what it holds) stops there too
	local miss = CF(g.miss or Vector3.zero)
	for piece, joint in g.joints do
		local track = doing.Parts and doing.Parts[piece]
		local inHand = track and Weapons.held(doing)[piece]
		inHand = inHand and t >= inHand.from and t <= inHand.to
		joint.weld.C0 = track and (inHand and miss or HOMEPOSE) * g.origin * small(Weapons.piece(doing, piece, t)) * g.origin:Inverse() * joint.base or joint.base
		local hide = doing.Hide and doing.Hide[piece]
		joint.weld.Parent.LocalTransparencyModifier = hide and Motion.inside(hide, t) and 1 or 0
	end
	-- the left wrist rides with whichever hand piece is showing: same turn, same place, no lag
	local held = g.tool.Grip:Inverse() -- the handle, seen from the gun
	local left, which = LEFTREST + V3(-0.1, -0.6, 0.4), nil -- out of sight, getting something
	for i, hand in g.list do
		if i == 1 then
			continue -- the one holding it stays put
		end
		local visible = hand == look.Left
		if doing.Show then
			visible = doing.Show[hand] ~= nil and Motion.inside(doing.Show[hand], t)
		end
		local shift = doing.Hands and doing.Hands[hand] and Motion.at(doing.Hands[hand], t) or HOMEPOSE
		for _, piece in g.hands[hand] do
			piece.weld.C0 = (visible and miss or HOMEPOSE) * g.origin * small(shift) * g.origin:Inverse() * piece.base
		end
		g[hand] = visible
		if visible then
			local move = held * g.origin * small(shift) * g.origin:Inverse() * held:Inverse()
			left, which = move * (LEFTREST + (hand == "LeftMagazine" and V3(0, -0.2, 0) or rest)), hand
		end
	end
	return doing.Gun and small(Motion.at(doing.Gun, t)) or HOMEPOSE, left, which
end

-- Which way they're looking: players, wherever their camera points; everybody else,
-- at whoever is close, now and then.
local function gaze(person, now)
	local character, root = person.character, person.root
	if person.player then
		return clamp(character:GetAttribute("Yaw") or 0, -1.1, 1.1) * (math.abs(character:GetAttribute("Yaw") or 0) > 2.3 and 0 or 1), clamp(character:GetAttribute("Pitch") or 0, -0.6, 0.5)
	end
	if math.noise(now * 0.16, person.phase) < -0.12 then
		return 0, 0 -- minding their own business
	end
	local near, best = 15, nil
	for _, player in Players:GetPlayers() do
		local other = player.Character and player.Character:FindFirstChild("Head")
		local away = other and (other.Position - root.Position).Magnitude or 99
		if away < near then
			near, best = away, other
		end
	end
	if not best then
		return math.noise(now * 0.3, person.phase + 7) * 0.9, 0
	end
	local to = root.CFrame:PointToObjectSpace(best.Position) - V3(0, 1.4, 0)
	local yaw = math.atan2(-to.X, -to.Z)
	if math.abs(yaw) > 1.75 then
		return 0, 0
	end
	return clamp(yaw, -1.1, 1.1), clamp(math.atan2(to.Y, V3(to.X, 0, to.Z).Magnitude), -0.4, 0.4)
end

local tools = { resting = resting, setPose = setPose, stretch = stretch, ends = ends, rig = rig, stance = stance, ease = ease }

RunService.PreSimulation:Connect(function(dt)
	local eye = workspace.CurrentCamera.CFrame.Position
	local far, now = Settings.level().People, os.clock()
	for character, person in people do
		local root, humanoid = person.root, person.humanoid
		if root.Parent and humanoid.Health > 0 and (root.Position - eye).Magnitude < far then
			if Workouts.draw(person, tools, dt) then -- a set of something: the whole body is busy
				continue
			end
			local tool = character:FindFirstChildOfClass("Tool")
			local armed = tool ~= nil and tool:GetAttribute("IsWeapon") == true
			if armed and not person.right then
				armed = rig(person)
			end

			-- leaning into it
			local velocity = root.AssemblyLinearVelocity
			local flat = Vector3.new(velocity.X, 0, velocity.Z)
			local speed = flat.Magnitude
			local look = root.CFrame.LookVector
			local turning = clamp(person.look:Cross(look).Y / math.max(dt, 1 / 240), -6, 6)
			local gaining = clamp((speed - person.speed) / math.max(dt, 1 / 240), -40, 40)
			person.look, person.speed = look, ease(person.speed, speed, 12, dt)
			local ahead = clamp(flat:Dot(look) / 20, -1, 1)
			person.lean = ease(person.lean, rad(ahead * 7 + gaining * 0.08), 8, dt)
			person.bank = ease(person.bank, rad(turning * 2.2) * clamp(speed / 12, 0, 1), 7, dt)
			person.crouch = ease(person.crouch, (character:GetAttribute("Crouching") or character:GetAttribute("Boarding") or character:GetAttribute("Lifting")) and 1 - (character:GetAttribute("Peek") or 0) or 0, 11, dt)
			person.sit = ease(person.sit, character:GetAttribute("Seated") and 1 or 0, 9, dt)
			-- climbing, landing, sidestepping
			local climbing = character:GetAttribute("Climbing") == true
			person.climb = ease(person.climb, climbing and 1 or 0, climbing and 16 or 9, dt)
			if velocity.Y < -14 then
				person.falling = math.max(person.falling, -velocity.Y)
			elseif person.falling > 0 and velocity.Y > -4 then
				person.squash = clamp((person.falling - 10) / 45, 0.15, 1)
				person.falling = 0
			end
			person.squash = ease(person.squash, 0, 5.5, dt)
			local side = 0
			if speed > 2 and person.climb < 0.1 then
				local going = root.CFrame:VectorToObjectSpace(flat)
				side = math.atan2(-going.X, -going.Z)
				if math.abs(side) > rad(100) then -- backing up
					side -= math.sign(side) * math.pi
				end
				side = clamp(side, rad(-50), rad(50)) * 0.8
			end
			person.twist = ease(person.twist, side, 9, dt)
			person.stride += speed * dt * 1.05
			local hurt = humanoid.Health / humanoid.MaxHealth < Config.LimpBelow or (character:GetAttribute("LimpUntil") or 0) > workspace:GetServerTimeNow()
			person.limp = ease(person.limp, hurt and 1 or 0, 4, dt)
			person.effort = ease(person.effort, (character:GetAttribute("Winded") or character:GetAttribute("Sprinting")) and 1 or 0, 0.8, dt)

			local tuck = rad(armed and 14 or 24) * person.crouch + rad(26) * person.climb + rad(16) * person.squash + rad(7) * person.limp
			local dip = person.squash * 0.75 + math.abs(math.sin(person.stride * 0.5)) * 0.12 * person.limp * clamp(speed / 5, 0, 1)
			local busy = (person.act or 0) > 0.02 and person.doing
			if busy and busy.bob then
				dip += busy.bob * person.act * (0.5 + 0.5 * math.sin((now + person.phase) * busy.beat)) * (1 - clamp(speed / 3, 0, 1))
			end
			if character:GetAttribute("Shock") then -- every muscle at once
				tuck += math.noise(now * 31, person.phase) * rad(9)
				person.bank += math.noise(person.phase, now * 29) * rad(5)
			end
			if person.waist then
				local peek = character:GetAttribute("Lean") or 0
				local wince = math.sin(person.stride * 0.5) * rad(7) * person.limp * clamp(speed / 5, 0, 1)
				local still = person.crouch * (1 - clamp(speed / 4, 0, 1)) -- squatting: hips back and down, weight over the feet
				pose(person.waist, CF(0, -dip - still * 0.12, still * 0.34) * ANG(0, person.twist, 0), ANG(-person.lean - tuck, 0, person.bank - rad(peek * 12) + wince - rad(5) * (person.bag or 0)))
			end
			if person.waist and person.sit > 0.01 then -- hips flat on the seat, leaning back a little
				local base = resting(person.waist)
				setPose(person.waist, base, base:Lerp(ANG(rad(5), 0, 0), person.sit))
			end
			if person.middle then
				local breath = math.sin(now * (1.5 + person.effort * 2.6) + person.phase) * rad(1 + person.effort * 2.2)
				pose(person.middle, ANG(0, -person.twist + (person.swingTwist or 0) * (person.fist or 0), 0), ANG(breath, 0, 0))
			end
			if person.neck then
				local yaw, pitch = gaze(person, now)
				local doing = ACTS[character:GetAttribute("Act")]
				if doing and doing[3] and math.noise(now * 0.2, person.phase) < 0.25 then
					yaw, pitch = 0, doing[3] -- reading something
				elseif doing and doing.sweep and math.abs(yaw) < 0.2 then
					yaw = clamp(math.noise(now * 0.38, person.phase + 3) * 2.6, -1.1, 1.1)
				end
				if doing and doing.nod then
					pitch += math.sin((now + person.phase) * doing.beat) * rad(7)
				end
				person.headYaw, person.headPitch = ease(person.headYaw, yaw, 6, dt), ease(person.headPitch, pitch, 6, dt)
				-- took a punch: the head snaps back and away from it
				local flinch = character:GetAttribute("Flinch")
				if flinch ~= person.flinchSeen then
					person.flinchSeen, person.flinchAt = flinch, now
					local from = character:GetAttribute("FlinchWay")
					person.flinchSide = typeof(from) == "Vector3" and (root.CFrame:PointToObjectSpace(from).X > 0 and 1 or -1) or 0
				end
				local since = now - (person.flinchAt or -9)
				local snap = since < 0.7 and math.min(since / 0.04, 1) * math.exp(-since * 7) or 0
				-- the head stays up when the back bends
				pose(person.neck, ANG(0, person.headYaw * 0.8 + (person.flinchSide or 0) * rad(24) * snap, 0) * ANG(person.headPitch * 0.75 + tuck * 0.7 + rad(32) * snap, 0, 0), HOMEPOSE)
			end
			if (person.crouch > 0.01 or person.sit > 0.01) and person.waist and (person.feet or stance(person)) then
				plant(person, person.sit, person.crouch, speed)
			end
			local down = person.crouch < 0.01 and person.sit < 0.01 and Config.CrouchDrop * person.climb * 0.85 + dip or 0
			if person.legs and down > 0.01 then -- knees out front, feet where they were
				local bend = math.acos(clamp(1 - down / person.shin, 0.2, 1))
				for _, leg in { "Left", "Right" } do
					local hip, knee, ankle = person.legs[leg .. "Hip"], person.legs[leg .. "Knee"], person.legs[leg .. "Ankle"]
					pose(hip, ANG(bend + tuck, 0, 0), HOMEPOSE)
					pose(knee, ANG(-bend * 2, 0, 0), HOMEPOSE)
					pose(ankle, ANG(bend, 0, 0), HOMEPOSE)
				end
			end

			if person.grips and (not armed or person.grips.tool ~= tool) then
				letGo(person)
			end
			if armed and person.right and not person.grips then
				grips(person, tool)
			end
			local pose, left, which = HOMEPOSE, LEFTREST, nil
			if person.grips then
				-- you see your own hands in first person (Client.Guns), your body's over the shoulder
				local mine = character == Players.LocalPlayer.Character and not Players.LocalPlayer:GetAttribute("Shoulder")
				local g = person.grips
				pose, left, which = work(person, now)
				local bagged = character:GetAttribute("Bag") ~= nil -- the left hand's holding a duffel bag
				character.RightHand.LocalTransparencyModifier = 1
				character.LeftHand.LocalTransparencyModifier = (g.look.OneHand or bagged) and 0 or 1
				for hand, pieces in g.hands do
					local visible = hand == g.list[1] or g[hand] and not (bagged and hand == g.look.Left)
					for _, piece in pieces do
						piece.part.LocalTransparencyModifier = (mine or not visible) and 1 or 0
					end
				end
			end

			-- a duffel bag (Server.Inventory): the left arm hangs straight with it, a little out from the body
			person.bag = ease(person.bag or 0, character:GetAttribute("Bag") and 1 or 0, 8, dt)
			if person.bag > 0.02 and person.hold < 0.05 and (person.right or rig(person)) then
				local a, b = ends(person.waist)
				local c, d = ends(person.middle)
				local torso = a * person.waist.Transform * b:Inverse() * c * person.middle.Transform * d:Inverse()
				stretch(person.left, torso, torso * CF(0, -person.chest.Y, 0) * BAGHANG, nil, person.bag)
			end
			if person.bag > 0.02 then
				hang(person, character, root, flat, speed, dt)
			end
			if person.climb > 0.02 and person.hold < 0.05 and (person.right or rig(person)) then -- hands on the edge
				local a, b = ends(person.waist)
				local c, d = ends(person.middle)
				local torso = a * person.waist.Transform * b:Inverse() * c * person.middle.Transform * d:Inverse()
				stretch(person.right, torso, V3(0.7, 0.15, -1.15), nil, person.climb)
				stretch(person.left, torso, V3(-0.7, 0.15, -1.15), nil, person.climb)
			end
			-- fists up (Server.Brawl): guard, jabs left and right, the big swing, blocking
			local fists = not armed and character:GetAttribute("Fists") == true and person.sit < 0.05
			local thrown = character:GetAttribute("Punch")
			if thrown ~= person.punchSeen then
				person.punchSeen = thrown
				local kind, n = tostring(thrown):match("^(%a+):(%d+)$")
				if kind then
					person.punch = { kind = kind, left = tonumber(n) % 2 == 1, at = now }
				end
			end
			person.fist = ease(person.fist or 0, fists and 1 or 0, 10, dt)
			if person.fist > 0.02 and person.hold < 0.05 and (person.right or rig(person)) then
				local a, b = ends(person.waist)
				local c, d = ends(person.middle)
				local torso = a * person.waist.Transform * b:Inverse() * c * person.middle.Transform * d:Inverse()
				local frame = torso * CF(0, -person.chest.Y, 0)
				local r, l = fistPose(person, character, now, dt)
				stretch(person.right, torso, frame * r, nil, person.fist)
				stretch(person.left, torso, frame * l, nil, person.fist)
			end
			local doing = not armed and not fists and (character:GetAttribute("Crate") and ACTS.Crate or ACTS[character:GetAttribute("Act")] or character:GetAttribute("Lying") and ACTS.Sleep or character:GetAttribute("Seated") and ACTS.Lap or person.crouch > 0.5 and speed < 1.5 and ACTS.Low) or nil
			person.act = ease(person.act or 0, doing and 1 or 0, 6, dt)
			person.doing = doing or person.doing
			screen(person, doing == ACTS.Phone or doing == ACTS.Burner or doing == ACTS.Film)
			if person.act > 0.02 and person.hold < 0.05 and (person.right or rig(person)) then
				local a, b = ends(person.waist)
				local c, d = ends(person.middle)
				local torso = a * person.waist.Transform * b:Inverse() * c * person.middle.Transform * d:Inverse()
				for i, limb in { person.right, person.left } do
					local at = person.doing[i]
					if at then
						if person.doing.move then
							at += person.doing.move(i, now + person.phase)
						end
						stretch(limb, torso, torso * CF(0, -person.chest.Y, 0) * at, nil, person.act)
					end
				end
			end
			if person.right then
				person.hold = ease(person.hold, armed and 1 or 0, 12, dt)
				local look = person.grips and person.grips.look or Weapons.Pistol
				local thump = look.Handling.Kick.Back / 5.6
				local aiming = character:GetAttribute("Aiming") == true
				local reloading = character:GetAttribute("Reloading") ~= nil
				person.raise = ease(person.raise, reloading and 0.55 or aiming and 1 or person.shotAt and now - person.shotAt < 1.2 and 0.9 or 0, 9, dt)
				person.kick = ease(person.kick or 0, 0, 12, dt)
				person.pitch = ease(person.pitch or 0, character:GetAttribute("Pitch") or 0, 14, dt)
				local up = CF(0.12, 1.28, 0) * ANG(person.pitch, 0, 0) * look.Body.Up * CF(0, 0, person.kick * 0.2 * thump) * ANG(person.kick * 0.22 * thump, 0, 0)
				local low = look.Body.Low * ANG(person.pitch * 0.3, 0, 0)
				-- a different hand showing (support to magazine): ease across, then stay locked on
				if which ~= person.leftWhich then
					person.leftCarry = (person.leftSpot or left) - left
					person.leftWhich = which
				end
				person.leftCarry = (person.leftCarry or Vector3.zero) * math.exp(-22 * dt)
				person.leftSpot = left + person.leftCarry
				if person.hold > 0.01 then
					local a, b = ends(person.waist)
					local c, d = ends(person.middle)
					local torso = a * person.waist.Transform * b:Inverse() * c * person.middle.Transform * d:Inverse()
					-- the gun goes where the chest goes: ducking or leaning takes it along, still level
					local gunCF = CF(torso.Position - person.chest + torso:VectorToWorldSpace(V3(0, 0.7, 0)) - V3(0, 0.7, 0)) * low:Lerp(up, person.raise) * pose
					local hand = gunCF * person.grip
					local _, wrist = ends(person.right.wrist)
					local goal = hand * wrist.Position
					local reached = stretch(person.right, torso, goal, hand.Rotation, person.hold)
					-- the gun is where the right hand really got to, so the left hand goes there too
					local real = CF((reached - goal) * person.hold) * gunCF
					local want = real * person.leftSpot
					local bagged = person.bag > 0.5 and not reloading -- (it comes up to change the magazine, bag and all)
					local got = stretch(person.left, torso, bagged and torso * CF(0, -person.chest.Y, 0) * BAGHANG or look.OneHand and torso * V3(-0.72, -0.5, -0.62) or want, nil, person.hold)
					if person.grips and not look.OneHand and not bagged then
						local short = person.hold > 0.9 and (got - want) or Vector3.zero
						person.grips.miss = (real * person.grips.tool.Grip:Inverse()):VectorToObjectSpace(short)
					end
				end
			end
		end
	end
end)

-- Somebody else fired. hits = { { P = where, N = which way the surface faces, I = what, F = somebody }, ... }
remotes:WaitForChild("ShotFx").OnClientEvent:Connect(function(character, kind, hits)
	local look, item = Weapons[kind], Items[kind]
	local tool = character and character:FindFirstChildOfClass("Tool")
	local handle = tool and tool:FindFirstChild("Handle")
	local muzzle
	if handle and tool:GetAttribute("Kind") == kind then
		local person = people[character]
		if person then
			person.shotAt, person.kick = os.clock(), 1
		end
		local middle = CF(-models[kind].Frame:GetAttribute("Offset") * TOOL_SCALE)
		muzzle = handle.CFrame * middle * CF(look.Muzzle * TOOL_SCALE)
		if look.Melee then
			if person then
				person.kick = 0
			end
			Audio.play(look.Sounds.Swing, handle)
		elseif look.Wires then
			Fx.wires(muzzle.Position, hits[1].P, hits[1].F)
		else
			Fx.muzzle(muzzle, look.Flash * 0.85)
		end
		if not look.Melee then
			Audio.shot(look, handle)
		end
		for _, event in look.Cycle.Events do
			task.delay(event[1], function()
				if not handle.Parent then
					return
				elseif event[2] == "eject" then
					Fx.casing(look.Shell, handle.CFrame * middle * CF(look.Port * TOOL_SCALE), handle.CFrame.RightVector * 7 + V3(0, 6, 0), 0.6)
				elseif event[2] == "sound" then
					Audio.play(event[3], handle, { Vol = event[4] })
				end
			end)
		end
	end
	if look.Melee then
		task.delay(0.16, Fx.slash, hits[1].P, hits[1].N, hits[1].I, hits[1].F)
		return
	end
	-- where it came from: the muzzle, or their head if we can't see the gun (streamed out, NPCs)
	local head = character and character:FindFirstChild("Head")
	local from = muzzle and muzzle.Position or head and head.Position
	for _, hit in look.Wires and {} or hits do
		Fx.impact(hit.P, hit.N, hit.I, hit.F, 1 / (item.Pellets or 1) ^ 0.6, from)
	end
	if from and hits[1] and not look.Wires and character ~= Players.LocalPlayer.Character then
		local rest = {}
		for i = 2, #hits do
			rest[i - 1] = hits[i].P
		end
		Audio.whiz(from, hits[1].P, rest)
	end
end)

return Bodies
