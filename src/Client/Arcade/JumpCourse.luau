--!strict
-- PROTOTYPE. Tilt to roll and lift to jump, together: climb three ledges to the goal.
-- Remove this, and its few lines in the Arcade script, once a real jumping game exists.

local RunService = game:GetService("RunService")

-- Tuning
local MAX_ACCELERATION = 50 -- studs/s^2 at full tilt, on the ground and in the air
local ROLLING_DRAG = 0.8
local SMOOTHING = 18
local BALL_GRAVITY = 90 -- studs/s^2; gentler than the world's, for floatier jumps
local MIN_JUMP, MAX_JUMP = 6, 13 -- studs high, for the gentlest and the fullest lift
local COYOTE_SECONDS = 0.12 -- a jump still counts this soon after rolling off an edge
local CAMERA_FOV = 40
local CAMERA_LEAN = 24 -- degrees from straight down, so the fronts of the ledges show

-- From the bottom of the tray to the top. Each step up is bigger than the last.
local LEDGES = {
	{ top = 3, front = 16, color = Color3.fromRGB(92, 184, 214) },
	{ top = 7.5, front = -2, color = Color3.fromRGB(255, 196, 84) },
	{ top = 14, front = -19, color = Color3.fromRGB(245, 128, 150) },
}
local BACK = -36 -- z of the far end of the tray

local JumpCourse = {}

