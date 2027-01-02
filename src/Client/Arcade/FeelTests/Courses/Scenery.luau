--!strict
-- Big things made of plain parts that the long courses share: gates, rainbows and clouds.
-- build: from RollWorld. Places along the track are from 0 to 1.

local FLAT = Vector3.new(1, 0, 1)
local NEON, PLASTIC = Enum.Material.Neon, Enum.Material.SmoothPlastic

local Scenery = {}

function Scenery.part(build: any, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = "Scenery"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Size, part.CFrame = size, frame
	part.Color, part.Material = color, material or PLASTIC
	part.Parent = build.folder
	return part
end

-- The track at a place, without its slope and lean, and how wide it is
function Scenery.level(build: any, at: number): (CFrame, number)
	local spots = build.spots
	local spot = spots[math.clamp(math.round(at * #spots), 1, #spots)]
	return CFrame.lookAlong(spot.frame.Position, (spot.frame.LookVector * FLAT).Unit), spot.width
end

-- Half a ring standing over the track. radius: of its middle. thick: how wide the band is
function Scenery.arch(build: any, at: number, radius: number, thick: number, deep: number, pieces: number, color: (number) -> (Color3, Enum.Material?))
	local base = Scenery.level(build, at)
	local long = math.pi * (radius + thick / 2) / pieces + 0.1
	for index = 1, pieces do
		local angle = (index - 0.5) / pieces * math.pi
		local spot = Vector3.new(math.cos(angle) * radius, math.sin(angle) * radius - 1, 0)
		local paint, material = color(index)
		Scenery.part(build, Vector3.new(long, thick, deep), base * CFrame.new(spot) * CFrame.Angles(0, 0, angle + math.pi / 2), paint, material)
	end
	for _, side in { -1, 1 } do -- down past the track's edge
		local paint, material = color(1)
		Scenery.part(build, Vector3.new(thick, 14, deep), base * CFrame.new(side * radius, -8, 0), paint, material)
	end
end

-- A striped gate with a glowing inside, for the start of a speed section
function Scenery.gate(build: any, at: number, one: Color3, two: Color3, glow: Color3)
	local _, width = Scenery.level(build, at)
	local radius = width / 2 + 5
	Scenery.arch(build, at, radius, 2.6, 3, 14, function(index)
		return if index % 2 == 0 then one else two
	end)
	Scenery.arch(build, at, radius - 1.7, 0.7, 3.4, 14, function()
		return glow, NEON
	end)
end

function Scenery.rainbow(build: any, at: number, radius: number)
	local colors = {
		Color3.fromRGB(255, 80, 90),
		Color3.fromRGB(255, 160, 50),
		Color3.fromRGB(255, 230, 80),
		Color3.fromRGB(90, 220, 110),
		Color3.fromRGB(70, 170, 255),
		Color3.fromRGB(170, 100, 255),
	}
	for index, color in colors do
		Scenery.arch(build, at, radius - index * 2, 2.05, 3, 18, function()
			return color
		end)
	end
end

-- A few white balls in a heap
function Scenery.cloud(build: any, spot: Vector3, size: number, color: Color3)
	local random = build.random
	for index = 1, 5 do
		local share = (index - 3) / 2
		local across = size * (1 - math.abs(share) * 0.45) * random:NextNumber(0.85, 1.1)
		local offset = Vector3.new(share * size * 0.95, across * 0.12, random:NextNumber(-0.25, 0.25) * size)
		local puff = Scenery.part(build, Vector3.one * across, CFrame.new(spot + offset), color)
		puff.Shape = Enum.PartType.Ball
	end
end

-- How far along the track, from 0 to 1, each section that passes a test starts
function Scenery.starts(build: any, sections: { any }, test: (any, any) -> boolean): { number }
	local found = {}
	local spots = build.spots
	local wanted = {}
	for index, section in sections do
		if test(section, sections[index - 1]) then
			wanted[index] = true
		end
	end
	for index in build.marks do
		if wanted[index] then
			local from = build.marks[index].from
			local low = 1
			while low < #spots and spots[low].along < from do
				low += 1
			end
			table.insert(found, low / #spots)
		end
	end
	return found
end

-- Where the speed sections start: the first steep piece after something that isn't
function Scenery.speedStarts(build: any, sections: { any }): { number }
	return Scenery.starts(build, sections, function(section, before)
		local function fast(piece: any): boolean
			return piece ~= nil and (piece.bank ~= nil or (piece.down or 0) >= 10)
		end
		return fast(section) and not fast(before)
	end)
end

return Scenery
