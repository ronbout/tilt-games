--!strict
-- What a bump between two marbles does, on top of the real physics, which hardly moves a marble at all. Whoever drives into
-- the other wins: the other is knocked away and can't steer for a moment. That makes bumping someone off the track possible.

local FLAT = Vector3.new(1, 0, 1)
local BALL_RADIUS = 1.5
local TOUCH = BALL_RADIUS * 2 + 0.15
local BUMP_SPEED = 2 -- studs/s they must be coming together at. Anything gentler is just touching
local KICK, KICK_MORE, KICK_MOST = 10, 1.8, 30 -- studs/s: for any bump, more for each stud/s of closing speed, and the most
local AHEAD = 0.4 -- how much of a kick works along the track, so that bumps push sideways more than they slow or speed up
local RECOIL = 0.2 -- how much of it comes back to the one who did it
local DAZED_SECONDS = 0.5 -- how long the one who was hit can hardly steer
local DAZED_STEER = 0.2 -- and how much it still can
local MEANT = 5 -- studs/s that steering fully toward the other counts for, in deciding who hit whom
local AGAIN = 0.5 -- seconds before the same two can bump again

local BumpRules = {}

export type Bump = { by: any, hit: any, strength: number } -- strength: 0 to 1

-- Sets a marble moving, and rolling to match so that the track doesn't take the speed away again
local function kick(part: BasePart, change: Vector3)
	part.AssemblyLinearVelocity += change
	part.AssemblyAngularVelocity += Vector3.yAxis:Cross(change) / BALL_RADIUS
end

-- Keeps track of every pair of marbles in a race
function BumpRules.new(): any
	local pairsSeen: { [any]: { [any]: any } } = {}
	local rules = {}

	local function between(a: any, b: any): any
		pairsSeen[a] = pairsSeen[a] or {}
		pairsSeen[a][b] = pairsSeen[a][b] or { closing = 0, aSide = 0, bSide = 0, last = 0 }
		return pairsSeen[a][b]
	end

	-- Call before every physics step. racers: each { ball, lean, down, dazedUntil }
	-- rightOf: gives the direction to the right across the track where a racer is. Returns the bumps that just happened
	function rules.step(racers: { any }, now: number, rightOf: (any) -> Vector3): { Bump }
		local bumps: { Bump } = {}
		for index = 1, #racers - 1 do
			for other = index + 1, #racers do
				local a, b = racers[index], racers[other]
				if a.down or b.down then
					continue
				end
				local aPart, bPart = a.ball.part :: BasePart, b.ball.part :: BasePart
				local gap = bPart.Position - aPart.Position
				if gap.Magnitude > 12 then
					continue
				end
				local pair = between(a, b)
				local right = rightOf(a)
				if gap.Magnitude > TOUCH then
					-- Remember how they were moving: once they touch, the physics has already changed it
					pair.closing = (aPart.AssemblyLinearVelocity - bPart.AssemblyLinearVelocity):Dot(gap.Unit)
					pair.aSide = aPart.AssemblyLinearVelocity:Dot(right)
					pair.bSide = bPart.AssemblyLinearVelocity:Dot(right)
				elseif pair.closing > BUMP_SPEED and now - pair.last > AGAIN then
					local way = (gap * FLAT).Unit -- from a to b
					local across = way:Dot(right)
					local aPush, bPush
					if math.abs(across) > 0.5 then
						local side = math.sign(across)
						aPush = (pair.aSide + a.lean.X * MEANT) * side
						bPush = -(pair.bSide + b.lean.X * MEANT) * side
					else
						local ahead = aPart.AssemblyLinearVelocity:Dot(way) -- the one behind did it
						aPush, bPush = ahead, 0
					end
					local by, hit = a, b
					if bPush > aPush then
						by, hit, way = b, a, -way
					end
					local speed = math.min(KICK + KICK_MORE * pair.closing, KICK_MOST)
					local sideways = right * way:Dot(right)
					local change = (sideways + (way - sideways) * AHEAD) * speed
					kick(hit.ball.part, change)
					kick(by.ball.part, change * -RECOIL)
					hit.dazedUntil = now + DAZED_SECONDS
					hit.hitBy, hit.hitAt = by, now
					table.insert(bumps, { by = by, hit = hit, strength = speed / KICK_MOST })
					pair.last, pair.closing = now, 0
				end
			end
		end
		return bumps
	end

	-- How much a racer can steer now, from 0 to 1
	function rules.steering(racer: any, now: number): number
		return if now < racer.dazedUntil then DAZED_STEER else 1
	end

	function rules.clear()
		table.clear(pairsSeen)
	end

	return rules
end

return BumpRules
