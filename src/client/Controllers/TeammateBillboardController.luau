--!strict
-- Local teammate markers and depth-tested team colors in Arena team deathmatch.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local SettingsApply = require(ReplicatedStorage.Shared.SettingsApply)

local Shared = ReplicatedStorage.Shared
local ArenaConfig = require(Shared.Config.Arena)
local Combat = require(Shared.Config.Combat)
local Fighters = require(Shared.Util.Fighters)
local Health = require(Shared.Health)
local MatchState = require(Shared.MatchState)
local Smoke = require(Shared.Mods.Blocks.Smoke)
local StatusEffects = require(Shared.Config.StatusEffects)
local Teams = require(Shared.Mods.Teams)
local Theme = require(Shared.Config.Theme)

local ArenaState = require(script.Parent.Parent.Util.ArenaState)
local PlayerTags = require(script.Parent.Parent.Util.PlayerTags)
local Ui = require(script.Parent.Parent.Util.Ui)

local TeammateBillboardController = {}
local player = Players.LocalPlayer
local colors = Theme.COLORS
local FALLBACK = "rbxassetid://119185654291939"
local dispose: (() -> ())?

type Marker = {
	gui: BillboardGui,
	portrait: ImageLabel,
	health: Frame,
	shield: Frame,
}

local function createMarker(playerGui: PlayerGui, head: BasePart): Marker
	local gui: BillboardGui = Ui.make("BillboardGui", {
		Name = "TeammateBillboard",
		Adornee = head,
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = 140,
		Size = UDim2.fromOffset(54, 43),
		StudsOffsetWorldSpace = Vector3.new(0, 1.6, 0),
		Enabled = false,
	}, playerGui)
	local badge = Ui.cut(gui, {
		Position = UDim2.new(0.5, 0, 0, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(30, 30),
	}, { corner = 5, color = colors.panel, line = colors.ally })
	local portrait = Ui.make("ImageLabel", {
		Name = "Portrait",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.new(1, -6, 1, -6),
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = 2,
	}, badge)
	local track = Ui.make("Frame", {
		Name = "Vitals",
		Position = UDim2.fromOffset(0, 32),
		Size = UDim2.fromOffset(54, 11),
		BackgroundColor3 = colors.panel,
		BorderSizePixel = 0,
	}, gui)
	local health = Ui.make("Frame", {
		Name = "Health",
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.fromOffset(50, 5),
		BackgroundColor3 = colors.ally,
		BorderSizePixel = 0,
	}, track)
	local shield = Ui.make("Frame", {
		Name = "Shield",
		Position = UDim2.fromOffset(2, 8),
		Size = UDim2.fromOffset(0, 1),
		BackgroundColor3 = colors.text,
		BorderSizePixel = 0,
	}, track)
	return { gui = gui, portrait = portrait, health = health, shield = shield }
end

local function createAllyMarker(playerGui: PlayerGui, head: BasePart): BillboardGui
	local gui: BillboardGui = Ui.make("BillboardGui", {
		Name = "ArenaAllyMarker",
		Adornee = head,
		AlwaysOnTop = false,
		LightInfluence = 0,
		MaxDistance = ArenaConfig.TEAM.allyMarkerDistance,
		Size = UDim2.fromOffset(20, 14),
		StudsOffsetWorldSpace = Vector3.new(0, 1.45, 0),
	}, playerGui)
	for _, direction in { -1, 1 } do
		local bar: Frame = Ui.make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, direction * 4, 0.5, 0),
			Size = UDim2.fromOffset(11, 3),
			Rotation = -direction * 33,
			BackgroundColor3 = ArenaConfig.TEAM.allyColor,
			BorderSizePixel = 0,
		}, gui)
		Ui.make("UIStroke", { Color = colors.panel, Thickness = 1 }, bar)
	end
	return gui
end

function TeammateBillboardController.stop()
	if dispose then
		dispose()
		dispose = nil
	end
end

