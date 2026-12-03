--!strict
-- A new player's first session in the lobby server (vault/01 Design/First Session.md, Arena Release Build §7): a
-- brand-new save is put on a side (Config/Onboarding SIDES, kept in the save). "practice": the practice lane
-- (MatchHost.startLesson, Config/Lesson) behind the loading screen, then the arena; the lane's end (done or skipped) is
-- written to the save, so it never runs by itself again, and a player who leaves part way through starts it again next
-- time. "straight": the arena at once. Both again on the next join while they have no match finished. If neither can
-- start they are simply in the lobby with PLAY.
-- Replays: in the range, walking into a part tagged `LessonEntry` (the PRACTICE console, like the LEAVE screen).
-- No remotes of its own. Nothing here pays or counts as a match.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Onboarding = require(ReplicatedStorage.Shared.Onboarding)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local ServerRole = require(ReplicatedStorage.Shared.ServerRole)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local OnbConfig = require(ReplicatedStorage.Shared.Config.Onboarding)
local Release = require(ReplicatedStorage.Shared.Config.Release)
local ArenaDoorService = require(script.Parent.ArenaDoorService)
local ArenaVoteService = require(script.Parent.ArenaVoteService)
local BadgeAwardService = require(script.Parent.BadgeAwardService)
local PlayerDataService = require(script.Parent.PlayerDataService)
local QueueService = require(script.Parent.QueueService)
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
local generation: { [Player]: number } = {}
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

-- A new player into the arena. Between two matches they are down for the next one, behind a cover with the vote on it
-- (client DuelLoadingController, Player attribute FirstWait).
local function toArena(player: Player)
	local startedWith = generation[player]
	task.spawn(function()
		local E = OnbConfig.FIRST_ENTRY
		local startedAt = os.clock()
		local by = startedAt + E.waitForLaneOrSeat
		local startingZone = PlayZone.get(player)
		local fromLesson = if startingZone == "Match" then PlayZone.matchId(player) else nil
		local function pending(): boolean
			return player.Parent == Players
				and generation[player] == startedWith
				and not ArenaVoteService.declinedAfter(player, startedAt)
		end
		while pending() and os.clock() < by do
			if PlayZone.get(player) ~= "Lobby" then
				if not fromLesson or fromLesson ~= PlayZone.matchId(player) then
					return -- the player deliberately went elsewhere
				end
				task.wait(E.poll) -- the practice lane is closing
				continue
			end
			fromLesson = nil
			local queue = StateValues.get(player, "QueueStatus")
			if queue == "found" or queue == "teleporting" then
				return
			end
			if not ArenaDoorService.enter(player, "first") then
				task.wait(E.retry)
				continue
			end
			if PlayZone.get(player) ~= "Lobby" then
				return
			end
			player:SetAttribute("FirstWait", true)
			local last = os.clock() + OnbConfig.FIRST_WAIT_MAX
			while
				pending()
				and PlayZone.get(player) == "Lobby"
				and player:GetAttribute(ArenaVoteService.IN) == true
				and os.clock() < last
			do
				task.wait(E.ballotPoll)
			end
			if player.Parent == Players and generation[player] == startedWith then
				player:SetAttribute("FirstWait", nil)
			end
			if not pending() or PlayZone.get(player) ~= "Lobby" then
				return
			end
			-- The ballot can end without taking this player if every seat filled. Retry within the same entry window.
			task.wait(E.retry)
		end
	end)
end

local function start(player: Player, replay: boolean): boolean
	local startedWith = generation[player]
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
		if replay or player.Parent ~= Players or generation[player] ~= startedWith then
			return
		end
		if outcome == "done" or outcome == "skip" then
			Telemetry.firstSession(player, "lesson", outcome)
			if outcome == "skip" then
				Telemetry.firstSession(player, "skip")
			end
			Telemetry.firstSession(player, "lobby")
			task.spawn(save, player, outcome)
		elseif outcome == "failed" then
			Telemetry.event(player, "FirstSessionStep", 1, "practice startup failed") -- keep the failure out of the finish step
		end
		local data = PlayerDataService.get(player)
		if
			Release.ARENA_OPEN
			and ServerRole.isPublicLobby()
			and data
			and data.prog.matches == 0
		then
			toArena(player) -- (as soon as the lane has let go of them)
		end
	end)
	if id and not replay then
		Telemetry.firstSession(player, "lane")
	end
	return id ~= nil
end

