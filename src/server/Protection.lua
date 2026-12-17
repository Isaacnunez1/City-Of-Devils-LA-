--[[
	Protection: new players can't be hurt until they commit their first crime.
	Crimes (for now): shooting at someone, looting someone else's body,
	buying from the Black Market.
]]

local Data = require(script.Parent.Data)
local Remotes = require(script.Parent.Remotes)
local Moderation = require(script.Parent.Moderation)

local Protection = {}

local TAG_NAME = "ProtectedTag"

function Protection.isProtected(player)
	local data = Data.get(player)
	return data ~= nil and data.Protected == true
end

local function removeTag(player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local tag = head and head:FindFirstChild(TAG_NAME)
	if tag then
		tag:Destroy()
	end
end

-- Called on every spawn: shows the "protected" tag above the head.
function Protection.apply(player)
	local protected = Protection.isProtected(player)
	player:SetAttribute("Protected", protected)
	removeTag(player)
	if not protected then
		return
	end
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = TAG_NAME
	gui.Size = UDim2.fromOffset(150, 16)
	gui.StudsOffset = Vector3.new(0, 2.4, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 60
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.BuilderSansBold
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(196, 190, 178)
	label.TextStrokeTransparency = 0.7
	label.Text = "New player · protected"
	label.Parent = gui
	gui.Parent = head
end

-- (player, victim) -> true if they're allowed to shoot them. Server.Badge fills this in.
Protection.lawful = function()
	return false
end

local watchers = {}
function Protection.onCrime(fn) -- fn(player, kind): kind is a name from Shared.Law
	table.insert(watchers, fn)
end

-- The first crime ends protection, for good. kind = what the police would call it (nil = they don't care).
function Protection.crime(player, what, kind)
	if kind then
		for _, fn in watchers do
			task.spawn(fn, player, kind)
		end
	end
	local data = Data.get(player)
	if not data or not data.Protected then
		return
	end
	data.Protected = false
	player:SetAttribute("Protected", false)
	removeTag(player)
	Remotes.big(player, "You've chosen this life.", "Now deal with the consequences...")
	Moderation.log("Crime", "First crime (" .. what .. "): protection ended", player)
end

return Protection
