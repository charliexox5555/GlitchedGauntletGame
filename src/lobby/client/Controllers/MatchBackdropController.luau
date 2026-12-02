--!strict
-- The solid dark background behind a match's vote and first pick (owner 2026-11-28: "the black background doesn't
-- load in ... during the voting"). Until round 1's fighter exists there is nothing to look at: on a match server the
-- camera hangs in the empty sky, and the vote and pick screens are see-through and fade in and out over it. From the
-- moment this player is in a match until their fighter stands in the arena on this screen, the loading screen's own
-- dark backdrop (ReplicatedFirst.DuelsLoading: Backdrop, Stripes, Shade, no words) sits under those screens and over
-- the world, edge to edge (phone notches too). A later vote (rematch) brings it back while the map changes.
-- Lives in the lobby client, which is never torn down, so it is there before the match client has even started.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ArenaConfig = require(ReplicatedStorage.Shared.Config.Arena)
local HealthLog = require(ReplicatedStorage.Shared.HealthLog)
local LoadingConfig = require(ReplicatedStorage.Shared.Config.Loading)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local StateValues = require(ReplicatedStorage.Shared.StateValues)

local MatchBackdropController = {}

local player = Players.LocalPlayer
local CONF = LoadingConfig.backdrop
local KEEP: { [string]: boolean } = { Backdrop = true, Stripes = true, Shade = true }
local MAX_HOLD = 10 -- failsafe seconds so high-RTT / moved spawns never trap behind the cover

local gui: ScreenGui? = nil
local shownAt = 0
local playableSince: number? = nil
local matchId: string? = nil
local lastPhase: string? = nil
local waitingFor = false -- the fighter of this match's next round 1 hasn't stood in the arena yet
local oldBody: Model? = nil -- a rematch: the last match's body, still there when the wait began

local function show()
	if gui then
		return
	end
	local template = ReplicatedFirst:FindFirstChild("DuelsLoading")
	local playerGui = player:FindFirstChild("PlayerGui")
	if not (template and template:IsA("ScreenGui") and playerGui) then
		return
	end
	local made = template:Clone()
	made.Name = "MatchBackdrop"
	made.ResetOnSpawn = false
	made.DisplayOrder = CONF.order
	made.ScreenInsets = Enum.ScreenInsets.None
	made:SetAttribute("KeepGui", true) -- the match client's clean-up leaves it to this controller
	for _, child in made:GetChildren() do
		if not KEEP[child.Name] then
			child:Destroy()
		end
	end
	made.Enabled = true
	made.Parent = playerGui
	gui = made
	shownAt = os.clock()
end

local function hide(fade: boolean)
	local old = gui
	if not old then
		return
	end
	gui = nil
	if not fade then
		old:Destroy()
		return
	end
	local info = TweenInfo.new(CONF.fadeOut, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	for _, d in old:GetDescendants() do
		if d:IsA("GuiObject") and d.BackgroundTransparency < 1 then
			TweenService:Create(d, info, { BackgroundTransparency = 1 }):Play()
		end
	end
	task.delay(CONF.fadeOut + 0.05, old.Destroy, old)
end

-- The fight is on: whatever body is theirs now is this game's (no cover may outlive the fight's start).
local function fighting(): boolean
	local phase = MatchState.phase()
	return phase ~= nil and CONF.watching[phase] == true
end

-- This round's fighter is in the arena on this screen, over floor.
local function standing(): boolean
	local body = player.Character
	local root = body and body:FindFirstChild("HumanoidRootPart")
	if not (body and (body ~= oldBody or fighting()) and root and root:IsA("BasePart")) then
		return false
	end
	local spot = body:GetAttribute("ArenaSpawn")
	return body:GetAttribute("MatchId") == matchId
		and typeof(spot) == "Vector3"
		and root:GetAttribute("FloorHeld") ~= true
		and body:GetAttribute("BodySeen") == true
end

-- `rematch`: the same match id again, so the body standing there now is the last game's and doesn't count. On the way
-- into a match it is never excluded: a client that starts late finds its fighter already made (live 2026-11-30: 31% of
-- new players sat behind this cover for good in the practice lane, 195 of 618).
local function wait_(rematch: boolean)
	waitingFor = true
	playableSince = nil
	oldBody = if rematch then player.Character else nil
end

local function step()
	local id = if PlayZone.get(player) == "Match" then PlayZone.matchId(player) else nil
	if id ~= matchId then
		matchId = id
		lastPhase = nil
		waitingFor = false
		if id then
			wait_(false)
		else
			hide(false)
		end
	end
	if not id then
		return
	end
	local phase = MatchState.phase()
	if phase == "Vote" and lastPhase ~= "Vote" and not waitingFor then
		wait_(true) -- a rematch: the map is about to change under the last body
	end
	lastPhase = phase
	if not waitingFor then
		hide(true)
		return
	end
	if standing() then
		waitingFor = false
		HealthLog.stage(
			"backdrop off",
			player,
			string.format("%s after %.1fs", tostring(phase), os.clock() - shownAt)
		)
		hide(true)
		return
	end
	-- Joined mid-fight (a bot plays the seat until the next round): this player is watching it.
	local camera = workspace.CurrentCamera
	local watching = phase ~= nil
		and CONF.watching[phase] == true
		and camera ~= nil
		and camera.CameraType == Enum.CameraType.Scriptable
	if watching and MatchState.get("Mode") == ArenaConfig.MODE then
		waitingFor = false
	end
	local pick = StateValues.get(player, "ArenaPick")
	local picking = typeof(pick) == "number" and pick > 0
	local playable = (phase == "Countdown" or phase == "Live" or phase == "SuddenDeath")
		and not picking
		and player:GetAttribute("LoadingScreen") ~= true
		and player:GetAttribute("DuelLoading") ~= true
	playableSince = if playable then playableSince or os.clock() else nil
	if watching or phase == "MatchEnd" or phase == "Replay" or phase == "Cancelled" then
		hide(true)
	elseif playableSince and os.clock() - playableSince >= MAX_HOLD then
		waitingFor = false
		HealthLog.problem("backdrop timeout", player, tostring(phase))
		hide(true)
	elseif
		(phase ~= nil and phase ~= "Waiting")
		or player:GetAttribute("LoadingScreen") == true
		or player:GetAttribute("DuelLoading") == true
	then
		show() -- in Waiting it sits under the loading screen, ready for when that fades
	end
end

function MatchBackdropController.start()
	task.spawn(function()
		while true do
			local ok, err = pcall(step)
			if not ok then
				warn("[MatchBackdrop]", err)
			end
			-- every frame only around a match's start: it ran all through every fight (2% of the client's script time)
			task.wait(if matchId and not waitingFor then 0.1 else 0)
		end
	end)
end

return MatchBackdropController
