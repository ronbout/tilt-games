--!strict
-- Puts a track in a place: sculpts the ground round it, sets the light, and adds the trees, animals and the rest.
-- Everything is made on this phone only, and taken away again by close(). What each place has is in Worlds.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local RollSounds = require(script.Parent:WaitForChild("RollSounds")) :: any

local CELL = 4 -- studs, the size of a terrain cell
local CHUNK = 12 -- cells
local REACH = 130 -- how far from the track the ground goes
local UNDER = 12 -- how far the ground goes down below its lowest place in a chunk, so that it never looks hollow
local STEP = 3 -- looks at every third spot when it only needs to be roughly right
local SIDE_ROOM = 11 -- how far from the track's middle the sides of scattered things stay
local SHADOW_REACH = 42 -- how far from the track things still cast shadows, which are the slowest thing to draw
local FADE = 2 -- seconds for the sounds of the place to come in
local STEPS_REACH = 90 -- studs at which an animal can't be heard running any more
local NEARBY, NEARBY_CELL = 330, 64 -- studs: only this much of the track shapes the ground at a place
local SEEN = 480 -- studs from the camera at which small things are taken away, on worlds that set `long`
local LANDMARK = 30 -- things this big are never taken away
local BUDGET = 0.005 -- seconds of work in a frame
local FLAT = Vector3.new(1, 0, 1)

local terrain = workspace.Terrain

local RollWorld = {}

local function smooth(from: number, to: number, value: number): number
	local part = math.clamp((value - from) / (to - from), 0, 1)
	return part * part * (3 - 2 * part)
end

