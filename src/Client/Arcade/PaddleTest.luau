--!strict
-- PROTOTYPE. The phone is a paddle: lift as the ball lands to keep it bouncing, tilt to aim it.
-- Finds out whether lifts can be timed well enough for paddle games, and shows the numbers.
-- Remove this, and its few lines in the Arcade script, once a real paddle game exists.

local RunService = game:GetService("RunService")

-- Tuning
local GRAVITY = 60 -- studs/s^2, before a world's pace
local BOUNCINESS = 0.75 -- 1 would bounce forever without a lift
local PADDLE_POWER = 15.5 -- studs/s of paddle for each m/s of phone
local FULL_SPEED = 0.85 -- m/s; lifting harder than this gains nothing, so nobody needs to
local SLOWEST_LIFT = 0.12 -- m/s; less than this is just an unsteady hand
local FORGIVENESS = 0.15 -- seconds early or late that a lift still counts in full
local WATCH_SECONDS = 0.35 -- how far either side of a bounce to look when reporting the timing
local MAX_LEAN_DEGREES = 7 -- paddle angle at full tilt
local SIDE_DRAG = 0.5 -- slows sideways drifting
local START_HEIGHT, MAX_HEIGHT = 20, 45 -- studs
local DEAD_HEIGHT = 2 -- lower bounces than this end the round
local PADDLE_RADIUS = 14
local PADDLE_TOP = 10
local CAMERA_FOV = 40
local CAMERA_LEAN = 30 -- degrees from straight down, so the height of the ball shows

-- Pace speeds up everything about the ball, so bounces are the same height but quicker. Gravity grows with
-- pace squared. These match the real worlds if the 3 stud ball is a 40 mm table tennis ball (Earth is
-- 735 studs/s^2). At pace 1, as first tried, gravity was half the Moon's and felt like slow motion.
local WORLDS = {
	{ name = "Moonwalk", level = "Beginner", about = "Slow, floaty bounces", pace = 1.42 },
	{ name = "Mission to Mars", level = "Normal", about = "A quicker beat. Start here!", pace = 2.15 },
	{ name = "Down to Earth", level = "Master", about = "Real gravity, real reflexes", pace = 3.5 },
}
local FIRST_WORLD = 2 -- the one outlined until the player picks another

local PADDLE_COLOR = Color3.fromRGB(150, 24, 36)
local HIT_COLOR = Color3.fromRGB(255, 214, 90)
local FLAT = Vector3.new(1, 0, 1)

-- before, after: how many seconds either side of the bounce belong to it rather than to its neighbors
type Hit = { at: number, used: number, normal: Vector3, reported: boolean, judged: boolean, before: number, after: number }

local PaddleTest = {}

