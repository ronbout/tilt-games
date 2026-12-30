--!strict
-- Top 10 lists shared by all servers. Any game can open one.
-- Scores are stored multiplied by `scale` and rounded, because ordered data stores only hold integers.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local SIZE = 10
local REFRESH_SECONDS = 30
local ATTEMPTS = 3

export type Row = { userId: number, name: string, score: number }
-- store: data store name; never change it, or the list starts again from nothing
export type Config = { store: string, lowestWins: boolean, scale: number }
export type Board = {
	getTop: () -> { Row }?, -- nil if it can't be read
	submit: (userId: number, score: number) -> boolean, -- keeps the better score; false if it failed
	rankOf: (userId: number) -> number?, -- position in the top 10
}

local Leaderboards = {}

local names: { [number]: string } = {}

local function nameOf(userId: number): string
	local known = names[userId]
	if known then
		return known
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok then
		names[userId] = name
		return name
	end
	return "Player"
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

function Leaderboards.open(config: Config): Board
	local rows: { Row } = {}
	local loaded = false
	local refreshedAt = -math.huge

	local store: OrderedDataStore? = nil
	local storeOk, storeError = pcall(function()
		store = DataStoreService:GetOrderedDataStore(config.store .. if RunService:IsStudio() then "_Studio" else "")
	end)
	if not storeOk then
		warn(`Leaderboard {config.store} is unavailable: {storeError}`)
	end

	local function isBetter(a: number, b: number): boolean
		return if config.lowestWins then a < b else a > b
	end

	local function refresh()
		local target = store
		if not target then
			return
		end
		refreshedAt = os.clock()
		local ok, page = withRetries(function()
			return target:GetSortedAsync(config.lowestWins, SIZE):GetCurrentPage()
		end)
		if not ok then
			warn(`Couldn't read leaderboard {config.store}: {page}`)
			return
		end
		local fresh: { Row } = {}
		for _, entry in page do
			local userId = tonumber(string.match(entry.key, "^User_(%-?%d+)$"))
			if userId then
				table.insert(fresh, { userId = userId, name = nameOf(userId), score = entry.value / config.scale })
			end
		end
		rows = fresh
		loaded = true
	end

	-- A read straight after a write can still return the old list, so put the new score in ourselves
	local function include(userId: number, score: number)
		for index, row in rows do
			if row.userId == userId then
				if not isBetter(score, row.score) then
					return
				end
				table.remove(rows, index)
				break
			end
		end
		table.insert(rows, { userId = userId, name = nameOf(userId), score = score })
		table.sort(rows, function(a, b)
			return isBetter(a.score, b.score)
		end)
		while #rows > SIZE do
			table.remove(rows)
		end
	end

	return {
		getTop = function(): { Row }?
			if os.clock() - refreshedAt > REFRESH_SECONDS then
				refresh()
			end
			return if loaded then rows else nil
		end,

		submit = function(userId: number, score: number): boolean
			local target = store
			if not target then
				return false
			end
			local value = math.max(1, math.round(score * config.scale))
			local ok, problem = withRetries(function()
				return target:UpdateAsync(`User_{userId}`, function(old: any)
					if type(old) == "number" and not isBetter(value, old) then
						return nil -- keep the better score
					end
					return value
				end)
			end)
			if not ok then
				warn(`Couldn't record a score for {userId}: {problem}`)
				return false
			end
			refresh()
			if loaded then
				include(userId, value / config.scale)
			end
			return true
		end,

		rankOf = function(userId: number): number?
			for index, row in rows do
				if row.userId == userId then
					return index
				end
			end
			return nil
		end,
	}
end

return Leaderboards
