--!strict
-- Levels, XP and the win streak (vault/01 Design/Progression.md). Runs in every role
-- (lobby: pad duels; match servers). Match flow calls it, there is no remote in:
--   ProgressionService.report(matchKey, userId, result)  one player's match (or leave)
-- Each report is one PlayerDataService write with the id "m:<matchKey>:<userId>", so a
-- repeated report (a leaver who came back, a retried match end) never counts twice.
-- The player (when still here) gets a ProgressEvent "gain" for the end screen and the
-- level-up pop; the new level and streak are published on them by PlayerData.
-- The same write pays match coins (Config/Economy.MATCH_COINS: finishing, a win bonus,
-- half with no real opponent, nothing for leaving, capped per UTC day in `earn`; MATCH_BONUS: per round won and
-- per elimination, finishing only when they took part, and the day's first win outside the cap).
-- And the task Path (Shared/TaskPath, owner 2026-11-26): the match's task stats (MatchService, from
-- StatsService.taskStats) move the showing part in the same write, once the player had finished
-- Config/Tasks START_AFTER_MATCHES matches before this one; TaskService pays and toasts it.
-- And the season pass (Shared/SeasonPass, Battle Pass Build Plan phase 2): time in live rounds and rounds
-- won move the pass in the same write, while the pass is open (Release.BATTLE_PASS_OPEN, or Studio)
-- and the season hasn't ended.
-- And gun levels (Shared/GunLevels, vault/01 Design/Gun Levels.md): XP for each gun the player carried, from the
-- match server's kill and round records per gun (StatsService.gunStats, checked again here), in the same write;
-- the "gain" event carries each gun's before/after for the end screen's level-up moment.
-- The arena pays through the same write (reportArena): the numbers are Shared/ArenaPay's, the daily First Win, the streak,
-- tasks, the pass, gun levels and level rewards are the duels' own.
-- And level-up rewards (Shared/LevelRewards, vault/01 Design/Level Rewards.md): every player level and gun milestone
-- this write crossed pays in the same write; the "gain" event carries `levelReward` and `gunRewards` for the screen.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local Progress = require(ReplicatedStorage.Shared.Progress)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Inventory = require(ReplicatedStorage.Shared.Config.Inventory)
local GunLevels = require(ReplicatedStorage.Shared.GunLevels)
local LevelRewards = require(ReplicatedStorage.Shared.LevelRewards)
local Onboarding = require(ReplicatedStorage.Shared.Config.Onboarding)
local OnboardingRules = require(ReplicatedStorage.Shared.Onboarding)
local ArenaPay = require(ReplicatedStorage.Shared.ArenaPay)
local BadgeAwardService = require(script.Parent.BadgeAwardService)
local PlayerDataService = require(script.Parent.PlayerDataService)
local TaskPath = require(ReplicatedStorage.Shared.TaskPath)
local TaskService = require(script.Parent.TaskService)
local SeasonPass = require(ReplicatedStorage.Shared.SeasonPass)
local Telemetry = require(script.Parent.Parent.Telemetry)

local ProgressionService = {}

-- A report that couldn't save (a DataStore outage, a long queue) tries again: the same
-- txId can't apply twice. Shutdown waits for pending reports (BindToClose below).
local RETRY_AFTER = { 5, 20, 60 }
local SHUTDOWN_RETRY = 2 -- seconds between tries once the server is closing (BindToClose waits 25 s)
local pending = 0
local closing = false

local progressEvent: RemoteEvent = LobbyNet.event("ProgressEvent")

-- Coins for one match (before the daily cap). `matchesBefore`: matches finished before this one.
local function matchCoins(result: Progress.Result, matchesBefore: number): number
	if result.left then
		return 0
	end
	local pay = Economy.MATCH_COINS
	local bonus = Economy.MATCH_BONUS
	local rounds = math.clamp(math.floor(result.roundsWon), 0, bonus.maxRounds)
	local kills = math.clamp(math.floor(result.kills), 0, bonus.maxKills)
	local tookPart = rounds > 0
		or kills > 0
		or result.won
		or matchesBefore < bonus.onboardingMatches
	local n = (if tookPart then pay.finish else 0)
		+ (if result.won then pay.win else 0)
		+ rounds * bonus.perRound
		+ kills * bonus.perKill
	if not result.counts then
		n *= pay.botScale
	end
	return math.floor(n)
end