-- A brand-new save is put on its side (and it is kept); one that is on a side already counts its visits for a week.
-- Returns the side.
local WEEK = 7 * 86400
local function putOnSide(player: Player, data: PlayerData.Data): string?
	local returning = Telemetry.source(player) == "teleport" -- (back from a duel's server: the same visit)
	local onb = data.onb
	local side = onb.side
	local fresh = side == nil and Onboarding.lessonDue(onb, data.prog.matches)
	if fresh then
		side = Onboarding.sideFor(player.UserId)
		-- Studio test switch: Workspace attribute NewPlayerSide = "practice" / "straight"
		local test = if RunService:IsStudio() then workspace:GetAttribute("NewPlayerSide") else nil
		if Onboarding.isSide(test) then
			side = test :: string
		end
	end
	if not side then
		Telemetry.visit(player, nil, nil)
		return nil
	end
	Telemetry.setSide(player, side, if fresh then os.time() else onb.sideAt)
	if fresh then
		Telemetry.markFirstArenaVisit(player)
		Telemetry.arena(player, "side", side)
		Telemetry.event(player, "PutOnSide", 1, side)
	end
	local now = os.time()
	local since = onb.sideAt or now
	local counting = fresh or now - since < WEEK
	if returning and not fresh then
		return side
	end
	Telemetry.visit(player, since, if counting then (onb.visits or 0) + 1 else nil)
	if counting then
		task.spawn(function()
			local ok, why = PlayerDataService.transact(
				player,
				PlayerDataService.newTxId(),
				function(d: PlayerData.Data)
					if d.onb.side == nil then
						if not fresh then
							return false, "nothing"
						end
						d.onb.side, d.onb.sideAt = side, now
					end
					d.onb.visits = math.min((d.onb.visits or 0) + 1, 10000)
					return true
				end,
				true
			)
			if not ok and why ~= "nothing" then
				warn(`[FirstSession] side of {player.UserId} not saved: {why}`)
			end
		end)
	end
	return side
end

-- A new save on the duel side goes straight into the Beginner 2v2 search (owner 2026-12-03: duels are the main mode;
-- bots fill after Lobby Config's `fillAfter`). If the search can't start (a party, a mode switched off), PLAY in the
-- lobby does the same with one press (Config/Onboarding PLAY_SHORTCUT_BELOW).
-- The save can load before the body stands in the lobby, so this waits for the lobby (up to `FIRST_DUEL_WAIT` s).
local FIRST_DUEL_WAIT = 20
local function toFirstDuel(player: Player)
	local startedWith = generation[player]
	task.spawn(function()
		local last = os.clock() + FIRST_DUEL_WAIT
		while PlayZone.get(player) ~= "Lobby" and os.clock() < last and player.Parent == Players do
			task.wait(0.25)
		end
		if
			player.Parent ~= Players
			or generation[player] ~= startedWith
			or PlayZone.get(player) ~= "Lobby"
		then
			return
		end
		local status = StateValues.get(player, "QueueStatus")
		if status ~= nil and status ~= "idle" then
			return -- already searching or on the way (Play Again)
		end
		if not QueueService.joinFor(player, OnbConfig.BEGINNER_MODE) then
			warn(`[FirstSession] first duel search for {player.UserId} didn't start; PLAY is there`)
		end
	end)
end

-- The save is here: a brand-new player goes into their first duel's search, the lane, or straight into the arena.
local function consider(player: Player)
	local data = PlayerDataService.get(player)
	if not data or tried[player] then
		return
	end
	tried[player] = true -- decided once, when the save first loads
	if not ServerRole.isLobby() then
		return
	end
	if ServerRole.isHosted() then
		-- a reserved server hosting a queued match: label the side for the match's own steps, nothing else
		Telemetry.setSide(player, data.onb.side, data.onb.sideAt)
		return
	end
	local side = putOnSide(player, data)
	if side == "duel" and data.prog.matches == 0 then -- (the save gets its side in the background: use `side`)
		toFirstDuel(player)
		return
	end
	if PlayZone.get(player) ~= "Lobby" then
		return
	end
	local lane = side ~= "straight"
		and side ~= "duel"
		and Onboarding.lessonDue(data.onb, data.prog.matches)
	local arenaOpen = Release.ARENA_OPEN and ServerRole.isPublicLobby()
	local arena = arenaOpen
		and not lane
		and (
			Onboarding.firstArenaDue(data.onb, data.prog.matches)
			or (side == "straight" and data.prog.matches == 0)
		)
	if not lane and not arena then
		return
	end
	local status = StateValues.get(player, "QueueStatus")
	if status ~= nil and status ~= "idle" then
		return -- arrived straight into a search (Play Again)
	end
	if arena or (not start(player, false) and arenaOpen) then -- (no lane here: the arena too)
		toArena(player)
	end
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

function FirstSessionService.cancel(player: Player)
	generation[player] = (generation[player] or 0) + 1
	player:SetAttribute("FirstWait", nil)
end

function FirstSessionService.reset(player: Player)
	FirstSessionService.cancel(player)
	tried[player] = nil
	task.defer(consider, player)
end

function FirstSessionService.start()
	if not ServerRole.isLobby() then
		return
	end
	PlayerDataService.changed:Connect(consider)
	for _, p in Players:GetPlayers() do
		task.spawn(consider, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		tried[player] = nil
		generation[player] = nil
		lastReplay[player] = nil
	end)
	if ServerRole.isHosted() then
		return -- (only the side's label above; no lane or entries here)
	end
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
