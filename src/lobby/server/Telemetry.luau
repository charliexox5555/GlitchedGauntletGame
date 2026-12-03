--!strict
-- Gameplay never waits on Roblox Analytics. Events are owned by the server.
local Analytics = game:GetService("AnalyticsService")
local Http = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local live = not game:GetService("RunService"):IsStudio()

local AdminConfig = require(ReplicatedStorage.Shared.Config.Admin)
local MatchConfig = require(ReplicatedStorage.Shared.Config.Match)
local OnbConfig = require(ReplicatedStorage.Shared.Config.Onboarding)
local ServerRole = require(ReplicatedStorage.Shared.ServerRole)
local StateValues = require(ReplicatedStorage.Shared.StateValues)

local Telemetry = {}
local caseCohort: { [Player]: { [number]: boolean } } = {}
local searches: { [Player]: { id: string, mode: string, at: number } } = {}
-- Onboarding_v2 (2026-11-26, vault/01 Design/First Ten Minutes.md): the First Ten Minutes flow as its own funnel,
-- next to the old Onboarding one (kept so the two can be compared). One session per player (their UserId), the
-- same new-player cohort. Most steps ride on the old steps (V2_FROM_OLD); the rest are sent directly.
local FUNNEL_V2 = "Onboarding_v2"
local stepsV2 = {
	"Save ready",
	"Match 1 launched",
	"M1 R1 fight (no pick)",
	"M1 R1 done",
	"M1 R2 fight (2-card pick)",
	"M1 R3 fight (Glitched card)",
	"Match 1 saved",
	"Back in lobby",
	"Free case opened",
	"Match 2 R1 fight",
	"Match 2 saved",
	"Lobby after match 2",
	"Match 3 started",
}
Telemetry.V2 = table.freeze({ LOBBY_AFTER_MATCH_2 = 12, MATCH_3_STARTED = 13 })
local V2_FROM_OLD: { [number]: number } = {
	[1] = 1,
	[2] = 2,
	[4] = 3,
	[5] = 4,
	[6] = 5,
	[8] = 6,
	[12] = 7,
	[13] = 8,
	[15] = 9,
	[18] = 10,
	[19] = 11,
}
local cohortV2: { [Player]: { [number]: boolean } } = {}

-- Onboarding_v3 (2026-11-27, vault/04 Tech/Onboarding Funnel v3.md): today's flow (first match first to 4, the
-- player's own guns, no free case, onboarding matches on reserved servers), with steps for the loading screen,
-- the lobby, the queue and the teleport. One session per player (their UserId). The cohort: a brand-new save
-- (onb.analytics) with fewer than 3 matches saved when it loads.
-- Each step is sent once per player per server, forward only (never one below the furthest sent), and only at its
-- saved-match count, so a step that re-happens on the next server (Save ready on the reserved one) is never sent
-- out of place. Roblox counts a repeated step once and counts skipped steps as passed, so a 4-0 match 1 passes
-- R5-R7 and a player who goes straight to match 2 passes the Locker steps.
-- Steps sent before the save loads (the hosted arrival) wait for it and are dropped if not in the cohort.
local FUNNEL_V3 = "Onboarding_v3"
local V3_COHORT_BELOW = 3 -- matches saved at load
local V3_MAX_ROUNDS = 7 -- match 1 was first to 4 while Onboarding_v3 was the funnel: its step numbers stay
local M1_MAX_ROUNDS = MatchConfig.ROUNDS_TO_WIN * 2 - 1
type StepV3 = { title: string, min: number, max: number, hub: boolean }
local stepsV3: { StepV3 } = {}
local function addV3(title: string, min: number, max: number, hub: boolean?): number
	table.insert(stepsV3, { title = title, min = min, max = max, hub = hub == true })
	return #stepsV3
end
local ANY = math.huge
local V3_SAVE_READY = addV3("Save ready", 0, 0, true)
local V3_LOADING_CLOSED = addV3("Loading screen closed", 0, 0, true)
local V3_FIRST_MOVE = addV3("First move in lobby", 0, 0, true)
local V3_M1_QUEUED = addV3("Match 1 queued", 0, 0, true)
local V3_M1_ARRIVED = addV3("Match 1 server reached", 0, 0)
local V3_M1_ROUND_1 = #stepsV3 + 1
for round = 1, V3_MAX_ROUNDS do
	addV3(`M1 R{round} live`, 0, 0)
	addV3(`M1 R{round} done`, 0, 0)
