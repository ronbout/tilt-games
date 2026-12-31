--!strict
-- How the cup, ball and string move. No sensors and nothing on screen, so it can be tested in Studio.
-- The string only pulls when it's stretched: a flick pulls the ball up through it, and then it goes slack.

local CupSettings = require(script.Parent:WaitForChild("CupSettings")) :: any

local BALL_RADIUS = 1.5
local STRING_BELOW = 5 -- where the string is tied, below the cup's opening
local GRIP_BELOW = 10 -- the cup leans around the hand, not around its own rim
local JUMP = 2 -- how far the hand is seen to move up on a full lift
local TIP_OUT = Vector3.new(-3, 26, 0) -- how a caught ball hops out: to the left, away from the arm
local LONGEST_STEP = 1 / 20 -- seconds, in case the game stutters
local REFLICK_SECONDS = 0.4 -- so that the end of one lift isn't taken for another

local CupPhysics = {}
CupPhysics.STRING_BELOW = STRING_BELOW

-- "hanging" includes swinging. "flying" is any time the string is slack.
export type Phase = "hanging" | "flying" | "caught"
-- from: the ball's height when it was flicked. below: how far under the cup that was. height: how far up it will go
type Flick = { at: number, from: number, below: number, height: number }

-- A physics setting as it is on this level
function CupPhysics.feel(level: any, name: string): number
	return level.feel[name] or CupSettings.physics[name]
end

