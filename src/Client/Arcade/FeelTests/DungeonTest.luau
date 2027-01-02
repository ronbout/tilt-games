--!strict
-- PROTOTYPE. Does a maze on two floors play well? The marble is locked up in the deepest part of a dungeon and has to climb out.
-- Stairs go up, and holes upstairs drop it to the floor below, where it lands for real and carries on. One of them, with a blue
-- light, is the only way to the key. Holes on the bottom floor have lava in them and cost it the way back from where it last landed.
-- The maze is drawn in Dungeon/DungeonMap and built by Dungeon/DungeonPlace.

local RunService = game:GetService("RunService")

local folder = script.Parent:WaitForChild("Dungeon")
local DungeonMap = require(folder:WaitForChild("DungeonMap")) :: any
local DungeonPlace = require(folder:WaitForChild("DungeonPlace")) :: any

-- Steering, the same as the other mazes
local MAX_ACCELERATION, ROLLING_DRAG, SMOOTHING = 50, 0.8, 18
-- The stairs are far too steep to roll up by tilting, so most of their slope is taken away
local STAIR_HELP = 0.78
local RADIUS = 1.5 -- the marble's
local LANDING_ASIDE = DungeonMap.CELL / 2 - 0.6 - RADIUS - 0.05 -- how far from the middle of a cell it can land clear of the walls
local WORRY_DISTANCE = 1.6
-- The floor overhead comes into view here, and goes again a little lower
local SHOW_ABOVE, HIDE_BELOW = DungeonMap.RISE * 0.55, DungeonMap.RISE * 0.4
-- The camera
local FOV, LEAN = 45, 24 -- degrees, and degrees from straight down
local SEEN_WIDE, SEEN_LONG = 33, 58 -- studs across the screen and down it, at least. Phones get the first and tablets the second
local KEEP_IN = Vector3.new(6, 0, 16) -- it stops following this far from the middle
local FOLLOW = 7

local FLAT = Vector3.new(1, 0, 1)

local HINTS = {
	start = "You're locked in the deepest dungeon. Find the stairs up!",
	upstairs = "No way out on this side. Find the blue hole and drop in!",
	dropped = "The stairs here are locked. Find the golden key!",
	gotKey = "Got it! The gate is open. Climb!",
	nearlyOut = "You can feel fresh air. Find the daylight!",
	fell = "You fell to the floor below. Climb back up!",
}

local DungeonTest = {}

