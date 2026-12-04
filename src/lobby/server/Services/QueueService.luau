--!strict
-- Server-authoritative queue per mode (vault/01 Design/Lobby UI and Queue.md).
-- A mode launches as soon as it fills; otherwise, once its oldest group has
-- waited Config.botFillAfter (Studio: botFillAfterStudio), everyone waiting
-- goes with bots in the empty slots. The client only asks to join or leave;
-- the queue publishes server-owned state values (see Lobby/LobbyNet).
--
-- Global (place merge 2026-11-21): groups are also written to the global
-- queue (Matchmaking/GlobalQueue), which matches them with groups from every
-- lobby server; a matched group teleports to the reserved server the match
-- shares. If MemoryStore can't be reached, matching stays inside this server.
--
-- Parties (Matchmaking/Parties): a Roblox party here queues as one group on
-- one team. Only its leader starts the queue (the whole party goes in that
-- mode); anyone in it can cancel for all. A party change while searching
-- re-forms the group (a friend who arrives joins the search) or, if it no
-- longer fits the mode, stops it with a message.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Lobby.Config)
local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local RateLimit = require(ReplicatedStorage.Shared.Util.RateLimit)

local GlobalQueue = require(script.Parent.Parent.Matchmaking.GlobalQueue)
local Launcher = require(script.Parent.Parent.Matchmaking.Launcher)
local Matchmaker = require(script.Parent.Parent.Matchmaking.Matchmaker)
local Parties = require(script.Parent.Parent.Matchmaking.Parties)
local LockerService = require(script.Parent.LockerService)
local ArenaConfig = require(ReplicatedStorage.Shared.Config.Arena)
local OnboardingConfig = require(ReplicatedStorage.Shared.Config.Onboarding)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local ServerRole = require(ReplicatedStorage.Shared.ServerRole)
local Telemetry = require(script.Parent.Parent.Telemetry)

type Status = "idle" | "searching" | "found" | "teleporting"
type State = { status: Status, mode: string?, matchId: string? }

local QueueService = {}

local IS_STUDIO = RunService:IsStudio()
local FILL_AFTER = if IS_STUDIO then Config.botFillAfterStudio else Config.botFillAfter

-- In the lobby, or in the arena: a search runs on while you play it, and the arena lets go of you when it pops.
local function canPlay(player: Player): boolean
	local zone = PlayZone.get(player)
	return zone == "Lobby" or (zone == "Match" and PlayZone.matchId(player) == ArenaConfig.ID)
end

-- Seconds before bots fill a mode (Beginner 2v2 has its own, shorter wait).
local function fillFor(info: Config.ModeInfo): number
	local own = if IS_STUDIO then info.fillAfterStudio or info.fillAfter else info.fillAfter
	return own or FILL_AFTER
end

-- A mode with a level cap (Beginner 2v2): every member's save loaded and below it.
local function levelOk(members: { Player }, info: Config.ModeInfo): boolean
	local cap = info.maxLevel
	if not cap then
		return true
	end
	for _, m in members do
		local level = StateValues.get(m, "Level")
		if not PlayerData.ready(m) or typeof(level) ~= "number" or level >= cap then
			return false
		end
	end
	return true
end

local states: { [Player]: State } = {}

