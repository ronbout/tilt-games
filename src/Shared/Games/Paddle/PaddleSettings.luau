--!strict
-- Every number you might want to change in the paddle game. Nothing here needs other code to change with it.
-- Distances are in studs: the ball is 3 across and the paddle is 28 across.

local PaddleSettings = {}

-- The three levels. Never change an id: progress and Top 10s are saved under it.
--   pace: speeds up everything about the ball, so bounces are the same height but quicker. Gravity grows with
--     pace squared. Earth and Mars match the real ones if the ball is a 40 mm table tennis ball.
--   circle, smallest: radius of the Bullseye circle at the start, and as small as it gets
--   freeBounces: bounces allowed outside the circle after it moves, to get the ball over there
--   grounds: looks from PaddleScene. More than one takes turns, round by round.
--   feel: anything in `physics` below that is different on this world
--   stars: Bullseye scores for 1, 2 and 3 stars. Raising these can take stars away from players.
PaddleSettings.worlds = {
	{
		id = "Moon",
		name = "Moonwalk",
		short = "Moon",
		level = "Beginner",
		about = "Slow, floaty bounces",
		accent = Color3.fromRGB(104, 126, 178),
		pace = 1.6, -- the real Moon is 1.42, but good high bounces took so long that it felt like slow motion
		circle = 8.5,
		smallest = 4,
		freeBounces = 3,
		grounds = { "moon" },
		-- As high as Mars, but floatier: about 1.5 seconds between hits
		feel = {
			power = 22,
			bounciness = 0.8,
			startHeight = 30,
			maxHeight = 60,
			maxLean = 3, -- gentle, so a beginner's ball stays on the paddle: a full tilt from the middle just reaches the edge
		},
		stars = { 300, 1200, 3000 },
	},
	{
		id = "Mars",
		name = "Mission to Mars",
		short = "Mars",
		level = "Normal",
		about = "A quicker beat. Start here!",
		accent = Color3.fromRGB(214, 88, 44),
		pace = 2.15,
		circle = 8,
		smallest = 4,
		freeBounces = 2,
		grounds = { "mars" },
		-- As lively as Earth, but hit less hard: with Earth's power, the lighter gravity left 1.4 seconds between
		-- hits, which is as slow as the Moon. This is about 1.1.
		feel = {
			power = 21,
			bounciness = 0.8,
			startHeight = 30,
			maxHeight = 60,
			maxLean = 5.5,
		},
		stars = { 250, 1000, 2500 },
	},
	{
		id = "Earth",
		name = "Down to Earth",
		short = "Earth",
		level = "Master",
		about = "Real gravity, real reflexes",
		accent = Color3.fromRGB(48, 146, 72),
		pace = 3.5,
		circle = 8,
		smallest = 4,
		freeBounces = 2,
		grounds = { "grass", "sidewalk", "brick" },
		-- A real ball on a real paddle: a small flick sends it 50 to 70 cm up. At this size, 75 studs is a meter.
		-- The user, a table tennis player, called this "perfect". Don't change it without asking.
		feel = {
			power = 25, -- matching the phone's own speed would be 21; a paddle's blade moves faster than the hand
			bounciness = 0.8,
			startHeight = 35,
			maxHeight = 75,
			maxLean = 5, -- higher bounces carry further sideways, so less lean is needed
		},
		stars = { 200, 800, 2000 },
	},
}

-- How the ball and paddle behave, unless a world's `feel` says otherwise
PaddleSettings.physics = {
	gravity = 60, -- studs/s^2, before a world's pace
	bounciness = 0.75, -- 1 would bounce forever without a lift
	power = 15.5, -- studs/s of paddle for each m/s of phone
	fullSpeed = 0.85, -- m/s; lifting harder than this gains nothing, so nobody needs to
	slowestLift = 0.12, -- m/s; less than this is just an unsteady hand
	forgiveness = 0.15, -- seconds early or late that a lift still counts in full
	hitSeconds = 0.12, -- how far either side of a bounce the phone should be moving up, to tell which way is up
	aimForgiveness = 0.1, -- seconds after a bounce that a tilt can still aim it, since people swing through the ball
	watchSeconds = 0.35, -- how far either side of a bounce to look when judging the timing
	perfectSeconds = 0.06, -- early or late by less than this is "Perfect!"
	maxLean = 8, -- the angle in degrees that steers the ball at full tilt. Higher sends the ball further sideways
	visibleLean = 22, -- how far the paddle is seen to tilt at full tilt. Only for looks: maxLean steers the ball
	followSpeed = 25, -- how quickly the paddle is seen to follow the phone. Lower is smoother but lags
	sideDrag = 0.5, -- slows sideways drifting
	startHeight = 20,
	maxHeight = 45,
	deadHeight = 2, -- when bounces get lower than this, the ball has run out of bounce
}

-- Bullseye: land the ball in the circle. It moves, and shrinks as you go.
PaddleSettings.bullseye = {
	hearts = 3,
	mostHearts = 5,
	heartEvery = 10, -- hits in a row that earn a heart

	hitsPerStage = 5, -- the game gets harder after this many hits
	shrink = 0.9, -- the circle's size at each stage, compared to the one before
	stay = { 3, 2, 2, 1 }, -- hits before the circle moves, at stage 1, 2, 3 and from 4 on
	firstMove = 5, -- how far the circle moves at stage 1
	moveGrowth = 1, -- how much further at each stage after that
	furthestMove = 11,

	points = 10, -- for any hit
	heightPoints = 10, -- extra for a ball that came down from fullHeight, less for lower ones
	fullHeight = 20,
	centerPoints = 5, -- extra for the middle of the circle
	centerSize = 0.35, -- how much of the circle counts as the middle
	hitsPerMultiplier = 5, -- hits in a row that raise the multiplier by 1
	mostMultiplier = 4,
	goldEvery = 5, -- every 5th circle is gold
	goldMultiplier = 3,
}

-- Keep It Up: one ball, as many bounces as you can. The score is how far the ball has climbed in total.
PaddleSettings.climb = {
	speedUpEvery = 10, -- bounces
	speedUp = 0.04, -- 0.04 is 4% faster each time
	fastest = 1.6, -- times the world's own pace
	studsPerMeter = 75, -- a 3 stud ball is 40 mm
	-- What the player has out-climbed, in meters
	landmarks = {
		{ 1, "a kitchen counter" },
		{ 2, "a door" },
		{ 3, "a basketball hoop" },
		{ 5.5, "a giraffe" },
		{ 9, "a two-story house" },
		{ 14, "a four-story building" },
		{ 20, "a bowling lane stood on end" },
		{ 30, "a blue whale on its tail" },
		{ 46, "the Statue of Liberty" },
		{ 57, "the Leaning Tower of Pisa" },
		{ 96, "Big Ben" },
		{ 139, "the Great Pyramid" },
		{ 330, "the Eiffel Tower" },
	},
}

return PaddleSettings
