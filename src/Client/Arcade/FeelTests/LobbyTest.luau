--!strict
-- PROTOTYPE. Is it fun to roll around inside a giant pinball machine, and still quick the tenth time?
-- You're the marble, with the camera close behind, as if it were your avatar. Roll through a portal to play something, or
-- press RACE. LobbyPlace builds the machine; it's there to look at more than to knock you about.

local RunService = game:GetService("RunService")

local ChunkyUI = require(script.Parent:WaitForChild("ChunkyUI")) :: any
local LobbyPlace = require(script.Parent:WaitForChild("LobbyPlace")) :: any

local rgb = Color3.fromRGB
local FLAT = Vector3.new(1, 0, 1)
local START = LobbyPlace.START
local SETTLE_SECONDS = 0.5 -- for the phone to steady after the tap that opened it
local HINT_SECONDS = 4 -- then it gets out of the way of the view
-- Steering
local MAX_ACCELERATION, ROLLING_DRAG, SMOOTHING = 52, 1.1, 14
local TURN_SPEED, TURN_MOST = 1.5, 70 -- how quickly the view turns the way you roll, and how far, in degrees
local NUDGE = 20 -- studs/s away from a bumper
local NUDGE_GAP = 0.15 -- seconds
-- The camera, in studs from the marble
local BACK, UP, AHEAD, FOV = 17, 7.5, 12, 78
local AIM_UP = 5.5 -- it looks a little over the marble, since everything else is tall
-- Other marbles, to make it feel lived in
local OTHERS_PUSH = 18
local OTHER_SPOTS = {
	Vector3.new(-10, 0, -14),
	Vector3.new(11, 0, -18),
	Vector3.new(-27, 0, 22),
	Vector3.new(25, 0, -20),
	Vector3.new(5, 0, -28),
}

local PORTALS = {
	{ name = "timeRun", title = "TIME RUN", color = rgb(255, 140, 30), x = -28, z = -40, turn = 30, scene = "drop" },
	{ name = "race", title = "RACE", color = rgb(60, 205, 110), x = 0, z = -50, turn = 0, scene = "snow" },
	{ name = "mazes", title = "MAZES", color = rgb(180, 80, 255), x = 28, z = -40, turn = -30, scene = "maze" },
}

local LobbyTest = {}

