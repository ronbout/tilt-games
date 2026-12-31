--!strict
-- Spots a quick lift of the phone from its raw sensor readings. Pure math, so it can be tested in Studio.
-- Phones may disagree about units, direction, and whether gravity is included, so all three are worked
-- out from a reading taken while the phone is still.

local START = 0.12 -- g; movement gentler than this is ignored
local STOP = 0.05 -- g; a push is over once it drops below this
local MIN_SPEED = 0.25 -- m/s; slower pushes are ignored, such as the little dip before a lift
local MAX_SECONDS = 0.8 -- a longer push is not a quick lift
local QUIET_SECONDS = 0.2 -- stillness needed before the next movement counts
local MAX_GAP = 0.1 -- seconds between readings before we start over
local DRIFT_SECONDS = 3
local G = 9.81

-- One quick push. up: lifted rather than dropped. speed: m/s reached. peak: g. seconds: how long it took.
export type Push = { up: boolean, speed: number, peak: number, seconds: number }
export type Detector = {
	includesGravity: boolean,
	direction: number, -- 1 or -1; may be corrected by the caller after watching some real lifts
	push: number, -- the latest reading: how hard the phone is being pushed up, in g
	feed: (time: number, acceleration: Vector3, gravity: Vector3) -> Push?,
}

local LiftDetector = {}

-- Tuned on a real Android phone: comfortable lifts were 0.36 to 0.58 m/s with a push of 0.4 to 0.9 g,
-- and ordinary tilting never registered. Wobbles can reach the speed, but not the push.
local LIFT_SPEED = 0.28 -- m/s
local LIFT_PEAK = 0.25 -- g
local FULL_SPEED = 0.85 -- m/s; lifting harder than this gains nothing, so nobody needs to

-- Quick and firm enough to be on purpose, in either direction
function LiftDetector.isDeliberate(push: Push): boolean
	return push.speed >= LIFT_SPEED and push.peak >= LIFT_PEAK
end

function LiftDetector.isLift(push: Push): boolean
	return push.up and LiftDetector.isDeliberate(push)
end

-- 0 for the gentlest lift, 1 for a full one
function LiftDetector.strength(push: Push): number
	return math.clamp((push.speed - LIFT_SPEED) / (FULL_SPEED - LIFT_SPEED), 0, 1)
end

-- How big 1 g is in this phone's units, going by its gravity reading
function LiftDetector.unitFrom(gravity: Vector3): number
	return if gravity.Magnitude > 5 then G else 1
end

-- rest and gravity: average readings with the phone held still
function LiftDetector.new(rest: Vector3, gravity: Vector3): Detector
	-- At rest a sensor reads either about 1 g or about nothing. Halfway between, so that a phone that wasn't
	-- quite still can't be taken for the wrong kind, which would turn its lifts upside down.
	local includesGravity = rest.Magnitude > 0.5 * LiftDetector.unitFrom(gravity)
	local baseline = rest:Dot(-gravity.Unit)
	-- How big 1 g is in this phone's units
	local unit = if includesGravity then rest.Magnitude else LiftDetector.unitFrom(gravity)

	local detector = {} :: Detector
	detector.includesGravity = includesGravity
	detector.push = 0
	-- A sensor that feels gravity reads more of the same when pushed up
	detector.direction = if includesGravity and baseline < 0 then -1 else 1

	local state: "idle" | "pushing" | "settling" = "idle"
	local lastTime: number? = nil
	local side, speed, peak, startedAt, quietSince = 1, 0, 0, 0, 0

	function detector.feed(time: number, acceleration: Vector3, gravityNow: Vector3): Push?
		if gravityNow.Magnitude < 0.01 then
			return nil
		end
		local step = time - (lastTime or time)
		lastTime = time
		if step > MAX_GAP then
			state = "settling"
			quietSince = time
			detector.push = 0
			return nil
		end
		local vertical = acceleration:Dot(-gravityNow.Unit)
		local push = (vertical - baseline) / unit * detector.direction
		detector.push = push

		if state == "settling" then
			if math.abs(push) > START then
				quietSince = time
			elseif time - quietSince >= QUIET_SECONDS then
				state = "idle"
			end
			return nil
		end

		if state == "pushing" then
			if push * side > STOP then
				speed += math.abs(push) * G * step
				peak = math.max(peak, math.abs(push))
				return nil
			end
			local seconds = time - startedAt
			if speed >= MIN_SPEED then
				state = "settling" -- skips the stop, and the trip back down
				quietSince = time
				if seconds <= MAX_SECONDS then
					return { up = side > 0, speed = speed, peak = peak, seconds = seconds }
				end
				return nil
			end
			state = "idle"
		end

		if math.abs(push) > START then
			state = "pushing"
			side = math.sign(push)
			startedAt = time
			speed = math.abs(push) * G * step
			peak = math.abs(push)
		else
			baseline += (vertical - baseline) * math.min(step / DRIFT_SECONDS, 1)
		end
		return nil
	end

	return detector
end

return LiftDetector
