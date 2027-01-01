--!strict
-- Ball skins, in packs. stars = total stars needed. Never change an id: it's saved with the player.
-- All original designs. Don't add characters that belong to someone (no movie monsters, no cartoon animals).
--
-- A skin is a body color, a stripe that rolls with the ball, and features drawn around the face:
--   behind: sticks out from behind the ball, like ears.  onBall: on the ball, under the eyes and mouth.
--   onTop: over the eyes and mouth, like fangs.
-- A feature is { shape, x, y, width, height, color, rotation }. The ball is 1 wide, x and y run from its middle,
-- and y is down. So the ball's top is y = -0.5. Shapes: "oval", "box", "point" (a triangle pointing up).

export type Feature = { any }
export type Skin = {
	id: string,
	name: string,
	stars: number,
	body: Color3,
	stripe: Color3,
	behind: { Feature }?,
	onBall: { Feature }?,
	onTop: { Feature }?,
	oneEye: boolean?,
	eyeColor: Color3?,
}
export type Pack = { name: string, skins: { Skin } }

local SkinCatalog = {}

local rgb = Color3.fromRGB
local WHITE = rgb(255, 255, 255)
local INK = rgb(34, 24, 48)

SkinCatalog.packs = {
	{
		name = "Classics",
		skins = {
			{ id = "Orange", name = "Orange", stars = 0, body = rgb(255, 106, 0), stripe = rgb(255, 244, 228) },
			{ id = "Green", name = "Green", stars = 5, body = rgb(20, 170, 60), stripe = rgb(245, 240, 90) },
			{ id = "Blue", name = "Blue", stars = 12, body = rgb(30, 90, 240), stripe = rgb(255, 255, 255) },
			{ id = "Purple", name = "Purple", stars = 20, body = rgb(125, 40, 230), stripe = rgb(255, 130, 225) },
			-- Solid, pale and smiling. The ghost in a race is see-through, blue and has no face.
			{
				id = "Ghost",
				name = "Ghost",
				stars = 5,
				body = rgb(240, 236, 255),
				stripe = rgb(165, 130, 255),
				behind = {
					{ "oval", -0.53, 0.02, 0.26, 0.18, rgb(240, 236, 255), 35 },
					{ "oval", 0.53, 0.02, 0.26, 0.18, rgb(240, 236, 255), -35 },
					-- A flared hem. Any lower than 0.5 and the ground would cut it off
					{ "box", 0, 0.24, 1.14, 0.32, rgb(240, 236, 255) },
					{ "oval", -0.45, 0.39, 0.24, 0.22, rgb(240, 236, 255) },
					{ "oval", -0.22, 0.39, 0.24, 0.22, rgb(215, 205, 250) },
					{ "oval", 0.22, 0.39, 0.24, 0.22, rgb(215, 205, 250) },
					{ "oval", 0.45, 0.39, 0.24, 0.22, rgb(240, 236, 255) },
				},
				onBall = {
					{ "oval", -0.34, 0.15, 0.14, 0.09, rgb(255, 165, 205) },
					{ "oval", 0.34, 0.15, 0.14, 0.09, rgb(255, 165, 205) },
				},
			},
		},
	},
	{
		name = "Animals",
		skins = {
			{
				id = "Frog",
				name = "Frog",
				stars = 1,
				body = rgb(80, 205, 30),
				stripe = rgb(215, 245, 130),
				behind = {
					{ "oval", -0.23, -0.4, 0.36, 0.36, rgb(80, 205, 30) },
					{ "oval", 0.23, -0.4, 0.36, 0.36, rgb(80, 205, 30) },
				},
				onBall = {
					{ "oval", -0.33, 0.15, 0.13, 0.09, rgb(255, 150, 150) },
					{ "oval", 0.33, 0.15, 0.13, 0.09, rgb(255, 150, 150) },
				},
			},
			{
				id = "Cat",
				name = "Cat",
				stars = 3,
				body = rgb(255, 178, 60),
				stripe = rgb(255, 235, 200),
				behind = {
					{ "point", -0.32, -0.44, 0.36, 0.4, rgb(255, 178, 60), -28 },
					{ "point", 0.32, -0.44, 0.36, 0.4, rgb(255, 178, 60), 28 },
					{ "point", -0.32, -0.45, 0.2, 0.25, rgb(255, 150, 170), -28 },
					{ "point", 0.32, -0.45, 0.2, 0.25, rgb(255, 150, 170), 28 },
				},
				onBall = {
					{ "box", 0, -0.36, 0.05, 0.16, rgb(190, 100, 20) },
					{ "box", -0.11, -0.35, 0.05, 0.12, rgb(190, 100, 20), -12 },
					{ "box", 0.11, -0.35, 0.05, 0.12, rgb(190, 100, 20), 12 },
				},
				onTop = {
					{ "oval", 0, 0.1, 0.1, 0.07, rgb(240, 100, 130) },
					{ "box", -0.36, 0.13, 0.22, 0.022, INK, 8 },
					{ "box", -0.36, 0.2, 0.22, 0.022, INK, -8 },
					{ "box", 0.36, 0.13, 0.22, 0.022, INK, -8 },
					{ "box", 0.36, 0.2, 0.22, 0.022, INK, 8 },
				},
			},
			{
				id = "Panda",
				name = "Panda",
				stars = 7,
				body = rgb(248, 248, 252),
				stripe = rgb(120, 205, 110),
				behind = {
					{ "oval", -0.36, -0.38, 0.34, 0.34, INK },
					{ "oval", 0.36, -0.38, 0.34, 0.34, INK },
				},
				onBall = {
					{ "oval", -0.18, -0.06, 0.34, 0.46, INK, 25 },
					{ "oval", 0.18, -0.06, 0.34, 0.46, INK, -25 },
				},
				onTop = { { "oval", 0, 0.1, 0.12, 0.08, INK } },
			},
			{
				id = "Fox",
				name = "Fox",
				stars = 10,
				body = rgb(240, 95, 25),
				stripe = rgb(255, 225, 190),
				behind = {
					{ "point", -0.32, -0.48, 0.36, 0.5, rgb(240, 95, 25), -22 },
					{ "point", 0.32, -0.48, 0.36, 0.5, rgb(240, 95, 25), 22 },
					{ "point", -0.355, -0.59, 0.16, 0.24, INK, -22 },
					{ "point", 0.355, -0.59, 0.16, 0.24, INK, 22 },
				},
				onBall = {
					{ "oval", -0.2, 0.16, 0.38, 0.4, rgb(255, 245, 230), 30 },
					{ "oval", 0.2, 0.16, 0.38, 0.4, rgb(255, 245, 230), -30 },
				},
				onTop = { { "oval", 0, 0.11, 0.13, 0.09, INK } },
			},
			{
				id = "Shark",
				name = "Shark",
				stars = 14,
				body = rgb(60, 150, 210),
				stripe = rgb(190, 225, 245),
				behind = {
					{ "point", 0, -0.52, 0.4, 0.46, rgb(40, 115, 175) },
					{ "point", -0.52, 0.1, 0.3, 0.36, rgb(40, 115, 175), -110 },
					{ "point", 0.52, 0.1, 0.3, 0.36, rgb(40, 115, 175), 110 },
				},
				onBall = { { "oval", 0, 0.24, 0.72, 0.42, rgb(235, 246, 252) } },
				onTop = {
					{ "point", -0.11, 0.165, 0.08, 0.08, WHITE, 180 },
					{ "point", 0, 0.165, 0.08, 0.08, WHITE, 180 },
					{ "point", 0.11, 0.165, 0.08, 0.08, WHITE, 180 },
				},
			},
			{
				id = "Axolotl",
				name = "Axolotl",
				stars = 18,
				body = rgb(255, 160, 200),
				stripe = rgb(255, 215, 232),
				behind = {
					{ "oval", -0.5, -0.28, 0.42, 0.13, rgb(225, 50, 130), 35 },
					{ "oval", -0.57, -0.04, 0.42, 0.13, rgb(225, 50, 130), 5 },
					{ "oval", -0.5, 0.19, 0.42, 0.13, rgb(225, 50, 130), -25 },
					{ "oval", 0.5, -0.28, 0.42, 0.13, rgb(225, 50, 130), -35 },
					{ "oval", 0.57, -0.04, 0.42, 0.13, rgb(225, 50, 130), -5 },
					{ "oval", 0.5, 0.19, 0.42, 0.13, rgb(225, 50, 130), 25 },
				},
				onBall = {
					{ "oval", -0.33, 0.16, 0.13, 0.09, rgb(255, 105, 155) },
					{ "oval", 0.33, 0.16, 0.13, 0.09, rgb(255, 105, 155) },
				},
			},
		},
	},
	{
		name = "Monsters",
		skins = {
			{
				id = "Mummy",
				name = "Mummy",
				stars = 4,
				body = rgb(246, 242, 230),
				stripe = rgb(180, 150, 95),
				eyeColor = rgb(255, 235, 90),
				behind = {
					{ "box", 0.5, 0.3, 0.36, 0.1, rgb(246, 242, 230), 30 },
					{ "box", 0.48, 0.42, 0.26, 0.08, rgb(205, 180, 125), 55 },
				},
				onBall = {
					{ "oval", 0, -0.08, 0.84, 0.36, rgb(70, 52, 60) },
					{ "box", 0, -0.33, 0.6, 0.035, rgb(180, 150, 95), 8 },
					{ "box", 0, 0.36, 0.55, 0.035, rgb(180, 150, 95), -8 },
				},
				onTop = { { "box", 0, -0.24, 0.8, 0.12, rgb(246, 242, 230), -7 } },
			},
			{
				id = "Vampire",
				name = "Vampire",
				stars = 8,
				body = rgb(214, 196, 240),
				stripe = rgb(200, 20, 60),
				behind = {
					{ "point", -0.44, 0.05, 0.6, 0.78, rgb(190, 15, 50), -32 },
					{ "point", 0.44, 0.05, 0.6, 0.78, rgb(190, 15, 50), 32 },
				},
				onBall = {
					{ "oval", 0, -0.37, 0.64, 0.24, INK },
					{ "point", 0, -0.22, 0.24, 0.16, INK, 180 },
				},
				onTop = {
					{ "point", -0.1, 0.18, 0.08, 0.13, WHITE, 180 },
					{ "point", 0.1, 0.18, 0.08, 0.13, WHITE, 180 },
				},
			},
			{
				id = "Stitches",
				name = "Stitches",
				stars = 11,
				body = rgb(165, 135, 210),
				stripe = rgb(95, 215, 120),
				behind = {
					{ "point", -0.3, -0.45, 0.24, 0.34, INK, -30 },
					{ "point", -0.1, -0.52, 0.24, 0.34, INK, -10 },
					{ "point", 0.1, -0.52, 0.24, 0.34, INK, 10 },
					{ "point", 0.3, -0.45, 0.24, 0.34, INK, 30 },
				},
				onBall = {
					{ "oval", -0.18, -0.08, 0.38, 0.46, rgb(130, 205, 90) },
				},
				onTop = {
					{ "box", 0.3, 0.17, 0.24, 0.03, INK, -35 },
					{ "box", 0.25, 0.2, 0.03, 0.12, INK, -35 },
					{ "box", 0.35, 0.13, 0.03, 0.12, INK, -35 },
					{ "box", 0.02, -0.36, 0.26, 0.03, INK, 10 },
					{ "box", -0.04, -0.37, 0.03, 0.11, INK, 10 },
					{ "box", 0.08, -0.35, 0.03, 0.11, INK, 10 },
				},
			},
			{
				id = "Cyclops",
				name = "Cyclops",
				stars = 16,
				body = rgb(40, 190, 190),
				stripe = rgb(250, 225, 90),
				oneEye = true,
				behind = {
					{ "point", -0.33, -0.48, 0.2, 0.42, rgb(255, 240, 200), -30 },
					{ "point", 0.33, -0.48, 0.2, 0.42, rgb(255, 240, 200), 30 },
				},
				onBall = {
					{ "oval", -0.32, 0.2, 0.09, 0.09, rgb(20, 140, 150) },
					{ "oval", 0.34, 0.14, 0.07, 0.07, rgb(20, 140, 150) },
					{ "oval", 0.27, 0.27, 0.06, 0.06, rgb(20, 140, 150) },
				},
				onTop = { { "point", 0.09, 0.18, 0.08, 0.1, WHITE, 180 } },
			},
			{
				id = "Werewolf",
				name = "Werewolf",
				stars = 24,
				body = rgb(140, 100, 80),
				stripe = rgb(215, 180, 145),
				eyeColor = rgb(255, 225, 80),
				behind = {
					{ "point", -0.34, -0.46, 0.34, 0.5, rgb(95, 62, 50), -20 },
					{ "point", 0.34, -0.46, 0.34, 0.5, rgb(95, 62, 50), 20 },
					{ "point", -0.5, 0.05, 0.24, 0.24, rgb(140, 100, 80), -80 },
					{ "point", 0.5, 0.05, 0.24, 0.24, rgb(140, 100, 80), 80 },
					{ "point", -0.45, 0.25, 0.24, 0.24, rgb(140, 100, 80), -115 },
					{ "point", 0.45, 0.25, 0.24, 0.24, rgb(140, 100, 80), 115 },
				},
				onBall = {
					{ "oval", 0, 0.21, 0.54, 0.38, rgb(215, 180, 145) },
					{ "box", -0.17, -0.3, 0.26, 0.06, rgb(75, 45, 38), 18 },
					{ "box", 0.17, -0.3, 0.26, 0.06, rgb(75, 45, 38), -18 },
				},
				onTop = {
					{ "oval", 0, 0.09, 0.17, 0.1, INK },
					{ "point", -0.11, 0.18, 0.08, 0.11, WHITE, 180 },
					{ "point", 0.11, 0.18, 0.08, 0.11, WHITE, 180 },
				},
			},
			{
				id = "Stomper",
				name = "Big Stomper",
				stars = 27,
				body = rgb(0, 150, 120),
				stripe = rgb(255, 170, 40),
				behind = {
					{ "point", -0.44, -0.3, 0.26, 0.34, rgb(255, 150, 30), -56 },
					{ "point", -0.25, -0.5, 0.3, 0.42, rgb(255, 150, 30), -27 },
					{ "point", 0, -0.57, 0.34, 0.5, rgb(255, 150, 30) },
					{ "point", 0.25, -0.5, 0.3, 0.42, rgb(255, 150, 30), 27 },
					{ "point", 0.44, -0.3, 0.26, 0.34, rgb(255, 150, 30), 56 },
				},
				onBall = {
					{ "oval", 0, 0.24, 0.66, 0.38, rgb(130, 220, 160) },
					{ "box", -0.17, -0.29, 0.28, 0.07, rgb(0, 95, 85), 20 },
					{ "box", 0.17, -0.29, 0.28, 0.07, rgb(0, 95, 85), -20 },
				},
				onTop = {
					{ "oval", -0.05, 0.09, 0.04, 0.05, rgb(0, 95, 85) },
					{ "oval", 0.05, 0.09, 0.04, 0.05, rgb(0, 95, 85) },
					{ "point", -0.12, 0.17, 0.08, 0.09, WHITE, 180 },
					{ "point", -0.04, 0.17, 0.08, 0.09, WHITE, 180 },
					{ "point", 0.04, 0.17, 0.08, 0.09, WHITE, 180 },
					{ "point", 0.12, 0.17, 0.08, 0.09, WHITE, 180 },
				},
			},
		},
	},
	{
		name = "Snacks",
		skins = {
			{
				id = "Donut",
				name = "Donut",
				stars = 2,
				body = rgb(255, 120, 185),
				stripe = rgb(225, 165, 95),
				behind = { { "oval", 0, 0, 1.14, 1.14, rgb(225, 165, 95) } },
				onBall = {
					{ "box", -0.3, -0.27, 0.12, 0.045, rgb(255, 235, 90), 40 },
					{ "box", -0.06, -0.38, 0.12, 0.045, rgb(110, 220, 255), -20 },
					{ "box", 0.2, -0.34, 0.12, 0.045, WHITE, 60 },
					{ "box", 0.39, -0.12, 0.12, 0.045, rgb(140, 240, 120), 100 },
					{ "box", 0.36, 0.17, 0.12, 0.045, rgb(255, 235, 90), 30 },
					{ "box", 0.18, 0.38, 0.12, 0.045, rgb(110, 220, 255), -15 },
					{ "box", -0.12, 0.4, 0.12, 0.045, rgb(140, 240, 120), 20 },
					{ "box", -0.36, 0.2, 0.12, 0.045, WHITE, -50 },
					{ "box", -0.42, -0.04, 0.12, 0.045, rgb(110, 220, 255), 80 },
				},
			},
			{
				id = "Watermelon",
				name = "Watermelon",
				stars = 6,
				body = rgb(60, 175, 75),
				stripe = rgb(20, 105, 45),
				onBall = {
					{ "oval", 0, 0, 0.86, 0.86, rgb(225, 250, 200) },
					{ "oval", 0, 0, 0.77, 0.77, rgb(255, 85, 100) },
					{ "oval", -0.27, 0.14, 0.045, 0.08, INK, 30 },
					{ "oval", 0.27, 0.14, 0.045, 0.08, INK, -30 },
					{ "oval", -0.12, -0.31, 0.045, 0.08, INK, -20 },
					{ "oval", 0.12, -0.31, 0.045, 0.08, INK, 20 },
					{ "oval", -0.19, 0.27, 0.045, 0.08, INK, 20 },
					{ "oval", 0.19, 0.27, 0.045, 0.08, INK, -20 },
				},
			},
			{
				id = "Pizza",
				name = "Pizza",
				stars = 9,
				body = rgb(255, 205, 75),
				stripe = rgb(230, 80, 40),
				behind = { { "oval", 0, 0, 1.16, 1.16, rgb(205, 130, 60) } },
				onBall = {
					{ "oval", -0.26, -0.28, 0.19, 0.19, rgb(215, 55, 40) },
					{ "oval", 0.14, -0.36, 0.17, 0.17, rgb(215, 55, 40) },
					{ "oval", 0.37, 0.05, 0.18, 0.18, rgb(215, 55, 40) },
					{ "oval", 0.22, 0.34, 0.18, 0.18, rgb(215, 55, 40) },
					{ "oval", -0.31, 0.24, 0.2, 0.2, rgb(215, 55, 40) },
					{ "oval", -0.05, 0.4, 0.12, 0.06, rgb(70, 150, 60), 15 },
					{ "oval", -0.41, -0.03, 0.12, 0.06, rgb(70, 150, 60), 70 },
					{ "oval", 0.35, -0.2, 0.12, 0.06, rgb(70, 150, 60), 40 },
				},
			},
			{
				id = "Cupcake",
				name = "Cupcake",
				stars = 13,
				body = rgb(130, 215, 245),
				stripe = rgb(255, 250, 235),
				behind = {
					{ "oval", 0, -0.42, 0.6, 0.34, rgb(130, 215, 245) },
					{ "oval", 0, -0.55, 0.36, 0.26, rgb(175, 232, 250) },
					{ "box", 0.07, -0.8, 0.03, 0.2, rgb(90, 140, 50), 25 },
					{ "oval", 0, -0.69, 0.22, 0.22, rgb(225, 30, 60) },
					{ "oval", -0.04, -0.73, 0.06, 0.06, rgb(255, 170, 180) },
				},
				onBall = {
					{ "box", -0.25, -0.31, 0.1, 0.04, rgb(255, 110, 170), 35 },
					{ "box", 0, -0.38, 0.1, 0.04, rgb(255, 225, 80), -15 },
					{ "box", 0.25, -0.31, 0.1, 0.04, rgb(150, 90, 230), 60 },
					{ "box", 0.38, 0.03, 0.1, 0.04, rgb(255, 110, 170), 100 },
					{ "box", -0.38, 0.03, 0.1, 0.04, rgb(255, 225, 80), 70 },
					{ "box", 0.27, 0.27, 0.1, 0.04, rgb(255, 225, 80), 20 },
					{ "box", -0.27, 0.27, 0.1, 0.04, rgb(150, 90, 230), -30 },
				},
			},
			{
				id = "Avocado",
				name = "Avocado",
				stars = 17,
				body = rgb(60, 125, 50),
				stripe = rgb(35, 80, 35),
				behind = {
					{ "oval", 0, -0.42, 0.62, 0.5, rgb(60, 125, 50) },
					{ "box", 0, -0.7, 0.06, 0.16, rgb(125, 85, 45), 12 },
				},
				onBall = {
					{ "oval", 0, 0, 0.86, 0.86, rgb(215, 235, 130) },
					{ "oval", 0, 0.1, 0.62, 0.62, rgb(165, 100, 55) },
					{ "oval", -0.15, 0.3, 0.1, 0.05, rgb(200, 140, 90), 30 },
				},
			},
			{
				id = "Burger",
				name = "Burger",
				stars = 26,
				body = rgb(230, 150, 65),
				stripe = rgb(255, 205, 60),
				behind = {
					{ "oval", 0, 0.37, 1.06, 0.4, rgb(230, 150, 65) },
					{ "oval", 0, 0.26, 1.18, 0.24, rgb(110, 60, 35) },
					{ "oval", 0, 0.16, 1.24, 0.17, rgb(125, 205, 65) },
				},
				onBall = {
					{ "oval", -0.26, -0.27, 0.05, 0.08, rgb(255, 240, 205), 40 },
					{ "oval", -0.09, -0.37, 0.05, 0.08, rgb(255, 240, 205), -15 },
					{ "oval", 0.1, -0.35, 0.05, 0.08, rgb(255, 240, 205), 20 },
					{ "oval", 0.28, -0.26, 0.05, 0.08, rgb(255, 240, 205), -40 },
				},
			},
		},
	},
} :: { Pack }

SkinCatalog.default = SkinCatalog.packs[1].skins[1]

function SkinCatalog.get(id: any): Skin?
	for _, pack in SkinCatalog.packs do
		for _, skin in pack.skins do
			if skin.id == id then
				return skin
			end
		end
	end
	return nil
end

-- Which pack a skin is in, as its place in the list
function SkinCatalog.packOf(id: string): number
	for index, pack in SkinCatalog.packs do
		for _, skin in pack.skins do
			if skin.id == id then
				return index
			end
		end
	end
	return 1
end

-- The names of the skins that going from one star total to another has just unlocked, like "Frog and Donut", or nil
function SkinCatalog.newlyUnlocked(before: number, after: number): string?
	local found: { Skin } = {}
	for _, pack in SkinCatalog.packs do
		for _, skin in pack.skins do
			if skin.stars > before and skin.stars <= after then
				table.insert(found, skin)
			end
		end
	end
	if #found == 0 then
		return nil
	end
	table.sort(found, function(a, b)
		return a.stars < b.stars
	end)
	local names = {}
	for index, skin in found do
		names[index] = skin.name
	end
	local last = table.remove(names) :: string
	return if #names == 0 then last else `{table.concat(names, ", ")} and {last}`
end

return SkinCatalog
