--!strict
-- PROTOTYPE. Would a new player get through the setup without being told it's a setup?
-- The marble sleeps in a dish. Holding the phone flat wakes it, then it wants a star on the right and one further away.
-- Those moves teach the game how the phone tilts (TipLearner). Two more stars check that it learned it right.
-- Everyone is treated as a new player. A phone that's already set up keeps its own setup, and nothing is saved.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TiltMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arcade"):WaitForChild("TiltMath")) :: any
local PlainLight = require(script.Parent:WaitForChild("PlainLight")) :: any
local TipLearner = require(script.Parent:WaitForChild("TipLearner")) :: any
local TipPicture = require(script.Parent:WaitForChild("TipPicture")) :: any

local FLAT = Vector3.new(1, 0, 1)
local DISH_RADIUS = 8 -- of the flat part
local RIM_PIECES, RIM_HIGH, RIM_LEAN = 32, 3.6, 50 -- degrees from upright
local STAR_AWAY = 5.6 -- studs from the middle
local STAR_REACH = 2.5
local WAKE_SECONDS = 0.8 -- of holding it flat
local TIP_DEGREES = 9 -- a smaller tip isn't learned from
local LEVEL_DEGREES = 5 -- after a mistake the phone has to be this close to level before the next tip counts
local FULL_DEGREES, DEAD_DEGREES = 16, 1
-- The dish pulls the marble back to the middle, so how far it rolls shows how far the phone is tipped
local PULL, DRAG = 14, 4.5
local PUSH = PULL * DISH_RADIUS * 1.15 -- at full tilt
local BACKWARDS_SECONDS = 2.2 -- of steering away from a star before the game suspects itself
local CAMERA_FOV, CAMERA_LEAN = 40, 32 -- degrees, and degrees from straight down

-- What the player does, in order. star: where it is, flat, in STAR_AWAYs
local STEPS = {
	{ id = "sleeping", text = "Shh, it's asleep.\nHold your phone flat to wake it.", picture = "flat", star = nil },
	{ id = "right", text = "It's hungry!\nTip right to reach the star.", picture = "right", star = Vector3.new(1, 0, 0) },
	{ id = "away", text = "Yum! Now tip it away from you.", picture = "away", star = Vector3.new(0, 0, -1) },
	{ id = "check", text = "You've got it! Get this one too.", picture = nil, star = Vector3.new(-1, 0, 0) },
	{ id = "check", text = "Last one!", picture = nil, star = Vector3.new(0, 0, 1) },
} :: { any }

local WakeTest = {}

