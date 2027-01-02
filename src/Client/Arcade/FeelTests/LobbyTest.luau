--!strict
-- PROTOTYPE. Is a pinball table you roll around in a fun way to pick a game, and still quick the tenth time?
-- Bumpers kick the marble about. Each lane at the far end has a hole that starts something. "Race now" skips all that.

local RunService = game:GetService("RunService")

local PlainLight = require(script.Parent:WaitForChild("PlainLight")) :: any

local FLAT = Vector3.new(1, 0, 1)
local WIDE, LONG = 36, 58 -- studs inside the walls
local WALL_HIGH = 3
local LANE_LONG = 13
local HOLE_ACROSS, HOLE_REACH = 5, 2.3
local START = Vector3.new(0, 0, 22)
local SETTLE_SECONDS = 0.5 -- for the phone to steady after the tap that opened it
-- Steering
local MAX_ACCELERATION = 62
local ROLLING_DRAG = 0.8
local SMOOTHING = 18
-- Kicks, in studs/s
local KICK, SIDEWAYS_KEPT, FASTEST = 38, 0.7, 60
local KICK_GAP = 0.08 -- seconds
local RUN_SECONDS = 1.6 -- kicks this close together climb in pitch
local LIT_SECONDS = 0.12
local CAMERA_FOV, CAMERA_LEAN = 40, 26 -- degrees, and degrees from straight down

local BLUE, PINK = Color3.fromRGB(70, 170, 255), Color3.fromRGB(255, 90, 140)
-- x, z, radius
local BUMPERS = { { -8, -6, 2.8 }, { 8, -6, 2.8 }, { 0, 2, 3.2 }, { -11.5, 8, 2.2 }, { 11.5, 8, 2.2 } }

local LobbyTest = {}

