--!strict
-- What makes a long course more than a track: pads that speed marbles up, things that slide from side to side, and bars
-- that spin. A course's straight sections say where they are:
--   boosts: pads, each { how far along the section from 0 to 1, how far across from -1 to 1 }
--   movers: { how far along, what it is (from RollSettings.obstacles), how far it goes from -1 to 1, seconds there and back }
--   spinners: { how far along, seconds for a turn, negative for the other way }

local RollTrack = require(script.Parent.Parent:WaitForChild("RollTest"):WaitForChild("RollTrack")) :: any

local rgb = Color3.fromRGB
local BALL_RADIUS = 1.5
local PAD_WIDE, PAD_LONG = 7, 9
local BOOST, FASTEST = 26, 125 -- studs/s a pad adds, and what it never goes past
local AGAIN = 1 -- seconds before the same marble can be sped up again
local BAR_SHARE = 0.56 -- of the track's width, so that there's always a way past
local BAR_THICK, BAR_UP = 1.8, 1.5

local RaceExtras = {}

-- spots, marks: from RollTrack. folder: the track, which takes all of it away with it
function RaceExtras.new(course: any, spots: { any }, marks: { any }, folder: Instance): any
	local posts: { any } = {} -- for PackDriver, kept up to date
	local pads: { any } = {}
	local moving: { (clock: number) -> () } = {}

	local function frameAt(along: number): (CFrame, number)
		local low, high = 1, #spots
		while low < high do
			local middle = (low + high + 1) // 2
			if spots[middle].along <= along then
				low = middle
			else
				high = middle - 1
			end
		end
		return spots[low].frame * CFrame.new(0, 0, spots[low].along - along), spots[low].width
	end

	local function newPart(name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = false
		part.Size, part.CFrame = size, frame
		part.Color, part.Material = color, material
		part.Parent = folder
		return part
	end

	local function newPad(along: number, across: number)
		local frame, width = frameAt(along)
		local x = across * (width - PAD_WIDE) / 2
		local base = frame * CFrame.new(x, 0.06, 0)
		newPart("Pad", Vector3.new(PAD_WIDE, 0.12, PAD_LONG), base, rgb(40, 30, 90), Enum.Material.SmoothPlastic)
		local arrows = {}
		for row = 0, 2 do
			for _, side in { -1, 1 } do -- two bars that make an arrowhead
				local at = base * CFrame.new(side * 1.35, 0.08, 2.6 - row * 2.7) * CFrame.Angles(0, side * math.rad(-38), 0)
				table.insert(arrows, { part = newPart("Arrow", Vector3.new(3.5, 0.1, 0.9), at, rgb(255, 210, 50), Enum.Material.Neon), row = row })
			end
		end
		table.insert(pads, { along = along, x = x, frame = frame, last = {} })
		table.insert(moving, function(clock)
			local lit = math.floor(clock * 7) % 3
			for _, arrow in arrows do
				arrow.part.Color = if arrow.row == lit then rgb(255, 250, 200) else rgb(255, 150, 30)
			end
		end)
	end

	local function newMover(along: number, kind: string, reach: number, seconds: number)
		local frame, width = frameAt(along)
		local model, post = RollTrack.newObstacle(folder, frame, kind)
		post.Name = "Mover" -- so that it isn't taken for one that stands still
		local modelAt, postAt = frame:ToObjectSpace(model.CFrame), frame:ToObjectSpace(post.CFrame)
		local half = if post.Shape == Enum.PartType.Cylinder then post.Size.Z / 2 else post.Size.X / 2
		local far = reach * (width / 2 - half - 0.5)
		local entry = { position = post.Position, half = half }
		table.insert(posts, entry)
		-- What it slides along
		newPart("Groove", Vector3.new(far * 2 + half * 2, 0.08, 1.2), frame * CFrame.new(0, 0.04, 0), rgb(40, 34, 60), Enum.Material.SmoothPlastic)
		local start = along % 7
		table.insert(moving, function(clock)
			local turn = (clock + start) * 2 * math.pi / seconds
			local now = frame * CFrame.new(math.sin(turn) * far, 0, 0)
			model.CFrame, post.CFrame = now * modelAt, now * postAt
			post.AssemblyLinearVelocity = frame.RightVector * math.cos(turn) * far * 2 * math.pi / seconds
			entry.position = post.Position
		end)
	end

	local function newSpinner(along: number, seconds: number)
		local frame, width = frameAt(along)
		local hub = newPart("Hub", Vector3.new(4.4, 3, 3), frame * CFrame.new(0, 2.2, 0) * CFrame.Angles(0, 0, math.pi / 2), rgb(255, 200, 60), Enum.Material.SmoothPlastic)
		hub.Shape = Enum.PartType.Cylinder
		hub.CanCollide = true
		hub:SetAttribute("Sound", "metal")
		table.insert(posts, { position = hub.Position, half = 1.5 })
		local long = width * BAR_SHARE
		local bar = newPart("Spinner", Vector3.new(long, BAR_THICK, BAR_THICK), frame, rgb(240, 60, 80), Enum.Material.SmoothPlastic)
		bar.CanCollide = true
		bar:SetAttribute("Sound", "wood")
		local ends = {}
		for _, side in { -1, 1 } do
			local cap = newPart("SpinnerEnd", Vector3.new(1.6, BAR_THICK + 0.3, BAR_THICK + 0.3), frame, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
			table.insert(ends, { part = cap, at = side * (long / 2 - 1.6) })
		end
		table.insert(moving, function(clock)
			local now = frame * CFrame.new(0, BAR_UP, 0) * CFrame.Angles(0, clock * 2 * math.pi / seconds, 0)
			bar.CFrame = now
			bar.AssemblyAngularVelocity = frame.UpVector * 2 * math.pi / seconds
			for _, cap in ends do
				cap.part.CFrame = now * CFrame.new(cap.at, 0, 0)
			end
		end)
	end

	for index, section in course.sections do
		local mark = marks[index]
		for _, pad in section.boosts or {} do
			newPad(mark.from + pad[1] * mark.long, pad[2])
		end
		for _, mover in section.movers or {} do
			newMover(mark.from + mover[1] * mark.long, mover[2], mover[3], mover[4])
		end
		for _, spinner in section.spinners or {} do
			newSpinner(mark.from + spinner[1] * mark.long, spinner[2])
		end
	end

	local extras = { posts = posts }

	-- Call before every physics step. racers: from TestRoll. onBoost: called with one that was just sped up
	function extras.step(racers: { any }, onBoost: (any) -> ())
		local clock = os.clock()
		for _, move in moving do
			move(clock)
		end
		for _, racer in racers do
			if racer.down then
				continue
			end
			for _, pad in pads do
				if math.abs(racer.along - pad.along) > PAD_LONG then
					continue
				end
				local part = racer.ball.part :: BasePart
				local offset = pad.frame:PointToObjectSpace(part.Position)
				local onIt = math.abs(offset.Z) < PAD_LONG / 2 and math.abs(offset.X - pad.x) < PAD_WIDE / 2 + 0.5 and offset.Y < BALL_RADIUS + 1
				if onIt and clock - (pad.last[racer] or 0) > AGAIN then
					pad.last[racer] = clock
					local along = pad.frame.LookVector
					local speed = part.AssemblyLinearVelocity:Dot(along)
					local change = along * math.clamp(FASTEST - speed, 0, BOOST)
					part.AssemblyLinearVelocity += change
					part.AssemblyAngularVelocity += pad.frame.UpVector:Cross(change) / BALL_RADIUS
					onBoost(racer)
				end
			end
		end
	end

	return extras
end

return RaceExtras
