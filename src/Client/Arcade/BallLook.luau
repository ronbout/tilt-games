--!strict
-- The ball's character: colors, a stripe that rolls with it, and a face that always looks up at the player,
-- with the skin's features (ears, fangs, sprinkles) around it.

export type Mood = "happy" | "worried" | "shocked" | "cheering" | "agape" | "asleep"
export type Face = { setMood: (Mood) -> (), lookToward: (Vector2) -> () }

local BallLook = {}

local INK = Color3.fromRGB(28, 20, 44)
local MOUTH = Color3.fromRGB(84, 36, 58)
local WHITE = Color3.new(1, 1, 1)

local function oval(name: string, color: Color3, x: number, y: number, width: number, height: number, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(x, y)
	frame.Size = UDim2.fromScale(width, height)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

-- A triangle pointing up. Roblox has none, so it's two halves, each faded out along its diagonal.
local function point(color: Color3, x: number, y: number, width: number, height: number, rotation: number, parent: Instance)
	local holder = Instance.new("Frame")
	holder.Name = "Point"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(x, y)
	holder.Size = UDim2.fromScale(width, height)
	holder.Rotation = rotation
	holder.BackgroundTransparency = 1
	for side = 0, 1 do
		local half = Instance.new("Frame")
		half.Position = UDim2.fromScale(side * 0.5, 0)
		half.Size = UDim2.fromScale(0.505, 1)
		half.BackgroundColor3 = color
		half.BorderSizePixel = 0
		local cut = Instance.new("UIGradient")
		local slope = math.deg(math.atan2(width / 2, height)) -- the cut runs corner to corner
		cut.Rotation = if side == 0 then slope else 180 - slope
		cut.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.49, 1),
			NumberSequenceKeypoint.new(0.51, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
		cut.Parent = half
		half.Parent = holder
	end
	holder.Parent = parent
end

-- Features are drawn on a canvas CANVAS balls wide, so that ears have room to stick out
local CANVAS = 2.2
local FACE = 0.8 -- the face's width, in balls

local function newLayer(name: string, parent: Instance): Frame
	local layer = Instance.new("Frame")
	layer.Name = name
	layer.Size = UDim2.fromScale(1, 1)
	layer.BackgroundTransparency = 1
	layer.Parent = parent
	return layer
end

local function drawFeatures(features: { any }?, canvas: Instance)
	for _, feature in features or {} do
		local shape, x, y, width, height, color, rotation = table.unpack(feature, 1, 7)
		x, y, width, height = 0.5 + x / CANVAS, 0.5 + y / CANVAS, width / CANVAS, height / CANVAS
		if shape == "point" then
			point(color, x, y, width, height, rotation or 0, canvas)
		else
			local frame = oval("Feature", color, x, y, width, height, canvas)
			frame.Rotation = rotation or 0
			if shape == "box" then
				(frame:FindFirstChildOfClass("UICorner") :: UICorner).CornerRadius = UDim.new(0.3, 0)
			end
		end
	end
end

-- Draws a face filling a square parent
local function buildFace(parent: Instance, skin: any): Face
	local eyes: { Frame } = {}
	local pupils: { Frame } = {}
	local wide = if skin.oneEye then 1.35 else 1
	for _, side in if skin.oneEye then { 0 } else { -1, 1 } do
		local eye = oval("Eye", skin.eyeColor or WHITE, 0.5 + side * 0.19, if skin.oneEye then 0.36 else 0.4, 0.33, 0.44, parent)
		local pupil = oval("Pupil", INK, 0.5, 0.5, 0.62, 0.64, eye)
		oval("Glint", WHITE, 0.34, 0.28, 0.36, 0.32, pupil)
		table.insert(eyes, eye)
		table.insert(pupils, pupil)
	end

	-- A smile is an oval with its top half clipped off
	local smile = Instance.new("Frame")
	smile.Name = "Smile"
	smile.AnchorPoint = Vector2.new(0.5, 0)
	smile.Position = UDim2.fromScale(0.5, 0.66)
	smile.BackgroundTransparency = 1
	smile.ClipsDescendants = true
	smile.Parent = parent
	oval("Lips", MOUTH, 0.5, 0, 1, 2, smile)
	local gasp = oval("Gasp", MOUTH, 0.5, 0.77, 0.18, 0.2, parent)

	local current: Mood? = nil
	local function setMood(mood: Mood)
		if mood == current then
			return
		end
		current = mood
		local smiling = mood == "happy" or mood == "cheering"
		smile.Visible = smiling
		gasp.Visible = not smiling
		smile.Size = if mood == "cheering" then UDim2.fromScale(0.54, 0.28) else UDim2.fromScale(0.44, 0.21)
		gasp.Size = if mood == "agape"
			then UDim2.fromScale(0.42, 0.44)
			elseif mood == "shocked" then UDim2.fromScale(0.28, 0.32)
			else UDim2.fromScale(0.18, 0.18)
		gasp.Position = UDim2.fromScale(0.5, if mood == "agape" then 0.8 else 0.77)
		local asleep = mood == "asleep" -- only a dark line is left of each eye
		for _, eye in eyes do
			eye.BackgroundTransparency = if asleep then 1 else 0
			eye.Size = if asleep then UDim2.fromScale(0.33 * wide, 0.08) elseif smiling then UDim2.fromScale(0.33 * wide, 0.44) else UDim2.fromScale(0.37 * wide, 0.52)
		end
		for _, pupil in pupils do
			(pupil:FindFirstChild("Glint") :: Frame).Visible = not asleep
			pupil.Size = if asleep then UDim2.fromScale(1, 1) elseif smiling then UDim2.fromScale(0.62, 0.64) else UDim2.fromScale(0.42, 0.42)
		end
	end

	-- direction: x right, y down, length 0 to 1
	local function lookToward(direction: Vector2)
		for _, pupil in pupils do
			pupil.Position = UDim2.fromScale(0.5 + direction.X * 0.17, 0.5 + direction.Y * 0.16)
		end
	end

	setMood("happy")
	return { setMood = setMood, lookToward = lookToward }
end

-- Draws a skin's face and everything around it. front goes over the ball and behind goes under it; both
-- must be squares CANVAS balls wide.
local function buildLook(front: Instance, behind: Instance, skin: any): Face
	for _, canvas in { front, behind } do
		canvas:ClearAllChildren()
	end
	drawFeatures(skin.behind, newLayer("Behind", behind))
	drawFeatures(skin.onBall, newLayer("OnBall", front))
	local holder = newLayer("Face", front)
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(FACE / CANVAS, FACE / CANVAS)
	local face = buildFace(holder, skin)
	drawFeatures(skin.onTop, newLayer("OnTop", front))
	return face
end

-- A flat drawing of a ball, for menus. Returns it and a function that changes its skin.
function BallLook.newPicture(name: string, size: number, parent: Instance): (Frame, (any) -> ())
	local picture = Instance.new("Frame")
	picture.Name = name
	picture.Size = UDim2.fromOffset(size, size)
	picture.BackgroundTransparency = 1
	local function newCanvas(canvasName: string): Frame
		local canvas = newLayer(canvasName, picture)
		canvas.AnchorPoint = Vector2.new(0.5, 0.5)
		canvas.Position = UDim2.fromScale(0.5, 0.5)
		canvas.Size = UDim2.fromScale(CANVAS, CANVAS)
		return canvas
	end
	local behind = newCanvas("BehindCanvas")
	local body = oval("Body", WHITE, 0.5, 0.5, 1, 1, picture)
	local edge = Instance.new("UIStroke") -- keeps the purple ball visible on the purple menu
	edge.Color = WHITE
	edge.Thickness = 3
	edge.Parent = body
	local band = Instance.new("Frame")
	band.Name = "Stripe"
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(0.5, 0.5)
	band.Size = UDim2.fromScale(0.18, 0.97)
	band.BorderSizePixel = 0
	band.Parent = body
	local front = newCanvas("FrontCanvas")
	picture.Parent = parent
	return picture, function(skin: any)
		body.BackgroundColor3 = skin.body
		band.BackgroundColor3 = skin.stripe
		edge.Enabled = skin.behind == nil -- a ring would cut ears off from the ball
		buildLook(front, behind, skin)
	end
end

-- Dresses a ball part in a skin from SkinCatalog. Returns a function to call every frame with the
-- mood to show and the side the face is on, and one that changes the skin.
function BallLook.dress(ball: Part, colors: any): ((Mood, Vector3) -> (), (any) -> ())
	local fullSize = ball.Size.X
	ball.Material = Enum.Material.SmoothPlastic

	-- A disc a hair wider than the ball shows up as a band around it
	local stripe = Instance.new("Part")
	stripe.Name = "BallStripe"
	stripe.Shape = Enum.PartType.Cylinder
	stripe.Anchored = true
	stripe.CanCollide = false
	stripe.CanQuery = false
	stripe.CanTouch = false
	stripe.CastShadow = false
	stripe.Material = Enum.Material.SmoothPlastic
	stripe.Parent = workspace

	-- Each drawing rides on its own marker: attached to the ball itself, it would spin with it
	local function newDrawing(name: string): (Part, BillboardGui)
		local marker = Instance.new("Part")
		marker.Name = name .. "Marker"
		marker.Anchored = true
		marker.CanCollide = false
		marker.CanQuery = false
		marker.CanTouch = false
		marker.Transparency = 1
		marker.Size = Vector3.new(0.1, 0.1, 0.1)
		marker.Parent = workspace
		local billboard = Instance.new("BillboardGui")
		billboard.Name = name
		billboard.Adornee = marker
		billboard.LightInfluence = 0
		billboard.ResetOnSpawn = false
		billboard.Parent = marker
		return marker, billboard
	end
	local faceMarker, faceBoard = newDrawing("BallFace")
	-- Ears are drawn through the ball's middle, so the ball itself hides their inner ends
	local earsMarker, earsBoard = newDrawing("BallEars")
	local face: Face

	local function setSkin(skin: any)
		ball.Color = skin.body
		stripe.Color = skin.stripe
		face = buildLook(faceBoard, earsBoard, skin)
	end
	setSkin(colors)

	local function update(mood: Mood, facing: Vector3)
		local visible = ball.Transparency < 1
		faceBoard.Enabled = visible
		earsBoard.Enabled = visible
		stripe.Transparency = if visible then 0 else 1
		if not visible then
			return
		end
		local diameter = ball.Size.X -- changes while the ball pops up or drops
		local scale = diameter / fullSize
		stripe.Size = Vector3.new(0.17 * diameter, diameter * 1.012, diameter * 1.012)
		stripe.CFrame = ball.CFrame

		-- Lean the face and eyes the way the ball is rolling
		local velocity = ball.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		local heading = if velocity.Magnitude > 0.3 then velocity.Unit * math.min(velocity.Magnitude / 12, 1) else Vector3.zero
		faceBoard.Size = UDim2.fromScale(diameter * CANVAS, diameter * CANVAS)
		earsBoard.Size = faceBoard.Size
		earsMarker.CFrame = CFrame.new(ball.Position + heading * 0.1 * scale)
		-- Seen from above, the screen's right and down are X and Z. From anywhere else, work them out.
		local glance = Vector2.new(heading.X, heading.Z)
		local camera = workspace.CurrentCamera
		if facing ~= Vector3.yAxis and camera then
			glance = Vector2.new(heading:Dot(camera.CFrame.RightVector), -heading:Dot(camera.CFrame.UpVector))
			heading -= facing * heading:Dot(facing) -- or the face would sink into the ball
		end
		faceMarker.CFrame = CFrame.new(ball.Position + facing * (diameter / 2 + 0.1) + heading * 0.22 * scale)
		face.lookToward(glance)
		face.setMood(mood)
	end
	return update, setSkin
end

return BallLook
