--[[
	Booking: what you see while County books you (Server.Jail has the steps).
	Player attribute BookShot = you're on the line: the view is the mugshot camera's. Player attribute
	BookStep = what they just told you to do: it stays at the bottom of the screen till you've done it.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local UIKit = require(script.Parent.UIKit)

local me = Players.LocalPlayer

local card = UIKit.card(UIKit.stage, {
	Name = "BookStep", Size = UDim2.fromOffset(0, 44), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -96), Visible = false,
})
UIKit.make("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }, card)
local text = UIKit.label("", card, { Size = UDim2.fromOffset(0, 44), AutomaticSize = Enum.AutomaticSize.X, TextWrapped = false, TextSize = 19, FontFace = UIKit.MEDIUM })

local function step()
	local words = me:GetAttribute("BookStep")
	card.Visible = words ~= nil
	if words then
		text.Text = UIKit.words(words)
	end
end
me:GetAttributeChangedSignal("BookStep"):Connect(step)
UIKit.onInput(step)
step()

local blend = 0
RunService:BindToRenderStep("BookShot", Enum.RenderPriority.Last.Value + 1, function(dt)
	local on = me:GetAttribute("BookShot") == true
	blend = math.clamp(blend + (on and dt or -dt) / 0.7, 0, 1)
	if blend == 0 then
		return
	end
	local jail = workspace:FindFirstChild("City") and workspace.City:FindFirstChild("Jail")
	local box = jail and jail:FindFirstChild("BookCamera", true)
	local root = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
	if not box or not root then
		return
	end
	local camera = workspace.CurrentCamera
	local aim = root.Position + Vector3.yAxis * 0.9
	local from = box.Position + (aim - box.Position).Unit * 1.4
	local k = blend * blend * (3 - 2 * blend)
	camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(from, aim), k)
	camera.FieldOfView += (50 - camera.FieldOfView) * k
	for _, part in me.Character:GetDescendants() do -- first person hides you from yourself
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = 0
		end
	end
end)

return {}
