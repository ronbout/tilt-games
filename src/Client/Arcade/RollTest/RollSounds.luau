--!strict
-- What the rolling test sounds like: the balls rolling over each kind of ground, what they hit, and the wind rushing by.
-- Which sounds a place uses is in its file in Worlds. The player's own ball is heard everywhere, and a rival's from
-- where it is.

local Effects = require(script.Parent.Parent:WaitForChild("Effects")) :: any

local BALL_RADIUS = 1.5
local ON_GROUND = 0.6 -- studs above the track at which a ball stops being heard rolling
local FAST = 45 -- studs/s at which rolling is at its loudest
local HIT_SPEED, HARD_HIT = 4, 28 -- studs/s into a thing. Anything gentler makes no sound
local LAND_SPEED = 9 -- the same, for the ground
local HIT_GAP = 0.12 -- seconds between hits
local FOLLOW = 12 -- how quickly rolling follows the ball's speed
local RIVAL_REACH = 110 -- studs at which a rival can't be heard any more
local MOST = 3 -- the loudest an AudioPlayer or an AudioFader goes

-- All from Roblox's Pro Sound Effects library. from, to: the part of the recording used, in seconds. 0, 0 is all of it
-- volume: what makes it about as loud as the rest, because the recordings differ a lot
local LIBRARY = {
	-- Rolling
	sidewalk = { id = 9125955990, from = 6, to = 27, volume = 0.3 },
	snow = { id = 9125945654, from = 1.5, to = 17, volume = 1 },
	planks = { id = 9112886780, from = 0, to = 0, volume = 0.8 },
	-- Hitting
	wood = { id = 9120871247, from = 0.09, to = 0.5, volume = 0.7 },
	metal = { id = 9116510107, from = 0, to = 1.4, volume = 0.8, speed = 1.6 }, -- faster, so phone speakers can play it
	stone = { id = 9113805612, from = 0.27, to = 0.62, volume = 1.1, speed = 1.5 },
	soft = { id = 9113469691, from = 0.38, to = 0.75, volume = 0.7 },
	tick = { id = 9117374026, from = 0, to = 0, volume = 2.4, speed = 0.6 },
	splash = { id = 9120585252, from = 0, to = 0, volume = 1.6 },
	whistle = { id = 9113041580, from = 0, to = 0, volume = 0.8 }, -- a whistle winding down, for flying off
	-- In the air
	wind = { id = 9114057104, from = 0, to = 0, volume = 9 },
	trees = { id = 9116258071, from = 0, to = 24, volume = 9 },
	surf = { id = 9119676058, from = 0, to = 0, volume = 0.8 },
	gulls = { id = 9112870844, from = 0, to = 0, volume = 1.8 },
	raven = { id = 9118066965, from = 0, to = 0, volume = 1.2 },
} :: { [string]: any }

local RollSounds = {}

-- Makes a sound and sends it to a speaker: an AudioEmitter, or the phone's own if nil.
-- Returns it at full loudness, and a function that changes that, where 1 is full
function RollSounds.newSound(name: string, parent: Instance, speaker: Instance?, loop: boolean): (AudioPlayer, (number) -> ())
	local recording = LIBRARY[name]
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Asset = `rbxassetid://{recording.id}`
	player.PlaybackSpeed = recording.speed or 1
	player.Looping = loop
	if recording.to > 0 then
		player.PlaybackRegion = NumberRange.new(recording.from, recording.to)
	end
	player.Parent = parent

	local from: Instance = player
	local full = recording.volume
	if full > MOST then
		local boost = Instance.new("AudioFader")
		boost.Volume = MOST
		boost.Parent = player
		local wire = Instance.new("Wire")
		wire.SourceInstance, wire.TargetInstance = player, boost
		wire.Parent = boost
		from = boost
		full /= MOST
	end
	local out = Instance.new("Wire")
	out.SourceInstance, out.TargetInstance = from, speaker or Effects.output
	out.Parent = player

	local function setLoudness(loudness: number)
		player.Volume = full * loudness
	end
	setLoudness(1)
	return player, setLoudness
end

-- Puts a speaker on a part. reach: studs at which it can't be heard any more
function RollSounds.newSpeaker(part: BasePart, reach: number): AudioEmitter
	local speaker = Instance.new("AudioEmitter")
	speaker:SetDistanceAttenuation({ [0] = 1, [reach * 0.15] = 1, [reach * 0.45] = 0.35, [reach] = 0 })
	speaker.Parent = part
	return speaker
end

-- Plays one of newSound's from its start
function RollSounds.replay(player: AudioPlayer)
	player:Stop()
	player.TimePosition = LIBRARY[player.Name].from
	player:Play()