function DungeonTest.new(kit: any): any
	local ui, effects, tilt = kit.ui, kit.effects, kit.tilt

	local ball: any = nil
	local place: any = nil
	local state: "closed" | "flat" | "popping" | "ready" | "running" | "falling" | "won" = "closed"
	local floor = 1
	local checkpoint = Vector3.zero -- where it comes back after the lava: the start, or wherever it last landed
	local hasKey = false
	local lean = Vector3.zero
	local watched = Vector3.zero
	local startedAt, falls, burns = 0, 0, 0
	local frames, slowest, secondFrames, secondAt = 0, math.huge, 0, 0

	local hint = ui.newLabel("DungeonHint", "", 19, Enum.Font.GothamBold, ui.gui)
	hint.Position = UDim2.fromOffset(12, 38)
	hint.Size = UDim2.new(1, -24, 0, 52)
	hint.BackgroundColor3 = Color3.fromRGB(24, 16, 44)
	hint.BackgroundTransparency = 0.3
	ui.round(hint, 12)
	ui.onlyIn(hint, "dungeon")
	local clock = ui.newLabel("DungeonClock", "", 22, Enum.Font.GothamBold, ui.gui)
	clock.Position = UDim2.fromOffset(12, 8)
	clock.Size = UDim2.new(1, -24, 0, 28)
	clock.TextStrokeTransparency = 0.3
	ui.onlyIn(clock, "dungeon")
	ui.addMessageMode("dungeonWon")

	local function showClock()
		local seconds = if state == "running" or state == "falling" or (state == "popping" and startedAt > 0) then os.clock() - startedAt else 0
		clock.Text = string.format("Floor %d    %.1f    Falls %d", floor, seconds, falls + burns)
	end

	local function setFloor(number: number, atOnce: boolean?)
		if floor ~= number or atOnce then
			floor = number
			place.showUpper(number > 1, atOnce)
		end
	end

	-- Puts the marble on the lowest floor and gives the player control
	local function popBall(after: () -> ())
		state = "popping"
		lean = Vector3.zero
		setFloor(1)
		ball.popUp(checkpoint, after)
	end

	local function start()
		kit.showTray(false)
		if not place then
			place = DungeonPlace.open()
		end
		ball = ball or kit.newBall(Vector3.new(0, 3, 0))
		function ball.getMood(): string
			if state == "won" then
				return "cheering"
			elseif state == "falling" then
				return "shocked"
			end
			for _, hole in place.holes do
				if hole.floor == floor and not hole.goal and ball.distanceTo({ Position = hole.spot }) < DungeonMap.HOLE / 2 + WORRY_DISTANCE then
					return "worried"
				end
			end
			return "happy"
		end
		ball.hide()
		place.shutGate()
		place.showKey(true)
		checkpoint = place.start
		watched = checkpoint
		hasKey = false
		falls, burns, startedAt = 0, 0, 0
		frames, slowest, secondFrames, secondAt = 0, math.huge, 0, 0
		setFloor(1, true)
		hint.Text = HINTS.start
		state = "flat"
		kit.phone.awaitFlat(function()
			if state ~= "flat" then
				return
			end
			ui.setMode("dungeon")
			popBall(function()
				state = "ready"
			end)
		end)
	end

	---------------------------------------------------------------- Holes, the key and the way out

	-- Down through the floor, landing for real on the one below
	local function dropThrough(hole: any)
		state = "falling"
		local column, row = DungeonMap.cellAt(hole.spot)
		local middle = DungeonMap.spot(column, row)
		local aside = hole.spot - middle
		local landing = middle + Vector3.new(math.clamp(aside.X, -LANDING_ASIDE, LANDING_ASIDE), 0, math.clamp(aside.Z, -LANDING_ASIDE, LANDING_ASIDE))
		local below = DungeonMap.floors[hole.floor - 1].height
		effects.ballDrops()
		if not hole.goal then
			falls += 1
			effects.buzz()
		end
		setFloor(hole.floor - 1)
		ball.dropInto(landing, 1, function()
			checkpoint = landing
			if not hole.goal then
				hint.Text = HINTS.fell
			elseif hasKey then
				hint.Text = HINTS.gotKey
			else
				hint.Text = HINTS.dropped
			end
			effects.knock(0.8)
			effects.buzz(0.7)
			lean = Vector3.zero
			ball.part.Anchored = false
			ball.part.AssemblyAngularVelocity = Vector3.zero
			ball.part.AssemblyLinearVelocity = Vector3.new(0, 16, 0) -- a little bounce
			state = "running"
		end, below + RADIUS)
	end

	local function burn(hole: any)
		state = "falling"
		burns += 1
		effects.buzz()
		effects.ballLost()
		ball.dropInto(hole.spot, 0.8, function()
			ball.later(0.5, function()
				popBall(function()
					state = "running"
				end)
			end)
		end, -5)
	end

	local function win()
		state = "won"
		local seconds = os.clock() - startedAt
		local rate = frames / math.max(seconds, 0.1)
		ball.centerOver(place.exitSpot - Vector3.new(0, 0, 2), function()
			effects.buzz()
			effects.celebrate(ball.part.Position)
			ball.later(1.6, function()
				ui.showMessage("dungeonWon", string.format(
					'<font size="26"><b>You escaped!</b></font>\n\n<b>%.1f seconds</b>\nFell to the floor below: %d\nFell in lava: %d\n\nFrames: %.0f a second, %.0f at worst',
					seconds,
					falls,
					burns,
					rate,
					if slowest == math.huge then rate else slowest
				))
			end)
		end)
	end

	local function playRound()
		local at = ball.part.Position
		if state == "ready" then
			if ((at - checkpoint) * FLAT).Magnitude < 1.5 then
				return
			end
			state = "running"
			startedAt = os.clock()
			secondAt = startedAt
		end
		if at.Y > SHOW_ABOVE and floor == 1 then
			setFloor(2)
			effects.chime(4)
			local column = DungeonMap.cellAt(at)
			if column > DungeonMap.COLUMNS / 2 then
				hint.Text = HINTS.nearlyOut
			else
				hint.Text = HINTS.upstairs
			end
		elseif at.Y < HIDE_BELOW and floor == 2 then
			setFloor(1)
		end
		for _, hole in place.holes do
			local height = DungeonMap.floors[hole.floor].height + RADIUS
			local away = (at - hole.spot) * FLAT
			local half = DungeonMap.HOLE / 2 - 0.1
			if math.abs(at.Y - height) < 1 and math.abs(away.X) < half and math.abs(away.Z) < half then
				if hole.floor > 1 then
					dropThrough(hole)
				else
					burn(hole)
				end
				return
			end
		end
		if not hasKey and floor == 1 and ((at - place.keySpot) * FLAT).Magnitude < 2.6 then
			hasKey = true
			place.showKey(false)
			place.openGate()
			effects.chime(9)
			effects.buzz(0.6)
			task.delay(0.35, effects.knock, 1)
			hint.Text = HINTS.gotKey
		end
		local toExit = (at - place.exitSpot) * FLAT
		if floor == 2 and math.abs(toExit.X) < 3 and toExit.Z < 0.5 and toExit.Z > -4 then
			win()
		end
	end

	RunService.PreSimulation:Connect(function(deltaTime: number)
		if state ~= "ready" and state ~= "running" then
			return
		end
		lean = lean:Lerp(tilt.read(), 1 - math.exp(-SMOOTHING * deltaTime))
		local push = lean * MAX_ACCELERATION
		local at = ball.part.Position
		for _, stairs in place.stairs do
			if math.abs(at.X - stairs.x) < DungeonMap.CELL / 2 and at.Z < stairs.from and at.Z > stairs.to then
				local slope = DungeonMap.RISE / (stairs.from - stairs.to)
				push -= Vector3.new(0, 0, workspace.Gravity * slope * STAIR_HELP)
			end
		end
		ball.push(push, ROLLING_DRAG)
		if at.Y < -3 or at.Y > DungeonMap.RISE * 2.2 or math.abs(at.X) > 24 or math.abs(at.Z) > 38 then
			popBall(function() -- in case the marble ever escapes
				state = if startedAt > 0 then "running" else "ready"
			end)
			return
		end
		playRound()
	end)

	-- Runs after the game's own camera, and only while the dungeon is open
	RunService:BindToRenderStep("DungeonCamera", Enum.RenderPriority.Camera.Value + 3, function(deltaTime: number)
		local camera = workspace.CurrentCamera
		if state == "closed" or not camera or not place then
			return
		end
		place.update(deltaTime)
		showClock()
		if state == "running" then
			frames += 1
			secondFrames += 1
			if os.clock() - secondAt >= 1 then
				slowest = math.min(slowest, secondFrames / (os.clock() - secondAt))
				secondFrames, secondAt = 0, os.clock()
			end
		elseif startedAt > 0 and state ~= "won" then
			frames += 1
			secondFrames, secondAt = 0, os.clock()
		end
		if state ~= "flat" and ball.part.Position.Y > -1 then
			local at = ball.part.Position
			local goal = Vector3.new(
				math.clamp(at.X, -KEEP_IN.X, KEEP_IN.X),
				math.clamp(at.Y - RADIUS, 0, DungeonMap.RISE),
				math.clamp(at.Z, -KEEP_IN.Z, KEEP_IN.Z)
			)
			watched = watched:Lerp(goal, 1 - math.exp(-FOLLOW * deltaTime))
		else
			watched = Vector3.new(math.clamp(watched.X, -KEEP_IN.X, KEEP_IN.X), watched.Y, math.clamp(watched.Z, -KEEP_IN.Z, KEEP_IN.Z))
		end
		local screen = ui.fullScreenSize()
		local aspect = math.min(screen.X / math.max(screen.Y, 1), 0.75)
		local distance = math.max(SEEN_WIDE / aspect, SEEN_LONG) / 2 / math.tan(math.rad(FOV / 2))
		local tipped = math.rad(LEAN)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = FOV
		camera.CFrame = CFrame.lookAt(watched + Vector3.new(0, math.cos(tipped), math.sin(tipped)) * distance, watched)
		ball.facing = (camera.CFrame.Position - ball.part.Position).Unit
	end)

	local function close()
		if state == "closed" then
			return
		end
		state = "closed"
		kit.phone.cancel()
		ball.hide()
		if place then
			place.close()
			place = nil
		end
		kit.showTray(true)
	end
	local function leave()
		close()
		kit.back()
	end
	ui.onlyIn(ui.newBar("DungeonBar", {
		{ "Menu", leave },
		{ "Restart", start },
		{ "Level", function()
			tilt.levelNow(true)
		end },
	}), "dungeon")
	ui.onlyIn(ui.newBar("DungeonWonBar", { { "Menu", leave }, { "Again", start } }), "dungeonWon")

	return {
		name = "Dungeon maze",
		close = close,
		open = function()
			kit.hideBalls()
			kit.phone.prepare(start)
		end,
	}
end

return DungeonTest
