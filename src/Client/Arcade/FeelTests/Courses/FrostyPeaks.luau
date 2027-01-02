--!strict
-- Course 3 of 5: down a snowy mountain, with open edges and two narrow bridges.
-- What the sections mean is in Worlds/Winter and RaceExtras.

local Scenery = require(script.Parent:WaitForChild("Scenery")) :: any
local Winter = require(script.Parent.Parent.Parent:WaitForChild("RollTest"):WaitForChild("Worlds"):WaitForChild("Winter")) :: any

local rgb = Color3.fromRGB
local Material = Enum.Material

local Peaks = table.clone(Winter)
Peaks.name = "Frosty Peaks"
Peaks.difficulty = 3
Peaks.layout = 1
Peaks.seed = 9
Peaks.long = true -- takes small things away while they're far off
Peaks.raise = 800

Peaks.sections = {
	{ ahead = 24, width = 16, rails = "both", safe = true },
	{ ahead = 130, down = 7, width = 16, rails = "both", boosts = { { 0.6, -0.5 } } },
	{ ahead = 14, width = 16, rails = "both" },
	{ turn = 70, radius = 54, width = 16, rails = "both" },
	{ ahead = 14, width = 16, rails = "both", safe = true },
	{ ahead = 90, down = 4, width = 15 },
	{ ahead = 14, width = 15 },
	{ turn = -90, radius = 50, width = 15, rails = "outside" },
	{
		ahead = 140,
		width = 16,
		rails = "both",
		safe = true,
		things = { { 0.18, -0.45, "Stump" }, { 0.36, 0.4, "Boulder" }, { 0.54, -0.1, "Snowman" }, { 0.75, 0.6, "Stump" }, { 0.75, -0.6, "Boulder" } },
		boosts = { { 0.92, 0 } },
	},
	{ turn = 50, radius = 46, width = 15, safe = true },
	{ turn = -50, radius = 46, width = 15 },
	{ ahead = 14, width = 16, rails = "both", safe = true },
	{ ahead = 80, width = 9 },
	{ ahead = 14, width = 16, rails = "both", safe = true },
	-- The bobsled run
	{ ahead = 140, down = 22, width = 16, rails = "both", safe = true, boosts = { { 0.3, 0 } } },
	{ turn = 90, radius = 118, bank = 28, width = 16, rails = "both" },
	{ ahead = 90, down = 22, width = 17, safe = true },
	{ turn = -120, radius = 118, bank = 28, width = 16, rails = "both", safe = true },
	{ ahead = 60, down = 23, width = 16, rails = "both" },
	{ turn = 80, radius = 115, bank = 28, width = 16, rails = "both", safe = true },
	{ ahead = 70, down = 8, width = 16, rails = "both" },
	{ ahead = 180, width = 16, rails = "both", safe = true, things = { { 0.75, 0, "Snowman" }, { 0.96, -0.5, "Stump" } } },
	{ turn = -60, radius = 50, width = 15, rails = "outside" },
	{ ahead = 16, width = 16, rails = "both", safe = true },
	{
		ahead = 150,
		width = 16,
		rails = "both",
		movers = { { 0.25, "Snowman", 0.8, 5 }, { 0.55, "Snowman", 0.8, 4.2 }, { 0.85, "Snowman", 0.8, 3.8 } },
	},
	{ turn = -70, radius = 50, width = 15, rails = "outside", safe = true },
	{ ahead = 14, width = 16, rails = "both", safe = true },
	{ ahead = 90, width = 8 },
	{ ahead = 14, width = 16, rails = "both", safe = true },
	{ turn = 80, radius = 54, width = 16, rails = "both" },
	{ ahead = 16, width = 16, rails = "both" },
	{
		ahead = 150,
		down = 6,
		width = 16,
		rails = "both",
		safe = true,
		things = { { 0.35, 0.3, "Boulder" }, { 0.55, -0.4, "Stump" } },
		spinners = { { 0.82, 4.5 } },
	},
	{ ahead = 16, width = 16, rails = "both" },
	{ turn = -50, radius = 54, width = 16, rails = "both", safe = true },
	{ ahead = 16, width = 16, rails = "both" },
	-- And once more
	{ ahead = 160, down = 23, width = 16, rails = "both", safe = true, boosts = { { 0.25, 0 } } },
	{ turn = 60, radius = 122, bank = 28, width = 16, rails = "both" },
	{ ahead = 60, down = 10, width = 16, rails = "both" },
	{ ahead = 100, width = 16, safe = true },
	{ ahead = 150, width = 16, rails = "both", safe = true },
} :: { any }

Peaks.look = table.clone(Winter.look)
Peaks.look.floor = { rgb(206, 232, 255), Material.Ice }
Peaks.look.lineColors = { { rgb(255, 255, 255), Material.Snow }, { rgb(110, 180, 255), Material.SmoothPlastic } }
Peaks.look.lineGap = 15
Peaks.look.railTop = { rgb(250, 252, 255), Material.Snow }

function Peaks.fill(build: any)
	local random = build.random
	local function onLand(height: number): boolean
		return height > build.low + 9
	end
	build.legs({ rgb(104, 72, 46), Material.Wood })
	for _, at in Scenery.speedStarts(build, Peaks.sections) do
		Scenery.gate(build, at, rgb(230, 50, 60), rgb(255, 255, 255), rgb(120, 220, 255))
	end
	build.scatter({ "Spruce", "Spruce", "Fir" }, 520, 19, 110, 0.8, 1.9, onLand)
	build.scatter({ "Boulder", "Stump", "Crystals" }, 120, 16, 60, 0.7, 2, onLand)

	for index = 1, 9 do
		local side = if index % 2 == 0 then 1 else -1
		local base = build.beside((index - 0.4) / 9, side * random:NextNumber(38, 48))
		build.clear(base, 20)
		build.caller(build.put("Cabin", base, if side > 0 then 250 else 75, 1, 1.5), "raven", 170, 8, 20)
	end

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
	for index = 1, 9 do
		local at, side = (index - 0.7) / 9, if index % 2 == 0 then 1 else -1
		animal("Deer", at, side * 17, deer, 1.1)
		animal("Deer", at + 0.006, side * 22, deer, 0.8)
		animal("Rabbit", at + 0.04, -side * 15, rabbit, 1.3)
		if index % 2 == 0 then
			animal("Fox", at + 0.07, side * 16, fox, 1.2)
		end
	end
end

return Peaks
