--!strict
-- The arcade's look and shared screens: menu page, skins, top 10, calibration, flat check and messages.
-- Games add their own menu rows, bars and labels with the builders here, and say with onlyIn() which
-- modes show them. Shared modes: loading, menu, skins, board, help, calibrate, flat. Games add their own.
-- The menu has a page for the home screen and one for each game.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SkinCatalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arcade"):WaitForChild("SkinCatalog")) :: any
local BallLook = require(script.Parent:WaitForChild("BallLook")) :: any
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local MAX_WIDTH = 480
local COLORS = {
	white = Color3.new(1, 1, 1),
	muted = Color3.fromRGB(205, 194, 240),
	panel = Color3.fromRGB(52, 28, 122),
	background = Color3.fromRGB(38, 18, 92),
	locked = Color3.fromRGB(78, 56, 150),
	ink = Color3.fromRGB(30, 12, 74),
	gold = Color3.fromRGB(255, 205, 70),
	amber = Color3.fromRGB(245, 158, 40),
	green = Color3.fromRGB(76, 200, 100),
}

local function nothing() end

-- The arcade script and PhoneSetup replace these
local ArcadeUI = {
	colors = COLORS,
	onBack = nothing :: () -> (), -- to the game's menu, or home if no game is open
	onHome = nothing :: () -> (),
	onShowHelp = nothing :: () -> (),
	onShowSkins = nothing :: () -> (),
	onPickSkin = nothing :: (string) -> (),
	onShowBoard = nothing :: () -> (),
	onStartAnyway = nothing :: () -> (),
	onCalibrate = nothing :: () -> (),
	onCalibrateNext = nothing :: () -> (),
	onCalibrateCancel = nothing :: () -> (),
}

---------------------------------------------------------------- Modes

local mode = "loading"
local shownIn: { [GuiObject]: { [string]: boolean } } = {}

-- Shows an object only in the given modes
function ArcadeUI.onlyIn(object: GuiObject, ...: string)
	local modes = {}
	for _, name in { ... } do
		modes[name] = true
	end
	shownIn[object] = modes
	object.Visible = modes[mode] == true
end

function ArcadeUI.setMode(newMode: string)
	mode = newMode
	for object, modes in shownIn do
		object.Visible = modes[mode] == true
	end
end

function ArcadeUI.isShowing(name: string): boolean
	return mode == name
end

---------------------------------------------------------------- Builders

function ArcadeUI.round(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function limitWidth(parent: Instance)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(MAX_WIDTH, math.huge)
	limit.Parent = parent
end

function ArcadeUI.newLabel(name: string, text: string, size: number, font: Enum.Font, parent: Instance): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.TextColor3 = COLORS.white
	label.TextSize = size
	label.TextWrapped = true
	label.Font = font
	label.Text = text
	label.Parent = parent
	return label
end

function ArcadeUI.newButton(name: string, text: string, parent: Instance, onActivated: () -> ()): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.BackgroundColor3 = COLORS.panel
	button.TextColor3 = COLORS.white
	button.Font = Enum.Font.GothamBold
	button.TextSize = 16
	button.Text = text
	ArcadeUI.round(button, 10)
	button.Activated:Connect(onActivated)
	button.Parent = parent
	return button
end

-- Lines children up side by side, sharing the width
function ArcadeUI.newColumns(parent: Instance)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalFlex = Enum.UIFlexAlignment.Fill
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = parent
end

function ArcadeUI.starText(stars: number): string
	return string.rep("★", stars) .. string.rep("☆", 3 - stars)
end

local newLabel, newButton, round, onlyIn = ArcadeUI.newLabel, ArcadeUI.newButton, ArcadeUI.round, ArcadeUI.onlyIn

---------------------------------------------------------------- Background

-- Covers the whole screen, notch included. Also used to measure it.
local backing = Instance.new("ScreenGui")
backing.Name = "ArcadeBacking"
backing.ScreenInsets = Enum.ScreenInsets.None
backing.ResetOnSpawn = false
backing.DisplayOrder = 1

local cover = Instance.new("Frame")
cover.Name = "Cover"
cover.Size = UDim2.fromScale(1, 1)
cover.BorderSizePixel = 0
cover.BackgroundColor3 = COLORS.white -- tinted by the gradient
cover.ClipsDescendants = true
cover.Parent = backing
onlyIn(cover, "loading", "menu", "skins", "board", "help", "calibrate")

local coverGradient = Instance.new("UIGradient")
coverGradient.Rotation = 90
coverGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(92, 44, 200)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(124, 58, 214)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(62, 28, 150)),
})
coverGradient.Parent = cover

