--!strict
-- What Ball in a Cup looks like: a wooden cup in your hand, held like the paddle, the string, and a lawn far below.
-- Everything is built from plain parts, so it needs no models or uploads.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Hand = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arcade"):WaitForChild("Hand")) :: any
local newPart, newDisc = Hand.newPart, Hand.newDisc

local GROUND_DROP = 70 -- how far the ground is below the cup
local HAND_SCALE = 0.5 -- 1 is the paddle's
-- The handle runs straight back toward the player, as the paddle's does, so that the hand comes up from the bottom
-- of the screen, where the player's real one is
local HANDLE = CFrame.new(0, -2.4, 0)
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
CupScene.HAND_SCALE = HAND_SCALE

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

	-- The handle and hand both run along HANDLE's Z
	local along = HANDLE * CFrame.Angles(0, math.pi / 2, 0)
	local function newRod(name: string, across: number, from: number, to: number, color: Color3)
		local size = Vector3.new(to - from, across, across)
		local rod = newPart(model, name, size, along * CFrame.new(-(from + to) / 2, 0, 0), color, Enum.Material.Wood)
		rod.Shape = Enum.PartType.Cylinder
	end
	newRod("Handle", 2, 0, 17.5, WOOD)
	newRod("Collar", 2.6, radius + 0.4, radius + 1.2, DARK_WOOD)
	newRod("HandleEnd", 2.5, 17.2, 18.2, DARK_WOOD)
end

-- center: the middle of the cup's opening when it's upright. radius: of the opening
function CupScene.new(center: Vector3, radius: number): Scene
	local folder = Instance.new("Folder")
	folder.Name = "CupScene"
	folder.Parent = workspace

	local model = Instance.new("Model")
	model.Name = "Cup"
	buildCup(model, radius)
	Hand.new(model, HANDLE * CFrame.new(0, 0.35, 0), HAND_SCALE, true)
	model.WorldPivot = CFrame.identity
	model:PivotTo(CFrame.new(center))
	model.Parent = folder

	local grass = CFrame.new(center - Vector3.new(0, GROUND_DROP, 0))
	newPart(folder, "Ground", Vector3.new(2000, 2, 2000), grass, Color3.fromRGB(96, 158, 70), Enum.Material.Grass)
	local random = Random.new(7)
	for _ = 1, 60 do
		local at = grass.Position + Vector3.new(random:NextNumber(-70, 70), 1, random:NextNumber(-150, 90))
		local petals = if random:NextNumber() < 0.5 then Color3.new(1, 1, 1) else Color3.fromRGB(255, 220, 70)
		newDisc(folder, "Flower", 2.4, 0.5, at, petals)
		newDisc(folder, "FlowerMiddle", 1, 0.7, at, Color3.fromRGB(240, 160, 30))
	end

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
