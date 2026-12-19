--[[
	Saves: where everything that's kept goes. Any module that saves asks here for its store, never
	DataStoreService directly.
	A test in Studio uses its own copies (names starting with Test_), so nothing done there
	can touch what a real player has.
]]

local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")

local Saves = {}

function Saves.store(name)
	return DataStoreService:GetDataStore(RunService:IsStudio() and "Test_" .. name or name)
end

return Saves
