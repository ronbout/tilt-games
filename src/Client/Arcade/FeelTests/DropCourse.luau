--!strict
-- A plain course that is mostly one long, steep downhill, with bends that lean like a rollercoaster's. It has the same shape as a file in RollTest's Worlds, except
-- that it makes its own simple place with `dress` and `open` instead of using RollWorld.

local Lighting = game:GetService("Lighting")

local rgb = Color3.fromRGB

local DropCourse = {
	name = "Big drop",

	-- See Worlds/Winter. A bend with a `bank` leans in by that many degrees, and can go downhill: see BankedBend
	sections = {
		{ ahead = 24, width = 18, rails = "both", safe = true },
		{ ahead = 40, down = 6, width = 18, rails = "both" },
		{ ahead = 130, down = 22, width = 18, rails = "both", safe = true },
		{ turn = 75, radius = 130, bank = 26, width = 18, rails = "both" },
		{ ahead = 160, down = 22, width = 18, rails = "none", safe = true },
		{ turn = -120, radius = 120, bank = 28, width = 18, rails = "both", safe = true },
		{ ahead = 60, down = 24, width = 18, rails = "both" },
		{ turn = 80, radius = 115, bank = 28, width = 18, rails = "both", safe = true },
		{ ahead = 60, down = 10, width = 18, rails = "both" },
		{ ahead = 90, width = 18, rails = "none", safe = true },
		{ ahead = 190, width = 18, rails = "both", safe = true },
	} :: { any },

	-- Things to steer round: { studs from the start, how far across from -1 to 1 }
	posts = {
		-- On the first slope
		{ 150, -0.4 },
		-- At the bottom
		{ 1380, -0.6 },
		{ 1380, 0.6 },
		{ 1425, 0 },
	},

	look = {
		floor = { rgb(214, 218, 228) },
		line = { rgb(120, 130, 160) },
		openFloor = { rgb(214, 218, 228) },
		openLine = { rgb(120, 130, 160) },
		edge = { rgb(255, 255, 255) },
		rail = { rgb(90, 60, 200) },
		railTop = { rgb(255, 205, 70) },
		lineGap = 12,
		lineWide = 1.2,
		pole = { rgb(90, 60, 200) },
		banner = { rgb(90, 60, 200) },
	},
	sounds = { floor = "sidewalk", openFloor = "planks", rail = "wood", ground = "soft", air = {}, rush = 0.8 },
}

local POST_ACROSS, POST_HIGH = 3, 5
local PILLAR_GAP = 15 -- studs between the pillars beside the track
local PILLAR_OUT = 3 -- how far past the track's edge they stand
local PILLAR_HIGH = 11
local ARCH_EVERY = 5 -- pillars
local GROUND_WIDE, GROUND_LONG, GROUND_BELOW = 120, 24, 14

local function newPart(parent: Instance, name: string, size: Vector3, frame: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Parent = parent
	return part
end

-- Stands the posts on the track, and puts pillars, arches and striped ground round it
-- folder: the track, which takes all of it away with it. spots: from RollTrack
function DropCourse.dress(folder: Instance, spots: { any })
	local function frameAt(along: number): CFrame
		local index = 1
		while index < #spots and spots[index + 1].along <= along do
			index += 1
		end
		return spots[index].frame * CFrame.new(0, 0, spots[index].along - along)
	end
	-- The same without the lean
	local function levelAt(along: number): CFrame
		local frame = frameAt(along)
		return CFrame.lookAlong(frame.Position, frame.LookVector)
	end
	local long = spots[#spots].along
	local half = spots[1].width / 2

	for _, where in DropCourse.posts do
		local base = frameAt(where[1]) * CFrame.new(where[2] * half, 0, 0)
		local upright = base * CFrame.new(0, POST_HIGH / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		local post = newPart(folder, "Post", Vector3.new(POST_HIGH, POST_ACROSS, POST_ACROSS), upright, rgb(235, 70, 70))
		post.Shape = Enum.PartType.Cylinder
		post.CanCollide = true
		post:SetAttribute("Sound", "wood")
	end

	local count = 0
	for along = 30, long, PILLAR_GAP do
		count += 1
		local base = levelAt(along)
		local color = if count % 2 == 0 then rgb(255, 205, 70) else rgb(60, 190, 255)
		for _, side in { -1, 1 } do
			local frame = base * CFrame.new(side * (half + PILLAR_OUT), PILLAR_HIGH / 2 - 7, 0)
			newPart(folder, "Pillar", Vector3.new(1.6, PILLAR_HIGH + 14, 1.6), frame, color)
		end
		if count % ARCH_EVERY == 0 then
			local arch = Vector3.new((half + PILLAR_OUT) * 2 + 1.6, 1.6, 1.6)
			newPart(folder, "Arch", arch, base * CFrame.new(0, PILLAR_HIGH, 0), color)
		end
	end

	count = 0
	for along = -GROUND_LONG * 4, long + GROUND_LONG * 8, GROUND_LONG do
		count += 1
		local below = GROUND_BELOW + count % 2 * 0.4 -- they overlap in the bends
		local frame = levelAt(along + GROUND_LONG / 2) * CFrame.new(0, -below, 0)
		local color = if count % 2 == 0 then rgb(104, 176, 96) else rgb(86, 156, 80)
		newPart(folder, "Ground", Vector3.new(GROUND_WIDE, 1, GROUND_LONG * 1.5), frame, color)
	end
end

-- Plain daylight while the course is out. Returns a function that puts the light back
function DropCourse.open(): () -> ()
	local before: { { any } } = {}
	local function set(thing: any, name: string, value: any)
		table.insert(before, { thing, name, thing[name] })
		thing[name] = value
	end
	set(Lighting, "ClockTime", 14)
	set(Lighting, "Brightness", 2.5)
	set(Lighting, "Ambient", rgb(120, 120, 130))
	set(Lighting, "OutdoorAmbient", rgb(140, 140, 150))
	local blur = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if blur then
		set(blur, "Enabled", false)
	end
	return function()
		for _, change in before do
			change[1][change[2]] = change[3]
		end
	end
end

return DropCourse
