--!strict
-- PROTOTYPE. Is a race that's three or four times as long a better one, with time to fall, come back and win?
-- Five courses, from easy to hard, each in Courses. They're raced against five computer marbles.

local TestRoll = require(script.Parent:WaitForChild("TestRoll")) :: any
local courses = script.Parent:WaitForChild("Courses")

local LongRaces = {}

function LongRaces.new(kit: any): any
	local list = {}
	for index, name in { "SunnyCove", "RedCanyon", "FrostyPeaks", "SkyKingdom", "DragonVolcano" } do
		list[index] = require(courses:WaitForChild(name)) :: any
	end
	return TestRoll.new(kit, {
		name = "Long races",
		courses = list,
		rivals = 5,
		wider = 6,
		bar = true, -- shows how far along everyone is
		view = { back = 22, up = 11, ahead = 14, fov = 70 },
		fastView = { back = 17, up = 7.5, ahead = 24, fov = 86 },
		fastFrom = 40,
		fastAt = 95,
	})
end

return LongRaces
