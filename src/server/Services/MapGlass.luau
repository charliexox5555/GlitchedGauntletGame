--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BallisticGlass = require(Shared.Util.BallisticGlass)
local Net = require(Shared.Net)
local PlayZone = require(Shared.PlayZone)

local MapGlass = {}
local RESTORE_TRANSPARENCY = "GlassRestoreTransparency"

local function matchIdOf(pane: BasePart): string?
	local matches = Workspace:FindFirstChild("Matches")
	if not matches then
		return nil
	end
	local cur: Instance? = pane
	while cur and cur.Parent do
		if cur.Parent == matches then
			return cur.Name
		end
		cur = cur.Parent
	end
	return nil
end

function MapGlass.shatter(pane: BasePart, position: Vector3, normal: Vector3)
	if pane:GetAttribute(RESTORE_TRANSPARENCY) ~= nil then
		return
	end
	pane:SetAttribute(RESTORE_TRANSPARENCY, pane.Transparency)
	pane.Transparency = 1
	pane.CanCollide = false
	pane.CanQuery = false
	local remote = Net.unreliable("GlassShatter")
	local id = matchIdOf(pane)
	if id then
		for _, player in Players:GetPlayers() do
			if PlayZone.get(player) == "Match" and PlayZone.matchId(player) == id then
				remote:FireClient(player, position, normal, pane.CFrame, pane.Size, pane.Color)
			end
		end
	else
		remote:FireAllClients(position, normal, pane.CFrame, pane.Size, pane.Color)
	end
end

function MapGlass.reset(map: Model)
	for _, pane in CollectionService:GetTagged(BallisticGlass.TAG) do
		if pane:IsA("BasePart") and pane:IsDescendantOf(map) then
			local transparency = pane:GetAttribute(RESTORE_TRANSPARENCY)
			if typeof(transparency) == "number" then
				pane.Transparency = transparency
				pane.CanQuery = true
				pane.CanCollide = true
				pane:SetAttribute(RESTORE_TRANSPARENCY, nil)
			end
		end
	end
end

return MapGlass
