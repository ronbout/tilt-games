--!strict
-- A recording of one roll down a track, small enough to save or send, and how to play it back.
-- It knows nothing about screens or balls. read() refuses anything malformed, but a well-made fake still passes:
-- a server that accepts recordings from players must also check that the run was possible.
--
-- The format, version 1, in bytes:
--   1 version, 1 layout, 1 length of the track's name, the name, 4 seconds to the finish, 2 how many samples,
--   1 how many jumps, 2 for each jump, then 8 for each sample: x, y, z and distance along the track
-- Samples are evenly spaced, except that the last is at the finish. A jump is the first sample after the ball was put
-- somewhere else, as after a fall. Never change what a version means: add a new one.

local VERSION = 1
local PER_SECOND = 10
local PER_STUD = 25 -- the finest step is 1/25 stud, and the furthest distance about 1,310 studs
local MAX_SECONDS = 180
local MAX_JUMPS = 255
local MAX_NAME = 30
local HEADER_BYTES = 10 -- without the name
local SAMPLE_BYTES = 8

-- layout: goes up when the track's shape changes, because older recordings no longer fit it
-- furthest: the greatest distance along the track up to each sample
export type Recording = {
	track: string,
	layout: number,
	seconds: number,
	positions: { Vector3 },
	furthest: { number },
	jumps: { [number]: boolean },
}
export type Recorder = {
	add: (time: number, position: Vector3, along: number, jumped: boolean) -> (),
	finish: (seconds: number) -> buffer?,
}

local RollRecording = {}

