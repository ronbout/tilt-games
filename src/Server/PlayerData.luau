--!strict
-- Loads and saves players: their skin, how each of their devices reports tilt, and one save per game.
-- Games say how to merge their own saves, so an old or partial copy can never wipe out progress.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SkinCatalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arcade"):WaitForChild("SkinCatalog")) :: any

-- Studio playtests share the live data stores, so they get their own store
local STORE_NAME = if RunService:IsStudio() then "Progress_Studio" else "Progress"
local AUTOSAVE_SECONDS = 120
local ATTEMPTS = 4
local MAX_DEVICES = 6 -- calibrations remembered per player

type Calibrations = { [string]: { number } }
export type Session = {
	saves: { [string]: any }, -- by game id
	scratch: { [string]: any }, -- by game id; forgotten when the player leaves
	skin: string,
	calibrations: Calibrations,
	loaded: boolean, -- loading has finished, whether or not it worked
	canSave: boolean,
	dirty: boolean,
}

local PlayerData = {}

local games: { [string]: any } = {}
local sessions: { [Player]: Session } = {}

local store: DataStore? = nil
local storeOk, storeError = pcall(function()
	store = DataStoreService:GetDataStore(STORE_NAME)
end)
if not storeOk then
	warn("Progress won't be saved:", storeError)
end

local function withRetries(action: () -> any): (boolean, any)
	local ok, result = false, nil
	for attempt = 1, ATTEMPTS do
		ok, result = pcall(action)
		if ok then
			break
		end
		if attempt < ATTEMPTS then
			task.wait(2 ^ (attempt - 1) * (0.5 + math.random() / 2))
		end
	end
	return ok, result
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

-- A calibration is three directions, each of length 1, as nine numbers
local function isCalibration(values: any): boolean
	if type(values) ~= "table" or #values ~= 9 then
		return false
	end
	for first = 1, 7, 3 do
		local x, y, z = values[first], values[first + 1], values[first + 2]
		if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number" then
			return false
		end
		local length = math.sqrt(x * x + y * y + z * z)
		if not (length > 0.9 and length < 1.1) then -- also rejects NaN
			return false
		end
	end
	return true
end

-- Adds older calibrations, up to the limit, without replacing any already there
local function mergeCalibrations(into: Calibrations, from: any)
	if type(from) ~= "table" then
		return
	end
	local count = 0
	for _ in into do
		count += 1
	end
	for device, values in from do
		if count < MAX_DEVICES and type(device) == "string" and not into[device] and isCalibration(values) then
			into[device] = values
			count += 1
		end
	end
end

-- Merges everything stored for one game into its save
local function mergeStored(id: string, into: any, data: any)
	local entry = games[id]
	if type(data.games) == "table" and type(data.games[id]) == "table" then
		entry.mergeSave(into, data.games[id])
	end
	if entry.readLegacy then
		entry.mergeSave(into, entry.readLegacy(data))
	end
end

-- Saves still being sent. The server must not shut down until this is back to 0.
local busy = 0

local function save(player: Player, session: Session)
	local target = store
	if not target or not session.dirty then
		return
	end
	session.dirty = false
	busy += 1
	local saves = deepCopy(session.saves)
	local calibrations, skin = table.clone(session.calibrations), session.skin
	local ok, problem = withRetries(function()
		return target:UpdateAsync(`User_{player.UserId}`, function(old: any)
			local data = if type(old) == "table" then old else {}
			local stored = if type(data.games) == "table" then table.clone(data.games) else {}
			for id in games do
				local merged = deepCopy(saves[id])
				mergeStored(id, merged, data)
				stored[id] = merged
			end
			data.games = stored
			local devices = table.clone(calibrations)
			mergeCalibrations(devices, data.calibrations)
			data.calibrations = devices
			data.skin = skin
			data.version = 2
			return data, { player.UserId }
		end)
	end)
	busy -= 1
	if not ok then
		session.dirty = true
		warn(`Couldn't save progress for {player.UserId}: {problem}`)
	end
end

local function onPlayerAdded(player: Player)
	if sessions[player] then
		return
	end
	local session: Session = {
		saves = {},
		scratch = {},
		skin = SkinCatalog.default.id,
		calibrations = {},
		loaded = false,
		canSave = false,
		dirty = false,
	}
	for id, entry in games do
		session.saves[id] = entry.newSave()
		session.scratch[id] = {}
	end
	sessions[player] = session
	local target = store
	if target then
		local ok, data = withRetries(function()
			return target:GetAsync(`User_{player.UserId}`)
		end)
		if ok then
			session.canSave = true
			if type(data) == "table" then
				for id in games do
					mergeStored(id, session.saves[id], data)
				end
				mergeCalibrations(session.calibrations, data.calibrations)
				if SkinCatalog.get(data.skin) then
					session.skin = data.skin
				end
			end
		else
			warn(`Couldn't load progress for {player.UserId}: {data}`)
		end
	end
	session.loaded = true
end

-- The player's session, or nil if it hasn't loaded
function PlayerData.get(player: Player): Session?
	local session = sessions[player]
	return if session and session.loaded then session else nil
end

-- Waits for the session to load. Returns nil if the player leaves first.
function PlayerData.waitFor(player: Player): Session?
	while player.Parent == Players do
		local session = PlayerData.get(player)
		if session then
			return session
		end
		task.wait(0.1)
	end
	return nil
end

-- Saves at the end of the current step, so several changes made together share one save
function PlayerData.saveSoon(player: Player, session: Session)
	session.dirty = true
	task.defer(save, player, session)
end

-- Runs something that yields, and keeps the server from shutting down until it's done
function PlayerData.holdShutdown(action: () -> any): any
	busy += 1
	local ok, result = pcall(action)
	busy -= 1
	if not ok then
		error(result, 0)
	end
	return result
end

-- Returns whether the calibration was valid
function PlayerData.setCalibration(session: Session, device: any, values: any): boolean
	if type(device) ~= "string" or #device > 12 or not device:match("^%d+x%d+$") or not isCalibration(values) then
		return false
	end
	local devices: Calibrations = { [device] = table.move(values, 1, 9, 1, {}) }
	mergeCalibrations(devices, session.calibrations)
	session.calibrations = devices
	session.dirty = true
	return true
end

-- gameServers: each game's server module, by game id
function PlayerData.start(gameServers: { [string]: any })
	games = gameServers
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		local session = sessions[player]
		if session then
			save(player, session)
			sessions[player] = nil
		end
	end)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for player, session in table.clone(sessions) do
				save(player, session)
			end
		end
	end)

	game:BindToClose(function()
		for player, session in table.clone(sessions) do
			task.spawn(save, player, session)
		end
		while busy > 0 do
			task.wait()
		end
	end)
end

return PlayerData
