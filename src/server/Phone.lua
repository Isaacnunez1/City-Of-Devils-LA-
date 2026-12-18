--[[
	Phone: who's in your contacts, texts from them, and the ready-made texts you
	can send back. Other systems add what a contact answers with Phone.onAsk.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(script.Parent.Remotes)
local Data = require(script.Parent.Data)
local Security = require(script.Parent.Security)

local Phone = {}

local handlers = {} -- [contact] = function(player, index)
local lastText = {} -- [player] = { [contact] = time }

local function publish(player)
	local data = Data.get(player)
	local known = {}
	for contact in data and data.Contacts or {} do
		if Config.Contacts[contact] then
			table.insert(known, contact)
		end
	end
	table.sort(known)
	player:SetAttribute("Contacts", table.concat(known, ","))
end

function Phone.has(player, contact)
	local data = Data.get(player)
	return data ~= nil and data.Contacts[contact] == true
end

function Phone.text(player, contact, text)
	if player.Parent then
		Remotes.PhoneMessage:FireClient(player, contact, text)
	end
end

-- Saves a number. Returns true if it's new.
function Phone.add(player, contact)
	local data = Data.get(player)
	if not data or data.Contacts[contact] then
		return false
	end
	data.Contacts[contact] = true
	publish(player)
	Remotes.notify(player, "New contact: " .. Config.Contacts[contact].Name)
	return true
end

function Phone.remove(player, contact)
	local data = Data.get(player)
	if data and data.Contacts[contact] then
		data.Contacts[contact] = nil
		publish(player)
	end
end

function Phone.onAsk(contact, handler)
	handlers[contact] = handler
end

function Phone.handlerOf(contact) -- so another module can add to a contact's answers
	return handlers[contact]
end

function Phone.setup(player)
	publish(player)
end

function Phone.cleanup(player)
	lastText[player] = nil
end

function Phone.init()
	Security.on(Remotes.PhoneAsk, { rate = 1, burst = 4, types = { "string", "number" } }, function(player, contact, index)
		local info = Config.Contacts[contact]
		if player:GetAttribute("NoPhone") or not info or not info.Asks[index] or not handlers[contact] or not Phone.has(player, contact) then
			return
		end
		local mine = lastText[player] or {}
		lastText[player] = mine
		local now = os.clock()
		if mine[contact] and now - mine[contact] < Config.TextCooldown - 0.5 then
			return
		end
		mine[contact] = now
		task.wait(Config.TextReplySeconds)
		if player.Parent then
			handlers[contact](player, index)
		end
	end)
end

return Phone
