--!strict
-- The categories, their looks, and the unlock and star rules. Used by both server and client.
-- Each maze is a folder in ReplicatedStorage.Assets.Maze.Mazes named <category id><number>.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local mazes = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Maze"):WaitForChild("Mazes")

export type Best = { [string]: number } -- best time in seconds, by level id

local MazeCatalog = {}

MazeCatalog.LEVELS_PER_CATEGORY = 3

MazeCatalog.categories = {
	{
		id = "SteadyHands",
		name = "Steady Hands",
		tagline = "Nice and easy. Just breathe.",
		accent = Color3.fromRGB(76, 175, 80),
		floor = { Color3.fromRGB(126, 176, 92), Enum.Material.Grass },
		walls = { Color3.fromRGB(46, 96, 48), Enum.Material.LeafyGrass },
		frame = { Color3.fromRGB(110, 74, 46), Enum.Material.Wood },
		backdrop = Color3.fromRGB(58, 84, 60),
		hole = Color3.new(0, 0, 0),
		rim = Color3.fromRGB(235, 220, 170),
	},
	{
		id = "SweatyPalms",
		name = "Sweaty Palms",
		tagline = "Tighter gaps. Wipe your hands.",
		accent = Color3.fromRGB(245, 158, 40),
		floor = { Color3.fromRGB(222, 190, 134), Enum.Material.Sand },
		walls = { Color3.fromRGB(164, 84, 52), Enum.Material.Brick },
		frame = { Color3.fromRGB(120, 62, 42), Enum.Material.Brick },
		backdrop = Color3.fromRGB(96, 66, 48),
		hole = Color3.new(0, 0, 0),
		rim = Color3.fromRGB(190, 40, 30),
	},
	{
		id = "TotalMeltdown",
		name = "Total Meltdown",
		tagline = "Don't look down. It's lava.",
		accent = Color3.fromRGB(229, 57, 53),
		floor = { Color3.fromRGB(92, 88, 96), Enum.Material.Slate },
		walls = { Color3.fromRGB(38, 34, 40), Enum.Material.Basalt },
		frame = { Color3.fromRGB(30, 26, 32), Enum.Material.Basalt },
		backdrop = Color3.fromRGB(44, 20, 18),
		hole = Color3.fromRGB(70, 0, 0), -- dark, so the orange ball never blends in
		rim = Color3.fromRGB(255, 50, 0),
	},
}

export type Category = typeof(MazeCatalog.categories[1])
export type Level = { id: string, number: number, order: number, category: Category }

local levels: { Level } = {}
local byId: { [string]: Level } = {}
for _, category in MazeCatalog.categories do
	for number = 1, MazeCatalog.LEVELS_PER_CATEGORY do
		local level: Level = { id = category.id .. number, number = number, order = #levels + 1, category = category }
		table.insert(levels, level)
		byId[level.id] = level
	end
end

function MazeCatalog.getLevel(id: string): Level?
	return byId[id]
end

function MazeCatalog.getNext(id: string): Level?
	local level = byId[id]
	return level and levels[level.order + 1]
end

-- A maze opens when every maze before it has been finished
function MazeCatalog.isUnlocked(best: Best, id: string): boolean
	local level = byId[id]
	if not level then
		return false
	end
	for order = 1, level.order - 1 do
		if not best[levels[order].id] then
			return false
		end
	end
	return true
end

-- Star times are attributes on each maze folder, so they can be tuned in Studio
function MazeCatalog.getStars(id: string, seconds: number?): number
	if not seconds then
		return 0
	end
	local maze = mazes:WaitForChild(id)
	if seconds <= maze:GetAttribute("ThreeStarTime") then
		return 3
	elseif seconds <= maze:GetAttribute("TwoStarTime") then
		return 2
	end
	return 1
end

function MazeCatalog.totalStars(best: Best): number
	local total = 0
	for _, level in levels do
		total += MazeCatalog.getStars(level.id, best[level.id])
	end
	return total
end

MazeCatalog.maxStars = #levels * 3

return MazeCatalog