-- The day's first-win bonus (once a UTC day, outside the daily cap).
local function firstWinCoins(counts: boolean): number
	local n = Economy.MATCH_BONUS.firstWin
	if not counts then
		n *= Economy.MATCH_COINS.botScale
	end
	return math.floor(n)
end

-- Does a match now move the season pass?
local function seasonCounts(now: number): boolean
	return SeasonPass.open(now, game:GetService("RunService"):IsStudio())
end

-- One write's work: what a match did, as the two reports below hand it over.
type Job = {
	txId: string,
	stats: TaskPath.MatchStats?,
	gunMatch: GunLevels.MatchGuns?,
	gunsWon: boolean,
	botsOnly: boolean,
	finished: boolean, -- it counts as a match finished
	won: boolean, -- for the day's First Win
	apply: (prog: Progress.Prog, now: number, receipt: ArenaPay.Receipt?) -> Progress.Gain,
	season: SeasonPass.Match,
	coins: (matchesBefore: number) -> number, -- before the daily cap
	firstWin: number, -- what the day's first win is worth here
	after: (player: Player, gain: Progress.Gain, coins: number) -> (), -- `coins` really paid for the match
	arena: { key: string, result: number? }?,
}

-- Never yields the caller: the write runs on its own thread.
local function run(userId: number, job: Job)
	local stats, gunMatch = job.stats, job.gunMatch
	task.spawn(function()
		pending += 1
		local gain: Progress.Gain? = nil
		local paid = 0
		local arenaCoins: number? = nil
		local arenaXp: number? = nil
		local arenaDailyCapped = false
		local taskPay: TaskPath.Payout? = nil
		local seasonTiers = 0
		local seasonTierNow = 0 -- the tier after this match (telemetry)
		local firstWin = 0
		local gunGains: { GunLevels.Gain } = {}
		local levelPaid = LevelRewards.empty()
		local gunPaid: { [string]: LevelRewards.Paid } = {}
		local packGift = false
		local welcome = 0
		local ok, why = false, nil :: string?
		for attempt = 0, #RETRY_AFTER do
			if attempt > 0 then
				-- closing: the long backoff would outlast BindToClose and drop the report
				local t = os.clock()
				while os.clock() - t < (if closing then SHUTDOWN_RETRY else RETRY_AFTER[attempt]) do
					task.wait(0.5)
				end
			end
			ok, why = PlayerDataService.transactUserId(
				userId,
				job.txId,
				function(data: PlayerData.Data)
					taskPay = nil
					seasonTiers = 0
					gunGains = {}
					levelPaid = LevelRewards.empty()
					gunPaid = {}
					packGift = false
					welcome = 0
					if gunMatch then
						gunGains =
							GunLevels.applyMatch(data.gunxp, gunMatch, job.gunsWon, job.botsOnly)
					end
					local now = os.time()
					local matchesBefore = data.prog.matches
					local arena = job.arena
					local receipt = if arena
						then ArenaPay.receipt(data.arenaPay, arena.key)
						else nil
					local levelGain = job.apply(data.prog, now, receipt)
					gain = levelGain
					if
						job.finished
						and matchesBefore == Onboarding.PACK_GIFT.afterMatches - 1
						and data.onb.caseGift ~= true
					then
						data.onb.caseGift = true
						local itemId = Onboarding.PACK_GIFT.item
						local def = Inventory.ITEMS[itemId]
						if def then
							local held = data.items[itemId] or 0
							if held < def.maxStack then
								data.items[itemId] = held + 1
								packGift = true
							end
						end
					end
					if stats and TaskPath.open(matchesBefore) then
						local pay = TaskPath.applyMatch(data.tasks, stats, data.prog.level)
						TaskService.pay(data, pay)
						taskPay = pay
					end
					-- no free case for match 1 any more (owner 2026-11-27: too strong, RIVALS doesn't);
					-- a save that still holds an unopened Starter Case keeps it
					local today = Economy.day(now)
					if seasonCounts(now) then
						seasonTiers, seasonTierNow =
							SeasonPass.applyMatch(data.season, job.season, today), data.season.tier
					end
					if data.earn.day ~= today then
						data.earn = { day = today, coins = 0 }
					end
					local room = math.max(Economy.MATCH_COINS.dailyCap - data.earn.coins, 0)
					local due = job.coins(matchesBefore)
					if receipt then
						local entitled = due
						due = math.max(entitled - receipt.settled, 0)
						receipt.settled = math.max(entitled, receipt.settled)
						arenaDailyCapped = due > room or room == 0
					end
					paid = math.min(due, room, Inventory.MAX_COINS - data.coins)
					data.coins += paid
					data.earn.coins += paid
					firstWin = 0
					if job.won and data.earn.win ~= true then
						firstWin = math.min(job.firstWin, Inventory.MAX_COINS - data.coins)
						data.earn.win = true
						data.coins += firstWin
					end
					if receipt then
						receipt.credited += paid + firstWin
						arenaCoins = receipt.credited
						arenaXp = receipt.xp
					end
					-- a new player's first match over: their coins are topped up to the first gun's price, once
					if job.finished and matchesBefore == 0 and data.onb.bonus ~= true then
						data.onb.bonus = true
						if OnboardingRules.startersOnly(data.guns.owned) then
							welcome = math.max(OnboardingRules.welcomeCoins() - data.coins, 0)
							data.coins += welcome
						end
					end
					-- level-up rewards: levels only go up, so each one pays once (and the txId stops a repeat)
					LevelRewards.grant(
						data,
						levelPaid,
						"player",
						levelGain.levelFrom,
						levelGain.levelTo
					)
					for _, g in gunGains do
						if g.to > g.from then
							local p = LevelRewards.empty()
							LevelRewards.grant(data, p, "gun", g.from, g.to)
							if #p.levels > 0 then
								gunPaid[g.id] = p
							end
						end
					end
					return true
				end,
				"Match"
			)
			if ok or (why ~= "saving" and why ~= "busy") then
				break
			end
		end
		pending -= 1
		if not ok then
			warn(`[Progression] {job.txId} not saved: {why}`)
			return
		end
		local player = game:GetService("Players"):GetPlayerByUserId(userId)
		local g = gain
		if player and g then
			if
				g.levelFrom < Onboarding.BEGINNER_MAX_LEVEL
				and g.levelTo >= Onboarding.BEGINNER_MAX_LEVEL
			then
				Telemetry.event(player, "Beginner graduated", 1)
			end
			Telemetry.levelReward(player, "Player", levelPaid)
			if stats and stats.glitchWin and job.finished then
				BadgeAwardService.award(player, "Glitched")
			end
			for _, p in gunPaid do
				Telemetry.levelReward(player, "Gun", p)
			end
			if seasonTiers > 0 then
				Telemetry.seasonTier(player, seasonTierNow)
			end
			job.after(player, g, paid + firstWin)
			if welcome > 0 then
				Telemetry.newPlayer(player, "bonus", tostring(welcome))
			end
			if packGift then
				Telemetry.newPlayer(player, "pack")
			end
			local arena = job.arena
			progressEvent:FireClient(player, {
				kind = "gain",
				arena = arena ~= nil, -- an arena match's (the arena shows it, the duel end screen doesn't)
				arenaResult = if arena then arena.result else nil,
				arenaCoins = arenaCoins,
				arenaXp = arenaXp,
				arenaDailyCapped = if arenaDailyCapped then true else nil,
				xp = g.xp,
				levelFrom = g.levelFrom,
				levelTo = g.levelTo,
				streakFrom = g.streakFrom,
				streakTo = g.streakTo,
				lostOffer = g.lostOffer,
				coins = paid + firstWin,
				firstWin = if firstWin > 0 then firstWin else nil, -- the day's first-win bonus, part of `coins`
				seasonTiers = seasonTiers, -- season pass tiers this match gave (the pass screen, phase 4)
				guns = gunGains, -- gun levels: { id, xp, from, to, total } per gun that gained
				-- level-up rewards paid in this write (on top of `coins`): { coins, tickets, items, levels }
				levelReward = if #levelPaid.levels > 0 then levelPaid else nil,
				gunRewards = gunPaid, -- [gun id] = the same shape, per gun that crossed a milestone
				packGift = if packGift then true else nil,
				welcome = if welcome > 0 then welcome else nil, -- the welcome bonus, on top of `coins`
			})
			TaskService.notify(player, taskPay)
		end
	end)
