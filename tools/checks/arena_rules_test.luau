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

-- team deathmatch
local function side(people: number, total: number, kills: number)
	return { people = people, total = total, kills = kills }
end
eq(R.sideFor(side(0, 5, 0), side(0, 5, 0), nil, 5), 1, "nobody yet")
eq(R.sideFor(side(1, 5, 0), side(0, 5, 0), nil, 5), 2, "fewer people")
eq(R.sideFor(side(2, 5, 9), side(2, 5, 4), nil, 5), 2, "even: the losing side")
eq(R.sideFor(side(1, 5, 0), side(0, 5, 0), 1, 5), 1, "with a friend")
eq(R.sideFor(side(5, 5, 0), side(3, 5, 0), 1, 5), 2, "a friend's side that is full and bigger")
eq(R.sideFor(side(5, 5, 0), side(5, 5, 0), 1, 5), 1, "full but even: with the friend")
eq(R.shortSide(1, 3, 2), 1, "two short")
eq(R.shortSide(3, 2, 2), nil, "one short is fine")
eq(R.sideSize(2, 3, 5), 5, "bots up to five")
eq(R.sideSize(8, 6, 5), 8, "as many as the bigger side")
local function sc(kills: number, at: number)
	return { kills = kills, reachedAt = at }
end
eq(R.teamWinner(sc(10, 3), sc(9, 1)), 1, "most team kills")
eq(R.teamWinner(sc(9, 5), sc(9, 4)), 2, "a tie: who got there first")
eq(R.teamWinner(sc(0, 0), sc(0, 0)), 0, "nobody")
local mode, mapId = R.parse(R.option("tdm", "Foundry4"))
eq(mode, "tdm", "option's mode")
eq(mapId, "Foundry4", "option's map")
local b = R.ballot({ "A", "B", "C", "D" }, "B", true, 3)
eq(#b, 3, "three cards")
eq(table.concat(b, " "), "ffa:A ffa:C tdm:D", "one is the team mode, never the last map")
eq(table.concat(R.ballot({ "A", "B" }, "B", false, 3), " "), "ffa:A", "no team card")
eq(R.teamCard(true, 0, 0.5), false, "never two running")
eq(R.teamCard(false, 0.4, 0.5), true, "at its odds")
local had, n = false, 0
local dice = Random.new(7)
for _ = 1, 30000 do
	had = R.teamCard(had, dice:NextNumber(), C.TEAM.voteOdds)
	n += if had then 1 else 0
end
assert(math.abs(n / 30000 - 1 / 3) < 0.02, "about one vote in three: " .. n / 30000)
local RULE = C.SPAWN :: any
local function spot(nearest: number, since: number, intruder: number, home: boolean)
	return { nearest = nearest, since = since, intruder = intruder, home = home }
end
local none = function(): number
	return 0
end
eq(
	R.teamSpot(RULE, { spot(60, 99, math.huge, true), spot(300, 99, math.huge, false) }, none),
	1,
	"your own end while nobody is in it"
)
eq(
	R.teamSpot(RULE, { spot(40, 1, math.huge, true), spot(90, 99, math.huge, true) }, none),
	2,
	"the freer spot of the end"
)
eq(
	R.teamSpot(RULE, { spot(8, 99, 8, true), spot(70, 99, 70, true), spot(120, 99, 160, false) }, none),
	3,
	"an enemy in your end: the spot furthest from them on your half"
)

return "arena rules ok"
