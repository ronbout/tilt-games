--!strict
-- The lobby as a place: the inside of a giant pinball machine, built for a camera close behind a marble. Everything towers
-- over it. There's no gameplay here; LobbyTest rolls the marble about in it.
-- The marble starts at START facing -Z, toward the portals and the lit-up back of the machine.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BallLook = require(script.Parent.Parent:WaitForChild("BallLook")) :: any
local BankedBend = require(script.Parent.Parent:WaitForChild("RollTest"):WaitForChild("BankedBend")) :: any
local SkinCatalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arcade"):WaitForChild("SkinCatalog")) :: any

local rgb = Color3.fromRGB
local WHITE, GOLD, VIOLET, DEEP = Color3.new(1, 1, 1), rgb(255, 190, 50), rgb(112, 60, 230), rgb(44, 20, 120)
local PINK, CYAN, ORANGE, GREEN, RED = rgb(255, 70, 150), rgb(50, 200, 255), rgb(255, 140, 30), rgb(60, 215, 110), rgb(240, 50, 70)
local PLASTIC, NEON, METAL, MARBLE = Enum.Material.SmoothPlastic, Enum.Material.Neon, Enum.Material.Metal, Enum.Material.Marble

local HALF_WIDE, NEAR, FAR = 46, 44, -74 -- the inside of the machine
local RING_RADIUS, RING_HIGH = 11.5, 8.8 -- of a portal, and how high its middle is
local ROOM_DEEP = 30 -- behind a portal
local CHASE = 7 -- steps a second, for lights that run
local LIGHT = {
	ClockTime = 14.6,
	Brightness = 2.9,
	Ambient = rgb(120, 110, 150),
	OutdoorAmbient = rgb(150, 145, 175),
	EnvironmentDiffuseScale = 0.5,
	EnvironmentSpecularScale = 0.35,
} :: { [string]: any }

local LobbyPlace = {}
LobbyPlace.START = Vector3.new(0, 0, 24)
LobbyPlace.HALF_WIDE, LobbyPlace.NEAR, LobbyPlace.FAR = HALF_WIDE, NEAR, FAR
LobbyPlace.DOOR_HALF = 5.5 -- how far from a portal's middle a marble still fits through

