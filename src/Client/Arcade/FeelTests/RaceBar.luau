--!strict
-- A bar across the top that shows where every marble is in a long race, so a player who has fallen can see what's left to
-- win it back in. The yellow parts are the speed sections.

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local HIGH = 12

local RaceBar = {}

local function round(parent: Instance)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = parent
end

local function newBox(name: string, color: Color3, parent: Instance): Frame
	local box = Instance.new("Frame")
	box.Name = name
	box.BackgroundColor3 = color
	box.BorderSizePixel = 0
	box.Parent = parent
	return box
end

-- Returns the bar, and functions to set it up for a course and to show where the marbles are
function RaceBar.new(parent: Instance): (Frame, (any, { any }, number) -> (), ({ any }) -> ())
	local bar = newBox("RaceBar", rgb(34, 20, 84), parent)
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 10)
	bar.Size = UDim2.new(1, -70, 0, HIGH)
	round(bar)
	local edge = Instance.new("UIStroke")
	edge.Color = WHITE
	edge.Thickness = 2
	edge.Parent = bar
	local stretches: { Frame } = {}
	local dots: { [any]: Frame } = {}
	local total = 1

	local function setUp(course: any, marks: { any }, finish: number)
		for _, stretch in stretches do
			stretch:Destroy()
		end
		table.clear(stretches)
		total = finish
		for index, section in course.sections do
			if section.bank or (section.down or 0) >= 12 then
				local mark = marks[index]
				local stretch = newBox("Fast", rgb(255, 190, 40), bar)
				stretch.Position = UDim2.fromScale(mark.from / total, 0)
				stretch.Size = UDim2.fromScale(mark.long / total, 1)
				table.insert(stretches, stretch)
			end
		end
	end

	-- racers: the player's first
	local function show(racers: { any })
		for index, racer in racers do
			local dot = dots[racer]
			if not dot then
				local mine = index == 1
				dot = newBox(if mine then "Me" else "Rival", if mine then rgb(60, 150, 255) else rgb(255, 90, 110), bar)
				dot.AnchorPoint = Vector2.new(0.5, 0.5)
				dot.Size = if mine then UDim2.fromOffset(22, 22) else UDim2.fromOffset(13, 13)
				dot.ZIndex = if mine then 4 else 3
				round(dot)
				local ring = Instance.new("UIStroke")
				ring.Color = WHITE
				ring.Thickness = if mine then 3 else 1.5
				ring.Parent = dot
				dots[racer] = dot
			end
			dot.Position = UDim2.fromScale(math.clamp(racer.along / total, 0, 1), 0.5)
		end
	end

	return bar, setUp, show
end

return RaceBar
