--!strict
-- The ball that replays a recording. Only a picture: it's never solid, makes no sound, and has no face, so that it
-- can't be mistaken for a real ball. It fades when it's close to the player's ball, to keep that one in sight.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RollSettings = require(script.Parent:WaitForChild("RollSettings")) :: any
local RollRecording = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arcade"):WaitForChild("RollRecording")) :: any

local DIAMETER = 3
local JUMP = 5 -- studs. A move longer than this in one frame isn't rolling

local function newPart(name: string, shape: Enum.PartType, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local RollGhost = {}

function RollGhost.new(): any
	local look = RollSettings.ghost
	local across = DIAMETER * 1.012 -- a disc a hair wider than the ball shows up as a band around it
	local body = newPart("RaceGhost", Enum.PartType.Ball, Vector3.one * DIAMETER, look.body)
	local stripe = newPart("RaceGhostStripe", Enum.PartType.Cylinder, Vector3.new(0.5, across, across), look.stripe)
	local turned = CFrame.identity -- how far it has rolled round
	local was: Vector3? = nil

	local ghost = {}

	function ghost.hide()
		body.Parent = nil
		stripe.Parent = nil
		was = nil
	end

	-- Call every frame while it should be seen. mine: where the player's ball is
	function ghost.show(recording: any, time: number, mine: Vector3)
		local position = RollRecording.positionAt(recording, time)
		local moved = if was then position - was else Vector3.zero
		was = position
		local axis = Vector3.yAxis:Cross(moved)
		if axis.Magnitude > 1e-3 and moved.Magnitude < JUMP then
			turned = CFrame.fromAxisAngle(axis.Unit, axis.Magnitude / (DIAMETER / 2)) * turned
		end
		local clear = math.clamp(((position - mine).Magnitude - look.fadeTo) / (look.fadeFrom - look.fadeTo), 0, 1)
		local transparency = look.closest + (look.faint - look.closest) * clear
		body.Transparency, stripe.Transparency = transparency, transparency
		body.CFrame = CFrame.new(position) * turned
		stripe.CFrame = body.CFrame
		body.Parent = workspace
		stripe.Parent = workspace
	end

	return ghost
end

return RollGhost
