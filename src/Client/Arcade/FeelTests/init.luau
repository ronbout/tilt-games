--!strict
-- PROTOTYPES. Plain tests of the ideas behind the new race plan, one file each. They tell the server nothing, so they
-- never show up in the real tracks' charts. Remove a test by deleting its file and its lines here.

local FeelTests = {}

-- kit: the same as RollTest's, and openMazes(). Returns { name, open, close } for each test, in the order of their buttons
function FeelTests.new(kit: any): { any }
	local lobby: any = nil
	local fromLobby = false -- whether what's open was started from the lobby, which is then where Menu goes

	local visitKit = table.clone(kit)
	function visitKit.back()
		local again = fromLobby
		kit.back()
		if again then
			lobby.open()
		end
	end
	local drop = (require(script:WaitForChild("DropTest")) :: any).new(visitKit)
	local pack = (require(script:WaitForChild("PackTest")) :: any).new(visitKit)

	local long = (require(script:WaitForChild("LongRaces")) :: any).new(visitKit)

	local function visit(test: any, startNow: boolean): () -> ()
		return function()
			lobby.close()
			fromLobby = true
			test.open(startNow)
		end
	end
	lobby = (require(script:WaitForChild("LobbyTest")) :: any).new(kit, {
		raceNow = visit(long, true),
		race = visit(long, false),
		timeRun = visit(drop, false),
		mazes = kit.openMazes,
	})

	local function fromHome(test: any): any
		return {
			name = test.name,
			close = test.close,
			open = function()
				fromLobby = false
				test.open()
			end,
		}
	end
	return {
		fromHome(drop),
		fromHome(pack),
		fromHome(long),
		(require(script:WaitForChild("WakeTest")) :: any).new(kit),
		lobby,
		(require(script:WaitForChild("DungeonTest")) :: any).new(kit),
	}
end

return FeelTests
