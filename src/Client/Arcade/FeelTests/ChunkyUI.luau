--!strict
-- A first go at buttons and badges that look like today's Roblox games: fat, glossy, gold-edged, with a lip underneath that
-- they sink into when pressed. Only the lobby test uses it. If Ron likes it, the whole game's UI gets remade this way.

local TweenService = game:GetService("TweenService")

local rgb = Color3.fromRGB
local WHITE, INK, GOLD = Color3.new(1, 1, 1), rgb(36, 14, 84), rgb(255, 200, 70)
local LIP = 6 -- pixels the button stands up

local ChunkyUI = {}

local function corner(parent: Instance, radius: number)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, radius)
	round.Parent = parent
end

local function stroke(parent: Instance, color: Color3, thick: number, onText: boolean?)
	local line = Instance.new("UIStroke")
	line.Color = color
	line.Thickness = thick
	line.ApplyStrokeMode = if onText then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border
	line.Parent = parent
end

local function fade(parent: Instance, top: Color3, bottom: Color3)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Rotation = 90
	gradient.Parent = parent
end

local function newBox(name: string, size: UDim2, place: UDim2, color: Color3, radius: number, parent: Instance): Frame
	local box = Instance.new("Frame")
	box.Name = name
	box.Size, box.Position = size, place
	box.BackgroundColor3 = color
	box.BorderSizePixel = 0
	corner(box, radius)
	box.Parent = parent
	return box
end

-- Heavy white lettering with a dark edge
function ChunkyUI.newText(text: string, size: number, parent: Instance): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.TextSize = size
	label.TextColor3 = WHITE
	stroke(label, INK, math.max(2, size / 11), true)
	label.Parent = parent
	return label
end

-- A button with its picture on the left, or above the words when it's a tile.
-- look: { name, text, icon, color, size (pixels), textSize, iconSize, tile }
function ChunkyUI.newButton(look: any, parent: Instance, onActivated: () -> ()): TextButton
	local button = Instance.new("TextButton")
	button.Name = look.name
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.Size = UDim2.fromOffset(look.size.X, look.size.Y)
	local radius = math.min(look.size.X, look.size.Y) * 0.3

	local lip = newBox("Lip", UDim2.fromScale(1, 1), UDim2.new(), look.color:Lerp(Color3.new(), 0.55), radius, button)
	stroke(lip, INK, 3)
	local face = newBox("Face", UDim2.new(1, 0, 1, -LIP), UDim2.new(), WHITE, radius, button)
	fade(face, look.color:Lerp(WHITE, 0.3), look.color:Lerp(Color3.new(), 0.08))
	local rim = newBox("Rim", UDim2.new(1, -6, 1, -6), UDim2.fromOffset(3, 3), WHITE, radius - 3, face)
	rim.BackgroundTransparency = 1
	stroke(rim, GOLD, 3)
	local shine = newBox("Shine", UDim2.new(1, -18, 0.36, 0), UDim2.fromOffset(9, 8), WHITE, radius * 0.6, face)
	shine.BackgroundTransparency = 0.72

	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Font = Enum.Font.GothamBold
	icon.Text = look.icon
	icon.TextSize = look.iconSize
	icon.TextColor3 = WHITE
	icon.Parent = face
	local words = ChunkyUI.newText(look.text, look.textSize, face)
	if look.tile then
		icon.Size = UDim2.new(1, 0, 0.66, 0)
		icon.Position = UDim2.fromOffset(0, 3)
		words.Size = UDim2.new(1, 0, 0.36, 0)
		words.Position = UDim2.new(0, 0, 0.61, 0)
	else
		icon.Size = UDim2.new(0, look.iconSize * 1.3, 1, 0)
		icon.Position = UDim2.new(0, look.size.X * 0.11, 0, 0)
		words.Size = UDim2.new(1, -look.iconSize * 1.3 - look.size.X * 0.14, 1, 0)
		words.Position = UDim2.new(0, look.iconSize * 1.3 + look.size.X * 0.08, 0, 0)
	end

	local function press(down: boolean)
		TweenService:Create(face, TweenInfo.new(0.07), { Position = UDim2.fromOffset(0, if down then LIP - 1 else 0) }):Play()
	end
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			press(true)
		end
	end)
	button.InputEnded:Connect(function()
		press(false)
	end)
	button.Activated:Connect(onActivated)
	button.Parent = parent
	return button
end

-- A gold-edged badge for showing something. Returns it and the words on it
function ChunkyUI.newBadge(name: string, size: Vector2, color: Color3, textSize: number, parent: Instance): (Frame, TextLabel)
	local badge = newBox(name, UDim2.fromOffset(size.X, size.Y), UDim2.new(), WHITE, size.Y * 0.36, parent)
	fade(badge, color:Lerp(WHITE, 0.22), color:Lerp(Color3.new(), 0.2))
	stroke(badge, INK, 5)
	local rim = newBox("Rim", UDim2.new(1, -4, 1, -4), UDim2.fromOffset(2, 2), WHITE, size.Y * 0.36 - 2, badge)
	rim.BackgroundTransparency = 1
	stroke(rim, GOLD, 2.5)
	return badge, ChunkyUI.newText("", textSize, badge)
end

-- Makes a button swell and shrink, to be noticed
function ChunkyUI.pulse(button: GuiObject)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	TweenService:Create(scale, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.06 }):Play()
end

return ChunkyUI
