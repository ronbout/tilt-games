--!strict
-- What marbles really roll on in a leaning bend. A fast marble catches on the seams between small pieces and is thrown into
-- the air, so the bend that's seen isn't solid. Instead, each marble has its own short piece of floor and rails, without any
-- seams, which is moved along under it before every physics step.
-- Anything that rolls marbles down a track with a banked bend has to use this.

local THICK = 2
local LONG = 7 -- studs, which has to be more than a marble rolls in one frame
local RAIL_THICK = 1
local NEAR = 0.5 -- studs, for finding which way the surface runs
local AWAY = CFrame.new(0, -400, 0)
local GRIP = PhysicalProperties.new(Enum.Material.SmoothPlastic) -- the same as RollTrack's

local BankFloor = {}

local function newPart(name: string, width: number, high: number, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanQuery, part.CanTouch, part.CastShadow = false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(width, high, LONG)
	part.CFrame = AWAY
	part.CustomPhysicalProperties = GRIP
	part.Parent = parent
	return part
end

-- spots: from RollTrack. parent: what its parts go in, and are taken away with. marbles: all of them
function BankFloor.new(spots: { any }, parent: Instance, marbles: { BasePart }): any
	local sets: { [BasePart]: any } = {}
	for _, marble in marbles do
		local set = { floor = newPart("Floor", 1, THICK, parent), left = newPart("Rail", RAIL_THICK, 1, parent), right = newPart("Rail", RAIL_THICK, 1, parent), out = false }
		sets[marble] = set
		for _, other in marbles do
			if other ~= marble then
				for _, part in { set.floor, set.left, set.right } do
					local apart = Instance.new("NoCollisionConstraint")
					apart.Part0, apart.Part1 = part, other
					apart.Parent = part
				end
			end
		end
	end

	-- The track's middle line, which curves smoothly from spot to spot, and the direction to its right
	local function lineAt(index: number, past: number): (Vector3, Vector3)
		local here = spots[index]
		while past < 0 and index > 1 do
			index -= 1
			past += here.along - spots[index].along
			here = spots[index]
		end
		while index < #spots - 1 and past > spots[index + 1].along - here.along do
			past -= spots[index + 1].along - here.along
			index += 1
			here = spots[index]
		end
		local there = spots[index + 1] or here
		local gap = math.max(there.along - here.along, 0.01)
		local t = past / gap
		local t2, t3 = t * t, t * t * t
		local position = here.frame.Position * (2 * t3 - 3 * t2 + 1)
			+ here.frame.LookVector * gap * (t3 - 2 * t2 + t)
			+ there.frame.Position * (3 * t2 - 2 * t3)
			+ there.frame.LookVector * gap * (t3 - t2)
		return position, here.frame.RightVector:Lerp(there.frame.RightVector, t).Unit
	end

	local floors = {}

	-- Call for every marble before every physics step. at: the spot nearest it. solid: whether it's rolling just now
	function floors.step(marble: BasePart, at: number, solid: boolean, deltaTime: number)
		local set = sets[marble]
		local spot = spots[at]
		if not solid or not spot.bank then
			if set.out then
				set.out = false
				set.floor.CFrame, set.left.CFrame, set.right.CFrame = AWAY, AWAY, AWAY
			end
			return
		end
		set.out = true
		local offset = spot.frame:PointToObjectSpace(marble.Position)
		local moving = spot.frame:VectorToObjectSpace(marble.AssemblyLinearVelocity)
		local past = -offset.Z - moving.Z * deltaTime / 2 -- where it will be halfway through the step
		local middle, right = lineAt(at, past)
		local before, rightBefore = lineAt(at, past - NEAR)
		local after, rightAfter = lineAt(at, past + NEAR)

		-- Touches the surface exactly where a marble this far across would
		local function tangent(across: number): CFrame
			local forward = (after + rightAfter * across) - (before + rightBefore * across)
			local up = right:Cross(forward).Unit
			return CFrame.fromMatrix(middle, right, up)
		end
		local half = spot.width / 2
		if set.floor.Size.X ~= spot.width then
			set.floor.Size = Vector3.new(spot.width, THICK, LONG)
		end
		set.floor.CFrame = tangent(offset.X) * CFrame.new(0, -THICK / 2, 0)
		for _, side in { -1, 1 } do
			local rail = if side < 0 then set.left else set.right
			local high = if side < 0 then spot.bank.left else spot.bank.right
			if high then
				if rail.Size.Y ~= high + THICK then
					rail.Size = Vector3.new(RAIL_THICK, high + THICK, LONG)
				end
				rail.CFrame = tangent(side * half) * CFrame.new(side * (half + RAIL_THICK / 2), (high - THICK) / 2, 0)
			else
				rail.CFrame = AWAY
			end
		end
	end

	return floors
end

return BankFloor
