--!strict
-- Builds the dungeon from DungeonMap: stone floors with real holes in them, walls, stairs, torches, the gate, and the cave round it.
-- Each floor has its own folder, so the one overhead can be faded away while the marble is under it.
-- What's seen isn't solid. The marble rolls on big seamless pieces, or it would catch on the joints between the stones.

local Lighting = game:GetService("Lighting") :: any
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local DungeonMap = require(script.Parent:WaitForChild("DungeonMap")) :: any

local rgb = Color3.fromRGB
local CELL, RISE, HOLE = DungeonMap.CELL, DungeonMap.RISE, DungeonMap.HOLE
local COLUMNS, ROWS = DungeonMap.COLUMNS, DungeonMap.ROWS
local WIDE, LONG = COLUMNS * CELL, ROWS * CELL
local WALL_HIGH, WALL_THICK = 3, 1.2
local SLAB = 1 -- a floor's thickness
local FADE_SECONDS = 0.35
local SLUMP = 50 -- degrees
local TORCH_GAP = 15 -- studs between torches

-- Each floor's stone. The deepest is cold and blue, and it warms up on the way out.
local STONES = {
	{ floor = rgb(98, 100, 128), wall = rgb(74, 72, 104), cap = rgb(128, 126, 166) },
	{ floor = rgb(104, 92, 94), wall = rgb(98, 72, 72), cap = rgb(176, 142, 116) },
}
local MORTAR = rgb(30, 26, 40)
local ROCK = rgb(46, 40, 60)
local LAVA = rgb(255, 92, 20)
local BLUE = rgb(60, 200, 255)
local GOLD = rgb(255, 196, 60)
local FLAME = rgb(255, 160, 60)
local DAYLIGHT = rgb(255, 244, 205)

local LIGHT = {
	ClockTime = 13.5,
	Brightness = 0.25,
	Ambient = rgb(70, 66, 112),
	OutdoorAmbient = rgb(80, 74, 122),
	EnvironmentDiffuseScale = 0,
	EnvironmentSpecularScale = 0,
	ExposureCompensation = 0,
} :: { [string]: any }

local DungeonPlace = {}

local function dimWorld(): () -> ()
	local before: { [string]: any } = {}
	for name, value in LIGHT do
		before[name] = Lighting[name]
		Lighting[name] = value
	end
	local off: { any } = {}
	for _, effect in Lighting:GetChildren() do
		if (effect:IsA("DepthOfFieldEffect") or effect:IsA("SunRaysEffect")) and effect.Enabled then
			effect.Enabled = false
			table.insert(off, effect)
		end
	end
	return function()
		for name, value in before do
			Lighting[name] = value
		end
		for _, effect in off do
			effect.Enabled = true
		end
	end
end