-- starts: { raceNow, race, timeRun, mazes }, each of which opens that, after closing the lobby
function LobbyTest.new(kit: any, starts: any): any
	local ui, effects, tilt = kit.ui, kit.effects, kit.tilt
	local lanes = {
		{ name = "TIME RUN", x = -WIDE / 3, color = Color3.fromRGB(255, 160, 50), start = starts.timeRun },
		{ name = "RACE", x = 0, color = Color3.fromRGB(60, 205, 110), start = starts.race },
		{ name = "MAZES", x = WIDE / 3, color = Color3.fromRGB(170, 110, 255), start = starts.mazes },
	}

	local ball: any = nil
	local tableFolder: Folder? = nil
	local putLightBack: (() -> ())? = nil
	local state: "closed" | "settling" | "popping" | "playing" | "leaving" = "closed"
	local round = 0 -- changes whenever a delayed step should be dropped
	local lean = Vector3.zero
	-- What kicks. toward: the way it kicks, or nil for straight away from its middle
	local kickers: { [BasePart]: { toward: Vector3?, litUntil: number, color: Color3 } } = {}
	local pending: BasePart? = nil
	local kickedAt, inRow, kicks = 0, 0, 0

	local label = ui.newLabel("LobbyStatus", "", 20, Enum.Font.GothamBold, ui.gui)
	label.Position = UDim2.fromOffset(12, 4)
	label.Size = UDim2.new(1, -24, 0, 50)
	label.TextStrokeTransparency = 0.4
	ui.onlyIn(label, "lobby")

	local function newPart(name: string, size: Vector3, frame: CFrame, color: Color3): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.Size = size
		part.CFrame = frame
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = tableFolder
		return part
	end

	local function newDisc(name: string, x: number, z: number, top: number, high: number, across: number, color: Color3): Part
		local frame = CFrame.new(x, top - high / 2, z) * CFrame.Angles(0, 0, math.pi / 2)
		local disc = newPart(name, Vector3.new(high, across, across), frame, color)
		disc.Shape = Enum.PartType.Cylinder
		return disc
	end

	local function addKicker(part: Part, toward: Vector3?)
		kickers[part] = { toward = toward, litUntil = 0, color = part.Color }
	end

	local function newLane(lane: any)
		local middle = -LONG / 2 + LANE_LONG / 2
		local pad = newPart("Lane", Vector3.new(WIDE / 3 - 1, 0.1, LANE_LONG), CFrame.new(lane.x, 0, middle), lane.color)
		pad.CanCollide = false
		local hole = newDisc("Hole", lane.x, -LONG / 2 + 3.6, 0.1, 0.1, HOLE_ACROSS, Color3.new())
		hole.CanCollide = false
		local sign = newPart("Sign", Vector3.new(4, 0.1, WIDE / 3 - 1), CFrame.new(lane.x, 0.06, -LONG / 2 + 9) * CFrame.Angles(0, -math.pi / 2, 0), lane.color)
		sign.CanCollide = false
		local face = Instance.new("SurfaceGui")
		face.Face = Enum.NormalId.Top
		face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		face.PixelsPerStud = 30
		face.LightInfluence = 0
		face.Parent = sign
		local text = ui.newLabel("Name", lane.name, 66, Enum.Font.LuckiestGuy, face)
		text.Size = UDim2.fromScale(1, 1)
		text.TextWrapped = false
	end

	local function build()
		local folder = Instance.new("Folder")
		folder.Name = "LobbyTable"
		tableFolder = folder
		newPart("Floor", Vector3.new(WIDE + 4, 2, LONG + 4), CFrame.new(0, -1, 0), Color3.fromRGB(44, 34, 96))
		newPart("Ground", Vector3.new(400, 1, 400), CFrame.new(0, -6, 0), Color3.fromRGB(40, 22, 92))
		for _, side in { -1, 1 } do
			local wood = Color3.fromRGB(255, 196, 84)
			newPart("Wall", Vector3.new(WIDE + 4, WALL_HIGH, 2), CFrame.new(0, WALL_HIGH / 2, side * (LONG / 2 + 1)), wood)
			newPart("Wall", Vector3.new(2, WALL_HIGH, LONG + 4), CFrame.new(side * (WIDE / 2 + 1), WALL_HIGH / 2, 0), wood)
			-- Between the lanes
			local divider = CFrame.new(side * WIDE / 6, WALL_HIGH / 2, -LONG / 2 + LANE_LONG / 2)
			newPart("Divider", Vector3.new(1, WALL_HIGH, LANE_LONG), divider, wood)
			newDisc("Post", side * WIDE / 6, -LONG / 2 + LANE_LONG, WALL_HIGH, WALL_HIGH, 1.8, wood)
			-- A kicking wall across each near corner
			local corner = Vector3.new(side * (WIDE / 2 - 4), WALL_HIGH / 2, LONG / 2 - 5)
			local toward = Vector3.new(-side, 0, -0.8).Unit
			local sling = newPart("Sling", Vector3.new(13, WALL_HIGH, 1.6), CFrame.lookAt(corner, corner + toward), PINK)
			addKicker(sling, toward)
		end
		for _, lane in lanes do
			newLane(lane)
		end
		for index, bumper in BUMPERS do
			local x, z, radius = bumper[1], bumper[2], bumper[3]
			local color = if index % 2 == 1 then BLUE else PINK
			addKicker(newDisc("Bumper", x, z, WALL_HIGH, WALL_HIGH, radius * 2, color), nil)
			newDisc("Cap", x, z, WALL_HIGH + 0.2, 0.3, radius * 1.3, Color3.new(1, 1, 1)).CanCollide = false
		end
		-- Invisible, so that nothing gets out over the top
		local lid = newPart("Lid", Vector3.new(WIDE + 4, 1, LONG + 4), CFrame.new(0, WALL_HIGH + 4, 0), Color3.new())
		lid.Transparency = 1
		lid.CastShadow = false
		for _, side in { -1, 1 } do
			local ends = newPart("Barrier", Vector3.new(WIDE + 4, 8, 1), CFrame.new(0, 4, side * (LONG / 2 + 0.6)), Color3.new())
			local sides = newPart("Barrier", Vector3.new(1, 8, LONG + 4), CFrame.new(side * (WIDE / 2 + 0.6), 4, 0), Color3.new())
			ends.Transparency, sides.Transparency = 1, 1
			ends.CastShadow, sides.CastShadow = false, false
		end
		folder.Parent = workspace
		putLightBack = PlainLight.open()
	end

	local function start()
		round += 1
		state = "settling"
		lean, pending, kicks, inRow = Vector3.zero, nil, 0, 0
		kit.showTray(false)
		if not tableFolder then
			build()
		end
		ball = ball or kit.newBall(START + Vector3.new(0, 1.5, 0))
		ball.softBuzz = true
		function ball.getMood(): string
			return if os.clock() - kickedAt < 0.5 then "cheering" else "happy"
		end
		function ball.onHit(other: BasePart)
			if kickers[other] and os.clock() - kickedAt > KICK_GAP then
				pending = other -- the kick waits until just before the next physics step
			end
		end
		ball.hide()
		label.Text = "Roll into a lane to play"
		ui.setMode("lobby")
		local this = round
		task.delay(SETTLE_SECONDS, function()
			if round ~= this or state ~= "settling" then
				return
			end
			tilt.levelNow(false)
			state = "popping"
			ball.popUp(START, function()
				state = "playing"
			end)
		end)
	end

	local function close()
		if state == "closed" then
			return
		end
		state = "closed"
		round += 1
		ball.hide()
		if tableFolder then
			tableFolder:Destroy()
			tableFolder = nil
			table.clear(kickers)
		end
		if putLightBack then
			putLightBack()
			putLightBack = nil
		end
		kit.showTray(true)
	end

	local function kick(from: BasePart)
		local now = os.clock()
		local kicker = kickers[from]
		local part = ball.part :: BasePart
		local toward = kicker.toward or ((part.Position - from.Position) * FLAT).Unit
		local velocity = part.AssemblyLinearVelocity * FLAT
		local sideways = velocity - toward * velocity:Dot(toward)
		local after = toward * KICK + sideways * SIDEWAYS_KEPT
		part.AssemblyLinearVelocity = if after.Magnitude > FASTEST then after.Unit * FASTEST else after
		inRow = if now - kickedAt < RUN_SECONDS then inRow + 1 else 1
		kickedAt = now
		kicks += 1
		kicker.litUntil = now + LIT_SECONDS
		effects.knock(0.5)
		effects.chime(inRow)
		effects.buzz(0.6)
		label.Text = if inRow > 2 then `{inRow} in a row!` else `{kicks} bumps`
	end

	local function enter(lane: any)
		state = "leaving"
		label.Text = `{lane.name}!`
		local hole = Vector3.new(lane.x, 0, -LONG / 2 + 3.6)
		ball.centerOver(hole, function()
			effects.ballDrops()
			effects.buzz()
			ball.dropInto(hole, 0.6, function()
				lane.start()
			end)
		end)
	end

	RunService.PreSimulation:Connect(function(deltaTime: number)
		if state ~= "playing" then
			return
		end
		if pending then
			kick(pending)
			pending = nil
		end
		lean = lean:Lerp(tilt.read(), 1 - math.exp(-SMOOTHING * deltaTime))
		ball.push(lean * MAX_ACCELERATION, ROLLING_DRAG)
		local position = ball.part.Position
		for _, lane in lanes do
			if ((position - Vector3.new(lane.x, 0, -LONG / 2 + 3.6)) * FLAT).Magnitude < HOLE_REACH then
				enter(lane)
				return
			end
		end
		if math.abs(position.Y) > 15 then
			start() -- in case the marble ever escapes
		end
	end)

	-- Runs after the game's own camera, and only while the lobby is open
	RunService:BindToRenderStep("LobbyCamera", Enum.RenderPriority.Camera.Value + 3, function()
		local camera = workspace.CurrentCamera
		if state == "closed" or not camera then
			return
		end
		local screen = ui.fullScreenSize()
		local halfTan = math.tan(math.rad(CAMERA_FOV / 2))
		local aspect = screen.X / math.max(screen.Y, 1)
		local distance = math.max((LONG / 2 + 8) / halfTan, (WIDE / 2 + 2) / (halfTan * aspect)) + 2
		local tipped = math.rad(CAMERA_LEAN)
		local target = Vector3.new(0, 0, 1)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = CAMERA_FOV
		camera.CFrame = CFrame.lookAt(target + Vector3.new(0, math.cos(tipped), math.sin(tipped)) * distance, target)
		ball.facing = (camera.CFrame.Position - ball.part.Position).Unit
		for part, kicker in kickers do
			local lit = os.clock() < kicker.litUntil
			part.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
			part.Color = if lit then Color3.fromRGB(255, 245, 190) else kicker.color
		end
	end)

	local function leave()
		close()
		kit.back()
	end
	local bar = ui.newBar("LobbyBar", {
		{ "Menu", leave },
		{
			"Straighten",
			function()
				tilt.levelNow(false)
			end,
		},
		{
			"Race now",
			function()
				if state ~= "closed" then
					starts.raceNow()
				end
			end,
		},
	})
	ui.onlyIn(bar, "lobby")

	return {
		name = "Pinball lobby",
		close = close,
		open = function()
			kit.hideBalls()
			kit.phone.prepare(start)
		end,
	}
end

return LobbyTest
