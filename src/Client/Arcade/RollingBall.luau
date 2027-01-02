--!strict
-- The arcade's ball: rolls, pops up, drops into holes, and wears the player's skin.
-- It exists only on this device, so there is no network lag.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local BallLook = require(script.Parent:WaitForChild("BallLook")) :: any
local Effects = require(script.Parent:WaitForChild("Effects")) :: any

local DIAMETER = 3
local BUZZ_MIN_SPEED = 12
local HARD_HIT = 45 -- studs/s that buzzes the most, for a ball with softBuzz
local FLAT = Vector3.new(1, 0, 1)

local RollingBall = {}
RollingBall.DIAMETER = DIAMETER

local made = 0

-- quiet: its bumps don't buzz the phone. For balls that aren't the player's
function RollingBall.new(skin: any, position: Vector3, quiet: boolean?): any
	made += 1
	local part = Instance.new("Part")
	part.Name = "Ball"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * DIAMETER
	part.CustomPhysicalProperties = PhysicalProperties.new(2, 0.6, 0.45, 1, 10)
	part.Anchored = true

	local attachment = Instance.new("Attachment")
	attachment.Parent = part

	local push = Instance.new("VectorForce")
	push.Attachment0 = attachment
	push.RelativeTo = Enum.ActuatorRelativeTo.World
	push.ApplyAtCenterOfMass = true
	push.Force = Vector3.zero
	push.Parent = part

	part.Position = position
	part.Parent = workspace -- must be in Workspace before BindToCollisionSummaries
	local updateLook, setSkin = BallLook.dress(part, skin)

	local ball: any
	local lastBuzz = 0
	part:BindToCollisionSummaries(function(summaries: { any })
		for _, hit in summaries do
			local speed = math.abs(hit.RelativeVelocity:Dot(hit.Normal))
			if not quiet and math.abs(hit.Normal.Y) < 0.5 and speed > BUZZ_MIN_SPEED and os.clock() - lastBuzz > 0.1 then
				lastBuzz = os.clock()
				Effects.buzz(if ball and ball.softBuzz then math.clamp(speed / HARD_HIT, 0.25, 1) else nil)
			end
			if ball and ball.onHit then
				ball.onHit(if hit.Part0 == part then hit.Part1 else hit.Part0, speed, math.abs(hit.Normal.Y) >= 0.5)
			end
		end
	end)

	-- facing: the side its face is on. Up, for cameras that look down on it; otherwise, toward the camera
	-- onHit: a game can set this to know what the ball touches: (the other part, studs/s into it, whether it's the ground)
	-- softBuzz: a game can set this to make light bumps buzz less than hard ones
	ball = { part = part, setSkin = setSkin, facing = Vector3.yAxis, onHit = nil, softBuzz = false }
	local turn = 0 -- changes whenever pending animations and delays should be dropped
	local tween: Tween? = nil

	-- Freezes the ball and drops anything still waiting to happen to it
	function ball.cancel()
		turn += 1
		if tween then
			tween:Cancel()
			tween = nil
		end
		part.Anchored = true
	end

	-- A hidden ball mustn't be solid: every game keeps its own ball in the same tray, so it would
	-- block the next game's ball without being seen
	function ball.hide()
		ball.cancel()
		part.Transparency = 1
		part.CanCollide = false
	end

	-- Like task.delay, but dropped if the ball is cancelled first
	function ball.later(seconds: number, action: () -> ())
		local now = turn
		task.delay(seconds, function()
			if turn == now then
				action()
			end
		end)
	end

	local function animate(info: TweenInfo, goal: { [string]: any }, onDone: () -> ())
		local now = turn
		part.Anchored = true
		local animation = TweenService:Create(part, info, goal)
		tween = animation
		animation.Completed:Once(function(playbackState)
			if turn == now and playbackState == Enum.PlaybackState.Completed then
				onDone()
			end
		end)
		animation:Play()
	end

	-- Pops up out of a pad on the floor, then the player has control. floor: its height, if it isn't the tray's 0
	function ball.popUp(pad: Vector3, onReady: () -> (), floor: number?)
		local height = floor or 0
		ball.cancel()
		part.Size = Vector3.one * 0.3
		part.CFrame = CFrame.new(pad.X, height, pad.Z)
		part.Transparency = 0
		part.CanCollide = true
		Effects.ballAppears(pad)
		animate(TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = Vector3.one * DIAMETER,
			CFrame = CFrame.new(pad.X, height + DIAMETER / 2 + 0.05, pad.Z),
		}, function()
			part.Anchored = false
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
			onReady()
		end)
	end

	-- Falls through the floor at a hole. scale: how much it shrinks on the way, 1 for not at all.
	-- bottom: how high its middle ends up, if it isn't out of sight under the tray
	function ball.dropInto(hole: Vector3, scale: number, onDone: () -> (), bottom: number?)
		animate(TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			CFrame = CFrame.new(hole.X, bottom or -DIAMETER, hole.Z),
			Size = Vector3.one * DIAMETER * scale,
		}, onDone)
	end

	-- Rolls to the middle of a hole without falling in yet
	function ball.centerOver(hole: Vector3, onDone: () -> ())
		local over = CFrame.new(hole.X, part.Position.Y, hole.Z)
		animate(TweenInfo.new(0.15, Enum.EasingStyle.Linear), { CFrame = over }, onDone)
	end

	-- acceleration: studs/s^2 along the floor. drag: how quickly it slows down on its own.
	function ball.push(acceleration: Vector3, drag: number)
		push.Force = (acceleration - part.AssemblyLinearVelocity * FLAT * drag) * part.AssemblyMass
	end

	-- Distance along the floor to the middle of a part
	function ball.distanceTo(other: BasePart): number
		return ((part.Position - other.Position) * FLAT).Magnitude
	end

	-- The game can replace this: returns "happy", "worried", "shocked", "agape", "asleep" or "cheering"
	function ball.getMood(): string
		return "happy"
	end
	RunService:BindToRenderStep(`BallLook{made}`, Enum.RenderPriority.Camera.Value + 2, function()
		updateLook(ball.getMood(), ball.facing)
	end)

	return ball
end

return RollingBall
