--!strict
-- The paddle game's own screens: world cards, score and hearts during a round, and results

local PaddleRules = require(script.Parent:WaitForChild("PaddleRules")) :: any
local PaddleSettings = require(script.Parent:WaitForChild("PaddleSettings")) :: any

local GOOD, BAD = Color3.fromRGB(130, 255, 160), Color3.fromRGB(255, 150, 130)

local PaddleUI = {}

PaddleUI.HELP = {
	"<b>Keep the ball up</b>",
	"Hold your phone flat with both hands. It's your paddle! Give a small, quick lift just as the ball lands. Good timing sends it higher.",
	"",
	"<b>Aim</b>",
	"Tilt the phone. The ball bounces toward the low side. The white ring shows where it will land, and closes in as it does.",
	"",
	"<b>Bullseye</b>",
	"Land the ball in the green circle. The faint ring shows where the circle goes next, so you can aim ahead. You get a free bounce to follow it. After that, a bounce outside costs a heart, and so does losing the ball.",
	"High bounces and long streaks score more. Gold circles are worth triple. Bullseye scores earn stars and count for the Top 10.",
	"",
	"<b>Keep It Up</b>",
	"One ball, no circle. Your score is how far the ball climbs in total. It slowly speeds up!",
}

-- actions: play(worldId, mode), menu, restart, level
function PaddleUI.build(ui: any, actions: any): any
	local colors = ui.colors
	local view = {}

	-- World cards
	local cards: { [string]: { bullseye: TextButton, climb: TextButton } } = {}
	for index, world in PaddleSettings.worlds do
		local card = ui.newMenuRow(world.id, index, 126)
		card.BackgroundTransparency = 0
		card.BackgroundColor3 = colors.panel
		ui.round(card, 14)

		local stripe = Instance.new("Frame")
		stripe.Name = "Stripe"
		stripe.BackgroundColor3 = world.accent
		stripe.BorderSizePixel = 0
		stripe.Position = UDim2.fromOffset(12, 12)
		stripe.Size = UDim2.fromOffset(5, 38)
		ui.round(stripe, 3)
		stripe.Parent = card

		local name = ui.newLabel("WorldName", world.name, 20, Enum.Font.GothamBold, card)
		name.Position = UDim2.fromOffset(26, 8)
		name.Size = UDim2.new(1, -38, 0, 24)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local about = ui.newLabel("About", `{world.level}. {world.about}`, 13, Enum.Font.GothamMedium, card)
		about.Position = UDim2.fromOffset(26, 32)
		about.Size = UDim2.new(1, -38, 0, 20)
		about.TextColor3 = colors.muted
		about.TextXAlignment = Enum.TextXAlignment.Left

		local row = Instance.new("Frame")
		row.Name = "Modes"
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromOffset(12, 60)
		row.Size = UDim2.new(1, -24, 0, 56)
		row.Parent = card
		ui.newColumns(row)
		local function newMode(name: string, order: number, mode: string): TextButton
			local button = ui.newButton(name, "", row, function()
				actions.play(world.id, mode)
			end)
			button.LayoutOrder = order
			button.Size = UDim2.new(0, 60, 1, 0)
			button.RichText = true
			return button
		end
		cards[world.id] = { bullseye = newMode("Bullseye", 1, "bullseye"), climb = newMode("KeepItUp", 2, "climb") }
	end

	function view.updateMenu(save: any, canPlay: boolean)
		for _, world in PaddleSettings.worlds do
			local card = cards[world.id]
			local score, meters = save.bullseye[world.id], save.climb[world.id]
			local stars = ui.starText(PaddleRules.getStars(world, score))
			card.bullseye.Text = "<b>Bullseye</b>\n"
				.. (if not canPlay then "Phones only" elseif score then `{stars}  {score}` else stars)
			card.climb.Text = "<b>Keep It Up</b>\n"
				.. (if not canPlay then "Phones only" elseif meters then string.format("Best %.1f m", meters) else "Play")
			for _, button in { card.bullseye, card.climb } do
				button.Active = canPlay
				button.AutoButtonColor = canPlay
				button.BackgroundColor3 = if canPlay then world.accent else colors.locked
				button.TextColor3 = if canPlay then colors.white else colors.muted
			end
		end
	end

	-- During a round
	local function newLine(name: string, y: number, height: number, size: number, font: Enum.Font): TextLabel
		local line = ui.newLabel(name, "", size, font, ui.gui)
		line.Position = UDim2.fromOffset(12, y)
		line.Size = UDim2.new(1, -24, 0, height)
		line.TextStrokeTransparency = 0.35
		line.RichText = true
		ui.onlyIn(line, "paddlePlay")
		return line
	end
	local scoreLine = newLine("PaddleScore", 0, 42, 38, Enum.Font.GothamBlack)
	local detailLine = newLine("PaddleDetail", 42, 24, 18, Enum.Font.GothamBold)
	local feedbackLine = newLine("PaddleFeedback", 70, 30, 24, Enum.Font.GothamBlack)
	local timingLine = newLine("PaddleTiming", 100, 20, 15, Enum.Font.GothamBold)

	function view.setBullseye(score: number, hearts: number, streak: number)
		scoreLine.Text = tostring(score)
		local multiplier = PaddleRules.multiplier(streak)
		detailLine.Text = `<font color="#FF6B81">{string.rep("♥", hearts)}</font>`
			.. (if multiplier > 1 then `   <font color="#FFCD46">x{multiplier}</font>` else "")
	end
	function view.setClimb(meters: number, bounces: number, nextUp: any)
		scoreLine.Text = string.format("%.1f m", meters)
		detailLine.Text = `{bounces} bounces` .. (if nextUp then `   Next: {nextUp.name}` else "")
	end

	-- good: true, false, or nil for plain news
	function view.say(text: string, good: boolean?)
		feedbackLine.Text = text
		feedbackLine.TextColor3 = if good == nil then colors.white elseif good then GOOD else BAD
	end
	function view.setTiming(text: string)
		timingLine.Text = text
	end

	ui.onlyIn(
		ui.newBar("PaddlePlayBar", { { "Quit", actions.menu }, { "Restart", actions.restart }, { "Level", actions.level } }),
		"paddlePlay"
	)

	-- Results
	ui.addMessageMode("paddleResult")
	ui.onlyIn(ui.newBar("PaddleResultBar", { { "Worlds", actions.menu }, { "Again", actions.restart } }), "paddleResult")

	-- result: { world, mode, reason, score, count, previous, longest, timings, newSkin, note }
	function view.showResult(result: any)
		local world = result.world
		local isBullseye = result.mode == "bullseye"
		local lines = {
			`<b>{world.name}</b>`,
			result.reason,
			`<font size="38" color="#FFCD46"><b>{if isBullseye then result.score else string.format("%.1f m", result.score)}</b></font>`,
		}
		if isBullseye then
			table.insert(lines, `<font size="28" color="#FFCD46">{ui.starText(PaddleRules.getStars(world, result.score))}</font>`)
			table.insert(lines, `{result.count} in the circle, best streak {result.longest}`)
			local missing = world.stars[PaddleRules.getStars(world, result.score) + 1]
			if missing then
				table.insert(lines, `Next star at {missing}`)
			end
		else
			local passed = PaddleRules.landmarks(result.score)
			table.insert(lines, `{result.count} bounces`)
			if passed then
				table.insert(lines, `Higher than {passed}!`)
			end
		end
		if result.previous and result.score <= result.previous then
			table.insert(lines, if isBullseye then `Your best: {result.previous}` else string.format("Your best: %.1f m", result.previous))
		elseif result.score > 0 then
			table.insert(lines, "<b>New best!</b>")
		end
		if #result.timings > 0 then
			local total, size = 0, 0
			for _, timing in result.timings do
				total += timing
				size += math.abs(timing)
			end
			local average = total / #result.timings
			table.insert(
				lines,
				string.format(
					'<font size="14">Your lifts: %.0f ms %s on average, off by %.0f</font>',
					math.abs(average),
					if average < 0 then "early" else "late",
					size / #result.timings
				)
			)
		end
		if result.newSkin then
			table.insert(lines, `<b><font color="#FFCD46">New ball unlocked: {result.newSkin.name}!</font></b>`)
		end
		if result.note then
			table.insert(lines, `<b>{result.note}</b>`)
		end
		ui.showMessage("paddleResult", table.concat(lines, "\n"))
	end

	return view
end

return PaddleUI
