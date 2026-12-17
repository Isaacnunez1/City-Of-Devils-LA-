--[[
	Goods: helpers for lists of stackable things: { { K = item, N = count, Q = octane or nil } }.
	Used for pockets, shelves, stashes and bodies, so they all behave the same.
]]

local Config = require(script.Parent.Config)
local Items = require(script.Parent.Items)

local Goods = {}

function Goods.key(entry)
	return entry.Q and (entry.K .. "|" .. entry.Q) or entry.K
end

function Goods.name(entry)
	local def = Items[entry.K]
	local name = def and def.Name or entry.K
	if entry.Q and (entry.K == "Can" or entry.K == "Blend") then
		for _, blend in Config.Blends do
			if entry.Q >= blend[1] then
				name = blend[2] .. (entry.K == "Can" and " can" or " blend")
				break
			end
		end
	end
	return entry.Q and (name .. ", " .. entry.Q .. " octane") or name
end

function Goods.gun(kind, ammo)
	local def = Items[kind]
	return def.Melee and def.Name or ("%s  (%d rounds)"):format(def.Name, ammo or 0)
end

function Goods.weight(list)
	local total = 0
	for _, entry in list do
		total += (Items[entry.K] and Items[entry.K].Weight or 0) * entry.N
	end
	return total
end

-- Guns and money weigh something too.
function Goods.extra(guns, cash)
	local total = (cash or 0) / Config.CashPerPound
	for _, record in guns or {} do
		total += Items[record.Kind] and Items[record.Kind].Weight or 0
	end
	return total
end

-- How many more of something fit under a weight limit.
function Goods.room(list, limit, kind)
	local each = Items[kind].Weight or 0
	if each <= 0 then
		return math.huge
	end
	return math.max(0, math.floor((limit - Goods.weight(list)) / each + 1e-4))
end

function Goods.add(list, kind, count, octane)
	if count <= 0 then
		return
	end
	octane = octane and math.floor(octane + 0.5)
	for _, entry in list do
		if entry.K == kind and entry.Q == octane then
			entry.N += count
			return
		end
	end
	table.insert(list, { K = kind, N = count, Q = octane })
end

function Goods.count(list, kind)
	local total = 0
	for _, entry in list do
		if entry.K == kind then
			total += entry.N
		end
	end
	return total
end

function Goods.find(list, key)
	for _, entry in list do
		if Goods.key(entry) == key then
			return entry
		end
	end
	return nil
end

-- Takes up to count. key = exact stack ("Can|98"), or an item name for any octane.
-- Returns how many were taken and their average octane.
function Goods.take(list, key, count)
	local taken, octane = 0, 0
	for i = #list, 1, -1 do
		local entry = list[i]
		if (entry.K == key or Goods.key(entry) == key) and taken < count then
			local n = math.min(entry.N, count - taken)
			entry.N -= n
			taken += n
			octane += (entry.Q or 0) * n
			if entry.N <= 0 then
				table.remove(list, i)
			end
		end
	end
	return taken, taken > 0 and octane > 0 and octane / taken or nil
end

return Goods
