--!strict
-- The paddle game on the player's device. The phone is the paddle: lift as the ball lands, tilt to aim.
--   Bullseye: land in a circle that moves and shrinks. Keep It Up: bounce one ball for as long as you can.

local RunService = game:GetService("RunService")

local PaddleRules = require(script.Parent:WaitForChild("PaddleRules")) :: any
local PaddleScene = require(script.Parent:WaitForChild("PaddleScene")) :: any
local PaddleSettings = require(script.Parent:WaitForChild("PaddleSettings")) :: any
local PaddleUI = require(script.Parent:WaitForChild("PaddleUI")) :: any

local physics, bullseye = PaddleSettings.physics, PaddleSettings.bullseye
local GRAVITY = physics.gravity
local RADIUS = PaddleRules.PADDLE_RADIUS
local CENTER = Vector3.new(0, 60, 0) -- middle of the paddle's top surface
local FALL = 40 -- how far below the paddle a dropped ball is gone
local NEXT_BALL_SECONDS = 0.9
local CAMERA_FOV = 40
local CAMERA_LEAN = 30 -- degrees from straight down, so the height of the ball shows
-- For bounces from this high to this high, the camera eases further over the paddle, or the ball would leave the screen
local HIGH_FROM, HIGH_TO = 45, 75
local HIGH_LEAN, HIGH_BACK = 16, 1.3 -- the lean by then, and how many times further back
local FLAT = Vector3.new(1, 0, 1)

-- before, after: how many seconds either side of the bounce belong to it rather than to its neighbors
-- from: how high the ball was. fall: how fast it came down. used, lean: the lift and tilt it was hit with, which a late swing can still improve
type Hit = { at: number, from: number, fall: number, used: number, lean: Vector3, reported: boolean, judged: boolean, before: number, after: number }

local Client = {}