end
local V3_M1_SAVED = addV3("Match 1 saved", 1, 1)
local V3_LOBBY_AFTER_M1 = addV3("Back in lobby", 1, 1)
local V3_LOCKER_SHOWN = addV3("Locker callout shown", 1, ANY)
local V3_LOCKER_OPENED = addV3("Locker opened from callout", 1, ANY)
local V3_FIRST_GUN = addV3("First gun unlocked", 1, ANY)
local V3_M2_STARTED = addV3("Match 2 started", 1, 1)
local V3_M2_SAVED = addV3("Match 2 saved", 2, 2)
local V3_M3_STARTED = addV3("Match 3 started", 2, 2)
Telemetry.V3 = table.freeze({
	SAVE_READY = V3_SAVE_READY,
	LOADING_CLOSED = V3_LOADING_CLOSED,
	FIRST_MOVE = V3_FIRST_MOVE,
	M1_QUEUED = V3_M1_QUEUED,
	M1_ARRIVED = V3_M1_ARRIVED,
	M1_SAVED = V3_M1_SAVED,
	LOBBY_AFTER_M1 = V3_LOBBY_AFTER_M1,
	LOCKER_SHOWN = V3_LOCKER_SHOWN,
	LOCKER_OPENED = V3_LOCKER_OPENED,
	FIRST_GUN = V3_FIRST_GUN,
	M2_STARTED = V3_M2_STARTED,
	M2_SAVED = V3_M2_SAVED,
	M3_STARTED = V3_M3_STARTED,
})
-- Onboarding_v4 (2026-11-29, vault/04 Tech/Onboarding Funnel v4.md): the practice lane, the player's own first
-- queue, the first gun and the second match. The same cohort as v3 (a brand-new save under 3 matches), each step
-- once per player per server, forward only, at its saved-match count. Roblox shows a skipped step as passed, so
-- every step that really happened is ALSO a custom event "FS4 <step>" (value = seconds since join): count those for
-- actual outcomes, and the branches (skip, keep, cancelled) which are events only. (The round steps after round 1
-- are funnel steps only: `quiet`.)
-- Fields: 1 the step's own label, 2 device, 3 place version.
local FUNNEL_V4 = "Onboarding_v4"
type StepV4 = { id: string, title: string, min: number, max: number, quiet: boolean }
local stepsV4: { StepV4 } = {}
local indexV4: { [string]: number } = {}
local function addV4(id: string, title: string, min: number, max: number, quiet: boolean?)
	table.insert(stepsV4, { id = id, title = title, min = min, max = max, quiet = quiet == true })
	indexV4[id] = #stepsV4
end
addV4("join", "Save ready", 0, 0)
addV4("lane", "Practice started", 0, 0)
addV4("loaded", "Loading screen closed", 0, 0)
addV4("control", "Ready to fire", 0, 0)
addV4("hit", "First hit", 0, 0)
addV4("pick", "Card picked", 0, 0)
addV4("power", "Frost slowed the rival", 0, 0)
addV4("dash", "Movement power used", 0, 0)
addV4("burn", "Third power burned the rival", 0, 0)
addV4("glitch", "Glitched power landed", 0, 0)
addV4("lesson", "Practice over", 0, 0) -- label done / skip / failed
addV4("lobby", "Lobby on screen", 0, 0)
addV4("moved", "First move in lobby", 0, 0)
addV4("play", "Play pressed", 0, 0)
addV4("found", "Match found", 0, 0)
addV4("arrived", "Match server reached", 0, 0)
addV4("live", "M1 R1 live", 0, 0) -- label: humans on the other side / own side ("1v1", "0v1", ...)
addV4("r1done", "M1 R1 done", 0, 0, true)
for round = 2, M1_MAX_ROUNDS do
	addV4(`r{round}live`, `M1 R{round} live`, 0, 0, true)
	addV4(`r{round}done`, `M1 R{round} done`, 0, 0, true)
end
addV4("saved", "First match saved", 1, 1) -- label won / lost
addV4("back", "Back in lobby", 1, 1)
addV4("offer", "First gun offered", 1, math.huge)
addV4("locker", "Locker opened from the offer", 1, math.huge)
addV4("gun", "First gun choice", 1, math.huge) -- label unlock / keep
addV4("equip", "New gun equipped", 1, math.huge)
addV4("play2", "Second match queued", 1, 1) -- label: mode
addV4("live2", "Second match live", 1, 1)
addV4("saved2", "Second match saved", 2, 2)
addV4("back2", "Lobby after match 2", 2, 2)
addV4("pack", "Free pack opened", 2, math.huge)
addV4("play3", "Third match queued", 2, 2) -- label: mode
addV4("live3", "Third match live", 2, 2)

