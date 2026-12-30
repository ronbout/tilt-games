--!strict
-- The ball's character: colors, a stripe that rolls with it, and a face that always looks up at the player.

export type Mood = "happy" | "worried" | "shocked" | "cheering"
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

-- Draws a face filling a square parent. Works on the ball and in menus.
function BallLook.buildFace(parent: Instance): Face
	local eyes: { Frame } = {}
	local pupils: { Frame } = {}
	for _, side in { -1, 1 } do
		local eye = oval("Eye", WHITE, 0.5 + side * 0.19, 0.4, 0.33, 0.44, parent)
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
		gasp.Size = if mood == "shocked" then UDim2.fromScale(0.28, 0.32) else UDim2.fromScale(0.18, 0.18)
		for _, eye in eyes do
			eye.Size = if smiling then UDim2.fromScale(0.33, 0.44) else UDim2.fromScale(0.37, 0.52)
		end
		for _, pupil in pupils do
			pupil.Size = if smiling then UDim2.fromScale(0.62, 0.64) else UDim2.fromScale(0.42, 0.42)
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

-- Dresses a ball part in a skin from SkinCatalog. Returns a function to call every frame with the
-- mood to show, and one that changes the skin.
function BallLook.dress(ball: Part, colors: any): ((Mood) -> (), (any) -> ())
	local fullSize = ball.Size.X
	ball.Material = Enum.Material.SmoothPlastic
	ball.Color = colors.body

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
	stripe.Color = colors.stripe
	stripe.Parent = workspace

	-- The face rides on its own marker: attached to the ball itself, it would spin with it
	local faceMarker = Instance.new("Part")
	faceMarker.Name = "BallFaceMarker"
	faceMarker.Anchored = true
	faceMarker.CanCollide = false
	faceMarker.CanQuery = false
	faceMarker.CanTouch = false
	faceMarker.Transparency = 1
	faceMarker.Size = Vector3.new(0.1, 0.1, 0.1)
	faceMarker.Parent = workspace

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "BallFace"
	billboard.Adornee = faceMarker
	billboard.LightInfluence = 0
	billboard.ResetOnSpawn = false
	billboard.Parent = faceMarker
	local face = BallLook.buildFace(billboard)

	local function setSkin(skin: any)
		ball.Color = skin.body
		stripe.Color = skin.stripe
	end

	local function update(mood: Mood)
		local visible = ball.Transparency < 1
		billboard.Enabled = visible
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
		billboard.Size = UDim2.fromScale(diameter * 0.8, diameter * 0.8)
		faceMarker.CFrame = CFrame.new(ball.Position + Vector3.new(0, diameter / 2 + 0.1, 0) + heading * 0.22 * scale)
		face.lookToward(Vector2.new(heading.X, heading.Z))
		face.setMood(mood)
	end
	return update, setSkin
end

return BallLook
