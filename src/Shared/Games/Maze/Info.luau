--!strict
-- What the arcade needs to know about this game

local MazeCatalog = require(script.Parent:WaitForChild("MazeCatalog")) :: any

return {
	name = "Maze",
	order = 1,
	maxStars = MazeCatalog.maxStars,
	starsOf = function(save: any): number
		return MazeCatalog.totalStars(save.best or {})
	end,
}