type V3State = { sent: { [number]: boolean }, furthest: number, loadMatches: number }
local cohortV4: { [Player]: V3State } = {}
local pendingV4: { [Player]: { { id: string, label: string? } } } = {}
local joinedAt: { [Player]: number } = {}
local cohortV3: { [Player]: V3State } = {}
local decidedV3: { [Player]: boolean } = {}
local pendingV3: { [Player]: { { step: number, label: string? } } } = {}
local PENDING_MAX = 8
-- Studio test switch: Workspace attribute TelemetryLog = true prints the Onboarding_v2 and v3 steps (nothing is
-- sent from Studio).
local function studioLog(): boolean
	return not live and workspace:GetAttribute("TelemetryLog") == true
end
local warnAfter = 0

local function emit(player: Player, fn: () -> ())
	if live and not AdminConfig.isAllowed(player.UserId) then
		task.defer(function()
			local ok, err = pcall(fn)
			if not ok and os.clock() >= warnAfter then
				warnAfter = os.clock() + 60
				warn("[Analytics] " .. tostring(err))
			end
		end)
	end
end

-- Creator Hub accepts ten named funnels. Keep the arena launch and active duel paths in those slots.
-- Onboarding_v4 is retired (2026-12-03): it describes the Nov 29 duel-first session, so since the arena-first
-- session its "Ready to fire" step counts every straight-in player as lost and "First move in lobby" every
-- practice player walked into the arena. Its steps still go out as `FirstSessionStep` events.
local FUNNELS: { [string]: boolean } = table.freeze({
	Arena_v1 = true,
	FirstArena_v2 = true,
	OnboardingPractice_v1 = true,
	OnboardingStraight_v1 = true,
	ArenaMatch_v1 = true,
	TeamMatch_v1 = true,
	FirstDuel_v1 = true,
	Matchmaking = true,
	Match = true,
	MapFlow = true,
})

-- Side ("practice" / "straight", Config/Onboarding SIDES; nil for a save from before it) and what they are playing
-- ("ffa" / "tdm" / "duel", nil in the lobby): on every event from the moment they are known, in the first free custom
-- fields from the back: field 3 the side, field 2 the mode (an event with its own third or second field keeps it).
local sides: { [Player]: string } = {}
local sideLabels: { [Player]: string } = {} -- what field 3 reports (Config/Onboarding SIDE_RUN)
local modes: { [Player]: string } = {}

-- `sideAt`: when the save was put on its side (os.time); a save from SIDE_RUN.from on reports the run's label.
function Telemetry.setSide(player: Player, side: string?, sideAt: number?)
	local here = player.Parent == Players
	sides[player] = if here then side else nil
	local run = OnbConfig.SIDE_RUN
	local inRun = here and side ~= nil and sideAt ~= nil and sideAt >= run.from
	sideLabels[player] = if inRun then (side :: string) .. run.suffix else nil
end

function Telemetry.sideOf(player: Player): string?
	return sides[player]
end

function Telemetry.setMode(player: Player, mode: string?)
	modes[player] = if player.Parent == Players then mode else nil
end

local function modeOf(player: Player): string?
	if player:GetAttribute("PlayZone") ~= "Match" then
		return nil
	end
	return modes[player] or "duel"
end

