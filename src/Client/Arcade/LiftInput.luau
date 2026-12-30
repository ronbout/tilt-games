--!strict
-- Calls back when the player gives the phone a quick lift, and knows how fast it's moving up right now.
-- LiftDetector and SpeedMeter do the thinking.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local shared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arcade")
local LiftDetector = require(shared:WaitForChild("LiftDetector")) :: any
local SpeedMeter = require(shared:WaitForChild("SpeedMeter")) :: any
local TiltInput = require(script.Parent:WaitForChild("TiltInput")) :: any

local REST_SECONDS = 0.4
local BACKWARDS_COUNT = 2

local LiftInput = {}

-- Studio has no sensors, so tests can set a FakeAcceleration attribute on Workspace
local function fakeAcceleration(): Vector3?
	return if RunService:IsStudio() then workspace:GetAttribute("FakeAcceleration") :: Vector3? else nil
end

function LiftInput.available(): boolean
	return UserInputService.AccelerometerEnabled or fakeAcceleration() ~= nil
end

-- The raw reading, in the phone's own axes
function LiftInput.acceleration(): Vector3
	return fakeAcceleration() or UserInputService:GetDeviceAcceleration().Position
end

local flipped = false -- this phone reports up as down
local sureOfDirection = false
local listening = 0 -- changes whenever the current listener should stop
local connection: RBXScriptConnection? = nil
local meter = SpeedMeter.new()

function LiftInput.stop()
	listening += 1
	if connection then
		connection:Disconnect()
		connection = nil
	end
end

-- The phone's speed in m/s, up is positive. Only while listening.
function LiftInput.speed(): number
	return meter.speed
end

-- The fastest it moved up between two os.clock() times within the last second, and when.
-- For moments that need forgiving timing, such as hitting a ball.
function LiftInput.fastest(from: number, to: number): (number, number)
	return meter.fastest(from, to)
end

-- Listens for lifts until stop(). Best started while the phone is being held flat.
-- onLift: gets a strength from 0 (gentle) to 1 (full)
function LiftInput.listen(onLift: (strength: number) -> ())
	LiftInput.stop()
	local now = listening
	meter = SpeedMeter.new()
	task.spawn(function()
		local acceleration, gravity, count = Vector3.zero, Vector3.zero, 0
		local startedAt = os.clock()
		while os.clock() - startedAt < REST_SECONDS or gravity.Magnitude < 0.01 do
			acceleration += LiftInput.acceleration()
			gravity += TiltInput.gravity()
			count += 1
			RunService.PreSimulation:Wait()
			if listening ~= now then
				return
			end
		end
		local detector = LiftDetector.new(acceleration / count, gravity / count)
		if flipped then
			detector.direction = -detector.direction
		end

		local backwards = 0
		connection = RunService.PreSimulation:Connect(function()
			local push = detector.feed(os.clock(), LiftInput.acceleration(), TiltInput.gravity())
			meter.feed(os.clock(), detector.push)
			if not push or not LiftDetector.isDeliberate(push) then
				return
			end
			if push.up then
				sureOfDirection = true
			elseif sureOfDirection then
				return
			else
				-- Firm drops and never a lift: this phone must have up and down the other way round
				backwards += 1
				if backwards < BACKWARDS_COUNT then
					return
				end
				flipped = not flipped
				sureOfDirection = true
				detector.direction = -detector.direction
				meter = SpeedMeter.new()
			end
			onLift(LiftDetector.strength(push))
		end)
	end)
end

-- Some phones may only run the sensor while something is connected to this
UserInputService.DeviceAccelerationChanged:Connect(function() end)

return LiftInput
