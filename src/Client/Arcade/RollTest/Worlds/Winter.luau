--!strict
-- A snowy forest trail. It runs between log rails, and crosses a frozen ravine on wooden bridges.

local rgb = Color3.fromRGB
local Material = Enum.Material

local Winter = {
	name = "Winter",
	layout = 1, -- add 1 whenever the track below changes, so that ghosts of the old one aren't raced
	seed = 4,
	sea = false,

	-- The track, from the start. Bends have to be flat and follow a flat straight, so that the ball never meets a bump.
	--   ahead: how long a straight is. down: how many degrees it slopes
	--   turn: degrees of bend, where left is negative. radius: how wide the bend is
	--   rails: "both", "outside" (bends only) or nil for open edges
	--   things: to dodge, each { how far along from 0 to 1, how far across from -1 to 1, what it is }
	--   safe: a fallen ball comes back to the start of the last one of these
	sections = {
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
			things = {
				{ 0.25, -0.45, "Stump" },
				{ 0.45, 0.4, "Boulder" },
				{ 0.65, -0.1, "Snowman" },
				{ 0.87, 0.6, "Stump" },
				{ 0.87, -0.6, "Boulder" },
			},
		},
		{ turn = 50, radius = 40, width = 13, safe = true },
		{ turn = -50, radius = 40, width = 13 },
		{ ahead = 10, width = 13, safe = true },
		{ ahead = 45, width = 7 },
		{ ahead = 10, width = 14, rails = "both", safe = true },
		{ ahead = 95, down = 9, width = 14, rails = "both" },
		{ ahead = 60, width = 14, rails = "both" },
	} :: { any },

	look = {
		floor = { rgb(226, 236, 248), Material.Snow },
		line = { rgb(190, 210, 232), Material.Snow },
		openFloor = { rgb(146, 104, 68), Material.WoodPlanks },
		openLine = { rgb(112, 78, 50), Material.Wood },
		edge = { rgb(240, 246, 255), Material.Snow },
		rail = { rgb(112, 76, 48), Material.Wood },
		railTop = { rgb(244, 248, 255), Material.Snow },
		logs = true,
		lineGap = 12,
		lineWide = 1.2,
		pole = { rgb(112, 76, 48), Material.Wood },
		banner = { rgb(196, 40, 48), Material.Fabric },
	},

	-- What it sounds like, from RollSounds. ground: for landing on
	-- air: always there, each { what, how loud from 0 to 1 }. rush: how loud the wind of going fast gets, from 0 to 1
	sounds = {
		floor = "snow",
		openFloor = "planks",
		openJoint = "wood",
		rail = "wood",
		ground = "soft",
		air = { { "trees", 0.6 }, { "wind", 0.5 } },
		rush = 0.6,
	},

	light = {
		ClockTime = 15.6,
		GeographicLatitude = 30,
		Brightness = 2.6,
		Ambient = rgb(92, 104, 130),
		OutdoorAmbient = rgb(112, 126, 156),
		ExposureCompensation = -0.1,
	},
	air = { Density = 0.34, Offset = 0.15, Color = rgb(206, 220, 240), Decay = rgb(150, 170, 205), Glare = 0.2, Haze = 1.6 },
	clouds = { Cover = 0.62, Density = 0.5, Color = rgb(236, 240, 250) },
	colors = { [Material.Snow] = rgb(232, 240, 250), [Material.Ice] = rgb(150, 196, 222), [Material.Rock] = rgb(112, 116, 126) },
	plain = { rgb(226, 236, 248), Material.Snow },
	weather = {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Rate = 90,
		Lifetime = NumberRange.new(5, 7),
		Speed = NumberRange.new(4, 7),
		SpreadAngle = Vector2.new(25, 25),
		Size = NumberSequence.new(0.22),
		Transparency = NumberSequence.new(0.15),
		Color = ColorSequence.new(rgb(255, 255, 255)),
		LightEmission = 0.1,
	},
}

local function smooth(from: number, to: number, value: number): number
	local part = math.clamp((value - from) / (to - from), 0, 1)
	return part * part * (3 - 2 * part)
