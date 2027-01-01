--!strict
-- Decides how the computer's ball tilts. It gets the same pushes as a player and no others, so it can't cheat.

local GRIP = 5 / 7 -- how much of a push a rolling ball turns into speed; the rest goes into spin
local PULL, CALM = 4, 4 -- how firmly it steers to where it wants to be, and how much it avoids overshooting
local LOOK_AHEAD = 30 -- studs, for slowing down before a bend
local POST_ROOM = 4.5 -- how far to the side it passes a post
local SHOVE_ROOM = 6 -- how far to the side it pulls away before a shove
local SHOVE_THROUGH = 4 -- how far past the player it aims, so that it arrives with some speed
local EDGE_ROOM = 3 -- how close to the track's edge it dares to go

local RollRival = {}

-- How sharply the track turns just after a spot: radians per stud, positive to the right
local function bendAt(spots: { any }, index: number): number
	local here, there = spots[index], spots[math.min(index + 4, #spots)]
	local distance = there.along - here.along
	return if distance > 0 then here.frame:VectorToObjectSpace(there.frame.LookVector).X / distance else 0
end

-- rival, player: { position, velocity, at }, where `at` is the nearest spot
-- Returns the tilt: X is to the right and Z is back, each as a player would hold it, length 0 to 1
function RollRival.think(settings: any, spots: { any }, posts: { Vector3 }, rival: any, player: any, now: number): Vector3
	local race, drive = settings.race, settings.drive
	local spot = spots[rival.at]
	local place = spot.frame:PointToObjectSpace(rival.position)
	local moving = spot.frame:VectorToObjectSpace(rival.velocity)
	local speed = -moving.Z
	local other = spot.frame:PointToObjectSpace(player.position)
	local ahead = place.Z - other.Z -- how far the player is in front

	-- Where to be across the track: wandering a little, shoving a player beside it, or going round one in front
	local goal = math.sin(now * 0.6) * spot.width * 0.15
	if math.abs(ahead) < 6 then
		local toward = if other.X > place.X then 1 else -1
		if now % race.shoveEvery < race.shoveFor then
			goal = other.X + toward * SHOVE_THROUGH
		else
			goal = other.X - toward * SHOVE_ROOM
		end
	elseif ahead > 0 and ahead < 14 and math.abs(other.X - place.X) < 4 then
		goal = other.X + (if other.X > 0 then -5 else 5)
	end
	for _, post in posts do
		local at = spot.frame:PointToObjectSpace(post)
		if at.Z < 1 and at.Z > -24 and math.abs(at.X - goal) < POST_ROOM and math.abs(at.Y) < 8 then
			goal = at.X + (if place.X > at.X then POST_ROOM else -POST_ROOM)
			break
		end
	end
	local room = spot.width / 2 - EDGE_ROOM
	goal = math.clamp(goal, -room, room)

	-- How fast to go: the player's pace until the last stretch, easing off when it leads and trying harder when it's behind
	local playerSpot = spots[player.at]
	local lead = spot.along - playerSpot.along
	local sprinting = spots[#spots].along - spot.along < race.sprintFrom
	local pace = if sprinting then race.sprint else player.velocity:Dot(playerSpot.frame.LookVector)
	local wanted = math.clamp(pace - lead * race.keepClose, race.slowest, race.fastest)
	local index = rival.at
	while index < #spots and spots[index].along - spot.along < LOOK_AHEAD do
		local bend = math.abs(bendAt(spots, index))
		if bend > 1e-3 then
			wanted = math.min(wanted, math.sqrt(race.cornering / bend))
		end
		index += 2
	end

	local sideways = ((goal - place.X) * PULL - moving.X * CALM + bendAt(spots, rival.at) * speed * speed) / (drive.sideways * GRIP)
	sideways = math.clamp(sideways, -1, 1)
	local most = math.sqrt(1 - sideways * sideways)
	local push = wanted * drive.drag / drive.forward + (wanted - speed) * 0.3 -- enough to hold that speed, and more to reach it
	return Vector3.new(sideways, 0, -math.clamp(push, -most, most))
end

return RollRival