-- kit: { ui, effects, tilt, lift, phone, newBall(position), hideBalls(), back() }
function JumpCourse.new(kit: any): { open: () -> (), close: () -> () }
	local ui, effects, tilt, lift, phone = kit.ui, kit.effects, kit.tilt, kit.lift, kit.phone

	local floor = workspace:WaitForChild("Arena"):WaitForChild("Floor") :: BasePart
	local center = Vector3.new(floor.Position.X, 0, floor.Position.Z)
	local width, length = floor.Size.X, floor.Size.Z
	local startSpot = center + Vector3.new(0, 0, 29)
	local goalSpot = center + Vector3.new(0, LEDGES[#LEDGES].top, -29)

	local ball: any = nil
	local course: Folder? = nil
	local state: "closed" | "waiting" | "playing" | "won" = "closed"
	local smoothTilt = Vector3.zero
	local groundedAt, leftGroundAt = 0, 0
	local airborne = false
	local jumps = 0
	local startedAt: number? = nil

	local function newPart(name: string, size: Vector3, position: Vector3, color: Color3): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.Size = size
		part.Position = position
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = course
		return part
	end

	local function newDisc(name: string, spot: Vector3, across: number, color: Color3, lit: boolean)
		local disc = newPart(name, Vector3.new(0.1, across, across), spot, color)
		disc.Shape = Enum.PartType.Cylinder
		disc.CFrame = CFrame.new(spot) * CFrame.Angles(0, 0, math.pi / 2)
		disc.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		disc.CanCollide = false
		disc.CanQuery = false
	end

	local function build()
		local folder = Instance.new("Folder")
		folder.Name = "JumpCourse"
		course = folder
		for index, ledge in LEDGES do
			local depth = ledge.front - BACK
			local middle = center + Vector3.new(0, ledge.top / 2, (ledge.front + BACK) / 2)
			newPart(`Ledge{index}`, Vector3.new(width, ledge.top, depth), middle, ledge.color)
			-- A bright lip shows where the edge is
			local lipSpot = center + Vector3.new(0, ledge.top, ledge.front - 0.4)
			local lip = newPart("Lip", Vector3.new(width, 0.1, 0.8), lipSpot, Color3.new(1, 1, 1))
			lip.CanCollide = false
			lip.CanQuery = false
		end
		-- Invisible walls, so a jump can't clear the sides of the tray
		for _, side in { -1, 1 } do
			local ends = newPart("Barrier", Vector3.new(width + 4, 80, 2), center + Vector3.new(0, 40, side * (length / 2 + 1)), Color3.new())
			local sides = newPart("Barrier", Vector3.new(2, 80, length + 4), center + Vector3.new(side * (width / 2 + 1), 40, 0), Color3.new())
			for _, wall in { ends, sides } do
				wall.Transparency = 1
				wall.CanQuery = false
			end
		end
		newDisc("Start", startSpot, 5, Color3.fromRGB(70, 200, 255), true)
		newDisc("Goal", goalSpot, 6, Color3.fromRGB(60, 235, 130), true)
		newDisc("Cup", goalSpot + Vector3.new(0, 0.05, 0), 4.3, Color3.new(), false)
		folder.Parent = workspace
	end

	local label = ui.newLabel("JumpStatus", "", 20, Enum.Font.GothamBold, ui.gui)
	label.Position = UDim2.fromOffset(12, 4)
	label.Size = UDim2.new(1, -24, 0, 56)
	label.TextStrokeTransparency = 0.4
	ui.onlyIn(label, "jumpPlay", "jumpWon")

	local function close()
		state = "closed"
		lift.stop()
		phone.cancel()
		if ball then
			ball.hide()
		end
		if course then
			course:Destroy()
			course = nil
		end
	end

	local function jump(strength: number)
		if state ~= "playing" or os.clock() - groundedAt > COYOTE_SECONDS then
			return
		end
		groundedAt = 0 -- no second jump until it lands
		airborne = true
		leftGroundAt = os.clock()
		jumps += 1
		local height = MIN_JUMP + (MAX_JUMP - MIN_JUMP) * strength
		local velocity = ball.part.AssemblyLinearVelocity
		ball.part.AssemblyLinearVelocity = Vector3.new(velocity.X, math.sqrt(2 * BALL_GRAVITY * height), velocity.Z)
		effects.buzz()
		effects.ballAppears(ball.part.Position - Vector3.new(0, ball.part.Size.Y / 2, 0))
	end

	local function start()
		state = "waiting"
		jumps = 0
		startedAt = nil
		airborne = false
		smoothTilt = Vector3.zero
		if not course then
			build()
		end
		ball = ball or kit.newBall(center + Vector3.new(0, 3, 0))
		function ball.getMood(): string
			return if state == "won" or airborne then "cheering" else "happy"
		end
		ball.hide()
		phone.awaitFlat(function()
			ui.setMode("jumpPlay")
			lift.listen(jump)
			ball.popUp(startSpot, function()
				state = "playing"
				groundedAt = os.clock()
			end)
		end)
	end

	local function win()
		state = "won"
		lift.stop()
		local seconds = os.clock() - (startedAt or os.clock())
		ball.centerOver(goalSpot, function()
			effects.ballDrops()
			ball.dropInto(goalSpot, 0.6, function()
				ball.hide()
				effects.buzz()
				effects.celebrate(goalSpot)
				label.Text = string.format("You made it!\n%.1f seconds, %d jumps", seconds, jumps)
				ui.setMode("jumpWon")
			end)
		end)
	end

	local floorCheck = RaycastParams.new()
	floorCheck.FilterType = Enum.RaycastFilterType.Exclude

	local function isGrounded(): boolean
		local part = ball.part
		if part.AssemblyLinearVelocity.Y > 8 then
			return false -- on the way up
		end
		floorCheck.FilterDescendantsInstances = { part }
		return workspace:Raycast(part.Position, Vector3.new(0, -(part.Size.Y / 2 + 0.35), 0), floorCheck) ~= nil
	end

	RunService.PreSimulation:Connect(function(deltaTime: number)
		if state ~= "playing" then
			return
		end
		if not course then
			return
		end
		local grounded = isGrounded()
		if grounded then
			if airborne and os.clock() - leftGroundAt > 0.15 then
				airborne = false
				effects.ballDrops()
			end
			if not airborne then
				groundedAt = os.clock()
			end
		end

		local target = tilt.read()
		smoothTilt = smoothTilt:Lerp(target, 1 - math.exp(-SMOOTHING * deltaTime))
		local float = if grounded then 0 else workspace.Gravity - BALL_GRAVITY
		ball.push(smoothTilt * MAX_ACCELERATION + Vector3.new(0, float, 0), ROLLING_DRAG)

		local position = ball.part.Position
		if not startedAt and ((position - startSpot) * Vector3.new(1, 0, 1)).Magnitude > 1.5 then
			startedAt = os.clock()
		end
		label.Text = if startedAt
			then string.format("%.1f   Jumps %d", os.clock() - startedAt, jumps)
			else "Tilt to roll, lift to jump\nKeep both hands on the phone!"

		local toGoal = (position - goalSpot) * Vector3.new(1, 0, 1)
		if grounded and toGoal.Magnitude < 2.4 and position.Y > goalSpot.Y then
			win()
		elseif position.Y < -5 or position.Y > 75 then
			start() -- in case the ball ever escapes
		end
	end)

	-- Runs after the game's own camera, and only while the course is open
	RunService:BindToRenderStep("JumpCamera", Enum.RenderPriority.Camera.Value + 3, function()
		local camera = workspace.CurrentCamera
		if not course or not camera then
			return
		end
		local screen = ui.fullScreenSize()
		local halfTan = math.tan(math.rad(CAMERA_FOV / 2))
		local aspect = screen.X / math.max(screen.Y, 1)
		local distance = math.max((length / 2 + 8) / halfTan, (width / 2 + 5) / (halfTan * aspect)) + 14
		local lean = math.rad(CAMERA_LEAN)
		local target = center + Vector3.new(0, 4, 0)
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
	ui.onlyIn(ui.newBar("JumpBar", { { "Menu", leave }, { "Restart", start }, { "Level", level } }), "jumpPlay")
	ui.onlyIn(ui.newBar("JumpWonBar", { { "Menu", leave }, { "Again", start } }), "jumpWon")

	return {
		close = close,
		open = function()
			kit.hideBalls()
			phone.prepare(start)
		end,
	}
end

return JumpCourse
