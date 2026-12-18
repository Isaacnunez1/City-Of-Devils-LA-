--[[
	Calls: while you're on a jail phone line (a collect call or a visit through the glass,
	Server.Visits), what you type in chat goes to that line only: player attribute OnLine is the
	name of the private TextChannel, and the chat bar points at it until the line ends.
]]

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local me = Players.LocalPlayer

local Calls = {}

local function point()
	local bar = TextChatService:FindFirstChildOfClass("ChatInputBarConfiguration")
	local folder = TextChatService:FindFirstChild("TextChannels")
	if not bar or not folder then
		return
	end
	local name = me:GetAttribute("OnLine")
	local line = name and folder:WaitForChild(name, 5)
	if line and me:GetAttribute("OnLine") == name then
		bar.TargetTextChannel = line
	else
		bar.TargetTextChannel = folder:FindFirstChild("RBXGeneral")
	end
end

me:GetAttributeChangedSignal("OnLine"):Connect(point)
task.defer(point)

return Calls
