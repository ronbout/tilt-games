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

local REST_SECONDS = 0.4 -- stillness needed to learn how the phone reads at rest
local MOST_REST_SECONDS = 1.5 -- stop waiting for stillness after this
local STILL = 0.1 -- g; readings that change more than this aren't still
local CLEAR_SPEED = 0.2 -- m/s; slower than this at a hit says nothing about direction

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

local listening = 0 -- changes whenever the current listener should stop
local connection: RBXScriptConnection? = nil
local meter = SpeedMeter.new()

-- Some phones may report up as down. We assume not, and swap only when the evidence runs out: each movement
-- the right way adds trust and each wrong way takes some. It can always swap back, because a player can fool
-- it, by dipping the phone before each lift for instance. Lifts and paddle hits show direction differently,
-- so each keeps its own guess and a mistake in one game can't spoil another.
type Guess = { flipped: boolean, trust: number }
local TRUST, MOST_TRUST = 3, 5
local liftGuess: Guess = { flipped = false, trust = TRUST }
local hitGuess: Guess = { flipped = false, trust = TRUST }
local detector: any = nil

-- Returns whether up and down have just been swapped
local function learn(guess: Guess, rightWay: boolean): boolean
	guess.trust = math.min(guess.trust + (if rightWay then 1 else -1), MOST_TRUST)
	if guess.trust > 0 then
		return false
	end
	guess.flipped = not guess.flipped
	guess.trust = TRUST
	if detector then
		detector.direction = -detector.direction
	end
	meter = SpeedMeter.new()
	return true
end

function LiftInput.stop()
	listening += 1
	detector = nil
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

-- Average readings with the phone at rest. A moving phone would be misread, so it waits for a still moment.
-- If there isn't one, it averages a longer stretch, where movements mostly cancel out.
-- Returns nil if this listener was stopped.
local function readRest(now: number): (Vector3?, Vector3?)
	local acceleration, gravity, count = Vector3.zero, Vector3.zero, 0 -- since it last moved
	local allAcceleration, allGravity, all = Vector3.zero, Vector3.zero, 0
	local first = Vector3.zero
	local startedAt = os.clock()
	local stillSince = startedAt
	while true do
		local push, down = LiftInput.acceleration(), TiltInput.gravity()
		if down.Magnitude > 0.01 then
			local limit = STILL * LiftDetector.unitFrom(down)
			if count == 0 or (push - first).Magnitude > limit then
				acceleration, gravity, count = Vector3.zero, Vector3.zero, 0
				first, stillSince = push, os.clock()
			end
			acceleration, gravity, count = acceleration + push, gravity + down, count + 1
			allAcceleration, allGravity, all = allAcceleration + push, allGravity + down, all + 1
			if os.clock() - stillSince >= REST_SECONDS then
				return acceleration / count, gravity / count
			elseif os.clock() - startedAt >= MOST_REST_SECONDS then
				return allAcceleration / all, allGravity / all
			end
		end
		RunService.PreSimulation:Wait()
		if listening ~= now then
			return nil, nil
		end
	end
end

local function start(guess: Guess, onPush: ((push: any) -> ())?, onReady: (() -> ())?)
	LiftInput.stop()
	local now = listening
	meter = SpeedMeter.new()
	task.spawn(function()
		local rest, down = readRest(now)
		if not rest or not down then
			return
		end
		local found = LiftDetector.new(rest, down)
		if guess.flipped then
			found.direction = -found.direction
		end
		detector = found
		connection = RunService.PreSimulation:Connect(function()
			local push = found.feed(os.clock(), LiftInput.acceleration(), TiltInput.gravity())
			meter.feed(os.clock(), found.push)
			if push and onPush and LiftDetector.isDeliberate(push) then
				onPush(push)
			end
		end)
		if onReady then
			onReady()
		end
	end)
end

-- Listens for lifts until stop(). Best started while the phone is being held flat.
-- onLift: gets a strength from 0 (gentle) to 1 (full)
function LiftInput.listen(onLift: (strength: number) -> ())
	start(liftGuess, function(push: any)
		if learn(liftGuess, push.up) or push.up then
			onLift(LiftDetector.strength(push))
		end
	end)
end

-- Only measures speed, until stop(), for games that hit things. Call noteHit after each hit.
-- onReady: runs once it knows how this phone reads at rest. Start the action then, not before.
function LiftInput.listenForSpeed(onReady: () -> ())
	start(hitGuess, nil, onReady)
end

-- Tells us when the player was trying to hit something, which is when the phone should be moving up
function LiftInput.noteHit(from: number, to: number)
	local up, down = meter.fastest(from, to), meter.fastestDown(from, to)
	if up >= CLEAR_SPEED and up > down then
		learn(hitGuess, true)
	elseif down >= CLEAR_SPEED and down > up * 2 then
		learn(hitGuess, false)
	end
end

-- Some phones may only run the sensor while something is connected to this
UserInputService.DeviceAccelerationChanged:Connect(function() end)

return LiftInput
