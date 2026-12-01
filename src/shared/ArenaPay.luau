--!strict
-- What an arena match pays (vault/01 Design/Arena Release Build.md §4): one formula for both modes, pure. Numbers:
-- Config/Progression ARENA_XP, Config/Economy ARENA_COINS. The server counts everything (ArenaService) and pays through
-- ProgressionService.reportArena. The entitlement spans the whole match, so a player who leaves and comes back is
-- paid the balance of that entitlement. Test: tools/checks/arena_pay_test.luau.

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

-- A completed free-for-all can end a streak even in a solo lobby. Bot-only wins and early exits still leave it alone.
-- A streak result always requires at least half the match.
function ArenaPay.streak(m: Match, won: boolean, pulled: boolean): ("win" | "loss")?
	if ArenaPay.share(m.seconds, m.length) < Progression.ARENA_XP.streakShare then
		return nil
	elseif m.finished then
		if not won and not m.teams then
			return "loss"
		end
		return if m.botsOnly then nil elseif won then "win" else "loss"
	end
	return if pulled or m.botsOnly then nil else "loss"
end

export type Receipt = { key: string, settled: number, credited: number, xp: number }

-- Every installment presents the whole match's entitlement. The save carries the high-water mark so a later
-- report covers an earlier failure, and a late or retried installment can never grant the same coins again.
function ArenaPay.receipt(recent: { Receipt }, key: string): Receipt
	for _, receipt in recent do
		if receipt.key == key then
			return receipt
		end
	end
	local receipt = { key = key, settled = 0, credited = 0, xp = 0 }
	table.insert(recent, 1, receipt)
	if #recent > Economy.ARENA_COINS.recentMatches then
		table.remove(recent)
	end
	return receipt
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
