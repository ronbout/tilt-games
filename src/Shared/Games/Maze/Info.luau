--!strict
-- What the arcade needs to know about this game

local MazeCatalog = require(script.Parent:WaitForChild("MazeCatalog")) :: any

return {
	name = "Maze",
	tagline = "Tilt to roll. Don't fall in.",
	hint = "Got the nerve? Hold your phone flat to start.",
	accent = Color3.fromRGB(48, 146, 72),
	order = 1,
	maxStars = MazeCatalog.maxStars,
	starsOf = function(save: any): number
		return MazeCatalog.totalStars(save.best or {})
	end,
}
