--!strict
-- A marble flying off the track. The flight isn't real: it goes higher and slower than it should, and through anything in
-- the way, so that it can be seen from the race. The camera and the race never stop for it: a close-up that did was tried
-- in v93, and it broke up the action too much.

local RollSounds = require(script.Parent.Parent:WaitForChild("RollTest"):WaitForChild("RollSounds")) :: any
local Effects = require(script.Parent.Parent:WaitForChild("Effects")) :: any

local FLAT = Vector3.new(1, 0, 1)
local OUT, UP, ON = 13, 27, 0.35 -- studs/s outward and up, and how much of its speed along the track it keeps
local ON_MOST = 14 -- studs/s
local LIFT = 0.62 -- how much of gravity is taken away

local FlyOff = {}
FlyOff.SECONDS = 0.95

function FlyOff.new(): any
	local flights: { [any]: boolean } = {}
	local whistle = RollSounds.newSound("whistle", Effects.output, nil, false)
	local whistledAt = 0

	local fly = {}

	-- outward: away from the track. forward: along it. Both flat. heard: whether it whistles on the way down
	function fly.launch(racer: any, outward: Vector3, forward: Vector3, heard: boolean)
		local part = racer.ball.part :: BasePart
		local along = math.clamp(part.AssemblyLinearVelocity:Dot(forward) * ON, 0, ON_MOST)
		part.CanCollide = false -- popUp makes it solid again
		part.AssemblyLinearVelocity = outward * OUT + forward * along + Vector3.new(0, UP, 0)
		racer.mood = "agape"
		flights[racer] = true
		if heard then
			whistledAt = os.clock()
			RollSounds.replay(whistle)
		end
	end

	-- Call before every physics step
	function fly.step()
		for racer in flights do
			racer.ball.push(Vector3.new(0, workspace.Gravity * LIFT, 0), 0)
		end
		whistle.PlaybackSpeed = 1.5 - 0.8 * math.clamp((os.clock() - whistledAt) / FlyOff.SECONDS, 0, 1) -- falling in pitch
	end

	function fly.land(racer: any)
		flights[racer] = nil
	end

	-- Drops everything, as when leaving. The marbles stay as they are
	function fly.clear()
		table.clear(flights)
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
