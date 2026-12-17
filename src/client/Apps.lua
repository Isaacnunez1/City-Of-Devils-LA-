--[[
	Apps: the smaller apps on your phone. Bank, Jobs, Camera, Settings, and the
	Underground, which nobody's let you into yet (it comes with a later phase).
]]

local CaptureService = game:GetService("CaptureService")
local Players = game:GetService("Players")

local Guide = require(script.Parent.Guide)
local Icons = require(script.Parent.Icons)
local Messages = require(script.Parent.Messages)
local Phone = require(script.Parent.Phone)
local UIKit = require(script.Parent.UIKit)

local make, round, icon, label = UIKit.make, UIKit.round, UIKit.icon, UIKit.label
local player = Players.LocalPlayer

local function card(list, order, height)
	local made = round(make("Frame", { Size = UDim2.new(1, -6, 0, height), BackgroundColor3 = Color3.fromRGB(30, 31, 34), LayoutOrder = order }, list), 10)
	UIKit.edge(made)
	return made
end

-- Bank -------------------------------------------------------------------------------------
local bank
bank = Phone.app("Bank", { "bank", Color3.fromRGB(74, 84, 100), 4 }, function()
	local list = bank.list
	UIKit.clear(list)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		return
	end
	local top = card(list, 1, 92)
	label("In the bank", top, { Position = UDim2.fromOffset(14, 10), TextSize = 16, TextColor3 = UIKit.GREY })
	label(UIKit.money(stats.Bank.Value), top, { Size = UDim2.new(1, -20, 0, 44), Position = UDim2.fromOffset(14, 34), FontFace = UIKit.BOLD, TextSize = 38, TextColor3 = UIKit.MONEY })
	local pocket = card(list, 2, 62)
	icon("warn", pocket, { Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), ImageColor3 = UIKit.HOT })
	label(UIKit.money(stats.Cash.Value) .. " on you", pocket, { Size = UDim2.new(1, -60, 0, 24), Position = UDim2.fromOffset(50, 8), FontFace = UIKit.BOLD, TextSize = 19 })
	label("Not safe until it's in the bank.", pocket, { Size = UDim2.new(1, -60, 0, 18), Position = UDim2.fromOffset(50, 33), TextSize = 13, TextColor3 = UIKit.GREY, TextWrapped = false })
	local go = UIKit.button("Take me to the ATM", UIKit.BLUE, list, { Size = UDim2.new(1, -6, 0, 42), LayoutOrder = 3, TextSize = 17 })
	go.Activated:Connect(function()
		local atm = workspace:FindFirstChild("ATM")
		if atm then
			Guide.waypoint(atm.Position, "ATM", 240)
			Messages.popup("ATM's on your map.", "pin")
		end
	end)
	label("Lately", list, { Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 4, TextSize = 16, TextColor3 = UIKit.GREY })
	local count = 4
	for _, note in Messages.log do
		if note.text:sub(1, 2) == "+$" then
			count += 1
			label(note.text:gsub(" %(carried, not safe yet%)", ""), list, { Size = UDim2.new(1, -6, 0, 22), LayoutOrder = count, TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
		end
	end
	if count == 4 then
		label("Nothing yet.", list, { Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 5, TextSize = 16 })
	end
end)
bank.list = UIKit.list(bank.page, { ScrollBarThickness = 3 })

-- Garage: your cars, where they are and what's in the tank -------------------------------------------
local garage
local garageRemote = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("Garage")
local STATES = {
	Out = { "On the street", Color3.fromRGB(104, 190, 92) }, Lot = { "In Ray's back lot", UIKit.GREY },
	Stolen = { "Stolen", UIKit.HOT }, Stripped = { "Stripped", UIKit.HOT },
}
garage = Phone.app("Garage", { "car", Color3.fromRGB(92, 104, 120), 6 }, function()
	garageRemote:FireServer("list", "")
end)
garage.list = UIKit.list(garage.page, { ScrollBarThickness = 3 })
garageRemote.OnClientEvent:Connect(function(cars)
	local list = garage.list
	UIKit.clear(list)
	if #cars == 0 then
		label("No cars. Ray's got some on his lot, across from the taco place.", list, { Size = UDim2.new(1, -10, 0, 60), TextSize = 17, TextColor3 = UIKit.GREY })
	end
	for i, info in cars do
		local row = card(list, i, 176)
		local state = STATES[info.State]
		label(info.Name, row, { Size = UDim2.new(1, -28, 0, 26), Position = UDim2.fromOffset(14, 9), FontFace = UIKit.BOLD, TextSize = 20 })
		label(state[1], row, { Size = UDim2.new(1, -28, 0, 20), Position = UDim2.fromOffset(14, 35), TextSize = 15, TextColor3 = state[2] })
		for j, line in { { "Trunk", ("%d / %d lb"):format(info.Load, info.Holds), info.Load / info.Holds }, { "Redline", info.Fuel > 0 and ("%d s, %d octane"):format(math.ceil(info.Fuel), info.Octane or 86) or "Empty", info.Fuel / 30 } } do
			local y = 40 + j * 24
			label(line[1], row, { Size = UDim2.fromOffset(80, 18), Position = UDim2.fromOffset(14, y), TextSize = 14, TextColor3 = UIKit.GREY })
			label(line[2], row, { Size = UDim2.new(1, -28, 0, 18), Position = UDim2.fromOffset(14, y), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right })
			local back = round(make("Frame", { Size = UDim2.new(1, -28, 0, 3), Position = UDim2.fromOffset(14, y + 19), BackgroundColor3 = UIKit.PANEL }, row), 2)
			round(make("Frame", { Size = UDim2.fromScale(math.clamp(line[3], 0, 1), 1), BackgroundColor3 = j == 2 and UIKit.HOT or UIKit.GREY }, back), 2)
		end
		local find = info.State == "Out" or info.State == "Stolen"
		local function act(text, what, x, wide, color)
			UIKit.button(text, color, row, { Size = UDim2.new(wide, -14, 0, 34), Position = UDim2.new(x, 8, 0, 132), TextSize = 15 }).Activated:Connect(function()
				garageRemote:FireServer(what, info.Id)
			end)
		end
		if find then
			act("Where is it?", "find", 0, 0.5, UIKit.PANEL)
		end
		act((info.State == "Stripped" and "Fix it, $" or "Bring it, $") .. info.Fee, "bring", find and 0.5 or 0, find and 0.5 or 1, UIKit.BLUE)
	end
end)

-- The Underground: there, but shut --------------------------------------------------------------
local under = Phone.app("Underground", { "horns", Color3.fromRGB(20, 20, 22), 5, UIKit.HOT })
under.contact = "BlackMarket"
local ghost = make("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 0.72 }, under.page)
for i = 1, 3 do
	local row = round(make("Frame", { Size = UDim2.new(1, -6, 0, 128), Position = UDim2.fromOffset(0, (i - 1) * 138), BackgroundColor3 = Color3.fromRGB(30, 31, 34) }, ghost), 10)
	Icons.show("Blend", row, { Size = UDim2.fromOffset(86, 108), Position = UDim2.fromOffset(6, 10) })
	for y, wide in { 0.46, 0.34, 0.4 } do
		round(make("Frame", { Size = UDim2.new(wide, 0, 0, 12), Position = UDim2.fromOffset(104, 8 + y * 18), BackgroundColor3 = UIKit.GREY }, row), 4)
	end
	round(make("Frame", { Size = UDim2.new(1, -116, 0, 32), Position = UDim2.fromOffset(104, 86), BackgroundColor3 = UIKit.BLUE }, row), 7)
end
icon("lock", under.page, { Size = UDim2.fromOffset(64, 64), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.38), ZIndex = 4 })
label("Nobody's let you in yet.", under.page, { Size = UDim2.new(1, 0, 0, 30), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.47), TextXAlignment = Enum.TextXAlignment.Center, FontFace = UIKit.BOLD, TextSize = 22, ZIndex = 4 })

