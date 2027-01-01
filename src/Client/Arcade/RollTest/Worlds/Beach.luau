--!strict
-- A beach sidewalk, with the sea on the left and shops on the right. It crosses inlets on a boardwalk.
-- What the sections mean is explained in Winter.

local rgb = Color3.fromRGB
local Material = Enum.Material

local SHOPS = { "SurfShop", "Shop", "Cafe" }

local Beach = {
	name = "Beach",
	layout = 1, -- add 1 whenever the track below changes, so that ghosts of the old one aren't raced
	seed = 11,
	sea = true,

	sections = {
		{ ahead = 18, width = 15, rails = "both", safe = true },
		{
			ahead = 90,
			down = 3,
			width = 15,
			rails = "both",
			things = { { 0.4, 0.62, "TrashCan" }, { 0.62, -0.55, "Bench" }, { 0.9, 0.5, "Hydrant" } },
		},
		{ ahead = 12, width = 15, rails = "both" },
		{ turn = 35, radius = 60, width = 15, rails = "both" },
		{
			ahead = 100,
			width = 16,
			rails = "both",
			safe = true,
			things = {
				{ 0.2, 0.1, "IceCreamCart" },
				{ 0.42, -0.6, "Bicycle" },
				{ 0.42, 0.62, "TrashCan" },
				{ 0.64, 0.35, "Umbrella" },
				{ 0.86, -0.2, "Hydrant" },
			},
		},
		{ turn = -70, radius = 50, width = 15, rails = "both", safe = true },
		{ ahead = 12, width = 15, rails = "both", safe = true },
		{ ahead = 70, down = 4, width = 14 },
		{ ahead = 12, width = 14 },
		{ turn = 60, radius = 50, width = 14, rails = "outside" },
		{
			ahead = 100,
			width = 16,
			rails = "both",
			safe = true,
			things = {
				{ 0.18, -0.5, "SurfRack" },
				{ 0.38, 0.45, "Bench" },
				{ 0.58, 0, "IceCreamCart" },
				{ 0.8, 0.6, "Bicycle" },
				{ 0.8, -0.6, "TrashCan" },
			},
		},
		{ ahead = 12, width = 14, safe = true },
		{ ahead = 45, width = 7 },
		{ ahead = 12, width = 15, rails = "both", safe = true },
		{ turn = -25, radius = 60, width = 15, rails = "both" },
		{ ahead = 100, down = 7, width = 15, rails = "both" },
		{ ahead = 60, width = 15, rails = "both" },
	} :: { any },

	look = {
		floor = { rgb(214, 204, 188), Material.Concrete },
		line = { rgb(168, 158, 144), Material.Concrete }, -- the joints between slabs
		openFloor = { rgb(188, 150, 108), Material.WoodPlanks },
		openLine = { rgb(150, 114, 78), Material.Wood },
		edge = { rgb(250, 250, 246), Material.Wood },
		rail = { rgb(246, 242, 232), Material.Concrete },
		railTop = { rgb(64, 178, 190), Material.Concrete },
		logs = false,
		lineGap = 9,
		lineWide = 0.35,
		pole = { rgb(250, 250, 246), Material.Wood },
		banner = { rgb(28, 150, 176), Material.Fabric },
	},

	sounds = {
		floor = "sidewalk",
		joint = "tick",
		openFloor = "planks",
		openJoint = "wood",
		rail = "stone",
		ground = "stone",
		air = { { "surf", 0.8 } },
		rush = 0.75,
	},

	light = {
		ClockTime = 10.4,
		GeographicLatitude = 20,
		Brightness = 3,
		Ambient = rgb(110, 110, 110),
		OutdoorAmbient = rgb(140, 142, 146),
		ExposureCompensation = 0,
	},
	air = { Density = 0.26, Offset = 0.2, Color = rgb(206, 228, 244), Decay = rgb(130, 180, 220), Glare = 0.2, Haze = 1 },
	clouds = { Cover = 0.5, Density = 0.35, Color = rgb(255, 255, 255) },
	colors = { [Material.Sand] = rgb(240, 216, 166), [Material.Grass] = rgb(112, 168, 74) },
	water = {
		WaterColor = rgb(24, 150, 178),
		WaterTransparency = 0.55,
		WaterReflectance = 0.35,
		WaterWaveSize = 0.22,
		WaterWaveSpeed = 10,
	},
}

local function smooth(from: number, to: number, value: number): number
	local part = math.clamp((value - from) / (to - from), 0, 1)
	return part * part * (3 - 2 * part)
end

-- How high the sea is
function Beach.low(lowest: number): number
	return math.floor((lowest - 7) / 4) * 4
end

function Beach.ground(beyond: number, side: number, level: number, gap: number, low: number, x: number, z: number): (number, Enum.Material)
	local rough = math.noise(x / 30, z / 30, 5.2)
	local edge = level - 4.5 + smooth(-1, 5, beyond) * 2.8 -- lower under the sidewalk, so it never shows through
	local height, material
	if side < 0 then
		-- Down to the beach, along it, and into the water
		local beach = low + 3.2 + rough * 1.2
		height = edge + (beach - edge) * smooth(3, 26, beyond)
		height += (low - 9 - height) * smooth(40, 78, beyond)
		material = Material.Sand
	else
		height = edge + smooth(40, 95, beyond) * (12 + rough * 14) + smooth(2, 12, beyond) * rough * 0.8
		material = if beyond < 5 then Material.Sand else Material.Grass
	end
	-- An inlet under the boardwalk
	local inlet = low - 7
	inlet += (height - inlet) * smooth(18, 46, beyond) * (if side < 0 then 0.2 else 1)
	height += (inlet - height) * gap
	if height < low + 2.5 then
		material = Material.Sand
	end
	return height, material