function WakeTest.new(kit: any): any
	local ui, effects, tilt = kit.ui, kit.effects, kit.tilt

	local ball: any = nil
	local dish: Folder? = nil
	local putLightBack: (() -> ())? = nil
	local star: Part? = nil
	local state: "closed" | "popping" | "playing" | "won" = "closed"
	local step = 1
	local learner: any = nil
	local axes: any = nil
	local neutral = Vector3.zero
	local flatFor, backwardsFor = 0, 0
	local startedAt, awokeAt = 0, 0
	local tries = 1
	local levelFirst = false -- whether the phone has to go back to level before anything counts
	local mood = "asleep"

	local label = ui.newLabel("WakeStatus", "", 22, Enum.Font.GothamBold, ui.gui)
	label.Position = UDim2.fromOffset(12, 8)
	label.Size = UDim2.new(1, -24, 0, 130)
	label.TextStrokeTransparency = 0.4
	ui.onlyIn(label, "wakeSleep", "wakeLearn", "wakeCheck", "wakeWon")
	local picture, setPicture = TipPicture.new(ui)
	picture.AnchorPoint = Vector2.new(0.5, 1)
	picture.Position = UDim2.new(0.5, 0, 1, -74)
	ui.onlyIn(picture, "wakeSleep", "wakeLearn")

	local function newPart(name: string, size: Vector3, frame: CFrame, color: Color3): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.Size = size
		part.CFrame = frame
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = dish
		return part
	end

	local function newDisc(name: string, across: number, top: number, color: Color3): Part
		local disc = newPart(name, Vector3.new(1, across, across), CFrame.new(0, top - 0.5, 0) * CFrame.Angles(0, 0, math.pi / 2), color)
		disc.Shape = Enum.PartType.Cylinder
		return disc
	end

	local function build()
		local folder = Instance.new("Folder")
		folder.Name = "WakeDish"
		dish = folder
		newDisc("Table", 260, -1.2, Color3.fromRGB(40, 22, 92))
		newDisc("Dish", DISH_RADIUS * 2 + 1, 0, Color3.fromRGB(40, 140, 190))
		local middle = newDisc("Middle", 5, 0.05, Color3.fromRGB(60, 165, 212))
		middle.CanCollide = false
		local wide = 2 * math.pi * (DISH_RADIUS + RIM_HIGH) / RIM_PIECES
		for index = 1, RIM_PIECES do
			local turned = CFrame.Angles(0, index / RIM_PIECES * 2 * math.pi, 0)
			local leaning = CFrame.new(0, -0.3, -DISH_RADIUS) * CFrame.Angles(math.rad(-RIM_LEAN), 0, 0)
			newPart("Rim", Vector3.new(wide, RIM_HIGH, 0.8), turned * leaning * CFrame.new(0, RIM_HIGH / 2, -0.4), Color3.fromRGB(30, 110, 170))
		end
		local treat = newPart("Star", Vector3.one * 1.8, CFrame.new(), Color3.fromRGB(255, 205, 70))
		treat.Shape = Enum.PartType.Ball
		treat.Material = Enum.Material.Neon
		treat.CanCollide = false
		star = treat
		folder.Parent = workspace
		putLightBack = PlainLight.open()
	end

	local function starSpot(): Vector3?
		local away = STEPS[step].star
		return if away then away * STAR_AWAY else nil
	end

	local function setStep(number: number)
		step = number
		local now = STEPS[step]
		label.Text = now.text
		backwardsFor = 0
		if now.picture then
			setPicture(now.picture)
		end
		ui.setMode(if now.id == "sleeping" then "wakeSleep" elseif now.id == "check" then "wakeCheck" else "wakeLearn")
	end

	local function start()
		state = "popping"
		learner = TipLearner.new()
		axes = nil
		flatFor, tries, mood, levelFirst = 0, 1, "asleep", false
		kit.showTray(false)
		if not dish then
			build()
		end
		ball = ball or kit.newBall(Vector3.new(0, 1.5, 0))
		function ball.getMood(): string
			return mood
		end
		setStep(1)
		startedAt = os.clock()
		ball.popUp(Vector3.zero, function()
			state = "playing"
		end)
	end

	local function wake()
		neutral = tilt.gravity()
		learner.setLevel(neutral)
		awokeAt = os.clock()
		mood = "happy"
		effects.chime(1)
		effects.buzz(0.6)
		ball.part.AssemblyLinearVelocity = Vector3.new(0, 22, 0) -- a little jump
		setStep(2)
	end

	-- Teaches the two tips again, from however the phone was held flat
	local function again(text: string)
		tries += 1
		levelFirst = true
		axes = nil
		learner.setLevel(neutral)
		mood = "worried"
		setStep(2)
		label.Text = `{text}\nHold it flat, then tip RIGHT.`
		setPicture("flat")
	end

	-- How what was learned compares with the phone's own setup, if it has one. Otherwise uses it until the player leaves
	local function compare(): string
		local known = kit.phone.known()
		if not known then
			local a = axes
			tilt.importCalibration({ a.level.X, a.level.Y, a.level.Z, a.right.X, a.right.Y, a.right.Z, a.away.X, a.away.Y, a.away.Z })
			return "New phone, now set up for this visit"
		end
		local off = math.max(
			TipLearner.degreesBetween(axes.right, Vector3.new(known[4], known[5], known[6])),
			TipLearner.degreesBetween(axes.away, Vector3.new(known[7], known[8], known[9]))
		)
		return if off < 45
			then string.format("Same directions as your own setup (%d° off)", math.round(off))
			else string.format("NOT the same as your own setup (%d° off)", math.round(off))
	end

	local function win()
		state = "won"
		mood = "cheering"
		local seconds = os.clock() - startedAt
		effects.buzz()
		effects.celebrate(ball.part.Position)
		local attempts = if tries == 1 then "first try" else `{tries} tries`
		label.Text = string.format("Ready to roll!\n%.0f seconds, %s\n%s", seconds, attempts, compare())
		label.TextSize = 20
		ui.setMode("wakeWon")
	end

	local function collect()
		mood = "cheering"
		effects.chime(step * 2)
		effects.buzz(0.5)
		if step == #STEPS then
			win()
		else
			setStep(step + 1)
		end
	end

	-- Where the marble is being tipped, length 0 to 1. Before the phone is understood, it's taken to be tipped the way it was asked
	local function readTip(gravity: Vector3): Vector3
		local id = STEPS[step].id
		if id == "sleeping" or state == "won" or levelFirst then
			return Vector3.zero
		elseif id == "check" then
			return TiltMath.fromGravity(gravity, neutral, axes, FULL_DEGREES, DEAD_DEGREES)
		end
		local degrees = if id == "right" then learner.tipped(gravity) else learner.tippedAcross(gravity)
		return STEPS[step].star * math.clamp((degrees - DEAD_DEGREES) / (FULL_DEGREES - DEAD_DEGREES), 0, 1)
	end

	local function play(gravity: Vector3, tip: Vector3, deltaTime: number)
		local id = STEPS[step].id
		local steady = learner.isSteady(gravity)
		if id == "sleeping" then
			flatFor = if learner.isFlat(gravity) and steady then flatFor + deltaTime else 0
			mood = if flatFor > WAKE_SECONDS * 0.5 then "worried" else "asleep" -- it stirs
			if flatFor > WAKE_SECONDS then
				wake()
			end
			return
		end
		if levelFirst then
			if learner.tipped(gravity) < LEVEL_DEGREES and steady then
				levelFirst = false
				mood = "happy"
				setStep(step)
			end
			return
		end
		local spot = starSpot() :: Vector3
		local toStar = (spot - ball.part.Position) * FLAT
		local there = toStar.Magnitude < STAR_REACH
		if id == "right" then
			if there and steady and learner.tipped(gravity) > TIP_DEGREES then
				learner.setRight(gravity)
				collect()
			end
		elseif id == "away" then
			if there and steady and learner.tippedAcross(gravity) > TIP_DEGREES then
				axes = learner.setAway(gravity)
				if axes then
					collect()
				else
					again("Hmm, one of those was the other way.")
				end
			end
		else
			local wrong = tip.Magnitude > 0.35 and tip.Unit:Dot(toStar.Unit) < -0.6 and toStar.Magnitude > STAR_AWAY
			backwardsFor += if wrong then deltaTime else 0
			if there then
				collect()
			elseif backwardsFor > BACKWARDS_SECONDS then
				again("Was it going the wrong way?")
			end
		end
	end

	RunService.PreSimulation:Connect(function(deltaTime: number)
		if state ~= "playing" and state ~= "won" then
			return
		end
		local gravity = tilt.gravity()
		if gravity.Magnitude < 0.01 then
			return
		end
		learner.feel(gravity, deltaTime)
		local tip = readTip(gravity)
		ball.push(tip * PUSH - ball.part.Position * FLAT * PULL, DRAG)
		if state == "playing" then
			play(gravity, tip, deltaTime)
			if math.abs(ball.part.Position.Y) > 30 then
				start() -- in case the marble ever escapes
			end
		end
	end)

	-- Runs after the game's own camera, and only while the test is open
	RunService:BindToRenderStep("WakeCamera", Enum.RenderPriority.Camera.Value + 3, function()
		local camera = workspace.CurrentCamera
		if state == "closed" or not camera then
			return
		end
		local screen = ui.fullScreenSize()
		local halfTan = math.tan(math.rad(CAMERA_FOV / 2))
		local aspect = math.min(screen.X / math.max(screen.Y, 1), 1)
		local distance = (DISH_RADIUS + 3.4) / (halfTan * aspect)
		local lean = math.rad(CAMERA_LEAN)
		local target = Vector3.new(0, 0, 1)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = CAMERA_FOV
		camera.CFrame = CFrame.lookAt(target + Vector3.new(0, math.cos(lean), math.sin(lean)) * distance, target)
		ball.facing = (camera.CFrame.Position - ball.part.Position).Unit
		local spot = starSpot()
		local treat = star :: Part
		treat.Transparency = if spot and state == "playing" then 0 else 1
		treat.Position = (spot or Vector3.zero) + Vector3.new(0, 1.6 + 0.35 * math.sin(os.clock() * 5), 0)
		if mood == "cheering" and state == "playing" and os.clock() - awokeAt > 1 then
			mood = "happy"
		end
	end)

	local function close()
		if state == "closed" then
			return
		end
		state = "closed"
		ball.hide()
		if dish then
			dish:Destroy()
			dish, star = nil, nil
		end
		if putLightBack then
			putLightBack()
			putLightBack = nil
		end
		kit.showTray(true)
	end
	local function leave()
		close()
		kit.back()
	end
	-- For playing somewhere that the phone can't be flat, like in bed
	local function startLikeThis()
		if state == "playing" and STEPS[step].id == "sleeping" then
			wake()
		end
	end
	local function wrongWay()
		if state == "playing" then
			again("OK, let's try again.")
		end
	end
	ui.onlyIn(ui.newBar("WakeSleepBar", { { "Menu", leave }, { "I can't hold it flat", startLikeThis } }), "wakeSleep")
	ui.onlyIn(ui.newBar("WakeLearnBar", { { "Menu", leave } }), "wakeLearn")
	ui.onlyIn(ui.newBar("WakeCheckBar", { { "Menu", leave }, { "Wrong way?", wrongWay } }), "wakeCheck")
	ui.onlyIn(ui.newBar("WakeWonBar", { { "Menu", leave }, { "Again", start } }), "wakeWon")

	return {
		name = "Wake-up dish",
		close = close,
		open = function()
			kit.hideBalls()
			start()
		end,
	}
end

return WakeTest