-- center: the middle of the cup's opening when the phone is flat
function CupPhysics.new(level: any, center: Vector3): any
	local function feel(name: string): number
		return CupPhysics.feel(level, name)
	end
	local gravity, length = feel("gravity"), feel("stringLength")

	local sim = {
		phase = "hanging" :: Phase,
		frame = CFrame.new(center), -- the middle of the cup's opening
		shown = CFrame.new(center), -- the same spot, but leaning as far as the phone does
		position = center - Vector3.new(0, STRING_BELOW + length, 0), -- the ball
		velocity = Vector3.zero,
	}
	local hand = Vector3.zero -- how much of its full glide it's at, each way
	local phone = Vector3.zero -- the tilt the cup is seen at, which follows the phone smoothly
	local flick: Flick? = nil
	local lastPull = -math.huge -- lifts from before this have been used
	local cleared = false -- the ball has been above the cup since the flick
	local judged = false -- this flick has been called a catch or a miss
	local leaving = false -- the ball is tipping out, so it can't be caught
	local passed: { at: number, spot: Vector3, close: boolean }? = nil -- it just missed, but the cup may still make it
	local caughtAt = 0

	function sim.anchor(): Vector3
		return sim.frame * Vector3.new(0, -STRING_BELOW, 0)
	end

	-- How far up a lift sends the ball, from hanging `below` the cup
	local function tossHeight(lift: number, below: number): number
		if lift < feel("slowestLift") then
			return 0
		end
		local enough, low, high = feel("enoughLift"), feel("lowToss"), feel("highToss")
		return if lift < enough
			then below * 0.85 * (lift / enough) ^ 2
			else below + low + (high - low) * math.clamp((lift - enough) / (feel("fullLift") - enough), 0, 1)
	end

	-- Flicks the ball up, or strengthens a flick that has only just begun. lift: m/s
	local function pull(now: number, lift: number)
		local current = flick
		local below = if current then current.below else math.max(sim.frame.Y - sim.position.Y, 1)
		local height = tossHeight(lift, below)
		if height <= (if current then current.height else 0) then
			return
		end
		local risen = if current then sim.position.Y - current.from else 0
		local speed = math.sqrt(2 * gravity * math.max(height - risen, 0))
		-- The string pulls toward the cup, so a ball that's off to one side is sent across to the other
		local along = (sim.anchor() - sim.position).Unit
		local stray = feel("stray")
		local direction = Vector3.yAxis + Vector3.new(along.X, 0, along.Z) / math.max(along.Y, 0.5) * stray
		if current then
			sim.velocity += direction * math.max(speed - sim.velocity.Y, 0)
			current.height = height
		else
			sim.velocity = Vector3.new(sim.velocity.X, 0, sim.velocity.Z) * stray + direction * speed
			flick = { at = now, from = sim.position.Y, below = below, height = height }
			sim.phase = "flying"
			cleared, judged, leaving, passed = false, false, false, nil
		end
		lastPull = now
	end

	-- For a lift noticed some other way than by its speed
	function sim.flick(now: number, lift: number)
		if sim.phase == "hanging" and now - lastPull > REFLICK_SECONDS then
			pull(now, lift)
		end
	end

	local function catch(now: number): string
		sim.phase = "caught"
		sim.velocity = Vector3.zero
		caughtAt = now
		flick, passed = nil, nil
		return "catch"
	end

	local function moveHand(seconds: number, lean: Vector3, rising: number): Vector3
		local target = Vector3.new(lean.X * level.sideways, 0, lean.Z * level.depth)
		local follow = 1 - math.exp(-feel("followSpeed") * seconds)
		local moved = (target - hand) * follow
		hand += moved
		phone += (lean - phone) * follow
		local function leaning(tilt: Vector3): CFrame
			local up = Vector3.yAxis + tilt * math.tan(math.rad(feel("leanDegrees")))
			return CFrame.fromRotationBetweenVectors(Vector3.yAxis, up.Unit)
		end
		local jump = math.clamp(rising / feel("fullLift"), 0, 1) * JUMP
		sim.frame = CFrame.new(center + hand * feel("glide") + Vector3.new(0, jump - GRIP_BELOW, 0))
			* leaning(hand)
			* CFrame.new(0, GRIP_BELOW, 0)
		sim.shown = CFrame.new(sim.frame.Position) * leaning(phone)
		return moved * feel("glide")
	end

	-- Keeps the ball within the string's length. Returns whether the string has pulled it up short from below.
	local function tighten(handVelocity: Vector3): boolean
		local tied = sim.anchor()
		local reach = sim.position - tied
		if reach.Magnitude <= length then
			return false
		end
		local out = reach.Unit
		sim.position = tied + out * length
		local away = (sim.velocity - handVelocity):Dot(out)
		if away > 0 then
			sim.velocity -= out * away
		end
		return out.Y < -0.6 and sim.velocity.Y <= 1
	end

	-- Whether the ball has landed in the cup, hit the rim or gone past. aboveBefore: how far above the cup it was
	local function land(now: number, aboveBefore: number): string?
		local up = sim.frame.UpVector
		local function across(offset: Vector3): Vector3
			return offset - up * offset:Dot(up)
		end
		local open = feel("cupRadius") + feel("luck")
		local late = passed
		if late then
			if across(late.spot - sim.frame.Position).Magnitude <= open then
				return catch(now)
			elseif now - late.at > feel("lateCatch") then
				passed, judged = nil, true
				return if late.close then "close" else "miss"
			end
			return nil
		end
		local offset = sim.position - sim.frame.Position
		local above = offset:Dot(up)
		if above > 1 then
			cleared = true
		end
		-- On the way up the ball goes past the front of the cup
		if judged or not cleared or aboveBefore <= 0 or above > 0 or sim.velocity.Y >= 0 then
			return nil
		end
		local out = across(offset)
		if out.Magnitude <= open then
			return catch(now)
		end
		local edge = feel("cupRadius") + BALL_RADIUS
		passed = { at = now, spot = sim.position, close = out.Magnitude <= edge + 1.5 }
		if out.Magnitude <= edge then
			sim.velocity = (out.Unit * 0.6 + Vector3.yAxis) * feel("rimBounce")
			return "rim"
		end
		return nil
	end

	-- lean: the phone's tilt, length 0 to 1. rising: how fast the phone is moving up, in m/s
	-- fastest(from, to): the most that has been, between two times
	-- Returns what just happened: "flick", "catch", "rim", "close", "miss", "short", "tip" or nothing
	function sim.step(now: number, seconds: number, lean: Vector3, rising: number, fastest: (number, number) -> number): string?
		seconds = math.min(seconds, LONGEST_STEP)
		local step = seconds * level.pace
		local aboveBefore = (sim.position - sim.frame.Position):Dot(sim.frame.UpVector)
		local moved = moveHand(seconds, lean, rising)

		if sim.phase == "caught" then
			local seat = sim.frame * Vector3.new(0, 0.2, 0)
			sim.position = sim.position:Lerp(seat, 1 - math.exp(-25 * seconds))
			if now - caughtAt < feel("restSeconds") then
				return nil
			end
			sim.phase = "flying"
			sim.velocity = TIP_OUT
			leaving, lastPull = true, now
			return "tip"
		end

		local event: string? = nil
		local current = flick
		if current then
			if now - current.at <= feel("flickSeconds") then
				pull(now, fastest(current.at - feel("earlyFlick"), now))
			end
		elseif sim.phase == "hanging" and now - lastPull > REFLICK_SECONDS then
			local lift = fastest(math.max(now - feel("earlyFlick"), lastPull), now)
			if lift >= feel("slowestLift") then
				pull(now, lift)
				event = "flick"
			end
		end

		sim.velocity -= Vector3.new(0, gravity * step, 0)
		if sim.phase == "hanging" then
			sim.velocity *= math.exp(-feel("swingDrag") * step)
		end
		sim.position += sim.velocity * step
		if tighten(moved / math.max(step, 1e-4)) and sim.phase == "flying" then
			local landed = flick
			local missed = landed ~= nil and not judged
			-- Too gentle, or strong enough but swinging too wildly to get there
			local result = if landed and landed.height < landed.below then "short" else "miss"
			sim.phase = "hanging"
			sim.velocity *= feel("calmOnTug")
			flick, passed, leaving = nil, nil, false
			return if missed then result else event
		end
		if sim.phase == "flying" and not leaving then
			return land(now, aboveBefore) or event
		end
		return event
	end

	return sim
end

return CupPhysics