end

-- `matchKey` + `userId` name the write: a repeat never counts twice.
function ProgressionService.report(
	matchKey: string,
	userId: number,
	result: Progress.Result,
	mode: unknown,
	taskStats: unknown, -- TaskPath.MatchStats (checked again here)
	gunStats: unknown? -- GunLevels.MatchGuns (checked again here)
)
	if
		typeof(matchKey) ~= "string"
		or #matchKey == 0
		or typeof(userId) ~= "number"
		or userId <= 0
	then
		return
	end
	run(userId, {
		txId = string.sub(`m:{matchKey}:{userId}`, 1, 64),
		stats = TaskPath.cleanMatch(taskStats),
		gunMatch = if result.left then nil else GunLevels.cleanMatch(gunStats),
		gunsWon = result.won,
		botsOnly = not result.counts,
		finished = not result.left,
		won = result.won and not result.left,
		apply = function(prog, now, _receipt)
			return Progress.apply(prog, result, now)
		end,
		season = {
			liveSeconds = result.liveSeconds or 0,
			roundsWon = result.roundsWon,
			won = result.won,
			left = result.left,
			botsOnly = not result.counts,
		},
		coins = function(matchesBefore)
			return matchCoins(result, matchesBefore)
		end,
		firstWin = firstWinCoins(result.counts),
		after = function(player: Player, _gain: Progress.Gain)
			local label = if type(mode) == "string" then mode else "Duel"
			if not result.left then
				Telemetry.funnel(player, "Match", matchKey, 12, "Match saved", label)
				local data = PlayerDataService.get(player)
				local matches = data and data.prog.matches
				if matches == 1 then
					Telemetry.onboarding(player, 12)
					Telemetry.onboardingV3(player, Telemetry.V3.M1_SAVED, nil, matches)
					Telemetry.firstSession(
						player,
						"saved",
						if result.won then "won" else "lost",
						matches
					)
				elseif matches == 2 then
					Telemetry.onboarding(player, 19)
					Telemetry.onboardingV3(player, Telemetry.V3.M2_SAVED, nil, matches)
					Telemetry.firstSession(player, "saved2", nil, matches)
				end
			end
		end,
	})