-- kit: { ui, effects, tilt, lift, phone, newBall(position), hideBalls(), back() }
function PaddleTest.new(kit: any): { open: () -> (), close: () -> () }
	local ui, effects, tilt, lift, phone = kit.ui, kit.effects, kit.tilt, kit.lift, kit.phone

	local floor = workspace:WaitForChild("Arena"):WaitForChild("Floor") :: BasePart
	local center = Vector3.new(floor.Position.X, PADDLE_TOP, floor.Position.Z)

	local ball: any = nil
	local paddle: Part? = nil
	local marker: Part? = nil
	local radius = 1.5
	local state: "closed" | "waiting" | "playing" | "over" = "closed"
	local position, velocity = center, Vector3.zero
	local world = FIRST_WORLD
	local bounces = 0
	local best: { [number]: number } = {} -- most bounces on each world
	local missed = false -- it has dropped past the paddle
	local hit: Hit? = nil
	local lastTiming = ""
	local speeds: { number } = {} -- the lift at each bounce, m/s
	local timings: { number } = {} -- milliseconds after the bounce; negative is early

	local function newDisc(name: string, across: number, thick: number, color: Color3): Part
		local disc = Instance.new("Part")
		disc.Name = name
		disc.Shape = Enum.PartType.Cylinder
		disc.Anchored = true
		disc.CanCollide = false
		disc.CanQuery = false
		disc.CanTouch = false
		disc.Size = Vector3.new(thick, across, across)
		disc.Color = color
		disc.Material = Enum.Material.SmoothPlastic
		disc.Parent = workspace
		return disc
	end

	local label = ui.newLabel("PaddleStatus", "", 20, Enum.Font.GothamBold, ui.gui)
	label.Position = UDim2.fromOffset(12, 4)
	label.Size = UDim2.new(1, -24, 0, 56)
	label.TextStrokeTransparency = 0.4
	ui.onlyIn(label, "paddlePlay")

	local panel = ui.newLabel("PaddlePanel", "", 17, Enum.Font.GothamMedium, ui.gui)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.42)
	panel.Size = UDim2.new(1, -32, 0, 300)
	panel.BackgroundColor3 = ui.colors.background
	panel.BackgroundTransparency = 0.08
	panel.RichText = true
	ui.round(panel, 14)
	ui.onlyIn(panel, "paddleOver")

	local function close()
		state = "closed"
		lift.stop()
		phone.cancel()
		if ball then
			ball.hide()
		end
		if paddle then
			paddle:Destroy()
			paddle = nil
		end
		if marker then
			marker:Destroy()
			marker = nil
		end
	end

	local function start()
		state = "waiting"
		paddle = paddle or newDisc("Paddle", PADDLE_RADIUS * 2, 0.8, PADDLE_COLOR)
		marker = marker or newDisc("Marker", 3, 0.1, Color3.new(1, 1, 1))
		ball = ball or kit.newBall(center + Vector3.new(0, 5, 0))
		radius = ball.part.Size.X / 2
		function ball.getMood(): string
			return if missed then "shocked" elseif velocity.Y > 0 then "cheering" else "happy"
		end
		ball.hide()
		phone.awaitFlat(function()
			ui.setMode("paddlePlay")
			lift.listen(function() end) -- only the live speed is needed
			bounces, missed, hit, lastTiming = 0, false, nil, ""
			speeds, timings = {}, {}
			position = center + Vector3.new(0, radius, 0)
			velocity = Vector3.new(0, math.sqrt(2 * GRAVITY * START_HEIGHT), 0)
			ball.cancel()
			ball.part.CFrame = CFrame.new(position)
			ball.part.Transparency = 0
			effects.ballAppears(center)
			state = "playing"
		end)
	end

	local function list(numbers: { number }, format: string): string
		local texts = {}
		for index = math.max(1, #numbers - 5), #numbers do
			table.insert(texts, string.format(format, numbers[index]))
		end
		return if #texts > 0 then table.concat(texts, "  ") else "none"
	end

	local function finish(reason: string)
		state = "over"
		lift.stop()
		ball.hide()
		effects.ballLost()
		best[world] = math.max(best[world] or 0, bounces)
		local total, size = 0, 0
		for _, timing in timings do
			total += timing
			size += math.abs(timing)
		end
		local count = math.max(#timings, 1)
		panel.Text = table.concat({
			`<b><font size="22">{bounces} bounces</font></b>`,
			`{reason}\n{WORLDS[world].name} best: {best[world]}`,
			"",
			`<b>Last lifts:</b> {list(speeds, "%.2f")}`,
			`<b>Timing:</b> {list(timings, "%+.0f")}`,
			string.format("<b>Average:</b> %+.0f ms, off by %.0f ms", total / count, size / count),
			`<b>Bounces with a lift:</b> {#timings} of {bounces}`,
			"",
			"Minus is early, plus is late.",
		}, "\n")
		ui.setMode("paddleOver")
	end

	-- Speed added to the ball by a phone moving at this speed
	local function boost(speed: number): number
		if speed < SLOWEST_LIFT then
			return 0
		end
		return (1 + BOUNCINESS) * PADDLE_POWER * math.min(speed, FULL_SPEED)
	end

	local function limitHeight()
		local most = math.sqrt(2 * GRAVITY * MAX_HEIGHT)
		if velocity.Y > most then
			velocity *= most / velocity.Y
		end
	end

	-- Seconds until the ball is back at paddle height
	local function secondsToLand(): number
		local height = math.max(position.Y - PADDLE_TOP - radius, 0)
		return (velocity.Y + math.sqrt(velocity.Y ^ 2 + 2 * GRAVITY * height)) / GRAVITY / WORLDS[world].pace
	end

	-- Notes how well the lift for a bounce was timed. now: how far to look for it
	local function report(current: Hit, now: number)
		current.reported = true
		local from = current.at - math.min(WATCH_SECONDS, current.before)
		local speed, at = lift.fastest(from, now)
		-- Fastest right at the start means it's the end of the last bounce's lift
		if speed < SLOWEST_LIFT or at - from < 0.03 then
			table.insert(speeds, 0)
			lastTiming = "No lift"
			return
		end
		local late = (at - current.at) * 1000
		table.insert(speeds, speed)
		table.insert(timings, late)
		lastTiming = if math.abs(late) <= 60 then "Perfect!" elseif late < 0 then "A bit early" else "A bit late"
	end

	-- A lift just after the bounce still counts, by speeding the ball up in the air
	local function lateLift(now: number)
		local current = hit
		if not current then
			return
		end
		if now - current.at <= math.min(FORGIVENESS, current.after) then
			local speed = lift.fastest(current.at - math.min(FORGIVENESS, current.before), now)
			local extra = boost(speed) - boost(current.used)
			if extra > 0 then
				velocity += current.normal * extra
				current.used = speed
				limitHeight()
			end
		end
		if not current.reported and now - current.at >= math.min(WATCH_SECONDS, current.after) then
			report(current, now)
		end
	end

	local function bounce(normal: Vector3, now: number)
		local previous = hit
		-- With quick bounces, a lift belongs to whichever bounce it was nearer
		local before = if previous then now - previous.at - previous.after else math.huge
		if previous and not previous.reported then
			report(previous, previous.at + previous.after)
		end
		local speed = lift.fastest(now - math.min(FORGIVENESS, before), now)
		local into = -velocity:Dot(normal)
		velocity += normal * ((1 + BOUNCINESS) * into + boost(speed))
		limitHeight()
		hit = { at = now, used = speed, normal = normal, reported = false, judged = false, before = before, after = secondsToLand() / 2 }
		bounces += 1
		effects.ballDrops()
		effects.buzz()
	end

	RunService.PreSimulation:Connect(function(deltaTime: number)
		local board, spot = paddle, marker
		if state ~= "playing" or not board or not spot then
			return
		end
		local now = os.clock()
		local lean = (tilt.read() :: Vector3) * math.sin(math.rad(MAX_LEAN_DEGREES))
		local normal = (Vector3.yAxis + lean).Unit
		lateLift(now)

		local step = deltaTime * WORLDS[world].pace
		velocity -= Vector3.new(0, GRAVITY * step, 0)
		velocity -= velocity * FLAT * math.min(SIDE_DRAG * step, 1)
		position += velocity * step

		local gap = (position - center):Dot(normal) - radius
		if not missed and gap <= 0 then
			if ((position - center) * FLAT).Magnitude > PADDLE_RADIUS + radius / 2 then
				missed = true
			elseif velocity:Dot(normal) < 0 then
				position -= normal * gap
				bounce(normal, now)
			end
		end
		ball.part.CFrame = CFrame.new(position)

		-- The paddle shows the tilt, nudges up and glows with the lift
		local effort = math.clamp(lift.speed() / FULL_SPEED, 0, 1)
		local upright = CFrame.fromRotationBetweenVectors(Vector3.yAxis, normal)
		local onSide = CFrame.Angles(0, 0, math.pi / 2)
		board.CFrame = CFrame.new(center + normal * (effort * 2 - 0.4)) * upright * onSide
		board.Color = PADDLE_COLOR:Lerp(HIT_COLOR, effort)

		-- A circle under the ball, closing in until the moment to lift
		local across = radius * 2 + secondsToLand() * 9
		local under = (position - center) * FLAT
		local onPaddle = center + under - Vector3.yAxis * (under:Dot(normal) / normal.Y)
		spot.Size = Vector3.new(0.1, across, across)
		spot.CFrame = CFrame.new(onPaddle + normal * (effort * 2 + 0.1)) * upright * onSide
		spot.Transparency = if missed or under.Magnitude > PADDLE_RADIUS then 1 else 0.4

		label.Text = if bounces == 0
			then "Little lift as the ball lands!\nKeep both hands on the phone"
			else `{WORLDS[world].name}: {bounces}\n{lastTiming}`

		if missed and position.Y < radius then
			finish("It got away!")
		elseif hit and not hit.judged and now - hit.at > math.min(FORGIVENESS, hit.after) and not missed then
			hit.judged = true -- too late for a lift to save this bounce, so see how high it will go
			local height = position.Y - PADDLE_TOP - radius + math.max(velocity.Y, 0) ^ 2 / (2 * GRAVITY)
			if height < DEAD_HEIGHT then
				finish("It ran out of bounce.")
			end
		end
	end)

	-- Runs after the game's own camera, and only while this is open
	RunService:BindToRenderStep("PaddleCamera", Enum.RenderPriority.Camera.Value + 3, function()
		local camera = workspace.CurrentCamera
		if not paddle or not camera then
			return
		end
		local screen = ui.fullScreenSize()
		local halfTan = math.tan(math.rad(CAMERA_FOV / 2))
		local aspect = screen.X / math.max(screen.Y, 1)
		local distance = math.max(40 / halfTan, (PADDLE_RADIUS + 5) / (halfTan * aspect)) + 15
		local lean = math.rad(CAMERA_LEAN)
		local target = center + Vector3.new(0, 8, 0)
		local eye = target + Vector3.new(0, math.cos(lean), math.sin(lean)) * distance
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = CAMERA_FOV
		camera.CFrame = CFrame.lookAt(eye, target, Vector3.new(0, 0, -1))
	end)

	local function leave()
		close()
		kit.back()
	end
	local function level()
		tilt.levelNow(true)
	end
	ui.onlyIn(ui.newBar("PaddleBar", { { "Menu", leave }, { "Restart", start }, { "Level", level } }), "paddlePlay")

	-- The level picker: one card for each world
	local cards = Instance.new("Frame")
	cards.Name = "PaddleWorlds"
	cards.AnchorPoint = Vector2.new(0.5, 0.5)
	cards.Position = UDim2.new(0.5, 0, 0.5, -30)
	cards.Size = UDim2.new(1, -32, 0, 366)
	cards.BackgroundColor3 = ui.colors.background
	cards.BackgroundTransparency = 0.08
	cards.Parent = ui.gui
	ui.round(cards, 14)
	local widest = Instance.new("UISizeConstraint")
	widest.MaxSize = Vector2.new(480, math.huge)
	widest.Parent = cards
	ui.onlyIn(cards, "paddleWorlds")
	local title = ui.newLabel("Title", "Pick your gravity", 24, Enum.Font.GothamBold, cards)
	title.Position = UDim2.fromOffset(12, 14)
	title.Size = UDim2.new(1, -24, 0, 30)

	local worldCards: { { button: TextButton, outline: UIStroke } } = {}
	for index in WORLDS do
		local button = ui.newButton("World" .. index, "", cards, function()
			world = index
			start()
		end)
		button.Position = UDim2.fromOffset(14, 58 + (index - 1) * 100)
		button.Size = UDim2.new(1, -28, 0, 90)
		button.RichText = true
		local outline = Instance.new("UIStroke")
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outline.Color = ui.colors.gold
		outline.Thickness = 3
		outline.Parent = button
		worldCards[index] = { button = button, outline = outline }
	end

	local function showWorlds()
		for index, card in worldCards do
			local entry = WORLDS[index]
			local record = if best[index] then `   Best: {best[index]}` else ""
			card.button.Text = `<font size="20">{entry.name}</font>\n{entry.level}{record}\n`
				.. `<font size="14" face="GothamMedium">{entry.about}</font>`
			card.outline.Enabled = index == world
		end
		ui.setMode("paddleWorlds")
	end
	ui.onlyIn(ui.newBar("PaddleWorldsBar", { { "Menu", leave } }), "paddleWorlds")

	local overBar = ui.newBar("PaddleOverBar", { { "Menu", leave }, { "Worlds", showWorlds }, { "Again", start } })
	ui.onlyIn(overBar, "paddleOver")

	return {
		close = close,
		open = function()
			kit.hideBalls()
			phone.prepare(showWorlds)
		end,
	}
end

return PaddleTest