function Client.start(kit: any): { openMenu: () -> (), close: () -> () }
	local tilt, lift, effects, ui, save = kit.tilt, kit.lift, kit.effects, kit.ui, kit.save
	save.bullseye = save.bullseye or {}
	save.climb = save.climb or {}

	local random = Random.new()
	local ball = kit.newBall(CENTER)
	ball.hide()
	local radius = ball.part.Size.X / 2
	local scene: any = nil
	local roundsPlayed = 0
	local roundsOn: { [string]: number } = {} -- by world, so each one's grounds take turns
	local helpShown = false

	-- "waiting" is for a flat phone, "between" is the pause before the next ball
	local state: "closed" | "menu" | "waiting" | "playing" | "between" | "over" = "closed"
	local world = PaddleSettings.worlds[PaddleSettings.firstWorld]
	local mode = "bullseye"
	local menuCouldPlay = false

	-- The ball
	local position, velocity = CENTER, Vector3.zero
	local cameraRise = 0 -- 0 to 1: how far the camera has moved for high bounces
	local peak = 0 -- highest it has been since the last bounce
	local shown = Vector3.zero -- the tilt the paddle is seen at, which follows the phone smoothly
	local missed = false -- it has dropped past the paddle
	local hit: Hit? = nil

	-- The round
	local score, bounces, hits = 0, 0, 0
	local streak, longest, hearts = 0, 0, 0
	local timings: { number } = {} -- milliseconds after the bounce; negative is early

	-- The circle
	local spot = Vector2.zero
	local staysLeft, freeBounces, circles = 0, 0, 0

	local actions: any = {}
	local view = PaddleUI.build(ui, setmetatable({}, {
		-- The buttons are built before the actions below exist
		__index = function(_, name)
			return function(...)
				actions[name](...)
			end
		end,
	}))

	local function feel(name: string): number
		return PaddleRules.feel(world, name)
	end

	local function pace(): number
		return world.pace * (if mode == "climb" then PaddleRules.climbPace(bounces) else 1)
	end

	-- Seconds until the ball is back at paddle height
	local function secondsToLand(): number
		local height = math.max(position.Y - CENTER.Y - radius, 0)
		return (velocity.Y + math.sqrt(velocity.Y ^ 2 + 2 * GRAVITY * height)) / GRAVITY / pace()
	end

	---------------------------------------------------------------- Score

	local function showScore()
		if mode == "bullseye" then
			view.setBullseye(score, hearts, streak)
		else
			local _, nextUp = PaddleRules.landmarks(score)
			view.setClimb(score, bounces, nextUp)
		end
	end

	local function circleRadius(): number
		return PaddleRules.circleRadius(world, hits)
	end

	local function isGold(): boolean
		return circles % bullseye.goldEvery == 0
	end

	local function drawCircles()
		if mode == "bullseye" then
			scene.setCircle(spot, circleRadius(), isGold())
		else
			scene.setCircle(nil, 0, false)
		end
	end

	local function moveCircle(to: Vector2)
		spot = to
		staysLeft = PaddleRules.hitsToMove(hits)
		freeBounces = world.freeBounces
		circles += 1
	end

	local function finish(reason: string)
		state = "over"
		lift.stop()
		ball.hide()
		effects.ballLost()

		local previous = save[mode][world.id]
		local starsBefore = kit.stars()
		if score > (previous or 0) then
			save[mode][world.id] = score
		end
		local tiltOnly = not tilt.keysUsed
		local ranked = mode == "bullseye" and score > 0
		local result = {
			world = world,
			mode = mode,
			reason = reason,
			score = score,
			count = if mode == "bullseye" then hits else bounces,
			previous = previous,
			longest = longest,
			timings = timings,
			newSkins = kit.newlyUnlockedSkins(starsBefore),
			note = if ranked then "Checking the Top 10..." else nil,
		}
		view.showResult(result)

		local round = roundsPlayed
		task.spawn(function()
			local reply = kit.request("finished", result.world.id, result.mode, result.score, result.count, tiltOnly)
			if not reply then
				warn("The server didn't record this round")
			end
			if ranked and round == roundsPlayed and state == "over" and ui.isShowing("paddleResult") then
				result.note = if not tiltOnly
					then "Not ranked: tilt only."
					elseif not reply or not reply.recorded then "This score couldn't be recorded."
					elseif reply.rank then `You're #{reply.rank} in the {result.world.short} Top 10!`
					else `Not in the {result.world.short} Top 10 yet. Go again!`
				view.showResult(result)
			end
		end)
	end

	---------------------------------------------------------------- Losing a ball or a heart

	local launch: () -> ()

	-- Returns whether the round is over
	local function loseHeart(reason: string): boolean
		hearts -= 1
		streak = 0
		showScore()
		if hearts <= 0 then
			finish(reason)
			return true
		end
		return false
	end

	local function loseBall(reason: string)
		if loseHeart(reason) then
			return
		end
		state = "between"
		view.say(reason, false)
		view.setTiming("")
		ball.hide()
		effects.ballLost()
		if mode == "bullseye" then
			circles -= 1 -- a new ball isn't a new circle, so it mustn't bring the next gold one closer
			moveCircle(Vector2.zero) -- where the new ball comes down
			drawCircles()
		end
		ball.later(NEXT_BALL_SECONDS, launch)
	end

	launch = function()
		missed, hit, peak = false, nil, 0
		position = CENTER + Vector3.new(0, radius, 0)
		velocity = Vector3.new(0, math.sqrt(2 * GRAVITY * feel("startHeight")), 0)
		ball.cancel()
		ball.part.CFrame = CFrame.new(position)
		ball.part.Transparency = 0
		effects.knock(0.5)
		state = "playing"
	end

	---------------------------------------------------------------- Bounces

	-- Speed added to the ball by a phone moving at this speed
	local function boost(speed: number): number
		if speed < physics.slowestLift then
			return 0
		end
		return (1 + feel("bounciness")) * feel("power") * math.min(speed, physics.fullSpeed)
	end

	local function normalOf(lean: Vector3, degrees: number): Vector3
		return (Vector3.yAxis + lean * math.sin(math.rad(degrees))).Unit
	end

	-- The speed a ball leaves the paddle with. Only the paddle decides the direction: however the ball was
	-- drifting before, it's forgotten, or it would seem to have the momentum of a rolling ball.
	local function leaving(fall: number, lean: Vector3, speed: number): Vector3
		local normal = normalOf(lean, feel("maxLean"))
		local into = fall * normal.Y
		local along = normal * into - Vector3.yAxis * fall
		local out = normal * (feel("bounciness") * into + boost(speed)) + along
		local most = math.sqrt(2 * GRAVITY * feel("maxHeight"))
		return if out.Y > most then out * (most / out.Y) else out
	end

	-- Notes how well the lift for a bounce was timed. now: how far to look for it
	local function report(current: Hit, now: number)
		current.reported = true
		lift.noteHit(
			current.at - math.min(physics.hitSeconds, current.before),
			current.at + math.min(physics.hitSeconds, current.after)
		)
		local from = current.at - math.min(physics.watchSeconds, current.before)
		local speed, at = lift.fastest(from, now)
		-- Fastest right at the start means it's the end of the last bounce's lift
		if speed < physics.slowestLift or at - from < 0.03 then
			view.setTiming("No lift")
			return
		end
		local late = at - current.at
		table.insert(timings, late * 1000)
		view.setTiming(
			if math.abs(late) <= physics.perfectSeconds
				then "Perfect timing!"
				elseif late < 0 then "A bit early"
				else "A bit late"
		)
	end

	-- People swing through the ball, so the lift and tilt just after the bounce still count.
	-- The ball is corrected in the air, too soon after the hit to notice.
	local function lateSwing(now: number, leanNow: Vector3)
		local current = hit
		if not current then
			return
		end
		local late = now - current.at
		local lean, used = current.lean, current.used
		-- Easing back toward flat isn't aiming, so that keeps the tilt it was hit with
		local easingOff = leanNow:Dot(lean) > 0 and leanNow.Magnitude <= lean.Magnitude
		if late <= math.min(physics.aimForgiveness, current.after) and not easingOff and leanNow.Magnitude > 0 then
			lean = leanNow
		end
		if late <= math.min(physics.forgiveness, current.after) then
			local speed = lift.fastest(current.at - math.min(physics.forgiveness, current.before), now)
			used = math.max(used, speed)
		end
		if lean ~= current.lean or used ~= current.used then
			velocity += leaving(current.fall, lean, used) - leaving(current.fall, current.lean, current.used)
			current.lean, current.used = lean, used
		end
		if not current.reported and now - current.at >= math.min(physics.watchSeconds, current.after) then
			report(current, now)
		end
	end

	local function landInCircle(distance: number, height: number)
		streak += 1
		longest = math.max(longest, streak)
		local gold = isGold()
		local points, centered = PaddleRules.points({
			distance = distance,
			radius = circleRadius(),
			height = height,
			streak = streak,
			gold = gold,
		})
		score += points
		hits += 1
		freeBounces = 0
		local praise = if gold
			then " Gold!"
			elseif centered then " Dead center!"
			else ""
		if streak % bullseye.heartEvery == 0 and hearts < bullseye.mostHearts then
			hearts += 1
			praise = " Extra heart!"
		end
		view.say(`+{points}{praise}`, true)
		effects.chime(streak)
		staysLeft -= 1
		if staysLeft <= 0 then
			moveCircle(PaddleRules.nextSpot(spot, circleRadius(), hits, random))
		end
	end

	local function landOutside()
		if freeBounces > 0 then
			freeBounces -= 1
			view.say("Follow the bullseye!", nil)
			return
		end
		freeBounces = world.freeBounces -- another chance to get back
		view.say("Outside!", false)
		loseHeart("Too many outside the bullseye.")
	end

	local function bounce(lean: Vector3, now: number)
		local previous = hit
		-- With quick bounces, a lift belongs to whichever bounce it was nearer
		local before = if previous then now - previous.at - previous.after else math.huge
		if previous and not previous.reported then
			report(previous, previous.at + previous.after)
		end
		local speed = lift.fastest(now - math.min(physics.forgiveness, before), now)
		local fall = math.max(-velocity.Y, 0)
		velocity = leaving(fall, lean, speed)
		hit = { at = now, from = position.Y, fall = fall, used = speed, lean = lean, reported = false, judged = false, before = before, after = secondsToLand() / 2 }
		effects.knock(math.clamp(fall / 60, 0.25, 1))
		effects.buzz()

		local height = peak
		peak = 0
		bounces += 1
		if mode == "climb" then
			score += height / PaddleSettings.climb.studsPerMeter
			local passed = PaddleRules.landmarks(score)
			if passed ~= PaddleRules.landmarks(score - height / PaddleSettings.climb.studsPerMeter) then
				view.say(`Higher than {passed}!`, true)
				effects.chime(1)
			elseif bounces % PaddleSettings.climb.speedUpEvery == 0 then
				view.say("Faster!", nil)
			end
		else
			local offset = position - CENTER
			local distance = (Vector2.new(offset.X, offset.Z) - spot).Magnitude
			if distance <= circleRadius() then
				landInCircle(distance, height)
			else
				landOutside()
			end
		end
		if state == "playing" then
			showScore()
			drawCircles()
		end
	end

	RunService.PreSimulation:Connect(function(deltaTime: number)
		if state == "menu" and lift.available() ~= menuCouldPlay and ui.isShowing("menu") then
			actions.menu() -- a phone's sensor can take a moment to report in
		end
		if not scene or (state ~= "playing" and state ~= "between") then
			return
		end
		local now = os.clock()
		local lean = tilt.read() :: Vector3 -- length 0 to 1

		-- The paddle is seen to tilt much further than the ball is steered, so that it clearly follows the phone.
		-- The ball meets the paddle where it's seen, and only the direction it leaves in uses the real steering.
		shown = shown:Lerp(lean, 1 - math.exp(-physics.followSpeed * deltaTime))
		local normal = normalOf(shown, physics.visibleLean)
		local effort = math.clamp(lift.speed() / physics.fullSpeed, 0, 1)
		local upright = CFrame.fromRotationBetweenVectors(Vector3.yAxis, normal)
		scene.move(CFrame.new(CENTER + normal * effort * 2) * upright)
		if state ~= "playing" then
			return
		end

		lateSwing(now, lean)
		local step = deltaTime * pace()
		velocity -= Vector3.new(0, GRAVITY * step, 0)
		velocity -= velocity * FLAT * math.min(physics.sideDrag * step, 1)
		position += velocity * step
		peak = math.max(peak, position.Y - CENTER.Y - radius)

		local gap = (position - CENTER):Dot(normal) - radius
		if not missed and gap <= 0 then
			if ((position - CENTER) * FLAT).Magnitude > RADIUS + radius / 2 then
				missed = true
			elseif velocity:Dot(normal) < 0 then
				position -= Vector3.yAxis * (gap / normal.Y)
				bounce(lean, now)
				if state ~= "playing" then
					return
				end
			end
		end
		ball.part.CFrame = CFrame.new(position)

		if missed and position.Y < CENTER.Y - FALL then
			loseBall("It got away!")
		elseif hit and not hit.judged and now - hit.at > math.min(physics.forgiveness, hit.after) and not missed then
			hit.judged = true -- too late for a lift to save this bounce, so see how high it will go
			local height = position.Y - hit.from + math.max(velocity.Y, 0) ^ 2 / (2 * GRAVITY)
			if height < physics.deadHeight then
				loseBall("It ran out of bounce.")
			end
		end
	end)

	-- Runs after the other cameras, and only while the paddle is out
	RunService:BindToRenderStep("PaddleCamera", Enum.RenderPriority.Camera.Value + 3, function(deltaTime: number)
		local camera = workspace.CurrentCamera
		if not scene or not camera then
			return
		end
		local screen = ui.fullScreenSize()
		local halfTan = math.tan(math.rad(CAMERA_FOV / 2))
		local aspect = screen.X / math.max(screen.Y, 1)
		local distance = math.max(40 / halfTan, (RADIUS + 4) / (halfTan * aspect)) + 15
		local top = position.Y - CENTER.Y + math.max(velocity.Y, 0) ^ 2 / (2 * GRAVITY) -- where this bounce will peak
		if state == "playing" and velocity.Y > 0 then
			local wanted = math.clamp((top - HIGH_FROM) / (HIGH_TO - HIGH_FROM), 0, 1)
			cameraRise += (wanted - cameraRise) * (1 - math.exp(-3 * deltaTime))
		end
		distance *= 1 + (HIGH_BACK - 1) * cameraRise
		local lean = math.rad(CAMERA_LEAN + (HIGH_LEAN - CAMERA_LEAN) * cameraRise)
		local target = CENTER + Vector3.new(0, 11, 1)
		local eye = target + Vector3.new(0, math.cos(lean), math.sin(lean)) * distance
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = CAMERA_FOV
		camera.CFrame = CFrame.lookAt(eye, target, Vector3.new(0, 0, -1))
	end)

	function ball.getMood(): string
		if missed then
			return "shocked"
		elseif velocity.Y > 0 then
			return "cheering"
		elseif mode == "bullseye" and hearts == 1 then
			return "worried"
		end
		return "happy"
	end

	---------------------------------------------------------------- Rounds and menus

	local function putAway()
		kit.phone.cancel()
		lift.stop()
		ball.hide()
		if scene then
			scene.destroy()
			scene = nil
		end
		kit.showTray(true)
	end

	local function startRound()
		if not scene then
			scene = PaddleScene.new(CENTER)
			kit.showTray(false)
		end
		lift.stop()
		ball.hide()
		local played = roundsOn[world.id] or 0
		roundsOn[world.id] = played + 1
		scene.setGround(world.grounds[played % #world.grounds + 1])
		scene.move(CFrame.new(CENTER))
		roundsPlayed += 1
		cameraRise = 0
		shown = Vector3.zero

		score, bounces, hits, streak, longest = 0, 0, 0, 0, 0
		hearts = if mode == "bullseye" then bullseye.hearts else 1
		timings = {}
		circles = 0
		moveCircle(Vector2.zero)
		drawCircles()
		showScore()
		view.setTiming("")
		view.say("Little lift as the ball lands!", nil)

		state = "waiting"
		kit.phone.awaitFlat(function()
			tilt.keysUsed = false
			ui.setMode("paddlePlay")
			lift.listenForSpeed(function()
				kit.send("started", world.id, mode)
				launch()
			end)
		end)
	end

	actions.play = function(worldId: string, newMode: string)
		if not lift.available() then
			return
		end
		world, mode = PaddleRules.getWorld(worldId), newMode
		local isNew = next(save.bullseye) == nil and next(save.climb) == nil and not helpShown
		local function begin()
			kit.phone.prepare(startRound)
		end
		if isNew then
			helpShown = true
			kit.showHelp(begin)
		else
			begin()
		end
	end
	actions.menu = function()
		putAway()
		state = "menu"
		menuCouldPlay = lift.available()
		view.updateMenu(save, menuCouldPlay)
		kit.showMenu()
	end
	actions.restart = startRound
	actions.level = function()
		tilt.levelNow(true)
	end

	kit.setHelp(PaddleUI.HELP)
	local boards = {}
	for _, entry in PaddleSettings.worlds do
		table.insert(boards, {
			id = entry.id,
			tab = entry.short,
			title = `{entry.short} Bullseye Top 10`,
			detail = "Best Bullseye scores. Keep It Up isn't ranked.",
			empty = `Nobody has a Bullseye score on {entry.name} yet. Be the first!`,
			format = function(value: number): string
				return string.format("%d", value)
			end,
			footer = function(): string
				local mine = save.bullseye[entry.id]
				return if mine then `Your best: {mine}` else "You haven't played this one yet"
			end,
		})
	end
	kit.setBoards(boards, function(): number
		return table.find(PaddleSettings.worlds, world) or 1
	end)

	return {
		openMenu = actions.menu,
		close = function()
			putAway()
			state = "closed"
		end,
	}
end

return Client