-- Slowly turning sunburst, like the game's artwork
local sunburst = Instance.new("Frame")
sunburst.Name = "Sunburst"
sunburst.AnchorPoint = Vector2.new(0.5, 0.5)
sunburst.Position = UDim2.fromScale(0.5, 0.45)
sunburst.Size = UDim2.fromOffset(2400, 2400)
sunburst.BackgroundTransparency = 1
sunburst.Parent = cover
for ray = 1, 6 do
	local beam = Instance.new("Frame")
	beam.Name = "Beam"
	beam.AnchorPoint = Vector2.new(0.5, 0.5)
	beam.Position = UDim2.fromScale(0.5, 0.5)
	beam.Size = UDim2.new(0, 90, 1, 0)
	beam.Rotation = ray * 30
	beam.BackgroundColor3 = Color3.fromRGB(190, 130, 255)
	beam.BorderSizePixel = 0
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.78),
		NumberSequenceKeypoint.new(0.5, 1),
		NumberSequenceKeypoint.new(1, 0.78),
	})
	fade.Parent = beam
	beam.Parent = sunburst
end
TweenService:Create(sunburst, TweenInfo.new(120, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), { Rotation = 360 }):Play()

local gui = Instance.new("ScreenGui")
gui.Name = "ArcadeGui"
gui.ResetOnSpawn = false
gui.DisplayOrder = 2
ArcadeUI.gui = gui

function ArcadeUI.fullScreenSize(): Vector2
	return backing.AbsoluteSize
end

---------------------------------------------------------------- Menu page

local menu = Instance.new("ScrollingFrame")
menu.Name = "Menu"
menu.Size = UDim2.fromScale(1, 1)
menu.BackgroundTransparency = 1
menu.BorderSizePixel = 0
menu.CanvasSize = UDim2.new()
menu.AutomaticCanvasSize = Enum.AutomaticSize.Y
menu.ScrollingDirection = Enum.ScrollingDirection.Y
menu.ScrollBarThickness = 4
menu.Parent = gui
onlyIn(menu, "menu")

local menuLayout = Instance.new("UIListLayout")
menuLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
menuLayout.SortOrder = Enum.SortOrder.LayoutOrder
menuLayout.Padding = UDim.new(0, 10)
menuLayout.Parent = menu

local menuPadding = Instance.new("UIPadding")
menuPadding.PaddingTop = UDim.new(0, 8)
menuPadding.PaddingBottom = UDim.new(0, 16)
menuPadding.Parent = menu

local pageRows: { [Frame]: string } = {} -- rows that only one page shows
local currentPage = ""

-- Pages use orders 1 to 99, which sit between the header and the shared buttons.
-- page: "home" or a game's id; rows without one are on every page. A game's kit fills this in.
function ArcadeUI.newMenuRow(name: string, order: number, height: number, page: string?): Frame
	local row = Instance.new("Frame")
	row.Name = name
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -24, 0, height)
	row.BackgroundTransparency = 1
	if page then
		pageRows[row] = page
		row.Visible = page == currentPage
	end
	row.Parent = menu
	limitWidth(row)
	return row
end

local header = ArcadeUI.newMenuRow("Header", -2, 114)

local logo = Instance.new("Frame")
logo.Name = "Logo"
logo.Size = UDim2.new(1, 0, 0, 64)
logo.BackgroundTransparency = 1
logo.Parent = header
local logoLayout = Instance.new("UIListLayout")
logoLayout.FillDirection = Enum.FillDirection.Horizontal
logoLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
logoLayout.VerticalAlignment = Enum.VerticalAlignment.Center
logoLayout.SortOrder = Enum.SortOrder.LayoutOrder
logoLayout.Padding = UDim.new(0, 12)
logoLayout.Parent = logo

local mascot, setMascotSkin = BallLook.newPicture("Mascot", 60, logo)
setMascotSkin(SkinCatalog.default)
mascot.LayoutOrder = 1