end

-- One ball's sounds. lineEvery: how many spots apart the lines across the track are
local function newVoice(ball: any, mine: boolean, sounds: any, sea: number?, lineEvery: number): any
	local holder = Instance.new("Folder")
	holder.Name = "RollSounds"
	holder.Parent = ball.part
	local speaker = if mine then nil else RollSounds.newSpeaker(ball.part, RIVAL_REACH)

	local rolling: { [string]: any } = {}
	for _, name in { sounds.floor, sounds.openFloor } do
		local player, setLoudness = RollSounds.newSound(name, holder, speaker, true)
		setLoudness(0)
		player:Play()
		rolling[name] = { player = player, setLoudness = setLoudness, loudness = 0 }
	end

	local hits: { [string]: any } = {}
	for _, name in { "wood", "metal", "stone", "soft", "tick", "splash" } do
		local player, setLoudness = RollSounds.newSound(name, holder, speaker, false)
		hits[name] = { player = player, setLoudness = setLoudness, speed = player.PlaybackSpeed }
	end
	local function hit(name: string, loudness: number, speed: number)
		local sound = hits[name]
		sound.setLoudness(loudness)
		sound.player.PlaybackSpeed = sound.speed * speed
		RollSounds.replay(sound.player)
	end

	local lastHit = 0
	function ball.onHit(other: BasePart, speed: number, ground: boolean)
		local now = os.clock()
		if other.Name == "Ball" or speed < (if ground then LAND_SPEED else HIT_SPEED) or now - lastHit < HIT_GAP then
			return
		end
		lastHit = now
		local kind = other:GetAttribute("Sound") or (if other.Name == "Rail" then sounds.rail else sounds.ground)
		hit(kind, 0.2 + 0.8 * math.clamp(speed / HARD_HIT, 0, 1), 0.94 + 0.12 * math.random())
	end

	local lastLine = 0
	local wet = false
	return {
		update = function(at: number, spot: any, deltaTime: number)
			local part = ball.part
			local live = not part.Anchored and part.CanCollide
			local speed = part.AssemblyLinearVelocity.Magnitude
			local height = spot.frame:PointToObjectSpace(part.Position).Y - BALL_RADIUS
			local heard = live and math.abs(height) < ON_GROUND
			local share = if heard then math.clamp(speed / FAST, 0, 1) else 0
			local under = if spot.open then sounds.openFloor else sounds.floor
			for name, sound in rolling do
				local wanted = if name == under then share ^ 1.2 else 0
				sound.loudness += (wanted - sound.loudness) * (1 - math.exp(-FOLLOW * deltaTime))
				sound.setLoudness(sound.loudness)
				sound.player.PlaybackSpeed = 0.75 + 0.65 * math.clamp(speed / FAST, 0, 1.2)
			end

			-- The joints between slabs and planks tick by, faster as the ball speeds up
			local line = math.floor((at - 1) / lineEvery)
			local joint = if spot.open then sounds.openJoint else sounds.joint
			if joint and heard and speed > 2 and line ~= lastLine and os.clock() - lastHit > HIT_GAP then
				hit(joint, 0.08 + 0.2 * share, 1.3)
			end
			lastLine = line

			local isWet = sea ~= nil and live and part.Position.Y < sea
			if isWet and not wet then
				hit("splash", 1, 1)
			end
			wet = isWet
		end,
		close = function()
			ball.onHit = nil
			holder:Destroy()
			if speaker then
				speaker:Destroy()
			end
		end,
	}
end

-- world: one of the Worlds. sea: how high its water is, if it has any
function RollSounds.open(world: any, sea: number?, lineEvery: number): any
	local voices: { [any]: any } = {}
	local rush, setRush = RollSounds.newSound("wind", Effects.output, nil, true)
	local loudest = world.sounds.rush
	setRush(0)
	rush.PlaybackSpeed = 1.5
	rush:Play()
	return {
		-- Every frame, for each ball. at: which spot of the track it's at
		update = function(ball: any, mine: boolean, at: number, spot: any, deltaTime: number)
			local voice = voices[ball]
			if not voice then
				voice = newVoice(ball, mine, world.sounds, sea, lineEvery)
				voices[ball] = voice
			end
			voice.update(at, spot, deltaTime)
			if mine then
				setRush(math.clamp(ball.part.AssemblyLinearVelocity.Magnitude / FAST, 0, 1) ^ 2 * loudest)
			end
		end,
		close = function()
			for _, voice in voices do
				voice.close()
			end
			rush:Destroy()
		end,
	}
end

return RollSounds
