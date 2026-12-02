--!strict
-- The loading screen's short version for pad duels (owner 2026-11-22; vault/05 Production/Handoff - Stability,
-- Loading and Preload.md → Phase 2). When this player is put in a pad duel (PlayZone "Match" with a MatchId) a copy
-- of ReplicatedFirst.DuelsLoading covers the switch: the full title, "LOADING DUEL" and the spinner, no tip or
-- progress line. It goes once the duel's match client has its screens up (local attribute MatchScreensReady =
-- the MatchId, MapVoteController), after Config/Loading.duelMin, and by duelMax whatever happens. No remotes.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local HealthLog = require(ReplicatedStorage.Shared.HealthLog)
local LoadingConfig = require(ReplicatedStorage.Shared.Config.Loading)
local MatchConfig = require(ReplicatedStorage.Shared.Config.Match)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local LoadingLayout =
	require(ReplicatedFirst:WaitForChild("Loading"):WaitForChild("LoadingLayout") :: ModuleScript)

local ArenaConfig = require(ReplicatedStorage.Shared.Config.Arena)
local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local OnbConfig = require(ReplicatedStorage.Shared.Config.Onboarding)

local DuelLoadingController = {}

local player = Players.LocalPlayer
local HIDDEN = { "Pips", "Count", "Tip", "Mode" }

local showing: ScreenGui? = nil
local activeStep: RBXScriptConnection? = nil
local token = 0

local function disconnectStep()
	if activeStep then
		activeStep:Disconnect()
		activeStep = nil
	end
end

local function close(gui: ScreenGui, step: RBXScriptConnection)
	local fade =
		TweenInfo.new(LoadingConfig.fadeOut, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") then
			local goal: { [string]: any } = {}
			if d.BackgroundTransparency < 1 then
				goal.BackgroundTransparency = 1
			end
			if d:IsA("TextLabel") then
				goal.TextTransparency = 1
			elseif d:IsA("ImageLabel") then
				goal.ImageTransparency = 1
			end
			if next(goal) then
				TweenService:Create(d, fade, goal):Play()
			end
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, fade, { Transparency = 1 }):Play()
		end
	end
	task.delay(LoadingConfig.fadeOut + 0.05, function()
		if activeStep == step then
			activeStep = nil
		end
		step:Disconnect()
		gui:Destroy()
		if showing == gui then
			showing = nil
			player:SetAttribute("DuelLoading", false)
			player:SetAttribute("DuelLoadingUnderVote", nil)
		end
	end)
end

-- Shows the short loading screen with `text` until `finished(elapsed)` says so (or `maxTime`).
local function show(
	text: string,
	finished: (elapsed: number) -> boolean,
	maxTime: number,
	underVote: boolean?
)
	local template = ReplicatedFirst:FindFirstChild("DuelsLoading")
	local playerGui = player:FindFirstChild("PlayerGui")
	if not (template and template:IsA("ScreenGui") and playerGui) then
		return
	end
	disconnectStep()
	if showing then
		showing:Destroy()
	end
	token += 1
	local mine = token
	local gui = template:Clone()
	gui.Name = "DuelLoading"
	gui:SetAttribute("KeepGui", true) -- the match client's clean-up took the going-home cover down with the HUD
	gui.ResetOnSpawn = false
	local canvas = gui:FindFirstChild("Canvas")
	if not canvas then
		gui:Destroy()
		showing = nil
		player:SetAttribute("DuelLoading", false)
		player:SetAttribute("DuelLoadingUnderVote", nil)
		return
	end
	if underVote then
		gui.DisplayOrder = LoadingConfig.arenaVoteCoverOrder
	end
	player:SetAttribute("DuelLoadingUnderVote", if underVote then true else nil)
	player:SetAttribute("DuelLoading", true)
	for _, name in HIDDEN do
		local item = canvas:FindFirstChild(name)
		if item and item:IsA("GuiObject") then
			item.Visible = false
		end
	end
	local stage = canvas:FindFirstChild("Stage", true)
	if stage and stage:IsA("TextLabel") then
		stage.Text = text
	end
	local spinner = canvas:FindFirstChild("Spinner")
	local stroke = spinner and spinner:FindFirstChildWhichIsA("UIStroke")
	local turn = stroke and stroke:FindFirstChild("Turn")
	local step = RunService.RenderStepped:Connect(function(dt: number)
		if turn and turn:IsA("UIGradient") then
			turn.Rotation = (turn.Rotation + dt * 300) % 360
		end
	end)
	activeStep = step
	gui.Destroying:Once(function()
		if activeStep == step then
			activeStep = nil
		end
		step:Disconnect()
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		LoadingLayout.fit(gui, LoadingConfig :: any)
	end)
	gui.Enabled = true
	gui.Parent = playerGui
	LoadingLayout.fit(gui, LoadingConfig :: any)
	showing = gui
	local started = os.clock()
	task.spawn(function()
		while mine == token do
			local elapsed = os.clock() - started
			if elapsed >= maxTime or finished(elapsed) then
				break
			end
			task.wait(0.05)
		end
		if gui.Parent then
			close(gui, step)
		elseif showing == gui then
			-- destroyed under us: still clear the flag
			step:Disconnect()
			showing = nil
			player:SetAttribute("DuelLoading", false)
			player:SetAttribute("DuelLoadingUnderVote", nil)
		end
	end)
