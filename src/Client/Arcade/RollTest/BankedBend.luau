--!strict
-- The shape of a bend that can also go downhill and lean into the turn. Flat slabs would leave little steps where the
-- track turns and tips at once, so RollTrack covers it with triangles, which meet exactly.
-- The bend starts straight and level across, leans in, and ends straight and level again.

local EASE = 0.25 -- the part of the bend at each end that is spent leaning in or out
local PIECE = 3 -- studs

local BankedBend = {}

local function smooth(part: number): number
	local share = math.clamp(part, 0, 1)
	return share * share * (3 - 2 * share)
end

-- section: { turn, radius, bank, down }. turn: degrees, left is negative. radius: of its tightest part
-- bank: degrees it leans. down: the slope to end with, in degrees, or nil to keep the one it starts with
-- position, heading, slope: where it starts, in studs and degrees
-- Returns the frames along its middle, with -Z along the track, and how long each piece is, then the heading and slope at its end
function BankedBend.frames(section: any, position: Vector3, heading: number, slope: number): ({ CFrame }, number, number, number)
	local long = math.abs(math.rad(section.turn)) * section.radius / (1 - EASE)
	local count = math.ceil(long / PIECE)
	local piece = long / count
	local side = math.sign(section.turn)
	local from, to = slope, section.down or slope
	local sharpest = math.deg(1 / section.radius) * side -- degrees for each stud

	local function lean(part: number): number
		return smooth(part / EASE) * smooth((1 - part) / EASE)
	end
	local function slopeAt(part: number): number
		return from + (to - from) * smooth(part)
	end
	local function frameAt(part: number): CFrame
		return CFrame.new(position)
			* CFrame.Angles(0, math.rad(-heading), 0)
			* CFrame.Angles(math.rad(-slopeAt(part)), 0, 0)
			* CFrame.Angles(0, 0, math.rad(-section.bank * side * lean(part)))
	end

	local frames = { frameAt(0) }
	local first = heading
	for index = 1, count do
		local part = (index - 0.5) / count
		local turned = sharpest * lean(part) * piece
		heading += turned / 2
		position += frameAt(part).LookVector * piece
		heading += turned / 2
		if index == count then
			heading = first + section.turn -- exactly, so that the next section is straight on
		end
		table.insert(frames, frameAt(index / count))
	end
	return frames, piece, heading, to
end

-- Splits a triangle into two right-angled ones, which Roblox's wedges can fill. thick: how far they go down from the
-- surface. up: roughly which way is up. Returns { size, frame } for each
function BankedBend.wedges(a: Vector3, b: Vector3, c: Vector3, thick: number, up: Vector3): { { any } }
	-- Turn it so that bc is the longest side
	local ab, ac, bc = (b - a).Magnitude, (c - a).Magnitude, (c - b).Magnitude
	if ab > ac and ab > bc then
		a, c = c, a
	elseif ac > bc then
		a, b = b, a
	end
	local back = (c - b).Unit
	local across = (c - a):Cross(b - a).Unit
	local high = back:Cross(across).Unit
	local tall = math.abs((b - a):Dot(high))
	local down = if across:Dot(up) > 0 then -across else across
	local shift = down * thick / 2
	return {
		{ Vector3.new(thick, tall, math.abs((b - a):Dot(back))), CFrame.fromMatrix((a + b) / 2 + shift, across, high, back) },
		{ Vector3.new(thick, tall, math.abs((c - a):Dot(back))), CFrame.fromMatrix((a + c) / 2 + shift, -across, high, -back) },
	}
end

return BankedBend