end

function Beach.fill(build: any)
	local random, low = build.random, build.low
	local function onSand(height: number, side: number): boolean
		return side < 0 and height > low + 1.5 and height < low + 6
	end
	local function onGrass(height: number, side: number): boolean
		return side > 0 and height > low + 5
	end
	build.legs({ rgb(150, 114, 78), Material.Wood })

	-- Shops in a row, facing the sidewalk
	local spots = build.spots
	local last, shops = -100, 0
	for index, spot in spots do
		local frame = spot.frame
		if spot.along - last > 34 and not spot.open and index < #spots - 3 then
			local point = frame * Vector3.new(spot.width / 2 + 27, 0, 0)
			local height, away = build.survey(point.X, point.Z)
			if away > spot.width / 2 + 24 and height > low + 6 then
				last = spot.along
				shops += 1
				local shop = build.put(SHOPS[shops % #SHOPS + 1], Vector3.new(point.X, height, point.Z), 0, 1, 0.6)
				shop.CFrame = CFrame.lookAlong(shop.Position, (-frame.RightVector * Vector3.new(1, 0, 1)).Unit)
			end
		end
	end
	build.scatter({ "Palm" }, 46, 13, 24, 0.85, 1.25, onGrass)
	build.scatter({ "Palm" }, 40, 60, 110, 1, 1.5, onGrass)
	build.scatter({ "Palm" }, 14, 14, 30, 0.9, 1.2, function(height, side)
		return side < 0 and height > low + 4
	end)
	build.scatter({ "Umbrella" }, 46, 28, 52, 0.9, 1.15, onSand)
	build.scatter({ "Sandcastle" }, 14, 26, 50, 0.9, 1.4, onSand)
	build.scatter({ "SurfRack" }, 8, 26, 46, 1, 1, onSand)
	for _, part in { 0.16, 0.42, 0.78 } do
		local base, frame = build.beside(part, -42)
		if base.Y > low + 1 then
			build.clear(base, 11)
			local tower = build.put("LifeguardTower", base, 0, 1, 0.6)
			tower.CFrame = CFrame.lookAlong(tower.Position, (-frame.RightVector * Vector3.new(1, 0, 1)).Unit)
		end
	end

	-- Crabs on the sand, which scuttle sideways
	local crab = { near = 40, speed = 9, hop = 0.15, stride = 1.2, far = 22, turn = 90 }
	for _, place in { { 0.05, -11 }, { 0.09, -14 }, { 0.28, -12 }, { 0.33, -12 }, { 0.62, -12 }, { 0.68, -12 }, { 0.9, -12 }, { 0.95, -13 } } do
		local base, frame = build.beside(place[1], place[2])
		local outward = (-frame.RightVector * Vector3.new(1, 0, 1)).Unit
		build.runner(build.put("Crab", base, random:NextNumber(0, 360), 1.1, 0.15), outward, crab)
	end

	-- Gulls overhead
	for index = 1, 12 do
		local _, frame = build.beside(index / 12.5, 0)
		local middle = frame * Vector3.new(random:NextNumber(-34, 4), random:NextNumber(15, 30), 0)
		local gull = build.put("Gull", middle, 0, random:NextNumber(0.8, 1.1))
		if index % 3 == 2 then
			build.singer(gull, "gulls", 130)
		end
		build.circler(gull, middle, random:NextNumber(14, 30), random:NextNumber(11, 16), random:NextNumber(0, 6))
	end

	-- Boats and dolphins out at sea
	for index = 1, 8 do
		local _, frame = build.beside(index / 8.5, 0)
		local point = frame * Vector3.new(-random:NextNumber(125, 230), 0, 0)
		local boat = build.put("Sailboat", point, 0, random:NextNumber(0.9, 1.4))
		local turn, start = random:NextNumber(0, 6), random:NextNumber(0, 6)
		local lift = boat.Size.Y / 2 - 1.6
		build.mover(boat, function(now: number): CFrame
			local rock = CFrame.Angles(math.sin(now * 0.8 + start) * 0.05, 0, math.sin(now * 1.1 + start) * 0.07)
			return CFrame.new(point.X, low + math.sin(now + start) * 0.3, point.Z) * CFrame.Angles(0, turn, 0) * rock * CFrame.new(0, lift, 0)
		end)
	end
	for index = 1, 5 do
		local _, frame = build.beside(index / 5.5, 0)
		local flat = CFrame.lookAlong(frame.Position, (frame.LookVector * Vector3.new(1, 0, 1)).Unit)
		local home = flat * CFrame.new(-random:NextNumber(92, 118), 0, 0)
		local start = random:NextNumber(0, 6)
		build.mover(build.put("Dolphin", home.Position, 0, 1.2), function(now: number): CFrame
			-- A leap of 1.6 seconds, every 6
			local part = (now + start) % 6 / 1.6
			if part > 1 then
				return CFrame.new(home.X, low - 30, home.Z)
			end
			local up = 4 * 7 * part * (1 - part) - 2
			local base = home * CFrame.new(0, 0, -part * 22)
			return CFrame.new(base.X, low + up, base.Z) * home.Rotation * CFrame.Angles((0.5 - part) * 1.9, 0, 0)
		end)
	end
end

return Beach
