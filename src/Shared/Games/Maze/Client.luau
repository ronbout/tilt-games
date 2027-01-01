--!strict
-- The maze game on the player's device: loads mazes, steers the ball, handles falls, wins and Meltdown Runs

local RunService = game:GetService("RunService")

local MazeCatalog = require(script.Parent:WaitForChild("MazeCatalog")) :: any
local MazeUI = require(script.Parent:WaitForChild("MazeUI")) :: any

-- Tuning
local MAX_ACCELERATION = 50 -- studs/s^2 at full tilt
local ROLLING_DRAG = 0.8 -- how quickly the ball slows down on its own
local SMOOTHING = 18 -- higher = snappier, lower = steadier
local CAMERA_FOV = 40
local WORRY_DISTANCE = 1.6 -- studs from a hole's edge at which the ball looks nervous

local Client = {}

function Client.start(kit: any): { openMenu: () -> (), close: () -> () }
	local tiltInput, effects, ui, save = kit.tilt, kit.effects, kit.ui, kit.save
	save.best = save.best or {}

	local arena = workspace:WaitForChild("Arena")
	local floor = arena:WaitForChild("Floor") :: BasePart
	local mazes = kit.assets:WaitForChild("Mazes")
	local ball = kit.newBall(floor.Position + Vector3.new(0, 3, 0))

	-- Scenery that hides the empty sky below the tray
	local backdrop = Instance.new("Part")
	backdrop.Name = "Backdrop"
	backdrop.Anchored = true
	backdrop.CanCollide = false
	backdrop.Size = Vector3.new(600, 1, 600)
	backdrop.Position = floor.Position - Vector3.new(0, 8, 0)
	backdrop.Material = Enum.Material.SmoothPlastic
	backdrop.Parent = arena -- so it goes wherever the tray goes

	-- The current round, in order: flat (waiting for a level phone), popping (ball appearing), ready, running.
	-- The clock starts when the ball leaves the start pad and keeps going through falls.
	local state: "closed" | "menu" | "flat" | "popping" | "ready" | "running" | "falling" | "won" = "closed"
	local clockRunning = false
	local level: any = nil
	local maze: Instance? = nil
	local startPad: BasePart
	local goalPad: BasePart
	local holes: { BasePart } = {}
	local startedAt = 0
	local falls = 0
	local tilt = Vector3.zero
	local menuHadMotion = false

	-- Meltdown Run: the three hardest mazes back to back, ranked by total time
	local inRun = false
	local runTotal = 0 -- seconds from the mazes already finished in this run

	local actions: any = {}
	local view = MazeUI.build(ui, setmetatable({}, {
		-- The buttons are built before the actions below exist
		__index = function(_, name)
			return function(...)
				actions[name](...)
			end
		end,
	}))

	local function paint(part: BasePart, look: { any })
		part.Color = look[1]
		part.Material = look[2]
	end

	local function applyTheme(category: any)
		backdrop.Color = category.backdrop
		for _, part in arena:GetChildren() do
			if part:IsA("BasePart") and part ~= backdrop then
				paint(part, if part == floor then category.floor else category.frame)
			end
		end
	end

	local function popBall()
		state = "popping"
		tilt = Vector3.zero
		ball.popUp(startPad.Position, function()
			state = if clockRunning then "running" else "ready"
		end)
	end

	-- Every fresh attempt first checks that the phone is flat
	local function restart()
		ball.hide()
		clockRunning = false
		if not (inRun and level.number > 1) then
			falls = 0 -- a run counts its falls across all three mazes
		end
		state = "flat"
		kit.phone.awaitFlat(function()
			ui.setMode("play")
			popBall()
		end)
	end

	local function clearMaze()
		if maze then
			maze:Destroy()
			maze = nil
		end
	end

	-- Stops the round and clears the tray
	local function close()
		state = "closed"
		kit.phone.cancel()
		ball.hide()
		clearMaze()
		inRun = false
	end

	local function openMenu()
		close()
		state = "menu"
		menuHadMotion = tiltInput.hasMotion()
		view.updateMenu(save.best, save.bestRun, menuHadMotion)
		kit.showMenu()
	end

	local function loadMaze(id: string)
		level = MazeCatalog.getLevel(id)
		clearMaze()
		local category = level.category
		local copy = mazes:WaitForChild(id):Clone()
		startPad = copy:FindFirstChild("Start") :: BasePart
		goalPad = copy:FindFirstChild("Goal") :: BasePart
		holes = {}
		for _, hole in (copy:FindFirstChild("Holes") :: Instance):GetChildren() do
			if hole:IsA("BasePart") then
				table.insert(holes, hole)
				hole.Color = category.hole
				local rim = hole:FindFirstChild("Rim")
				if rim and rim:IsA("BasePart") then
					rim.Color = category.rim
				end
			end
		end
		for _, wall in (copy:FindFirstChild("Walls") :: Instance):GetChildren() do
			if wall:IsA("BasePart") then
				paint(wall, category.walls)
			end
		end
		applyTheme(category)

		-- The goal is a hole with a glowing green ring
		local cup = goalPad:Clone()
		cup.Name = "Cup"
		cup.Color = Color3.new(0, 0, 0)
		cup.Size *= Vector3.new(1, 0.72, 0.72)
		cup.CFrame += Vector3.new(0, 0.05, 0)
		cup.Parent = goalPad
		copy.Parent = workspace
		maze = copy
		view.setLevel(level, inRun)
	end

	local function play(id: string)
		if not MazeCatalog.isUnlocked(save.best, id) then
			return
		end
		kit.send("picked", id)
		kit.phone.prepare(function()
			loadMaze(id)
			restart()
		end)
	end

	local function startRun()
		local hardest = MazeCatalog.categories[#MazeCatalog.categories]
		if not tiltInput.hasMotion() or not MazeCatalog.isUnlocked(save.best, hardest.id .. 1) then
			return
		end
		inRun = true
		runTotal = 0
		tiltInput.keysUsed = false
		play(hardest.id .. 1)
	end

	local function fallInto(hole: BasePart)
		state = "falling"
		falls += 1
		effects.buzz()
		effects.ballLost()
		ball.dropInto(hole.Position, 1, function()
			ball.later(0.5, popBall) -- lets the losing sound finish; the clock keeps running
		end)
	end

	local function runNote(reply: any): string
		local run = reply and reply.run
		if tiltInput.keysUsed then
			return "Not ranked: runs are tilt only."
		elseif not run or not run.recorded then
			return "This run couldn't be recorded."
		elseif run.rank then
			return `You're #{run.rank} in the Top 10!`
		end
		return "Not in the Top 10 yet. Go again!"
	end

	local function win()
		state = "won"
		clockRunning = false
		local seconds = os.clock() - startedAt

		local id = level.id
		local previous = save.best[id]
		local starsBefore = kit.stars()
		if not previous or seconds < previous then
			save.best[id] = seconds
		end
		local result = {
			level = level,
			seconds = seconds,
			previous = previous,
			stars = MazeCatalog.getStars(id, seconds),
			falls = falls,
			next = MazeCatalog.getNext(id),
			newSkins = kit.newlyUnlockedSkins(starsBefore),
		}

		local isRun = inRun
		local runOver = isRun and level.number == MazeCatalog.LEVELS_PER_CATEGORY
		local previousRun = save.bestRun
		if isRun then
			runTotal += seconds
			if runOver and not tiltInput.keysUsed and runTotal < (previousRun or math.huge) then
				save.bestRun = runTotal
			end
		end
		local total, runFalls = runTotal, falls
		local note = "Checking the Top 10..."
		local resultShown = false
		local wonMaze = maze

		-- Roll to the middle of the cup, drop in, celebrate, then show the result
		local goal = goalPad.Position
		ball.centerOver(goal, function()
			effects.ballDrops()
			ball.dropInto(goal, 0.6, function()
				effects.buzz()
				effects.celebrate(goal)
				ball.later(1.1, function()
					if runOver then
						resultShown = true
						view.showRunResult(total, runFalls, previousRun, note)
					elseif isRun then
						play(result.next.id) -- straight on to the next maze
					else
						view.showResult(result)
					end
				end)
			end)
		end)

		task.spawn(function()
			local reply = kit.request("finished", id, seconds, not tiltInput.keysUsed)
			if not reply then
				warn("The server didn't record this time")
			end
			if runOver then
				note = runNote(reply)
				if resultShown and maze == wonMaze and ui.isShowing("result") then
					view.showRunResult(total, runFalls, previousRun, note)
				end
			end
		end)
	end

	local function updateRound()
		if state == "ready" and ball.distanceTo(startPad) > 1.5 then
			state = "running"
			clockRunning = true
			startedAt = os.clock()
			kit.send("started", level.id, inRun)
		end
		if state == "running" then
			if ball.distanceTo(goalPad) < goalPad.Size.Z / 2 then
				win()
			else
				for _, hole in holes do
					if ball.distanceTo(hole) < hole.Size.Z / 2 then
						fallInto(hole)
						break
					end
				end
			end
		end
		local earlier = if inRun then runTotal else 0
		if clockRunning then
			view.setTimer(earlier + os.clock() - startedAt, falls)
		elseif state ~= "won" then
			view.setTimer(earlier, falls)
		end
	end

	RunService.PreSimulation:Connect(function(deltaTime)
		if state == "closed" then
			return
		end
		local target, status = tiltInput.read()
		view.setStatus(status)
		if state == "menu" then
			-- A phone's sensor can take a moment to report in
			if tiltInput.hasMotion() ~= menuHadMotion and ui.isShowing("menu") then
				openMenu()
			end
			return
		elseif state == "flat" then
			return
		end
		tilt = tilt:Lerp(target, 1 - math.exp(-SMOOTHING * deltaTime))
		ball.push(tilt * MAX_ACCELERATION, ROLLING_DRAG)

		-- Safety net in case the ball ever escapes
		local offset = if state == "ready" or state == "running" then ball.part.Position - floor.Position else Vector3.zero
		if math.abs(offset.X) > floor.Size.X / 2 + 3 or math.abs(offset.Z) > floor.Size.Z / 2 + 3 or offset.Y < -5 then
			popBall()
		end
		updateRound()
	end)

	-- Camera.ViewportSize leaves out notch areas that are still drawn, so measure the full screen
	RunService:BindToRenderStep("MazeCamera", Enum.RenderPriority.Camera.Value + 1, function()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local screen = ui.fullScreenSize()
		if screen.Y <= 0 then
			screen = camera.ViewportSize
		end
		local halfTan = math.tan(math.rad(CAMERA_FOV / 2))
		local aspect = screen.X / math.max(screen.Y, 1)
		local halfX = floor.Size.X / 2 + 4
		local halfZ = floor.Size.Z / 2 + 8 -- room for the timer and buttons
		local height = math.max(halfZ / halfTan, halfX / (halfTan * aspect)) + 6
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = CAMERA_FOV
		camera.CFrame = CFrame.lookAt(floor.Position + Vector3.new(0, height, 0), floor.Position, Vector3.new(0, 0, -1))
	end)

	function ball.getMood(): string
		if state == "won" then
			return "cheering"
		elseif state == "falling" then
			return "shocked"
		elseif state == "running" then
			for _, hole in holes do
				if ball.distanceTo(hole) < hole.Size.Z / 2 + WORRY_DISTANCE then
					return "worried"
				end
			end
		end
		return "happy"
	end

	actions.play = function(id: string)
		inRun = false
		play(id)
	end
	actions.startRun = startRun
	actions.menu = openMenu
	actions.restart = function()
		if inRun then
			startRun() -- a run can only restart from its first maze
		else
			kit.send("picked", level.id) -- a new attempt
			restart()
		end
	end
	actions.level = function()
		tiltInput.levelNow(true)
	end
	actions.next = function()
		local nextLevel = MazeCatalog.getNext(level.id)
		if nextLevel then
			play(nextLevel.id)
		end
	end

	kit.setHelp({
		"<b>Roll to the green hole</b>",
		"Hold your phone flat with both hands and tilt it to roll the marble. Don't fall in the other holes!",
		"",
		"<b>Stars</b>",
		"The clock starts when the marble leaves its pad. Faster finishes earn more stars, and stars unlock new marbles.",
		"",
		"<b>Unlocking mazes</b>",
		"Finish a maze to open the next one.",
		"",
		"<b>Meltdown Run and the Top 10</b>",
		"The Top 10 is only for Meltdown Run: all three Total Meltdown mazes back to back, on one clock. Playing them one at a time doesn't count. Reach Total Meltdown to unlock it.",
	})
	kit.setBoards({ {
		id = "MeltdownRun",
		title = "Meltdown Run Top 10",
		detail = "All three Meltdown mazes, back to back. Tilt only.",
		empty = "Nobody has finished a Meltdown Run yet. Be the first!",
		format = function(seconds: number): string
			return string.format("%.2f", seconds)
		end,
		footer = function(): string
			return if save.bestRun
				then string.format("Your best run: %.2f", save.bestRun)
				else "You haven't finished a run yet"
		end,
	} })

	applyTheme(MazeCatalog.categories[1])
	return { openMenu = openMenu, close = close }
end

return Client