local function fields(player: Player, a: string?, b: string?, c: string?): { [string]: string }?
	local f1, f2, f3 = a, b or modeOf(player), c or sideLabels[player] or sides[player]
	local out: { [string]: string } = {}
	local any = false
	if f1 ~= nil and f1 ~= "" then
		out[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = f1
		any = true
	end
	if f2 ~= nil and f2 ~= "" then
		out[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = f2
		any = true
	end
	if f3 ~= nil and f3 ~= "" then
		out[Enum.AnalyticsCustomFieldKeys.CustomField03.Name] = f3
		any = true
	end
	return if any then out else nil
end

local function sendFunnel(
	player: Player,
	name: string,
	session: string,
	step: number,
	title: string,
	custom: { [string]: string }?
)
	if FUNNELS[name] then
		emit(player, function()
			Analytics:LogFunnelStepEvent(player, name, session, step, title, custom)
		end)
	end
end

function Telemetry.event(player: Player, name: string, value: number, label: string?)
	if studioLog() then
		print(
			`[Telemetry] {name} {value} ({label or ""} | {modeOf(player) or "-"} | {sides[player] or "-"})`
		)
	end
	local custom = fields(player, label)
	emit(player, function()
		Analytics:LogCustomEvent(player, name, value, custom)
	end)
end

local function sendV3(
	player: Player,
	state: V3State,
	step: number,
	label: string?,
	matches: number?
)
	local def = stepsV3[step]
	if not def or state.sent[step] or step <= state.furthest then
		return
	end
	-- matches only go up: the published count, the count at load, or the caller's fresher one
	local published = StateValues.get(player, "Matches")
	local m = math.max(
		state.loadMatches,
		if typeof(published) == "number" then published else 0,
		matches or 0
	)
	if m < def.min or m > def.max or (def.hub and ServerRole.isHosted()) then
		return
	end
	state.sent[step] = true
	state.furthest = step
	if studioLog() then
		print(
			`[Telemetry] {FUNNEL_V3} {step}. {def.title}{if label then " (" .. label .. ")" else ""}`
		)
	end
	local id = tostring(player.UserId)
	local title = def.title
	sendFunnel(player, FUNNEL_V3, id, step, title, fields(player, label))
end

-- `matches`: the player's saved matches played (for Onboarding_v3: prog.matches at load).
function Telemetry.cohort(player: Player, enrolled: boolean, matches: number?)
	if studioLog() and enrolled and not cohortV2[player] then
		cohortV2[player] = {}
	end
	if decidedV3[player] or player.Parent ~= Players then
		return
	end
	decidedV3[player] = true
	local waiting = pendingV3[player]
	pendingV3[player] = nil
	local m = matches or 0
	if enrolled and m < V3_COHORT_BELOW and (live or studioLog()) then
		local state: V3State = { sent = {}, furthest = 0, loadMatches = m }
		cohortV3[player] = state
		for _, p in waiting or {} do
			sendV3(player, state, p.step, p.label)
		end
		local waitingV4 = pendingV4[player]
		cohortV4[player] = { sent = {}, furthest = 0, loadMatches = m }
		for _, p in waitingV4 or {} do
			Telemetry.firstSession(player, p.id, p.label)
		end
	end
	pendingV4[player] = nil
end

-- A step or branch of a new player's first session. `id` is a funnel step (above), or a branch that is only an event
-- ("cancelled", "failed", "keep", "skip"). `matches`: a fresher saved-match count than the published one.
function Telemetry.firstSession(player: Player, id: string, label: string?, matches: number?)
	Telemetry.practice(player, id, matches)
	local state = cohortV4[player]
	if not state then
		if not decidedV3[player] and player.Parent == Players then
			local waiting = pendingV4[player] or {}
			pendingV4[player] = waiting
			if #waiting < PENDING_MAX then
				table.insert(waiting, { id = id, label = label })
			end
		end
		return
	end
	local step = indexV4[id]
	if step then
		local def = stepsV4[step]
		local published = StateValues.get(player, "Matches")
		local m = math.max(
			state.loadMatches,
			if typeof(published) == "number" then published else 0,
			matches or 0
		)
		if state.sent[step] or m < def.min or m > def.max then
			return
		end
		state.sent[step] = true
	end
	local device = StateValues.get(player, "Device")
	local where = if typeof(device) == "string" then device else "?"
	local build = `v{game.PlaceVersion}`
	local since = math.round((os.clock() - (joinedAt[player] or os.clock())) * 10) / 10
	if studioLog() then
		print(
			`[Telemetry] {FUNNEL_V4} {if step then step else "-"}. {id}{if label
				then " (" .. label .. ")"
				else ""} +{since}s`
		)
	end
	if not (step and stepsV4[step].quiet) then
		local custom = fields(player, if label then `{id}: {label}` else id, where, build)
		emit(player, function()
			Analytics:LogCustomEvent(player, "FirstSessionStep", since, custom)
		end)
	end
	if step and step > state.furthest then
		state.furthest = step
		local title = stepsV4[step].title
		sendFunnel(
			player,
			FUNNEL_V4,
			tostring(player.UserId),
			step,
			title,
			fields(player, label, where, build)
		)
	end
end

-- The first match's rounds (round 1 live is the step "live", with who was there).
function Telemetry.firstSessionRound(player: Player, round: number, done: boolean)
	if round >= 1 and round <= M1_MAX_ROUNDS and (done or round > 1) then
		Telemetry.firstSession(player, `r{round}{if done then "done" else "live"}`)
	end
end

-- Where a join came from, in a small fixed set: a friend's game, a link with launch data, a teleport, or plain.
function Telemetry.source(player: Player): string
	local ok, data = pcall(function()
		return player:GetJoinData()
	end)
	if not ok or typeof(data) ~= "table" then
		return "?"
	end
	local d = data :: any
	if typeof(d.ReferredByPlayerId) == "number" and d.ReferredByPlayerId > 0 then
		return "friend"
	elseif typeof(d.SourceGameId) == "number" and d.SourceGameId > 0 then
		return "teleport"
	elseif typeof(d.LaunchData) == "string" and d.LaunchData ~= "" then
		return "link"
	end
	return "direct"
end

-- One Onboarding_v3 step (Telemetry.V3). `label`: custom field 1 (a small fixed set only). `matches`: the saved
-- matches played when the caller knows a fresher count than the published one (just after a match saved).
function Telemetry.onboardingV3(player: Player, step: number, label: string?, matches: number?)
	local state = cohortV3[player]
	if state then
		sendV3(player, state, step, label, matches)
	elseif not decidedV3[player] and player.Parent == Players then
		local waiting = pendingV3[player]
		if not waiting then
			waiting = {}
			pendingV3[player] = waiting
		end
		if #waiting < PENDING_MAX then
			table.insert(waiting, { step = step, label = label })
		end
	end
end

-- Match 1's rounds (Onboarding_v3 "M1 R<n> live" / "done"); rounds past the longest first-to-N match are ignored.
function Telemetry.onboardingV3Round(player: Player, round: number, done: boolean)
	if round >= 1 and round <= V3_MAX_ROUNDS then
		Telemetry.onboardingV3(player, V3_M1_ROUND_1 + (round - 1) * 2 + (if done then 1 else 0))
	end
end

-- This Onboarding_v3 step was sent to this player on this server.
function Telemetry.onboardingV3Sent(player: Player, step: number): boolean
	local state = cohortV3[player]
	return state ~= nil and state.sent[step] == true
end

-- One Onboarding_v2 step (each once per player; only the new-player cohort). `label`: custom field 1.
function Telemetry.onboardingV2(player: Player, step: number, label: string?)
	local sent = cohortV2[player]
	local title = stepsV2[step]
	if sent and title and not sent[step] then
		sent[step] = true
		if studioLog() then
			print(
				`[Telemetry] {FUNNEL_V2} {step}. {title}{if label then " (" .. label .. ")" else ""}`
			)
		end
		local id = tostring(player.UserId)
		sendFunnel(player, FUNNEL_V2, id, step, title, fields(player, label))
	end
end

function Telemetry.onboarding(player: Player, step: number)
	local v2 = V2_FROM_OLD[step]
	if v2 then
		-- the free case: did they ask for the next match on match 1's end screen, or go to the lobby?
		local label = if step == 15
			then (if player:GetAttribute("OnbNextMatch") ~= nil then "next match" else "lobby")
			else nil
		Telemetry.onboardingV2(player, v2, label)
	end
end

function Telemetry.caseOnboarding(player: Player, step: number, title: string)
	if not live then
		return
	end
	local sent = caseCohort[player]
	if not sent then
		sent = {}
		caseCohort[player] = sent
	end
	if not sent[step] then
		sent[step] = true
		Telemetry.event(player, "LegacyCaseOnboardingStep", step, title)
	end
end

-- The arena (vault/05 Production/Arena Stats.md) ------------------------------------------------------------

-- One Explore event: field 1 a short detail, field 2 the mode and the map ("ffa BigArena"), field 3 the side.
function Telemetry.arenaEvent(
	player: Player,
	name: string,
	value: number,
	detail: string,
	mode: string
)
	if studioLog() then
		print(`[Telemetry] {name} {value} ({detail} | {mode} | {sides[player] or "-"})`)
	end
	local custom = fields(player, detail, mode)
	emit(player, function()
		Analytics:LogCustomEvent(player, name, value, custom)
	end)
end

-- Funnels of a person's first time in the arena: one session a player (their UserId), each step once a player a
-- server, forward only. Arena_v1 is for everybody; the other three are for a new save on its side: FirstArena_v2 from
-- "put on a side" for both (the two compare there), OnboardingPractice_v1 and OnboardingStraight_v1 with each path's
-- own steps up to the third match.
type Funnel = {
	name: string,
	side: string?,
	steps: { { id: string, title: string } },
	at: { [string]: number },
}
local arenaFunnels: { Funnel } = {}
local function addFunnel(name: string, side: string?, list: { { string } })
	local f: Funnel = { name = name, side = side, steps = {}, at = {} }
	for i, step in list do
		f.steps[i] = { id = step[1], title = step[2] }
		f.at[step[1]] = i
	end
	table.insert(arenaFunnels, f)
end
local FIGHT = {
	{ "in", "In the arena" },
	{ "pick", "First pick" },
	{ "fight", "First fight" },
	{ "kill", "First kill" },
	{ "death", "First death" },
	{ "respawn", "Respawned" },
	{ "end", "First match end" },
	{ "voted", "Voted" },
	{ "second", "Second match" },
	{ "third", "Third match" },
}
local function with(before: { { string } }, after: { { string } }): { { string } }
	local out = table.clone(before)
	for _, step in after do
		table.insert(out, step)
	end
	return out
end
addFunnel(
	"Arena_v1",
	nil,
	with({
		{ "join", "Joined the server" },
		{ "side", "Put on a side" },
		{ "offered", "Arena offered" },
	}, FIGHT)
)
-- The shared A/B funnel contains the match milestones in order. Combat and optional votes
-- still have their own events so Roblox's skipped-step handling cannot inflate those counts.
addFunnel("FirstArena_v2", "arena", {
	{ "side", "Put on a side" },
	{ "in", "In the arena" },
	{ "pick", "First pick" },
	{ "fight", "First fight" },
	{ "end", "First match end" },
	{ "second", "Second match" },
	{ "third", "Third match" },
})
addFunnel(
	"OnboardingPractice_v1",
	"practice",
	with({
		{ "side", "Put on a side" },
		{ "lane", "Practice started" },
		{ "control", "Ready to fire" },
		{ "hit", "First hit" },
		{ "card", "Card picked" },
		{ "power", "Frost slowed the rival" },
		{ "lesson", "Practice over" },
	}, FIGHT)
)
addFunnel(
	"OnboardingStraight_v1",
	"straight",
	with({
		{ "side", "Put on a side" },
		{ "offered", "Sent to the arena" },
	}, FIGHT)
)
-- The duel side (since 2026-12-03): queued for Beginner 2v2 on arrival. The match steps come from the reserved server
-- that hosts it (FirstSessionService labels the side there). Fed from Telemetry.firstSession (DUEL below).
addFunnel("FirstDuel_v1", "duel", {
	{ "side", "Put on a side" },
	{ "d_play", "Search started" },
	{ "d_found", "Match found" },
	{ "d_arrived", "Match server reached" },
	{ "d_live", "R1 live" },
	{ "d_r1", "R1 done" },
	{ "d_r2", "R2 done" },
	{ "d_r3", "R3 done" },
	{ "d_saved", "First match saved" },
	{ "d_live2", "Second match live" },
	{ "d_saved2", "Second match saved" },
	{ "d_live3", "Third match live" },
})
local arenaSent: { [Player]: { [string]: number } } = {} -- funnel -> the furthest step sent
local firstArenaVisit: { [Player]: boolean } = {}

function Telemetry.markFirstArenaVisit(player: Player)
	firstArenaVisit[player] = true
end

function Telemetry.arena(player: Player, id: string, label: string?)
	local sent = arenaSent[player]
	if not sent then
		if player.Parent ~= Players then
			return
		end
		sent = {}
		arenaSent[player] = sent
	end
	local side = sides[player]
	-- Roblox shows a skipped step as passed (a first death before a first kill), so each first is an event too: count
	-- those ("AR <step>", the value is seconds since they joined). New saves on a side only.
	if side and firstArenaVisit[player] and not sent["AR " .. id] and id ~= "join" then
		sent["AR " .. id] = 1
		Telemetry.event(
			player,
			"AR " .. id,
			math.floor(os.clock() - (joinedAt[player] or os.clock())),
			label
		)
	end
	for _, f in arenaFunnels do
		local step = f.at[id]
		if
			step
			and step > (sent[f.name] or 0)
			and (
				f.side == nil
				or (f.side == "arena" and (side == "practice" or side == "straight"))
				or f.side == side
			)
		then
			sent[f.name] = step
			local title = f.steps[step].title
			if studioLog() then
				print(`[Telemetry] {f.name} {step}. {title}`)
			end
			sendFunnel(player, f.name, tostring(player.UserId), step, title, fields(player, label))
		end
	end
end

-- The practice lane's steps (FirstSessionService) under the arena funnels' names.
local PRACTICE: { [string]: string } = {
	lane = "lane",
	control = "control",
	hit = "hit",
	pick = "card",
	power = "power",
	lesson = "lesson",
}
-- The first session's steps (Telemetry.firstSession) under FirstDuel_v1's names, for the duel side.
local DUEL: { [string]: string } = {
	play = "d_play",
	found = "d_found",
	arrived = "d_arrived",
	live = "d_live",
	r1done = "d_r1",
	r2done = "d_r2",
	r3done = "d_r3",
	saved = "d_saved",
	live2 = "d_live2",
	saved2 = "d_saved2",
	live3 = "d_live3",
}

function Telemetry.practice(player: Player, id: string, matches: number?)
	local step = PRACTICE[id]
	if step then
		Telemetry.arena(player, step)
	end
	local duel = DUEL[id]
	if duel and sides[player] == "duel" then
		-- the same saved-match window as Onboarding_v4's step (MatchService sends live, live2 and live3 together)
		local def = stepsV4[indexV4[id]]
		local published = StateValues.get(player, "Matches")
		local m = math.max(if typeof(published) == "number" then published else 0, matches or 0)
		if def and m >= def.min and m <= def.max then
			Telemetry.arena(player, duel)
		end
	end
end

local MATCH_STEPS = { "In", "1 minute", "3 minutes", "End", "Voted", "Next match" }
function Telemetry.arenaMatch(player: Player, teams: boolean, id: string, step: number)
	local name = if teams then "TeamMatch_v1" else "ArenaMatch_v1"
	if studioLog() then
		print(`[Telemetry] {name} {step}. {MATCH_STEPS[step]}`)
	end
	sendFunnel(
		player,
		name,
		id,
		step,
		MATCH_STEPS[step],
		fields(player, nil, if teams then "tdm" else "ffa")
	)
end

-- What both sides are compared on after the first match (vault/05 Production/Arena Stats.md): "NP <step>", the value is
-- the seconds since the last of these, field 1 what it was about. Each step once a visit, "next" (the next match
-- started) after each. Only for a save on a side, whether or not a guide was up.
local npAt: { [Player]: { at: number, last: string, sent: { [string]: boolean } } } = {}
local packPower: { [Player]: string } = {}

function Telemetry.resetArenaPreview(player: Player, side: string)
	arenaSent[player], npAt[player], packPower[player] = nil, nil, nil
	joinedAt[player] = os.clock()
	Telemetry.setMode(player, nil)
	Telemetry.setSide(player, side)
	Telemetry.markFirstArenaVisit(player)
	Telemetry.arena(player, "join")
	Telemetry.arena(player, "side", side)
	Telemetry.event(player, "PutOnSide", 1, side)
end
function Telemetry.newPlayer(player: Player, id: string, label: string?)
	if not sides[player] or player.Parent ~= Players then
		return
	end
	local s = npAt[player]
	if not s then
		s = { at = joinedAt[player] or os.clock(), last = "join", sent = {} }
		npAt[player] = s
	end
	local state = s :: any
	if id == "next" then
		if state.last == "join" or state.last == "next" then
			return
		end
		label = state.last
	elseif state.sent[id] then
		return
	end
	state.sent[id] = true
	local seconds = math.floor(os.clock() - state.at)
	state.at, state.last = os.clock(), id
	if id == "packOpen" and label then
		packPower[player] = label
	end
	if studioLog() then
		print(`[Telemetry] NP {id} {seconds}s ({label or ""} | {sides[player]})`)
	end
	Telemetry.event(player, "NP " .. id, seconds, label)
end

function Telemetry.packPowerOf(player: Player): string?
	return packPower[player]
end

-- A guide's step ("shown", "followed", "skipped"): the practice side only, in no funnel the two sides share.
function Telemetry.guide(player: Player, id: string, label: string?)
	if sides[player] == "practice" then
		Telemetry.event(player, "GD " .. id, 1, label)
	end
end

-- How long this visit lasts, and (a save on a side) the days it came back on.
local MINUTES = { 3, 5, 10, 20 }
function Telemetry.visit(player: Player, sideAt: number?, sessions: number?)
	if sideAt and sideAt > 0 then
		local day = os.time() // 86400 - sideAt // 86400
		if day == 1 or day == 3 or day == 7 then
			Telemetry.event(player, "Return", day, `D{day}`)
		end
		if sessions and day < 7 then
			Telemetry.event(player, "WeekSession", sessions, `D{day}`)
		end
	end
	for _, m in MINUTES do
		task.delay(m * 60, function()
			if player.Parent == Players then
				Telemetry.event(player, "SessionMinutes", m, `{m} min`)
			end
		end)
	end
end

function Telemetry.funnel(
	player: Player,
	name: string,
	id: string,
	step: number,
	title: string,
	label: string
)
	if name == "Case opening" then
		Telemetry.event(player, "CaseOpeningStep", step, `{title}: {label or ""}`)
		return
	end
	sendFunnel(player, name, id, step, title, fields(player, label))
end

function Telemetry.queueStart(player: Player, mode: string)
	Telemetry.event(
		player,
		"DuelQueued",
		1,
		mode .. (if modes[player] and modeOf(player) then " arena" else " lobby")
	)
	if live then
		local search = { id = Http:GenerateGUID(false), mode = mode, at = os.clock() }
		searches[player] = search
		Telemetry.funnel(player, "Matchmaking", search.id, 1, "Search started", mode)
	end
end

function Telemetry.queueStep(player: Player, step: number, title: string)
	local search = searches[player]
	if search then
		Telemetry.funnel(player, "Matchmaking", search.id, step, title, search.mode)
		if step == 2 then
			Telemetry.event(player, "Queue wait seconds", os.clock() - search.at, search.mode)
		end
	end
end

function Telemetry.queueStop(player: Player, reason: string)
	local search = searches[player]
	if search then
		searches[player] = nil
		Telemetry.event(player, reason, os.clock() - search.at, search.mode)
	end
end

function Telemetry.mapVoted(player: Player, mapName: string, mode: string)
	emit(player, function()
		Analytics:LogCustomEvent(player, "MapVoted", 1, fields(player, mapName, mode))
	end)
end

function Telemetry.mapPlayed(player: Player, mapName: string, mode: string)
	emit(player, function()
		Analytics:LogCustomEvent(player, "MapPlayed", 1, fields(player, mapName, mode))
	end)
end

function Telemetry.mapCompleted(player: Player, mapName: string, mode: string, rounds: number)
	emit(player, function()
		Analytics:LogCustomEvent(player, "MapCompleted", rounds, fields(player, mapName, mode))
	end)
end

function Telemetry.mapLeftEarly(player: Player, mapName: string, mode: string, round: number)
	emit(player, function()
		Analytics:LogCustomEvent(player, "MapLeftEarly", round, fields(player, mapName, mode))
	end)
end

-- A player left mid-match (MatchService.onLeave): value = the round, fields = the phase they left in
-- ("Draft", "Countdown", "Live", "RoundEnd", ...), their score "mine-theirs W/L/-" (the last round's result), and
-- "first" / "onboarding" / the mode, then ":" and the device ("first:Mobile"). Shows which gap loses players.
function Telemetry.matchLeft(
	player: Player,
	round: number,
	phase: string,
	score: string,
	kind: string
)
	emit(player, function()
		Analytics:LogCustomEvent(player, "MatchLeft", round, fields(player, phase, score, kind))
	end)
end

function Telemetry.mapFunnel(
	player: Player,
	matchKey: string,
	step: number,
	title: string,
	mapName: string,
	mode: string
)
	sendFunnel(player, "MapFlow", matchKey, step, title, fields(player, mapName, mode))
end

-- The Season 1 pass funnel (release 1, 2026-11-28): one funnel session per player per season, each step once
-- per server. Steps: 1 tier 1 reached, 2 first reward claimed, 3 premium prompted, 4 premium bought.
local SEASON_FUNNEL = "SeasonPass_S1"
local SEASON_STEPS = { "Tier 1 reached", "Reward claimed", "Premium prompted", "Premium bought" }
Telemetry.SEASON = table.freeze({ TIER1 = 1, CLAIMED = 2, PROMPTED = 3, BOUGHT = 4 })
local seasonSent: { [Player]: { [number]: boolean } } = {}

function Telemetry.season(player: Player, step: number)
	local title = SEASON_STEPS[step]
	local sent = seasonSent[player]
	if not sent then
		sent = {}
		seasonSent[player] = sent
	end
	if not title or sent[step] then
		return
	end
	sent[step] = true
	if studioLog() then
		print(`[Telemetry] {SEASON_FUNNEL} {step}. {title}`)
	end
	Telemetry.event(player, "SeasonPassStep", step, title)
end

-- A tier reached in a match (how far players get through the pass): the tier as the value.
function Telemetry.seasonTier(player: Player, tier: number)
	Telemetry.event(player, "Season tier", tier)
	if tier >= 1 then
		Telemetry.season(player, Telemetry.SEASON.TIER1)
	end
end

-- Level-up rewards paid in one write (Shared/LevelRewards): one custom event per reward kind, the amount as the
-- value, `source` "Player" (a player level) or "Gun" (a gun milestone) as the label.
function Telemetry.levelReward(
	player: Player,
	source: string,
	paid: { coins: number, tickets: number, items: { [string]: number } }
)
	if paid.coins > 0 then
		Telemetry.event(player, "Level reward coins", paid.coins, source)
	end
	if paid.tickets > 0 then
		Telemetry.event(player, "Level reward tickets", paid.tickets, source)
	end
	for id, n in paid.items do
		Telemetry.event(player, "Level reward item", n, `{source} {id}`)
	end
end

local function noteJoin(player: Player)
	joinedAt[player] = joinedAt[player] or os.clock()
	Telemetry.arena(player, "join")
end
Players.PlayerAdded:Connect(noteJoin)
for _, p in Players:GetPlayers() do
	noteJoin(p)
end

Players.PlayerRemoving:Connect(function(player)
	cohortV4[player] = nil
	pendingV4[player] = nil
	joinedAt[player] = nil
	task.delay(5, function() -- (the leaving match's last events still carry them)
		sides[player] = nil
		sideLabels[player] = nil
		modes[player] = nil
		arenaSent[player] = nil
		npAt[player] = nil
		packPower[player] = nil
		firstArenaVisit[player] = nil
	end)
	seasonSent[player] = nil
	cohortV2[player] = nil
	cohortV3[player] = nil
	decidedV3[player] = nil
	pendingV3[player] = nil
	caseCohort[player] = nil
	searches[player] = nil
end)

return Telemetry
