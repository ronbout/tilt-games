--!strict
-- Runs a plain test: rolls the player's marble down a course, with any number of computer marbles. Used by DropTest and
-- PackTest and LongRaces. It borrows RollTest's track, place, sounds and pushes, so a marble feels the same here. Nothing is saved or
-- reported.

local RunService = game:GetService("RunService")

local BumpRules = require(script.Parent:WaitForChild("BumpRules")) :: any
local FlyOff = require(script.Parent:WaitForChild("FlyOff")) :: any
local PackDriver = require(script.Parent:WaitForChild("PackDriver")) :: any
local RaceBar = require(script.Parent:WaitForChild("RaceBar")) :: any
local RaceExtras = require(script.Parent:WaitForChild("RaceExtras")) :: any
local rollTest = script.Parent.Parent:WaitForChild("RollTest")
local BankFloor = require(rollTest:WaitForChild("BankFloor")) :: any
local RollCheckpoint = require(rollTest:WaitForChild("RollCheckpoint")) :: any
local RollSettings = require(rollTest:WaitForChild("RollSettings")) :: any
local RollSounds = require(rollTest:WaitForChild("RollSounds")) :: any
local RollTrack = require(rollTest:WaitForChild("RollTrack")) :: any
local RollWorld = require(rollTest:WaitForChild("RollWorld")) :: any
local TiltPicture = require(rollTest:WaitForChild("TiltPicture")) :: any

local FLAT = Vector3.new(1, 0, 1)
local TILT_READ_FULL = 25 -- degrees at which tilt.read() gives its most
local SETTLE_SECONDS = 0.6 -- for the phone to steady after the tap on Go
local COUNT_SECONDS = 0.7
local FALL_SECONDS = 0.8
local BALL_RADIUS = 1.5
local SPOT_GAP = 3 -- studs between spots on the track
local START_SPOT = 3
local STOPPING = 3 -- drag for a marble that's done
-- When a marble is off the track, the same as in RollTest
local FALLEN, BESIDE_TRACK, PAST_END, SUNK, STRANDED_SECONDS = 5, 2.5, 2, 0.6, 1
local OVER_EDGE = 1 -- studs past an edge without a rail at which a marble is sure to go over
local WORRY = 2
local STUCK_SPEED, STUCK_SECONDS = 2.5, 2 -- a computer marble this slow for this long is put back
-- The start: rows of two, with the player in the last one
local ROW_GAP, ROW_ACROSS = 4.5, 3.2
local CLEAR = 3.6 -- studs between marbles when one is put back
local CREDIT_SECONDS = 2.5 -- a marble that goes over this soon after a bump was knocked off
local GONE = 0.6 -- seconds a computer marble is gone after its flight, which makes knocking it off worth something
local NEWS_SECONDS = 1.3 -- for which the news that the player knocked one off shows
local HEARD = 45 -- studs at which bumps between other marbles can be heard
local CAMERA_LEAN = 0.4 -- how much of a bend's lean the camera takes on
-- The phone ticks lightly for every line across the track, which comes on gently as the marble speeds up
local TICK_EVERY, TICK_FROM, TICK_FULL, TICK_MOST = 12, 40, 110, 0.4 -- studs, studs/s, studs/s, strength
local LANES = { -0.8, 0.8, -0.35, 0.35, 0 }

type Racer = {
	ball: any,
	at: number, -- the nearest spot on the track
	safe: number, -- the spot it comes back to, from RollCheckpoint
	along: number, -- studs from the start
	lean: Vector3, -- its tilt, smoothed
	down: boolean,
	mood: string,
	offFor: number, -- seconds off the track
	stuckFor: number, -- seconds hardly moving
	lane: number, -- the side it keeps to, from -1 to 1. Not for the player
	character: any, -- from PackDriver. Not for the player
	finishedAt: number?,
	name: string, -- its skin's. Not for the player
	-- Set by BumpRules
	dazedUntil: number,
	hitBy: any,
	hitAt: number,
}