-- Jobs ------------------------------------------------------------------------------------------
local jobs
jobs = Phone.app("Jobs", { "clipboard", Color3.fromRGB(190, 46, 40), 7 }, function()
	local list = jobs.list
	UIKit.clear(list)
	local goal = Guide.goal()
	if goal then
		local now = card(list, 1, 96)
		label((goal.Title or "CURRENT JOB"):upper() .. (goal.Step and "  ·  Step " .. goal.Step .. " of " .. goal.Steps or ""), now, { Position = UDim2.fromOffset(14, 10), TextSize = 16, FontFace = UIKit.BOLD, TextColor3 = UIKit.HOT })
		label(goal.Text, now, { Size = UDim2.new(1, -28, 0, 26), Position = UDim2.fromOffset(14, 34), TextSize = 19, FontFace = UIKit.MEDIUM })
		label(("%d m away"):format((Guide.position - goal.Position).Magnitude / 3.5), now, { Position = UDim2.fromOffset(14, 64), TextColor3 = UIKit.GREY, TextSize = 16 })
	end
	for i, work in { { "JobPickup", "Run boxes", "Warehouse to Diablo Freight. $50 a box." }, { "Substation", "Wear a badge", "Talk to Voss at the substation." } } do
		local part = workspace:FindFirstChild(work[1], work[1] == "Substation")
		local row = card(list, 1 + i, 108)
		label(work[2], row, { Size = UDim2.new(1, -28, 0, 24), Position = UDim2.fromOffset(14, 9), FontFace = UIKit.BOLD, TextSize = 19 })
		label(work[3], row, { Size = UDim2.new(1, -28, 0, 20), Position = UDim2.fromOffset(14, 34), TextSize = 15, TextColor3 = UIKit.GREY })
		UIKit.button("Take me there", UIKit.BLUE, row, { Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 64), TextSize = 16 }).Activated:Connect(function()
			local at = part and (part:IsA("Model") and part:GetPivot().Position or part:IsA("BasePart") and part.Position) or work[1] == "Substation" and Vector3.new(-158, 4, -174)
			if at then
				Guide.waypoint(at, work[2], 300)
			end
		end)
	end
