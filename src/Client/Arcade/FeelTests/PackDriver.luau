--!strict
-- Decides how each of several computer marbles tilts. They get the same pushes as a player and no others.
-- Each has its own character: the side it likes, its pace, and how often it shoves. That's what keeps them apart.

local GRIP = 5 / 7 -- how much of a push a rolling ball turns into speed; the rest goes into spin
local PULL, CALM = 4, 4 -- how firmly it steers to where it wants to be, and how much it avoids overshooting
local EDGE_ROOM = 2.6 -- how close to the track's edge it dares to go
local LANES = 9 -- places across the track it chooses between
local POST_ROOM = 2.4 -- how far its middle stays from the side of a post
local PASS_ROOM = 3.8 -- how far to the side it passes another marble
local BESIDE = 4 -- studs ahead or behind that count as side by side
local SHOVE_REACH = 9 -- how far to the side it goes for a shove
local SHOVE_THROUGH = 5 -- how far past the other one it aims, so that it arrives with some speed
local CORNERING, BRAKING = 22, 12 -- studs/s^2, for working out a sensible speed
local EFFORT = 0.9 -- how much of a full push a sensible speed takes
local SLOWEST, FASTEST = 0.77, 0.95 -- the characters' paces, as shares of a sensible speed
-- The race bends a little toward the player, and never more than this
local CATCH_UP = 0.004 -- of its speed, for each stud between them
local EASIEST, HARDEST = 0.85, 1.12

local PackDriver = {}

