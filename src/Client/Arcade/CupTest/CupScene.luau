--!strict
-- What Ball in a Cup looks like: a wooden cup, the hand holding it, its string, and a lawn far below.
-- Everything is built from plain parts, so it needs no models or uploads.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hand = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arcade"):WaitForChild("Hand")) :: any
local newPart, newDisc = Hand.newPart, Hand.newDisc

local GROUND_DROP = 70 -- how far the ground is below the cup
local HAND_SCALE = 0.7
local CUP_DEEP = 5
local PIECES = 16 -- in the string
local STRING_THICK = 0.35

local WOOD = Color3.fromRGB(214, 168, 108)
local DARK_WOOD = Color3.fromRGB(128, 74, 40)
local INSIDE = Color3.fromRGB(70, 40, 24)
local PAINT = Color3.fromRGB(206, 38, 56)
local STRING = Color3.fromRGB(250, 246, 232)

export type Scene = {
	move: (frame: CFrame) -> (), -- the middle of the cup's opening
	drawString: (from: Vector3, to: Vector3, length: number) -> (),
	destroy: () -> (),
}

local CupScene = {}

local function buildCup(model: Model, radius: number)
	-- A bowl made of slices, each narrower than the one above
	local outside, slices = radius + 0.6, 10
	for slice = 1, slices do
		local depth = (slice - 0.5) / slices * CUP_DEEP
		local across = 2 * math.max(outside * math.sqrt(1 - (depth / CUP_DEEP) ^ 2), 1.2)
		local color = if slice == 4 or slice == 5 then PAINT else WOOD
		newDisc(model, "Bowl", across, CUP_DEEP / slices, Vector3.new(0, -depth, 0), color, Enum.Material.Wood)
	end
	newDisc(model, "Inside", radius * 2, 0.1, Vector3.new(0, 0.01, 0), INSIDE, Enum.Material.Wood)

	newDisc(model, "Collar", 3.4, 0.8, Vector3.new(0, -CUP_DEEP, 0), DARK_WOOD, Enum.Material.Wood)
	newDisc(model, "Handle", 2.6, 12, Vector3.new(0, -CUP_DEEP - 6, -0.4), WOOD, Enum.Material.Wood)
end

-- center: the middle of the cup's opening when it's upright. radius: of the opening
function CupScene.new(center: Vector3, radius: number): Scene
	local folder = Instance.new("Folder")
	folder.Name = "CupScene"
	folder.Parent = workspace

	local model = Instance.new("Model")
	model.Name = "Cup"
	buildCup(model, radius)
	-- Upright: the hand's own handle runs along Z, so this turns it to point down, with the fingertips facing us
	Hand.new(model, CFrame.new(0, 7, 0) * CFrame.Angles(math.pi / 2, 0, 0), HAND_SCALE)
	model.WorldPivot = CFrame.identity
	model:PivotTo(CFrame.new(center))
	model.Parent = folder

	local grass = CFrame.new(center - Vector3.new(0, GROUND_DROP, 0))
	newPart(folder, "Ground", Vector3.new(2000, 2, 2000), grass, Color3.fromRGB(96, 158, 70), Enum.Material.Grass)

	local pieces: { Part } = {}
	for index = 1, PIECES do
		local piece = newPart(folder, "String", Vector3.one, CFrame.new(center), STRING)
		piece.Shape = Enum.PartType.Cylinder
		piece.CastShadow = false
		pieces[index] = piece
	end

	return {
		move = function(frame)
			model:PivotTo(frame)
		end,

		-- A slack string droops, by about as much as its spare length allows
		drawString = function(from, to, length)
			local slack = math.max(length - (to - from).Magnitude, 0)
			local droop = Vector3.new(0, -math.sqrt(slack * length) * 0.75, 0)
			local before = from
			for index, piece in pieces do
				local t = index / PIECES
				local point = from:Lerp(to, t) + droop * 4 * t * (1 - t) * 0.75
				local along = point - before
				local size = math.max(along.Magnitude, 0.05)
				piece.Size = Vector3.new(size + STRING_THICK / 2, STRING_THICK, STRING_THICK)
				piece.CFrame = CFrame.fromRotationBetweenVectors(Vector3.xAxis, if along.Magnitude > 1e-3 then along.Unit else Vector3.xAxis)
					+ (before + point) / 2
				before = point
			end
		end,

		destroy = function()
			folder:Destroy()
		end,
	}
end

return CupScene
