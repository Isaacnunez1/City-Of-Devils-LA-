--[[
	Workouts: what a set looks like (Server.Muscle runs it, Shared.Fitness has the timing). Client.Bodies
	asks draw() for everybody near you. The root never moves: each rep is a few key poses (where the hips,
	wrists and ankles are, from the root), worked out for that body's own arms and legs, and eased between.
	Character attributes: Workout (kind), WorkAt (server time), WorkBench (the bench whose bar moves),
	WorkHigh (how high the pull-up bar is).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fitness = require(ReplicatedStorage.Shared.Fitness)

local Workouts = {}
local CF, ANG, rad, V3 = CFrame.new, CFrame.Angles, math.rad, Vector3.new

local function ease(t)
	return t * t * (3 - 2 * t)
end

local function mirror(v)
	return V3(-v.X, v.Y, v.Z)
end

-- b = this body: G ground, hip and sh (how far the hip and shoulder joints are from the middle of the
-- pelvis), leg, arm, sole (ankle above the ground), wide (half the shoulders), rest (pelvis standing).
-- A key: at (0..1), P pelvis, bend chest, R right wrist, F right ankle, toe foot pitch. The left side
-- mirrors the right unless L is given.

-- Face down on the toes and hands. high = the shoulders above the ground, z = where the hands are.
local function plank(b, at, high, z)
	local long = b.leg * 0.98 - b.hip + b.sh
	local straight = math.sqrt(long ^ 2 - (b.up - 0.5) ^ 2)
	local ankle = V3(0.28, b.G + 0.5, z + straight)
	local a = math.asin(math.clamp((high - 0.5) / long, -0.2, 0.9))
	local d = V3(0, math.sin(a), -math.cos(a))
	local middle = V3(0, ankle.Y, ankle.Z) + d * (b.leg * 0.98 - b.hip)
	return { at = at, P = CF(middle) * ANG(a - math.pi / 2, 0, 0), bend = 0, R = V3(b.wide + 0.12, b.G + 0.3, z), F = ankle, toe = -72 }
end

local function standing(b, at, lift, arms)
	lift = lift or 0
	local p = b.rest + V3(0, lift, 0)
	return { at = at, P = CF(p), bend = 0, toe = lift > 0.4 and -35 or 0, F = V3(0.42, b.G + b.sole + lift, 0),
		R = arms or p + V3(b.wide + 0.22, b.sh - b.arm * 0.96, -0.05) }
end

local KINDS = {}

function KINDS.PushUp(b)
	local z = -(b.leg - b.hip + b.sh) * 0.5
	return { plank(b, 0, b.up, z), plank(b, 0.46, 0.78, z), plank(b, 0.54, 0.78, z), plank(b, 1, b.up, z) }, { arm = V3(1, 0.35, 0.8), neck = 28 }
end

function KINDS.Burpee(b)
	local z = -1.15
	local function squat(at)
		return { at = at, P = CF(0, b.G + b.sole + 0.95, 0.75) * ANG(rad(-58), 0, 0), bend = -18, R = V3(b.wide * 0.8, b.G + 0.3, z), F = V3(0.45, b.G + b.sole, 0.1), toe = -14 }
	end
	local up = b.rest + V3(b.wide * 0.75, b.sh + b.arm * 0.95 + 1.2, -0.1)
	return {
		standing(b, 0), squat(0.13), plank(b, 0.25, b.up, z), plank(b, 0.37, 0.78, z), plank(b, 0.49, b.up, z), squat(0.61),
		standing(b, 0.7, 0), standing(b, 0.79, 1.25, up), standing(b, 0.89, 0), standing(b, 1),
	}, { arm = V3(0.8, 0.1, 0.6), neck = 14 }
end

function KINDS.SitUp(b)
	local function key(at, lean, bend)
		local P = CF(0, b.G + 0.62, 0.35) * ANG(rad(lean), 0, 0)
		return { at = at, P = P, bend = bend, R = b.chest(P, rad(bend)) * V3(0.62, b.ear, -0.12), F = V3(0.4, b.G + b.sole, 0.35 - b.leg * 0.78), toe = 0 }
	end
	return { key(0, 84, 0), key(0.42, 34, -42), key(0.52, 34, -42), key(1, 84, 0) }, { arm = V3(1, 0.3, -0.5), knee = V3(0.1, 1, 0), neck = -12 }
end

function KINDS.Bar(b, high)
	high = b.G + (high or 7) - 0.1
	local hand = V3(b.wide + 0.25, high, 0)
	local function key(at, shoulder, z, lean)
		local P = CF(0, shoulder - b.sh, z) * ANG(rad(lean), 0, 0)
		local hip = P * V3(0, b.hip, 0)
		local low = math.max(hip.Y - b.leg * 0.94, b.G + b.sole + 0.1)
		return { at = at, P = P, bend = 0, R = hand, F = V3(0.3, low, hip.Z + 0.5), toe = -42 }
	end
	local hang, top = high - b.arm * 0.97, high - 0.5
	return { key(0, hang, 0.12, 2), key(0.4, top, 0.5, 11), key(0.52, top, 0.5, 11), key(1, hang, 0.12, 2) }, { arm = V3(1, -0.9, -0.25), neck = 16 }
end

function KINDS.Curl(b)
	local low, mid, top = V3(b.wide + 0.2, b.sh - b.arm * 0.94, -0.12), V3(b.wide + 0.16, b.sh - b.arm * 0.55, -b.arm * 0.6), V3(b.wide + 0.06, b.sh - 0.35, -0.72)
	local function key(at, right, left, bend)
		local k = standing(b, at)
		k.bend, k.R, k.L = bend, b.rest + right, b.rest + mirror(left)
		return k
	end
	return { key(0, low, low, 0), key(0.12, mid, low, 2), key(0.24, top, low, 4), key(0.3, top, low, 4), key(0.4, mid, low, 1), key(0.5, low, low, 0),
		key(0.62, low, mid, 2), key(0.74, low, top, 4), key(0.8, low, top, 4), key(0.9, low, mid, 1), key(1, low, low, 0) }, { arm = V3(0.2, -1, 0.5), weights = true }
end

function KINDS.Bench(b) -- on your back on the pad, the rack behind your head
	local pad, chest = b.G + 1.75, 0.95
	local P = CF(0, pad + 0.56, chest - b.sh) * ANG(math.pi / 2, 0, 0)
	local function key(at, high, z)
		return { at = at, P = P, bend = 0, R = V3(b.wide + 0.3, pad + 0.56 + high, z), F = V3(1.05, b.G + b.sole, chest - b.sh - b.leg * 0.62), toe = 0, bar = CF(0, pad + 0.56 + high + 0.18, z) }
	end
	local long = b.arm * 0.95
	return { key(0, long, chest), key(0.42, 0.66, chest - 0.35), key(0.5, 0.66, chest - 0.35), key(0.9, long, chest), key(1, long, chest) }, { arm = V3(1, -0.5, -0.4), knee = V3(0.3, 1, -0.4), neck = 0 }
end

-- Measures one body, once.
local function measure(person, tools)
	local ends = tools.ends
	local a, b = ends(person.waist)
	local c, d = ends(person.middle)
	local pelvis = a * b:Inverse()
	local foot = person.feet[1]
	local hip = ends(foot.shoulder)
	local shoulder = ends(person.right.shoulder)
	local torso = pelvis * c * d:Inverse()
	local joint = torso * shoulder.Position
	local body = {
		G = foot.sole, sole = foot.rest.Y - foot.sole, rest = pelvis.Position,
		hip = hip.Position.Y, leg = foot.upper + foot.lower,
		sh = joint.Y - pelvis.Position.Y, wide = math.abs(joint.X), arm = person.right.upper + person.right.lower,
		a = a, b = b, c = c, d = d,
	}
	body.up = body.arm * 0.97 + 0.3 -- the shoulders with straight arms under them
	local high = torso.Position.Y
	body.chest = function(P, bend)
		return P * c * ANG(bend, 0, 0) * d:Inverse() * CF(0, -high, 0) -- (the ACTS frame: y from the root)
	end
	body.ear = joint.Y + 0.75
	return body
end

local function blend(p, q, t)
	return {
		P = p.P:Lerp(q.P, t), bend = p.bend + (q.bend - p.bend) * t, R = p.R:Lerp(q.R, t), L = (p.L or mirror(p.R)):Lerp(q.L or mirror(q.R), t),
		F = p.F:Lerp(q.F, t), toe = p.toe + (q.toe - p.toe) * t, bar = p.bar and p.bar:Lerp(q.bar, t) or nil,
	}
end

local function at(keys, t)
	for i = 1, #keys - 1 do
		if t <= keys[i + 1].at then
			return blend(keys[i], keys[i + 1], ease(math.clamp((t - keys[i].at) / (keys[i + 1].at - keys[i].at), 0, 1)))
		end
	end
	return blend(keys[#keys], keys[#keys], 0)
end

-- The bar off its rack -------------------------------------------------------------------------------
local function benchBar(n)
	local jail = workspace:FindFirstChild("City") and workspace.City:FindFirstChild("Jail")
	local yard = jail and jail:FindFirstChild("YardSouth")
	for _, bench in yard and yard:GetChildren() or {} do
		if bench.Name == "Bench" and bench:GetAttribute("N") == n then
			local bar = bench:FindFirstChild("Barbell")
			return bar and bar.PrimaryPart and bar or nil, bench
		end
	end
	return nil
end

local function letBar(person)
	local bar = person.workBar
	if bar then
		person.workBar = nil
		if bar.model.Parent then
			bar.model:PivotTo(bar.home)
		end
	end
end

-- Dumbbells, only here on your screen
local function weights(person, on)
	if on and not person.workWeights then
		person.workWeights = {}
		for _, name in { "RightHand", "LeftHand" } do
			local hand = person.character:FindFirstChild(name)
			if hand then
				for _, p in { { 0, 0.16, 0.95 }, { -0.42, 0.62, 0.3 }, { 0.42, 0.62, 0.3 } } do
					local part = Instance.new("Part")
					part.Name, part.Shape = "WorkWeight", Enum.PartType.Cylinder
					part.Size = V3(p[3], p[2], p[2])
					part.Color, part.Material = p[1] == 0 and Color3.fromRGB(128, 128, 126) or Color3.fromRGB(40, 40, 42), Enum.Material.Metal
					part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
					local weld = Instance.new("Weld")
					weld.Part0, weld.Part1 = hand, part
					weld.C0 = CF(p[1], -hand.Size.Y * 0.3, -0.05)
					weld.Parent = part
					part.Parent = person.character
					table.insert(person.workWeights, part)
				end
			end
		end
	elseif not on and person.workWeights then
		for _, part in person.workWeights do
			part:Destroy()
		end
		person.workWeights = nil
	end
end

-- True while this body is working out (or just getting up from it): nothing else should pose it.
function Workouts.draw(person, tools, dt)
	local character = person.character
	local kind = character:GetAttribute("Workout")
	if not kind and not person.workKind then
		return false
	end
	if kind and KINDS[kind] and (kind ~= person.workKind or person.workAt ~= character:GetAttribute("WorkAt")) then
		if not (person.waist and person.middle and (person.right or tools.rig(person)) and (person.feet or tools.stance(person))) then
			return false
		end
		letBar(person)
		person.work = person.workKind and person.work or 0
		person.workKind, person.workAt = kind, character:GetAttribute("WorkAt")
		person.workBody = person.workBody or measure(person, tools)
		person.workKeys, person.workLook = KINDS[kind](person.workBody, character:GetAttribute("WorkHigh"))
		if kind == "Bench" then
			local bar, bench = benchBar(character:GetAttribute("WorkBench"))
			if bar then
				if not bench:GetAttribute("Home") then -- (only ever on this device)
					bench:SetAttribute("Home", bar:GetPivot())
				end
				person.workBar = { model = bar, home = bench:GetAttribute("Home") }
			end
		end
	end
	person.work = tools.ease(person.work or 0, kind and 1 or 0, kind and 5 or 9, dt)
	if not kind and person.work < 0.03 then
		letBar(person)
		weights(person, false)
		person.workKind = nil
		return false
	end
	local b, look, k = person.workBody, person.workLook, person.work
	local since = math.max(workspace:GetServerTimeNow() - (person.workAt or 0), 0)
	local seconds = Fitness.Kinds[person.workKind].Seconds
	local now = at(person.workKeys, kind and since % seconds / seconds or 0)
	weights(person, kind and look.weights)

	local resting, setPose, stretch = tools.resting, tools.setPose, tools.stretch
	local base = resting(person.waist)
	setPose(person.waist, base, base:Lerp(b.a:Inverse() * now.P * b.b, k))
	base = resting(person.middle)
	setPose(person.middle, base, base:Lerp(ANG(rad(now.bend), 0, 0), k))
	if person.neck then
		base = resting(person.neck)
		setPose(person.neck, base, base:Lerp(ANG(rad(look.neck or 0), 0, 0), k))
	end
	local pelvis = b.a * person.waist.Transform * b.b:Inverse()
	local torso = pelvis * b.c * person.middle.Transform * b.d:Inverse()
	for i, limb in { person.right, person.left } do
		local pole = limb.pole
		limb.pole = i == 1 and look.arm or mirror(look.arm)
		stretch(limb, torso, i == 1 and now.R or now.L, nil, k)
		limb.pole = pole
	end
	for _, limb in person.feet do
		local pole = limb.pole
		local knee = look.knee or V3(0.15, 0.1, -1)
		limb.pole = limb.way > 0 and knee or mirror(knee)
		stretch(limb, pelvis, limb.way > 0 and now.F or mirror(now.F), ANG(rad(now.toe), 0, 0), k)
		limb.pole = pole
	end
	local bar = person.workBar
	if bar and now.bar and bar.model.Parent then
		bar.model:PivotTo(bar.home:Lerp(person.root.CFrame * now.bar, math.clamp(k * 1.06, 0, 1)))
	end
	return true
end

-- Getting up: move or jump
local me = game:GetService("Players").LocalPlayer
local still = 0
game:GetService("RunService").Heartbeat:Connect(function()
	local character = me.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or not character:GetAttribute("Workout") then
		still = os.clock()
	elseif os.clock() - still > 0.8 and (humanoid.MoveDirection.Magnitude > 0.2 or humanoid.Jump) then
		still = os.clock()
		ReplicatedStorage.Remotes.Muscle:FireServer("stop")
	end
end)

function Workouts.gone(person) -- the body left your screen
	letBar(person)
end

return Workouts
