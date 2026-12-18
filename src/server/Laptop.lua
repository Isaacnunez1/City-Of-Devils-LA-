--[[
	Laptop: the laptop you set up at home (Items.Laptop, a Decor machine). E on it opens Client.Laptop
	for its owner: your crew on a big screen (the same Crew pages as the phone) and your cameras.
	A camera is Items.HomeCam placed in any place you rent; the server works out where it looks
	and loads the city around it before the laptop shows it. Remotes.Laptop: "cam", n (which camera)
	and "shut". It only answers while you're standing at the laptop you opened.
]]

local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Machines = require(script.Parent.Machines)
local Property = require(script.Parent.Property)
local Use = require(script.Parent.Use)

local Laptop = {}

local at = {} -- [player] = the laptop (a live machine) they opened

local LOCKED = { "A password screen. It isn't yours.", "Locked. Somebody's face on the lock screen, not yours." }

-- Every camera in every place they rent, in order: { live, name }.
local function camsOf(player)
	local list = {}
	for _, place in Property.placesOf(player) do
		local count = 0
		for _, live in place.site and place.site.live or {} do
			if live.record.K == "HomeCam" and not live.gone and live.parts.Body.Parent then
				count += 1
				table.insert(list, { live = live, name = (place.address or "Your place") .. " · cam " .. count })
			end
		end
	end
	return list
end

local function names(player)
	local list = {}
	for _, cam in camsOf(player) do
		table.insert(list, cam.name)
	end
	return list
end

local function stillThere(player)
	local live = at[player]
	return live ~= nil and not live.gone and live.model.Parent ~= nil and Use.alive(player)
		and Use.near(player, live.parts.Body, 10) and not player:GetAttribute("Cuffed") and not player:GetAttribute("Downed")
end

local function open(player, live)
	if player ~= live.site.owner then
		Remotes.notify(player, LOCKED[math.random(1, #LOCKED)])
		return
	end
	at[player] = live
	Remotes.Laptop:FireClient(player, "open", names(player))
end

-- Where a camera looks from: just in front of the lens, tipped down a little.
local function eyeOf(live)
	local body = live.parts.Body
	local eye = (body.CFrame * CFrame.new(0, body.Size.Y / 2 - 0.55, -body.Size.Z / 2 - 0.2)).Position
	return CFrame.lookAt(eye, eye + body.CFrame.LookVector * 10 - Vector3.new(0, 2.4, 0))
end

Laptop.eyeOf = eyeOf -- (for tests)

function Laptop.init()
	Machines.onLaptop = open
	Security.on(Remotes.Laptop, { rate = 4, burst = 8, types = { "string", "number" } }, function(player, what, n)
		if what == "shut" then
			at[player] = nil
			return
		end
		if not stillThere(player) then
			at[player] = nil
			Remotes.Laptop:FireClient(player, "shut")
			return
		end
		if what == "cam" then
			local cam = camsOf(player)[math.floor(n)]
			if not cam then
				Remotes.Laptop:FireClient(player, "open", names(player)) -- it's gone: show the list again
				return
			end
			local cf = eyeOf(cam.live)
			pcall(player.RequestStreamAroundAsync, player, cf.Position, 5)
			Remotes.Laptop:FireClient(player, "view", n, cf, cam.name)
		elseif what == "list" then
			Remotes.Laptop:FireClient(player, "open", names(player))
		end
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		at[player] = nil
	end)
end

return Laptop