local function newLogoWord(text: string, order: number, top: Color3, bottom: Color3)
	local word = newLabel(text, text, 46, Enum.Font.LuckiestGuy, logo)
	word.LayoutOrder = order
	word.Rotation = -3 -- not on the whole logo: the mascot's smile can't be clipped inside a rotated frame
	word.TextWrapped = false
	word.AutomaticSize = Enum.AutomaticSize.X
	word.Size = UDim2.fromOffset(0, 52)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Parent = word
	local outline = Instance.new("UIStroke")
	outline.Color = COLORS.ink
	outline.Thickness = 4
	outline.Parent = word
end
newLogoWord("TILT", 2, Color3.fromRGB(255, 232, 80), Color3.fromRGB(255, 140, 24))
newLogoWord("GAMES", 3, COLORS.white, Color3.fromRGB(130, 220, 255))

local subtitle = newLabel("Subtitle", "", 15, Enum.Font.GothamMedium, header)
subtitle.Position = UDim2.fromOffset(0, 68)
subtitle.Size = UDim2.new(1, 0, 0, 22)
subtitle.TextColor3 = COLORS.gold
local hint = newLabel("Hint", "", 13, Enum.Font.GothamMedium, header)
hint.Position = UDim2.fromOffset(0, 92)
hint.Size = UDim2.new(1, 0, 0, 20)
hint.TextColor3 = COLORS.muted

-- On a game's page: the way home, and how to play
local navRow = ArcadeUI.newMenuRow("Nav", -1, 38)
ArcadeUI.newColumns(navRow)
local homeButton = newButton("Home", "‹  All games", navRow, function()
	ArcadeUI.onHome()
end)
homeButton.LayoutOrder = 1
homeButton.Size = UDim2.new(0, 60, 1, 0)
local helpButton = newButton("Help", "?  How to play", navRow, function()
	ArcadeUI.onShowHelp()
end)
helpButton.LayoutOrder = 2
helpButton.Size = UDim2.new(0, 60, 1, 0)

-- A big button on the home screen that opens a game. Returns a function that updates its stars.
function ArcadeUI.newGameCard(entry: any, order: number, onOpen: () -> ()): (stars: number) -> ()
	local row = ArcadeUI.newMenuRow(entry.id .. "Card", order, 104, "home")
	local card = newButton("Open", "", row, onOpen)
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = entry.accent
	round(card, 16)
	local name = newLabel("GameName", entry.name, 30, Enum.Font.LuckiestGuy, card)
	name.Position = UDim2.fromOffset(18, 14)
	name.Size = UDim2.new(1, -36, 0, 32)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local outline = Instance.new("UIStroke")
	outline.Color = COLORS.ink
	outline.Thickness = 2.5
	outline.Parent = name
	local tagline = newLabel("Tagline", entry.tagline, 14, Enum.Font.GothamBold, card)
	tagline.Position = UDim2.fromOffset(18, 48)
	tagline.Size = UDim2.new(1, -36, 0, 20)
	tagline.TextXAlignment = Enum.TextXAlignment.Left
	local tally = newLabel("Stars", "", 15, Enum.Font.GothamBold, card)
	tally.Position = UDim2.fromOffset(18, 72)
	tally.Size = UDim2.new(1, -36, 0, 20)
	tally.TextXAlignment = Enum.TextXAlignment.Left
	return function(stars: number)
		tally.Text = `★ {stars} / {entry.maxStars}`
	end
end

local extrasRow = ArcadeUI.newMenuRow("Extras", 100, 44)
ArcadeUI.newColumns(extrasRow)
local skinsButton = newButton("Skins", "Skins", extrasRow, function()
	ArcadeUI.onShowSkins()
end)
skinsButton.LayoutOrder = 1
skinsButton.Size = UDim2.new(0, 60, 1, 0)
local boardButton = newButton("Top10", "Top 10", extrasRow, function()
	ArcadeUI.onShowBoard()
end)
boardButton.LayoutOrder = 2
boardButton.Size = UDim2.new(0, 60, 1, 0)

-- Turns the menu to a page: "home" or a game's id
function ArcadeUI.setPage(page: string, hintText: string)
	if page ~= currentPage then
		menu.CanvasPosition = Vector2.zero
	end
	currentPage = page
	hint.Text = hintText
	navRow.Visible = page ~= "home"
	boardButton.Visible = page ~= "home" -- each game has its own
	for row, owner in pageRows do
		row.Visible = owner == page
	end
end

