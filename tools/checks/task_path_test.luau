-- Shared/TaskPath over Config/Tasks: the shape of the Path, saves from before it changed (2026-11-30), the arena's
-- counters. Errors on the first failure, returns "task path ok".
local RS = game:GetService("ReplicatedStorage")
local TaskPath = require(RS.Shared.TaskPath)
local Tasks = require(RS.Shared.Config.Tasks)

local function eq(a: any, b: any, what: string)
	assert(a == b, string.format("%s: got %s, wanted %s", what, tostring(a), tostring(b)))
end

-- the shape: 6 sets x 3 parts x 3 tasks (Veteran part 3 has four), every id once
local ids: { [string]: any } = {}
local n, duels = 0, 0
local DUEL = {
	matchFlawless = true,
	roundWin = true,
	roundNoDeath = true,
	roundClutch = true,
	roundAce = true,
	mapWinDistinct = true, -- eight maps: the arena has four
}
eq(#Tasks.SETS, 6, "sets")
for s, set in Tasks.SETS do
	eq(#set.parts, 3, set.id)
	for p, part in set.parts do
		eq(#part.tasks, if set.id == "Veteran" and p == 3 then 4 else 3, set.id .. p)
		for _, task in part.tasks do
			eq(ids[task.id], nil, "twice: " .. task.id)
			ids[task.id] = task
			n += 1
			local duel = DUEL[task.kind] or task.teamSize ~= nil or task.duel == true
			if duel then
				duels += 1
				assert(s > 1, "a duel task in the first set: " .. task.id)
			end
			assert(#TaskPath.text(task) <= 72, "long: " .. task.id)
		end
	end
end
assert(duels / n > 0.22 and duels / n < 0.4, "about a third needs duels: " .. duels .. " of " .. n)
for id, r in Tasks.REPLACED do
	assert(ids[r.to], "replaced by a task that isn't there: " .. id)
	eq(ids[id], nil, "still on the Path: " .. id)
end
for id, target in Tasks.RAISED do
	assert(ids[id].target > target, "not raised: " .. id)
end

-- saves as they were before 2026-11-30 (no `v`)
local function at(set: number, part: number, counts: { [string]: number }, seen: any?): any
	return TaskPath.clean({ set = set, part = part, n = counts, seen = seen or {} })
end
local s = at(1, 1, { rec1_rangeVisit = 1, rec1_rangeTargets = 4 })
eq(s.n.rec1_rangeVisit, 1, "an unchanged part keeps all of it")
eq(s.n.rec1_rangeTargets, 4, "an unchanged part keeps all of it")
s = at(1, 2, { rec2_play = 1, rec2_elims = 5, rec2_draft = 3 })
eq(s.n.rec2_elims, 10, "finished under the old target: finished")
eq(s.n.rec2_play, 1, "half way stays half way")
s = at(1, 2, { rec2_elims = 4 })
eq(s.n.rec2_elims, 4, "not finished: its count goes on")
s = at(1, 3, { rec3_wins = 2, rec3_elims = 7 })
eq(s.n.rec3_arena, 3, "a finished task that gave way counts as done")
eq(s.n.rec3_wins, nil, "the old id is gone")
eq(s.n.rec3_elims, 7, "the same counter goes on")
s = at(1, 3, { rec3_wins = 1 })
eq(s.n.rec3_arena, nil, "an unfinished one that gave way starts over")
s = at(2, 1, { roo1_play1v1 = 1, roo1_play3v3 = 1, roo1_elims = 11 })
eq(s.n.roo1_life, 3, "played the 3v3: done")
eq(s.n.roo1_bigArena, nil, "not finished")
eq(s.n.roo1_play1v1, 1, "kept")
s = at(2, 2, { roo2_powers = 3, roo2_wins = 1 }, { roo2_powers = { "Dash", "Molly", "Frost" } })
eq(#s.seen.roo2_powers, 3, "what was seen is kept")
s = at(2, 2, { roo2_tierSweep = 1 })
eq(s.n.roo2_bothGuns, 1, "the older change still works")
s = at(4, 3, { due3_sidearm = 10 })
eq(s.n.due3_secondary, 20, "old id and old target, finished")
s = at(4, 3, { due3_sidearm = 6 })
eq(s.n.due3_secondary, 6, "old id, half way")
s = at(6, 3, { cha3_elims = 300, cha3_wins = 12 })
eq(s.n.cha3_elims, 500, "finished under the old target")
s = at(7, 1, {})
eq(s.set, 7, "somebody who finished the Path stays finished")
s = TaskPath.clean(nil)
eq(s.set, 1, "no save")
s = TaskPath.clean({ set = 99, part = -3, n = "x", seen = 5, v = "y" })
eq(s.set, 7, "nonsense is clamped")
assert(TaskPath.valid(s))
-- read again under the new version: nothing is migrated twice
s = at(1, 2, { rec2_elims = 4 })
s.n.rec2_elims = 6 -- past the old target under the new rules: not finished
local again = TaskPath.clean({ set = s.set, part = s.part, n = s.n, seen = s.seen, v = s.v })
eq(again.n.rec2_elims, 6, "a new save past the old target isn't finished")
assert(TaskPath.valid(again))
-- what was finished is never paid again
s = at(1, 3, { rec3_wins = 2, rec3_elims = 10, rec3_powerUse = 14 })
local pay = TaskPath.applyMatch(s, (TaskPath.cleanMatch({ uses = 1, played = true }) :: any), 3)
eq(#pay.done, 1, "only the last one pays")
eq(pay.coins, 100 + 200 + 400, "its coins, the part's and the set's")
eq(s.set, 2, "on to the next set")

-- the arena's counters
local function play(over: { [string]: any }): any
	local m: { [string]: any } = { arena = true, played = true, map = "BigArena" }
	for k, v in over do
		m[k] = v
	end
	return TaskPath.cleanMatch(m) :: any
end
s = at(1, 3, {})
TaskPath.applyMatch(s, play({}), 1)
eq(s.n.rec3_arena, 1, "an arena match finished")
TaskPath.applyMatch(s, play({ played = false }), 1)
eq(s.n.rec3_arena, 1, "one left isn't")
TaskPath.applyMatch(s, TaskPath.cleanMatch({ played = true }) :: any, 1)
eq(s.n.rec3_arena, 1, "nor is a duel")
s = at(2, 1, {})
TaskPath.applyMatch(s, play({ bestLife = 2, elims = 7 }), 1)
TaskPath.applyMatch(s, play({ bestLife = 1, elims = 4, map = "Dockyard" }), 1)
eq(s.n.roo1_life, 2, "the best life, not a sum")
eq(s.n.roo1_bigArena, 7, "only that map")
TaskPath.applyMatch(s, play({ bestLife = 9 }), 1)
eq(s.n.roo1_life, 3, "done")
eq(s.n.roo1_play1v1, nil, "an arena match is no 1v1")
s = at(2, 2, {})
TaskPath.applyMatch(s, play({ top3 = true }), 1)
eq(s.n.roo2_top3, 1, "top three")
s = at(2, 3, {})
TaskPath.applyMatch(s, play({ stageKills = 4, doubles = 1, headshotElims = 2 }), 1)
eq(s.n.roo3_stages, 4, "stages")
eq(s.n.roo3_double, 1, "doubles count in the arena")
s = at(3, 1, {})
TaskPath.applyMatch(s, play({ map = "Dockyard", elims = 12 }), 1)
eq(s.n.con1_duels, nil, "an arena match is no duel")
TaskPath.applyMatch(s, TaskPath.cleanMatch({ played = true, teamSize = 1 }) :: any, 1)
eq(s.n.con1_duels, 1, "a duel is")
eq(s.n.con1_dockyard, 12, "a duel's map counts for nothing")
s = at(3, 2, {})
TaskPath.applyMatch(s, play({ teams = true, won = true }), 1)
TaskPath.applyMatch(s, play({ teams = false, won = true }), 1)
eq(s.n.con2_teamWin, 1, "a team's win")
s = at(3, 3, {})
TaskPath.applyMatch(s, play({ won = true, powerKills = 3 }), 1)
TaskPath.applyMatch(s, play({ played = false }), 1)
eq(s.n.con3_streak, 1, "a part of a match doesn't end the row")
TaskPath.applyMatch(s, play({ won = false }), 1)
eq(s.n.con3_streak, nil, "a lost match does")
eq(s.n.con3_powerKills, 3, "kills with a power")
s = at(5, 3, {})
TaskPath.applyMatch(s, play({ leaders = 2 }), 1)
eq(s.n.vet3_leaders, 2, "the leader taken down")

return "task path ok"
