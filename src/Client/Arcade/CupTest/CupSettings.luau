--!strict
-- Every number you might want to change in Ball in a Cup. Nothing here needs other code to change with it.
-- Distances are in studs: the ball is 3 across.

local CupSettings = {}

-- The levels.
--   sideways, depth: how much of the phone's tilt moves the cup, left and right, and away and back.
--     1 is all of it, 0.5 is half, and 0 turns that direction off. Whatever these are, the cup is always seen to
--     lean exactly as far as the phone, so that it feels like the player's own hand.
--   pace: speeds up everything about the ball. Gravity grows with pace squared.
--   feel: anything in `physics` below that is different on this level
CupSettings.levels = {
	{
		name = "Easy",
		sideways = 0.4,
		depth = 0,
		pace = 1.15,
		feel = { cupRadius = 3.6, luck = 0.7, stray = 0.35 },
	},
	{
		name = "Medium",
		sideways = 0.7,
		depth = 0.35,
		pace = 1.5,
		feel = { cupRadius = 3.2, luck = 0.6, stray = 0.3 },
	},
	{
		name = "Hard",
		sideways = 1,
		depth = 1,
		pace = 1.9,
		feel = { cupRadius = 2.9, luck = 0.3, stray = 0.5 },
	},
}

-- How everything behaves, unless a level's `feel` says otherwise
CupSettings.physics = {
	gravity = 60, -- studs/s^2, before a level's pace
	stringLength = 20, -- from the bottom of the cup to the middle of the ball. It also limits how high the ball can go
	swingDrag = 1.6, -- how quickly a swinging ball calms down
	calmOnTug = 0.5, -- how much of its speed a dropped ball keeps when the string catches it

	-- The flick. Lifts are in m/s; comfortable ones on a real phone are 0.36 to 0.58.
	slowestLift = 0.15, -- less than this is just an unsteady hand
	enoughLift = 0.28, -- from here on the ball always gets above the cup
	fullLift = 0.75, -- lifting harder than this gains nothing, so nobody needs to
	lowToss = 5, -- how far above the cup the ball goes, for a lift that's just enough
	highToss = 14, -- and for a full one
	flickSeconds = 0.2, -- a flick can still get stronger for this long, since a lift takes a moment to reach full speed
	earlyFlick = 0.12, -- a lift this many seconds before the string pulls tight still counts
	stray = 0.3, -- how much a swinging ball strays sideways when it's flicked. 0 always goes straight up, 1 is real

	-- The hand, at full tilt (25 degrees) on a level that follows all of it
	glide = 8, -- how far it slides toward the low side
	leanDegrees = 25, -- how far the cup leans. 25 is the same as the phone
	viewFollow = 1, -- how much the view goes with the hand. 1 keeps the hand still on the screen, as it is on the phone
	followSpeed = 14, -- how quickly it follows the phone. Lower is smoother but lags

	-- The catch
	cupRadius = 3.2, -- the size of the opening
	luck = 0.5, -- a ball this far outside the opening still drops in
	lateCatch = 0.12, -- seconds after the ball has passed that the cup can still get under it
	rimBounce = 14, -- how fast it bounces off the rim
	restSeconds = 1.2, -- how long a caught ball stays before it tips out for another go
}

return CupSettings
