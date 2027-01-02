--!strict
-- Builds a track from the sections in one of the Worlds, and remembers where its middle line runs.
-- Slopes only change across a straight seam and plain bends are flat, so neighboring slabs always meet without a step.
-- A bend with a `bank` leans in and can go downhill. It's made of triangles instead, which can
-- only be looked at: see BankedBend, and BankFloor for what marbles roll on there.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BankedBend = require(script.Parent:WaitForChild("BankedBend")) :: any
local RollSettings = require(script.Parent:WaitForChild("RollSettings")) :: any

local THICK = 2
local RAIL_HIGH, RAIL_THICK = 1.5, 1
local BARRIER_HIGH = 3 -- as high as the ball, so that it can't hop over
local OUTSIDE_HIGH = 3 -- the rail on the outside of a banked bend, which fast balls lean on
local BEND_STEP = 5 -- degrees
local SLOPE_STEP = 2.5 -- degrees
local SLOPE_PIECE = 3 -- studs
local SAMPLE_GAP = 3
local CHECKS = 8 -- squares across the finish line
local START = Vector3.new(0, 120, 0)
local GRIP = PhysicalProperties.new(Enum.Material.SmoothPlastic) -- every surface feels the same, whatever it looks like

-- One spot on the middle line. frame: on the surface, with -Z pointing along the track. along: studs from the start
-- safe: the spot to come back to. bank: only in a bend that leans, how high its rails are, { left, right }
export type Spot = { frame: CFrame, along: number, width: number, open: boolean, safe: number, bank: any? }

local RollTrack = {}

-- look: { a color, a material }
local function newPart(parent: Instance, name: string, size: Vector3, frame: CFrame, look: any, solid: boolean): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = solid
	part.CanQuery = false
	part.CanTouch = false
	part.Size = size
	part.CFrame = frame
	part.Color = look[1]
	part.Material = look[2] or Enum.Material.SmoothPlastic
	part.CustomPhysicalProperties = GRIP
	part.Parent = parent
	return part
end

-- A rod lying along a frame's -Z
local function newLog(parent: Instance, across: number, long: number, frame: CFrame, look: any)
	local log = newPart(parent, "Log", Vector3.new(long, across, across), frame * CFrame.Angles(0, math.pi / 2, 0), look, false)
	log.Shape = Enum.PartType.Cylinder
end

