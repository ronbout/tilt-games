--!strict
-- Builds the track for the rolling test from the list in RollSettings, and remembers where its middle line runs.
-- Slopes only change across a straight seam and bends are flat, so neighboring pieces always meet without a step.

local THICK = 2
local RAIL_HIGH, RAIL_THICK = 1.5, 1
local BEND_STEP = 5 -- degrees
local SLOPE_STEP = 2.5 -- degrees
local SLOPE_PIECE = 3 -- studs
local SAMPLE_GAP = 3
local BAND_GAP = 12 -- between the bands painted on the track, which show how fast the ball is going
local GROUND_BELOW = 14 -- how far the ground is below the lowest part of the track
local START = Vector3.new(0, 120, 0)

local FLOOR = Color3.fromRGB(255, 196, 84)
local BAND = Color3.fromRGB(242, 168, 58)
local OPEN_FLOOR = Color3.fromRGB(92, 184, 214)
local OPEN_BAND = Color3.fromRGB(70, 160, 194)
local RAIL = Color3.fromRGB(104, 52, 196)
local WHITE = Color3.new(1, 1, 1)
local POST = Color3.fromRGB(232, 62, 90)
local FINISH = Color3.fromRGB(60, 235, 130)

-- One spot on the middle line. frame: on the surface, with -Z pointing along the track. along: studs from the start
-- safe: the spot to come back to
export type Spot = { frame: CFrame, along: number, width: number, open: boolean, safe: number }

local RollTrack = {}

local function newPart(parent: Instance, name: string, size: Vector3, frame: CFrame, color: Color3, solid: boolean): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = solid
	part.CanQuery = false
	part.CanTouch = false
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

-- An upright rod standing on a point
local function newRod(parent: Instance, name: string, across: number, base: Vector3, height: number, color: Color3, solid: boolean)
	local frame = CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	newPart(parent, name, Vector3.new(height, across, across), frame, color, solid).Shape = Enum.PartType.Cylinder
end

-- Far below: a lawn, the legs that hold the track up, and trees beside it
local function buildScenery(folder: Folder, spots: { Spot })
	local ground = math.huge
	for _, spot in spots do
		ground = math.min(ground, spot.frame.Y)
	end
	ground -= GROUND_BELOW
	local lawnFrame = CFrame.new(START.X, ground - 1, START.Z - 300)
	local lawn = newPart(folder, "Ground", Vector3.new(2000, 2, 2000), lawnFrame, Color3.fromRGB(96, 158, 70), true)
	lawn.Material = Enum.Material.Grass
	for index = 8, #spots, 12 do
		local top = spots[index].frame.Position - Vector3.new(0, THICK, 0)
		newRod(folder, "Leg", 2.4, Vector3.new(top.X, ground, top.Z), top.Y - ground - 0.3, RAIL, false)
	end
	local random = Random.new(4)
	for index = 1, #spots, 3 do
		local side = if random:NextNumber() < 0.5 then -1 else 1
		local beside = spots[index].frame * Vector3.new(side * random:NextNumber(24, 70), 0, random:NextNumber(-10, 10))
		local base = Vector3.new(beside.X, ground, beside.Z)
		local clear = true
		for _, spot in spots do
			clear = clear and ((spot.frame.Position - base) * Vector3.new(1, 0, 1)).Magnitude > 21
		end
		if clear then
			local height, across = random:NextNumber(10, 34), random:NextNumber(11, 18)
			newRod(folder, "Trunk", 2.5, base, height, Color3.fromRGB(128, 84, 50), false)
			local green = Color3.fromRGB(58, 128, 62):Lerp(Color3.fromRGB(120, 176, 70), random:NextNumber())
			local middle = CFrame.new(base + Vector3.new(0, height + across * 0.3, 0))
			newPart(folder, "Leaves", Vector3.one * across, middle, green, false).Shape = Enum.PartType.Ball
		end
	end
end