local calibrateRow = ArcadeUI.newMenuRow("CalibrateRow", 101, 32)
local calibrateButton = newButton("Calibrate", "Marble rolling the wrong way? Calibrate", calibrateRow, function()
	ArcadeUI.onCalibrate()
end)
calibrateButton.Size = UDim2.fromScale(1, 1)
calibrateButton.TextSize = 14
calibrateButton.BackgroundTransparency = 1
calibrateButton.TextColor3 = COLORS.muted

function ArcadeUI.setStars(stars: number, maxStars: number, canSave: boolean)
	subtitle.Text = `★ {stars} / {maxStars}` .. (if canSave then "" else "   Progress can't be saved right now")
end

function ArcadeUI.setSkin(skin: any)
	setMascotSkin(skin)
end

---------------------------------------------------------------- Bottom button bars

-- buttons: { { text, onActivated } } from left to right. Returns the bar and its buttons.
function ArcadeUI.newBar(name: string, buttons: { { any } }): (Frame, { TextButton })
	local bar = Instance.new("Frame")
	bar.Name = name
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -12)
	bar.Size = UDim2.new(1, -24, 0, 48)
	bar.BackgroundTransparency = 1
	bar.Parent = gui
	limitWidth(bar)
	ArcadeUI.newColumns(bar)
	local made: { TextButton } = {}
	for index, entry in buttons do
		local button = newButton(entry[1], entry[1], bar, entry[2])
		button.LayoutOrder = index
		button.Size = UDim2.new(0, 60, 1, 0)
		made[index] = button
	end
	return bar, made
end

local function goBack()
	ArcadeUI.onBack()
end

onlyIn(ArcadeUI.newBar("BackBar", { { "Back", goBack } }), "skins", "board")

---------------------------------------------------------------- Message panel

local message = newLabel("Message", "", 18, Enum.Font.GothamMedium, gui)
message.AnchorPoint = Vector2.new(0.5, 0.5)
message.Position = UDim2.fromScale(0.5, 0.4)
message.Size = UDim2.new(1, -48, 0, 260)
message.BackgroundColor3 = COLORS.background
message.BackgroundTransparency = 0.08
message.RichText = true
round(message, 14)
limitWidth(message)
onlyIn(message, "loading", "calibrate", "result")

-- Lets a game show messages in a mode of its own, so it can have its own buttons under them
function ArcadeUI.addMessageMode(name: string)
	shownIn[message][name] = true
end

-- Shows rich text in the middle of the screen. The mode must be loading, calibrate, result or one added above.
function ArcadeUI.showMessage(newMode: string, text: string)
	message.Text = text
	ArcadeUI.setMode(newMode)
end

function ArcadeUI.showLoading()
	ArcadeUI.showMessage("loading", "Loading your progress...")
end

---------------------------------------------------------------- Calibration

local calibrateBar, calibrateButtons = ArcadeUI.newBar("CalibrateBar", {
	{
		"Cancel",
		function()
			ArcadeUI.onCalibrateCancel()
		end,
	},
	{
		"Next",
		function()
			ArcadeUI.onCalibrateNext()
		end,
	},
})
onlyIn(calibrateBar, "calibrate")

function ArcadeUI.showCalibration(text: string, buttonText: string, cancelText: string)
	calibrateButtons[1].Text = cancelText
	calibrateButtons[1].Visible = buttonText ~= "Done"
	calibrateButtons[2].Text = buttonText
	ArcadeUI.showMessage("calibrate", text)
end

---------------------------------------------------------------- Flat check, with a bubble level

local LEVEL_SIZE = 130

local flatPanel = Instance.new("Frame")
flatPanel.Name = "FlatPanel"
flatPanel.AnchorPoint = Vector2.new(0.5, 0.5)
flatPanel.Position = UDim2.fromScale(0.5, 0.4)
flatPanel.Size = UDim2.new(1, -48, 0, 260)
flatPanel.BackgroundColor3 = COLORS.background
flatPanel.BackgroundTransparency = 0.08
flatPanel.Parent = gui
round(flatPanel, 14)
limitWidth(flatPanel)
onlyIn(flatPanel, "flat")

local flatTitle = newLabel("FlatTitle", "", 20, Enum.Font.GothamBold, flatPanel)
flatTitle.Position = UDim2.fromOffset(12, 16)
flatTitle.Size = UDim2.new(1, -24, 0, 26)
local flatDetail = newLabel("FlatDetail", "", 14, Enum.Font.GothamMedium, flatPanel)
flatDetail.Position = UDim2.fromOffset(16, 44)
flatDetail.Size = UDim2.new(1, -32, 0, 40)
flatDetail.TextColor3 = COLORS.muted

