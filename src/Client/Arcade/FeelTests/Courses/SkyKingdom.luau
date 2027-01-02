--!strict
-- Course 4 of 5: a rainbow road above the clouds, with a corkscrew that goes all the way round and under itself. There's no
-- ground, so falling off means falling. What the sections mean is in Worlds/Winter and RaceExtras.

local Scenery = require(script.Parent:WaitForChild("Scenery")) :: any

local rgb = Color3.fromRGB
local Material = Enum.Material

local Sky = {
	name = "Sky Kingdom",
	difficulty = 4,
	layout = 1,
	seed = 52,
	sea = false,
	long = true, -- takes small things away while they're far off
	raise = 800,

	sections = {
		{ ahead = 24, width = 16, rails = "both", safe = true },
		{ ahead = 120, down = 6, width = 16, rails = "both", boosts = { { 0.5, 0 } } },
		{ ahead = 14, width = 16, rails = "both" },
		{ turn = 60, radius = 52, width = 15, rails = "outside" },
		{
			ahead = 130,
			width = 15,
			safe = true,
			things = { { 0.25, -0.4, "Crystals" }, { 0.5, 0.4, "Crystals" } },
			movers = { { 0.78, "Crystals", 0.6, 5 } },
		},
		{ turn = -60, radius = 52, width = 15, rails = "outside", safe = true },
		{ ahead = 14, width = 16, rails = "both", safe = true },
		{ ahead = 80, width = 8 },
		{ ahead = 14, width = 16, rails = "both", safe = true },
		{ ahead = 140, width = 16, rails = "both", spinners = { { 0.35, 4.5 }, { 0.8, -4 } } },
		{ ahead = 16, width = 16, rails = "both", safe = true },
		-- The corkscrew
		{ ahead = 80, down = 13, width = 16, rails = "both", safe = true, boosts = { { 0.7, 0 } } },
		{ turn = -410, radius = 84, bank = 30, width = 16, rails = "both", safe = true },
		{ ahead = 60, down = 4, width = 16, rails = "both" },
		{ ahead = 130, width = 16, rails = "both", safe = true },
		{ turn = 50, radius = 46, width = 14, safe = true },
		{ turn = -50, radius = 46, width = 14 },
		{ ahead = 14, width = 16, rails = "both", safe = true },
		{ ahead = 100, width = 7 },
		{ ahead = 14, width = 16, rails = "both", safe = true },
		-- The rainbow slide
		{ ahead = 140, down = 23, width = 16, rails = "both", safe = true, boosts = { { 0.3, 0 } } },
		{ turn = 110, radius = 116, bank = 29, width = 16, rails = "outside" },
		{ ahead = 100, down = 23, width = 16, safe = true },
		{ turn = -90, radius = 116, bank = 29, width = 16, rails = "both", safe = true },
		{ ahead = 70, down = 8, width = 16, rails = "both" },
		{ ahead = 190, width = 16, rails = "both", safe = true, spinners = { { 0.8, 4 } } },
		{ turn = 70, radius = 48, width = 15, rails = "outside" },
		{ ahead = 14, width = 15, rails = "both", safe = true },
		{ ahead = 130, width = 15, movers = { { 0.25, "Crystals", 0.7, 4.5 }, { 0.55, "Crystals", 0.7, 4 }, { 0.85, "Crystals", 0.7, 3.5 } } },
		{ ahead = 16, width = 16, rails = "both", safe = true },
		{ ahead = 160, down = 24, width = 16, rails = "both", safe = true, boosts = { { 0.25, 0 } } },
		{ turn = -70, radius = 122, bank = 30, width = 16, rails = "both" },
		{ ahead = 60, down = 10, width = 16, rails = "both" },
		{ ahead = 120, width = 16, safe = true },
		{ ahead = 150, width = 16, rails = "both", safe = true, boosts = { { 0.15, 0 } } },
	} :: { any },

	look = {
		floor = { rgb(250, 246, 255), Material.SmoothPlastic },
		line = { rgb(255, 255, 255) },
		lineColors = {
			{ rgb(255, 100, 110), Material.SmoothPlastic },
			{ rgb(255, 176, 70), Material.SmoothPlastic },
			{ rgb(255, 230, 90), Material.SmoothPlastic },
			{ rgb(110, 224, 130), Material.SmoothPlastic },
			{ rgb(90, 184, 255), Material.SmoothPlastic },
			{ rgb(184, 124, 255), Material.SmoothPlastic },
		},
		openFloor = { rgb(214, 232, 255), Material.SmoothPlastic },
		openLine = { rgb(255, 255, 255) },
		edge = { rgb(255, 130, 200), Material.Neon },
		rail = { rgb(150, 110, 255), Material.SmoothPlastic },
		railTop = { rgb(255, 214, 90), Material.SmoothPlastic },
		logs = false,
		lineGap = 9,
		lineWide = 4.6,
		pole = { rgb(255, 214, 90), Material.SmoothPlastic },
		banner = { rgb(150, 90, 255), Material.Fabric },
	},

	sounds = { floor = "sidewalk", openFloor = "sidewalk", rail = "stone", ground = "soft", air = { { "wind", 0.5 } }, rush = 0.8 },

	light = {
		ClockTime = 10,
		GeographicLatitude = 30,
		Brightness = 2.6,
		Ambient = rgb(140, 130, 170),
		OutdoorAmbient = rgb(160, 150, 190),
		ExposureCompensation = -0.1,
	},
	air = { Density = 0.25, Offset = 0.25, Color = rgb(224, 222, 255), Decay = rgb(150, 190, 255), Glare = 0.2, Haze = 1.2 },
	clouds = { Cover = 0.55, Density = 0.4, Color = rgb(255, 244, 252) },
	colors = {},
}

