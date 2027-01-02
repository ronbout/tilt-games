--!strict
-- Course 1 of 5, the easiest: a cliff road that winds down to the beach. Very wide, with rails nearly everywhere, so that
-- a beginner can go flat out. What the sections mean is in Worlds/Winter and RaceExtras.

local Beach = require(script.Parent.Parent.Parent:WaitForChild("RollTest"):WaitForChild("Worlds"):WaitForChild("Beach")) :: any
local Scenery = require(script.Parent:WaitForChild("Scenery")) :: any

local rgb = Color3.fromRGB
local Material = Enum.Material
local FLAT = Vector3.new(1, 0, 1)

local Cove = table.clone(Beach)
Cove.name = "Sunny Cove"
Cove.difficulty = 1
Cove.rivalPace = 0.88
Cove.layout = 1
Cove.seed = 21
Cove.long = true -- takes small things away while they're far off
Cove.raise = 300

Cove.sections = {
	{ ahead = 24, width = 20, rails = "both", safe = true },
	{ ahead = 130, down = 5, width = 20, rails = "both", boosts = { { 0.5, 0 } } },
	{ ahead = 14, width = 20, rails = "both" },
	{ turn = 50, radius = 75, width = 20, rails = "both" },
	{
		ahead = 150,
		width = 20,
		rails = "both",
		safe = true,
		things = { { 0.25, 0.4, "Umbrella" }, { 0.5, -0.45, "IceCreamCart" }, { 0.8, 0.5, "Bench" } },
		boosts = { { 0.65, 0.5 } },
	},
	-- Down the cliff
	{ ahead = 120, down = 17, width = 20, rails = "both", safe = true, boosts = { { 0.35, 0 } } },
	{ turn = -85, radius = 135, bank = 24, width = 20, rails = "both" },
	{ ahead = 80, down = 18, width = 20, rails = "both", safe = true },
	{ turn = 75, radius = 130, bank = 24, width = 20, rails = "both" },
	{ ahead = 60, down = 6, width = 20, rails = "both" },
	{ ahead = 170, width = 20, rails = "both", safe = true, things = { { 0.75, -0.5, "SurfRack" }, { 0.95, 0.5, "Umbrella" } } },
	{ turn = -60, radius = 80, width = 20, rails = "both" },
	{ ahead = 14, width = 20, rails = "both", safe = true },
	{
		ahead = 170,
		down = 5,
		width = 20,
		rails = "both",
		boosts = { { 0.4, -0.6 }, { 0.4, 0.6 } },
		things = { { 0.6, 0, "IceCreamCart" }, { 0.85, -0.6, "TrashCan" }, { 0.85, 0.6, "TrashCan" } },
	},
	{ ahead = 16, width = 20, rails = "both" },
	{ turn = -45, radius = 70, width = 20, rails = "both", safe = true },
	-- The pier
	{ ahead = 16, width = 20, rails = "both", safe = true },
	{ ahead = 90, width = 14 },
	{ ahead = 16, width = 20, rails = "both", safe = true },
	{ turn = 60, radius = 80, width = 20, rails = "both" },
	{
		ahead = 160,
		width = 20,
		rails = "both",
		safe = true,
		things = { { 0.2, -0.4, "Umbrella" }, { 0.45, 0.4, "Bicycle" }, { 0.7, -0.1, "SurfRack" } },
		movers = { { 0.92, "IceCreamCart", 0.7, 6 } },
	},
	{ turn = -50, radius = 80, width = 20, rails = "both", safe = true },
	{ ahead = 16, width = 20, rails = "both" },
	-- One more fast stretch to win it on
	{ ahead = 150, down = 16, width = 20, rails = "both", safe = true, boosts = { { 0.25, -0.5 }, { 0.25, 0.5 } } },
	{ turn = 55, radius = 140, bank = 22, width = 20, rails = "both" },
	{ ahead = 60, down = 6, width = 20, rails = "both" },
	{ ahead = 220, width = 20, rails = "both", safe = true, boosts = { { 0.45, 0 } } },
} :: { any }

Cove.look = table.clone(Beach.look)
Cove.look.floor = { rgb(255, 226, 170), Material.SmoothPlastic }
Cove.look.lineColors = { { rgb(255, 255, 255) }, { rgb(70, 200, 220) } }
Cove.look.lineGap = 15
Cove.look.lineWide = 1.4
Cove.look.rail = { rgb(255, 255, 255), Material.SmoothPlastic }
Cove.look.railTop = { rgb(255, 100, 90), Material.SmoothPlastic }

Cove.colors = { [Material.Sand] = rgb(248, 222, 166), [Material.Grass] = rgb(112, 190, 74), [Material.LeafyGrass] = rgb(112, 190, 74), [Material.Rock] = rgb(214, 168, 120) }

local function smooth(from: number, to: number, value: number): number
	local part = math.clamp((value - from) / (to - from), 0, 1)
	return part * part * (3 - 2 * part)
end

