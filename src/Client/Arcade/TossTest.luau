--!strict
-- PROTOTYPE. Can phones feel a quick lift well enough to toss a ball with it?
-- Measures five lifts and some wobbling, shows the numbers, then lets the player toss the ball.
-- Remove this, and its few lines in the Arcade script, once a real toss game exists.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local shared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arcade")
local LiftDetector = require(shared:WaitForChild("LiftDetector")) :: any

local LIFTS = 5
local STILL_SECONDS = 1.5
local WOBBLE_SECONDS = 6
local GRIP = "Keep both hands on the phone!"

-- How a lift becomes a toss
local FULL_SPEED = 1.6 -- m/s; lifting harder than this gains nothing, so nobody needs to
local MIN_HEIGHT, MAX_HEIGHT = 12, 70 -- studs
local MIN_AIR, MAX_AIR = 0.6, 1.1 -- seconds

local TossTest = {}

-- Studio has no sensors, so tests can set a FakeAcceleration attribute on Workspace
local function fakeAcceleration(): Vector3?
	return if RunService:IsStudio() then workspace:GetAttribute("FakeAcceleration") :: Vector3? else nil
end

local function readAcceleration(): Vector3
	return fakeAcceleration() or UserInputService:GetDeviceAcceleration().Position
end

-- kit: { ui, effects, tilt, newBall(position), hideBalls(), back() }
function TossTest.new(kit: any)
	local ui, effects, tilt = kit.ui, kit.effects, kit.tilt
	local colors = ui.colors

	local floor = workspace:WaitForChild("Arena"):WaitForChild("Floor") :: BasePart
	local pad = Vector3.new(floor.Position.X, 0, floor.Position.Z)
	local ball: any = nil
	local detector: any = nil
	local visit = 0 -- changes when the player leaves or starts over, which ends the old test
	local onPush: ((push: any) -> ())? = nil
	local inAir = false
	local sensorEvents = 0

	-- Screens
	local panel = ui.newLabel("TossPanel", "", 17, Enum.Font.GothamMedium, ui.gui)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.42)
	panel.Size = UDim2.new(1, -32, 0, 330)
	panel.BackgroundColor3 = colors.background
	panel.BackgroundTransparency = 0.08
	panel.RichText = true
	ui.round(panel, 14)
	ui.onlyIn(panel, "tossGuide", "tossNumbers")

	local score = ui.newLabel("TossScore", "", 24, Enum.Font.GothamBold, ui.gui)
	score.Position = UDim2.fromOffset(12, 6)
	score.Size = UDim2.new(1, -24, 0, 64)
	score.TextStrokeTransparency = 0.4
	ui.onlyIn(score, "tossPlay")

	local function leave()
		visit += 1
		onPush = nil
		detector = nil
		if ball then
			ball.hide()
		end
		kit.back()
	end

	local function guide(title: string, detail: string)
		panel.Text = `<b><font size="22">{title}</font></b>\n\n{detail}`
		ui.setMode("tossGuide")
	end

	-- The ball flies straight up at the camera and lands back where it was
	local function toss(speed: number)
		inAir = true
		local strength = math.clamp(
			(speed - LiftDetector.LIFT_SPEED) / (FULL_SPEED - LiftDetector.LIFT_SPEED),
			0,
			1
		)
		local height = MIN_HEIGHT + (MAX_HEIGHT - MIN_HEIGHT) * strength
		local seconds = MIN_AIR + (MAX_AIR - MIN_AIR) * strength
		local levels = if strength < 0.33 then 1 elseif strength < 0.67 then 2 else 3
		score.Text = string.format("%s toss!\n%.2f m/s", ({ "Small", "Medium", "BIG" })[levels], speed)
		effects.buzz()
		effects.ballAppears(pad)
		local rest = ball.part.Size.X / 2 + 0.05
		local now, startedAt = visit, os.clock()
		task.spawn(function()
			while visit == now do
				local t = (os.clock() - startedAt) / seconds
				if t >= 1 then
					break
				end
				ball.part.CFrame = CFrame.new(pad.X, rest + 4 * height * t * (1 - t), pad.Z)
				RunService.PreRender:Wait()
			end
			if visit == now then
				ball.part.CFrame = CFrame.new(pad.X, rest, pad.Z)
				effects.ballDrops()
				effects.buzz()
				inAir = false
			end
		end)
	end

	local function play()
		visit += 1
		local now = visit
		score.Text = `Quick little lift!\n{GRIP}`
		ui.setMode("tossPlay")
		ball = ball or kit.newBall(pad + Vector3.new(0, 3, 0))
		onPush = nil
		inAir = false
		ball.popUp(pad, function()
			ball.part.Anchored = true -- tossed by code, not by physics
			if visit ~= now then
				return
			end
			onPush = function(push: any)
				if not inAir and LiftDetector.isLift(push) then
					toss(push.speed)
				end
			end
		end)
	end

	local function average(readings: { Vector3 }): Vector3
		local sum = Vector3.zero
		for _, reading in readings do
			sum += reading
		end
		return sum / #readings
	end

	-- Averages the sensors while the phone is still. Returns nil if they aren't reporting or it moved.
	local function readStill(now: number): (Vector3?, Vector3?, number)
		local accelerations: { Vector3 }, gravities: { Vector3 } = {}, {}
		local startedAt = os.clock()
		sensorEvents = 0
		while visit == now and os.clock() - startedAt < STILL_SECONDS do
			table.insert(accelerations, readAcceleration())
			table.insert(gravities, tilt.gravity())
			RunService.PreSimulation:Wait()
		end
		local rate = sensorEvents / (os.clock() - startedAt)
		local rest, gravity = average(accelerations), average(gravities)
		if gravity.Magnitude < 0.01 then
			return nil, nil, rate
		end
		local unit = if rest.Magnitude > 0.5 then rest.Magnitude elseif gravity.Magnitude > 5 then 9.81 else 1
		for _, reading in accelerations do
			if (reading - rest).Magnitude / unit > 0.15 then
				return nil, nil, rate
			end
		end
		return rest, gravity, rate
	end

	local function signed(v: Vector3): string
		return string.format("%.2f, %.2f, %.2f", v.X, v.Y, v.Z)
	end

	local function measure()
		visit += 1
		local now = visit
		onPush = nil
		detector = nil
		kit.hideBalls()

		local rest: Vector3?, gravity: Vector3?, rate = nil, nil, 0
		guide("Toss test", `Hold your phone flat and still...\n\n{GRIP}`)
		task.wait(1)
		for _ = 1, 8 do
			if visit ~= now then
				return
			end
			rest, gravity, rate = readStill(now)
			if visit ~= now then
				return
			end
			if rest then
				break
			end
			guide("Toss test", "A bit stiller, please. Rest your elbows if you like.")
		end
		if not rest or not gravity then
			guide("No luck", "Couldn't get a steady reading from this phone's motion sensor.\n\nPlease tell us which phone it is!")
			return
		end

		local found = LiftDetector.new(rest, gravity)
		detector = found

		-- Five lifts. Either direction counts, because the phone's idea of "up" may be backwards.
		local lifts: { any } = {}
		local waitingForLift = false
		onPush = function(push: any)
			if waitingForLift and push.speed >= 0.35 then
				waitingForLift = false
				table.insert(lifts, push)
				effects.buzz()
				effects.ballAppears(pad)
			end
		end
		for number = 1, LIFTS do
			guide(
				`Lift {number} of {LIFTS}`,
				`Give the phone one quick little lift, about the height of a mug.\n\nThen lower it slowly.\n\n{GRIP}`
			)
			waitingForLift = true
			while visit == now and waitingForLift do
				task.wait()
			end
			if visit ~= now then
				return
			end
			guide("Got it!", "Lower it slowly...")
			task.wait(1.6)
		end

		local ups = 0
		local speeds, peaks, times = {}, {}, {}
		for index, push in lifts do
			ups += if push.up then 1 else 0
			speeds[index] = string.format("%.2f", push.speed)
			peaks[index] = string.format("%.1f", push.peak)
			times[index] = string.format("%.2f", push.seconds)
		end
		local guessed = found.direction
		if ups <= LIFTS / 2 then
			found.direction = -found.direction
		end

		-- Ordinary tilting must not count as a lift
		local falseLifts, fastest = 0, 0
		onPush = function(push: any)
			if push.up then
				fastest = math.max(fastest, push.speed)
			end
			if LiftDetector.isLift(push) then
				falseLifts += 1
			end
		end
		guide("Now tilt around", "Steer an imaginary ball for a few seconds, like in the mazes.\n\nDon't lift this time.")
		task.wait(WOBBLE_SECONDS)
		if visit ~= now then
			return
		end
		onPush = nil

		local size = ui.fullScreenSize()
		panel.Text = table.concat({
			'<b><font size="22">Your numbers</font></b>',
			"Please screenshot this!",
			"",
			`<b>Still:</b> {signed(rest)}`,
			`<b>Gravity:</b> {signed(gravity)}`,
			`<b>Lift speeds:</b> {table.concat(speeds, "  ")}`,
			`<b>Push:</b> {table.concat(peaks, "  ")}`,
			`<b>Seconds:</b> {table.concat(times, "  ")}`,
			`<b>Felt as up:</b> {ups} of {LIFTS} (guess {guessed})`,
			string.format("<b>Tilting:</b> %d false lifts, fastest %.2f", falseLifts, fastest),
			string.format("<b>Sensor:</b> %d per second, screen %dx%d", rate, size.X, size.Y),
		}, "\n")
		ui.setMode("tossNumbers")
	end

	ui.onlyIn(ui.newBar("TossGuideBar", { { "Menu", leave } }), "tossGuide")
	ui.onlyIn(
		ui.newBar("TossNumbersBar", { { "Menu", leave }, { "Redo", measure }, { "Toss the ball", play } }),
		"tossNumbers"
	)
	ui.onlyIn(
		ui.newBar("TossPlayBar", {
			{ "Menu", leave },
			{
				"My numbers",
				function()
					visit += 1
					onPush = nil
					ball.hide()
					ui.setMode("tossNumbers")
				end,
			},
		}),
		"tossPlay"
	)

	local row = ui.newMenuRow("TossTest", 99, 44)
	local button = ui.newButton("Open", "Toss Test (experiment)", row, function()
		if UserInputService.AccelerometerEnabled or fakeAcceleration() then
			measure()
		else
			guide("Phones and tablets only", "This device doesn't have a motion sensor we can use.")
		end
	end)
	button.Size = UDim2.fromScale(1, 1)

	-- Also keeps the sensor awake on phones that only run it while something is listening
	UserInputService.DeviceAccelerationChanged:Connect(function()
		sensorEvents += 1
	end)

	RunService.PreSimulation:Connect(function()
		if not detector then
			return
		end
		local push = detector.feed(os.clock(), readAcceleration(), tilt.gravity())
		if push and onPush then
			onPush(push)
		end
	end)
end

return TossTest