-- wider: added to the width everywhere
-- Returns the folder, the spots from start to end, and which spot the finish line is at
function RollTrack.build(settings: any, wider: number): (Folder, { Spot }, number)
	local folder = Instance.new("Folder")
	folder.Name = "RollTrack"

	local spots: { Spot } = {}
	local position, heading, slope = START, 0, 0 -- studs, degrees to the right, degrees down
	local safe = 1
	local laid = 0 -- studs so far

	local function facing(): CFrame
		return CFrame.new(position) * CFrame.Angles(0, math.rad(-heading), 0) * CFrame.Angles(math.rad(-slope), 0, 0)
	end

	-- Lays one flat piece and moves to its far end. extra: how much longer it is at each end, to fill a bend's outside
	local function lay(section: any, length: number, extra: number)
		local frame, width = facing(), section.width + wider
		local open = section.rails ~= "both"
		local long = length + extra * 2
		local middle = frame * CFrame.new(0, 0, -length / 2)
		local color = if open then OPEN_FLOOR else FLOOR
		newPart(folder, "Floor", Vector3.new(width, THICK, long), middle * CFrame.new(0, -THICK / 2, 0), color, true)
		for _, side in { -1, 1 } do
			if section.rails == "both" or (section.rails == "outside" and side == -math.sign(section.turn)) then
				local rail = middle * CFrame.new(side * (width + RAIL_THICK) / 2, (RAIL_HIGH - THICK) / 2, 0)
				newPart(folder, "Rail", Vector3.new(RAIL_THICK, RAIL_HIGH + THICK, long), rail, RAIL, true)
			else
				local edge = middle * CFrame.new(side * (width / 2 - 0.35), 0, 0)
				newPart(folder, "Edge", Vector3.new(0.7, 0.06, long), edge, WHITE, false)
			end
		end
		for along = 0, length - 0.01, SAMPLE_GAP do
			table.insert(spots, {
				frame = frame * CFrame.new(0, 0, -along),
				along = laid + along,
				width = width,
				open = open,
				safe = safe,
			})
		end
		laid += length
		position = frame * Vector3.new(0, 0, -length)
	end

	for _, section in settings.track do
		if section.safe then
			safe = #spots + 1
		end
		if section.turn then
			assert(slope == 0, "Bends have to come after a flat straight")
			local pieces = math.ceil(math.abs(section.turn) / BEND_STEP)
			local step = section.turn / pieces
			local half = math.rad(math.abs(step)) / 2
			for _ = 1, pieces do
				heading += step / 2
				lay(section, 2 * section.radius * math.sin(half), ((section.width + wider) / 2 + RAIL_THICK) * math.tan(half))
				heading += step / 2
			end
		else
			local from, to = slope, section.down or 0
			local pieces = math.ceil(math.abs(to - from) / SLOPE_STEP)
			for piece = 1, pieces do
				slope = from + (to - from) * piece / pieces
				lay(section, SLOPE_PIECE, 0)
			end
			local frame = facing()
			lay(section, section.ahead - pieces * SLOPE_PIECE, 0)
			for _, post in section.posts or {} do
				local base = frame * Vector3.new(post[2] * (section.width + wider) / 2, 0, -post[1] * section.ahead)
				newRod(folder, "Post", 2.2, base, 5, POST, true)
				newRod(folder, "PostStripe", 2.3, base + Vector3.new(0, 2.6, 0), 1, WHITE, false)
			end
		end
	end
	for index = 1, #spots, math.round(BAND_GAP / SAMPLE_GAP) do
		local spot = spots[index]
		local color = if spot.open then OPEN_BAND else BAND
		newPart(folder, "Band", Vector3.new(spot.width - 1.4, 0.04, 2), spot.frame, color, false)
	end
	-- A wall to stop at
	newPart(folder, "Stop", Vector3.new(spots[#spots].width + 2, 5, 1), facing() * CFrame.new(0, 1.5, -0.5), RAIL, true)

	local finish = #spots - math.round(settings.finishBefore / SAMPLE_GAP)
	local line = spots[finish]
	newPart(folder, "FinishLine", Vector3.new(line.width, 0.1, 3), line.frame, FINISH, false)
	for _, side in { -1, 1 } do
		newRod(folder, "FinishPole", 1, line.frame * Vector3.new(side * (line.width / 2 + 1.5), -1, 0), 12, WHITE, false)
	end
	newPart(folder, "FinishBanner", Vector3.new(line.width + 4, 3, 0.6), line.frame * CFrame.new(0, 10, 0), FINISH, false)

	buildScenery(folder, spots)
	return folder, spots, finish
end

return RollTrack
