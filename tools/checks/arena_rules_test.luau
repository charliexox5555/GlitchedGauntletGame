-- Shared/ArenaRules on its own. Run in Studio (edit mode, command bar or the MCP): errors on the first failure, prints
-- "arena rules ok" at the end.
local R = require(game:GetService("ReplicatedStorage").Shared.ArenaRules)
local C = require(game:GetService("ReplicatedStorage").Shared.Config.Arena)

local function eq(a: any, b: any, what: string)
	assert(a == b, string.format("%s: got %s, wanted %s", what, tostring(a), tostring(b)))
end

-- stages
eq(R.stageAt(0, 60, 6), 1, "start")
eq(R.stageAt(59.9, 60, 6), 1, "still stage 1")
eq(R.stageAt(60, 60, 6), 2, "stage 2")
eq(R.stageAt(400, 60, 6), 6, "past the end")

-- owed picks: somebody new takes one on the way in, then one a death, never more than have started
eq(R.entryPicks(1, 0, 2), 1, "way in, stage 1")
eq(R.entryPicks(4, 0, 2), 2, "way in, late")
eq(R.entryPicks(4, 1, 2), 0, "back with a power")
local taken = R.entryPicks(1, 0, 2)
eq(R.owed(1, taken), 0, "nothing owed in stage 1")
eq(R.owed(3, taken), 2, "two stages later: two owed")
taken += 1
eq(R.owed(3, taken), 1, "they add up, one per death")
taken += 1
eq(R.owed(3, taken), 0, "another death in the same stage just respawns")
eq(R.owed(5, R.entryPicks(5, 0, 2)), 3, "a late joiner is owed the rest")
eq(R.pickKind(3, 3), "new", "third pick")
eq(R.pickKind(4, 3), "grow", "fourth pick")

-- places and ties
local function row(id: string, kills: number, reachedAt: number, order: number)
	return { id = id, kills = kills, reachedAt = reachedAt, order = order }
end
local ranked = R.ranked({
	row("a", 4, 9, 1),
	row("b", 7, 8, 2),
	row("c", 4, 5, 3),
	row("d", 0, 0, 5),
	row("e", 0, 0, 4),
})
eq(ranked[1].id, "b", "most kills")
eq(ranked[2].id, "c", "a tie: who got there first")
eq(ranked[3].id, "a", "then the other")
eq(ranked[4].id, "e", "nothing yet: who joined first")
eq(R.leader(ranked), "b", "crown")
eq(R.leader(R.ranked({ row("a", 0, 0, 1) })), nil, "no crown on nothing")
eq(R.lose(3, 1), 2, "a fall or a knife takes one")
eq(R.lose(0, 1), 0, "never below none")
local PK = C.POWER_KILLS :: any
eq(R.killsFor("Dash", "L1", 0, PK), 1, "Dash: one kill")
eq(R.killsFor("Dash", "A3", 0, PK), 1, "never below one")
eq(R.killsFor("Molly", "L1", 0, PK), 2, "Molly: two")
eq(R.killsFor("Molly", "B3", 0, PK), 1, "level 3: one fewer")
eq(R.killsFor("Molly", "A2", 15, PK), nil, "a Recharge upgrade: by time only")
eq(R.killsFor("Roller", "A2", 0, PK), 3, "Roller: three")
eq(R.killsFor("Unknown", "L1", 0, PK), 2, "default")
local Mods = require(game:GetService("ReplicatedStorage").Shared.Config.Mods) :: any
for id in C.POWER_KILLS.of do
	assert(Mods.mods == nil or Mods.mods[id] ~= nil, id .. " is a power")
end
eq(R.multiName(1, C.MULTI.names), "", "one kill has no name")
eq(R.multiName(2, C.MULTI.names), "DOUBLE", "two")
eq(R.multiName(9, C.MULTI.names), "RAMPAGE", "many")

-- the bottom third
local ten = {}
for i = 1, 10 do
	ten[i] = row("p" .. i, 1000 - i, 0, i)
end
local low = R.bottomThird(R.ranked(ten))
eq(low.p10 and low.p9 and low.p8, true, "the last three of ten")
eq(low.p7, nil, "not the fourth from the end")
eq(next(R.bottomThird(R.ranked({ row("a", 0, 0, 1) }))), nil, "alone: nobody")

-- top bar
local sixteen = {}
for i = 1, 16 do
	sixteen[i] = row("p" .. i, 1000 - i, 0, i)
end
local shown = R.shown(R.ranked(sixteen), "p14", 10)
eq(#shown, 10, "ten cards")
eq(shown[10].id, "p14", "yours is always there")
eq(R.shown(R.ranked(sixteen), "p3", 10)[10].id, "p10", "in the ten already")

-- bots and spawns
eq(R.bots(1, 10), 9, "nine bots")
eq(R.bots(12, 10), 0, "no bots past the fill")
local S = C.SPAWN
assert(R.spawnScore(S, 100, false, 60) > R.spawnScore(S, 100, true, 60), "out of sight wins")
assert(R.spawnScore(S, 100, false, 60) > R.spawnScore(S, 40, false, 60), "further wins")
assert(R.spawnScore(S, 100, false, 60) > R.spawnScore(S, 100, false, 1), "not twice in a row")
assert(R.spawnScore(S, 60, true, 60) > R.spawnScore(S, 5, false, 60), "never on top of somebody")

for _, map in C.MAPS do
	assert(#map.spawns >= 12, map.id .. ": 12 spawns or more")
	assert(#map.patrol >= 5, map.id .. ": 5 patrol points or more")
end
assert(C.FILL_TO <= C.MAX_FIGHTERS, "the fill fits")
return "arena rules ok"