local function ordinal(place: number): string
	return `{place}{({ "st", "nd", "rd" })[place] or "th"}`
end

local TestRoll = {}

-- test: { name, courses, rivals, wider, bar, view, fastView, fastFrom, fastAt }. See DropTest, PackTest and LongRaces
function TestRoll.new(kit: any, test: any): any
	local ui, effects, tilt = kit.ui, kit.effects, kit.tilt
	local drive = RollSettings.drive
	local READY, PLAY, WON = `{test.name}Ready`, `{test.name}Play`, `{test.name}Won`

	local me: Racer? = nil
	local rivals: { Racer } = {}
	local racers: { Racer } = {} -- me first
	local choice, built = 1, 0 -- which of test.courses
	local folder: Folder? = nil
	local course: any = { spots = {}, speeds = {}, posts = {} }
	local finish = 0
	local world: any = nil -- from RollWorld, for courses that use it
	local putLightBack: (() -> ())? = nil
	local sounds: any = nil

	local state: "closed" | "ready" | "settling" | "popping" | "counting" | "rolling" | "falling" | "won" = "closed"
	local round = 0 -- changes whenever a delayed step should be dropped
	local startedAt: number? = nil
	local falls, bumps, knockedOff, fastest = 0, 0, 0, 0
	local arrived = 0 -- how far the camera has come in after the finish, from 0 to 1
	local facing = -Vector3.zAxis -- along the track, slope included, smoothed
	local hop = BALL_RADIUS -- how high the marble is above the track, smoothed
	local watched = Vector3.zero
	local lean = 0 -- the camera's, in radians
	local lastTick = 0
	local newsUntil = 0
	local rules = BumpRules.new()
	local fly = FlyOff.new()
	local floors: any = nil -- from BankFloor
	local extras: any = nil -- from RaceExtras
	local frames: { number } = {} -- seconds each took

	local label = ui.newLabel("TestStatus", "", 20, Enum.Font.GothamBold, ui.gui)
	label.Position = UDim2.fromOffset(12, 4)
	label.Size = UDim2.new(1, -24, 0, 110)
	label.TextStrokeTransparency = 0.4
	ui.onlyIn(label, READY, PLAY, WON)
	local placeLabel = ui.newLabel("TestPlace", "", 46, Enum.Font.FredokaOne, ui.gui)
	placeLabel.Position = UDim2.fromOffset(12, 78)
	placeLabel.Size = UDim2.new(1, -24, 0, 50)
	placeLabel.TextStrokeTransparency = 0.2
	ui.onlyIn(placeLabel, PLAY)
	local setUpBar: any, showBar: any = nil, nil
	if test.bar then
		local bar
		bar, setUpBar, showBar = RaceBar.new(ui.gui)
		ui.onlyIn(bar, PLAY)
	end
	local picture = TiltPicture.new(ui)
	picture.Position = UDim2.fromScale(0.5, 0.42)
	ui.onlyIn(picture, READY)

	local function newRacer(ball: any): Racer
		local racer: Racer = {
			ball = ball,
			at = 1,
			safe = 1,
			along = 0,
			lean = Vector3.zero,
			down = false,
			mood = "happy",
			offFor = 0,
			stuckFor = 0,
			lane = 0,
			character = nil,
			finishedAt = nil,
			name = "",
			dazedUntil = 0,
			hitBy = nil,
			hitAt = 0,
		}
		ball.softBuzz = true
		function ball.getMood(): string
			return racer.mood
		end
		return racer
	end

	local function takeDown()
		if sounds then
			sounds.close()
			sounds = nil
		end
		if world then
			world.close()
			world = nil
		end
		if putLightBack then
			putLightBack()
			putLightBack = nil
		end
		if folder then
			folder:Destroy()
			folder = nil
			floors = nil
		end
		built = 0
	end

	local function build()
		if built == choice then
			return
		end
		takeDown()
		local place = test.courses[choice]
		local track, spots, line, marks = RollTrack.build(place, test.wider)
		extras = RaceExtras.new(place, spots, marks, track)
		if place.dress then
			place.dress(track, spots)
			putLightBack = place.open()
		else
			world = RollWorld.open(place, spots, marks)
		end
		local posts = {}
		for _, part in track:GetChildren() do
			if part.Name == "Post" then
				local across = if part.Shape == Enum.PartType.Cylinder then part.Size.Z else part.Size.X
				table.insert(posts, { position = part.Position, half = across / 2 })
			end
		end
		for _, post in extras.posts do
			table.insert(posts, post)
		end
		if setUpBar then
			setUpBar(place, marks, spots[line].along)
		end
		course = { spots = spots, speeds = PackDriver.speeds(spots, drive), posts = posts }
		finish = line
		sounds = RollSounds.open(place, if world then world.sea else nil, RollTrack.lineEvery(place))
		track.Parent = workspace
		folder = track
		built = choice
	end

	local function directionAt(index: number): Vector3
		return course.spots[math.clamp(index, 1, #course.spots)].frame.LookVector
	end

	-- Puts the view at a spot on the track, ready for the marble to appear there
	local function lookAt(index: number)
		facing = directionAt(index)
		hop = BALL_RADIUS
		watched = course.spots[index].frame * Vector3.new(0, BALL_RADIUS, 0)
		lean = 0
	end

	local function appear(racer: Racer, index: number, across: number, onReady: () -> ())
		racer.at, racer.along = index, course.spots[index].along
		racer.lean, racer.mood, racer.offFor, racer.stuckFor = Vector3.zero, "happy", 0, 0
		racer.hitBy, racer.dazedUntil = nil, 0
		local spot = course.spots[index].frame * Vector3.new(across, 0, 0)
		racer.ball.popUp(spot, onReady, spot.Y)
	end

	-- A place across the track where no marble is in the way
	local function freeAcross(racer: Racer, index: number): number
		local spot = course.spots[index]
		for _, across in { 0, -4, 4 } do
			local point = spot.frame * Vector3.new(across, BALL_RADIUS, 0)
			local free = math.abs(across) < spot.width / 2 - BALL_RADIUS
			for _, other in racers do
				if other ~= racer and (other.ball.part.Position - point).Magnitude < CLEAR then
					free = false
				end
			end
			if free then
				return across
			end
		end
		return 0
	end

	local function getReady()
		round += 1
		state = "ready"
		startedAt, falls, bumps, knockedOff, fastest, arrived = nil, 0, 0, 0, 0, 0
		newsUntil = 0
		fly.clear()
		rules.clear()
		table.clear(frames)
		kit.showTray(false)
		build()
		local start = course.spots[START_SPOT].frame.Position
		local mine = me or newRacer(kit.newBall(start))
		me = mine
		while #rivals < test.rivals do
			table.insert(rivals, newRacer(kit.newRival(start)))
		end
		racers = { mine }
		for _, rival in rivals do
			table.insert(racers, rival)
		end
		if not floors then
			local marbles = {}
			for _, racer in racers do
				table.insert(marbles, racer.ball.part)
			end
			floors = BankFloor.new(course.spots, folder :: Folder, marbles)
		end
		for _, racer in racers do
			racer.ball.hide()
			racer.down, racer.finishedAt, racer.at, racer.safe = false, nil, START_SPOT, 1
		end
		lookAt(START_SPOT)
		local chosen = test.courses[choice]
		label.Text = if #test.courses > 1 then `{test.name}\n{chosen.name}` else test.name
		if chosen.difficulty then
			label.Text ..= "\n" .. string.rep("★", chosen.difficulty) .. string.rep("☆", #test.courses - chosen.difficulty)
		end
		placeLabel.Text = ""
		ui.setMode(READY)
	end

	-- Gives each computer marble a look, a character and a side to keep to
	local function dressRivals()
		local used: { [string]: boolean } = {}
		local characters = PackDriver.characters(#rivals)
		for index, rival in rivals do
			local skin = kit.otherSkin()
			while used[skin.id] do
				skin = kit.otherSkin()
			end
			used[skin.id] = true
			rival.ball.setSkin(skin)
			rival.name = skin.name
			rival.character = characters[index]
			rival.character.pace *= test.courses[choice].rivalPace or 1 -- slower on the easy courses
			rival.lane = LANES[(index - 1) % #LANES + 1]
		end
	end

	local function startPack()
		dressRivals()
		for index, rival in rivals do
			local row = math.floor((#racers - index) / 2) -- the first ones are furthest forward
			local across = if index % 2 == 1 then -ROW_ACROSS else ROW_ACROSS
			appear(rival, START_SPOT + math.round(row * ROW_GAP / SPOT_GAP), across, function() end)
		end
		appear(me :: Racer, START_SPOT, ROW_ACROSS, function()
			state = "counting"
			local this = round
			for count = 3, 1, -1 do
				label.Text = tostring(count)
				effects.chime(1)
				task.wait(COUNT_SECONDS)
				if round ~= this or state ~= "counting" then
					return
				end
			end
			effects.chime(6)
			effects.buzz()
			startedAt = os.clock()
			state = "rolling"
		end)
	end

	local function go()
		if state ~= "ready" then
			return
		end
		state = "settling"
		label.Text = "Hold it there..."
		local this = round
		task.delay(SETTLE_SECONDS, function()
			if round ~= this or state ~= "settling" then
				return
			end
			tilt.levelNow(false)
			ui.setMode(PLAY)
			label.Text = ""
			state = "popping"
			if #rivals > 0 then
				startPack()
			else
				appear(me :: Racer, START_SPOT, 0, function()
					state = "rolling"
				end)
			end
		end)
	end

	local function close()
		if state == "closed" then
			return
		end
		state = "closed"
		round += 1
		fly.clear()
		for _, racer in racers do
			racer.ball.hide()
		end
		takeDown()
		kit.showTray(true)
	end

	-- Takes a marble off the track and puts it back later. flies: whether it went over the side
	local function fall(racer: Racer, flies: boolean)
		racer.down = true
		racer.mood = "shocked"
		local isMe = racer == me
		local by = if os.clock() - racer.hitAt < CREDIT_SECONDS then racer.hitBy else nil
		if flies then
			local outward, forward = FlyOff.directions(course.spots[racer.at], racer.ball.part.Position)
			fly.launch(racer, outward, forward, isMe or by == me)
		end
		if isMe then
			state = "falling"
			falls += 1
			placeLabel.Text = if by then `{by.name} got you!` else ""
			effects.buzz()
			if not flies then
				effects.ballLost()
			end
		elseif flies and by == me then
			knockedOff += 1
			effects.buzz()
			if state == "rolling" then
				newsUntil = os.clock() + NEWS_SECONDS
				placeLabel.Text = `Bye, {racer.name}!`
			end
		end

		local function comeBack()
			local index = math.max(RollCheckpoint.backTo(course.spots, racer.safe, racer.at), START_SPOT)
			if isMe then
				state = "popping"
				placeLabel.Text = ""
				lookAt(index)
			end
			appear(racer, index, freeAcross(racer, index), function()
				racer.down = false
				if isMe then
					state = "rolling"
				end
			end)
		end
		if not flies then
			racer.ball.later(FALL_SECONDS, comeBack)
			return
		end
		racer.ball.later(FlyOff.SECONDS, function()
			fly.land(racer)
			if isMe then
				comeBack()
			else
				racer.ball.hide()
				racer.ball.later(GONE, comeBack)
			end
		end)
	end

	-- Where the player is in the race: 1 for first
	local function placeOf(mine: Racer): number
		local place = 1
		for _, rival in rivals do
			if rival.finishedAt or rival.along > mine.along then
				place += 1
			end
		end
		return place
	end

	-- How smoothly the screen was drawn, for testing on real phones
	local function smoothness(): string
		if #frames < 60 then
			return ""
		end
		local total = 0
		for _, seconds in frames do
			total += seconds
		end
		table.sort(frames)
		local slow = frames[math.ceil(#frames * 0.99)]
		return string.format("Frames: %d a second, %d at worst", math.round(#frames / total), math.round(1 / slow))
	end

	local function win()
		local mine = me :: Racer
		local now = os.clock()
		local place = placeOf(mine)
		mine.finishedAt = now
		state = "won"
		local fell = if falls == 0 then "no falls!" elseif falls == 1 then "1 fall" else `{falls} falls`
		local title, detail = "You made it!", `Top speed {math.round(fastest)}`
		if #rivals > 0 then
			title = `You came {ordinal(place)} of {#racers}!`
			detail = `{if bumps == 1 then "1 bump" else `{bumps} bumps`}, {knockedOff} knocked off`
		end
		local seconds = now - (startedAt or now)
		label.Text = string.format("%s\n%.1f seconds, %s\n%s\n%s", title, seconds, fell, detail, smoothness())
		mine.mood = if place <= 3 then "cheering" else "worried"
		effects.buzz()
		if place == 1 then
			local this = round
			effects.finale(mine.ball.part, (facing * FLAT).Unit, function(): boolean
				return round ~= this
			end)
		end
		ui.setMode(WON)
	end

	-- Finds the spot nearest a marble. Only looks nearby, so it can't skip to another part of the track
	local function follow(racer: Racer)
		local spots = course.spots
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
		racer.along = spots[at].along - spots[at].frame:PointToObjectSpace(position).Z
		racer.safe = RollCheckpoint.reach(spots, racer.safe, at, position)
	end

	-- Whether a marble has to be put back, and whether it went over the side. Also sets its mood
	local function offTrack(racer: Racer, deltaTime: number): (boolean, boolean)
		local spots = course.spots
		local spot = spots[racer.at]
		local offset = spot.frame:PointToObjectSpace(racer.ball.part.Position)
		racer.mood = if spot.open and math.abs(offset.X) > spot.width / 2 - WORRY then "worried" else "happy"
		local past = math.abs(offset.X) - spot.width / 2
		if past > (if spot.open then OVER_EDGE else BESIDE_TRACK) then
			return true, true
		elseif offset.Y < -FALLEN then
			return true, false
		elseif (racer.at == 1 and offset.Z > PAST_END) or (racer.at == #spots and offset.Z < -SPOT_GAP - PAST_END) then
			return true, false
		end
		racer.offFor = if offset.Y < BALL_RADIUS - SUNK or past > BALL_RADIUS then racer.offFor + deltaTime else 0
		return racer.offFor > STRANDED_SECONDS, false
	end

	-- Pushes a marble as if the ground under it were tipped
	local function roll(racer: Racer, wanted: Vector3, forward: Vector3, deltaTime: number)
		local able = Vector3.new(wanted.X * rules.steering(racer, os.clock()), 0, wanted.Z)
		racer.lean = racer.lean:Lerp(able, 1 - math.exp(-drive.smoothing * deltaTime))
		local right = forward:Cross(Vector3.yAxis)
		racer.ball.push(forward * -racer.lean.Z * drive.forward + right * racer.lean.X * drive.sideways, drive.drag)
	end

	local function moveRival(rival: Racer, mine: Racer, deltaTime: number)
		if rival.down then
			return
		elseif rival.finishedAt then
			rival.ball.push(Vector3.zero, STOPPING)
			return
		end
		follow(rival)
		local since = os.clock() - (startedAt or os.clock())
		local wanted = PackDriver.think(course, drive, rival, racers, mine, since)
		roll(rival, wanted, (directionAt(rival.at) * FLAT).Unit, deltaTime)
		local slow = rival.ball.part.AssemblyLinearVelocity.Magnitude < STUCK_SPEED
		rival.stuckFor = if slow then rival.stuckFor + deltaTime else 0
		local off, flies = offTrack(rival, deltaTime)
		if off or rival.stuckFor > STUCK_SECONDS then
			fall(rival, flies)
		elseif rival.at >= finish then
			rival.finishedAt = os.clock()
			rival.mood = "cheering"
		end
	end

	-- The direction to the right across the track where a marble is
	local function rightOf(racer: Racer): Vector3
		return (course.spots[racer.at].frame.RightVector * FLAT).Unit
	end

	-- Makes marbles that meet knock each other about, with a sound, louder for the player's own
	local function bump(mine: Racer)
		for _, one in rules.step(racers, os.clock(), rightOf) do
			if one.by == mine or one.hit == mine then
				bumps += 1
				effects.knock(one.strength)
				effects.buzz(0.3 + 0.7 * one.strength)
			else
				local away = (one.hit.ball.part.Position - mine.ball.part.Position).Magnitude
				if away < HEARD then
					effects.knock(one.strength * 0.4 * (1 - away / HEARD))
				end
			end
		end
	end

	-- The phone ticks as the lines go by
	local function feelSpeed(mine: Racer)
		local now = math.floor(mine.along / TICK_EVERY)
		if now == lastTick then
			return
		end
		lastTick = now
		local speed = mine.ball.part.AssemblyLinearVelocity.Magnitude
		local share = math.clamp((speed - TICK_FROM) / (TICK_FULL - TICK_FROM), 0, 1)
		if share > 0.05 then
			effects.hapticTick(share * TICK_MOST)
		end
	end

	RunService.PreSimulation:Connect(function(deltaTime: number)
		local mine = me
		if not mine or state == "closed" or state == "ready" or state == "settling" then
			return
		end
		extras.step(racers, function(racer)
			if racer == mine then
				effects.buzz(0.6)
				effects.chime(7)
			end
		end)
		if #rivals > 0 and not startedAt then
			for _, racer in racers do
				racer.ball.push(Vector3.zero, STOPPING)
			end
			return
		end
		for _, racer in racers do
			local part = racer.ball.part :: BasePart
			floors.step(part, racer.at, part.CanCollide and not part.Anchored, deltaTime)
		end
		fly.step()
		if state ~= "won" then
			bump(mine)
		end
		for _, rival in rivals do
			moveRival(rival, mine, deltaTime)
		end
		if state == "won" then
			mine.ball.push(Vector3.zero, STOPPING)
			return
		elseif state ~= "rolling" then
			return
		end
		follow(mine)
		feelSpeed(mine)
		local wanted = tilt.read() * TILT_READ_FULL / drive.fullTilt
		if wanted.Magnitude > 1 then
			wanted = wanted.Unit
		end
		roll(mine, wanted, (facing * FLAT).Unit, deltaTime)
		fastest = math.max(fastest, mine.ball.part.AssemblyLinearVelocity.Magnitude)

		if not startedAt and mine.at > START_SPOT + 1 then
			startedAt = os.clock()
		end
		if startedAt then
			label.Text = string.format("%.1f", os.clock() - startedAt)
		else
			label.Text = "Tip away to go, back to brake.\nTip left and right to steer."
		end
		if #rivals > 0 and os.clock() > newsUntil then
			placeLabel.Text = ordinal(placeOf(mine))
		end
		local off, flies = offTrack(mine, deltaTime)
		if off then
			fall(mine, flies)
		elseif mine.at >= finish then
			win()
		end
	end)

	-- Runs after the game's own camera, and only while the test is open
	RunService:BindToRenderStep(`TestCamera{test.name}`, Enum.RenderPriority.Camera.Value + 3, function(deltaTime: number)
		local camera = workspace.CurrentCamera
		local mine = me
		if state == "closed" or not camera or not mine then
			return
		end
		local spots = course.spots
		local part = mine.ball.part :: BasePart
		if state == "counting" or state == "rolling" or state == "won" then
			local wanted = directionAt(mine.at + math.round(RollSettings.seeAhead / SPOT_GAP))
			facing = facing:Lerp(wanted, 1 - math.exp(-RollSettings.turnSpeed * deltaTime)).Unit
			-- Follow the track exactly and only smooth little hops, or the view would lag behind on a steep slope
			local frame = spots[mine.at].frame
			local offset = frame:PointToObjectSpace(part.Position)
			hop += (offset.Y - hop) * (1 - math.exp(-10 * deltaTime))
			watched = frame * Vector3.new(offset.X, hop, offset.Z)
		end
		if showBar then
			showBar(racers)
		end
		if state == "rolling" and startedAt then
			table.insert(frames, deltaTime)
		end

		local speed = if part.Anchored then 0 else part.AssemblyLinearVelocity.Magnitude
		local share = math.clamp((speed - test.fastFrom) / (test.fastAt - test.fastFrom), 0, 1)
		local seen = {}
		for name, slow in test.view do
			seen[name] = slow + (test.fastView[name] - slow) * share
		end
		if state == "won" then
			local closer = RollSettings.finishView
			arrived = math.min(arrived + deltaTime / closer.seconds, 1)
			local eased = arrived * arrived * (3 - 2 * arrived)
			for _, name in { "back", "up", "ahead" } do
				seen[name] += (closer[name] - seen[name]) * eased
			end
		end
		-- Above the slope the marble is on, looking at the track further down
		local there = spots[math.min(mine.at + math.round(seen.ahead / SPOT_GAP), #spots)].frame.Position
		local eye = watched - facing * seen.back + Vector3.new(0, seen.up, 0)
		local aim = watched + (facing * FLAT).Unit * seen.ahead
		camera.CameraType = Enum.CameraType.Scriptable
		local tipped = math.asin(-spots[mine.at].frame.RightVector.Y) * CAMERA_LEAN
		lean += (tipped - lean) * (1 - math.exp(-4 * deltaTime))
		camera.CFrame = CFrame.lookAt(eye, Vector3.new(aim.X, there.Y + BALL_RADIUS, aim.Z)) * CFrame.Angles(0, 0, -lean)
		camera.FieldOfView = seen.fov
		if world then
			world.update(deltaTime, watched, camera.CFrame)
		end
		if sounds then
			sounds.update(mine.ball, true, mine.at, spots[mine.at], deltaTime)
		end
		for _, racer in racers do
			racer.ball.facing = (camera.CFrame.Position - racer.ball.part.Position).Unit
		end
	end)

	local function leave()
		close()
		kit.back()
	end
	if #test.courses > 1 then
		local function nextCourse(): number
			return choice % #test.courses + 1
		end
		local courseButton
		courseButton = ui.newButton("TestCourse", `Go to {test.courses[nextCourse()].name}`, ui.gui, function()
			if state == "ready" then
				choice = nextCourse()
				courseButton.Text = `Go to {test.courses[nextCourse()].name}`
				getReady()
			end
		end)
		courseButton.AnchorPoint = Vector2.new(0.5, 1)
		courseButton.Position = UDim2.new(0.5, 0, 1, -70)
		courseButton.Size = UDim2.fromOffset(180, 44)
		ui.onlyIn(courseButton, READY)
	end
	local readyBar = ui.newBar(`{test.name}ReadyBar`, { { "Menu", leave }, { "Go", go } })
	ui.onlyIn(readyBar, READY)
	local playBar = ui.newBar(`{test.name}PlayBar`, {
		{ "Menu", leave },
		{
			"Straighten",
			function()
				tilt.levelNow(false)
			end,
		},
	})
	ui.onlyIn(playBar, PLAY)
	local wonBar = ui.newBar(`{test.name}WonBar`, { { "Menu", leave }, { "Again", getReady } })
	ui.onlyIn(wonBar, WON)

	return {
		name = test.name,
		close = close,
		-- startNow: skips the screen with the Go button
		open = function(startNow: boolean?)
			kit.hideBalls()
			kit.phone.prepare(function()
				getReady()
				if startNow then
					go()
				end
			end)
		end,
	}
end

return TestRoll
