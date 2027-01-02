--!strict
-- The dungeon's floors as drawings, lowest first, and the sums for reading them. The top of a drawing is away from the player.
-- Between cells: -- and | are walls, == is the locked gate. In a cell:
--   S start   K key   X way out   @ the blue hole to drop through   ^ stairs, which climb toward the top of the drawing
--   n e s w   a hole beside the wall on that side (north is the top)
-- Every hole upstairs must have a clear cell under it, and every walled-off part of a floor must have a way out of it.

export type Cell = { column: number, row: number, mark: string }
export type Floor = {
	number: number,
	height: number, -- of its surface
	cells: { Cell },
	wallAcross: (column: number, row: number) -> string, -- the wall along the top of a cell: "wall", "gate" or "open"
	wallDown: (column: number, row: number) -> string, -- and the one along its left
	at: (column: number, row: number) -> string, -- the cell's mark, or "" outside the maze
}

local DungeonMap = {}

DungeonMap.CELL = 7 -- studs
DungeonMap.COLUMNS, DungeonMap.ROWS = 6, 10
DungeonMap.RISE = 8 -- from one floor to the next
DungeonMap.STAIR_CELLS = 3 -- how long a staircase is
DungeonMap.HOLE = 2.6 -- a hole's width
DungeonMap.HOLE_ASIDE = 1.6 -- from the middle of its cell

local DRAWINGS = {
	{
		"+--+--+--+--+--+--+",
		"|      e |n  K    |",
		"+  +  +  +  +  +  +",
		"|w    |  |        |",
		"+--+  +  +--+--+  +",
		"|^ |  |  |w       |",
		"+  +  +  +  +--+--+",
		"|^ |  |  |        |",
		"+  +  +  +  +--+  +",
		"|^ |  |  |  |  |  |",
		"+  +  +  +  +  +--+",
		"|     |  |  |  |^ |",
		"+--+--+  +  +  +  +",
		"|   n    |w |  |^ |",
		"+  +--+  +  +  +  +",
		"|e |     |     |^ |",
		"+  +--+--+--+  +==+",
		"|  |     |  |  |  |",
		"+  +  +--+  +  +  +",
		"|      S |   s    |",
		"+--+--+--+--+--+--+",
	},
	{
		"+--+--+--+--+--+--+",
		"|        |X |   e |",
		"+  +  +--+  +--+  +",
		"|      e |  |w    |",
		"+  +  +  +  +  +  +",
		"|^ |  |  |  |  |e |",
		"+  +  +  +  +  +  +",
		"|^ |  |  |w |  |  |",
		"+  +  +  +  +  +  +",
		"|^ |e |  |  |  |  |",
		"+--+--+  +  +  +  +",
		"|     |  |     |^ |",
		"+  +  +  +  +  +  +",
		"|  |  |w |     |^ |",
		"+  +  +  +--+  +  +",
		"|  |  |  |  |  |^ |",
		"+  +  +  +  +  +--+",
		"|w |     |@ |     |",
		"+  +--+--+  +--+  +",
		"|   n       |     |",
		"+--+--+--+--+--+--+",
	},
}

-- The middle of a cell, at height 0
function DungeonMap.spot(column: number, row: number): Vector3
	local cell = DungeonMap.CELL
	return Vector3.new((column - (DungeonMap.COLUMNS + 1) / 2) * cell, 0, (row - (DungeonMap.ROWS + 1) / 2) * cell)
end

-- The cell a place is in. Can be outside the maze.
function DungeonMap.cellAt(place: Vector3): (number, number)
	local cell = DungeonMap.CELL
	return math.round(place.X / cell + (DungeonMap.COLUMNS + 1) / 2), math.round(place.Z / cell + (DungeonMap.ROWS + 1) / 2)
end

local SIDES = { n = Vector3.new(0, 0, -1), e = Vector3.new(1, 0, 0), s = Vector3.new(0, 0, 1), w = Vector3.new(-1, 0, 0) }

-- Where the hole in a cell is, at height 0, or nil if it has none
function DungeonMap.holeSpot(column: number, row: number, mark: string): Vector3?
	if mark == "@" then
		return DungeonMap.spot(column, row)
	end
	local side = SIDES[mark]
	return if side then DungeonMap.spot(column, row) + side * DungeonMap.HOLE_ASIDE else nil
end

local function read(number: number, drawing: { string }): Floor
	local function kind(text: string): string
		return if text == "=" then "gate" elseif text == " " then "open" else "wall"
	end
	local function at(column: number, row: number): string
		if column < 1 or column > DungeonMap.COLUMNS or row < 1 or row > DungeonMap.ROWS then
			return ""
		end
		return drawing[row * 2]:sub(column * 3 - 1, column * 3 - 1)
	end
	local cells = {}
	for row = 1, DungeonMap.ROWS do
		for column = 1, DungeonMap.COLUMNS do
			table.insert(cells, { column = column, row = row, mark = at(column, row) })
		end
	end
	return {
		number = number,
		height = (number - 1) * DungeonMap.RISE,
		cells = cells,
		at = at,
		wallAcross = function(column, row)
			return kind(drawing[row * 2 - 1]:sub(column * 3 - 1, column * 3 - 1))
		end,
		wallDown = function(column, row)
			return kind(drawing[row * 2]:sub(column * 3 - 2, column * 3 - 2))
		end,
	}
end

DungeonMap.floors = {} :: { Floor }
for number, drawing in DRAWINGS do
	DungeonMap.floors[number] = read(number, drawing)
end

-- The cell with a mark that appears once on a floor
function DungeonMap.find(floor: Floor, mark: string): Cell?
	for _, cell in floor.cells do
		if cell.mark == mark then
			return cell
		end
	end
	return nil
end

return DungeonMap
