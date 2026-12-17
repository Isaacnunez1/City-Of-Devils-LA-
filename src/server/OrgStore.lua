--[[
	OrgStore: saving and loading organizations. One organization is shared by
	every server its people are in, so nobody ever overwrites it: every change is
	a small step applied to the newest copy.

	  * Each step has its own ID and the record remembers the last ones, so a step
	    that gets retried can't pay twice.
	  * Small things (the cut, who made what) pile up in "pending" and go in
	    together every little while.
	  * The Street Fund lives in this server. The record keeps a note of it, so if
	    the server crashes the money finds its way back to the Vault.
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local OrgStore = {}

local store = DataStoreService:GetDataStore("Orgs_v1")
local names = DataStoreService:GetDataStore("OrgNames_v1")

local LOG_SIZE = 40
local OPS_SIZE = 40
local LOST_FUND_SECONDS = 900 -- a server this quiet has crashed

local open = {} -- [id] = org

local function key(id)
	return "org_" .. id
end

local function nothing()
	return { vault = 0, made = {}, log = {}, nudge = {} }
end

local function isNothing(batch)
	return batch.vault == 0 and next(batch.made) == nil and #batch.log == 0 and next(batch.nudge) == nil
end

function OrgStore.log(record, who, text)
	table.insert(record.Log, { t = os.time(), w = who, x = text })
	while #record.Log > LOG_SIZE do
		table.remove(record.Log, 1)
	end
end

local function remember(record, id)
	table.insert(record.Ops, id)
	while #record.Ops > OPS_SIZE do
		table.remove(record.Ops, 1)
	end
end

local function applyBatch(record, batch)
	if table.find(record.Ops, batch.id) then
		return -- it did go through last time
	end
	remember(record, batch.id)
	record.Vault += batch.vault
	for uid, amount in batch.made do
		local member = record.Members[uid]
		if member then
			member.M += amount
			member.T += amount
		end
	end
	for path, by in batch.nudge do -- "Hoods|Ash St|F" = +4
		local where, name, field = table.unpack(path:split("|"))
		local entry = record[where][name] or {}
		record[where][name] = entry
		entry[field] = math.clamp((entry[field] or 0) + by, 0, 100)
	end
	for _, line in batch.log do
		OrgStore.log(record, line.w, line.x)
	end
end

local function blank(id, name, uid, owner)
	return {
		Id = id, Name = name, Created = os.time(),
		Vault = 0, Cut = 20, Budget = 0,
		Members = { [uid] = { N = owner, R = 7, M = 0, T = 0, J = os.time() } },
		Requests = {}, Owed = {}, Funds = {}, Log = {}, Ops = {},
		Hoods = {}, -- [hood] = { F = fear, R = respect, X = resentment }, 0 to 100
		Shops = {}, -- [shop] = { L = loyalty, D = when the next envelope is ready }
	}
end

-- Parts that older saves don't have yet.
local function fill(record)
	record.Hoods, record.Shops = record.Hoods or {}, record.Shops or {}
	record.Ties = record.Ties or {} -- [org id] = { S = state, F = who started it, T = when, N = their name } (War)
	record.Score = record.Score or {} -- [org id] = { K, D }: how the war is going
	record.Offers = record.Offers or {} -- { Id, K, From, N, P, T }
end

local function newOrg(id)
	return { id = id, pending = nothing(), fund = 0, fundOpen = false, busy = false }
end

local function lock(org, fn)
	while org.busy do
		task.wait()
	end
	org.busy = true
	local result = table.pack(pcall(fn))
	org.busy = false
	if not result[1] then
		warn("OrgStore: " .. tostring(result[2]))
		return false, "error"
	end
	return table.unpack(result, 2, result.n)
end

--[[
	Applies change(record) to the newest copy, together with everything pending.
	change must check first and only then edit; returning false, "why" refuses it.
	It can run more than once, so it must not touch anything but the record.
	toFund = { n = 0 }: change sets n to what it moved into this server's Street Fund.
	Returns true, or false and why ("error" = couldn't reach the saves).
]]
function OrgStore.write(org, change, toFund)
	return lock(org, function()
		if org.gone then
			return false, "gone"
		end
		if not org.batch and not isNothing(org.pending) then
			org.batch = org.pending
			org.batch.id = HttpService:GenerateGUID(false)
			org.pending = nothing()
		end
		local op = HttpService:GenerateGUID(false)
		local ok, why = true, nil

		local function step(record)
			if record.Gone then
				return record
			end
			fill(record)
			local now = os.time()
			for job, fund in record.Funds do
				if job ~= game.JobId and now - fund.T > LOST_FUND_SECONDS then
					record.Vault += fund.A
					record.Funds[job] = nil
				end
			end
			if org.batch then
				applyBatch(record, org.batch)
			end
			if change and not table.find(record.Ops, op) then
				ok, why = change(record)
				ok = ok ~= false
				if ok then
					remember(record, op)
				end
			end
			if org.fundOpen then
				record.Funds[game.JobId] = { A = org.fund + (ok and toFund and toFund.n or 0), T = now }
			else
				record.Funds[game.JobId] = nil
			end
			return record
		end

		if org.offline then
			step(org.record)
		else
			local done, result
			for _ = 1, 3 do
				done, result = pcall(store.UpdateAsync, store, key(org.id), function(old)
					return old and step(old) -- nothing there = nothing to change
				end)
				if done then
					break
				end
				task.wait(1)
			end
			if not done then
				warn("OrgStore: could not save " .. org.id .. ": " .. tostring(result))
				return false, "error" -- the batch stays and goes in next time
			end
			if not result then
				org.gone = true
				return false, "gone"
			end
			org.record = result
		end
		org.batch = nil
		if org.record.Gone then
			org.gone = true
			return false, "gone"
		end
		if ok and toFund then
			org.fund += toFund.n
		end
		return ok, why
	end)
end

-- The same kind of step, for an organization that isn't in this server.
function OrgStore.touch(id, change)
	local org = open[id]
	if org and not org.closing and not org.loading then
		return OrgStore.write(org, change)
	end
	local op = HttpService:GenerateGUID(false)
	local ok, why = false, "gone"
	for _ = 1, 3 do
		local done = pcall(store.UpdateAsync, store, key(id), function(old)
			ok, why = false, "gone"
			if not old or old.Gone then
				return nil
			end
			fill(old)
			if table.find(old.Ops, op) then
				ok, why = true, nil
				return old
			end
			ok, why = change(old)
			ok = ok ~= false
			if not ok then
				return nil
			end
			remember(old, op)
			return old
		end)
		if done then
			return ok, why
		end
		task.wait(1)
	end
	return false, "error"
end

-- Returns the organization, or nil and "gone" or "error".
function OrgStore.load(id)
	while open[id] and open[id].closing do
		task.wait(0.1)
	end
	local org = open[id]
	if org then
		while org.loading do
			task.wait(0.1)
		end
		return open[id], open[id] == nil and "error" or nil
	end
	org = newOrg(id)
	org.loading = true
	open[id] = org
	local ok, why = OrgStore.write(org)
	org.loading = nil
	if not ok then
		open[id] = nil
		return nil, why
	end
	return org
end

local function nameKey(name)
	return (name:lower():gsub("%s+", ""))
end

-- Who runs under this name? Returns the ID and the name, or nil.
function OrgStore.find(name)
	for id, org in open do
		if org.record and not org.gone and nameKey(org.record.Name) == nameKey(name) then
			return id, org.record.Name
		end
	end
	if #nameKey(name) < 3 or #name > 40 then
		return nil
	end
	local ok, id = pcall(names.GetAsync, names, nameKey(name))
	if not ok or type(id) ~= "string" then
		return nil
	end
	local read, record = pcall(store.GetAsync, store, key(id))
	if read and record and not record.Gone then
		return id, record.Name
	end
	return nil
end

-- Returns the organization, or nil and "taken" or "error".
function OrgStore.create(name, uid, owner)
	local id = HttpService:GenerateGUID(false)
	local org = newOrg(id)
	local taken = false
	local ok = pcall(names.UpdateAsync, names, nameKey(name), function(old)
		taken = old ~= nil and old ~= id
		return not taken and id or nil
	end)
	if taken then
		return nil, "taken"
	end
	local record = blank(id, name, uid, owner)
	fill(record)
	if ok then
		ok = pcall(function()
			store:UpdateAsync(key(id), function(old)
				return old or record
			end)
		end)
		if not ok then
			pcall(names.RemoveAsync, names, nameKey(name))
		end
	end
	if not ok then
		if not RunService:IsStudio() then
			return nil, "error"
		end
		org.offline = true -- Studio without saving: lives as long as this test
	end
	org.record = record
	open[id] = org
	return org
end

-- Only for an empty organization. The record stays, marked as gone.
function OrgStore.disband(org)
	local name = org.record.Name
	local ok, why = OrgStore.write(org, function(record)
		record.Gone = true
		return true
	end)
	if ok or why == "gone" then
		open[org.id] = nil
		if not org.offline then
			pcall(names.RemoveAsync, names, nameKey(name))
		end
		return true
	end
	return false
end

-- The last one here left: the Street Fund goes back to the Vault.
function OrgStore.close(org)
	if org.closing then
		while org.closing do -- somebody's on it already
			task.wait(0.1)
		end
		return
	elseif org.gone then
		open[org.id] = nil
		return
	end
	org.closing = true
	local left = org.fund
	org.fund, org.fundOpen = 0, false
	for _ = 1, 4 do
		local ok, why = OrgStore.write(org, function(record)
			record.Vault += left
			return true
		end)
		if ok or why == "gone" then
			break
		end
		task.wait(3)
	end
	if not org.offline then
		open[org.id] = nil
	end
	org.closing = nil
end

function OrgStore.all()
	return open
end

return OrgStore
