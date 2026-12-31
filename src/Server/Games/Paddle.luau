--!strict
-- Referees the paddle game. The ball runs on the player's device, so only scores that fit the time played count.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local code = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Games"):WaitForChild("Paddle")
local PaddleRules = require(code:WaitForChild("PaddleRules")) :: any
local PaddleSettings = require(code:WaitForChild("PaddleSettings")) :: any

local CLOCK_SLACK = 3 -- seconds of network delay to allow
local MODES = { "bullseye", "climb" } -- each has a best for every world: a score, or meters climbed

type Save = { bullseye: { [string]: number }, climb: { [string]: number } }
type Scratch = { world: string?, mode: string?, startedAt: number? }

local Paddle = {}

-- One Bullseye Top 10 for each world
Paddle.boards = {}
for _, world in PaddleSettings.worlds do
	Paddle.boards[world.id] = { store = "PaddleBullseye" .. world.id, lowestWins = false, scale = 1 }
end

function Paddle.newSave(): Save
	return { bullseye = {}, climb = {} }
end

-- Highest scores win
function Paddle.mergeSave(into: any, from: any)
	for _, mode in MODES do
		if type(from[mode]) == "table" then
			for id, score in from[mode] do
				if type(id) == "string" and type(score) == "number" and score == score then
					into[mode][id] = math.max(into[mode][id] or 0, score)
				end
			end
		end
	end
end

function Paddle.onEvent(context: any, name: any, worldId: any, mode: any)
	if name == "started" and PaddleRules.getWorld(worldId) and table.find(MODES, mode) then
		local scratch = context.scratch :: Scratch
		scratch.world, scratch.mode, scratch.startedAt = worldId, mode, os.clock()
	end
end

-- count: hits in the circle for Bullseye, bounces for Keep It Up
local function onFinished(context: any, worldId: any, mode: any, score: any, count: any, tiltOnly: any): any
	local scratch = context.scratch :: Scratch
	local world = PaddleRules.getWorld(worldId)
	if not world or scratch.world ~= worldId or scratch.mode ~= mode or not scratch.startedAt then
		return nil
	end
	if type(score) ~= "number" or type(count) ~= "number" or not (score >= 0) or not (count >= 0) then
		return nil -- also rejects NaN
	end
	local seconds = os.clock() - scratch.startedAt + CLOCK_SLACK
	scratch.startedAt = nil -- each round counts once

	local isBullseye = mode == "bullseye"
	local most = if isBullseye then PaddleRules.mostPoints(count) else PaddleRules.mostMeters(world, count)
	local fastest = if isBullseye then 1 else PaddleSettings.climb.fastest
	if count > PaddleRules.mostBounces(world, seconds, fastest) or score > most then
		return nil
	end

	local bests = context.save[mode]
	if score > (bests[worldId] or 0) then
		bests[worldId] = score
		context.saveSoon()
	end
	if not isBullseye or tiltOnly ~= true or score == 0 then
		return { recorded = false }
	end
	return context.submitScore(worldId, score)
end

function Paddle.onRequest(context: any, name: any, ...: any): any
	if name == "finished" then
		return onFinished(context, ...)
	end
	return nil
end

return Paddle
