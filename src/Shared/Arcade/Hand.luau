--!strict
-- The hand that holds things, colored to match the player's avatar, and the plain shapes it's made of.

local Players = game:GetService("Players")

local SLEEVE = Color3.fromRGB(104, 52, 196)
local DEFAULT_SKIN = Color3.fromRGB(214, 160, 122)
local WHITE = Color3.new(1, 1, 1)

local Hand = {}

---------------------------------------------------------------- Parts

function Hand.newPart(parent: Instance, name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?): Part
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
function Hand.newDisc(parent: Instance, name: string, across: number, thick: number, at: Vector3, color: Color3, material: Enum.Material?): Part
	local frame = CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 2)
	local disc = Hand.newPart(parent, name, Vector3.new(thick, across, across), frame, color, material)
	disc.Shape = Enum.PartType.Cylinder
	return disc
end

-- A stretched ball
function Hand.newBlob(parent: Instance, name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?): Part
	local blob = Hand.newPart(parent, name, size, frame, color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = blob
	return blob
end

-- A rounded tube through some points, like a finger
function Hand.newTube(parent: Instance, name: string, radius: number, color: Color3, points: { Vector3 })
	for index, point in points do
		local ball = Hand.newPart(parent, name, Vector3.one * radius * 2, CFrame.new(point), color)
		ball.Shape = Enum.PartType.Ball
		local before = points[index - 1]
		if before then
			local frame = CFrame.lookAt((before + point) / 2, point) * CFrame.Angles(0, math.pi / 2, 0)
			local tube = Hand.newPart(parent, name, Vector3.new((point - before).Magnitude, radius * 2, radius * 2), frame, color)
			tube.Shape = Enum.PartType.Cylinder
		end
	end
end

local newBlob, newTube = Hand.newBlob, Hand.newTube

---------------------------------------------------------------- The hand
-- Built around a handle that runs along Z, with the wrist toward +Z

-- A right hand, palm up: the palm is under the handle, the fingers curl over it from the left and the thumb from the right
local function build(model: Model, skin: Color3, bare: boolean?)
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
	if bare then
		newTube(model, "Wrist", 5, skin, { Vector3.new(3, -7.5, 47), Vector3.new(8, -14, 92) })
		return
	end
	newTube(model, "Cuff", 6.6, SLEEVE:Lerp(WHITE, 0.25), { Vector3.new(3, -7.6, 47.5), Vector3.new(3.2, -7.9, 49.5) })
	newTube(model, "Sleeve", 7.2, SLEEVE, { Vector3.new(3.5, -8.4, 52), Vector3.new(8, -14, 92) })
end

-- Adds a hand to a model whose pivot is at the origin, and repaints it once Roblox says what the player looks like.
-- place: where the handle's origin goes in the model. scale: 1 is the size that holds the table tennis paddle.
-- bare: leaves out the sleeve, so that none of it shows at the edge of the screen on a steep tilt.
function Hand.new(holder: Model, place: CFrame, scale: number, bare: boolean?)
	local arm = Instance.new("Model")
	arm.Name = "Hand"
	arm.Parent = holder

	local function paint(skin: Color3)
		arm:ClearAllChildren()
		build(arm, skin, bare)
		local pivot = holder:GetPivot()
		for _, part in arm:GetChildren() do
			if part:IsA("BasePart") then
				local frame = part.CFrame
				part.Size *= scale
				part.CFrame = pivot * place * (frame.Rotation + frame.Position * scale)
			end
		end
	end
	holder.WorldPivot = CFrame.identity
	paint(DEFAULT_SKIN)
	task.spawn(function()
		local found, description = pcall(function()
			return Players:GetHumanoidDescriptionFromUserIdAsync(Players.LocalPlayer.UserId)
		end)
		if found and description and holder.Parent then
			paint((description :: HumanoidDescription).RightArmColor)
		end
	end)
end

return Hand
