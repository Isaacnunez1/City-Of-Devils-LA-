--[[
	Motion: plays movements written down as keys, the same way in first and third
	person. A track is { { seconds, CFrame }, ... }. It flows through the keys
	instead of stopping at each one, so nothing moves like a robot.
]]

local Motion = {}

local ready = setmetatable({}, { __mode = "k" })

local function compile(keys)
	local list = {}
	for i, key in keys do
		local axis, angle = key[2]:ToAxisAngle()
		list[i] = { t = key[1], p = key[2].Position, r = axis * angle, mp = Vector3.zero, mr = Vector3.zero }
	end
	for i = 2, #list - 1 do
		local a, b, c = list[i - 1], list[i], list[i + 1]
		local still = (a.p - b.p).Magnitude + (a.r - b.r).Magnitude < 1e-4 or (b.p - c.p).Magnitude + (b.r - c.r).Magnitude < 1e-4
		if not still then -- a hold before or after means it really stops there
			b.mp, b.mr = (c.p - a.p) / (c.t - a.t), (c.r - a.r) / (c.t - a.t)
		end
	end
	ready[keys] = list
	return list
end

function Motion.at(keys, t)
	local list = ready[keys] or compile(keys)
	local n = #list
	if t <= list[1].t or n == 1 then
		return keys[1][2]
	elseif t >= list[n].t then
		return keys[n][2]
	end
	local i = 1
	while list[i + 1].t < t do
		i += 1
	end
	local a, b = list[i], list[i + 1]
	local h = b.t - a.t
	local s = (t - a.t) / h
	local s2, s3 = s * s, s * s * s
	local w0, w1, w2, w3 = 2 * s3 - 3 * s2 + 1, (s3 - 2 * s2 + s) * h, -2 * s3 + 3 * s2, (s3 - s2) * h
	local p = a.p * w0 + a.mp * w1 + b.p * w2 + b.mp * w3
	local r = a.r * w0 + a.mr * w1 + b.r * w2 + b.mr * w3
	local angle = r.Magnitude
	return angle > 1e-5 and CFrame.new(p) * CFrame.fromAxisAngle(r / angle, angle) or CFrame.new(p)
end

-- windows = { { from, to }, ... }
function Motion.inside(windows, t)
	for _, w in windows do
		if t >= w[1] and t < w[2] then
			return true
		end
	end
	return false
end

-- Calls act(event) for everything that happens between two moments.
function Motion.events(list, from, to, act)
	for _, event in list or {} do
		if event[1] > from and event[1] <= to then
			act(event)
		end
	end
end

-- The same rotation, but around a point.
function Motion.about(point, turn)
	return CFrame.new(point) * turn * CFrame.new(-point)
end

return Motion