end

-- lowest: the lowest the track gets
function Winter.low(lowest: number): number
	return math.floor((lowest - 20) / 4) * 4
end

-- How high the ground is and what it's made of. beyond: studs past the track's edge. level: how high the track is there
-- gap: 1 where the track crosses the ravine
function Winter.ground(beyond: number, _side: number, level: number, gap: number, low: number, x: number, z: number): (number, Enum.Material)
	local rough = math.noise(x / 46, z / 46, 3.3) + math.noise(x / 17, z / 17, 8.1) * 0.35
	local hills = smooth(3, 75, beyond) * (16 + 20 * rough) + smooth(1, 10, beyond) * (1.4 + rough * 1.6)
	local land = level - 4.5 + smooth(-1, 5, beyond) * 2.8 + hills -- lower under the track, so it never shows through
	-- The ravine: a frozen stream at the bottom, and steep sides further out
	local bed = low + 2 + math.max(0, math.noise(x / 21, z / 21, 1.7)) * 5
	local ravine = bed + (land - bed) * smooth(14, 52, beyond)
	local height = land + (ravine - land) * gap
	if gap > 0.5 and height < low + 3.4 then
		return height, Material.Ice
	elseif gap > 0.3 and beyond > 16 and beyond < 40 and rough > -0.1 then
		return height, Material.Rock
	end
	return height, Material.Snow
end

function Winter.fill(build: any)
	local random = build.random
	local function onLand(height: number): boolean
		return height > build.low + 9
	end
	build.legs({ rgb(104, 72, 46), Material.Wood })
	build.scatter({ "Spruce", "Spruce", "Fir" }, 190, 17, 105, 0.8, 1.6, onLand)
	build.scatter({ "Boulder", "Boulder", "Stump" }, 40, 14, 60, 0.7, 2, onLand)

	-- Cabins with a snowman outside
	for _, cabin in { { 0.2, 42, 250 }, { 0.55, -44, 75 }, { 0.93, 36, 235 } } do
		local base = build.beside(cabin[1], cabin[2])
		build.clear(base, 20)
		build.caller(build.put("Cabin", base, cabin[3], 1, 1.5), "raven", 170, 5, 13)
		local yard = build.beside(cabin[1] - 0.02, cabin[2] * 0.55)
		build.clear(yard, 6)
		build.put("Snowman", yard, random:NextNumber(0, 360), 1)
	end

	-- Animals by the trail. They look at it, and run for the trees when a ball comes
	local function animal(name: string, part: number, across: number, how: any, scale: number?)
		local base, frame = build.beside(part, across)
		build.clear(base, 7)
		local outward = (frame.RightVector * math.sign(across) + frame.LookVector * 0.5) * Vector3.new(1, 0, 1)
		local model = build.put(name, base, 0, scale, 0.2)
		model.CFrame = CFrame.lookAlong(model.Position, -outward.Unit)
		build.runner(model, outward.Unit, how)
	end
	local deer = { near = 52, speed = 26, hop = 2.6, stride = 11, far = 75, steps = "soft" }
	local rabbit = { near = 34, speed = 15, hop = 1.5, stride = 4, far = 45, steps = "soft" }
	local fox = { near = 42, speed = 20, hop = 0.5, stride = 5, far = 60, steps = "soft" }
	animal("Deer", 0.1, 14, deer)
	animal("Deer", 0.115, 19, deer, 0.75)
	animal("Rabbit", 0.06, -12, rabbit)
	animal("Rabbit", 0.19, -13, rabbit)
	animal("Fox", 0.24, 14, fox)
	animal("Rabbit", 0.52, 13, rabbit)
	animal("Deer", 0.57, 15, deer)
	animal("Fox", 0.6, -14, fox)
	animal("Deer", 0.85, -15, deer)
	animal("Deer", 0.865, -20, deer, 0.75)
	animal("Rabbit", 0.9, 13, rabbit)
	animal("Fox", 0.95, -14, fox)
end

return Winter
