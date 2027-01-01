--!strict
-- A small moving picture of how to hold the phone for a roll, seen from the side: start with it tipped toward you, then
-- tip it forward. That way the screen stays in sight while rolling.

local RunService = game:GetService("RunService")

local WIDE, HIGH = 280, 236
local PHONE_LONG = 104
local HAND = Vector2.new(104, 156) -- the near end of the phone, which it turns around
local EYE = Vector2.new(46, 50)
local GROUND = 176
local START, FORWARD = 62, 20 -- degrees the far end is up, when tipped toward you and when tipped forward
local HOLD, TIP, ROLL, REST = 1.3, 0.6, 1.1, 0.5 -- seconds
local MARBLE_FROM, MARBLE_TO = 168, 300
local MARBLE_RADIUS = 14

local TiltPicture = {}

local function newBox(name: string, size: Vector2, color: Color3, parent: Instance): Frame
	local box = Instance.new("Frame")
	box.Name = name
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Size = UDim2.fromOffset(size.X, size.Y)
	box.BackgroundColor3 = color
	box.BorderSizePixel = 0
	box.Parent = parent
	return box
end

local function place(box: Frame, middle: Vector2)
	box.Position = UDim2.fromOffset(middle.X, middle.Y)
end

local function smooth(part: number): number
	local share = math.clamp(part, 0, 1)
	return share * share * (3 - 2 * share)
end

-- Returns the picture. It moves whenever it's visible, from the beginning each time
function TiltPicture.new(ui: any): Frame
	local colors = ui.colors
	local panel = newBox("TiltPicture", Vector2.new(WIDE, HIGH), colors.background, ui.gui)
	panel.BackgroundTransparency = 0.08
	panel.ClipsDescendants = true
	ui.round(panel, 14)

	local ground = newBox("Ground", Vector2.new(WIDE, 4), colors.locked, panel)
	place(ground, Vector2.new(WIDE / 2, GROUND))

	-- You, looking at the screen all along
	local sight = newBox("Sight", Vector2.new(10, 3), colors.muted, panel)
	sight.BackgroundTransparency = 0.5
	local head = newBox("Head", Vector2.new(52, 52), colors.gold, panel)
	ui.round(head, 26)
	place(head, EYE - Vector2.new(14, 0))
	local eye = newBox("Eye", Vector2.new(9, 13), colors.ink, panel)
	ui.round(eye, 5)
	place(eye, EYE)

	local phone = newBox("Phone", Vector2.new(PHONE_LONG, 13), colors.ink, panel)
	ui.round(phone, 5)
	local outline = Instance.new("UIStroke")
	outline.Color = colors.white
	outline.Thickness = 2
	outline.Parent = phone
	local screen = newBox("Screen", Vector2.new(PHONE_LONG - 14, 4), Color3.fromRGB(130, 220, 255), phone)
	screen.Position = UDim2.new(0.5, 0, 0, 3)

	local hand = newBox("Hand", Vector2.new(24, 24), colors.gold, panel)
	ui.round(hand, 12)
	place(hand, HAND + Vector2.new(4, 2))

	local marble = newBox("Marble", Vector2.one * MARBLE_RADIUS * 2, Color3.fromRGB(40, 110, 255), panel)
	ui.round(marble, MARBLE_RADIUS)
	local shine = newBox("Shine", Vector2.new(8, 8), colors.white, marble)
	ui.round(shine, 4)

	local caption = ui.newLabel("Caption", "", 17, Enum.Font.GothamBold, panel)
	caption.Position = UDim2.fromOffset(8, GROUND + 8)
	caption.Size = UDim2.new(1, -16, 0, 24)
	caption.TextColor3 = colors.gold
	local anyAngle = ui.newLabel("AnyAngle", "Any angle you like works.", 13, Enum.Font.GothamMedium, panel)
	anyAngle.Position = UDim2.fromOffset(8, GROUND + 32)
	anyAngle.Size = UDim2.new(1, -16, 0, 20)
	anyAngle.TextColor3 = colors.muted

	local function draw(time: number)
		local resting = time - HOLD - TIP - ROLL -- above 0 once it's on the way back to the start
		local tipped = if resting > 0 then 1 - smooth(resting / REST) else smooth((time - HOLD) / TIP)
		local degrees = START + (FORWARD - START) * tipped
		local up = math.rad(degrees)
		local middle = HAND + Vector2.new(math.cos(up), -math.sin(up)) * (PHONE_LONG / 2)
		place(phone, middle)
		phone.Rotation = -degrees

		local look = middle - EYE
		place(sight, EYE + look / 2)
		sight.Size = UDim2.fromOffset(look.Magnitude, 3)
		sight.Rotation = math.deg(math.atan2(look.Y, look.X))

		local rolled = math.clamp((time - HOLD - TIP * 0.4) / ROLL, 0, 1) ^ 2
		local x = MARBLE_FROM + (MARBLE_TO - MARBLE_FROM) * rolled
		place(marble, Vector2.new(x, GROUND - 2 - MARBLE_RADIUS))
		local turned = (x - MARBLE_FROM) / MARBLE_RADIUS - 2.2
		shine.Position = UDim2.new(0.5, math.cos(turned) * 8, 0.5, math.sin(turned) * 8)

		caption.Text = if time < HOLD or resting > 0 then "Start tipped toward you" else "Tip forward to roll"
	end

	local time = 0
	draw(time)
	RunService.PreRender:Connect(function(deltaTime: number)
		if panel.Visible then
			time = (time + deltaTime) % (HOLD + TIP + ROLL + REST)
			draw(time)
		else
			time = 0
		end
	end)
	return panel
end

return TiltPicture