function Sky.low(lowest: number): number
	return lowest - 70
end

function Sky.fill(build: any)
	local random, spots = build.random, build.spots
	for _, at in Scenery.speedStarts(build, Sky.sections) do
		Scenery.gate(build, at, rgb(255, 120, 200), rgb(255, 255, 255), rgb(255, 240, 120))
	end
	for _, at in { 0.07, 0.43, 0.62, 0.95 } do
		Scenery.rainbow(build, at, 32)
	end

	-- A place in the air beside the track that isn't in the way of any part of it
	local function free(from: number, to: number, below: number, above: number, room: number): Vector3?
		for _ = 1, 12 do
			local frame = Scenery.level(build, random:NextNumber())
			local side = if random:NextNumber() < 0.5 then -1 else 1
			local point = frame * Vector3.new(side * random:NextNumber(from, to), random:NextNumber(below, above), 0)
			local clear = true
			for index = 1, #spots, 4 do
				local gap = spots[index].frame.Position - point
				if (gap * Vector3.new(1, 0.6, 1)).Magnitude < room then
					clear = false
					break
				end
			end
			if clear then
				return point
			end
		end
		return nil
	end
	for index = 1, 85 do
		local scale = random:NextNumber(0.9, 2.2)
		local point = free(26, 130, -30, 14, 15 + scale * 14)
		if point then
			local island = build.put("SkyIsland", point, random:NextNumber(0, 360), scale)
			if index % 3 == 0 then -- some of them bob
				local home, start = island.CFrame, random:NextNumber(0, 6)
				build.mover(island, function(now: number): CFrame
					return home + Vector3.new(0, math.sin(now * 0.5 + start) * 2.5, 0)
				end)
			end
		end
	end
	for _ = 1, 12 do
		local point = free(70, 150, -50, 0, 62)
		if point then
			build.put("Castle", point, random:NextNumber(0, 360), random:NextNumber(1, 1.5))
		end
	end
	for _ = 1, 16 do
		local point = free(35, 130, 0, 50, 34)
		if point then
			local start = random:NextNumber(0, 6)
			build.mover(build.put("Balloon", point, 0, random:NextNumber(0.9, 1.6)), function(now: number): CFrame
				return CFrame.new(point + Vector3.new(0, math.sin(now * 0.4 + start) * 4, 0)) * CFrame.Angles(0, now * 0.12 + start, 0)
			end)
		end
	end
	for _ = 1, 130 do
		local size = random:NextNumber(14, 44)
		local point = free(30, 230, -62, -8, 20 + size)
		if point then
			Scenery.cloud(build, point, size, rgb(255, 250, 255))
		end
	end
end

return Sky
