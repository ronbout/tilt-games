--!strict
-- How fast the phone is moving up or down right now. Pure math, so it can be tested in Studio.
-- Phones only feel changes in speed. Adding those up drifts, so the total fades whenever the phone
-- is quiet. Good for a moment of movement, not for tracking where the phone is.

local QUIET = 0.04 -- g; gentler than this counts as still
local FADE_MOVING, FADE_QUIET = 1.5, 0.12 -- seconds
local MEMORY = 1 -- seconds of history kept
local MAX_GAP = 0.1 -- seconds between readings before we start over
local G = 9.81

export type Meter = {
	speed: number, -- m/s, up is positive
	feed: (time: number, push: number) -> (),
	fastest: (from: number, to: number) -> (number, number),
	fastestDown: (from: number, to: number) -> number,
}

local SpeedMeter = {}

function SpeedMeter.new(): Meter
	local meter = { speed = 0 } :: Meter
	local history: { { time: number, speed: number } } = {}
	local lastTime: number? = nil

	-- push: how hard the phone is being pushed up, in g, without gravity
	function meter.feed(time: number, push: number)
		local step = time - (lastTime or time)
		lastTime = time
		if step > MAX_GAP then
			meter.speed = 0
		else
			local quiet = math.abs(push) < QUIET
			if not quiet then
				meter.speed += push * G * step
			end
			meter.speed *= math.exp(-step / (if quiet then FADE_QUIET else FADE_MOVING))
		end
		table.insert(history, { time = time, speed = meter.speed })
		while history[1].time < time - MEMORY do
			table.remove(history, 1)
		end
	end

	-- The fastest upward speed between two times (0 if it never moved up), and when that was
	function meter.fastest(from: number, to: number): (number, number)
		local best, at = 0, from
		for _, entry in history do
			if entry.time >= from and entry.time <= to and entry.speed > best then
				best, at = entry.speed, entry.time
			end
		end
		return best, at
	end

	-- The same for downward speed, as a positive number
	function meter.fastestDown(from: number, to: number): number
		local best = 0
		for _, entry in history do
			if entry.time >= from and entry.time <= to then
				best = math.max(best, -entry.speed)
			end
		end
		return best
	end

	return meter
end

return SpeedMeter