local function newCircle(name: string, size: number, parent: Instance): Frame
	local circle = Instance.new("Frame")
	circle.Name = name
	circle.AnchorPoint = Vector2.new(0.5, 0.5)
	circle.Position = UDim2.fromScale(0.5, 0.5)
	circle.Size = UDim2.fromOffset(size, size)
	circle.BackgroundColor3 = COLORS.panel
	round(circle, size / 2)
	circle.Parent = parent
	return circle
end

local dial = newCircle("Dial", LEVEL_SIZE, flatPanel)
dial.Position = UDim2.new(0.5, 0, 0, 96 + LEVEL_SIZE / 2)
local target = newCircle("Target", 54, dial)
target.BackgroundTransparency = 1
local targetStroke = Instance.new("UIStroke")
targetStroke.Thickness = 2
targetStroke.Color = COLORS.muted
targetStroke.Parent = target
local bubble = newCircle("Bubble", 34, dial)

onlyIn(
	ArcadeUI.newBar("FlatBar", {
		{ "Back", goBack },
		{
			"Start anyway",
			function()
				ArcadeUI.onStartAnyway()
			end,
		},
	}),
	"flat"
)

-- lean: which way the phone is tipped, length 0 to 1. Like a real level, the bubble floats uphill.
function ArcadeUI.updateFlat(isFlat: boolean, lean: Vector3)
	flatTitle.Text = if isFlat then "Perfect, hold it there" else "Your phone is tilted"
	flatDetail.Text = if isFlat
		then "Keep it flat, like a tray, with the screen facing up."
		else "Hold it flat, like a tray, with the screen facing up. Center the bubble to start."
	local reach = (LEVEL_SIZE - 34) / 2
	bubble.Position = UDim2.new(0.5, -lean.X * reach, 0.5, -lean.Z * reach)
	bubble.BackgroundColor3 = if isFlat then COLORS.green else COLORS.amber
	targetStroke.Color = if isFlat then COLORS.green else COLORS.muted
end

---------------------------------------------------------------- Skins and top 10

local function newPanel(name: string, titleText: string, height: number): (Frame, TextLabel)
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.new(0.5, 0, 0.5, -30)
	panel.Size = UDim2.new(1, -32, 0, height)
	panel.BackgroundColor3 = COLORS.background
	panel.BackgroundTransparency = 0.08
	panel.Parent = gui
	round(panel, 14)
	limitWidth(panel)
	local title = newLabel("Title", titleText, 24, Enum.Font.GothamBold, panel)
	title.Position = UDim2.fromOffset(12, 14)
	title.Size = UDim2.new(1, -24, 0, 30)
	return panel, title
end

local SKIN_COLUMNS = 3
local skinsPanel = newPanel("SkinsPanel", "Pick your marble", 412)
onlyIn(skinsPanel, "skins")
local skinsDetail = newLabel("Detail", "", 14, Enum.Font.GothamMedium, skinsPanel)
skinsDetail.Position = UDim2.fromOffset(12, 44)
skinsDetail.Size = UDim2.new(1, -24, 0, 22)
skinsDetail.TextColor3 = COLORS.gold

-- A tab for each pack, and a page of balls under it
local packTabs = Instance.new("Frame")
packTabs.Name = "Packs"
packTabs.Position = UDim2.fromOffset(10, 74)
packTabs.Size = UDim2.new(1, -20, 0, 36)
packTabs.BackgroundTransparency = 1
packTabs.Parent = skinsPanel

type Tile = { button: TextButton, caption: TextLabel, outline: UIStroke, shade: Frame }
local skinTiles: { [string]: Tile } = {}
local packViews: { { tab: TextButton, page: Frame } } = {}

local function showPack(shown: number)
	for index, view in packViews do
		view.page.Visible = index == shown
		view.tab.BackgroundColor3 = if index == shown then COLORS.gold else COLORS.panel
		view.tab.TextColor3 = if index == shown then COLORS.ink else COLORS.white
	end
end