local writingTickets: { [Matchmaker.Entry]: boolean } = setmetatable({}, { __mode = "k" }) :: any
-- Groups the global matchmaker didn't place in time (MemoryStore down, a stuck leader): they
-- match inside this server from then on and never write a ticket again.
local localOnly: { [Matchmaker.Entry]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local GLOBAL_GIVE_UP = 5 -- seconds past the bot-fill time before a ticketed group goes local
local autoRetried: { [Player]: number } = {}
local join: (player: Player, info: Config.ModeInfo) -> ()
local queues: { [string]: { Matchmaker.Entry } } = {}
for _, m in Config.MODES do
	queues[m.id] = {}
end

local matchHostRef: any = nil
local function getMatchHost(): any
	if matchHostRef then
		return matchHostRef
	end
	local server = game:GetService("ServerScriptService"):FindFirstChild("Server")
	local services = server and server:FindFirstChild("Services")
	local host = services and services:FindFirstChild("MatchHost")
	if host and host:IsA("ModuleScript") then
		matchHostRef = require(host)
	end
	return matchHostRef
end

local limiter = RateLimit.new(Config.RATE)
local queueEvent: RemoteEvent

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function setState(player: Player, status: Status, mode: string?, matchId: string?)
	states[player] = { status = status, mode = mode, matchId = matchId }
	StateValues.set(player, "QueueStatus", status)
	StateValues.set(player, "QueueMode", mode)
	if status == "idle" then
		StateValues.set(player, "QueueSince", nil)
		StateValues.set(player, "QueueStartsAt", nil)
	end
end

local function updateCounts()
	local global = if GlobalQueue.isOn() then GlobalQueue.counts() else nil
	for mode, queue in queues do
		-- Everyone searching in every server (at least this server's own).
		local n = Matchmaker.count(queue)
		if global then
			n = math.max(n, global[mode] or 0)
		end
		StateValues.set(LobbyNet.folder, LobbyNet.countAttribute(mode), n)
	end
end

-- The queued group a player is in, and its mode.
local function entryOf(player: Player): (Matchmaker.Entry?, string?)
	for mode, queue in queues do
		for _, entry in queue do
			if table.find(entry.players, player) then
				return entry, mode
			end
		end
	end
	return nil, nil
end

local function removeEntry(entry: Matchmaker.Entry)
	local ticket = entry.ticket
	if ticket then
		entry.ticket = nil
		GlobalQueue.remove(ticket)
	end
	for _, queue in queues do
		local i = table.find(queue, entry)
		if i then
			table.remove(queue, i)
			return
		end
	end
end

-- Takes the player's whole group out of its queue; returns that group.
local function removeFromQueue(player: Player): Matchmaker.Entry?
	local entry = entryOf(player)
	if entry then
		removeEntry(entry)
	end
	return entry
end

-- Queues stay oldest first (the bot-fill timer reads the first group).
local function insertEntry(mode: string, entry: Matchmaker.Entry)
	local queue = queues[mode]
	local at = #queue + 1
	for i, other in queue do
		if other.since > entry.since then
			at = i
			break
		end
	end
	table.insert(queue, at, entry)
end

local function send(player: Player, payload: LobbyNet.QueueEventPayload)
	if player.Parent == Players then
		queueEvent:FireClient(player, payload)
	end
end

local function backToLobby(player: Player, matchId: string, text: string?)
	local state = states[player]
	if not state or state.matchId ~= matchId then
		return
	end
	setState(player, "idle")
	if text then
		Telemetry.queueStop(player, "Queue launch failed")
		Telemetry.firstSession(player, "failed", "launch")
		send(player, { kind = "failed", text = text })
	end
end

-- Studio has no teleports: a matched group plays in this Studio server, as a stand-in for its reserved server (the
-- same plan, seats and bots). Players of another Studio server can't join it.
-- The match is played on this server (Studio always; live when every real player in it is here: Config
-- localMatchMax). `live`: MatchHost.hostHere, else Studio's studioArrive.
local function studioMatch(
	host: any,
	info: Config.ModeInfo,
	players: { Player },
	teams: { { number } },
	matchId: string,
	startsAt: number,
	noRematch: boolean?,
	live: boolean?
)
	task.wait(math.max(startsAt - os.clock(), 0))
	local here: { Player } = {}
	for _, p in players do
		local s = states[p]
		if s and s.matchId == matchId and p.Parent == Players and canPlay(p) then
			setState(p, "idle")
			table.insert(here, p)
		end
	end
	updateCounts()
	if #here == 0 then
		return
	end
	task.wait(0.8) -- the MATCH FOUND overlay closes first: the lobby screens it is hidden with come back as they were
	print(
		`[Queue] {if live then "here" else "STUDIO"}: {info.id} {matchId} plays here, {#here} of its {#teams[1]} v {#teams[2]} real players arriving`
	)
	local plan = {
		matchId = matchId,
		mode = info.id,
		size = info.teamSize,
		teams = teams,
		bots = true,
		noRematch = noRematch,
	}
	if live then
		for _, p in here do
			Telemetry.queueStep(p, 3, "Teleport requested") -- (the funnel's last step: the match is starting)
			Telemetry.event(p, "MatchHere", 1, info.id)
		end
		host.hostHere(plan, here)
	else
		host.studioArrive(plan, here)
	end
end

-- Every real player in the match (`teams` lists only real players) is among this server's `players`.
local function allHere(teams: { { number } }, players: { Player }): boolean
	local ids: { [number]: boolean } = {}
	for _, p in players do
		ids[p.UserId] = true
	end
	for _, team in teams do
		for _, id in team do
			if not ids[id] then
				return false
			end
		end
	end
	return true
end

-- Starts the match-found beat and the teleport for this server's `players`.
-- `teams` lists every player in the match (other servers' too, for a global
-- match); `reservedServerId` / `bots` come from the global matchmaker.
local function startLaunch(
	info: Config.ModeInfo,
	players: { Player },
	teams: { { number } },
	matchId: string,
	reservedServerId: string?,
	bots: boolean?,
	fixedTeams: boolean?,
	noRematch: boolean?
)
	updateCounts()

	local startsAt = os.clock() + Config.matchFoundDelay
	local startsAtServer = serverNow() + Config.matchFoundDelay
	local arenaHost = getMatchHost()
	for _, p in players do
		-- out of the arena first: the match-found beat and the trip are the lobby's
		if arenaHost and PlayZone.get(p) ~= "Lobby" then
			local left, err = pcall(arenaHost.leaveArena, p, "duel")
			if not left then
				warn(`[Queue] {p.Name} couldn't leave the arena: {err}`)
			end
		end
		setState(p, "found", info.id, matchId)
		Telemetry.queueStep(p, 2, "Match found")
		Telemetry.firstSession(p, "found")
		StateValues.set(p, "QueueStartsAt", startsAtServer)
		send(p, {
			kind = "found",
			mode = info.id,
			teams = teams,
			teamSize = info.teamSize,
			startsAt = startsAtServer,
		})
	end
	-- Reserve the queue state before a Locker save can yield.
	for _, p in players do
		LockerService.flush(p)
	end
	print(`[Queue] match {matchId} found: {info.id}, {#players} player(s) here, bots {bots}`)

	local match: Launcher.Match = {
		id = matchId,
		mode = info.id,
		teamSize = info.teamSize,
		players = players,
		teams = teams,
		startsAt = startsAt,
		reservedServerId = reservedServerId,
		bots = bots,
		noRematch = noRematch,
	}
	local function recoverTimeout(p: Player, text: string)
		if
			not fixedTeams
			and p.Parent == Players
			and canPlay(p)
			and Parties.leader(p) == p
			and (not autoRetried[p] or os.clock() - autoRetried[p] > 45)
		then
			autoRetried[p] = os.clock()
			backToLobby(p, matchId, nil)
			send(p, { kind = "info", text = "Match took too long to load — re-queueing..." })
			task.delay(1, function()
				if p.Parent == Players and canPlay(p) then
					join(p, info)
				end
			end)
		else
			backToLobby(p, matchId, text)
		end
	end

	local hooks: Launcher.Hooks = {
		stillIn = function(p: Player): boolean
			local s = states[p]
			return s ~= nil and s.matchId == matchId and canPlay(p)
		end,
		teleporting = function(p: Player)
			local s = states[p]
			if s and s.matchId == matchId then
				Telemetry.queueStep(p, 3, "Teleport requested")
				setState(p, "teleporting", info.id, matchId)
			end
		end,
		failed = function(p: Player, text: string)
			if string.find(text, "too long", 1, true) then
				recoverTimeout(p, text)
			else
				backToLobby(p, matchId, text)
			end
		end,
		studio = function(p: Player, json: string)
			send(p, { kind = "studio", mode = info.id, payload = json })
			task.delay(Config.studioHold, backToLobby, p, matchId, nil)
		end,
	}

	-- A launch that errors or hangs (e.g. reserve retries) must never strand
	-- players on "found": they go back to the lobby and re-queue cleanly.
	task.delay(Config.matchFoundDelay + Config.foundTimeout, function()
		for _, p in players do
			local s = states[p]
			if s and s.matchId == matchId and s.status == "found" then
				recoverTimeout(p, "Couldn't start the match. You're back in the lobby; try again.")
			end
		end
	end)
	-- Studio test switch: Workspace attribute HostHereTest = true takes the live "played here" path below.
	local liveTest = IS_STUDIO and workspace:GetAttribute("HostHereTest") == true
	local host = if IS_STUDIO and not liveTest then getMatchHost() else nil
	if host then
		task.spawn(studioMatch, host, info, players, teams, matchId, startsAt, noRematch)
		return
	end
	-- Live: a match of this server's own players with bots is played here (Config localMatchMax).
	local here = if not fixedTeams
			and ServerRole.isPublicLobby()
			and allHere(teams, players)
		then getMatchHost()
		else nil
	if here and here.activeDuels() < Config.localMatchMax then
		task.spawn(studioMatch, here, info, players, teams, matchId, startsAt, noRematch, true)
		return
	end
	local ok, err = pcall(function()
		-- Once found, new Mod changes are blocked. Let a choice already being
		-- saved commit before the destination server reads the player's data.
		for _, p in players do
			while
				hooks.stillIn(p)
				and (LockerService.isSavingMods(p) or LockerService.isSavingGuns(p))
			do
				task.wait(0.1)
			end
		end
		Launcher.launch(match, hooks)
	end)
	if not ok then
		warn(`[Queue] launch {matchId} errored: {err}`)
		for _, p in players do
			backToLobby(
				p,
				matchId,
				"Couldn't start the match. You're back in the lobby; try again."
			)
		end
	end
end

-- A match formed from this lobby's queue when the global queue is off.
local function launch(info: Config.ModeInfo, pick: Matchmaker.Pick)
	local players: { Player } = {}
	for _, entry in pick.entries do
		removeEntry(entry)
		for _, p in entry.players do
			table.insert(players, p)
		end
	end
	local teams: { { number } } = {}
	for t, team in pick.teams do
		teams[t] = {}
		for _, p in team do
			table.insert(teams[t], p.UserId)
		end
	end
	startLaunch(
		info,
		players,
		teams,
		HttpService:GenerateGUID(false),
		nil,
		#players < info.teamSize * 2
	)
end

-- A pad or admin match already has its sides. Use the same reserved-server launch as matchmaking.
function QueueService.launchFixedTeams(
	mode: string,
	sides: { { Player } },
	bots: boolean?,
	noRematch: boolean?
): boolean
	local info = Config.MODE_BY_ID[mode]
	if not info or not info.enabled or #sides ~= 2 then
		return false
	end
	local players: { Player } = {}
	local teams: { { number } } = { {}, {} }
	for side, members in sides do
		if #members > info.teamSize or (not bots and #members ~= info.teamSize) then
			return false
		end
		for _, player in members do
			local state = states[player]
			if
				player.Parent ~= Players
				or PlayZone.get(player) ~= "Lobby"
				or not state
				or state.status ~= "idle"
				or table.find(players, player)
			then
				return false
			end
			table.insert(players, player)
			table.insert(teams[side], player.UserId)
		end
	end
	if #players == 0 then
		return false
	end
	task.spawn(
		startLaunch,
		info,
		players,
		teams,
		HttpService:GenerateGUID(false),
		nil,
		bots,
		true,
		noRematch
	)
	return true
end

-- The global matchmaker matched one of our groups.
local function onGlobalMatch(ticket: string, match: GlobalQueue.MatchInfo)
	local info = Config.MODE_BY_ID[match.mode]
	local found: Matchmaker.Entry? = nil
	for _, queue in queues do
		for _, entry in queue do
			if entry.ticket == ticket then
				found = entry
				break
			end
		end
	end
	if not info or not found then
		return -- cancelled meanwhile: the match server gives the seat to a bot
	end
	removeEntry(found)
	local players: { Player } = {}
	for _, p in found.players do
		local s = states[p]
		if
			p.Parent == Players
			and canPlay(p)
			and s
			and s.status == "searching"
			and s.mode == match.mode
		then
			table.insert(players, p)
		elseif p.Parent == Players and s and s.status == "searching" and s.mode == match.mode then
			setState(p, "idle")
		end
	end
	if #players > 0 then
		startLaunch(info, players, match.teams, match.id, match.rsid, match.bots)
	end
end

local WRITE_BACKOFF = { 2, 4 }

-- Writes a queued group's global ticket (yields; the group may be gone by then).
local function writeTicket(mode: string, entry: Matchmaker.Entry)
	if not GlobalQueue.isOn() or writingTickets[entry] then
		return
	end
	writingTickets[entry] = true
	local users: { number } = {}
	for _, p in entry.players do
		table.insert(users, p.UserId)
	end
	for attempt = 1, 3 do
		local queue = queues[mode]
		if not queue or not table.find(queue, entry) or entry.ticket then
			break
		end
		local ticket = GlobalQueue.add(mode, users, os.clock() - entry.since)
		if ticket then
			local latestQueue = queues[mode]
			if latestQueue and table.find(latestQueue, entry) and not entry.ticket then
				entry.ticket = ticket
			else
				GlobalQueue.remove(ticket)
			end
			break
		end
		if attempt < 3 then
			task.wait(WRITE_BACKOFF[attempt])
		end
	end
	writingTickets[entry] = nil
end

local function tick()
	local now = os.clock()
	if GlobalQueue.isOn() then
		updateCounts() -- the global matchmaker does the matching
		for _, info in Config.MODES do
			local unticketed: { Matchmaker.Entry } = {}
			for _, entry in queues[info.id] do
				local waited = now - entry.since
				local ticket = entry.ticket
				if ticket and waited >= fillFor(info) + GLOBAL_GIVE_UP then
					-- the global matchmaker should have bot-filled long ago: stop waiting on it
					entry.ticket = nil
					GlobalQueue.remove(ticket)
					localOnly[entry] = true
				end
				if entry.ticket == nil then
					if not localOnly[entry] and not writingTickets[entry] and waited >= 4 then
						task.spawn(writeTicket, info.id, entry)
					end
					if waited >= fillFor(info) + 5 then
						localOnly[entry] = true
						table.insert(unticketed, entry)
					end
				end
			end
			if #unticketed > 0 then
				local pick = Matchmaker.pick(unticketed, info.teamSize, now, fillFor(info))
				if pick then
					task.spawn(launch, info, pick)
				end
			end
		end
		return
	end
	for _, info in Config.MODES do
		local pick = Matchmaker.pick(queues[info.id], info.teamSize, now, fillFor(info))
		if pick then
			task.spawn(launch, info, pick)
		end
	end
end

-- Onboarding_v3 "Match 1 queued" field 1: did they move in the lobby before pressing PLAY ("moved") or not ("still").
local function movedLabel(player: Player): string
	return if Telemetry.onboardingV3Sent(player, Telemetry.V3.FIRST_MOVE) then "moved" else "still"
end

-- Puts a group in a mode's queue (keeping `since` when it re-forms).
local function enqueue(members: { Player }, info: Config.ModeInfo, since: number)
	local entry: Matchmaker.Entry = { players = members, since = since }
	insertEntry(info.id, entry)
	task.spawn(writeTicket, info.id, entry)
	local sinceServer = serverNow() - (os.clock() - since)
	for _, m in members do
		setState(m, "searching", info.id)
		Telemetry.queueStart(m, info.id)
		local matches = StateValues.get(m, "Matches")
		if info.id == OnboardingConfig.BEGINNER_MODE and matches == 0 then
			Telemetry.onboarding(m, 2)
			Telemetry.onboardingV3(m, Telemetry.V3.M1_QUEUED, movedLabel(m))
			Telemetry.firstSession(m, "play")
		elseif matches == 1 then
			Telemetry.onboarding(m, 17)
			Telemetry.firstSession(m, "play2", info.id)
		elseif matches == 2 then
			Telemetry.firstSession(m, "play3", info.id)
		end
		StateValues.set(m, "QueueSince", sinceServer)
	end
end

-- Everyone in the group must be free to queue (idle, or searching: a new
-- PLAY moves them).
local function free(members: { Player }): boolean
	for _, m in members do
		local s = states[m]
		if
			m.Parent ~= Players
			or not canPlay(m)
			or not s
			or (s.status ~= "idle" and s.status ~= "searching")
		then
			return false
		end
	end
	return true
end

join = function(player: Player, info: Config.ModeInfo)
	-- only from the lobby or the arena (a player in a hosted match or a pad duel can't queue)
	if not canPlay(player) then
		return
	end
	player:SetAttribute("OnbNextMatch", nil) -- a parked NEXT MATCH (onRequeue) is used up by any search
	local members = Parties.members(player)
	if members[1] ~= player then
		send(player, { kind = "info", text = "Your party leader starts the search" })
		return
	end
	if #members > info.teamSize then
		send(player, {
			kind = "failed",
			text = `Your party has {#members} players: pick {#members}V{#members}`,
		})
		return
	end
	if not levelOk(members, info) then
		send(player, {
			kind = "failed",
			text = `{info.title} is for players below level {info.maxLevel}`,
		})
		return
	end
	local current, mode = entryOf(player)
	if current and mode == info.id and #current.players == #members then
		return
	end
	if not free(members) then
		send(player, { kind = "failed", text = "Someone in your party is busy" })
		return
	end
	for _, m in members do
		removeFromQueue(m) -- switching modes restarts the wait
	end
	enqueue(members, info, os.clock())
	for i, m in members do
		if i > 1 then
			send(m, {
				kind = "info",
				text = `{string.upper(player.DisplayName)} started a {string.upper(info.id)} search`,
			})
		end
	end
	updateCounts()
	tick()
end

-- Anyone in a queued party can cancel; it stops for the whole party.
local function leave(player: Player)
	local state = states[player]
	if not state or state.status ~= "searching" then
		return
	end
	local entry = removeFromQueue(player)
	for _, m in if entry then entry.players else { player } do
		if m.Parent == Players and states[m] then
			setState(m, "idle")
			Telemetry.queueStop(m, "Queue cancelled")
			Telemetry.firstSession(m, "cancelled")
			if m ~= player then
				send(m, {
					kind = "info",
					text = `{string.upper(player.DisplayName)} stopped the search`,
				})
			end
		end
	end
	updateCounts()
end

-- A party changed (someone joined or left it, or this server): each queued
-- group holding one of these players re-forms around its leader's current
-- party in the same mode and keeps its wait, or stops if it no longer fits.
type Redo = { leader: Player, mode: string, since: number, was: { Player } }

local function onPartyChanged(players: { Player })
	local redo: { Redo } = {}
	for _, p in players do
		local entry, mode = entryOf(p)
		if entry and mode then
			removeEntry(entry)
			for _, m in entry.players do
				if m.Parent == Players and states[m] then
					setState(m, "idle")
				end
			end
			table.insert(
				redo,
				{ leader = entry.players[1], mode = mode, since = entry.since, was = entry.players }
			)
		end
	end
	for _, r in redo do
		local info = Config.MODE_BY_ID[r.mode]
		-- the old leader left: the next one still here takes the group on
		local anchor: Player? = nil
		for _, m in r.was do
			if Parties.isHere(m) and states[m] then
				anchor = m
				break
			end
		end
		if not anchor or entryOf(anchor) then
			continue
		end
		local members = Parties.members(anchor)
		if info and #members <= info.teamSize and free(members) and levelOk(members, info) then
			enqueue(members, info, r.since)
			for _, m in members do
				if not table.find(r.was, m) then
					send(m, {
						kind = "info",
						text = `You joined your party's {string.upper(info.id)} search`,
					})
				end
			end
		else
			for _, m in r.was do
				if m.Parent == Players and states[m] and not entryOf(m) then
					send(m, { kind = "failed", text = "Your party changed, so the search stopped" })
				end
			end
		end
	end
	if #redo > 0 then
		updateCounts()
		tick()
	end
end

-- Rejected requests are dropped and counted, never kicked; a summary is
-- logged once per interval (LihFolk: Rate Limiting and Abuse Prevention;
-- False Positives Lag and Fair Enforcement).
local rejects: { [string]: number } = {}

local function reject(reason: string)
	rejects[reason] = (rejects[reason] or 0) + 1
end

local function onRequest(player: Player, action: unknown, mode: unknown)
	if not limiter:allow(player, "QueueRequest") then
		reject("rate")
		return
	end
	if typeof(action) ~= "string" then
		reject("badAction")
		return
	end
	if action == "join" then
		autoRetried[player] = nil
		if typeof(mode) ~= "string" or #mode > 16 then
			reject("badMode")
			return
		end
		local info = Config.MODE_BY_ID[mode :: string]
		if info and info.enabled then
			Telemetry.event(player, "PlayMenu", 1, info.id)
			join(player, info)
		else
			reject("unknownMode")
		end
	elseif action == "leave" then
		autoRetried[player] = nil
		leave(player)
	else
		reject("badAction")
	end
end

-- Play Again from the match-end screen (Services/MatchEndService in the match
-- place): TeleportData `{ v = 1, from = "match", requeue = mode }` puts the
-- player straight back in that mode's queue. TeleportData travels through
-- the client, so it's only a request to do what the PLAY button does anyway.
local function requeueFromMatch(player: Player)
	local ok, joinData = pcall(function()
		return player:GetJoinData()
	end)
	if not ok or typeof(joinData) ~= "table" then
		return
	end
	-- From a match server (a reserved server of this same place).
	if joinData.SourcePlaceId ~= game.PlaceId or joinData.SourceGameId ~= game.GameId then
		return
	end
	local data = (joinData :: any).TeleportData
	if typeof(data) ~= "table" or data.from ~= "match" then
		return
	end
	local mode = data.requeue
	if typeof(mode) ~= "string" or #mode > 16 then
		return
	end
	local info = Config.MODE_BY_ID[mode]
	if info and info.maxLevel then
		-- Beginner 2v2 grown out of (or a party member is): the normal mode of that size
		local t0 = os.clock()
		while not PlayerData.ready(player) and player.Parent == Players and os.clock() - t0 < 15 do
			task.wait(0.25)
		end
		if not levelOk(Parties.members(player), info) then
			info = Config.MODE_BY_ID[`{info.teamSize}v{info.teamSize}`]
		end
	end
	if info and info.enabled and Parties.leader(player) == player then
		if data.cancelled == true then
			send(
				player,
				{ kind = "info", text = "Previous match took too long to load — re-queueing!" }
			)
		end
		join(player, info)
	end
end

local function onPlayerAdded(player: Player)
	setState(player, "idle")
	task.defer(requeueFromMatch, player)
end

-- The server's own search for a player (FirstSessionService: a new save on the duel side is queued for Beginner 2v2
-- on arrival). The same checks as the PLAY button; false when the mode is off or they can't search now.
function QueueService.joinFor(player: Player, mode: string): boolean
	local info = Config.MODE_BY_ID[mode]
	local state = states[player]
	if
		not info
		or not info.enabled
		or not state
		or state.status ~= "idle"
		or not canPlay(player)
	then
		return false
	end
	join(player, info)
	local now = states[player]
	return now ~= nil and now.status ~= "idle"
end

function QueueService.resetOnboarding(player: Player)
	player:SetAttribute("OnbNextMatch", nil)
	local state = states[player]
	if state and state.status == "searching" then
		leave(player)
	end
end

function QueueService.init()
	queueEvent = LobbyNet.event("QueueEvent")
	StateValues.set(LobbyNet.folder, "BotFillAfter", FILL_AFTER)
	updateCounts()
	Launcher.init()
end

function QueueService.start()
	LobbyNet.event("QueueRequest").OnServerEvent:Connect(onRequest)
	PlayZone.changed:Connect(function(player: Player, zone: string)
		if zone ~= "Lobby" and not canPlay(player) then
			leave(player) -- (a search goes on in the arena)
		end
	end)
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, p in Players:GetPlayers() do
		onPlayerAdded(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		-- a queued party's rest is re-formed by Parties.onChanged
		local entry = entryOf(player)
		if entry and #entry.players == 1 then
			removeEntry(entry)
			updateCounts()
		end
		states[player] = nil
		autoRetried[player] = nil
		limiter:forget(player)
	end)
	Parties.onChanged(onPartyChanged)
	Parties.start()
	-- Play Again from a hosted match (Server MatchHost): that mode's queue, from this server's lobby; Beginner
	-- grown out of falls back to the normal mode of that size.
	task.spawn(function()
		local server = game:GetService("ServerScriptService"):WaitForChild("Server", 10)
		local services = server and server:FindFirstChild("Services")
		local host = services and services:FindFirstChild("MatchHost")
		if not (host and host:IsA("ModuleScript")) then
			return
		end
		local mod = require(host) :: any
		matchHostRef = mod
		mod.onRequeue(function(player: Player, mode: string)
			local info = Config.MODE_BY_ID[mode]
			if info and info.maxLevel and not levelOk(Parties.members(player), info) then
				info = Config.MODE_BY_ID[`{info.teamSize}v{info.teamSize}`]
			end
			-- sendHome sets the zone first; give it a beat
			local t0 = os.clock()
			while
				PlayZone.get(player) ~= "Lobby"
				and player.Parent == Players
				and os.clock() - t0 < 5
			do
				task.wait(0.2)
			end
			if info and info.enabled and Parties.leader(player) == player then
				join(player, info)
			end
		end)
	end)
	local rules = {}
	for _, m in Config.MODES do
		if m.enabled then
			table.insert(
				rules,
				{ id = m.id :: string, teamSize = m.teamSize, fillAfter = fillFor(m) }
			)
		end
	end
	GlobalQueue.onMatched(onGlobalMatch)
	task.spawn(GlobalQueue.start, rules, FILL_AFTER)
	game:BindToClose(GlobalQueue.releaseAll)
	task.spawn(function()
		while true do
			task.wait(Config.rejectLogInterval)
			if next(rejects) then
				local parts = {}
				for reason, n in rejects do
					table.insert(parts, `{reason}={n}`)
				end
				warn(
					`[Queue] rejected QueueRequest in the last {Config.rejectLogInterval} s: {table.concat(
						parts,
						", "
					)}`
				)
				table.clear(rejects)
			end
		end
	end)
	while true do
		task.wait(Config.tickInterval)
		-- one bad tick (an odd state after a leave) must not end matchmaking for the server
		local ok, err = pcall(tick)
		if not ok then
			warn(`[Queue] tick failed: {err}`)
		end
	end
end

return QueueService
