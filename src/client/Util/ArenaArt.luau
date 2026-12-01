--!strict
-- Puts the arena's pictures (Config/ArenaIcons) on its Studio-built screens. A picture that isn't made yet leaves what
-- the screen draws in its place.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(ReplicatedStorage.Shared.Config.ArenaIcons)

local ArenaArt = {}

function ArenaArt.preload()
	local ids: { string } = {}
	for _, id in Icons do
		if id ~= "" then
			table.insert(ids, id)
		end
	end
	ContentProvider:PreloadAsync(ids)
end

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

-- Replace a template's existing art while keeping its visibility and layout.
function ArenaArt.replace(image: ImageLabel, key: string, color: Color3?)
	local id = ArenaArt.id(key)
	if id ~= "" then
		image.Image = id
		if color then
			image.ImageColor3 = color
		end
	end
end

-- A crown cloned from UI.Templates.Arena.Crown, with its frame art as fallback.
function ArenaArt.crown(crown: Instance)
	local picture = crown:FindFirstChild("Picture")
	if not picture or not picture:IsA("ImageLabel") then
		return
	end
	local has = ArenaArt.set(picture, "Crown")
	if has then
		-- The PNG has a square canvas around its centered 860 × 662 silhouette.
		picture.AnchorPoint = Vector2.new(0.5, 0.5)
		picture.Position = UDim2.fromScale(0.5, 0.5)
		picture.Size = UDim2.fromScale(1024 / 860, 1024 / 662)
	end
	for _, part in crown:GetChildren() do
		if part:IsA("GuiObject") and part ~= picture then
			part.Visible = not has
		end
	end
end

return ArenaArt
