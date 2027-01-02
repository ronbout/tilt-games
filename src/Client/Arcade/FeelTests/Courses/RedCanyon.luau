--!strict
-- Course 2 of 5: a mine road through a desert canyon, under stone arches and over two bridges.
-- What the sections mean is in Worlds/Winter and RaceExtras.

local Scenery = require(script.Parent:WaitForChild("Scenery")) :: any

local rgb = Color3.fromRGB
local Material = Enum.Material

local Canyon = {
	name = "Red Canyon",
	difficulty = 2,
	rivalPace = 0.94,
	layout = 1,
	seed = 33,
	sea = false,
	long = true, -- takes small things away while they're far off
	raise = 420,

	sections = {
		{ ahead = 24, width = 18, rails = "both", safe = true },
		{ ahead = 140, down = 6, width = 18, rails = "both", boosts = { { 0.45, 0.5 } } },
		{ ahead = 14, width = 18, rails = "both" },
		{ turn = -60, radius = 64, width = 18, rails = "both" },
		{
			ahead = 140,
			width = 18,
			rails = "both",
			safe = true,
			things = { { 0.2, -0.4, "Cactus" }, { 0.4, 0.45, "Cactus" }, { 0.6, 0, "MineCart" }, { 0.82, -0.6, "Cactus" }, { 0.82, 0.6, "Cactus" } },
		},
		{ turn = 90, radius = 60, width = 18, rails = "both", safe = true },
		{ ahead = 14, width = 18, rails = "both", safe = true },
		{ ahead = 100, down = 4, width = 16 },
		{ ahead = 14, width = 18, rails = "both", safe = true },
		-- The mine road
		{ ahead = 130, down = 20, width = 18, rails = "both", safe = true, boosts = { { 0.3, 0 } } },
		{ turn = -100, radius = 125, bank = 26, width = 18, rails = "both" },
		{ ahead = 90, down = 21, width = 18, rails = "both", safe = true },
		{ turn = 110, radius = 120, bank = 27, width = 18, rails = "both" },
		{ ahead = 60, down = 8, width = 18, rails = "both" },
		{ ahead = 180, width = 18, rails = "both", safe = true, things = { { 0.72, 0.45, "MineCart" }, { 0.94, -0.45, "MineCart" } } },
		{ turn = -70, radius = 60, width = 18, rails = "both" },
		{ ahead = 14, width = 18, rails = "both", safe = true },
		{ ahead = 70, width = 11 },
		{ ahead = 14, width = 18, rails = "both", safe = true },
		{
			ahead = 180,
			down = 5,
			width = 18,
			rails = "both",
			boosts = { { 0.2, -0.6 } },
			things = { { 0.38, 0.5, "Cactus" } },
			movers = { { 0.58, "MineCart", 0.75, 5.5 }, { 0.84, "MineCart", 0.75, 4.5 } },
		},
		{ ahead = 16, width = 18, rails = "both" },
		{ turn = 60, radius = 56, width = 18, rails = "outside", safe = true },
		{ turn = -60, radius = 56, width = 18, rails = "outside" },
		{ ahead = 16, width = 18, rails = "both", safe = true },
		{ ahead = 120, width = 18, rails = "both", spinners = { { 0.55, 5 } } },
		{ turn = -50, radius = 60, width = 18, rails = "both", safe = true },
		{ ahead = 16, width = 18, rails = "both" },
		-- Down to the finish
		{ ahead = 150, down = 21, width = 18, rails = "both", safe = true, boosts = { { 0.3, 0 } } },
		{ turn = 80, radius = 120, bank = 27, width = 18, rails = "both" },
		{ ahead = 70, down = 8, width = 18, rails = "both" },
		{ ahead = 110, width = 18, rails = "both", safe = true },
		{ ahead = 60, width = 14, safe = true },
		{ ahead = 130, width = 18, rails = "both", safe = true, boosts = { { 0.12, -0.5 }, { 0.12, 0.5 } } },
	} :: { any },

	look = {
		floor = { rgb(244, 176, 110), Material.SmoothPlastic },
		line = { rgb(255, 224, 170) },
		openFloor = { rgb(168, 112, 66), Material.WoodPlanks },
		openLine = { rgb(120, 78, 44), Material.Wood },
		edge = { rgb(255, 232, 190), Material.Wood },
		rail = { rgb(150, 70, 44), Material.SmoothPlastic },
		railTop = { rgb(255, 206, 90), Material.SmoothPlastic },
		logs = false,
		lineGap = 15,
		lineWide = 1.4,
		pole = { rgb(120, 78, 44), Material.Wood },
		banner = { rgb(200, 60, 40), Material.Fabric },
	},

	sounds = { floor = "sidewalk", openFloor = "planks", openJoint = "wood", rail = "stone", ground = "soft", air = { { "wind", 0.5 } }, rush = 0.7 },

	light = {
		ClockTime = 16.4,
		GeographicLatitude = 25,
		Brightness = 3,
		Ambient = rgb(130, 104, 96),
		OutdoorAmbient = rgb(150, 124, 116),
		ExposureCompensation = 0,
	},
	air = { Density = 0.28, Offset = 0.2, Color = rgb(255, 214, 170), Decay = rgb(240, 150, 100), Glare = 0.3, Haze = 1.4 },
	clouds = { Cover = 0.4, Density = 0.3, Color = rgb(255, 240, 225) },
	colors = {
		[Material.Sand] = rgb(240, 172, 104),
		[Material.Sandstone] = rgb(206, 96, 58),
		[Material.Rock] = rgb(232, 132, 78),
	},
	plain = { rgb(236, 164, 98), Material.Sand },
}

