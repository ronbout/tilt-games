--!strict
-- Course 5 of 5, the hardest: a narrow road down a volcano, over rivers of lava. Few rails, and the steepest slopes.
-- What the sections mean is in Worlds/Winter and RaceExtras.

local Scenery = require(script.Parent:WaitForChild("Scenery")) :: any

local rgb = Color3.fromRGB
local Material = Enum.Material

local LAVA = rgb(255, 74, 10)
local RIVER_DEEP, LAKE_DEEP = 9, 28 -- studs below the track

local Volcano = {
	name = "Dragon Volcano",
	difficulty = 5,
	layout = 1,
	seed = 66,
	sea = false,
	long = true, -- takes small things away while they're far off
	raise = 800,

	sections = {
		{ ahead = 24, width = 14, rails = "both", safe = true },
		{ ahead = 120, down = 8, width = 14, rails = "both", boosts = { { 0.5, 0 } } },
		{ ahead = 16, width = 14, rails = "both" },
		{ turn = -80, radius = 46, width = 13, rails = "outside" },
		{ ahead = 130, width = 13, safe = true, things = { { 0.25, -0.4, "LavaSpire" }, { 0.5, 0.4, "LavaSpire" }, { 0.75, -0.2, "LavaSpire" } } },
		{ turn = 90, radius = 46, width = 13, rails = "outside", safe = true },
		{ ahead = 16, width = 14, rails = "both", safe = true },
		{ ahead = 140, width = 14, rails = "both", spinners = { { 0.3, 4 }, { 0.75, -3.6 } } },
		{ ahead = 14, width = 14, rails = "both", safe = true },
		{ ahead = 90, width = 7 },
		{ ahead = 14, width = 14, rails = "both", safe = true },
		-- Down the dragon's back
		{ ahead = 150, down = 25, width = 14, rails = "both", safe = true, boosts = { { 0.3, 0 } } },
		{ turn = 120, radius = 114, bank = 31, width = 14, rails = "both" },
		{ ahead = 90, down = 24, width = 15, safe = true },
		{ turn = -130, radius = 112, bank = 31, width = 14, rails = "outside", safe = true },
		{ ahead = 80, down = 25, width = 14, rails = "both", safe = true },
		{ turn = 90, radius = 112, bank = 31, width = 14, rails = "both", safe = true },
		{ ahead = 70, down = 8, width = 14, rails = "both" },
		{ ahead = 190, width = 14, rails = "both", safe = true, movers = { { 0.68, "LavaSpire", 0.8, 4.5 }, { 0.92, "LavaSpire", 0.8, 3.8 } } },
		{ turn = -60, radius = 44, width = 13 },
		{ turn = 60, radius = 44, width = 13 },
		{ ahead = 14, width = 14, rails = "both", safe = true },
		{ ahead = 110, width = 7 },
		{ ahead = 14, width = 14, rails = "both", safe = true },
		{
			ahead = 140,
			down = 5,
			width = 13,
			movers = { { 0.3, "LavaSpire", 0.7, 4.5 }, { 0.6, "LavaSpire", 0.7, 4 }, { 0.88, "LavaSpire", 0.7, 3.5 } },
		},
		{ ahead = 16, width = 14, rails = "both", safe = true },
		{ turn = -80, radius = 46, width = 13, rails = "outside" },
		{ ahead = 16, width = 14, rails = "both", safe = true },
		{ ahead = 150, width = 14, rails = "both", spinners = { { 0.25, 3.6 }, { 0.55, -3.6 }, { 0.85, 3.2 } } },
		{ turn = -50, radius = 46, width = 13, rails = "outside", safe = true },
		{ ahead = 14, width = 14, rails = "both", safe = true },
		{ ahead = 80, width = 7 },
		{ ahead = 14, width = 14, rails = "both", safe = true },
		-- The last drop
		{ ahead = 180, down = 26, width = 14, rails = "both", safe = true, boosts = { { 0.25, 0 } } },
		{ turn = 100, radius = 118, bank = 32, width = 14, rails = "both" },
		{ ahead = 80, down = 24, width = 15, safe = true },
		{ turn = -60, radius = 118, bank = 31, width = 14, rails = "both", safe = true },
		{ ahead = 60, down = 8, width = 14, rails = "both" },
		{ ahead = 150, width = 14, rails = "both", safe = true },
		{ ahead = 80, width = 8, safe = true },
		{ ahead = 120, width = 14, rails = "both", safe = true },
	} :: { any },

	look = {
		floor = { rgb(72, 62, 86), Material.SmoothPlastic },
		line = { rgb(255, 130, 40), Material.Neon },
		lineColors = { { rgb(255, 130, 40), Material.Neon }, { rgb(106, 92, 126), Material.SmoothPlastic } },
		openFloor = { rgb(88, 74, 100), Material.SmoothPlastic },
		openLine = { rgb(255, 130, 40), Material.Neon },
		edge = { rgb(255, 200, 60), Material.Neon },
		rail = { rgb(44, 38, 52), Material.SmoothPlastic },
		railTop = { rgb(255, 90, 40), Material.Neon },
		logs = false,
		lineGap = 12,
		lineWide = 1,
		pole = { rgb(44, 38, 52), Material.SmoothPlastic },
		banner = { rgb(200, 40, 30), Material.Fabric },
	},

	sounds = { floor = "sidewalk", openFloor = "sidewalk", rail = "stone", ground = "stone", air = { { "wind", 0.6 } }, rush = 0.8 },

	light = {
		ClockTime = 17.4,
		GeographicLatitude = 20,
		Brightness = 2.8,
		Ambient = rgb(170, 130, 145),
		OutdoorAmbient = rgb(180, 135, 145),
		ExposureCompensation = 0.1,
	},
	air = { Density = 0.26, Offset = 0.1, Color = rgb(255, 170, 120), Decay = rgb(150, 50, 70), Glare = 0.5, Haze = 2 },
	-- Embers
	weather = {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = ColorSequence.new(rgb(255, 190, 70), rgb(255, 80, 20)),
		Size = NumberSequence.new(0.35, 0.1),
		LightEmission = 1,
		Rate = 26,
		Lifetime = NumberRange.new(3, 4.5),
		Speed = NumberRange.new(3, 7),
		Acceleration = Vector3.new(1.5, 1, 0),
		SpreadAngle = Vector2.new(60, 60),
	},
	clouds = { Cover = 0.75, Density = 0.7, Color = rgb(140, 62, 66) },
	colors = { [Material.Basalt] = rgb(66, 56, 70), [Material.CrackedLava] = rgb(255, 110, 30), [Material.Slate] = rgb(92, 74, 88) },
	plain = { rgb(255, 110, 30), Material.Neon },
}

