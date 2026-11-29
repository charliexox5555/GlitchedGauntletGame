--!strict
-- How hard a match's bots play (Config/Bots.SKILL; vault/01 Design/Bots.md → Skill ladder). Pure functions:
-- MatchService gathers the facts, Bots/SkillTrack keeps each player's numbers through the match, BotService
-- turns a level into a profile.
--   level   a number on SKILL.ladder (0 = Gentle, 1 = Rookie, 2 = Easy, 3 = Normal, 4 = Hard, 5 = Insane)
--   prior   the first guess for a player: their saved skill, else account level + device + record
--   perf    one round's performance, 0..1: won, damage dealt against taken, eliminations against deaths
--   step    the skill for the next round, from the performance so far (a dead band and small steps: one lost
--           round never swings it)
--   teams   each side's bot level from the real players

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotsConfig = require(ReplicatedStorage.Shared.Config.Bots)

local SKILL = BotsConfig.SKILL

-- What is known of one real player before the match.
export type Player = {
	saved: number?, -- their saved skill (Shared/BotSkill)
	level: number, -- account level
	device: string?, -- "PC" | "Mobile" | "Console"
	matches: number,
	wins: number,
}

-- One player's round, from the server's records.
export type Round = {
	won: boolean,
	dealt: number,
	taken: number,
	kills: number,
	deaths: number,
}

-- The match's rules on the level.
export type Limits = { min: number, max: number }

export type Facts = {
	mobile: number, -- real players on phones / tablets
	players: number,
	mode: string?, -- the match plan's mode ("beginner", "2v2", ...)
	onboarding: boolean?, -- every real player is in their onboarding matches
}

local AutoDifficulty = {}

function AutoDifficulty.prior(p: Player): number
	if p.saved then
		return p.saved
	end
	local rules = SKILL.prior
	local skill = rules.top
	for _, row in rules.levels do
		if p.level < row.below then
			skill = row.skill
			break
		end
	end
	skill += (if p.device then rules.device[p.device] else nil) or 0
	if p.matches >= rules.recordMatches then
		skill += (p.wins / p.matches - 0.5) * rules.record
	end
	return skill
end

local function share(a: number, b: number): number
	return if a + b > 0 then a / (a + b) else 0.5
end

function AutoDifficulty.perf(r: Round): number
	local w = SKILL.weights
	return (if r.won then w.win else 0)
		+ w.damage * share(r.dealt, r.taken)
		+ w.kills * share(r.kills, r.deaths)
end

-- The performance so far with one more round in it (a match starts on target, so round 1 alone counts half).
function AutoDifficulty.blend(recent: number?, perf: number): number
	local before = recent or SKILL.target
	return before + (perf - before) * SKILL.round.recent
end

-- The next round's skill: `skill` now, `start` at the match's start, `recent` the performance so far. `known` =
-- the player has enough saved matches for the start to be trusted.
function AutoDifficulty.step(skill: number, start: number, recent: number, known: boolean): number
	local R = SKILL.round
	local off = recent - SKILL.target
	local past = math.max(math.abs(off) - R.deadBand, 0) * math.sign(off)
	local move = math.clamp(past * R.gain, -R.down, R.up)
	local travel = if known then R.travelKnown else R.travelNew
	local low = math.max(start - travel, SKILL.floor)
	return math.clamp(skill + move, low, math.max(start + travel, low))
end

-- The skill a match's average performance shows, against opponents at `opponents`.
function AutoDifficulty.seen(opponents: number, perf: number): number
	return opponents + (perf - SKILL.target) * SKILL.saved.gain
end

function AutoDifficulty.limits(f: Facts): Limits
	local min, max = SKILL.floor, SKILL.ceiling
	if f.players > 0 and f.mobile / f.players >= SKILL.mobileShare then
		max = math.min(max, SKILL.mobileCeiling)
	end
	if f.mode == "beginner" then
		max = math.min(max, SKILL.beginnerMax)
	end
	if f.onboarding then
		min, max = SKILL.onboarding.min, math.min(max, SKILL.onboarding.max)
	end
	return { min = min, max = max }
end

local function average(list: { number }): number?
	if #list == 0 then
		return nil
	end
	local sum = 0
	for _, n in list do
		sum += n
	end
	return sum / #list
end

-- The bot level on each side, from the real players' skills on each side ({ team 1, team 2 }).
--   players on one side: the bots they face play at their skill; their bot teammates too, but never under allyMin
--   players on both: everyone's average for every bot, so no side is helped
--   nobody real (a test): the gentlest
function AutoDifficulty.teams(skills: { { number } }, limits: Limits): { number }
	local one, two = average(skills[1]), average(skills[2])
	local level = if one and two
		then (one * #skills[1] + two * #skills[2]) / (#skills[1] + #skills[2])
		else one or two or limits.min
	level = math.clamp(level, limits.min, limits.max)
	local out = { level, level }
	local mine = if one and not two then 1 elseif two and not one then 2 else nil
	if mine then
		out[mine] = math.max(level, math.min(SKILL.allyMin, limits.max))
	end
	return out
end

-- The ladder name nearest a level (the admin panel, logs).
function AutoDifficulty.name(level: number): string
	local ladder = SKILL.ladder
	return ladder[math.clamp(math.round(level), 0, #ladder - 1) + 1]
end

return AutoDifficulty
