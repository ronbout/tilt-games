--!strict
-- Gets the phone ready to be a controller: learns its axes once per device, and waits for it to be flat.
-- Games call prepare() before starting anything, and awaitFlat() before giving the player control.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArcadeUI = require(script.Parent:WaitForChild("ArcadeUI")) :: any
local TiltInput = require(script.Parent:WaitForChild("TiltInput")) :: any
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local saveCalibration = remotes:WaitForChild("SaveCalibration") :: RemoteEvent
local reportStep = remotes:WaitForChild("ReportStep") :: RemoteEvent

local FLAT_HOLD_SECONDS = 0.7 -- how long the phone must stay flat

local PhoneSetup = {}

local saved: { [string]: { number } } = {}
local skipped = false
local firstTime = false
local afterCalibration: (() -> ())? = nil
local afterFlat: (() -> ())? = nil
local flatSince: number? = nil

-- Roblox doesn't say which device this is, so screen size stands in
local function deviceKey(): string
	local size = ArcadeUI.fullScreenSize()
	return string.format("%dx%d", math.max(size.X, size.Y), math.min(size.X, size.Y))
end

local function showStep()
	local cancelText = if firstTime then "Skip" else "Cancel"
	ArcadeUI.showCalibration(TiltInput.calibrationText(), TiltInput.calibrationButton(), cancelText)
end

local function leaveCalibration()
	local onDone = afterCalibration
	afterCalibration = nil
	if onDone then
		onDone()
	end
end

local function begin(isFirstTime: boolean, onDone: () -> ())
	firstTime = isFirstTime
	afterCalibration = onDone
	TiltInput.startCalibration()
	showStep()
end

-- Calibrations remembered from earlier visits, by device
function PhoneSetup.setSaved(calibrations: { [string]: { number } })
	saved = calibrations
end

-- What's known about how this device tilts: nine numbers, or nil if it has never been calibrated
function PhoneSetup.known(): { number }?
	return if TiltInput.needsSetup() then saved[deviceKey()] else TiltInput.exportCalibration()
end

-- Calls onPrepared once this device's axes are known, asking the player to calibrate if they never have
function PhoneSetup.prepare(onPrepared: () -> ())
	local function onReady()
		reportStep:FireServer("ready")
		onPrepared()
	end
	if not TiltInput.needsSetup() or skipped then
		onReady()
		return
	end
	local known = saved[deviceKey()]
	if known then
		TiltInput.importCalibration(known)
		onReady()
	else
		begin(true, onReady)
	end
end

-- Runs calibration because the player asked for it
function PhoneSetup.calibrate(onDone: () -> ())
	begin(false, onDone)
end

local function finishFlat(chosen: boolean)
	local onReady = afterFlat
	afterFlat = nil
	TiltInput.levelNow(chosen)
	if onReady then
		onReady()
	end
end

-- Calls onReady once the phone has been held flat for a moment, or straight away without a sensor
function PhoneSetup.awaitFlat(onReady: () -> ())
	local isFlat, lean = TiltInput.checkFlat()
	if isFlat == nil then
		afterFlat = nil
		onReady()
		return
	end
	afterFlat = onReady
	flatSince = nil
	ArcadeUI.updateFlat(isFlat, lean)
	ArcadeUI.setMode("flat")
end

-- Forgets a pending awaitFlat. Call it when leaving a round.
function PhoneSetup.cancel()
	afterFlat = nil
end

RunService.PreSimulation:Connect(function()
	if not afterFlat then
		return
	end
	local isFlat, lean = TiltInput.checkFlat()
	ArcadeUI.updateFlat(isFlat == true, lean)
	if not isFlat then
		flatSince = nil
	elseif not flatSince then
		flatSince = os.clock()
	elseif os.clock() - flatSince >= FLAT_HOLD_SECONDS then
		finishFlat(false)
	end
end)

ArcadeUI.onStartAnyway = function()
	if afterFlat then
		finishFlat(true)
	end
end
ArcadeUI.onCalibrateNext = function()
	local outcome = TiltInput.nextCalibrationStep()
	if outcome == "done" then
		leaveCalibration()
		return
	end
	if outcome == "learned" then
		saveCalibration:FireServer(deviceKey(), TiltInput.exportCalibration())
	end
	showStep()
end
ArcadeUI.onCalibrateCancel = function()
	if firstTime then
		skipped = true -- ask again next visit
	end
	leaveCalibration()
end

return PhoneSetup