local function write(track: string, layout: number, seconds: number, positions: { Vector3 }, alongs: { number }, jumps: { number }): buffer
	local data = buffer.create(HEADER_BYTES + #track + #jumps * 2 + #positions * SAMPLE_BYTES)
	buffer.writeu8(data, 0, VERSION)
	buffer.writeu8(data, 1, layout)
	buffer.writeu8(data, 2, #track)
	buffer.writestring(data, 3, track)
	local at = 3 + #track
	buffer.writef32(data, at, seconds)
	buffer.writeu16(data, at + 4, #positions)
	buffer.writeu8(data, at + 6, #jumps)
	at += 7
	for _, index in jumps do
		buffer.writeu16(data, at, index)
		at += 2
	end
	local function small(studs: number): number
		return math.clamp(math.round(studs * PER_STUD), -32768, 32767)
	end
	for index, position in positions do
		buffer.writei16(data, at, small(position.X))
		buffer.writei16(data, at + 2, small(position.Y))
		buffer.writei16(data, at + 4, small(position.Z))
		buffer.writeu16(data, at + 6, math.max(small(alongs[index]), 0))
		at += SAMPLE_BYTES
	end
	return data
end

-- Call add every frame with the seconds since the start, and finish at the finish line.
-- jumped: the ball was put somewhere else since the last call. finish returns nil if the roll was too long to keep.
function RollRecording.start(track: string, layout: number): Recorder
	local positions: { Vector3 }, alongs: { number }, jumps: { number } = {}, {}, {}
	local lastTime, lastPosition, lastAlong = 0, nil :: Vector3?, 0

	-- Frames don't fall exactly on the sample times, so work out where the ball was in between
	local function add(time: number, position: Vector3, along: number, jumped: boolean)
		if time > MAX_SECONDS then
			return
		end
		if jumped then
			table.insert(jumps, #positions + 1)
		end
		while #positions / PER_SECOND <= time do
			local from = lastPosition
			if from and not jumped and time > lastTime then
				local part = math.clamp((#positions / PER_SECOND - lastTime) / (time - lastTime), 0, 1)
				table.insert(alongs, lastAlong + (along - lastAlong) * part)
				table.insert(positions, from:Lerp(position, part))
			else
				table.insert(alongs, along)
				table.insert(positions, position)
			end
		end
		lastTime, lastPosition, lastAlong = time, position, along
	end

	return {
		add = add,
		finish = function(seconds: number): buffer?
			local last = lastPosition
			if not last or seconds > MAX_SECONDS or #jumps > MAX_JUMPS then
				return nil
			end
			table.insert(positions, last)
			table.insert(alongs, lastAlong)
			return write(track, layout, seconds, positions, alongs, jumps)
		end,
	}
end

-- Returns nil for anything that isn't a whole recording this version of the game understands
function RollRecording.read(data: any): Recording?
	if typeof(data) ~= "buffer" then
		return nil
	end
	local size = buffer.len(data)
	if size < HEADER_BYTES or buffer.readu8(data, 0) ~= VERSION then
		return nil
	end
	local nameLength = buffer.readu8(data, 2)
	if nameLength > MAX_NAME or size < HEADER_BYTES + nameLength then
		return nil
	end
	local at = 3 + nameLength
	local seconds = buffer.readf32(data, at)
	local count, jumpCount = buffer.readu16(data, at + 4), buffer.readu8(data, at + 6)
	if not (seconds > 0 and seconds <= MAX_SECONDS) then -- also refuses NaN
		return nil
	elseif math.abs(count - (seconds * PER_SECOND + 1.5)) > 1 then
		return nil
	elseif size ~= HEADER_BYTES + nameLength + jumpCount * 2 + count * SAMPLE_BYTES then
		return nil
	end
	at += 7
	local recording: Recording = {
		track = buffer.readstring(data, 3, nameLength),
		layout = buffer.readu8(data, 1),
		seconds = seconds,
		positions = table.create(count),
		furthest = table.create(count),
		jumps = {},
	}
	for _ = 1, jumpCount do
		recording.jumps[buffer.readu16(data, at)] = true
		at += 2
	end
	local furthest = 0
	for index = 1, count do
		recording.positions[index] = Vector3.new(
			buffer.readi16(data, at) / PER_STUD,
			buffer.readi16(data, at + 2) / PER_STUD,
			buffer.readi16(data, at + 4) / PER_STUD
		)
		furthest = math.max(furthest, buffer.readu16(data, at + 6) / PER_STUD)
		recording.furthest[index] = furthest
		at += SAMPLE_BYTES
	end
	return recording
end

local function timeOf(recording: Recording, index: number): number
	return if index >= #recording.positions then recording.seconds else (index - 1) / PER_SECOND
end

-- Where the ball was at a time
function RollRecording.positionAt(recording: Recording, time: number): Vector3
	local positions = recording.positions
	local index = math.clamp(math.floor(time * PER_SECOND) + 1, 1, #positions)
	local from, to = positions[index], positions[index + 1]
	if not to or recording.jumps[index + 1] then
		return from
	end
	local starts, ends = timeOf(recording, index), timeOf(recording, index + 1)
	local part = if ends > starts then math.clamp((time - starts) / (ends - starts), 0, 1) else 1
	return from:Lerp(to, part)
end

-- Seconds until the ball is next put back after a fall, and seconds since it last was. Each is math.huge if there's none
function RollRecording.putBack(recording: Recording, time: number): (number, number)
	local untilNext, sinceLast = math.huge, math.huge
	for index in recording.jumps do
		local at = timeOf(recording, index)
		if at > time then
			untilNext = math.min(untilNext, at - time)
		else
			sinceLast = math.min(sinceLast, time - at)
		end
	end
	return untilNext, sinceLast
end

-- When the ball first got this far along the track
function RollRecording.timeTo(recording: Recording, along: number): number
	local furthest = recording.furthest
	for index, reached in furthest do
		if reached >= along then
			if index == 1 then
				return 0
			end
			local before = furthest[index - 1]
			local starts, ends = timeOf(recording, index - 1), timeOf(recording, index)
			return starts + (ends - starts) * (along - before) / (reached - before)
		end
	end
	return recording.seconds
end

return RollRecording
