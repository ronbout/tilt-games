--!strict
-- PROTOTYPE. Is racing five computer marbles that bump exciting, or just chaos?
-- How they drive is in PackDriver.

local DropCourse = require(script.Parent:WaitForChild("DropCourse")) :: any
local TestRoll = require(script.Parent:WaitForChild("TestRoll")) :: any
local worlds = script.Parent.Parent:WaitForChild("RollTest"):WaitForChild("Worlds")

local PackTest = {}

function PackTest.new(kit: any): any
	return TestRoll.new(kit, {
		name = "Five marbles",
		courses = {
			require(worlds:WaitForChild("Winter")) :: any,
			require(worlds:WaitForChild("Beach")) :: any,
			DropCourse,
		},
		rivals = 5,
		wider = 6, -- the same as RollTest's race
		view = { back = 24, up = 13, ahead = 12, fov = 68 },
		fastView = { back = 20, up = 9, ahead = 22, fov = 82 },
		fastFrom = 45,
		fastAt = 95,
	})
end

return PackTest