-- starts: { raceNow, race, timeRun, mazes }, each of which opens that, after closing the lobby
function LobbyTest.new(kit: any, starts: any): any
	local ui, effects, tilt = kit.ui, kit.effects, kit.tilt

	local ball: any = nil
	local others: { { ball: any, goal: Vector3, changeAt: number } } = {}
	local place: any = nil
	local state: "closed" | "settling" | "popping" | "playing" | "leaving" = "closed"
	local round = 0 -- changes whenever a delayed step should be dropped
	local lean = Vector3.zero
	local heading = 0 -- the way the view faces, in radians. 0 is toward the portals, and more is to the left
	local watched = START
	local nudgedBy: BasePart? = nil
	local nudgedAt = 0

	local screen = Instance.new("Frame")
	screen.Name = "LobbyScreen"
	screen.Size = UDim2.fromScale(1, 1)
	screen.BackgroundTransparency = 1
	screen.Parent = ui.gui
	ui.onlyIn(screen, "lobby")

	local badge, badgeText = ChunkyUI.newBadge("Hint", Vector2.new(250, 44), rgb(112, 60, 230), 19, screen)
	badge.AnchorPoint = Vector2.new(0.5, 0)
	badge.Position = UDim2.new(0.5, 0, 0, 12)

	---------------------------------------------------------------- Opening and closing

	local function newGoal(): Vector3
		return Vector3.new(math.random(-36, 36), 0, math.random(-26, 34))
	end

	local function placeOthers()
		for index, spot in OTHER_SPOTS do
			local other = others[index]
			if not other then
				other = { ball = kit.newRival(START), goal = newGoal(), changeAt = 0 }
				others[index] = other
			end
			other.ball.setSkin(kit.otherSkin())
			other.ball.popUp(spot, function() end)
		end
	end

	local function start()
		round += 1
		state = "settling"
		lean, heading, nudgedBy, watched = Vector3.zero, 0, nil, START
		kit.showTray(false)
		if not place then
			place = LobbyPlace.open(PORTALS)
		end
		ball = ball or kit.newBall(START + Vector3.new(0, 1.5, 0))
		ball.softBuzz = true
		function ball.getMood(): string
			return if os.clock() - nudgedAt < 0.6 then "cheering" else "happy"
		end
		function ball.onHit(other: BasePart)
			if place and place.isBumper(other) and os.clock() - nudgedAt > NUDGE_GAP then
				nudgedBy = other -- the nudge waits until just before the next physics step
			end
		end
		ball.hide()
		badgeText.Text = "Roll into a portal!"
		badge.Visible = true
		ui.setMode("lobby")
		placeOthers()
		local this = round
		task.delay(SETTLE_SECONDS, function()
			if round ~= this or state ~= "settling" then
				return
			end
			tilt.levelNow(false)
			state = "popping"
			ball.popUp(START, function()
				state = "playing"
				task.delay(HINT_SECONDS, function()
					if round == this and state == "playing" then
						badge.Visible = false
					end
				end)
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
		for _, other in others do
			other.ball.hide()
		end
		if place then
			place.close()
			place = nil
		end
		kit.showTray(true)
	end

	local function enter(portal: any)
		state = "leaving"
		badgeText.Text = `{portal.title}!`
		badge.Visible = true
		effects.chime(8)
		effects.buzz()
		local this = round
		task.delay(0.45, function() -- it rolls on in meanwhile
			if round == this then
				starts[portal.name]()
			end
		end)
	end

	---------------------------------------------------------------- Buttons

	local function startWhen(name: string): () -> ()
		return function()
			if state ~= "closed" and state ~= "leaving" then
				effects.buzz(0.5)
				starts[name]()
			end
		end
	end

	local race = ChunkyUI.newButton({
		name = "RaceNow",
		text = "RACE",
		icon = "🏁",
		color = rgb(255, 150, 20),
		size = Vector2.new(230, 78),
		textSize = 42,
		iconSize = 40,
	}, screen, startWhen("raceNow"))
	race.AnchorPoint = Vector2.new(0.5, 1)
	race.Position = UDim2.new(0.5, 0, 1, -16)
	ChunkyUI.pulse(race)

	local function newTile(name: string, text: string, icon: string, color: Color3, fromTop: number, onLeft: boolean, action: () -> ())
		local tile = ChunkyUI.newButton({
			name = name,
			text = text,
			icon = icon,
			color = color,
			size = Vector2.new(68, 68),
			textSize = 15,
			iconSize = 30,
			tile = true,
		}, screen, action)
		tile.AnchorPoint = Vector2.new(if onLeft then 0 else 1, 0)
		tile.Position = UDim2.new(if onLeft then 0 else 1, if onLeft then 10 else -10, 0, fromTop)
	end
	newTile("TimeRun", "Time run", "⏱️", rgb(255, 90, 90), 74, true, startWhen("timeRun"))
	newTile("Mazes", "Mazes", "🧩", rgb(170, 80, 255), 152, true, startWhen("mazes"))
	newTile("Home", "Menu", "🏠", rgb(50, 150, 255), 74, false, function()
		close()
		kit.back()
	end)
	newTile("Level", "Level", "📱", rgb(40, 190, 120), 152, false, function()
		tilt.levelNow(false)
	end)

	---------------------------------------------------------------- Rolling

	local function moveOthers()
		for _, other in others do
			local part = other.ball.part :: BasePart
			if not part.Anchored then
				local way = (other.goal - part.Position) * FLAT
				if way.Magnitude < 5 or os.clock() > other.changeAt then
					other.goal = newGoal()
					other.changeAt = os.clock() + 6
				elseif way.Magnitude > 0 then
					other.ball.push(way.Unit * OTHERS_PUSH, ROLLING_DRAG)
				end
			end
		end
	end

	RunService.PreSimulation:Connect(function(deltaTime: number)
		if state == "closed" or not place then
			return
		end
		moveOthers()
		if state ~= "playing" and state ~= "leaving" then
			return
		end
		local part = ball.part :: BasePart
		local from = nudgedBy
		if from then
			nudgedBy = nil
			nudgedAt = os.clock()
			local away = ((part.Position - from.Position) * FLAT).Unit
			local speed = part.AssemblyLinearVelocity
			part.AssemblyLinearVelocity = speed - away * speed:Dot(away) + away * NUDGE
			place.flash(from)
			effects.knock(0.5)
			effects.chime(math.random(3, 6))
			effects.buzz(0.5)
		end
		local facing = CFrame.Angles(0, heading, 0)
		if state == "playing" then
			lean = lean:Lerp(tilt.read(), 1 - math.exp(-SMOOTHING * deltaTime))
			-- The view turns toward the way it rolls, but not when it rolls back toward the camera
			local seen = facing:VectorToObjectSpace(part.AssemblyLinearVelocity * FLAT)
			if seen.Z < 2 and seen.Magnitude > 3 then
				local turn = math.atan2(-seen.X, math.max(-seen.Z, 0) + 8)
				local most = math.rad(TURN_MOST)
				heading = math.clamp(heading + turn * TURN_SPEED * deltaTime, -most, most)
			end
		end
		ball.push(facing:VectorToWorldSpace(lean) * MAX_ACCELERATION, ROLLING_DRAG)
		if state == "leaving" then
			return
		end
		for index, frame in place.frames do
			local offset = frame:PointToObjectSpace(part.Position)
			if offset.Z < -1 and offset.Z > -12 and math.abs(offset.X) < LobbyPlace.DOOR_HALF + 1.5 then
				enter(PORTALS[index])
				return
			end
		end
		if math.abs(part.Position.Y) > 25 then
			start() -- in case the marble ever escapes
		end
	end)

	-- Runs after the game's own camera, and only while the lobby is open
	RunService:BindToRenderStep("LobbyCamera", Enum.RenderPriority.Camera.Value + 3, function(deltaTime: number)
		local camera = workspace.CurrentCamera
		if state == "closed" or not camera or not place then
			return
		end
		place.update()
		if state == "playing" or state == "leaving" then
			watched = watched:Lerp(ball.part.Position * FLAT, 1 - math.exp(-14 * deltaTime))
		end
		local forward = CFrame.Angles(0, heading, 0).LookVector
		local eye = place.clearOf(watched - forward * BACK + Vector3.new(0, UP, 0))
		-- Stay inside the machine
		local edge = LobbyPlace.HALF_WIDE - 1.5
		eye = Vector3.new(math.clamp(eye.X, -edge, edge), eye.Y, math.min(eye.Z, LobbyPlace.NEAR - 1))
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = FOV
		camera.CFrame = CFrame.lookAt(eye, watched + forward * AHEAD + Vector3.new(0, AIM_UP, 0))
		ball.facing = (camera.CFrame.Position - ball.part.Position).Unit
		for _, other in others do
			other.ball.facing = (camera.CFrame.Position - other.ball.part.Position).Unit
		end
	end)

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
