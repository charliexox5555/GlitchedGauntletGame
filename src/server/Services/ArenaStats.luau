--!strict
-- The arena's numbers for Analytics (vault/05 Production/Arena Stats.md says what each event means): what ArenaService
-- tells it, turned into the funnels and Explore events of LobbyServer/Telemetry. Decides nothing, pays nothing.
-- One per server (not part of a match's kit); it remembers each player's current match for the per-match funnel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ArenaPay = require(ReplicatedStorage.Shared.ArenaPay)
local Config = require(ReplicatedStorage.Shared.Config.Arena)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local Telemetry = require(ServerScriptService.LobbyServer.Telemetry) :: any

local ArenaStats = {}

export type Where = { teams: boolean, map: string, stage: number, id: string }

type Match = {
	id: string,
	teams: boolean,
	marks: number,
	ended: boolean,
	started: boolean,
	reset: number?,
}

local current: { [Player]: Match } = {}

local function matchesOf(player: Player): number
	local n = StateValues.get(player, "Matches")
	return if typeof(n) == "number" then n else 0
end

local function modeOf(w: Where): string
	return (if w.teams then "tdm " else "ffa ") .. w.map
end

local function event(player: Player, name: string, value: number, detail: string?, w: Where)
	Telemetry.arenaEvent(player, name, value, detail or "", modeOf(w))
end

-- The per-match funnel (ArenaMatch_v1, TeamMatch_v1): 1 in, 2 one minute, 3 three minutes, 4 end, 5 voted, 6 next match.
local function step(player: Player, m: Match, n: number)
	Telemetry.arenaMatch(player, m.teams, `{m.id}:{player.UserId}`, n)
end

-- They are in the arena (the first cards are up).
function ArenaStats.entered(player: Player, live: boolean, w: Where)
	Telemetry.setMode(player, modeOf(w))
	local last = current[player]
	local reset = StateValues.get(player, "OnbResetSeq")
	if last and last.reset == reset and last.id ~= w.id and last.ended then
		step(player, last, 6)
	end
	Telemetry.arena(player, "in", if live then "live" else "start")
	if last and last.id == w.id and last.reset == reset then
		return
	end
	local m: Match = {
		id = w.id,
		teams = w.teams,
		marks = 0,
		ended = false,
		started = false,
		reset = if typeof(reset) == "number" then reset else nil,
	}
	current[player] = m
	step(player, m, 1)
end

-- Use the same accumulated live time as rewards, including across a return to this match.
function ArenaStats.played(player: Player, matchId: string, seconds: number)
	local m = current[player]
	if not m or m.id ~= matchId or m.ended then
		return
	end
	for i = m.marks + 1, #Config.MATCH_STAT_MARKS do
		if seconds < Config.MATCH_STAT_MARKS[i] then
			break
		end
		m.marks = i
		step(player, m, i + 1)
	end
end

-- A body in the fight: their first is the first fight, the one after a death is the respawn.
function ArenaStats.up(player: Player, deaths: number, w: Where)
	Telemetry.arena(player, if deaths == 0 then "fight" else "respawn")
	local currentMatch = current[player]
	if not currentMatch or currentMatch.id ~= w.id or currentMatch.started then
		return
	end
	currentMatch.started = true
	Telemetry.newPlayer(player, "next")
	local matches = matchesOf(player)
	if matches >= 1 then
		Telemetry.arena(player, "second")
	end
	if matches >= 2 then
		Telemetry.arena(player, "third")
	end
end

function ArenaStats.kill(player: Player, _w: Where)
	Telemetry.arena(player, "kill")
end

function ArenaStats.death(player: Player, _w: Where)
	Telemetry.arena(player, "death")
end

function ArenaStats.picked(player: Player, power: string, level: string, w: Where)
	Telemetry.arena(player, "pick")
	if Telemetry.packPowerOf(player) == power then
		Telemetry.newPlayer(player, "power", power)
	end
	event(player, "PowerPicked", tonumber(string.sub(level, 2, 2)) or 1, power, w)
end

-- The first use of each power in a match.
function ArenaStats.used(player: Player, power: string, w: Where)
	event(player, "PowerUsed", 1, power, w)
end

function ArenaStats.multi(player: Player, n: number, w: Where)
	event(player, "Multi", n, `x{math.min(n, 5)}`, w)
end

-- KnifeKill, SpawnDeath, Fall: one each, the stage as the detail.
function ArenaStats.simple(player: Player, name: string, value: number, w: Where)
	event(player, name, value, `s{w.stage}`, w)
end

local function placeText(m: ArenaPay.Match): string
	if m.teams then
		return if m.won then "won" else "lost"
	end
	return if m.place <= 3 then `p{m.place}` elseif m.place <= m.fighters // 2 then "top" else "low"
end

local function minutes(player: Player, m: ArenaPay.Match, w: Where)
	event(
		player,
		"MatchMinutes",
		math.floor(m.seconds / 6) / 10,
		if m.botsOnly then "bots" else "people",
		w
	)
end

function ArenaStats.matchEnd(
	player: Player,
	m: ArenaPay.Match,
	joinedStage: number,
	owed: number,
	w: Where
)
	event(player, "ArenaMatchEnd", m.kills, `{placeText(m)} s{joinedStage}`, w)
	event(player, "OwedPicksLeft", owed, nil, w)
	minutes(player, m, w)
	if ArenaPay.counts(m) then
		Telemetry.arena(player, "end")
	end
	local c = current[player]
	if c and c.id == w.id then
		c.ended = true
		step(player, c, 4)
	end
end

function ArenaStats.quit(player: Player, m: ArenaPay.Match, alive: boolean, why: string?, w: Where)
	local how = if alive then "alive" else "dead"
	event(player, "ArenaQuit", math.floor(m.seconds), `s{w.stage} {how} {why or "server"}`, w)
	minutes(player, m, w)
	Telemetry.setMode(player, nil)
end

function ArenaStats.paid(player: Player, coins: number, xp: number, w: Where)
	event(player, "Reward", coins, "coins", w)
	event(player, "Reward", xp, "xp", w)
end

-- The finished match is in the save.
function ArenaStats.saved(player: Player)
	local matches = matchesOf(player)
	if matches <= 1 then
		Telemetry.firstSession(player, "saved", "arena", 1)
	elseif matches == 2 then
		Telemetry.firstSession(player, "saved2", "arena", 2)
	end
end

function ArenaStats.mapPlayed(w: Where, people: number)
	for player, m in current do
		if m.id == w.id and m.ended then
			event(player, "MapPlayed", people, w.map, w)
		end
	end
end

-- A vote for the next match (ArenaVoteService).
function ArenaStats.voted(player: Player, option: string)
	Telemetry.arena(player, "voted")
	Telemetry.arenaEvent(
		player,
		"MapVote",
		1,
		string.gsub(option, ":", " "),
		if current[player] then "played" else "lobby"
	)
	local c = current[player]
	if c and c.ended then
		step(player, c, 5)
	end
end

function ArenaStats.start()
	Players.PlayerRemoving:Connect(function(player: Player)
		task.defer(function()
			current[player] = nil
		end)
	end)
end

return ArenaStats