local function newSkinTile(skin: any, index: number, page: Frame): Tile
	local column, line = (index - 1) % SKIN_COLUMNS, math.floor((index - 1) / SKIN_COLUMNS)
	local tile = newButton(skin.id, "", page, function()
		ArcadeUI.onPickSkin(skin.id)
	end)
	tile.Position = UDim2.new(column / SKIN_COLUMNS, 4, 0, line * 142)
	tile.Size = UDim2.new(1 / SKIN_COLUMNS, -8, 0, 134)
	local picture, setSkin = BallLook.newPicture("Ball", 56, tile)
	picture.AnchorPoint = Vector2.new(0.5, 0)
	picture.Position = UDim2.new(0.5, 0, 0, 27)
	setSkin(skin)
	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = COLORS.ink
	shade.BackgroundTransparency = 0.45
	shade.ZIndex = 10
	round(shade, 10)
	shade.Parent = tile
	local caption = newLabel("Caption", "", 13, Enum.Font.GothamBold, tile)
	caption.Position = UDim2.fromOffset(2, 92)
	caption.Size = UDim2.new(1, -4, 0, 36)
	caption.ZIndex = 11
	local outline = Instance.new("UIStroke")
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outline.Color = COLORS.gold
	outline.Thickness = 3
	outline.Parent = tile
	return { button = tile, caption = caption, outline = outline, shade = shade }
end

