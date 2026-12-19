--[[
	Primer: the Guide app (short plain pages, Shared.Primer.Pages; open ones are the player
	attribute GuidePages) and the one-line hints under prompts of things you've never used
	(Shared.Primer.Hints; used ones are the player attribute PrimerUsed). Server.Primer decides.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Primer = require(ReplicatedStorage.Shared.Primer)
local Phone = require(script.Parent.Phone)
local Prompts = require(script.Parent.Prompts)
local UIKit = require(script.Parent.UIKit)

local make, round, label = UIKit.make, UIKit.round, UIKit.label
local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Primer")

local function set(attribute)
	local list = {}
	for item in (player:GetAttribute(attribute) or ""):gmatch("[^,]+") do
		list[item] = true
	end
	return list
end

-- Hints ----------------------------------------------------------------------------------------
local told = {} -- kinds used this session, before the server's answer comes back

local function kindOf(prompt)
	local part = prompt.Parent
	if not part then
		return nil
	end
	for kind, hint in Primer.Hints do
		if hint.Tag and CollectionService:HasTag(part, hint.Tag) then
			return kind
		end
	end
	if part:GetAttribute("Rent") and (part:GetAttribute("OwnerId") or 0) == 0 then
		return "Rent"
	end
	local byText = Primer.ByText[prompt.ObjectText]
	if byText then
		return byText
	end
	if prompt.ObjectText ~= "" and part:IsA("BasePart") and prompt.MaxActivationDistance == 6.5 then -- a shop counter (Server.Stores)
		return "Shop"
	end
	return nil
end

Prompts.hint = function(prompt)
	local kind = kindOf(prompt)
	if not kind or told[kind] or set("PrimerUsed")[kind] then
		return nil
	end
	return UIKit.words(Primer.Hints[kind].Text)
end

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local kind = kindOf(prompt)
	if kind and not told[kind] and not set("PrimerUsed")[kind] then
		told[kind] = true
		remote:FireServer("used", kind)
	end
end)

-- The Guide app ---------------------------------------------------------------------------------
local app
local list
local function card(order, height)
	local made = round(make("Frame", { Size = UDim2.new(1, -6, 0, height), BackgroundColor3 = Color3.fromRGB(30, 31, 34), LayoutOrder = order }, list), 10)
	UIKit.edge(made)
	return made
end

local showList
local onList = false
local function showPage(page)
	onList = false
	UIKit.clear(list)
	app.title(page.Title)
	local back = UIKit.button("All pages", Color3.fromRGB(44, 46, 50), list, { Size = UDim2.new(1, -6, 0, 32), LayoutOrder = 0, TextSize = 15 })
	back.Activated:Connect(showList)
	for i, text in page.Text do
		local holder = card(i, 0)
		holder.AutomaticSize = Enum.AutomaticSize.Y
		make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, holder)
		make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
		local go = type(text) == "table" and text or nil
		label((page.Steps and i .. ".  " or "") .. UIKit.words(go and go[1] or text), holder, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = 16, TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = 1 })
		if go then -- the place this step is about, on your map
			UIKit.button(go.Say, UIKit.BLUE or Color3.fromRGB(44, 74, 110), holder, { Size = UDim2.new(1, 0, 0, 32), TextSize = 15, LayoutOrder = 2 }).Activated:Connect(function()
				remote:FireServer("go", go.Go)
			end)
		end
	end
end

showList = function()
	onList = true
	UIKit.clear(list)
	app.title("Guide")
	local open = set("GuidePages")
	local title, words = (player:GetAttribute("GuideNow") or ""):match("^(.-)|(.*)$")
	if title then -- the step you're on, in plain words
		local holder = card(0, 0)
		holder.AutomaticSize = Enum.AutomaticSize.Y
		holder.BackgroundColor3 = Color3.fromRGB(58, 44, 24)
		make("UIPadding", { PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 11), PaddingLeft = UDim.new(0, 13), PaddingRight = UDim.new(0, 12) }, holder)
		make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, holder)
		label("Right now", holder, { Size = UDim2.new(1, 0, 0, 16), TextSize = 13, TextColor3 = Color3.fromRGB(214, 170, 100), LayoutOrder = 1 })
		label(title, holder, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, FontFace = UIKit.BOLD, TextSize = 19, LayoutOrder = 2 })
		label(UIKit.words(words), holder, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = 16, LayoutOrder = 3 })
	end
	local order, locked = 0, 0
	for _, page in Primer.Pages do
		if open[page.Id] then
			order += 1
			local row = card(order, 58)
			label(page.Title, row, { Size = UDim2.new(1, -28, 0, 22), Position = UDim2.fromOffset(14, 8), FontFace = UIKit.BOLD, TextSize = 18 })
			label(UIKit.words(type(page.Text[1]) == "table" and page.Text[1][1] or page.Text[1]), row, { Size = UDim2.new(1, -28, 0, 18), Position = UDim2.fromOffset(14, 31), TextSize = 13, TextColor3 = UIKit.GREY, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
			local hit = make("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "" }, row)
			hit.Activated:Connect(function()
				showPage(page)
			end)
		else
			locked += 1
		end
	end
	if locked > 0 then
		label(("%d more %s open as you get there."):format(locked, locked == 1 and "page" or "pages"), list, {
			Size = UDim2.new(1, -6, 0, 30), LayoutOrder = order + 1, TextSize = 14, TextColor3 = UIKit.GREY, TextXAlignment = Enum.TextXAlignment.Center,
		})
	end
end

local seen -- the pages that were open last time they looked
local function count()
	local n = 0
	for _ in set("GuidePages") do
		n += 1
	end
	return n
end
app = Phone.app("Guide", { "note", Color3.fromRGB(150, 112, 52), 0 }, function()
	seen = count()
	app.badge(0)
	showList()
end)
function app.back()
	if onList then
		return false
	end
	showList()
	return true
end
list = UIKit.list(app.page, { ScrollBarThickness = 3 })
make("UIPadding", { PaddingTop = UDim.new(0, 4) }, list)
player:GetAttributeChangedSignal("GuidePages"):Connect(function()
	if app.page.Visible and onList then
		seen = count()
		showList()
	else
		seen = seen or count()
		app.badge(math.max(count() - seen, 0))
	end
end)
player:GetAttributeChangedSignal("GuideNow"):Connect(function()
	if app.page.Visible and onList then
		showList()
	end
end)

return {}
