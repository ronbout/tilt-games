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
local FLAT = Vector3.new(1, 0, 1)

-- before, after: how many seconds either side of the bounce belong to it rather than to its neighbors
type Hit = { at: number, used: number, normal: Vector3, reported: boolean, judged: boolean, before: number, after: number }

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
	local peak = 0 -- highest it has been since the last bounce
	local missed = false -- it has dropped past the paddle
	local hit: Hit? = nil

	-- The round
	local score, bounces, hits = 0, 0, 0
	local streak, longest, hearts = 0, 0, 0
	local timings: { number } = {} -- milliseconds after the bounce; negative is early

	-- The circle
	local spot, nextSpot = Vector2.zero, Vector2.zero
	local staysLeft, freeBounces, circles = 0, 0, 0
	local justMoved = false

	local actions: any = {}
	local view = PaddleUI.build(ui, setmetatable({}, {
		-- The buttons are built before the actions below exist
		__index = function(_, name)
			return function(...)
				actions[name](...)
			end
		end,
	}))

	local function pace(): number
		return world.pace * (if mode == "climb" then PaddleRules.climbPace(bounces) else 1)
	end

	-- Seconds of the ball's own time until it's back at paddle height
	local function timeToLand(): number
		local height = math.max(position.Y - CENTER.Y - radius, 0)
		return (velocity.Y + math.sqrt(velocity.Y ^ 2 + 2 * GRAVITY * height)) / GRAVITY
	end

	local function secondsToLand(): number
		return timeToLand() / pace()
	end

	local function landingSpot(): Vector2
		local drift = (1 - math.exp(-physics.sideDrag * timeToLand())) / physics.sideDrag
		local offset = position - CENTER + velocity * drift
		return Vector2.new(offset.X, offset.Z)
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
		if mode ~= "bullseye" then
			scene.setCircle(nil, 0, false)
			scene.setNextCircle(nil, 0)
			return
		end
		scene.setCircle(spot, circleRadius(), isGold())
		scene.setNextCircle(if staysLeft <= 1 then nextSpot else nil, circleRadius())
	end

	local function moveCircle(to: Vector2)
		spot = to
		nextSpot = PaddleRules.nextSpot(spot, circleRadius(), hits, random)
		staysLeft = PaddleRules.hitsToMove(hits)
		freeBounces = world.freeBounces
		circles += 1
		justMoved = true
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
			newSkin = kit.newlyUnlockedSkin(starsBefore),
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
		scene.setLanding(nil, 0)
		if mode == "bullseye" then
			circles -= 1 -- a new ball isn't a new circle, so it mustn't bring the next gold one closer
			moveCircle(Vector2.zero) -- where the new ball comes down
			justMoved = false
			drawCircles()
		end
		ball.later(NEXT_BALL_SECONDS, launch)
	end

	launch = function()
		missed, hit, peak = false, nil, 0
		position = CENTER + Vector3.new(0, radius, 0)
		velocity = Vector3.new(0, math.sqrt(2 * GRAVITY * physics.startHeight), 0)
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
		return (1 + physics.bounciness) * physics.power * math.min(speed, physics.fullSpeed)
	end

	local function limitHeight()
		local most = math.sqrt(2 * GRAVITY * physics.maxHeight)
		if velocity.Y > most then
			velocity *= most / velocity.Y
		end
	end

	-- Notes how well the lift for a bounce was timed. now: how far to look for it
	local function report(current: Hit, now: number)
		current.reported = true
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

	-- A lift just after the bounce still counts, by speeding the ball up in the air
	local function lateLift(now: number)
		local current = hit
		if not current then
			return
		end
		if now - current.at <= math.min(physics.forgiveness, current.after) then
			local speed = lift.fastest(current.at - math.min(physics.forgiveness, current.before), now)
			local extra = boost(speed) - boost(current.used)
			if extra > 0 then
				velocity += current.normal * extra
				current.used = speed
				limitHeight()
			end
		end
		if not current.reported and now - current.at >= math.min(physics.watchSeconds, current.after) then
			report(current, now)
		end
	end

	local function landInCircle(distance: number, height: number)
		streak += 1
		longest = math.max(longest, streak)
		local gold = isGold()
		local direct = justMoved and circles > 1
		local points, centered = PaddleRules.points({
			distance = distance,
			radius = circleRadius(),
			height = height,
			streak = streak,
			gold = gold,
			direct = direct,
		})
		score += points
		hits += 1
		justMoved = false
		freeBounces = 0
		local praise = if gold
			then " Gold!"
			elseif centered then " Dead center!"
			elseif direct then " Straight there!"
			else ""
		if streak % bullseye.heartEvery == 0 and hearts < bullseye.mostHearts then
			hearts += 1
			praise = " Extra heart!"
		end
		view.say(`+{points}{praise}`, true)
		scene.flash(true)
		effects.chime(streak)
		staysLeft -= 1
		if staysLeft <= 0 then
			moveCircle(nextSpot)
		end
	end

	local function landOutside()
		justMoved = false
		if freeBounces > 0 then
			freeBounces -= 1
			view.say("Follow the circle!", nil)
			return
		end
		freeBounces = world.freeBounces -- another chance to get back
		scene.flash(false)
		view.say("Outside!", false)
		loseHeart("Too many outside the circle.")
	end

	local function bounce(normal: Vector3, now: number)
		local previous = hit
		-- With quick bounces, a lift belongs to whichever bounce it was nearer
		local before = if previous then now - previous.at - previous.after else math.huge
		if previous and not previous.reported then
			report(previous, previous.at + previous.after)
		end
		local speed = lift.fastest(now - math.min(physics.forgiveness, before), now)
		local into = -velocity:Dot(normal)
		local sideways = velocity + normal * into
		velocity = normal * (physics.bounciness * into + boost(speed)) + sideways * (1 - physics.grip)
		limitHeight()
		hit = { at = now, used = speed, normal = normal, reported = false, judged = false, before = before, after = secondsToLand() / 2 }
		effects.knock(math.clamp(into / 60, 0.25, 1))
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
		local lean = (tilt.read() :: Vector3) * math.sin(math.rad(physics.maxLean))
		local normal = (Vector3.yAxis + lean).Unit

		-- The paddle shows the tilt and nudges up with the lift
		local effort = math.clamp(lift.speed() / physics.fullSpeed, 0, 1)
		local upright = CFrame.fromRotationBetweenVectors(Vector3.yAxis, normal)
		scene.move(CFrame.new(CENTER + normal * effort * 2) * upright)
		if state ~= "playing" then
			return
		end

		lateLift(now)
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
				position -= normal * gap
				bounce(normal, now)
				if state ~= "playing" then
					return
				end
			end
		end
		ball.part.CFrame = CFrame.new(position)

		-- A ring where the ball will land, closing in until the moment to lift
		local landing = landingSpot()
		local onPaddle = not missed and landing.Magnitude < RADIUS + 1
		scene.setLanding(if onPaddle then landing else nil, radius + secondsToLand() * 5)

		if missed and position.Y < CENTER.Y - FALL then
			loseBall("It got away!")
		elseif hit and not hit.judged and now - hit.at > math.min(physics.forgiveness, hit.after) and not missed then
			hit.judged = true -- too late for a lift to save this bounce, so see how high it will go
			local height = position.Y - CENTER.Y - radius + math.max(velocity.Y, 0) ^ 2 / (2 * GRAVITY)
			if height < physics.deadHeight then
				loseBall("It ran out of bounce.")
			end
		end
	end)

	-- Runs after the other cameras, and only while the paddle is out
	RunService:BindToRenderStep("PaddleCamera", Enum.RenderPriority.Camera.Value + 3, function()
		local camera = workspace.CurrentCamera
		if not scene or not camera then
			return
		end
		local screen = ui.fullScreenSize()
		local halfTan = math.tan(math.rad(CAMERA_FOV / 2))
		local aspect = screen.X / math.max(screen.Y, 1)
		local distance = math.max(40 / halfTan, (RADIUS + 4) / (halfTan * aspect)) + 15
		local lean = math.rad(CAMERA_LEAN)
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
		scene.setLanding(nil, 0)
		roundsPlayed += 1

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
			lift.listen(function() end) -- only the live speed is needed
			ui.setMode("paddlePlay")
			kit.send("started", world.id, mode)
			launch()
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
