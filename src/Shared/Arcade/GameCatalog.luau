--!strict
-- Finds every game in ReplicatedStorage.Shared.Games. Nothing shared ever names a game.
-- Each game folder has an Info module: { name, order, maxStars, starsOf(save) }.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folders = script.Parent.Parent:WaitForChild("Games")
local assets = ReplicatedStorage:WaitForChild("Assets")

export type Game = {
	id: string, -- the folder's name; also the key its progress is saved under, so never rename it
	name: string,
	order: number,
	maxStars: number,
	starsOf: (save: any) -> number,
	folder: Instance, -- its scripts
	assets: Instance?, -- its models, in the folder of the same name in ReplicatedStorage.Assets
}

local GameCatalog = {}

GameCatalog.games = {} :: { Game }
GameCatalog.maxStars = 0

for _, folder in folders:GetChildren() do
	local info = require(folder:WaitForChild("Info")) :: any
	table.insert(GameCatalog.games, {
		id = folder.Name,
		name = info.name,
		order = info.order,
		maxStars = info.maxStars,
		starsOf = info.starsOf,
		folder = folder,
		assets = assets:FindFirstChild(folder.Name),
	})
	GameCatalog.maxStars += info.maxStars
end
table.sort(GameCatalog.games, function(a, b)
	return a.order < b.order
end)

-- saves: each game's saved progress, by game id
function GameCatalog.totalStars(saves: { [string]: any }): number
	local total = 0
	for _, entry in GameCatalog.games do
		total += entry.starsOf(saves[entry.id] or {})
	end
	return total
end

return GameCatalog
