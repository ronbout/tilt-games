--!strict
-- A small moving picture of a phone being tipped, seen from its edge: a bar that dips at one end, with a head beside it
-- when it's seen from the side.

local RunService = game:GetService("RunService")

local WIDE, HIGH = 230, 104
local LONG = 92
local SECONDS = 1.9 -- for each time round

-- from, to: degrees the right end of the bar is down
local KINDS = {
	flat = { from = -48, to = 0, head = true, text = "Flat, like a tray" },
	right = { from = 0, to = 24, head = false, text = "Right edge down" },
	away = { from = 0, to = 24, head = true, text = "Far edge down" },
} :: { [string]: any }

local TipPicture = {}

local function newBox(size: Vector2, color: Color3, radius: number, parent: Instance, ui: any): Frame
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Size = UDim2.fromOffset(size.X, size.Y)
	box.BackgroundColor3 = color
	box.BorderSizePixel = 0
	box.Parent = parent
	ui.round(box, radius)
	return box
end

-- Returns the picture, and a function that picks what it shows: "flat", "right" or "away"
function TipPicture.new(ui: any): (Frame, (string) -> ())
	local colors = ui.colors
	local panel = newBox(Vector2.new(WIDE, HIGH), colors.background, 14, ui.gui, ui)
	panel.Name = "TipPicture"
	panel.BackgroundTransparency = 0.08

	local head = newBox(Vector2.new(34, 34), colors.gold, 17, panel, ui)
	head.Position = UDim2.fromOffset(38, 30)
	local eye = newBox(Vector2.new(6, 9), colors.ink, 3, head, ui)
	eye.Position = UDim2.fromScale(0.78, 0.55)

	local phone = newBox(Vector2.new(LONG, 12), colors.ink, 5, panel, ui)
	phone.Position = UDim2.fromOffset(WIDE / 2, 46)
	local outline = Instance.new("UIStroke")
	outline.Color = colors.white
	outline.Thickness = 2
	outline.Parent = phone
	local screen = newBox(Vector2.new(LONG - 14, 4), Color3.fromRGB(130, 220, 255), 2, phone, ui)
	screen.Position = UDim2.new(0.5, 0, 0, 3)

	local caption = ui.newLabel("Caption", "", 17, Enum.Font.GothamBold, panel)
	caption.Position = UDim2.fromOffset(4, HIGH - 30)
	caption.Size = UDim2.new(1, -8, 0, 24)
	caption.TextColor3 = colors.gold

	local kind = KINDS.flat
	local time = 0
	RunService.PreRender:Connect(function(deltaTime: number)
		if not panel.Visible then
			return
		end
		time = (time + deltaTime) % SECONDS
		local share = math.clamp((time - 0.3) / 0.6, 0, 1)
		phone.Rotation = kind.from + (kind.to - kind.from) * share * share * (3 - 2 * share)
	end)

	return panel, function(name: string)
		kind = KINDS[name]
		time = 0
		head.Visible = kind.head
		caption.Text = kind.text
	end
end

return TipPicture
