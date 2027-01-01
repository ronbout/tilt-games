--!strict
-- Every number you might want to change in the rolling test. Distances are in studs: the ball is 3 across.

local RollSettings = {}

-- How the ball drives. It's a real rolling ball, like the maze's: these only push it, as tipping the ground would.
RollSettings.drive = {
	fullTilt = 16, -- degrees of tilt for full effect. Less than the maze's 25, so the screen stays in sight
	forward = 26, -- studs/s^2, for tipping the phone away. Tipping it back brakes as hard
	sideways = 42, -- and for tipping it left or right
	drag = 0.9, -- how quickly it slows down by itself
	smoothing = 14, -- how quickly it follows the phone. Lower is smoother but lags
}

-- The views, in the order the button goes through them.
--   back, up: where the camera is from the ball. ahead: how far in front of the ball it looks
--   showBall: false when looking out from the ball itself
RollSettings.views = {
	{ name = "Behind", back = 17, up = 10, ahead = 12, fov = 68, showBall = true },
	{ name = "Ball's eye", back = 0, up = 1.6, ahead = 14, fov = 75, showBall = false },
}
RollSettings.turnSpeed = 3.5 -- how quickly the view swings round a bend. Lower is calmer but shows less of what's coming
RollSettings.seeAhead = 12 -- how far up the track the view starts to turn for a bend

-- Racing a computer's ball. It gets the same pushes as the player, and the bumps are real.
RollSettings.race = {
	wider = 6, -- how much wider the whole track is than when rolling alone
	viewBack = 7, -- how much further back and up the view is, to fit both balls
	viewUp = 3,
	-- It runs at the player's pace, to stay beside them, until the last stretch. Then it goes for the line.
	sprint = 42, -- studs/s it goes for the line at. Careful driving is about 24, and flat out on a slope is about 50
	sprintFrom = 190, -- studs before the end of the track
	keepClose = 0.6, -- how much it waits for the player when ahead, and hurries when behind. 0 never does
	slowest = 17,
	fastest = 42,
	cornering = 24, -- how hard it takes bends, studs/s^2
	shoveEvery = 2.6, -- seconds between shoves, when it's beside the player. In between it pulls away
	shoveFor = 1.1, -- how many of those seconds it spends coming in. 0 never shoves
}

-- The track, from the start. Bends have to be flat and follow a flat straight, so that the ball never meets a bump.
--   ahead: how long a straight is. down: how many degrees it slopes
--   turn: degrees of bend, where left is negative. radius: how wide the bend is
--   rails: "both", "outside" (bends only) or nil for open edges
--   posts: things to dodge, each { how far along from 0 to 1, how far across from -1 to 1 }
--   safe: a fallen ball comes back to the start of the last one of these
RollSettings.track = {
	{ ahead = 18, width = 14, rails = "both", safe = true },
	{ ahead = 85, down = 5, width = 14, rails = "both" },
	{ ahead = 12, width = 14, rails = "both" },
	{ turn = 60, radius = 46, width = 14, rails = "both" },
	{ ahead = 12, width = 14, rails = "both", safe = true },
	{ ahead = 65, down = 4, width = 14 },
	{ ahead = 12, width = 14 },
	{ turn = -90, radius = 46, width = 14, rails = "outside" },
	{
		ahead = 90,
		width = 16,
		rails = "both",
		safe = true,
		posts = { { 0.25, -0.45 }, { 0.45, 0.4 }, { 0.65, -0.1 }, { 0.85, 0.55 }, { 0.85, -0.55 } },
	},
	{ turn = 50, radius = 40, width = 13, safe = true },
	{ turn = -50, radius = 40, width = 13 },
	{ ahead = 10, width = 13, safe = true },
	{ ahead = 45, width = 7 },
	{ ahead = 10, width = 14, rails = "both", safe = true },
	{ ahead = 95, down = 9, width = 14, rails = "both" },
	{ ahead = 60, width = 14, rails = "both" },
} :: { any }
RollSettings.finishBefore = 40 -- how far from the very end the finish line is

return RollSettings
