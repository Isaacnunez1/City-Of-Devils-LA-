--[[
	Letters in County (County.Mail is the data, Client.Mail the paper you read).
	They're kept (data.Mail, the last few, newest first), open on a sheet of paper that stays up till
	you put it away, and can be read again at the letter desk.
	While you're inside they come by themselves: Nene, people from the hood who like you (they miss
	you) or can't stand you (they laugh about it), your crew, and crews yours is at war with.
	Mail.send(player, from, text) is how anything else writes to them. A CO hands it over.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local County = require(ReplicatedStorage.Shared.County)
local Data = require(script.Parent.Data)
local Dialog = require(script.Parent.Dialog)
local Jail = require(script.Parent.Jail)
local Orgs = require(script.Parent.Orgs)
local Remotes = require(script.Parent.Remotes)
local Reputation = require(script.Parent.Reputation)
local Residents = require(script.Parent.Residents)
local War = require(script.Parent.War)

local M = County.Mail
local L = M.Lines

local Mail = {}

local rng = Random.new()
local due = {} -- [player] = os.clock() the next one gets written
local waiting = {} -- [player] = how many are at the desk with nobody's hand on them yet
local handing = {} -- [player] = true

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function box(player)
	local data = Data.get(player)
	if not data then
		return nil
	end
	data.Mail = data.Mail or {}
	return data.Mail
end

function Mail.count(player)
	local list = box(player)
	return list and #list or 0
end

function Mail.open(player) -- the paper, newest on top
	local list = box(player)
	if not list or #list == 0 then
		return
	end
	local pages = {}
	for _, letter in list do
		table.insert(pages, { letter.F, letter.T })
		letter.New = nil
	end
	waiting[player] = nil
	Remotes.Mail:FireClient(player, pages)
end

function Mail.send(player, from, text)
	local list = box(player)
	if not list then
		return
	end
	table.insert(list, 1, { F = from, T = text, New = true })
	while #list > M.Keep do
		table.remove(list)
	end
	waiting[player] = true
end

local function ready(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or Jail.booking(player) or Dialog.talking(player) or player.Character:GetAttribute("Fists") then
		return nil
	end
	for _, name in { "InHole", "Visiting", "Transfer", "Downed", "KnockedOut", "Stunned", "HandsUp", "Booked", "Sleeping", "OnScreen", "Showering", "Tray", "BookStep" } do
		if player:GetAttribute(name) then
			return nil
		end
	end
	return root
end

local function hand(player) -- a CO walks over with it, or it comes under the cell door
	local root = ready(player)
	local list = box(player)
	if not root or not list or not list[1] or not list[1].New then
		return
	end
	handing[player] = true
	local from = list[1].F
	local guard = not Jail.shut() and Jail.nearestGuard(root.Position)
	local part, words = root, L.Door:format(from)
	if guard and not guard.busy and (guard.person.root.Position - root.Position).Magnitude < 70 then
		guard.busy = true
		local there = guard.person:go(root.Position + (guard.person.root.Position - root.Position).Unit * 4, 11)
		root = ready(player)
		if there and root and (guard.person.root.Position - root.Position).Magnitude < 14 then
			guard.person:face(root.Position)
			guard.person:say(pick(L.Call):format(player.DisplayName))
			part, words = guard.person.root, L.Hand:format(from)
		else
			part = nil
		end
		task.delay(3, function()
			guard.busy = nil
		end)
	end
	if part and root then
		waiting[player] = nil
		Dialog.open(player, part, "Mail", words, { { "read", "Read it" }, { "leave", "Later" } }, function(key)
			if key == "read" then
				Mail.open(player)
			else
				Remotes.notify(player, L.Later)
			end
		end)
	end
	handing[player] = nil
end

-- Who writes, and what. -------------------------------------------------------------------------------
local function write(player)
	local data = Data.get(player)
	local jail = Jail.inside(player)
	if not data or not jail then
		return
	end
	local list = { { "Nene", pick(M.Nene) } }
	for _, life in Residents.list() do
		local known = data.Known and data.Known[life.id]
		if known and known.L >= M.Likes then
			for _ = 1, 2 do
				table.insert(list, { life.name, pick(M.Miss), books = true })
			end
		elseif known and known.L <= M.Hates then
			for _ = 1, 2 do
				table.insert(list, { life.name, pick(M.Mock) })
			end
		end
	end
	if Reputation.of(player) >= 20 then
		table.insert(list, { "No name on it", pick(M.Nobody) })
	end
	local org = Orgs.of(player)
	if org then
		table.insert(list, { org.record.Name, pick(M.Crew) })
		for id in org.record.Ties or {} do
			local other = Orgs.byId(id)
			if other and War.fighting(org, other) then
				for _ = 1, 3 do
					table.insert(list, { other.record.Name, pick(M.War) })
				end
			end
		end
	end
	for i = #list, 1, -1 do -- not the same hand twice in a row
		if #list > 1 and list[i][1] == jail.Wrote then
			table.remove(list, i)
		end
	end
	local letter = pick(list)
	jail.Wrote = letter[1]
	local text = letter[2]
	if letter.books and rng:NextNumber() < M.Books.Chance then
		Jail.books(player, M.Books.Pay, letter[1])
		text ..= "\n\n" .. M.Books.Text:format(M.Books.Pay)
	end
	Mail.send(player, letter[1], text)
end
Mail.write = write -- test hook

function Mail.init()
	task.spawn(function()
		while true do
			task.wait(2)
			for _, player in Players:GetPlayers() do
				if not Jail.inside(player) then
					due[player] = nil
				elseif not due[player] then
					due[player] = os.clock() + rng:NextNumber(M.First[1], M.First[2])
				elseif os.clock() > due[player] then
					due[player] = os.clock() + rng:NextNumber(M.Every[1], M.Every[2])
					write(player)
				end
				if waiting[player] and due[player] and not handing[player] then
					task.spawn(hand, player)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		due[player], waiting[player], handing[player] = nil, nil, nil
	end)
end

return Mail
