--!strict
-- The arena's rules with nothing of Roblox in them (vault/01 Design/Arena Mode Plan.md): stages, owed picks, score,
-- places and ties. Test: tools/checks/arena_rules_test.luau.

local ArenaRules = {}

export type Standing = {
	id: string,
	kills: number,
	reachedAt: number, -- when the kills last changed: a tie goes to whoever got there first
	order: number, -- when they joined (two people on nothing)
}

-- The stage (1 to `stages`) `elapsed` seconds into a match.
function ArenaRules.stageAt(elapsed: number, stageTime: number, stages: number): number
	return math.clamp(math.floor(elapsed / stageTime) + 1, 1, stages)
end

-- Picks still to come: every stage that has started owes one.
function ArenaRules.owed(stage: number, taken: number): number
	return math.max(stage - taken, 0)
end

-- How many picks the way in has. Stage 1's for somebody new, `late` of them after stage 1; none for somebody who
-- already holds a power (they get what they had back, and what they are owed on their deaths).
function ArenaRules.entryPicks(stage: number, taken: number, late: number): number
	if taken > 0 then
		return 0
	end
	return if stage <= 1 then 1 else math.min(late, stage)
end

-- What a player's `ordinal`th pick deals: a new power, or upgrades of the ones they hold.
function ArenaRules.pickKind(ordinal: number, newPicks: number): "new" | "grow"
	return if ordinal <= newPicks then "new" else "grow"
end

-- Best first (a new list).
function ArenaRules.ranked(list: { any }): { any }
	local out: { any } = table.clone(list)
	table.sort(out, function(a: Standing, b: Standing): boolean
		if a.kills ~= b.kills then
			return a.kills > b.kills
		elseif a.reachedAt ~= b.reachedAt then
			return a.reachedAt < b.reachedAt
		end
		return a.order < b.order
	end)
	return out
end

-- Whoever wears the crown: first in the table, once somebody has a kill.
function ArenaRules.leader(ranked: { any }): string?
	local first = ranked[1]
	return if first and first.kills > 0 then first.id else nil
end

-- The ids in the bottom third of the table.
function ArenaRules.bottomThird(ranked: { any }): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for i = #ranked - #ranked // 3 + 1, #ranked do
		out[ranked[i].id] = true
	end
	return out
end

-- Falling off the map, or a knife in you, takes a kill away, never below none.
function ArenaRules.lose(kills: number, cost: number): number
	return math.max(kills - cost, 0)
end

-- A power level's number: "L1" 1, "A2" 2, "G3" 3.
function ArenaRules.levelOf(level: string): number
	return tonumber(string.sub(level, 2, 2)) or 1
end

export type PowerRule = {
	default: number,
	levelOff: { number },
	of: { [string]: number },
}

