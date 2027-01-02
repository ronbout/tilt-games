--!strict
-- Learns which way is which on a phone from someone tipping it right and then away, without knowing its axes yet.
-- No screens or marbles here. It works from angles alone: how far the phone has moved from where it was held level.
--
-- A wrong tip would leave the controls backwards. Seen from above, "away" is always a quarter turn to the left of
-- "right", so one tip in the opposite direction shows. Two wrong tips don't: whoever uses this must let the player say so.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TiltMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arcade"):WaitForChild("TiltMath")) :: any

local TRUE_FLAT = Vector3.new(0, -1, 0) -- gravity when the screen faces straight up
local FLAT_DEGREES = 14
local STEADY_DEGREES, STEADY_SPEED = 2.5, 8 -- how far gravity may be from its average, and how fast that catches up
local SAME_DEGREES = 35 -- two attempts this close are the same answer

local TipLearner = {}

local function degreesBetween(a: Vector3, b: Vector3): number
	return math.deg(math.atan2(a:Cross(b).Magnitude, a:Dot(b)))
end
TipLearner.degreesBetween = degreesBetween

function TipLearner.new(): any
	local learner = {}
	local average: Vector3? = nil
	local level: Vector3, right: Vector3? = TRUE_FLAT, nil
	local refused: any = nil -- the axes that looked backwards last time

	-- Call with every reading
	function learner.feel(gravity: Vector3, deltaTime: number)
		local before = average or gravity
		average = before:Lerp(gravity, 1 - math.exp(-STEADY_SPEED * deltaTime))
	end

	function learner.isSteady(gravity: Vector3): boolean
		return average ~= nil and degreesBetween(average, gravity) < STEADY_DEGREES
	end

	function learner.isFlat(gravity: Vector3): boolean
		return degreesBetween(gravity, TRUE_FLAT) < FLAT_DEGREES
	end

	function learner.setLevel(gravity: Vector3)
		level, right = gravity.Unit, nil
	end

	-- Degrees tipped from level, in any direction
	function learner.tipped(gravity: Vector3): number
		return degreesBetween(gravity, level)
	end

	function learner.setRight(gravity: Vector3)
		right = gravity.Unit
	end

	-- Degrees tipped across the way that was right, either way. 0 if it's mostly along it
	function learner.tippedAcross(gravity: Vector3): number
		local known = right :: Vector3
		local along = (known - level * known:Dot(level)).Unit
		local moved = gravity.Unit - level * gravity.Unit:Dot(level)
		local across = moved - along * moved:Dot(along)
		if across.Magnitude < math.abs(moved:Dot(along)) then
			return 0
		end
		return math.deg(math.asin(math.min(across.Magnitude, 1)))
	end

	-- Returns the axes, or nil if one of the tips must have been the wrong way
	function learner.setAway(gravity: Vector3): any
		local axes = TiltMath.calibrate(level, right, gravity)
		if not axes then
			return nil
		end
		local backwards = axes.right:Cross(axes.away):Dot(axes.level) > 0
		if backwards then
			-- The same answer twice in a row is believed, in case some phone's sensor is mirrored
			local again = refused ~= nil
				and degreesBetween(refused.right, axes.right) < SAME_DEGREES
				and degreesBetween(refused.away, axes.away) < SAME_DEGREES
			if not again then
				refused = axes
				return nil
			end
		end
		return axes
	end

	return learner
end

return TipLearner