-- world: one of the Worlds. spots, marks: from RollTrack
function RollWorld.open(world: any, spots: { any }, marks: { any }?): any
	local folder = Instance.new("Folder")
	folder.Name = "RollWorld"
	folder.Parent = workspace
	local assets = (ReplicatedStorage :: any).Assets.Roll
	local random = Random.new(world.seed)
	local open = true
	local restore: { () -> () } = {}
	local life: { (now: number, deltaTime: number, ball: Vector3) -> () } = {}

	local lowest = math.huge
	local rough: { { x: number, y: number, z: number } } = {}
	local gaps: { number } = {} -- how much each spot is over a gap, from 0 to 1
	for index, spot in spots do
		lowest = math.min(lowest, spot.frame.Y)
		if index % STEP == 1 then
			table.insert(rough, { x = spot.frame.X, y = spot.frame.Y, z = spot.frame.Z })
		end
		local count = 0
		for near = index - 3, index + 3 do
			if spots[math.clamp(near, 1, #spots)].open then
				count += 1
			end
		end
		gaps[index] = count / 7
	end
	local low = world.low(lowest)
	local shaping: { [number]: { any } } = {} -- the rough spots near each square of the map

	local function roughNear(x: number, z: number): { any }
		local cx, cz = math.floor(x / NEARBY_CELL), math.floor(z / NEARBY_CELL)
		local key = cx * 65536 + cz
		local list = shaping[key]
		if not list then
			list = {}
			local middleX, middleZ = (cx + 0.5) * NEARBY_CELL, (cz + 0.5) * NEARBY_CELL
			for index, spot in rough do
				if (spot.x - middleX) ^ 2 + (spot.z - middleZ) ^ 2 < NEARBY ^ 2 then
					table.insert(list, { x = spot.x, y = spot.y, z = spot.z, index = index })
				end
			end
			if #list == 0 then
				for index, spot in rough do
					table.insert(list, { x = spot.x, y = spot.y, z = spot.z, index = index })
				end
			end
			shaping[key] = list
		end
		return list
	end

	-- What the ground is like at a place: how high it is, how far it is from the track's middle, which side of the track
	-- it's on (1 is right), and what it's made of
	local function survey(x: number, z: number): (number, number, number, Enum.Material)
		local best, nearest = math.huge, 1
		local total, blend = 0, 0
		for _, spot in roughNear(x, z) do
			local dx, dz = spot.x - x, spot.z - z
			local away = dx * dx + dz * dz
			if away < best then
				best, nearest = away, spot.index
			end
			local weight = 1 / (away * away + 1)
			total += weight
			blend += weight * spot.y
		end
		local middle = (nearest - 1) * STEP + 1
		best = math.huge
		local at = middle
		for index = math.max(1, middle - STEP), math.min(#spots, middle + STEP) do
			local frame = spots[index].frame
			local away = (frame.X - x) ^ 2 + (frame.Z - z) ^ 2
			if away < best then
				best, at = away, index
			end
		end
		local frame = spots[at].frame
		local place = frame:PointToObjectSpace(Vector3.new(x, frame.Y, z))
		local away = math.sqrt(best)
		-- Close to the track, follow it exactly. Further off, blend between all of it.
		local level = frame.Y + (blend / total - frame.Y) * smooth(18, 50, away)
		level -= math.abs(frame.RightVector.Y) * spots[at].width / 2 -- stay under the low side of a leaning bend
		local side = if place.X < 0 then -1 else 1
		if not world.ground then
			return low, away, side, Enum.Material.Air
		end
		local height, material = world.ground(away - spots[at].width / 2, side, level, gaps[at], low, x, z)
		height += (low - UNDER / 2 - height) * smooth(REACH * 0.8, REACH, away)
		return height, away, side, material
	end

	local function breathe(since: number): number
		if os.clock() - since > BUDGET then
			RunService.Heartbeat:Wait()
			return os.clock()
		end
		return since
	end

	local sculpted: { Region3 } = {}
	local function sculptChunk(x0: number, z0: number, since: number): number
		local heights, kinds = {}, {}
		local bottom, top = math.huge, -math.huge
		for x = 1, CHUNK do
			heights[x], kinds[x] = {}, {}
			for z = 1, CHUNK do
				local height, _, _, kind = survey(x0 + (x - 0.5) * CELL, z0 + (z - 0.5) * CELL)
				heights[x][z], kinds[x][z] = height, kind
				bottom, top = math.min(bottom, height), math.max(top, height)
			end
			since = breathe(since)
			if not open then
				return since
			end
		end
		if world.sea then
			top = math.max(top, low)
		end
		local y0 = math.floor((bottom - UNDER) / CELL) * CELL
		local tall = math.ceil((top - y0) / CELL) + 1
		local solids, kindsOut, liquids = {}, {}, {}
		for x = 1, CHUNK do
			solids[x], kindsOut[x], liquids[x] = {}, {}, {}
			for y = 1, tall do
				local base = y0 + (y - 1) * CELL
				local solidRow, kindRow, liquidRow = {}, {}, {}
				for z = 1, CHUNK do
					local solid = math.clamp((heights[x][z] - base) / CELL, 0, 1)
					solidRow[z] = solid
					kindRow[z] = if solid > 0 then kinds[x][z] else Enum.Material.Air
					liquidRow[z] = if world.sea and base + CELL <= low and solid < 1 then 1 else 0
				end
				solids[x][y], kindsOut[x][y], liquids[x][y] = solidRow, kindRow, liquidRow
			end
		end
		local region = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x0 + CHUNK * CELL, y0 + tall * CELL, z0 + CHUNK * CELL))
		table.insert(sculpted, region)
		terrain:WriteVoxelChannels(region, CELL, { SolidMaterial = kindsOut, SolidOccupancy = solids, LiquidOccupancy = liquids })
		return breathe(since)
	end

	local function sculpt()
		if not world.ground then
			return
		end
		local wide = CHUNK * CELL
		local chunks = {}
		local taken: { [string]: boolean } = {}
		local around = math.ceil(REACH / wide)
		for _, spot in rough do -- in order, so the start is ready first
			local cx, cz = math.floor(spot.x / wide), math.floor(spot.z / wide)
			for x = cx - around, cx + around do
				for z = cz - around, cz + around do
					local key = `{x},{z}`
					if not taken[key] then
						taken[key] = true
						table.insert(chunks, { x = x * wide, z = z * wide })
					end
				end
			end
		end
		local since = os.clock()
		for _, chunk in chunks do
			since = sculptChunk(chunk.x, chunk.z, since)
			if not open then
				return
			end
		end
	end

	-- Things the worlds build with
	local build = { spots = spots, low = low, random = random, folder = folder, marks = marks } :: any
	local small: { { thing: MeshPart, seen: boolean } } = {} -- what's only there when the camera is near
	local looked = 0

	-- Puts a model somewhere. One with legs, like the deer, has them as children. swing: how far they swing, in radians
	local function pose(model: MeshPart, frame: CFrame, swing: number)
		model.CFrame = frame
		for _, leg in model:GetChildren() do
			local hip = leg:GetAttribute("Hip")
			if hip then
				local angle = if leg.Name == "FrontLeg" then swing else -swing
				local below = CFrame.new(0, leg:GetAttribute("Below"), 0);
				(leg :: MeshPart).CFrame = frame * CFrame.new(hip) * CFrame.Angles(angle, 0, 0) * below
			end
		end
	end

	function build.height(x: number, z: number): number
		return (survey(x, z))
	end

	build.survey = survey

	-- Legs from the open parts of the track down to the ground
	function build.legs(look: any)
		for index = 3, #spots, 4 do
			local spot = spots[index]
			local top = spot.frame.Position - Vector3.new(0, 1.9, 0)
			local tall = top.Y - survey(top.X, top.Z) + 3
			if spot.open and tall > 5 then
				for _, side in { -1, 1 } do
					local foot = spot.frame * Vector3.new(side * (spot.width / 2 - 1), 0, 0)
					local leg = Instance.new("Part")
					leg.Name = "Leg"
					leg.Shape = Enum.PartType.Cylinder
					leg.Anchored = true
					leg.CanCollide, leg.CanQuery, leg.CanTouch = false, false, false
					leg.Size = Vector3.new(tall, 1.3, 1.3)
					leg.CFrame = CFrame.new(foot.X, top.Y - tall / 2, foot.Z) * CFrame.Angles(0, 0, math.pi / 2)
					leg.Color, leg.Material = look[1], look[2]
					leg.Parent = folder
				end
			end
		end
	end

	-- Takes away scattered models that are too close to a point
	function build.clear(base: Vector3, room: number)
		for _, thing in folder:GetChildren() do
			if thing:IsA("MeshPart") and ((thing.Position - base) * FLAT).Magnitude < room then
				thing:Destroy()
			end
		end
	end

	-- Stands a model on a point, turned by some degrees. sink: how deep it sits
	function build.put(name: string, base: Vector3, turn: number, scale: number?, sink: number?): MeshPart
		local model = assets[name]:Clone() :: MeshPart
		local times = scale or 1
		model.Size *= times
		for _, leg in model:GetChildren() do
			local hip = leg:GetAttribute("Hip")
			if hip then
				(leg :: MeshPart).Size *= times
				leg:SetAttribute("Hip", hip * times)
				leg:SetAttribute("Below", leg:GetAttribute("Below") * times)
			end
		end
		local lift = (model:GetAttribute("Lift") or 0) * times -- what's under the body, for one with legs
		local stand = base + Vector3.new(0, model.Size.Y / 2 + lift - (sink or 0.4), 0)
		pose(model, CFrame.new(stand) * CFrame.Angles(0, math.rad(turn), 0), 0)
		model.Anchored = true
		model.CanCollide, model.CanQuery, model.CanTouch = false, false, false
		model.Parent = folder
		return model
	end

	-- A point on the ground beside the track. part: how far along, from 0 to 1. across: studs to the right
	function build.beside(part: number, across: number): (Vector3, CFrame)
		local frame = spots[math.clamp(math.round(part * #spots), 1, #spots)].frame
		local point = frame * Vector3.new(across, 0, 0)
		return Vector3.new(point.X, (survey(point.X, point.Z)), point.Z), frame
	end

	-- Scatters models on the ground. from, to: how far from the track's middle. fits(height, side): whether it may stand there
	function build.scatter(names: { string }, count: number, from: number, to: number, small: number, big: number, fits: any)
		local since = os.clock()
		for _ = 1, count do
			local frame = spots[random:NextInteger(1, #spots)].frame
			local side = if random:NextNumber() < 0.5 then -1 else 1
			local reach = from + (to - from) * random:NextNumber() ^ 1.5 -- more of them close by
			local point = frame * Vector3.new(side * reach, 0, 0)
			local height, away, really = survey(point.X, point.Z)
			local name, scale = names[random:NextInteger(1, #names)], random:NextNumber(small, big)
			local across = math.max(assets[name].Size.X, assets[name].Size.Z) * scale
			if away >= math.max(from, across / 2 + SIDE_ROOM) and (not fits or fits(height, really)) then
				local model = build.put(name, Vector3.new(point.X, height, point.Z), random:NextNumber(0, 360), scale, 1)
				model.CastShadow = away < SHADOW_REACH
			end
			since = breathe(since)
			if not open then
				return
			end
		end
	end

	-- Something that runs off over the ground when a ball comes near, and comes back once nobody is looking
	-- direction: along the ground. how: { near, speed, hop (how high), stride (studs in a hop), far, turn (degrees), steps (a sound) }
	function build.runner(model: MeshPart, direction: Vector3, how: any)
		local home = model.Position
		local lift = home.Y - build.height(home.X, home.Z)
		local gone = 0
		local away = CFrame.lookAt(Vector3.zero, direction) * CFrame.Angles(0, math.rad(how.turn or 0), 0)
		local still = model.CFrame.Rotation
		pose(model, model.CFrame, 0)
		local steps: AudioPlayer? = nil
		if how.steps then
			steps = RollSounds.newSound(how.steps, model, RollSounds.newSpeaker(model, STEPS_REACH), false)
		end
		table.insert(life, function(_, deltaTime, ball)
			local distance = ((ball - home) * FLAT).Magnitude
			if gone == 0 and distance > how.near then
				return
			elseif gone >= how.far then
				if distance > 160 then
					gone = 0
					pose(model, still + home, 0)
				end
				return
			end
			local hops = math.floor(gone / how.stride)
			gone += how.speed * deltaTime
			if steps and math.floor(gone / how.stride) ~= hops then
				RollSounds.replay(steps)
			end
			local point = home + direction * gone
			local part = gone / how.stride % 1
			local hop = 4 * how.hop * part * (1 - part)
			local beat = math.cos(part * 2 * math.pi) -- up at the front as it takes off, and down as it lands
			local nod = CFrame.Angles(math.cos(part * math.pi) * 0.32 * math.min(how.hop, 1), 0, 0)
			pose(model, CFrame.new(point.X, build.height(point.X, point.Z) + lift + hop, point.Z) * away * nod, -beat * 0.85)
		end)
	end

	-- Makes a model sing all the time. reach: studs at which it can't be heard any more
	function build.singer(model: MeshPart, sound: string, reach: number)
		local player = RollSounds.newSound(sound, model, RollSounds.newSpeaker(model, reach), true)
		player:Play()
		task.spawn(function()
			while open and not player.IsReady do
				task.wait(0.2)
			end
			player.TimePosition = math.random() * player.TimeLength -- so that they don't all call together
		end)
	end

	-- Makes a model call now and then. from, to: seconds between calls
	function build.caller(model: MeshPart, sound: string, reach: number, from: number, to: number)
		local player = RollSounds.newSound(sound, model, RollSounds.newSpeaker(model, reach), false)
		task.spawn(function()
			while true do
				task.wait(from + (to - from) * math.random())
				if not open then
					return
				end
				RollSounds.replay(player)
			end
		end)
	end

	-- A bird gliding round in a circle
	function build.circler(model: MeshPart, middle: Vector3, radius: number, speed: number, start: number)
		table.insert(life, function(now)
			local angle = start + now * speed / radius
			local point = middle + Vector3.new(math.cos(angle) * radius, math.sin(now * 0.7 + start) * 2, math.sin(angle) * radius)
			local ahead = Vector3.new(-math.sin(angle), math.cos(now * 0.7 + start) * 0.08, math.cos(angle))
			model.CFrame = CFrame.lookAt(point, point + ahead) * CFrame.Angles(0, 0, -0.3 + math.sin(now * 2.3 + start) * 0.12)
		end)
	end

	-- Something that moves by itself. move(now) gives where it is
	function build.mover(model: MeshPart, move: (now: number) -> CFrame)
		table.insert(life, function(now)
			model.CFrame = move(now)
		end)
	end

	-- Changes something for as long as the world is open
	local function set(thing: any, name: string, value: any)
		local before = thing[name]
		thing[name] = value
		table.insert(restore, function()
			thing[name] = before
		end)
	end
	for name, value in world.light do
		set(Lighting, name, value)
	end
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		for name, value in world.air do
			set(air, name, value)
		end
	end
	local blur = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if blur then
		set(blur, "Enabled", false)
	end
	for name, value in world.water or {} do
		set(terrain, name, value)
	end
	for material, color in world.colors do
		local before = terrain:GetMaterialColor(material)
		terrain:SetMaterialColor(material, color)
		table.insert(restore, function()
			terrain:SetMaterialColor(material, before)
		end)
	end
	local clouds = Instance.new("Clouds")
	for name, value in world.clouds do
		(clouds :: any)[name] = value
	end
	clouds.Parent = terrain

	-- Snow or anything else in the air, which stays round the camera
	local weather: Part? = nil
	if world.weather then
		local box = Instance.new("Part")
		box.Name = "Weather"
		box.Anchored = true
		box.CanCollide, box.CanQuery, box.CanTouch = false, false, false
		box.Transparency = 1
		box.Size = Vector3.new(70, 1, 70)
		local flakes = Instance.new("ParticleEmitter")
		for name, value in world.weather do
			(flakes :: any)[name] = value
		end
		flakes.EmissionDirection = Enum.NormalId.Bottom
		flakes.Parent = box
		box.Parent = folder
		weather = box
	end

	for _, sound in world.sounds.air do
		local player, setLoudness = RollSounds.newSound(sound[1], folder, nil, true)
		setLoudness(sound[2])
		local full = player.Volume
		player.Volume = 0
		player:Play()
		TweenService:Create(player, TweenInfo.new(FADE), { Volume = full }):Play()
	end

	-- What's seen past the edge of the ground
	local middle = spots[math.round(#spots / 2)].frame.Position
	local frame = CFrame.new(math.round(middle.X / CELL) * CELL, low - CELL / 2, math.round(middle.Z / CELL) * CELL)
	if world.sea then
		terrain:FillBlock(frame, Vector3.new(2000, CELL, 2000), Enum.Material.Water)
	elseif world.plain then
		local plain = Instance.new("Part")
		plain.Name = "Plain"
		plain.Anchored = true
		plain.CanQuery, plain.CanTouch, plain.CastShadow = false, false, false
		plain.Size = Vector3.new(2048, CELL, 2048)
		plain.CFrame = frame - Vector3.new(0, 3, 0)
		plain.Color, plain.Material = world.plain[1], world.plain[2]
		plain.Parent = folder
	end

	local ready = false
	task.spawn(function()
		sculpt()
		if open then
			world.fill(build)
			if open and world.long then
				for _, thing in folder:GetChildren() do
					if thing:IsA("MeshPart") and math.max(thing.Size.X, thing.Size.Y, thing.Size.Z) < LANDMARK then
						table.insert(small, { thing = thing, seen = true })
					end
				end
			end
			ready = true
		end
	end)

	return {
		sea = if world.sea then low else nil, -- how high the water is
		isReady = function(): boolean
			return ready
		end,
		-- Every frame. ball: where the player's ball is
		update = function(deltaTime: number, ball: Vector3, camera: CFrame)
			if weather then
				local ahead = (camera.LookVector * FLAT).Unit
				weather.CFrame = CFrame.new(camera.Position + ahead * 28 + Vector3.new(0, 16, 0))
			end
			for _ = 1, math.ceil(#small / 20) do -- looks at all of them about three times a second
				looked = looked % #small + 1
				local item = small[looked]
				local seen = ((item.thing.Position - camera.Position) * FLAT).Magnitude < SEEN
				if seen ~= item.seen then
					item.seen = seen
					item.thing.Parent = if seen then folder else nil
				end
			end
			local now = os.clock()
			for _, live in life do
				live(now, deltaTime, ball)
			end
		end,
		close = function()
			open = false
			folder:Destroy()
			for _, item in small do
				item.thing:Destroy()
			end
			clouds:Destroy()
			for _, undo in restore do
				undo()
			end
			terrain:Clear() -- the arcade's own places don't use any
		end,
	}
end

return RollWorld