-- How sharply the track turns just after a spot: radians per stud, positive to the right
local function bendAt(spots: { any }, index: number): number
	local here, there = spots[index], spots[math.min(index + 4, #spots)]
	local distance = there.along - here.along
	return if distance > 0 then here.frame:VectorToObjectSpace(there.frame.LookVector).X / distance else 0
end

-- A sensible speed at every spot of a track, from its slopes and bends
function PackDriver.speeds(spots: { any }, drive: any): { number }
	local speeds = {}
	local speed = 12
	for index, spot in spots do
		local down = -spot.frame.LookVector.Y
		local gain = (workspace.Gravity * down + drive.forward * EFFORT - drive.drag * speed) * GRIP
		local long = if index > 1 then spot.along - spots[index - 1].along else 0
		speed = math.sqrt(math.max(speed * speed + 2 * gain * long, 100))
		local bend = math.abs(bendAt(spots, index))
		if bend > 1e-3 then
			local banked = workspace.Gravity * math.abs(spot.frame.RightVector.Y) * GRIP -- a leaning bend holds the ball in
			speed = math.min(speed, math.sqrt((CORNERING + banked) / bend))
		end
		speeds[index] = speed
	end
	for index = #spots - 1, 1, -1 do
		local long = spots[index + 1].along - spots[index].along
		speeds[index] = math.min(speeds[index], math.sqrt(speeds[index + 1] ^ 2 + 2 * BRAKING * long))
	end
	return speeds
end

-- A character for each of `count` marbles, spread out so that no two are alike, and shuffled so that the order changes
function PackDriver.characters(count: number): { any }
	local characters = {}
	for index = 1, count do
		local part = if count > 1 then (index - 1) / (count - 1) else 0.5
		characters[index] = {
			pace = SLOWEST + (FASTEST - SLOWEST) * part,
			wait = 0.05 + 0.4 * math.random(), -- seconds to react at the start
			sway = 0.3 + 0.4 * math.random(),
			phase = math.random() * 10,
			shoveEvery = 2.2 + 2 * math.random(),
			shoveFor = 0.5 + 0.5 * math.random(),
			bold = index % 2 == 0, -- always tries to knock others off where there's no rail
		}
	end
	Random.new():Shuffle(characters)
	return characters
end

-- The best place across the track, as studs from its middle
-- goal: where it would like to be. now: where it is. room: how far it may go. blocks: what's in the way, { x, room, cost }
local function choose(goal: number, now: number, room: number, blocks: { any }): number
	local best, least = goal, math.huge
	for lane = 0, LANES do
		local x = if lane == 0 then math.clamp(goal, -room, room) else -room + 2 * room * (lane - 1) / (LANES - 1)
		local cost = math.abs(x - goal) + math.abs(x - now) * 0.35
		for _, block in blocks do
			local short = block.room - math.abs(x - block.x)
			if short > 0 then
				cost += block.cost * (0.4 + short / block.room)
			end
		end
		if cost < least then
			best, least = x, cost
		end
	end
	return best
end

-- course: { spots, speeds, posts }, each post { position, half }. racer, racers, player: from TestRoll
-- since: seconds since the start
-- Returns the tilt: X is to the right and Z is back, each as a player would hold it, length 0 to 1
function PackDriver.think(course: any, drive: any, racer: any, racers: { any }, player: any, since: number): Vector3
	local character = racer.character
	if since < character.wait then
		return Vector3.zero
	end
	local spots = course.spots
	local spot = spots[racer.at]
	local part = racer.ball.part :: BasePart
	local place = spot.frame:PointToObjectSpace(part.Position)
	local moving = spot.frame:VectorToObjectSpace(part.AssemblyLinearVelocity)
	local speed = -moving.Z
	local room = spot.width / 2 - EDGE_ROOM

	local goal = (racer.lane + 0.25 * math.sin(since * character.sway + character.phase)) * room
	local blocks: { any } = {}
	local near = math.max(22, speed * 0.9)
	for _, post in course.posts do
		local at = spot.frame:PointToObjectSpace(post.position)
		if at.Z < 3 and at.Z > -near and math.abs(at.Y) < 12 then
			local close = 1 - math.max(-at.Z, 0) / near -- the next post matters far more than the ones after it
			table.insert(blocks, { x = at.X, room = post.half + POST_ROOM, cost = 60 * close * close })
		end
	end
	local shoving = (since + character.phase) % character.shoveEvery < character.shoveFor
	for _, other in racers do
		if other ~= racer and not other.down then
			local otherPart = other.ball.part :: BasePart
			local at = spot.frame:PointToObjectSpace(otherPart.Position)
			local ahead = place.Z - at.Z -- how far the other one is in front
			if math.abs(ahead) < BESIDE then
				local toward = if at.X > place.X then 1 else -1
				-- Where there's no rail, go for the one nearer the edge, and keep clear of the one that could do the same
				local toEdge = at.X * toward > 0 and math.abs(at.X) > math.abs(place.X)
				local wants = if spot.open then toEdge and (shoving or character.bold) else shoving
				if wants and math.abs(at.X - place.X) < SHOVE_REACH then
					goal = at.X + toward * SHOVE_THROUGH
				end
			elseif ahead > 0 and ahead < 14 then
				local closing = speed + spot.frame:VectorToObjectSpace(otherPart.AssemblyLinearVelocity).Z
				if closing > 0.5 then
					table.insert(blocks, { x = at.X, room = PASS_ROOM, cost = 12 })
				end
			end
		end
	end
	goal = math.clamp(choose(goal, place.X, room, blocks), -room, room)

	local favor = math.clamp(1 - (racer.along - player.along) * CATCH_UP, EASIEST, HARDEST)
	local wanted = course.speeds[racer.at] * character.pace * favor
	local turning = bendAt(spots, racer.at) * speed * speed
	local leaning = -workspace.Gravity * spot.frame.RightVector.Y -- how hard a leaning track already pulls it to the right
	local sideways = (((goal - place.X) * PULL - moving.X * CALM + turning) / GRIP - leaning) / drive.sideways
	sideways = math.clamp(sideways, -1, 1)
	local most = math.sqrt(1 - sideways * sideways)
	local slope = workspace.Gravity * -spot.frame.LookVector.Y
	local push = (wanted * drive.drag - slope) / drive.forward + (wanted - speed) * 0.3 -- to hold that speed, and to reach it
	return Vector3.new(sideways, 0, -math.clamp(push, -most, most))
end

return PackDriver
