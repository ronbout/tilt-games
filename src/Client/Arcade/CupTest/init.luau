--!strict
-- PROTOTYPE. Ball in a Cup: lift to flick the ball up on its string, tilt to get the cup under it.
-- No score yet. `finished` is where a catch or a miss is reported, so scoring can start there.
-- When this becomes a real game, move the folder to Shared/Games and this file becomes its Client.

local RunService = game:GetService("RunService")

local CupPhysics = require(script:WaitForChild("CupPhysics")) :: any
local CupScene = require(script:WaitForChild("CupScene")) :: any
local CupSettings = require(script:WaitForChild("CupSettings")) :: any

local CENTER = Vector3.new(0, 80, 0) -- the middle of the cup's opening when the phone is flat
local CAMERA_FOV = 40
local CAMERA_PITCH = 24 -- degrees down, so the inside of the cup shows
local VIEW_MIDDLE = Vector3.new(0, -4, 0) -- from the center
local VIEW_HALF_HEIGHT, VIEW_HALF_WIDTH = 28, 15
local FRONT = 3 -- how far in front of the cup's edge the ball hangs
local PASS_SPEED = 14 -- how quickly the ball moves between hanging in front of the cup and falling into it

local SAYINGS = {
	catch = "Caught it!",
	close = "So close!",
	miss = "Missed. Flick again!",
	short = "A bit more lift!",
}

local CupTest = {}

-- kit: { ui, effects, tilt, lift, phone, newBall(position), hideBalls(), showTray(shown), back() }
function CupTest.new(kit: any): { open: () -> (), close: () -> () }
	local ui, effects, tilt, lift, phone = kit.ui, kit.effects, kit.tilt, kit.lift, kit.phone

	local ball: any = nil
	local scene: any = nil
	local sim: any = nil
	local state: "closed" | "waiting" | "playing" = "closed"
	local level = CupSettings.levels[1]
	local inFront = 1 -- 1 when the ball is in front of the cup, 0 when it's in line with it
	local mood = "happy"

	local label = ui.newLabel("CupStatus", "", 22, Enum.Font.GothamBold, ui.gui)
	label.Position = UDim2.fromOffset(12, 4)
	label.Size = UDim2.new(1, -24, 0, 60)
	label.TextStrokeTransparency = 0.4
	ui.onlyIn(label, "cupPlay")

	-- The ball hangs in front of the cup, passes in front of it on the way up, and then lines up to fall in
	local function draw(deltaTime: number)
		local offset = sim.position - sim.frame.Position
		local dropping = sim.phase == "caught" or (offset.Y > 0 and sim.velocity.Y < 0)
		inFront += ((if dropping then 0 else 1) - inFront) * (1 - math.exp(-PASS_SPEED * deltaTime))
		local forward = Vector3.new(0, 0, CupPhysics.feel(level, "cupRadius") + FRONT)
		local shown = sim.position + forward * inFront
		ball.part.CFrame = CFrame.new(shown)
		scene.move(sim.frame)
		scene.drawString(sim.anchor() + Vector3.new(0, 0, 1.7), shown, CupPhysics.feel(level, "stringLength"))
	end

	-- result: "catch", "close", "miss" or "short"
	local function finished(result: string)
		label.Text = SAYINGS[result]
		mood = if result == "catch" then "cheering" elseif result == "short" then "happy" else "shocked"
	end

	local function react(event: string)
		if event == "flick" then
			label.Text = ""
			mood = "worried"
		elseif event == "rim" then
			effects.knock(0.5)
			effects.buzz()
		elseif event == "tip" then
			mood = "happy"
		else
			finished(event)
			if event == "catch" then
				effects.knock(1)
				effects.chime(3)
				effects.buzz()
			end
		end
	end

	local function start()
		state = "waiting"
		lift.stop()
		if scene then
			scene.destroy()
		end
		kit.showTray(false)
		scene = CupScene.new(CENTER, CupPhysics.feel(level, "cupRadius"))
		sim = CupPhysics.new(level, CENTER)
		inFront, mood = 1, "happy"
		if not ball then
			ball = kit.newBall(CENTER)
			ball.facing = Vector3.new(0, math.sin(math.rad(CAMERA_PITCH)), math.cos(math.rad(CAMERA_PITCH)))
			function ball.getMood(): string
				return mood
			end
		end
		ball.hide()
		ball.part.Transparency = 0
		draw(0)
		phone.awaitFlat(function()
			label.Text = "Little lift to flick the ball up.\nTilt to catch it!"
			ui.setMode("cupPlay")
			state = "playing"
			-- The speed usually starts the flick. This also teaches LiftInput which way is up on this phone.
			lift.listen(function(strength: number)
				if state == "playing" then
					local least, full = CupPhysics.feel(level, "enoughLift"), CupPhysics.feel(level, "fullLift")
					sim.flick(os.clock(), least + (full - least) * strength)
				end
			end)
		end)
	end

	local function close()
		if state == "closed" then
			return
		end
		state = "closed"
		lift.stop()
		phone.cancel()
		ball.hide()
		scene.destroy()
		scene = nil
		kit.showTray(true)
	end

	RunService.PreSimulation:Connect(function(deltaTime: number)
		if state ~= "playing" then
			return
		end
		local event = sim.step(os.clock(), deltaTime, tilt.read(), lift.speed(), lift.fastest)
		if event then
			react(event)
		end
		draw(deltaTime)
	end)

	-- Runs after the other cameras, and only while the cup is out
	RunService:BindToRenderStep("CupCamera", Enum.RenderPriority.Camera.Value + 3, function()
		local camera = workspace.CurrentCamera
		if not scene or not camera then
			return
		end
		local screen = ui.fullScreenSize()
		local halfTan = math.tan(math.rad(CAMERA_FOV / 2))
		local aspect = screen.X / math.max(screen.Y, 1)
		local distance = math.max(VIEW_HALF_HEIGHT / halfTan, VIEW_HALF_WIDTH / (halfTan * aspect))
		local pitch = math.rad(CAMERA_PITCH)
		local target = CENTER + VIEW_MIDDLE
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = CAMERA_FOV
		camera.CFrame = CFrame.lookAt(target + Vector3.new(0, math.sin(pitch), math.cos(pitch)) * distance, target)
	end)

	local bar, buttons
	bar, buttons = ui.newBar("CupBar", {
		{
			"Menu",
			function()
				close()
				kit.back()
			end,
		},
		{
			level.name,
			function()
				local levels = CupSettings.levels
				level = levels[table.find(levels, level) :: number % #levels + 1]
				buttons[2].Text = level.name
				start()
			end,
		},
		{
			"Level",
			function()
				tilt.levelNow(true)
			end,
		},
	})
	ui.onlyIn(bar, "cupPlay")

	return {
		close = close,
		open = function()
			kit.hideBalls()
			phone.prepare(start)
		end,
	}
end

return CupTest
