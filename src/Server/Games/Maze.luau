--!strict
-- Referees the maze game: checks finish times and Meltdown Runs.
-- The ball runs on the player's device, so only times that fit the server's own clock count.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local code = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Games"):WaitForChild("Maze")
local MazeCatalog = require(code:WaitForChild("MazeCatalog")) :: any
local mazes = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Maze"):WaitForChild("Mazes")

local MAX_BALL_SPEED = 40 -- studs/s; no one can average more than this
local CLOCK_SLACK = 3 -- seconds of network delay to allow

-- A Meltdown Run in progress: the three hardest mazes in order, each started exactly once
type Run = { stage: number, started: boolean, total: number }
type Scratch = { level: string?, startedAt: number?, run: Run? }
type Save = { best: { [string]: number }, bestRun: number? }

local Maze = {}

Maze.boards = {
	MeltdownRun = { store = "MeltdownRun", lowestWins = true, scale = 100 },
}

-- For analytics. Changing these breaks the charts' history
Maze.steps = { "Picked", "Started", "Finished" }

function Maze.newSave(): Save
	return { best = {}, bestRun = nil }
end

-- Fastest times win
function Maze.mergeSave(into: Save, from: any)
	if type(from.best) == "table" then
		for id, seconds in from.best do
			if type(id) == "string" and type(seconds) == "number" then
				into.best[id] = math.min(into.best[id] or math.huge, seconds)
			end
		end
	end
	if type(from.bestRun) == "number" then
		into.bestRun = math.min(into.bestRun or math.huge, from.bestRun)
	end
end

-- Before the arcade had several games, maze progress was saved at the top level
function Maze.readLegacy(data: any): any
	return { best = data.best, bestRun = data.bestRun }
end

local function onPicked(context: any, id: any)
	if type(id) == "string" and MazeCatalog.isUnlocked(context.save.best, id) then
		context.beginAttempt(id)
	end
end

local function onStarted(context: any, id: any, inRun: any)
	local level = if type(id) == "string" then MazeCatalog.getLevel(id) else nil
	if not level then
		return
	end
	local scratch = context.scratch :: Scratch
	scratch.level = id
	scratch.startedAt = os.clock()
	context.reachStep(id, "Started", context.save.best[id] ~= nil)

	local run = scratch.run
	if inRun ~= true or level.category ~= MazeCatalog.categories[#MazeCatalog.categories] then
		scratch.run = nil
	elseif level.number == 1 then
		scratch.run = { stage = 1, started = true, total = 0 }
	elseif run and run.stage == level.number and not run.started then
		run.started = true
	else
		scratch.run = nil -- a skipped or repeated maze ends the run
	end
end

-- Adds a finished maze to the run. After the last one, records the run and returns how it did.
local function advanceRun(context: any, seconds: number, tiltOnly: boolean): any
	local scratch, save = context.scratch :: Scratch, context.save :: Save
	local run = scratch.run
	if not run or not run.started then
		return nil
	end
	if not tiltOnly then
		scratch.run = nil
		return nil
	end
	run.total += seconds
	if run.stage < MazeCatalog.LEVELS_PER_CATEGORY then
		run.stage += 1
		run.started = false
		return nil
	end
	scratch.run = nil
	if run.total < (save.bestRun or math.huge) then
		save.bestRun = run.total
		context.saveSoon()
	end
	local placing = context.submitScore("MeltdownRun", run.total)
	return { total = run.total, recorded = placing.recorded, rank = placing.rank }
end

local function onFinished(context: any, id: any, seconds: any, tiltOnly: any): any
	local scratch, save = context.scratch :: Scratch, context.save :: Save
	if type(id) ~= "string" or type(seconds) ~= "number" or seconds ~= seconds then
		return nil
	end
	if scratch.level ~= id or not scratch.startedAt or not MazeCatalog.isUnlocked(save.best, id) then
		return nil
	end
	local elapsed = os.clock() - scratch.startedAt
	scratch.level = nil

	local maze = mazes:FindFirstChild(id)
	local fastest = if maze then (maze:GetAttribute("RouteLength") :: number) / MAX_BALL_SPEED else math.huge
	if seconds < fastest or math.abs(seconds - elapsed) > CLOCK_SLACK then
		return nil
	end
	context.reachStep(id, "Finished")
	if seconds < (save.best[id] or math.huge) then
		save.best[id] = seconds
		context.saveSoon()
	end
	return { best = save.best, run = advanceRun(context, seconds, tiltOnly == true) }
end

function Maze.onEvent(context: any, name: any, ...: any)
	if name == "started" then
		onStarted(context, ...)
	elseif name == "picked" then
		onPicked(context, ...)
	end
end

function Maze.onRequest(context: any, name: any, ...: any): any
	if name == "finished" then
		return onFinished(context, ...)
	end
	return nil
end

return Maze