-- Returns { start, holes, stairs, keySpot, exitSpot, showUpper, showKey, openGate, shutGate, update, close }
function DungeonPlace.open(): any
	local random = Random.new(7)
	local putLightBack = dimWorld()
	local root = Instance.new("Folder")
	root.Name = "Dungeon"
	local assets = (ReplicatedStorage :: any).Assets:FindFirstChild("Dungeon")

	local function newPart(parent: Instance, name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		part.CastShadow = false
		part.Size = size
		part.CFrame = frame
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.Parent = parent
		return part
	end
	local function newSolid(name: string, size: Vector3, frame: CFrame)
		local part = newPart(root, name, size, frame, MORTAR)
		part.Transparency = 1
		part.CanCollide = true
	end
	local function newGlow(parent: Instance, color: Color3, brightness: number, range: number)
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range = color, brightness, range
		light.Parent = parent
	end
	-- A model from Assets.Dungeon, standing on a spot. wide: how wide to make it
	local function newModel(parent: Instance, name: string, stand: Vector3, turn: number, wide: number): Model?
		local found = assets and assets:FindFirstChild(name)
		if not found then
			return nil
		end
		local model = found:Clone() :: Model
		local _, size = model:GetBoundingBox()
		model:ScaleTo(model:GetScale() * wide / math.max(size.X, size.Z))
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
			end
		end
		local middle, scaled = model:GetBoundingBox()
		local offset = middle:ToObjectSpace(model:GetPivot())
		model:PivotTo(CFrame.new(stand + Vector3.new(0, scaled.Y / 2, 0)) * CFrame.Angles(0, math.rad(turn), 0) * offset)
		model.Parent = parent
		return model
	end

	local function shade(color: Color3, most: number): Color3
		return color:Lerp(if random:NextNumber() < 0.5 then Color3.new() else Color3.new(1, 1, 1), random:NextNumber() * most)
	end

	local result: any = { holes = {}, stairs = {} }

	---------------------------------------------------------------- One floor

	-- A rectangle of floor, as a dark slab with lighter stones on it
	local function pave(parent: Instance, color: Color3, top: number, x1: number, z1: number, x2: number, z2: number)
		local wide, long = x2 - x1, z2 - z1
		if wide < 0.05 or long < 0.05 then
			return
		end
		newPart(parent, "Slab", Vector3.new(wide, SLAB - 0.2, long), CFrame.new((x1 + x2) / 2, top - 0.2 - (SLAB - 0.2) / 2, (z1 + z2) / 2), MORTAR)
		local across, down = math.max(1, math.round(wide / 3.5)), math.max(1, math.round(long / 3.5))
		for i = 1, across do
			for j = 1, down do
				local size = Vector3.new(wide / across - 0.14, 0.3, long / down - 0.14)
				local spot = Vector3.new(x1 + (i - 0.5) * wide / across, top - 0.16, z1 + (j - 0.5) * long / down)
				newPart(parent, "Stone", size, CFrame.new(spot), shade(color, 0.13), Enum.Material.Slate)
			end
		end
	end

	local function newHole(floor: any, folder: Instance, cell: any, spot: Vector3, color: Color3)
		local middle = DungeonMap.spot(cell.column, cell.row)
		local half, edge, top = CELL / 2, HOLE / 2, floor.height
		-- The floor round it, in four pieces
		pave(folder, color, top, middle.X - half, middle.Z - half, spot.X - edge, middle.Z + half)
		pave(folder, color, top, spot.X + edge, middle.Z - half, middle.X + half, middle.Z + half)
		pave(folder, color, top, spot.X - edge, middle.Z - half, spot.X + edge, spot.Z - edge)
		pave(folder, color, top, spot.X - edge, spot.Z + edge, spot.X + edge, middle.Z + half)
		local goal = cell.mark == "@"
		local deep = floor.number == 1
		local rim = if goal then BLUE elseif deep then LAVA else rgb(58, 30, 32)
		for _, side in { -1, 1 } do
			local material = if goal or deep then Enum.Material.Neon else Enum.Material.Slate
			local size = HOLE + 0.5
			newPart(folder, "Rim", Vector3.new(0.25, 0.3, size), CFrame.new(spot + Vector3.new(side * size / 2, top - 0.08, 0)), rim, material)
			newPart(folder, "Rim", Vector3.new(size, 0.3, 0.25), CFrame.new(spot + Vector3.new(0, top - 0.08, side * size / 2)), rim, material)
		end
		if deep then
			-- A shaft with lava at the bottom
			for _, side in { -1, 1 } do
				newPart(folder, "Shaft", Vector3.new(0.3, 5, HOLE), CFrame.new(spot + Vector3.new(side * edge, -3.2, 0)), ROCK, Enum.Material.Basalt)
				newPart(folder, "Shaft", Vector3.new(HOLE, 5, 0.3), CFrame.new(spot + Vector3.new(0, -3.2, side * edge)), ROCK, Enum.Material.Basalt)
			end
			local lava = newPart(folder, "Lava", Vector3.new(HOLE, 0.4, HOLE), CFrame.new(spot - Vector3.new(0, 1.5, 0)), LAVA, Enum.Material.Neon)
			newGlow(lava, LAVA, 1.5, 7)
		elseif goal then
			local beam = newPart(folder, "Beam", Vector3.new(7, HOLE * 0.8, HOLE * 0.8), CFrame.new(spot + Vector3.new(0, top + 2, 0)) * CFrame.Angles(0, 0, math.pi / 2), BLUE, Enum.Material.Neon)
			beam.Shape = Enum.PartType.Cylinder
			beam.Transparency = 0.86
			newGlow(beam, BLUE, 2.5, 14)
		else
			-- Dark, but the floor below still shows
			for _, side in { -1, 1 } do
				newPart(folder, "Shaft", Vector3.new(0.2, SLAB + 0.4, HOLE), CFrame.new(spot + Vector3.new(side * edge, top - 0.8, 0)), MORTAR)
				newPart(folder, "Shaft", Vector3.new(HOLE, SLAB + 0.4, 0.2), CFrame.new(spot + Vector3.new(0, top - 0.8, side * edge)), MORTAR)
			end
			newPart(folder, "Shade", Vector3.new(HOLE, 0.1, HOLE), CFrame.new(spot + Vector3.new(0, top - 1.2, 0)), Color3.new()).Transparency = 0.3
		end
		table.insert(result.holes, { spot = spot, floor = floor.number, goal = goal })
	end

	-- Calls build(from, to, kind) for each unbroken stretch of wall along one line of the drawing
	local function eachRun(count: number, kindAt: (number) -> string, build: (number, number) -> ())
		local from: number? = nil
		for index = 1, count + 1 do
			local solid = index <= count and kindAt(index) == "wall"
			if solid and not from then
				from = index
			elseif not solid and from then
				build(from, index - 1)
				from = nil
			end
		end
	end

	local function newWall(folder: Instance, stone: any, middle: Vector3, size: Vector3)
		newPart(folder, "Wall", size, CFrame.new(middle), stone.wall, Enum.Material.Brick)
		local cap = Vector3.new(size.X + 0.3, 0.45, size.Z + 0.3)
		newPart(folder, "WallTop", cap, CFrame.new(middle + Vector3.new(0, size.Y / 2 + 0.2, 0)), shade(stone.cap, 0.06), Enum.Material.Slate)
		newSolid("WallSolid", size + Vector3.new(0, 1.5, 0), CFrame.new(middle + Vector3.new(0, 0.75, 0)))
	end

	local function newTorch(folder: Instance, spot: Vector3)
		local bowl = newPart(folder, "Bowl", Vector3.new(0.7, 1.9, 1.9), CFrame.new(spot + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, 0, math.pi / 2), rgb(50, 44, 56), Enum.Material.Metal)
		bowl.Shape = Enum.PartType.Cylinder
		local flame = newPart(folder, "Flame", Vector3.one * 1.15, CFrame.new(spot + Vector3.new(0, 0.9, 0)), FLAME, Enum.Material.Neon)
		flame.Shape = Enum.PartType.Ball
		newGlow(flame, FLAME, if folder.Name == "Floor1" then 1.2 else 0.9, 15)
		local fire = Instance.new("ParticleEmitter")
		fire.Texture = "rbxasset://textures/particles/fire_main.dds"
		fire.Color = ColorSequence.new(rgb(255, 210, 90), rgb(255, 80, 20))
		fire.LightEmission = 0.9
		fire.Size = NumberSequence.new(1.9, 0.2)
		fire.Transparency = NumberSequence.new(0.25, 1)
		fire.Lifetime = NumberRange.new(0.4, 0.8)
		fire.Rate = 14
		fire.Speed = NumberRange.new(2.5, 4)
		fire.SpreadAngle = Vector2.new(14, 14)
		fire.Parent = flame
	end

	local function newStairs(folder: Instance, stone: any, top: any)
		-- top: its highest cell. They climb toward -Z
		local long = DungeonMap.STAIR_CELLS * CELL
		local head = DungeonMap.spot(top.column, top.row) - Vector3.new(0, 0, CELL / 2)
		local foot = head + Vector3.new(0, 0, long)
		local steps = 14
		for index = 1, steps do
			local high = RISE * (index - 0.5) / steps - 0.12
			local spot = foot - Vector3.new(0, 0, (index - 0.5) * long / steps)
			local step = newPart(folder, "Step", Vector3.new(CELL - WALL_THICK, high, long / steps), CFrame.new(spot + Vector3.new(0, high / 2, 0)), stone.cap:Lerp(STONES[2].cap, index / steps), Enum.Material.Slate)
			step.Color = if index % 2 == 0 then step.Color else step.Color:Lerp(Color3.new(), 0.22)
		end
		for index = 1, DungeonMap.STAIR_CELLS do -- walls up the sides, higher as it climbs
			local high = math.min(RISE - SLAB, RISE * (index - 0.5) / DungeonMap.STAIR_CELLS + 2.6)
			for _, side in { -1, 1 } do
				local spot = foot + Vector3.new(side * CELL / 2, high / 2, -(index - 0.5) * CELL)
				newPart(folder, "StairWall", Vector3.new(WALL_THICK, high, CELL), CFrame.new(spot), stone.wall, Enum.Material.Brick)
			end
		end
		for _, side in { -1, 1 } do
			newSolid("StairSide", Vector3.new(WALL_THICK, RISE + WALL_HIGH, long), CFrame.new((foot + head) / 2 + Vector3.new(side * CELL / 2, (RISE + WALL_HIGH) / 2, 0)))
		end
		local slope = math.sqrt(long ^ 2 + RISE ^ 2)
		local middle = (foot + head) / 2 + Vector3.new(0, RISE / 2, 0)
		newSolid("Ramp", Vector3.new(CELL, 1, slope), CFrame.lookAt(middle, head + Vector3.new(0, RISE, 0)) * CFrame.new(0, -0.5, 0))
		table.insert(result.stairs, { x = head.X, from = foot.Z, to = head.Z })
	end

	local folders: { Folder } = {}
	local function buildFloor(floor: any)
		local folder = Instance.new("Folder")
		folder.Name = `Floor{floor.number}`
		folders[floor.number] = folder
		local stone, top = STONES[floor.number], floor.height
		local deadEnds: { any } = {}
		for _, cell in floor.cells do
			local middle = DungeonMap.spot(cell.column, cell.row)
			local hole = DungeonMap.holeSpot(cell.column, cell.row, cell.mark)
			if hole then
				newHole(floor, folder, cell, hole, stone.floor)
			elseif cell.mark ~= "^" then
				pave(folder, stone.floor, top, middle.X - CELL / 2, middle.Z - CELL / 2, middle.X + CELL / 2, middle.Z + CELL / 2)
			elseif floor.number == 1 and floor.at(cell.column, cell.row - 1) ~= "^" then
				newStairs(folder, stone, cell)
			end
			if cell.mark == "S" then
				result.start = middle
			elseif cell.mark == "K" then
				result.keySpot = middle
			elseif cell.mark == "X" then
				result.exitSpot = middle + Vector3.new(0, top, 0)
			elseif cell.mark == " " then
				local shut = 0
				shut += if floor.wallAcross(cell.column, cell.row) == "wall" then 1 else 0
				shut += if floor.wallAcross(cell.column, cell.row + 1) == "wall" then 1 else 0
				shut += if floor.wallDown(cell.column, cell.row) == "wall" then 1 else 0
				shut += if floor.wallDown(cell.column + 1, cell.row) == "wall" then 1 else 0
				local above = DungeonMap.floors[floor.number + 1]
				local overhead = if above then above.at(cell.column, cell.row) else " "
				if shut == 3 and overhead == " " then
					table.insert(deadEnds, middle + Vector3.new(0, top, 0))
				end
			end
		end

		-- Walls, in stretches as long as they'll go
		local high = top + WALL_HIGH / 2
		for line = 1, ROWS + 1 do
			eachRun(COLUMNS, function(column)
				return floor.wallAcross(column, line)
			end, function(from, to)
				local middle = (DungeonMap.spot(from, line) + DungeonMap.spot(to, line)) / 2 + Vector3.new(0, high, -CELL / 2)
				newWall(folder, stone, middle, Vector3.new((to - from + 1) * CELL + WALL_THICK, WALL_HIGH, WALL_THICK))
			end)
		end
		for line = 1, COLUMNS + 1 do
			eachRun(ROWS, function(row)
				return floor.wallDown(line, row)
			end, function(from, to)
				local middle = (DungeonMap.spot(line, from) + DungeonMap.spot(line, to)) / 2 + Vector3.new(-CELL / 2, high - 0.02, 0)
				newWall(folder, stone, middle, Vector3.new(WALL_THICK, WALL_HIGH, (to - from + 1) * CELL + WALL_THICK))
			end)
		end

		-- A pillar wherever a wall ends or turns, and torches on some of them
		local torches: { Vector3 } = {}
		for row = 1, ROWS + 1 do
			for column = 1, COLUMNS + 1 do
				local left = column > 1 and floor.wallAcross(column - 1, row) ~= "open"
				local right = column <= COLUMNS and floor.wallAcross(column, row) ~= "open"
				local up = row > 1 and floor.wallDown(column, row - 1) ~= "open"
				local down = row <= ROWS and floor.wallDown(column, row) ~= "open"
				if (left ~= right) or (up ~= down) then
					local foot = DungeonMap.spot(column, row) + Vector3.new(-CELL / 2, top, -CELL / 2)
					newPart(folder, "Pillar", Vector3.new(1.8, WALL_HIGH + 0.7, 1.8), CFrame.new(foot + Vector3.new(0, (WALL_HIGH + 0.7) / 2, 0)), shade(stone.cap, 0.1), Enum.Material.Slate)
					local clear = true
					for _, other in torches do
						clear = clear and (other - foot).Magnitude > TORCH_GAP
					end
					if clear then
						table.insert(torches, foot)
						newTorch(folder, foot + Vector3.new(0, WALL_HIGH + 0.7, 0))
					end
				end
			end
		end

		local kinds = { "Skeleton", "Barrel", "Chest" }
		for index, spot in deadEnds do
			local kind = kinds[(index + floor.number) % #kinds + 1]
			local prop = newModel(folder, kind, spot, random:NextInteger(-35, 35) + 180, if kind == "Barrel" then 2.6 else 3.6)
			if prop then
				if kind == "Skeleton" then -- lying back, or only the top of its head would show from above
					prop:PivotTo(prop:GetPivot() * CFrame.Angles(math.rad(SLUMP), 0, 0))
				end
				newSolid("PropSolid", Vector3.new(3, 4, 3), CFrame.new(spot + Vector3.new(0, 2, 0)))
			end
		end

		-- What the marble rolls on: whole rows at a time, with gaps for the stairs coming up
		local strips: { any } = {}
		for row = 1, ROWS do
			local from = 1
			for column = 1, COLUMNS + 1 do
				local gap = column > COLUMNS or (floor.number > 1 and floor.at(column, row) == "^")
				if gap then
					if column > from then
						local last = nil
						for _, strip in strips do
							if strip.from == from and strip.to == column - 1 and strip.last == row - 1 then
								last = strip
							end
						end
						if last then
							last.last = row
						else
							table.insert(strips, { from = from, to = column - 1, first = row, last = row })
						end
					end
					from = column + 1
				end
			end
		end
		for _, strip in strips do
			local middle = (DungeonMap.spot(strip.from, strip.first) + DungeonMap.spot(strip.to, strip.last)) / 2
			local size = Vector3.new((strip.to - strip.from + 1) * CELL, SLAB, (strip.last - strip.first + 1) * CELL)
			newSolid("FloorSolid", size, CFrame.new(middle + Vector3.new(0, top - SLAB / 2, 0)))
		end
		folder.Parent = root
	end
	for _, floor in DungeonMap.floors do
		buildFloor(floor)
	end

	---------------------------------------------------------------- The gate, the key and the way out

	local gate: { BasePart } = {}
	local deep = DungeonMap.floors[1]
	for _, cell in deep.cells do
		if deep.wallAcross(cell.column, cell.row) == "gate" then
			local foot = DungeonMap.spot(cell.column, cell.row) - Vector3.new(0, 0, CELL / 2)
			local iron = rgb(64, 62, 78)
			for index = -2, 2 do
				table.insert(gate, newPart(root, "Bar", Vector3.new(0.5, 4.4, 0.5), CFrame.new(foot + Vector3.new(index * 1.15, 2.2, 0)), iron, Enum.Material.Metal))
			end
			for _, high in { 1.1, 3.6 } do
				table.insert(gate, newPart(root, "Bar", Vector3.new(CELL - 1, 0.5, 0.6), CFrame.new(foot + Vector3.new(0, high, 0)), iron, Enum.Material.Metal))
			end
			table.insert(gate, newPart(root, "Lock", Vector3.new(1.9, 1.7, 1), CFrame.new(foot + Vector3.new(0, 3.7, 0.3)), GOLD, Enum.Material.Metal))
			table.insert(gate, newPart(root, "Keyhole", Vector3.new(0.4, 0.8, 1.1), CFrame.new(foot + Vector3.new(0, 3.7, 0.3)), MORTAR))
			local stop = newPart(root, "GateSolid", Vector3.new(CELL, 6, 1), CFrame.new(foot + Vector3.new(0, 3, 0)), iron)
			stop.Transparency, stop.CanCollide = 1, true
			table.insert(gate, stop)
		end
	end
	local shutAt: { [BasePart]: CFrame } = {}
	for _, part in gate do
		shutAt[part] = part.CFrame
	end
	local sinking: { Tween } = {}
	function result.openGate()
		for part, home in shutAt do
			if part.Name == "GateSolid" then
				part.CanCollide = false
			else
				local tween = TweenService:Create(part, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = home - Vector3.new(0, 5.2, 0) })
				table.insert(sinking, tween)
				tween:Play()
			end
		end
	end
	function result.shutGate()
		for _, tween in sinking do
			tween:Cancel()
		end
		table.clear(sinking)
		for part, home in shutAt do
			part.CFrame = home
			part.CanCollide = part.Name == "GateSolid"
		end
	end

	local keyHolder = Instance.new("Folder")
	keyHolder.Name = "KeyHolder"
	keyHolder.Parent = root
	local key = newModel(keyHolder, "Key", result.keySpot, 0, 3)
	local keyGlow = newPart(keyHolder, "KeyGlow", Vector3.one, CFrame.new(result.keySpot + Vector3.new(0, 2.4, 0)), GOLD)
	keyGlow.Transparency = 1
	newGlow(keyGlow, GOLD, 3, 12)
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Color = ColorSequence.new(GOLD)
	sparkle.LightEmission = 0.8
	sparkle.Size = NumberSequence.new(0.5, 0)
	sparkle.Lifetime = NumberRange.new(0.6, 1.1)
	sparkle.Rate = 8
	sparkle.Speed = NumberRange.new(1, 3)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Parent = keyGlow
	function result.showKey(shown: boolean)
		keyHolder.Parent = if shown then root else nil
	end

	local upper = folders[#folders]
	local exit = result.exitSpot
	local door = exit - Vector3.new(0, 0, CELL / 2 - 0.5)
	newModel(upper, "Archway", door - Vector3.new(0, 0, 1), 180, CELL + 1.5)
	newPart(upper, "Daylight", Vector3.new(4.4, 5, 0.4), CFrame.new(door + Vector3.new(0, 2.5, -0.6)), DAYLIGHT, Enum.Material.Neon)
	local beam = newPart(upper, "Sunbeam", Vector3.new(4, 0.1, CELL * 1.6), CFrame.new(exit + Vector3.new(0, 0.1, 1)), DAYLIGHT, Enum.Material.Neon)
	beam.Transparency = 0.75
	newGlow(newPart(upper, "Sun", Vector3.one, CFrame.new(exit + Vector3.new(0, 4, 0)), DAYLIGHT), DAYLIGHT, 1.3, 18);
	(upper:FindFirstChild("Sun") :: Part).Transparency = 1

	---------------------------------------------------------------- The cave

	local cave = Instance.new("Folder")
	cave.Name = "Cave"
	newPart(cave, "Ground", Vector3.new(260, 1, 260), CFrame.new(0, -7, 0), rgb(22, 18, 32), Enum.Material.Basalt)
	for _, side in { -1, 1 } do
		for index = 0, 10 do
			local z = -LONG / 2 - 6 + index * (LONG + 12) / 10
			local high = random:NextNumber(13, 22)
			local wide = random:NextNumber(9, 13)
			newPart(cave, "Rock", Vector3.new(wide, high + 8, 11), CFrame.new(side * (WIDE / 2 + 1.5 + wide / 2), high / 2 - 8, z) * CFrame.Angles(0, random:NextNumber(-0.25, 0.25), side * 0.1), shade(ROCK, 0.14), Enum.Material.Basalt)
		end
	end
	for index = 0, 6 do
		local x = -WIDE / 2 + index * WIDE / 6
		local high = random:NextNumber(17, 24)
		newPart(cave, "Rock", Vector3.new(10, high + 8, 10), CFrame.new(x, high / 2 - 6, -LONG / 2 - 7) * CFrame.Angles(0.08, random:NextNumber(-0.3, 0.3), 0), shade(ROCK, 0.14), Enum.Material.Basalt)
		newPart(cave, "Rock", Vector3.new(10, 8, 10), CFrame.new(x, -3 + random:NextNumber(-1, 2), LONG / 2 + 6.5) * CFrame.Angles(0, random:NextNumber(-0.3, 0.3), 0), shade(ROCK, 0.14), Enum.Material.Basalt)
	end
	for _, spot in { Vector3.new(-31, 4, -24), Vector3.new(31, 5, -8), Vector3.new(-31, 3, 12), Vector3.new(31, 2, 28), Vector3.new(-12, 0, 44), Vector3.new(14, 0, 45) } do
		newModel(cave, "Stalagmites", spot, random:NextInteger(0, 359), 11)
	end
	cave.Parent = root

	---------------------------------------------------------------- Fading the floor overhead

	local faders: { { part: BasePart, clear: number } } = {}
	local switches: { any } = {}
	for _, thing in upper:GetDescendants() do
		if thing:IsA("BasePart") and thing.Transparency < 1 then
			table.insert(faders, { part = thing, clear = thing.Transparency })
		elseif thing:IsA("ParticleEmitter") or thing:IsA("Light") then
			table.insert(switches, thing)
		end
	end
	local seen, wanted = 1, 1 -- how much of it shows, and how much should
	local function drawUpper()
		for _, fader in faders do
			fader.part.Transparency = 1 - (1 - fader.clear) * seen
		end
		for _, thing in switches do
			thing.Enabled = seen > 0.5
		end
	end
	function result.showUpper(shown: boolean, atOnce: boolean?)
		wanted = if shown then 1 else 0
		if atOnce and seen ~= wanted then
			seen = wanted
			drawUpper()
		end
	end

	function result.update(deltaTime: number)
		if seen ~= wanted then
			local change = deltaTime / FADE_SECONDS
			seen = if wanted > seen then math.min(wanted, seen + change) else math.max(wanted, seen - change)
			drawUpper()
		end
		if key and keyHolder.Parent then
			-- Leaning back, so that it's seen from above
			local hover = keyGlow.Position + Vector3.new(0, 0.3 * math.sin(os.clock() * 3), 0)
			key:PivotTo(CFrame.new(hover) * CFrame.Angles(math.rad(-50), 0, 0) * CFrame.Angles(0, 0, 0.5 * math.sin(os.clock() * 2)))
		end
	end

	function result.close()
		root:Destroy()
		putLightBack()
	end

	root.Parent = workspace
	return result
end

return DungeonPlace
