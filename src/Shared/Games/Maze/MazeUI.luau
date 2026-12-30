--!strict
-- The maze game's own screens: level cards, timer, in-game buttons and results

local MazeCatalog = require(script.Parent:WaitForChild("MazeCatalog")) :: any

local MazeUI = {}

-- actions: play(id), startRun, menu, restart, level, next
function MazeUI.build(ui: any, actions: any): any
	local colors = ui.colors
	local view = {}

	-- Level cards
	local mazeButtons: { [string]: TextButton } = {}
	local taglines: { [string]: TextLabel } = {}
	local runButton: TextButton

	for index, category in MazeCatalog.categories do
		local isLast = index == #MazeCatalog.categories
		local card = ui.newMenuRow(category.id, index, if isLast then 184 else 132)
		card.BackgroundTransparency = 0
		card.BackgroundColor3 = colors.panel
		ui.round(card, 14)

		local stripe = Instance.new("Frame")
		stripe.Name = "Stripe"
		stripe.BackgroundColor3 = category.accent
		stripe.BorderSizePixel = 0
		stripe.Position = UDim2.fromOffset(12, 14)
		stripe.Size = UDim2.fromOffset(5, 38)
		ui.round(stripe, 3)
		stripe.Parent = card

		local name = ui.newLabel("CategoryName", category.name, 20, Enum.Font.GothamBold, card)
		name.Position = UDim2.fromOffset(26, 10)
		name.Size = UDim2.new(1, -38, 0, 24)
		name.TextXAlignment = Enum.TextXAlignment.Left

		local tagline = ui.newLabel("Tagline", category.tagline, 13, Enum.Font.GothamMedium, card)
		tagline.Position = UDim2.fromOffset(26, 34)
		tagline.Size = UDim2.new(1, -38, 0, 20)
		tagline.TextColor3 = colors.muted
		tagline.TextXAlignment = Enum.TextXAlignment.Left
		taglines[category.id] = tagline

		local row = Instance.new("Frame")
		row.Name = "Mazes"
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromOffset(12, 64)
		row.Size = UDim2.new(1, -24, 0, 58)
		row.Parent = card
		ui.newColumns(row)

		for number = 1, MazeCatalog.LEVELS_PER_CATEGORY do
			local id = category.id .. number
			local button = ui.newButton(id, "", row, function()
				actions.play(id)
			end)
			button.LayoutOrder = number
			button.Size = UDim2.new(0, 60, 1, 0)
			mazeButtons[id] = button
		end

		-- The hardest category also has the ranked run through all of its mazes
		if isLast then
			runButton = ui.newButton("MeltdownRun", "", card, actions.startRun)
			runButton.Position = UDim2.fromOffset(12, 130)
			runButton.Size = UDim2.new(1, -24, 0, 44)
		end
	end

	-- In-game text and buttons
	local status = ui.newLabel("Status", "", 14, Enum.Font.GothamMedium, ui.gui)
	status.Size = UDim2.new(1, -24, 0, 22)
	status.Position = UDim2.fromOffset(12, 2)
	status.TextStrokeTransparency = 0.5
	ui.onlyIn(status, "play")

	local timerLabel = ui.newLabel("Timer", "", 22, Enum.Font.GothamBold, ui.gui)
	timerLabel.AnchorPoint = Vector2.new(0.5, 1)
	timerLabel.Position = UDim2.new(0.5, 0, 1, -62)
	timerLabel.Size = UDim2.new(1, -24, 0, 30)
	timerLabel.TextStrokeTransparency = 0.5
	ui.onlyIn(timerLabel, "play")

	local playBar = ui.newBar("PlayBar", {
		{ "Mazes", actions.menu },
		{ "Restart", actions.restart },
		{ "Level", actions.level },
	})
	ui.onlyIn(playBar, "play")
	local resultBar, resultButtons = ui.newBar("ResultBar", {
		{ "Mazes", actions.menu },
		{ "Again", actions.restart },
		{ "Next", actions.next },
	})
	ui.onlyIn(resultBar, "result")
	local nextButton = resultButtons[3]

	function view.updateMenu(best: { [string]: number }, bestRun: number?, hasMotion: boolean)
		local hardest = MazeCatalog.categories[#MazeCatalog.categories]
		local runOpen = hasMotion and MazeCatalog.isUnlocked(best, hardest.id .. 1)
		runButton.Active = runOpen
		runButton.AutoButtonColor = runOpen
		runButton.BackgroundColor3 = if runOpen then colors.gold else colors.locked
		runButton.TextColor3 = if runOpen then colors.ink else colors.muted
		runButton.Text = if not hasMotion
			then "Meltdown Run: phones and tablets only"
			elseif not runOpen then "Meltdown Run: Locked"
			elseif bestRun then string.format("Meltdown Run   Best %.2f", bestRun)
			else "Meltdown Run: race for the Top 10"
		for _, category in MazeCatalog.categories do
			local open = MazeCatalog.isUnlocked(best, category.id .. 1)
			taglines[category.id].Text = if open then category.tagline else "Finish every maze above to unlock"
			for number = 1, MazeCatalog.LEVELS_PER_CATEGORY do
				local id = category.id .. number
				local button = mazeButtons[id]
				local seconds = best[id]
				local unlocked = MazeCatalog.isUnlocked(best, id)
				button.Active = unlocked
				button.AutoButtonColor = unlocked
				button.BackgroundColor3 = if unlocked then category.accent else colors.locked
				button.TextColor3 = if unlocked then colors.white else colors.muted
				if seconds then
					local stars = ui.starText(MazeCatalog.getStars(id, seconds))
					button.Text = string.format("%d\n%s\n%.1fs", number, stars, seconds)
				elseif unlocked then
					button.Text = `{number}\nPlay`
				else
					button.Text = `{number}\nLocked`
				end
			end
		end
	end

	local levelName = ""
	function view.setLevel(level: any, inRun: boolean)
		levelName = if inRun
			then `Run {level.number}/{MazeCatalog.LEVELS_PER_CATEGORY}`
			else `{level.category.name} {level.number}`
	end

	function view.setTimer(seconds: number, falls: number)
		timerLabel.Text = string.format("%s   %.1f%s", levelName, seconds, if falls > 0 then `   Falls {falls}` else "")
	end

	function view.setStatus(text: string)
		status.Text = text
	end

	function view.showResult(result: any)
		local level = result.level
		local nextLevel = result.next
		local lines = {
			`<b>{level.category.name} {level.number}</b>`,
			`<font size="34" color="#FFCD46">{ui.starText(result.stars)}</font>`,
			string.format("%.1f seconds", result.seconds),
		}
		if result.previous then
			table.insert(
				lines,
				if result.seconds < result.previous then "New best!" else string.format("Your best: %.1f", result.previous)
			)
		end
		table.insert(lines, if result.falls == 0 then "No falls!" else `Falls: {result.falls}`)
		if not result.previous then
			if not nextLevel then
				table.insert(lines, "\n<b>You survived Total Meltdown!</b>")
			elseif nextLevel.number == 1 then
				table.insert(lines, `\n<b>{nextLevel.category.name} unlocked!</b>`)
			end
		end
		if result.newSkin then
			table.insert(lines, `\n<b><font color="#FFCD46">New ball unlocked: {result.newSkin.name}!</font></b>`)
		end
		nextButton.Visible = nextLevel ~= nil
		nextButton.BackgroundColor3 = if nextLevel then nextLevel.category.accent else colors.panel
		ui.showMessage("result", table.concat(lines, "\n"))
	end

	-- note: how the run ranked, or why it didn't count
	function view.showRunResult(total: number, falls: number, previous: number?, note: string)
		local lines = {
			"<b>Meltdown Run complete!</b>",
			string.format('<font size="38" color="#FFCD46"><b>%.2f</b></font>', total),
			if falls == 0 then "No falls!" else `Falls: {falls}`,
		}
		if previous then
			table.insert(lines, if total < previous then "New best run!" else string.format("Your best: %.2f", previous))
		end
		table.insert(lines, `\n<b>{note}</b>`)
		nextButton.Visible = false
		ui.showMessage("result", table.concat(lines, "\n"))
	end

	return view
end

return MazeUI