-- Stands something to dodge on the track. Returns what's seen of it and the solid part inside
function RollTrack.newObstacle(folder: Instance, base: CFrame, kind: string): (MeshPart, Part)
	local shape = RollSettings.obstacles[kind]
	local model = (ReplicatedStorage :: any).Assets.Roll[kind]:Clone() :: MeshPart
	local size = model.Size * (shape.scale or 1)
	model.Size = size
	model.CFrame = base * CFrame.new(0, size.Y / 2 - 0.1, 0) * CFrame.Angles(0, math.rad(shape.turn or 0), 0)
	model.CanCollide, model.CanQuery, model.CanTouch = false, false, false
	model.Parent = folder
	local tall = math.max(size.Y, 4)
	local solid = { Color3.new(1, 1, 1) }
	local post
	if shape.box then
		post = newPart(folder, "Post", Vector3.new(shape.box.X, tall, shape.box.Y), base * CFrame.new(0, tall / 2, 0), solid, true)
	else
		local upright = base * CFrame.new(0, tall / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		post = newPart(folder, "Post", Vector3.new(tall, shape.across, shape.across), upright, solid, true)
		post.Shape = Enum.PartType.Cylinder
	end
	post.Transparency = 1
	post:SetAttribute("Sound", shape.sound)
	return model, post
end

local function newFinish(folder: Folder, line: Spot, look: any)
	local square = line.width / CHECKS
	for row = 0, 1 do
		for across = 0, CHECKS - 1 do
			local color = if (row + across) % 2 == 0 then Color3.new(1, 1, 1) else Color3.fromRGB(25, 25, 30)
			local frame = line.frame * CFrame.new((across + 0.5) * square - line.width / 2, 0, (row - 0.5) * square)
			newPart(folder, "Check", Vector3.new(square, 0.12, square), frame, { color }, false)
		end
	end
	for _, side in { -1, 1 } do
		local pole = CFrame.new(line.frame * Vector3.new(side * (line.width / 2 + 1.8), 9, 0)) * CFrame.Angles(math.pi / 2, 0, 0)
		newLog(folder, 1.2, 24, pole, look.pole)
	end
	local banner = newPart(folder, "Banner", Vector3.new(line.width + 5, 3.4, 0.5), line.frame * CFrame.new(0, 19, 0), look.banner, false)
	for _, face in { Enum.NormalId.Back, Enum.NormalId.Front } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 30
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.FredokaOne
		text.Text = "FINISH"
		text.TextColor3 = Color3.new(1, 1, 1)
		text.TextScaled = true
		text.Parent = gui
		gui.Parent = banner
	end
end

-- How many spots apart the lines across the track are
function RollTrack.lineEvery(world: any): number
	return math.max(1, math.round(world.look.lineGap / SAMPLE_GAP))
end

-- world: one of the Worlds. Its `raise` starts a track that goes far down higher up, because Roblox takes away what falls
-- below -500. wider: added to the width everywhere
-- Returns the folder, the spots from start to end, which spot the finish line is at, and where each section is:
-- { from, long }, in studs
function RollTrack.build(world: any, wider: number): (Folder, { Spot }, number, { any })
	local look = world.look
	local folder = Instance.new("Folder")
	folder.Name = "RollTrack"

	local spots: { Spot } = {}
	local position, heading, slope = START + Vector3.new(0, world.raise or 0, 0), 0, 0 -- studs, degrees to the right, degrees down
	local safe = 1
	local laid = 0 -- studs so far

	local function facing(): CFrame
		return CFrame.new(position) * CFrame.Angles(0, math.rad(-heading), 0) * CFrame.Angles(math.rad(-slope), 0, 0)
	end

	-- high: only for the rails of a bend that leans, which aren't solid
	local function newRail(frame: CFrame, long: number, high: number?)
		if high then
			local tall = high + THICK
			newPart(folder, "Rail", Vector3.new(RAIL_THICK, tall, long), frame * CFrame.new(0, (high - RAIL_HIGH) / 2, 0), look.rail, false)
			local cap = frame * CFrame.new(0, high - RAIL_HIGH + (RAIL_HIGH + THICK) / 2, 0)
			newPart(folder, "RailTop", Vector3.new(RAIL_THICK + 0.5, 0.3, long), cap, look.railTop, false)
			return
		end
		local box = newPart(folder, "Rail", Vector3.new(RAIL_THICK, RAIL_HIGH + THICK, long), frame, look.rail, true)
		if look.logs then
			box.Transparency = 1
			local top = frame * CFrame.new(0, (THICK - RAIL_HIGH) / 2, 0) -- the track's surface
			newLog(folder, 1.9, long, top * CFrame.new(0, 0.55, 0), look.rail)
			newLog(folder, 1.5, long, top * CFrame.new(0, 1, 0), look.railTop) -- snow lying on it
		else
			local cap = frame * CFrame.new(0, (RAIL_HIGH + THICK) / 2, 0)
			newPart(folder, "RailTop", Vector3.new(RAIL_THICK + 0.5, 0.3, long), cap, look.railTop, false)
		end
	end

	-- The wall behind the start. frame: on the surface, at the track's edge
	local function newBarrier(frame: CFrame, wide: number)
		local size = Vector3.new(wide, BARRIER_HIGH + THICK, RAIL_THICK)
		local wall = frame * CFrame.new(0, 0, RAIL_THICK / 2)
		local box = newPart(folder, "Rail", size, wall * CFrame.new(0, (BARRIER_HIGH - THICK) / 2, 0), look.rail, true)
		if look.logs then
			box.Transparency = 1
			local across = wall * CFrame.Angles(0, math.pi / 2, 0)
			for _, height in { 0.5, 2 } do
				newLog(folder, 1.8, wide, across * CFrame.new(0, height, 0), look.rail)
			end
			newLog(folder, 1.5, wide, across * CFrame.new(0, 2.6, 0), look.railTop)
		else
			local cap = wall * CFrame.new(0, BARRIER_HIGH, 0)
			newPart(folder, "RailTop", Vector3.new(wide + 0.5, 0.3, RAIL_THICK + 0.5), cap, look.railTop, false)
		end
	end

	-- Lays one flat piece and moves to its far end. extra: how much longer it is at each end, to fill a bend's outside
	local function lay(section: any, length: number, extra: number)
		local frame, width = facing(), section.width + wider
		local open = section.rails ~= "both"
		local long = length + extra * 2
		local middle = frame * CFrame.new(0, 0, -length / 2)
		local floor = middle * CFrame.new(0, -THICK / 2, 0)
		newPart(folder, "Floor", Vector3.new(width, THICK, long), floor, if open then look.openFloor else look.floor, true)
		for _, side in { -1, 1 } do
			if section.rails == "both" or (section.rails == "outside" and side == -math.sign(section.turn)) then
				newRail(middle * CFrame.new(side * (width + RAIL_THICK) / 2, (RAIL_HIGH - THICK) / 2, 0), long)
			else
				local edge = middle * CFrame.new(side * (width / 2 - 0.35), 0, 0)
				newPart(folder, "Edge", Vector3.new(0.7, 0.06, long), edge, look.edge, false)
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

	-- Lays a bend that leans in, and moves to its far end
	local function layBanked(section: any)
		local width = section.width + wider
		local half = width / 2
		local open = section.rails ~= "both"
		local frames, piece, nextHeading, nextSlope = BankedBend.frames(section, position, heading, slope)
		for index = 1, #frames - 1 do
			local here, there = frames[index], frames[index + 1]
			local hereLeft, hereRight = here * Vector3.new(-half, 0, 0), here * Vector3.new(half, 0, 0)
			local thereLeft, thereRight = there * Vector3.new(-half, 0, 0), there * Vector3.new(half, 0, 0)
			for _, corners in { { hereLeft, hereRight, thereLeft }, { hereRight, thereRight, thereLeft } } do
				for _, wedge in BankedBend.wedges(corners[1], corners[2], corners[3], THICK, here.UpVector) do
					local part = Instance.new("WedgePart")
					part.Name = "Floor"
					part.Anchored = true
					part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
					part.Size, part.CFrame = wedge[1], wedge[2]
					local floor = if open then look.openFloor else look.floor
					part.Color, part.Material = floor[1], floor[2] or Enum.Material.SmoothPlastic
					part.Parent = folder
				end
			end
			local bank = {}
			for _, side in { -1, 1 } do
				local from = if side < 0 then hereLeft else hereRight
				local to = if side < 0 then thereLeft else thereRight
				local outside = side == -math.sign(section.turn)
				local along = CFrame.lookAt((from + to) / 2, to, here.UpVector:Lerp(there.UpVector, 0.5))
				local long = (to - from).Magnitude
				if section.rails == "both" or (section.rails == "outside" and outside) then
					local rail = along * CFrame.new(side * RAIL_THICK / 2, (RAIL_HIGH - THICK) / 2, 0)
					local high = if outside then OUTSIDE_HIGH else RAIL_HIGH
					newRail(rail, long + 0.1, high)
					bank[if side < 0 then "left" else "right"] = high
				else
					newPart(folder, "Edge", Vector3.new(0.7, 0.06, long), along * CFrame.new(-side * 0.35, 0, 0), look.edge, false)
				end
			end
			table.insert(spots, { frame = here, along = laid, width = width, open = open, safe = safe, bank = bank })
			laid += piece
		end
		position, heading, slope = frames[#frames].Position, nextHeading, nextSlope
	end

	newBarrier(facing(), world.sections[1].width + wider + RAIL_THICK * 2)
	local marks = {}
	for _, section in world.sections do
		local from = laid
		if section.safe then
			safe = #spots + 1
		end
		if section.bank then
			layBanked(section)
		elseif section.turn then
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
			local long = section.ahead - pieces * SLOPE_PIECE
			lay(section, long, 0)
			for _, thing in section.things or {} do
				local spot = frame * CFrame.new(thing[2] * (section.width + wider) / 2, 0, -thing[1] * long)
				RollTrack.newObstacle(folder, spot, thing[3])
			end
		end
		table.insert(marks, { from = from, long = laid - from })
	end

	-- Lines across the track, which show how fast the ball is going
	local every = RollTrack.lineEvery(world)
	for index = 1, #spots, every do
		local spot = spots[index]
		local line = if spot.open then look.openLine else look.line
		if look.lineColors then -- these come round in turn
			line = look.lineColors[((index - 1) // every) % #look.lineColors + 1]
		end
		local high = if spot.bank then 0.2 else 0.04 -- where a bend twists, a thin one would sink into it
		newPart(folder, "Line", Vector3.new(spot.width - 1.4, high, look.lineWide), spot.frame, line, false)
	end
	-- A wall to stop at
	newRail(facing() * CFrame.new(0, (RAIL_HIGH - THICK) / 2, -0.5) * CFrame.Angles(0, math.pi / 2, 0), spots[#spots].width + 2)

	local finish = #spots - math.round(RollSettings.finishBefore / SAMPLE_GAP)
	newFinish(folder, spots[finish], look)
	return folder, spots, finish, marks
end

return RollTrack