end

-- Into a match (a pad duel, a hosted match): until its match screens are up
-- and the arena floor under the character has streamed in.
local function showDuel(matchId: string)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local text = if matchId == ArenaConfig.ID then "LOADING ARENA" else LoadingConfig.stages.duel
	show(text, function(elapsed: number): boolean
		local ready = player:GetAttribute("MatchScreensReady") == matchId
		local gone = PlayZone.get(player) ~= "Match" or PlayZone.matchId(player) ~= matchId
		if gone then
			return true
		end
		if not ready or elapsed < LoadingConfig.duelMin then
			return false
		end
		local phase = MatchState.phase()
		if phase == "Vote" then
			return true
		end
		if matchId == ArenaConfig.ID then
			-- the arena shows itself from above until this player has a body in it (ArenaHudController)
			local matches = workspace:FindFirstChild("Matches")
			local world = matches and matches:FindFirstChild(matchId)
			return world ~= nil and world:FindFirstChildOfClass("Model") ~= nil
		end
		if phase == nil or phase == "Waiting" then
			return false
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if
			not (char and root and root:IsA("BasePart") and char:GetAttribute("MatchId") == matchId)
		then
			return false
		end
		params.FilterDescendantsInstances = { char :: Instance }
		return workspace:Raycast(
			root.Position,
			Vector3.new(0, -LoadingConfig.groundProbe, 0),
			params
		) ~= nil
	end, LoadingConfig.duelMax)
end

