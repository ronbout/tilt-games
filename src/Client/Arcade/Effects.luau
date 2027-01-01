--!strict
-- Sounds and visual effects. All local to this player.

local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local POP_SOUND = "rbxassetid://79720213494288"
local POP_LEAD_IN = 0.11 -- the recording starts with this much silence
local LOSE_SOUND = "rbxassetid://100291570059220"
local LOSE_LEAD_IN = 0.08
local WIN_SOUND = "rbxassetid://96659579913194"
-- A real ping pong ball on a wooden paddle, from Roblox's Pro Sound Effects library
local KNOCK_SOUND = "rbxassetid://9117374026"
local CHIME_SOUND = "rbxassetid://112438902160302" -- one vibraphone note
local CHIME_STEPS = { 0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24 } -- semitones; any of these sound good together

local CONFETTI = {
	Color3.fromRGB(255, 205, 70),
	Color3.fromRGB(60, 220, 110),
	Color3.fromRGB(70, 170, 255),
	Color3.fromRGB(255, 90, 140),
}

local Effects = {}

local output = Instance.new("AudioDeviceOutput")
output.Name = "GameAudioOutput"
output.Parent = SoundService
Effects.output = output -- for games with sounds of their own

local function newPlayer(name: string, asset: string, volume: number, speed: number): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.Asset = asset
	player.Volume = volume
	player.PlaybackSpeed = speed
	player.Parent = output
	local wire = Instance.new("Wire")
	wire.SourceInstance = player
	wire.TargetInstance = output
	wire.Parent = player
	return player
end

local pop = newPlayer("Pop", POP_SOUND, 1, 1)
local plunk = newPlayer("Plunk", POP_SOUND, 1, 0.55) -- the same pop, much deeper
local lose = newPlayer("Lose", LOSE_SOUND, 1.8, 1) -- a quiet recording, so boosted
local win = newPlayer("Win", WIN_SOUND, 0.8, 1)
local knock = newPlayer("Knock", KNOCK_SOUND, 3, 1)
local chime = newPlayer("Chime", CHIME_SOUND, 0.35, 1)

local function play(player: AudioPlayer, from: number)
	player.TimePosition = from
	player:Play()
end

local haptic = Instance.new("HapticEffect")
haptic.Type = Enum.HapticEffectType.GameplayCollision
haptic.Parent = workspace

-- A short buzz, on phones that can
function Effects.buzz()
	haptic:Play()
end

-- A flat ring of light that spreads out and fades
local function ripple(position: Vector3, color: Color3, fromRadius: number, toRadius: number, seconds: number)
	local ring = Instance.new("Part")
	ring.Name = "Ripple"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.35
	ring.Size = Vector3.new(0.1, fromRadius * 2, fromRadius * 2)
	ring.CFrame = CFrame.new(position.X, math.max(3.3, position.Y + 0.3), position.Z) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = workspace
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ring, info, { Size = Vector3.new(0.1, toRadius * 2, toRadius * 2), Transparency = 1 }):Play()
	Debris:AddItem(ring, seconds)
end

local function confetti(position: Vector3)
	local holder = Instance.new("Part")
	holder.Name = "Confetti"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.Position = Vector3.new(position.X, math.max(4, position.Y + 1), position.Z)
	holder.Parent = workspace
	for _, color in CONFETTI do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Color = ColorSequence.new(color)
		emitter.LightEmission = 0.4
		emitter.Lifetime = NumberRange.new(0.7, 1.5)
		emitter.Speed = NumberRange.new(12, 34)
		emitter.Drag = 2.5
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-240, 240)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.2),
			NumberSequenceKeypoint.new(0.6, 1.6),
			NumberSequenceKeypoint.new(1, 0),
		})
		emitter.Parent = holder
		emitter:Emit(18)
	end
	Debris:AddItem(holder, 2)
end

function Effects.ballAppears(position: Vector3)
	play(pop, POP_LEAD_IN)
	ripple(position, Color3.fromRGB(120, 190, 255), 1.5, 4.5, 0.4)
end

function Effects.ballLost()
	play(lose, LOSE_LEAD_IN)
end

function Effects.ballDrops()
	play(plunk, POP_LEAD_IN)
end

-- The hard knock of a ball on a paddle. strength: 0 to 1; harder is louder and a touch sharper
function Effects.knock(strength: number)
	knock.Volume = 1 + 2 * strength
	knock.PlaybackSpeed = 0.94 + 0.12 * strength
	play(knock, 0)
end

-- A bell note for doing well. step: 1 for the first in a row; the note climbs with it
function Effects.chime(step: number)
	chime.PlaybackSpeed = 2 ^ (CHIME_STEPS[math.clamp(step, 1, #CHIME_STEPS)] / 12)
	play(chime, 0)
end

function Effects.celebrate(position: Vector3)
	play(win, 0)
	ripple(position, Color3.fromRGB(60, 220, 110), 2, 11, 0.7)
	task.delay(0.15, ripple, position, Color3.fromRGB(255, 205, 70), 2, 15, 0.8)
	confetti(position)
end

return Effects
