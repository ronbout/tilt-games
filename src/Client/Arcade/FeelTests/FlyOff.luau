--!strict
-- A marble flying off the track, and the close-up of it. The flight isn't real: it goes higher and slower than it should, and
-- through anything in the way, so that there's time to see its face.
-- While the player watches a marble they knocked off, the others are held still, so that watching never costs anything.
-- That works because they're all on this device. Live races between phones will need something else.

local RollSounds = require(script.Parent.Parent:WaitForChild("RollTest"):WaitForChild("RollSounds")) :: any
local Effects = require(script.Parent.Parent:WaitForChild("Effects")) :: any

local FLAT = Vector3.new(1, 0, 1)
local OUT, UP, ON = 13, 27, 0.35 -- studs/s outward and up, and how much of its speed along the track it keeps
local ON_MOST = 14 -- studs/s
local LIFT = 0.62 -- how much of gravity is taken away
local CLOSE_SECONDS = 0.95 -- of the close-up
local RETURN_SECONDS = 0.3 -- for the camera to come back before the race goes on
local EYE_OUT, EYE_AHEAD, EYE_UP = 5.5, 7, 0.5 -- where the camera is from the marble, in studs
local FOV = 58
local WOBBLE = 7 -- degrees

local FlyOff = {}
FlyOff.SECONDS = CLOSE_SECONDS + RETURN_SECONDS
FlyOff.CLOSE_SECONDS = CLOSE_SECONDS

function FlyOff.new(): any
	local flights: { [any]: { outward: Vector3, forward: Vector3 } } = {}
	local shot: { racer: any, began: number, held: boolean }? = nil
	local still: { [BasePart]: { Vector3 } } = {} -- the speeds of marbles that are held
	local whistle = RollSounds.newSound("whistle", Effects.output, nil, false)

	local fly = {}

	-- outward: away from the track. forward: along it. Both flat
	function fly.launch(racer: any, outward: Vector3, forward: Vector3)
		local part = racer.ball.part :: BasePart
		local along = math.clamp(part.AssemblyLinearVelocity:Dot(forward) * ON, 0, ON_MOST)
		part.CanCollide = false -- popUp makes it solid again
		part.AssemblyLinearVelocity = outward * OUT + forward * along + Vector3.new(0, UP, 0)
		racer.mood = "agape"
		flights[racer] = { outward = outward, forward = forward }
	end

	-- Call before every physics step
	function fly.step()
		for racer in flights do
			racer.ball.push(Vector3.new(0, workspace.Gravity * LIFT, 0), 0)
		end
	end

	function fly.land(racer: any)
		flights[racer] = nil
	end

	-- Starts the close-up, unless there already is one. Returns whether it did
	-- hold: whether the race waits meanwhile. If so, call keepStill before every physics step
	function fly.watch(racer: any, hold: boolean): boolean
		if shot or not flights[racer] then
			return false
		end
		shot = { racer = racer, began = os.clock(), held = hold }
		RollSounds.replay(whistle)
		return true
	end

	-- Stops every marble that isn't flying, until the close-up is over
	function fly.keepStill(racers: { any })
		for _, other in racers do
			local part = other.ball.part :: BasePart
			if not flights[other] and not other.down and not part.Anchored then
				still[part] = { part.AssemblyLinearVelocity, part.AssemblyAngularVelocity }
				part.Anchored = true
			end
		end
	end

	-- Whether the race is being held
	function fly.isHolding(): boolean
		return shot ~= nil and shot.held
	end

	local function letGo()
		for part, speeds in still do
			part.Anchored = false
			part.AssemblyLinearVelocity, part.AssemblyAngularVelocity = speeds[1], speeds[2]
		end
		table.clear(still)
	end

	-- Call every frame with where the camera would be otherwise. Returns where it should be, and its field of view
	function fly.camera(usual: CFrame, usualFov: number): (CFrame, number)
		local now = shot
		if not now then
			return usual, usualFov
		end
		local time = os.clock() - now.began
		local flight = flights[now.racer]
		if time >= CLOSE_SECONDS + RETURN_SECONDS or not flight then
			shot = nil
			letGo()
			return usual, usualFov
		end
		whistle.PlaybackSpeed = 1.5 - 0.8 * math.min(time / CLOSE_SECONDS, 1) -- falling in pitch
		local position = (now.racer.ball.part :: BasePart).Position
		local nearer = 1 - 0.2 * math.min(time / CLOSE_SECONDS, 1)
		local eye = position + (flight.outward * EYE_OUT + flight.forward * EYE_AHEAD) * nearer + Vector3.new(0, EYE_UP, 0)
		local close = CFrame.lookAt(eye, position) * CFrame.Angles(0, 0, math.rad(WOBBLE) * math.sin(time * 9))
		if not now.held then
			return close, FOV -- the player's own marble, which comes back somewhere else
		end
		local back = math.clamp((time - CLOSE_SECONDS) / RETURN_SECONDS, 0, 1)
		back = back * back * (3 - 2 * back)
		return close:Lerp(usual, back), FOV + (usualFov - FOV) * back
	end

	-- Drops everything, as when leaving. The marbles stay as they are
	function fly.clear()
		table.clear(flights)
		table.clear(still)
		shot = nil
		whistle:Stop()
	end

	return fly
end

-- Away from the track and along it, both flat, for a marble near a spot
function FlyOff.directions(spot: any, position: Vector3): (Vector3, Vector3)
	local offset = spot.frame:PointToObjectSpace(position)
	local right = (spot.frame.RightVector * FLAT).Unit
	return right * (if offset.X < 0 then -1 else 1), (spot.frame.LookVector * FLAT).Unit
end

return FlyOff
