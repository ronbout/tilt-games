--!strict
-- Turns a phone's gravity reading into a board tilt. No sensors here, so it can be tested in Studio.
-- It makes no assumption about the phone's axes: calibrate() learns them from three readings.

local TiltMath = {}

export type Axes = {
	level: Vector3, -- gravity direction when the axes were learned
	right: Vector3, -- way gravity moves when the right edge dips
	away: Vector3, -- way gravity moves when the top edge dips
}

-- Used until the player calibrates. Measured on a real phone locked to portrait: the sensor
-- reports in a landscape frame, so the right edge is -Z and the top edge is -X.
TiltMath.DEFAULT_AXES = {
	level = Vector3.new(0, -1, 0),
	right = Vector3.new(0, 0, -1),
	away = Vector3.new(-1, 0, 0),
} :: Axes

local MIN_CALIBRATION_DEGREES = 8

local function angleBetween(a: Vector3, b: Vector3): number
	return math.deg(math.atan2(a:Cross(b).Magnitude, a:Dot(b)))
end

-- Learns the axes from three readings. Returns nil and a reason if the readings can't be used.
function TiltMath.calibrate(level: Vector3, tiltedRight: Vector3, tiltedAway: Vector3): (Axes?, string?)
	if math.min(level.Magnitude, tiltedRight.Magnitude, tiltedAway.Magnitude) < 0.01 then
		return nil, "No sensor reading"
	end
	local n, r, a = level.Unit, tiltedRight.Unit, tiltedAway.Unit
	if angleBetween(n, r) < MIN_CALIBRATION_DEGREES or angleBetween(n, a) < MIN_CALIBRATION_DEGREES then
		return nil, "Tilt further"
	end
	local right = (r - n * r:Dot(n)).Unit
	local away = (a - n * a:Dot(n)).Unit
	if math.abs(right:Dot(away)) > 0.7 then
		return nil, "The two tilts were too alike"
	end
	away = (away - right * away:Dot(right)).Unit
	return { level = n, right = right, away = away }, nil
end

-- neutral: the gravity reading when the player is holding the phone "level".
-- Returns a world direction to roll, length 0 (level) to 1 (tilted maxDegrees or more).
function TiltMath.fromGravity(
	gravity: Vector3,
	neutral: Vector3,
	axes: Axes,
	maxDegrees: number,
	deadZoneDegrees: number
): Vector3
	if gravity.Magnitude < 0.01 or neutral.Magnitude < 0.01 then
		return Vector3.zero
	end
	local relative = CFrame.fromRotationBetweenVectors(neutral.Unit, axes.level) * gravity.Unit
	local flat = Vector3.new(relative:Dot(axes.right), 0, -relative:Dot(axes.away))
	if flat.Magnitude < 1e-4 then
		return Vector3.zero
	end
	local degrees = math.deg(math.atan2(flat.Magnitude, relative:Dot(axes.level)))
	local strength = math.clamp((degrees - deadZoneDegrees) / (maxDegrees - deadZoneDegrees), 0, 1)
	return flat.Unit * strength
end

return TiltMath
