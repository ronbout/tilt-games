--!strict
-- PROTOTYPE. Rolling down a track, seen from behind the ball or from the ball itself, to find out whether that's a
-- direction worth taking. Remove this, and its few lines in the Arcade script, once a real game replaces it.

local RunService = game:GetService("RunService")

local RollSettings = require(script:WaitForChild("RollSettings")) :: any
local RollTrack = require(script:WaitForChild("RollTrack")) :: any

local FLAT = Vector3.new(1, 0, 1)
local TILT_READ_FULL = 25 -- degrees at which tilt.read() gives its most
local SETTLE_SECONDS = 0.6 -- for the phone to steady after the tap on Go, before that angle becomes "straight"
local FALLEN = 5 -- how far below the track the ball is lost
local FALL_SECONDS = 0.8
local BALL_RADIUS = 1.5
local WORRY = 2 -- studs from an open edge at which the ball looks nervous
local START_SPOT = 3
local SPOT_GAP = 3 -- studs between spots on the track

local RollTest = {}

-- kit: { ui, effects, tilt, phone, newBall(position), hideBalls(), showTray(shown), back() }
function RollTest.new(kit: any): { open: () -> (), close: () -> () }
	local ui, effects, tilt, phone = kit.ui, kit.effects, kit.tilt, kit.phone
	local drive = RollSettings.drive

	local ball: any = nil
	local track: Folder? = nil
	local spots: { any } = {}
	local finish = 0
	local state: "closed" | "ready" | "settling" | "popping" | "rolling" | "falling" | "won" = "closed"
	local round = 0 -- changes whenever a delayed step should be dropped
	local view = RollSettings.views[1]
	local at = 1 -- the spot on the track nearest the ball
	local lean = Vector3.zero -- the phone's tilt, smoothed
	local looking = -Vector3.zAxis -- which way the view faces, along the ground
	local watched = Vector3.zero -- where the view thinks the ball is
	local startedAt: number? = nil
	local falls = 0
	local mood = "happy"

	local label = ui.newLabel("RollStatus", "", 20, Enum.Font.GothamBold, ui.gui)
	label.Position = UDim2.fromOffset(12, 4)
	label.Size = UDim2.new(1, -24, 0, 84)
	label.TextStrokeTransparency = 0.4
	ui.onlyIn(label, "rollReady", "rollPlay", "rollWon")

	local function directionAt(index: number): Vector3
		return (spots[math.clamp(index, 1, #spots)].frame.LookVector * FLAT).Unit
	end

	-- Puts the view at a spot on the track, ready for the ball to appear there
	local function place(index: number)
		at = index
		looking = directionAt(index)
		watched = spots[index].frame.Position + Vector3.new(0, BALL_RADIUS, 0)
		lean = Vector3.zero
		mood = "happy"
	end

	local function appear(index: number)
		state = "popping"
		place(index)
		local spot = spots[index].frame.Position
		ball.popUp(spot, function()
			state = "rolling"
		end, spot.Y)
	end

	local function getReady()
		round += 1
		state = "ready"
		startedAt, falls = nil, 0
		kit.showTray(false)
		if not track then
			local built
			built, spots, finish = RollTrack.build(RollSettings)
			built.Parent = workspace
			track = built
		end
		if not ball then
			ball = kit.newBall(spots[START_SPOT].frame.Position)
			function ball.getMood(): string
				return mood
			end
		end
		ball.hide()
		place(START_SPOT)
		label.Text = "Hold your phone however is comfortable.\nThat will be straight ahead.\nThen tap Go."
		ui.setMode("rollReady")
	end

	local function go()
		if state ~= "ready" then
			return
		end
		state = "settling"
		label.Text = "Hold it there..."
		local this = round
		task.delay(SETTLE_SECONDS, function()
			if round == this and state == "settling" then
				tilt.levelNow(false)
				ui.setMode("rollPlay")
				appear(START_SPOT)
			end
		end)
	end

	local function close()
		if state == "closed" then
			return
		end
		state = "closed"
		round += 1
		ball.hide()
		if track then
			track:Destroy()
			track = nil
		end
		kit.showTray(true)
	end

	local function fall()
		state = "falling"
		mood = "shocked"
		falls += 1
		effects.ballLost()
		effects.buzz()
		ball.later(FALL_SECONDS, function()
			appear(spots[at].safe)
		end)
	end

	local function win()
		state = "won"
		mood = "cheering"
		effects.buzz()
		effects.celebrate(spots[finish].frame.Position)
		local seconds = os.clock() - (startedAt or os.clock())
		local fell = if falls == 0 then "no falls!" elseif falls == 1 then "1 fall" else `{falls} falls`
		label.Text = string.format("You made it!\n%.1f seconds, %s", seconds, fell)
		ui.setMode("rollWon")
	end

	-- Moves `at` to the spot nearest the ball. Only looks nearby, so it can't skip to another part of the track.
	local function follow(position: Vector3)
		local function away(index: number): number
			return ((spots[index].frame.Position - position) * FLAT).Magnitude
		end
		while at < #spots and away(at + 1) < away(at) do
			at += 1
		end
		while at > 1 and away(at - 1) < away(at) do
			at -= 1
		end
	end

	RunService.PreSimulation:Connect(function(deltaTime: number)
		if state == "won" then
			ball.push(Vector3.zero, 3) -- rolls to a stop
			return
		elseif state ~= "rolling" then
			return
		end
		local position = ball.part.Position
		follow(position)
		local spot = spots[at]

		-- The phone tips the ground, as seen from behind the ball
		local wanted = tilt.read() * TILT_READ_FULL / drive.fullTilt
		if wanted.Magnitude > 1 then
			wanted = wanted.Unit
		end
		lean = lean:Lerp(wanted, 1 - math.exp(-drive.smoothing * deltaTime))
		local right = looking:Cross(Vector3.yAxis)
		ball.push(looking * -lean.Z * drive.forward + right * lean.X * drive.sideways, drive.drag)

		local offset = spot.frame:PointToObjectSpace(position)
		mood = if spot.open and math.abs(offset.X) > spot.width / 2 - WORRY then "worried" else "happy"
		if not startedAt and at > START_SPOT + 1 then
			startedAt = os.clock()
		end
		label.Text = if startedAt
			then string.format("%.1f", os.clock() - startedAt)
			else "Tip away to go, back to brake.\nTip left and right to steer."

		if offset.Y < -FALLEN then
			fall()
		elseif at >= finish then
			win()
		end
	end)

	-- Runs after the game's own camera, and only while the track is out
	RunService:BindToRenderStep("RollCamera", Enum.RenderPriority.Camera.Value + 3, function(deltaTime: number)
		local camera = workspace.CurrentCamera
		if not track or not camera then
			return
		end
		if state ~= "falling" then
			local wanted = directionAt(at + math.round(RollSettings.seeAhead / SPOT_GAP))
			looking = (looking:Lerp(wanted, 1 - math.exp(-RollSettings.turnSpeed * deltaTime)) * FLAT).Unit
			if state == "rolling" or state == "won" then
				local position = ball.part.Position
				-- Smooth only up and down, so that seams and little hops don't shake the view
				local height = watched.Y + (position.Y - watched.Y) * (1 - math.exp(-10 * deltaTime))
				watched = Vector3.new(position.X, height, position.Z)
			end
		end
		local seen = if state == "won" then RollSettings.views[1] else view
		if state ~= "ready" and state ~= "settling" then
			ball.part.Transparency = if seen.showBall or state == "falling" then 0 else 1
		end
		-- What's ahead is lower on a slope, so look at the track there and not straight out
		local drop = spots[math.min(at + math.round(seen.ahead / SPOT_GAP), #spots)].frame.Y - spots[at].frame.Y
		local eye = watched - looking * seen.back + Vector3.new(0, seen.up, 0)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = seen.fov
		camera.CFrame = CFrame.lookAt(eye, watched + looking * seen.ahead + Vector3.new(0, drop, 0))
		ball.facing = (eye - ball.part.Position).Unit
	end)

	local function leave()
		close()
		kit.back()
	end
	ui.onlyIn(ui.newBar("RollReadyBar", { { "Menu", leave }, { "Go", go } }), "rollReady")
	local bar, buttons
	bar, buttons = ui.newBar("RollBar", {
		{ "Menu", leave },
		{
			view.name,
			function()
				local views = RollSettings.views
				view = views[table.find(views, view) :: number % #views + 1]
				buttons[2].Text = view.name
			end,
		},
		{
			"Straighten",
			function()
				tilt.levelNow(false)
			end,
		},
	})
	ui.onlyIn(bar, "rollPlay")
	ui.onlyIn(ui.newBar("RollWonBar", { { "Menu", leave }, { "Again", getReady } }), "rollWon")

	return {
		close = close,
		open = function()
			kit.hideBalls()
			phone.prepare(getReady)
		end,
	}
end

return RollTest