local function animated(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return false
	end

	for _, track in animator:GetPlayingAnimationTracks() do
		if track.Length > 0 then
			return true
		end
	end
	return false
end

-- Give the respawned body a brief head start while the local floor streams in.
local function showHome(fromArena: boolean)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	show(LoadingConfig.stages.home, function(elapsed: number): boolean
		if PlayZone.get(player) == "Match" then
			return true -- straight into another match: its own screen takes over
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			not (character and root and root:IsA("BasePart"))
			or character:GetAttribute("SpawnZone") ~= "Lobby"
			or elapsed < LoadingConfig.homeMin
		then
			return false
		end
		if elapsed < LoadingConfig.homeMin + 1.25 and not animated(character) then
			return false
		end
		params.FilterDescendantsInstances = { character :: Instance }
		return workspace:Raycast(
			root.Position,
			Vector3.new(0, -LoadingConfig.groundProbe, 0),
			params
		) ~= nil
	end, LoadingConfig.homeMax, fromArena)
end

-- The fighter isn't in the arena on this screen although the round needs it: no body, a body that is somewhere else,
-- or one held still over floor that hasn't arrived. (A seat a bot is playing until the next round spectates instead.)
local function notArrived(): boolean
	local id = PlayZone.matchId(player)
	if PlayZone.get(player) ~= "Match" or not id then
		return false
	end
	local phase = MatchState.phase()
	local counting = phase == "Countdown"
	if not counting and phase ~= "Live" and phase ~= "SuddenDeath" then
		return false
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (character and root and root:IsA("BasePart")) then
		local camera = workspace.CurrentCamera
		return counting or (camera ~= nil and camera.CameraType ~= Enum.CameraType.Scriptable)
	end
	if root:GetAttribute("FloorHeld") == true then
		return true
	end
	local spot = character:GetAttribute("ArenaSpawn")
	return counting
		and (
			typeof(spot) ~= "Vector3"
			or (root.Position - spot).Magnitude > MatchConfig.FLOOR_HOLD.drift
		)
end

-- Nobody ever looks at the void (owner 2026-11-28): the loading screen stays over the match until the fighter is
-- there, whichever stage is late.
local function watchArrival()
	local since: number? = nil
	while true do
		task.wait(0.05)
		if not notArrived() then
			since = nil
			continue
		end
		local from = since or os.clock()
		since = from
		if
			os.clock() - from >= LoadingConfig.arrivalAfter
			and not showing
			and player:GetAttribute("LoadingScreen") ~= true
		then
			HealthLog.problem(
				"fighter not here yet, covering",
				player,
				tostring(MatchState.phase())
			)
			show(LoadingConfig.stages.body, function(): boolean
				return not notArrived()
			end, LoadingConfig.arrivalMax)
			since = nil
		end
	end
end

-- A new player whose arena is between two matches (FirstSessionService, Player attribute FirstWait): covered until the
-- next one takes them, with the clock on it and the map vote over it (ArenaVoteController) to have a say in.
local function showFirstWait()
	show("", function(): boolean
		local gui = showing
		local canvas = gui and gui:FindFirstChild("Canvas")
		local stage = canvas and canvas:FindFirstChild("Stage", true)
		if stage and stage:IsA("TextLabel") then
			local ends = LobbyNet.folder:GetAttribute("ArenaEndsAt")
			local left = if typeof(ends) == "number"
				then math.max(math.ceil(ends - workspace:GetServerTimeNow()), 0)
				else 0
			stage.Text = if left > 0
				then string.format("YOUR FIRST MATCH IN %d:%02d", left // 60, left % 60)
				else "YOUR FIRST MATCH"
		end
		return player:GetAttribute("FirstWait") ~= true or PlayZone.get(player) == "Match"
	end, OnbConfig.FIRST_WAIT_MAX, true)
end

function DuelLoadingController.start()
	task.spawn(watchArrival)
	local function firstWait()
		if
			player:GetAttribute("FirstWait") == true
			and player:GetAttribute("LoadingScreen") ~= true
			and PlayZone.get(player) == "Lobby"
		then
			showFirstWait()
		end
	end
	player:GetAttributeChangedSignal("FirstWait"):Connect(firstWait)
	player:GetAttributeChangedSignal("LoadingScreen"):Connect(firstWait)
	firstWait()
	local shownFor: string? = nil
	local function refresh()
		local id = PlayZone.matchId(player)
		if PlayZone.get(player) == "Match" and id and id ~= shownFor then
			if player:GetAttribute("LoadingScreen") == true then
				return
			end
			shownFor = id
			if player:GetAttribute("MatchScreensReady") ~= id then
				showDuel(id)
			end
		elseif PlayZone.get(player) ~= "Match" then
			player:SetAttribute("MatchScreensReady", nil)
			if shownFor ~= nil and PlayZone.get(player) == "Lobby" then
				showHome(shownFor == ArenaConfig.ID)
			end
			shownFor = nil
		end
	end
	player:GetAttributeChangedSignal(PlayZone.ATTRIBUTE):Connect(refresh)
	player:GetAttributeChangedSignal(PlayZone.MATCH_ID):Connect(refresh)
	player:GetAttributeChangedSignal("LoadingScreen"):Connect(refresh)
	refresh()
	-- Self-heal: "DuelLoading" on with no cover on screen (seen 2026-11-26 after a match: the flag stayed on and
	-- the lobby's onboarding, which waits for it, never opened the free case).
	task.spawn(function()
		while true do
			task.wait(1)
			local gui = showing
			if player:GetAttribute("DuelLoading") == true and not (gui and gui.Parent) then
				showing = nil
				player:SetAttribute("DuelLoading", false)
				player:SetAttribute("DuelLoadingUnderVote", nil)
			end
		end
	end)
end

return DuelLoadingController