-- portals: { name, title, color, x, z, turn in degrees, scene }, where scene is snow, drop or maze
function LobbyPlace.open(portals: { any }): any
	local folder = Instance.new("Folder")
	folder.Name = "LobbyPlace"
	local bulbs: { { part: BasePart, color: Color3, phase: number } } = {}
	local lamps: { { part: BasePart, color: Color3 } } = {} -- that pulse gently
	local bumpers: { [BasePart]: { litUntil: number, glow: { BasePart } } } = {}
	local caps: { { spot: Vector3, reach: number } } = {} -- what the camera has to stay out from under
	local moving: { (now: number) -> () } = {}

	local function newPart(size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?, solid: boolean?): Part
		local part = Instance.new("Part")
		part.Anchored = true
		part.Size = size
		part.CFrame = frame
		part.Color = color
		part.Material = material or PLASTIC
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		part.CanCollide, part.CanQuery, part.CanTouch = solid == true, false, false
		part.CastShadow = size.Magnitude > 4
		part.Parent = folder
		return part
	end

	-- An upright cylinder standing at a place
	local function newDrum(spot: Vector3, across: number, high: number, color: Color3, material: Enum.Material?, solid: boolean?): Part
		local frame = CFrame.new(spot + Vector3.new(0, high / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		local part = newPart(Vector3.new(high, across, across), frame, color, material, solid)
		part.Shape = Enum.PartType.Cylinder
		return part
	end

	local function newGlobe(spot: Vector3, size: Vector3, color: Color3, material: Enum.Material?): Part
		local part = newPart(size, CFrame.new(spot), color, material)
		if size.X == size.Y and size.Y == size.Z then
			part.Shape = Enum.PartType.Ball
		else
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
		return part
	end

	-- A round bar between two points
	local function newBar(a: Vector3, b: Vector3, thick: number, color: Color3, material: Enum.Material?): Part
		local frame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0)
		local part = newPart(Vector3.new((b - a).Magnitude + thick * 0.3, thick, thick), frame, color, material)
		part.Shape = Enum.PartType.Cylinder
		return part
	end

	local function newBulb(spot: Vector3, size: number, color: Color3, phase: number)
		local part = newGlobe(spot, Vector3.one * size, color, NEON)
		part.CastShadow = false
		table.insert(bulbs, { part = part, color = color, phase = phase })
	end

	local function newTriangle(a: Vector3, b: Vector3, c: Vector3, color: Color3, material: Enum.Material?)
		for _, half in BankedBend.wedges(a, b, c, 0.2, Vector3.yAxis) do
			local wedge = Instance.new("WedgePart")
			wedge.Anchored = true
			wedge.Size, wedge.CFrame = half[1], half[2]
			wedge.Color = color
			wedge.Material = material or PLASTIC
			wedge.CanCollide, wedge.CanQuery, wedge.CanTouch, wedge.CastShadow = false, false, false, false
			wedge.Parent = folder
		end
	end

	-- A drawing on the side of a part that faces +Z
	local function newFace(part: BasePart, pixels: number): SurfaceGui
		local face = Instance.new("SurfaceGui")
		face.Face = Enum.NormalId.Back
		face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		face.PixelsPerStud = pixels
		face.LightInfluence = 0
		face.Brightness = 1.15
		face.Parent = part
		return face
	end

	local function shade(object: GuiObject, top: Color3, bottom: Color3)
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(top, bottom)
		gradient.Rotation = 90
		gradient.Parent = object
	end

	local function newWord(text: string, place: UDim2, size: UDim2, top: Color3, bottom: Color3, edge: number, parent: Instance)
		local word = Instance.new("TextLabel")
		word.BackgroundTransparency = 1
		word.AnchorPoint = Vector2.new(0.5, 0.5)
		word.Position, word.Size = place, size
		word.Font = Enum.Font.LuckiestGuy
		word.Text = text
		word.TextScaled = true
		word.TextColor3 = WHITE
		shade(word, top, bottom)
		local outline = Instance.new("UIStroke")
		outline.Color = rgb(30, 10, 80)
		outline.Thickness = edge
		outline.Parent = word
		word.Parent = parent
	end

	---------------------------------------------------------------- Floor and walls

	local function buildFloor()
		local deep = NEAR - FAR
		newPart(Vector3.new(HALF_WIDE * 2, 2, deep), CFrame.new(0, -1, (NEAR + FAR) / 2), rgb(236, 226, 255), MARBLE, true).Reflectance = 0.12
		-- Rays that spread from behind the start and point at the portals
		local from = Vector3.new(0, 0.05, NEAR + 10)
		for index, color in { VIOLET, DEEP, VIOLET, DEEP, VIOLET, DEEP } do
			local middle = (index - 3.5) * 17
			local left, right = Vector3.new(middle - 3.6, 0.05, -34), Vector3.new(middle + 3.6, 0.05, -34)
			if math.abs(middle) < 46 then
				newTriangle(from, left, right, color, MARBLE)
			end
		end
		-- A ring round the start, and steps of color in front of the portals
		for index, ring in { { 15, GOLD }, { 14, DEEP }, { 11, GOLD }, { 10.4, PINK }, { 6, WHITE } } do
			newDrum(LobbyPlace.START + Vector3.new(0, index * 0.02 - 0.1, 0), ring[1], 0.16, ring[2])
		end
		-- Lights that run toward each portal
		for _, portal in portals do
			local there = Vector3.new(portal.x, 0, portal.z)
			local way = there - LobbyPlace.START
			for step = 1, 7 do
				local spot = LobbyPlace.START + way * (0.16 + step * 0.105)
				newDrum(spot + Vector3.new(0, -0.02, 0), 3, 0.12, GOLD)
				local lamp = newDrum(spot, 2.3, 0.14, portal.color, NEON)
				table.insert(bulbs, { part = lamp, color = portal.color, phase = -step })
			end
		end
	end

	local function buildWalls()
		local colors = { PINK, CYAN, ORANGE, GREEN, VIOLET }
		for _, side in { -1, 1 } do
			local x = side * (HALF_WIDE + 1)
			local middle, deep = (NEAR + FAR) / 2, NEAR - FAR
			newPart(Vector3.new(2, 15, deep), CFrame.new(x, 7.5, middle), DEEP, PLASTIC, true)
			newPart(Vector3.new(4, 1.6, deep), CFrame.new(x, 15.6, middle), GOLD, METAL)
			newPart(Vector3.new(3, 1.6, deep), CFrame.new(x - side * 0.6, 0.8, middle), GOLD, METAL)
			newBar(Vector3.new(x, 18.6, NEAR), Vector3.new(x, 18.6, FAR), 1.3, rgb(225, 230, 245), METAL).Reflectance = 0.35
			for index = 0, 9 do
				local z = NEAR - 8 - index * 11
				-- Targets to knock down, each with a light over it
				local color = colors[index % #colors + 1]
				newPart(Vector3.new(1.4, 8, 7), CFrame.new(x - side * 1.3, 6, z), color)
				newPart(Vector3.new(1.5, 3, 3), CFrame.new(x - side * 1.4, 6, z) * CFrame.Angles(math.pi / 4, 0, 0), WHITE)
				newBulb(Vector3.new(x - side * 1.6, 12.4, z), 1.7, rgb(255, 235, 150), index)
				newPart(Vector3.new(1, 3, 1), CFrame.new(x, 17.4, z), GOLD, METAL)
			end
		end
		newPart(Vector3.new(HALF_WIDE * 2 + 4, 15, 2), CFrame.new(0, 7.5, NEAR + 1), DEEP, PLASTIC, true)
		newPart(Vector3.new(HALF_WIDE * 2 + 4, 1.6, 4), CFrame.new(0, 15.6, NEAR + 1), GOLD, METAL)
	end

	---------------------------------------------------------------- Bumpers and flippers

	local function buildBumper(x: number, z: number, scale: number, color: Color3)
		local spot = Vector3.new(x, 0, z)
		local glow: { BasePart } = {}
		newDrum(spot, 13 * scale, 0.8, GOLD, METAL)
		newDrum(spot, 11.6 * scale, 1.5, WHITE)
		local body = newDrum(spot, 9 * scale, 8 * scale, WHITE, PLASTIC, true)
		for turn = 1, 10 do -- stripes round the body
			local angle = turn / 10 * 2 * math.pi
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local at = spot + out * 4.4 * scale + Vector3.new(0, 4.4 * scale, 0)
			newPart(Vector3.new(1.3 * scale, 6 * scale, 0.5), CFrame.lookAt(at, at + out), color)
		end
		local ring = newDrum(spot + Vector3.new(0, 2 * scale, 0), 12.4 * scale, 0.9, color, NEON)
		table.insert(glow, ring)
		table.insert(glow, newDrum(spot + Vector3.new(0, 7.4 * scale, 0), 11.4 * scale, 0.8, rgb(255, 240, 170), NEON))
		-- The cap: a dome with a smaller one on it
		newDrum(spot + Vector3.new(0, 8.1 * scale, 0), 16 * scale, 1.5 * scale, GOLD, METAL)
		newGlobe(spot + Vector3.new(0, 9.5 * scale, 0), Vector3.new(15, 7, 15) * scale, color).Reflectance = 0.08
		for turn = 1, 8 do -- spots on the cap
			local angle = (turn + 0.5) / 8 * 2 * math.pi
			local out = Vector3.new(math.cos(angle) * 5.6, 11.7, math.sin(angle) * 5.6) * scale
			newGlobe(spot + out, Vector3.new(2.6, 1.5, 2.6) * scale, WHITE)
		end
		newGlobe(spot + Vector3.new(0, 13.2 * scale, 0), Vector3.new(6, 3, 6) * scale, GOLD, METAL)
		local top = newGlobe(spot + Vector3.new(0, 15 * scale, 0), Vector3.one * 2.6 * scale, rgb(255, 240, 170), NEON)
		table.insert(glow, top)
		table.insert(caps, { spot = spot, reach = 8 * scale + 2 })
		bumpers[body] = { litUntil = 0, glow = glow }
		for _, part in glow do
			table.insert(lamps, { part = part, color = part.Color })
		end
	end

	local function buildFlipper(side: number)
		local pivot = CFrame.new(side * 17, 0, 17) * CFrame.Angles(0, if side > 0 then math.rad(205) else math.rad(-25), 0)
		local function blade(high: number, grow: number, top: number, color: Color3, solid: boolean)
			local length = 11
			newDrum(pivot * Vector3.new(0, top - high, 0), 6 + grow, high, color, nil, solid)
			newDrum(pivot * Vector3.new(length, top - high, 0), 3 + grow, high, color, nil, solid)
			local lean = math.atan2(1.5, length)
			for _, edge in { -1, 1 } do
				local middle = pivot * CFrame.new(length / 2, top - high / 2, edge * (1.1 + grow / 4)) * CFrame.Angles(0, edge * lean, 0)
				newPart(Vector3.new(length, high, 2.2 + grow / 2), middle, color, nil, solid)
			end
		end
		blade(2.6, 0.9, 3.3, RED, true)
		blade(4, 0, 4.1, WHITE, false)
		newDrum(pivot * Vector3.new(0, 4, 0), 3.4, 1, GOLD, METAL)
		newGlobe(pivot * Vector3.new(0, 5.1, 0), Vector3.new(2.6, 1.6, 2.6), RED)
	end

	---------------------------------------------------------------- The worlds behind the portals

	local assets = (ReplicatedStorage :: any).Assets.Roll

	-- frame: a portal's. Its +Z comes toward the player
	local function buildScene(kind: string, frame: CFrame)
		local function prop(name: string, x: number, z: number, scale: number, turn: number, lift: number?)
			local model = assets[name]:Clone() :: MeshPart
			model.Anchored = true
			model.CanCollide, model.CanQuery, model.CanTouch = false, false, false
			model.Size *= scale
			model.CFrame = frame * CFrame.new(x, model.Size.Y / 2 + (lift or 0), z) * CFrame.Angles(0, math.rad(turn), 0)
			model.Parent = folder
		end
		local sky = if kind == "snow"
			then { rgb(90, 170, 255), rgb(225, 245, 255) }
			elseif kind == "drop" then { rgb(40, 120, 255), rgb(255, 200, 150) }
			else { rgb(60, 30, 150), rgb(190, 110, 255) }
		local ground = if kind == "snow" then rgb(240, 248, 255) elseif kind == "drop" then rgb(110, 215, 120) else rgb(96, 200, 96)
		-- The sky goes round three sides, so the edge of the world can't be seen
		for _, wall in { { 0, -ROOM_DEEP, 0, 40 }, { -14.5, -ROOM_DEEP / 2, 90, ROOM_DEEP }, { 14.5, -ROOM_DEEP / 2, -90, ROOM_DEEP } } do
			local part = newPart(Vector3.new(wall[4], 34, 0.5), frame * CFrame.new(wall[1], 12, wall[2]) * CFrame.Angles(0, math.rad(wall[3]), 0), sky[1])
			part.CastShadow = false
			local paint = Instance.new("Frame")
			paint.Size = UDim2.fromScale(1, 1)
			paint.BorderSizePixel = 0
			paint.BackgroundColor3 = WHITE
			shade(paint, sky[1], sky[2])
			paint.Parent = newFace(part, 4)
		end
		newPart(Vector3.new(29, 1, ROOM_DEEP), frame * CFrame.new(0, -0.42, -ROOM_DEEP / 2), ground, if kind == "snow" then Enum.Material.Snow else Enum.Material.Grass)

		if kind == "snow" then
			newPart(Vector3.new(8, 0.4, ROOM_DEEP), frame * CFrame.new(0, 0, -ROOM_DEEP / 2), rgb(150, 98, 62), Enum.Material.WoodPlanks)
			for _, side in { -1, 1 } do
				newPart(Vector3.new(0.9, 1.8, ROOM_DEEP), frame * CFrame.new(side * 4.4, 0.9, -ROOM_DEEP / 2), RED)
				newPart(Vector3.new(1.1, 0.4, ROOM_DEEP), frame * CFrame.new(side * 4.4, 1.9, -ROOM_DEEP / 2), WHITE)
			end
			prop("Spruce", -9.5, -10, 0.55, 20)
			prop("Fir", 9.5, -14, 0.55, 80)
			prop("Fir", -7.5, -22, 0.6, 140)
			prop("Spruce", 8, -24, 0.7, 200)
			prop("Snowman", 7.6, -6, 0.85, 200)
			-- A finish gate
			for _, side in { -1, 1 } do
				newDrum(frame * Vector3.new(side * 5.6, 0, -19), 1, 11, GOLD, METAL)
			end
			for column = 0, 11 do
				for row = 0, 2 do
					local color = if (column + row) % 2 == 0 then rgb(20, 20, 30) else WHITE
					newPart(Vector3.new(1, 1, 0.6), frame * CFrame.new(-5.5 + column, 9.4 + row, -19), color)
				end
			end
		elseif kind == "drop" then
			local slope = CFrame.new(0, 0, -5) * CFrame.Angles(math.rad(30), 0, 0) -- rising away from the player
			newPart(Vector3.new(9, 0.8, 30), frame * slope * CFrame.new(0, 0, -15), rgb(240, 240, 255), MARBLE)
			for index = 0, 6 do
				newPart(Vector3.new(9, 0.2, 1.2), frame * slope * CFrame.new(0, 0.45, -2 - index * 4), CYAN, NEON)
			end
			for _, side in { -1, 1 } do
				newPart(Vector3.new(1, 2.2, 30), frame * slope * CFrame.new(side * 4.9, 0.7, -15), VIOLET)
				newPart(Vector3.new(1.3, 0.5, 30), frame * slope * CFrame.new(side * 4.9, 2, -15), GOLD)
			end
			prop("Palm", -9, -9, 0.6, 30)
			prop("Palm", 9.3, -12, 0.65, 190)
			prop("Palm", -9.5, -21, 0.7, 100)
			prop("Boulder", 7.5, -5, 0.8, 30)
			-- A marble on its way down, over and over
			local runner = newGlobe(Vector3.zero, Vector3.one * 3, ORANGE)
			runner.Reflectance = 0.1
			table.insert(moving, function(now)
				local share = (now % 1.7 / 1.7) ^ 2
				runner.CFrame = frame * slope * CFrame.new(0, 1.9, -29 + share * 29) * CFrame.Angles(share * 20, 0, 0)
			end)
		else
			-- A maze tray held up to be looked at, rocking
			local tray: { { any } } = {}
			local function piece(size: Vector3, at: CFrame, color: Color3, material: Enum.Material?)
				table.insert(tray, { newPart(size, CFrame.new(), color, material), at })
			end
			piece(Vector3.new(15, 1, 15), CFrame.new(), rgb(120, 220, 110), Enum.Material.Grass)
			for _, side in { -1, 1 } do
				piece(Vector3.new(17, 2.4, 1), CFrame.new(0, 0.6, side * 8), rgb(190, 110, 60), Enum.Material.Wood)
				piece(Vector3.new(1, 2.4, 15), CFrame.new(side * 8, 0.6, 0), rgb(190, 110, 60), Enum.Material.Wood)
			end
			for _, wall in { { -2.5, -3.5, 10, 0.9 }, { 2.5, 1, 10, 0.9 }, { -3.2, 4.6, 0.9, 5 } } do
				piece(Vector3.new(wall[3], 2, wall[4]), CFrame.new(wall[1], 1, wall[2]), GOLD)
			end
			for _, hole in { { 5, -5.4 }, { -5, -1 }, { 4.6, 5 } } do
				local disc = newDrum(Vector3.zero, 2.6, 0.1, if hole[2] == 5 then GREEN else rgb(15, 10, 30), if hole[2] == 5 then NEON else nil)
				table.insert(tray, { disc, CFrame.new(hole[1], 0.56, hole[2]) * CFrame.Angles(0, 0, math.pi / 2) })
			end
			local marble = newGlobe(Vector3.zero, Vector3.one * 2.2, rgb(40, 110, 255))
			table.insert(moving, function(now)
				local rock = CFrame.Angles(math.rad(50 + 5 * math.sin(now * 1.3)), 0, math.rad(9 * math.sin(now * 0.9)))
				local base = frame * CFrame.new(0, 9.5, -14) * rock
				for _, each in tray do
					each[1].CFrame = base * each[2]
				end
				marble.CFrame = base * CFrame.new(-4.5 * math.sin(now * 0.9 - 0.6), 1.6, -6)
			end)
			prop("Boulder", -8, -7, 0.7, 10)
			prop("Boulder", 8, -8, 0.9, 70)
		end
	end

	---------------------------------------------------------------- Portals

	local function buildPortal(portal: any): CFrame
		local frame = CFrame.new(portal.x, 0, portal.z) * CFrame.Angles(0, math.rad(portal.turn), 0)
		local function ring(radius: number, thick: number, deep: number, ahead: number, pieces: number, color: (number) -> (Color3, Enum.Material?))
			local long = 2 * math.pi * (radius + thick / 2) / pieces + 0.05
			for index = 1, pieces do
				local angle = index / pieces * 2 * math.pi
				local at = Vector3.new(math.cos(angle) * radius, RING_HIGH + math.sin(angle) * radius, ahead)
				if at.Y > 1.2 then -- leave the doorway clear
					local paint, material = color(index)
					newPart(Vector3.new(long, thick, deep), frame * CFrame.new(at) * CFrame.Angles(0, 0, angle + math.pi / 2), paint, material)
				end
			end
		end
		ring(RING_RADIUS, 3, 4, 0, 24, function(index)
			return if index % 2 == 0 then portal.color else WHITE
		end)
		ring(RING_RADIUS + 1.9, 0.9, 5, 0, 36, function()
			return GOLD, METAL
		end)
		ring(RING_RADIUS - 1.7, 0.6, 4.6, 0, 30, function()
			return portal.color, NEON
		end)
		for index = 1, 24 do
			local angle = (index + 0.5) / 24 * 2 * math.pi
			local at = Vector3.new(math.cos(angle) * RING_RADIUS, RING_HIGH + math.sin(angle) * RING_RADIUS, 2.3)
			if at.Y > 1 then
				newBulb(frame * at, 1, rgb(255, 245, 190), index)
			end
		end
		-- What it stands on
		for _, side in { -1, 1 } do
			newPart(Vector3.new(7, 6, 7), frame * CFrame.new(side * 11, 3, 0.5), WHITE, MARBLE, true)
			newPart(Vector3.new(7.8, 1.2, 7.8), frame * CFrame.new(side * 11, 6.3, 0.5), GOLD, METAL)
			newPart(Vector3.new(7.8, 1.2, 7.8), frame * CFrame.new(side * 11, 0.6, 0.5), portal.color)
			newPart(Vector3.new(2.6, 2.6, 0.6), frame * CFrame.new(side * 11, 3.5, 4) * CFrame.Angles(0, 0, math.pi / 4), GOLD, METAL)
			-- So that a marble can't roll in beside the opening
			local stop = newPart(Vector3.new(3, 12, 3), frame * CFrame.new(side * 7.4, 6, 0), WHITE, nil, true)
			stop.Transparency = 1
			stop.CastShadow = false
		end
		-- The sign
		local top = RING_HIGH + RING_RADIUS + 4.6
		newPart(Vector3.new(20.6, 7.4, 1.4), frame * CFrame.new(0, top, 0.6), GOLD, METAL)
		local board = newPart(Vector3.new(19, 5.9, 1), frame * CFrame.new(0, top, 1.1), DEEP)
		newWord(portal.title, UDim2.fromScale(0.5, 0.54), UDim2.fromScale(0.92, 0.86), WHITE, portal.color:Lerp(WHITE, 0.15), 6, newFace(board, 24))
		newGlobe(frame * Vector3.new(0, top + 4.6, 0.6), Vector3.one * 2.4, GOLD, METAL)
		for _, side in { -1, 1 } do
			newGlobe(frame * Vector3.new(side * 10.3, top + 3.7, 0.6), Vector3.one * 1.6, GOLD, METAL)
		end
		buildScene(portal.scene, frame)
		return frame
	end

	-- A pillar with a glowing ball on top, between portals
	local function buildPillar(x: number, z: number, color: Color3)
		local spot = Vector3.new(x, 0, z)
		newDrum(spot, 6, 1.6, GOLD, METAL, true)
		newDrum(spot, 3.6, 19, WHITE, MARBLE, true)
		newDrum(spot + Vector3.new(0, 18, 0), 5.4, 1.4, GOLD, METAL)
		local lamp = newGlobe(spot + Vector3.new(0, 22.2, 0), Vector3.one * 5, color, NEON)
		table.insert(lamps, { part = lamp, color = color })
	end

	---------------------------------------------------------------- The lit-up back, and the rail overhead

	local function buildBack()
		local wide, high, low = 84, 62, 27
		local middle = CFrame.new(0, low + high / 2, FAR - 22)
		newPart(Vector3.new(wide + 5, high + 5, 3), middle * CFrame.new(0, 0, -1), GOLD, METAL)
		local glass = newPart(Vector3.new(wide, high, 2), middle, VIOLET)
		local face = newFace(glass, 10)
		local paint = Instance.new("Frame")
		paint.Size = UDim2.fromScale(1, 1)
		paint.BackgroundColor3 = WHITE
		paint.BorderSizePixel = 0
		paint.ClipsDescendants = true
		shade(paint, rgb(70, 30, 190), rgb(230, 60, 190))
		paint.Parent = face
		for index = 0, 8 do -- rays
			local ray = Instance.new("Frame")
			ray.AnchorPoint = Vector2.new(0.5, 0.5)
			ray.Position = UDim2.fromScale(0.5, 0.62)
			ray.Size = UDim2.new(0, 70, 3, 0)
			ray.Rotation = index * 20
			ray.BackgroundColor3 = rgb(255, 200, 90)
			ray.BackgroundTransparency = 0.72
			ray.BorderSizePixel = 0
			ray.Parent = paint
		end
		newWord("TILT", UDim2.fromScale(0.5, 0.21), UDim2.fromScale(0.72, 0.34), rgb(255, 245, 130), rgb(255, 150, 20), 12, paint)
		newWord("GAMES", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.78, 0.3), WHITE, rgb(110, 215, 255), 12, paint)
		local picture, setSkin = BallLook.newPicture("Mascot", 200, paint)
		setSkin(SkinCatalog.default)
		picture.AnchorPoint = Vector2.new(0.5, 0.5)
		picture.Position = UDim2.fromScale(0.5, 0.81)
		local across, up = 15, 11
		for index = 0, across do
			for _, side in { -1, 1 } do
				newBulb(middle * Vector3.new((index / across - 0.5) * (wide + 2.6), side * (high + 2.6) / 2, 1.4), 2.3, rgb(255, 240, 160), index * side)
			end
		end
		for index = 1, up - 1 do
			for _, side in { -1, 1 } do
				newBulb(middle * Vector3.new(side * (wide + 2.6) / 2, (index / up - 0.5) * (high + 2.6), 1.4), 2.3, rgb(255, 240, 160), index * side)
			end
		end
		-- What's between the portals and behind them
		newPart(Vector3.new(HALF_WIDE * 2 + 60, 34, 2), CFrame.new(0, 14, FAR - 18), DEEP)
	end

	-- A curve through points
	local function curve(points: { Vector3 }, share: number): Vector3
		local at = math.clamp(share, 0, 0.9999) * (#points - 1)
		local index = math.floor(at) + 1
		local t = at - math.floor(at)
		local a, b = points[math.max(index - 1, 1)], points[index]
		local c, d = points[index + 1], points[math.min(index + 2, #points)]
		return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t)
	end

	-- Chrome rails that a steel ball runs along, high over everything
	local function buildRail()
		local points = {
			Vector3.new(-40, 46, FAR - 12),
			Vector3.new(-41, 40, -40),
			Vector3.new(-37, 29, -16),
			Vector3.new(-14, 22, -10),
			Vector3.new(14, 21.5, -14),
			Vector3.new(36, 24, -12),
			Vector3.new(41, 21, -34),
			Vector3.new(38, 24, -60),
			Vector3.new(40, 30, FAR - 12),
		}
		local pieces = 64
		local chrome = rgb(225, 232, 250)
		for index = 1, pieces do
			local a, b = curve(points, (index - 1) / pieces), curve(points, index / pieces)
			local right = (b - a).Unit:Cross(Vector3.yAxis).Unit
			for _, side in { -1, 1 } do
				newBar(a + right * side * 1.7, b + right * side * 1.7, 0.6, chrome, METAL).Reflectance = 0.3
				newBar(a + right * side * 2.5 + Vector3.new(0, 2.2, 0), b + right * side * 2.5 + Vector3.new(0, 2.2, 0), 0.5, PINK, NEON).CastShadow = false
			end
			if index % 3 == 0 then
				local under = Vector3.new(0, -1.4, 0)
				newBar(a + right * -2.5 + Vector3.new(0, 2.2, 0), a + right * -1.7 + under, 0.45, GOLD, METAL)
				newBar(a + right * -1.7 + under, a + right * 1.7 + under, 0.45, GOLD, METAL)
				newBar(a + right * 2.5 + Vector3.new(0, 2.2, 0), a + right * 1.7 + under, 0.45, GOLD, METAL)
			end
		end
		for _, leg in { { 3, -33 }, { 6, -9 } } do
			local at = points[leg[1]]
			newBar(Vector3.new(at.X, 0, at.Z), at - Vector3.new(0, 1.4, 0), 1.2, GOLD, METAL)
		end
		local steel = newGlobe(points[1], Vector3.one * 4, rgb(235, 240, 255), METAL)
		steel.Reflectance = 0.45
		table.insert(moving, function(now)
			local share = now % 6.5 / 6.5
			steel.CFrame = CFrame.new(curve(points, share) + Vector3.new(0, 1.5, 0)) * CFrame.Angles(-share * 60, 0, 0)
		end)
	end

	buildFloor()
	buildWalls()
	-- Kept clear of the ways to the portals
	buildBumper(-32, -8, 1, PINK)
	buildBumper(32, -8, 1, CYAN)
	buildBumper(-10.5, -22, 0.55, ORANGE)
	buildBumper(10.5, -22, 0.55, GREEN)
	buildFlipper(-1)
	buildFlipper(1)
	local frames = {}
	for index, portal in portals do
		frames[index] = buildPortal(portal)
	end
	buildPillar(-14.5, -43, PINK)
	buildPillar(14.5, -43, CYAN)
	buildPillar(-42, -26, GREEN)
	buildPillar(42, -26, ORANGE)
	buildBack()
	buildRail()
	folder.Parent = workspace

	local before: { [string]: any } = {}
	local light = Lighting :: any
	for name, value in LIGHT do
		before[name] = light[name]
		light[name] = value
	end
	local blur = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	local blurred = blur ~= nil and blur.Enabled
	if blur then
		blur.Enabled = false
	end

	local place = { frames = frames }
	local lastStep = -1

	-- Call every frame
	function place.update()
		local now = os.clock()
		for _, move in moving do
			move(now)
		end
		for _, bumper in bumpers do
			for _, part in bumper.glow do
				if now < bumper.litUntil then
					part.Color = WHITE
				end
			end
		end
		local step = math.floor(now * CHASE)
		if step == lastStep then
			return
		end
		lastStep = step
		for _, bulb in bulbs do
			bulb.part.Color = if (step + bulb.phase) % 3 == 0 then bulb.color:Lerp(WHITE, 0.45) else bulb.color:Lerp(Color3.new(), 0.35)
		end
		for index, lamp in lamps do
			lamp.part.Color = lamp.color:Lerp(WHITE, 0.25 + 0.2 * math.sin(now * 3 + index))
		end
	end

	-- Moves the camera's place out from under a bumper
	function place.clearOf(eye: Vector3): Vector3
		for _, cap in caps do
			local out = Vector3.new(eye.X - cap.spot.X, 0, eye.Z - cap.spot.Z)
			if out.Magnitude < cap.reach and out.Magnitude > 0 then
				eye = cap.spot + out.Unit * cap.reach + Vector3.new(0, eye.Y, 0)
			end
		end
		return eye
	end

	function place.isBumper(part: BasePart): boolean
		return bumpers[part] ~= nil
	end
	function place.flash(part: BasePart)
		bumpers[part].litUntil = os.clock() + 0.25
	end

	function place.close()
		folder:Destroy()
		for name, value in before do
			light[name] = value
		end
		if blur then
			blur.Enabled = blurred
		end
	end

	return place
end

return LobbyPlace
