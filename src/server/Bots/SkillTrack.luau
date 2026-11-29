--!strict
-- Each real player's skill through one match (Bots/AutoDifficulty has the maths). MatchService starts a player at
-- their saved skill (or a guess), feeds it the round totals and reads the skill for the next round's bots; at the
-- end (or when they leave) `result` is what the match showed, for their save (Shared/BotSkill).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AutoDifficulty = require(script.Parent.AutoDifficulty)
local BotSkill = require(ReplicatedStorage.Shared.BotSkill)
local BotsConfig = require(ReplicatedStorage.Shared.Config.Bots)

-- Match totals (StatsService.combat) and the side's rounds won and lost.
export type Totals = {
	dealt: number,
	taken: number,
	kills: number,
	deaths: number,
	won: number,
	lost: number,
}

type Track = {
	start: number,
	skill: number,
	known: boolean,
	recent: number?,
	sum: number, -- performance over the rounds
	against: number, -- the level faced, summed over the rounds
	rounds: number,
	last: Totals,
}

local SkillTrack = {}

local tracks: { [number]: Track } = {} -- by userId

local ZERO: Totals =
	table.freeze({ dealt = 0, taken = 0, kills = 0, deaths = 0, won = 0, lost = 0 })

function SkillTrack.reset()
	table.clear(tracks)
end

-- A player's starting skill. `matches` = saved matches behind it (0: a guess). Called again before their first
-- round it starts over (their save or device arrived late); after that it does nothing.
function SkillTrack.start(userId: number, skill: number, matches: number, totals: Totals?)
	local track = tracks[userId]
	if track and track.rounds > 0 then
		return
	end
	tracks[userId] = {
		start = skill,
		skill = skill,
		known = matches >= BotsConfig.SKILL.round.knownAfter,
		recent = nil,
		sum = 0,
		against = 0,
		rounds = 0,
		last = table.clone(totals or ZERO),
	}
end

-- The rounds finished since the last call (one, normally). `against` = the skill or bot level they faced; `adapt`
-- false keeps the level where it is (real players on both sides).
function SkillTrack.update(userId: number, totals: Totals, against: number, adapt: boolean)
	local track = tracks[userId]
	if not track then
		return
	end
	local last = track.last
	local won, lost = totals.won - last.won, totals.lost - last.lost
	if won + lost <= 0 then
		return -- a draw or a replayed round: its damage counts with the next one
	end
	local perf = AutoDifficulty.perf({
		won = won >= lost,
		dealt = math.max(totals.dealt - last.dealt, 0),
		taken = math.max(totals.taken - last.taken, 0),
		kills = math.max(totals.kills - last.kills, 0),
		deaths = math.max(totals.deaths - last.deaths, 0),
	})
	track.last = table.clone(totals)
	track.sum += perf
	track.against += against
	track.rounds += 1
	local recent = AutoDifficulty.blend(track.recent, perf)
	track.recent = recent
	if adapt then
		track.skill = AutoDifficulty.step(track.skill, track.start, recent, track.known)
	end
end

function SkillTrack.skill(userId: number): number?
	local track = tracks[userId]
	return track and track.skill
end

-- "start 1.60, now 2.10, 3 rounds, perf 0.71" (logs).
function SkillTrack.describe(userId: number): string
	local t = tracks[userId]
	if not t then
		return "no track"
	end
	return string.format(
		"start %.2f, now %.2f, %d rounds, perf %.2f",
		t.start,
		t.skill,
		t.rounds,
		if t.rounds > 0 then t.sum / t.rounds else 0
	)
end

-- What the match showed, nil when it was too short to say.
function SkillTrack.result(userId: number): BotSkill.Match?
	local track = tracks[userId]
	if not track or track.rounds < BotsConfig.SKILL.saved.minRounds then
		return nil
	end
	local n = track.rounds
	return {
		from = track.start,
		seen = AutoDifficulty.seen(track.against / n, track.sum / n),
	}
end

return SkillTrack
