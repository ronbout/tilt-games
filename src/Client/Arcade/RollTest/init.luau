--!strict
-- PROTOTYPE. Rolling down a track, alone, against a computer's ball that bumps back, or against the ghost of the
-- player's own best run, seen from behind the ball or from the ball itself. Remove this, and its few lines in the Arcade script, once a real game replaces it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RollCheckpoint = require(script:WaitForChild("RollCheckpoint")) :: any
local RollGhost = require(script:WaitForChild("RollGhost")) :: any
local RollRecording = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arcade"):WaitForChild("RollRecording")) :: any
local RollRival = require(script:WaitForChild("RollRival")) :: any
local RollSettings = require(script:WaitForChild("RollSettings")) :: any
local RollSounds = require(script:WaitForChild("RollSounds")) :: any
local RollTrack = require(script:WaitForChild("RollTrack")) :: any
local RollWorld = require(script:WaitForChild("RollWorld")) :: any
local TiltPicture = require(script:WaitForChild("TiltPicture")) :: any

local FLAT = Vector3.new(1, 0, 1)
local TILT_READ_FULL = 25 -- degrees at which tilt.read() gives its most
local SETTLE_SECONDS = 0.6 -- for the phone to steady after the tap on Go, before that angle becomes "straight"
local COUNT_SECONDS = 0.7 -- for each number before a race
local FALLEN = 5 -- how far below the track a ball is lost
local BESIDE_TRACK = 2.5 -- how far past a rail a ball is lost, where the ground is close
local PAST_END = 2 -- how far behind the start or past the end a ball is lost
local SUNK = 0.6 -- a ball this much lower than it would be on the track isn't on it
local STRANDED_SECONDS = 1 -- how long a ball can be off the track, wherever it is, before it's put back
local FALL_SECONDS = 0.8
local BALL_RADIUS = 1.5
local WORRY = 2 -- studs from an open edge at which the ball looks nervous
local START_SPOT = 3
local SPOT_GAP = 3 -- studs between spots on the track
local BESIDE = 2.5 -- how far from the middle each ball starts in a race
local EVEN = 0.05 -- seconds. Anything closer shows as 0.0, so call it a tie
local AHEAD_COLOR, BEHIND_COLOR = Color3.fromRGB(120, 255, 140), Color3.fromRGB(255, 170, 150)
local BUMP_SPEED, HARD_BUMP = 2, 20 -- studs/s. Anything gentler is just touching

type Mode = "Alone" | "Race" | "Ghost"

-- at: the spot on the track nearest the ball. safe: the spot it comes back to. side: which side it starts on. lean: its tilt, smoothed
-- offFor: seconds it has been off the track
type Racer = { ball: any, at: number, safe: number, side: number, lean: Vector3, down: boolean, mood: string, offFor: number, finishedAt: number? }

local RollTest = {}

