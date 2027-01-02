--!strict
-- PROTOTYPE. Does a long, steep downhill feel properly fast, and can you still steer?
-- The slope and its posts are in DropCourse.

local DropCourse = require(script.Parent:WaitForChild("DropCourse")) :: any
local TestRoll = require(script.Parent:WaitForChild("TestRoll")) :: any

local DropTest = {}

function DropTest.new(kit: any): any
	return TestRoll.new(kit, {
		name = "Big drop",
		courses = { DropCourse },
		rivals = 0,
		wider = 0,
		-- The camera sinks, comes closer and widens as the marble speeds up, which makes speed easier to feel
		view = { back = 16, up = 8, ahead = 14, fov = 68 },
		fastView = { back = 12, up = 4.5, ahead = 24, fov = 86 },
		fastFrom = 30, -- studs/s at which it starts to change, and at which it has changed completely
		fastAt = 95,
	})
end

return DropTest
