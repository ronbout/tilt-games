--!strict
-- Starts the arcade on the player's device and hands the game a kit of shared parts.
-- A game's Client module is start(kit) -> { openMenu }. It may use anything in the kit and nothing else shared.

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
local JumpCourse = require(script:WaitForChild("JumpCourse")) :: any -- prototype
local LiftInput = require(script:WaitForChild("LiftInput")) :: any
local PaddleTest = require(script:WaitForChild("PaddleTest")) :: any -- prototype
local PhoneSetup = require(script:WaitForChild("PhoneSetup")) :: any
local RollingBall = require(script:WaitForChild("RollingBall")) :: any
local TiltInput = require(script:WaitForChild("TiltInput")) :: any
local TossTest = require(script:WaitForChild("TossTest")) :: any -- prototype

local getProfile = remotes:WaitForChild("GetProfile") :: RemoteFunction
local getLeaderboard = remotes:WaitForChild("GetLeaderboard") :: RemoteFunction
local selectSkin = remotes:WaitForChild("SelectSkin") :: RemoteEvent
local gameEvent = remotes:WaitForChild("GameEvent") :: RemoteEvent
local gameRequest = remotes:WaitForChild("GameRequest") :: RemoteFunction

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
ArcadeUI.setSkin(skin)

local function stars(): number
	return GameCatalog.totalStars(profile.saves)
end

-- Builds the kit for one game. Everything in it is already tied to that game's id.
local function newKit(entry: any): any
	profile.saves[entry.id] = profile.saves[entry.id] or {}
	local kit = {
		assets = entry.assets, -- the game's folder in ReplicatedStorage.Assets, if it has one
		save = profile.saves[entry.id], -- this player's progress; the server keeps the real copy
		ui = ArcadeUI,
		effects = Effects,
		tilt = TiltInput,
		phone = PhoneSetup,
		stars = stars,
	}

	function kit.newBall(position: Vector3): any
		local ball = RollingBall.new(skin, position)
		table.insert(balls, ball)
		return ball
	end

	-- Shows the game's menu page with the star count up to date
	function kit.showMenu()
		ArcadeUI.setStars(stars(), GameCatalog.maxStars, profile.canSave)
		ArcadeUI.setMode("menu")
	end

	-- The skin earned since the star count was `before`, if any
	function kit.newlyUnlockedSkin(before: number): any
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

	-- What the Top 10 button shows.
	-- board: { id, title, detail, empty, format(score) -> string, footer() -> string }
	function kit.setBoard(board: any)
		ArcadeUI.onShowBoard = function()
			ArcadeUI.showBoard(board, nil, true)
			local received, rows = pcall(function()
				return getLeaderboard:InvokeServer(entry.id, board.id)
			end)
			if ArcadeUI.isShowing("board") then
				ArcadeUI.showBoard(board, if received then rows else nil, false)
			end
		end
	end

	return kit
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

-- With one game there is nothing to choose, so open it. A second game needs a home screen here.
local entry = GameCatalog.games[1]
local running = require(entry.folder:WaitForChild("Client")).start(newKit(entry)) :: any

-- Prototypes, until there are real games that use them
local labKit = {
	ui = ArcadeUI,
	effects = Effects,
	tilt = TiltInput,
	lift = LiftInput,
	phone = PhoneSetup,
	newBall = function(position: Vector3): any
		local ball = RollingBall.new(skin, position)
		table.insert(balls, ball)
		return ball
	end,
	hideBalls = function()
		for _, ball in balls do
			ball.hide()
		end
	end,
	back = running.openMenu,
}
local jumpCourse = JumpCourse.new(labKit)
local paddleTest = PaddleTest.new(labKit)
local labRow = ArcadeUI.newMenuRow("Lab", 99, 44)
ArcadeUI.newColumns(labRow)
local labs = {
	{ "Paddle test", paddleTest.open },
	{ "Jump test", jumpCourse.open },
	{ "Lift test", TossTest.new(labKit).open },
}
for index, lab in labs do
	local button
	button = ArcadeUI.newButton(lab[1], lab[1], labRow, function()
		if LiftInput.available() then
			lab[2]()
		else
			button.Text = "Phones only"
		end
	end)
	button.LayoutOrder = index
	button.Size = UDim2.new(0, 60, 1, 0)
end

ArcadeUI.onBack = function()
	jumpCourse.close()
	paddleTest.close()
	running.openMenu()
end
ArcadeUI.onCalibrate = function()
	PhoneSetup.calibrate(running.openMenu)
end
running.openMenu()
