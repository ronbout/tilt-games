--!strict
-- Ball skins, in unlock order. stars = total stars needed.

export type Skin = { id: string, name: string, stars: number, body: Color3, stripe: Color3 }

local SkinCatalog = {}

SkinCatalog.skins = {
	{ id = "Orange", name = "Orange", stars = 0, body = Color3.fromRGB(255, 106, 0), stripe = Color3.fromRGB(255, 244, 228) },
	{ id = "Green", name = "Green", stars = 5, body = Color3.fromRGB(20, 170, 60), stripe = Color3.fromRGB(245, 240, 90) },
	{ id = "Blue", name = "Blue", stars = 12, body = Color3.fromRGB(30, 90, 240), stripe = Color3.fromRGB(255, 255, 255) },
	{ id = "Purple", name = "Purple", stars = 20, body = Color3.fromRGB(125, 40, 230), stripe = Color3.fromRGB(255, 130, 225) },
} :: { Skin }

SkinCatalog.default = SkinCatalog.skins[1]

function SkinCatalog.get(id: any): Skin?
	for _, skin in SkinCatalog.skins do
		if skin.id == id then
			return skin
		end
	end
	return nil
end

-- The skin that going from one star total to another has just unlocked, if any
function SkinCatalog.newlyUnlocked(before: number, after: number): Skin?
	local found: Skin? = nil
	for _, skin in SkinCatalog.skins do
		if skin.stars > before and skin.stars <= after then
			found = skin
		end
	end
	return found
end

return SkinCatalog
