--!strict
-- Reads the phone's tilt, with keyboard and thumbstick as a fallback, and runs calibration.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local TiltMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arcade"):WaitForChild("TiltMath")) :: any

local MAX_TILT_DEGREES = 25 -- phone angle that gives full force
local DEAD_ZONE_DEGREES = 1

local TiltInput = {}

-- Keyboard / gamepad fallback
local inputs = Instance.new("InputContext")
inputs.Name = "BallInputs"

local roll = Instance.new("InputAction")
roll.Name = "Roll"
roll.Type = Enum.InputActionType.Direction2D
roll.Parent = inputs

local function bindKeys(up: Enum.KeyCode, down: Enum.KeyCode, left: Enum.KeyCode, right: Enum.KeyCode)
	local binding = Instance.new("InputBinding")
	binding.Up, binding.Down, binding.Left, binding.Right = up, down, left, right
	binding.Parent = roll
end
bindKeys(Enum.KeyCode.W, Enum.KeyCode.S, Enum.KeyCode.A, Enum.KeyCode.D)
bindKeys(Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right)

local stick = Instance.new("InputBinding")
stick.KeyCode = Enum.KeyCode.Thumbstick1
stick.Parent = roll
inputs.Parent = Players.LocalPlayer:WaitForChild("PlayerScripts")

-- Motion sensor. Studio has none, so tests can set a FakeGravity attribute on Workspace.
local function fakeGravity(): Vector3?
	return if RunService:IsStudio() then workspace:GetAttribute("FakeGravity") :: Vector3? else nil
end

local function hasMotion(): boolean
	return UserInputService.GyroscopeEnabled or UserInputService.AccelerometerEnabled or fakeGravity() ~= nil
end

local function readGravity(): Vector3
	return fakeGravity() or UserInputService:GetDeviceGravity().Position
end

local axes = TiltMath.DEFAULT_AXES
local calibrated = false -- true once this device's own axes are known
local neutral: Vector3? = nil
local levelAt = os.clock() + 1

-- How far from flat still counts as flat, in degrees
local FLAT_DEGREES = 10
local TRUE_FLAT = Vector3.new(0, -1, 0) -- screen facing straight up

-- An angle the player chose on purpose, so they aren't asked about it again
local chosenAngle: Vector3? = nil

local function degreesBetween(a: Vector3, b: Vector3): number
	return math.deg(math.atan2(a:Cross(b).Magnitude, a:Dot(b)))
end

-- Returns nil if there's no motion sensor. Otherwise whether the phone is held flat (or at the
-- angle the player chose), and which way it's leaning, for the on-screen bubble.
function TiltInput.checkFlat(): (boolean?, Vector3)
	if not hasMotion() then
		return nil, Vector3.zero
	end
	local gravity = readGravity()
	if gravity.Magnitude < 0.01 then
		return false, Vector3.zero
	end
	local lean = TiltMath.fromGravity(gravity, axes.level, axes, 45, 0)
	local flat = degreesBetween(gravity, TRUE_FLAT) <= FLAT_DEGREES
		or degreesBetween(gravity, axes.level) <= FLAT_DEGREES
	if not flat and chosenAngle then
		flat = degreesBetween(gravity, chosenAngle) <= FLAT_DEGREES
	end
	return flat, lean
end

-- The angle the phone is at right now becomes "flat". chosen = the player asked for this angle.
function TiltInput.levelNow(chosen: boolean)
	if not hasMotion() then
		return
	end
	local gravity = readGravity()
	if gravity.Magnitude < 0.01 then
		neutral = nil -- use the first real reading instead
		return
	end
	neutral = gravity
	if chosen then
		chosenAngle = gravity
	end
end

function TiltInput.hasMotion(): boolean
	return hasMotion()
end

-- The raw gravity reading, in the phone's own axes
function TiltInput.gravity(): Vector3
	return readGravity()
end

-- Set whenever keys or a thumbstick steer. Reset it before anything that should be tilt only.
TiltInput.keysUsed = false

-- Returns the roll direction (length 0 to 1) and a message for the player, usually empty
function TiltInput.read(): (Vector3, string)
	local keys = roll:GetState() :: Vector2
	if keys.Magnitude > 0.15 then
		TiltInput.keysUsed = true
		local direction = Vector3.new(keys.X, 0, -keys.Y)
		return if direction.Magnitude > 1 then direction.Unit else direction, ""
	end
	if not hasMotion() then
		return Vector3.zero, "No motion sensor: use WASD, arrows or a thumbstick"
	end
	local gravity = readGravity()
	if gravity.Magnitude < 0.01 then
		return Vector3.zero, "Waiting for motion sensor"
	end
	if not neutral then
		if os.clock() < levelAt then
			return Vector3.zero, "Hold your phone level"
		end
		neutral = gravity
	end
	return TiltMath.fromGravity(gravity, neutral, axes, MAX_TILT_DEGREES, DEAD_ZONE_DEGREES), ""
end

-- Guided calibration: three poses teach the game which way is which
local STEPS = {
	"Quick setup, 1 of 3\n\nLet's teach the game how your phone tilts.\n\nHold it FLAT, like a tray, then tap Next.",
	"Quick setup, 2 of 3\n\nDip the RIGHT edge down and hold it there, then tap Next.",
	"Quick setup, 3 of 3\n\nGo back to flat, then dip the TOP edge away from you. Hold it and tap Next.",
}
local step = 1
local samples: { Vector3 } = {}
local resultText = ""
local failed = false

-- True if there's a motion sensor whose axes haven't been learned on this device
function TiltInput.needsSetup(): boolean
	return hasMotion() and not calibrated
end

-- Calibration as nine plain numbers, so it can be saved
function TiltInput.exportCalibration(): { number }
	local l, r, a = axes.level, axes.right, axes.away
	return { l.X, l.Y, l.Z, r.X, r.Y, r.Z, a.X, a.Y, a.Z }
end

function TiltInput.importCalibration(n: { number })
	axes = {
		level = Vector3.new(n[1], n[2], n[3]),
		right = Vector3.new(n[4], n[5], n[6]),
		away = Vector3.new(n[7], n[8], n[9]),
	}
	calibrated = true
end

function TiltInput.startCalibration()
	step = 1
	samples = {}
	failed = false
end

function TiltInput.calibrationText(): string
	return STEPS[step] or resultText
end

function TiltInput.calibrationButton(): string
	return if step <= #STEPS then "Next" elseif failed then "Try again" else "Done"
end

-- Takes a reading and moves on. Returns "learned" when calibration has just worked and "done" once
-- the player has dismissed the result.
function TiltInput.nextCalibrationStep(): string
	if step > #STEPS then
		if failed then
			TiltInput.startCalibration()
			return "next"
		end
		return "done"
	end
	samples[step] = readGravity()
	step += 1
	if step > #STEPS then
		local learned, problem = TiltMath.calibrate(samples[1], samples[2], samples[3])
		if learned then
			axes = learned
			neutral = samples[1]
			chosenAngle = nil
			calibrated = true
			resultText = "All set!\n\nWe'll remember this phone."
			return "learned"
		end
		failed = true
		resultText = `That didn't work: {problem}.`
	end
	return "next"
end

return TiltInput
