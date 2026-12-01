-- Shared/ArenaPay and Shared/Progress (arena) on their own: errors on the first failure, returns "arena pay ok".
local RS = game:GetService("ReplicatedStorage")
local Pay = require(RS.Shared.ArenaPay)
local Progress = require(RS.Shared.Progress)
local Config = require(RS.Shared.Config.Progression)

local function eq(a: any, b: any, what: string)
	assert(a == b, string.format("%s: got %s, wanted %s", what, tostring(a), tostring(b)))
end
local function match(over: { [string]: any }): any
	local m: { [string]: any } = {
		teams = false,
		seconds = 360,
		length = 360,
		kills = 0,
		assists = 0,
		finished = true,
		place = 10,
		fighters = 10,
		won = false,
		botsOnly = false,
	}
	for k, v in over do
		m[k] = v
	end
	return m
end
local function pay(over: { [string]: any }): (number, number)
	local p = Pay.total(match(over))
	return p.xp, p.coins
end

-- free-for-all
local xp, coins = pay({ place = 1, kills = 10, assists = 3 })
eq(xp, 40 + 23 + 30, "first: xp")
eq(coins, 35 + 20 + 45, "first: coins")
xp, coins = pay({ place = 2, kills = 40, assists = 30 })
eq(xp, 40 + 40 + 20, "kills and assists share one max")
eq(coins, 35 + 30 + 30, "coins for kills have their own")
xp, coins = pay({ place = 5 })
eq(xp, 46, "top half")
eq(coins, 43, "top half")
xp, coins = pay({ place = 6 })
eq(xp, 40, "the rest")
eq(coins, 35, "the rest")
xp, coins = pay({ seconds = 59.9, place = 1, kills = 9 })
eq(xp + coins, 0, "under a minute: nothing")
xp, coins = pay({ seconds = 180, finished = false, place = 1, kills = 4 })
eq(xp, 20 + 8, "left half way: the time and the kills, no place")
eq(coins, 17 + 8, "left half way")
xp, coins = pay({ place = 1, kills = 10, botsOnly = true })
eq(xp, 45, "bots only: half the xp")
eq(coins, 75, "bots only: three quarters of the coins")
-- team deathmatch
xp, coins = pay({ teams = true, won = true, place = 1, kills = 5 })
eq(xp, 40 + 10 + 24, "a team's win pays no place")
eq(coins, 35 + 10 + 32, "a team's win")
xp, coins = pay({ teams = true, won = false, place = 1 })
eq(xp, 40, "a team's loss")

-- At 20 eliminations the kill bonus caps at 30 coins. Five seconds away can leave just one coin for the final
-- payment, even with a substantial whole-match award.
local first = Pay.total(match({ seconds = 349, finished = false, kills = 20 }))
local all = Pay.total(match({ seconds = 355, kills = 20 }))
eq(first.coins, 63, "paid on leaving")
eq(all.coins, 64, "kept the earlier time and eliminations")
eq(Pay.total(match({ kills = 20 })).coins, 65, "full-match entitlement")
local recent = {}
local receipt = Pay.receipt(recent, "a")
receipt.settled, receipt.credited = first.coins, first.coins
eq(Pay.receipt(recent, "a"), receipt, "rejoin finds the same receipt")
eq(Pay.receipt(recent, "b").credited, 0, "the next match starts with a new receipt")

-- wins and the streak
eq(Pay.won(match({ place = 1 })), true, "first place wins")
eq(Pay.won(match({ place = 2 })), false, "second doesn't")
eq(Pay.won(match({ place = 1, seconds = 170 })), false, "half of it at least")
eq(Pay.won(match({ place = 1, finished = false })), false, "only who stayed")
eq(Pay.won(match({ teams = true, won = true, place = 9 })), true, "the winning team")
eq(Pay.streak(match({ place = 1 }), true, false), "win", "a win")
eq(Pay.streak(match({ place = 4 }), false, false), "loss", "a loss")
eq(Pay.streak(match({ seconds = 170 }), false, false), nil, "under half: nothing")
eq(Pay.streak(match({ finished = false, seconds = 200 }), false, false), "loss", "left after half")
eq(Pay.streak(match({ finished = false, seconds = 100 }), false, false), nil, "left before half")
eq(Pay.streak(match({ finished = false, seconds = 200 }), false, true), nil, "a duel took them")
eq(Pay.streak(match({ place = 1, botsOnly = true }), true, false), nil, "bots only: nothing")
eq(
	Pay.streak(match({ place = 2, botsOnly = true }), false, false),
	"loss",
	"solo free-for-all loss"
)
eq(
	Pay.streak(match({ place = 2, seconds = 179, botsOnly = true }), false, false),
	nil,
	"late solo loss"
)
eq(Pay.streak(match({ teams = true, botsOnly = true }), false, false), nil, "solo team match rules")
eq(Pay.streak(match({ finished = false, botsOnly = true }), false, false), nil, "solo leave")

-- what counts as a match played
eq(Pay.counts(match({ seconds = 180, finished = false })), true, "three minutes")
eq(Pay.counts(match({ seconds = 179, finished = false })), false, "less, and gone")
eq(Pay.counts(match({ seconds = 100, length = 180 })), true, "half of it, to the end")
eq(Pay.counts(match({ seconds = 70 })), false, "the last minute only")

-- the save: streaks, matches, wins, the offer, the price
local NOW = 1_800_000_000
local function result(over: { [string]: any }): any
	local r: { [string]: any } =
		{ xp = 50, kills = 3, matched = true, won = false, streak = nil, opponents = {} }
	for k, v in over do
		r[k] = v
	end
	return r
end
local p = Progress.new()
for i = 1, 2 do
	local g = Progress.applyArena(p, result({ won = true, streak = "win" }), NOW)
	eq(g.streakTo, i, "the streak grows")
end
eq(p.matches, 2, "matches")
eq(p.wins, 2, "wins")
eq(p.kills, 6, "kills")
eq(p.total, 100, "xp")
local g = Progress.applyArena(p, result({ matched = false, streak = nil, xp = 10 }), NOW)
eq(p.matches, 2, "a part of a match is no match")
eq(g.streakTo, 2, "nothing moves the streak")
g = Progress.applyArena(p, result({ matched = false, streak = "loss" }), NOW)
eq(p.streak, 0, "a loss ends it")
eq(g.lostOffer, 2, "two is offered back")
eq(Progress.price(p, NOW), 150, "the first save")
assert(Progress.restore(p, NOW))
eq(p.streak, 2, "back")
Progress.applyArena(p, result({ streak = "loss" }), NOW)
eq(Progress.price(p, NOW), 300, "the next one doubles")
eq(Config.savePrice(4), 2400, "up to 2,400")
eq(Config.savePrice(9), 2400, "and no further")
-- one other real person: the same one counts three times a day, as in duels
p = Progress.new()
for _ = 1, 5 do
	Progress.applyArena(p, result({ won = true, streak = "win", opponents = { 77 } }), NOW)
end
eq(p.streak, Config.STREAK.sameOpponentPerDay, "the same two people: three a day")
-- duels and the arena share one streak
p = Progress.new()
Progress.apply(p, {
	won = true,
	left = false,
	counts = true,
	roundsWon = 3,
	kills = 5,
	opponents = {},
}, NOW)
Progress.applyArena(p, result({ won = true, streak = "win" }), NOW)
eq(p.streak, 2, "one streak over both")

return "arena pay ok"