-- There are hundreds of little shapes in here, so it waits until someone looks
local function buildPacks()
	for index, pack in SkinCatalog.packs do
		local tab = newButton(pack.name, pack.name, packTabs, function()
			showPack(index)
		end)
		tab.TextSize = 13
		tab.Position = UDim2.new((index - 1) / #SkinCatalog.packs, 3, 0, 0)
		tab.Size = UDim2.new(1 / #SkinCatalog.packs, -6, 1, 0)
		local page = Instance.new("Frame")
		page.Name = pack.name .. "Page"
		page.Position = UDim2.fromOffset(9, 122)
		page.Size = UDim2.new(1, -18, 0, 280)
		page.BackgroundTransparency = 1
		page.Parent = skinsPanel
		for place, skin in pack.skins do
			skinTiles[skin.id] = newSkinTile(skin, place, page)
		end
		packViews[index] = { tab = tab, page = page }
	end
end

function ArcadeUI.showSkins(stars: number, maxStars: number, selected: string)
	if #packViews == 0 then
		buildPacks()
	end
	local unlockedCount, total = 0, 0
	for _, pack in SkinCatalog.packs do
		for _, skin in pack.skins do
			local tile = skinTiles[skin.id]
			local unlocked = stars >= skin.stars
			total += 1
			unlockedCount += if unlocked then 1 else 0
			tile.shade.Visible = not unlocked
			tile.outline.Enabled = skin.id == selected
			tile.button.AutoButtonColor = unlocked
			tile.caption.TextColor3 = if unlocked then COLORS.white else COLORS.muted
			tile.caption.Text = if skin.id == selected
				then `{skin.name}\nSelected`
				elseif unlocked then `{skin.name}\nTap to use`
				else `{skin.name}\nNeeds ★ {skin.stars}`
		end
	end
	skinsDetail.Text = `★ {stars} / {maxStars}   {unlockedCount} of {total} marbles unlocked`
	if not ArcadeUI.isShowing("skins") then
		showPack(SkinCatalog.packOf(selected))
	end
	ArcadeUI.setMode("skins")
end

local helpPanel, helpTitle = newPanel("HelpPanel", "", 470)
onlyIn(helpPanel, "help")
local helpScroller = Instance.new("ScrollingFrame") -- in case a small screen can't fit it all
helpScroller.Name = "Scroller"
helpScroller.Position = UDim2.fromOffset(18, 52)
helpScroller.Size = UDim2.new(1, -36, 1, -66)
helpScroller.BackgroundTransparency = 1
helpScroller.BorderSizePixel = 0
helpScroller.CanvasSize = UDim2.new()
helpScroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
helpScroller.ScrollingDirection = Enum.ScrollingDirection.Y
helpScroller.ScrollBarThickness = 4
helpScroller.Parent = helpPanel
local helpText = newLabel("Text", "", 15, Enum.Font.GothamMedium, helpScroller)
helpText.Size = UDim2.new(1, -8, 0, 0)
helpText.AutomaticSize = Enum.AutomaticSize.Y
helpText.RichText = true
helpText.TextXAlignment = Enum.TextXAlignment.Left
helpText.TextYAlignment = Enum.TextYAlignment.Top

local afterHelp = goBack
onlyIn(
	ArcadeUI.newBar("HelpBar", {
		{
			"Got it",
			function()
				afterHelp()
			end,
		},
	}),
	"help"
)

-- Shows how to play. onClose: what "Got it" does, if not going back to the menu
function ArcadeUI.showHelp(title: string, lines: { string }, onClose: (() -> ())?)
	helpTitle.Text = title
	helpText.Text = table.concat(lines, "\n")
	helpScroller.CanvasPosition = Vector2.zero
	afterHelp = onClose or goBack
	ArcadeUI.setMode("help")
end

local BOARD_ROWS = 10
local TAB_HEIGHT = 44
local boardPanel, boardTitle = newPanel("BoardPanel", "", 470)
onlyIn(boardPanel, "board")
local boardTabs = Instance.new("Frame")
boardTabs.Name = "Tabs"
boardTabs.AnchorPoint = Vector2.new(0, 1)
boardTabs.Position = UDim2.new(0, 12, 1, -10)
boardTabs.Size = UDim2.new(1, -24, 0, 36)
boardTabs.BackgroundTransparency = 1
boardTabs.Parent = boardPanel
ArcadeUI.newColumns(boardTabs)
local boardDetail = newLabel("Detail", "", 13, Enum.Font.GothamMedium, boardPanel)
boardDetail.Position = UDim2.fromOffset(12, 44)
boardDetail.Size = UDim2.new(1, -24, 0, 34)
boardDetail.TextColor3 = COLORS.muted
local boardRows: { { rank: TextLabel, name: TextLabel, score: TextLabel } } = {}
for index = 1, BOARD_ROWS do
	local y = 84 + (index - 1) * 33
	local function cell(name: string, x: UDim, width: UDim, align: Enum.TextXAlignment): TextLabel
		local label = newLabel(name .. index, "", 16, Enum.Font.GothamBold, boardPanel)
		label.Position = UDim2.new(x, UDim.new(0, y))
		label.Size = UDim2.new(width, UDim.new(0, 30))
		label.TextXAlignment = align
		label.TextWrapped = false
		label.TextTruncate = Enum.TextTruncate.AtEnd
		return label
	end
	boardRows[index] = {
		rank = cell("Rank", UDim.new(0, 18), UDim.new(0, 34), Enum.TextXAlignment.Left),
		name = cell("Name", UDim.new(0, 54), UDim.new(1, -150), Enum.TextXAlignment.Left),
		score = cell("Score", UDim.new(1, -98), UDim.new(0, 80), Enum.TextXAlignment.Right),
	}
end
local boardFooter = newLabel("Footer", "", 15, Enum.Font.GothamBold, boardPanel)
boardFooter.Position = UDim2.fromOffset(12, 424)
boardFooter.Size = UDim2.new(1, -24, 0, 30)
boardFooter.TextColor3 = COLORS.gold

-- For games with several Top 10s. tabs: { { text, selected, onPicked } }; none if there's only one.
function ArcadeUI.setBoardTabs(tabs: { any })
	for _, child in boardTabs:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	boardTabs.Visible = #tabs > 1
	boardPanel.Size = UDim2.new(1, -32, 0, if #tabs > 1 then 470 + TAB_HEIGHT else 470)
	if #tabs > 1 then
		for index, tab in tabs do
			local button = newButton(tab.text, tab.text, boardTabs, tab.onPicked)
			button.LayoutOrder = index
			button.Size = UDim2.new(0, 60, 1, 0)
			button.BackgroundColor3 = if tab.selected then COLORS.gold else COLORS.panel
			button.TextColor3 = if tab.selected then COLORS.ink else COLORS.white
		end
	end
end

-- board: one of those given to kit.setBoards. rows: nil if the list couldn't be read.
function ArcadeUI.showBoard(board: any, rows: { any }?, loading: boolean)
	boardTitle.Text = board.title
	boardDetail.Text = if loading
		then "Loading..."
		elseif not rows then "The leaderboard isn't available right now."
		elseif #rows == 0 then board.empty
		else board.detail
	for index, line in boardRows do
		local row = if rows then rows[index] else nil
		local color = if row and row.userId == Players.LocalPlayer.UserId then COLORS.gold else COLORS.white
		line.rank.Text = if row then tostring(index) else ""
		line.name.Text = if row then row.name else ""
		line.score.Text = if row then board.format(row.score) else ""
		line.rank.TextColor3, line.name.TextColor3, line.score.TextColor3 = color, color, color
	end
	boardFooter.Text = board.footer()
	ArcadeUI.setMode("board")
end

backing.Parent = playerGui
gui.Parent = playerGui

return ArcadeUI