local function smooth(from: number, to: number, value: number): number
	local part = math.clamp((value - from) / (to - from), 0, 1)
	return part * part * (3 - 2 * part)
end

function Canyon.low(lowest: number): number
	return math.floor((lowest - 26) / 4) * 4
end

-- Walls stand on both sides in steps, and the ground drops away under the bridges
function Canyon.ground(beyond: number, _side: number, level: number, gap: number, low: number, x: number, z: number): (number, Enum.Material)
	local rough = math.noise(x / 52, z / 52, 2.4)
	local fine = math.noise(x / 15, z / 15, 7.7)
	local floor = level - 4.5 + smooth(-1, 5, beyond) * 2.8 + smooth(3, 14, beyond) * fine * 1.6
	local far = beyond + rough * 22
	local walls = smooth(34, 42, far) * 17 + smooth(58, 66, far) * 19 + smooth(84, 94, far) * 16
	local land = floor + walls
	local bed = level - 44 + fine * 4
	local height = land + (bed - land) * gap * (1 - smooth(20, 56, beyond))
	height = math.max(height, low)
	local band = height % 14
	local material = if walls < 2 and gap < 0.4 then Material.Sand elseif band < 7 then Material.Sandstone else Material.Rock
	return height, material
end

function Canyon.fill(build: any)
	local random = build.random
	build.legs({ rgb(120, 78, 44), Material.Wood })
	for _, at in Scenery.speedStarts(build, Canyon.sections) do
		Scenery.gate(build, at, rgb(200, 60, 40), rgb(255, 206, 90), rgb(255, 120, 40))
	end

	-- Stone arches the track runs under
	for _, at in { 0.1, 0.33, 0.47, 0.72, 0.9 } do
		local base, width = Scenery.level(build, at)
		local arch = build.put("RockArch", base.Position, 0, 1)
		arch.Size = Vector3.new(width * 3.1, 46, 24)
		arch.CFrame = base * CFrame.new(0, arch.Size.Y / 2 - 6, 0)
	end
	local function nearby(_: number): boolean
		return true
	end
	build.scatter({ "Cactus" }, 260, 16, 48, 0.8, 1.7, nearby)
	build.scatter({ "Cactus" }, 80, 60, 120, 1.2, 2.2, nearby)
	for index = 1, 12 do
		local side = if index % 2 == 0 then 1 else -1
		local base = build.beside((index - 0.5) / 12, side * random:NextNumber(85, 115))
		local _, away = build.survey(base.X, base.Z)
		if away > 70 then
			build.put("Mesa", base, random:NextNumber(0, 360), random:NextNumber(0.9, 1.5), 4)
		end
	end
	for _, place in { { 0.05, 34, 250 }, { 0.42, -36, 70 }, { 0.68, 36, 240 }, { 0.96, -36, 80 } } do
		local base = build.beside(place[1], place[2])
		build.clear(base, 24)
		build.put("DinoBones", base, place[3], 1, 0.6)
	end
	for _, at in { 0.2, 0.56, 0.8 } do
		local base = build.beside(at, 20)
		build.clear(base, 7)
		build.put("MineCart", base, random:NextNumber(0, 360), 1.5, 0.3)
	end
	for index = 1, 6 do
		local _, frame = build.beside(index / 6.5, 0)
		local middle = frame * Vector3.new(random:NextNumber(-30, 30), random:NextNumber(34, 50), 0)
		build.circler(build.put("Gull", middle, 0, 1.4), middle, random:NextNumber(20, 34), 12, random:NextNumber(0, 6))
	end
end

return Canyon
