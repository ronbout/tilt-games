--!strict
-- Starts the arcade on the player's device and hands the game a kit of shared parts.
-- A game's Client module is start(kit) -> { openMenu, close }. It may use anything in the kit and nothing else shared.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local shared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Arcade")
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local GameCatalog = require(shared:WaitForChild("GameCatalog")) :: any
local SkinCatalog = require(shared:WaitForChild("SkinCatalog")) :: any
local ArcadeUI = require(script:WaitForChild("ArcadeUI")) :: any
local Effects = require(script:WaitForChild("Effects")) :: any
local FeelTests = require(script:WaitForChild("FeelTests")) :: any -- prototypes
local JumpCourse = require(script:WaitForChild("JumpCourse")) :: any -- prototype
local LiftInput = require(script:WaitForChild("LiftInput")) :: any
local PhoneSetup = require(script:WaitForChild("PhoneSetup")) :: any
local RollingBall = require(script:WaitForChild("RollingBall")) :: any
local RollTest = require(script:WaitForChild("RollTest")) :: any -- prototype
local TiltInput = require(script:WaitForChild("TiltInput")) :: any
local TossTest = require(script:WaitForChild("TossTest")) :: any -- prototype

local getProfile = remotes:WaitForChild("GetProfile") :: RemoteFunction
local getLeaderboard = remotes:WaitForChild("GetLeaderboard") :: RemoteFunction
local selectSkin = remotes:WaitForChild("SelectSkin") :: RemoteEvent
local gameEvent = remotes:WaitForChild("GameEvent") :: RemoteEvent
local gameRequest = remotes:WaitForChild("GameRequest") :: RemoteFunction
local reportStep = remotes:WaitForChild("ReportStep") :: RemoteEvent

GuiService.TouchControlsEnabled = false
ArcadeUI.showLoading()

local ok, loadedProfile = pcall(function()
	return getProfile:InvokeServer()
end)
local profile = if ok and loadedProfile
	then loadedProfile
	else { saves = {}, skin = SkinCatalog.default.id, calibrations = {}, canSave = false }

PhoneSetup.setSaved(profile.calibrations)

local skin = SkinCatalog.get(profile.skin) or SkinCatalog.default
local balls: { any } = {}
local rivals: { any } = {}
ArcadeUI.setSkin(skin)

local function stars(): number
	return GameCatalog.totalStars(profile.saves)
end

-- What each game has told the arcade about itself, by game id
type About = { boards: { any }, firstBoard: () -> number, help: { string } }
local abouts: { [string]: About } = {}

-- The tray that rolling games share. Games that don't use it move it out of sight.
local arena = workspace:WaitForChild("Arena") :: Model
local arenaHome = arena:GetPivot()
arena.WorldPivot = arenaHome -- pinned, or adding parts to the tray would shift it
local function showTray(shown: boolean)
	arena:PivotTo(if shown then arenaHome else arenaHome - Vector3.new(0, 5000, 0))
end

-- Builds the kit for one game. Everything in it is already tied to that game's id.
local function newKit(entry: any): any
	profile.saves[entry.id] = profile.saves[entry.id] or {}
	local about: About = { boards = {}, firstBoard = function()
		return 1
	end, help = {} }
	abouts[entry.id] = about

	-- The shared UI, except that menu rows go on this game's page
	local ui = setmetatable({
		newMenuRow = function(name: string, order: number, height: number): Frame
			return ArcadeUI.newMenuRow(name, order, height, entry.id)
		end,
	}, { __index = ArcadeUI })

	local kit = {
		assets = entry.assets, -- the game's folder in ReplicatedStorage.Assets, if it has one
		save = profile.saves[entry.id], -- this player's progress; the server keeps the real copy
		ui = ui,
		effects = Effects,
		tilt = TiltInput,
		lift = LiftInput,
		phone = PhoneSetup,
		stars = stars,
		showTray = showTray, -- hide it while playing if the game doesn't use it, and always put it back
	}

	function kit.newBall(position: Vector3): any
		local ball = RollingBall.new(skin, position)
		table.insert(balls, ball)
		return ball
	end

	-- Shows the game's menu page with the star count up to date
	function kit.showMenu()
		ArcadeUI.setStars(stars(), GameCatalog.maxStars, profile.canSave)
		ArcadeUI.setPage(entry.id, entry.hint)
		ArcadeUI.setMode("menu")
	end

	-- The names of the skins earned since the star count was `before`, or nil
	function kit.newlyUnlockedSkins(before: number): string?
		return SkinCatalog.newlyUnlocked(before, stars())
	end

	-- Messages to this game's referee on the server
	function kit.send(name: string, ...: any)
		gameEvent:FireServer(entry.id, name, ...)
	end

	-- Yields. Returns nil if the server refused or couldn't be reached.
	function kit.request(name: string, ...: any): any
		local arguments = table.pack(...)
		local sent, reply = pcall(function()
			return gameRequest:InvokeServer(entry.id, name, table.unpack(arguments, 1, arguments.n))
		end)
		return if sent then reply else nil
	end

	-- What the Top 10 button shows. With several boards, each needs a short `tab` name.
	-- boards: { { id, tab, title, detail, empty, format(score) -> string, footer() -> string } }
	-- first: returns the number of the board to open on
	function kit.setBoards(boards: { any }, first: (() -> number)?)
		about.boards = boards
		about.firstBoard = first or about.firstBoard
	end

	-- What the "How to play" button shows. lines: rich text
	function kit.setHelp(lines: { string })
		about.help = lines
	end
	-- Shows it now, then carries on. For a player's first time.
	function kit.showHelp(onClose: () -> ())
		ArcadeUI.showHelp(entry.name, about.help, onClose)
	end

	return kit
end

