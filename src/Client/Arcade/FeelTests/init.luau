--!strict
-- PROTOTYPES. Plain tests of the ideas behind the new race plan, one file each. They tell the server nothing, so they
-- never show up in the real tracks' charts. Remove a test by deleting its file and its line here.

local FeelTests = {}

-- kit: the same as RollTest's. Returns { name, open, close } for each test, in the order of their buttons
function FeelTests.new(kit: any): { any }
	return {
		(require(script:WaitForChild("DropTest")) :: any).new(kit),
		(require(script:WaitForChild("PackTest")) :: any).new(kit),
	}
end

return FeelTests
