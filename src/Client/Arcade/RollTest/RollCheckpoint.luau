--!strict
-- Where a fallen marble comes back to. A section only counts once the marble has really rolled onto it: brushing past it
-- on the way down from a bridge doesn't.

local BALL_RADIUS = 1.5
local ON_TRACK = 0.4 -- studs higher or lower than rolling on the track
local FULLY = 3 -- studs past the start of a section

local RollCheckpoint = {}

-- Call every frame while a marble rolls. spots: from RollTrack. reached: the last answer, or 1 at the start
-- at: the spot nearest the marble. Returns the spot it has earned
function RollCheckpoint.reach(spots: { any }, reached: number, at: number, position: Vector3): number
	local spot = spots[at]
	if spot.safe <= reached then
		return reached
	end
	local offset = spot.frame:PointToObjectSpace(position)
	local isOn = math.abs(offset.Y - BALL_RADIUS) < ON_TRACK and math.abs(offset.X) < spot.width / 2
	local past = spot.along - offset.Z - spots[spot.safe].along
	return if isOn and past > FULLY then spot.safe else reached
end

-- The spot to come back to after falling near spot `at`
function RollCheckpoint.backTo(spots: { any }, reached: number, at: number): number
	return math.min(reached, spots[at].safe)
end

return RollCheckpoint
