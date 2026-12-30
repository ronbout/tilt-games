--!strict
-- What the paddle game looks like: the paddle, the hand holding it, the rings drawn on it, and the ground far below.
-- Everything is built from plain parts, so it needs no models or uploads.

local Players = game:GetService("Players")

local PaddleRules = require(script.Parent:WaitForChild("PaddleRules")) :: any

local RADIUS = PaddleRules.PADDLE_RADIUS
local GROUND_DROP = 62 -- how far the ground is below the paddle
local PIXELS = 20 -- per stud, for the rings
local FLASH = 0.3 -- how strongly the rubber lights up; much more hides the circles
local WOOD = Color3.fromRGB(214, 168, 108)
local DARK_WOOD = Color3.fromRGB(128, 74, 40)
local RED_RUBBER = Color3.fromRGB(150, 6, 18)
local BLACK_RUBBER = Color3.fromRGB(22, 22, 26)
local SLEEVE = Color3.fromRGB(104, 52, 196)
local DEFAULT_SKIN = Color3.fromRGB(214, 160, 122)

local WHITE = Color3.new(1, 1, 1)
local GREEN = Color3.fromRGB(70, 235, 120)
local GOLD = Color3.fromRGB(255, 205, 50)

export type Scene = {
	setGround: (name: string) -> (),
	move: (frame: CFrame) -> (), -- the middle of the paddle's top surface
	setCircle: (spot: Vector2?, radius: number, gold: boolean) -> (),
	setNextCircle: (spot: Vector2?, radius: number) -> (),
	setLanding: (spot: Vector2?, radius: number) -> (),
	flash: (good: boolean) -> (),
	destroy: () -> (),
}

local PaddleScene = {}

---------------------------------------------------------------- Parts