end

-- One payment of an arena match. A later payment has the next serial and the cumulative coin entitlement.
export type ArenaReport = {
	matchKey: string,
	serial: number,
	result: number?, -- the arena round id, only on a finish
	coins: number, -- the whole match's entitlement before the daily cap
	progress: Progress.ArenaResult,
	botsOnly: boolean,
	liveSeconds: number,
	tasks: unknown, -- TaskPath.MatchStats (checked again here)
	guns: unknown, -- GunLevels.MatchGuns: eliminations only (checked again here)
	after: ((player: Player, gain: Progress.Gain, coins: number) -> ())?,
}

function ProgressionService.reportArena(userId: number, r: ArenaReport)
	if typeof(r.matchKey) ~= "string" or #r.matchKey == 0 or userId <= 0 then
		return
	end
	run(userId, {
		txId = string.sub(`a:{r.matchKey}:{r.serial}:{userId}`, 1, 64),
		stats = TaskPath.cleanMatch(r.tasks),
		gunMatch = GunLevels.cleanMatch(r.guns),
		gunsWon = false,
		botsOnly = r.botsOnly,
		finished = r.progress.matched,
		won = r.progress.won,
		apply = function(prog, now, receipt)
			local progress = table.clone(r.progress)
			if receipt then
				progress.xp = math.max(r.progress.xp - receipt.xp, 0)
				receipt.xp = math.max(r.progress.xp, receipt.xp)
			end
			return Progress.applyArena(prog, progress, now)
		end,
		season = {
			liveSeconds = r.liveSeconds,
			roundsWon = 0, -- (by time played: the pass's seconds)
			won = r.progress.won,
			left = not r.progress.matched,
			botsOnly = r.botsOnly,
		},
		coins = function(_matchesBefore)
			return r.coins
		end,
		firstWin = firstWinCoins(not r.botsOnly),
		after = function(player: Player, gain: Progress.Gain, coins: number)
			local fn = r.after
			if fn then
				fn(player, gain, coins)
			end
		end,
		arena = { key = r.matchKey, result = r.result },
	})
end

-- The server is closing: waits for the writes that are still out.
function ProgressionService.waitForWrites(seconds: number)
	closing = true
	local t = os.clock()
	task.wait()
	while pending > 0 and os.clock() - t < seconds do
		task.wait(0.2)
	end
end

function ProgressionService.init() end
function ProgressionService.start()
	game:BindToClose(function()
		closing = true
		local t = os.clock()
		while pending > 0 and os.clock() - t < 25 do
			task.wait(0.2)
		end
	end)
end

return ProgressionService
