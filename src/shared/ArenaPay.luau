--!strict
-- What an arena match pays (vault/01 Design/Arena Release Build.md §4): one formula for both modes, pure. Numbers:
-- Config/Progression ARENA_XP, Config/Economy ARENA_COINS. The server counts everything (ArenaService) and pays through
-- ProgressionService.reportArena; somebody who leaves is paid for the time they played, and if they come back only what
-- they earned since (`rest`). Test: tools/checks/arena_pay_test.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)

export type Match = {
	teams: boolean, -- team deathmatch
	seconds: number, -- played
	length: number, -- of the whole match
	kills: number,
	assists: number,
	finished: boolean, -- still there at the end
	place: number, -- in the table (free-for-all)
	fighters: number, -- in the table
	won: boolean, -- their team did (team match)
	botsOnly: boolean, -- nobody else was a real person
}

export type Pay = { xp: number, coins: number }

local ArenaPay = {}

ArenaPay.MIN_SECONDS = Progression.ARENA_XP.minSeconds

type Numbers = { time: number, killMax: number, place: { number }, half: number, win: number }

local function parts(m: Match, share: number, n: Numbers, kills: number): number
	local sum = n.time * share + math.min(kills, n.killMax)
	if m.finished then
		if m.teams then
			sum += if m.won then n.win else 0
		elseif n.place[m.place] then
			sum += n.place[m.place]
		elseif m.place >= 1 and m.place <= m.fighters // 2 then
			sum += n.half
		end
	end
	return sum
end

function ArenaPay.share(seconds: number, length: number): number
	return if length > 0 then math.clamp(seconds / length, 0, 1) else 0
end

-- Everything this match is worth so far (nothing under Config minSeconds).
function ArenaPay.total(m: Match): Pay
	local X, C = Progression.ARENA_XP, Economy.ARENA_COINS
	if m.seconds < X.minSeconds then
		return { xp = 0, coins = 0 }
	end
	local share = ArenaPay.share(m.seconds, m.length)
	local xp = parts(m, share, X :: any, m.kills * X.kill + m.assists * X.assist)
	local coins = parts(m, share, C :: any, m.kills * C.kill)
	if m.botsOnly then
		xp *= Progression.XP.botsOnlyScale
		coins *= Economy.MATCH_COINS.botScale
	end
	return { xp = math.floor(xp), coins = math.floor(coins) }
end

-- What is left to pay of `total` after `paid`.
function ArenaPay.rest(total: Pay, paid: Pay): Pay
	return {
		xp = math.max(total.xp - paid.xp, 0),
		coins = math.max(total.coins - paid.coins, 0),
	}
end

-- What the match does to the win streak (nil: nothing). Only with another real person in it and at least half of it
-- played: the end of it is a win or a loss, leaving is a loss (`pulled`: taken out by a duel, which is nothing).
function ArenaPay.streak(m: Match, won: boolean, pulled: boolean): ("win" | "loss")?
	if m.botsOnly or ArenaPay.share(m.seconds, m.length) < Progression.ARENA_XP.streakShare then
		return nil
	elseif m.finished then
		return if won then "win" else "loss"
	end
	return if pulled then nil else "loss"
end

-- Whether it counts as a match played (matches, gifts, tasks): finished with half of it played, or three minutes in it.
function ArenaPay.counts(m: Match): boolean
	local X = Progression.ARENA_XP
	return m.seconds >= X.matchSeconds
		or (m.finished and ArenaPay.share(m.seconds, m.length) >= X.streakShare)
end

-- Whether it is a win at all (First Win, wins, badges): first place, or the winning team, with half of it played.
function ArenaPay.won(m: Match): boolean
	return m.finished
		and ArenaPay.share(m.seconds, m.length) >= Progression.ARENA_XP.streakShare
		and (if m.teams then m.won else m.place == 1)
end

return ArenaPay
