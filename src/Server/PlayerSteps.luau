--!strict
-- Tells Roblox's analytics how far players get, so its funnel charts show where they stop.
--   New players: one funnel, once each. Roblox ignores repeats, so returning players do no harm.
--   Attempts: one funnel per game, a new one each time something is picked. Its steps come from the game,
--   and must include "Started" and "Finished".
-- Nothing here is saved. Studio never sends analytics, so there it prints what would be sent.

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

-- Never renumber or reuse these: the charts keep their history by number. Add new ones at the end.
local NEW_PLAYER_STEPS = {
	"Joined",
	"Picked a maze or track",
	"Phone ready",
	"Started rolling",
	"Finished a maze or track",
	"Started a different one",
}
local PICKED, READY, STARTED, FINISHED, ANOTHER = 2, 3, 4, 5, 6

local ATTEMPTS_PER_MINUTE = 12 -- per player. More than this isn't play, so the rest aren't counted
local FIELDS = {
	Enum.AnalyticsCustomFieldKeys.CustomField01.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField02.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField03.Name,
}

type Attempt = {
	id: string,
	funnel: string,
	what: string,
	steps: { string },
	reached: number,
	fields: { [string]: string },
}
type State = {
	reached: number, -- of NEW_PLAYER_STEPS, this visit
	finished: { [string]: boolean }, -- this visit
	attempt: Attempt?,
	minute: number, -- when the current minute of counting attempts began
	attempts: number, -- in that minute
}

local PlayerSteps = {}

local states: { [Player]: State } = {}
local hasProgress: (Player) -> boolean = function()
	return false
end

-- Analytics must never break the game
local function send(text: string, action: () -> ())
	if RunService:IsStudio() then
		print(`[Steps] {text}`)
	end
	local ok, problem = pcall(action)
	if not ok then
		warn(`Couldn't log "{text}": {problem}`)
	end
end

-- Logs every step up to this one that hasn't been reached this visit, in order
local function advance(player: Player, state: State, target: number)
	while state.reached < target do
		state.reached += 1
		local step = state.reached
		send(`New player {step} {NEW_PLAYER_STEPS[step]}`, function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, step, NEW_PLAYER_STEPS[step])
		end)
	end
end

local function logAttempt(player: Player, attempt: Attempt)
	local step = attempt.reached
	local name = attempt.steps[step]
	send(`{attempt.funnel} {step} {name} ({attempt.what}) {attempt.id}`, function()
		AnalyticsService:LogFunnelStepEvent(player, attempt.funnel, attempt.id, step, name, attempt.fields)
	end)
end

-- The player chose something to play, or opened a game where they will
function PlayerSteps.picked(player: Player)
	local state = states[player]
	if state then
		advance(player, state, PICKED)
	end
end

-- The phone's directions are known, or the player skipped that, or there's no sensor
function PlayerSteps.ready(player: Player)
	local state = states[player]
	if state and state.reached >= PICKED then
		advance(player, state, READY)
	end
end

-- Starts a new attempt, in place of any other.
-- what: the maze or track. steps: the names of this funnel's steps, always the same for one funnel.
-- details: up to three texts that the charts can be split by, each from a short fixed list
function PlayerSteps.begin(player: Player, funnel: string, what: string, steps: { string }, details: { string })
	local state = states[player]
	if not state then
		return
	end
	advance(player, state, PICKED)
	state.attempt = nil
	local now = os.clock()
	if now - state.minute > 60 then
		state.minute, state.attempts = now, 0
	end
	state.attempts += 1
	if state.attempts > ATTEMPTS_PER_MINUTE then
		return
	end
	local fields: { [string]: string } = {}
	for index, detail in details do
		fields[FIELDS[index]] = detail
	end
	local attempt: Attempt = {
		id = HttpService:GenerateGUID(false),
		funnel = funnel,
		what = what,
		steps = steps,
		reached = 1,
		fields = fields,
	}
	state.attempt = attempt
	logAttempt(player, attempt)
end

-- The player got to a step of their attempt. Ignores skipped and repeated steps.
-- Call it only once the step has been checked. doneBefore: their save shows they've finished this one
function PlayerSteps.reach(player: Player, funnel: string, what: string, step: string, doneBefore: boolean?)
	local state = states[player]
	local attempt = state and state.attempt
	if not state or not attempt or attempt.funnel ~= funnel or attempt.what ~= what then
		return
	elseif attempt.steps[attempt.reached + 1] ~= step then
		return
	end
	attempt.reached += 1
	logAttempt(player, attempt)

	local key = `{funnel} {what}`
	if step == "Started" then
		advance(player, state, STARTED)
		if next(state.finished) or hasProgress(player) then
			advance(player, state, FINISHED)
			if not doneBefore and not state.finished[key] then
				advance(player, state, ANOTHER)
			end
		end
	elseif step == "Finished" then
		advance(player, state, FINISHED)
		state.finished[key] = true
	end
end

local function onPlayerAdded(player: Player)
	if states[player] then
		return
	end
	local state: State = { reached = 0, finished = {}, attempt = nil, minute = os.clock(), attempts = 0 }
	states[player] = state
	advance(player, state, 1)
end

-- finishedBefore: whether the player's save shows they have ever finished anything
function PlayerSteps.start(finishedBefore: (Player) -> boolean)
	hasProgress = finishedBefore
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

return PlayerSteps
