--[[
	Cellie: the one you share a cell with (Cellblock.Cellie). He has the top bunk (Jail.bunks), you have
	the bottom one. He introduces himself, and talks in the dark after lights out.
	Lights out means lying down: on your feet with the doors shut, a CO comes to the bars and says so,
	twice, and then it's a write-up (once a night).
	Test hook: Cellie.state(player).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local C = require(ReplicatedStorage.Shared.Cellblock).Cellie
local Jail = require(script.Parent.Jail)
local Remotes = require(script.Parent.Remotes)

local Cellie = {}

local rng = Random.new()
local nights = {} -- [player] = { at = when they get told next, told, talk = when he says something, line = { lines } }

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

function Cellie.of(player)
	local index = Jail.cellOf(player)
	for _, one in Jail.crowd do
		if one.bunk and index and one.bunk.cell == index and one.person:alive() then
			return one
		end
	end
	return nil
end

local function home(one, player) -- both in the cell
	local bunk = Jail.cellAt(Jail.cellOf(player))
	return bunk and Jail.inCell(player, 7) and (one.person.root.Position - bunk.Position).Magnitude < 8
end

local function hello(player, jail, one)
	jail.Cellie = one.who.Key
	one.until_ = os.clock() + 9
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root and not one.person.model:GetAttribute("Lying") then
		one.person:face(root.Position)
	end
	for _, line in pick(C.Hello) do
		if one.person:alive() then
			one.person:say(line)
		end
		task.wait(1.6 + #line * 0.04)
	end
end

local function tell(player, jail, night) -- a CO at the bars
	local bunk = Jail.cellAt(Jail.cellOf(player))
	local guard = Jail.nearestGuard(bunk.Position)
	if not guard or guard.busy then
		night.at = os.clock() + 5
		return
	end
	night.at = math.huge
	night.told += 1
	local told = night.told
	guard.busy = true
	guard.person:go((bunk * CFrame.new(-1.45, 0, -8)).Position, 9)
	guard.busy = nil
	guard.until_ = os.clock() + 4
	night.at = os.clock() + C.Again
	if not guard.person:alive() or Jail.inside(player) ~= jail or player:GetAttribute("Sleeping") or not Jail.shut() then
		return
	end
	guard.person:face(bunk.Position)
	guard.person:say(C.Up[math.min(told, #C.Up)])
	if told >= #C.Up then
		night.at = math.huge
		Jail.knock(player, -C.Adds)
		Remotes.notify(player, C.Written)
	end
end

local function tick(player)
	local jail = Jail.inside(player)
	if not jail or Jail.booking(player) or Jail.exempt(player) then
		nights[player] = nil
		return
	end
	local one = Cellie.of(player)
	if one and jail.Cellie ~= one.who.Key and not one.borrowed and home(one, player) then
		task.spawn(hello, player, jail, one)
	end
	if Jail.now() ~= "Lockdown" or not Jail.shut() then
		nights[player] = nil
		return
	end
	local night = nights[player]
	if not night then
		night = { at = os.clock() + C.First, told = 0, talk = os.clock() + rng:NextNumber(14, 30), line = table.clone(pick(C.Night)) }
		nights[player] = night
	end
	if one and os.clock() > night.talk and #night.line > 0 and home(one, player) then
		local text = table.remove(night.line, 1)
		night.talk = os.clock() + 3 + #text * 0.05
		one.person:say(text)
	end
	if player:GetAttribute("Sleeping") then
		night.at = math.max(night.at, os.clock() + C.Again)
	elseif os.clock() > night.at then
		task.spawn(tell, player, jail, night)
	end
end

function Cellie.state(player)
	local one = Cellie.of(player)
	local night = nights[player]
	return (one and one.who.Name or "nobody") .. " cell " .. tostring(Jail.cellOf(player)) .. " told " .. tostring(night and night.told)
end

function Cellie.init()
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				tick(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		nights[player] = nil
	end)
end

return Cellie
