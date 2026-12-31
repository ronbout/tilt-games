--!strict
-- The paddle game's scoring and difficulty, worked out from PaddleSettings. Pure math, used by both server and client.

local PaddleSettings = require(script.Parent:WaitForChild("PaddleSettings")) :: any

local bullseye, climb, physics = PaddleSettings.bullseye, PaddleSettings.climb, PaddleSettings.physics

local PaddleRules = {}

PaddleRules.PADDLE_RADIUS = 14
PaddleRules.STARS_PER_WORLD = 3

function PaddleRules.getWorld(id: any): any
	for _, world in PaddleSettings.worlds do
		if world.id == id then
			return world
		end
	end
	return nil
end

function PaddleRules.getStars(world: any, score: number?): number
	local stars = 0
	for _, needed in world.stars do
		if (score or 0) >= needed then
			stars += 1
		end
	end
	return stars
end

-- A physics setting as it is on this world
function PaddleRules.feel(world: any, name: string): number
	return world.feel and world.feel[name] or physics[name]
end

---------------------------------------------------------------- Bullseye

-- 1 at the start, one more every few hits
function PaddleRules.stage(hits: number): number
	return hits // bullseye.hitsPerStage + 1
end

function PaddleRules.circleRadius(world: any, hits: number): number
	return math.max(world.circle * bullseye.shrink ^ (PaddleRules.stage(hits) - 1), world.smallest)
end

-- Hits a circle takes before it moves
function PaddleRules.hitsToMove(hits: number): number
	return bullseye.stay[math.min(PaddleRules.stage(hits), #bullseye.stay)]
end

-- Somewhere else for the circle: the right distance away, and not hanging off the paddle
function PaddleRules.nextSpot(from: Vector2, radius: number, hits: number, random: Random): Vector2
	local distance = math.min(bullseye.firstMove + bullseye.moveGrowth * (PaddleRules.stage(hits) - 1), bullseye.furthestMove)
	local limit = PaddleRules.PADDLE_RADIUS - 0.5 - radius
	local best, bestError = Vector2.zero, math.huge
	for _ = 1, 24 do
		local angle = random:NextNumber() * 2 * math.pi
		local spot = from + Vector2.new(math.cos(angle), math.sin(angle)) * distance
		if spot.Magnitude > limit then
			spot = spot.Unit * limit
		end
		local offBy = math.abs((spot - from).Magnitude - distance)
		if offBy < bestError then
			best, bestError = spot, offBy
		end
	end
	return best
end

function PaddleRules.multiplier(streak: number): number
	return math.min(1 + streak // bullseye.hitsPerMultiplier, bullseye.mostMultiplier)
end

-- hit: { distance, radius, height, streak, gold }. Returns the points, and whether it was in the middle.
function PaddleRules.points(hit: any): (number, boolean)
	local centered = hit.distance <= hit.radius * bullseye.centerSize
	local points = bullseye.points
		+ bullseye.heightPoints * math.clamp(hit.height / bullseye.fullHeight, 0, 1)
		+ (if centered then bullseye.centerPoints else 0)
	local total = points * PaddleRules.multiplier(hit.streak) * (if hit.gold then bullseye.goldMultiplier else 1)
	return math.round(total), centered
end

-- No one can score more than this in so many hits
function PaddleRules.mostPoints(hits: number): number
	local each = bullseye.points + bullseye.heightPoints + bullseye.centerPoints
	return hits * each * bullseye.mostMultiplier * bullseye.goldMultiplier
end

---------------------------------------------------------------- Keep It Up

-- How much faster than normal the world is running
function PaddleRules.climbPace(bounces: number): number
	return math.min(1 + climb.speedUp * (bounces // climb.speedUpEvery), climb.fastest)
end

-- The tallest thing climbed so far and the next one up ({ height, name }). Either can be nil.
function PaddleRules.landmarks(meters: number): (string?, any)
	local passed: string? = nil
	for _, landmark in climb.landmarks do
		if meters < landmark[1] then
			return passed, { height = landmark[1], name = landmark[2] }
		end
		passed = landmark[2]
	end
	return passed, nil
end

function PaddleRules.mostMeters(world: any, bounces: number): number
	return bounces * PaddleRules.feel(world, "maxHeight") / climb.studsPerMeter
end

---------------------------------------------------------------- Fair play

-- The most bounces that fit in some seconds, given how low a bounce can get before the ball is dead
function PaddleRules.mostBounces(world: any, seconds: number, fastest: number): number
	local quickest = 2 * math.sqrt(2 * physics.deadHeight / physics.gravity) / (world.pace * fastest)
	return math.ceil(seconds / quickest)
end

return PaddleRules