local function newPart(parent: Instance, name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

-- A flat disc lying on its back
local function newDisc(parent: Instance, name: string, across: number, thick: number, at: Vector3, color: Color3, material: Enum.Material?): Part
	local frame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	local disc = newPart(parent, name, Vector3.new(thick, across, across), frame, color, material)
	disc.Shape = Enum.PartType.Cylinder
	return disc
end

-- A stretched ball
local function newBlob(parent: Instance, name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?): Part
	local blob = newPart(parent, name, size, frame, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = blob
	return blob
end

-- A rounded tube through some points, like a finger
local function newTube(parent: Instance, name: string, radius: number, color: Color3, points: { Vector3 })
	for index, point in points do
		local ball = newPart(parent, name, Vector3.one * radius * 2, CFrame.new(point), color)
		ball.Shape = Enum.PartType.Ball
		local before = points[index - 1]
		if before then
			local frame = CFrame.lookAt((before + point) / 2, point) * CFrame.Angles(0, math.pi / 2, 0)
			local tube = newPart(parent, name, Vector3.new((point - before).Magnitude, radius * 2, radius * 2), frame, color)
			tube.Shape = Enum.PartType.Cylinder
		end
	end
end

---------------------------------------------------------------- Paddle and hand
-- Built around the middle of the paddle's top surface. The handle points toward the player (+Z).

local function buildPaddle(model: Model): Part
	newDisc(model, "Blade", RADIUS * 2 + 0.7, 0.9, Vector3.new(0, -0.8, 0), WOOD, Enum.Material.Wood)
	newDisc(model, "BackRubber", RADIUS * 2 - 0.2, 0.4, Vector3.new(0, -1.4, 0), BLACK_RUBBER)
	local rubber = newDisc(model, "Rubber", RADIUS * 2, 0.4, Vector3.new(0, -0.2, 0), RED_RUBBER, Enum.Material.Rubber)

	-- Where the rubber stops and the wood runs into the handle
	newPart(model, "Throat", Vector3.new(11, 1.25, 4.6), CFrame.new(0, -0.55, 13.7), WOOD, Enum.Material.Wood)
	for _, side in { -1, 1 } do
		local shoulder = CFrame.new(side * 3.7, -0.6, 16.4) * CFrame.Angles(0, side * math.rad(-38), 0)
		newPart(model, "Shoulder", Vector3.new(3.4, 1.1, 6), shoulder, WOOD, Enum.Material.Wood)
	end
	newPart(model, "Handle", Vector3.new(5, 3, 20), CFrame.new(0, -0.7, 25.5), WOOD, Enum.Material.Wood)
	newPart(model, "HandleStripe", Vector3.new(1.7, 3.12, 20.1), CFrame.new(0, -0.7, 25.5), DARK_WOOD, Enum.Material.Wood)
	newPart(model, "HandleEnd", Vector3.new(5.8, 3.4, 2), CFrame.new(0, -0.7, 35.5), DARK_WOOD, Enum.Material.Wood)
	return rubber
end

-- A right hand, palm up: the palm is under the handle, the fingers curl over it from the left and the thumb from the right
local function buildHand(model: Model, skin: Color3)
	local nail = skin:Lerp(WHITE, 0.45)
	newBlob(model, "Palm", Vector3.new(16, 8, 20), CFrame.new(0.6, -4.8, 27), skin)
	newBlob(model, "ThumbBase", Vector3.new(7.5, 7, 13), CFrame.new(5.6, -3.6, 28) * CFrame.Angles(0, math.rad(14), 0), skin)

	local fingers = {
		{ z = 20.2, radius = 1.6, reach = 1.6 },
		{ z = 23.6, radius = 1.7, reach = 2 },
		{ z = 27.1, radius = 1.6, reach = 1.6 },
		{ z = 30.3, radius = 1.35, reach = 0.8 },
	}
	for index, finger in fingers do
		local z, r = finger.z, finger.radius
		local tip = Vector3.new(finger.reach, 1.2 + r * 0.55, z - 0.9)
		newTube(model, "Finger" .. index, r, skin, {
			Vector3.new(-4.6, -5, z + 0.6),
			Vector3.new(-6, -1.6, z + 0.2),
			Vector3.new(-3.6, 1.5 + r * 0.55, z - 0.4),
			tip,
		})
		newBlob(model, "Nail", Vector3.new(r * 1.5, r * 0.7, r * 1.25), CFrame.new(tip + Vector3.new(0.45, r * 0.75, 0)), nail)
	end

	local thumbTip = Vector3.new(2.7, 1.9, 15.6)
	newTube(model, "Thumb", 1.85, skin, { Vector3.new(7, -2.6, 25.5), Vector3.new(6.1, 0.2, 20.2), thumbTip })
	newBlob(model, "Nail", Vector3.new(2.3, 1.2, 2.8), CFrame.new(thumbTip + Vector3.new(-0.2, 1.4, -0.5)), nail)

	newTube(model, "Wrist", 5, skin, { Vector3.new(1.4, -5.6, 34), Vector3.new(3, -7.5, 47) })
	newTube(model, "Cuff", 6.6, SLEEVE:Lerp(WHITE, 0.25), { Vector3.new(3, -7.6, 47.5), Vector3.new(3.2, -7.9, 49.5) })
	newTube(model, "Sleeve", 7.2, SLEEVE, { Vector3.new(3.5, -8.4, 52), Vector3.new(8, -14, 92) })
end

-- Colors the hand to match the player's avatar, once Roblox says what that is
local function matchSkin(model: Model, repaint: (Color3) -> ())
	task.spawn(function()
		local found, description = pcall(function()
			return Players:GetHumanoidDescriptionFromUserIdAsync(Players.LocalPlayer.UserId)
		end)
		if found and description and model.Parent then
			repaint((description :: HumanoidDescription).RightArmColor)
		end
	end)
end

---------------------------------------------------------------- Rings drawn on the rubber

local function newRing(name: string, parent: Instance, color: Color3, thickness: number, fill: number): (Frame, UIStroke)
	local ring = Instance.new("Frame")
	ring.Name = name
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundColor3 = color
	ring.BackgroundTransparency = fill
	ring.BorderSizePixel = 0
	ring.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = ring
	ring.Parent = parent
	return ring, stroke
end

local function place(ring: Frame, spot: Vector2?, radius: number)
	ring.Visible = spot ~= nil
	if spot then
		ring.Position = UDim2.new(0.5, spot.X * PIXELS, 0.5, spot.Y * PIXELS)
		ring.Size = UDim2.fromOffset(radius * 2 * PIXELS, radius * 2 * PIXELS)
	end
end

---------------------------------------------------------------- Grounds

type Ground = { rubber: Color3, build: (parent: Instance, top: Vector3, random: Random) -> () }

local function base(parent: Instance, top: Vector3, color: Color3, material: Enum.Material)
	newPart(parent, "Ground", Vector3.new(500, 2, 500), CFrame.new(top - Vector3.new(0, 1, 0)), color, material)
end

-- Scatters things around the middle of the ground, which is all the camera sees
local function scatter(count: number, random: Random, action: (offset: Vector3) -> ())
	for _ = 1, count do
		action(Vector3.new(random:NextNumber(-70, 70), 0, random:NextNumber(-150, 90)))
	end
end

local grounds: { [string]: Ground } = {
	moon = {
		rubber = RED_RUBBER,
		build = function(parent, top, random)
			local dust = Color3.fromRGB(150, 152, 160)
			base(parent, top, dust, Enum.Material.Sand)
			scatter(26, random, function(offset)
				local across = random:NextNumber(5, 26)
				local at = top + offset
				newDisc(parent, "CraterRim", across * 1.25, 0.5, at, dust:Lerp(WHITE, 0.3), Enum.Material.Sand)
				newDisc(parent, "Crater", across, 0.6, at, dust:Lerp(Color3.new(), 0.38), Enum.Material.Sand)
			end)
		end,
	},
	mars = {
		rubber = BLACK_RUBBER,
		build = function(parent, top, random)
			local sand = Color3.fromRGB(190, 92, 52)
			base(parent, top, sand, Enum.Material.Sand)
			scatter(9, random, function(offset)
				local size = Vector3.new(random:NextNumber(30, 60), 2, random:NextNumber(12, 24))
				local frame = CFrame.new(top + offset) * CFrame.Angles(0, random:NextNumber(-0.4, 0.4), 0)
				newBlob(parent, "Dune", size, frame, sand:Lerp(Color3.fromRGB(235, 150, 96), 0.45), Enum.Material.Sand)
			end)
			scatter(34, random, function(offset)
				local size = Vector3.new(random:NextNumber(2, 9), random:NextNumber(2, 6), random:NextNumber(2, 9))
				local frame = CFrame.new(top + offset) * CFrame.Angles(0, random:NextNumber(0, 6), 0)
				newBlob(parent, "Rock", size, frame, Color3.fromRGB(112, 50, 34), Enum.Material.Slate)
			end)
		end,
	},
	grass = {
		rubber = RED_RUBBER,
		build = function(parent, top, random)
			base(parent, top, Color3.fromRGB(96, 158, 70), Enum.Material.Grass)
			scatter(60, random, function(offset)
				local petals = if random:NextNumber() < 0.5 then WHITE else Color3.fromRGB(255, 220, 70)
				newDisc(parent, "Flower", 2.4, 0.5, top + offset, petals)
				newDisc(parent, "FlowerMiddle", 1, 0.7, top + offset, Color3.fromRGB(240, 160, 30))
			end)
		end,
	},
	sidewalk = {
		rubber = RED_RUBBER,
		build = function(parent, top, random)
			base(parent, top, Color3.fromRGB(88, 88, 84), Enum.Material.Concrete)
			for x = -4, 4 do
				for z = -7, 3 do
					local shade = random:NextInteger(170, 194)
					local at = CFrame.new(top + Vector3.new(x * 40, 0, z * 40))
					newPart(parent, "Slab", Vector3.new(38.8, 1, 38.8), at, Color3.fromRGB(shade, shade, shade - 6), Enum.Material.Concrete)
				end
			end
		end,
	},
	brick = {
		rubber = BLACK_RUBBER,
		build = function(parent, top, random)
			-- Bricks laid like a garden path, each row half a brick along from the last
			base(parent, top, Color3.fromRGB(176, 164, 148), Enum.Material.Sand)
			local long, wide = 19, 9
			for row = -26, 12 do
				for column = -7, 7 do
					local x = column * (long + 1) + (if row % 2 == 0 then 0 else (long + 1) / 2)
					local color = Color3.fromRGB(158, 70, 52):Lerp(Color3.fromRGB(120, 48, 40), random:NextNumber())
					local at = CFrame.new(top + Vector3.new(x, 0, row * (wide + 1)))
					newPart(parent, "Brick", Vector3.new(long, 1, wide), at, color, Enum.Material.Concrete)
				end
			end
		end,
	},
}

---------------------------------------------------------------- The whole scene

-- center: the middle of the paddle's top surface when it's flat
function PaddleScene.new(center: Vector3): Scene
	local folder = Instance.new("Folder")
	folder.Name = "PaddleScene"
	folder.Parent = workspace

	local model = Instance.new("Model")
	model.Name = "Paddle"
	local rubber = buildPaddle(model)
	local arm = Instance.new("Model")
	arm.Name = "Hand"
	arm.Parent = model
	buildHand(arm, DEFAULT_SKIN)

	local board = newPart(model, "Board", Vector3.new(RADIUS * 2, 0.05, RADIUS * 2), CFrame.new(0, 0.12, 0), WHITE)
	board.Transparency = 1
	model.WorldPivot = CFrame.identity
	model:PivotTo(CFrame.new(center))
	model.Parent = folder

	local gui = Instance.new("SurfaceGui")
	gui.Name = "Rings"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS
	gui.LightInfluence = 0
	gui.ClipsDescendants = true
	gui.Adornee = board
	gui.Parent = board
	local nextRing = newRing("NextCircle", gui, WHITE, 4, 1)
	local circle, circleEdge = newRing("Circle", gui, GREEN, 9, 0.62)
	local middle, middleEdge = newRing("Middle", circle, GREEN, 3, 0.55)
	middle.Visible = true
	middle.Position = UDim2.fromScale(0.5, 0.5)
	local landing = newRing("Landing", gui, WHITE, 8, 1)

	matchSkin(model, function(skin)
		arm:ClearAllChildren()
		local frame = model:GetPivot()
		model:PivotTo(CFrame.identity)
		buildHand(arm, skin)
		model:PivotTo(frame)
	end)

	local groundFolder: Folder? = nil
	local rubberColor = RED_RUBBER
	local flashColor, flashedAt = WHITE, -math.huge

	return {
		setGround = function(name)
			if groundFolder then
				groundFolder:Destroy()
			end
			local ground = grounds[name] or grounds.grass
			local holder = Instance.new("Folder")
			holder.Name = "Ground"
			ground.build(holder, center - Vector3.new(0, GROUND_DROP, 0), Random.new(7))
			holder.Parent = folder
			groundFolder = holder
			rubberColor = ground.rubber
			rubber.Color = rubberColor
		end,

		move = function(frame)
			model:PivotTo(frame)
			local fade = math.clamp((os.clock() - flashedAt) / 0.35, 0, 1)
			rubber.Color = rubberColor:Lerp(flashColor, FLASH * (1 - fade))
		end,

		setCircle = function(spot, radius, gold)
			place(circle, spot, radius)
			local color = if gold then GOLD else GREEN
			circle.BackgroundColor3, circleEdge.Color = color, color
			middle.BackgroundColor3, middleEdge.Color = color, color
			middle.Size = UDim2.fromScale(PaddleRules.CENTER_SIZE, PaddleRules.CENTER_SIZE)
		end,
		setNextCircle = function(spot, radius)
			place(nextRing, spot, radius)
		end,
		setLanding = function(spot, radius)
			place(landing, spot, radius)
		end,

		flash = function(good)
			flashColor = if good then Color3.fromRGB(110, 230, 130) else Color3.fromRGB(255, 120, 90)
			flashedAt = os.clock()
		end,

		destroy = function()
			folder:Destroy()
		end,
	}
end

return PaddleScene
