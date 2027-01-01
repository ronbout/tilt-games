--!strict
-- PROTOTYPE, like the rolling test it goes with. Checks the steps the player's device reports, for analytics only.
-- The ball runs on that device, so this can only refuse what's out of order, unknown or impossibly fast.

local StarterPlayer = game:GetService("StarterPlayer")

local PlayerSteps = require(script.Parent:WaitForChild("PlayerSteps")) :: any
local arcade = StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("Client"):WaitForChild("Arcade")
local RollSettings = require(arcade:WaitForChild("RollTest"):WaitForChild("RollSettings")) :: any

local FUNNEL = "Roll"
local STEPS = { "Picked", "Started", "Halfway", "Finished" } -- changing these breaks the charts' history
local MODES = { "Alone", "Race", "Ghost" }
-- Seconds since the start. A robot going flat out finished in 26; lower these if a shorter track is added
local SOONEST: { [string]: number } = { Halfway = 5, Finished = 12 }

type Roll = { track: string, startedAt: number? }
local rolls: { [Player]: Roll } = setmetatable({}, { __mode = "k" }) :: any

local RollSteps = {}

function RollSteps.onReport(player: Player, step: any, track: any, mode: any)
	if step == "Opened" then
		PlayerSteps.picked(player)
		return
	elseif step == "Picked" then
		if type(track) == "string" and table.find(RollSettings.tracks, track) and table.find(MODES, mode) then
			rolls[player] = { track = track, startedAt = nil }
			PlayerSteps.begin(player, FUNNEL, track, STEPS, { `Track - {track}`, `Mode - {mode}` })
		end
		return
	end

	local roll = rolls[player]
	if not roll then
		return
	elseif step == "Started" and not roll.startedAt then
		roll.startedAt = os.clock()
	elseif step == "Halfway" or step == "Finished" then
		if not roll.startedAt or os.clock() - roll.startedAt < SOONEST[step] then
			return
		end
	else
		return
	end
	PlayerSteps.reach(player, FUNNEL, roll.track, step)
end

return RollSteps