local clients: { [string]: any } = {}
local current: any = nil -- the open game's catalog entry, or nil on the home screen

local boardShown: any = nil
local function showBoard(index: number)
	local entry = current
	if not entry then
		return
	end
	local boards = abouts[entry.id].boards
	local board = boards[index]
	local tabs = {}
	for number, other in boards do
		tabs[number] = {
			text = other.tab,
			selected = number == index,
			onPicked = function()
				showBoard(number)
			end,
		}
	end
	ArcadeUI.setBoardTabs(tabs)
	ArcadeUI.showBoard(board, nil, true)
	boardShown = board
	local received, rows = pcall(function()
		return getLeaderboard:InvokeServer(entry.id, board.id)
	end)
	if boardShown == board and ArcadeUI.isShowing("board") then
		ArcadeUI.showBoard(board, if received then rows else nil, false)
	end
end
ArcadeUI.onShowBoard = function()
	if current then
		showBoard(abouts[current.id].firstBoard())
	end
end
ArcadeUI.onShowHelp = function()
	if current then
		ArcadeUI.showHelp(current.name, abouts[current.id].help)
	end
end

ArcadeUI.onShowSkins = function()
	ArcadeUI.showSkins(stars(), GameCatalog.maxStars, skin.id)
end
ArcadeUI.onPickSkin = function(id: string)
	local picked = SkinCatalog.get(id)
	if not picked or picked == skin or stars() < picked.stars then
		return
	end
	skin = picked
	for _, ball in balls do
		ball.setSkin(skin)
	end
	ArcadeUI.setSkin(skin)
	selectSkin:FireServer(id)
	ArcadeUI.showSkins(stars(), GameCatalog.maxStars, skin.id)
end

-- Prototypes, until there are real games that use them. They play in the maze's tray.
local openHome: () -> ()
local openMazes: () -> ()
local labKit = {
	ui = ArcadeUI,
	effects = Effects,
	tilt = TiltInput,
	lift = LiftInput,
	phone = PhoneSetup,
	showTray = showTray,
	newBall = function(position: Vector3): any
		local ball = RollingBall.new(skin, position)
		table.insert(balls, ball)
		return ball
	end,
	-- A computer's ball, which doesn't change with the player's skin
	newRival = function(position: Vector3): any
		local ball = RollingBall.new(SkinCatalog.default, position, true)
		table.insert(rivals, ball)
		return ball
	end,
	-- Any skin but the player's, for a rival to wear
	otherSkin = function(): any
		local others = {}
		for _, pack in SkinCatalog.packs do
			for _, other in pack.skins do
				if other.id ~= skin.id then
					table.insert(others, other)
				end
			end
		end
		return others[math.random(#others)]
	end,
	hideBalls = function()
		for _, list in { balls, rivals } do
			for _, ball in list do
				ball.hide()
			end
		end
	end,
	back = function()
		openHome()
	end,
	openMazes = function()
		openMazes()
	end,
	-- How far the player has got in the rolling test, for analytics
	reportRoll = function(step: string, ...: any)
		reportStep:FireServer("roll", step, ...)
	end,
}
local jumpCourse = JumpCourse.new(labKit)
local rollTest = RollTest.new(labKit)
local tossTest = TossTest.new(labKit)
local feelTests = FeelTests.new(labKit)

-- The home screen: a card for each game
local setCardStars: { [string]: (number) -> () } = {}
for index, entry in GameCatalog.games do
	clients[entry.id] = require(entry.folder:WaitForChild("Client")).start(newKit(entry)) :: any
	setCardStars[entry.id] = ArcadeUI.newGameCard(entry, index, function()
		current = entry
		clients[entry.id].openMenu()
	end)
end

openHome = function()
	jumpCourse.close()
	rollTest.close()
	for _, test in feelTests do
		test.close()
	end
	if current then
		clients[current.id].close()
		current = nil
	end
	for _, entry in GameCatalog.games do
		setCardStars[entry.id](entry.starsOf(profile.saves[entry.id]))
	end
	ArcadeUI.setStars(stars(), GameCatalog.maxStars, profile.canSave)
	ArcadeUI.setPage("home", "Your phone is the controller. Pick a game!")
	ArcadeUI.setMode("menu")
end

-- The mazes' menu, for the lobby test
openMazes = function()
	openHome()
	current = GameCatalog.games[1]
	clients[current.id].openMenu()
end

-- Back to whichever menu the player came from
local function openMenu()
	if current then
		clients[current.id].openMenu()
	else
		openHome()
	end
end

-- labs: { name, open } for each button in the row
local function newLabRow(name: string, order: number, labs: { { any } })
	local row = ArcadeUI.newMenuRow(name, order, 44, "home")
	ArcadeUI.newColumns(row)
	for index, lab in labs do
		local button
		button = ArcadeUI.newButton(lab[1], lab[1], row, function()
			if LiftInput.available() then
				lab[2]()
			else
				button.Text = "Phones only"
			end
		end)
		button.LayoutOrder = index
		button.Size = UDim2.new(0, 60, 1, 0)
	end
end
newLabRow("Lab", 97, {
	{ "Roll test", rollTest.open },
	{ "Jump test", jumpCourse.open },
	{ "Lift test", tossTest.open },
})
for index = 1, #feelTests, 2 do -- two to a row
	local labs = {}
	for number = index, math.min(index + 1, #feelTests) do
		table.insert(labs, { feelTests[number].name, feelTests[number].open })
	end
	newLabRow(`FeelLab{index}`, if index == 1 then 98 else 99, labs)
end

ArcadeUI.onHome = openHome
ArcadeUI.onBack = openMenu
ArcadeUI.onCalibrate = function()
	PhoneSetup.calibrate(openMenu)
end
openHome()
