--!strict
-- Connects players to the arcade: profiles, skins, calibration, leaderboards, and messages to games.
-- Each game's referee is a module in Games beside this script, named like its folder in Shared.Games:
--   newSave() -> save                  mergeSave(into, from)           readLegacy(data) -> save (optional)
--   onEvent(context, name, ...)        onRequest(context, name, ...) -> reply
--   boards = { [boardId] = leaderboard config }
--   steps = { "Picked", "Started", ..., "Finished" }, the stages of one attempt, for analytics

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local arcade = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arcade")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local GameCatalog = require(arcade:WaitForChild("GameCatalog")) :: any
local SkinCatalog = require(arcade:WaitForChild("SkinCatalog")) :: any
local Leaderboards = require(script.Parent:WaitForChild("Leaderboards")) :: any
local PlayerData = require(script.Parent:WaitForChild("PlayerData")) :: any
local PlayerSteps = require(script.Parent:WaitForChild("PlayerSteps")) :: any
local RollSteps = require(script.Parent:WaitForChild("RollSteps")) :: any -- prototype

local CALIBRATION_SAVE_GAP = 10 -- seconds between immediate calibration saves

local referees: { [string]: any } = {}
local boards: { [string]: { [string]: any } } = {}
local refereeFolder = script.Parent:WaitForChild("Games")
for _, entry in GameCatalog.games do
	local referee = require(refereeFolder:WaitForChild(entry.id)) :: any
	referees[entry.id] = referee
	boards[entry.id] = {}
	for boardId, config in referee.boards do
		boards[entry.id][boardId] = Leaderboards.open(config)
	end
end
PlayerData.start(referees)
PlayerSteps.start(function(player: Player): boolean
	local session = PlayerData.get(player)
	return session ~= nil and GameCatalog.totalStars(session.saves) > 0
end)

-- Everything a referee may touch: this player, in this game
local function newContext(player: Player, session: any, id: string): any
	return {
		player = player,
		save = session.saves[id],
		scratch = session.scratch[id], -- forgotten when the player leaves
		saveSoon = function()
			PlayerData.saveSoon(player, session)
		end,
		-- Yields. The board keeps the player's best score, so it's safe to submit every one.
		submitScore = function(boardId: string, score: number): { recorded: boolean, rank: number? }
			local board = boards[id][boardId]
			local recorded = PlayerData.holdShutdown(function()
				return board.submit(player.UserId, score)
			end)
			return { recorded = recorded, rank = board.rankOf(player.UserId) }
		end,
		-- For analytics. what: the level, once it's been checked
		beginAttempt = function(what: string)
			PlayerSteps.begin(player, id, what, referees[id].steps, { `{id} - {what}` })
		end,
		reachStep = function(what: string, step: string, doneBefore: boolean?)
			PlayerSteps.reach(player, id, what, step, doneBefore)
		end,
	}
end

local getProfile = remotes:WaitForChild("GetProfile") :: RemoteFunction
getProfile.OnServerInvoke = function(player: Player): any
	local session = PlayerData.waitFor(player)
	if not session then
		return nil
	end
	return {
		saves = session.saves,
		skin = session.skin,
		calibrations = session.calibrations,
		canSave = session.canSave,
	}
end

local gameEvent = remotes:WaitForChild("GameEvent") :: RemoteEvent
gameEvent.OnServerEvent:Connect(function(player: Player, id: any, ...: any)
	local session = PlayerData.get(player)
	local referee = if type(id) == "string" then referees[id] else nil
	if session and referee then
		referee.onEvent(newContext(player, session, id), ...)
	end
end)

local gameRequest = remotes:WaitForChild("GameRequest") :: RemoteFunction
gameRequest.OnServerInvoke = function(player: Player, id: any, ...: any): any
	local session = PlayerData.get(player)
	local referee = if type(id) == "string" then referees[id] else nil
	if not session or not referee then
		return nil
	end
	return referee.onRequest(newContext(player, session, id), ...)
end

local getLeaderboard = remotes:WaitForChild("GetLeaderboard") :: RemoteFunction
getLeaderboard.OnServerInvoke = function(_player: Player, id: any, boardId: any): any
	if type(id) ~= "string" or type(boardId) ~= "string" then
		return nil
	end
	local board = boards[id] and boards[id][boardId]
	return if board then board.getTop() else nil
end

local selectSkin = remotes:WaitForChild("SelectSkin") :: RemoteEvent
selectSkin.OnServerEvent:Connect(function(player: Player, id: any)
	local session = PlayerData.get(player)
	local skin = SkinCatalog.get(id)
	if session and skin and GameCatalog.totalStars(session.saves) >= skin.stars then
		session.skin = skin.id
		session.dirty = true -- saved by the next autosave or when they leave
	end
end)

-- How far the player has got, for analytics only. It never changes their progress.
local reportStep = remotes:WaitForChild("ReportStep") :: RemoteEvent
reportStep.OnServerEvent:Connect(function(player: Player, name: any, ...: any)
	if name == "ready" then
		PlayerSteps.ready(player)
	elseif name == "roll" then
		RollSteps.onReport(player, ...)
	end
end)

local calibrationSavedAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local saveCalibration = remotes:WaitForChild("SaveCalibration") :: RemoteEvent
saveCalibration.OnServerEvent:Connect(function(player: Player, device: any, values: any)
	local session = PlayerData.get(player)
	if not session or not PlayerData.setCalibration(session, device, values) then
		return
	end
	if os.clock() - (calibrationSavedAt[player] or -math.huge) > CALIBRATION_SAVE_GAP then
		calibrationSavedAt[player] = os.clock()
		PlayerData.saveSoon(player, session)
	end
end)
