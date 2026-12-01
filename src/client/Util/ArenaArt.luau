--!strict
-- Puts the arena's pictures (Config/ArenaIcons) on its Studio-built screens. A picture that isn't made yet leaves what
-- the screen draws in its place.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(ReplicatedStorage.Shared.Config.ArenaIcons)

local ArenaArt = {}

function ArenaArt.id(key: string): string
	return Icons[key] or ""
end

-- Shows picture `key` on `image` (hidden while there is none). True when there is one.
function ArenaArt.set(image: ImageLabel, key: string): boolean
	local id = ArenaArt.id(key)
	image.Image = id
	image.Visible = id ~= ""
	return id ~= ""
end

-- A crown (a clone of UI.Templates.Arena.Crown): the picture, else the one drawn with frames. `tint` recolours the
-- drawn one.
function ArenaArt.crown(crown: Instance)
	local picture = crown:FindFirstChild("Picture")
	if not picture or not picture:IsA("ImageLabel") then
		return
	end
	local has = ArenaArt.set(picture, "Crown")
	for _, part in crown:GetChildren() do
		if part:IsA("GuiObject") and part ~= picture then
			part.Visible = not has
		end
	end
end

return ArenaArt