function Cove.ground(beyond: number, side: number, level: number, gap: number, low: number, x: number, z: number): (number, Enum.Material)
	local rough = math.noise(x / 30, z / 30, 5.2)
	local edge = level - 4.5 + smooth(-1, 5, beyond) * 2.8
	local height, material
	if side < 0 then
		-- A ledge, then the cliff down to the beach. The higher the road is, the further the cliff reaches
		local beach = low + 3.2 + rough * 1.2
		local tall = math.max(level - beach, 0)
		local foot = 30 + tall * 0.35
		height = edge + (beach - edge) * smooth(8, foot, beyond + rough * 5)
		height += (low - 9 - height) * smooth(foot + 22, foot + 50, beyond)
		material = if beyond < 9 then Material.Grass elseif height > low + 9 then Material.Rock else Material.Sand
	else
		height = edge + smooth(34, 95, beyond) * (18 + rough * 20) + smooth(2, 12, beyond) * rough * 0.8
		material = Material.Grass
	end
	local inlet = low - 7
	inlet += (height - inlet) * smooth(22, 60, beyond) * (if side < 0 then 0.2 else 1)
	height += (inlet - height) * gap
	if height < low + 2.5 then
		material = Material.Sand
	end
	if material == Material.Grass and beyond < 7 then
		material = Material.LeafyGrass -- without blades, which would poke up through the track
	end
	return height, material
end

function Cove.fill(build: any)
	local random, low, spots = build.random, build.low, build.spots
	build.legs({ rgb(150, 114, 78), Material.Wood })
	for _, at in Scenery.speedStarts(build, Cove.sections) do
		Scenery.gate(build, at, rgb(255, 100, 90), rgb(255, 255, 255), rgb(90, 230, 255))
	end
	Scenery.rainbow(build, 0.52, 34)

	-- A town along the land side
	local names, last, shops = { "SurfShop", "Shop", "Cafe", "Shop" }, -100, 0
	for index, spot in spots do
		if spot.along - last > 42 and not spot.open and index < #spots - 3 then
			local point = spot.frame * Vector3.new(spot.width / 2 + 27, 0, 0)
			local height, away = build.survey(point.X, point.Z)
			if away > spot.width / 2 + 24 and height > low + 6 and math.abs(height - spot.frame.Y) < 12 then
				last = spot.along
				shops += 1
				local shop = build.put(names[shops % #names + 1], Vector3.new(point.X, height, point.Z), 0, 1.15, 1)
				shop.CFrame = CFrame.lookAlong(shop.Position, (-spot.frame.RightVector * FLAT).Unit)
			end
		end
	end
	local function onGrass(height: number, side: number): boolean
		return side > 0 and height > low + 5
	end
	local function onSand(height: number, side: number): boolean
		return side < 0 and height > low + 1.5 and height < low + 6
	end
	build.scatter({ "Palm" }, 130, 18, 30, 0.9, 1.4, onGrass)
	build.scatter({ "Palm" }, 80, 60, 115, 1.1, 1.8, onGrass)
	build.scatter({ "Umbrella", "Umbrella", "Sandcastle" }, 90, 28, 80, 0.9, 1.3, onSand)
	build.scatter({ "Boulder" }, 40, 20, 70, 1, 3, function(_, side)
		return side < 0
	end)

	for _, at in { 0.3, 0.62 } do
		local base = build.beside(at, 62)
		build.clear(base, 22)
		build.put("Lighthouse", base, random:NextNumber(0, 360), 1.2, 2)
	end
	for index = 1, 12 do
		local _, frame = build.beside(index / 12.5, 0)
		local middle = frame * Vector3.new(random:NextNumber(-40, 4), random:NextNumber(16, 32), 0)
		local gull = build.put("Gull", middle, 0, random:NextNumber(0.9, 1.3))
		if index % 3 == 2 then
			build.singer(gull, "gulls", 130)
		end
		build.circler(gull, middle, random:NextNumber(14, 30), random:NextNumber(11, 16), random:NextNumber(0, 6))
	end
	for index = 1, 12 do
		local _, frame = build.beside(index / 12.5, 0)
		local point = frame * Vector3.new(-random:NextNumber(150, 280), 0, 0)
		local _, away = build.survey(point.X, point.Z)
		if away > 140 then
			local boat = build.put("Sailboat", point, 0, random:NextNumber(1.2, 2))
			local turn, start, lift = random:NextNumber(0, 6), random:NextNumber(0, 6), boat.Size.Y / 2 - 2
			build.mover(boat, function(now: number): CFrame
				local rock = CFrame.Angles(math.sin(now * 0.8 + start) * 0.05, 0, math.sin(now * 1.1 + start) * 0.07)
				return CFrame.new(point.X, low + math.sin(now + start) * 0.3, point.Z) * CFrame.Angles(0, turn, 0) * rock * CFrame.new(0, lift, 0)
			end)
		end
	end
	for index = 1, 8 do
		local base = build.beside(index / 8.5, random:NextNumber(-90, 90))
		local balloon = build.put("Balloon", base, 0, random:NextNumber(1, 1.6))
		local spot, start = Vector3.new(base.X, spots[math.round(index / 8.5 * #spots)].frame.Y + random:NextNumber(45, 75), base.Z), random:NextNumber(0, 6)
		build.mover(balloon, function(now: number): CFrame
			return CFrame.new(spot + Vector3.new(math.sin(now * 0.13 + start) * 14, math.sin(now * 0.4 + start) * 3, 0)) * CFrame.Angles(0, now * 0.1, 0)
		end)
	end
end

return Cove