function TeammateBillboardController.start()
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	local markers: { [Model]: Marker } = {}
	local outlines: { [Model]: Highlight } = {}
	local allyMarkers: { [Model]: BillboardGui } = {}
	local outlineFolder: Folder? = nil
	local running = true
	dispose = function()
		running = false
		for _, marker in markers do
			marker.gui:Destroy()
		end
		for _, marker in allyMarkers do
			marker:Destroy()
		end
		if outlineFolder then
			outlineFolder:Destroy()
		end
	end
	while running do
		local phase = MatchState.phase()
		local body = player.Character
		local arena = ArenaState.on()
		local teamDeathmatch = arena and ArenaState.teams()
		local ownTeam = if teamDeathmatch then Teams.of(player) else nil
		local camera = workspace.CurrentCamera
		local seen: { [Model]: boolean } = {}
		local seenAllies: { [Model]: boolean } = {}
		if
			(not arena or teamDeathmatch)
			and (phase == "Countdown" or phase == "Live" or phase == "SuddenDeath")
			and Health.isAlive(body)
		then
			local blindUntil = body and StateValues.get(body, StatusEffects.blinded.attribute)
			local blinded = typeof(blindUntil) == "number"
				and blindUntil > workspace:GetServerTimeNow()
			local visible = not blinded and SettingsApply.get("hideTeammateTags") ~= true
			for _, fighter in Fighters.all(player) do
				local humanoid = Health.humanoid(fighter.body)
				if not humanoid or not Health.isAlive(humanoid) then
					continue
				end
				local ally = Teams.isAlly(player, fighter.holder)
				if teamDeathmatch then
					local otherTeam = Teams.of(fighter.holder)
					local head = fighter.body:FindFirstChild("Head")
					if
						not blinded
						and ownTeam ~= nil
						and otherTeam ~= nil
						and camera
						and head
						and head:IsA("BasePart")
						and not Smoke.blocks(camera.CFrame.Position, head.Position)
					then
						seen[fighter.body] = true
						local outline = outlines[fighter.body]
						if not outline then
							if not outlineFolder then
								outlineFolder = Instance.new("Folder")
								outlineFolder.Name = "ArenaTeamOutlines"
								outlineFolder.Parent = workspace
							end
							outline = Instance.new("Highlight")
							outline.Name = "TeamOutline"
							outline.Adornee = fighter.body
							outline.DepthMode = Enum.HighlightDepthMode.Occluded
							outline.Parent = outlineFolder
							outlines[fighter.body] = outline
						end
						local team = ArenaConfig.TEAM
						local color = if ally then team.allyColor else team.enemyColor
						if outline.OutlineColor ~= color then
							outline.FillColor = color
							outline.OutlineColor = color
							outline.FillTransparency = if ally
								then team.allyFillTransparency
								else team.enemyFillTransparency
							outline.OutlineTransparency = if ally
								then team.allyOutlineTransparency
								else team.enemyOutlineTransparency
						end
						if ally and visible then
							seenAllies[fighter.body] = true
							if not allyMarkers[fighter.body] then
								allyMarkers[fighter.body] = createAllyMarker(playerGui, head)
							end
						end
					end
					continue
				end
				if not ally then
					continue
				end
				local head = fighter.body:FindFirstChild("Head")
				if not (head and head:IsA("BasePart")) then
					continue
				end
				seen[fighter.body] = true
				local marker = markers[fighter.body]
				if not marker then
					marker = createMarker(playerGui, head)
					markers[fighter.body] = marker
				end
				local holder = fighter.holder
				local userId = if holder:IsA("Player")
					then holder.UserId
					else StateValues.get(holder, "PortraitUserId")
				PlayerTags.loadHeadshot(marker.portrait, userId, FALLBACK)
				local shield = StateValues.get(humanoid, Combat.SHIELD_ATTRIBUTE)
				local shieldRatio = if typeof(shield) == "number"
					then math.clamp(shield / Combat.MAX_SHIELD, 0, 1)
					else 0
				local healthWidth =
					math.round(50 * math.clamp(Health.get(humanoid) / Health.max(humanoid), 0, 1))
				local shieldWidth = math.round(50 * shieldRatio)
				marker.health.Size = UDim2.fromOffset(healthWidth, 5)
				marker.shield.Size = UDim2.fromOffset(shieldWidth, 1)
				marker.gui.Adornee = head
				-- (Settings HIDE TEAMMATE TAGS)
				marker.gui.Enabled = visible
			end
		end
		for model, marker in markers do
			if teamDeathmatch or not seen[model] then
				marker.gui:Destroy()
				markers[model] = nil
			end
		end
		for model, marker in allyMarkers do
			if not seenAllies[model] then
				marker:Destroy()
				allyMarkers[model] = nil
			end
		end
		for model, outline in outlines do
			if not teamDeathmatch or not seen[model] then
				outline:Destroy()
				outlines[model] = nil
			end
		end
		task.wait(0.1)
	end
end

return TeammateBillboardController
