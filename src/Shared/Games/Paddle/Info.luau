--!strict
-- What the arcade needs to know about this game

local PaddleRules = require(script.Parent:WaitForChild("PaddleRules")) :: any
local PaddleSettings = require(script.Parent:WaitForChild("PaddleSettings")) :: any

return {
	name = "Paddle Up",
	tagline = "Bounce the ball. Hit the circle.",
	hint = "Lift as the ball lands. Tilt to aim.",
	accent = Color3.fromRGB(206, 38, 56),
	order = 2,
	maxStars = #PaddleSettings.worlds * PaddleRules.STARS_PER_WORLD,
	starsOf = function(save: any): number
		local total = 0
		for _, world in PaddleSettings.worlds do
			total += PaddleRules.getStars(world, (save.bullseye or {})[world.id])
		end
		return total
	end,
}
