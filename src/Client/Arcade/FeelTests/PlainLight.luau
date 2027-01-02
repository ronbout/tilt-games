--!strict
-- Soft light for tests seen from above. The usual noon light glares on flat, smooth floors and bleaches their colors.

local Lighting = game:GetService("Lighting") :: any

local LIGHT = {
	ClockTime = 14.5,
	Brightness = 1.6,
	Ambient = Color3.fromRGB(120, 120, 130),
	OutdoorAmbient = Color3.fromRGB(130, 130, 140),
	EnvironmentDiffuseScale = 0,
	EnvironmentSpecularScale = 0,
} :: { [string]: any }

local PlainLight = {}

-- Returns a function that puts the light back
function PlainLight.open(): () -> ()
	local before: { [string]: any } = {}
	for name, value in LIGHT do
		before[name] = Lighting[name]
		Lighting[name] = value
	end
	local blur = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	local blurred = blur ~= nil and blur.Enabled
	if blur then
		blur.Enabled = false
	end
	return function()
		for name, value in before do
			Lighting[name] = value
		end
		if blur then
			blur.Enabled = blurred
		end
	end
end

return PlainLight