local function smooth(from: number, to: number, value: number): number
	local part = math.clamp((value - from) / (to - from), 0, 1)
	return part * part * (3 - 2 * part)
end

function Volcano.low(lowest: number): number
	return math.floor((lowest - 30) / 4) * 4
end

-- The road runs along a ridge, with lava in the hollows beside it
function Volcano.ground(beyond: number, _side: number, level: number, gap: number, low: number, x: number, z: number): (number, Enum.Material)
	local rough = math.noise(x / 44, z / 44, 6.6)
	local fine = math.noise(x / 14, z / 14, 1.2)
	local ridge = level - 4.5 + smooth(-1, 4, beyond) * 2.4
	local hollow = level - 17
	local land = ridge + (hollow + fine * 3 - ridge) * smooth(6, 20, beyond) + smooth(44, 110, beyond) * (30 + rough * 44)
	local height = land + (level - 34 - land) * gap * (1 - smooth(18, 50, beyond))
	height = math.max(height, low)
	local river = beyond > 13 and height < level - 14 and rough < 0.25
	if river or (gap > 0.6 and beyond < 22) then
		return height, Material.CrackedLava
	end
	return height, if fine > 0.1 then Material.Slate else Material.Basalt
end

function Volcano.fill(build: any)
	local random = build.random
	build.legs({ rgb(44, 38, 52), Material.SmoothPlastic })
	for _, at in Scenery.speedStarts(build, Volcano.sections) do
		Scenery.gate(build, at, rgb(44, 38, 52), rgb(220, 50, 40), rgb(255, 170, 40))
	end
	-- Rivers of lava on both sides, and a lake under the bridges
	local spots = build.spots
	for index = 4, #spots, 7 do
		local spot = spots[index]
		local along = CFrame.lookAlong(spot.frame.Position, spot.frame.LookVector)
		if spot.open then
			Scenery.part(build, Vector3.new(120, 1, 30), along * CFrame.new(0, -LAKE_DEEP, 0), LAVA, Material.Neon)
		else
			for _, side in { -1, 1 } do
				local base = along * CFrame.new(side * (spot.width / 2 + 29), -RIVER_DEEP, 0)
				local _, away = build.survey(base.X, base.Z)
				if away > spot.width / 2 + 20 then
					Scenery.part(build, Vector3.new(42, 1, 30), base, LAVA, Material.Neon)
				end
			end
		end
	end
	local function anywhere(_: number): boolean
		return true
	end
	build.scatter({ "LavaSpire" }, 200, 17, 110, 0.5, 2.4, anywhere)
	build.scatter({ "Crystals", "Boulder" }, 140, 14, 60, 0.7, 2, anywhere)
	-- Dragon skulls watch from both sides, each turned to the marbles coming
	for index = 1, 12 do
		local side = if index % 2 == 0 then 1 else -1
		local at = (index - 0.4) / 12
		local base = build.beside(at, side * 34)
		local _, away = build.survey(base.X, base.Z)
		if away > 26 then
			build.clear(base, 20)
			local skull = build.put("DragonSkull", base, 0, random:NextNumber(1.1, 1.7), 3)
			local frame = Scenery.level(build, at)
			local toward = (frame * Vector3.new(0, 0, 45) - base) * Vector3.new(1, 0, 1)
			skull.CFrame = CFrame.lookAlong(skull.Position, toward.Unit)
		end
	end
end

return Volcano