-- Kills that bring one charge of power `id` back (nil: it recharges by time, `cooldown` seconds).
function ArenaRules.killsFor(id: string, level: string, cooldown: number, rule: PowerRule): number?
	if cooldown > 0 then
		return nil
	end
	local off = rule.levelOff[math.clamp(ArenaRules.levelOf(level), 1, #rule.levelOff)]
	return math.max((rule.of[id] or rule.default) - off, 1)
end

-- What kill number `n` inside the multi-kill window is called ("" for the first).
function ArenaRules.multiName(n: number, names: { string }): string
	return if n < 2 then "" else names[math.min(n - 1, #names)]
end

-- The cards in the top bar: the best `limit`, and you in the last place when you aren't among them.
function ArenaRules.shown(ranked: { any }, me: string, limit: number): { any }
	local out: { any } = {}
	local mine: any = nil
	for i, row in ranked do
		if i <= limit then
			table.insert(out, row)
		elseif row.id == me then
			mine = row
		end
	end
	if mine then
		out[limit] = mine
	end
	return out
end

-- How many bots belong in an arena with `people` in it.
function ArenaRules.bots(people: number, fillTo: number): number
	return math.max(fillTo - people, 0)
end

-- Team deathmatch ----------------------------------------------------------------------------

export type Side = { people: number, total: number, kills: number }

-- The side (1 or 2) somebody new goes to: a party member's where it fits (`size`: a full side), else the one with fewer
-- people, then the one that is losing, then the one with fewer in it.
function ArenaRules.sideFor(a: Side, b: Side, friend: number?, size: number): number
	if friend == 1 or friend == 2 then
		local mine, theirs = if friend == 1 then a else b, if friend == 1 then b else a
		if mine.people < size or mine.people <= theirs.people then
			return friend
		end
	end
	if a.people ~= b.people then
		return if a.people < b.people then 1 else 2
	elseif a.kills ~= b.kills then
		return if a.kills < b.kills then 1 else 2
	end
	return if b.total < a.total then 2 else 1
end

-- The side that is `gap` or more people short of the other (nil: neither).
function ArenaRules.shortSide(peopleA: number, peopleB: number, gap: number): number?
	if peopleB - peopleA >= gap then
		return 1
	elseif peopleA - peopleB >= gap then
		return 2
	end
	return nil
end

-- How many fight on each side: `size`, or as many as the bigger side has people (the other's seats are filled).
function ArenaRules.sideSize(peopleA: number, peopleB: number, size: number): number
	return math.max(size, peopleA, peopleB)
end

export type Score = { kills: number, reachedAt: number }

-- Who won: most team kills, a tie to the team that got there first (0: nobody has any).
function ArenaRules.teamWinner(a: Score, b: Score): number
	if a.kills ~= b.kills then
		return if a.kills > b.kills then 1 else 2
	elseif a.kills == 0 then
		return 0
	end
	return if a.reachedAt <= b.reachedAt then 1 else 2
end

-- A vote's card: a mode and a map in one id.
function ArenaRules.option(mode: string, map: string): string
	return mode .. ":" .. map
end

-- (mode, map id) of one.
function ArenaRules.parse(option: string): (string, string)
	local mode, map = string.match(option, "^(%w+):(%w+)$")
	return mode or "ffa", map or option
end

-- What a vote is between: up to `limit` of `maps` (in the order given), never `last`; one card is the team mode when
-- `teams` says so.
function ArenaRules.ballot(
	maps: { string },
	last: string,
	teams: boolean,
	limit: number
): { string }
	local out: { string } = {}
	for _, map in maps do
		if map ~= last and #out < limit then
			table.insert(out, ArenaRules.option("ffa", map))
		end
	end
	if #out == 0 then
		out[1] = ArenaRules.option("ffa", last)
	end
	if teams then
		local _, map = ArenaRules.parse(out[#out])
		out[#out] = ArenaRules.option("tdm", map)
	end
	return out
end

-- Whether a vote offers the team mode: never two running, else at `odds` (0.5 comes to one vote in three).
function ArenaRules.teamCard(lastHadIt: boolean, roll: number, odds: number): boolean
	return not lastHadIt and roll < odds
end

export type TeamSpot = { nearest: number, since: number, intruder: number, home: boolean }

-- The index of the best spot on your own side. `nearest`: studs to the nearest enemy; `intruder`: to the nearest enemy
-- standing in your end (math.huge: none does); `home`: in your end (the others are the rest of your half). With an
-- intruder it is the free spot furthest from them, else the best spot of your end.
function ArenaRules.teamSpot(rule: SpawnRule, spots: { TeamSpot }, jitter: () -> number): number?
	local best: number?, bestScore = nil, -math.huge
	for i, s in spots do
		local invaded = s.intruder < math.huge
		if not invaded and not s.home then
			continue
		end
		local score = ArenaRules.spawnScore(
			rule,
			if invaded then s.intruder else s.nearest,
			false,
			s.since
		) + jitter()
		if invaded then
			score += math.max(s.intruder - rule.far, 0) -- (further is still better past `far`)
		end
		if score > bestScore then
			best, bestScore = i, score
		end
	end
	return best
end

export type SpawnRule = {
	far: number,
	seen: number,
	recent: number,
	recentFor: number,
	tight: number,
}

-- How good a spawn spot is. `nearest`: studs to the nearest enemy; `seen`: an enemy has it in sight; `since`: seconds
-- since somebody last spawned there.
function ArenaRules.spawnScore(
	rule: SpawnRule,
	nearest: number,
	seen: boolean,
	since: number
): number
	local score = math.min(nearest, rule.far)
	if seen then
		score -= rule.seen
	end
	if since < rule.recentFor then
		score -= rule.recent
	end
	if nearest < rule.tight then
		score -= 1000
	end
	return score
end

return ArenaRules
