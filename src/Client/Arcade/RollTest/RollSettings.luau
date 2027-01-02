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
--   button: what the button says when a tap goes to this view
RollSettings.views = {
	{ name = "Behind", button = "Ride behind", back = 17, up = 10, ahead = 12, fov = 68, showBall = true },
	{ name = "Inside", button = "Ride inside", back = 0, up = 1.6, ahead = 14, fov = 75, showBall = false },
}
-- After the finish the camera comes in closer and looks up a little, to fit the fireworks in
RollSettings.finishView = { back = 13, up = 7, ahead = 14, seconds = 1.2 }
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

-- The ghost of an earlier run. It can't be touched, so all of this is about seeing it without being distracted by it.
RollSettings.ghost = {
	body = Color3.fromRGB(60, 190, 255),
	stripe = Color3.fromRGB(20, 70, 160),
	faint = 0.5, -- how see-through it is, from 0 to 1
	closest = 0.7, -- and when it's right beside the player's ball
	around = 1.25, -- how much bigger it is when it's in the same place as the player's ball, so that it shows round it
	fadeFrom = 11, -- studs from the player's ball at which it starts to fade, and at which it's as faint as it gets
	fadeTo = 4,
	fallSeconds = 1.1, -- how long before it's put back a fall counts as one: it doesn't fade, and the gap says so
	gapEvery = 0.2, -- seconds between changes of the gap display, so it can be read
}

RollSettings.finishBefore = 40 -- how far from the very end the finish line is

-- Things on the track to dodge. Each has a simple solid shape inside it, so bumps are fair, and a model from
-- ReplicatedStorage.Assets.Roll around it.
--   across: how wide the solid part is, for round things. box: its width and its length along the track, for the rest
--   turn: degrees to turn the model so that it looks right from behind
--   sound: what hitting it sounds like, from RollSounds
RollSettings.obstacles = {
	Snowman = { across = 3.4, scale = 0.85, sound = "soft" },
	Stump = { across = 3.2, sound = "wood" },
	Boulder = { across = 4, sound = "stone" },
	Bench = { box = Vector2.new(2.4, 6.6), turn = 90, sound = "wood" },
	TrashCan = { across = 2.4, sound = "metal" },
	Hydrant = { across = 1.8, sound = "metal" },
	IceCreamCart = { box = Vector2.new(3.4, 4.6), sound = "metal" },
	Bicycle = { box = Vector2.new(1.4, 6.4), sound = "metal" },
	SurfRack = { box = Vector2.new(2.6, 5.4), turn = 90, scale = 0.75, sound = "wood" },
	Umbrella = { across = 0.9, sound = "wood" },
	Cactus = { across = 2.4, scale = 0.6, sound = "soft" },
	MineCart = { box = Vector2.new(3.4, 4.8), sound = "metal" },
	Crystals = { across = 4, scale = 0.62, sound = "stone" },
	LavaSpire = { across = 3.8, scale = 0.3, sound = "stone" },
}

-- Each is a file in Worlds
RollSettings.tracks = { "Winter", "Beach" }

return RollSettings