-- kit: { ui, effects, tilt, phone, newBall(position), newRival(position), otherSkin(), hideBalls(), showTray(shown), back(),
--   reportRoll(step, ...) }
function RollTest.new(kit: any): { open: () -> (), close: () -> () }
	local ui, effects, tilt, phone = kit.ui, kit.effects, kit.tilt, kit.phone
	local drive, race = RollSettings.drive, RollSettings.race

	local me: Racer? = nil
	local rival: Racer? = nil
	local rivalName = ""
	local mode: Mode = "Alone"
	local racing = false -- against the computer's ball, on the wider track

	-- The ghost race. Every run without the computer's ball is recorded, and the best on each track is kept for this visit
	local bests: { [string]: buffer } = {} -- by track
	local layout = 0 -- of the track that's out
	local ghost = RollGhost.new()
	local chased: any = nil -- the recording being raced, or nil
	local showGhost = true
	local recorder: any = nil
	local jumped = false -- the ball was put back since the last frame was recorded
	local along, furthest = 0, 0 -- studs: where the ball last was on the track, and the furthest it has been
	local gapShownAt = 0

	local track: Folder? = nil
	local trackIsWide = false
	local choice = 1 -- which of RollSettings.tracks
	local world: any = nil -- the place round the track
	local sounds: any = nil -- the balls' sounds in that place
	local worldChoice = 0
	local spots: { any } = {}
	local posts: { Vector3 } = {}
	local finish = 0
	local state: "closed" | "ready" | "settling" | "popping" | "counting" | "rolling" | "falling" | "won" = "closed"
	local round = 0 -- changes whenever a delayed step should be dropped
	local view = RollSettings.views[1]
	local looking = -Vector3.zAxis -- which way the view faces, along the ground
	local watched = Vector3.zero -- where the view thinks the ball is
	local startedAt: number? = nil
	local falls = 0
	local arrived = 0 -- how far the camera has come in after the finish, from 0 to 1
	local halfway = false -- whether this roll has got that far
	local closing = 0 -- how fast the balls were coming together, a moment ago
	local touching = false
	local rematchButton: TextButton
	local getReady: () -> ()

	local label = ui.newLabel("RollStatus", "", 20, Enum.Font.GothamBold, ui.gui)
	label.Position = UDim2.fromOffset(12, 4)
	label.Size = UDim2.new(1, -24, 0, 84)
	label.TextStrokeTransparency = 0.4
	ui.onlyIn(label, "rollReady", "rollPlay", "rollWon")

	local gap = ui.newLabel("RollGap", "", 20, Enum.Font.GothamBold, ui.gui)
	gap.Position = UDim2.fromOffset(12, 58)
	gap.Size = UDim2.new(1, -24, 0, 26)
	gap.TextStrokeTransparency = 0.4
	ui.onlyIn(gap, "rollPlay")

	-- Every button says what a tap will do, not how things are now
	local ghostSwitch
	ghostSwitch = ui.newButton("GhostSwitch", "Hide ghost", ui.gui, function()
		showGhost = not showGhost
		ghostSwitch.Text = if showGhost then "Hide ghost" else "Show ghost"
	end)
	ghostSwitch.AnchorPoint = Vector2.new(1, 0)
	ghostSwitch.Position = UDim2.new(1, -12, 0, 90)
	ghostSwitch.Size = UDim2.fromOffset(104, 40)
	ui.onlyIn(ghostSwitch)

	local function nextTrack(): number
		return choice % #RollSettings.tracks + 1
	end
	local trackButton
	trackButton = ui.newButton("RollTrackButton", `Go to {RollSettings.tracks[nextTrack()]}`, ui.gui, function()
		if state == "ready" then
			choice = nextTrack()
			trackButton.Text = `Go to {RollSettings.tracks[nextTrack()]}`
			getReady()
		end
	end)
	trackButton.AnchorPoint = Vector2.new(0.5, 1)
	trackButton.Position = UDim2.new(0.5, 0, 1, -70)
	trackButton.Size = UDim2.fromOffset(180, 44)
	ui.onlyIn(trackButton, "rollReady")

	local picture = TiltPicture.new(ui)
	picture.Position = UDim2.fromScale(0.5, 0.4)
	ui.onlyIn(picture, "rollReady")

	-- The recording of the best run on the chosen track, or nil
	local function bestRun(): any
		local name = RollSettings.tracks[choice]
		local recording = RollRecording.read(bests[name])
		return if recording and recording.track == name and recording.layout == layout then recording else nil
	end

	local function directionAt(index: number): Vector3
		return (spots[math.clamp(index, 1, #spots)].frame.LookVector * FLAT).Unit
	end

	local function newRacer(ball: any, side: number): Racer
		local racer: Racer = { ball = ball, at = 1, safe = 1, side = side, lean = Vector3.zero, down = false, mood = "happy", offFor = 0, finishedAt = nil }
		function ball.getMood(): string
			return racer.mood
		end
		return racer
	end

	-- Puts the view at a spot on the track, ready for the ball to appear there
	local function lookAt(index: number)
		looking = directionAt(index)
		watched = spots[index].frame.Position + Vector3.new(0, BALL_RADIUS, 0)
	end

	local function appear(racer: Racer, index: number, onReady: () -> ())
		racer.at, racer.lean, racer.mood, racer.offFor = index, Vector3.zero, "happy", 0
		local spot = spots[index].frame * Vector3.new(if racing then racer.side * BESIDE else 0, 0, 0)
		racer.ball.popUp(spot, onReady, spot.Y)
	end

	local function buildTrack()
		layout = (require(script.Worlds:WaitForChild(RollSettings.tracks[choice])) :: any).layout
		if track then
			if trackIsWide == racing and worldChoice == choice then
				return
			end
			track:Destroy()
		end
		trackIsWide = racing
		local built
		local place = require(script.Worlds:WaitForChild(RollSettings.tracks[choice])) :: any
		if worldChoice ~= choice then
			if world then
				world.close()
				sounds.close()
			end
			-- The place fits the wider track, and stays the same for both
			local wide, wideSpots = RollTrack.build(place, race.wider)
			wide:Destroy()
			world = RollWorld.open(place, wideSpots)
			sounds = RollSounds.open(place, world.sea, RollTrack.lineEvery(place))
			worldChoice = choice
		end
		built, spots, finish = RollTrack.build(place, if racing then race.wider else 0)
		posts = {}
		for _, part in built:GetChildren() do
			if part.Name == "Post" then
				table.insert(posts, (part :: BasePart).Position)
			end
		end
		built.Parent = workspace
		track = built
	end

	function getReady()
		round += 1
		state = "ready"
		startedAt, falls, halfway, arrived = nil, 0, false, 0
		chased, recorder, jumped, along, furthest = nil, nil, false, 0, 0
		gap.Text = ""
		ghost.hide()
		kit.showTray(false)
		buildTrack()
		me = me or newRacer(kit.newBall(spots[START_SPOT].frame.Position), -1);
		(me :: Racer).ball.hide()
		if rival then
			rival.ball.hide()
		end
		(me :: Racer).at, (me :: Racer).safe = START_SPOT, 1
		lookAt(START_SPOT)
		local best = bestRun()
		local last = if best then string.format("Your ghost is your fastest run: %.1fs", best.seconds) else "Ready? Tap Alone, Race or Ghost."
		label.Text = `{RollSettings.tracks[choice]}\n{last}`
		ui.setMode("rollReady")
	end

	local function startAlone()
		appear(me :: Racer, START_SPOT, function()
			state = "rolling"
		end)
	end

	local function startRace()
		local skin = kit.otherSkin()
		rivalName = skin.name
		rival = rival or newRacer(kit.newRival(spots[START_SPOT].frame.Position), 1)
		local other = rival :: Racer
		other.ball.setSkin(skin)
		other.down, other.finishedAt, other.safe = false, nil, 1
		closing, touching = 0, false
		appear(other, START_SPOT, function() end)
		appear(me :: Racer, START_SPOT, function()
			state = "counting"
			local this = round
			for count = 3, 1, -1 do
				label.Text = `You and {rivalName}\n{count}`
				effects.chime(1)
				task.wait(COUNT_SECONDS)
				if round ~= this or state ~= "counting" then
					return
				end
			end
			effects.chime(6)
			effects.buzz()
			startedAt = os.clock()
			kit.reportRoll("Started")
			state = "rolling"
		end)
	end

	local function go(wanted: Mode)
		if state ~= "ready" then
			return
		end
		local best = bestRun()
		if wanted == "Ghost" and not best then
			label.Text = "Your ghost is your fastest run.\nFinish this track Alone first."
			return
		end
		state = "settling"
		mode = wanted
		racing = mode == "Race"
		chased = if mode == "Ghost" then best else nil
		ui.onlyIn(ghostSwitch, if chased then "rollPlay" else nil)
		kit.reportRoll("Picked", RollSettings.tracks[choice], mode)
		buildTrack()
		lookAt(START_SPOT)
		label.Text = "Hold it there..."
		local this = round
		task.delay(SETTLE_SECONDS, function()
			if round == this and state == "settling" then
				tilt.levelNow(false)
				ui.setMode("rollPlay")
				label.Text = ""
				state = "popping"
				if racing then
					startRace()
				else
					startAlone()
				end
			end
		end)
	end

	local function close()
		if state == "closed" then
			return
		end
		state = "closed"
		round += 1
		chased, recorder = nil, nil
		ghost.hide()
		for _, racer in { me or false, rival or false } :: { any } do
			if racer then
				racer.ball.hide()
			end
		end
		if track then
			track:Destroy()
			track = nil
		end
		if world then
			world.close()
			sounds.close()
			world, sounds, worldChoice = nil, nil, 0
		end
		kit.showTray(true)
	end

	-- The spot a fallen ball comes back to
	local function safeSpot(racer: Racer): number
		local spot = RollCheckpoint.backTo(spots, racer.safe, racer.at)
		return math.max(spot, START_SPOT) -- clear of the barrier behind the start
	end

	local function fall(racer: Racer)
		racer.down = true
		racer.mood = "shocked"
		local isMe = racer == me
		if isMe then
			state = "falling"
			falls += 1
			effects.ballLost()
			effects.buzz()
		end
		racer.ball.later(FALL_SECONDS, function()
			if isMe then
				state = "popping"
				jumped = true
				lookAt(safeSpot(racer))
			end
			appear(racer, safeSpot(racer), function()
				racer.down = false
				if isMe then
					state = "rolling"
				end
			end)
		end)
	end

	-- Keeps the run that just finished if it's the best on this track. Returns whether it is
	local function keepRun(seconds: number): boolean
		local data = if recorder then recorder.finish(seconds) else nil
		recorder = nil
		local best = bestRun()
		if not data or (best and best.seconds <= seconds) then
			return false
		end
		bests[RollSettings.tracks[choice]] = data
		return true
	end

	local function win()
		state = "won"
		kit.reportRoll("Finished")
		local now = os.clock()
		local seconds = now - (startedAt or now)
		local fell = if falls == 0 then "no falls!" elseif falls == 1 then "1 fall" else `{falls} falls`
		local title = "You made it!"
		local mine = me :: Racer
		mine.mood = "cheering"
		if racing and rival then
			if rival.finishedAt then
				title = string.format("%s won by %.1f seconds!", rivalName, now - rival.finishedAt)
				mine.mood = "worried"
			else
				title = `You beat {rivalName}!`
				rival.mood = "shocked"
			end
		end
		if not racing then
			local newBest = keepRun(seconds)
			if chased then
				local ahead = chased.seconds - seconds
				if math.abs(ahead) < EVEN then
					title = "A tie with your ghost!"
				elseif ahead > 0 then
					title = string.format("You beat your ghost by %.1f seconds!", ahead)
				else
					title = string.format("Your ghost won by %.1f seconds!", -ahead)
					mine.mood = "worried"
				end
			elseif newBest then
				title = "You made it! Now race your ghost."
			end
		end
		rematchButton.Text = if chased then "Rematch" else "Race ghost"
		rematchButton.Visible = not racing and bestRun() ~= nil
		effects.buzz()
		if mine.mood == "cheering" then
			local this = round
			effects.finale(mine.ball.part, looking, function(): boolean
				return round ~= this
			end)
		end
		label.Text = string.format("%s\n%.1f seconds, %s", title, seconds, fell)
		ui.setMode("rollWon")
	end

	-- Finds the spot nearest a ball. Only looks nearby, so it can't skip to another part of the track.
	local function follow(racer: Racer)
		local position, at = racer.ball.part.Position, racer.at
		local function away(index: number): number
			return ((spots[index].frame.Position - position) * FLAT).Magnitude
		end
		while at < #spots and away(at + 1) < away(at) do
			at += 1
		end
		while at > 1 and away(at - 1) < away(at) do
			at -= 1
		end
		racer.at = at
		racer.safe = RollCheckpoint.reach(spots, racer.safe, at, position)
	end

	-- How far the player is ahead of the ghost, or behind it: the time between them at the same place on the track.
	-- It goes by the furthest the ball has been, so after a fall it grows until the lost ground is made up.
	local function showGap(recording: any, now: number, seconds: number)
		if now - gapShownAt < RollSettings.ghost.gapEvery then
			return
		end
		gapShownAt = now
		local ahead = RollRecording.timeTo(recording, furthest) - seconds
		if math.abs(ahead) < EVEN then
			gap.Text, gap.TextColor3 = "Even", Color3.new(1, 1, 1)
		elseif ahead > 0 then
			gap.Text, gap.TextColor3 = string.format("%.1f ahead", ahead), AHEAD_COLOR
		else
			gap.Text, gap.TextColor3 = string.format("%.1f behind", -ahead), BEHIND_COLOR
		end
		-- The ghost may be out of sight when it falls, or hidden
		if RollRecording.putBack(recording, seconds) < RollSettings.ghost.fallSeconds then
			gap.Text = `Ghost fell! {gap.Text}`
		end
	end

	-- Records this frame, falls included: the clock keeps running, so the ghost falls and comes back just as the player did
	local function record(mine: Racer, now: number)
		local began = startedAt
		if not began then
			return
		end
		if state == "rolling" then
			local spot = spots[mine.at]
			along = spot.along - spot.frame:PointToObjectSpace(mine.ball.part.Position).Z
			furthest = math.max(furthest, along)
		end
		if recorder then
			recorder.add(now - began, mine.ball.part.Position, along, jumped)
			jumped = false
		end
		if chased then
			showGap(chased, now, now - began)
		end
	end

	-- Pushes a ball as if the ground under it were tipped. wanted: the tilt. forward: which way is "away"
	local function roll(racer: Racer, wanted: Vector3, forward: Vector3, deltaTime: number)
		racer.lean = racer.lean:Lerp(wanted, 1 - math.exp(-drive.smoothing * deltaTime))
		local right = forward:Cross(Vector3.yAxis)
		racer.ball.push(forward * -racer.lean.Z * drive.forward + right * racer.lean.X * drive.sideways, drive.drag)
	end

	-- Whether a ball has to be put back. Also sets its mood
	local function offTrack(racer: Racer, deltaTime: number): boolean
		local spot = spots[racer.at]
		local offset = spot.frame:PointToObjectSpace(racer.ball.part.Position)
		racer.mood = if spot.open and math.abs(offset.X) > spot.width / 2 - WORRY then "worried" else "happy"
		local past = math.abs(offset.X) - spot.width / 2 -- studs past the track's edge
		if offset.Y < -FALLEN or (not spot.open and past > BESIDE_TRACK) then
			return true
		elseif (racer.at == 1 and offset.Z > PAST_END) or (racer.at == #spots and offset.Z < -SPOT_GAP - PAST_END) then
			return true
		end
		-- Anywhere else, such as on the bank by a bridge, it gets a moment to fall further or bounce back
		local isOff = offset.Y < BALL_RADIUS - SUNK or past > BALL_RADIUS
		racer.offFor = if isOff then racer.offFor + deltaTime else 0
		return racer.offFor > STRANDED_SECONDS
	end

	local function moveRival(other: Racer, mine: Racer, deltaTime: number)
		if other.down then
			return
		elseif other.finishedAt then
			other.ball.push(Vector3.zero, 3)
			return
		end
		follow(other)
		local part, myPart = other.ball.part, mine.ball.part
		local wanted = RollRival.think(
			RollSettings,
			spots,
			posts,
			{ position = part.Position, velocity = part.AssemblyLinearVelocity, at = other.at },
			{ position = myPart.Position, velocity = myPart.AssemblyLinearVelocity, at = mine.at },
			os.clock()
		)
		roll(other, wanted, directionAt(other.at), deltaTime)
		if offTrack(other, deltaTime) then
			fall(other)
		elseif other.at >= finish then
			other.finishedAt = os.clock()
			other.mood = if state == "won" then "shocked" else "cheering"
		end
	end

	-- A knock when the balls meet, louder for a harder bump
	local function feelBumps(other: Racer, mine: Racer)
		local a, b = mine.ball.part, other.ball.part
		local between = b.Position - a.Position
		local touches = between.Magnitude < BALL_RADIUS * 2 + 0.15
		if touches and not touching and closing > BUMP_SPEED then
			effects.knock(math.clamp(closing / HARD_BUMP, 0, 1))
			effects.buzz()
		end
		touching = touches
		closing = if between.Magnitude > 0.1 then (a.AssemblyLinearVelocity - b.AssemblyLinearVelocity):Dot(between.Unit) else 0
	end

	RunService.PreSimulation:Connect(function(deltaTime: number)
		local mine = me
		if not mine or not track or state == "ready" or state == "settling" then
			return
		end
		local other = if racing then rival else nil
		if state == "counting" or (state == "popping" and not startedAt) then
			mine.ball.push(Vector3.zero, 3)
			if other then
				other.ball.push(Vector3.zero, 3)
			end
			return
		end
		if other then
			moveRival(other, mine, deltaTime)
			feelBumps(other, mine)
		end
		if state == "won" then
			mine.ball.push(Vector3.zero, 3) -- rolls to a stop
			return
		elseif state ~= "rolling" then
			record(mine, os.clock())
			return
		end
		follow(mine)

		-- The phone tips the ground, as seen from behind the ball
		local wanted = tilt.read() * TILT_READ_FULL / drive.fullTilt
		if wanted.Magnitude > 1 then
			wanted = wanted.Unit
		end
		roll(mine, wanted, looking, deltaTime)

		if not startedAt and mine.at > START_SPOT + 1 then
			startedAt = os.clock()
			if not racing then
				recorder = RollRecording.start(RollSettings.tracks[choice], layout)
			end
			kit.reportRoll("Started")
		elseif startedAt and not halfway and mine.at >= finish / 2 then
			halfway = true
			kit.reportRoll("Halfway")
		end
		record(mine, os.clock())
		if not startedAt then
			label.Text = "Tip away to go, back to brake.\nTip left and right to steer."
		elseif other then
			local ahead = not other.finishedAt and spots[mine.at].along >= spots[other.at].along
			label.Text = string.format("%.1f\n%s", os.clock() - startedAt, if ahead then "1st" else "2nd")
		else
			label.Text = string.format("%.1f", os.clock() - startedAt)
		end

		if offTrack(mine, deltaTime) then
			fall(mine)
		elseif mine.at >= finish then
			win()
		end
	end)

	-- Runs after the game's own camera, and only while the track is out
	RunService:BindToRenderStep("RollCamera", Enum.RenderPriority.Camera.Value + 3, function(deltaTime: number)
		local camera = workspace.CurrentCamera
		local mine = me
		if not track or not camera or not mine then
			return
		end
		local part, at = mine.ball.part, mine.at
		if state ~= "falling" then
			local wanted = directionAt(at + math.round(RollSettings.seeAhead / SPOT_GAP))
			looking = (looking:Lerp(wanted, 1 - math.exp(-RollSettings.turnSpeed * deltaTime)) * FLAT).Unit
			if state == "counting" or state == "rolling" or state == "won" then
				-- Smooth only up and down, so that seams and little hops don't shake the view
				local height = watched.Y + (part.Position.Y - watched.Y) * (1 - math.exp(-10 * deltaTime))
				watched = Vector3.new(part.Position.X, height, part.Position.Z)
			end
		end
		local seen = if state == "won" then RollSettings.views[1] else view
		if state ~= "ready" and state ~= "settling" then
			part.Transparency = if seen.showBall or state == "falling" then 0 else 1
		end
		local back, up = seen.back, seen.up
		if racing and seen.showBall then
			back += race.viewBack
			up += race.viewUp
		end
		local ahead = seen.ahead
		if state == "won" then
			local closer = RollSettings.finishView
			arrived = math.min(arrived + deltaTime / closer.seconds, 1)
			local eased = arrived * arrived * (3 - 2 * arrived)
			back += (closer.back - back) * eased
			up += (closer.up - up) * eased
			ahead += (closer.ahead - ahead) * eased
		end
		-- What's ahead is lower on a slope, so look at the track there and not straight out
		local drop = spots[math.min(at + math.round(ahead / SPOT_GAP), #spots)].frame.Y - spots[at].frame.Y
		local eye = watched - looking * back + Vector3.new(0, up, 0)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = seen.fov
		camera.CFrame = CFrame.lookAt(eye, watched + looking * ahead + Vector3.new(0, drop, 0))
		if world then
			world.update(deltaTime, watched, camera.CFrame)
			sounds.update(mine.ball, true, at, spots[at], deltaTime)
			if rival then
				sounds.update(rival.ball, false, rival.at, spots[rival.at], deltaTime)
			end
		end
		local seconds = if startedAt then os.clock() - startedAt else 0 -- the ghost waits for the player to go
		if chased and showGhost and seconds < chased.seconds and state ~= "ready" and state ~= "settling" then
			ghost.show(chased, seconds, part.Position)
		else
			ghost.hide()
		end
		mine.ball.facing = (eye - part.Position).Unit
		if rival then
			rival.ball.facing = (eye - rival.ball.part.Position).Unit
		end
	end)

	local function leave()
		close()
		kit.back()
	end
	local readyBar = ui.newBar("RollReadyBar", {
		{ "Menu", leave },
		{
			"Alone",
			function()
				go("Alone")
			end,
		},
		{
			"Race",
			function()
				go("Race")
			end,
		},
		{
			"Ghost",
			function()
				go("Ghost")
			end,
		},
	})
	ui.onlyIn(readyBar, "rollReady")
	local function nextView(): any
		local views = RollSettings.views
		return views[table.find(views, view) :: number % #views + 1]
	end
	local bar, buttons
	bar, buttons = ui.newBar("RollBar", {
		{ "Menu", leave },
		{
			nextView().button,
			function()
				view = nextView()
				buttons[2].Text = nextView().button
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
	local wonBar, wonButtons = ui.newBar("RollWonBar", {
		{ "Menu", leave },
		{ "Again", getReady },
		{
			"Rematch",
			function()
				getReady()
				go("Ghost")
			end,
		},
	})
	rematchButton = wonButtons[3]
	ui.onlyIn(wonBar, "rollWon")

	return {
		close = close,
		open = function()
			kit.hideBalls()
			kit.reportRoll("Opened")
			phone.prepare(getReady)
		end,
	}
end

return RollTest