end)
jobs.list = UIKit.list(jobs.page, { ScrollBarThickness = 3 })

-- Camera: everything off the screen for a second, and a picture -----------------------------------
local photo = Phone.app("Camera", { "photo", Color3.fromRGB(74, 80, 92), 8 })
label("Puts the phone away and takes one of whatever you're looking at.", photo.page, { Size = UDim2.new(1, -20, 0, 60), Position = UDim2.fromOffset(10, 20), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 17, TextColor3 = UIKit.GREY })
local shutter = round(make("TextButton", { Text = "", Size = UDim2.fromOffset(84, 84), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -30), BackgroundColor3 = UIKit.WHITE }, photo.page), 42)
make("UIStroke", { Color = Color3.fromRGB(60, 60, 64), Thickness = 5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, shutter)
shutter.Activated:Connect(function()
	Phone.toggle()
	UIKit.hud.Enabled, UIKit.gui.Enabled = false, false
	task.wait(0.25)
	pcall(function()
		CaptureService:CaptureScreenshot(function(id)
			pcall(function()
				CaptureService:PromptSaveCapturesToGallery({ id }, function() end)
			end)
		end)
	end)
	task.wait(0.4)
	UIKit.hud.Enabled, UIKit.gui.Enabled = true, true
end)

-- Settings opens the window ---------------------------------------------------------------------------
Phone.app("Settings", { "gear", Color3.fromRGB(88, 92, 100), 9 }, function()
	Phone.home()
	require(script.Parent.Settings).open()
end)

return {}
