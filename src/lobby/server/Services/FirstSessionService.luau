--!strict
-- A new player's first session in the lobby server (vault/01 Design/First Session.md): a brand-new save goes straight
-- into the practice lane (MatchHost.startLesson, Config/Lesson) behind the loading screen, and the lane's end (done
-- or skipped) is written to the save, so it never runs by itself again. A player who leaves part way through starts
-- it again next time. If it can't start or its body never arrives, they are simply in the lobby with PLAY.
-- Replays: in the range, walking into a part tagged `LessonEntry` (the PRACTICE console, like the LEAVE screen).
-- No remotes of its own. Nothing here pays or counts as a match.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Onboarding = require(ReplicatedStorage.Shared.Onboarding)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local ServerRole = require(ReplicatedStorage.Shared.ServerRole)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local BadgeAwardService = require(script.Parent.BadgeAwardService)
local PlayerDataService = require(script.Parent.PlayerDataService)
local Telemetry = require(script.Parent.Parent.Telemetry)

local FirstSessionService = {}

local ENTRY_TAG = "LessonEntry"
-- LessonService's steps as they start → the funnel step just passed
local REACHED: { [string]: string } = {
	ready = "control", -- the learner's own screen: first cue up, nothing over it
	pick1 = "hit",
	frost = "pick",
	down1 = "power",
	down2 = "burn",
	pick3 = "dash",
	finish = "glitch",
}

local tried: { [Player]: boolean } = {} -- sent into the lane once this session
local matchHost: any = nil

local function host(): any
	if matchHost then
		return matchHost
	end
	local server = ServerScriptService:WaitForChild("Server", 10)
	local services = server and server:FindFirstChild("Services")
	local module = services and services:FindFirstChild("MatchHost")
	if module and module:IsA("ModuleScript") then
		matchHost = require(module) :: any
	end
	return matchHost
end

local function save(player: Player, lesson: string)
	local ok, why = PlayerDataService.transact(
		player,
		PlayerDataService.newTxId(),
		function(data: PlayerData.Data)
			if data.onb.lesson ~= "new" then
				return false, "nothing"
			end
			data.onb.lesson = lesson
			return true
		end,
		true
	)
	if not ok and why ~= "nothing" then
		warn(`[FirstSession] lesson {lesson} for {player.UserId} not saved: {why}`)
	end
end

local function start(player: Player, replay: boolean): boolean
	local h = host()
	if not h then
		return false
	end
	local id = h.startLesson(player, function(step: string)
		local reached = REACHED[step]
		if reached and not replay then
			Telemetry.firstSession(player, reached)
		end
	end, function(outcome: string)
		if outcome == "done" and player.Parent == Players then
			BadgeAwardService.award(player, "Practice") -- a replay earns it too
		end
		if replay or player.Parent ~= Players then
			return
		end
		if outcome == "done" or outcome == "skip" then
			Telemetry.firstSession(player, "lesson", outcome)
			if outcome == "skip" then
				Telemetry.firstSession(player, "skip")
			end
			Telemetry.firstSession(player, "lobby")
			save(player, outcome)
		elseif outcome == "failed" then
			Telemetry.firstSession(player, "lesson", "failed") -- the save keeps "new": it is offered again next join
		end
	end)
	if id and not replay then
		Telemetry.firstSession(player, "lane")
	end
	return id ~= nil
end

-- The save is here: a brand-new player goes into the lane.
local function consider(player: Player)
	local data = PlayerDataService.get(player)
	if not data or tried[player] then
		return
	end
	tried[player] = true -- decided once, when the save first loads
	if
		not ServerRole.isLobby()
		or ServerRole.isHosted()
		or not Onboarding.lessonDue(data.onb, data.prog.matches)
		or PlayZone.get(player) ~= "Lobby"
	then
		return
	end
	local status = StateValues.get(player, "QueueStatus")
	if status ~= nil and status ~= "idle" then
		return -- arrived straight into a search (Play Again)
	end
	start(player, false)
end

-- The range's way back in (a replay never saves or counts).
local entries: { [Instance]: RBXScriptConnection } = {}
local lastReplay: { [Player]: number } = {}
local REPLAY_COOLDOWN = 3 -- seconds between two walks into the console

local function hookEntry(part: Instance)
	if not part:IsA("BasePart") or entries[part] then
		return
	end
	entries[part] = part.Touched:Connect(function(hit: BasePart)
		local model = hit:FindFirstAncestorOfClass("Model")
		local player = model and Players:GetPlayerFromCharacter(model)
		if not player or PlayZone.get(player) ~= "Range" then
			return
		end
		local now = os.clock()
		if now - (lastReplay[player] or -math.huge) < REPLAY_COOLDOWN then
			return
		end
		lastReplay[player] = now
		start(player, true)
	end)
end

function FirstSessionService.reset(player: Player)
	tried[player] = nil
	task.defer(consider, player)
end

function FirstSessionService.start()
	if not ServerRole.isLobby() or ServerRole.isHosted() then
		return
	end
	PlayerDataService.changed:Connect(consider)
	for _, p in Players:GetPlayers() do
		task.spawn(consider, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		tried[player] = nil
		lastReplay[player] = nil
	end)
	CollectionService:GetInstanceAddedSignal(ENTRY_TAG):Connect(hookEntry)
	CollectionService:GetInstanceRemovedSignal(ENTRY_TAG):Connect(function(part)
		local c = entries[part]
		if c then
			c:Disconnect()
			entries[part] = nil
		end
	end)
	for _, part in CollectionService:GetTagged(ENTRY_TAG) do
		hookEntry(part)
	end
end

return FirstSessionService
